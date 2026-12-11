-- ABSENCE-PERIODE (11/12/2026). Ligne A3 du guide de l'enseignant (partie 6), qui prime (directeur, 11/12/2026) :
--   « Prevenez la direction avant, avec votre date de depart et votre date de retour. Un remplacant tient votre
--     classe pendant ce temps, et il est paye pour ses seances. A votre retour, vous reprenez votre classe.
--     Si vous ne revenez pas a la date annoncee, vous perdez cette classe. Vous ne perdez pas votre place a
--     l'academie. »
--
-- CE QUE FAIT CE FICHIER
--   1. L'enseignant annonce une absence sur une periode : `public.declarer_absence_periode(depart, retour, cle)`.
--      Dates du jour, dans le fuseau de l'enseignant (`teacher_profiles.timezone_iana`, sinon l'heure de La
--      Mecque) : la periode court du debut du jour de depart au debut du jour de retour (le jour de retour, il
--      enseigne). Table `public.absences_enseignant`, ecrite par les portes de ce fichier seulement.
--   2. Chaque seance de ses Classes (il en est le titulaire) dans la periode entre dans le circuit de
--      remplacement EXISTANT, sans second circuit : le serveur pose pour elle l'evenement
--      `absence_declaree` de `public.remplacements_seance` (origine `manuelle`, acteur = le titulaire, comme
--      `declarer_absence_seance`), avec les memes conditions que cette porte (seance prevue, a venir, d'une
--      Classe). Tout le reste est le circuit de toujours : l'alerte a toute l'equipe, le rang et la fenetre,
--      la famille prevenue, la paie au remplacant (enseignant effectif), et l'absence prevenue ne compte pas
--      dans les avertissements d'assiduite (A2, GUIDE-PRIME).
--      Le moment : chaque seance est declaree `absence_periode.ouverture_heures` (48) avant son debut, par
--      le passage `private.absence_periode_passer` (toutes les 10 minutes, pg_cron) et aussitot a l'annonce
--      pour les seances deja dans cet horizon. Pourquoi pas tout a l'annonce : l'evenement est en ajout seul
--      et le circuit ne sait pas retirer une absence declaree ; ouvrir tout de suite rendrait impossibles
--      « ecourter » et « annuler » (demandes du pilote), alerterait l'equipe des semaines a l'avance, et
--      oublierait les seances creees apres l'annonce.
--   3. Ecourter (`public.ecourter_absence_periode`) : une date de retour plus tot, au plus tot aujourd'hui.
--      Annuler (`public.annuler_absence_periode`) : avant le depart seulement. Les seances deja declarees
--      restent au circuit (rien ne les retire) ; la reponse le compte.
--   4. Le non-retour : a la premiere seance d'une Classe apres la date de retour, si le circuit ordinaire
--      constate l'absence du titulaire (absence declaree pour cette seance, automatique ou non ; remplacant
--      designe par la direction ; seance reportee faute d'enseignant, SNT), la direction est prevenue que
--      la Classe est a confier, par la notification de A2 (`assiduite_classe_a_retirer`, parametre
--      `motif` = `non_retour`). Seulement pour une Classe qu'il a laissee pendant la periode (une seance
--      de cette Classe dans la periode). Une seance deja confiee au circuit par la periode (declaree avant
--      un ecourtement) n'est ni un non-retour ni « la premiere apres le retour » : c'est la suivante. Table `public.absences_enseignant_non_retour`, une ligne par
--      periode et par Classe. Rien ne retire la Classe ni l'acces (A4) : le transfert reste un geste de la
--      direction.
--   5. La direction lit les absences en cours, a venir, et les non-retours constates :
--      `public.absences_enseignants_direction()` ; elle est prevenue de chaque annonce, ecourtement ou
--      annulation (notification `absence_periode`, parametre `geste`).
--   6. L'enseignant lit les siennes : `public.mes_absences_periode()`.
--
-- ARBITRAGES DE L'AGENT (aucun texte ne les tranche ; le directeur ne repond plus, 11/12/2026) : tous
-- reglables dans `app_config`, bornes verifiees par un declencheur :
--   * preavis minimum : 1 jour (`absence_periode.preavis_jours`, 0 a 30). Le guide dit « avant » : la
--     veille au plus tard. Une absence du jour meme se declare seance par seance, comme avant ;
--   * duree maximum : 30 jours (`absence_periode.duree_max_jours`, 1 a 120). Au-dela, la Classe merite un
--     enseignant a elle ; un mois couvre un voyage, une maladie, un evenement de famille ;
--   * annonce au plus loin : 180 jours avant le depart (`absence_periode.anticipation_max_jours`, 7 a 365) ;
--   * moment ou chaque seance entre dans le circuit : 48 heures avant elle
--     (`absence_periode.ouverture_heures`, 1 a 336).
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * il ne retire jamais une Classe ni un acces ; il previent la direction ;
--   * une seance deja declaree (dans les 48 heures) reste au remplacement si l'enseignant ecourte ou annule :
--     le circuit n'a pas de geste « je reviens » ;
--   * pas de prolongation : on annonce une nouvelle periode qui commence a la date de retour ;
--   * pg_cron absente (CI), rien n'est planifie : le scenario appelle le passage a la main.
--
-- Notifications : un evenement ajoute au CHECK `notifications_evenement_check` (reecriture du CHECK, seule
-- exception admise, meme methode que GUIDE-PRIME) ; aucun autre mot d'effacement. Application seulement
-- (private.notification_courriel, courriel = false).
-- Sans BEGIN ni COMMIT de premier niveau, rejouable. Le pilote l'installe apres 20261211212000 (GUIDE-PRIME).
-- Scenario : supabase/tests/scenarios_absence_periode.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.push1_ajouter(uuid,text,jsonb,text,text)',
    'private.gp_direction_alertes()',
    'private.session_en_fermeture(timestamptz,uuid)',
    'public.app_config_int(text,integer)',
    'public.app_role()',
    'public.app_account_valid()',
    'public.log_sensitive_access(text,text,text,jsonb)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'ABSENCE-PERIODE : % absente', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.remplacements_seance') IS NULL
     OR pg_catalog.to_regclass('public.seances_reportees') IS NULL
     OR pg_catalog.to_regclass('public.avertissements_assiduite') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL THEN
    RAISE EXCEPTION 'ABSENCE-PERIODE : remplacements_seance, seances_reportees, avertissements_assiduite ou notification_courriel absente';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute
                  WHERE attrelid = 'public.remplacements_seance'::pg_catalog.regclass
                    AND attname = 'origine' AND NOT attisdropped) THEN
    RAISE EXCEPTION 'ABSENCE-PERIODE : remplacements_seance.origine absente';
  END IF;
