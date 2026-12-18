-- H18 NOUVELLE DATE (« Un cours manque n'est jamais perdu : la famille prevenue, une nouvelle date toujours fixee »,
-- 18/12/2026). Directeur : « Comme les remplacements pour etre sur que l'eleve ne manque jamais ses cours. » Regle du
-- 03/11/2026 : a 30 minutes sans enseignant en classe, la seance est repoussee et rattrapee plus tard avec l'enseignant,
-- sans remboursement ; la facture d'une seance reportee ne change pas (rien ici ne touche l'argent).
-- Constat (H17) : 15 seances reportees depuis le 20/11, aucune avec une nouvelle date ; seule la direction pouvait la
-- fixer, a la main, sans que personne ne la relance ; la famille n'apprenait jamais la nouvelle date, et rien entre le
-- debut du cours et T+30 quand personne ne se proposait.
-- Carte des consequences et preuves : docs/current/HARMONISATION-2026-12-17/H18-NOUVELLE-DATE.md.
--
-- Ce qui change :
--   1. Deux reglages de la direction (public.app_config, valides par un declencheur) : seances_reportees.delai_heures
--      (48 : le temps laisse a l'enseignant pour confirmer ou choisir la date, apres quoi l'application la fixe) et
--      seances_reportees.preavis_heures (24 : une nouvelle date n'est jamais fixee moins d'un jour avant, sur le modele
--      du preavis d'absence absence_periode.preavis_jours = 1).
--   2. public.seances_reportees porte son echeance, la date proposee, qui l'a fixee (direction, enseignant ou
--      application) et la relance de la direction. Le CHECK de la nouvelle date est reecrit : l'application fixe sans
--      personne derriere (fixee_par vide, fixee_par_role = 'application').
--   3. Au report (etape e de private.remplacement_auto_passer), l'echeance et une date proposee : meme heure de la
--      classe, premier jour libre apres l'echeance et le preavis (ni fermeture, ni autre seance de l'enseignant ou d'un
--      eleve, ni deja une seance de la classe ce jour-la).
--   4. L'enseignant titulaire, qui enseigne toujours la classe, confirme la date proposee ou en choisit une autre
--      (public.fixer_nouvelle_date_seance, la meme fonction que la direction, garde elargie ; preavis exige) ; il lit
--      ses seances a dater par public.mes_seances_reportees.
--   5. Passe l'echeance sans geste (nouvelle etape f), l'application fixe la date ; sinon elle relance la direction
--      une seule fois (« seance_reportee_sans_date », cloche et push).
--   6. La famille lit l'etat de chaque seance reportee de ses eleves (public.seances_reportees_famille) et est
--      prevenue de la nouvelle date par « seance_reportee_fixee » (cloche, push, courriel au tuteur et a l'eleve
--      majeur, comme « seance_reportee »), a la place de « seance_deplacee ».
--   7. Avant T+30 : quand le titulaire a perdu la seance et que personne n'est pret (etape c), la famille lit une seule
--      fois « l'enseignant n'est pas dans la salle, un remplacant est recherche » (titulaire_en_retard, marqueur
--      public.seances_attente_prevenue) ; l'absence automatique, toujours suivie d'une prise, ne dit plus « personne »
--      avant « un remplacant arrive » ; le tuteur recoit ces deux phrases aussi en push.
--   8. public.lister_seances_reportees rend la date proposee, l'echeance et la relance.
--
-- Mots d'effacement : DROP 2, deux reecritures de CHECK (seule exception admise) :
--   - public.seances_reportees, contrainte seances_reportees_fixee_check : l'application fixe une date sans personne ;
--   - public.notifications, contrainte notifications_evenement_check : deux evenements nouveaux.
-- DELETE 0, TRUNCATE 0. Un INSERT de reglages (public.app_config) et de routage (private.notification_courriel,
-- private.push_evenements) ; aucune donnee de personne.
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable.

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Preflight : H17 installee ; les cinq corps remplaces sont ceux de la production du 18/12/2026 (md5 de prosrc), ou
--    deja ceux de ce lot ; les fonctions appelees existent ; le CHECK de la nouvelle date a la forme attendue.
-- ---------------------------------------------------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu record;
  v_md5 text;
  v_def text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'courriels.repli_sans_push'
                  AND value ? 'remplacement_pris:remplacant') THEN
    RAISE EXCEPTION 'H18 : H17 (20261219200000) n''est pas installee';
  END IF;
  IF pg_catalog.to_regprocedure('private.notifier_classe(uuid,text,uuid,timestamptz,uuid[],uuid[],boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.session_en_fermeture(timestamptz,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.c29_enseignant_effectif_session(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.a_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('public.est_du_foyer(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.app_config_int(text,integer)') IS NULL THEN
    RAISE EXCEPTION 'H18 : une fonction appelee manque, relire la production';
  END IF;
  FOR v_attendu IN
    SELECT x.f, x.avant, x.apres
      FROM (VALUES
        ('private.remplacement_auto_passer(timestamptz)',
         'bced947c83a10bc81ba7349d9b9e7507', '2ab819630d7e4b8265924f67c9833a5b'),
        ('private.remplacement_auto_a_faire(timestamptz,integer,integer,integer)',
         '4f221e8e26541c564527d13ffc6e0c0c', '17175cb04a54944f6d413745cef417a9'),
        ('private.notifier_classe_remplacements()',
         '384c513c48ece75b3ffa239c95520a39', '4c49fa0031b60504bae78aefcc3e60c7'),
        ('public.fixer_nouvelle_date_seance(uuid,timestamptz)',
         '8925c785310fb7ed090a88e7e2b88e07', 'cdfc1ec678383d85fbaa890bf80d9e41'),
        ('public.lister_seances_reportees()',
         '626198a2f148f0bacd227c1d53935c87', 'c986cdb28c50dec486dedc7387aeaa17')
      ) AS x(f, avant, apres)
  LOOP
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_attendu.f);
    IF v_md5 IS NULL OR v_md5 NOT IN (v_attendu.avant, v_attendu.apres) THEN
      RAISE EXCEPTION 'H18 preflight : corps inattendu pour % (md5 prosrc %), relire la production', v_attendu.f, v_md5;
    END IF;
  END LOOP;
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_def FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.seances_reportees'::pg_catalog.regclass AND c.conname = 'seances_reportees_fixee_check';
  IF v_def IS NULL
     OR (v_def <> 'CHECK ((((seance_nouvelle_id IS NULL) = (fixee_le IS NULL)) AND ((fixee_le IS NULL) = (fixee_par IS NULL))))'
         AND pg_catalog.strpos(v_def, 'application') = 0) THEN
    RAISE EXCEPTION 'H18 preflight : CHECK seances_reportees_fixee_check inattendu : %', v_def;
  END IF;
  IF EXISTS (SELECT 1 FROM public.seances_reportees WHERE seance_nouvelle_id IS NOT NULL AND fixee_par IS NULL) THEN
    RAISE EXCEPTION 'H18 preflight : une seance reportee fixee sans auteur existe deja';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Reglages de la direction (jamais en dur dans le code), valides a l'ecriture.
--    delai_heures 48 : deux jours laissent a l'enseignant le temps d'ouvrir « Aujourd'hui » au moins une fois (il
--    enseigne au plus quelques jours par semaine) ; preavis_heures 24 : le modele du preavis d'absence (un jour).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.seances_reportees_reglages_valider()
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
    WHEN 'seances_reportees.delai_heures' THEN v_min := 1; v_max := 336;
    WHEN 'seances_reportees.preavis_heures' THEN v_min := 0; v_max := 168;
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
REVOKE ALL ON FUNCTION private.seances_reportees_reglages_valider() FROM PUBLIC, anon, authenticated, agent_ro;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.app_config'::pg_catalog.regclass
                    AND t.tgname = 'app_config_seances_reportees_valide') THEN
    CREATE TRIGGER app_config_seances_reportees_valide
      BEFORE INSERT OR UPDATE ON public.app_config
      FOR EACH ROW WHEN (NEW.key LIKE 'seances\_reportees.%')
      EXECUTE FUNCTION private.seances_reportees_reglages_valider();
  END IF;
