DO $m$ DECLARE t text := $charge$
-- Deux fonctions en vigueur reçoivent un ajout, au bon endroit, sans autre changement.
-- 1. « À valider » : une demande de versement porte son ordre. Une demande de famille garde exactement ses champs.
-- 2. L'export Wise : un ordre Wise dont quelqu'un fait déjà le virement à la main sort du fichier, sinon le même mois
--    partirait deux fois. Sans ordre, le fichier est le même.
DO $ajouts$
DECLARE
  r record;
  v_def text;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('private.fv_json(uuid)',
     $ancre$THEN '{"approuver": "auto_paiement"}'::jsonb ELSE '{}'::jsonb END)$ancre$,
     $neuf$THEN '{"approuver": "auto_paiement"}'::jsonb ELSE '{}'::jsonb END)
    -- VERSEMENTS (24/12/2026) : l'ordre de versement à valider.
    || CASE WHEN v.nature = 'versement' THEN pg_catalog.jsonb_build_object('versement',
         (SELECT private.versement_ordre_json(o.id) FROM public.versement_ordres o WHERE o.validation_id = v.id))
       ELSE '{}'::jsonb END$neuf$),
    ('public.versement_export_wise(date)',
     $ancre$AND o.voie <> 'wise' AND o.en_cours) THEN 'ordre_en_cours'$ancre$,
     $neuf$AND o.en_cours AND (o.voie <> 'wise' OR o.etat NOT IN ('a_valider', 'valide'))) THEN 'ordre_en_cours'$neuf$)
    ) AS x(fonction, ancre, neuf)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(r.fonction::pg_catalog.regprocedure);
    IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, r.ancre, ''))
       <> pg_catalog.length(r.ancre) THEN
      RAISE EXCEPTION 'versements : % a change, rien n''est installe', r.fonction;
    END IF;
    EXECUTE pg_catalog.replace(v_def, r.ancre, r.neuf);
  END LOOP;
END;
$ajouts$;

-- ------------------------------------------------------------------
-- 4. Faire le virement, le noter, noter son retour
-- ------------------------------------------------------------------
-- « Faire ce virement » : tout est revu, puis la personne lit le compte à payer et l'ordre porte son nom. Une seconde
-- personne ne lit ce compte qu'en disant qu'elle reprend. Aucun numéro dans le journal.
CREATE FUNCTION public.versement_ordre_commencer(p_ordre uuid, p_reprendre boolean DEFAULT false) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  o public.versement_ordres;
  v_par uuid;
BEGIN
  IF NOT coalesce(private.versement_direction() AND public.app_aal() = 'aal2', false) THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite, en double verification' USING ERRCODE = '42501';
  END IF;
  PERFORM private.versement_verrou();
  SELECT * INTO o FROM public.versement_ordres x WHERE x.id = p_ordre FOR UPDATE;
  IF o.id IS NULL THEN
    RAISE EXCEPTION 'ordre de versement introuvable' USING ERRCODE = 'P0002';
  END IF;
  PERFORM private.versement_ordre_pret(o, ARRAY['valide', 'a_confirmer']);
  IF o.etat = 'valide' THEN
    UPDATE public.versement_ordres SET etat = 'a_confirmer' WHERE id = o.id;
  ELSE
    SELECT j.auteur INTO v_par FROM public.versement_journal j
     WHERE j.ordre_id = o.id AND j.etat_ordre = 'a_confirmer' ORDER BY j.le DESC LIMIT 1;
    IF v_par IS DISTINCT FROM auth.uid() THEN
      IF NOT coalesce(p_reprendre, false) THEN
        RAISE EXCEPTION 'versement_deja_pris' USING ERRCODE = '22023',
          HINT = 'Une autre personne fait déjà ce virement : voir avec elle avant de le reprendre.';
      END IF;
      INSERT INTO public.versement_journal (objet, profile_id, auteur, mois, total_minor, devise, ordre_id, etat_ordre, le)
      VALUES ('ordre_versement', o.enseignant_id, auth.uid(), o.mois, o.montant_minor, o.devise, o.id, o.etat,
              pg_catalog.clock_timestamp());
    END IF;
  END IF;
  PERFORM public.log_sensitive_access('versement_compte_lu', 'versement_ordres', o.id::text,
    pg_catalog.jsonb_build_object('voie', o.voie));
  RETURN pg_catalog.jsonb_build_object('ordre', private.versement_ordre_json(o.id), 'compte', (
    SELECT pg_catalog.jsonb_build_object('libelle', 'Rewayah paie ' || pg_catalog.to_char(o.mois, 'YYYY-MM'),
             'titulaire', c.titulaire, 'numeroCompte', c.numero_compte, 'iban', c.iban, 'swift', c.swift,
             'pays', coalesce(c.adresse_pays, b.pays), 'region', c.adresse_etat, 'ville', c.adresse_ville,
             'adresse', c.adresse_ligne, 'codePostal', c.code_postal, 'courriel', u.email,
             'referenceCompte', b.reference_prestataire, 'quatreDerniers', b.quatre_derniers)
      FROM auth.users u
      LEFT JOIN public.versement_coordonnees c ON c.id = o.coordonnees_id
      LEFT JOIN public.versement_beneficiaires b ON b.id = o.beneficiaire_id
     WHERE u.id = o.enseignant_id));
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_ordre_commencer(uuid, boolean) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_ordre_commencer(uuid, boolean) TO authenticated;

