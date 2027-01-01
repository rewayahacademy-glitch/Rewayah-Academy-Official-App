-- L'ABSENCE ANNONCEE D'UN ELEVE (directeur, 01/01/2027 : « le système ne permet pas de noter cela (à corriger) »).
-- Une classe d'un seul eleve, qui avait prevenu : l'enseignante a ete avertie, un remplacant cherche, la seance notee
-- « enseignant absent » et reportee. C'etait faux.
--   1. La direction note l'absence d'un eleve, du … au … (jours de la famille, dernier jour compris), motif facultatif,
--      modifiable et annulable. Meme forme que l'absence de l'enseignant (20261211295000).
--   2. Une seule porte, celle de H18-BIS : private.seance_sans_eleve repond 'absence_annoncee' quand tous les eleves qui
--      peuvent entrer ont prevenu. Ni avertissement, ni pre-alerte, ni remplacant, ni « enseignant absent », ni report.
--   3. La presence se deduit : jamais entre et absence annoncee = « excusee » (lue « Absent, prevenu »). Rien n'est copie.
--      Un eleve venu quand meme est present. La paie ne change pas (private.pai_poids_eleves : le meme poids qu'un absent).
--   4. corriger_seance_eleve_absent : une seance passee notee a tort « enseignant absent ».
-- Argent : aucune regle neuve. La famille ne note pas elle-meme l'absence dans ce lot.
-- Deux CHECK sont reecrits (seule exception admise : DROP CONSTRAINT puis ADD dans la meme instruction). Aucun autre
-- effacement. Rejouable, sans BEGIN ni COMMIT. Scenario : supabase/tests/scenarios_absence_annoncee.sql.
SET LOCAL lock_timeout = '5s';

-- 1. Les deux CHECK ------------------------------------------------------------------------------------------
DO $checks$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
                 WHERE k.conrelid = 'public.notifications'::pg_catalog.regclass AND k.conname = 'notifications_evenement_check');
  v_mo text := (SELECT pg_catalog.pg_get_constraintdef(k.oid) FROM pg_catalog.pg_constraint k
                 WHERE k.conrelid = 'public.seances_sans_eleve'::pg_catalog.regclass AND k.conname = 'seances_sans_eleve_motif_check');
BEGIN
  IF v_ev IS NULL OR v_ev !~ '^CHECK \(.*\)$' OR v_mo IS NULL THEN
    RAISE EXCEPTION 'ABSENCE-ELEVE : forme inattendue d''une contrainte';
  END IF;
  IF pg_catalog.strpos(v_ev, '''eleve_absent_annonce''') = 0 THEN
    EXECUTE pg_catalog.format('ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'eleve_absent_annonce');
    ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
  END IF;
  IF pg_catalog.strpos(v_mo, '''absence_annoncee''') = 0 THEN
    ALTER TABLE public.seances_sans_eleve DROP CONSTRAINT seances_sans_eleve_motif_check,
      ADD CONSTRAINT seances_sans_eleve_motif_check CHECK (motif IN ('acces_suspendu', 'aucun_eleve', 'absence_annoncee'));
  END IF;
END
$checks$;
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES ('eleve_absent_annonce', '*', false)
ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie) VALUES ('eleve_absent_annonce', 'classes')
ON CONFLICT (evenement) DO NOTHING;

-- 2. La table ------------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.absences_eleve (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  eleve_id uuid NOT NULL REFERENCES public.profiles(id),
  du date NOT NULL,
  au date NOT NULL,
  fuseau text NOT NULL,
  debut_le timestamptz NOT NULL,
  fin_le timestamptz NOT NULL,
  motif text,
  origine text NOT NULL DEFAULT 'direction',
  notee_par uuid NOT NULL REFERENCES public.profiles(id),
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  modifiee_le timestamptz,
  modifiee_par uuid REFERENCES public.profiles(id),
  annulee_le timestamptz,
  annulee_par uuid REFERENCES public.profiles(id),
  CONSTRAINT absences_eleve_dates CHECK (au >= du AND fin_le > debut_le),
  CONSTRAINT absences_eleve_motif CHECK (motif IS NULL OR pg_catalog.length(motif) BETWEEN 1 AND 200),
  CONSTRAINT absences_eleve_origine CHECK (origine IN ('direction', 'correction'))
);
CREATE INDEX IF NOT EXISTS absences_eleve_actives ON public.absences_eleve (eleve_id, fin_le) WHERE annulee_le IS NULL;
COMMENT ON TABLE public.absences_eleve IS
  'ABSENCE-ELEVE : une absence annoncee d''un eleve, du premier au dernier jour compris (jours du fuseau de sa famille). Ecrite par noter_, modifier_, annuler_absence_eleve et corriger_seance_eleve_absent seulement. Aucune policy. Le motif n''est lu que par la direction.';
ALTER TABLE public.absences_eleve ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.absences_eleve FROM PUBLIC, anon, authenticated, service_role;

ALTER TABLE public.seances_reportees ADD COLUMN IF NOT EXISTS annule_le timestamptz;
ALTER TABLE public.seances_reportees ADD COLUMN IF NOT EXISTS annule_par uuid REFERENCES public.profiles(id);
COMMENT ON COLUMN public.seances_reportees.annule_le IS
  'ABSENCE-ELEVE : le report est annule (la seance etait sans eleve, pas sans enseignant) ; plus aucune date a fixer.';

-- 3. Les outils ----------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.absence_eleve_fuseau(p_eleve uuid)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce(
    (SELECT h.timezone FROM public.profiles p JOIN public.households h ON h.id = p.household_id
      WHERE p.id = p_eleve AND app_private.fuseau_connu(h.timezone)),
    (SELECT g.timezone_iana FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
      WHERE m.student_id = p_eleve AND m.left_at IS NULL AND g.ended_at IS NULL
        AND app_private.fuseau_connu(g.timezone_iana)
      ORDER BY m.joined_at LIMIT 1),
    'Asia/Riyadh');
$$;

CREATE OR REPLACE FUNCTION private.absence_eleve_couvre(p_eleve uuid, p_instant timestamptz)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.absences_eleve a
                  WHERE a.eleve_id = p_eleve AND a.annulee_le IS NULL
                    AND a.debut_le <= p_instant AND a.fin_le > p_instant);