END
$declencheur$;

INSERT INTO public.app_config (key, value) VALUES
  ('seances_reportees.delai_heures', '48'::jsonb),
  ('seances_reportees.preavis_heures', '24'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- La lecture d'un reglage : la valeur de la direction ; la valeur par defaut ci-dessus seulement si la ligne manque.
CREATE OR REPLACE FUNCTION private.seances_reportees_reglage(p_cle text)
RETURNS integer
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT public.app_config_int(p_cle,
           CASE p_cle WHEN 'seances_reportees.delai_heures' THEN 48
                      WHEN 'seances_reportees.preavis_heures' THEN 24 END);
$function$;
REVOKE ALL ON FUNCTION private.seances_reportees_reglage(text) FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Le report porte son echeance, la date proposee, qui l'a fixee, la relance de la direction.
-- ---------------------------------------------------------------------------------------------------------------------
ALTER TABLE public.seances_reportees
  ADD COLUMN IF NOT EXISTS echeance timestamptz,
  ADD COLUMN IF NOT EXISTS date_proposee timestamptz,
  ADD COLUMN IF NOT EXISTS fixee_par_role text,
  ADD COLUMN IF NOT EXISTS relance_le timestamptz;

COMMENT ON COLUMN public.seances_reportees.echeance IS
  'H18 : passe cette heure sans nouvelle date, l''application la fixe (etape f), ou relance la direction. Vide pour un report d''avant H18 : la direction le fixe.';
COMMENT ON COLUMN public.seances_reportees.date_proposee IS
  'H18 : la date proposee a l''enseignant au report (meme heure de la classe, premier jour libre apres l''echeance et le preavis).';
COMMENT ON COLUMN public.seances_reportees.fixee_par_role IS
  'H18 : qui a fixe la nouvelle date : direction, enseignant ou application (fixee_par vide). Vide sur un report fixe avant H18 (la direction).';
COMMENT ON COLUMN public.seances_reportees.relance_le IS
  'H18 : la direction a ete relancee (aucune date libre, ou le titulaire n''enseigne plus la classe) ; une seule fois.';

DO $contraintes$
DECLARE
  v_def text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.seances_reportees'::pg_catalog.regclass
                    AND c.conname = 'seances_reportees_fixee_check');
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.seances_reportees'::pg_catalog.regclass
                    AND c.conname = 'seances_reportees_fixee_par_role_check') THEN
    ALTER TABLE public.seances_reportees ADD CONSTRAINT seances_reportees_fixee_par_role_check
      CHECK (fixee_par_role IS NULL OR fixee_par_role IN ('direction', 'enseignant', 'application'));
  END IF;
  -- Reecriture du CHECK (seule exception admise) : la nouvelle date fixee par l'application n'a pas d'auteur.
  IF pg_catalog.strpos(v_def, 'application') = 0 THEN
    ALTER TABLE public.seances_reportees
      DROP CONSTRAINT seances_reportees_fixee_check,
      ADD CONSTRAINT seances_reportees_fixee_check CHECK (
        (seance_nouvelle_id IS NULL) = (fixee_le IS NULL)
        AND (fixee_le IS NOT NULL OR (fixee_par IS NULL AND fixee_par_role IS NULL))
        AND (fixee_le IS NULL OR fixee_par IS NOT NULL OR fixee_par_role = 'application')
        AND (fixee_par_role IS DISTINCT FROM 'application' OR fixee_par IS NULL)) NOT VALID;
  END IF;
END
$contraintes$;
ALTER TABLE public.seances_reportees VALIDATE CONSTRAINT seances_reportees_fixee_check;

-- L'etape f ne lit que les reports a echeance, pas encore dates ni relances.
CREATE INDEX IF NOT EXISTS seances_reportees_echeance_idx
  ON public.seances_reportees (echeance)
  WHERE seance_nouvelle_id IS NULL AND relance_le IS NULL AND echeance IS NOT NULL;

