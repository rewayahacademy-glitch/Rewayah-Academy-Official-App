-- LA VISITE SANS ETRE VU, CHEZ UNE ENSEIGNANTE (relecture du 02/01/2027, defaut D1 de la PR 1239).
-- Regle A7 (docs/current/CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md) : le cours d'une enseignante n'est visite sans
-- etre vu que par une femme. Elle se lisait a l'entree de la visite (public.entrer_observation), jamais ensuite : un homme
-- entre chez un enseignant gardait son jeton quand le cours passait a une enseignante.
--   1. public.autoriser_jeton_video relit la regle (private.visite_genre_permis) a chaque jeton d'une visite.
--   2. public.visites_hors_regle dit qui doit sortir de la salle ; les fonctions Edge le font sortir : au geste de la
--      direction (salle-gestes), a l'entree de l'enseignante (create-room-token), puis chaque minute (observation-coupure).
--   3. public.entrer_observation : la direction qui rentre dans une salle clot d'abord sa visite restee ouverte. Sans cela,
--      l'index guardian_visit_ouvert_uidx refusait toute seconde entree : l'homme sorti ne pouvait pas revenir visible, et
--      « Rejoindre » n'ouvrait chaque salle qu'une fois. Le parent, dont le temps est compte, garde sa regle.
-- L'entree visible, une femme, le cours d'un homme : rien d'autre ne change.
-- Les deux fonctions sont retouchees au passage exact (private.lot1_inserer) : passage absent ou double, tout s'arrete.
-- Aucune donnee ecrite a l'installation, aucun mot d'effacement. Rejouable. A installer apres 20261227100030.
-- Scenario : supabase/tests/scenarios_visite_regle_femmes.sql.

SET LOCAL lock_timeout = '5s';

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.enseignant_du_cours(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.visite_genre_permis(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.lot1_inserer(regprocedure,text,text)') IS NULL THEN
    RAISE EXCEPTION 'visite-regle-femmes : installer d''abord 20261227100000 a 20261227100030, rien n''est installe';
  END IF;
END
$preflight$;

-- 1. Le jeton. La seance est deja verrouillee pour un compte de la direction : la regle se lit apres la decision en cours.
SELECT private.lot1_inserer('public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure,
  '  -- FAC-F-01 : un eleve suspendu pour paiement ne rejoint pas la salle.',
  '  -- GUIDE-PRIME (A7), relu a chaque jeton : le cours a pu passer a une enseignante depuis l''entree de la visite.
  if v_role = ''admin_masked'' and not private.visite_genre_permis(p_session_id, p_profile_id) then
    raise exception ''visite du cours d''''une enseignante reservee a une femme'' using errcode = ''insufficient_privilege'';
  end if;

  -- FAC-F-01 : un eleve suspendu pour paiement ne rejoint pas la salle.');

-- 2. Qui doit sortir. Lu dans les jetons remis, pas dans les visites ouvertes : une sortie mal notee ne cache personne. Une
-- personne deja partie y reste jusqu'a la fin du cours ; la faire sortir de nouveau ne fait rien. La direction entree visible
-- a une autre identite (direction-<profil>) : elle n'est jamais visee.
CREATE OR REPLACE FUNCTION public.visites_hors_regle(p_session_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'visite_id', x.session_id::text || ':' || x.profile_id::text,
           'provider', x.provider, 'ws_url', x.ws_url, 'room_name', x.room_name, 'identity', x.profile_id::text)), '[]'::jsonb)
    FROM (SELECT DISTINCT g.session_id, g.profile_id, r.provider, r.ws_url, r.room_name
            FROM public.sessions s
            JOIN public.session_video_route r ON r.session_id = s.id
            JOIN public.video_token_grants g ON g.session_id = s.id AND g.role = 'admin_masked'
           WHERE s.deleted_at IS NULL
             AND (p_session_id IS NULL OR s.id = p_session_id)
             -- La fenetre de la tache de chaque minute (private.fermeture_salles_a_passer).
             AND s.ended_at >= pg_catalog.now() - (
                   SELECT pg_catalog.make_interval(mins => public.app_config_int('grace_after_end_minutes', 15) + 5))
             AND s.started_at <= pg_catalog.now() + interval '1 hour'
             AND NOT private.visite_genre_permis(s.id, g.profile_id)) x;
$f$;
ALTER FUNCTION public.visites_hors_regle(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.visites_hors_regle(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.visites_hors_regle(uuid) TO service_role;
COMMENT ON FUNCTION public.visites_hors_regle(uuid) IS
  'VISITE-REGLE-FEMMES (02/01/2027) : les visiteurs invisibles de la direction que la regle A7 n''autorise plus dans une salle encore ouverte (un cours, ou tous), avec leur salle. Lue par les fonctions Edge, qui les font sortir. Lecture seule, DEFINER, service_role seul.';

-- 3. La direction rentre : sa visite precedente se clot, puis la nouvelle s'ouvre.
DO $entree$
DECLARE
  f constant pg_catalog.regprocedure := 'public.entrer_observation(uuid,text)'::pg_catalog.regprocedure;
  v_com text;
BEGIN
  PERFORM private.lot1_inserer(f, '  -- 6. Alors seulement : ecriture, y compris pour un role incognito.',
    '  -- La direction rentre (sortie de la salle, page fermee, autre place) : sa visite precedente se clot d''abord.
  if v_role in (''admin_masked'', ''admin_visible'') then
    update public.guardian_session_visit v
       set left_at = now(), fin_de_visite = ''deconnexion''
     where v.session_id = p_session_id and v.observateur_profile_id = auth.uid() and v.left_at is null;
  end if;

  -- 6. Alors seulement : ecriture, y compris pour un role incognito.');
  -- Son empreinte (F86) suit son texte.
  v_com := pg_catalog.obj_description(f, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION public.entrer_observation(uuid,text) IS %L', pg_catalog.regexp_replace(v_com,
      'md5_functiondef=[0-9A-Za-z_]+', 'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f))));
  END IF;
END
$entree$;

DO $controle$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.autoriser_jeton_video(uuid,uuid,text,text)'::pg_catalog.regprocedure);
  v_regle constant text := 'if v_role = ''admin_masked'' and not private.visite_genre_permis(p_session_id, p_profile_id) then';
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION public.visites_hors_regle(uuid) FROM agent_ro;
  END IF;
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_regle, '')) <> pg_catalog.length(v_regle) THEN
    RAISE EXCEPTION 'visite-regle-femmes : la regle n''est pas dans le jeton, une fois et une seule';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.visites_hors_regle(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'public.visites_hors_regle(uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('service_role', 'public.visites_hors_regle(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'visite-regle-femmes : droits de visites_hors_regle incorrects';
  END IF;
END
$controle$;
