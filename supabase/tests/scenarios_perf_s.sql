-- PERF-S (29/11/2026) : scenario d'acceptation des migrations 20261210199500 (messagerie), 20261210199600 (listes),
-- 20261210199700 (moteurs). A rejouer apres stub_auth.sql et toutes les migrations ; charge les donnees FICTIVES
-- de fixtures/perf_s_volume.sql, puis annule tout (ROLLBACK).
-- La preuve « memes reponses qu'avant » sur toutes les fonctions retouchees est la comparaison avant / apres de
-- supabase/tests/perf/perf_s_avant_apres.sh ; ce scenario garde, sans l'ancienne version, ce qui peut se verifier
-- contre une reference ecrite ici :
--   1. com_non_lus_par_objet (une requete) = l'ancien calcul (com_fil_non_lus fil par fil), pour cinq personnes ;
--   2. com_lister_fils_resume, page apres page = com_lister_fils, chaque fil reduit a son dernier message ;
--   3. ge_signal_actif(eleve, code) = (code dans ge_signaux(eleve)), pour tous les eleves et tous les codes ;
--   4. les droits : la lecture nouvelle a authenticated seul ; l'aide nouvelle a personne.
\set ON_ERROR_STOP on
BEGIN;
\ir fixtures/perf_s_volume.sql

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  v := json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal2',
                         'app_metadata', json_build_object('role', p_role))::text;
  PERFORM set_config('request.jwt.claims', v, true);
  PERFORM set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM set_config('test.uid', p_id::text, true);
  PERFORM set_config('test.jwt', v, true);
END $$;

DO $s$
DECLARE
  q record;
  moi record;
  v_ref jsonb;
  v_nouveau jsonb;
  v_pages jsonb;
  v_page jsonb;
  v_der jsonb;
  v_n integer;
BEGIN
  FOR q IN SELECT * FROM (VALUES
      ('af000000-0000-4000-8000-0000000000d2'::uuid, 'admin', 'd2'),
      ('a1000000-0000-4000-8000-000000000005'::uuid, 'teacher', 'ens5'),
      ('a1000000-0000-4000-8000-000000001502'::uuid, 'teacher', 'cand1502'),
      ('a4000000-0000-4000-8000-000000000007'::uuid, 'guardian', 'tut7'),
      ('a4000000-0000-4000-8000-000000000008'::uuid, 'guardian', 'tut8')) t(id, role, label) LOOP
    PERFORM pg_temp.qui(q.id, q.role);
    SELECT * INTO moi FROM private.com_appelant_msg();

    -- 1. La reference : le corps de com_non_lus_par_objet avant PERF-S.
    SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'fil', x.id, 'type', x.type_objet, 'objet', x.objet_id, 'non_lus', x.n)
             ORDER BY x.activite DESC, x.id DESC), '[]'::jsonb)
      INTO v_ref
    FROM (
      SELECT f.id, f.type_objet, f.objet_id, coalesce(f.dernier_message_le, f.cree_le) AS activite,
             private.com_fil_non_lus(f.id, moi.id, moi.role, moi.foyer) AS n
      FROM public.com_fils f
      WHERE private.com_est_partie(moi.id, moi.role, moi.foyer, f.type_objet, f.partie_a_nature, f.partie_a_id)
         OR private.com_est_partie(moi.id, moi.role, moi.foyer, f.type_objet, f.partie_b_nature, f.partie_b_id)
      OFFSET 0
    ) x
    WHERE x.n > 0;
    v_nouveau := public.com_non_lus_par_objet();
    IF v_nouveau IS DISTINCT FROM v_ref THEN
      RAISE EXCEPTION 'PERF-S ROUGE 1 (%) : com_non_lus_par_objet differe de l''ancien calcul', q.label;
    END IF;
    IF q.label = 'd2' AND pg_catalog.jsonb_array_length(v_ref) < 100 THEN
      RAISE EXCEPTION 'PERF-S ROUGE 1 (d2) : jeu trop maigre (% fils non lus)', pg_catalog.jsonb_array_length(v_ref);
    END IF;

    -- 2. Les pages du resume, mises bout a bout.
    SELECT coalesce(pg_catalog.jsonb_agg(f.x || pg_catalog.jsonb_build_object('messages',
             CASE WHEN pg_catalog.jsonb_array_length(f.x -> 'messages') > 0
                  THEN pg_catalog.jsonb_build_array(f.x -> 'messages' -> -1) ELSE '[]'::jsonb END) ORDER BY f.o), '[]'::jsonb)
      INTO v_ref
      FROM pg_catalog.jsonb_array_elements(public.com_lister_fils()) WITH ORDINALITY f(x, o);
    v_pages := '[]'::jsonb;
    v_page := public.com_lister_fils_resume(200);
    v_n := 0;
    WHILE pg_catalog.jsonb_array_length(v_page) > 0 LOOP
      v_pages := v_pages || v_page;
      v_der := v_page -> -1;
      v_n := v_n + 1;
      EXIT WHEN v_n > 100;
      v_page := public.com_lister_fils_resume(200,
        coalesce((v_der ->> 'dernier_message_le')::timestamptz, (v_der ->> 'cree_le')::timestamptz),
        (v_der ->> 'id')::uuid);
    END LOOP;
    IF v_pages IS DISTINCT FROM v_ref THEN
      RAISE EXCEPTION 'PERF-S ROUGE 2 (%) : les pages du resume different de com_lister_fils (% contre % fils)',
        q.label, pg_catalog.jsonb_array_length(v_pages), pg_catalog.jsonb_array_length(v_ref);
    END IF;
  END LOOP;
  RAISE NOTICE 'PERF-S VERT 1 et 2 : non-lus et resume par pages identiques aux references';
