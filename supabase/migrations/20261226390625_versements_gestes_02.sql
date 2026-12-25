DO $m$ DECLARE t text := $charge$-- === 3. L'ordre dit tout : qui, quoi, depuis quand, sur quel compte (numéro masqué) ===
CREATE INDEX versement_journal_ordre ON public.versement_journal (ordre_id, le) WHERE ordre_id IS NOT NULL;

CREATE OR REPLACE FUNCTION private.versement_ordre_json(p_id uuid) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'id', o.id, 'enseignantId', o.enseignant_id, 'nom', private.h1s_nom(o.enseignant_id), 'matricule', p.immutable_id,
    'mois', pg_catalog.to_char(o.mois, 'YYYY-MM-DD'), 'voie', o.voie,
    'montant', private.bf1_montant(o.montant_minor, o.devise), 'etat', o.etat, 'enCours', o.en_cours,
    'compte', pg_catalog.jsonb_build_object('titulaire', c.titulaire, 'lienTitulaire', c.lien_titulaire,
      'numeroMasque', coalesce(private.versement_masque(coalesce(c.numero_compte, c.iban)), '••••' || b.quatre_derniers),
      'pays', coalesce(c.adresse_pays, b.pays)),
    'motifAutreVoie', o.motif_autre_voie, 'fichierWiseLe', private.versement_fichier_wise_le(o.enseignant_id, o.mois),
    'validationId', o.validation_id, 'preparePar', private.h1s_nom(o.prepare_par), 'prepareLe', o.prepare_le,
    'decidePar', private.h1s_nom(v.decideur), 'decideLe', CASE WHEN v.decideur IS NOT NULL THEN v.decide_le END,
    'motifRefus', CASE WHEN v.etat = 'refusee' THEN v.motif END,
    'annulePar', private.h1s_nom(o.annule_par), 'annuleLe', o.annule_le, 'motifAnnulation', o.annule_motif,
    'commencePar', private.h1s_nom(d.auteur), 'commenceLe', d.le, 'commenceParMoi', coalesce(d.auteur = auth.uid(), false),
    'verseLe', n.verse_le, 'reference', n.reference, 'notePar', private.h1s_nom(n.saisi_par), 'noteLe', n.saisi_le,
    'retourPar', private.h1s_nom(n.annule_par), 'retourLe', n.annule_le, 'motifRetour', n.annule_motif,
    -- Un premier virement du même mois est revenu, ou a été commencé puis annulé : la seconde personne le lit avant de
    -- valider le nouveau.
    'precedent', (
      SELECT pg_catalog.jsonb_build_object('etat', x.etat, 'voie', x.voie,
               'montant', private.bf1_montant(x.montant_minor, x.devise),
               'par', private.h1s_nom(coalesce(r.annule_par, x.annule_par)), 'le', coalesce(r.annule_le, x.annule_le),
               'motif', coalesce(r.annule_motif, x.annule_motif))
        FROM public.versement_ordres x LEFT JOIN public.versements_paie r ON r.id = x.versement_id
       WHERE x.enseignant_id = o.enseignant_id AND x.mois = o.mois AND x.id <> o.id
         AND coalesce(r.annule_le, x.annule_le) <= o.prepare_le
         AND (x.etat = 'retourne' OR x.etat = 'annule' AND EXISTS (
               SELECT 1 FROM public.versement_journal j WHERE j.ordre_id = x.id AND j.etat_ordre = 'a_confirmer'))
       ORDER BY coalesce(r.annule_le, x.annule_le) DESC LIMIT 1))
    FROM public.versement_ordres o
    JOIN public.finance_validations v ON v.id = o.validation_id
    JOIN public.profiles p ON p.id = o.enseignant_id
    LEFT JOIN public.versement_coordonnees c ON c.id = o.coordonnees_id
    LEFT JOIN public.versement_beneficiaires b ON b.id = o.beneficiaire_id
    LEFT JOIN public.versements_paie n ON n.id = o.versement_id
    LEFT JOIN LATERAL (SELECT j.auteur, j.le FROM public.versement_journal j
                        WHERE j.ordre_id = o.id AND j.etat_ordre = 'a_confirmer' ORDER BY j.le DESC LIMIT 1) d ON true
   WHERE o.id = p_id;
$function$;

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

-- === 4. Les anciens gestes ne contournent pas un ordre ===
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

-- === 5. Les réglages des versements disent qui, dès la première pose ===
-- Pour ces réglages-ci, l'historique garde aussi la première pose, avec la personne connectée.
CREATE FUNCTION private.versement_reglage_tracer() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  IF TG_WHEN = 'BEFORE' THEN
    NEW.updated_by := coalesce(auth.uid(), NEW.updated_by);
    RETURN NEW;
  END IF;
  INSERT INTO public.app_config_history (key, old_value, new_value, changed_by)
  VALUES (NEW.key, NULL, NEW.value, NEW.updated_by);
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_reglage_tracer() FROM PUBLIC, anon, authenticated, service_role;
-- Le nom le place avant app_config_history.
CREATE TRIGGER app_config_ab_versements_auteur BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW WHEN (NEW.key LIKE 'versement.%') EXECUTE FUNCTION private.versement_reglage_tracer();
CREATE TRIGGER app_config_versements_pose AFTER INSERT ON public.app_config
  FOR EACH ROW WHEN (NEW.key LIKE 'versement.%') EXECUTE FUNCTION private.versement_reglage_tracer();
$charge$; BEGIN IF pg_catalog.md5(t) <> 'b9e7399721c29fa6e6bba0e32e61fcf6' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_ordre_pret(public.versement_ordres,text[])')) IS DISTINCT FROM 'ec124afb90f036c424eb5d413264e299' THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_reglage_tracer()')) = '7f3e6bdc507c304de8dc24666796e8dd' THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
