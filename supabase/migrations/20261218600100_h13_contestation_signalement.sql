-- H13 (18/12/2026) : une paie juste, sans litige. PR 2 : la contestation d'un
-- cours par l'enseignant (DECISION-TARIFS, decision du 03/12/2026, point 7) et
-- la paie d'un cours signale qui attend la decision de la direction.
-- Ordre du directeur du 18/12 et chaine des consequences :
-- docs/current/HARMONISATION-2026-12-17/H13-PAIE-JUSTE.md, section 12.
-- Suit la PR 1 (20261218600000_h13_paie_reglages_prorata.sql), qui doit etre
-- installee avant (le preflight le verifie).
--
-- ===========================================================================
-- A LIRE AVANT D'INSTALLER (pilote) :
--   Aucune suppression de ligne ni vidage. Deux reecritures de CHECK (seule
--   exception admise, deux occurrences du mot interdit, dans les deux EXECUTE
--   de la section 7) : la liste des evenements
--   des notifications (trois evenements ajoutes) et celle des destinations
--   (deux pages ajoutees), relues depuis la contrainte en place, comme
--   20261211294700 et 20261214600000.
--   INSERT : une ligne de reglage public.app_config (paie.contestation_jours,
--   30, ON CONFLICT DO NOTHING), trois lignes de private.notification_courriel
--   (aucun courriel : false) et trois de private.push_evenements (categorie
--   paiements). Aucune donnee de personne n'est ecrite ; aucune ligne
--   existante n'est mise a jour.
-- ===========================================================================
--
-- Ce fichier :
--   1. Le reglage paie.contestation_jours (30, decision du 03/12 point 7),
--      garde par le declencheur de la PR 1 (1 a 365).
--   2. public.paie_examens : un cours dont la paie est examinee par la
--      direction, pour un enseignant. Deux natures : « contestation » (deposee
--      par l'enseignant, sa paie n'attend pas) et « signalement » (pose par la
--      direction quand une famille, un eleve ou elle-meme signale le cours :
--      la paie de ce cours seul attend sa decision). Une de chaque au plus
--      par cours et par enseignant. La decision s'ecrit sur la ligne (qui,
--      quoi, quand) et ne se reprend plus.
--   3. L'argent : une decision qui change le montant ecrit une paire
--      d'ecritures de correction dans tresorerie_mouvements (source_type
--      'correction', regle 'remuneration_examen', l'examen en source_id),
--      comme PAIE-SUITE ; le montant du cours pour l'enseignant les compte
--      (private.h13_montant_enseignant). Le cours reste dans son mois de paie.
--   4. Un cours signale : private.pai_releve_seances le dit en attente, sans
--      montant, pour cet enseignant seul : le releve, le fichier Wise et le
--      minimum des remplacements l'excluent tant que la direction n'a pas
--      decide ; le reste du mois est verse normalement.
--   5. Les gestes : public.paie_contester (l'enseignant, jusqu'a
--      paie.contestation_jours jours apres la fin du mois de paie : il n'existe
--      pas de « releve mensuel envoye » dans l'application, la fin du mois de
--      paie en tient lieu), public.paie_retenir_cours (la direction),
--      public.paie_examen_decider (la direction : maintenir, ou fixer le
--      montant ; une phrase toujours).
--   6. Les lectures : la file « Seances a decider » (paie_seances_a_regler,
--      h1s_seance_json) montre les examens ouverts avec les heures d'entree et
--      de sortie mesurees de l'enseignant ; les revenus de l'enseignant
--      (mes_revenus_enseignant) disent par cours s'il peut contester, jusqu'a
--      quand, et ou en est l'examen ; le releve d'un enseignant
--      (releve_paie_seances) dit, par cours, si la direction peut retenir sa
--      paie.
--   7. Les avis : a la direction quand un enseignant conteste ; a
--      l'enseignant quand la paie d'un de ses cours est retenue, puis quand la
--      direction a decide. Cloche et push, jamais de courriel.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v record;
  v_def text;
BEGIN
  -- La PR 1 est installee.
  IF pg_catalog.to_regprocedure('private.h13_reglage(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.h13_mesures(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.h13_minutes_de(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.h13_minutes_mesurees_de(uuid,uuid)') IS NULL
     OR pg_catalog.to_regclass('public.paie_seance_enseignants') IS NULL THEN
    RAISE EXCEPTION 'H13-EXAMEN : la PR 1 (20261218600000) doit etre installee avant';
  END IF;
  -- Chaque fonction retouchee est celle de la PR 1, ou celle relue en
  -- production le 18/12 (md5 identique au rejeu sur Postgres nu), ou porte
  -- deja la marque H13-EXAMEN (rejeu de ce fichier).
  FOR v IN SELECT * FROM (VALUES
      ('private.h13_montant_enseignant(uuid,uuid)', '780fa2d329395de28220500931015ffb'),
      ('private.h13_enseignants_seance(uuid)', '1d6c6ed4714c8eed70f71c47260b14a9'),
      ('private.pai_releve_seances(timestamptz,timestamptz)', '52305b0ea34669232224952c82d30932'),
      ('public.mes_revenus_enseignant(date)', 'b9e296f952ccf0c653548acd715910eb'),
      ('public.paie_seances_a_regler()', 'e67cc5e151b8efe99d10669695e2c182'),
      ('private.h1s_seance_json(uuid)', '28fc4c0378e26958fa551b24d2a8a62c'),
      ('public.releve_paie_seances(date,uuid)', 'cd74dc92d0a3e1bfa2f3575e87384664')) AS t(f, m)
  LOOP
    IF pg_catalog.to_regprocedure(v.f) IS NULL THEN
      RAISE EXCEPTION 'H13-EXAMEN : % absente', v.f;
    END IF;
    v_def := pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v.f));
    IF pg_catalog.md5(v_def) <> v.m AND pg_catalog.strpos(v_def, 'H13-EXAMEN') = 0 THEN
      RAISE EXCEPTION 'H13-EXAMEN : % a change (md5 %), relire avant de remplacer',
        v.f, pg_catalog.md5(v_def);
    END IF;
  END LOOP;
  FOREACH v_def IN ARRAY ARRAY[
      'private.h1s_garde_decision()', 'private.h1s_verifier_plafond(bigint)',
      'private.h1s_nom(uuid)', 'private.bf1_montant(bigint,text)',
      'private.bf1_fuseau_comptable()', 'private.pai_politique_au(date)',
      'private.pai_correction_ecart(uuid)', 'private.c29_enseignant_effectif_session(uuid)',
      'private.cahier_semaine_couvert(uuid)', 'private.push1_ajouter(uuid,text,jsonb,text,text)',
      'private.notifier_direction(text,jsonb,text,text,text)',
      'public.x217_montant_ref(bigint,text,timestamptz)'] LOOP
    IF pg_catalog.to_regprocedure(v_def) IS NULL THEN
      RAISE EXCEPTION 'H13-EXAMEN : % absente', v_def;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.versements_paie') IS NULL
     OR pg_catalog.to_regclass('private.push_evenements') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL THEN
    RAISE EXCEPTION 'H13-EXAMEN : versements, push ou courriels des notifications absents';
  END IF;
