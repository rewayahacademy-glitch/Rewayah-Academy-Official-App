-- POINT-DE-SEANCE (lot 6 du plan pedagogique ; reprise du 11/12/2026 de la branche
-- `claude/point-de-seance` du 13/11/2026, refaite sur `main`) et ligne P7 du guide de l'enseignant.
--
-- Le point de fin de seance (directeur, 13/11/2026 : « le cahier me fatigue », il est remplace par
-- le point ; charte, partie 5 ; moteur, regle 35 ; arbitrages n. 96, 97, 104, 105, 107) : apres une
-- seance close, l'enseignant de la seance (titulaire ou remplacant) dit en quelques touches ou en est
-- chaque eleve present (« A suivi » par defaut, « A renforcer » d'un toucher ; un eleve tire a tour de
-- role, qui n'a pas de defaut) et ou la classe s'est arretee (la page du Coran que la salle a notee,
-- corrigible). Le systeme en deduit l'historique des seances de chaque eleve.
--
-- Guide de l'enseignant, partie 5 (LETTRE-fr.md, en ligne depuis le 21/11/2026) : « Tant que ce point
-- manque, la paie du mois attend. » Le guide prime (directeur, 11/12/2026) sur l'arbitrage du 03/12
-- (point 6 : « seules les seances sans point attendent »). Ce qui attend, c'est le VERSEMENT de la paie
-- du mois, pas le calcul : le montant de chaque seance reste ecrit et lu ; rien ne se perd ; le
-- versement redevient possible des que les points sont ecrits.
--
-- CE QUE FAIT CE FICHIER
--   1. Reglages (`app_config`, poses sans ecraser) : `point_seance.modifiable_heures` (24),
--      `point_seance.a_suivi_par_semaine` (1), `point_seance.debut` (l'instant de l'installation : une
--      seance commencee avant n'attend aucun point, rien n'est retroactif), et
--      `point_seance.tient_lieu_de_cahier` (vrai : arbitrage du 13/11/2026, n. 1).
--   2. Tables `point_seance` (une ligne par seance, page d'arret comprise), `point_seance_eleves` (une
--      ligne par eleve PRESENT), `point_seance_journal` (chaque envoi). RLS, aucun droit direct.
--   3. Fonctions de l'enseignant : `point_seance_lire`, `point_seance_envoyer`,
--      `points_seance_a_faire` (la liste « points a ecrire ») ; la direction lit.
--   4. `historique_seances_eleve` : le hub en lecture seule (ecole : tout ; famille : « A suivi » ou
--      « A renforcer », le travail et la page d'arret ; jamais le compte d'un enfant de 6 a 9 ans).
--   5. La paie (par remplacement d'ancre, comme 20261211261000 ; ancres d'une seule ligne) :
--        * le point tient lieu de cahier : `private.cahier_semaine_couvert` est vrai pour une seance qui
--          a son point (tant que le reglage est vrai). La seance sort de « Cahiers a remplir » et son
--          montant n'attend plus le cahier ;
--        * P7 : `private.pai_points_manquants(enseignant, mois)` = les seances closes du mois de paie
--          (meme bornes que `private.pai_releve_seances`) dont il est l'enseignant effectif, commencees
--          depuis `point_seance.debut`, avec au moins un eleve present, sans point ;
--          `private.pai_point_attente_json` les rend a l'ecran (null s'il n'en manque aucun) ;
--        * `mes_revenus_enseignant` et `releve_paie_seances` : champ `attentePoint` ;
--          `releve_paie_mensuel` : `attentePoint` par enseignant ; les montants ne changent pas ;
--        * `versement_paie_noter` refuse de noter le versement d'un mois en attente du point
--          (`versement_attente_point`) ; `versement_export_wise` met l'enseignant a part, raison
--          `attente_point`, sans ligne dans le fichier.
--
-- CE QUE CE FICHIER NE FAIT PAS (a dire tel quel)
--   * la seance prevue et « Vu comme prevu / moins / plus » : le plan de la classe (lot 5) n'existe pas ;
--     « ce qui a ete travaille » se lit donc par la page d'arret et l'etape de chaque eleve ;
--   * aucun message, push ni courriel (regle 35 : lot 11) ; aucune alerte de la direction au 3e jour ;
--   * `learning_assignment` (il exige un document) ; « Stable » (lot 8) ;
--   * aucun ecran de la direction pour changer les reglages (SQL) ;
--   * une seance sans aucun eleve present n'a pas de point : elle ne bloque pas le mois ; si elle attend
--     un cahier (regle d'avant), elle l'attend toujours.
--
-- Fichier SANS mot d'effacement (B5), sans BEGIN ni COMMIT de premier niveau, rejouable. Scenarios :
-- supabase/tests/scenarios_point_de_seance.sql, supabase/tests/scenarios_point_de_seance_paie.sql.
-- PREREQUIS : 20261211261000_paie_suite_minimum_remplacant.sql (ses ancres sont reprises ici).

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.presence_temps_reel(uuid,uuid)',
    'private.cahier_c1_peut_lire_classe(uuid)',
    'private.c29_enseignant_effectif_session(uuid)',
    'private.dates_retenues(uuid,uuid)',
    'private.cahier_semaine_couvert(uuid)',
    'private.pai_releve_seances(timestamptz,timestamptz)',
    'private.pai_remplacement_json(uuid,date,text)',
    'private.bf1_fuseau_comptable()',
    'public.releve_paie_mensuel(date)',
    'public.releve_paie_seances(date,uuid)',
    'public.mes_revenus_enseignant(date)',
    'public.versement_paie_noter(uuid,bigint,text,date,text,text,date,text,uuid)',
    'public.versement_export_wise(date)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'POINT-DE-SEANCE : % absente', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.eleve_etape_en_cours') IS NULL
     OR pg_catalog.to_regclass('public.programme_niveaux') IS NULL
     OR pg_catalog.to_regclass('public.classe_position_reprise') IS NULL THEN
    RAISE EXCEPTION 'POINT-DE-SEANCE : SOCLE-PROGRAMME ou CAHIER-C1 absent';
  END IF;
END;
$preflight$;

-- Remplace une ancre d'UNE ligne dans une fonction, presente exactement une fois ; rejouable (le texte
-- neuf deja present : rien). L'empreinte md5_functiondef d'un commentaire suit, comme 20261211261000.
CREATE OR REPLACE FUNCTION pg_temp.ps_remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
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
    RAISE EXCEPTION 'POINT-DE-SEANCE : ancre trouvee % fois dans % (1 attendue) : %',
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
-- 1. Les reglages (la direction les change ; l'architecture ne bouge pas)
-- ---------------------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES
  -- Delai pendant lequel l'enseignant peut corriger un point envoye.
  ('point_seance.modifiable_heures', pg_catalog.to_jsonb(24)),
  -- Garde-fou (REGLAGES.md) : un « A suivi » laisse par defaut compte pour une observation
  -- « Acquis » au plus N fois par semaine et par etape.
  ('point_seance.a_suivi_par_semaine', pg_catalog.to_jsonb(1)),
  -- Les seances commencees avant cet instant n'attendent aucun point (ni la paie du mois).
  ('point_seance.debut', pg_catalog.to_jsonb(pg_catalog.now())),
  -- Arbitrage du 13/11/2026, n. 1 : le point tient lieu de cahier pour la paie d'une seance.
  ('point_seance.tient_lieu_de_cahier', pg_catalog.to_jsonb(true))
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Les tables
-- ---------------------------------------------------------------------------
-- Sans cle etrangere vers sessions, a dessein (meme raison que cahier_observations) : la fonction
-- d'envoi est le seul ecrivain.
CREATE TABLE IF NOT EXISTS public.point_seance (
  session_id  uuid PRIMARY KEY,
  groupe_id   uuid NOT NULL,
  auteur_id   uuid NOT NULL REFERENCES public.profiles(id),
  envoye_le   timestamptz NOT NULL DEFAULT pg_catalog.now(),
  modifie_le  timestamptz,
  eleve_tire  uuid REFERENCES public.profiles(id),
  page_arret  smallint CHECK (page_arret IS NULL OR page_arret BETWEEN 1 AND 604),
  note        text CHECK (note IS NULL OR pg_catalog.char_length(note) BETWEEN 1 AND 1000)
);
CREATE INDEX IF NOT EXISTS point_seance_groupe_idx ON public.point_seance (groupe_id, envoye_le DESC);

COMMENT ON TABLE public.point_seance IS
  'POINT-DE-SEANCE (13/11/2026, repris le 11/12/2026) : le point de fin de seance, une ligne par seance. '
  'page_arret = ou la classe s''est arretee (page du Coran). La note est lue par l''enseignant et la '
  'direction, jamais par la famille. Aucun acces direct.';

CREATE TABLE IF NOT EXISTS public.point_seance_eleves (
  session_id  uuid NOT NULL REFERENCES public.point_seance(session_id),
  student_id  uuid NOT NULL REFERENCES public.profiles(id),
  reponse     text NOT NULL CHECK (reponse IN ('a_suivi', 'a_renforcer', 'acquis', 'pas_ecoute')),
  tire        boolean NOT NULL DEFAULT false,
  niveau_id   uuid REFERENCES public.programme_niveaux(id),
  maj_le      timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (session_id, student_id),
  -- L'eleve tire n'a pas de defaut ; les autres n'ont que « A suivi » ou « A renforcer ».
  CONSTRAINT point_seance_eleves_reponse_selon_tirage CHECK (
    (tire AND reponse IN ('acquis', 'a_renforcer', 'pas_ecoute'))
    OR (NOT tire AND reponse IN ('a_suivi', 'a_renforcer')))
);
CREATE UNIQUE INDEX IF NOT EXISTS point_seance_eleves_un_tire
  ON public.point_seance_eleves (session_id) WHERE tire;
CREATE INDEX IF NOT EXISTS point_seance_eleves_eleve_idx
  ON public.point_seance_eleves (student_id, session_id);

COMMENT ON TABLE public.point_seance_eleves IS
  'POINT-DE-SEANCE : une ligne par eleve PRESENT a la seance. a_suivi = defaut ; a_renforcer = '
  'touche ; acquis et pas_ecoute = eleve tire seulement. niveau_id = l''etape de l''eleve a '
  'l''envoi. Les absents et les presents en partie n''ont pas de ligne. Aucun acces direct.';

CREATE TABLE IF NOT EXISTS public.point_seance_journal (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id  uuid NOT NULL REFERENCES public.point_seance(session_id),
  par         uuid NOT NULL REFERENCES public.profiles(id),
  le          timestamptz NOT NULL DEFAULT pg_catalog.now(),
  reponses    jsonb NOT NULL,
  page_arret  smallint,
  note        text
);
CREATE INDEX IF NOT EXISTS point_seance_journal_session_idx
  ON public.point_seance_journal (session_id, le);

COMMENT ON TABLE public.point_seance_journal IS
  'POINT-DE-SEANCE : chaque envoi du point, tel qu''il a ete enregistre. Ajout seul. Aucun acces direct.';

ALTER TABLE public.point_seance ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.point_seance_eleves ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.point_seance_journal ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.point_seance, public.point_seance_eleves, public.point_seance_journal
  FROM PUBLIC, anon, authenticated, service_role;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON public.point_seance, public.point_seance_eleves, public.point_seance_journal FROM agent_ro';
  END IF;
END;
$agent_ro$;

-- ---------------------------------------------------------------------------
-- 3. Les faits lus : reglages, seance tenue, enseignant, presents, eleve tire
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.point_seance_reglage_int(p_cle text, p_defaut int)
RETURNS int
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'number'
                 THEN greatest((c.value #>> '{}')::numeric::int, 0) END
       FROM public.app_config c WHERE c.key = p_cle),
    p_defaut);
$function$;

-- L'instant a partir duquel une seance attend son point ; jamais d'erreur : sans reglage lisible,
-- aucune seance n'attend (rien de retroactif).
CREATE OR REPLACE FUNCTION private.point_seance_debut()
RETURNS timestamptz
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v timestamptz;
BEGIN
  BEGIN
    SELECT (c.value #>> '{}')::timestamptz INTO v FROM public.app_config c WHERE c.key = 'point_seance.debut';
  EXCEPTION WHEN OTHERS THEN
    v := NULL;
  END;
  RETURN coalesce(v, 'infinity'::timestamptz);
END;
$function$;

-- Une seance est « tenue » quand elle est close, ou en cours et son heure de fin passee. Une seance
-- annulee ou non tenue n'attend aucun point.
CREATE OR REPLACE FUNCTION private.point_seance_tenue(p_session uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT s.groupe_id IS NOT NULL
           AND (s.status = 'ended'
                OR (s.status = 'in_progress' AND s.ended_at <= pg_catalog.now()))
      FROM public.sessions s
     WHERE s.id = p_session AND s.deleted_at IS NULL), false);
$function$;

-- L'enseignant de la seance : l'enseignant effectif (remplacant compris), sinon l'attitre. Le meme
-- que celui que la paie retient (`private.pai_releve_seances`).
CREATE OR REPLACE FUNCTION private.point_seance_enseignant(p_session uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(private.c29_enseignant_effectif_session(s.id), s.teacher_id)
    FROM public.sessions s WHERE s.id = p_session AND s.deleted_at IS NULL;
$function$;

-- Les presents (presence mesuree), dans l'ordre des eleves de la classe.
CREATE OR REPLACE FUNCTION private.point_seance_presents(p_session uuid)
RETURNS TABLE (student_id uuid, rang int)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT x.profile_id,
         (pg_catalog.row_number() OVER (ORDER BY x.entree NULLS LAST, x.profile_id))::int
    FROM (
      SELECT sp.profile_id,
             (SELECT pg_catalog.min(m.joined_at) FROM public.groupe_membres m
               WHERE m.groupe_id = s.groupe_id AND m.student_id = sp.profile_id) AS entree
        FROM public.sessions s
        JOIN public.session_participants sp
          ON sp.session_id = s.id AND sp.role = 'student' AND sp.deleted_at IS NULL
        JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
       WHERE s.id = p_session AND s.deleted_at IS NULL
         AND (SELECT t.statut FROM private.presence_temps_reel(s.id, sp.profile_id) t) = 'presente'
    ) x;
$function$;

-- L'eleve tire (charte, partie 5) : le premier present, dans l'ordre des eleves de la classe, qui a
-- attendu le plus longtemps depuis son dernier tirage. « Pas eu le temps de l'ecouter » ne compte pas
-- comme un tirage : l'eleve reste en tete. Un absent garde sa place et passe a son retour. Pas de
-- tirage a la toute premiere seance tenue de la classe.
CREATE OR REPLACE FUNCTION private.point_seance_tirer(p_session uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pr.student_id
    FROM public.sessions s
    CROSS JOIN private.point_seance_presents(s.id) pr
   WHERE s.id = p_session
     AND EXISTS (SELECT 1 FROM public.sessions a
                  WHERE a.groupe_id = s.groupe_id AND a.deleted_at IS NULL
                    AND a.status = 'ended' AND a.started_at < s.started_at)
   ORDER BY (SELECT pg_catalog.max(a.started_at)
               FROM public.point_seance_eleves e
               JOIN public.sessions a ON a.id = e.session_id
              WHERE e.student_id = pr.student_id AND e.tire AND e.reponse <> 'pas_ecoute'
                AND a.started_at < s.started_at) NULLS FIRST,
            pr.rang
   LIMIT 1;
$function$;

-- La page que la salle a notee pendant CETTE seance (classe_position_reprise), proposee comme arret.
CREATE OR REPLACE FUNCTION private.point_seance_page_salle(p_session uuid)
RETURNS smallint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT c.page FROM public.classe_position_reprise c
    JOIN public.sessions s ON s.id = p_session AND s.groupe_id = c.groupe_id
   WHERE c.session_id = p_session;
$function$;

-- La page d'arret du point precedent de la meme classe : le debut de ce qui a ete vu.
CREATE OR REPLACE FUNCTION private.point_seance_page_depart(p_session uuid)
RETURNS smallint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pt.page_arret
    FROM public.sessions s
    JOIN public.sessions a ON a.groupe_id = s.groupe_id AND a.deleted_at IS NULL AND a.started_at < s.started_at
    JOIN public.point_seance pt ON pt.session_id = a.id AND pt.page_arret IS NOT NULL
   WHERE s.id = p_session
   ORDER BY a.started_at DESC
   LIMIT 1;
$function$;

-- ---------------------------------------------------------------------------
-- 4. La page de l'enseignant : lire
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.point_seance_etat(p_session uuid, p_peut_ecrire boolean)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  s public.sessions%ROWTYPE;
  pt public.point_seance%ROWTYPE;
  v_tenue boolean := private.point_seance_tenue(p_session);
  v_heures int := private.point_seance_reglage_int('point_seance.modifiable_heures', 24);
  v_jusqua timestamptz;
  v_tire uuid;
  v_eleves jsonb;
  v_hors jsonb;
BEGIN
  SELECT * INTO s FROM public.sessions x WHERE x.id = p_session AND x.deleted_at IS NULL;
  SELECT * INTO pt FROM public.point_seance x WHERE x.session_id = p_session;

  IF pt.session_id IS NOT NULL THEN
    v_jusqua := pt.envoye_le + pg_catalog.make_interval(hours => v_heures);
    v_tire := pt.eleve_tire;
    -- Un point envoye garde ses eleves : la liste ne bouge plus.
    SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'student_id', e.student_id,
             'prenom', p.first_name,
             'etape', n.nom_humain,
             'tire', e.tire,
             'reponse', e.reponse)
             ORDER BY e.tire DESC, p.first_name, e.student_id), '[]'::jsonb)
      INTO v_eleves
      FROM public.point_seance_eleves e
      JOIN public.profiles p ON p.id = e.student_id
      LEFT JOIN public.programme_niveaux n ON n.id = e.niveau_id
     WHERE e.session_id = p_session;
  ELSIF v_tenue THEN
    v_tire := private.point_seance_tirer(p_session);
    SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'student_id', pr.student_id,
             'prenom', p.first_name,
             'etape', n.nom_humain,
             'tire', pr.student_id IS NOT DISTINCT FROM v_tire,
             'reponse', CASE WHEN pr.student_id IS NOT DISTINCT FROM v_tire THEN NULL ELSE 'a_suivi' END)
             ORDER BY (pr.student_id IS NOT DISTINCT FROM v_tire) DESC, p.first_name, pr.student_id),
             '[]'::jsonb)
      INTO v_eleves
      FROM private.point_seance_presents(p_session) pr
      JOIN public.profiles p ON p.id = pr.student_id
      LEFT JOIN public.eleve_etape_en_cours f ON f.student_id = pr.student_id
      LEFT JOIN public.programme_niveaux n ON n.id = f.niveau_id;
  ELSE
    v_eleves := '[]'::jsonb;
  END IF;

  -- Ceux qui ne figurent pas au point : absents et presents en partie.
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'student_id', sp.profile_id, 'prenom', p.first_name, 'presence', t.statut)
           ORDER BY p.first_name, sp.profile_id), '[]'::jsonb)
    INTO v_hors
    FROM public.session_participants sp
    JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
    CROSS JOIN LATERAL private.presence_temps_reel(p_session, sp.profile_id) t
   WHERE sp.session_id = p_session AND sp.role = 'student' AND sp.deleted_at IS NULL
     AND v_tenue
     AND NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_eleves) x
                      WHERE x ->> 'student_id' = sp.profile_id::text);

  RETURN pg_catalog.jsonb_build_object(
    'session_id', s.id,
    'groupe_id', s.groupe_id,
    'classe', (SELECT g.libelle FROM public.groupes g WHERE g.id = s.groupe_id),
    'debut', s.started_at,
    'fin', s.ended_at,
    'tenue', v_tenue,
    'envoye', pt.session_id IS NOT NULL,
    'envoye_le', pt.envoye_le,
    'modifie_le', pt.modifie_le,
    'modifiable_jusqua', v_jusqua,
    'peut_envoyer', coalesce(p_peut_ecrire AND v_tenue
                             AND (pt.session_id IS NULL OR pg_catalog.now() <= v_jusqua), false),
    'eleve_tire', v_tire,
    -- Ou la classe s'est arretee : la page du point, sinon celle que la salle a notee.
    'page_arret', CASE WHEN pt.session_id IS NOT NULL THEN pt.page_arret
                       ELSE private.point_seance_page_salle(p_session) END,
    'page_salle', private.point_seance_page_salle(p_session) IS NOT NULL,
    'page_depart', private.point_seance_page_depart(p_session),
    'note', pt.note,
    'eleves', v_eleves,
    'hors_point', v_hors);
