-- SALLE-20-ENSEIGNANT (11/12/2026) : ligne A1 du guide de l'enseignant (partie 6 : « la salle est ouverte
-- 20 minutes avant »). Le guide prime (regle commune des agents du 11/12/2026, `LETTRE-fr.md`).
--
-- Fichier SANS aucun mot d'effacement : installable par le pilote tel quel, rejouable.
--
-- ARBITRAGE (agent du lot, 11/12/2026), entre le guide et la decision du directeur du 03/12/2026 sur le
-- cout de LiveKit (« Elle doit ouvrir 5 minutes avant », migration 20261210211000) :
--   * POUR L'ENSEIGNANT, la salle d'un cours s'ouvre `salle_ouverture_enseignant_minutes` minutes avant le
--     debut (reglage de `app_config`, 20, borne de 5 a 60 ; jamais ecrit en dur). Il recoit son jeton des
--     cet instant : il entre, installe ses supports, attend ses eleves.
--   * POUR LES AUTRES (eleve, tuteur, observateur), rien ne change par defaut : la salle ouvre a debut - 5
--     (`private.salle_ouverture`, decision du 03/12, inchangee). Le cout reste celui que le directeur a
--     voulu : une salle LiveKit n'est creee avant T-5 que par l'enseignant lui-meme, une personne.
--   * SAUF si l'enseignant est DEJA DANS LA SALLE : la salle LiveKit existe alors deja (son cout de salle
--     est engage), et faire attendre l'eleve devant une porte ouverte contredirait le guide (« l'enseignant
--     accueille ses eleves »). L'eleve recoit alors son jeton des l'ouverture de l'enseignant. « Dans la
--     salle » = le dernier evenement de presence de l'enseignant effectif (`session_events`, ecrit par le
--     webhook de LiveKit ou par le bouton « Quitter ») est une entree (`joined`). Un jeton delivre ne
--     suffit pas : l'enseignant qui a ouvert puis quitte ne garde pas la porte ouverte.
--   * Entretiens et reunions : inchanges (la regle du 03/12 ne les visait pas, celle-ci non plus).
--   * La visite de la direction ou d'un tuteur (`entrer_observation`) garde T-5 : une visite n'a rien a
--     faire dans la salle avant les eleves, et c'est la seule porte de cout que rien n'exige d'avancer.
--   * Les gestes de l'enseignant (`autoriser_geste_salle`) suivent SON ouverture : il peut couper le micro
--     d'un eleve entre avant T-5.
--   * `motif_refus_salle` dit a chacun SA porte : l'enseignant lit debut - 20 ; l'eleve lit debut - 5, ou
--     rien (porte ouverte) quand l'enseignant est dans la salle.
--
-- Couts en lecture (consigne 29 du 03/12) : apres l'ouverture des eleves (T-5), la porte ne lit RIEN de
-- plus qu'avant (court-circuit sur `now() >= ouverture`). Avant T-5 seulement : une lecture du reglage
-- et, pour un eleve, une lecture indexee de `session_events` (index session_id, profile_id, server_ts).
--
-- Cote application : l'enseignant n'a plus d'etape « Essayer la camera et le micro » ; son bouton dit
-- « Rejoindre la salle » des l'ouverture de l'avant-salle (le `join_opens_at` que le serveur sert). Si le
-- reglage de l'enseignant differe un jour de `join_window_minutes`, le serveur refuse le jeton avec l'heure
-- exacte (`motif_refus_salle`) et la salle attend dans l'avant-salle : le serveur seul decide.

-- ---------------------------------------------------------------------------
-- 0. Preflight.
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF to_regprocedure('private.salle_ouverture(text,timestamptz,timestamptz,integer)') IS NULL THEN
    RAISE EXCEPTION 'SALLE-20 : private.salle_ouverture absente (20261210211000 requise)';
  END IF;
  IF to_regprocedure('private.salle_enseignant_effectif(uuid)') IS NULL THEN
    RAISE EXCEPTION 'SALLE-20 : private.salle_enseignant_effectif absente';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'SALLE-20 : ancre trouvee % fois dans %', v_n, p_fonction;
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. Le reglage, et ses bornes (meme garde que la fermeture).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.salle_fenetre_valider()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v_n numeric;
  v_min integer;
  v_max integer;