-- « J'ai envoyé l'argent » : tout est revu sous le verrou, puis la fonction de toujours note le versement, et l'ordre est
-- parti, dans la même transaction. La même clé rend la même réponse.
CREATE FUNCTION public.versement_ordre_noter_envoi(p_ordre uuid, p_verse_le date, p_reference text, p_cle uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  o public.versement_ordres;
  v_reference text := nullif(pg_catalog.btrim(p_reference), '');
  v_note jsonb;
BEGIN
  IF NOT coalesce(private.versement_direction() AND public.app_aal() = 'aal2', false) THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite, en double verification' USING ERRCODE = '42501';
  END IF;
  PERFORM private.versement_verrou();
  SELECT * INTO o FROM public.versement_ordres x WHERE x.id = p_ordre FOR UPDATE;
  IF o.id IS NULL THEN
    RAISE EXCEPTION 'ordre de versement introuvable' USING ERRCODE = 'P0002';
  END IF;
  IF EXISTS (SELECT 1 FROM public.versements_paie n WHERE n.id = o.versement_id AND n.cle = p_cle) THEN
    RETURN private.versement_ordre_json(o.id);
  END IF;
  PERFORM private.versement_ordre_pret(o, ARRAY['a_confirmer']);
  -- L'enseignant lit cette référence : jamais son numéro de compte recopié par erreur.
  IF NOT coalesce(v_reference ~ '^[A-Za-z0-9_\-:./#]{1,60}$', false)
     OR EXISTS (SELECT 1 FROM public.versement_coordonnees c
                 WHERE c.id = o.coordonnees_id AND v_reference IN (c.numero_compte, c.iban)) THEN
    RAISE EXCEPTION 'versement_reference_invalide' USING ERRCODE = '22023',
      HINT = 'La référence donnée par le prestataire, sans espace, jamais un numéro de compte.';
  END IF;
  -- Le jour de la validation, à un jour près : la personne et le serveur n'ont pas toujours la même date.
  IF NOT coalesce(p_verse_le BETWEEN
       (SELECT (v.decide_le AT TIME ZONE 'UTC')::date - 1 FROM public.finance_validations v WHERE v.id = o.validation_id)
       AND (pg_catalog.clock_timestamp() AT TIME ZONE 'UTC')::date + 1, false) THEN
    RAISE EXCEPTION 'versement_date_invalide' USING ERRCODE = '22023',
      HINT = 'La date du virement va du jour de la validation à aujourd''hui.';
  END IF;
  UPDATE public.versement_ordres SET etat = 'envoye' WHERE id = o.id;
  v_note := private.versement_paie_noter(o.enseignant_id, o.montant_minor, o.devise, p_verse_le,
    CASE o.voie WHEN 'pawapay' THEN 'mobile_money' ELSE 'virement_bancaire' END, v_reference, o.mois, NULL, p_cle);
  UPDATE public.versement_ordres
     SET etat = 'parti', versement_id = (v_note ->> 'id')::uuid, reference_prestataire = v_reference
   WHERE id = o.id;
  RETURN private.versement_ordre_json(o.id);
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_ordre_noter_envoi(uuid, date, text, uuid)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_ordre_noter_envoi(uuid, date, text, uuid) TO authenticated;

-- « L'argent est revenu » : le versement noté est annulé par la fonction de toujours, le reste dû remonte.
CREATE FUNCTION public.versement_ordre_noter_retour(p_ordre uuid, p_motif text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  o public.versement_ordres;
  v_motif text := nullif(pg_catalog.btrim(p_motif), '');
BEGIN
  IF NOT coalesce(private.versement_direction() AND public.app_aal() = 'aal2', false) THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite, en double verification' USING ERRCODE = '42501';
  END IF;
  PERFORM private.versement_verrou();
  SELECT * INTO o FROM public.versement_ordres x WHERE x.id = p_ordre FOR UPDATE;
  IF o.id IS NULL THEN
    RAISE EXCEPTION 'ordre de versement introuvable' USING ERRCODE = 'P0002';
  END IF;
  IF o.etat = 'retourne' THEN
    RETURN private.versement_ordre_json(o.id);
  END IF;
  IF o.etat <> 'parti' THEN
    RAISE EXCEPTION 'versement_pas_parti' USING ERRCODE = '22023',
      HINT = 'Seul un versement noté comme parti peut revenir.';
  END IF;
  IF NOT coalesce(pg_catalog.length(v_motif) BETWEEN 3 AND 500, false) THEN
    RAISE EXCEPTION 'versement_motif_invalide' USING ERRCODE = '22023', HINT = 'Un motif de 3 à 500 caractères.';
  END IF;
  PERFORM private.versement_paie_annuler(o.versement_id, v_motif);
  UPDATE public.versement_ordres SET etat = 'retourne' WHERE id = o.id;
  RETURN private.versement_ordre_json(o.id);
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_ordre_noter_retour(uuid, text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_ordre_noter_retour(uuid, text) TO authenticated;

-- Un virement commencé mais jamais fait s'annule aussi. Le reste est le lot 1, sans changement.
CREATE OR REPLACE FUNCTION public.versement_ordre_annuler(p_ordre uuid, p_motif text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  o public.versement_ordres;
  v_motif text := nullif(pg_catalog.btrim(p_motif), '');
BEGIN
  IF NOT private.versement_direction() THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO o FROM public.versement_ordres x WHERE x.id = p_ordre;
  IF o.id IS NULL THEN
    RAISE EXCEPTION 'ordre de versement introuvable' USING ERRCODE = 'P0002';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('validation:' || o.validation_id::text, 0));
  PERFORM private.versement_verrou();
  SELECT * INTO o FROM public.versement_ordres x WHERE x.id = p_ordre FOR UPDATE;
  IF o.etat = 'annule' THEN
    RETURN private.versement_ordre_json(o.id);
  END IF;
  IF NOT coalesce(pg_catalog.length(v_motif) BETWEEN 3 AND 500, false) THEN
    RAISE EXCEPTION 'versement_motif_invalide' USING ERRCODE = '22023', HINT = 'Un motif de 3 à 500 caractères.';
  END IF;
  IF NOT coalesce(o.etat IN ('a_valider', 'valide', 'a_confirmer'), false) THEN
    RAISE EXCEPTION 'versement_ordre_non_annulable' USING ERRCODE = '22023',
      HINT = 'Seul un ordre dont l''argent n''est pas parti s''annule ici.';
  END IF;
  UPDATE public.finance_validations
     SET etat = 'annulee', motif = v_motif, decide_le = pg_catalog.clock_timestamp()
   WHERE id = o.validation_id AND etat = 'en_attente';
  UPDATE public.versement_ordres
     SET etat = 'annule', annule_par = auth.uid(), annule_le = pg_catalog.clock_timestamp(), annule_motif = v_motif
   WHERE id = o.id;
  RETURN private.versement_ordre_json(o.id);
END;
$function$;

-- ------------------------------------------------------------------
-- 5. Les anciens gestes ne contournent pas un ordre
-- ------------------------------------------------------------------
-- Ces deux-là et les deux qui les remplacent restent dans le même morceau : « Noter un versement fait » ne s'arrête pas.
ALTER FUNCTION public.versement_paie_noter(uuid, bigint, text, date, text, text, date, text, uuid) SET SCHEMA private;
ALTER FUNCTION public.versement_paie_annuler(uuid, text) SET SCHEMA private;
REVOKE ALL ON FUNCTION private.versement_paie_noter(uuid, bigint, text, date, text, text, date, text, uuid)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION private.versement_paie_annuler(uuid, text) FROM PUBLIC, anon, authenticated, service_role;

-- « Noter un versement fait » : comme avant, avec deux refus de plus : un ordre en cours pour ce mois, ou un second
-- versement au-delà de ce qui reste dû.
CREATE FUNCTION public.versement_paie_noter(p_enseignant uuid, p_montant_minor bigint, p_devise text, p_verse_le date,
  p_moyen text, p_reference text, p_mois date, p_note text, p_cle uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_mois date := pg_catalog.date_trunc('month', p_mois)::date;
  v_du jsonb;
  e jsonb;
BEGIN
  IF NOT private.versement_note_autorise() THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite' USING ERRCODE = '42501';
  END IF;
  PERFORM private.versement_verrou();
  IF NOT EXISTS (SELECT 1 FROM public.versements_paie n WHERE n.cle = p_cle) THEN
    IF EXISTS (SELECT 1 FROM public.versement_ordres o
                WHERE o.enseignant_id = p_enseignant AND o.mois = v_mois AND o.en_cours) THEN
      RAISE EXCEPTION 'versement_ordre_en_cours' USING ERRCODE = '22023',
        HINT = 'Un versement est déjà en cours pour cet enseignant et ce mois : le noter là, ou l''annuler.';
    END IF;
    IF EXISTS (SELECT 1 FROM public.versements_paie n
                WHERE n.enseignant_id = p_enseignant AND n.mois = v_mois AND n.annule_le IS NULL) THEN
      v_du := private.versement_reste_du(v_mois);
      SELECT x INTO e FROM pg_catalog.jsonb_array_elements(v_du -> 'enseignants') AS x
       WHERE x ->> 'enseignantId' = p_enseignant::text;
      IF p_devise IS DISTINCT FROM v_du ->> 'devise' OR (e ->> 'autreDevise')::boolean THEN
        RAISE EXCEPTION 'versement_autre_devise' USING ERRCODE = '22023',
          HINT = 'Un versement de ce mois est noté dans une autre monnaie : le reste ne se calcule pas seul.';
      END IF;
      IF NOT coalesce(p_montant_minor <= (e ->> 'resteMineur')::bigint, false) THEN
        RAISE EXCEPTION 'versement_depasse_reste' USING ERRCODE = '22023',
          HINT = 'Un versement est déjà noté pour ce mois, et il reste moins que ce montant à verser.';
      END IF;
    END IF;
  END IF;
  RETURN private.versement_paie_noter(p_enseignant, p_montant_minor, p_devise, p_verse_le, p_moyen, p_reference,
                                      p_mois, p_note, p_cle);
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_paie_noter(uuid, bigint, text, date, text, text, date, text, uuid)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_paie_noter(uuid, bigint, text, date, text, text, date, text, uuid) TO authenticated;

CREATE FUNCTION public.versement_paie_annuler(p_versement uuid, p_motif text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  IF NOT private.versement_note_autorise() THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite' USING ERRCODE = '42501';
  END IF;
  PERFORM private.versement_verrou();
  IF EXISTS (SELECT 1 FROM public.versement_ordres o WHERE o.versement_id = p_versement) THEN
    RAISE EXCEPTION 'versement_lie_a_un_ordre' USING ERRCODE = '22023',
      HINT = 'Ce versement vient d''un ordre : c''est là que se note « L''argent est revenu ».';
  END IF;
  RETURN private.versement_paie_annuler(p_versement, p_motif);
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_paie_annuler(uuid, text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_paie_annuler(uuid, text) TO authenticated;
$charge$; BEGIN IF pg_catalog.md5(t) <> '7f8c64acb7e889238e8eb5396961b200' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_ordre_json(uuid)')) IS DISTINCT FROM 'd6fb3661267131f36a7843aac41856f4' THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.versement_paie_annuler(uuid,text)')) = '249ed5f8325c30890fdb67bbbf3748ec' THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