END;
$function$;

CREATE OR REPLACE FUNCTION public.point_seance_lire(p_session_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_enseignant boolean;
BEGIN
  v_enseignant := coalesce(
    public.app_role() = 'teacher'
    AND private.point_seance_enseignant(p_session_id) = v_user, false);
  IF NOT coalesce(v_user IS NOT NULL AND p_session_id IS NOT NULL AND public.app_account_valid()
                  AND (v_enseignant OR public.app_role() = 'admin')
                  AND EXISTS (SELECT 1 FROM public.sessions s
                               WHERE s.id = p_session_id AND s.deleted_at IS NULL
                                 AND s.groupe_id IS NOT NULL), false) THEN
    RAISE EXCEPTION 'point de seance refuse' USING errcode = '42501';
  END IF;
  RETURN private.point_seance_etat(p_session_id, v_enseignant);
END;
$function$;

COMMENT ON FUNCTION public.point_seance_lire(uuid) IS
  'POINT-DE-SEANCE : la page du point de fin de seance. Les presents (presence mesuree), l''eleve '
  'tire, les reponses deja donnees, la page d''arret (notee par la salle ou par le point), le delai de '
  'correction. Enseignant de la seance (titulaire ou remplacant) ; direction en lecture.';

-- ---------------------------------------------------------------------------
-- 5. Envoyer (et corriger pendant le delai)
-- ---------------------------------------------------------------------------
-- p_reponses : objet { "<student_id>": "a_renforcer" | "a_suivi" | "acquis" | "pas_ecoute" }. Un
-- present sans cle recoit « A suivi » (le defaut), sauf l'eleve tire : sans reponse pour lui, le point
-- ne s'envoie pas. p_page_arret : la page du Coran ou la classe s'est arretee (1 a 604), ou nulle
-- (classe qui n'est pas dans le mushaf).
CREATE OR REPLACE FUNCTION public.point_seance_envoyer(
  p_session_id uuid,
  p_reponses jsonb DEFAULT '{}'::jsonb,
  p_note text DEFAULT NULL,
  p_page_arret integer DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  s public.sessions%ROWTYPE;
  pt public.point_seance%ROWTYPE;
  v_note text := nullif(pg_catalog.btrim(coalesce(p_note, '')), '');
  v_rep jsonb := coalesce(p_reponses, '{}'::jsonb);
  v_heures int := private.point_seance_reglage_int('point_seance.modifiable_heures', 24);
  v_tire uuid;
  v_nouveau boolean;
  r record;
  v_reponse text;
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND p_session_id IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() = 'teacher'
                  AND private.point_seance_enseignant(p_session_id) = v_user, false) THEN
    RAISE EXCEPTION 'point de seance refuse' USING errcode = '42501';
  END IF;
  IF pg_catalog.jsonb_typeof(v_rep) IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'point_seance_reponse_inconnue' USING errcode = '22023';
  END IF;
  IF v_note IS NOT NULL AND pg_catalog.char_length(v_note) > 1000 THEN
    RAISE EXCEPTION 'point_seance_note_trop_longue' USING errcode = '22023';
  END IF;
  IF p_page_arret IS NOT NULL AND (p_page_arret < 1 OR p_page_arret > 604) THEN
    RAISE EXCEPTION 'point_seance_page_hors_coran' USING errcode = '22023';
  END IF;

  -- Un seul envoi a la fois pour une seance.
  SELECT * INTO s FROM public.sessions x
   WHERE x.id = p_session_id AND x.deleted_at IS NULL FOR UPDATE;
  IF NOT private.point_seance_tenue(p_session_id) THEN
    RAISE EXCEPTION 'point_seance_seance_non_tenue' USING errcode = '22023';
  END IF;

  SELECT * INTO pt FROM public.point_seance x WHERE x.session_id = p_session_id;
  v_nouveau := pt.session_id IS NULL;
  IF NOT v_nouveau
     AND pg_catalog.now() > pt.envoye_le + pg_catalog.make_interval(hours => v_heures) THEN
    RAISE EXCEPTION 'point_seance_delai_depasse' USING errcode = '22023';
  END IF;

  IF v_nouveau THEN
    v_tire := private.point_seance_tirer(p_session_id);
    IF NOT EXISTS (SELECT 1 FROM private.point_seance_presents(p_session_id)) THEN
      RAISE EXCEPTION 'point_seance_aucun_present' USING errcode = '22023';
    END IF;
  ELSE
    v_tire := pt.eleve_tire;
  END IF;

  -- Jamais une reponse pour un eleve qui n'est pas au point (absent, present en partie, eleve d'une
  -- autre classe).
  IF EXISTS (
    SELECT 1 FROM pg_catalog.jsonb_object_keys(v_rep) k
     WHERE NOT EXISTS (
       SELECT 1 FROM private.point_seance_presents(p_session_id) pr
        WHERE v_nouveau AND pr.student_id::text = k
       UNION ALL
       SELECT 1 FROM public.point_seance_eleves e
        WHERE NOT v_nouveau AND e.session_id = p_session_id AND e.student_id::text = k)) THEN
    RAISE EXCEPTION 'point_seance_eleve_absent' USING errcode = '22023';
  END IF;

  IF v_nouveau THEN
    INSERT INTO public.point_seance (session_id, groupe_id, auteur_id, eleve_tire, page_arret, note)
    VALUES (p_session_id, s.groupe_id, v_user, v_tire, p_page_arret::smallint, v_note);
  ELSE
    UPDATE public.point_seance
       SET modifie_le = pg_catalog.now(), note = v_note, page_arret = p_page_arret::smallint
     WHERE session_id = p_session_id;
  END IF;

  FOR r IN
    SELECT pr.student_id,
           (SELECT f.niveau_id FROM public.eleve_etape_en_cours f
             WHERE f.student_id = pr.student_id) AS niveau_id
      FROM private.point_seance_presents(p_session_id) pr
     WHERE v_nouveau
    UNION ALL
    SELECT e.student_id, e.niveau_id
      FROM public.point_seance_eleves e
     WHERE NOT v_nouveau AND e.session_id = p_session_id
  LOOP
    v_reponse := v_rep ->> r.student_id::text;
    IF r.student_id IS NOT DISTINCT FROM v_tire THEN
      IF v_reponse IS NULL OR v_reponse NOT IN ('acquis', 'a_renforcer', 'pas_ecoute') THEN
        RAISE EXCEPTION 'point_seance_eleve_tire_sans_reponse' USING errcode = '22023';
      END IF;
    ELSE
      v_reponse := coalesce(v_reponse, 'a_suivi');
      IF v_reponse NOT IN ('a_suivi', 'a_renforcer') THEN
        RAISE EXCEPTION 'point_seance_reponse_inconnue' USING errcode = '22023';
      END IF;
    END IF;
    INSERT INTO public.point_seance_eleves (session_id, student_id, reponse, tire, niveau_id)
    VALUES (p_session_id, r.student_id, v_reponse,
            r.student_id IS NOT DISTINCT FROM v_tire, r.niveau_id)
    ON CONFLICT (session_id, student_id)
    DO UPDATE SET reponse = EXCLUDED.reponse, maj_le = pg_catalog.now()
     WHERE public.point_seance_eleves.reponse IS DISTINCT FROM EXCLUDED.reponse;
  END LOOP;

  -- La position de reprise de la classe suit l'arret (la preparation de la seance suivante la relit),
  -- sauf si une seance plus recente l'a deja deplacee.
  IF p_page_arret IS NOT NULL THEN
    INSERT INTO public.classe_position_reprise AS c
      (groupe_id, support, page, session_id, presentee_par, presentee_le)
    VALUES (s.groupe_id, 'mushaf', p_page_arret::smallint, p_session_id, v_user, pg_catalog.now())
    ON CONFLICT (groupe_id) DO UPDATE
      SET page = EXCLUDED.page, session_id = EXCLUDED.session_id,
          presentee_par = EXCLUDED.presentee_par, presentee_le = EXCLUDED.presentee_le
      WHERE c.session_id = EXCLUDED.session_id
         OR coalesce((SELECT x.started_at FROM public.sessions x WHERE x.id = c.session_id), '-infinity')
            <= s.started_at;
  END IF;

  INSERT INTO public.point_seance_journal (session_id, par, reponses, page_arret, note)
  SELECT p_session_id, v_user,
         coalesce(pg_catalog.jsonb_object_agg(e.student_id::text, e.reponse), '{}'::jsonb),
         p_page_arret::smallint, v_note
    FROM public.point_seance_eleves e
   WHERE e.session_id = p_session_id;

  RETURN private.point_seance_etat(p_session_id, true);
END;
$function$;

COMMENT ON FUNCTION public.point_seance_envoyer(uuid, jsonb, text, integer) IS
  'POINT-DE-SEANCE : envoie le point de fin de seance, ou le corrige pendant le delai '
  '(point_seance.modifiable_heures). Enseignant de la seance seul. Refuse : seance non tenue, eleve tire '
  'sans reponse, reponse pour un eleve qui n''est pas present, page hors du Coran, delai depasse. Le point '
  'libere la paie de la seance (tient lieu de cahier) et, s''il n''en manque plus, le versement du mois.';

-- ---------------------------------------------------------------------------
-- 6. Les points a ecrire, et ce qui fait attendre le versement du mois (P7)
-- ---------------------------------------------------------------------------
-- Une seance qui attend son point : tenue, commencee depuis point_seance.debut, au moins un present,
-- sans point.
CREATE OR REPLACE FUNCTION private.point_seance_attendu(p_session uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT s.started_at >= private.point_seance_debut()
           AND private.point_seance_tenue(s.id)
           AND NOT EXISTS (SELECT 1 FROM public.point_seance pt WHERE pt.session_id = s.id)
           AND EXISTS (SELECT 1 FROM private.point_seance_presents(s.id))
      FROM public.sessions s WHERE s.id = p_session AND s.deleted_at IS NULL), false);