END;
$preflight$;

-- Outil de la migration (detruit avec la session), le meme que la PR 1 ; l'empreinte md5_functiondef d'un
-- commentaire (F86 des releves, scenarios_autres_revenus.sql) suit, comme 20261211294000.
CREATE OR REPLACE FUNCTION pg_temp.h13_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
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
    RAISE EXCEPTION 'H13-EXAMEN : ancre trouvee % fois dans % (1 attendue) : %',
      v_n, p_fonction, pg_catalog.left(p_ancre, 120);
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
-- 1. Le reglage : 30 jours apres la fin du mois de paie (decision du 03/12)
-- ---------------------------------------------------------------------------
INSERT INTO public.app_config (key, value)
VALUES ('paie.contestation_jours', pg_catalog.to_jsonb(30))
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. La table des examens
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.paie_examens (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  session_id uuid NOT NULL REFERENCES public.sessions(id),
  enseignant_id uuid NOT NULL REFERENCES public.profiles(id),
  nature text NOT NULL CHECK (nature IN ('contestation', 'signalement')),
  origine text NOT NULL CHECK (origine IN ('enseignant', 'famille', 'eleve', 'direction')),
  phrase text NOT NULL CHECK (pg_catalog.char_length(pg_catalog.btrim(phrase)) BETWEEN 10 AND 1000),
  ouvert_par uuid NOT NULL REFERENCES public.profiles(id),
  ouvert_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  statut text NOT NULL DEFAULT 'ouvert' CHECK (statut IN ('ouvert', 'maintenu', 'montant_fixe')),
  decision_phrase text
    CHECK (decision_phrase IS NULL OR pg_catalog.char_length(pg_catalog.btrim(decision_phrase)) BETWEEN 5 AND 1000),
  devise text CHECK (devise IS NULL OR devise ~ '^[A-Z]{3}$'),
  montant_avant_minor bigint CHECK (montant_avant_minor IS NULL OR montant_avant_minor >= 0),
  montant_fixe_minor bigint CHECK (montant_fixe_minor IS NULL OR montant_fixe_minor >= 0),
  ecart_minor bigint,
  transfert_id uuid,
  decide_par uuid REFERENCES public.profiles(id),
  decide_le timestamptz,
  UNIQUE (session_id, enseignant_id, nature),
  CONSTRAINT paie_examens_origine_coherente
    CHECK ((nature = 'contestation') = (origine = 'enseignant')),
  CONSTRAINT paie_examens_decision_coherente
    CHECK ((statut = 'ouvert') = (decide_le IS NULL)
           AND (statut = 'ouvert') = (decide_par IS NULL)
           AND (statut = 'ouvert') = (decision_phrase IS NULL)
           AND (statut = 'ouvert') = (devise IS NULL)),
  CONSTRAINT paie_examens_montant_coherent
    CHECK ((statut = 'montant_fixe') = (montant_fixe_minor IS NOT NULL)
           AND (statut = 'montant_fixe') = (ecart_minor IS NOT NULL)
           AND (statut <> 'montant_fixe' OR ecart_minor = montant_fixe_minor - coalesce(montant_avant_minor, 0))
           AND (transfert_id IS NOT NULL) = (statut = 'montant_fixe' AND ecart_minor <> 0))
);
COMMENT ON TABLE public.paie_examens IS
  'H13 (DECISION-TARIFS point 7) : un cours dont la paie est examinee par la direction, pour un enseignant. nature contestation : deposee par l''enseignant (public.paie_contester), sa paie n''attend pas. nature signalement : posee par la direction quand une famille, un eleve ou elle-meme signale le cours (public.paie_retenir_cours) ; la paie de ce cours attend sa decision (private.pai_releve_seances). La decision (public.paie_examen_decider) s''ecrit sur la ligne, puis plus rien ne change. Un montant fixe ecrit une paire de corrections (tresorerie_mouvements, regle remuneration_examen, l''examen en source_id). phrase : la phrase de l''enseignant (contestation) ou la note interne de la direction (signalement, jamais montree a l''enseignant) ; decision_phrase : la reponse lue par l''enseignant. Aucune policy : lue par les fonctions du serveur.';
ALTER TABLE public.paie_examens ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.paie_examens FROM PUBLIC, anon, authenticated, service_role, agent_ro;
CREATE INDEX IF NOT EXISTS paie_examens_ouverts_idx
  ON public.paie_examens (session_id) WHERE statut = 'ouvert';
CREATE INDEX IF NOT EXISTS paie_examens_enseignant_idx
  ON public.paie_examens (enseignant_id, session_id);

-- Une decision ne se reprend pas ; seule une ligne ouverte change, et une
-- seule fois (son passage a la decision).
CREATE OR REPLACE FUNCTION private.h13_examen_immuable()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF OLD.statut <> 'ouvert'
     OR NEW.id IS DISTINCT FROM OLD.id
     OR NEW.session_id IS DISTINCT FROM OLD.session_id
     OR NEW.enseignant_id IS DISTINCT FROM OLD.enseignant_id
     OR NEW.nature IS DISTINCT FROM OLD.nature
     OR NEW.origine IS DISTINCT FROM OLD.origine
     OR NEW.phrase IS DISTINCT FROM OLD.phrase
     OR NEW.ouvert_par IS DISTINCT FROM OLD.ouvert_par
     OR NEW.ouvert_le IS DISTINCT FROM OLD.ouvert_le THEN
    RAISE EXCEPTION 'examen_deja_decide : une decision sur la paie d''un cours ne se reprend pas'
      USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgname = 'paie_examens_immuable'
                    AND t.tgrelid = 'public.paie_examens'::pg_catalog.regclass) THEN
    CREATE TRIGGER paie_examens_immuable
      BEFORE UPDATE ON public.paie_examens
      FOR EACH ROW EXECUTE FUNCTION private.h13_examen_immuable();
  END IF;
