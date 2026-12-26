-- À passer avant la migration : les deux vues telles qu'elles sont, sous un autre nom.
DO $photo$
DECLARE v text;
BEGIN
  FOREACH v IN ARRAY ARRAY['mes_seances_v', 'presence_seance_v'] LOOP
    EXECUTE format('CREATE VIEW private.avant_%1$s WITH (security_barrier = true) AS %2$s',
                   v, pg_catalog.pg_get_viewdef(('public.' || v)::pg_catalog.regclass));
  END LOOP;
END
$photo$;