$function$;

CREATE OR REPLACE FUNCTION public.points_seance_a_faire()
RETURNS TABLE (session_id uuid, groupe_id uuid, classe text, debut timestamptz, fin timestamptz)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
#variable_conflict use_column
DECLARE
  v_user uuid := auth.uid();
BEGIN
  IF NOT coalesce(v_user IS NOT NULL AND public.app_account_valid()
                  AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'points de seance refuses' USING errcode = '42501';
  END IF;
  RETURN QUERY
    SELECT s.id, s.groupe_id, g.libelle, s.started_at, s.ended_at
      FROM public.sessions s
      JOIN public.groupes g ON g.id = s.groupe_id
     WHERE s.deleted_at IS NULL
       AND s.started_at >= private.point_seance_debut()
       AND (s.teacher_id = v_user
            OR EXISTS (SELECT 1 FROM public.remplacements_seance r
                        WHERE r.session_id = s.id AND r.enseignant_remplacant_id = v_user))
       AND private.point_seance_enseignant(s.id) = v_user
       AND private.point_seance_attendu(s.id)
     ORDER BY s.started_at
     LIMIT 200;
END;
$function$;

COMMENT ON FUNCTION public.points_seance_a_faire() IS
  'POINT-DE-SEANCE : les seances tenues de l''enseignant connecte (titulaire ou remplacant) qui '
  'attendent encore leur point, les plus anciennes d''abord, depuis point_seance.debut. Les memes que '
  'celles qui font attendre le versement du mois (private.pai_points_manquants).';

-- P7 : les seances du mois de paie de [p_enseignant] qui attendent leur point. Le mois de paie est
-- celui de `private.pai_releve_seances` (la meme seance, le meme mois que son montant).
CREATE OR REPLACE FUNCTION private.pai_points_manquants(p_enseignant uuid, p_mois date)
RETURNS TABLE (seance uuid, groupe uuid, debut timestamptz)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT r.seance, r.groupe, r.debut
    FROM private.pai_releve_seances(
           pg_catalog.date_trunc('month', p_mois)::timestamp AT TIME ZONE private.bf1_fuseau_comptable(),
           (pg_catalog.date_trunc('month', p_mois) + interval '1 month')::timestamp
             AT TIME ZONE private.bf1_fuseau_comptable()) r
   WHERE p_enseignant IS NOT NULL AND p_mois IS NOT NULL
     AND r.enseignant = p_enseignant
     AND private.point_seance_attendu(r.seance);
$function$;

-- Pour l'ecran : null s'il ne manque aucun point ; sinon le nombre et la liste des seances.
CREATE OR REPLACE FUNCTION private.pai_point_attente_json(p_enseignant uuid, p_mois date)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN pg_catalog.count(*) = 0 THEN NULL ELSE pg_catalog.jsonb_build_object(
           'nombre', pg_catalog.count(*)::int,
           'seances', pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'seanceId', m.seance, 'classeId', m.groupe, 'classe', g.libelle, 'debut', m.debut)
             ORDER BY m.debut, m.seance)) END
    FROM private.pai_points_manquants(p_enseignant, p_mois) m
    LEFT JOIN public.groupes g ON g.id = m.groupe;