BEGIN
  IF NEW.key = 'grace_after_end_minutes' THEN
    -- Directeur, 03/12/2026 : « fermer [...] maximum 15 ».
    v_min := 0; v_max := 15;
  ELSIF NEW.key = 'salle_ouverture_enseignant_minutes' THEN
    -- SALLE-20-ENSEIGNANT (11/12/2026) : jamais apres l'ouverture des eleves (5), une heure au plus.
    v_min := 5; v_max := 60;
  ELSE
    RETURN NEW;
  END IF;
  IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number' THEN
    RAISE EXCEPTION 'reglage % : un nombre entier de minutes, de % a %, est attendu', NEW.key, v_min, v_max
      USING ERRCODE = '22023';
  END IF;
  v_n := (NEW.value #>> '{}')::numeric;
  IF NOT coalesce(v_n = pg_catalog.trunc(v_n) AND v_n BETWEEN v_min AND v_max, false) THEN
    RAISE EXCEPTION 'reglage % : un nombre entier de minutes, de % a %, est attendu', NEW.key, v_min, v_max
      USING ERRCODE = '22023';
  END IF;
  NEW.value := pg_catalog.to_jsonb(v_n::integer);
  RETURN NEW;
END;
$function$;

INSERT INTO public.app_config (key, value)
VALUES ('salle_ouverture_enseignant_minutes', '20'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. L'ouverture de l'enseignant, et la porte de chacun.
-- ---------------------------------------------------------------------------
-- L'instant ou la salle d'une seance s'ouvre pour SON enseignant. `p_ouverture` est l'ouverture des
-- eleves (`private.salle_ouverture`, deja calculee par l'appelant). Cours : la plus tot des deux.
CREATE OR REPLACE FUNCTION private.salle_ouverture_enseignant(
  p_type text, p_debut timestamptz, p_ouverture timestamptz)
RETURNS timestamptz
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT CASE
           WHEN p_type IN ('standard', 'child') THEN
             LEAST(p_ouverture,
                   p_debut - pg_catalog.make_interval(
                     mins => public.app_config_int('salle_ouverture_enseignant_minutes', 20)))
           ELSE p_ouverture
         END;
$function$;

-- Vrai quand l'enseignant effectif de la seance est dans la salle : son dernier evenement de presence
-- est une entree.
CREATE OR REPLACE FUNCTION private.salle_enseignant_present(p_session_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT e.event_type = 'joined'
      FROM public.session_events e
     WHERE e.session_id = p_session_id
       AND e.profile_id = private.salle_enseignant_effectif(p_session_id)
       AND e.event_type IN ('joined', 'left')
     ORDER BY e.server_ts DESC, e.id DESC
     LIMIT 1), false);
$function$;

-- La porte : la salle est-elle ouverte, maintenant, pour cette personne ? `p_ouverture` est l'ouverture
-- des eleves ; `p_enseignant` dit que la personne est l'enseignant de la seance. Apres l'ouverture des
-- eleves, aucune lecture.
CREATE OR REPLACE FUNCTION private.salle_porte_ouverte(
  p_session_id uuid, p_type text, p_debut timestamptz, p_ouverture timestamptz, p_enseignant boolean)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF now() >= p_ouverture THEN
    RETURN true;
  END IF;
  IF p_type NOT IN ('standard', 'child')
     OR now() < private.salle_ouverture_enseignant(p_type, p_debut, p_ouverture) THEN
    RETURN false;
  END IF;
  RETURN coalesce(p_enseignant, false) OR private.salle_enseignant_present(p_session_id);
END;
$function$;

ALTER FUNCTION private.salle_ouverture_enseignant(text, timestamptz, timestamptz) OWNER TO postgres;
ALTER FUNCTION private.salle_enseignant_present(uuid) OWNER TO postgres;
ALTER FUNCTION private.salle_porte_ouverte(uuid, text, timestamptz, timestamptz, boolean) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.salle_ouverture_enseignant(text, timestamptz, timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.salle_enseignant_present(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.salle_porte_ouverte(uuid, text, timestamptz, timestamptz, boolean) FROM PUBLIC, anon, authenticated;
DO $agent$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION private.salle_ouverture_enseignant(text, timestamptz, timestamptz), '
         || 'private.salle_enseignant_present(uuid), '
         || 'private.salle_porte_ouverte(uuid, text, timestamptz, timestamptz, boolean) FROM agent_ro';
  END IF;
END;
$agent$;
COMMENT ON FUNCTION private.salle_ouverture_enseignant(text, timestamptz, timestamptz) IS
  'SALLE-20-ENSEIGNANT (11/12/2026, guide partie 6) : l''ouverture de la salle d''un cours pour son enseignant, debut - salle_ouverture_enseignant_minutes (app_config, 20).';
COMMENT ON FUNCTION private.salle_enseignant_present(uuid) IS
  'SALLE-20-ENSEIGNANT (11/12/2026) : l''enseignant effectif est dans la salle (dernier evenement de presence = joined).';
COMMENT ON FUNCTION private.salle_porte_ouverte(uuid, text, timestamptz, timestamptz, boolean) IS
  'SALLE-20-ENSEIGNANT (11/12/2026) : la salle est ouverte pour cette personne. Eleves a T-5 (03/12), enseignant a T-20, eleves des T-20 si l''enseignant est dans la salle. Lu par autoriser_jeton_video, autoriser_geste_salle, motif_refus_salle.';

-- ---------------------------------------------------------------------------
-- 3. Les trois portes lisent la porte (par ancre, jamais une recopie).
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer(
  'public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure,
  'if now() < private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre) then',
  E'-- SALLE-20-ENSEIGNANT (11/12/2026) : l\'enseignant a T-20 ; les autres a T-5, ou des T-20 si\n  -- l\'enseignant est deja dans la salle (private.salle_porte_ouverte).\n  if not private.salle_porte_ouverte(p_session_id, v_seance.session_type::text, v_seance.started_at,\n       private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre),\n       v_role = \'teacher\') then');

SELECT pg_temp.remplacer(
  'public.autoriser_geste_salle(uuid,uuid,uuid,text)'::regprocedure,
  'OR now() < private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre)',
  E'OR NOT private.salle_porte_ouverte(p_session_id, v_seance.session_type::text, v_seance.started_at,\n          private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre),\n          true)');

SELECT pg_temp.remplacer(
  'public.motif_refus_salle(uuid,uuid,uuid)'::regprocedure,
  'v_ouverture := private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre);',
  E'v_ouverture := private.salle_ouverture(v_seance.session_type::text, v_seance.started_at, v_seance.join_opens_at, v_fenetre);\n  -- SALLE-20-ENSEIGNANT (11/12/2026) : chacun lit SA porte. Ouverte pour lui : aucune heure a attendre ;\n  -- l\'enseignant, fermee : son heure (debut - 20).\n  if now() < v_ouverture then\n    if private.salle_porte_ouverte(p_session_id, v_seance.session_type::text, v_seance.started_at, v_ouverture,\n         p_eleve_id is null\n         and coalesce(private.salle_enseignant_effectif(p_session_id) = p_profile_id, false)) then\n      v_ouverture := now();\n    elsif p_eleve_id is null\n          and coalesce(private.salle_enseignant_effectif(p_session_id) = p_profile_id, false) then\n      v_ouverture := private.salle_ouverture_enseignant(v_seance.session_type::text, v_seance.started_at, v_ouverture);\n    end if;\n  end if;');

-- ---------------------------------------------------------------------------
-- 4. Postflight.
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'public.autoriser_jeton_video(uuid,uuid,text,text)'::regprocedure,
      'public.autoriser_geste_salle(uuid,uuid,uuid,text)'::regprocedure,
      'public.motif_refus_salle(uuid,uuid,uuid)'::regprocedure] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f), 'private.salle_porte_ouverte(') = 0 THEN
      RAISE EXCEPTION 'SALLE-20 : % ne lit pas private.salle_porte_ouverte', v_f;
    END IF;
    IF NOT (SELECT p.prosecdef FROM pg_catalog.pg_proc p WHERE p.oid = v_f) THEN
      RAISE EXCEPTION 'SALLE-20 : % n''est plus SECURITY DEFINER', v_f;
    END IF;
  END LOOP;
  IF public.app_config_int('salle_ouverture_enseignant_minutes', 0) NOT BETWEEN 5 AND 60 THEN
    RAISE EXCEPTION 'SALLE-20 : reglage absent ou hors bornes';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.salle_porte_ouverte(uuid,text,timestamptz,timestamptz,boolean)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.salle_porte_ouverte(uuid,text,timestamptz,timestamptz,boolean)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.salle_enseignant_present(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.salle_ouverture_enseignant(text,timestamptz,timestamptz)', 'EXECUTE') THEN
    RAISE EXCEPTION 'SALLE-20 : fonction privee ouverte aux clients';
  END IF;
  IF private.salle_ouverture_enseignant('entretien', now(), now() - interval '20 minutes') <> now() - interval '20 minutes' THEN
    RAISE EXCEPTION 'SALLE-20 : entretien touche';
  END IF;
END;
$postflight$;
