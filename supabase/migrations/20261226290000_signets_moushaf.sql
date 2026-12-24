-- MOUSHAF-2312, seconde partie (directeur, 23/12/2026 : « améliorer ses fonctionnalités (table des sourates et son
-- comportement, les signets […]) » ; le pilote, 23/12 : « oui aux marque-pages sur tous les appareils »).
--
-- Ce qui existait : les signets du Moushaf restaient sur l'appareil. Changer de téléphone les perdait.
--
-- Ce que fait ce fichier :
--   * private.mushaf_signets : un signet par personne, page et verset. Un signet retiré garde sa ligne (`pose` faux) :
--     sinon un second appareil, qui l'a encore, le ferait revenir ;
--   * public.signets_mushaf(jsonb) : reçoit les gestes de l'appareil, rend tous les signets de la personne. Le geste le
--     plus récent gagne. Une liste vide ne fait que lire : ouvrir le Moushaf n'écrit rien ;
--   * public.mes_donnees_export() : les signets s'ajoutent à la copie que chacun peut demander.
--
-- QUI VOIT QUOI : la personne seule. Ni son enseignant, ni la direction : la table n'a aucun droit ouvert, et la
-- fonction ne prend pas d'identifiant, elle lit le compte connecté. Seule la copie des données d'un tuteur porte ceux de
-- son foyer, dans le même périmètre que la position de lecture.
--
-- À L'INSTALLATION, aucune donnée ne change. Aucun mot d'effacement SQL. Aucun réglage nouveau : le nombre de signets
-- gardés se lit dans `mushaf.signets_max` s'il existe, sinon 50, la valeur que l'application emploie déjà.

CREATE TABLE IF NOT EXISTS private.mushaf_signets (
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  page smallint NOT NULL CHECK (page BETWEEN 1 AND 604),
  -- « 2:255 », ou vide pour la page entière.
  verset text NOT NULL DEFAULT '' CHECK (verset ~ '^([0-9]{1,3}:[0-9]{1,3})?$'),
  pose boolean NOT NULL,
  modifie_le timestamptz NOT NULL,
  PRIMARY KEY (profile_id, page, verset)
);
COMMENT ON TABLE private.mushaf_signets IS
  'MOUSHAF-2312 : les signets du Moushaf, lus et écrits par public.signets_mushaf seulement. `pose` faux : retiré, gardé pour les autres appareils.';
ALTER TABLE private.mushaf_signets ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.mushaf_signets FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.signets_mushaf(p_gestes jsonb DEFAULT '[]'::jsonb)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_moi uuid := public.app_user_id();
  v_max integer := greatest(1, least(public.app_config_int('mushaf.signets_max', 50), 500));
BEGIN
  IF v_moi IS NULL OR NOT public.app_account_valid() THEN
    RAISE EXCEPTION 'non autorise' USING ERRCODE = '42501';
  END IF;
  IF p_gestes IS NULL OR pg_catalog.jsonb_typeof(p_gestes) <> 'array' OR pg_catalog.jsonb_array_length(p_gestes) > 200 THEN
    RAISE EXCEPTION 'gestes illisibles' USING ERRCODE = '22023';
  END IF;

  IF pg_catalog.jsonb_array_length(p_gestes) > 0 THEN
    -- Un verset qui n'existe pas ne se garde pas ; une date du futur est ramenée à maintenant.
    INSERT INTO private.mushaf_signets AS s (profile_id, page, verset, pose, modifie_le)
    SELECT DISTINCT ON (g.page, coalesce(g.verset, ''))
           v_moi, g.page, coalesce(g.verset, ''), g.pose, least(g.le, pg_catalog.now())
      FROM pg_catalog.jsonb_to_recordset(p_gestes) AS g(page smallint, verset text, pose boolean, le timestamptz)
     WHERE g.page BETWEEN 1 AND 604 AND g.pose IS NOT NULL AND g.le IS NOT NULL
       AND (coalesce(g.verset, '') = ''
            OR EXISTS (SELECT 1 FROM public.verset v
                        WHERE v.sourate_numero = CASE WHEN g.verset ~ '^[0-9]{1,3}:[0-9]{1,3}$'
                                                      THEN pg_catalog.split_part(g.verset, ':', 1)::integer END
                          AND v.numero = CASE WHEN g.verset ~ '^[0-9]{1,3}:[0-9]{1,3}$'
                                              THEN pg_catalog.split_part(g.verset, ':', 2)::integer END))
     ORDER BY g.page, coalesce(g.verset, ''), g.le DESC
    ON CONFLICT (profile_id, page, verset) DO UPDATE
       SET pose = excluded.pose, modifie_le = excluded.modifie_le
     WHERE excluded.modifie_le > s.modifie_le;

    -- Au-delà du nombre gardé, le plus ancien sort, comme sur l'appareil.
    UPDATE private.mushaf_signets s SET pose = false, modifie_le = pg_catalog.now()
     WHERE s.profile_id = v_moi AND s.pose
       AND (s.page, s.verset) IN (
         SELECT x.page, x.verset FROM private.mushaf_signets x
          WHERE x.profile_id = v_moi AND x.pose
          ORDER BY x.modifie_le DESC, x.page, x.verset OFFSET v_max);
  END IF;

  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'page', s.page, 'verset', nullif(s.verset, ''), 'pose', s.pose, 'le', s.modifie_le)
             ORDER BY s.modifie_le DESC, s.page, s.verset)
      FROM private.mushaf_signets s WHERE s.profile_id = v_moi), '[]'::jsonb);
END;
$function$;
COMMENT ON FUNCTION public.signets_mushaf(jsonb) IS
  'MOUSHAF-2312 : les signets du Moushaf du compte connecté ; une liste de gestes vide ne fait que lire.';
REVOKE ALL ON FUNCTION public.signets_mushaf(jsonb) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.signets_mushaf(jsonb) TO authenticated;

-- La copie de ses données : le corps lu en base est repris avec une rubrique de plus ; une définition différente arrête
-- le fichier.
DO $export$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.mes_donnees_export()'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre constant text := E'    ''disponibilites'', coalesce((';
BEGIN
  IF pg_catalog.strpos(v_def, 'private.mushaf_signets') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> '1458a8801c938402c1babd3c469c96d7' THEN
    RAISE EXCEPTION 'mes_donnees_export a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, '')) <> pg_catalog.length(v_ancre) THEN
    RAISE EXCEPTION 'mes_donnees_export : phrase d''ancrage introuvable ou répétée';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre,
    E'    ''signets_moushaf'', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(\n'
    || E'                 ''profil_id'', sm.profile_id, ''page'', sm.page, ''verset'', nullif(sm.verset, ''''), ''pose_le'', sm.modifie_le)\n'
    || E'                 ORDER BY sm.profile_id, sm.modifie_le)\n'
    || E'                 FROM private.mushaf_signets sm WHERE sm.profile_id = ANY (v_ids) AND sm.pose), ''[]''::jsonb),\n'
    || v_ancre);
END
$export$;