$function$;

-- Le point tient lieu de cahier pour la paie de la seance (arbitrage du 13/11/2026, n. 1).
CREATE OR REPLACE FUNCTION private.point_seance_couvre(p_session uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c
                    WHERE c.key = 'point_seance.tient_lieu_de_cahier'), false)
     AND EXISTS (SELECT 1 FROM public.point_seance pt WHERE pt.session_id = p_session);
$function$;

-- ---------------------------------------------------------------------------
-- 7. Le hub : l'historique des seances d'un eleve, et ce que le serveur en deduit
-- ---------------------------------------------------------------------------
-- Ce que le serveur deduit seul, par etape (pas encore par objectif : le plan de la classe n'existe
-- pas) :
--   * acquis : chaque « Acquis » touche compte ; un « A suivi » laisse par defaut compte au plus
--     `point_seance.a_suivi_par_semaine` fois par semaine et par etape ;
--   * a_renforcer : la derniere reponse de l'eleve sur l'etape est « A renforcer » ;
--   * deux_de_suite : ses deux dernieres reponses sur l'etape sont « A renforcer » (regle 14 ;
--     enseignant et direction seuls) ;
--   * travail : « cible » apres un « A renforcer », « relire » sinon ;
--   * page_arret : ou la classe s'est arretee ce jour-la (ce qui a ete travaille).
-- « Pas eu le temps de l'ecouter » n'ecrit aucune observation. Une absence ou une presence partielle
-- n'est jamais un « A renforcer ».
CREATE OR REPLACE FUNCTION public.historique_seances_eleve(p_eleve_id uuid, p_limite int DEFAULT 30)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_groupe uuid;
  v_famille boolean;
  v_ecole boolean;
  v_limite int := least(greatest(coalesce(p_limite, 30), 1), 100);
  v_par_semaine int := private.point_seance_reglage_int('point_seance.a_suivi_par_semaine', 1);
  v_etape uuid;
  v_seances jsonb;
  v_synthese jsonb;
