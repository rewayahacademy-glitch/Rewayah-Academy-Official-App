-- GUIDE-PRIME, assiduite et controle (11/12/2026). Decision du directeur, 11/12/2026 : le guide de
-- l'enseignant prime (docs/current/CANDIDATURES/LETTRE-CANDIDATS/LETTRE-fr.md, en ligne depuis le 21/11).
--
-- CE QUE FAIT CE FICHIER, regle par regle du guide
--   A2 (partie 6) « Etre remplace une fois ne vous enleve pas votre classe. [...] si cela se repete, vous
--      recevez des avertissements. Et si cela continue, la classe passe a quelqu'un d'autre. »
--      * table `public.avertissements_assiduite`, ecrite par le serveur seul, une ligne par seance ou le
--        titulaire a ete remplace SANS avoir prevenu (aucun evenement `absence_declaree` pour cette
--        seance) ;
--      * declencheur sur `public.remplacements_seance` (remplacement pris ou designe) : sur la fenetre
--        `assiduite.fenetre_jours` (90 jours), le 1er remplacement non prevenu ne donne rien (le guide :
--        « une fois ») ; du 2e au (1 + `assiduite.avertissements_avant_perte`)e, un avertissement a
--        l'enseignant (notification `assiduite_avertissement`) ; au-dela, la direction est prevenue que la
--        classe est a confier a quelqu'un d'autre (notification `assiduite_classe_a_retirer`) : le transfert
--        reste un geste de la direction (outils de transfert existants) ;
--      * le guide ne fixe aucun nombre : 2 avertissements et 90 jours sont des reglages de la direction
--        (`app_config`, bornes verifiees), valeur posee par l'agent du lot ;
--      * lecture de l'enseignant : `public.mes_avertissements_assiduite()`.
--   A6 (partie 10) « si vous quittez la salle plus de 30 secondes pendant votre cours, l'application vous
--      en sort et previent la direction. »
--      * table `public.sorties_enseignant_salle` et porte `public.signaler_sortie_enseignant(seance,
--        secondes)` : l'application de l'enseignant l'appelle quand elle le sort de la salle apres le
--        delai ; le serveur verifie que l'appelant est l'enseignant effectif d'un cours (standard ou enfant)
--        en cours, que l'absence atteint le delai (`salle.sorties.delai_secondes`, 30, le meme reglage que
--        pour l'eleve), ecrit la ligne (heure posee par le serveur) et previent la direction
--        (notification `enseignant_sorti_salle`) ; une ligne au plus par seance et par 2 minutes.
--   A7 (partie 10) « Quand une enseignante donne son cours, la visite est toujours faite par une femme de
--      l'equipe, jamais par un homme. »
--      * `private.visite_genre_permis(seance, visiteur)` ;
--      * l'attribution des missions de controle (`private.c29_attribuer_mission_controle`) ne choisit plus
--        un homme pour la classe d'une enseignante ; l'entree de la direction en observation
--        (`public.entrer_observation`, roles admin_masked et admin_visible) est refusee a un homme dans le
--        cours d'une enseignante. Remplacements ancres dans la definition en place.
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * il ne retire jamais une classe tout seul : il previent la direction ;
--   * la sortie d'un enseignant dont l'application est tuee (aucun appel au serveur) n'est pas vue : la
--     detection cote serveur par le journal de presence est un lot suivant ;
--   * aucun courriel : application seulement (private.notification_courriel, courriel = false).
--
-- Notifications : trois evenements ajoutes au CHECK `notifications_evenement_check` (reecriture du CHECK,
-- seule exception admise a la regle B5, meme methode que CY-S1) ; aucun autre mot d'effacement.
-- Sans BEGIN ni COMMIT de premier niveau, rejouable. Le pilote l'installe.
-- Scenario : supabase/tests/scenarios_guide_prime_assiduite.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.c29_enseignant_effectif_session(uuid)',
    'private.c29_attribuer_mission_controle()',
    'public.entrer_observation(uuid,text)',
    'private.push1_ajouter(uuid,text,jsonb,text,text)',
    'public.app_config_int(text,integer)',
    'public.app_role()',
    'public.app_account_valid()'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'GUIDE-PRIME assiduite : % absente', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.remplacements_seance') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL THEN
    RAISE EXCEPTION 'GUIDE-PRIME assiduite : remplacements_seance ou notification_courriel absente';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.entrer_observation(uuid,text)'::pg_catalog.regprocedure),
       'if v_role in (''admin_masked'', ''admin_visible'') and NOT coalesce(public.app_role() = ''admin'' AND public.app_account_valid(), false) then') = 0 THEN
    RAISE EXCEPTION 'GUIDE-PRIME assiduite : entrer_observation n''a pas la forme attendue';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.gp_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text, p_min integer)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  -- Deja applique (rejeu) : le texte neuf est la ; il peut contenir l'ancre, on ne recommence pas.
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  IF v_n < p_min THEN
    RAISE EXCEPTION 'GUIDE-PRIME : ancre trouvee % fois dans % (au moins % attendue) : %',
      v_n, p_fonction, p_min, pg_catalog.left(p_ancre, 120);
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
-- 1. Les reglages (le guide ne fixe pas les nombres)
-- ---------------------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES
  ('assiduite.avertissements_avant_perte', '2'::jsonb),
  ('assiduite.fenetre_jours', '90'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE OR REPLACE FUNCTION private.assiduite_config_valide()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.key = 'assiduite.avertissements_avant_perte'
     AND NOT coalesce(pg_catalog.jsonb_typeof(NEW.value) = 'number'
                      AND (NEW.value #>> '{}') ~ '^[0-9]+$'
                      AND (NEW.value #>> '{}')::integer BETWEEN 1 AND 10, false) THEN
    RAISE EXCEPTION 'assiduite.avertissements_avant_perte : un nombre entier de 1 a 10' USING ERRCODE = '22023';
  END IF;
  IF NEW.key = 'assiduite.fenetre_jours'
     AND NOT coalesce(pg_catalog.jsonb_typeof(NEW.value) = 'number'
                      AND (NEW.value #>> '{}') ~ '^[0-9]+$'
                      AND (NEW.value #>> '{}')::integer BETWEEN 7 AND 365, false) THEN
    RAISE EXCEPTION 'assiduite.fenetre_jours : un nombre entier de 7 a 365' USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;
ALTER FUNCTION private.assiduite_config_valide() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.assiduite_config_valide() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE TRIGGER app_config_assiduite_valide
  BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW
  WHEN (NEW.key LIKE 'assiduite.%')
  EXECUTE FUNCTION private.assiduite_config_valide();

-- ---------------------------------------------------------------------------
-- 2. Les notifications nouvelles
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'GUIDE-PRIME : forme inattendue du CHECK des evenements';
  END IF;
  IF pg_catalog.strpos(v_ev, 'enseignant_sorti_salle') > 0 THEN
    RETURN;
  END IF;
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
    'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L, %L, %L]))) NOT VALID',
    pg_catalog.substr(v_ev, 7), 'assiduite_avertissement', 'assiduite_classe_a_retirer', 'enseignant_sorti_salle');
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('assiduite_avertissement', '*', false),
  ('assiduite_classe_a_retirer', '*', false),
  ('enseignant_sorti_salle', '*', false)
ON CONFLICT (evenement, portee) DO NOTHING;

-- La direction qui recoit ces alertes : administrateurs actifs (meme cercle que fermeture_conflit).
CREATE OR REPLACE FUNCTION private.gp_direction_alertes()
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p.id FROM public.profiles p
   WHERE p.role = 'admin' AND p.account_status = 'active' AND p.deleted_at IS NULL
     AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
   ORDER BY p.id;
$function$;
ALTER FUNCTION private.gp_direction_alertes() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.gp_direction_alertes() FROM PUBLIC, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3. A2 : les avertissements avant la perte d'une classe
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.avertissements_assiduite (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  session_id uuid NOT NULL UNIQUE REFERENCES public.sessions(id),
  enseignant_id uuid NOT NULL REFERENCES public.profiles(id),
  groupe_id uuid REFERENCES public.groupes(id),
  remplacements_fenetre integer NOT NULL CHECK (remplacements_fenetre >= 1),
  issue text NOT NULL CHECK (issue IN ('premier_remplacement', 'avertissement', 'classe_a_retirer')),
  rang_avertissement integer CHECK (rang_avertissement IS NULL OR rang_avertissement >= 1),
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CHECK ((issue = 'avertissement') = (rang_avertissement IS NOT NULL))
);
CREATE INDEX IF NOT EXISTS avertissements_assiduite_enseignant
  ON public.avertissements_assiduite (enseignant_id, cree_le DESC);
COMMENT ON TABLE public.avertissements_assiduite IS
  'GUIDE-PRIME (A2, guide partie 6) : une ligne par seance ou le titulaire a ete remplace sans avoir prevenu ; issue : premier remplacement (rien), avertissement (rang), classe a confier a un autre (direction prevenue). Ecrite par le declencheur de remplacements_seance seulement. Ajout seul. Lue par mes_avertissements_assiduite.';
ALTER TABLE public.avertissements_assiduite ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.avertissements_assiduite FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.assiduite_immuable()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $function$
BEGIN
  RAISE EXCEPTION 'GUIDE-PRIME : ligne d''assiduite en ajout seul' USING ERRCODE = '55000';
END;
$function$;
ALTER FUNCTION private.assiduite_immuable() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.assiduite_immuable() FROM PUBLIC, anon, authenticated, service_role;
DO $immuables$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'avertissements_assiduite_immuable'
                    AND t.tgrelid = 'public.avertissements_assiduite'::pg_catalog.regclass) THEN
    CREATE TRIGGER avertissements_assiduite_immuable BEFORE UPDATE ON public.avertissements_assiduite
      FOR EACH ROW EXECUTE FUNCTION private.assiduite_immuable();
  END IF;
END;
$immuables$;

-- Le traitement d'un remplacement. Un echec ici ne fait jamais tomber le remplacement (la classe d'abord).
CREATE OR REPLACE FUNCTION private.assiduite_apres_remplacement()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s public.sessions;
  v_max integer := public.app_config_int('assiduite.avertissements_avant_perte', 2);
  v_jours integer := public.app_config_int('assiduite.fenetre_jours', 90);
  v_n integer;
  v_issue text;
  v_rang integer;
  v_classe text;
  v_enseignant text;
BEGIN
  BEGIN
    SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = NEW.session_id;
    IF NOT FOUND OR v_s.session_type NOT IN ('standard', 'child') THEN
      RETURN NULL;
    END IF;
    -- Une absence prevenue (declaree avant) n'est pas un manque d'assiduite (guide, partie 6).
    IF EXISTS (SELECT 1 FROM public.remplacements_seance r
                WHERE r.session_id = NEW.session_id AND r.evenement = 'absence_declaree'
                  AND r.enseignant_titulaire_id = NEW.enseignant_titulaire_id) THEN
      RETURN NULL;
    END IF;
    IF EXISTS (SELECT 1 FROM public.avertissements_assiduite a WHERE a.session_id = NEW.session_id) THEN
      RETURN NULL;
    END IF;
    PERFORM pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('assiduite:' || NEW.enseignant_titulaire_id::text, 0));
    SELECT count(*)::integer + 1 INTO v_n
      FROM public.avertissements_assiduite a
     WHERE a.enseignant_id = NEW.enseignant_titulaire_id
       AND a.cree_le > pg_catalog.clock_timestamp() - pg_catalog.make_interval(days => v_jours);
    IF v_n = 1 THEN
      v_issue := 'premier_remplacement';
    ELSIF v_n <= 1 + v_max THEN
      v_issue := 'avertissement';
      v_rang := v_n - 1;
    ELSE
      v_issue := 'classe_a_retirer';
    END IF;
    INSERT INTO public.avertissements_assiduite
      (session_id, enseignant_id, groupe_id, remplacements_fenetre, issue, rang_avertissement)
    VALUES (NEW.session_id, NEW.enseignant_titulaire_id, v_s.groupe_id, v_n, v_issue, v_rang)
    ON CONFLICT (session_id) DO NOTHING;

    SELECT nullif(pg_catalog.btrim(g.libelle), '') INTO v_classe FROM public.groupes g WHERE g.id = v_s.groupe_id;
    IF v_issue = 'avertissement' THEN
      PERFORM private.push1_ajouter(NEW.enseignant_titulaire_id, 'assiduite_avertissement',
        pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
          'portee', 'soi', 'classe', v_classe, 'rang', v_rang, 'max', v_max)),
        '/enseignant/classes', 'assiduite:' || NEW.session_id::text);
    ELSIF v_issue = 'classe_a_retirer' THEN
      SELECT nullif(pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')), '')
        INTO v_enseignant FROM public.profiles t WHERE t.id = NEW.enseignant_titulaire_id;
      PERFORM private.push1_ajouter(d, 'assiduite_classe_a_retirer',
        pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
          'portee', 'direction', 'classe', v_classe, 'enseignant', v_enseignant,
          'groupe_id', v_s.groupe_id, 'remplacements', v_n, 'jours', v_jours)),
        '/admin/equipe', 'assiduite:' || NEW.session_id::text)
        FROM private.gp_direction_alertes() d;
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'GUIDE-PRIME assiduite : avertissement non ecrit pour la seance % (%)', NEW.session_id, SQLERRM;
  END;
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.assiduite_apres_remplacement() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.assiduite_apres_remplacement() FROM PUBLIC, anon, authenticated, service_role;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'remplacements_seance_assiduite'
                    AND t.tgrelid = 'public.remplacements_seance'::pg_catalog.regclass) THEN
    CREATE TRIGGER remplacements_seance_assiduite
      AFTER INSERT ON public.remplacements_seance
      FOR EACH ROW
      WHEN (NEW.evenement IN ('remplacement_pris', 'remplacement_designe_admin'))
      EXECUTE FUNCTION private.assiduite_apres_remplacement();
  END IF;
