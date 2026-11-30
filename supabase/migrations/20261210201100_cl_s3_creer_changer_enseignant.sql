-- GESTION-CLASSES CL-S3 GESTES (2/4) : `creer_classe` et `changer_enseignant_classe` (30/11/2026).
-- Deux gestes au socle (capacite, motif, cle d'idempotence, verrou de classe, journal `private.ge_journal` cible `classe`,
-- reponse uniforme) qui ENVELOPPENT les fonctions de production, relues le 30/11/2026 :
--   creer_classe (origine main / proposition) -> creer_classe_creneaux_admin (creation, creneaux, enseignant, seances),
--                                                puis langue et niveau (jamais saisis jusqu'ici, constat 3 de l'etude) ;
--   creer_classe (origine regroupement)       -> creer_classe_depuis_regroupement (langue et niveau y sont deja ecrits) ;
--   creer_classe (origine offre)              -> publier_groupe_depuis_offre (langue ecrite par elle, `offre_id` pose) ;
--   changer_enseignant_classe                 -> affecter_enseignant_classe_c11bis (classe sans enseignant) ou
--                                                reaffecter_enseignant_classe (classe qui en a un).
-- Aucune regle n'est reecrite. Une regle refusee par l'ancienne fonction devient un `ok:false` avec un code stable
-- (`private.cl_code_refus`) ; l'ecriture faite avant le refus est annulee (sous-transaction), le refus est journalise.
-- Ajouts propres au geste, tous lus dans la configuration ou le catalogue, aucune regle de metier nouvelle :
--   * la langue de cours est obligatoire (AR4) et doit etre dans `langues_cours` (actif) ;
--   * la capacite d'une classe de debutants vient de `groupe.capacite_debutant` (D8 recommandee, a confirmer) ;
--   * apres la pose de la langue, la porte existante `app_private.verifier_affectation_enseignant_base` rejoue la regle de
--     langue de l'enseignant (c'est la meme porte que `regler_genre_classe_admin` appelle apres un changement de genre).
-- Les anciennes fonctions continuent de repondre comme avant (leur garde lit la capacite, voir 20261210201000).
-- FICHIER SANS EFFACEMENT. Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.creer_classe(text,jsonb,text,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-S3 : deja installe';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.capacites_catalogue WHERE code = 'seances.gerer')
     OR pg_catalog.to_regprocedure('private.cl_code_refus(text)') IS NULL
     OR pg_catalog.to_regprocedure('app_private.verifier_affectation_enseignant_base(uuid,uuid,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_pl_placer(uuid,uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'CL-S3 : 20261210201000 d''abord';
  END IF;
END
$preflight$;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('creer_classe', 'classes.gerer', 'classes',
   'Creer une classe (a la main, depuis un regroupement, une proposition ou une offre)',
   '[{"nom":"p_origine","type":"text","requis":true,"sens":"main, regroupement, proposition ou offre"},{"nom":"p_donnees","type":"jsonb","requis":true,"sens":"main et proposition : type_public, genre, langue, creneaux, enseignant, niveau, libelle, capacite, fuseau, eleves (proposition) ; regroupement : regroupement, libelle ; offre : offre, enseignant, eleves, libelle"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'CL-S3'),
  ('changer_enseignant_classe', 'classes.gerer', 'classes',
   'Affecter un enseignant a une classe sans enseignant, ou changer l enseignant attitre',
   '[{"nom":"p_classe","type":"uuid","requis":true,"sens":"la classe"},{"nom":"p_enseignant","type":"uuid","requis":true,"sens":"le nouvel enseignant"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'CL-S3')
ON CONFLICT (nom) DO NOTHING;

-- creer_classe ------------------------------------------------------------------------------------------------
CREATE FUNCTION public.creer_classe(p_origine text, p_donnees jsonb, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_d jsonb := coalesce(p_donnees, '{}'::pg_catalog.jsonb);
  v_uuid text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  v_id uuid;
  v_type text;
  v_genre text;
  v_langue text;
  v_niveau text;
  v_libelle text;
  v_fuseau text;
  v_ens uuid;
  v_cap smallint;
  v_cap_demande integer;
  v_deb boolean;
  v_eleves uuid[] := ARRAY[]::uuid[];
  v_e uuid;
  v_res jsonb;
  v_lignes jsonb := '[]'::pg_catalog.jsonb;
  v_regroupement uuid;
  v_offre uuid;
  v_msg text;
  v_dt text;
  v_det jsonb := '{}'::pg_catalog.jsonb;
BEGIN
  v_o := private.ge_ouvrir('creer_classe', p_cle,
           pg_catalog.jsonb_build_object('origine', p_origine, 'donnees', v_d), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  IF p_origine IS NULL OR p_origine NOT IN ('main', 'regroupement', 'proposition', 'offre') THEN
    RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_origine'), 'classe', NULL);
  END IF;
  IF pg_catalog.jsonb_typeof(v_d) <> 'object' THEN
    RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', 'p_donnees'), 'classe', NULL);
  END IF;

  v_libelle := nullif(pg_catalog.btrim(v_d ->> 'libelle'), '');

  IF p_origine IN ('main', 'proposition') THEN
    v_type := v_d ->> 'type_public';
    v_genre := v_d ->> 'genre';
    v_langue := v_d ->> 'langue';
    v_niveau := nullif(v_d ->> 'niveau', '');
    v_fuseau := nullif(v_d ->> 'fuseau', '');
    IF coalesce(v_type, '') NOT IN ('enfant', 'adulte') THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'type_public'), 'classe', NULL);
    END IF;
    IF coalesce(v_genre, '') NOT IN ('hommes', 'femmes', 'mixte') THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'genre'), 'classe', NULL);
    END IF;
    IF (v_d ->> 'enseignant') IS NULL OR (v_d ->> 'enseignant') !~* v_uuid THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'enseignant'), 'classe', NULL);
    END IF;
    v_ens := (v_d ->> 'enseignant')::uuid;
    IF v_langue IS NULL OR NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = v_langue AND l.actif) THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'langue_inconnue', pg_catalog.jsonb_build_object('champ', 'langue'), 'classe', NULL);
    END IF;
    IF v_niveau IS NOT NULL AND v_niveau NOT IN ('debut_lettres', 'lettres_avec_aide', 'lecture_lente', 'lecture_courante', 'memorisation_partielle') THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'niveau'), 'classe', NULL);
    END IF;
    IF pg_catalog.jsonb_typeof(v_d -> 'creneaux') IS DISTINCT FROM 'array' THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'creneaux_invalides', pg_catalog.jsonb_build_object('champ', 'creneaux'), 'classe', NULL);
    END IF;
    IF (v_d ->> 'capacite') IS NOT NULL THEN
      IF (v_d ->> 'capacite') !~ '^[0-9]{1,2}$' THEN
        RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'capacite'), 'classe', NULL);
      END IF;
      v_cap_demande := (v_d ->> 'capacite')::integer;
    END IF;
    -- La capacite : debutants = reglage dedie, sinon la valeur demandee ou le reglage du public.
    v_deb := v_niveau IS NOT NULL AND v_niveau = ANY (private.cl_niveaux_debutants());
    IF v_deb THEN
      v_cap := public.app_config_int('groupe.capacite_debutant', 4)::smallint;
      IF v_cap_demande IS NOT NULL AND v_cap_demande <> v_cap THEN
        RETURN private.ge_refuser('creer_classe', v_o, 'capacite_debutant', pg_catalog.jsonb_build_object('capacite', v_cap), 'classe', NULL);
      END IF;
    ELSE
      v_cap := coalesce(v_cap_demande,
                 CASE v_type WHEN 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
                             ELSE public.app_config_int('groupe.capacite_enfant', 5) END)::smallint;
    END IF;
    IF v_cap NOT BETWEEN 1 AND 6 THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'capacite'), 'classe', NULL);
    END IF;
    IF p_origine = 'proposition' AND pg_catalog.jsonb_typeof(v_d -> 'eleves') = 'array' THEN
      IF pg_catalog.jsonb_array_length(v_d -> 'eleves') > v_cap
         OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(v_d -> 'eleves') e WHERE e !~* v_uuid) THEN
        RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'eleves'), 'classe', NULL);
      END IF;
      SELECT coalesce(pg_catalog.array_agg(DISTINCT e::uuid ORDER BY e::uuid), ARRAY[]::uuid[]) INTO v_eleves
        FROM pg_catalog.jsonb_array_elements_text(v_d -> 'eleves') e;
      IF pg_catalog.cardinality(v_eleves) > 0 THEN
        PERFORM private.exiger_capacite('classes.placer');
      END IF;
    END IF;
  ELSIF p_origine = 'regroupement' THEN
    IF (v_d ->> 'regroupement') IS NULL OR (v_d ->> 'regroupement') !~* v_uuid THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'regroupement'), 'classe', NULL);
    END IF;
    v_regroupement := (v_d ->> 'regroupement')::uuid;
  ELSE
    IF (v_d ->> 'offre') IS NULL OR (v_d ->> 'offre') !~* v_uuid
       OR (v_d ->> 'enseignant') IS NULL OR (v_d ->> 'enseignant') !~* v_uuid
       OR pg_catalog.jsonb_typeof(v_d -> 'eleves') IS DISTINCT FROM 'array'
       OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements_text(v_d -> 'eleves') e WHERE e !~* v_uuid) THEN
      RETURN private.ge_refuser('creer_classe', v_o, 'parametre_invalide',
               pg_catalog.jsonb_build_object('champ', 'offre'), 'classe', NULL);
    END IF;
    v_offre := (v_d ->> 'offre')::uuid;
    v_ens := (v_d ->> 'enseignant')::uuid;
    SELECT coalesce(pg_catalog.array_agg(DISTINCT e::uuid ORDER BY e::uuid), ARRAY[]::uuid[]) INTO v_eleves
      FROM pg_catalog.jsonb_array_elements_text(v_d -> 'eleves') e;
    -- publier_groupe_depuis_offre place par ajouter_eleve_groupe : la capacite de placer est exigee aussi.
    IF pg_catalog.cardinality(v_eleves) > 0 THEN
      PERFORM private.exiger_capacite('classes.placer');
    END IF;
  END IF;

  BEGIN
    IF p_origine IN ('main', 'proposition') THEN
      v_id := public.creer_classe_creneaux_admin(v_ens, v_type, v_libelle, v_cap, v_fuseau, v_d -> 'creneaux', v_genre, NULL);
      UPDATE public.groupes SET langue_code = v_langue, niveau = v_niveau WHERE id = v_id;
      -- La regle de langue de l'enseignant (porte existante), maintenant que la classe a une langue.
      PERFORM app_private.verifier_affectation_enseignant_base(v_id, v_ens, false);
      PERFORM private.ge_verrouiller('classe', v_id);
      FOREACH v_e IN ARRAY v_eleves LOOP
        v_res := private.ge_pl_placer(v_e, v_id, p_motif);
        v_lignes := v_lignes || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
          'eleve', v_e, 'ok', (v_res ->> 'ok')::boolean, 'code', v_res ->> 'code'));
        IF NOT (v_res ->> 'ok')::boolean THEN
          RAISE EXCEPTION 'placement refuse : %', v_res ->> 'code' USING ERRCODE = 'P0001';
        END IF;
      END LOOP;
    ELSIF p_origine = 'regroupement' THEN
      v_id := public.creer_classe_depuis_regroupement(v_regroupement, p_cle, v_libelle);
    ELSE
      v_id := public.publier_groupe_depuis_offre(v_offre, v_ens, v_libelle, v_eleves);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_dt = PG_EXCEPTION_DETAIL;
    IF p_origine = 'proposition' AND v_msg LIKE 'placement refuse : %' THEN
      v_det := pg_catalog.jsonb_build_object('lignes', v_lignes);
    END IF;
    RETURN private.ge_refuser('creer_classe', v_o, private.cl_code_refus(v_msg),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg || coalesce(' : ' || v_dt, ''), 300), 'sqlstate', SQLSTATE) || v_det,
             'classe', NULL);
  END;

  RETURN private.ge_conclure('creer_classe', p_cle, v_o, 'fait', pg_catalog.jsonb_build_object('origine', p_origine),
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(v_id),
                                         'phase', private.cl_phase(v_id, private.ge_jour()), 'origine', p_origine),
           'classe', v_id, NULL, p_motif,
           pg_catalog.jsonb_build_object('origine', p_origine, 'type_public', v_type, 'genre', v_genre,
             'langue', v_langue, 'niveau', v_niveau, 'capacite', v_cap, 'enseignant', v_ens,
             'regroupement', v_regroupement, 'offre', v_offre, 'eleves', pg_catalog.to_jsonb(v_eleves)));