BEGIN
  SELECT m.groupe_id INTO v_groupe
    FROM public.groupe_membres m
    JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
   WHERE m.student_id = p_eleve_id AND m.left_at IS NULL
   ORDER BY m.joined_at DESC, m.groupe_id
   LIMIT 1;

  v_famille := coalesce(
       (public.app_role() = 'student' AND p_eleve_id = v_user)
    OR (public.app_role() = 'guardian' AND p_eleve_id = v_user
        AND EXISTS (SELECT 1 FROM public.student_profiles sp
                     WHERE sp.profile_id = v_user AND sp.titulaire_profile_id = v_user
                       AND sp.deleted_at IS NULL))
    OR (public.app_role() = 'guardian'
        AND EXISTS (SELECT 1 FROM public.profiles p
                     WHERE p.id = p_eleve_id AND p.role = 'student' AND p.deleted_at IS NULL
                       AND p.household_id IS NOT NULL
                       AND p.household_id = public.app_household_id())), false);
  v_ecole := coalesce(
       public.app_role() = 'admin'
    OR (v_groupe IS NOT NULL AND private.cahier_c1_peut_lire_classe(v_groupe)), false);

  -- L'enfant de 6 a 9 ans ne lit pas l'historique avec son compte : son tuteur le lit (charte,
  -- partie 10). Meme regle que les dates du lot 1.
  IF NOT coalesce(v_user IS NOT NULL AND p_eleve_id IS NOT NULL AND public.app_account_valid()
                  AND (v_famille OR v_ecole)
                  AND NOT (NOT v_ecole AND private.dates_retenues(p_eleve_id, v_groupe)), false) THEN
    RAISE EXCEPTION 'historique des seances refuse' USING errcode = '42501';
  END IF;

  SELECT f.niveau_id INTO v_etape FROM public.eleve_etape_en_cours f WHERE f.student_id = p_eleve_id;

  SELECT coalesce(pg_catalog.jsonb_agg(l.ligne ORDER BY l.debut DESC), '[]'::jsonb)
    INTO v_seances
    FROM (
      SELECT s.started_at AS debut,
             pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
               'session_id', s.id,
               'debut', s.started_at,
               'classe', g.libelle,
               'presence', (SELECT t.statut FROM private.presence_temps_reel(s.id, p_eleve_id) t),
               'point', pt.session_id IS NOT NULL,
               -- La famille lit « A suivi » ou « A renforcer », et rien d'autre.
               'reponse', CASE
                 WHEN e.reponse IS NULL THEN NULL
                 WHEN v_ecole THEN e.reponse
                 WHEN e.reponse = 'a_renforcer' THEN 'a_renforcer'
                 WHEN e.reponse = 'pas_ecoute' THEN NULL
                 ELSE 'a_suivi' END,
               'etape', n.nom_humain,
               'page_arret', pt.page_arret,
               'travail', CASE WHEN e.reponse IS NULL THEN NULL
                               WHEN e.reponse = 'a_renforcer' THEN 'cible' ELSE 'relire' END,
               'tire', CASE WHEN v_ecole THEN e.tire END,
               'note', CASE WHEN v_ecole THEN pt.note END)) AS ligne
        FROM public.session_participants sp
        JOIN public.sessions s ON s.id = sp.session_id AND s.deleted_at IS NULL
        JOIN public.groupes g ON g.id = s.groupe_id
        LEFT JOIN public.point_seance pt ON pt.session_id = s.id
        LEFT JOIN public.point_seance_eleves e ON e.session_id = s.id AND e.student_id = p_eleve_id
        LEFT JOIN public.programme_niveaux n ON n.id = e.niveau_id
       WHERE sp.profile_id = p_eleve_id AND sp.role = 'student' AND sp.deleted_at IS NULL
         AND private.point_seance_tenue(s.id)
       ORDER BY s.started_at DESC
       LIMIT v_limite
    ) l;

  WITH obs AS (
    SELECT e.reponse, e.niveau_id, s.started_at,
           pg_catalog.date_trunc('week', s.started_at AT TIME ZONE coalesce(g.timezone_iana, 'UTC')) AS semaine,
           pg_catalog.row_number() OVER (PARTITION BY e.niveau_id ORDER BY s.started_at DESC) AS recul
      FROM public.point_seance_eleves e
      JOIN public.sessions s ON s.id = e.session_id AND s.deleted_at IS NULL
      JOIN public.groupes g ON g.id = s.groupe_id
     WHERE e.student_id = p_eleve_id AND e.reponse <> 'pas_ecoute'
       AND e.niveau_id IS NOT DISTINCT FROM v_etape
  ),
  defauts AS (
    SELECT least(pg_catalog.count(*), v_par_semaine)::int AS n
      FROM obs WHERE reponse = 'a_suivi' GROUP BY semaine
  )
  SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'etape', (SELECT n.nom_humain FROM public.programme_niveaux n WHERE n.id = v_etape),
           'points', (SELECT pg_catalog.count(*)::int FROM obs),
           'acquis', (SELECT pg_catalog.count(*)::int FROM obs WHERE reponse = 'acquis')
                     + coalesce((SELECT pg_catalog.sum(d.n)::int FROM defauts d), 0),
           'a_renforcer', coalesce((SELECT o.reponse = 'a_renforcer' FROM obs o WHERE o.recul = 1), false),
           'a_renforcer_depuis', (SELECT o.started_at FROM obs o
                                   WHERE o.recul = 1 AND o.reponse = 'a_renforcer'),
           'travail', (SELECT CASE WHEN o.reponse = 'a_renforcer' THEN 'cible' ELSE 'relire' END
                         FROM obs o WHERE o.recul = 1),
           'deux_de_suite', CASE WHEN v_ecole THEN
             coalesce((SELECT pg_catalog.count(*) = 2 FROM obs o
                        WHERE o.recul <= 2 AND o.reponse = 'a_renforcer'), false) END))
    INTO v_synthese;

  RETURN pg_catalog.jsonb_build_object(
    'eleve_id', p_eleve_id,
    'lecteur', CASE WHEN v_ecole THEN 'academie' ELSE 'famille' END,
    'synthese', v_synthese,
    'seances', v_seances);