-- Le marqueur « la famille sait que l'enseignant n'est pas dans la salle » : une ligne par seance, une seule phrase.
CREATE TABLE IF NOT EXISTS public.seances_attente_prevenue (
  session_id uuid PRIMARY KEY REFERENCES public.sessions(id),
  prevenue_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
COMMENT ON TABLE public.seances_attente_prevenue IS
  'H18 : la famille a ete prevenue une fois que l''enseignant n''est pas dans la salle et qu''un remplacant est recherche.';
ALTER TABLE public.seances_attente_prevenue ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.seances_attente_prevenue FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Deux evenements nouveaux (reecriture du CHECK, seule exception admise) et leur routage.
--    seance_reportee_fixee : la nouvelle date est fixee (famille, eleve, enseignant). Courriel comme « seance_reportee »
--    (tuteur et eleve majeur ; jamais un mineur, jamais l'enseignant), push et cloche.
--    seance_reportee_sans_date : la direction relancee, cloche et push, sans courriel.
--    titulaire_en_retard et remplacant_arrive : le tuteur, hors de la salle, les recoit aussi en push (la classe, deja
--    dans la salle, non : DECISION-PUSH §2).
-- ---------------------------------------------------------------------------------------------------------------------
DO $evenements$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                   AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'H18 : forme inattendue du CHECK des evenements de notification';
  END IF;
  IF pg_catalog.strpos(v_ev, '''seance_reportee_fixee''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = ANY (ARRAY[%L, %L]))) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'seance_reportee_fixee', 'seance_reportee_sans_date');
  END IF;
END
$evenements$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel, push) VALUES
  ('seance_reportee_fixee', '*', false, NULL),
  ('seance_reportee_fixee', 'foyer', true, NULL),
  ('seance_reportee_fixee', 'soi', true, NULL),
  ('seance_reportee_sans_date', '*', false, true),
  ('titulaire_en_retard', 'foyer', false, true),
  ('remplacant_arrive', 'foyer', false, true)
ON CONFLICT (evenement, portee) DO NOTHING;

INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('seance_reportee_fixee', 'classes', NULL),
  ('seance_reportee_sans_date', 'classes', NULL)
ON CONFLICT (evenement) DO NOTHING;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. La date libre et la date proposee.
-- ---------------------------------------------------------------------------------------------------------------------
-- Vrai si la nouvelle date de ce report tient : classe ouverte, jour sans fermeture, ni autre seance du titulaire, ni
-- deja une seance de la classe ce jour-la (heure de la classe), ni autre seance d'un eleve de la classe qui chevauche.
CREATE OR REPLACE FUNCTION private.seance_reportee_libre(p_report uuid, p_debut timestamptz)
RETURNS boolean
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_r record;
  v_fin timestamptz;
BEGIN
  IF p_report IS NULL OR p_debut IS NULL THEN
    RETURN false;
  END IF;
  SELECT r.groupe_id, r.enseignant_titulaire_id, s.ended_at - s.started_at AS duree,
         coalesce(g.timezone_iana, 'UTC') AS fuseau, g.ended_at, g.etat
    INTO v_r
    FROM public.seances_reportees r
    JOIN public.sessions s ON s.id = r.session_id
    JOIN public.groupes g ON g.id = r.groupe_id
   WHERE r.id = p_report;
  IF NOT FOUND OR v_r.ended_at IS NOT NULL OR v_r.etat <> 'active' THEN
    RETURN false;
  END IF;
  v_fin := p_debut + v_r.duree;
  IF private.session_en_fermeture(p_debut, v_r.groupe_id) THEN
    RETURN false;
  END IF;
  IF EXISTS (SELECT 1 FROM public.sessions s
              WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
                AND s.started_at < v_fin AND s.ended_at > p_debut
                AND (s.teacher_id = v_r.enseignant_titulaire_id
                     OR private.c29_enseignant_effectif_session(s.id) = v_r.enseignant_titulaire_id)) THEN
    RETURN false;
  END IF;
  IF EXISTS (SELECT 1 FROM public.sessions s
              WHERE s.groupe_id = v_r.groupe_id AND s.deleted_at IS NULL
                AND s.status IN ('planned', 'preflight', 'in_progress')
                AND (s.started_at AT TIME ZONE v_r.fuseau)::date = (p_debut AT TIME ZONE v_r.fuseau)::date) THEN
    RETURN false;
  END IF;
  IF EXISTS (SELECT 1
               FROM public.groupe_membres m
               JOIN public.session_participants sp ON sp.profile_id = m.student_id AND sp.deleted_at IS NULL
               JOIN public.sessions s ON s.id = sp.session_id
              WHERE m.groupe_id = v_r.groupe_id AND m.left_at IS NULL
                AND s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
                AND s.started_at < v_fin AND s.ended_at > p_debut) THEN
    RETURN false;
  END IF;
  RETURN true;
END;
$function$;
REVOKE ALL ON FUNCTION private.seance_reportee_libre(uuid, timestamptz) FROM PUBLIC, anon, authenticated, agent_ro;

-- La premiere date libre a partir de p_apres, a l'heure de la classe de la seance reportee. Borne de recherche
-- technique, pas une valeur de la direction : 28 jours ; au-dela, rien n'est propose et la direction est relancee.
CREATE OR REPLACE FUNCTION private.seance_reportee_proposer(p_report uuid, p_apres timestamptz)
RETURNS timestamptz
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_heure time;
  v_fuseau text;
  v_jour date;
  v_date timestamptz;
BEGIN
  IF p_report IS NULL OR p_apres IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT (s.started_at AT TIME ZONE coalesce(g.timezone_iana, 'UTC'))::time, coalesce(g.timezone_iana, 'UTC')
    INTO v_heure, v_fuseau
    FROM public.seances_reportees r
    JOIN public.sessions s ON s.id = r.session_id
    JOIN public.groupes g ON g.id = r.groupe_id
   WHERE r.id = p_report;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  v_jour := (p_apres AT TIME ZONE v_fuseau)::date;
  FOR k IN 0..28 LOOP
    v_date := ((v_jour + k) + v_heure) AT TIME ZONE v_fuseau;
    CONTINUE WHEN v_date < p_apres;
    IF private.seance_reportee_libre(p_report, v_date) THEN
      RETURN v_date;
    END IF;
  END LOOP;
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION private.seance_reportee_proposer(uuid, timestamptz) FROM PUBLIC, anon, authenticated, agent_ro;

-- La date que l'application tient pour proposee a l'instant p_maintenant : celle ecrite au report si elle est encore
-- libre et au moins le preavis apres p_maintenant ; sinon la premiere date libre apres le preavis. La meme lecture pour
-- l'enseignant, la direction et l'etape f : ce que l'enseignant lit est ce que l'application fixera.
CREATE OR REPLACE FUNCTION private.seance_reportee_proposition(p_report uuid, p_maintenant timestamptz)
RETURNS timestamptz
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_apres timestamptz := p_maintenant + pg_catalog.make_interval(
                           hours => private.seances_reportees_reglage('seances_reportees.preavis_heures'));
  v_stockee timestamptz;
BEGIN
  SELECT r.date_proposee INTO v_stockee FROM public.seances_reportees r
   WHERE r.id = p_report AND r.seance_nouvelle_id IS NULL;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  IF v_stockee IS NOT NULL AND v_stockee >= v_apres AND private.seance_reportee_libre(p_report, v_stockee) THEN
    RETURN v_stockee;
  END IF;
  RETURN private.seance_reportee_proposer(p_report, v_apres);
END;
$function$;
REVOKE ALL ON FUNCTION private.seance_reportee_proposition(uuid, timestamptz)
  FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Fixer la nouvelle date : un seul corps (celui de public.fixer_nouvelle_date_seance de la production du 18/12,
--    recopie), trois auteurs. La verite du geste s'ecrit sur le report : qui (fixee_par, fixee_par_role), quand
--    (fixee_le), quoi (seance_nouvelle_id).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.seance_reportee_fixer(p_report uuid, p_debut timestamptz, p_par uuid, p_role text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_r public.seances_reportees%ROWTYPE;
  v_o public.sessions%ROWTYPE;
  v_g public.groupes%ROWTYPE;
  v_fin timestamptz;
  v_fenetre integer := public.app_config_int('join_window_minutes', 20);
  v_nom text;
  v_debut_autre timestamptz;
  v_fuseau text;
  v_nouvelle uuid;
BEGIN
  IF p_role IS NULL OR p_role NOT IN ('direction', 'enseignant', 'application')
     OR (p_role = 'application') <> (p_par IS NULL) THEN
    RAISE EXCEPTION 'NouvelleDateNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_report IS NULL OR p_debut IS NULL THEN
    RAISE EXCEPTION 'NouvelleDateInvalide' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_r FROM public.seances_reportees r WHERE r.id = p_report FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'SeanceReporteeIntrouvable' USING ERRCODE = 'P0002';
  END IF;
  IF v_r.seance_nouvelle_id IS NOT NULL THEN
    RAISE EXCEPTION 'NouvelleDateDejaFixee' USING ERRCODE = '23505';
  END IF;
  SELECT * INTO v_o FROM public.sessions s WHERE s.id = v_r.session_id;
  SELECT * INTO v_g FROM public.groupes g WHERE g.id = v_r.groupe_id FOR UPDATE;
  IF NOT FOUND OR v_g.ended_at IS NOT NULL OR v_g.etat <> 'active' THEN
    RAISE EXCEPTION 'ClasseClose' USING ERRCODE = '22023';
  END IF;
  IF p_debut <= pg_catalog.now() THEN
    RAISE EXCEPTION 'NouvelleDateInvalide' USING ERRCODE = '22023',
      DETAIL = 'la nouvelle date doit etre a venir';
  END IF;
  -- CALENDRIER-ET-PAUSES (13/11/2026) : jamais une nouvelle date un jour de fermeture publiee.
  IF private.session_en_fermeture(p_debut, v_r.groupe_id) THEN
    RAISE EXCEPTION 'NouvelleDateFermee' USING ERRCODE = '22023',
      DETAIL = 'la classe est fermee ce jour-la';
  END IF;
  -- La meme duree que la seance reportee.
  v_fin := p_debut + (v_o.ended_at - v_o.started_at);

  -- Le controle de chevauchement de C1 : le meme refus, la meme forme de
  -- DETAIL (lib/core/admin/creation_classe_refusee.dart).
  SELECT og.libelle, s.started_at, coalesce(og.timezone_iana, v_g.timezone_iana)
    INTO v_nom, v_debut_autre, v_fuseau
    FROM public.sessions s
    LEFT JOIN public.groupes og ON og.id = s.groupe_id
   WHERE s.deleted_at IS NULL
     AND s.status IN ('planned', 'preflight', 'in_progress')
     AND s.started_at < v_fin
     AND s.ended_at > p_debut
     AND (s.teacher_id = v_r.enseignant_titulaire_id
          OR private.c29_enseignant_effectif_session(s.id) = v_r.enseignant_titulaire_id)
   ORDER BY s.started_at
   LIMIT 1;
  IF FOUND THEN
    RAISE EXCEPTION 'chevauchement avec une séance existante'
      USING DETAIL = 'cette date chevauche une seance a venir de cet enseignant '
        || pg_catalog.json_build_object(
             'classe', v_nom,
             'date', pg_catalog.to_char(v_debut_autre AT TIME ZONE v_fuseau, 'YYYY-MM-DD'),
             'jour', pg_catalog.date_part('isodow', v_debut_autre AT TIME ZONE v_fuseau)::integer,
             'heure', pg_catalog.date_part('hour', v_debut_autre AT TIME ZONE v_fuseau)::integer,
             'minute', pg_catalog.date_part('minute', v_debut_autre AT TIME ZONE v_fuseau)::integer,
             'fuseau', v_fuseau)::text;
  END IF;

  BEGIN
    -- Le meme INSERT que public.materialiser_seances_groupe.
    INSERT INTO public.sessions
      (teacher_id, started_at, ended_at, session_type, groupe_id, join_opens_at)
    VALUES
      (v_r.enseignant_titulaire_id, p_debut, v_fin,
       CASE v_g.type_public WHEN 'enfant' THEN 'child' ELSE 'standard' END,
       v_g.id, p_debut - pg_catalog.make_interval(mins => v_fenetre))
    RETURNING id INTO v_nouvelle;
  EXCEPTION WHEN exclusion_violation THEN
    RAISE EXCEPTION 'chevauchement avec une séance existante'
      USING DETAIL = 'cette date chevauche une seance a venir de cet enseignant '
        || pg_catalog.json_build_object('classe', NULL, 'fuseau', v_g.timezone_iana)::text;
  END;

  INSERT INTO public.session_participants (session_id, profile_id, role)
  SELECT v_nouvelle, m.student_id, 'student'
    FROM public.groupe_membres m
   WHERE m.groupe_id = v_g.id AND m.left_at IS NULL;

  UPDATE public.seances_reportees
     SET seance_nouvelle_id = v_nouvelle,
         fixee_le = pg_catalog.clock_timestamp(),
         fixee_par = p_par,
         fixee_par_role = p_role
   WHERE id = v_r.id;

  -- H18 : la famille, l'eleve et l'enseignant lisent « nouvelle date fixee » (plus « seance deplacee ») ; l'enseignant
  -- qui l'a fixee lui-meme n'est pas prevenu de son propre geste (l'avis est en haut de son ecran).
  PERFORM private.notifier_classe(
    v_g.id, 'seance_reportee_fixee', p_session := v_nouvelle, p_instant := p_debut,
    p_enseignants := CASE WHEN p_role = 'enseignant' THEN NULL ELSE ARRAY[v_r.enseignant_titulaire_id] END,
    p_sans_enseignant := p_role = 'enseignant');
  PERFORM public.log_sensitive_access('seance_reportee_nouvelle_date', 'seances_reportees',
    v_r.id::text, pg_catalog.jsonb_build_object(
      'session_reportee', v_r.session_id, 'session_nouvelle', v_nouvelle,
      'debut', p_debut, 'enseignant', v_r.enseignant_titulaire_id, 'par_role', p_role));
  RETURN v_nouvelle;
END;
$function$;
REVOKE ALL ON FUNCTION private.seance_reportee_fixer(uuid, timestamptz, uuid, text)
  FROM PUBLIC, anon, authenticated, agent_ro;

-- Le geste de la direction (capacite seances.gerer, inchangee) ou du titulaire qui enseigne toujours la classe (H18 :
-- confirmer la date proposee ou en choisir une autre, au moins le preavis apres maintenant). Memes refus qu'avant, plus
-- « NouvelleDateTropProche ».
CREATE OR REPLACE FUNCTION public.fixer_nouvelle_date_seance(p_report uuid, p_debut timestamp with time zone)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_role text;
  v_preavis integer;
BEGIN
  IF coalesce(private.a_capacite('seances.gerer'), false) THEN
    v_role := 'direction';
  ELSIF coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false)
        AND EXISTS (SELECT 1 FROM public.seances_reportees r
                      JOIN public.groupes g ON g.id = r.groupe_id
                     WHERE r.id = p_report
                       AND r.enseignant_titulaire_id = auth.uid()
                       AND g.teacher_id = auth.uid()) THEN
    v_role := 'enseignant';
  ELSE
    RAISE EXCEPTION 'NouvelleDateNonAutorisee' USING ERRCODE = '42501';
  END IF;
  IF p_report IS NULL OR p_debut IS NULL THEN
    RAISE EXCEPTION 'NouvelleDateInvalide' USING ERRCODE = '22023';
  END IF;
  IF v_role = 'enseignant' THEN
    v_preavis := private.seances_reportees_reglage('seances_reportees.preavis_heures');
    IF p_debut < pg_catalog.now() + pg_catalog.make_interval(hours => v_preavis) THEN
      RAISE EXCEPTION 'NouvelleDateTropProche' USING ERRCODE = '22023',
        DETAIL = pg_catalog.json_build_object('heures', v_preavis)::text;
    END IF;
  END IF;
  RETURN private.seance_reportee_fixer(p_report, p_debut, auth.uid(), v_role);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. La famille prevenue une fois que l'enseignant n'est pas dans la salle (avant T+30).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.seance_attente_prevenir(p_session uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_groupe uuid;
  v_debut timestamptz;
  v_n integer;
BEGIN
  SELECT s.groupe_id, s.started_at INTO v_groupe, v_debut
    FROM public.sessions s
    JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
   WHERE s.id = p_session AND s.deleted_at IS NULL
     AND s.status IN ('planned', 'preflight', 'in_progress');
  IF v_groupe IS NULL THEN
    RETURN false;
  END IF;
  INSERT INTO public.seances_attente_prevenue (session_id) VALUES (p_session)
  ON CONFLICT (session_id) DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n = 0 THEN
    RETURN false;
  END IF;
  PERFORM private.notifier_classe(
    v_groupe, 'titulaire_en_retard', p_session := p_session, p_instant := v_debut,
    p_sans_enseignant := true);
  RETURN true;
END;
$function$;
REVOKE ALL ON FUNCTION private.seance_attente_prevenir(uuid) FROM PUBLIC, anon, authenticated, agent_ro;

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. Les lectures : la direction (au meme endroit, le planning), l'enseignant (« Aujourd'hui »), la famille (accueil).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.lister_seances_reportees()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'SeancesReporteesNonAutorisees' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(l ORDER BY l.debut, l.id)
      FROM (
        SELECT r.id, r.session_id, r.groupe_id, g.libelle AS classe,
               s.started_at AS debut, s.ended_at AS fin, g.timezone_iana AS fuseau,
               pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant,
               r.cree_le,
               -- H18 : ce que l'application fixera a l'echeance, l'echeance elle-meme, la relance.
               private.seance_reportee_proposition(r.id, pg_catalog.now()) AS proposee,
               r.echeance, r.relance_le
          FROM public.seances_reportees r
          JOIN public.sessions s ON s.id = r.session_id
          JOIN public.groupes g ON g.id = r.groupe_id
          LEFT JOIN public.profiles t ON t.id = r.enseignant_titulaire_id
         WHERE r.seance_nouvelle_id IS NULL
           AND g.ended_at IS NULL
         ORDER BY s.started_at, r.id
         LIMIT 100) l), '[]'::jsonb);
END;
$function$;

-- L'enseignant titulaire qui enseigne toujours la classe : ses seances reportees sans nouvelle date, la date proposee
-- (celle que l'application fixera a l'echeance), l'echeance et le preavis.
CREATE OR REPLACE FUNCTION public.mes_seances_reportees()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_preavis integer := private.seances_reportees_reglage('seances_reportees.preavis_heures');
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'SeancesReporteesNonAutorisees' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(l ORDER BY l.debut, l.id)
      FROM (
        SELECT r.id, r.session_id, r.groupe_id, g.libelle AS classe,
               s.started_at AS debut, s.ended_at AS fin, g.timezone_iana AS fuseau,
               private.seance_reportee_proposition(r.id, pg_catalog.now()) AS proposee,
               r.echeance, r.relance_le, v_preavis AS preavis_heures
          FROM public.seances_reportees r
          JOIN public.sessions s ON s.id = r.session_id
          JOIN public.groupes g ON g.id = r.groupe_id AND g.ended_at IS NULL AND g.etat = 'active'
         WHERE r.seance_nouvelle_id IS NULL
           -- Pilote, 18/12/2026 : un report d'avant H18 (sans echeance) reste a la direction seule, comme avant H18 ;
           -- l'application ne lui a promis aucune date.
           AND r.echeance IS NOT NULL
           AND r.enseignant_titulaire_id = auth.uid()
           AND g.teacher_id = auth.uid()
         ORDER BY s.started_at, r.id
         LIMIT 20) l), '[]'::jsonb);
END;
$function$;
REVOKE ALL ON FUNCTION public.mes_seances_reportees() FROM PUBLIC, anon, agent_ro;
GRANT EXECUTE ON FUNCTION public.mes_seances_reportees() TO authenticated;

-- La famille : chaque seance reportee d'une classe de ses eleves (l'eleve lui-meme, ou les eleves du foyer du tuteur),
-- tant que la nouvelle date n'est pas fixee, puis tant que la nouvelle seance n'est pas passee. Qui l'a fixee et quand :
-- la meme phrase partout. Jamais le nom d'un enseignant ni celui d'un autre eleve.
CREATE OR REPLACE FUNCTION public.seances_reportees_famille()
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false) THEN
    RAISE EXCEPTION 'SeancesReporteesNonAutorisees' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(l ORDER BY l.debut, l.id)
      FROM (
        SELECT r.id, r.groupe_id, g.libelle AS classe,
               s.started_at AS debut, g.timezone_iana AS fuseau,
               n.started_at AS nouvelle_debut, r.fixee_le,
               -- Un report fixe avant H18 l'a ete par la direction (seule a pouvoir le faire).
               CASE WHEN r.fixee_le IS NULL THEN NULL
                    ELSE coalesce(r.fixee_par_role, 'direction') END AS fixee_par,
               (SELECT pg_catalog.jsonb_agg(m.student_id ORDER BY m.student_id)
                  FROM public.groupe_membres m
                 WHERE m.groupe_id = r.groupe_id AND m.left_at IS NULL
                   AND (m.student_id = auth.uid() OR public.est_du_foyer(m.student_id))) AS eleves
          FROM public.seances_reportees r
          JOIN public.sessions s ON s.id = r.session_id
          JOIN public.groupes g ON g.id = r.groupe_id AND g.ended_at IS NULL
          LEFT JOIN public.sessions n ON n.id = r.seance_nouvelle_id
         WHERE EXISTS (SELECT 1 FROM public.groupe_membres m
                        WHERE m.groupe_id = r.groupe_id AND m.left_at IS NULL
                          AND (m.student_id = auth.uid() OR public.est_du_foyer(m.student_id)))
           -- Pilote, 18/12/2026 : un report d'avant H18 sans nouvelle date (sans echeance) n'est pas montre a la famille :
           -- aucune date ne lui a ete promise ; la direction le lit dans le planning, comme avant H18. Une fois date par
           -- la direction, la famille lit la nouvelle date.
           AND ((r.seance_nouvelle_id IS NULL AND r.echeance IS NOT NULL)
                OR (n.deleted_at IS NULL AND n.status IN ('planned', 'preflight', 'in_progress')
                    AND n.ended_at > pg_catalog.now()))
         ORDER BY s.started_at, r.id
         LIMIT 20) l), '[]'::jsonb);
END;
$function$;
REVOKE ALL ON FUNCTION public.seances_reportees_famille() FROM PUBLIC, anon, agent_ro;
GRANT EXECUTE ON FUNCTION public.seances_reportees_famille() TO authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. Le declencheur des familles (corps de production du 18/12, md5 verifie, recopie puis complete).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.notifier_classe_remplacements()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_groupe uuid;
  v_debut timestamptz;
BEGIN
  SELECT s.groupe_id, s.started_at INTO v_groupe, v_debut
    FROM public.sessions s
   WHERE s.id = NEW.session_id AND s.deleted_at IS NULL;
  IF v_groupe IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = v_groupe AND g.ended_at IS NULL) THEN
    RETURN NULL;
  END IF;
  -- A3 (31/10/2026) : seance deja commencee, les mots changent (restez dans
  -- la salle) et la direction est prevenue du retard.
  IF v_debut <= pg_catalog.now() THEN
    -- H18 (18/12/2026) : une seule phrase par fait pour la famille. L'absence automatique n'existe qu'avec un remplacant
    -- pret, pris dans la meme transaction : la famille lit « un remplacant arrive », jamais d'abord « personne ».
    -- L'absence declaree a la main ne previent la famille qu'une fois par seance (private.seance_attente_prevenir,
    -- le meme marqueur que l'echeance sans remplacant pret).
    IF NEW.evenement <> 'absence_declaree' THEN
      PERFORM private.notifier_classe(
        v_groupe, 'remplacant_arrive',
        p_session := NEW.session_id, p_instant := v_debut,
        p_sans_enseignant := true);
    ELSIF NEW.origine IS DISTINCT FROM 'auto' THEN
      PERFORM private.seance_attente_prevenir(NEW.session_id);
    END IF;
    IF NEW.evenement = 'absence_declaree' THEN
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      SELECT p.id, 'titulaire_en_retard',
             pg_catalog.jsonb_build_object('session_id', NEW.session_id,
               'groupe_id', v_groupe, 'portee', 'direction'),
             '/admin/operations/planning'
        FROM public.profiles p
       WHERE p.role = 'admin' AND p.deleted_at IS NULL
         AND p.account_status = 'active'
         AND (p.access_until IS NULL OR p.access_until > pg_catalog.now());
    END IF;
    RETURN NULL;
  END IF;
  PERFORM private.notifier_classe(
    v_groupe,
    CASE WHEN NEW.evenement = 'absence_declaree' THEN 'enseignante_absente'
         ELSE 'remplacement_pris' END,
    p_session := NEW.session_id, p_instant := v_debut,
    p_sans_enseignant := true);
  RETURN NULL;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 9. Le passage de chaque minute : la sortie rapide (etape f ajoutee) puis le passage lui-meme (corps de production du
--    18/12, md5 verifie, recopie puis complete : etape c, etape e, etape f).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.remplacement_auto_a_faire(p_maintenant timestamp with time zone, p_avert integer, p_alerte integer, p_non_tenue integer)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    -- a, a-bis, c, d : seance commencee depuis le plus petit seuil, pas finie (a-bis, H2 : un nouveau cycle ne
    -- s'ouvre que dans cette fenetre).
    -- e : seance commencee depuis seance_non_tenue (finie ou non), pas reportee.
    SELECT 1
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.teacher_id IS NOT NULL
       AND ((s.started_at + pg_catalog.make_interval(mins => LEAST(p_avert, p_alerte)) <= p_maintenant
             AND s.ended_at > p_maintenant)
            OR (s.started_at + pg_catalog.make_interval(mins => p_non_tenue) <= p_maintenant
                AND NOT EXISTS (SELECT 1 FROM public.seances_reportees x WHERE x.session_id = s.id)))
  ) OR EXISTS (
    -- b : une pre-alerte du cycle courant encore ouverte, sur une seance ouverte pas finie (H2 : bornee comme la boucle
    -- b ; le statut fait passer par l'index sessions_status_ix, jamais par toutes les seances passees).
    SELECT 1
      FROM public.sessions s
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
  ) OR EXISTS (
    -- f (H18, 18/12/2026) : une seance reportee sans nouvelle date dont l'echeance est passee, pas encore relancee, dans
    -- une classe ouverte (l'index partiel seances_reportees_echeance_idx).
    SELECT 1
      FROM public.seances_reportees r
      JOIN public.groupes g ON g.id = r.groupe_id AND g.ended_at IS NULL
     WHERE r.seance_nouvelle_id IS NULL AND r.relance_le IS NULL
       AND r.echeance IS NOT NULL AND r.echeance <= p_maintenant
  );
$function$;

CREATE OR REPLACE FUNCTION private.remplacement_auto_passer(p_maintenant timestamp with time zone)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_avert integer := private.remplacement_reglage('remplacement.avertissement_minutes');
  v_perte integer := private.remplacement_reglage('remplacement.perte_acces_minutes');
  v_objectif integer := private.remplacement_reglage('remplacement.debut_remplacant_minutes');
  v_s record;
  v_pret uuid;
  v_pre_alertes integer := 0;
  v_inutiles integer := 0;
  v_absences integer := 0;
  v_prises integer := 0;
  v_erreurs integer := 0;
  -- A3-bis (02/11/2026).
  v_alerte integer := private.remplacement_reglage('remplacement.alerte_direction_minutes');
  v_tardive integer := private.remplacement_reglage('remplacement.seance_tardive_minutes');
  v_alertes integer := 0;
  v_dir record;
  -- SNT (03/11/2026).
  v_non_tenue integer := private.remplacement_reglage('remplacement.seance_non_tenue_minutes');
  v_reportees integer := 0;
  v_report uuid;
  v_remplacant uuid;
  -- H2 (17/12/2026).
  v_cycle smallint;
  v_echeance timestamptz;
  v_n integer;
  -- H18 (18/12/2026).
  v_delai integer := private.seances_reportees_reglage('seances_reportees.delai_heures');
  v_preavis integer := private.seances_reportees_reglage('seances_reportees.preavis_heures');
  v_r record;
  v_date timestamptz;
BEGIN
  IF p_maintenant IS NULL THEN
    RAISE EXCEPTION 'instant de reference obligatoire' USING ERRCODE = '22023';
  END IF;
  IF NOT (v_avert < v_perte AND v_perte < v_objectif) THEN
    RAISE EXCEPTION 'reglages remplacement.* incoherents' USING ERRCODE = '22023';
  END IF;
  -- HARMONISATION-A : rien dans aucune fenetre, sortie aussitot.
  IF NOT private.remplacement_auto_a_faire(p_maintenant, v_avert, v_alerte, v_non_tenue) THEN
    RETURN pg_catalog.jsonb_build_object(
      'reportees', 0, 'alertes_direction', 0,
      'pre_alertes', 0, 'inutiles', 0,
      'absences', 0, 'prises', 0, 'erreurs', 0);
  END IF;

  -- a et a-bis (H2). A partir de T + avertissement et jusqu'a la fin prevue, aucun remplacant pris, aucun cycle
  -- ouvert, titulaire non present : un cycle s'ouvre (le premier, ou le suivant apres un retour puis une nouvelle
  -- sortie). Le titulaire est prevenu de l'echeance ; pre-alerte aux enseignants candidats. Un cycle ne s'ouvre que si
  -- son echeance tombe avant la fin prevue (sinon aucun remplacant ne pourrait commencer).
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.groupe_id, s.ended_at
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_avert) <= p_maintenant
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND NOT EXISTS (
         SELECT 1 FROM public.remplacements_preparation pa
          WHERE pa.session_id = s.id AND pa.evenement = 'pre_alerte'
            AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                             WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile'
                               AND x.cycle = pa.cycle))
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = v_s.id)
         OR EXISTS (SELECT 1 FROM public.remplacements_preparation pa
                     WHERE pa.session_id = v_s.id AND pa.evenement = 'pre_alerte'
                       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                                        WHERE x.session_id = v_s.id AND x.evenement = 'remplacement_inutile'
                                          AND x.cycle = pa.cycle))
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant) THEN
        CONTINUE;
      END IF;
      v_echeance := private.remplacement_echeance(v_s.id, p_maintenant, v_avert, v_perte);
      IF v_echeance >= v_s.ended_at THEN
        CONTINUE;
      END IF;
      v_cycle := private.remplacement_cycle(v_s.id) + 1;
      INSERT INTO public.remplacements_preparation (session_id, evenement, cycle, cree_le)
      VALUES (v_s.id, 'pre_alerte', v_cycle, p_maintenant);
      IF v_echeance > p_maintenant THEN
        INSERT INTO public.notifications (destinataire, evenement, params, destination)
        VALUES (v_s.teacher_id, 'remplacement_avertissement',
                pg_catalog.jsonb_build_object('session_id', v_s.id, 'groupe_id', v_s.groupe_id,
                  'minutes', (pg_catalog.ceil(extract(epoch FROM (v_echeance - p_maintenant)) / 60))::integer::text,
                  'cycle', v_cycle),
                '/enseignant/journee');
      END IF;
      INSERT INTO public.notifications (destinataire, evenement, params, destination)
      SELECT p.id, 'remplacement_pre_alerte',
             pg_catalog.jsonb_build_object('session_id', v_s.id, 'cycle', v_cycle),
             '/enseignant/journee/remplacements'
        FROM public.profiles p
       WHERE p.role = 'teacher' AND p.id <> v_s.teacher_id
         AND p.account_status = 'active' AND p.deleted_at IS NULL
         AND private.remplacement_candidat(v_s.id, p.id);
      PERFORM public.log_sensitive_access('replacement_pre_alert', 'remplacements_preparation',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'avertissement_minutes', v_avert, 'perte_acces_minutes', v_perte, 'cycle', v_cycle,
          'echeance', v_echeance));
      v_pre_alertes := v_pre_alertes + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'pre-alerte de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- b. Le titulaire est revenu (present sans interruption depuis le delai) pendant la pre-alerte du cycle courant :
  --    remplacement inutile pour ce cycle, l'enseignant pret de ce cycle est prevenu. Un passage de quelques secondes ne
  --    ferme rien.
  FOR v_s IN
    SELECT s.id, pa.cycle
      FROM public.sessions s
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND private.enseignant_revenu(s.id, s.teacher_id, p_maintenant)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      INSERT INTO public.remplacements_preparation (session_id, evenement, cycle)
      VALUES (v_s.id, 'remplacement_inutile', v_s.cycle)
      ON CONFLICT (session_id, evenement, cycle) DO NOTHING;
      IF FOUND THEN
        INSERT INTO public.notifications (destinataire, evenement, params, destination)
        SELECT p.enseignant_id, 'remplacement_inutile',
               pg_catalog.jsonb_build_object('session_id', v_s.id, 'cycle', v_s.cycle),
               '/enseignant/journee/remplacements'
          FROM public.remplacements_preparation p
         WHERE p.session_id = v_s.id AND p.evenement = 'pret' AND p.cycle = v_s.cycle;
        v_inutiles := v_inutiles + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'fin de pre-alerte de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- c. Echeance du cycle courant (T + perte au cycle 1 d'un titulaire jamais entre ; pre-alerte + (perte -
  --    avertissement) apres une sortie) : titulaire toujours absent. Absence automatique ; l'enseignant pret du cycle,
  --    s'il est toujours candidat, devient remplacant ; sinon l'offre reste ouverte. Les familles, les eleves et la
  --    direction sont prevenus par le declencheur des familles.
  FOR v_s IN
    SELECT s.id, s.teacher_id, pa.cycle, pa.cree_le AS pre_alerte_le
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      JOIN public.remplacements_preparation pa ON pa.session_id = s.id AND pa.evenement = 'pre_alerte'
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       -- L'echeance n'est jamais avant T + perte : premier filtre, avant le calcul exact ci-dessous.
       AND s.started_at + pg_catalog.make_interval(mins => v_perte) <= p_maintenant
       -- A3-bis : seance creee moins de v_tardive minutes avant son debut.
       AND s.created_at < s.started_at - pg_catalog.make_interval(mins => v_tardive)
       AND s.ended_at > p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s.id)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation x
                        WHERE x.session_id = s.id AND x.evenement = 'remplacement_inutile' AND x.cycle = pa.cycle)
       AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation y
                        WHERE y.session_id = s.id AND y.cycle > pa.cycle)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF private.remplacement_echeance(v_s.id, v_s.pre_alerte_le, v_avert, v_perte) > p_maintenant
         OR private.enseignant_present(v_s.id, v_s.teacher_id, p_maintenant)
         OR EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = v_s.id)
         OR EXISTS (SELECT 1 FROM public.remplacements_preparation x
                     WHERE x.session_id = v_s.id AND x.evenement = 'remplacement_inutile'
                       AND x.cycle = v_s.cycle) THEN
        CONTINUE;
      END IF;
      -- A3-bis (02/11/2026) : jamais ecarter le titulaire sans remplacant
      -- pret. Sans enseignant pret et candidat, rien n'est pose : le
      -- titulaire peut encore entrer, la preparation reste ouverte.
      SELECT p.enseignant_id INTO v_pret FROM public.remplacements_preparation p
       WHERE p.session_id = v_s.id AND p.evenement = 'pret' AND p.cycle = v_s.cycle;
      IF v_pret IS NULL OR NOT private.remplacement_candidat(v_s.id, v_pret) THEN
        -- H18 (18/12/2026) : le titulaire a perdu la seance et personne n'est pret. La famille (l'eleve, son tuteur)
        -- lit une seule phrase vraie, une seule fois par seance : l'enseignant n'est pas dans la salle, un remplacant
        -- est recherche. Rien avant cette echeance (le titulaire peut encore entrer) ; « un remplacant arrive » suivra
        -- s'il en vient un (declencheur des familles), « seance reportee » sinon (e).
        PERFORM private.seance_attente_prevenir(v_s.id);
        CONTINUE;
      END IF;
      INSERT INTO public.remplacements_seance
        (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
      VALUES (v_s.id, 'absence_declaree', v_s.teacher_id, v_s.teacher_id,
              pg_catalog.md5('remplacement-auto-absence:' || v_s.id::text)::uuid, 'auto');
      PERFORM public.log_sensitive_access('replacement_absence_auto', 'remplacements_seance',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'perte_acces_minutes', v_perte, 'cycle', v_s.cycle));
      v_absences := v_absences + 1;
      INSERT INTO public.remplacements_seance
        (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id,
         acteur_id, cle_idempotence, origine)
      VALUES (v_s.id, 'remplacement_pris', v_s.teacher_id, v_pret, v_pret,
              pg_catalog.md5('remplacement-auto-pris:' || v_s.id::text)::uuid, 'auto');
      PERFORM public.log_sensitive_access('replacement_claimed', 'remplacements_seance',
        v_s.id::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'enseignant_pret', true, 'cycle', v_s.cycle));
      v_prises := v_prises + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'absence automatique de la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- d. A3-bis (02/11/2026) : T + alerte_direction, ni le titulaire ni le remplacant ne sont presents (H2 : presents,
  --    plus "entres une fois"), et l'enseignant de la seance n'est pas sorti depuis le debut (cette sortie-la est deja
  --    signalee par private.as_sorties_enseignant : pas deux alertes pour un fait). Une notification a chaque compte de
  --    la direction, une seule fois par seance ; le courriel suit, la porte des courriels (H3) decide. Aucun verrou :
  --    rien n'est ecrit dans la seance.
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.started_at, g.libelle, g.timezone_iana,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN public.profiles t ON t.id = s.teacher_id
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_alerte) <= p_maintenant
       AND s.ended_at > p_maintenant
       AND NOT private.enseignant_present(s.id, s.teacher_id, p_maintenant)
       AND NOT coalesce(private.enseignant_present(s.id, (
             SELECT r.enseignant_remplacant_id FROM public.remplacements_seance r
              WHERE r.session_id = s.id
                AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
              ORDER BY r.cree_le DESC, r.id DESC
              LIMIT 1), p_maintenant), false)
       AND NOT EXISTS (
         SELECT 1 FROM private.enseignant_connexion(
                  s.id, private.c29_enseignant_effectif_session(s.id), p_maintenant) c
          WHERE c.fermee_le >= s.started_at)
     ORDER BY s.started_at, s.id
  LOOP
    BEGIN
      FOR v_dir IN
        SELECT p.id, h.timezone
          FROM public.profiles p
          LEFT JOIN public.households h ON h.id = p.household_id
         WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      LOOP
        -- PUSH-1 (07/11/2026) : l'alerte dans l'application (et en push), une fois par seance et par personne. Posee
        -- d'abord et comptee (H2) : depuis H3, la porte des courriels la pose aussi et ne cree plus de courriel.
        BEGIN
          v_n := private.push1_ajouter(v_dir.id, 'remplacement_personne_en_salle',
            pg_catalog.jsonb_build_object('session_id', v_s.id, 'portee', 'direction'),
            '/admin/operations/planning', v_s.id::text);
          v_alertes := v_alertes + coalesce(v_n, 0);
        EXCEPTION WHEN OTHERS THEN
          PERFORM private.push1_journaliser('remplacement_personne_en_salle', v_s.id::text, SQLSTATE);
        END;
        PERFORM public.courriel_enfiler(
          'classes', 'remplacement_personne_en_salle',
          public.courriel_adresse_profil(v_dir.id), v_dir.id,
          pg_catalog.jsonb_build_object(
            'session_id', v_s.id,
            'classe', v_s.libelle,
            'enseignant', nullif(v_s.enseignant, ''),
            'debut_local', pg_catalog.to_char(
              v_s.started_at AT TIME ZONE coalesce(v_dir.timezone, v_s.timezone_iana, 'UTC'),
              'YYYY-MM-DD"T"HH24:MI:SS')),
          'a3bis-alerte:' || v_s.id::text || ':' || v_dir.id::text);
      END LOOP;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'alerte a la direction pour la seance % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- e. SNT (03/11/2026) : T + seance_non_tenue, la seance n'est pas tenue (H2 : presence reelle,
  --    private.snt_seance_tenue ; une entree de quelques secondes ne la tient plus). Le report est ecrit (une ligne, une
  --    seule fois), puis la seance passe en teacher_absent ; la classe et la direction sont prevenues. Le verrou de la
  --    seance est celui sous lequel le jeton enseignant est emis ; la tenue est revue apres.
  FOR v_s IN
    SELECT s.id, s.teacher_id, s.groupe_id, s.started_at, g.libelle, g.timezone_iana,
           pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) AS enseignant
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL
      LEFT JOIN public.profiles t ON t.id = s.teacher_id
     WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
       AND NOT private.session_en_fermeture(s.started_at, s.groupe_id)
       AND s.teacher_id IS NOT NULL
       AND s.started_at + pg_catalog.make_interval(mins => v_non_tenue) <= p_maintenant
       AND NOT EXISTS (SELECT 1 FROM public.seances_reportees x WHERE x.session_id = s.id)
     ORDER BY s.started_at, s.id
       FOR UPDATE OF s SKIP LOCKED
  LOOP
    BEGIN
      IF private.snt_seance_tenue(v_s.id, p_maintenant) THEN
        CONTINUE;
      END IF;
      -- H2 : le report d'abord (la garde des statuts le lit), puis le statut ; un echec annule les deux.
      v_report := NULL;
      -- H18 (18/12/2026) : le report porte son echeance (seances_reportees.delai_heures apres le report) ; passe ce
      -- delai, l'application fixe elle-meme la date proposee (f). La date proposee est calculee apres l'echeance et le
      -- preavis (seances_reportees.preavis_heures) : la famille la connait toujours au moins le preavis avant.
      INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id, echeance)
      VALUES (v_s.id, v_s.groupe_id, v_s.teacher_id,
              p_maintenant + pg_catalog.make_interval(hours => v_delai))
      ON CONFLICT (session_id) DO NOTHING
      RETURNING id INTO v_report;
      IF v_report IS NULL THEN
        CONTINUE;
      END IF;
      UPDATE public.sessions SET status = 'teacher_absent'
       WHERE id = v_s.id AND status IN ('planned', 'preflight', 'in_progress');
      IF NOT FOUND THEN
        RAISE EXCEPTION 'statut de la seance % deja change', v_s.id;
      END IF;
      v_remplacant := NULL;
      SELECT r.enseignant_remplacant_id INTO v_remplacant
        FROM public.remplacements_seance r
       WHERE r.session_id = v_s.id
         AND r.evenement IN ('remplacement_pris', 'remplacement_designe_admin')
       ORDER BY r.cree_le DESC, r.id DESC
       LIMIT 1;
      PERFORM private.notifier_classe(
        v_s.groupe_id, 'seance_reportee',
        p_session := v_s.id, p_instant := v_s.started_at,
        p_enseignants := CASE WHEN v_remplacant IS NULL THEN NULL ELSE ARRAY[v_remplacant] END);
      -- La direction : la porte des courriels (H3) en fait une notification "seance_reportee" de portee direction
      -- (cloche et push), sans courriel ; aucun second appel ici.
      FOR v_dir IN
        SELECT p.id, h.timezone
          FROM public.profiles p
          LEFT JOIN public.households h ON h.id = p.household_id
         WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      LOOP
        PERFORM public.courriel_enfiler(
          'classes', 'seance_reportee_direction',
          public.courriel_adresse_profil(v_dir.id), v_dir.id,
          pg_catalog.jsonb_build_object(
            'session_id', v_s.id,
            'classe', v_s.libelle,
            'enseignant', nullif(v_s.enseignant, ''),
            'minutes', v_non_tenue::text,
            'debut_local', pg_catalog.to_char(
              v_s.started_at AT TIME ZONE coalesce(v_dir.timezone, v_s.timezone_iana, 'UTC'),
              'YYYY-MM-DD"T"HH24:MI:SS')),
          'snt-report:' || v_s.id::text || ':' || v_dir.id::text);
      END LOOP;
      PERFORM public.log_sensitive_access('seance_reportee_auto', 'seances_reportees',
        v_report::text, pg_catalog.jsonb_build_object('session_id', v_s.id, 'automatique', true,
          'seance_non_tenue_minutes', v_non_tenue, 'remplacant_pris', v_remplacant IS NOT NULL));
      -- H18 : la date proposee a l'enseignant (une seule fois, ecrite sur le report). Sans date libre dans la borne de
      -- recherche, rien n'est propose : l'echeance passee, la direction est relancee (f).
      UPDATE public.seances_reportees
         SET date_proposee = private.seance_reportee_proposer(
               v_report, p_maintenant + pg_catalog.make_interval(hours => v_delai + v_preavis))
       WHERE id = v_report;
      v_reportees := v_reportees + 1;
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'report de la seance non tenue % impossible : %', v_s.id, SQLERRM;
    END;
  END LOOP;

  -- f. H18 (18/12/2026) : une seance reportee n'attend jamais sa nouvelle date au-dela de son echeance. Passe ce delai
  --    sans geste de l'enseignant ni de la direction, l'application fixe la date proposee (ou, si elle n'est plus libre
  --    ou plus assez loin, la premiere date libre apres le preavis), avec le titulaire qui enseigne toujours la classe.
  --    Sinon (classe sans ce titulaire, aucune date libre, refus) : la direction est relancee une seule fois, et la
  --    seance reste dans sa liste jusqu'a ce qu'elle la fixe.
  FOR v_r IN
    SELECT r.id, r.session_id, r.groupe_id, r.enseignant_titulaire_id, g.libelle, g.timezone_iana,
           g.etat, g.teacher_id AS enseignant_classe, s.started_at
      FROM public.seances_reportees r
      JOIN public.groupes g ON g.id = r.groupe_id AND g.ended_at IS NULL
      JOIN public.sessions s ON s.id = r.session_id
     WHERE r.seance_nouvelle_id IS NULL AND r.relance_le IS NULL
       AND r.echeance IS NOT NULL AND r.echeance <= p_maintenant
     ORDER BY r.echeance, r.id
       FOR UPDATE OF r SKIP LOCKED
  LOOP
    BEGIN
      v_date := NULL;
      IF v_r.etat = 'active' AND v_r.enseignant_classe = v_r.enseignant_titulaire_id
         AND EXISTS (SELECT 1 FROM public.profiles p
                      WHERE p.id = v_r.enseignant_titulaire_id AND p.deleted_at IS NULL
                        AND p.account_status = 'active') THEN
        v_date := private.seance_reportee_proposition(v_r.id, p_maintenant);
      END IF;
      IF v_date IS NOT NULL THEN
        BEGIN
          PERFORM private.seance_reportee_fixer(v_r.id, v_date, NULL, 'application');
          CONTINUE;
        EXCEPTION WHEN OTHERS THEN
          RAISE WARNING 'nouvelle date automatique de la seance reportee % impossible : %', v_r.id, SQLERRM;
        END;
      END IF;
      UPDATE public.seances_reportees SET relance_le = pg_catalog.clock_timestamp() WHERE id = v_r.id;
      FOR v_dir IN
        SELECT p.id, h.timezone
          FROM public.profiles p
          LEFT JOIN public.households h ON h.id = p.household_id
         WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active'
           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
      LOOP
        PERFORM private.push1_ajouter(v_dir.id, 'seance_reportee_sans_date',
          pg_catalog.jsonb_build_object(
            'session_id', v_r.session_id, 'groupe_id', v_r.groupe_id, 'portee', 'direction',
            'classe', nullif(pg_catalog.btrim(v_r.libelle), ''),
            'debut_local', pg_catalog.to_char(
              v_r.started_at AT TIME ZONE coalesce(v_dir.timezone, v_r.timezone_iana, 'UTC'),
              'YYYY-MM-DD"T"HH24:MI:SS'),
            'fuseau', coalesce(v_dir.timezone, v_r.timezone_iana, 'UTC')),
          '/admin/operations/planning', 'h18-sans-date:' || v_r.id::text);
      END LOOP;
      PERFORM public.log_sensitive_access('seance_reportee_relance', 'seances_reportees',
        v_r.id::text, pg_catalog.jsonb_build_object('session_id', v_r.session_id, 'automatique', true,
          'delai_heures', v_delai));
    EXCEPTION WHEN OTHERS THEN
      v_erreurs := v_erreurs + 1;
      RAISE WARNING 'relance de la seance reportee % impossible : %', v_r.id, SQLERRM;
    END;
  END LOOP;

  RETURN pg_catalog.jsonb_build_object(
    'reportees', v_reportees,
    'alertes_direction', v_alertes,
    'pre_alertes', v_pre_alertes, 'inutiles', v_inutiles,
    'absences', v_absences, 'prises', v_prises, 'erreurs', v_erreurs);
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 10. Postflight : les objets sont la, les droits justes, les fonctions de ce lot ont les corps attendus.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF (SELECT pg_catalog.count(*) FROM public.app_config
       WHERE key IN ('seances_reportees.delai_heures', 'seances_reportees.preavis_heures')) <> 2 THEN
    RAISE EXCEPTION 'H18 postflight : reglages absents';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_attribute a
       WHERE a.attrelid = 'public.seances_reportees'::pg_catalog.regclass AND NOT a.attisdropped
         AND a.attname IN ('echeance', 'date_proposee', 'fixee_par_role', 'relance_le')) <> 4 THEN
    RAISE EXCEPTION 'H18 postflight : colonnes du report absentes';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
           WHERE c.oid = 'public.seances_attente_prevenue'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'H18 postflight : RLS absente sur seances_attente_prevenue';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                    AND c.conname = 'notifications_evenement_check' AND c.convalidated
                    AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), '''seance_reportee_sans_date''') > 0)
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                     WHERE c.conrelid = 'public.seances_reportees'::pg_catalog.regclass
                       AND c.conname = 'seances_reportees_fixee_check' AND c.convalidated
                       AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), 'application') > 0) THEN
    RAISE EXCEPTION 'H18 postflight : CHECK non reecrit';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['public.mes_seances_reportees()', 'public.seances_reportees_famille()',
                             'public.lister_seances_reportees()', 'public.fixer_nouvelle_date_seance(uuid,timestamptz)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H18 postflight : droits inattendus sur %', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY['private.seance_reportee_fixer(uuid,timestamptz,uuid,text)',
                             'private.seance_reportee_proposer(uuid,timestamptz)',
                             'private.seance_reportee_proposition(uuid,timestamptz)',
                             'private.seance_reportee_libre(uuid,timestamptz)',
                             'private.seance_attente_prevenir(uuid)',
                             'private.seances_reportees_reglage(text)',
                             'private.remplacement_auto_passer(timestamptz)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H18 postflight : % ouverte a un client', v_f;
    END IF;
  END LOOP;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.remplacement_auto_passer(timestamptz)'::pg_catalog.regprocedure) <> '2ab819630d7e4b8265924f67c9833a5b'
     OR (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
          WHERE p.oid = 'public.fixer_nouvelle_date_seance(uuid,timestamptz)'::pg_catalog.regprocedure) <> 'cdfc1ec678383d85fbaa890bf80d9e41' THEN
    RAISE EXCEPTION 'H18 postflight : corps inattendu apres installation';
  END IF;
END
$postflight$;