END;
$declencheur$;

-- ---------------------------------------------------------------------------
-- 3. Les lectures privees
-- ---------------------------------------------------------------------------
-- L'ecart signe des decisions de la direction pour un enseignant et un cours,
-- lu dans la tresorerie (la source de l'argent) : 0 sans decision qui change
-- le montant.
CREATE OR REPLACE FUNCTION private.h13_examen_ecart(p_seance uuid, p_enseignant uuid)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(sum(CASE m.sens WHEN 'entree' THEN m.montant_minor ELSE -m.montant_minor END), 0)::bigint
    FROM public.paie_examens e
    JOIN public.tresorerie_mouvements m
      ON m.source_type = 'correction' AND m.source_id = e.id::text
     AND m.regle = 'remuneration_examen' AND m.coffre = 'paie_a_decaisser'
   WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant;
$function$;

-- La paie de ce cours attend-elle la direction pour cet enseignant (un
-- signalement ouvert) ?
CREATE OR REPLACE FUNCTION private.h13_retenue_active(p_seance uuid, p_enseignant uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.paie_examens e
                  WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant
                    AND e.nature = 'signalement' AND e.statut = 'ouvert');
$function$;

-- La devise de la paie d'un cours : celle ecrite, sinon celle de la politique
-- de son jour.
CREATE OR REPLACE FUNCTION private.h13_devise_seance(p_seance uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT m.devise FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = p_seance::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'),
    (SELECT (private.pai_politique_au((coalesce(s.finance_started_at, s.started_at)
                                       AT TIME ZONE private.bf1_fuseau_comptable())::date)).devise
       FROM public.sessions s WHERE s.id = p_seance));
$function$;

-- Le mois de paie d'un cours (premier jour, heure comptable) : celui de sa
-- paie ecrite, sinon celui de sa fin, comme private.pai_releve_seances.
CREATE OR REPLACE FUNCTION private.h13_mois_paie(p_seance uuid)
RETURNS date
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.date_trunc('month',
           (coalesce(m.survenu_le, s.finance_ended_at, s.ended_at)
            AT TIME ZONE private.bf1_fuseau_comptable()))::date
    FROM public.sessions s
    LEFT JOIN public.tresorerie_mouvements m
      ON m.source_type = 'prestation' AND m.source_id = s.id::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'
   WHERE s.id = p_seance;
$function$;

-- Le dernier jour ou l'enseignant peut contester ce cours : la fin de son
-- mois de paie, plus paie.contestation_jours jours. Null quand le reglage est
-- absent ou illisible : aucune limite n'est inventee, la contestation reste
-- ouverte.
CREATE OR REPLACE FUNCTION private.h13_contestation_dernier_jour(p_seance uuid)
RETURNS date
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN x.mois IS NULL OR n.j IS NULL THEN NULL
              ELSE (x.mois + interval '1 month' + n.j * interval '1 day' - interval '1 day')::date END
    FROM (SELECT private.h13_mois_paie(p_seance) AS mois) x
    CROSS JOIN (SELECT private.h13_reglage('paie.contestation_jours') AS j) n;
$function$;

-- Le cours attend-il deja la direction (aucune paie ecrite, une ligne de la
-- file ouverte) ?
CREATE OR REPLACE FUNCTION private.h13_en_file(p_seance uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT NOT EXISTS (SELECT 1 FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'prestation' AND m.source_id = p_seance::text
                        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser'
                        AND m.sens = 'entree')
     AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre a
                  WHERE a.source_type = 'prestation' AND a.source_id = p_seance::text
                    AND a.traite_le IS NULL);
$function$;

-- Un enseignant a-t-il tenu une part de ce cours (titulaire, remplacant pris,
-- ou enseignant effectif) ?
CREATE OR REPLACE FUNCTION private.h13_enseignant_du_cours(p_seance uuid, p_enseignant uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p_enseignant IS NOT NULL AND (
    EXISTS (SELECT 1 FROM private.h13_mesures(p_seance) y WHERE y.enseignant = p_enseignant)
    OR EXISTS (SELECT 1 FROM public.sessions s
                WHERE s.id = p_seance
                  AND coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id) = p_enseignant));
$function$;

-- L'enseignant peut-il contester ce cours maintenant ?
CREATE OR REPLACE FUNCTION private.h13_peut_contester(p_seance uuid, p_enseignant uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT s.status IN ('ended', 'tech_failure') AND s.deleted_at IS NULL AND s.groupe_id IS NOT NULL
       AND private.h13_enseignant_du_cours(s.id, p_enseignant)
       AND NOT EXISTS (SELECT 1 FROM public.paie_examens e
                        WHERE e.session_id = s.id AND e.enseignant_id = p_enseignant
                          AND e.nature = 'contestation')
       AND NOT private.h13_en_file(s.id)
       AND coalesce((pg_catalog.clock_timestamp() AT TIME ZONE private.bf1_fuseau_comptable())::date
                    <= private.h13_contestation_dernier_jour(s.id), true)
      FROM public.sessions s WHERE s.id = p_seance), false);
$function$;

-- Une decision, telle que l'enseignant et la direction la lisent.
CREATE OR REPLACE FUNCTION private.h13_decision_json(e public.paie_examens)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN e.statut = 'ouvert' THEN NULL ELSE pg_catalog.jsonb_build_object(
    'statut', e.statut,
    'phrase', e.decision_phrase,
    'le', e.decide_le,
    'par', private.h1s_nom(e.decide_par),
    'avant', CASE WHEN e.montant_avant_minor IS NOT NULL
                  THEN private.bf1_montant(e.montant_avant_minor, e.devise) END,
    'montant', CASE WHEN e.montant_fixe_minor IS NOT NULL
                    THEN private.bf1_montant(e.montant_fixe_minor, e.devise) END) END;
