-- L'Historique et les Échanges du contrôleur vérifient le droit une fois, et non pour chaque rapport (LISTES-SANS-FIN, point 8, 26/12/2026).
--
-- controleur_rapports_page et controleur_fils_page (20261226398980) demandaient à private.b12_mission_autorisee, mission par mission,
-- si la personne peut la lire, avant de couper la page : des milliers de fois la même réponse. private.b12_missions_lisibles rend
-- d'un coup les missions de la personne connectée, selon la même règle ; le scénario compare les deux, personne par personne.
-- Dans chaque lecture, une seule condition change ; le reste est le texte de 20261226398980, mot pour mot.
--
-- Mesuré sur une base locale, 5 000 rapports : 20 ms au lieu de 800.
--
-- Après 20261226398980. Aucune donnée écrite, aucun index. Rejouable. Scénarios : supabase/tests/scenarios_controleur_droit_une_fois.sql,
-- et scenarios_controleur_par_pages.sql, inchangé.

CREATE OR REPLACE FUNCTION private.b12_missions_lisibles()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  WITH capacite AS MATERIALIZED (
    SELECT c.scope_all_groups AS toutes, c.scope_group_ids AS classes, c.scope_teacher_ids AS enseignants
      FROM private.controle_capacites c
      JOIN public.profiles p ON p.id = c.profile_id
     WHERE c.profile_id = auth.uid() AND c.revoked_at IS NULL
       AND c.active_from <= pg_catalog.clock_timestamp() AND c.expires_at > pg_catalog.clock_timestamp()
       AND p.role = 'controller' AND p.account_status = 'active' AND p.deleted_at IS NULL
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.clock_timestamp())
  )
  SELECT m.id
    FROM private.controle_missions m
   WHERE (SELECT public.app_account_valid())
     AND ((SELECT public.app_role() = 'admin')
          OR (m.controleur_id = (SELECT auth.uid())
              AND EXISTS (SELECT 1 FROM capacite c
                           WHERE c.toutes OR m.groupe_id = ANY (c.classes) OR m.enseignant_effectif_id = ANY (c.enseignants))));
$function$;
COMMENT ON FUNCTION private.b12_missions_lisibles() IS
  'Les missions que lit la personne connectee : celles pour lesquelles private.b12_mission_autorisee(id, true) dit oui, le droit verifie une seule fois.';
REVOKE ALL ON FUNCTION private.b12_missions_lisibles() FROM PUBLIC, anon, authenticated, service_role;

DO $remplacer$
DECLARE
  v record;
  v_md5 text;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('public.controleur_rapports_page(timestamptz,text,text,uuid,text,integer)', '8912c98f09a98d9c6cb2f2ceeb53aa36', '062fc2b9bd3b1087e65fcdd337d4da36',
       $a$(r.controleur_id = auth.uid() OR public.app_role() = 'admin')
       AND private.b12_mission_autorisee(r.mission_id, true)$a$,
       $b$(r.controleur_id = (SELECT auth.uid()) OR (SELECT public.app_role() = 'admin'))
       AND r.mission_id IN (SELECT private.b12_missions_lisibles())$b$),
      ('public.controleur_fils_page(text,integer)', '8e3c666ae75c54e4933c45013c6d1711', '215732e7c95bb338fc367e29c8228ad5',
       'private.b12_mission_autorisee(m.id, true)', 'm.id IN (SELECT private.b12_missions_lisibles())')
    ) x(fonction, avant, apres, ancien, neuf)
  LOOP
    v_md5 := (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.fonction));
    CONTINUE WHEN v_md5 = v.apres;  -- déjà installée
    IF v_md5 IS DISTINCT FROM v.avant THEN
      RAISE EXCEPTION '% absente ou changée (%), la relire avant de la retoucher ; rien n''est changé', v.fonction, v_md5;
    END IF;
    EXECUTE pg_catalog.replace(pg_catalog.pg_get_functiondef(v.fonction::pg_catalog.regprocedure), v.ancien, v.neuf);
    v_md5 := (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v.fonction));
    IF v_md5 <> v.apres THEN
      RAISE EXCEPTION '% mal retouchée (%), rien n''est changé', v.fonction, v_md5;
    END IF;
  END LOOP;
END
$remplacer$;