END;
$function$;

COMMENT ON FUNCTION public.historique_seances_eleve(uuid, int) IS
  'POINT-DE-SEANCE : l''historique des seances d''un eleve, ecrit par le systeme (presence mesuree, '
  'points de fin de seance, page d''arret), et ce que le serveur en deduit (acquis, a renforcer, '
  'travail). Enseignant de la classe, remplacant dans sa fenetre, direction : tout, note comprise. Tuteur '
  'du foyer, adulte, eleve de 10 ans et plus : sans note ni tirage. Refuse au compte d''un enfant de 6 a 9 ans.';

-- ---------------------------------------------------------------------------
-- 8. Droits des fonctions
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH v_oid IN ARRAY ARRAY[
    'private.point_seance_reglage_int(text,integer)'::pg_catalog.regprocedure,
    'private.point_seance_debut()'::pg_catalog.regprocedure,
    'private.point_seance_tenue(uuid)'::pg_catalog.regprocedure,
    'private.point_seance_enseignant(uuid)'::pg_catalog.regprocedure,
    'private.point_seance_presents(uuid)'::pg_catalog.regprocedure,
    'private.point_seance_tirer(uuid)'::pg_catalog.regprocedure,
    'private.point_seance_page_salle(uuid)'::pg_catalog.regprocedure,
    'private.point_seance_page_depart(uuid)'::pg_catalog.regprocedure,
    'private.point_seance_etat(uuid,boolean)'::pg_catalog.regprocedure,
    'private.point_seance_attendu(uuid)'::pg_catalog.regprocedure,
    'private.point_seance_couvre(uuid)'::pg_catalog.regprocedure,
    'private.pai_points_manquants(uuid,date)'::pg_catalog.regprocedure,
    'private.pai_point_attente_json(uuid,date)'::pg_catalog.regprocedure,
    'public.point_seance_lire(uuid)'::pg_catalog.regprocedure,
    'public.point_seance_envoyer(uuid,jsonb,text,integer)'::pg_catalog.regprocedure,
    'public.points_seance_a_faire()'::pg_catalog.regprocedure,
    'public.historique_seances_eleve(uuid,integer)'::pg_catalog.regprocedure] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_oid);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_oid);
    END IF;
  END LOOP;