$function$;

-- Ce que l'enseignant lit de l'examen de la paie d'un de ses cours : s'il
-- peut contester et jusqu'a quand, sa contestation, le signalement (jamais la
-- note interne de la direction) et chaque decision.
CREATE OR REPLACE FUNCTION private.h13_examen_enseignant_json(p_seance uuid, p_enseignant uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'peutContester', private.h13_peut_contester(p_seance, p_enseignant),
    'contesterJusquAu', pg_catalog.to_char(private.h13_contestation_dernier_jour(p_seance), 'YYYY-MM-DD'),
    'contestation', (SELECT pg_catalog.jsonb_build_object(
                       'statut', e.statut, 'ouvertLe', e.ouvert_le, 'phrase', e.phrase,
                       'decision', private.h13_decision_json(e))
                       FROM public.paie_examens e
                      WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant
                        AND e.nature = 'contestation'),
    'signalement', (SELECT pg_catalog.jsonb_build_object(
                      'statut', e.statut, 'origine', e.origine, 'ouvertLe', e.ouvert_le,
                      'decision', private.h13_decision_json(e))
                      FROM public.paie_examens e
                     WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant
                       AND e.nature = 'signalement'));
$function$;

-- Les examens d'un cours, tels que la direction les lit dans la file : la
-- phrase, qui l'a ouvert, le montant du cours aujourd'hui, les minutes et les
-- heures d'entree et de sortie mesurees de l'enseignant, la decision.
CREATE OR REPLACE FUNCTION private.h13_examens_json(p_seance uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', e.id,
           'nature', e.nature,
           'origine', e.origine,
           'enseignant', pg_catalog.jsonb_build_object('id', e.enseignant_id, 'nom', private.h1s_nom(e.enseignant_id)),
           'phrase', e.phrase,
           'ouvertLe', e.ouvert_le,
           'ouvertPar', private.h1s_nom(e.ouvert_par),
           'statut', e.statut,
           'devise', private.h13_devise_seance(e.session_id),
           'montantActuel', CASE WHEN e.statut = 'ouvert'
                                  AND private.h13_montant_enseignant(e.session_id, e.enseignant_id) IS NOT NULL
                                  AND private.h13_devise_seance(e.session_id) IS NOT NULL
                                 THEN private.bf1_montant(private.h13_montant_enseignant(e.session_id, e.enseignant_id),
                                                          private.h13_devise_seance(e.session_id)) END,
           'minutesMesurees', private.h13_minutes_mesurees_de(e.session_id, e.enseignant_id),
           'presences', coalesce((
             SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('type', p.event_type, 'le', p.server_ts)
                                         ORDER BY p.server_ts, p.id)
               FROM (SELECT ev.id, ev.event_type::text AS event_type, ev.server_ts
                       FROM public.session_events ev
                      WHERE ev.session_id = e.session_id AND ev.profile_id = e.enseignant_id
                        AND ev.event_type IN ('joined', 'left')
                      ORDER BY ev.server_ts, ev.id
                      LIMIT 100) p), '[]'::jsonb),
           'decision', private.h13_decision_json(e))
           ORDER BY e.ouvert_le, e.id), '[]'::jsonb)
    FROM public.paie_examens e
   WHERE e.session_id = p_seance;
$function$;

-- Pour une ligne du releve d'un enseignant : la direction peut-elle retenir
-- la paie de ce cours, et ou en sont ses examens.
CREATE OR REPLACE FUNCTION private.h13_examen_releve_json(p_seance uuid, p_enseignant uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'peutRetenir', coalesce(public.app_role() = 'admin', false)
      AND NOT EXISTS (SELECT 1 FROM public.paie_examens e
                       WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant
                         AND e.nature = 'signalement')
      AND NOT EXISTS (SELECT 1 FROM public.versements_paie v
                       WHERE v.enseignant_id = p_enseignant AND v.annule_le IS NULL
                         AND pg_catalog.date_trunc('month', v.mois)::date = private.h13_mois_paie(p_seance)),
    'signalement', (SELECT pg_catalog.jsonb_build_object(
                      'statut', e.statut, 'origine', e.origine, 'ouvertLe', e.ouvert_le,
                      'ouvertPar', private.h1s_nom(e.ouvert_par), 'decision', private.h13_decision_json(e))
                      FROM public.paie_examens e
                     WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant
                       AND e.nature = 'signalement'),
    'contestation', (SELECT pg_catalog.jsonb_build_object(
                       'statut', e.statut, 'ouvertLe', e.ouvert_le, 'decision', private.h13_decision_json(e))
                       FROM public.paie_examens e
                      WHERE e.session_id = p_seance AND e.enseignant_id = p_enseignant
                        AND e.nature = 'contestation'));
$function$;

-- ---------------------------------------------------------------------------
-- 4. Le montant d'un enseignant pour un cours compte les decisions ; le
--    releve dit un cours signale en attente
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.h13_montant_enseignant(p_seance uuid, p_enseignant uuid)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- H13-EXAMEN : sa part d'un cours partage, sinon tout le montant ecrit pour
  -- l'enseignant effectif (0 pour un autre) ; plus l'ecart des decisions de
  -- la direction sur un examen de ce cours pour cet enseignant. Null tant que
  -- rien n'est ecrit, sauf un montant fixe par la direction.
  SELECT CASE
    WHEN m.id IS NULL THEN
      CASE WHEN EXISTS (SELECT 1 FROM public.paie_examens e
                         WHERE e.session_id = s.id AND e.enseignant_id = p_enseignant
                           AND e.statut = 'montant_fixe')
           THEN private.h13_examen_ecart(s.id, p_enseignant) END
    WHEN mo.duree_source = 'partagee' THEN
      coalesce((SELECT e.part_mineur FROM public.paie_seance_enseignants e
                 WHERE e.session_id = s.id AND e.enseignant_id = p_enseignant), 0)
      + CASE WHEN p_enseignant = coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id)
             THEN private.pai_correction_ecart(s.id) ELSE 0 END
      + private.h13_examen_ecart(s.id, p_enseignant)
    ELSE
      CASE WHEN p_enseignant = coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id)
           THEN m.montant_minor + private.pai_correction_ecart(s.id) ELSE 0 END
      + private.h13_examen_ecart(s.id, p_enseignant) END
    FROM public.sessions s
    LEFT JOIN public.tresorerie_mouvements m
      ON m.source_type = 'prestation' AND m.source_id = s.id::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'
    LEFT JOIN public.paie_seances_motifs mo ON mo.session_id = s.id
   WHERE s.id = p_seance;
