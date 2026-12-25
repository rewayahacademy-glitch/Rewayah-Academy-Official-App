DO $m$ DECLARE t text := $charge$
-- Aucun montant reçu : il est calculé ici. p_motif_autre_voie n'est exigé que si le mois est déjà dans un fichier Wise.
CREATE FUNCTION public.versement_ordre_preparer(p_enseignant uuid, p_mois date, p_voie text, p_cle uuid,
                                                p_motif_autre_voie text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  o public.versement_ordres;
  v_deja public.versement_ordres;
BEGIN
  IF NOT coalesce(private.versement_direction() AND public.app_aal() = 'aal2', false) THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite, en double verification' USING ERRCODE = '42501';
  END IF;
  IF p_enseignant IS NULL OR p_mois IS NULL OR p_cle IS NULL THEN
    RAISE EXCEPTION 'enseignant, mois et cle attendus' USING ERRCODE = '22023';
  END IF;
  IF NOT coalesce(p_voie = ANY (private.versement_voies()), false) THEN
    RAISE EXCEPTION 'versement_voie_inconnue' USING ERRCODE = '22023',
      HINT = 'Cette voie de versement n''existe pas.';
  END IF;
  o.enseignant_id := p_enseignant;
  o.mois := pg_catalog.date_trunc('month', p_mois)::date;
  o.voie := p_voie;
  o.motif_autre_voie := nullif(pg_catalog.btrim(p_motif_autre_voie), '');
  IF pg_catalog.length(o.motif_autre_voie) NOT BETWEEN 3 AND 500 THEN
    RAISE EXCEPTION 'versement_motif_invalide' USING ERRCODE = '22023', HINT = 'Un motif de 3 à 500 caractères.';
  END IF;
  PERFORM private.versement_verrou();
  -- La même clé rend le même ordre, sans rien écrire.
  SELECT * INTO v_deja FROM public.versement_ordres x WHERE x.cle = p_cle;
  IF v_deja.id IS NOT NULL THEN
    IF (v_deja.enseignant_id, v_deja.mois, v_deja.voie) IS DISTINCT FROM (o.enseignant_id, o.mois, o.voie) THEN
      RAISE EXCEPTION 'versement_cle_deja_utilisee' USING ERRCODE = '22023',
        HINT = 'Cette demande a déjà servi pour un autre versement.';
    END IF;
    RETURN private.versement_ordre_json(v_deja.id);
  END IF;
  o := private.versement_ordre_controler(o);
  INSERT INTO public.finance_validations (nature, objet_id, demandeur, montant_mineur, devise, raison, reference)
  VALUES ('versement', o.enseignant_id, auth.uid(), o.montant_minor, o.devise, 'validation_requise',
          'Rewayah paie ' || pg_catalog.to_char(o.mois, 'YYYY-MM') || ' (' || o.voie || ')')
  RETURNING id INTO o.validation_id;
  INSERT INTO public.versement_ordres (enseignant_id, mois, voie, montant_minor, devise, cle, beneficiaire_id,
                                       coordonnees_id, validation_id, motif_autre_voie, prepare_par)
  VALUES (o.enseignant_id, o.mois, o.voie, o.montant_minor, o.devise, p_cle, o.beneficiaire_id,
          o.coordonnees_id, o.validation_id, o.motif_autre_voie, auth.uid())
  RETURNING id INTO o.id;
  RETURN private.versement_ordre_json(o.id);
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_ordre_preparer(uuid, date, text, uuid, text)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_ordre_preparer(uuid, date, text, uuid, text) TO authenticated;

-- Appelée par finance_validation_decider, dans la même transaction, une fois la décision écrite : si l'ordre ne peut pas
-- suivre, la décision n'a pas lieu.
CREATE FUNCTION private.versement_ordre_decider(p_validation uuid, p_decision text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  o public.versement_ordres;
  a public.versement_ordres;
BEGIN
  PERFORM private.versement_verrou();
  SELECT * INTO o FROM public.versement_ordres x WHERE x.validation_id = p_validation FOR UPDATE;
  IF o.id IS NULL THEN
    RAISE EXCEPTION 'ordre de versement introuvable' USING ERRCODE = 'P0002';
  END IF;
  IF p_decision = 'refuser' THEN
    UPDATE public.versement_ordres SET etat = 'refuse' WHERE id = o.id;
    RETURN;
  END IF;
  IF NOT coalesce(public.app_aal() = 'aal2', false) THEN
    RAISE EXCEPTION 'validation reservee a une session en double verification' USING ERRCODE = '42501';
  END IF;
  a := private.versement_ordre_controler(o);
  IF NOT coalesce(o.montant_minor <= a.montant_minor, false) THEN
    RAISE EXCEPTION 'versement_montant_change' USING ERRCODE = '22023',
      HINT = 'Il reste moins à verser qu''au moment de la préparation : annuler cet ordre et en préparer un autre.';
  END IF;
  UPDATE public.versement_ordres SET etat = 'valide' WHERE id = o.id;
END;
$function$;
REVOKE ALL ON FUNCTION private.versement_ordre_decider(uuid, text) FROM PUBLIC, anon, authenticated, service_role;

-- L'arrêt : possible voie éteinte et sans seconde étape. Verrous dans le même ordre que la décision, pour que valider et
-- annuler en même temps ne se bloquent jamais l'un l'autre.
CREATE FUNCTION public.versement_ordre_annuler(p_ordre uuid, p_motif text) RETURNS jsonb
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
  IF NOT coalesce(o.etat IN ('a_valider', 'valide'), false) THEN
    RAISE EXCEPTION 'versement_ordre_non_annulable' USING ERRCODE = '22023',
      HINT = 'Seul un ordre qui n''est pas encore parti vers le prestataire s''annule ici.';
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
REVOKE ALL ON FUNCTION public.versement_ordre_annuler(uuid, text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_ordre_annuler(uuid, text) TO authenticated;

-- Sans mois : tous les ordres en cours. Avec un mois : tous ses ordres, quel que soit leur état.
CREATE FUNCTION public.versement_ordres_direction(p_mois date DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  IF NOT private.versement_direction() THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite' USING ERRCODE = '42501';
  END IF;
  RETURN (SELECT coalesce(pg_catalog.jsonb_agg(private.versement_ordre_json(o.id) ORDER BY o.prepare_le DESC, o.id),
                          '[]'::jsonb)
            FROM public.versement_ordres o
           WHERE CASE WHEN p_mois IS NULL THEN o.en_cours
                      ELSE o.mois = pg_catalog.date_trunc('month', p_mois)::date END);
END;
$function$;
REVOKE ALL ON FUNCTION public.versement_ordres_direction(date) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.versement_ordres_direction(date) TO authenticated;

-- ------------------------------------------------------------------
-- 9. L'export Wise : même fichier, même calcul, sauf un mois qui a déjà pris une autre voie
-- ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.versement_export_wise(p_mois date) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_du jsonb;
  v_mois date;
  v_devise text;
  v_source text := coalesce(private.versement_reglage('versement.wise_devise_source'), 'USD');
  v_type_montant text := coalesce(private.versement_reglage('versement.wise_type_montant'), 'target');
  v_version integer;
  v_courriel text;
  v_colonnes jsonb;
  v_lignes jsonb := '[]'::jsonb;
  v_manquants jsonb := '[]'::jsonb;
  v_enseignants uuid[] := ARRAY[]::uuid[];
  v_total bigint := 0;
  v_export uuid;
  e jsonb;
  c public.versement_coordonnees%ROWTYPE;
  v_id uuid;
  v_reste bigint;
  v_matricule text;
  v_raison text;
  v_ligne jsonb;
BEGIN
  IF NOT private.versement_direction() THEN
    RAISE EXCEPTION 'reserve a la direction et a la comptabilite' USING ERRCODE = '42501';
  END IF;
  IF p_mois IS NULL THEN
    RAISE EXCEPTION 'mois de paie absent' USING ERRCODE = '22023';
  END IF;
  SELECT max(w.version) INTO v_version FROM public.versement_wise_colonnes w;
  IF v_version IS NULL THEN
    RAISE EXCEPTION 'modele_wise_absent' USING ERRCODE = 'P0001';
  END IF;
  SELECT pg_catalog.jsonb_agg(w.en_tete ORDER BY w.ordre) INTO v_colonnes
    FROM public.versement_wise_colonnes w WHERE w.version = v_version;
  PERFORM private.versement_verrou();
  v_du := private.versement_reste_du(p_mois);
  v_mois := (v_du ->> 'mois')::date;
  v_devise := v_du ->> 'devise';
  IF v_devise IS DISTINCT FROM v_source THEN
    RAISE EXCEPTION 'devise du releve (%) differente de la devise source (%)', v_devise, v_source USING ERRCODE = '22023';
  END IF;
  FOR e IN SELECT x FROM pg_catalog.jsonb_array_elements(v_du -> 'enseignants') AS x LOOP
    v_id := (e ->> 'enseignantId')::uuid;
    v_reste := (e ->> 'resteMineur')::bigint;
    CONTINUE WHEN v_reste <= 0;
    SELECT p.immutable_id INTO v_matricule FROM public.profiles p WHERE p.id = v_id;
    c := NULL;
    SELECT * INTO c FROM public.versement_coordonnees x WHERE x.profile_id = v_id AND x.active;
    -- Jamais deux voies pour le même mois ; puis le point de fin de séance (P7 du guide) ; puis les coordonnées.
    v_raison := CASE
      WHEN EXISTS (SELECT 1 FROM public.versement_ordres o WHERE o.enseignant_id = v_id AND o.mois = v_mois
                      AND o.voie <> 'wise' AND o.en_cours) THEN 'ordre_en_cours'
      WHEN EXISTS (SELECT 1 FROM public.versement_ordres o WHERE o.enseignant_id = v_id AND o.mois = v_mois
                      AND o.voie <> 'wise' AND o.etat = 'parti') THEN 'autre_voie'
      WHEN (e ->> 'attentePoint')::boolean THEN 'attente_point'
      WHEN c.id IS NULL THEN 'aucune'
      WHEN pg_catalog.cardinality(private.versement_champs_manquants(c)) > 0 THEN 'incompletes'
      WHEN c.valide_le IS NULL THEN 'a_valider' END;
    IF v_raison IS NOT NULL THEN
      v_manquants := v_manquants || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
        'enseignantId', v_id, 'nom', e ->> 'nom', 'matricule', v_matricule,
        'montant', pg_catalog.jsonb_build_object('mineur', v_reste, 'devise', v_devise), 'raison', v_raison));
      CONTINUE;
    END IF;
    SELECT u.email INTO v_courriel FROM auth.users u WHERE u.id = v_id;
    SELECT pg_catalog.jsonb_agg(CASE w.source
             WHEN 'montant' THEN private.versement_montant_texte(v_reste, v_devise)
             WHEN 'devise_source' THEN v_source
             WHEN 'devise_cible' THEN c.devise_cible
             WHEN 'type_montant' THEN v_type_montant
             WHEN 'reference' THEN 'Rewayah paie ' || pg_catalog.to_char(v_mois, 'YYYY-MM')
             WHEN 'matricule' THEN coalesce(v_matricule, '')
             WHEN 'courriel' THEN coalesce(v_courriel, '')
             WHEN 'fixe' THEN w.valeur_fixe
             WHEN 'vide' THEN ''
             ELSE coalesce(private.versement_champ(c, w.champ), '') END ORDER BY w.ordre)
      INTO v_ligne
      FROM public.versement_wise_colonnes w WHERE w.version = v_version;
    v_lignes := v_lignes || pg_catalog.jsonb_build_array(v_ligne);
    v_enseignants := v_enseignants || v_id;
    v_total := v_total + v_reste;
  END LOOP;
  IF pg_catalog.jsonb_array_length(v_lignes) > 1000 THEN
    RAISE EXCEPTION 'plus de 1 000 lignes : Wise refuse le fichier' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.versement_journal (objet, auteur, mois, lignes, manquants, total_minor, devise, enseignants)
  VALUES ('export_wise', auth.uid(), v_mois, pg_catalog.jsonb_array_length(v_lignes),
          pg_catalog.jsonb_array_length(v_manquants), v_total, v_devise, v_enseignants)
  RETURNING id INTO v_export;
  RETURN pg_catalog.jsonb_build_object(
    'exportId', v_export, 'mois', pg_catalog.to_char(v_mois, 'YYYY-MM-DD'), 'devise', v_devise,
    'colonnes', v_colonnes, 'lignes', v_lignes, 'manquants', v_manquants,
    'total', pg_catalog.jsonb_build_object('mineur', v_total, 'devise', v_devise));
END;
$function$;

-- ------------------------------------------------------------------
-- 10. Deux fonctions en vigueur reçoivent un ajout, au bon endroit, sans autre changement
-- ------------------------------------------------------------------
DO $ajouts$
DECLARE
  r record;
  v_def text;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('public.finance_validation_decider(uuid,text,text,uuid)',
     $ancre$  PERFORM public.log_sensitive_access('validation_finance_decidee'$ancre$,
     $neuf$  -- VERSEMENTS (24/12/2026) : l'ordre suit la décision, dans la même transaction.
  IF v.nature = 'versement' THEN
    PERFORM private.versement_ordre_decider(v.id, p_decision);
  END IF;
  PERFORM public.log_sensitive_access('validation_finance_decidee'$neuf$),
    ('private.cpt_anonymiser_suite(uuid)',
     $ancre$                               v.adresse_ligne, v.code_postal, v.adresse_etat) IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;
$ancre$,
     $neuf$                               v.adresse_ligne, v.code_postal, v.adresse_etat) IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;

  -- VERSEMENTS (24/12/2026) : les références de ses comptes chez les prestataires.
  UPDATE public.versement_beneficiaires b
     SET reference_prestataire = NULL, reference_moyen = NULL, pays = NULL, devise = NULL, quatre_derniers = NULL,
         actif = false, retire_le = coalesce(b.retire_le, pg_catalog.clock_timestamp())
   WHERE b.enseignant_id = p
     AND (b.actif OR coalesce(b.reference_prestataire, b.reference_moyen, b.pays, b.devise, b.quatre_derniers) IS NOT NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  v_total := v_total + v_n;
$neuf$)) AS x(fonction, ancre, neuf)
  LOOP
    v_def := pg_catalog.pg_get_functiondef(r.fonction::pg_catalog.regprocedure);
    IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, r.ancre, ''))
       <> pg_catalog.length(r.ancre) THEN
      RAISE EXCEPTION 'versements : % a change, rien n''est installe', r.fonction;
    END IF;
    EXECUTE pg_catalog.replace(v_def, r.ancre, r.neuf);
  END LOOP;
  -- F86 : l'empreinte écrite dans le commentaire suit la fonction.
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION public.finance_validation_decider(uuid,text,text,uuid) IS %L',
    pg_catalog.regexp_replace(
      pg_catalog.obj_description('public.finance_validation_decider(uuid,text,text,uuid)'::pg_catalog.regprocedure, 'pg_proc'),
      'md5_functiondef=[0-9a-f]{32}', 'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(
        'public.finance_validation_decider(uuid,text,text,uuid)'::pg_catalog.regprocedure))));
