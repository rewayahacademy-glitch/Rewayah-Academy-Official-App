-- GE V1-S-MOTEURS (4/6) : moteur (b), public.enseignants_conseilles.
-- Specification : docs/current/GESTION-ELEVES/MOTEURS.md §4 et §7.1. Lecture seule (STABLE), capacite classes.voir.
-- Les contraintes dures reprennent une pour une les refus de app_private.verifier_affectation_enseignant (la porte) ;
-- les chevauchements sont compares en minutes de semaine aux quatre semaines de reference (limite P3).

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.classes_conseillees(uuid,uuid,text,jsonb,text,integer)') IS NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : migration 20261210152000 absente';
  END IF;
  IF pg_catalog.to_regprocedure('public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : enseignants_conseilles deja installee';
  END IF;
  IF pg_catalog.to_regprocedure('private.remplacement_rang(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.remplacant_libre_a_l_heure(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.c29_enseignant_effectif_session(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.praxis_reponses(uuid)') IS NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : fonction de remplacement ou de candidature absente';
  END IF;
END
$preflight$;

-- Combien de creneaux de la classe (c, a plat, durees) sont couverts aux quatre saisons par les heures declarees.
CREATE FUNCTION private.moteur_couverts(p_dispo integer[], p_c integer[], p_durees integer[])
RETURNS integer
LANGUAGE plpgsql IMMUTABLE SET search_path = ''
AS $f$
DECLARE
  nc integer := coalesce(pg_catalog.cardinality(p_c), 0) / 4;
  nd integer := coalesce(pg_catalog.cardinality(p_dispo), 0) / 4;
  i integer; r integer; j integer; k integer; t integer; couvre boolean; ok boolean; n integer := 0;
BEGIN
  IF nd = 0 THEN RETURN 0; END IF;
  FOR i IN 0 .. nc - 1 LOOP
    ok := true;
    FOR r IN 1 .. 4 LOOP
      FOR k IN 0 .. ((p_durees[i + 1] + 59) / 60) - 1 LOOP
        t := p_c[i * 4 + r] + 60 * k;
        couvre := false;
        FOR j IN 0 .. nd - 1 LOOP
          IF ((t - p_dispo[j * 4 + r]) % 10080 + 10080) % 10080 < 60 THEN couvre := true; EXIT; END IF;
        END LOOP;
        IF NOT couvre THEN ok := false; EXIT; END IF;
      END LOOP;
      IF NOT ok THEN EXIT; END IF;
    END LOOP;
    IF ok THEN n := n + 1; END IF;
  END LOOP;
  RETURN n;
END;
$f$;

-- Part ponderee (par saison) des creneaux (minutes de semaine UTC a plat) dont l'heure locale de debut, avec les
-- decalages p_off du fuseau de l'enseignant, est dans la plage [debut, fin). Arithmetique entiere.
CREATE FUNCTION private.moteur_part_plage(p_plage integer[], p_off integer[], p_m integer[])
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_w numeric[] := private.moteur_poids_saisons();
  n integer := coalesce(pg_catalog.cardinality(p_m), 0) / 4;
  i integer; r integer; v integer; v_dans numeric := 0; v_hors integer := NULL;
BEGIN
  IF n = 0 OR p_off IS NULL THEN RETURN NULL; END IF;
  FOR i IN 0 .. n - 1 LOOP
    FOR r IN 1 .. 4 LOOP
      v := (((p_m[i * 4 + r] + p_off[r]) % 1440) + 1440) % 1440;
      IF private.moteur_dans_plage((v / 60)::numeric, p_plage[1], p_plage[2]) THEN
        v_dans := v_dans + v_w[r] / n;
      ELSIF v_hors IS NULL THEN
        v_hors := v / 60;
      END IF;
    END LOOP;
  END LOOP;
  RETURN pg_catalog.jsonb_build_object('part', v_dans, 'heure_locale', v_hors);
END;
$f$;

CREATE FUNCTION public.enseignants_conseilles(
  p_classe_id uuid DEFAULT NULL,
  p_session_id uuid DEFAULT NULL,
  p_projet jsonb DEFAULT NULL,
  p_mode text DEFAULT NULL,
  p_exiger_disponibilites boolean DEFAULT NULL,
  p_options jsonb DEFAULT '{}'::jsonb,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 20
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_neutre numeric := (private.moteur_reglage('moteur.note_neutre') #>> '{}')::numeric;
  v_marge numeric := (private.moteur_reglage('moteur.marge_equivalence') #>> '{}')::numeric;
  v_cmin numeric := (private.moteur_reglage('moteur.completude_min_conseil') #>> '{}')::numeric;
  v_seuil numeric := (private.moteur_reglage('moteur.enseignants.seuil_conseille') #>> '{}')::numeric;
  v_poids jsonb;
  v_cont_jours integer := (private.moteur_reglage('moteur.enseignants.continuite_jours') #>> '{}')::integer;
  v_cont_n integer := (private.moteur_reglage('moteur.enseignants.continuite_seances') #>> '{}')::integer;
  v_confort integer[] := ARRAY(SELECT x::integer FROM pg_catalog.jsonb_array_elements_text(private.moteur_reglage('moteur.enseignants.plage_confort')) x);
  v_classes_max integer := app_private.classes_max_par_enseignant();
  v_duree_ind integer := public.app_config_int('session_duration_minutes', 60);
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_lundis date[] := private.moteur_lundis();
  v_mode text; v_bandes text[]; v_cur jsonb; v_cur_rang integer := 0;
  -- cible
  v_cible_id uuid; v_titulaire uuid; v_type text; v_genre text; v_langue text; v_fuseau text;
  v_jours integer[]; v_heures integer[]; v_durees integer[]; v_m integer[]; v_foyers uuid[] := '{}';
  v_creneaux jsonb; v_seance jsonb := NULL; v_deb timestamptz; v_attente boolean; v_exiger boolean;
  v_projet_obj jsonb := NULL; v_classe jsonb := NULL;
  -- precalculs
  v_occ jsonb; v_conf jsonb; v_seances_hors uuid[]; v_cont jsonb := '{}'::jsonb; v_fr_ens uuid[] := '{}'; v_fr_autres integer := 0;
  v_jour_n jsonb := '{}'::jsonb; v_continuite_applicable boolean := false;
  v_t record; v_crit jsonb; v_bloc jsonb; v_res jsonb; v_arr jsonb[] := '{}'; v_na integer := 0; v_lignes jsonb;
  v_note numeric; v_n integer; v_min integer; v_cap_min integer; v_cap integer; v_couv integer; v_nsl integer;
  v_dispo_m integer[]; v_part jsonb; v_publics jsonb; v_cand uuid; v_rang smallint; v_c_n integer; v_c_min integer;
  v_info jsonb; v_pos integer;
  v_ord jsonb; v_page jsonb; v_compte jsonb; v_nconseille integer; v_total integer; v_cause text; v_suite jsonb;
  v_prefs text[];
  v_w numeric;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF ((p_classe_id IS NOT NULL)::integer + (p_session_id IS NOT NULL)::integer + (p_projet IS NOT NULL)::integer) <> 1
     OR p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 50
     OR (p_mode IS NOT NULL AND p_mode NOT IN ('creation', 'reaffectation', 'remplacement')) THEN
    RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_cur := private.moteur_curseur_lire(p_curseur);
  v_cur_rang := coalesce((v_cur ->> 'r')::integer, 0);
  IF p_options ? 'bandes' THEN
    SELECT pg_catalog.array_agg(b) INTO v_bandes FROM pg_catalog.jsonb_array_elements_text(p_options -> 'bandes') b;
  END IF;

  -- La cible : une classe, une seance (mode remplacement) ou un projet.
  IF p_session_id IS NOT NULL THEN
    SELECT s.started_at, s.groupe_id INTO v_deb, v_cible_id FROM public.sessions s
     WHERE s.id = p_session_id AND s.deleted_at IS NULL AND s.groupe_id IS NOT NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'MoteurSujetIntrouvable' USING ERRCODE = 'P0002'; END IF;
    v_mode := 'remplacement';
    IF p_mode IS NOT NULL AND p_mode <> 'remplacement' THEN RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023'; END IF;
  ELSIF p_classe_id IS NOT NULL THEN
    v_cible_id := p_classe_id;
  END IF;

  IF v_cible_id IS NOT NULL THEN
    SELECT c.teacher_id, c.type_public, c.genre_public, c.langue_code, c.timezone_iana, c.jours, c.heures, c.durees, c.m,
           c.foyers_enfants
      INTO v_titulaire, v_type, v_genre, v_langue, v_fuseau, v_jours, v_heures, v_durees, v_m, v_foyers
      FROM private.moteur_classes() c WHERE c.id = v_cible_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'MoteurSujetIntrouvable' USING ERRCODE = 'P0002'; END IF;
    IF v_mode IS NULL THEN
      v_mode := coalesce(p_mode, CASE WHEN v_titulaire IS NOT NULL THEN 'reaffectation' ELSE 'creation' END);
    END IF;
    IF v_mode = 'remplacement' AND p_session_id IS NULL THEN RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023'; END IF;
    v_exiger := coalesce(p_exiger_disponibilites, true);
  ELSE
    -- projet de classe pas encore creee
    v_mode := coalesce(p_mode, 'creation');
    IF v_mode <> 'creation' OR pg_catalog.jsonb_typeof(p_projet -> 'creneaux') IS DISTINCT FROM 'array'
       OR pg_catalog.jsonb_array_length(p_projet -> 'creneaux') = 0
       OR coalesce(p_projet ->> 'type_public', '') NOT IN ('enfant', 'adulte') THEN
      RAISE EXCEPTION 'MoteurParametresInvalides' USING ERRCODE = '22023';
    END IF;
    v_type := p_projet ->> 'type_public'; v_genre := p_projet ->> 'genre_public'; v_langue := p_projet ->> 'langue_code';
    v_fuseau := coalesce(p_projet ->> 'fuseau', 'Europe/Paris');
    SELECT pg_catalog.array_agg((x ->> 'jour')::integer ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer),
           pg_catalog.array_agg((x ->> 'heure')::integer ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer),
           pg_catalog.array_agg(coalesce((x ->> 'duree')::integer, app_private.duree_seance_minutes(NULL, v_type))
                                ORDER BY (x ->> 'jour')::integer, (x ->> 'heure')::integer)
      INTO v_jours, v_heures, v_durees FROM pg_catalog.jsonb_array_elements(p_projet -> 'creneaux') x;
    v_m := private.moteur_plat(v_lundis, v_jours, v_heures, ARRAY(SELECT v_fuseau FROM pg_catalog.generate_series(1, pg_catalog.cardinality(v_jours))));
    IF pg_catalog.jsonb_typeof(p_projet -> 'eleves') = 'array' THEN
      SELECT coalesce(pg_catalog.array_agg(DISTINCT pr.household_id), '{}'::uuid[]) INTO v_foyers
        FROM pg_catalog.jsonb_array_elements_text(p_projet -> 'eleves') e(x)
        JOIN public.profiles pr ON pr.id = e.x::uuid
        JOIN public.student_profiles sp ON sp.profile_id = pr.id AND sp.student_type = 'minor' AND sp.deleted_at IS NULL
       WHERE pr.household_id IS NOT NULL;
    END IF;
    v_exiger := coalesce(p_exiger_disponibilites, false);
  END IF;
  IF v_mode = 'remplacement' THEN
    v_poids := private.moteur_reglage('moteur.enseignants.poids_remplacement');
    v_titulaire := (SELECT s.teacher_id FROM public.sessions s WHERE s.id = p_session_id);
  ELSE
    v_poids := private.moteur_reglage('moteur.enseignants.poids');
  END IF;
  v_nsl := coalesce(pg_catalog.cardinality(v_jours), 0);
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', v_jours[i], 'heure', v_heures[i], 'duree', v_durees[i], 'fuseau', v_fuseau) ORDER BY i), '[]'::jsonb)
    INTO v_creneaux FROM pg_catalog.generate_series(1, v_nsl) i;

  IF v_mode <> 'remplacement' THEN
    -- Les creneaux deja occupes par chaque enseignant (classes actives hors la cible, eleves suivis seuls) et le premier conflit.
    WITH occ AS (
      SELECT c.teacher_id, c.id AS classe_id, c.libelle, c.jours[s.i] AS jour, c.heures[s.i] AS heure, c.durees[s.i] AS d,
             c.timezone_iana AS fuseau, c.m[(s.i - 1) * 4 + 1:(s.i - 1) * 4 + 4] AS m4
        FROM private.moteur_classes() c
        CROSS JOIN LATERAL pg_catalog.generate_series(1, coalesce(pg_catalog.cardinality(c.jours), 0)) s(i)
       WHERE c.etat = 'active' AND c.teacher_id IS NOT NULL AND c.id IS DISTINCT FROM v_cible_id
      UNION ALL
      SELECT tsa.teacher_id, NULL::uuid, 'suivi individuel', wa.weekday::integer, wa.hour_local::integer, v_duree_ind, wa.timezone_iana,
             private.moteur_minutes_ref(v_lundis, wa.weekday::integer, wa.hour_local::integer, wa.timezone_iana)
        FROM public.teacher_student_assignments tsa
        JOIN public.weekly_availability wa ON wa.profile_id = tsa.student_id
       WHERE tsa.ended_at IS NULL
    ), cible AS (
      SELECT v_jours[s.i] AS jour, v_heures[s.i] AS heure, v_durees[s.i] AS d, v_m[(s.i - 1) * 4 + 1:(s.i - 1) * 4 + 4] AS m4
        FROM pg_catalog.generate_series(1, v_nsl) s(i)
    ), tot AS (
      SELECT o.teacher_id, pg_catalog.count(DISTINCT o.classe_id)::integer AS classes, pg_catalog.sum(o.d)::integer AS minutes
        FROM occ o GROUP BY o.teacher_id
    ), conf AS (
      SELECT DISTINCT ON (o.teacher_id) o.teacher_id, o.classe_id, o.libelle, o.jour, o.heure, o.fuseau
        FROM occ o JOIN cible t ON EXISTS (
          SELECT 1 FROM pg_catalog.generate_series(1, 4) r
           WHERE ((t.m4[r] - o.m4[r]) % 10080 + 10080) % 10080 < o.d
              OR ((o.m4[r] - t.m4[r]) % 10080 + 10080) % 10080 < t.d)
       ORDER BY o.teacher_id, o.jour, o.heure
    )
    SELECT (SELECT coalesce(pg_catalog.jsonb_object_agg(tot.teacher_id::text, pg_catalog.jsonb_build_object('classes', tot.classes, 'minutes', tot.minutes)), '{}'::jsonb) FROM tot),
           (SELECT coalesce(pg_catalog.jsonb_object_agg(conf.teacher_id::text, pg_catalog.jsonb_build_object('classe_id', conf.classe_id,
              'libelle', conf.libelle, 'jour', conf.jour, 'heure', conf.heure, 'fuseau', conf.fuseau)), '{}'::jsonb) FROM conf)
      INTO v_occ, v_conf;
    -- E12 : les enseignants qui ont une seance datee a venir (hors classe) qui chevauche un creneau cible
    SELECT coalesce(pg_catalog.array_agg(DISTINCT s.teacher_id), '{}'::uuid[]) INTO v_seances_hors
      FROM public.sessions s
      CROSS JOIN LATERAL pg_catalog.generate_series(0, 51) w(n)
      CROSS JOIN LATERAL pg_catalog.generate_series(1, v_nsl) i
     WHERE s.groupe_id IS NULL AND s.deleted_at IS NULL AND s.status NOT IN ('canceled') AND s.ended_at > pg_catalog.now()
       AND public.instant_creneau(v_jours[i], v_heures[i], v_fuseau, w.n) < s.ended_at
       AND s.started_at < public.instant_creneau(v_jours[i], v_heures[i], v_fuseau, w.n) + pg_catalog.make_interval(mins => v_durees[i]);
    -- Continuite : seances tenues de CETTE classe (titulaire ou remplacant) dans la fenetre (reaffectation seulement)
    IF v_mode = 'reaffectation' AND v_cible_id IS NOT NULL THEN
      SELECT coalesce(pg_catalog.jsonb_object_agg(q.t::text, q.n), '{}'::jsonb) INTO v_cont FROM (
        SELECT private.c29_enseignant_effectif_session(s.id) AS t, pg_catalog.count(*) AS n
          FROM public.sessions s
         WHERE s.groupe_id = v_cible_id AND s.deleted_at IS NULL AND s.status = 'ended'
           AND s.started_at >= private.jour_academie()::timestamptz - pg_catalog.make_interval(days => v_cont_jours)
         GROUP BY 1) q WHERE q.t IS NOT NULL;
      v_continuite_applicable := EXISTS (SELECT 1 FROM public.sessions s WHERE s.groupe_id = v_cible_id AND s.deleted_at IS NULL
        AND s.status = 'ended' AND s.started_at >= private.jour_academie()::timestamptz - pg_catalog.make_interval(days => v_cont_jours));
    END IF;
    -- Fratrie : enseignants des autres enfants des foyers de la classe (hors cette classe)
    IF v_type = 'enfant' AND pg_catalog.cardinality(v_foyers) > 0 THEN
      SELECT coalesce(pg_catalog.array_agg(DISTINCT g.teacher_id) FILTER (WHERE g.teacher_id IS NOT NULL), '{}'::uuid[]), pg_catalog.count(*)::integer
        INTO v_fr_ens, v_fr_autres
        FROM public.profiles pr
        JOIN public.student_profiles sp ON sp.profile_id = pr.id AND sp.student_type = 'minor' AND sp.deleted_at IS NULL
        JOIN public.groupe_membres gm ON gm.student_id = pr.id AND gm.left_at IS NULL
        JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
       WHERE pr.household_id = ANY (v_foyers) AND g.id IS DISTINCT FROM v_cible_id;
    END IF;
  ELSE
    -- remplacement : les seances que chacun tient le jour de la seance (dans son fuseau)
    SELECT coalesce(pg_catalog.jsonb_object_agg(q.t::text, q.n), '{}'::jsonb) INTO v_jour_n FROM (
      SELECT e.t, pg_catalog.count(*) AS n FROM (
        SELECT s.started_at, private.c29_enseignant_effectif_session(s.id) AS t FROM public.sessions s
         WHERE s.deleted_at IS NULL AND s.status NOT IN ('canceled', 'canceled_late') AND s.id <> p_session_id
           AND s.started_at BETWEEN v_deb - interval '40 hours' AND v_deb + interval '40 hours') e
      JOIN public.teacher_profiles tp ON tp.profile_id = e.t
      WHERE (e.started_at AT TIME ZONE coalesce(tp.timezone_iana, 'UTC'))::date = (v_deb AT TIME ZONE coalesce(tp.timezone_iana, 'UTC'))::date
      GROUP BY e.t) q;
    SELECT coalesce(pg_catalog.jsonb_object_agg(q.t::text, q.n), '{}'::jsonb) INTO v_cont FROM (
      SELECT private.c29_enseignant_effectif_session(s.id) AS t, pg_catalog.count(*) AS n FROM public.sessions s
       WHERE s.groupe_id = v_cible_id AND s.deleted_at IS NULL AND s.status = 'ended'
         AND s.started_at >= private.jour_academie()::timestamptz - pg_catalog.make_interval(days => v_cont_jours)
       GROUP BY 1) q WHERE q.t IS NOT NULL;
  END IF;

  FOR v_t IN
    WITH mm AS MATERIALIZED (
      SELECT t.j, t.h, t.f, private.moteur_minutes_ref(v_lundis, t.j, t.h, t.f) AS mn FROM (
        SELECT DISTINCT w.weekday::integer AS j, w.hour_local::integer AS h, w.timezone_iana AS f
          FROM public.weekly_availability w JOIN public.profiles p0 ON p0.id = w.profile_id AND p0.role = 'teacher') t)
    SELECT p.id, p.first_name, p.last_name, p.immutable_id, p.gender::text AS genre,
           (p.access_until IS NOT NULL AND p.access_until <= pg_catalog.now()) AS expire,
           tp.profile_id AS tp_id, tp.deleted_at AS tp_deleted, tp.kyc_status, coalesce(tp.languages, '{}'::text[]) AS langues,
           tp.weekly_hours_cap, tp.timezone_iana AS fuseau, tp.titre, coalesce(tp.created_at, p.created_at) AS cree_le,
           (SELECT coalesce(pg_catalog.array_agg(z.v ORDER BY z.j, z.h, z.o), '{}'::integer[]) FROM (
              SELECT w.weekday AS j, w.hour_local AS h, x.o, x.v FROM public.weekly_availability w
                JOIN mm ON mm.j = w.weekday AND mm.h = w.hour_local AND mm.f = w.timezone_iana
                CROSS JOIN LATERAL pg_catalog.unnest(mm.mn) WITH ORDINALITY x(v, o)
               WHERE w.profile_id = p.id) z) AS dispo_m
      FROM public.profiles p
      LEFT JOIN public.teacher_profiles tp ON tp.profile_id = p.id
     WHERE p.role = 'teacher' AND p.deleted_at IS NULL AND p.account_status <> 'disabled'
       AND p.id IS DISTINCT FROM v_titulaire
     ORDER BY p.id
  LOOP
    v_crit := '[]'::jsonb; v_bloc := '[]'::jsonb;
    v_info := coalesce(v_occ -> v_t.id::text, '{"classes":0,"minutes":0}'::jsonb);
    v_c_n := (v_info ->> 'classes')::integer; v_c_min := (v_info ->> 'minutes')::integer;
    v_dispo_m := v_t.dispo_m;

    -- E1 a E3 (aussi en remplacement)
    IF v_t.expire THEN v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'ACCES_EXPIRE', 'valeurs', '{}'::jsonb); END IF;
    IF v_t.tp_id IS NULL OR v_t.tp_deleted IS NOT NULL THEN
      v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'FICHE_ENSEIGNANT_ABSENTE', 'valeurs', '{}'::jsonb);
    ELSIF v_t.kyc_status IS DISTINCT FROM 'approved' THEN
      v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'PIECE_NON_VALIDEE', 'valeurs', '{}'::jsonb);
    END IF;

    IF v_mode = 'remplacement' THEN
      IF NOT private.remplacant_libre_a_l_heure(p_session_id, v_t.id) THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'OCCUPE_A_CETTE_HEURE', 'valeurs', '{}'::jsonb);
      END IF;
      v_rang := private.remplacement_rang(p_session_id, v_t.id);
      v_n := coalesce((v_jour_n ->> v_t.id::text)::integer, 0);
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'charge', 'etat', 'connu',
        'note', greatest(0::numeric, 1 - v_n::numeric / 4), 'poids', coalesce((v_poids ->> 'charge')::numeric, 0),
        'code', CASE WHEN v_n = 0 THEN 'AUCUNE_CLASSE' WHEN v_n >= 3 THEN 'CHARGE_PROCHE_DU_MAXIMUM' ELSE 'CHARGE_LEGERE' END,
        'valeurs', pg_catalog.jsonb_build_object('seances_ce_jour', v_n));
      v_n := coalesce((v_cont ->> v_t.id::text)::integer, 0);
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'continuite', 'etat', 'connu',
        'note', least(1::numeric, v_n::numeric / v_cont_n), 'poids', coalesce((v_poids ->> 'continuite')::numeric, 0),
        'code', CASE WHEN v_n > 0 THEN 'CONNAIT_LA_CLASSE' ELSE 'NE_CONNAIT_PAS_LA_CLASSE' END,
        'valeurs', pg_catalog.jsonb_build_object('seances', v_n));
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'rang', 'etat', 'connu',
        'note', CASE v_rang WHEN 1 THEN 1 WHEN 2 THEN 0.66 WHEN 3 THEN 0.33 ELSE 0 END, 'poids', 0,
        'code', CASE v_rang WHEN 1 THEN 'RANG_GENRE_ET_LANGUE' WHEN 2 THEN 'RANG_GENRE' WHEN 3 THEN 'RANG_LANGUE' ELSE 'RANG_AUCUN' END,
        'sens', CASE v_rang WHEN 1 THEN 'plus' WHEN 4 THEN 'moins' ELSE 'neutre' END,
        'valeurs', pg_catalog.jsonb_build_object('rang', v_rang));
    ELSE
      v_rang := NULL;
      -- E4 a E7
      IF v_t.genre IS NULL THEN v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'GENRE_ENSEIGNANT_INCONNU', 'valeurs', '{}'::jsonb); END IF;
      IF v_genre IS NULL THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'GENRE_CLASSE_A_REGLER', 'valeurs', '{}'::jsonb);
      ELSIF (v_genre = 'hommes' AND v_t.genre IS DISTINCT FROM 'male') OR (v_genre = 'femmes' AND v_t.genre IS DISTINCT FROM 'female')
            OR v_genre NOT IN ('hommes', 'femmes', 'indetermine') THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'GENRE_INCOMPATIBLE', 'valeurs', pg_catalog.jsonb_build_object('genre_classe', v_genre));
      END IF;
      IF v_langue IS NOT NULL AND NOT (v_langue = ANY (v_t.langues)) THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'LANGUE_NON_ENSEIGNEE', 'valeurs', pg_catalog.jsonb_build_object('langue_classe', v_langue));
      END IF;
      v_couv := private.moteur_couverts(v_dispo_m, v_m, v_durees);
      IF v_exiger AND v_couv < v_nsl THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'HORS_DISPONIBILITES',
          'valeurs', pg_catalog.jsonb_build_object('couverts', v_couv, 'total', v_nsl));
      END IF;
      -- E9 : plafond d'heures par semaine apres affectation
      v_min := v_c_min + (SELECT coalesce(pg_catalog.sum(d), 0)::integer FROM pg_catalog.unnest(v_durees) d);
      IF v_t.weekly_hours_cap IS NULL OR v_min / 60.0 > v_t.weekly_hours_cap THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'PLAFOND_HEURES',
          'valeurs', pg_catalog.jsonb_build_object('heures', pg_catalog.round(v_min / 60.0, 2), 'plafond', v_t.weekly_hours_cap));
      END IF;
      IF v_c_n >= v_classes_max THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'PLAFOND_CLASSES', 'valeurs', pg_catalog.jsonb_build_object('classes', v_c_n, 'maximum', v_classes_max));
      END IF;
      IF v_conf ? v_t.id::text THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'CHEVAUCHE_UNE_CLASSE', 'valeurs', v_conf -> v_t.id::text);
      END IF;
      IF v_t.id = ANY (v_seances_hors) THEN
        v_bloc := v_bloc || pg_catalog.jsonb_build_object('code', 'CHEVAUCHE_UNE_SEANCE', 'valeurs', '{}'::jsonb);
      END IF;

      -- critere disponibilite
      v_w := (v_poids ->> 'disponibilite')::numeric;
      IF pg_catalog.cardinality(v_dispo_m) = 0 THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'disponibilite', 'etat', 'inconnu', 'poids', v_w, 'code', 'DISPONIBILITES_NON_DECLAREES');
      ELSE
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'disponibilite', 'etat', 'connu', 'poids', v_w,
          'note', CASE WHEN v_nsl = 0 THEN 0 ELSE v_couv::numeric / v_nsl END,
          'code', CASE WHEN v_couv = v_nsl THEN 'DISPONIBLE_SUR_TOUS_LES_CRENEAUX' ELSE 'DISPONIBLE_EN_PARTIE' END,
          'valeurs', pg_catalog.jsonb_build_object('couverts', v_couv, 'total', v_nsl));
      END IF;
      -- critere charge (cette classe non comptee)
      v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'charge', 'etat', 'connu', 'poids', (v_poids ->> 'charge')::numeric,
        'note', least(1::numeric, greatest(0::numeric, 1 - v_c_n::numeric / v_classes_max)),
        'code', CASE WHEN v_c_n = 0 THEN 'AUCUNE_CLASSE'
                     WHEN (1 - v_c_n::numeric / v_classes_max) <= 0.34 THEN 'CHARGE_PROCHE_DU_MAXIMUM' ELSE 'CHARGE_LEGERE' END,
        'valeurs', pg_catalog.jsonb_build_object('classes', v_c_n, 'maximum', v_classes_max));
      -- critere continuite (reaffectation, classe avec des seances tenues)
      IF v_mode = 'reaffectation' AND v_continuite_applicable THEN
        v_n := coalesce((v_cont ->> v_t.id::text)::integer, 0);
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'continuite', 'etat', 'connu', 'poids', (v_poids ->> 'continuite')::numeric,
          'note', least(1::numeric, v_n::numeric / v_cont_n),
          'code', CASE WHEN v_n > 0 THEN 'CONNAIT_LA_CLASSE' ELSE 'NE_CONNAIT_PAS_LA_CLASSE' END,
          'valeurs', pg_catalog.jsonb_build_object('seances', v_n));
      END IF;
      -- critere confort_horaire
      v_part := CASE WHEN v_t.fuseau IS NULL OR private.moteur_fuseau_valide(v_t.fuseau) IS NULL THEN NULL
                     ELSE private.moteur_part_plage(v_confort, private.moteur_offsets(v_lundis, v_t.fuseau), v_m) END;
      IF v_part IS NULL THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'confort_horaire', 'etat', 'inconnu', 'poids', (v_poids ->> 'confort_horaire')::numeric, 'code', 'HORAIRE_CONFORT_INCONNU');
      ELSE
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'confort_horaire', 'etat', 'connu', 'poids', (v_poids ->> 'confort_horaire')::numeric,
          'note', (v_part ->> 'part')::numeric,
          'code', CASE WHEN (v_part ->> 'part')::numeric >= 1 THEN 'HORAIRE_CONFORTABLE' ELSE 'HORAIRE_TOT_OU_TARD' END,
          'valeurs', pg_catalog.jsonb_build_object('heure_locale', v_part -> 'heure_locale'));
      END IF;
      -- critere public_souhaite (reponse de candidature, faible : poids 10)
      SELECT c.id INTO v_cand FROM public.candidatures c WHERE c.profile_id = v_t.id AND c.type_code = 'enseignant'
       ORDER BY c.recue_le DESC, c.id DESC LIMIT 1;
      v_publics := CASE WHEN v_cand IS NULL THEN NULL ELSE private.praxis_reponses(v_cand) -> 'publics' END;
      IF v_publics IS NULL OR pg_catalog.jsonb_typeof(v_publics) <> 'array' THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'public_souhaite', 'etat', 'inconnu', 'poids', (v_poids ->> 'public_souhaite')::numeric, 'code', 'PUBLIC_NON_RENSEIGNE');
      ELSE
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'public_souhaite', 'etat', 'connu', 'poids', (v_poids ->> 'public_souhaite')::numeric,
          'note', CASE WHEN v_publics ? v_type THEN 1 ELSE 0 END,
          'code', CASE WHEN v_publics ? v_type THEN 'PUBLIC_SOUHAITE' ELSE 'PUBLIC_NON_SOUHAITE' END);
      END IF;
      -- critere fratrie (R4 : si possible, des enseignants differents)
      IF v_type = 'enfant' AND v_fr_autres > 0 THEN
        v_crit := v_crit || pg_catalog.jsonb_build_object('critere', 'fratrie', 'etat', 'connu', 'poids', (v_poids ->> 'fratrie')::numeric,
          'note', CASE WHEN v_t.id = ANY (v_fr_ens) THEN 0 ELSE 1 END,
          'code', CASE WHEN v_t.id = ANY (v_fr_ens) THEN 'ENSEIGNE_DEJA_A_LA_FRATRIE' ELSE 'FRATRIE_AUTRE_ENSEIGNANT' END);
      END IF;
    END IF;

    v_res := private.moteur_noter(v_crit, v_neutre);
    v_na := v_na + 1;
    v_arr[v_na] := pg_catalog.jsonb_build_object(
      'enseignant_id', v_t.id, 'matricule', v_t.immutable_id,
      'prenom', CASE WHEN v_masque THEN NULL ELSE v_t.first_name END, 'nom', CASE WHEN v_masque THEN NULL ELSE v_t.last_name END,
      'titre_public', v_t.titre, 'fuseau', v_t.fuseau,
      'score', v_res -> 'score', 'completude', v_res -> 'completude',
      'charge', pg_catalog.jsonb_build_object('classes', v_c_n, 'maximum', v_classes_max,
                  'heures_semaine', pg_catalog.round(v_c_min / 60.0, 2), 'plafond_heures', v_t.weekly_hours_cap),
      'rang_remplacement', v_rang,
      'blocages', v_bloc, 'reserves', '[]'::jsonb, 'raisons', v_res -> 'raisons',
      '_eligible', pg_catalog.jsonb_array_length(v_bloc) = 0
                   AND CASE WHEN v_mode = 'remplacement' THEN v_rang = 1
                            ELSE (v_res ->> 'score')::numeric >= v_seuil AND (v_res ->> 'completude')::numeric >= v_cmin END,
      '_nb', pg_catalog.jsonb_array_length(v_bloc), '_r', coalesce(v_rang, 0),
      '_t', pg_catalog.lpad(v_c_n::text, 3, '0') || pg_catalog.lpad(v_c_min::text, 6, '0') || pg_catalog.to_char(v_t.cree_le AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISSUS'),
      '_id', v_t.id::text);
  END LOOP;

  v_ord := private.moteur_ordonner(pg_catalog.to_jsonb(v_arr), v_marge);
  v_total := pg_catalog.jsonb_array_length(v_ord);
  SELECT pg_catalog.jsonb_build_object(
           'conseille', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'conseille'),
           'possible', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'possible'),
           'ne_convient_pas', pg_catalog.count(*) FILTER (WHERE x ->> 'bande' = 'ne_convient_pas'),
           'total', pg_catalog.count(*))
    INTO v_compte FROM pg_catalog.jsonb_array_elements(v_ord) x;
  v_nconseille := (v_compte ->> 'conseille')::integer;
  v_cause := NULL;
  IF v_nconseille = 0 THEN
    IF (v_compte ->> 'possible')::integer = 0 THEN v_cause := 'AUCUNE_COMPATIBLE';
    ELSIF EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_ord) x WHERE x ->> 'bande' = 'possible'
                    AND (x ->> 'completude')::numeric < v_cmin AND (x ->> 'score')::numeric >= v_seuil) THEN v_cause := 'DONNEES_INSUFFISANTES';
    ELSE v_cause := 'SCORES_TROP_BAS'; END IF;
  END IF;
  v_suite := pg_catalog.jsonb_build_object('code', 'RIEN');
  IF (v_compte ->> 'possible')::integer = 0 AND v_nconseille = 0 AND v_mode <> 'remplacement' THEN
    SELECT pg_catalog.jsonb_build_object('code', 'CLASSE_EN_ATTENTE_D_ENSEIGNANT', 'blocage_le_plus_frequent', q.code, 'nombre', q.n)
      INTO v_suite FROM (
        SELECT b ->> 'code' AS code, pg_catalog.count(*) AS n
          FROM pg_catalog.jsonb_array_elements(v_ord) x CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(x -> 'blocages') b
         GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 1) q;
    v_suite := coalesce(v_suite, pg_catalog.jsonb_build_object('code', 'CLASSE_EN_ATTENTE_D_ENSEIGNANT', 'blocage_le_plus_frequent', NULL, 'nombre', 0));
  END IF;

  SELECT coalesce(pg_catalog.jsonb_agg(q.x ORDER BY (q.x ->> 'rang')::integer), '[]'::jsonb) INTO v_page FROM (
    SELECT x FROM pg_catalog.jsonb_array_elements(v_ord) e(x)
     WHERE (x ->> 'rang')::integer > v_cur_rang AND (v_bandes IS NULL OR x ->> 'bande' = ANY (v_bandes))
     ORDER BY (x ->> 'rang')::integer LIMIT p_taille + 1) q;
  SELECT coalesce(pg_catalog.jsonb_agg(
           private.moteur_nettoyer(q.x) || pg_catalog.jsonb_build_object('creneaux_chez_lui',
             (SELECT coalesce(pg_catalog.jsonb_agg(c.x ORDER BY c.o), '[]'::jsonb) FROM (
                SELECT coalesce(private.moteur_chez((cr.x ->> 'jour')::integer, (cr.x ->> 'heure')::integer,
                         cr.x ->> 'fuseau', private.moteur_fuseau_valide(q.x ->> 'fuseau')), cr.x - 'duree') AS x, cr.o
                  FROM pg_catalog.jsonb_array_elements(v_creneaux) WITH ORDINALITY cr(x, o)) c))
           ORDER BY q.o), '[]'::jsonb)
    INTO v_lignes FROM pg_catalog.jsonb_array_elements(v_page) WITH ORDINALITY q(x, o) WHERE q.o <= p_taille;

  IF p_session_id IS NOT NULL THEN
    v_seance := pg_catalog.jsonb_build_object('session_id', p_session_id, 'classe_id', v_cible_id, 'debut', v_deb);
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'moteur', pg_catalog.jsonb_build_object('nom', 'enseignants_conseilles', 'version', private.moteur_version(),
      'reglages', private.moteur_reglages_empreinte(),
      'calcule_le', pg_catalog.to_char(pg_catalog.clock_timestamp() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
      'jour_academie', private.jour_academie(), 'mode', v_mode),
    CASE WHEN p_session_id IS NOT NULL THEN 'seance' WHEN p_projet IS NOT NULL THEN 'projet' ELSE 'classe' END,
    pg_catalog.jsonb_build_object('id', v_cible_id, 'type_public', v_type, 'genre_public', v_genre, 'langue_code', v_langue,
      'fuseau', v_fuseau, 'creneaux', v_creneaux, 'exiger_disponibilites', CASE WHEN v_mode = 'remplacement' THEN NULL ELSE v_exiger END,
      'seance', v_seance),
    'meta', pg_catalog.jsonb_build_object('conseilles', v_nconseille, 'aucun_conseil', v_cause, 'compte', v_compte),
    'lignes', v_lignes,
    'suite', v_suite,
    'page', pg_catalog.jsonb_build_object('taille', p_taille, 'fin', pg_catalog.jsonb_array_length(v_page) <= p_taille,
      'curseur_suivant', CASE WHEN pg_catalog.jsonb_array_length(v_page) > p_taille THEN
        private.moteur_curseur_ecrire(pg_catalog.jsonb_build_object('v', private.moteur_version(),
          'e', private.moteur_reglages_empreinte(), 'r', (v_page -> (p_taille - 1) ->> 'rang')::integer)) ELSE NULL END));