$function$;

CREATE OR REPLACE FUNCTION private.h13_enseignants_seance(p_seance uuid)
RETURNS TABLE(enseignant uuid, minutes bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  -- H13-EXAMEN : les enseignants comptes (PR 1), plus un enseignant a qui la
  -- direction a fixe un montant pour ce cours sans qu'il y soit deja.
  WITH base AS (
    SELECT e.enseignant_id AS enseignant, e.minutes_mesurees::bigint AS minutes
      FROM public.paie_seance_enseignants e
      JOIN public.paie_seances_motifs mo
        ON mo.session_id = e.session_id AND mo.duree_source = 'partagee'
     WHERE e.session_id = p_seance AND (e.minutes_mesurees > 0 OR e.part_mineur > 0)
    UNION ALL
    SELECT coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id),
           CASE WHEN q.decision_debut IS NOT NULL
                THEN greatest(0, coalesce(pg_catalog.floor(extract(epoch FROM
                       (q.decision_fin - q.decision_debut)) / 60)::bigint, 0))
                ELSE coalesce(private.pai_minutes_enseignant(s.id), 0)::bigint END
      FROM public.sessions s
      LEFT JOIN LATERAL (
        SELECT a.decision_debut, a.decision_fin FROM public.tresorerie_a_reprendre a
         WHERE a.source_type = 'prestation' AND a.source_id = s.id::text
           AND a.raison = 'duree_indeterminee' AND a.decision_debut IS NOT NULL
         ORDER BY a.id DESC LIMIT 1) q ON true
     WHERE s.id = p_seance
       AND NOT EXISTS (SELECT 1 FROM public.paie_seances_motifs mo
                        WHERE mo.session_id = s.id AND mo.duree_source = 'partagee')
  )
  SELECT b.enseignant, b.minutes FROM base b
  UNION ALL
  SELECT x.enseignant_id, coalesce(private.h13_minutes_de(p_seance, x.enseignant_id), 0)::bigint
    FROM (SELECT DISTINCT e.enseignant_id FROM public.paie_examens e
           WHERE e.session_id = p_seance AND e.statut = 'montant_fixe') x
   WHERE NOT EXISTS (SELECT 1 FROM base b WHERE b.enseignant = x.enseignant_id);
$function$;