$$;

-- Les seances pas finies qui commencent dans les 24 h (ou sont en cours) et que l'absence de l'eleve couvre.
CREATE OR REPLACE FUNCTION private.absence_eleve_proches(p_eleve uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce(pg_catalog.array_agg(s.id ORDER BY s.started_at), '{}'::uuid[])
    FROM public.sessions s
   WHERE s.deleted_at IS NULL AND s.status IN ('planned', 'preflight', 'in_progress')
     AND s.ended_at > pg_catalog.now() AND s.started_at < pg_catalog.now() + interval '24 hours'
     AND p_eleve IN (SELECT e FROM private.acces_eleves_seance(s.id) AS e)
     AND private.absence_eleve_couvre(p_eleve, s.started_at);
$$;

-- L'avis a l'enseignant du cours (le remplacant s'il y en a un). p_geste : absent, present, corrigee.
CREATE OR REPLACE FUNCTION private.absence_eleve_avis(p_seance uuid, p_eleve uuid, p_geste text)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_s public.sessions;
  v_ens uuid;
  v_fuseau text;
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance;
  v_ens := coalesce(private.c29_enseignant_effectif_session(p_seance), v_s.teacher_id);
  IF v_ens IS NULL THEN
    RETURN 0;
  END IF;
  SELECT coalesce(tp.timezone_iana, g.timezone_iana, 'UTC') INTO v_fuseau
    FROM public.groupes g LEFT JOIN public.teacher_profiles tp ON tp.profile_id = v_ens AND tp.deleted_at IS NULL
   WHERE g.id = v_s.groupe_id;
  RETURN private.push1_ajouter(v_ens, 'eleve_absent_annonce',
    pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
      'geste', p_geste, 'session_id', p_seance, 'groupe_id', v_s.groupe_id,
      'eleve', (SELECT nullif(pg_catalog.btrim(p.first_name), '') FROM public.profiles p WHERE p.id = p_eleve),
      'classe', (SELECT nullif(pg_catalog.btrim(g.libelle), '') FROM public.groupes g WHERE g.id = v_s.groupe_id),
      'sans_cours', private.seance_sans_eleve(p_seance) IS NOT DISTINCT FROM 'absence_annoncee',
      'debut_local', pg_catalog.to_char(v_s.started_at AT TIME ZONE coalesce(v_fuseau, 'UTC'), 'YYYY-MM-DD"T"HH24:MI:SS'),
      'fuseau', coalesce(v_fuseau, 'UTC'))),
    '/enseignant/journee',
    'absence_eleve:' || p_geste || ':' || p_seance::text || ':' || coalesce(p_eleve::text, '') || ':'
      || extract(epoch FROM pg_catalog.clock_timestamp())::text);
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'ABSENCE-ELEVE : enseignant non prevenu pour la seance % (%)', p_seance, SQLERRM;
  RETURN 0;
END;
$$;

-- Apres un geste : l'enseignant apprend ce qui a change pour ses cours des 24 heures.
CREATE OR REPLACE FUNCTION private.absence_eleve_prevenir(p_eleve uuid, p_avant uuid[])
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_apres uuid[] := private.absence_eleve_proches(p_eleve);
  v_id uuid;
  v_n integer := 0;
BEGIN
  FOR v_id IN SELECT x FROM pg_catalog.unnest(v_apres) x WHERE NOT x = ANY (p_avant) LOOP
    v_n := v_n + coalesce(private.absence_eleve_avis(v_id, p_eleve, 'absent'), 0);
  END LOOP;
  FOR v_id IN SELECT x FROM pg_catalog.unnest(p_avant) x WHERE NOT x = ANY (v_apres) LOOP
    v_n := v_n + coalesce(private.absence_eleve_avis(v_id, p_eleve, 'present'), 0);
  END LOOP;
  RETURN v_n;
END;
$$;

CREATE OR REPLACE FUNCTION private.absence_eleve_json(p_a public.absences_eleve)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object(
    'id', p_a.id, 'du', p_a.du, 'au', p_a.au, 'fuseau', p_a.fuseau, 'motif', p_a.motif,
    'etat', CASE WHEN p_a.annulee_le IS NOT NULL THEN 'annulee' WHEN p_a.debut_le > pg_catalog.now() THEN 'a_venir'
                 WHEN p_a.fin_le > pg_catalog.now() THEN 'en_cours' ELSE 'passee' END,
    'noteePar', private.ge_par(p_a.notee_par), 'noteeLe', p_a.cree_le,
    'seances', (SELECT pg_catalog.count(*) FROM public.sessions s
                 WHERE s.deleted_at IS NULL AND s.started_at >= p_a.debut_le AND s.started_at < p_a.fin_le
                   AND (s.status NOT IN ('canceled', 'canceled_late')
                        OR EXISTS (SELECT 1 FROM public.seances_sans_eleve z WHERE z.session_id = s.id AND z.motif = 'absence_annoncee'))
                   AND p_a.eleve_id IN (SELECT e FROM private.acces_eleves_seance(s.id) AS e)));
$$;

-- Les cours de l'eleve restes « Pas de cours » qu'aucune absence ne couvre plus (absence retiree ou raccourcie apres
-- coup). Une seance n'est notee ainsi qu'une fois son heure passee (T + 30, ou la correction) : rien a rouvrir, la
-- direction le lit. Une seance a venir, elle, est toujours prevue : elle redevient un cours normal d'elle-meme.
CREATE OR REPLACE FUNCTION private.absence_eleve_sans_cours(p_eleve uuid, p_debut timestamptz, p_fin timestamptz)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', s.id, 'debut', s.started_at) ORDER BY s.started_at), '[]'::jsonb)
    FROM public.sessions s JOIN public.seances_sans_eleve z ON z.session_id = s.id AND z.motif = 'absence_annoncee'
   WHERE s.deleted_at IS NULL AND s.started_at >= p_debut AND s.started_at < p_fin
     AND p_eleve IN (SELECT e FROM private.acces_eleves_seance(s.id) AS e)
     AND NOT private.absence_eleve_couvre(p_eleve, s.started_at);
$$;