END;
$droits$;
GRANT EXECUTE ON FUNCTION public.point_seance_lire(uuid),
  public.point_seance_envoyer(uuid, jsonb, text, integer), public.points_seance_a_faire(),
  public.historique_seances_eleve(uuid, integer) TO authenticated;

COMMENT ON FUNCTION private.pai_points_manquants(uuid, date) IS
  'POINT-DE-SEANCE (P7 du guide) : les seances du mois de paie d''un enseignant (private.pai_releve_seances) '
  'qui attendent leur point de fin de seance. Une seule suffit pour que le versement du mois attende. Privee.';
COMMENT ON FUNCTION private.pai_point_attente_json(uuid, date) IS
  'POINT-DE-SEANCE (P7) : null s''il ne manque aucun point ; sinon {nombre, seances[]} pour l''ecran. Privee.';
COMMENT ON FUNCTION private.point_seance_couvre(uuid) IS
  'POINT-DE-SEANCE : vrai quand la seance a son point et que point_seance.tient_lieu_de_cahier est vrai '
  '(arbitrage du 13/11/2026, n. 1). Lu par private.cahier_semaine_couvert. Privee.';

-- ---------------------------------------------------------------------------
-- 9. La paie lit le point (ancres d'une seule ligne)
-- ---------------------------------------------------------------------------
-- 9.1 Le point tient lieu de cahier.
SELECT pg_temp.ps_remplacer('private.cahier_semaine_couvert(uuid)'::regprocedure,
  'EXISTS (SELECT 1 FROM public.lesson_reports lr',
  'private.point_seance_couvre(p_seance) OR EXISTS (SELECT 1 FROM public.lesson_reports lr');

-- 9.2 Les revenus de l'enseignant : ce qui fait attendre le versement du mois.
SELECT pg_temp.ps_remplacer('public.mes_revenus_enseignant(date)'::regprocedure,
  $a$'remplacement', private.pai_remplacement_json(v_uid, v_mois, v_devise),$a$,
  $b$'remplacement', private.pai_remplacement_json(v_uid, v_mois, v_devise),
    'attentePoint', private.pai_point_attente_json(v_uid, v_mois),$b$);

-- 9.3 Le releve d'un enseignant (direction).
SELECT pg_temp.ps_remplacer('public.releve_paie_seances(date,uuid)'::regprocedure,
  $a$'remplacement', private.pai_remplacement_json(p_enseignant, v_mois, v_devise),$a$,
  $b$'remplacement', private.pai_remplacement_json(p_enseignant, v_mois, v_devise),
    'attentePoint', private.pai_point_attente_json(p_enseignant, v_mois),$b$);

-- 9.4 Le releve mensuel (direction) : par enseignant.
SELECT pg_temp.ps_remplacer('public.releve_paie_mensuel(date)'::regprocedure,
  $a$'montantAutres', private.bf1_montant(e.montant_autres, v_devise),$a$,
  $b$'montantAutres', private.bf1_montant(e.montant_autres, v_devise),
           'attentePoint', private.pai_point_attente_json(e.enseignant, v_mois),$b$);

-- 9.5 Noter un versement : refuse tant que le mois attend le point.
SELECT pg_temp.ps_remplacer(
  'public.versement_paie_noter(uuid,bigint,text,date,text,text,date,text,uuid)'::regprocedure,
  'INSERT INTO public.versements_paie',
  $b$-- POINT-DE-SEANCE (P7 du guide) : tant qu'un point de fin de seance manque, la paie du mois attend.
  IF private.pai_point_attente_json(p_enseignant, date_trunc('month', p_mois)::date) IS NOT NULL THEN
    RAISE EXCEPTION 'versement_attente_point' USING ERRCODE = '22023',
      HINT = 'Un point de fin de seance manque pour ce mois : le versement attend qu''il soit ecrit.';
  END IF;
  INSERT INTO public.versements_paie$b$);

-- 9.6 Le fichier Wise : l'enseignant dont le mois attend le point est mis a part, sans ligne.
SELECT pg_temp.ps_remplacer('public.versement_export_wise(date)'::regprocedure,
  $a$v_nom := pg_catalog.btrim(coalesce(e ->> 'prenom', '') || ' ' || coalesce(e ->> 'nom', ''));$a$,
  $b$v_nom := pg_catalog.btrim(coalesce(e ->> 'prenom', '') || ' ' || coalesce(e ->> 'nom', ''));
    -- POINT-DE-SEANCE (P7 du guide) : la paie du mois attend le point de fin de seance.
    IF pg_catalog.jsonb_typeof(e -> 'attentePoint') = 'object' THEN
      v_manquants := v_manquants || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
        'enseignantId', v_id, 'nom', v_nom, 'matricule', v_matricule,
        'montant', pg_catalog.jsonb_build_object('mineur', v_reste, 'devise', v_devise),
        'raison', 'attente_point'));
      CONTINUE;
    END IF;$b$);