CREATE OR REPLACE FUNCTION private.pai_releve_seances(p_debut timestamp with time zone, p_fin timestamp with time zone)
 RETURNS TABLE(seance uuid, enseignant uuid, groupe uuid, debut timestamp with time zone, minutes bigint, presents integer, inscrits integer, montant bigint, devise text, en_attente boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- H13-PAIE : une ligne par enseignant compte (cours partage, point 8),
  -- sinon l'enseignant effectif ; ses minutes et sa part.
  -- H13-EXAMEN : un cours signale attend la direction pour cet enseignant
  -- (aucun montant, en attente) ; la devise d'un cours dont seul un montant
  -- fixe par la direction est ecrit est celle de sa politique.
  SELECT s.id, x.enseignant,
         s.groupe_id, s.started_at,
         x.minutes,
         private.pai_eleves_presents(s.id),
         (SELECT count(DISTINCT sp.profile_id)::integer FROM public.session_participants sp
           WHERE sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL),
         CASE WHEN m.id IS NOT NULL AND NOT c.couvert THEN NULL
              WHEN private.h13_retenue_active(s.id, x.enseignant) THEN NULL
              ELSE private.h13_montant_enseignant(s.id, x.enseignant) END,
         coalesce(m.devise, CASE WHEN EXISTS (SELECT 1 FROM public.paie_examens e
                                               WHERE e.session_id = s.id AND e.enseignant_id = x.enseignant
                                                 AND e.statut = 'montant_fixe')
                                 THEN private.h13_devise_seance(s.id) END),
         (m.id IS NULL AND EXISTS (
            SELECT 1 FROM public.tresorerie_a_reprendre a
             WHERE a.source_type = 'prestation' AND a.source_id = s.id::text AND a.traite_le IS NULL))
         OR (m.id IS NOT NULL AND NOT c.couvert)
         OR private.h13_retenue_active(s.id, x.enseignant)
    FROM public.sessions s
    LEFT JOIN public.tresorerie_mouvements m
      ON m.source_type = 'prestation' AND m.source_id = s.id::text
     AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'
    CROSS JOIN LATERAL (SELECT private.cahier_semaine_couvert(s.id) AS couvert) c
    CROSS JOIN LATERAL private.h13_enseignants_seance(s.id) x
   WHERE s.groupe_id IS NOT NULL AND s.deleted_at IS NULL
     AND s.status IN ('ended', 'tech_failure')
     AND CASE WHEN m.id IS NOT NULL THEN m.survenu_le >= p_debut AND m.survenu_le < p_fin
              ELSE coalesce(s.finance_ended_at, s.ended_at) >= p_debut
               AND coalesce(s.finance_ended_at, s.ended_at) < p_fin END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Les gestes
-- ---------------------------------------------------------------------------
-- L'enseignant conteste la paie d'un de ses cours, en une phrase.
CREATE OR REPLACE FUNCTION public.paie_contester(p_seance uuid, p_phrase text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_s public.sessions;
  v_phrase text := pg_catalog.btrim(coalesce(p_phrase, ''));
  v_id uuid;
  v_dernier date;
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND public.app_role() = 'teacher'
                  AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'contestation reservee a l''enseignant connecte' USING ERRCODE = '42501';
  END IF;
  IF pg_catalog.char_length(v_phrase) NOT BETWEEN 10 AND 1000 THEN
    RAISE EXCEPTION 'phrase_requise : dites en une phrase (10 a 1000 caracteres) ce qui ne va pas'
      USING ERRCODE = '22023';
  END IF;
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance;
  IF NOT FOUND OR v_s.deleted_at IS NOT NULL OR v_s.groupe_id IS NULL
     OR v_s.status NOT IN ('ended', 'tech_failure')
     OR NOT private.h13_enseignant_du_cours(v_s.id, v_uid) THEN
    RAISE EXCEPTION 'cours_introuvable : ce cours n''est pas un de vos cours termines' USING ERRCODE = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.paie_examens e
              WHERE e.session_id = v_s.id AND e.enseignant_id = v_uid AND e.nature = 'contestation') THEN
    RAISE EXCEPTION 'deja_contestee : ce cours est deja conteste' USING ERRCODE = '22023';
  END IF;
  IF private.h13_en_file(v_s.id) THEN
    RAISE EXCEPTION 'cours_en_file : la direction decide deja de la paie de ce cours' USING ERRCODE = '22023';
  END IF;
  v_dernier := private.h13_contestation_dernier_jour(v_s.id);
  IF v_dernier IS NOT NULL
     AND (pg_catalog.clock_timestamp() AT TIME ZONE private.bf1_fuseau_comptable())::date > v_dernier THEN
    RAISE EXCEPTION 'contestation_close : ce cours pouvait etre conteste jusqu''au %', v_dernier
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.paie_examens (session_id, enseignant_id, nature, origine, phrase, ouvert_par)
  VALUES (v_s.id, v_uid, 'contestation', 'enseignant', v_phrase, v_uid)
  ON CONFLICT (session_id, enseignant_id, nature) DO NOTHING
  RETURNING id INTO v_id;
  IF v_id IS NULL THEN
    RAISE EXCEPTION 'deja_contestee : ce cours est deja conteste' USING ERRCODE = '22023';
  END IF;

  -- La direction est prevenue (cloche et push, jamais de courriel).
  PERFORM private.notifier_direction('paie_contestation_deposee',
    pg_catalog.jsonb_build_object('seanceId', v_s.id, 'debut', v_s.started_at,
      'classe', (SELECT g.libelle FROM public.groupes g WHERE g.id = v_s.groupe_id),
      'enseignant', private.h1s_nom(v_uid)),
    '/admin/finance/paie', NULL, 'paie_contestation:' || v_id::text);

  RETURN private.h13_examen_enseignant_json(v_s.id, v_uid);
END;
$function$;

-- La direction retient la paie d'un cours qu'une famille, un eleve ou
-- elle-meme signale : la paie de ce cours, pour cet enseignant, attend sa
-- decision ; le reste du mois est verse normalement.
CREATE OR REPLACE FUNCTION public.paie_retenir_cours(p_seance uuid, p_enseignant uuid, p_origine text, p_phrase text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_s public.sessions;
  v_phrase text := pg_catalog.btrim(coalesce(p_phrase, ''));
  v_id uuid;
BEGIN
  PERFORM private.h1s_garde_decision();
  IF p_origine IS NULL OR p_origine NOT IN ('famille', 'eleve', 'direction') THEN
    RAISE EXCEPTION 'origine_invalide : famille, eleve ou direction' USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.char_length(v_phrase) NOT BETWEEN 10 AND 1000 THEN
    RAISE EXCEPTION 'phrase_requise : la note dit ce qui est signale (10 a 1000 caracteres)'
      USING ERRCODE = '22023';
  END IF;
  -- Le cours verrouille d'abord, dans l'ordre de private.pai_due_seance.
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance FOR UPDATE;
  IF NOT FOUND OR v_s.deleted_at IS NOT NULL OR v_s.groupe_id IS NULL
     OR v_s.status NOT IN ('ended', 'tech_failure')
     OR NOT EXISTS (SELECT 1 FROM private.h13_enseignants_seance(v_s.id) x WHERE x.enseignant = p_enseignant) THEN
    RAISE EXCEPTION 'cours_introuvable : cet enseignant n''est pas paye pour ce cours' USING ERRCODE = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.versements_paie v
              WHERE v.enseignant_id = p_enseignant AND v.annule_le IS NULL
                AND pg_catalog.date_trunc('month', v.mois)::date = private.h13_mois_paie(v_s.id)) THEN
    RAISE EXCEPTION 'mois_deja_verse : la paie de ce mois est deja versee a cet enseignant' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.paie_examens (session_id, enseignant_id, nature, origine, phrase, ouvert_par)
  VALUES (v_s.id, p_enseignant, 'signalement', p_origine, v_phrase, auth.uid())
  ON CONFLICT (session_id, enseignant_id, nature) DO NOTHING
  RETURNING id INTO v_id;
  IF v_id IS NULL THEN
    RAISE EXCEPTION 'deja_signale : la paie de ce cours a deja ete retenue pour cet enseignant'
      USING ERRCODE = '22023';
  END IF;

  -- L'enseignant sait pourquoi ce cours attend (cloche et push).
  PERFORM private.push1_ajouter(p_enseignant, 'paie_cours_retenu',
    pg_catalog.jsonb_build_object('seanceId', v_s.id, 'debut', v_s.started_at, 'origine', p_origine,
      'classe', (SELECT g.libelle FROM public.groupes g WHERE g.id = v_s.groupe_id),
      'portee', 'soi'),
    '/enseignant/revenus', 'paie_retenue:' || v_id::text);

  RETURN private.h1s_seance_json(v_s.id);
END;
$function$;

-- La direction decide : maintenir le montant (p_montant_minor null) ou fixer
-- le montant de ce cours pour cet enseignant ; une phrase, lue par
-- l'enseignant, toujours.
CREATE OR REPLACE FUNCTION public.paie_examen_decider(p_examen uuid, p_montant_minor bigint, p_phrase text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  c_motif constant text := 'H13 : decision de la direction sur la paie d''un cours';
  v_e public.paie_examens;
  v_s public.sessions;
  v_phrase text := pg_catalog.btrim(coalesce(p_phrase, ''));
  v_devise text;
  v_avant bigint;
  v_ecart bigint;
  v_ref bigint;
  v_transfert uuid;
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
BEGIN
  PERFORM private.h1s_garde_decision();
  IF pg_catalog.char_length(v_phrase) NOT BETWEEN 5 AND 1000 THEN
    RAISE EXCEPTION 'phrase_requise : la reponse a l''enseignant (5 a 1000 caracteres)' USING ERRCODE = '22023';
  END IF;
  IF p_montant_minor IS NOT NULL THEN
    IF p_montant_minor < 0 THEN
      RAISE EXCEPTION 'montant_invalide' USING ERRCODE = '22023';
    END IF;
    -- Jamais au-dessus du plafond d'une seance (reglage de la direction).
    PERFORM private.h1s_verifier_plafond(p_montant_minor);
  END IF;
  SELECT e.* INTO v_e FROM public.paie_examens e WHERE e.id = p_examen;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'examen_introuvable' USING ERRCODE = '22023';
  END IF;
  -- Le cours, puis l'examen, verrouilles.
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = v_e.session_id FOR UPDATE;
  SELECT e.* INTO v_e FROM public.paie_examens e WHERE e.id = p_examen FOR UPDATE;
  IF v_e.statut <> 'ouvert' THEN
    RAISE EXCEPTION 'examen_deja_decide : la direction a deja decide de la paie de ce cours' USING ERRCODE = '22023';
  END IF;
  v_devise := private.h13_devise_seance(v_s.id);
  IF v_devise IS NULL THEN
    RAISE EXCEPTION 'politique_absente' USING ERRCODE = '22023';
  END IF;
  v_avant := private.h13_montant_enseignant(v_s.id, v_e.enseignant_id);

  IF p_montant_minor IS NOT NULL THEN
    v_ecart := p_montant_minor - coalesce(v_avant, 0);
    IF v_ecart <> 0 THEN
      v_ref := public.x217_montant_ref(abs(v_ecart), v_devise, v_maintenant);
      IF v_ref IS NULL OR v_ref <= 0 THEN
        RAISE EXCEPTION 'taux_change_absent : le taux de change de % manque ; rien n''est ecrit', v_devise
          USING ERRCODE = '22023';
      END IF;
      v_transfert := pg_catalog.gen_random_uuid();
      INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
          survenu_le, transfert_id, source_type, regle, source_id, motif, note)
      VALUES (CASE WHEN v_ecart > 0 THEN 'fonds_clients_engages' ELSE 'paie_a_decaisser' END, 'sortie',
              abs(v_ecart), v_devise, v_ref, 'USD', v_maintenant, v_transfert,
              'correction', 'remuneration_examen', v_e.id::text, c_motif,
              pg_catalog.left(pg_catalog.format('%s -> %s', coalesce(v_avant, 0), p_montant_minor), 500)),
             (CASE WHEN v_ecart > 0 THEN 'paie_a_decaisser' ELSE 'fonds_clients_engages' END, 'entree',
              abs(v_ecart), v_devise, v_ref, 'USD', v_maintenant, v_transfert,
              'correction', 'remuneration_examen', v_e.id::text, c_motif,
              pg_catalog.left(pg_catalog.format('%s -> %s', coalesce(v_avant, 0), p_montant_minor), 500));
    END IF;
  END IF;

  UPDATE public.paie_examens
     SET statut = CASE WHEN p_montant_minor IS NULL THEN 'maintenu' ELSE 'montant_fixe' END,
         decision_phrase = v_phrase,
         devise = v_devise,
         montant_avant_minor = v_avant,
         montant_fixe_minor = p_montant_minor,
         ecart_minor = v_ecart,
         transfert_id = v_transfert,
         decide_par = auth.uid(),
         decide_le = v_maintenant
   WHERE id = v_e.id;

  -- L'enseignant lit la decision sur son cours (cloche et push).
  PERFORM private.push1_ajouter(v_e.enseignant_id, 'paie_examen_decide',
    pg_catalog.jsonb_build_object('seanceId', v_s.id, 'debut', v_s.started_at, 'nature', v_e.nature,
      'statut', CASE WHEN p_montant_minor IS NULL THEN 'maintenu' ELSE 'montant_fixe' END,
      'classe', (SELECT g.libelle FROM public.groupes g WHERE g.id = v_s.groupe_id),
      'portee', 'soi'),
    '/enseignant/revenus', 'paie_examen:' || v_e.id::text);

  RETURN private.h1s_seance_json(v_s.id);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. Les lectures : la file de la direction, le releve, les revenus
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.paie_seances_a_regler()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() IN ('admin', 'accountant'), false) THEN
    RAISE EXCEPTION 'seances a regler reservees a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    -- La capacite de decider, lue par l'ecran (jamais le role).
    'peutDecider', coalesce(public.app_role() = 'admin', false),
    -- H13-EXAMEN : un cours conteste ou signale, examen ouvert, entre dans
    -- la file comme un cours dont la paie attend.
    'seances', coalesce((
      SELECT pg_catalog.jsonb_agg(private.h1s_seance_json(x.sid) ORDER BY x.debut, x.sid)
        FROM (SELECT s.id AS sid, s.started_at AS debut
                FROM public.tresorerie_a_reprendre q
                JOIN public.sessions s ON s.id::text = q.source_id
               WHERE q.source_type = 'prestation' AND q.traite_le IS NULL
              UNION
              SELECT s.id, s.started_at
                FROM public.paie_examens e
                JOIN public.sessions s ON s.id = e.session_id
               WHERE e.statut = 'ouvert') x), '[]'::jsonb));
