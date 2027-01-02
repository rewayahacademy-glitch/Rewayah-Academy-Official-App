-- Mesure : 50 cours en meme temps, 250 eleves, 4 entrees et sorties par personne. Base jetable, avant et apres
-- 20261227100400 a 100430. Ce n'est pas un essai : il affiche des durees. psql -f supabase/tests/mesure_cours_en_ce_moment.sql
BEGIN;
\ir _cours_en_ce_moment_fixtures.sql
SET LOCAL jit TO off; -- pour semer seulement : la mesure se fait au reglage de la base
SELECT pg_temp.semer(50, 5);
SELECT pg_temp.ev(c, k, e, k * 0.1 + m) FROM generate_series(1, 50) c, generate_series(0, 5) k,
  (VALUES ('joined', 0), ('left', 3), ('joined', 4), ('left', 14), ('joined', 15)) v(e, m);
ANALYZE;
SET LOCAL jit TO DEFAULT;
DO $$
DECLARE a timestamptz; i integer; n integer; t numeric[]; l numeric[] := '{}';
BEGIN
  PERFORM pg_temp.qui(pg_temp.d(), 'admin');
  FOR i IN 1..4 LOOP
    a := clock_timestamp(); n := jsonb_array_length(public.cours_en_direct());
    l := l || round(extract(epoch FROM clock_timestamp() - a) * 1000, 1);
  END LOOP;
  RAISE NOTICE 'MESURE tous les cours (%) : premiere lecture % ms, mediane % ms', n, l[1],
    (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY x) FROM unnest(l[2:]) x);
  l := '{}';
  FOR i IN 1..50 LOOP
    a := clock_timestamp(); PERFORM public.cours_en_direct(NULL, pg_temp.s(i));
    l := l || round(extract(epoch FROM clock_timestamp() - a) * 1000, 1);
  END LOOP;
  RAISE NOTICE 'MESURE un seul cours : mediane % ms, la plus longue % ms', (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY x) FROM unnest(l) x), (SELECT max(x) FROM unnest(l) x);
  l := '{}';
  FOR i IN 1..12 LOOP
    a := clock_timestamp(); PERFORM public.lister_classes('toutes', NULL, '{}', 'nom', NULL, 100);
    l := l || round(extract(epoch FROM clock_timestamp() - a) * 1000, 1);
  END LOOP;
  RAISE NOTICE 'MESURE lister_classes : mediane % ms', (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY x) FROM unnest(l) x);
  SET CONSTRAINTS ALL IMMEDIATE;
  a := clock_timestamp();
  FOR i IN 1..1000 LOOP PERFORM pg_temp.ev(1 + i % 50, i % 6, CASE WHEN i % 2 = 0 THEN 'left' ELSE 'joined' END, 16 + i * 0.001); END LOOP;
  RAISE NOTICE 'MESURE une entree ou sortie ecrite : % ms', round(extract(epoch FROM clock_timestamp() - a) * 1000 / 1000, 3);
END $$;
ROLLBACK;
