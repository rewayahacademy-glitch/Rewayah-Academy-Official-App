-- H9 BASE (17/12/2026) : la migration 20261217900100_h9_publication_realtime ne garde dans supabase_realtime que
-- les huit tables qu'un ecran ecoute (session_shared_content en sort), refuse toute autre liste, et se rejoue.
-- Sur une base ou la publication existe deja (pile locale), le scenario verifie la liste ; sur un Postgres nu
-- (CI), il cree la publication de production du 17/12/2026 (neuf tables) dans une transaction annulee, puis
-- rejoue la migration.
\set ON_ERROR_STOP on
BEGIN;

CREATE TEMP TABLE h9_publication_avant AS
SELECT EXISTS (SELECT 1 FROM pg_catalog.pg_publication p WHERE p.pubname = 'supabase_realtime') AS existait;

DO $creer$
BEGIN
  IF NOT (SELECT existait FROM h9_publication_avant) THEN
    CREATE PUBLICATION supabase_realtime FOR TABLE
      public.annotation_layer, public.com_signaux, public.demande_evenements, public.groupe_creneaux,
      public.groupe_membres, public.groupes, public.notifications, public.session_shared_content, public.sessions;
  END IF;
END
$creer$;

-- Une table ajoutee depuis (20261227100400) : elle sort pour rejouer la liste du 17/12, tout s'annule a la fin.
DO $plus_tard$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'cours_signaux') THEN
    ALTER PUBLICATION supabase_realtime DROP TABLE public.cours_signaux;
  END IF;
END
$plus_tard$;

-- La migration, puis son rejeu.
\ir ../migrations/20261217900100_h9_publication_realtime.sql
\ir ../migrations/20261217900100_h9_publication_realtime.sql

DO $verdict$
DECLARE
  v text[];
BEGIN
  SELECT pg_catalog.array_agg(t.tablename::text ORDER BY t.tablename::text) INTO v
    FROM pg_catalog.pg_publication_tables t WHERE t.pubname = 'supabase_realtime';
  IF v IS DISTINCT FROM ARRAY['annotation_layer', 'com_signaux', 'demande_evenements', 'groupe_creneaux',
                              'groupe_membres', 'groupes', 'notifications', 'sessions'] THEN
    RAISE EXCEPTION 'H9 ROUGE : publication %', v;
  END IF;
  -- La table sortie garde sa RLS et ses droits de lecture.
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'public.session_shared_content'::regclass) THEN
    RAISE EXCEPTION 'H9 ROUGE : session_shared_content sans RLS';
  END IF;
  RAISE NOTICE 'H9 OK : supabase_realtime = les huit tables ecoutees';
END
$verdict$;

-- Une liste inattendue arrete la migration sans rien changer.
ALTER PUBLICATION supabase_realtime ADD TABLE public.profiles;
SAVEPOINT avant_refus;
\set ON_ERROR_STOP off
\ir ../migrations/20261217900100_h9_publication_realtime.sql
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT avant_refus;
DO $refus$
BEGIN
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_publication_tables t WHERE t.pubname = 'supabase_realtime') <> 9 THEN
    RAISE EXCEPTION 'H9 ROUGE : une liste inattendue a ete modifiee';
  END IF;
  RAISE NOTICE 'H9 OK : une liste inattendue est refusee et laissee telle quelle';
END
$refus$;

ROLLBACK;