END;
$function$;

SELECT pg_temp.h13_remplacer('private.h1s_seance_json(uuid)'::regprocedure,
  '''traiteMotif'', CASE WHEN v_ouvertes = 0 THEN v_ferme.traite_motif END);',
  '''traiteMotif'', CASE WHEN v_ouvertes = 0 THEN v_ferme.traite_motif END,
    -- H13-EXAMEN : les contestations et signalements de ce cours.
    ''examens'', private.h13_examens_json(p_seance));');

SELECT pg_temp.h13_remplacer('public.releve_paie_seances(date,uuid)'::regprocedure,
  '''correction'', private.pai_correction_json(r.seance, v_devise))',
  '''correction'', private.pai_correction_json(r.seance, v_devise),
           ''examen'', private.h13_examen_releve_json(r.seance, r.enseignant)) /* H13-EXAMEN */');

SELECT pg_temp.h13_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  '                WHEN m.id IS NULL THEN ''direction'' ELSE ''cahier'' END AS attente,',
  '                WHEN m.id IS NULL THEN ''direction''
                WHEN private.h13_retenue_active(r.seance, v_uid) THEN ''signalee'' /* H13-EXAMEN */
                ELSE ''cahier'' END AS attente,');
SELECT pg_temp.h13_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  '           ''attente'', s.attente,',
  '           ''attente'', s.attente,
           ''examen'', private.h13_examen_enseignant_json(s.seance, v_uid), /* H13-EXAMEN */');