END
$s$;

-- 3. Un signal = sa presence dans la liste des six.
DO $s$
DECLARE v_ecarts integer;
BEGIN
  SELECT pg_catalog.count(*) INTO v_ecarts
    FROM public.profiles p
    CROSS JOIN (VALUES ('paiement_retard'), ('photo_manquante'), ('dossier_incomplet'), ('signalement_ouvert'),
                       ('demande_famille'), ('depart_prevu'), ('absences_repetees'), ('acces_echu')) c(code)
   WHERE p.role = 'student'
     AND private.ge_signal_actif(p.id, c.code) IS DISTINCT FROM (c.code = ANY (private.ge_signaux(p.id)));
  IF v_ecarts > 0 THEN
    RAISE EXCEPTION 'PERF-S ROUGE 3 : % ecarts entre ge_signal_actif et ge_signaux', v_ecarts;
  END IF;
  RAISE NOTICE 'PERF-S VERT 3 : ge_signal_actif et ge_signaux concordent';
END
$s$;

-- 4. Les droits.
DO $s$
BEGIN
  IF NOT has_function_privilege('authenticated', 'public.com_lister_fils_resume(integer,timestamp with time zone,uuid)', 'EXECUTE')
     OR has_function_privilege('anon', 'public.com_lister_fils_resume(integer,timestamp with time zone,uuid)', 'EXECUTE')
     OR has_function_privilege('service_role', 'public.com_lister_fils_resume(integer,timestamp with time zone,uuid)', 'EXECUTE')
     OR has_function_privilege('agent_ro', 'public.com_lister_fils_resume(integer,timestamp with time zone,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'PERF-S ROUGE 4 : droits de com_lister_fils_resume';
  END IF;
  IF has_function_privilege('authenticated', 'private.ge_signal_actif(uuid,text)', 'EXECUTE')
     OR has_function_privilege('anon', 'private.ge_signal_actif(uuid,text)', 'EXECUTE')
     OR has_function_privilege('service_role', 'private.ge_signal_actif(uuid,text)', 'EXECUTE')
     OR has_function_privilege('agent_ro', 'private.ge_signal_actif(uuid,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'PERF-S ROUGE 4 : droits de ge_signal_actif';
  END IF;
  RAISE NOTICE 'PERF-S VERT 4 : droits';
END
$s$;

-- 5. Un appelant sans compte valide est refuse par la lecture nouvelle, comme par com_lister_fils.
SELECT pg_temp.qui('00000000-0000-4000-8000-00000000dead', 'admin');
DO $s$
BEGIN
  BEGIN
    PERFORM public.com_lister_fils_resume(10);
    RAISE EXCEPTION 'PERF-S ROUGE 5 : un inconnu lit le resume';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PERF-S VERT 5 : inconnu refuse';
  END;
END
$s$;
ROLLBACK;
