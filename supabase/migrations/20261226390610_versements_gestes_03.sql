DO $m$ DECLARE t text := $charge$
-- ------------------------------------------------------------------
-- 6. Le tableau de la direction
-- ------------------------------------------------------------------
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

-- ------------------------------------------------------------------
-- 7. Les réglages des versements disent qui, dès la première pose
-- ------------------------------------------------------------------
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

-- ------------------------------------------------------------------
-- 8. Tout est fermé : rien d'interne ne s'appelle, six gestes pour un compte connecté, qui vérifient le rôle
-- ------------------------------------------------------------------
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
$charge$; BEGIN IF pg_catalog.md5(t) <> '306f688c4e48beee655b1f80fc35b918' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('public.versement_paie_annuler(uuid,text)')) IS DISTINCT FROM '249ed5f8325c30890fdb67bbbf3748ec' THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.versement_reglage_tracer()')) = '7f3e6bdc507c304de8dc24666796e8dd' THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
