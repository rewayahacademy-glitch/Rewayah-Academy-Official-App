\set ON_ERROR_STOP 1
\set QUIET 1
\pset format unaligned
\pset tuples_only on
\pset fieldsep ' | '
GRANT USAGE ON SCHEMA private TO authenticated;
GRANT SELECT ON private.avant_mes_seances_v, private.avant_presence_seance_v TO authenticated;
CREATE TEMP TABLE r (qui text, vue text, lignes bigint, en_moins bigint, en_plus bigint);
GRANT INSERT ON r TO authenticated;
DO $$
DECLARE q record; v text; c text;
BEGIN
  FOR q IN
    SELECT p.immutable_id AS nom, p.id AS uid, p.role::text AS role, p.household_id AS foyer, 'aal2' AS aal, NULL::text AS agent FROM public.profiles p WHERE p.immutable_id LIKE 'ES-%' AND (p.immutable_id NOT LIKE 'ES-ELV-%' OR p.immutable_id ~ 'ES-ELV-([1-9]|1[0-3])-[12]$')
    UNION ALL SELECT 'direction sans seconde etape', '5e500000-0000-4000-8000-0000000000a1', 'admin', NULL, 'aal1', NULL
    UNION ALL SELECT 'controleur sans seconde etape', '5e500000-0000-4000-8000-0000000000a2', 'controller', NULL, 'aal1', NULL
    UNION ALL SELECT 'tuteur sans foyer', '5e500000-0000-4000-8000-0000000000d1', 'guardian', NULL, 'aal2', NULL
    UNION ALL SELECT 'compte sans role', '5e500000-0000-4000-8000-0000000000d1', NULL, '5e500000-0000-4000-8000-0000000000f1', 'aal2', NULL
    UNION ALL SELECT 'personne', NULL, 'guardian', '5e500000-0000-4000-8000-0000000000f1', 'aal2', NULL
    UNION ALL SELECT 'eleve, foyer d un autre', '5e500000-0000-4000-8000-0000000000e1', 'student', '5e500000-0000-4000-8000-0000000000f7', 'aal2', NULL
    UNION ALL SELECT 'enseignant qui se dit tuteur', (SELECT ens FROM private.c WHERE n = 1), 'guardian', '5e500000-0000-4000-8000-0000000000f1', 'aal2', NULL
    UNION ALL SELECT 'associe', '5e500000-0000-4000-8000-0000000000a4', 'associe', NULL, 'aal2', NULL
    UNION ALL SELECT 'agent, identite masquee', '5e500000-0000-4000-8000-0000000000d1', 'guardian', '5e500000-0000-4000-8000-0000000000f1', 'aal2', '5e500000-0000-4000-8000-000000000a99'
  LOOP
    c := json_build_object('sub', q.uid, 'role', 'authenticated', 'aal', q.aal, 'session_id', '5e500000-0000-4000-8000-000000000000',
           'app_metadata', json_strip_nulls(json_build_object('role', q.role, 'household_id', q.foyer, 'agent_token_id', q.agent)))::text;
    PERFORM set_config('request.jwt.claim.sub', coalesce(q.uid::text, ''), true), set_config('test.uid', coalesce(q.uid::text, ''), true),
            set_config('request.jwt.claims', c, true), set_config('test.jwt', c, true);
    SET LOCAL ROLE authenticated;
    FOREACH v IN ARRAY ARRAY['mes_seances_v', 'presence_seance_v'] LOOP
      BEGIN
        EXECUTE format('INSERT INTO r WITH a AS MATERIALIZED (SELECT * FROM private.avant_%1$s), n AS MATERIALIZED (SELECT * FROM public.%1$s)
                        SELECT %2$L, %1$L, (SELECT count(*) FROM a), (SELECT count(*) FROM (TABLE a EXCEPT ALL TABLE n) x), (SELECT count(*) FROM (TABLE n EXCEPT ALL TABLE a) x)', v, q.nom);
      EXCEPTION WHEN OTHERS THEN
        INSERT INTO r VALUES (q.nom, v || ' : ' || SQLERRM, -1, -1, -1);
      END;
    END LOOP;
    RESET ROLE;
  END LOOP;
END $$;
SELECT vue, count(*) || ' comptes', sum(lignes) || ' lignes comparees', 'en moins ' || sum(en_moins), 'en plus ' || sum(en_plus) FROM r GROUP BY vue ORDER BY vue;
SELECT qui, string_agg(replace(vue, '_v', '') || ' ' || lignes, ', ' ORDER BY vue) FROM r WHERE qui !~ 'ES-(ELV|ENS)' OR qui ~ 'ES-ELV-(1|4|5|6|7|11)-1$' OR qui ~ 'ES-ENS-(8|9|12)$' GROUP BY qui ORDER BY qui;