-- Les eleves d'une seance passee : ceux qui y etaient inscrits (une entree dans la classe depuis ne compte pas).
CREATE OR REPLACE FUNCTION private.absence_eleves_de_la_seance(p_seance uuid)
RETURNS uuid[] LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce(
    (SELECT pg_catalog.array_agg(sp.profile_id ORDER BY sp.profile_id)
       FROM public.session_participants sp JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
      WHERE sp.session_id = p_seance AND sp.role = 'student' AND sp.deleted_at IS NULL),
    (SELECT pg_catalog.array_agg(e ORDER BY e) FROM private.acces_eleves_seance(p_seance) AS e),
    '{}'::uuid[]);
$$;

-- Les dates acceptees : au plus absence_periode.duree_max_jours jours (le reglage de l'absence de l'enseignant), pas
-- plus vieilles que cette duree, pas plus loin que absence_periode.anticipation_max_jours.
CREATE OR REPLACE FUNCTION private.absence_eleve_refus(p_eleve uuid, p_du date, p_au date, p_sauf uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_max integer := public.app_config_int('absence_periode.duree_max_jours', 30);
  v_loin integer := public.app_config_int('absence_periode.anticipation_max_jours', 180);
  v_jour date := (pg_catalog.now() AT TIME ZONE private.absence_eleve_fuseau(p_eleve))::date;
  v_a public.absences_eleve;
BEGIN
  IF p_du IS NULL OR p_au IS NULL OR p_au < p_du OR p_au < v_jour - v_max OR p_du > v_jour + v_loin THEN
    RETURN pg_catalog.jsonb_build_object('code', 'periode_invalide', 'params', '{}'::jsonb);
  END IF;
  IF p_au - p_du + 1 > v_max THEN
    RETURN pg_catalog.jsonb_build_object('code', 'periode_trop_longue', 'params', pg_catalog.jsonb_build_object('jours', v_max));
  END IF;
  SELECT a.* INTO v_a FROM public.absences_eleve a
   WHERE a.eleve_id = p_eleve AND a.annulee_le IS NULL AND a.id IS DISTINCT FROM p_sauf AND a.du <= p_au AND a.au >= p_du
   ORDER BY a.du LIMIT 1;
  IF FOUND THEN
    RETURN pg_catalog.jsonb_build_object('code', 'absence_deja_notee', 'params', '{}'::jsonb);
  END IF;
  RETURN NULL;
END;
$$;

DO $droits_prives$
DECLARE
  f text;
BEGIN
  FOREACH f IN ARRAY ARRAY['private.absence_eleve_fuseau(uuid)', 'private.absence_eleve_couvre(uuid,timestamptz)',
    'private.absence_eleve_proches(uuid)', 'private.absence_eleve_avis(uuid,uuid,text)', 'private.absence_eleve_prevenir(uuid,uuid[])',
    'private.absence_eleve_sans_cours(uuid,timestamptz,timestamptz)', 'private.absence_eleves_de_la_seance(uuid)',
    'private.absence_eleve_json(public.absences_eleve)', 'private.absence_eleve_refus(uuid,date,date,uuid)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', f);
  END LOOP;
END
$droits_prives$;

-- 4. La porte unique (H18-BIS) -------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.seance_sans_eleve(p_session uuid)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  WITH eleves AS (
    SELECT (c.access_until IS NULL OR c.access_until > pg_catalog.now())
           AND c.account_status IN ('active', 'provisional_active')
           -- La premiere porte de public.autoriser_jeton_video (le compte), puis celle du paiement (private.acces_paye).
           AND private.acces_paye(c.id) AS entre,
           -- ABSENCE-ELEVE (01/01/2027) : il a prevenu, et il n'est pas venu quand meme.
           private.absence_eleve_couvre(c.id, s.started_at)
           AND NOT EXISTS (SELECT 1 FROM public.session_events ev
                            WHERE ev.session_id = s.id AND ev.profile_id = c.id AND ev.event_type = 'joined') AS prevenu
      FROM public.sessions s
      CROSS JOIN LATERAL private.acces_eleves_seance(s.id) AS e
      JOIN public.profiles c ON c.id = e
     WHERE s.id = p_session AND c.deleted_at IS NULL
  )
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM eleves x WHERE x.entre AND NOT x.prevenu) THEN NULL
    WHEN EXISTS (SELECT 1 FROM eleves x WHERE x.entre) THEN 'absence_annoncee'
    WHEN EXISTS (SELECT 1 FROM eleves) THEN 'acces_suspendu'
    ELSE 'aucun_eleve'
  END;
$function$;