END;
$function$;

-- changer_enseignant_classe -------------------------------------------------------------------------------------
CREATE FUNCTION public.changer_enseignant_classe(p_classe uuid, p_enseignant uuid, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_g public.groupes;
  v_r jsonb;
  v_t text;
  v_msg text;
  v_dt text;
  v_seances integer := 0;
  v_donnees jsonb;
BEGIN
  v_o := private.ge_ouvrir('changer_enseignant_classe', p_cle,
           pg_catalog.jsonb_build_object('classe', p_classe, 'enseignant', p_enseignant), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_classe IS NULL OR p_enseignant IS NULL THEN
    RETURN private.ge_refuser('changer_enseignant_classe', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_classe IS NULL THEN 'p_classe' ELSE 'p_enseignant' END),
             'classe', p_classe);
  END IF;
  PERFORM private.ge_verrouiller('classe', p_classe);
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = p_classe;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('changer_enseignant_classe', v_o, 'introuvable',
             pg_catalog.jsonb_build_object('cible', 'classe'), 'classe', p_classe);
  END IF;
  IF v_g.ended_at IS NOT NULL THEN
    RETURN private.ge_refuser('changer_enseignant_classe', v_o, 'etat_incompatible',
             pg_catalog.jsonb_build_object('etat', 'fermee'), 'classe', p_classe);
  END IF;
  IF v_g.teacher_id = p_enseignant THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb,
             pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(p_classe), 'enseignant', p_enseignant));
  END IF;

  BEGIN
    IF v_g.teacher_id IS NULL THEN
      v_t := public.affecter_enseignant_classe_c11bis(p_classe, p_enseignant);
      IF v_t IS DISTINCT FROM 'affecte' THEN
        RAISE EXCEPTION 'classe indisponible';
      END IF;
    ELSE
      v_r := public.reaffecter_enseignant_classe(p_classe, p_enseignant, p_motif);
      v_seances := coalesce((v_r ->> 'seances')::integer, 0);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_dt = PG_EXCEPTION_DETAIL;
    RETURN private.ge_refuser('changer_enseignant_classe', v_o, private.cl_code_refus(v_msg),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg || coalesce(' : ' || v_dt, ''), 300), 'sqlstate', SQLSTATE),
             'classe', p_classe);
  END;

  v_donnees := pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(p_classe),
                 'ancien', v_g.teacher_id, 'nouveau', p_enseignant, 'seancesReaffectees', v_seances,
                 'phase', private.cl_phase(p_classe, private.ge_jour()));
  RETURN private.ge_conclure('changer_enseignant_classe', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb, v_donnees,
           'classe', p_classe, NULL, p_motif,
           pg_catalog.jsonb_build_object('ancien', v_g.teacher_id, 'nouveau', p_enseignant, 'seances', v_seances,
                                         'premiere_affectation', v_g.teacher_id IS NULL));