END;
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Les reglages
-- ---------------------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES
  ('absence_periode.preavis_jours', '1'::jsonb),
  ('absence_periode.duree_max_jours', '30'::jsonb),
  ('absence_periode.anticipation_max_jours', '180'::jsonb),
  ('absence_periode.ouverture_heures', '48'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE OR REPLACE FUNCTION private.absence_periode_config_valide()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_min integer;
  v_max integer;
BEGIN
  CASE NEW.key
    WHEN 'absence_periode.preavis_jours' THEN v_min := 0; v_max := 30;
    WHEN 'absence_periode.duree_max_jours' THEN v_min := 1; v_max := 120;
    WHEN 'absence_periode.anticipation_max_jours' THEN v_min := 7; v_max := 365;
    WHEN 'absence_periode.ouverture_heures' THEN v_min := 1; v_max := 336;
    ELSE RETURN NEW;
  END CASE;
  IF NOT coalesce(pg_catalog.jsonb_typeof(NEW.value) = 'number'
                  AND (NEW.value #>> '{}') ~ '^[0-9]+$'
                  AND (NEW.value #>> '{}')::integer BETWEEN v_min AND v_max, false) THEN
    RAISE EXCEPTION '% : un nombre entier de % a %', NEW.key, v_min, v_max USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;
ALTER FUNCTION private.absence_periode_config_valide() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_periode_config_valide() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE TRIGGER app_config_absence_periode_valide
  BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW
  WHEN (NEW.key LIKE 'absence\_periode.%')
  EXECUTE FUNCTION private.absence_periode_config_valide();

-- ---------------------------------------------------------------------------
-- 2. La notification nouvelle (a la direction)
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'ABSENCE-PERIODE : forme inattendue du CHECK des evenements';
  END IF;
  IF pg_catalog.strpos(v_ev, '''absence_periode''') > 0 THEN
    RETURN;
  END IF;
  EXECUTE pg_catalog.format(
    'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
    'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
    pg_catalog.substr(v_ev, 7), 'absence_periode');
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('absence_periode', '*', false)
ON CONFLICT (evenement, portee) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 3. Les tables
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.absences_enseignant (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  enseignant_id uuid NOT NULL REFERENCES public.profiles(id),
  depart date NOT NULL,
  retour date NOT NULL,
  retour_initial date NOT NULL,
  fuseau text NOT NULL,
  depart_le timestamptz NOT NULL,
  retour_le timestamptz NOT NULL,
  cle_idempotence uuid NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  ecourtee_le timestamptz,
  annulee_le timestamptz,
  CONSTRAINT absences_enseignant_dates CHECK (retour > depart AND retour <= retour_initial AND retour_le > depart_le),
  CONSTRAINT absences_enseignant_cle UNIQUE (enseignant_id, cle_idempotence)
);
CREATE INDEX IF NOT EXISTS absences_enseignant_enseignant
  ON public.absences_enseignant (enseignant_id, retour_le DESC);
CREATE INDEX IF NOT EXISTS absences_enseignant_actives
  ON public.absences_enseignant (retour_le) WHERE annulee_le IS NULL;
COMMENT ON TABLE public.absences_enseignant IS
  'ABSENCE-PERIODE (A3, guide partie 6) : une absence annoncee par l''enseignant, du jour de depart au jour de retour (dans son fuseau). Ecrite par declarer_absence_periode, ecourter_absence_periode et annuler_absence_periode seulement. Aucune policy.';
ALTER TABLE public.absences_enseignant ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.absences_enseignant FROM PUBLIC, anon, authenticated, service_role;

-- Les seances que la periode a fait entrer dans le circuit (une seance, une periode au plus).
CREATE TABLE IF NOT EXISTS public.absences_enseignant_seances (
  session_id uuid PRIMARY KEY REFERENCES public.sessions(id),
  absence_id uuid NOT NULL REFERENCES public.absences_enseignant(id),
  ouverte_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX IF NOT EXISTS absences_enseignant_seances_absence
  ON public.absences_enseignant_seances (absence_id);
COMMENT ON TABLE public.absences_enseignant_seances IS
  'ABSENCE-PERIODE : une ligne par seance declaree absente au titre d''une periode (l''evenement absence_declaree de remplacements_seance). Ajout seul. Aucune policy.';
ALTER TABLE public.absences_enseignant_seances ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.absences_enseignant_seances FROM PUBLIC, anon, authenticated, service_role;

-- Les non-retours constates : une ligne par periode et par Classe.
CREATE TABLE IF NOT EXISTS public.absences_enseignant_non_retour (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  absence_id uuid NOT NULL REFERENCES public.absences_enseignant(id),
  groupe_id uuid NOT NULL REFERENCES public.groupes(id),
  session_id uuid NOT NULL REFERENCES public.sessions(id),
  constate_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CONSTRAINT absences_enseignant_non_retour_unique UNIQUE (absence_id, groupe_id)
);
COMMENT ON TABLE public.absences_enseignant_non_retour IS
  'ABSENCE-PERIODE (A3) : l''enseignant n''etait pas la a la premiere seance de la Classe apres sa date de retour ; la direction est prevenue que la Classe est a confier. Ajout seul. Aucune policy.';
ALTER TABLE public.absences_enseignant_non_retour ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.absences_enseignant_non_retour FROM PUBLIC, anon, authenticated, service_role;

DO $immuables$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'absences_enseignant_seances_immuable'
                    AND t.tgrelid = 'public.absences_enseignant_seances'::pg_catalog.regclass) THEN
    CREATE TRIGGER absences_enseignant_seances_immuable BEFORE UPDATE ON public.absences_enseignant_seances
      FOR EACH ROW EXECUTE FUNCTION private.assiduite_immuable();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'absences_enseignant_non_retour_immuable'
                    AND t.tgrelid = 'public.absences_enseignant_non_retour'::pg_catalog.regclass) THEN
    CREATE TRIGGER absences_enseignant_non_retour_immuable BEFORE UPDATE ON public.absences_enseignant_non_retour
      FOR EACH ROW EXECUTE FUNCTION private.assiduite_immuable();
  END IF;
END;
$immuables$;

-- ---------------------------------------------------------------------------
-- 4. Les outils prives
-- ---------------------------------------------------------------------------
-- Le fuseau de l'enseignant, sinon l'heure de La Mecque (l'horloge de l'academie).
CREATE OR REPLACE FUNCTION private.absence_fuseau(p_enseignant uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT tp.timezone_iana FROM public.teacher_profiles tp
      WHERE tp.profile_id = p_enseignant
        AND EXISTS (SELECT 1 FROM pg_catalog.pg_timezone_names z WHERE z.name = tp.timezone_iana)),
    'Asia/Riyadh');
$function$;
ALTER FUNCTION private.absence_fuseau(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_fuseau(uuid) FROM PUBLIC, anon, authenticated, service_role;

-- Le nom de l'enseignant, ou rien.
CREATE OR REPLACE FUNCTION private.absence_nom(p_enseignant uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT nullif(pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')), '')
    FROM public.profiles t WHERE t.id = p_enseignant;
$function$;
ALTER FUNCTION private.absence_nom(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_nom(uuid) FROM PUBLIC, anon, authenticated, service_role;

-- La direction prevenue d'un geste sur une periode (annonce, ecourtee, annulee).
CREATE OR REPLACE FUNCTION private.absence_prevenir_direction(p_absence public.absences_enseignant, p_geste text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.push1_ajouter(d, 'absence_periode',
    pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
      'portee', 'direction', 'geste', p_geste,
      'enseignant', private.absence_nom(p_absence.enseignant_id),
      'depart', p_absence.depart, 'retour', p_absence.retour)),
    '/admin/operations/planning', 'absence_periode:' || p_absence.id::text || ':' || p_geste)
    FROM private.gp_direction_alertes() d;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'ABSENCE-PERIODE : direction non prevenue pour %, %', p_absence.id, SQLERRM;
END;
$function$;
ALTER FUNCTION private.absence_prevenir_direction(public.absences_enseignant, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_prevenir_direction(public.absences_enseignant, text) FROM PUBLIC, anon, authenticated, service_role;

-- Le passage : chaque seance d'une periode active qui entre dans l'horizon est declaree absente, par
-- l'evenement du circuit existant. p_absence limite a une periode (appel a l'annonce).
CREATE OR REPLACE FUNCTION private.absence_periode_ouvrir(p_maintenant timestamptz, p_absence uuid DEFAULT NULL)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_horizon integer := public.app_config_int('absence_periode.ouverture_heures', 48);
  v_s record;
  v_n integer := 0;
BEGIN
  IF p_maintenant IS NULL THEN
    RAISE EXCEPTION 'instant de reference obligatoire' USING ERRCODE = '22023';
  END IF;
  FOR v_s IN
    SELECT s.id AS session_id, s.teacher_id, a.id AS absence_id
      FROM public.absences_enseignant a
      JOIN public.sessions s ON s.teacher_id = a.enseignant_id
                            AND s.started_at >= a.depart_le AND s.started_at < a.retour_le
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
     WHERE a.annulee_le IS NULL
       AND (p_absence IS NULL OR a.id = p_absence)
       AND a.retour_le > p_maintenant
       AND a.depart_le <= p_maintenant + pg_catalog.make_interval(hours => v_horizon)
       AND s.deleted_at IS NULL AND s.status = 'planned'
       AND s.session_type IN ('standard', 'child')
       AND s.started_at > p_maintenant
       AND s.started_at <= p_maintenant + pg_catalog.make_interval(hours => v_horizon)
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s, a SKIP LOCKED
  LOOP
    BEGIN
      IF EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = v_s.session_id) THEN
        CONTINUE;
      END IF;
      INSERT INTO public.remplacements_seance
        (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
      VALUES (v_s.session_id, 'absence_declaree', v_s.teacher_id, v_s.teacher_id,
              pg_catalog.md5('absence-periode:' || v_s.absence_id::text || ':' || v_s.session_id::text)::uuid,
              'manuelle');
      INSERT INTO public.absences_enseignant_seances (session_id, absence_id)
      VALUES (v_s.session_id, v_s.absence_id)
      ON CONFLICT (session_id) DO NOTHING;
      PERFORM public.log_sensitive_access('replacement_absence_declared', 'remplacements_seance',
        v_s.session_id::text, pg_catalog.jsonb_build_object('session_id', v_s.session_id,
          'absence_periode', v_s.absence_id));
      v_n := v_n + 1;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'ABSENCE-PERIODE : seance % non declaree (%)', v_s.session_id, SQLERRM;
    END;
  END LOOP;
  RETURN v_n;
END;
$function$;
ALTER FUNCTION private.absence_periode_ouvrir(timestamptz, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_periode_ouvrir(timestamptz, uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.absence_periode_passer(p_maintenant timestamptz)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  -- Rien d'actif : sortie aussitot.
  IF NOT EXISTS (SELECT 1 FROM public.absences_enseignant a
                  WHERE a.annulee_le IS NULL AND a.retour_le > p_maintenant) THEN
    RETURN pg_catalog.jsonb_build_object('ouvertes', 0);
  END IF;
  RETURN pg_catalog.jsonb_build_object('ouvertes', private.absence_periode_ouvrir(p_maintenant, NULL));
END;
$function$;
ALTER FUNCTION private.absence_periode_passer(timestamptz) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_periode_passer(timestamptz) FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.absence_periode_passer(timestamptz) IS
  'ABSENCE-PERIODE : toutes les 10 minutes, declare absente (circuit existant, remplacements_seance) chaque seance d''une periode annoncee qui entre dans l''horizon absence_periode.ouverture_heures.';

-- Le non-retour : appele apres un constat du circuit ordinaire sur une seance.
CREATE OR REPLACE FUNCTION private.absence_non_retour_constater(p_session_id uuid, p_titulaire uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s public.sessions;
  v_a public.absences_enseignant;
  v_id uuid;
  v_classe text;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_session_id;
  IF NOT FOUND OR v_s.groupe_id IS NULL OR v_s.teacher_id IS DISTINCT FROM p_titulaire THEN
    RETURN;
  END IF;
  -- Une seance deja confiee au circuit par la periode (avant un ecourtement) n'est pas un non-retour.
  IF EXISTS (SELECT 1 FROM public.absences_enseignant_seances y WHERE y.session_id = p_session_id) THEN
    RETURN;
  END IF;
  -- La derniere periode revenue avant cette seance, pour laquelle cette seance est la premiere de la
  -- Classe apres la date de retour, et pendant laquelle la Classe a ete laissee.
  SELECT a.* INTO v_a
    FROM public.absences_enseignant a
   WHERE a.enseignant_id = p_titulaire AND a.annulee_le IS NULL
     AND a.retour_le <= v_s.started_at
     AND EXISTS (SELECT 1 FROM public.sessions x
                  WHERE x.groupe_id = v_s.groupe_id AND x.teacher_id = p_titulaire AND x.deleted_at IS NULL
                    AND x.started_at >= a.depart_le AND x.started_at < a.retour_le)
     AND NOT EXISTS (SELECT 1 FROM public.sessions x
                      WHERE x.groupe_id = v_s.groupe_id AND x.teacher_id = p_titulaire AND x.deleted_at IS NULL
                        AND x.status NOT IN ('canceled', 'canceled_late')
                        AND x.started_at >= a.retour_le
                        AND (x.started_at, x.id) < (v_s.started_at, v_s.id)
                        AND NOT EXISTS (SELECT 1 FROM public.absences_enseignant_seances y
                                         WHERE y.session_id = x.id))
   ORDER BY a.retour_le DESC
   LIMIT 1;
  IF NOT FOUND THEN
    RETURN;
  END IF;
  INSERT INTO public.absences_enseignant_non_retour (absence_id, groupe_id, session_id)
  VALUES (v_a.id, v_s.groupe_id, v_s.id)
  ON CONFLICT (absence_id, groupe_id) DO NOTHING
  RETURNING id INTO v_id;
  IF v_id IS NULL THEN
    RETURN;
  END IF;
  SELECT nullif(pg_catalog.btrim(g.libelle), '') INTO v_classe FROM public.groupes g WHERE g.id = v_s.groupe_id;
  -- La meme alerte que le 4e avertissement de A2 (GUIDE-PRIME), avec son motif.
  PERFORM private.push1_ajouter(d, 'assiduite_classe_a_retirer',
    pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
      'portee', 'direction', 'motif', 'non_retour', 'classe', v_classe,
      'enseignant', private.absence_nom(p_titulaire), 'groupe_id', v_s.groupe_id,
      'retour', v_a.retour)),
    '/admin/operations/planning', 'non_retour:' || v_id::text)
    FROM private.gp_direction_alertes() d;
  PERFORM public.log_sensitive_access('absence_periode_non_retour', 'absences_enseignant_non_retour',
    v_id::text, pg_catalog.jsonb_build_object('absence_periode', v_a.id, 'session_id', v_s.id,
      'groupe_id', v_s.groupe_id));
END;
$function$;
ALTER FUNCTION private.absence_non_retour_constater(uuid, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_non_retour_constater(uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;

-- Les deux constats du circuit ordinaire. Un echec ici ne fait jamais tomber le circuit.
CREATE OR REPLACE FUNCTION private.absence_non_retour_apres_remplacement()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  BEGIN
    PERFORM private.absence_non_retour_constater(NEW.session_id, NEW.enseignant_titulaire_id);
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'ABSENCE-PERIODE : non-retour non constate pour la seance % (%)', NEW.session_id, SQLERRM;
  END;
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.absence_non_retour_apres_remplacement() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_non_retour_apres_remplacement() FROM PUBLIC, anon, authenticated, service_role;

DO $declencheurs$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'remplacements_seance_non_retour'
                    AND t.tgrelid = 'public.remplacements_seance'::pg_catalog.regclass) THEN
    CREATE TRIGGER remplacements_seance_non_retour
      AFTER INSERT ON public.remplacements_seance
      FOR EACH ROW
      WHEN (NEW.evenement IN ('absence_declaree', 'remplacement_designe_admin'))
      EXECUTE FUNCTION private.absence_non_retour_apres_remplacement();
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'seances_reportees_non_retour'
                    AND t.tgrelid = 'public.seances_reportees'::pg_catalog.regclass) THEN
    CREATE TRIGGER seances_reportees_non_retour
      AFTER INSERT ON public.seances_reportees
      FOR EACH ROW
      EXECUTE FUNCTION private.absence_non_retour_apres_remplacement();
  END IF;
END;
$declencheurs$;

-- ---------------------------------------------------------------------------
-- 5. Les portes de l'enseignant
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.absence_json(p_a public.absences_enseignant, p_maintenant timestamptz)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'id', p_a.id, 'depart', p_a.depart, 'retour', p_a.retour, 'retourInitial', p_a.retour_initial,
    'fuseau', p_a.fuseau, 'departLe', p_a.depart_le, 'retourLe', p_a.retour_le,
    'etat', CASE WHEN p_a.annulee_le IS NOT NULL THEN 'annulee'
                 WHEN p_a.depart_le > p_maintenant THEN 'a_venir'
                 WHEN p_a.retour_le > p_maintenant THEN 'en_cours'
                 ELSE 'terminee' END,
    'ecourtee', p_a.ecourtee_le IS NOT NULL,
    'seances', (SELECT count(*)::integer FROM public.sessions s
                 JOIN public.groupes g ON g.id = s.groupe_id
                WHERE s.teacher_id = p_a.enseignant_id AND s.deleted_at IS NULL
                  AND s.session_type IN ('standard', 'child')
                  AND s.status NOT IN ('canceled', 'canceled_late')
                  AND s.started_at >= p_a.depart_le AND s.started_at < p_a.retour_le),
    'seancesDeclarees', (SELECT count(*)::integer FROM public.absences_enseignant_seances x
                          WHERE x.absence_id = p_a.id),
    'seancesRemplacees', (SELECT count(*)::integer FROM public.absences_enseignant_seances x
                           WHERE x.absence_id = p_a.id
                             AND EXISTS (SELECT 1 FROM public.remplacements_seance r
                                          WHERE r.session_id = x.session_id
                                            AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin'))));
$function$;
ALTER FUNCTION private.absence_json(public.absences_enseignant, timestamptz) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.absence_json(public.absences_enseignant, timestamptz) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.declarer_absence_periode(p_depart date, p_retour date, p_cle_idempotence uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_fuseau text;
  v_aujourdhui date;
  v_preavis integer := public.app_config_int('absence_periode.preavis_jours', 1);
  v_duree integer := public.app_config_int('absence_periode.duree_max_jours', 30);
  v_loin integer := public.app_config_int('absence_periode.anticipation_max_jours', 180);
  v_a public.absences_enseignant;
  v_ouvertes integer;
BEGIN
  IF NOT coalesce(v_moi IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'AbsenceNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_depart IS NULL OR p_retour IS NULL OR p_cle_idempotence IS NULL THEN
    RAISE EXCEPTION 'AbsenceDatesInvalides' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('absence_periode:' || v_moi::text, 0));
  SELECT a.* INTO v_a FROM public.absences_enseignant a
   WHERE a.enseignant_id = v_moi AND a.cle_idempotence = p_cle_idempotence;
  IF FOUND THEN
    IF v_a.depart <> p_depart OR v_a.retour_initial <> p_retour THEN
      RAISE EXCEPTION 'CleIdempotenceDejaUtilisee' USING ERRCODE = '23505';
    END IF;
    RETURN private.absence_json(v_a, v_maintenant);
  END IF;
  v_fuseau := private.absence_fuseau(v_moi);
  v_aujourdhui := (v_maintenant AT TIME ZONE v_fuseau)::date;
  IF p_retour <= p_depart THEN
    RAISE EXCEPTION 'AbsenceDatesInvalides' USING ERRCODE = '22023';
  END IF;
  IF p_depart < v_aujourdhui + v_preavis THEN
    RAISE EXCEPTION 'AbsencePreavis' USING ERRCODE = '22023', DETAIL = v_preavis::text;
  END IF;
  IF p_depart > v_aujourdhui + v_loin THEN
    RAISE EXCEPTION 'AbsenceTropLoin' USING ERRCODE = '22023', DETAIL = v_loin::text;
  END IF;
  IF p_retour - p_depart > v_duree THEN
    RAISE EXCEPTION 'AbsenceTropLongue' USING ERRCODE = '22023', DETAIL = v_duree::text;
  END IF;
  IF EXISTS (SELECT 1 FROM public.absences_enseignant a
              WHERE a.enseignant_id = v_moi AND a.annulee_le IS NULL
                AND a.depart < p_retour AND p_depart < a.retour) THEN
    RAISE EXCEPTION 'AbsenceChevauchement' USING ERRCODE = '23505';
  END IF;
  INSERT INTO public.absences_enseignant
    (enseignant_id, depart, retour, retour_initial, fuseau, depart_le, retour_le, cle_idempotence)
  VALUES (v_moi, p_depart, p_retour, p_retour, v_fuseau,
          p_depart::timestamp AT TIME ZONE v_fuseau, p_retour::timestamp AT TIME ZONE v_fuseau,
          p_cle_idempotence)
  RETURNING * INTO v_a;
  PERFORM public.log_sensitive_access('absence_periode_declaree', 'absences_enseignant', v_a.id::text,
    pg_catalog.jsonb_build_object('depart', p_depart, 'retour', p_retour));
  v_ouvertes := private.absence_periode_ouvrir(v_maintenant, v_a.id);
  PERFORM private.absence_prevenir_direction(v_a, 'declaree');
  RETURN private.absence_json(v_a, v_maintenant) || pg_catalog.jsonb_build_object('ouvertesMaintenant', v_ouvertes);
END;
$function$;
ALTER FUNCTION public.declarer_absence_periode(date, date, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.declarer_absence_periode(date, date, uuid) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.declarer_absence_periode(date, date, uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.ecourter_absence_periode(p_absence_id uuid, p_retour date)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_a public.absences_enseignant;
  v_aujourdhui date;
  v_restent integer;
BEGIN
  IF NOT coalesce(v_moi IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'AbsenceNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_absence_id IS NULL OR p_retour IS NULL THEN
    RAISE EXCEPTION 'AbsenceDatesInvalides' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('absence_periode:' || v_moi::text, 0));
  SELECT a.* INTO v_a FROM public.absences_enseignant a
   WHERE a.id = p_absence_id AND a.enseignant_id = v_moi AND a.annulee_le IS NULL
     FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'AbsenceIntrouvable' USING ERRCODE = 'P0002';
  END IF;
  IF v_a.retour = p_retour THEN
    RETURN private.absence_json(v_a, v_maintenant);
  END IF;
  IF v_a.retour_le <= v_maintenant THEN
    RAISE EXCEPTION 'AbsenceTerminee' USING ERRCODE = '22023';
  END IF;
  v_aujourdhui := (v_maintenant AT TIME ZONE v_a.fuseau)::date;
  IF p_retour > v_a.retour OR p_retour <= v_a.depart OR p_retour < v_aujourdhui THEN
    RAISE EXCEPTION 'AbsenceDatesInvalides' USING ERRCODE = '22023';
  END IF;
  UPDATE public.absences_enseignant
     SET retour = p_retour, retour_le = p_retour::timestamp AT TIME ZONE v_a.fuseau, ecourtee_le = v_maintenant
   WHERE id = v_a.id
  RETURNING * INTO v_a;
  SELECT count(*)::integer INTO v_restent
    FROM public.absences_enseignant_seances x JOIN public.sessions s ON s.id = x.session_id
   WHERE x.absence_id = v_a.id AND s.started_at >= v_a.retour_le;
  PERFORM public.log_sensitive_access('absence_periode_ecourtee', 'absences_enseignant', v_a.id::text,
    pg_catalog.jsonb_build_object('retour', p_retour, 'seances_deja_declarees', v_restent));
  PERFORM private.absence_prevenir_direction(v_a, 'ecourtee');
  RETURN private.absence_json(v_a, v_maintenant) || pg_catalog.jsonb_build_object('dejaDeclarees', v_restent);
END;
$function$;
ALTER FUNCTION public.ecourter_absence_periode(uuid, date) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.ecourter_absence_periode(uuid, date) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.ecourter_absence_periode(uuid, date) TO authenticated;

CREATE OR REPLACE FUNCTION public.annuler_absence_periode(p_absence_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_a public.absences_enseignant;
  v_restent integer;
BEGIN
  IF NOT coalesce(v_moi IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'AbsenceNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_absence_id IS NULL THEN
    RAISE EXCEPTION 'AbsenceIntrouvable' USING ERRCODE = 'P0002';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('absence_periode:' || v_moi::text, 0));
  SELECT a.* INTO v_a FROM public.absences_enseignant a
   WHERE a.id = p_absence_id AND a.enseignant_id = v_moi
     FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'AbsenceIntrouvable' USING ERRCODE = 'P0002';
  END IF;
  IF v_a.annulee_le IS NOT NULL THEN
    RETURN private.absence_json(v_a, v_maintenant);
  END IF;
  IF v_a.depart_le <= v_maintenant THEN
    RAISE EXCEPTION 'AbsenceCommencee' USING ERRCODE = '22023';
  END IF;
  UPDATE public.absences_enseignant SET annulee_le = v_maintenant WHERE id = v_a.id RETURNING * INTO v_a;
  SELECT count(*)::integer INTO v_restent FROM public.absences_enseignant_seances x WHERE x.absence_id = v_a.id;
  PERFORM public.log_sensitive_access('absence_periode_annulee', 'absences_enseignant', v_a.id::text,
    pg_catalog.jsonb_build_object('seances_deja_declarees', v_restent));
  PERFORM private.absence_prevenir_direction(v_a, 'annulee');
  RETURN private.absence_json(v_a, v_maintenant) || pg_catalog.jsonb_build_object('dejaDeclarees', v_restent);
END;
$function$;
ALTER FUNCTION public.annuler_absence_periode(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.annuler_absence_periode(uuid) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.annuler_absence_periode(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.mes_absences_periode()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi uuid := auth.uid();
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_fuseau text;
BEGIN
  IF NOT coalesce(v_moi IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'AbsenceNonAutorisee' USING ERRCODE = '42501';
  END IF;
  v_fuseau := private.absence_fuseau(v_moi);
  RETURN pg_catalog.jsonb_build_object(
    'aujourdhui', (v_maintenant AT TIME ZONE v_fuseau)::date,
    'preavisJours', public.app_config_int('absence_periode.preavis_jours', 1),
    'dureeMaxJours', public.app_config_int('absence_periode.duree_max_jours', 30),
    'anticipationMaxJours', public.app_config_int('absence_periode.anticipation_max_jours', 180),
    'ouvertureHeures', public.app_config_int('absence_periode.ouverture_heures', 48),
    'absences', coalesce((
      SELECT pg_catalog.jsonb_agg(private.absence_json(a, v_maintenant) ORDER BY a.depart_le)
        FROM public.absences_enseignant a
       WHERE a.enseignant_id = v_moi AND a.annulee_le IS NULL AND a.retour_le > v_maintenant), '[]'::jsonb));
END;
$function$;
ALTER FUNCTION public.mes_absences_periode() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.mes_absences_periode() FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mes_absences_periode() TO authenticated;

-- ---------------------------------------------------------------------------
-- 6. La lecture de la direction : en cours, a venir, et les non-retours de la fenetre d'assiduite
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.absences_enseignants_direction()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_jours integer := public.app_config_int('assiduite.fenetre_jours', 90);
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'AbsenceNonAutorisee' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'absences', coalesce((
      SELECT pg_catalog.jsonb_agg(
               private.absence_json(q.a, v_maintenant)
               || pg_catalog.jsonb_build_object(
                    'enseignantId', (q.a).enseignant_id,
                    'enseignant', private.absence_nom((q.a).enseignant_id),
                    'nonRetour', coalesce((
                      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                               'groupeId', n.groupe_id, 'classe', nullif(pg_catalog.btrim(g.libelle), ''),
                               'seanceId', n.session_id, 'le', n.constate_le) ORDER BY n.constate_le)
                        FROM public.absences_enseignant_non_retour n
                        JOIN public.groupes g ON g.id = n.groupe_id
                       WHERE n.absence_id = (q.a).id), '[]'::jsonb))
               ORDER BY q.rang)
        FROM (SELECT a, pg_catalog.row_number() OVER (
                       ORDER BY (a.retour_le <= v_maintenant) DESC, a.depart_le, a.id) AS rang
                FROM public.absences_enseignant a
               WHERE a.annulee_le IS NULL
                 AND (a.retour_le > v_maintenant
                      OR EXISTS (SELECT 1 FROM public.absences_enseignant_non_retour n
                                  WHERE n.absence_id = a.id
                                    AND n.constate_le > v_maintenant - pg_catalog.make_interval(days => v_jours)))
               ORDER BY 2
               LIMIT 200) q), '[]'::jsonb));
END;
$function$;
ALTER FUNCTION public.absences_enseignants_direction() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.absences_enseignants_direction() FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.absences_enseignants_direction() TO authenticated;

-- ---------------------------------------------------------------------------
-- 7. Planification, si pg_cron est installee (la CI rejoue sans elle).
-- ---------------------------------------------------------------------------
DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    EXECUTE $cron$SELECT cron.schedule('absence_periode', '*/10 * * * *',
      'SELECT private.absence_periode_passer(pg_catalog.clock_timestamp())')$cron$;
  ELSE
    RAISE NOTICE 'ABSENCE-PERIODE : pg_cron absente, rien n''est planifie';
  END IF;
END;
$planification$;

-- ---------------------------------------------------------------------------
-- 8. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_class c
              JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
             WHERE n.nspname = 'public'
               AND c.relname IN ('absences_enseignant', 'absences_enseignant_seances', 'absences_enseignant_non_retour')
               AND NOT c.relrowsecurity) THEN
    RAISE EXCEPTION 'ABSENCE-PERIODE postflight : table sans RLS';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.declarer_absence_periode(date,date,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.ecourter_absence_periode(uuid,date)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.annuler_absence_periode(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mes_absences_periode()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.absences_enseignants_direction()', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.declarer_absence_periode(date,date,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.absence_periode_passer(timestamptz)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.absence_periode_ouvrir(timestamptz,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.absence_non_retour_constater(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_table_privilege('authenticated', 'public.absences_enseignant', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'public.absences_enseignant', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.absences_enseignant_seances', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.absences_enseignant_non_retour', 'SELECT') THEN
    RAISE EXCEPTION 'ABSENCE-PERIODE postflight : droits incorrects';
  END IF;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        WHERE p.oid IN ('public.declarer_absence_periode(date,date,uuid)'::pg_catalog.regprocedure,
                        'public.ecourter_absence_periode(uuid,date)'::pg_catalog.regprocedure,
                        'public.annuler_absence_periode(uuid)'::pg_catalog.regprocedure,
                        'public.mes_absences_periode()'::pg_catalog.regprocedure,
                        'public.absences_enseignants_direction()'::pg_catalog.regprocedure,
                        'private.absence_periode_ouvrir(timestamptz,uuid)'::pg_catalog.regprocedure,
                        'private.absence_periode_passer(timestamptz)'::pg_catalog.regprocedure,
                        'private.absence_non_retour_constater(uuid,uuid)'::pg_catalog.regprocedure,
                        'private.absence_non_retour_apres_remplacement()'::pg_catalog.regprocedure)
          AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
                   AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres')) THEN
    RAISE EXCEPTION 'ABSENCE-PERIODE postflight : SECURITY DEFINER, search_path ou proprietaire incorrect';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'remplacements_seance_non_retour')
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgname = 'seances_reportees_non_retour') THEN
    RAISE EXCEPTION 'ABSENCE-PERIODE postflight : declencheur du non-retour absent';
  END IF;
END;
$postflight$;