-- ---------------------------------------------------------------------------
-- 10. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  t text;
  f text;
BEGIN
  FOREACH t IN ARRAY ARRAY['public.point_seance', 'public.point_seance_eleves', 'public.point_seance_journal'] LOOP
    IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = t::pg_catalog.regclass) THEN
      RAISE EXCEPTION 'POINT-DE-SEANCE postflight : RLS absente sur %', t;
    END IF;
    IF pg_catalog.has_table_privilege('authenticated', t, 'SELECT')
       OR pg_catalog.has_table_privilege('authenticated', t, 'INSERT')
       OR pg_catalog.has_table_privilege('authenticated', t, 'UPDATE')
       OR pg_catalog.has_table_privilege('anon', t, 'SELECT') THEN
      RAISE EXCEPTION 'POINT-DE-SEANCE postflight : droits directs inattendus sur %', t;
    END IF;
  END LOOP;
  FOREACH f IN ARRAY ARRAY['public.point_seance_lire(uuid)', 'public.point_seance_envoyer(uuid,jsonb,text,integer)',
                           'public.points_seance_a_faire()', 'public.historique_seances_eleve(uuid,integer)'] LOOP
    IF pg_catalog.has_function_privilege('anon', f, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'POINT-DE-SEANCE postflight : droits inattendus sur %', f;
    END IF;
  END LOOP;
  FOREACH f IN ARRAY ARRAY['private.point_seance_etat(uuid,boolean)', 'private.point_seance_tirer(uuid)',
                           'private.point_seance_presents(uuid)', 'private.point_seance_tenue(uuid)',
                           'private.pai_points_manquants(uuid,date)', 'private.pai_point_attente_json(uuid,date)',
                           'private.point_seance_couvre(uuid)'] LOOP
    IF pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'POINT-DE-SEANCE postflight : fonction privee ouverte : %', f;
    END IF;
  END LOOP;
  IF EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE (p.proname LIKE 'point_seance%' OR p.proname IN ('points_seance_a_faire', 'historique_seances_eleve',
                                                               'pai_points_manquants', 'pai_point_attente_json'))
          AND n.nspname IN ('public', 'private')
          AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']::text[])) THEN
    RAISE EXCEPTION 'POINT-DE-SEANCE postflight : SECURITY DEFINER ou search_path incorrect';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.cahier_semaine_couvert(uuid)'::pg_catalog.regprocedure),
                       'private.point_seance_couvre') = 0 THEN
    RAISE EXCEPTION 'POINT-DE-SEANCE postflight : le point ne tient pas lieu de cahier';
  END IF;
  FOREACH f IN ARRAY ARRAY['public.releve_paie_mensuel(date)', 'public.releve_paie_seances(date,uuid)',
                           'public.mes_revenus_enseignant(date)',
                           'public.versement_paie_noter(uuid,bigint,text,date,text,text,date,text,uuid)',
                           'public.versement_export_wise(date)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(f::pg_catalog.regprocedure), 'attentePoint') = 0
       AND pg_catalog.strpos(pg_catalog.pg_get_functiondef(f::pg_catalog.regprocedure), 'pai_point_attente_json') = 0 THEN
      RAISE EXCEPTION 'POINT-DE-SEANCE postflight : % ne lit pas le point', f;
    END IF;
  END LOOP;
  -- PAIE-SUITE garde ses ancres (rien n'est casse).
  FOREACH f IN ARRAY ARRAY['public.releve_paie_mensuel(date)', 'public.releve_paie_seances(date,uuid)',
                           'public.mes_revenus_enseignant(date)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(f::pg_catalog.regprocedure), 'private.pai_remplacement') = 0 THEN
      RAISE EXCEPTION 'POINT-DE-SEANCE postflight : % a perdu le minimum de remplacement', f;
    END IF;
  END LOOP;
END;
$postflight$;
