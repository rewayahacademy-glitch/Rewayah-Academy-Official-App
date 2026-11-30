-- GESTION-CLASSES CL-S3 GESTES (3/4) : `regler_classe` et `modifier_creneaux_classe` (30/11/2026).
-- Enveloppes des fonctions de production relues le 30/11/2026 :
--   regler_classe (nom, capacite)  -> modifier_groupe (7 parametres : la classe garde son horaire, seuls nom et capacite changent ;
--                                     elle refuse une capacite sous l'effectif) ;
--   regler_classe (genre, mixite)  -> regler_genre_classe_admin ('mixte' = classe mixte, comme aujourd'hui) ;
--   regler_classe (langue)         -> un UPDATE de `groupes.langue_code` (aucune ancienne fonction ne le fait : constat 3, AR4),
--                                     suivi de la porte existante `verifier_affectation_enseignant_base` (regle de langue) ;
--   modifier_creneaux_classe       -> ajouter_creneau_classe_admin, modifier_creneau_classe_admin, retirer_creneau_classe_admin,
--                                     appliquees dans l'ordre donne, toutes ou aucune (une sous-transaction).
-- Rien de reecrit. Les trois anciennes fonctions de creneaux continuent de repondre (leur garde lit la capacite).
-- NON PROUVE / NON FAIT : la regle R5 (aucun chevauchement pour l'eleve) quand un creneau change n'est verifiee par aucune
-- ancienne fonction (etude, constat 12) ; ce geste ne l'ajoute pas.
-- FICHIER SANS EFFACEMENT (les suppressions de creneau sont celles de `retirer_creneau_classe_admin`). Sans BEGIN ni COMMIT.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.regler_classe(uuid,jsonb,text,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-S3 : deja installe';
  END IF;
  IF pg_catalog.to_regprocedure('public.changer_enseignant_classe(uuid,uuid,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'CL-S3 : 20261210201100 d''abord';
  END IF;
END
$preflight$;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('regler_classe', 'classes.gerer', 'classes',
   'Regler une classe : son nom, sa capacite, sa langue de cours, son genre ou sa mixite',
   '[{"nom":"p_classe","type":"uuid","requis":true,"sens":"la classe"},{"nom":"p_changements","type":"jsonb","requis":true,"sens":"un ou plusieurs de : nom, capacite, langue, genre (hommes, femmes ou mixte)"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'CL-S3'),
  ('modifier_creneaux_classe', 'classes.gerer', 'classes',
   'Ajouter, deplacer ou retirer des creneaux hebdomadaires d une classe',
   '[{"nom":"p_classe","type":"uuid","requis":true,"sens":"la classe"},{"nom":"p_operations","type":"jsonb","requis":true,"sens":"1 a 7 operations : ajouter {jour, heure, duree}, modifier {jour, heure, nouveau_jour, nouvelle_heure, nouvelle_duree}, retirer {jour, heure}"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d idempotence"}]'::jsonb,
   false, 'jamais', 'CL-S3')
ON CONFLICT (nom) DO NOTHING;

CREATE FUNCTION public.regler_classe(p_classe uuid, p_changements jsonb, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_c jsonb := coalesce(p_changements, '{}'::pg_catalog.jsonb);
  v_g public.groupes;
  v_cle text;
  v_nom text;
  v_cap integer;
  v_langue text;
  v_genre text;
  v_genre_actuel text;
  v_ch_nom boolean := false;
  v_ch_cap boolean := false;
  v_ch_langue boolean := false;
  v_ch_genre boolean := false;
  v_msg text;
  v_dt text;
  v_avant jsonb;
  v_apres jsonb;
BEGIN
  v_o := private.ge_ouvrir('regler_classe', p_cle,
           pg_catalog.jsonb_build_object('classe', p_classe, 'changements', v_c), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_classe IS NULL OR pg_catalog.jsonb_typeof(v_c) <> 'object' OR v_c = '{}'::pg_catalog.jsonb THEN
    RETURN private.ge_refuser('regler_classe', v_o, 'parametre_invalide',
             pg_catalog.jsonb_build_object('champ', CASE WHEN p_classe IS NULL THEN 'p_classe' ELSE 'p_changements' END),
             'classe', p_classe);
  END IF;
  FOR v_cle IN SELECT k FROM pg_catalog.jsonb_object_keys(v_c) k LOOP
    IF v_cle NOT IN ('nom', 'capacite', 'langue', 'genre') THEN
      RETURN private.ge_refuser('regler_classe', v_o, 'parametre_invalide',
               pg_catalog.jsonb_build_object('champ', v_cle), 'classe', p_classe);
    END IF;
  END LOOP;

  PERFORM private.ge_verrouiller('classe', p_classe);
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = p_classe;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('regler_classe', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'classe'), 'classe', p_classe);
  END IF;
  IF v_g.ended_at IS NOT NULL THEN
    RETURN private.ge_refuser('regler_classe', v_o, 'etat_incompatible', pg_catalog.jsonb_build_object('etat', 'fermee'), 'classe', p_classe);
  END IF;
  v_genre_actuel := CASE WHEN v_g.mixte THEN 'mixte' ELSE v_g.genre_public END;

  IF v_c ? 'nom' THEN
    v_nom := nullif(pg_catalog.btrim(v_c ->> 'nom'), '');
    IF v_nom IS NULL THEN
      RETURN private.ge_refuser('regler_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'nom'), 'classe', p_classe);
    END IF;
    v_ch_nom := v_nom IS DISTINCT FROM v_g.libelle;
  END IF;
  IF v_c ? 'capacite' THEN
    IF (v_c ->> 'capacite') IS NULL OR (v_c ->> 'capacite') !~ '^[0-9]{1,2}$' OR (v_c ->> 'capacite')::integer NOT BETWEEN 1 AND 6 THEN
      RETURN private.ge_refuser('regler_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'capacite'), 'classe', p_classe);
    END IF;
    v_cap := (v_c ->> 'capacite')::integer;
    IF v_g.niveau IS NOT NULL AND v_g.niveau = ANY (private.cl_niveaux_debutants())
       AND v_cap <> public.app_config_int('groupe.capacite_debutant', 4) THEN
      RETURN private.ge_refuser('regler_classe', v_o, 'capacite_debutant',
               pg_catalog.jsonb_build_object('capacite', public.app_config_int('groupe.capacite_debutant', 4)), 'classe', p_classe);
    END IF;
    v_ch_cap := v_cap <> v_g.seuil_max;
  END IF;
  IF v_c ? 'langue' THEN
    v_langue := v_c ->> 'langue';
    IF v_langue IS NULL OR NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = v_langue AND l.actif) THEN
      RETURN private.ge_refuser('regler_classe', v_o, 'langue_inconnue', pg_catalog.jsonb_build_object('champ', 'langue'), 'classe', p_classe);
    END IF;
    v_ch_langue := v_langue IS DISTINCT FROM v_g.langue_code;
  END IF;
  IF v_c ? 'genre' THEN
    v_genre := v_c ->> 'genre';
    IF coalesce(v_genre, '') NOT IN ('hommes', 'femmes', 'mixte') THEN
      RETURN private.ge_refuser('regler_classe', v_o, 'genre_invalide', pg_catalog.jsonb_build_object('champ', 'genre'), 'classe', p_classe);
    END IF;
    v_ch_genre := v_genre IS DISTINCT FROM v_genre_actuel;
  END IF;

  IF NOT (v_ch_nom OR v_ch_cap OR v_ch_langue OR v_ch_genre) THEN
    RETURN private.ge_reponse(true, 'deja_fait', '{}'::pg_catalog.jsonb,
             pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(p_classe)));
  END IF;

  v_avant := pg_catalog.jsonb_build_object('nom', v_g.libelle, 'capacite', v_g.seuil_max, 'langue', v_g.langue_code, 'genre', v_genre_actuel);
  BEGIN
    IF v_ch_nom OR v_ch_cap THEN
      PERFORM public.modifier_groupe(p_classe, coalesce(v_nom, v_g.libelle), coalesce(v_cap, v_g.seuil_max)::smallint,
                                     v_g.weekday, v_g.hour_local, NULL::text, NULL::smallint);
    END IF;
    IF v_ch_genre THEN
      PERFORM public.regler_genre_classe_admin(p_classe, v_genre, p_motif);
    END IF;
    IF v_ch_langue THEN
      UPDATE public.groupes SET langue_code = v_langue WHERE id = p_classe;
      IF v_g.teacher_id IS NOT NULL THEN
        PERFORM app_private.verifier_affectation_enseignant_base(p_classe, v_g.teacher_id, false);
      END IF;
    END IF;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_dt = PG_EXCEPTION_DETAIL;
    RETURN private.ge_refuser('regler_classe', v_o, private.cl_code_refus(v_msg),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg || coalesce(' : ' || v_dt, ''), 300), 'sqlstate', SQLSTATE), 'classe', p_classe);
  END;

  SELECT pg_catalog.jsonb_build_object('nom', g.libelle, 'capacite', g.seuil_max, 'langue', g.langue_code,
           'genre', CASE WHEN g.mixte THEN 'mixte' ELSE g.genre_public END) INTO v_apres
    FROM public.groupes g WHERE g.id = p_classe;
  RETURN private.ge_conclure('regler_classe', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(p_classe),
                                         'phase', private.cl_phase(p_classe, private.ge_jour())),
           'classe', p_classe, NULL, p_motif,
           pg_catalog.jsonb_build_object('avant', v_avant, 'apres', v_apres));
END;
$function$;

CREATE FUNCTION public.modifier_creneaux_classe(p_classe uuid, p_operations jsonb, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_g public.groupes;
  v_e record;
  v_op text;
  v_jour integer;
  v_heure integer;
  v_duree integer;
  v_nj integer;
  v_nh integer;
  v_nd integer;
  v_n integer;
  v_resultats jsonb := '[]'::pg_catalog.jsonb;
  v_msg text;
  v_dt text;
  v_creneaux jsonb;
BEGIN
  v_o := private.ge_ouvrir('modifier_creneaux_classe', p_cle,
           pg_catalog.jsonb_build_object('classe', p_classe, 'operations', p_operations), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF p_classe IS NULL THEN
    RETURN private.ge_refuser('modifier_creneaux_classe', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'p_classe'), 'classe', NULL);
  END IF;
  IF p_operations IS NULL OR pg_catalog.jsonb_typeof(p_operations) <> 'array'
     OR pg_catalog.jsonb_array_length(p_operations) NOT BETWEEN 1 AND 7
     OR EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(p_operations) e
                 WHERE pg_catalog.jsonb_typeof(e) <> 'object' OR coalesce(e ->> 'op', '') NOT IN ('ajouter', 'modifier', 'retirer')
                    OR coalesce(e ->> 'jour', '') !~ '^[1-7]$' OR coalesce(e ->> 'heure', '') !~ '^([0-9]|1[0-9]|2[0-3])$'
                    OR (e ->> 'duree') !~ '^[0-9]{2,3}$' AND (e ->> 'duree') IS NOT NULL
                    OR (e ->> 'nouveau_jour') !~ '^[1-7]$' AND (e ->> 'nouveau_jour') IS NOT NULL
                    OR (e ->> 'nouvelle_heure') !~ '^([0-9]|1[0-9]|2[0-3])$' AND (e ->> 'nouvelle_heure') IS NOT NULL
                    OR (e ->> 'nouvelle_duree') !~ '^[0-9]{2,3}$' AND (e ->> 'nouvelle_duree') IS NOT NULL) THEN
    RETURN private.ge_refuser('modifier_creneaux_classe', v_o, 'creneaux_invalides',
             pg_catalog.jsonb_build_object('champ', 'p_operations'), 'classe', p_classe);
  END IF;

  PERFORM private.ge_verrouiller('classe', p_classe);
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = p_classe;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('modifier_creneaux_classe', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'classe'), 'classe', p_classe);
  END IF;
  IF v_g.ended_at IS NOT NULL THEN
    RETURN private.ge_refuser('modifier_creneaux_classe', v_o, 'etat_incompatible', pg_catalog.jsonb_build_object('etat', 'fermee'), 'classe', p_classe);
  END IF;

  BEGIN
    FOR v_e IN SELECT e.v AS op, e.n AS rang FROM pg_catalog.jsonb_array_elements(p_operations) WITH ORDINALITY AS e(v, n) ORDER BY e.n LOOP
      v_op := v_e.op ->> 'op';
      v_jour := (v_e.op ->> 'jour')::integer;
      v_heure := (v_e.op ->> 'heure')::integer;
      IF v_op = 'ajouter' THEN
        v_duree := (v_e.op ->> 'duree')::integer;
        v_n := public.ajouter_creneau_classe_admin(p_classe, v_jour, v_heure, v_duree);
      ELSIF v_op = 'modifier' THEN
        v_nj := coalesce((v_e.op ->> 'nouveau_jour')::integer, v_jour);
        v_nh := coalesce((v_e.op ->> 'nouvelle_heure')::integer, v_heure);
        v_nd := (v_e.op ->> 'nouvelle_duree')::integer;
        v_n := public.modifier_creneau_classe_admin(p_classe, v_jour, v_heure, v_nj, v_nh, v_nd, p_motif);
      ELSE
        v_n := public.retirer_creneau_classe_admin(p_classe, v_jour, v_heure, p_motif);
      END IF;
      v_resultats := v_resultats || pg_catalog.jsonb_build_array(
        pg_catalog.jsonb_build_object('rang', v_e.rang, 'op', v_op, 'seances', v_n));
    END LOOP;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE IN ('42501', '40001', '40P01', '55P03', '57014') THEN
      RAISE;
    END IF;
    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_dt = PG_EXCEPTION_DETAIL;
    RETURN private.ge_refuser('modifier_creneaux_classe', v_o, private.cl_code_refus(v_msg),
             pg_catalog.jsonb_build_object('detail', pg_catalog.left(v_msg || coalesce(' : ' || v_dt, ''), 300), 'sqlstate', SQLSTATE, 'rang', pg_catalog.jsonb_array_length(v_resultats) + 1),
             'classe', p_classe);
  END;

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', c.weekday, 'heure', c.hour_local, 'duree', c.duree_minutes)
                                       ORDER BY c.weekday, c.hour_local), '[]'::pg_catalog.jsonb) INTO v_creneaux
    FROM public.groupe_creneaux c WHERE c.groupe_id = p_classe;
  RETURN private.ge_conclure('modifier_creneaux_classe', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
           pg_catalog.jsonb_build_object('classe', private.ge_pl_classe_json(p_classe), 'creneaux', v_creneaux,
                                         'resultats', v_resultats),
           'classe', p_classe, NULL, p_motif,
           pg_catalog.jsonb_build_object('operations', p_operations, 'resultats', v_resultats, 'creneaux', v_creneaux));
END;
$function$;

DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.regler_classe(uuid,jsonb,text,uuid)'::pg_catalog.regprocedure,
    'public.modifier_creneaux_classe(uuid,jsonb,text,uuid)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END
$droits$;
COMMENT ON FUNCTION public.regler_classe(uuid, jsonb, text, uuid) IS
  'CL-S3: guard_type=CAPACITE:classes.gerer; enveloppe modifier_groupe et regler_genre_classe_admin; date=2026-11-30.';
COMMENT ON FUNCTION public.modifier_creneaux_classe(uuid, jsonb, text, uuid) IS
  'CL-S3: guard_type=CAPACITE:classes.gerer; enveloppe ajouter, modifier et retirer_creneau_classe_admin; date=2026-11-30.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.regler_classe(uuid,jsonb,text,uuid)'::pg_catalog.regprocedure,
    'public.modifier_creneaux_classe(uuid,jsonb,text,uuid)'::pg_catalog.regprocedure] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef AND p.provolatile = 'v'
                      AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres' AND p.proconfig @> ARRAY['search_path=""'])
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'CL-S3 (3/4) postflight : % : attributs ou droits', v_f;
    END IF;
  END LOOP;
END
$postflight$;