END;
$function$;

-- Droits, proprietaire, commentaires.
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.creer_classe(text,jsonb,text,uuid)'::pg_catalog.regprocedure,
    'public.changer_enseignant_classe(uuid,uuid,text,uuid)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END
$droits$;
COMMENT ON FUNCTION public.creer_classe(text, jsonb, text, uuid) IS
  'CL-S3: guard_type=CAPACITE:classes.gerer; enveloppe creer_classe_creneaux_admin, creer_classe_depuis_regroupement, publier_groupe_depuis_offre; date=2026-11-30.';
COMMENT ON FUNCTION public.changer_enseignant_classe(uuid, uuid, text, uuid) IS
  'CL-S3: guard_type=CAPACITE:classes.gerer; enveloppe affecter_enseignant_classe_c11bis et reaffecter_enseignant_classe; date=2026-11-30.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.creer_classe(text,jsonb,text,uuid)'::pg_catalog.regprocedure,
    'public.changer_enseignant_classe(uuid,uuid,text,uuid)'::pg_catalog.regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef AND p.provolatile = 'v'
                      AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres' AND p.proconfig @> ARRAY['search_path=""'])
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'CL-S3 (2/4) postflight : % : attributs ou droits', v_f;
    END IF;
  END LOOP;
END
$postflight$;