END;
$f$;

DO $postflight$
DECLARE
  v_f regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.moteur_couverts(integer[],integer[],integer[])',
                             'private.moteur_part_plage(integer[],integer[],integer[])']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
  v_f := 'public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)'::regprocedure;
  ALTER FUNCTION public.enseignants_conseilles(uuid, uuid, jsonb, text, boolean, jsonb, text, integer) OWNER TO postgres;
  REVOKE ALL ON FUNCTION public.enseignants_conseilles(uuid, uuid, jsonb, text, boolean, jsonb, text, integer) FROM PUBLIC, anon, service_role;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION public.enseignants_conseilles(uuid, uuid, jsonb, text, boolean, jsonb, text, integer) FROM agent_ro;
  END IF;
  GRANT EXECUTE ON FUNCTION public.enseignants_conseilles(uuid, uuid, jsonb, text, boolean, jsonb, text, integer) TO authenticated;
  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role'] LOOP
    IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'GE-MOTEURS : % peut executer enseignants_conseilles', v_role;
    END IF;
  END LOOP;
  IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'GE-MOTEURS : authenticated ne peut pas executer enseignants_conseilles';
  END IF;
END
$postflight$;

COMMENT ON FUNCTION public.enseignants_conseilles(uuid, uuid, jsonb, text, boolean, jsonb, text, integer) IS
  'V1-S-MOTEURS: guard_type=CAPACITE:classes.voir; moteur (b) MOTEURS.md §4 : enseignants ranges pour une classe, un projet ou une seance (remplacement) ; lecture seule STABLE ; date=2026-11-29.';