END;
$declencheur$;

-- La lecture de l'enseignant : ses lignes de la fenetre, la plus recente d'abord.
CREATE OR REPLACE FUNCTION public.mes_avertissements_assiduite()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_jours integer := public.app_config_int('assiduite.fenetre_jours', 90);
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'avertissements reserves a l''enseignant' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'avertissementsAvantPerte', public.app_config_int('assiduite.avertissements_avant_perte', 2),
    'fenetreJours', v_jours,
    'lignes', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'seanceId', a.session_id, 'groupeId', a.groupe_id, 'issue', a.issue,
               'rang', a.rang_avertissement, 'le', a.cree_le) ORDER BY a.cree_le DESC)
        FROM public.avertissements_assiduite a
       WHERE a.enseignant_id = v_uid
         AND a.cree_le > pg_catalog.clock_timestamp() - pg_catalog.make_interval(days => v_jours)), '[]'::jsonb));
END;
$function$;
ALTER FUNCTION public.mes_avertissements_assiduite() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.mes_avertissements_assiduite() FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mes_avertissements_assiduite() TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. A6 : l'enseignant sorti de la salle plus de 30 secondes, la direction prevenue
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.sorties_enseignant_salle (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  session_id uuid NOT NULL REFERENCES public.sessions(id),
  enseignant_id uuid NOT NULL REFERENCES public.profiles(id),
  secondes integer NOT NULL CHECK (secondes >= 1),
  note_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX IF NOT EXISTS sorties_enseignant_salle_seance
  ON public.sorties_enseignant_salle (session_id, note_le DESC);
COMMENT ON TABLE public.sorties_enseignant_salle IS
  'GUIDE-PRIME (A6, guide partie 10) : l''enseignant sorti de la salle par l''application apres plus de salle.sorties.delai_secondes hors de l''application pendant son cours ; heure posee par le serveur. Ecrite par signaler_sortie_enseignant seulement. Ajout seul. Aucune policy.';
ALTER TABLE public.sorties_enseignant_salle ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sorties_enseignant_salle FROM PUBLIC, anon, authenticated, service_role;
DO $immuable_sorties$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'sorties_enseignant_salle_immuable'
                    AND t.tgrelid = 'public.sorties_enseignant_salle'::pg_catalog.regclass) THEN
    CREATE TRIGGER sorties_enseignant_salle_immuable BEFORE UPDATE ON public.sorties_enseignant_salle
      FOR EACH ROW EXECUTE FUNCTION private.assiduite_immuable();
  END IF;