-- ---------------------------------------------------------------------------
-- 7. Les avis : trois evenements, cloche et push, aucun courriel ; deux
--    destinations (la paie des enseignants, les revenus de l'enseignant)
-- ---------------------------------------------------------------------------
DO $notifications$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                   AND c.conname = 'notifications_evenement_check');
  v_dest text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                   WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                     AND c.conname = 'notifications_destination_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' OR v_dest !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'H13-EXAMEN : forme inattendue des CHECK des notifications';
  END IF;
  IF pg_catalog.strpos(v_ev, '''paie_examen_decide''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L, %L, %L]))) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'paie_contestation_deposee', 'paie_cours_retenu', 'paie_examen_decide');
  END IF;
  IF pg_catalog.strpos(v_dest, '''/enseignant/revenus''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_destination_check, '
      'ADD CONSTRAINT notifications_destination_check CHECK (%s OR (destination = ANY (ARRAY[%L, %L]))) NOT VALID',
      pg_catalog.substr(v_dest, 7), '/enseignant/revenus', '/admin/finance/paie');
  END IF;
END
$notifications$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_destination_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('paie_contestation_deposee', '*', false),
  ('paie_cours_retenu', '*', false),
  ('paie_examen_decide', '*', false)
ON CONFLICT (evenement, portee) DO NOTHING;

INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('paie_contestation_deposee', 'paiements', NULL),
  ('paie_cours_retenu', 'paiements', NULL),
  ('paie_examen_decide', 'paiements', NULL)
ON CONFLICT (evenement) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 8. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'private.h13_examen_immuable()', 'private.h13_examen_ecart(uuid,uuid)',
      'private.h13_retenue_active(uuid,uuid)', 'private.h13_devise_seance(uuid)',
      'private.h13_mois_paie(uuid)', 'private.h13_contestation_dernier_jour(uuid)',
      'private.h13_en_file(uuid)', 'private.h13_enseignant_du_cours(uuid,uuid)',
      'private.h13_peut_contester(uuid,uuid)', 'private.h13_decision_json(public.paie_examens)',
      'private.h13_examen_enseignant_json(uuid,uuid)', 'private.h13_examens_json(uuid)',
      'private.h13_examen_releve_json(uuid,uuid)', 'private.h13_montant_enseignant(uuid,uuid)',
      'private.h13_enseignants_seance(uuid)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY[
      'public.paie_contester(uuid,text)',
      'public.paie_retenir_cours(uuid,uuid,text,text)',
      'public.paie_examen_decider(uuid,bigint,text)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', v_f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END;
$droits$;

COMMENT ON FUNCTION public.paie_contester(uuid, text) IS
  'H13 (DECISION-TARIFS point 7) : l''enseignant conteste la paie d''un de ses cours termines, en une phrase, une fois, jusqu''a paie.contestation_jours jours apres la fin du mois de paie du cours ; la direction est prevenue (cloche et push). Rend ce que l''enseignant lit de l''examen.';
COMMENT ON FUNCTION public.paie_retenir_cours(uuid, uuid, text, text) IS
  'H13 : la direction (double verification) retient la paie d''un cours qu''une famille, un eleve ou elle-meme signale, pour un enseignant ; refuse quand le mois de paie est deja verse a cet enseignant. L''enseignant est prevenu (cloche et push). Rend la seance de la file.';
COMMENT ON FUNCTION public.paie_examen_decider(uuid, bigint, text) IS
  'H13 : la direction (double verification) decide d''un examen ouvert : maintenir (montant null) ou fixer le montant du cours pour l''enseignant (0 au plafond d''une seance) ; une paire de corrections remuneration_examen ecrit l''ecart ; la phrase est lue par l''enseignant, prevenu (cloche et push). Rend la seance de la file.';

-- ---------------------------------------------------------------------------
-- 9. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
      'private.h13_montant_enseignant(uuid,uuid)', 'private.h13_enseignants_seance(uuid)',
      'private.pai_releve_seances(timestamptz,timestamptz)', 'public.mes_revenus_enseignant(date)',
      'public.paie_seances_a_regler()', 'private.h1s_seance_json(uuid)',
      'public.releve_paie_seances(date,uuid)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(pg_catalog.to_regprocedure(v_f)), 'H13-EXAMEN') = 0 THEN
      RAISE EXCEPTION 'H13-EXAMEN postflight : % sans la marque H13-EXAMEN', v_f;
    END IF;
  END LOOP;
  IF private.h13_reglage('paie.contestation_jours') IS NULL THEN
    RAISE EXCEPTION 'H13-EXAMEN postflight : reglage paie.contestation_jours absent ou illisible';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.paie_examens'::pg_catalog.regclass)
     OR pg_catalog.has_table_privilege('authenticated', 'public.paie_examens', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'public.paie_examens', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.paie_examens', 'INSERT') THEN
    RAISE EXCEPTION 'H13-EXAMEN postflight : paie_examens ouverte aux comptes';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.h13_examens_json(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.h13_montant_enseignant(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.h13_peut_contester(uuid,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.paie_contester(uuid,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.paie_retenir_cours(uuid,uuid,text,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.paie_examen_decider(uuid,bigint,text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.paie_contester(uuid,text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.paie_retenir_cours(uuid,uuid,text,text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.paie_examen_decider(uuid,bigint,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.paie_seances_a_regler()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mes_revenus_enseignant(date)', 'EXECUTE') THEN
    RAISE EXCEPTION 'H13-EXAMEN postflight : droits des fonctions inattendus';
  END IF;
END;
$postflight$;