-- Une absence notee pendant la pre-alerte : aucun remplacant n'est retenu a l'echeance.
SELECT private.lot1_inserer('private.remplacement_auto_passer(timestamptz)'::regprocedure,
  '      -- A3-bis (02/11/2026) : jamais ecarter le titulaire sans remplacant
',
  '      -- ABSENCE-ELEVE (01/01/2027) : tous les eleves ont prevenu, personne ne remplace personne.
      IF private.seance_sans_eleve(v_s.id) = ''absence_annoncee'' THEN
        CONTINUE;
      END IF;
      -- A3-bis (02/11/2026) : jamais ecarter le titulaire sans remplacant
');
SELECT private.lot1_inserer('private.remplacement_auto_passer(timestamptz)'::regprocedure,
  '               motif_annulation = CASE v_motif
',
  '               motif_annulation = CASE v_motif
                 WHEN ''absence_annoncee'' THEN CASE WHEN v_eleves > 1
                   THEN U&''Pas de cours : \00E9l\00E8ves absents, pr\00E9venus.'' ELSE U&''Pas de cours : \00E9l\00E8ve absent, pr\00E9venu.'' END
');
-- L'enseignant qui passe voir puis ressort : rien a signaler a la direction.
SELECT private.lot1_inserer('private.as_sorties_enseignant(timestamptz)'::regprocedure,
  '    CONTINUE WHEN v_secondes < v_delai;
',
  '    CONTINUE WHEN v_secondes < v_delai;
    -- ABSENCE-ELEVE (01/01/2027) : tous les eleves ont prevenu, personne n''attend.
    CONTINUE WHEN private.seance_sans_eleve(v_s.id) = ''absence_annoncee'';
');
SELECT private.lot1_inserer('public.signaler_sortie_enseignant(uuid,integer)'::regprocedure,
  '  IF v_secondes < v_delai THEN
', '  IF v_secondes < v_delai OR private.seance_sans_eleve(p_session_id) = ''absence_annoncee'' THEN
');
-- La correction d'une seance passee.
SELECT private.lot1_inserer('public.guard_session_state_transition()'::regprocedure,
  '    (old.status in (''preflight'', ''in_progress'') and new.status = ''canceled''
     and exists (select 1 from public.seances_sans_eleve x where x.session_id = new.id))
',
  '    (old.status in (''preflight'', ''in_progress'') and new.status = ''canceled''
     and exists (select 1 from public.seances_sans_eleve x where x.session_id = new.id)) or
    -- ABSENCE-ELEVE (01/01/2027) : « enseignant absent » note a tort, corrige par la direction (trace ecrite avant).
    (old.status = ''teacher_absent'' and new.status = ''canceled''
     and exists (select 1 from public.seances_sans_eleve x where x.session_id = new.id and x.motif = ''absence_annoncee''))
');

-- 5. La presence se deduit -----------------------------------------------------------------------------------
SELECT private.lot1_inserer('private.presence_temps_reel(uuid,uuid)'::regprocedure,
  '    WHEN m.secondes <= 0 THEN ''absente''
',
  '    WHEN m.secondes <= 0 AND private.absence_eleve_couvre(p_profil, v_s.started_at) THEN ''excusee''
    WHEN m.secondes <= 0 THEN ''absente''
');
SELECT private.lot1_inserer('public.etat_presence(uuid,uuid)'::regprocedure,
  '  IF v_premier_joined IS NULL THEN
    IF v_seance.status IN',
  '  IF v_premier_joined IS NULL THEN
    -- ABSENCE-ELEVE (01/01/2027) : il avait prevenu.
    IF private.absence_eleve_couvre(p_profile_id, v_seance.started_at) THEN
      RETURN ''excusee'';
    END IF;
    IF v_seance.status IN');

-- 6. Un report annule n'attend plus de date ------------------------------------------------------------------
DO $reports$
DECLARE
  r record;
  v_def text;
  v_com text;
  v_n integer := 0;
BEGIN
  FOR r IN
    SELECT p.oid::pg_catalog.regprocedure AS f FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname || '.' || p.proname IN ('public.mes_seances_reportees', 'public.seances_reportees_famille',
       'public.seances_reportees_page', 'public.lister_seances_reportees', 'public.compteurs_gestion_eleves', 'public.dossier_classe',
       'private.cl_etat', 'private.dir3_resume_passer', 'private.seance_reportee_proposition',
       'private.remplacement_auto_passer', 'private.remplacement_auto_a_faire')
     ORDER BY 1
  LOOP
    v_n := v_n + 1;
    v_def := pg_catalog.pg_get_functiondef(r.f);
    IF pg_catalog.strpos(v_def, 'annule_le IS NULL') > 0 THEN
      CONTINUE;
    END IF;
    IF (SELECT pg_catalog.count(*) FROM pg_catalog.regexp_matches(v_def, '\m(r|sr)\.seance_nouvelle_id IS NULL', 'g')) <> 1 THEN
      RAISE EXCEPTION 'ABSENCE-ELEVE : la lecture des reports a change dans %', r.f;
    END IF;
    v_com := pg_catalog.obj_description(r.f, 'pg_proc');
    EXECUTE pg_catalog.regexp_replace(v_def, '\m(r|sr)\.seance_nouvelle_id IS NULL', '\1.seance_nouvelle_id IS NULL AND \1.annule_le IS NULL');
    IF v_com LIKE '%md5_functiondef=%' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', r.f, pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(r.f))));
    END IF;
  END LOOP;
  IF v_n <> 11 THEN
    RAISE EXCEPTION 'ABSENCE-ELEVE : % lecteurs des reports trouves, 11 attendus', v_n;
  END IF;
END
$reports$;
SELECT private.lot1_inserer('private.seance_reportee_fixer(uuid,timestamptz,uuid,text)'::regprocedure,
  '  IF v_r.seance_nouvelle_id IS NOT NULL THEN
', '  IF v_r.annule_le IS NOT NULL THEN
    RAISE EXCEPTION ''SeanceReporteeIntrouvable'' USING ERRCODE = ''P0002'', DETAIL = ''report annule'';
  END IF;
  IF v_r.seance_nouvelle_id IS NOT NULL THEN
');
SELECT private.lot1_inserer('public.fixer_date_seance(uuid,timestamptz,text,uuid)'::regprocedure,
  '  IF v_r.seance_nouvelle_id IS NOT NULL THEN
', '  IF v_r.annule_le IS NOT NULL THEN
    RETURN private.ge_refuser(''fixer_date_seance'', v_o, ''etat_incompatible'', ''{}''::pg_catalog.jsonb, ''classe'', v_r.groupe_id);
  END IF;
  IF v_r.seance_nouvelle_id IS NOT NULL THEN
');

-- 7. Le compte de l'enseignant : une seance corrigee n'est plus un manque d'assiduite --------------------------
SELECT private.lot1_inserer('private.assiduite_apres_remplacement()'::regprocedure,
  '     WHERE a.enseignant_id = NEW.enseignant_titulaire_id
',
  '     WHERE a.enseignant_id = NEW.enseignant_titulaire_id
       AND NOT EXISTS (SELECT 1 FROM public.seances_sans_eleve z WHERE z.session_id = a.session_id AND z.motif = ''absence_annoncee'')
');
SELECT private.lot1_inserer('public.mes_avertissements_assiduite()'::regprocedure,
  '       WHERE a.enseignant_id = v_uid
',
  '       WHERE a.enseignant_id = v_uid
         AND NOT EXISTS (SELECT 1 FROM public.seances_sans_eleve z WHERE z.session_id = a.session_id AND z.motif = ''absence_annoncee'')
');
SELECT private.lot1_inserer('public.remplacements_direction(timestamptz,timestamptz)'::regprocedure,
  '        ) d
       WHERE s.deleted_at IS NULL
',
  '        ) d
       WHERE s.deleted_at IS NULL
         AND NOT EXISTS (SELECT 1 FROM public.seances_sans_eleve z0 WHERE z0.session_id = s.id AND z0.motif = ''absence_annoncee'')
');
-- Le planning de la direction : une seance pas encore constatee dont un eleve a prevenu (« tous » : pas de cours).
SELECT private.lot1_inserer('public.remplacements_direction(timestamptz,timestamptz)'::regprocedure,
  '              FROM sans_eleve z
          ) l',
  '              FROM sans_eleve z
            UNION ALL
            -- ABSENCE-ELEVE (01/01/2027).
            SELECT s.started_at, s.id,
                   pg_catalog.jsonb_build_object(
                     ''seance_id'', s.id, ''etat'', ''eleves_absents'', ''absents'', n.nb,
                     ''tous'', private.seance_sans_eleve(s.id) IS NOT DISTINCT FROM ''absence_annoncee'',
                     ''remplacant'', NULL, ''hors_genre'', false)
              FROM public.sessions s
              CROSS JOIN LATERAL (
                SELECT pg_catalog.count(*)::integer AS nb FROM private.acces_eleves_seance(s.id) AS e
                 WHERE private.absence_eleve_couvre(e, s.started_at)) n
             WHERE s.deleted_at IS NULL AND s.status IN (''planned'', ''preflight'', ''in_progress'') AND n.nb > 0
               AND s.started_at >= p_debut AND s.started_at < p_fin
               AND EXISTS (SELECT 1 FROM public.absences_eleve a WHERE a.annulee_le IS NULL AND a.fin_le > p_debut AND a.debut_le < p_fin)
               AND NOT EXISTS (SELECT 1 FROM seances x WHERE x.seance_id = s.id)
          ) l');

-- 8. L'enseignant : ses eleves de la seance, et sa classe ------------------------------------------------------
SELECT private.lot1_inserer('public.seance_eleves_a_savoir(uuid)'::regprocedure,
  '    ''remplacement'', NOT v_titulaire,
', '    ''remplacement'', NOT v_titulaire,
    ''pas_de_cours'', private.seance_sans_eleve(s.id) IS NOT DISTINCT FROM ''absence_annoncee'',
');
SELECT private.lot1_inserer('public.seance_eleves_a_savoir(uuid)'::regprocedure,
  '                 CASE
                   WHEN v_derniere IS NULL THEN NULL
', '                 CASE
                   WHEN private.absence_eleve_couvre(p.id, s.started_at) THEN ''absent_prevenu''
                   WHEN v_derniere IS NULL THEN NULL
');

CREATE OR REPLACE FUNCTION public.absences_eleves_de_ma_classe(p_classe uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher'
                  AND EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_classe AND g.teacher_id = auth.uid()), false) THEN
    RAISE EXCEPTION 'AbsencesElevesNonAutorisees' USING ERRCODE = '42501';
  END IF;
  -- Le motif reste a la direction.
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('eleve_id', a.eleve_id, 'du', a.du, 'au', a.au,
             'en_cours', a.debut_le <= pg_catalog.now()) ORDER BY a.debut_le, a.id)
      FROM public.absences_eleve a
      JOIN public.groupe_membres m ON m.student_id = a.eleve_id AND m.groupe_id = p_classe AND m.left_at IS NULL
     WHERE a.annulee_le IS NULL AND a.fin_le > pg_catalog.now()), '[]'::jsonb);
END;
$$;

-- 9. La direction ----------------------------------------------------------------------------------------------
-- Par eleve, par classe ou par seance (un seul des trois) : les eleves, et leurs absences non annulees.
CREATE OR REPLACE FUNCTION public.absences_eleves_direction(p_eleve uuid DEFAULT NULL, p_classe uuid DEFAULT NULL, p_seance uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_s public.sessions;
BEGIN
  PERFORM private.exiger_capacite('eleves.voir');
  IF pg_catalog.num_nonnulls(p_eleve, p_classe, p_seance) <> 1 THEN
    RETURN private.ge_reponse(false, 'parametre_invalide', '{}'::jsonb, '{}'::jsonb);
  END IF;
  IF p_seance IS NOT NULL THEN
    SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance AND s.deleted_at IS NULL;
    IF NOT FOUND THEN
      RETURN private.ge_reponse(false, 'introuvable', pg_catalog.jsonb_build_object('cible', 'seance'), '{}'::jsonb);
    END IF;
  END IF;
  RETURN private.ge_reponse(true, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object(
    'dureeMaxJours', public.app_config_int('absence_periode.duree_max_jours', 30),
    'anticipationMaxJours', public.app_config_int('absence_periode.anticipation_max_jours', 180),
    'seance', CASE WHEN p_seance IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
      'id', v_s.id, 'debut', v_s.started_at, 'statut', v_s.status,
      'corrigeable', v_s.status = 'teacher_absent',
      -- La famille a lu « seance reportee » : la correction ne la previent pas, la direction le sait avant de confirmer.
      'reportAnnonce', EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = v_s.id AND r.annule_le IS NULL)) END,
    'eleves', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'id', p.id, 'nom', pg_catalog.btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')),
               'jour', (coalesce(v_s.started_at, pg_catalog.now()) AT TIME ZONE private.absence_eleve_fuseau(p.id))::date,
               'absent', private.absence_eleve_couvre(p.id, coalesce(v_s.started_at, pg_catalog.now())),
               'absences', coalesce((
                 SELECT pg_catalog.jsonb_agg(private.absence_eleve_json(a) ORDER BY a.du DESC, a.id)
                   FROM (SELECT b.* FROM public.absences_eleve b
                          WHERE b.eleve_id = p.id AND b.annulee_le IS NULL
                          ORDER BY b.du DESC, b.id LIMIT 10) a), '[]'::jsonb)) ORDER BY p.first_name, p.id)
        FROM public.profiles p
       WHERE p.deleted_at IS NULL AND p.id IN (
         SELECT p_eleve WHERE p_eleve IS NOT NULL
         UNION SELECT m.student_id FROM public.groupe_membres m WHERE m.groupe_id = p_classe AND m.left_at IS NULL
         UNION SELECT e FROM private.acces_eleves_seance(p_seance) AS e WHERE v_s.status IS DISTINCT FROM 'teacher_absent'
         UNION SELECT e FROM pg_catalog.unnest(private.absence_eleves_de_la_seance(p_seance)) AS e WHERE v_s.status = 'teacher_absent')), '[]'::jsonb)));
END;
$$;

CREATE OR REPLACE FUNCTION public.noter_absence_eleve(p_eleve uuid, p_du date, p_au date, p_motif text, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_motif text := nullif(pg_catalog.btrim(p_motif), '');
  v_o jsonb;
  v_r jsonb;
  v_avant uuid[];
  v_f text;
  v_a public.absences_eleve;
BEGIN
  v_o := private.ge_ouvrir('noter_absence_eleve', p_cle,
    pg_catalog.jsonb_build_object('eleve', p_eleve, 'du', p_du, 'au', p_au, 'motif', v_motif), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.student_profiles sp JOIN public.profiles p ON p.id = sp.profile_id
                  WHERE sp.profile_id = p_eleve AND p.deleted_at IS NULL) THEN
    RETURN private.ge_refuser('noter_absence_eleve', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'eleve'), 'eleve', p_eleve);
  END IF;
  IF pg_catalog.length(v_motif) > 200 THEN
    RETURN private.ge_refuser('noter_absence_eleve', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'motif'), 'eleve', p_eleve);
  END IF;
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  v_r := private.absence_eleve_refus(p_eleve, p_du, p_au, NULL);
  IF v_r IS NOT NULL THEN
    RETURN private.ge_refuser('noter_absence_eleve', v_o, v_r ->> 'code', v_r -> 'params', 'eleve', p_eleve);
  END IF;
  v_avant := private.absence_eleve_proches(p_eleve);
  v_f := private.absence_eleve_fuseau(p_eleve);
  INSERT INTO public.absences_eleve (eleve_id, du, au, fuseau, debut_le, fin_le, motif, notee_par)
  VALUES (p_eleve, p_du, p_au, v_f, p_du::timestamp AT TIME ZONE v_f, (p_au + 1)::timestamp AT TIME ZONE v_f, v_motif, (v_o ->> 'acteur')::uuid)
  RETURNING * INTO v_a;
  PERFORM private.absence_eleve_prevenir(p_eleve, v_avant);
  -- Le motif n'est jamais copie dans le journal (il part avec le compte).
  RETURN private.ge_conclure('noter_absence_eleve', p_cle, v_o, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('eleveId', p_eleve, 'absenceId', v_a.id),
    'eleve', p_eleve, private.ge_foyer_de(p_eleve), NULL,
    pg_catalog.jsonb_build_object('absence', v_a.id, 'du', p_du, 'au', p_au));
END;
$$;

CREATE OR REPLACE FUNCTION public.modifier_absence_eleve(p_absence uuid, p_du date, p_au date, p_motif text, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_motif text := nullif(pg_catalog.btrim(p_motif), '');
  v_o jsonb;
  v_r jsonb;
  v_avant uuid[];
  v_a public.absences_eleve;
BEGIN
  v_o := private.ge_ouvrir('modifier_absence_eleve', p_cle,
    pg_catalog.jsonb_build_object('absence', p_absence, 'du', p_du, 'au', p_au, 'motif', v_motif), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  SELECT a.* INTO v_a FROM public.absences_eleve a WHERE a.id = p_absence;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('modifier_absence_eleve', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'absence'), 'eleve', NULL);
  END IF;
  PERFORM private.ge_verrouiller('eleve', v_a.eleve_id);
  SELECT a.* INTO v_a FROM public.absences_eleve a WHERE a.id = p_absence FOR UPDATE;
  IF v_a.annulee_le IS NOT NULL THEN
    RETURN private.ge_refuser('modifier_absence_eleve', v_o, 'etat_incompatible', '{}'::jsonb, 'eleve', v_a.eleve_id);
  END IF;
  IF pg_catalog.length(v_motif) > 200 THEN
    RETURN private.ge_refuser('modifier_absence_eleve', v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'motif'), 'eleve', v_a.eleve_id);
  END IF;
  v_r := private.absence_eleve_refus(v_a.eleve_id, p_du, p_au, v_a.id);
  IF v_r IS NOT NULL THEN
    RETURN private.ge_refuser('modifier_absence_eleve', v_o, v_r ->> 'code', v_r -> 'params', 'eleve', v_a.eleve_id);
  END IF;
  v_avant := private.absence_eleve_proches(v_a.eleve_id);
  UPDATE public.absences_eleve
     SET du = p_du, au = p_au, debut_le = p_du::timestamp AT TIME ZONE v_a.fuseau, fin_le = (p_au + 1)::timestamp AT TIME ZONE v_a.fuseau,
         motif = v_motif, modifiee_le = pg_catalog.clock_timestamp(), modifiee_par = (v_o ->> 'acteur')::uuid
   WHERE id = v_a.id;
  PERFORM private.absence_eleve_prevenir(v_a.eleve_id, v_avant);
  RETURN private.ge_conclure('modifier_absence_eleve', p_cle, v_o, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('eleveId', v_a.eleve_id, 'absenceId', v_a.id,
      'sansCours', private.absence_eleve_sans_cours(v_a.eleve_id, v_a.debut_le, v_a.fin_le)),
    'eleve', v_a.eleve_id, private.ge_foyer_de(v_a.eleve_id), NULL,
    pg_catalog.jsonb_build_object('absence', v_a.id, 'duAvant', v_a.du, 'auAvant', v_a.au, 'du', p_du, 'au', p_au));
END;
$$;

CREATE OR REPLACE FUNCTION public.annuler_absence_eleve(p_absence uuid, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_o jsonb;
  v_avant uuid[];
  v_a public.absences_eleve;
BEGIN
  v_o := private.ge_ouvrir('annuler_absence_eleve', p_cle, pg_catalog.jsonb_build_object('absence', p_absence), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  SELECT a.* INTO v_a FROM public.absences_eleve a WHERE a.id = p_absence;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('annuler_absence_eleve', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'absence'), 'eleve', NULL);
  END IF;
  PERFORM private.ge_verrouiller('eleve', v_a.eleve_id);
  SELECT a.* INTO v_a FROM public.absences_eleve a WHERE a.id = p_absence FOR UPDATE;
  IF v_a.annulee_le IS NULL THEN
    v_avant := private.absence_eleve_proches(v_a.eleve_id);
    UPDATE public.absences_eleve SET annulee_le = pg_catalog.clock_timestamp(), annulee_par = (v_o ->> 'acteur')::uuid WHERE id = v_a.id;
    PERFORM private.absence_eleve_prevenir(v_a.eleve_id, v_avant);
  END IF;
  RETURN private.ge_conclure('annuler_absence_eleve', p_cle, v_o, CASE WHEN v_a.annulee_le IS NULL THEN 'fait' ELSE 'deja_fait' END, '{}'::jsonb,
    pg_catalog.jsonb_build_object('eleveId', v_a.eleve_id, 'absenceId', v_a.id,
      'sansCours', private.absence_eleve_sans_cours(v_a.eleve_id, v_a.debut_le, v_a.fin_le)),
    'eleve', v_a.eleve_id, private.ge_foyer_de(v_a.eleve_id), NULL,
    pg_catalog.jsonb_build_object('absence', v_a.id, 'du', v_a.du, 'au', v_a.au));
END;
$$;

-- Le rattrapage d'une seance notee a tort « enseignant absent » : tous ses eleves avaient prevenu. Un seul eleve : son
-- absence du jour est notee par le geste ; plusieurs : chacune doit deja l'etre.
CREATE OR REPLACE FUNCTION public.corriger_seance_eleve_absent(p_seance uuid, p_motif text, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_o jsonb;
  v_s public.sessions;
  v_r public.seances_reportees;
  v_eleves uuid[];
  v_e uuid;
  v_f text;
  v_jour date;
  v_creees integer := 0;
  v_manque text;
BEGIN
  v_o := private.ge_ouvrir('corriger_seance_eleve_absent', p_cle, pg_catalog.jsonb_build_object('seance', p_seance), p_motif, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance AND s.deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('corriger_seance_eleve_absent', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'seance'), 'classe', NULL);
  END IF;
  v_eleves := private.absence_eleves_de_la_seance(p_seance);
  FOREACH v_e IN ARRAY v_eleves LOOP
    PERFORM private.ge_verrouiller('eleve', v_e);
  END LOOP;
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = p_seance FOR UPDATE;
  SELECT r.* INTO v_r FROM public.seances_reportees r WHERE r.session_id = p_seance FOR UPDATE;
  IF v_s.status <> 'teacher_absent' OR pg_catalog.cardinality(v_eleves) = 0 THEN
    RETURN private.ge_refuser('corriger_seance_eleve_absent', v_o, 'etat_incompatible', '{}'::jsonb, 'classe', v_s.groupe_id);
  END IF;
  IF EXISTS (SELECT 1 FROM public.session_events ev
              WHERE ev.session_id = p_seance AND ev.event_type = 'joined' AND ev.profile_id = ANY (v_eleves)) THEN
    RETURN private.ge_refuser('corriger_seance_eleve_absent', v_o, 'eleve_present', '{}'::jsonb, 'classe', v_s.groupe_id);
  END IF;
  IF v_r.seance_nouvelle_id IS NOT NULL THEN
    RETURN private.ge_refuser('corriger_seance_eleve_absent', v_o, 'date_deja_fixee', '{}'::jsonb, 'classe', v_s.groupe_id);
  END IF;

  -- Plusieurs eleves : aucune absence n'est supposee. Celle de chacun doit deja etre notee ; la reponse nomme qui manque.
  IF pg_catalog.cardinality(v_eleves) > 1 THEN
    SELECT pg_catalog.string_agg(coalesce(nullif(pg_catalog.btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')), ''), p.immutable_id),
                                 ', ' ORDER BY p.first_name, p.id) INTO v_manque
      FROM public.profiles p
     WHERE p.id = ANY (v_eleves) AND NOT private.absence_eleve_couvre(p.id, v_s.started_at);
    IF v_manque IS NOT NULL THEN
      -- Le refus du journal ne garde pas les noms.
      RETURN private.ge_refuser('corriger_seance_eleve_absent', v_o, 'absences_manquantes', '{}'::jsonb, 'classe', v_s.groupe_id)
             || pg_catalog.jsonb_build_object('params', pg_catalog.jsonb_build_object('eleves', v_manque));
    END IF;
  END IF;

  FOREACH v_e IN ARRAY v_eleves LOOP
    CONTINUE WHEN private.absence_eleve_couvre(v_e, v_s.started_at);
    v_f := private.absence_eleve_fuseau(v_e);
    v_jour := (v_s.started_at AT TIME ZONE v_f)::date;
    INSERT INTO public.absences_eleve (eleve_id, du, au, fuseau, debut_le, fin_le, origine, notee_par)
    VALUES (v_e, v_jour, v_jour, v_f, v_jour::timestamp AT TIME ZONE v_f, (v_jour + 1)::timestamp AT TIME ZONE v_f,
            'correction', (v_o ->> 'acteur')::uuid);
    v_creees := v_creees + 1;
  END LOOP;
  INSERT INTO public.seances_sans_eleve (session_id, motif, eleves)
  VALUES (p_seance, 'absence_annoncee', pg_catalog.cardinality(v_eleves));
  UPDATE public.seances_reportees SET annule_le = pg_catalog.clock_timestamp(), annule_par = (v_o ->> 'acteur')::uuid
   WHERE session_id = p_seance;
  UPDATE public.sessions
     SET status = 'canceled',
         motif_annulation = CASE WHEN pg_catalog.cardinality(v_eleves) > 1
           THEN U&'Pas de cours : \00E9l\00E8ves absents, pr\00E9venus.' ELSE U&'Pas de cours : \00E9l\00E8ve absent, pr\00E9venu.' END
   WHERE id = p_seance;
  PERFORM private.absence_eleve_avis(p_seance, CASE WHEN pg_catalog.cardinality(v_eleves) = 1 THEN v_eleves[1] END, 'corrigee');
  RETURN private.ge_conclure('corriger_seance_eleve_absent', p_cle, v_o, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('seanceId', p_seance), 'classe', v_s.groupe_id, NULL, v_o ->> 'motif',
    pg_catalog.jsonb_build_object('seance', p_seance, 'statutAvant', 'teacher_absent', 'reportAnnule', v_r.id,
                                  'absencesCreees', v_creees, 'eleves', pg_catalog.cardinality(v_eleves)));
END;
$$;

-- 10. Le motif part avec le compte ------------------------------------------------------------------------------
SELECT private.lot1_inserer('private.cpt_anonymiser(uuid)'::regprocedure,
  '  UPDATE private.notes_eleve SET texte = '''', efface_le',
  '  UPDATE public.absences_eleve SET motif = NULL WHERE eleve_id = p AND motif IS NOT NULL;
  UPDATE private.notes_eleve SET texte = '''', efface_le');

-- 11. Catalogue et droits ---------------------------------------------------------------------------------------
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('absences_eleves_direction', 'eleves.voir', 'eleves', 'Lire les absences annoncees : d''un eleve, d''une classe ou d''une seance',
   '[{"nom":"p_eleve","type":"uuid","requis":false,"sens":"l''eleve"},{"nom":"p_classe","type":"uuid","requis":false,"sens":"ou la classe"},{"nom":"p_seance","type":"uuid","requis":false,"sens":"ou la seance"}]'::jsonb,
   true, 'agir', 'ABSENCE-ELEVE'),
  ('noter_absence_eleve', 'seances.gerer', 'eleves', 'Noter l''absence annoncee d''un eleve, du premier au dernier jour compris',
   '[{"nom":"p_eleve","type":"uuid","requis":true,"sens":"l''eleve"},{"nom":"p_du","type":"date","requis":true,"sens":"premier jour"},{"nom":"p_au","type":"date","requis":true,"sens":"dernier jour compris"},{"nom":"p_motif","type":"text","requis":false,"sens":"200 signes au plus, lu par la direction seulement"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'preparer', 'ABSENCE-ELEVE'),
  ('modifier_absence_eleve', 'seances.gerer', 'eleves', 'Changer les dates ou le motif d''une absence annoncee',
   '[{"nom":"p_absence","type":"uuid","requis":true,"sens":"l''absence"},{"nom":"p_du","type":"date","requis":true,"sens":"premier jour"},{"nom":"p_au","type":"date","requis":true,"sens":"dernier jour compris"},{"nom":"p_motif","type":"text","requis":false,"sens":"200 signes au plus"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'preparer', 'ABSENCE-ELEVE'),
  ('annuler_absence_eleve', 'seances.gerer', 'eleves', 'Annuler une absence annoncee : l''eleve est attendu',
   '[{"nom":"p_absence","type":"uuid","requis":true,"sens":"l''absence"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'preparer', 'ABSENCE-ELEVE'),
  ('corriger_seance_eleve_absent', 'seances.gerer', 'classes', 'Corriger une seance notee a tort « enseignant absent » : tous ses eleves avaient prevenu',
   '[{"nom":"p_seance","type":"uuid","requis":true,"sens":"la seance"},{"nom":"p_motif","type":"text","requis":false,"sens":"pourquoi, facultatif"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'ABSENCE-ELEVE')
ON CONFLICT (nom) DO NOTHING;

DO $droits$
DECLARE
  f text;
  v_agent boolean := EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = 'agent_ro');
BEGIN
  FOREACH f IN ARRAY ARRAY['public.absences_eleves_de_ma_classe(uuid)', 'public.absences_eleves_direction(uuid,uuid,uuid)',
    'public.noter_absence_eleve(uuid,date,date,text,uuid)', 'public.modifier_absence_eleve(uuid,date,date,text,uuid)',
    'public.annuler_absence_eleve(uuid,uuid)', 'public.corriger_seance_eleve_absent(uuid,text,uuid)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role', f);
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f);
    IF v_agent THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', f);
    END IF;
    IF NOT (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""'] FROM pg_catalog.pg_proc p WHERE p.oid = f::pg_catalog.regprocedure)
       OR pg_catalog.has_function_privilege('anon', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'ABSENCE-ELEVE : droits de % incorrects', f;
    END IF;
  END LOOP;
  IF pg_catalog.has_table_privilege('authenticated', 'public.absences_eleve', 'SELECT, INSERT, UPDATE')
     OR pg_catalog.has_table_privilege('anon', 'public.absences_eleve', 'SELECT, INSERT, UPDATE') THEN
    RAISE EXCEPTION 'ABSENCE-ELEVE : un client a un droit sur public.absences_eleve';
  END IF;
END
$droits$;
COMMENT ON FUNCTION public.absences_eleves_de_ma_classe(uuid) IS 'ABSENCE-ELEVE: guard_type=ENSEIGNANT_TITULAIRE; owner=postgres; search_path=""; STABLE; date=2027-01-01. Les absences annoncees a venir ou en cours de ses eleves, sans le motif.';
COMMENT ON FUNCTION public.absences_eleves_direction(uuid, uuid, uuid) IS 'ABSENCE-ELEVE: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; STABLE; date=2027-01-01.';
COMMENT ON FUNCTION public.noter_absence_eleve(uuid, date, date, text, uuid) IS 'ABSENCE-ELEVE: guard_type=CAPACITE:seances.gerer; owner=postgres; search_path=""; VOLATILE; date=2027-01-01.';
COMMENT ON FUNCTION public.modifier_absence_eleve(uuid, date, date, text, uuid) IS 'ABSENCE-ELEVE: guard_type=CAPACITE:seances.gerer; owner=postgres; search_path=""; VOLATILE; date=2027-01-01.';
COMMENT ON FUNCTION public.annuler_absence_eleve(uuid, uuid) IS 'ABSENCE-ELEVE: guard_type=CAPACITE:seances.gerer; owner=postgres; search_path=""; VOLATILE; date=2027-01-01.';
COMMENT ON FUNCTION public.corriger_seance_eleve_absent(uuid, text, uuid) IS 'ABSENCE-ELEVE: guard_type=CAPACITE:seances.gerer; owner=postgres; search_path=""; VOLATILE; date=2027-01-01.';
