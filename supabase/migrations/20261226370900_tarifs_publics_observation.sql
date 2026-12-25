-- La regle des visites d'un parent, lue par le site public (pilote, 24/12/2026).
-- tarifs_publics() rend une cle de plus, "observation", a cote de "individuel" : combien de visites par seance, combien de
-- secondes par visite, combien de secondes par seance. Les trois nombres viennent des reglages observation.* ; aucune
-- valeur de repli n'est ecrite ici. La cle vaut null quand l'observation est fermee ou qu'un nombre manque : le site
-- n'ecrit alors aucun nombre. Le reste de la reponse, les droits et le proprietaire ne changent pas.

DO $avant$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = pg_catalog.to_regprocedure('public.tarifs_publics()')
                    AND (pg_catalog.md5(p.prosrc) = 'c0f648cd9f380f31687b823d031fdaca'
                         OR p.prosrc LIKE '%private.pub_observation()%')) THEN
    RAISE EXCEPTION 'tarifs publics : la fonction n''est pas celle attendue, rien n''est installe';
  END IF;
END
$avant$;

CREATE OR REPLACE FUNCTION private.pub_observation()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- Un reglage qui n'est pas un nombre se lit null, jamais une valeur supposee.
  SELECT CASE
           WHEN r.ouverte AND r.visites IS NOT NULL AND r.total IS NOT NULL
           THEN pg_catalog.jsonb_build_object(
             'visitesParSeance', r.visites,
             'secondesParVisite', r.par_visite,
             'secondesParSeance', r.total)
         END
    FROM (SELECT
            -- Les deux interrupteurs, avec la meme lecture que l'entree d'un parent (politique_observation_effective).
            coalesce(pg_catalog.bool_and(c.value = 'true'::jsonb)
                       FILTER (WHERE c.key = 'observation.activee'), true)
              AND coalesce(pg_catalog.bool_and(c.value = 'true'::jsonb)
                       FILTER (WHERE c.key = 'observation.ouverture_parents'), false) AS ouverte,
            pg_catalog.max(CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'number' THEN (c.value #>> '{}')::numeric::integer END)
              FILTER (WHERE c.key = 'observation.max_visits_per_session') AS visites,
            pg_catalog.max(CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'number' THEN (c.value #>> '{}')::numeric::integer END)
              FILTER (WHERE c.key = 'observation.max_seconds_per_visit') AS par_visite,
            pg_catalog.max(CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'number' THEN (c.value #>> '{}')::numeric::integer END)
              FILTER (WHERE c.key = 'observation.max_total_seconds') AS total
            FROM public.app_config c
           WHERE c.key IN ('observation.activee', 'observation.ouverture_parents', 'observation.max_visits_per_session',
                           'observation.max_seconds_per_visit', 'observation.max_total_seconds')) r;
$function$;
REVOKE ALL ON FUNCTION private.pub_observation() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.tarifs_publics()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_jour date := private.fac_aujourdhui();
  v_courante public.politiques_commerciales := private.fac_politique_au(v_jour);
  v_suivante public.politiques_commerciales;
BEGIN
  -- Fonction volontairement publique : elle ne lit aucune donnee de personne,
  -- seulement la politique deja publiee.
  IF v_courante.version IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('courante', NULL, 'suivante', NULL);
  END IF;
  SELECT p.* INTO v_suivante FROM public.politiques_commerciales p
   WHERE p.date_effet > v_jour ORDER BY p.date_effet ASC LIMIT 1;
  RETURN pg_catalog.jsonb_build_object(
    'courante', private.pub_tarifs_politique(v_courante),
    'suivante', CASE WHEN v_suivante.version IS NULL THEN NULL
                     ELSE private.pub_tarifs_politique(v_suivante) END,
    -- Le cours individuel (23/12/2026), dans la devise de la politique en vigueur, hors taxes.
    'individuel', private.offre_individuelle(),
    -- Les visites d'un parent (24/12/2026) ; null quand l'observation est fermee.
    'observation', private.pub_observation());
END;
$function$;

-- L'empreinte ecrite dans le commentaire de la fonction (F86) suit la fonction.
DO $emp$
DECLARE
  v_f oid := 'public.tarifs_publics()'::pg_catalog.regprocedure;
  v_c text := pg_catalog.obj_description(v_f, 'pg_proc');
BEGIN
  IF v_c ~ 'md5_functiondef=[0-9a-f]{32};' THEN
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION public.tarifs_publics() IS %L',
      pg_catalog.regexp_replace(v_c, 'md5_functiondef=[0-9a-f]{32};',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_f)) || ';'));
  END IF;
END
$emp$;
