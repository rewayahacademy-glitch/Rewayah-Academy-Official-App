-- FINITIONS2 (14/12/2026) : scenarios de la migration 20261214700000 (la portee de `famille_manques`).
--  P1. Un enfant, un tuteur actif : la notification va au tuteur, portee « foyer », destination l'accueil de la famille
--      (`/tuteur`) ; l'enfant n'est pas prevenu.
--  P2. Un eleve adulte autonome, sans tuteur : c'est lui qui est prevenu, portee « soi » (le client lui parle a la
--      deuxieme personne), destination son accueil (`/eleve`, comme ses autres notifications) ; aucun courriel.
--  P3. Un eleve adulte autonome dont le foyer a un tuteur actif : le tuteur est prevenu (portee « foyer », `/tuteur`),
--      l'adulte ne l'est pas (meme regle que private.ge_notifier_famille).
--  P4. Un eleve adulte dont le seul tuteur n'est plus actif : l'adulte est prevenu, portee « soi », `/eleve`.
--  P5. Une seule fonction remplacee : relancer_famille_manques porte la portee ; ge_notifier_famille garde son corps ;
--      droits reposes (proprietaire postgres, search_path vide, authenticated seul, ni anon ni PUBLIC).
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Chaque cas est une sous-transaction
-- annulee. Aucun nom reel.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- ===== P1 : un enfant, un tuteur actif
DO $cas$ DECLARE f uuid; t uuid; e uuid; r jsonb; nt record; n integer; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  e := pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, false);
  r := public.relancer_famille_manques(e, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 1, 'P1 : geste ' || r::text);
  SELECT * INTO nt FROM public.notifications WHERE destinataire = t AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(nt.params ->> 'portee' = 'foyer' AND nt.destination = '/tuteur'
    AND nt.params ->> 'prenom' = 'Enfant' AND nt.params -> 'manques' = '["photo", "dossier"]'::jsonb,
    'P1 : notification du tuteur ' || pg_catalog.row_to_json(nt)::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = e;
  PERFORM pg_temp.verifier(n = 0, 'P1 : l''enfant n''est pas prevenu ' || n);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P2 : un eleve adulte seul est prevenu lui-meme
DO $cas$ DECLARE a uuid; r jsonb; nt record; n integer; BEGIN
  PERFORM pg_temp.admin();
  a := pg_temp.adulte();
  r := public.relancer_famille_manques(a, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 1, 'P2 : geste ' || r::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = a AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(n = 1, 'P2 : une notification ' || n);
  SELECT * INTO nt FROM public.notifications WHERE destinataire = a AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(nt.params ->> 'portee' = 'soi' AND nt.destination = '/eleve'
    AND nt.params ->> 'prenom' = 'Adulte' AND nt.params -> 'manques' = '["dossier"]'::jsonb,
    'P2 : notification de l''adulte ' || pg_catalog.row_to_json(nt)::text);
  PERFORM pg_temp.verifier(NOT private.notification_avec_courriel('famille_manques', 'soi')
    AND NOT private.notification_avec_courriel('famille_manques', 'foyer'), 'P2 : aucun courriel, quelle que soit la portee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P3 : un eleve adulte dont le foyer a un tuteur actif
DO $cas$ DECLARE a uuid; t uuid; f uuid; r jsonb; nt record; n integer; BEGIN
  PERFORM pg_temp.admin();
  a := pg_temp.adulte();
  SELECT p.household_id INTO f FROM public.profiles p WHERE p.id = a;
  t := pg_temp.mk_tuteur(f);
  r := public.relancer_famille_manques(a, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 1, 'P3 : geste ' || r::text);
  SELECT * INTO nt FROM public.notifications WHERE destinataire = t AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(nt.params ->> 'portee' = 'foyer' AND nt.destination = '/tuteur',
    'P3 : notification du tuteur ' || pg_catalog.row_to_json(nt)::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = a AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(n = 0, 'P3 : l''adulte n''est pas prevenu ' || n);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P4 : le seul tuteur n'est plus actif : l'adulte est prevenu lui-meme
DO $cas$ DECLARE a uuid; t uuid; f uuid; r jsonb; nt record; n integer; BEGIN
  PERFORM pg_temp.admin();
  a := pg_temp.adulte();
  SELECT p.household_id INTO f FROM public.profiles p WHERE p.id = a;
  t := pg_temp.mk_tuteur(f);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET access_until = pg_catalog.now() - interval '1 day' WHERE id = t;
  PERFORM set_config('session_replication_role', 'origin', true);
  r := public.relancer_famille_manques(a, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 1, 'P4 : geste ' || r::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = t AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(n = 0, 'P4 : le tuteur expire n''est pas prevenu ' || n);
  SELECT * INTO nt FROM public.notifications WHERE destinataire = a AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(nt.params ->> 'portee' = 'soi' AND nt.destination = '/eleve',
    'P4 : notification de l''adulte ' || pg_catalog.row_to_json(nt)::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P5 : une seule fonction remplacee, droits reposes
DO $cas$ DECLARE p record; BEGIN
  SELECT pr.prosrc, pr.proowner::regrole::text AS owner, pr.proconfig, pr.prosecdef, pr.proacl::text AS acl,
         EXISTS (SELECT 1 FROM pg_catalog.aclexplode(pr.proacl) x WHERE x.grantee = 0) AS public_x INTO p
    FROM pg_catalog.pg_proc pr WHERE pr.oid = 'public.relancer_famille_manques(uuid,uuid)'::pg_catalog.regprocedure;
  PERFORM pg_temp.verifier(pg_catalog.md5(p.prosrc) <> '65436ed7d771104ac141e57d56725436'
    AND pg_catalog.strpos(p.prosrc, '''portee''') > 0, 'P5 : corps remplace');
  PERFORM pg_temp.verifier(p.owner = 'postgres' AND p.prosecdef AND p.proconfig = ARRAY['search_path=""'],
    'P5 : proprietaire, definer, search_path ' || p.owner || ' ' || coalesce(p.proconfig::text, 'null'));
  PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('anon', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE')
    AND pg_catalog.has_function_privilege('authenticated', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE')
    AND NOT p.public_x, 'P5 : droits ' || coalesce(p.acl, 'null'));
  PERFORM pg_temp.verifier((SELECT pg_catalog.md5(g.prosrc) FROM pg_catalog.pg_proc g
    WHERE g.oid = 'private.ge_notifier_famille(uuid,text,jsonb,text,text)'::pg_catalog.regprocedure)
    = '9eec4cefacf2b039686b33ea83ae1f43', 'P5 : ge_notifier_famille intacte');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) OR (SELECT pg_catalog.count(*) FROM pg_temp.resultats) <> 5 THEN
    RAISE EXCEPTION 'FINITIONS2 ROUGE : des cas echouent';
  END IF;
END $verdict$;