END;
$immuable_sorties$;

CREATE OR REPLACE FUNCTION public.signaler_sortie_enseignant(p_session_id uuid, p_secondes integer)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
  v_s public.sessions;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_delai integer := public.app_config_int('salle.sorties.delai_secondes', 30);
  v_secondes integer;
  v_id uuid;
  v_classe text;
  v_enseignant text;
  v_non jsonb := pg_catalog.jsonb_build_object('note', false);
BEGIN
  IF NOT coalesce(v_moi IS NOT NULL AND p_session_id IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'signalement reserve a l''enseignant du cours' USING ERRCODE = '42501';
  END IF;
  SELECT s.* INTO v_s FROM public.sessions s
   WHERE s.id = p_session_id AND s.deleted_at IS NULL
     AND s.session_type IN ('standard', 'child')
     AND s.status IN ('preflight', 'in_progress')
     AND v_maintenant >= s.started_at AND v_maintenant <= s.ended_at;
  IF NOT FOUND THEN
    RETURN v_non;
  END IF;
  IF private.c29_enseignant_effectif_session(p_session_id) IS DISTINCT FROM v_moi THEN
    RAISE EXCEPTION 'signalement reserve a l''enseignant du cours' USING ERRCODE = '42501';
  END IF;
  v_secondes := least(coalesce(p_secondes, 0),
                      pg_catalog.floor(extract(epoch FROM v_maintenant - v_s.started_at))::integer);
  IF v_secondes < v_delai THEN
    RETURN v_non;
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('sortie_enseignant:' || p_session_id::text, 0));
  IF EXISTS (SELECT 1 FROM public.sorties_enseignant_salle x
              WHERE x.session_id = p_session_id AND x.note_le > v_maintenant - interval '2 minutes') THEN
    RETURN pg_catalog.jsonb_build_object('note', true, 'deja', true);
  END IF;
  INSERT INTO public.sorties_enseignant_salle (session_id, enseignant_id, secondes, note_le)
  VALUES (p_session_id, v_moi, v_secondes, v_maintenant)
  RETURNING id INTO v_id;
  SELECT nullif(pg_catalog.btrim(g.libelle), '') INTO v_classe FROM public.groupes g WHERE g.id = v_s.groupe_id;
  SELECT nullif(pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')), '')
    INTO v_enseignant FROM public.profiles t WHERE t.id = v_moi;
  PERFORM private.push1_ajouter(d, 'enseignant_sorti_salle',
    pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
      'portee', 'direction', 'classe', v_classe, 'enseignant', v_enseignant,
      'session_id', p_session_id, 'secondes', v_secondes)),
    '/admin/operations/planning', 'sortie_enseignant:' || v_id::text)
    FROM private.gp_direction_alertes() d;
  RETURN pg_catalog.jsonb_build_object('note', true);
