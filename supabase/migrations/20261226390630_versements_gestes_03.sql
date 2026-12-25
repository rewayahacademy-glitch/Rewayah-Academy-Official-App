DO $m$ DECLARE t text := $charge$-- === 6. Faire le virement, le noter, noter son retour ===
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

-- === 7. Le tableau de la direction ===
-- Sans mois : les voies allumées et les ordres en cours. Avec un mois : ses ordres, et les personnes à payer, avec pour
-- chaque voie allumée ce que « préparer » répondrait. refus : pourquoi rien ne se prépare du tout.
CREATE FUNCTION public.versement_tableau_direction(p_mois date DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_mois date := pg_catalog.date_trunc('month', p_mois)::date;
  v_voies text[];
  v_refus text;
  v_du jsonb;
  v_seul jsonb;
  v_lignes jsonb := '[]'::jsonb;
  v_par_voie jsonb;
  v_dit text;
  v_voie text;
  o public.versement_ordres;
  e jsonb;
BEGIN
  IF NOT private.versement_direction() THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite' USING ERRCODE = '42501';
  END IF;
  SELECT coalesce(pg_catalog.array_agg(x.voie ORDER BY x.i), ARRAY[]::text[]) INTO v_voies
    FROM pg_catalog.unnest(private.versement_voies()) WITH ORDINALITY AS x(voie, i)
   WHERE private.versement_voie_active(x.voie);
  v_refus := CASE
    WHEN pg_catalog.cardinality(v_voies) = 0 THEN 'versement_voie_eteinte'
    WHEN private.versement_plafond('unitaire') IS NULL OR private.versement_plafond('jour') IS NULL THEN 'versement_plafond_absent'
    WHEN v_mois IS NOT NULL AND NOT private.versement_mois_clos(v_mois) THEN 'versement_mois_non_clos' END;
  IF v_mois IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('voies', v_voies, 'refus', v_refus, 'ordres', public.versement_ordres_direction(NULL));
  END IF;
  IF v_refus IS NULL THEN
    v_du := private.versement_reste_du(v_mois);
    FOR e IN SELECT x FROM pg_catalog.jsonb_array_elements(v_du -> 'enseignants') AS x
              WHERE (x ->> 'resteMineur')::bigint > 0 LOOP
      v_par_voie := '{}'::jsonb;
      v_seul := v_du || pg_catalog.jsonb_build_object('enseignants', pg_catalog.jsonb_build_array(e));
      FOREACH v_voie IN ARRAY v_voies LOOP
        o := NULL;
        o.enseignant_id := (e ->> 'enseignantId')::uuid;
        o.mois := v_mois;
        o.voie := v_voie;
        v_dit := private.versement_ordre_refus(o, v_seul);
        IF v_dit = 'versement_deja_exporte_wise' THEN
          -- L'explication lèverait ce refus-là : dire celui qui resterait.
          o.motif_autre_voie := 'explication';
          v_dit := coalesce(private.versement_ordre_refus(o, v_seul), v_dit);
        END IF;
        v_par_voie := v_par_voie || pg_catalog.jsonb_build_object(v_voie, v_dit);
      END LOOP;
      v_lignes := v_lignes || pg_catalog.jsonb_build_object(
        'enseignantId', o.enseignant_id, 'nom', e ->> 'nom',
        'matricule', (SELECT p.immutable_id FROM public.profiles p WHERE p.id = o.enseignant_id),
        'reste', private.bf1_montant((e ->> 'resteMineur')::bigint, v_du ->> 'devise'),
        'fichierWiseLe', private.versement_fichier_wise_le(o.enseignant_id, v_mois), 'refus', v_par_voie);
    END LOOP;
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'mois', pg_catalog.to_char(v_mois, 'YYYY-MM-DD'), 'devise', v_du ->> 'devise', 'voies', v_voies, 'refus', v_refus,
    'plafondUnitaire', private.bf1_montant(private.versement_plafond('unitaire'), v_du ->> 'devise'),
    'plafondJour', private.bf1_montant(private.versement_plafond('jour'), v_du ->> 'devise'),
    'enseignants', v_lignes, 'ordres', public.versement_ordres_direction(v_mois));
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_tableau_direction(date) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_tableau_direction(date) TO authenticated;

-- === 8. Tout est fermé : rien d'interne ne s'appelle, six gestes pour un compte connecté, qui vérifient le rôle ===
DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p, pg_catalog.unnest(ARRAY['anon', 'authenticated', 'service_role']) r
              WHERE pg_catalog.has_function_privilege(r, p.oid, 'EXECUTE')
                AND (p.pronamespace = 'private'::pg_catalog.regnamespace AND p.proname LIKE 'versement\_%'
                     OR p.pronamespace = 'public'::pg_catalog.regnamespace AND r <> 'authenticated'
                        AND (p.proname LIKE 'versement\_ordre%' OR p.proname LIKE 'versement\_paie\_%'
                             OR p.proname = 'versement_tableau_direction'))) THEN
    RAISE EXCEPTION 'versements : fonction ouverte';
  END IF;
  IF EXISTS (SELECT 1 FROM public.app_config c WHERE c.key LIKE 'versement.%\_actif' AND c.value <> 'false'::jsonb)
     OR EXISTS (SELECT 1 FROM public.app_config c WHERE c.key LIKE 'versement.plafond%') THEN
    RAISE EXCEPTION 'versements : une voie est allumee ou un plafond est pose';
  END IF;
END;
$postflight$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '9fea1f00236de72f818d2332363f80ff' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_reglage_tracer()')) IS DISTINCT FROM '7f3e6bdc507c304de8dc24666796e8dd' THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.versement_tableau_direction(date)')) = '74b982ada8c7dbdc600e99c52803944d' THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