END;
$ajouts$;

-- ------------------------------------------------------------------
-- 11. Tout est fermé : rien d'interne ne s'appelle, trois fonctions pour un compte connecté, qui vérifient le rôle
-- ------------------------------------------------------------------
DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_class c, pg_catalog.unnest(ARRAY['anon', 'authenticated', 'service_role']) r
              WHERE c.oid IN ('public.versement_ordres'::pg_catalog.regclass, 'public.versement_beneficiaires'::pg_catalog.regclass)
                AND (NOT c.relrowsecurity OR pg_catalog.has_table_privilege(r, c.oid, 'SELECT, INSERT, UPDATE'))) THEN
    RAISE EXCEPTION 'versements : table ouverte';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p, pg_catalog.unnest(ARRAY['anon', 'authenticated', 'service_role']) r
              WHERE pg_catalog.has_function_privilege(r, p.oid, 'EXECUTE')
                AND (p.pronamespace = 'private'::pg_catalog.regnamespace AND p.proname LIKE 'versement\_%'
                     OR p.pronamespace = 'public'::pg_catalog.regnamespace AND r <> 'authenticated'
                        AND p.proname LIKE 'versement\_ordre%')) THEN
    RAISE EXCEPTION 'versements : fonction ouverte';
  END IF;
  IF (SELECT count(*) FROM public.app_config c WHERE c.key LIKE 'versement.%\_actif' AND c.value = 'false'::jsonb) <> 5
     OR EXISTS (SELECT 1 FROM public.app_config c WHERE c.key LIKE 'versement.plafond%') THEN
    RAISE EXCEPTION 'versements : une voie est allumee ou un plafond est pose';
  END IF;
END;
$postflight$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '7cfcd6dd944bb15cac826bcab68dbef9' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_ordre_json(uuid)')) IS DISTINCT FROM '0a42d7ff9dab0e9c6b24e6148fcdfdf9' THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.versement_export_wise(date)')) = 'aeb9c251f522f36252a2224d03a9bd2e' THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