END;
$function$;
ALTER FUNCTION public.signaler_sortie_enseignant(uuid, integer) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.signaler_sortie_enseignant(uuid, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.signaler_sortie_enseignant(uuid, integer) TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. A7 : la classe d'une enseignante n'est visitee que par une femme
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.visite_genre_permis(p_session_id uuid, p_visiteur uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT CASE WHEN t.gender = 'female' THEN v.gender IS NOT DISTINCT FROM 'female' ELSE true END
       FROM public.profiles t
       LEFT JOIN public.profiles v ON v.id = p_visiteur
      WHERE t.id = coalesce(private.c29_enseignant_effectif_session(p_session_id),
                            (SELECT s.teacher_id FROM public.sessions s WHERE s.id = p_session_id))),
    true);
$function$;
ALTER FUNCTION private.visite_genre_permis(uuid, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.visite_genre_permis(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.visite_genre_permis(uuid, uuid) IS
  'GUIDE-PRIME (A7, guide partie 10) : vrai sauf quand l''enseignant effectif de la seance est une femme et que le visiteur n''en est pas une. Privee.';

SELECT pg_temp.gp_remplacer('private.c29_attribuer_mission_controle()'::regprocedure,
  'AND p.id<>private.c29_enseignant_effectif_session(s.id)',
  'AND p.id<>private.c29_enseignant_effectif_session(s.id)
          AND private.visite_genre_permis(s.id, p.id)', 1);
SELECT pg_temp.gp_remplacer('private.c29_attribuer_mission_controle()'::regprocedure,
  'AND p.id<>v_effectif',
  'AND p.id<>v_effectif
      AND private.visite_genre_permis(v_candidate.id, p.id)', 1);

SELECT pg_temp.gp_remplacer('public.entrer_observation(uuid,text)'::regprocedure,
  'if v_role in (''admin_masked'', ''admin_visible'') and NOT coalesce(public.app_role() = ''admin'' AND public.app_account_valid(), false) then',
  '-- GUIDE-PRIME (A7) : le cours d''une enseignante n''est visite que par une femme.
  if v_role in (''admin_masked'', ''admin_visible'')
     and not private.visite_genre_permis(p_session_id, auth.uid()) then
    raise exception ''visite du cours d''''une enseignante reservee a une femme'' using errcode = ''insufficient_privilege'';
  end if;
  if v_role in (''admin_masked'', ''admin_visible'') and NOT coalesce(public.app_role() = ''admin'' AND public.app_account_valid(), false) then', 1);

-- ---------------------------------------------------------------------------
-- 6. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_class c
              JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
             WHERE n.nspname = 'public' AND c.relname IN ('avertissements_assiduite', 'sorties_enseignant_salle')
               AND NOT c.relrowsecurity) THEN
    RAISE EXCEPTION 'GUIDE-PRIME assiduite postflight : table sans RLS';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.signaler_sortie_enseignant(uuid,integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mes_avertissements_assiduite()', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.signaler_sortie_enseignant(uuid,integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.visite_genre_permis(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.assiduite_apres_remplacement()', 'EXECUTE')
     OR pg_catalog.has_table_privilege('authenticated', 'public.avertissements_assiduite', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.sorties_enseignant_salle', 'SELECT') THEN
    RAISE EXCEPTION 'GUIDE-PRIME assiduite postflight : droits incorrects';
  END IF;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid IN ('public.signaler_sortie_enseignant(uuid,integer)'::pg_catalog.regprocedure,
                        'public.mes_avertissements_assiduite()'::pg_catalog.regprocedure,
                        'private.visite_genre_permis(uuid,uuid)'::pg_catalog.regprocedure,
                        'private.assiduite_apres_remplacement()'::pg_catalog.regprocedure,
                        'private.gp_direction_alertes()'::pg_catalog.regprocedure)
          AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
                   AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres')) THEN
    RAISE EXCEPTION 'GUIDE-PRIME assiduite postflight : SECURITY DEFINER, search_path ou proprietaire incorrect';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.c29_attribuer_mission_controle()'::pg_catalog.regprocedure),
                       'private.visite_genre_permis(v_candidate.id, p.id)') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.c29_attribuer_mission_controle()'::pg_catalog.regprocedure),
                          'private.visite_genre_permis(s.id, p.id)') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.entrer_observation(uuid,text)'::pg_catalog.regprocedure),
                          'private.visite_genre_permis(p_session_id, auth.uid())') = 0 THEN
    RAISE EXCEPTION 'GUIDE-PRIME assiduite postflight : la regle de la visiteuse manque';
  END IF;
END;
$postflight$;
