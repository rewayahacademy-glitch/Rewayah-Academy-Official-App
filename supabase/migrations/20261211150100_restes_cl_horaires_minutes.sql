-- RESTES-CL, deuxieme partie (R-08, 11/12/2026) : les minutes remplacent l'heure pleine dans les restes de
-- HORAIRES-MINUTES-CLASSES (migration 20261210216000, section "CE QUI EST FAUX, INCONNU OU NON PROUVE").
-- Directeur, 01/12/2026 : "Je veux changer un creneau et choisir 21h 30 mais je ne vois nulle part ou choisir les
-- minutes alors que je l'avais explicitement demande." #820 a pose la minute des creneaux publies et des demandes,
-- #840 celle de la creation d'une classe ; ce fichier la pose sur ce qui restait.
--
-- Ce que pose ce fichier (additif, rejouable ; les fonctions par CREATE OR REPLACE, les nouvelles par leur nom) :
--   1. app_private.creneaux_de_classe_minutes : les creneaux d'une classe, a la minute (la fonction d'avant, sans minute,
--      reste pour ses autres lecteurs).
--   2. app_private.verifier_affectation_enseignant_base : le predicat d'affectation mesure les creneaux de la classe et
--      ceux de l'enseignant a la minute (couverture par les disponibilites, chevauchement, seances posees hors classe).
--      A la minute 0, le meme instant qu'avant. Le message "enseignant non disponible: jour J, heure H" dit "H:MM" pour
--      une minute non nulle (rien ne change a la minute 0, les scenarios d'avant et l'ecran tiennent). Les disponibilites
--      declarees restent des heures entieres.
--   3. Modifier l'horaire d'une classe existante : public.ajouter_creneau_classe_admin (5 arguments, avec p_minute_local),
--      public.modifier_creneau_classe_admin (8 arguments, avec p_nouvelle_minute : la minute change seule ou avec le
--      jour et l'heure, la classe qui l'a pour ancre la prend aussi), et leurs variantes avec fuseau
--      (ajouter_creneau_classe_fuseau, modifier_creneau_classe_fuseau, avec la minute ; private.horaire_vers_fuseau_classe_minutes
--      convertit a la minute et refuse seulement une heure qui n'a pas d'equivalent au quart d'heure). Les anciennes
--      signatures restent, a l'heure pleine d'avant.
--      Retirer le creneau d'ancrage d'une classe : l'ancre passe sur un autre creneau ; un declencheur AVANT (private.groupes_minute_ancre)
--      lui fait prendre AUSSI la minute de ce creneau (avant : la classe gardait la minute du creneau retire).
--   4. public.groupes_admin_avec_minutes : la liste de groupes_admin() (classes sans enseignant comprises) avec
--      minute_local a la fin. groupes_admin() garde sa signature (RETURNS TABLE ne se change pas sur place).
--   5. Le pilotage par horaire : private.cl_par_horaire_minutes (une ligne par horaire A LA MINUTE : 18:30 a sa ligne,
--      18:00 la sienne) et public.lister_classes (vue par_horaire : cle de tri, id et JSON avec "minute"). Une ligne a
--      l'heure pleine garde son id d'avant.
--   6. public.apercu_creneau_academie_minutes : l'apercu "heure de La Mecque" d'un creneau a la minute (meme reponse que
--      apercu_creneau_academie, au quart d'heure pres).
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Rien n'est essaye par le directeur en production.
--   * Le pilotage par horaire compte les enseignants LIBRES et OCCUPES a l'heure de depart (une classe a 18:30 occupe
--     l'heure 18 de son enseignant, ses disponibilites sont des heures entieres) : approximation, pas un calcul a la minute.
--   * app_private.creneaux_recurrents_se_chevauchent_durees (deux creneaux d'une meme classe ; enseignants_pour_classe,
--     ancien parcours) ignore encore la minute.
--   * private.cl_par_horaire (sans minute) reste en place, plus appelee par lister_classes.
--   * Les fonctions pilotage_admin_page, fiche_eleve_direction, priere_lecture_classe, private.of_nombres_profil,
--     private.notifier_classe_groupes, private.annoncer_changements_heure, mes_donnees_export, enseignants_conseilles
--     (le moteur lit deja la minute de la classe), enseignants_pour_classe : non retouches ici (affichage ou compte
--     a l'heure pleine, pas l'instant des seances).
--   * Un creneau a 18:00 et un a 18:30 le meme jour d'une meme classe ne peuvent pas coexister (cle (classe, jour, heure)).
--
-- FICHIER SANS EFFACEMENT (mots d'effacement : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII
-- dans le code executable.

CREATE TEMP TABLE rcl2_empreintes (signature text PRIMARY KEY, avant text NOT NULL, apres text NOT NULL);
INSERT INTO rcl2_empreintes (signature, avant, apres) VALUES
  ('app_private.verifier_affectation_enseignant_base(uuid,uuid,boolean)', '682c1a246a1ae1067f1393f12b449d99', 'bd32390f81baf5b097efe94b68542c23'),
  ('public.lister_classes(text,text,jsonb,text,text,integer)', '339922d45c6ec96803380360520bf052', 'b2557948126e7dda72092ca30de16500');

DO $preflight$
DECLARE
  v_ligne record;
  v_vu text;
BEGIN
  FOR v_ligne IN SELECT * FROM rcl2_empreintes LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'RESTES-CL 2 : % est absente', v_ligne.signature;
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_vu FROM pg_catalog.pg_proc p
     WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature);
    IF v_vu IS DISTINCT FROM v_ligne.avant AND v_vu IS DISTINCT FROM v_ligne.apres THEN
      RAISE EXCEPTION 'RESTES-CL 2 : % n''est ni celle relue (md5 %) ni celle posee par ce fichier (md5 %), mais %',
        v_ligne.signature, v_ligne.avant, v_ligne.apres, v_vu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.hmc_instant(integer,integer,integer,text,integer,timestamp with time zone)') IS NULL
     OR pg_catalog.to_regprocedure('private.hmc_minute(uuid,integer,integer)') IS NULL
     OR pg_catalog.to_regprocedure('private.fuseau_info(text,timestamp with time zone)') IS NULL
     OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                     WHERE a.attrelid = 'public.groupe_creneaux'::pg_catalog.regclass AND a.attname = 'minute_local' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'RESTES-CL 2 : installer d''abord HORAIRES-MINUTES-CLASSES (20261210216000)';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Les creneaux d'une classe, a la minute
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_private.creneaux_de_classe_minutes(p_groupe_id uuid)
RETURNS TABLE(jour integer, heure integer, minute integer, duree integer)
LANGUAGE sql
STABLE
SET search_path = ''
AS $f$
  SELECT s.jour, s.heure, s.minute,
         coalesce(gc.duree_minutes::integer,
                  app_private.duree_seance_minutes(g.offre_id, g.type_public))
  FROM public.groupes g
  CROSS JOIN LATERAL (
    SELECT g.weekday::integer AS jour, g.hour_local::integer AS heure, g.minute_local::integer AS minute
    UNION
    SELECT c.weekday::integer, c.hour_local::integer, c.minute_local::integer
      FROM public.groupe_creneaux c WHERE c.groupe_id = g.id
  ) s
  LEFT JOIN public.groupe_creneaux gc
    ON gc.groupe_id = g.id AND gc.weekday = s.jour AND gc.hour_local = s.heure
  WHERE g.id = p_groupe_id;
$f$;

-- ---------------------------------------------------------------------------
-- 2. Le predicat d'affectation, a la minute
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_private.verifier_affectation_enseignant_base(p_groupe_id uuid, p_teacher_id uuid, p_exiger_disponibilites boolean)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE
  v_g public.groupes%ROWTYPE;
  v_gender public.gender;
  v_cap int;
  v_duree int;
  v_duree_individuelle int;
  v_charge numeric;
  v_c record;
  v_busy record;
  v_w int;
  v_debut timestamptz;
  v_fin timestamptz;
  v_busy_debut timestamptz;
  v_aw int;
  v_plages_debut timestamptz[];
  v_plages_fin timestamptz[];
BEGIN
  IF p_groupe_id IS NULL OR p_teacher_id IS NULL THEN
    RAISE EXCEPTION 'classe ou enseignant absent';
  END IF;

  SELECT * INTO v_g
  FROM public.groupes
  WHERE id = p_groupe_id AND ended_at IS NULL
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'classe indisponible';
  END IF;

  -- Serialise deux tentatives concurrentes d'affecter le meme enseignant.
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('teacher-schedule:' || p_teacher_id::text, 0)
  );

  SELECT p.gender INTO v_gender
  FROM public.profiles p
  JOIN public.teacher_profiles tp ON tp.profile_id = p.id
  WHERE p.id = p_teacher_id
    AND p.role = 'teacher'
    AND p.deleted_at IS NULL
    AND p.account_status IN ('active', 'provisional_active')
    AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
    AND tp.deleted_at IS NULL
    AND tp.kyc_status = 'approved'
    AND (v_g.langue_code IS NULL OR v_g.langue_code = ANY(tp.languages));
  IF NOT FOUND OR v_gender IS NULL THEN
    RAISE EXCEPTION 'enseignant indisponible ou genre inconnu';
  END IF;

  IF v_g.genre_public IS NULL
     OR v_g.genre_public NOT IN ('hommes', 'femmes', 'indetermine')
     OR (v_g.genre_public = 'hommes' AND v_gender <> 'male')
     OR (v_g.genre_public = 'femmes' AND v_gender <> 'female') THEN
    RAISE EXCEPTION 'enseignant incompatible avec le public de la classe';
  END IF;

  -- CLASSES-DUREE : la duree de la seance de CETTE Classe (son offre, sinon le
  -- reglage de son public) ; les affectations individuelles gardent la duree
  -- unique d'avant, qu'elles n'ont ni offre ni public.
  v_duree := app_private.duree_seance_minutes(v_g.offre_id, v_g.type_public);
  v_duree_individuelle := public.app_config_int('session_duration_minutes', 60);
  SELECT tp.weekly_hours_cap INTO v_cap
  FROM public.teacher_profiles tp
  WHERE tp.profile_id = p_teacher_id;

  -- La charge hebdomadaire, en minutes : chaque creneau compte la duree de sa
  -- Classe.
  SELECT
    (
      SELECT coalesce(pg_catalog.sum(active_groups.duree), 0) FROM (
        SELECT DISTINCT g.id, gs.jour, gs.heure, gs.duree
        FROM public.groupes g
        CROSS JOIN LATERAL app_private.creneaux_de_classe(g.id) gs
        WHERE g.teacher_id = p_teacher_id
          AND g.ended_at IS NULL AND g.etat = 'active'
          AND g.id <> p_groupe_id
      ) active_groups
    )
    +
    (
      SELECT pg_catalog.count(*) * v_duree_individuelle
      FROM public.teacher_student_assignments tsa
      JOIN public.weekly_availability wa ON wa.profile_id = tsa.student_id
      WHERE tsa.teacher_id = p_teacher_id AND tsa.ended_at IS NULL
    )
    +
    (
      SELECT coalesce(pg_catalog.sum(target_slots.duree), 0)
        FROM app_private.creneaux_de_classe(p_groupe_id) target_slots
    )
  INTO v_charge;

  IF v_cap IS NULL OR v_charge / 60.0 > v_cap THEN
    RAISE EXCEPTION 'plafond horaire enseignant dépassé';
  END IF;

  -- Couverture par les disponibilites declarees : chaque occurrence de la
  -- classe, y compris avant et apres les changements saisonniers. Exigee
  -- sauf quand l'appelant passe false (creer_groupe : D4 et CAND-Q15, la
  -- couverture n'est qu'un avertissement a l'ecran). NULL vaut true.
  --
  -- CLASSES-DUREE : la seance [debut, debut + duree) doit tenir dans l'UNION
  -- des heures declarees (chacune [instant de la ligne, + 1 h)), sans trou.
  -- Les heures declarees sont d'abord fusionnees UNE FOIS en plages continues
  -- (deux heures qui se touchent font une plage), en instants, sur les semaines
  -- -1 a 52 ; chaque occurrence doit ensuite tenir dans UNE plage. Les lignes
  -- d'une autre semaine que celle de l'occurrence ne changent rien : elles sont
  -- a sept jours. La semaine -1 est la derniere occurrence de la ligne qui a
  -- deja commence : instant_creneau rend la PROCHAINE occurrence apres
  -- maintenant, donc, quand la grille d'un enseignant tombe a la demi-heure de
  -- celle de la Classe (Calcutta), la ligne qui couvre le debut de la prochaine
  -- seance a pu commencer il y a moins d'une heure ; sans elle, ce cours etait
  -- refuse pendant cette demi-heure de la semaine.
  IF coalesce(p_exiger_disponibilites, true) THEN
    SELECT coalesce(pg_catalog.array_agg(m.debut ORDER BY m.debut), ARRAY[]::timestamptz[]),
           coalesce(pg_catalog.array_agg(m.fin ORDER BY m.debut), ARRAY[]::timestamptz[])
      INTO v_plages_debut, v_plages_fin
    FROM (
      SELECT pg_catalog.min(o.debut) AS debut, pg_catalog.max(o.fin) AS fin
      FROM (
        SELECT h.debut, h.fin,
               pg_catalog.sum(CASE WHEN h.fin_avant IS NULL OR h.debut > h.fin_avant THEN 1 ELSE 0 END)
                 OVER (ORDER BY h.debut, h.fin) AS plage
        FROM (
          SELECT x.debut, x.fin,
                 pg_catalog.max(x.fin) OVER (ORDER BY x.debut, x.fin
                                             ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS fin_avant
          FROM (
            SELECT d.debut, d.debut + interval '1 hour' AS fin
            FROM public.weekly_availability wa
            CROSS JOIN LATERAL pg_catalog.generate_series(-1, 52) AS w(n)
            CROSS JOIN LATERAL (
              -- OFFSET 0 : l'instant est calcule une fois par ligne et par semaine,
              -- non recopie dans chacune de ses utilisations.
              SELECT public.instant_creneau(wa.weekday, wa.hour_local, wa.timezone_iana, w.n) AS debut
              OFFSET 0
            ) d
            WHERE wa.profile_id = p_teacher_id
              AND d.debut IS NOT NULL
          ) x
        ) h
      ) o
      GROUP BY o.plage
    ) m;

    FOR v_c IN
      SELECT DISTINCT slots.weekday, slots.hour_local, slots.minute_local, v_g.timezone_iana, slots.duree
      FROM app_private.creneaux_de_classe_minutes(p_groupe_id) AS slots(weekday, hour_local, minute_local, duree)
    LOOP
      FOR v_w IN 0..51 LOOP
        v_debut := private.hmc_instant(v_c.weekday, v_c.hour_local, v_c.minute_local, v_c.timezone_iana, v_w,
                                       pg_catalog.now());
        v_fin := v_debut + pg_catalog.make_interval(mins => v_c.duree);
        IF NOT EXISTS (
          SELECT 1
          FROM ROWS FROM (pg_catalog.unnest(v_plages_debut), pg_catalog.unnest(v_plages_fin)) AS p(debut, fin)
          WHERE p.debut <= v_debut AND p.fin >= v_fin
        ) THEN
          -- Le premier instant non couvert : le debut de la seance, ou la fin
          -- de la plage qui le contient.
          RAISE EXCEPTION 'enseignant non disponible: jour %, heure %, fuseau %, semaine %, instant %',
            v_c.weekday,
            CASE WHEN v_c.minute_local = 0 THEN v_c.hour_local::text
                 ELSE v_c.hour_local::text || ':' || pg_catalog.lpad(v_c.minute_local::text, 2, '0') END,
            v_c.timezone_iana, v_w, v_debut
            USING DETAIL = pg_catalog.format(
              'duree de la seance : %s minutes ; premier instant non couvert : %s',
              v_c.duree,
              coalesce((SELECT pg_catalog.max(p.fin)
                          FROM ROWS FROM (pg_catalog.unnest(v_plages_debut), pg_catalog.unnest(v_plages_fin)) AS p(debut, fin)
                         WHERE p.debut <= v_debut AND p.fin > v_debut), v_debut));
        END IF;
      END LOOP;
    END LOOP;
  END IF;

  -- C-07 : les creneaux principaux et secondaires des classes actives,
  -- les affectations individuelles recurrentes et les seances ponctuelles
  -- sont comparees comme des instants, pas comme des heures locales.
  -- CLASSES-DUREE : chaque creneau occupe la duree de SA Classe (celle de la
  -- Classe visee pour v_debut).
  FOR v_c IN
    SELECT DISTINCT slots.weekday, slots.hour_local, slots.minute_local, v_g.timezone_iana, slots.duree
    FROM app_private.creneaux_de_classe_minutes(p_groupe_id) AS slots(weekday, hour_local, minute_local, duree)
  LOOP
    FOR v_busy IN
      SELECT DISTINCT busy.weekday, busy.hour_local, busy.minute_local, busy.timezone_iana, busy.duree, busy.nom
      FROM (
        SELECT slots.jour AS weekday, slots.heure AS hour_local, slots.minute AS minute_local, g.timezone_iana,
               slots.duree, g.libelle AS nom
        FROM public.groupes g
        CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) slots
        WHERE g.teacher_id = p_teacher_id
          AND g.ended_at IS NULL AND g.etat = 'active'
          AND g.id <> p_groupe_id
        UNION
        SELECT wa.weekday, wa.hour_local, 0 AS minute_local, wa.timezone_iana, v_duree_individuelle AS duree, NULL::text AS nom
        FROM public.teacher_student_assignments tsa
        JOIN public.weekly_availability wa ON wa.profile_id = tsa.student_id
        WHERE tsa.teacher_id = p_teacher_id AND tsa.ended_at IS NULL
      ) busy
    LOOP
      FOR v_w IN 0..51 LOOP
        v_debut := private.hmc_instant(v_c.weekday, v_c.hour_local, v_c.minute_local, v_c.timezone_iana, v_w,
                                       pg_catalog.now());
        FOR v_aw IN greatest(0, v_w - 1)..least(52, v_w + 1) LOOP
          v_busy_debut := private.hmc_instant(
            v_busy.weekday, v_busy.hour_local, v_busy.minute_local, v_busy.timezone_iana, v_aw, pg_catalog.now()
          );
          IF v_debut < v_busy_debut + pg_catalog.make_interval(mins => v_busy.duree)
             AND v_busy_debut < v_debut + pg_catalog.make_interval(mins => v_c.duree) THEN
            RAISE EXCEPTION 'chevauchement avec une classe ou affectation active'
              USING DETAIL = pg_catalog.json_build_object(
                'classe', v_busy.nom,
                'jour', v_busy.weekday,
                'heure', v_busy.hour_local,
                'minute', v_busy.minute_local,
                'fuseau', v_busy.timezone_iana)::text;
          END IF;
        END LOOP;
      END LOOP;
    END LOOP;
  END LOOP;

  IF EXISTS (
    SELECT 1
    FROM public.sessions s
    CROSS JOIN LATERAL pg_catalog.generate_series(0, 51) AS w(n)
    CROSS JOIN LATERAL (
      SELECT private.hmc_instant(cc.jour, cc.heure, cc.minute, v_g.timezone_iana, w.n, pg_catalog.now()) AS starts_at,
             cc.duree
      FROM app_private.creneaux_de_classe_minutes(p_groupe_id) cc
    ) target
    WHERE s.teacher_id = p_teacher_id
      AND s.groupe_id IS NULL
      AND s.deleted_at IS NULL
      AND s.status NOT IN ('canceled')
      AND target.starts_at < s.ended_at
      AND s.started_at < target.starts_at + pg_catalog.make_interval(mins => target.duree)
  ) THEN
    RAISE EXCEPTION 'chevauchement avec une séance existante';
  END IF;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Modifier l'horaire d'une classe existante, a la minute
-- ---------------------------------------------------------------------------
-- Le jour et l'heure saisis dans p_fuseau, rendus dans le fuseau de la classe, a la minute : l'heure n'a d'equivalent
-- que si la minute obtenue est un quart d'heure (une classe a Paris, un enseignant a Kolkata : 22:30 donne 18:00 ou
-- 19:00 selon la saison).
CREATE OR REPLACE FUNCTION private.horaire_vers_fuseau_classe_minutes(
  p_groupe_id uuid, p_weekday integer, p_hour integer, p_minute integer, p_fuseau text,
  OUT o_weekday integer, OUT o_hour integer, OUT o_minute integer)
RETURNS record
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_classe text;
  v_instant timestamptz;
  v_local timestamp;
BEGIN
  IF p_weekday IS NULL OR p_hour IS NULL OR p_weekday NOT BETWEEN 1 AND 7
     OR p_hour NOT BETWEEN 0 AND 23 OR p_fuseau IS NULL OR NOT app_private.fuseau_connu(p_fuseau)
     OR p_minute IS NULL OR p_minute NOT IN (0, 15, 30, 45) THEN
    RAISE EXCEPTION 'CreneauParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT g.timezone_iana INTO v_classe FROM public.groupes g
   WHERE g.id = p_groupe_id AND g.ended_at IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'ClasseIndisponible' USING ERRCODE = 'P0002';
  END IF;
  IF p_fuseau = v_classe THEN
    o_weekday := p_weekday;
    o_hour := p_hour;
    o_minute := p_minute;
    RETURN;
  END IF;
  v_instant := private.hmc_instant(p_weekday, p_hour, p_minute, p_fuseau, 0, pg_catalog.now());
  v_local := v_instant AT TIME ZONE v_classe;
  IF pg_catalog.date_part('minute', v_local)::integer NOT IN (0, 15, 30, 45) THEN
    RAISE EXCEPTION 'HeureSansEquivalentEntier' USING ERRCODE = '22023';
  END IF;
  o_weekday := pg_catalog.date_part('isodow', v_local)::integer;
  o_hour := pg_catalog.date_part('hour', v_local)::integer;
  o_minute := pg_catalog.date_part('minute', v_local)::integer;
END;
$f$;

CREATE OR REPLACE FUNCTION public.ajouter_creneau_classe_admin(p_groupe_id uuid, p_weekday integer, p_hour_local integer, p_duree_minutes integer, p_minute_local integer)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_g public.groupes%ROWTYPE;
BEGIN
  -- HORLOGE-ET-LIEU : une classe a l'heure de La Mecque ne se modifie plus sans fuseau explicite.
  PERFORM private.refuser_heure_sans_fuseau(p_groupe_id, false);
  IF NOT coalesce(private.a_capacite('classes.gerer'), false) THEN
    RAISE EXCEPTION 'CreneauNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_groupe_id IS NULL OR p_weekday IS NULL OR p_hour_local IS NULL
     OR p_weekday NOT BETWEEN 1 AND 7 OR p_hour_local NOT BETWEEN 0 AND 23
     OR NOT coalesce(p_duree_minutes IS NULL OR p_duree_minutes BETWEEN 15 AND 240, false)
     OR p_minute_local IS NULL OR p_minute_local NOT IN (0, 15, 30, 45) THEN
    RAISE EXCEPTION 'CreneauParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_g FROM public.groupes
  WHERE id = p_groupe_id AND ended_at IS NULL
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'ClasseIndisponible' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, duree_minutes, minute_local)
  VALUES (p_groupe_id, p_weekday, p_hour_local, p_duree_minutes, p_minute_local)
  ON CONFLICT (groupe_id, weekday, hour_local) DO NOTHING;
  IF NOT FOUND THEN
    RETURN 0;
  END IF;

  PERFORM public.log_sensitive_access(
    'classe_creneau_ajoute', 'groupes', p_groupe_id::text,
    pg_catalog.jsonb_build_object('weekday', p_weekday, 'hour_local', p_hour_local, 'minute_local', p_minute_local,
      'duree_minutes', p_duree_minutes));

  RETURN public.materialiser_seances_groupe(p_groupe_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.modifier_creneau_classe_admin(p_groupe_id uuid, p_weekday integer, p_hour_local integer, p_nouveau_weekday integer, p_nouvelle_heure integer, p_nouvelle_duree integer, p_motif text, p_nouvelle_minute integer)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_g public.groupes%ROWTYPE;
  v_ancienne_duree smallint;
  v_ancienne_minute smallint;
  v_n integer;
BEGIN
  -- HORLOGE-ET-LIEU : une classe a l'heure de La Mecque ne se modifie plus sans fuseau explicite.
  PERFORM private.refuser_heure_sans_fuseau(p_groupe_id,
    coalesce(p_weekday = p_nouveau_weekday AND p_hour_local = p_nouvelle_heure, false));
  -- RESTES-CL R-08 : la minute du nouveau creneau (0, 15, 30 ou 45), jamais absente.
  IF p_nouvelle_minute IS NULL OR p_nouvelle_minute NOT IN (0, 15, 30, 45) THEN
    RAISE EXCEPTION 'CreneauParametresInvalides' USING ERRCODE = '22023';
  END IF;
  v_g := private.classe_creneau_garde(p_groupe_id, p_motif);
  IF p_nouveau_weekday IS NULL OR p_nouvelle_heure IS NULL
     OR p_nouveau_weekday NOT BETWEEN 1 AND 7 OR p_nouvelle_heure NOT BETWEEN 0 AND 23
     OR NOT coalesce(p_nouvelle_duree IS NULL OR p_nouvelle_duree BETWEEN 15 AND 240, false) THEN
    RAISE EXCEPTION 'CreneauParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT gc.duree_minutes, gc.minute_local INTO v_ancienne_duree, v_ancienne_minute
    FROM public.groupe_creneaux gc
   WHERE gc.groupe_id = p_groupe_id
     AND gc.weekday = p_weekday AND gc.hour_local = p_hour_local;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'CreneauIntrouvable' USING ERRCODE = 'P0002';
  END IF;

  IF p_weekday = p_nouveau_weekday AND p_hour_local = p_nouvelle_heure AND v_ancienne_minute <> p_nouvelle_minute THEN
    -- La minute change, l'heure et le jour non : les seances a venir de ce creneau sont annulees avec le motif, la
    -- ligne (et la classe, si c'est son ancre) prend la minute, le predicat de l'enseignant repasse, puis les seances
    -- naissent a la nouvelle minute. Les declencheurs de colonnes ne voient pas cette minute : le controle est ici.
    PERFORM private.annuler_seances_creneau(p_groupe_id, p_weekday, p_hour_local, p_motif);
    UPDATE public.groupe_creneaux gc
       SET minute_local = p_nouvelle_minute, duree_minutes = p_nouvelle_duree
     WHERE gc.groupe_id = p_groupe_id
       AND gc.weekday = p_weekday AND gc.hour_local = p_hour_local;
    IF v_g.weekday = p_weekday AND v_g.hour_local = p_hour_local THEN
      UPDATE public.groupes SET minute_local = p_nouvelle_minute WHERE id = p_groupe_id;
    END IF;
    IF v_g.teacher_id IS NOT NULL AND v_g.etat = 'active' AND v_g.ended_at IS NULL THEN
      PERFORM app_private.verifier_affectation_enseignant_base(p_groupe_id, v_g.teacher_id, true);
      PERFORM app_private.verifier_horaire_contre_seances_planifiees(p_groupe_id);
    END IF;
    v_n := public.materialiser_seances_groupe(p_groupe_id);
    PERFORM app_private.aligner_seances_a_venir_sur_la_classe(p_groupe_id);
  ELSIF p_weekday = p_nouveau_weekday AND p_hour_local = p_nouvelle_heure THEN
    IF v_ancienne_duree IS NOT DISTINCT FROM p_nouvelle_duree THEN
      RETURN 0;
    END IF;
    -- La duree seule : le declencheur de groupe_creneaux repasse le predicat
    -- de l'enseignant et le controle contre ses seances deja generees, puis
    -- les seances a venir prennent la nouvelle duree (elles ne sont pas
    -- annulees : meme jour, meme heure). Un chevauchement arrete tout.
    UPDATE public.groupe_creneaux gc
       SET duree_minutes = p_nouvelle_duree
     WHERE gc.groupe_id = p_groupe_id
       AND gc.weekday = p_weekday AND gc.hour_local = p_hour_local;
    v_n := app_private.aligner_seances_a_venir_sur_la_classe(p_groupe_id);
  ELSE
    IF EXISTS (SELECT 1 FROM public.groupe_creneaux gc
                WHERE gc.groupe_id = p_groupe_id
                  AND gc.weekday = p_nouveau_weekday AND gc.hour_local = p_nouvelle_heure) THEN
      RAISE EXCEPTION 'CreneauExistant' USING ERRCODE = '23505';
    END IF;

    -- D'abord l'annulation : l'enseignant redevient libre a l'ancien horaire,
    -- et le predicat du nouveau creneau ne bute pas sur ses propres seances.
    PERFORM private.annuler_seances_creneau(p_groupe_id, p_weekday, p_hour_local, p_motif);

    IF v_g.weekday = p_weekday AND v_g.hour_local = p_hour_local THEN
      -- L'ancre : le declencheur de 0043 deplace la ligne (avec son ancienne
      -- duree), le predicat de la classe repasse, et la cloche de 0055 genere
      -- les seances ; puis la nouvelle duree est posee (le predicat repasse)
      -- et les seances qui viennent d'etre generees la prennent.
      UPDATE public.groupes
         SET weekday = p_nouveau_weekday, hour_local = p_nouvelle_heure, minute_local = p_nouvelle_minute
       WHERE id = p_groupe_id;
      UPDATE public.groupe_creneaux gc
         SET duree_minutes = p_nouvelle_duree
       WHERE gc.groupe_id = p_groupe_id
         AND gc.weekday = p_nouveau_weekday AND gc.hour_local = p_nouvelle_heure
         AND gc.duree_minutes IS DISTINCT FROM p_nouvelle_duree;
    ELSE
      UPDATE public.groupe_creneaux gc
         SET weekday = p_nouveau_weekday, hour_local = p_nouvelle_heure,
             duree_minutes = p_nouvelle_duree, minute_local = p_nouvelle_minute
       WHERE gc.groupe_id = p_groupe_id
         AND gc.weekday = p_weekday AND gc.hour_local = p_hour_local;
    END IF;

    v_n := public.materialiser_seances_groupe(p_groupe_id);
    PERFORM app_private.aligner_seances_a_venir_sur_la_classe(p_groupe_id);
  END IF;

  PERFORM public.log_sensitive_access(
    'classe_creneau_modifie', 'groupes', p_groupe_id::text,
    pg_catalog.jsonb_build_object('weekday', p_weekday, 'hour_local', p_hour_local,
      'duree_minutes', v_ancienne_duree,
      'nouveau_weekday', p_nouveau_weekday, 'nouvelle_heure', p_nouvelle_heure,
      'nouvelle_duree', p_nouvelle_duree,
      'minute_local', v_ancienne_minute, 'nouvelle_minute', p_nouvelle_minute,
      'motif', pg_catalog.btrim(p_motif)));
  RETURN v_n;
END;
$function$;

CREATE OR REPLACE FUNCTION public.ajouter_creneau_classe_fuseau(p_groupe_id uuid, p_weekday integer, p_hour_local integer, p_duree_minutes integer, p_fuseau text, p_minute_local integer)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_h record;
  v_n integer;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'CreneauNonAutorise' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_h FROM private.horaire_vers_fuseau_classe_minutes(p_groupe_id, p_weekday, p_hour_local, p_minute_local, p_fuseau);
  PERFORM pg_catalog.set_config('horloge.fuseau_explicite', 'on', true);
  v_n := public.ajouter_creneau_classe_admin(p_groupe_id, v_h.o_weekday, v_h.o_hour, p_duree_minutes, v_h.o_minute);
  PERFORM pg_catalog.set_config('horloge.fuseau_explicite', 'off', true);
  RETURN v_n;
END;
$function$;

CREATE OR REPLACE FUNCTION public.modifier_creneau_classe_fuseau(p_groupe_id uuid, p_weekday integer, p_hour_local integer, p_nouveau_weekday integer, p_nouvelle_heure integer, p_nouvelle_duree integer, p_motif text, p_fuseau text, p_nouvelle_minute integer)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_h record;
  v_n integer;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'CreneauNonAutorise' USING ERRCODE = '42501';
  END IF;
  -- Le creneau a deplacer est designe par ses valeurs dans le fuseau de la
  -- classe (celles que l'ecran lit dans groupe_creneaux) ; le nouveau est saisi
  -- dans p_fuseau.
  SELECT * INTO v_h FROM private.horaire_vers_fuseau_classe_minutes(p_groupe_id, p_nouveau_weekday, p_nouvelle_heure, p_nouvelle_minute, p_fuseau);
  PERFORM pg_catalog.set_config('horloge.fuseau_explicite', 'on', true);
  v_n := public.modifier_creneau_classe_admin(
    p_groupe_id, p_weekday, p_hour_local, v_h.o_weekday, v_h.o_hour, p_nouvelle_duree, p_motif, v_h.o_minute);
  PERFORM pg_catalog.set_config('horloge.fuseau_explicite', 'off', true);
  RETURN v_n;
END;
$function$;

-- L'ancre d'une classe qui passe sur un creneau DEJA present (retirer le creneau d'ancrage) prend la minute de ce creneau.
CREATE OR REPLACE FUNCTION private.groupes_minute_ancre()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_minute smallint;
BEGIN
  SELECT gc.minute_local INTO v_minute FROM public.groupe_creneaux gc
   WHERE gc.groupe_id = NEW.id AND gc.weekday = NEW.weekday AND gc.hour_local = NEW.hour_local;
  IF FOUND AND NEW.minute_local = OLD.minute_local THEN
    NEW.minute_local := v_minute;
  END IF;
  RETURN NEW;
END;
$f$;

CREATE OR REPLACE TRIGGER groupes_00_minute_ancre
  BEFORE UPDATE OF weekday, hour_local ON public.groupes
  FOR EACH ROW
  WHEN (old.weekday IS DISTINCT FROM new.weekday OR old.hour_local IS DISTINCT FROM new.hour_local)
  EXECUTE FUNCTION private.groupes_minute_ancre();

REVOKE ALL ON FUNCTION private.groupes_minute_ancre() FROM PUBLIC;
REVOKE ALL ON FUNCTION private.groupes_minute_ancre() FROM anon, authenticated;
COMMENT ON FUNCTION private.groupes_minute_ancre() IS 'RESTES-CL: guard_type=TRIGGER; owner=postgres; search_path=""; date=2026-12-11. L''ancre d''une classe qui passe sur un creneau deja present prend sa minute.';

-- ---------------------------------------------------------------------------
-- 4. La liste des classes de la direction, a la minute
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.groupes_admin_avec_minutes()
 RETURNS TABLE(groupe_id uuid, libelle text, type_public text, seuil_max smallint, teacher_id uuid, teacher_immutable_id text, teacher_prenom text, teacher_nom text, weekday smallint, hour_local smallint, nombre_membres integer, actif boolean, created_at timestamp with time zone, timezone_iana text, couleur_jeton smallint, nom_cours text, programme_niveau_id uuid, minute_local smallint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select
    g.id,
    g.libelle,
    g.type_public,
    g.seuil_max,
    g.teacher_id,
    p.immutable_id,
    case when public.agent_identite_masquee() then null else p.first_name end,
    case when public.agent_identite_masquee() then null else p.last_name end,
    g.weekday,
    g.hour_local,
    (select count(*)::int from public.groupe_membres m where m.groupe_id = g.id and m.left_at is null),
    g.ended_at is null,
    g.created_at,
    g.timezone_iana,
    g.couleur_jeton,
    g.nom_cours,
    g.programme_niveau_id,
    g.minute_local
  from public.groupes g
  left join public.profiles p on p.id = g.teacher_id
  where public.app_role() = 'admin' and public.app_account_valid()
  order by (g.ended_at is not null), g.created_at desc;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Le pilotage par horaire, a la minute
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.cl_par_horaire_minutes()
 RETURNS TABLE(id text, type text, jour integer, heure integer, minute integer, fuseau text, classes integer, effectif integer, capacite integer, sous_minimum integer, attente integer, demandes integer, libres_h integer, libres_f integer, manquants_h integer, manquants_f integer, manquants_i integer, besoin_i integer, manquants integer, penurie boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  WITH cfg AS (
    SELECT public.app_config_int('groupe.minimum_lancement', 3) AS v_minimum,
           greatest(1, public.app_config_int('groupe.capacite_enfant', 5)) AS v_cap_enfant,
           greatest(1, public.app_config_int('groupe.capacite_adulte', 6)) AS v_cap_adulte
  ), classes AS MATERIALIZED (
    SELECT g.type_public AS type, g.weekday::integer AS jour, g.hour_local::integer AS heure, g.minute_local::integer AS minute,
           g.timezone_iana AS fuseau, coalesce(g.genre_public, 'indetermine') AS genre,
           g.seuil_max::integer AS capacite, g.teacher_id,
           (SELECT pg_catalog.count(*)::integer FROM public.groupe_membres m
             WHERE m.groupe_id = g.id AND m.left_at IS NULL) AS membres
      FROM public.groupes g
     WHERE g.ended_at IS NULL
  ), demandes AS MATERIALIZED (
    SELECT d.type_public AS type, premier.jour, premier.heure, premier.minute, d.fuseau_iana AS fuseau
      FROM public.demandes_horaires_famille d
      CROSS JOIN LATERAL (
        SELECT u.j::integer AS jour, u.h::integer AS heure, coalesce(u.m, 0)::integer AS minute
          FROM ROWS FROM (pg_catalog.unnest(d.jours), pg_catalog.unnest(d.heures_locales), pg_catalog.unnest(d.minutes_locales)) AS u(j, h, m)
         ORDER BY u.j, u.h, coalesce(u.m, 0) LIMIT 1) premier
     WHERE d.etat = 'envoyee'
  ), cles AS MATERIALIZED (
    SELECT k.*, app_private.instant_hebdo_utc(k.jour, k.heure, k.fuseau) AS instant
      FROM (SELECT type, jour, heure, minute, fuseau FROM classes
            UNION SELECT type, jour, heure, minute, fuseau FROM demandes) k
  ), enseignants AS MATERIALIZED (
    SELECT DISTINCT p.id, CASE p.gender WHEN 'male' THEN 'hommes' ELSE 'femmes' END AS genre,
           app_private.instant_hebdo_utc(wa.weekday, wa.hour_local, wa.timezone_iana) AS instant
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id
      JOIN public.weekly_availability wa ON wa.profile_id = p.id
     WHERE p.role = 'teacher' AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND p.gender IS NOT NULL
       AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
  ), occupes AS MATERIALIZED (
    SELECT DISTINCT g.teacher_id AS id,
           app_private.instant_hebdo_utc(s.weekday, s.hour_local, g.timezone_iana) AS instant
      FROM public.groupes g
      CROSS JOIN LATERAL (
        SELECT g.weekday, g.hour_local
        UNION SELECT gc.weekday, gc.hour_local FROM public.groupe_creneaux gc WHERE gc.groupe_id = g.id) s
     WHERE g.ended_at IS NULL AND g.teacher_id IS NOT NULL AND g.etat = 'active'
  ), lignes AS MATERIALIZED (
    SELECT c.*,
           c.attente_h + c.attente_f + c.attente_i AS attente,
           greatest(0, c.attente_h - c.libres_h) AS manquants_h,
           greatest(0, c.attente_f - c.libres_f) AS manquants_f,
           greatest(0, c.attente_i
             + ((greatest(0, c.demandes - greatest(0, c.capacite - c.effectif)) + c.cap_type - 1) / c.cap_type)
             - greatest(0, c.libres_h - c.attente_h)
             - greatest(0, c.libres_f - c.attente_f)) AS manquants_i,
           c.attente_i
             + ((greatest(0, c.demandes - greatest(0, c.capacite - c.effectif)) + c.cap_type - 1) / c.cap_type) AS besoin_i
      FROM (
        SELECT k.type, k.jour, k.heure, k.minute, k.fuseau,
               CASE k.type WHEN 'enfant' THEN (SELECT cfg.v_cap_enfant FROM cfg) ELSE (SELECT cfg.v_cap_adulte FROM cfg) END AS cap_type,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau)) AS classes,
               (SELECT coalesce(pg_catalog.sum(c.membres), 0)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau)) AS effectif,
               (SELECT coalesce(pg_catalog.sum(c.capacite), 0)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau)) AS capacite,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau) AND c.membres < (SELECT cfg.v_minimum FROM cfg)) AS sous_minimum,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'hommes') AS attente_h,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'femmes') AS attente_f,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.minute, c.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'indetermine') AS attente_i,
               (SELECT pg_catalog.count(*)::integer FROM demandes d WHERE (d.type, d.jour, d.heure, d.minute, d.fuseau) = (k.type, k.jour, k.heure, k.minute, k.fuseau)) AS demandes,
               (SELECT pg_catalog.count(*)::integer FROM enseignants e WHERE e.instant = k.instant AND e.genre = 'hommes'
                  AND NOT EXISTS (SELECT 1 FROM occupes o WHERE o.id = e.id
                                    AND app_private.instants_se_croisent(o.instant, k.instant))) AS libres_h,
               (SELECT pg_catalog.count(*)::integer FROM enseignants e WHERE e.instant = k.instant AND e.genre = 'femmes'
                  AND NOT EXISTS (SELECT 1 FROM occupes o WHERE o.id = e.id
                                    AND app_private.instants_se_croisent(o.instant, k.instant))) AS libres_f
          FROM cles k
      ) c
  )
  SELECT l.type || '|' || l.jour || '|' || l.heure || '|' || l.fuseau || CASE WHEN l.minute <> 0 THEN '|' || l.minute ELSE '' END,
         l.type, l.jour, l.heure, l.minute, l.fuseau,
         l.classes, l.effectif, l.capacite, l.sous_minimum, l.attente, l.demandes, l.libres_h, l.libres_f,
         l.manquants_h, l.manquants_f, l.manquants_i, l.besoin_i,
         l.manquants_h + l.manquants_f + l.manquants_i,
         (l.manquants_h + l.manquants_f + l.manquants_i) > 0
    FROM lignes l;
$function$;

CREATE OR REPLACE FUNCTION public.lister_classes(p_vue text DEFAULT 'ouvertes'::text, p_recherche text DEFAULT NULL::text, p_filtre jsonb DEFAULT '{}'::jsonb, p_tri text DEFAULT 'nom'::text, p_curseur text DEFAULT NULL::text, p_taille integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('classes.voir');
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_vue text := coalesce(p_vue, 'ouvertes');
  v_tri text := coalesce(p_tri, 'nom');
  v_taille integer := least(greatest(coalesce(p_taille, 50), 1), 100);
  v_rech text := nullif(private.cand_normaliser(p_recherche), '');
  v_filtre jsonb := coalesce(p_filtre, '{}'::jsonb);
  v_jour date := private.ge_jour();
  v_cle text;
  v_cid uuid;
  v_k text;
  v_type text; v_genre text; v_langue text; v_fuseau text; v_remp text; v_signal text;
  v_j integer; v_h integer; v_ens uuid; v_etape uuid;
  v_res jsonb;
BEGIN
  IF v_vue NOT IN ('ouvertes', 'sans_enseignant', 'places_libres', 'sous_minimum', 'a_surveiller', 'par_horaire',
                   'fermees', 'toutes') THEN
    RAISE EXCEPTION 'vue inconnue : %', v_vue USING ERRCODE = '22023';
  END IF;
  IF v_tri NOT IN ('nom', 'horaire', 'creation') THEN
    RAISE EXCEPTION 'tri inconnu : %', v_tri USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.jsonb_typeof(v_filtre) <> 'object' THEN
    RAISE EXCEPTION 'filtre : un objet est attendu' USING ERRCODE = '22023';
  END IF;
  FOR v_k IN SELECT pg_catalog.jsonb_object_keys(v_filtre) LOOP
    IF v_k NOT IN ('type', 'genre', 'langue', 'jour', 'heure', 'fuseau', 'enseignant', 'etape', 'remplissage', 'signal') THEN
      RAISE EXCEPTION 'filtre inconnu : %', v_k USING ERRCODE = '22023';
    END IF;
  END LOOP;
  BEGIN
    v_type := v_filtre ->> 'type';
    v_genre := v_filtre ->> 'genre';
    v_langue := v_filtre ->> 'langue';
    v_fuseau := v_filtre ->> 'fuseau';
    v_remp := v_filtre ->> 'remplissage';
    v_signal := v_filtre ->> 'signal';
    v_j := (v_filtre ->> 'jour')::integer;
    v_h := (v_filtre ->> 'heure')::integer;
    v_ens := (v_filtre ->> 'enseignant')::uuid;
    v_etape := (v_filtre ->> 'etape')::uuid;
  EXCEPTION WHEN OTHERS THEN
    RAISE EXCEPTION 'filtre : une valeur est mal formee' USING ERRCODE = '22023';
  END;
  IF (v_type IS NOT NULL AND v_type NOT IN ('enfant', 'adulte'))
     OR (v_genre IS NOT NULL AND v_genre NOT IN ('hommes', 'femmes', 'mixte', 'indetermine'))
     OR (v_j IS NOT NULL AND v_j NOT BETWEEN 1 AND 7)
     OR (v_h IS NOT NULL AND v_h NOT BETWEEN 0 AND 23)
     OR (v_remp IS NOT NULL AND v_remp NOT IN ('pleine', 'avec_places'))
     OR (v_signal IS NOT NULL AND v_signal NOT IN ('penurie', 'sous_minimum', 'attente_enseignant')) THEN
    RAISE EXCEPTION 'filtre : une valeur est hors des valeurs permises' USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.length(coalesce(v_rech, '')) < 2 THEN
    v_rech := NULL;
  END IF;
  SELECT c.cle, c.id INTO v_cle, v_cid FROM private.ge_curseur_lire(p_curseur) c;

  -- La vue "par horaire" : une ligne par horaire et public (la logique du pilotage), curseur sur le rang.
  IF v_vue = 'par_horaire' THEN
    WITH h AS (
      SELECT x.*,
             (CASE WHEN x.penurie THEN '0' ELSE '1' END
              || pg_catalog.lpad((9999 - least(x.manquants, 9999))::text, 4, '0')
              || pg_catalog.lpad((9999 - least(x.attente, 9999))::text, 4, '0')
              || pg_catalog.lpad(x.jour::text, 2, '0') || pg_catalog.lpad(x.heure::text, 2, '0') || pg_catalog.lpad(x.minute::text, 2, '0') || x.id) AS k,
             pg_catalog.md5(x.id)::uuid AS cid
        FROM private.cl_par_horaire_minutes() x
    ), f AS (
      SELECT h.* FROM h
       WHERE (v_type IS NULL OR h.type = v_type) AND (v_j IS NULL OR h.jour = v_j)
         AND (v_h IS NULL OR h.heure = v_h) AND (v_fuseau IS NULL OR h.fuseau = v_fuseau)
    ), v AS (
      SELECT f.* FROM f
       WHERE v_signal IS NULL
          OR (v_signal = 'penurie' AND f.penurie)
          OR (v_signal = 'sous_minimum' AND f.sous_minimum > 0)
          OR (v_signal = 'attente_enseignant' AND f.attente > 0)
    ), pg AS (
      SELECT v.*, pg_catalog.row_number() OVER (ORDER BY v.k, v.cid) AS rn
        FROM v
       WHERE v_cle IS NULL OR (v.k, v.cid) > (v_cle, v_cid)
       ORDER BY v.k, v.cid
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
             'vue', v_vue,
             'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'id', x.id, 'jour', x.jour, 'heure', x.heure, 'minute', x.minute, 'fuseau', x.fuseau, 'type', x.type,
                 'classes', x.classes, 'effectif', x.effectif, 'capacite', x.capacite,
                 'classesSousMinimum', x.sous_minimum, 'classesSansEnseignant', x.attente,
                 'demandesEnAttente', x.demandes, 'penurie', x.penurie,
                 'parGenre', pg_catalog.jsonb_build_array(
                     pg_catalog.jsonb_build_object('genre', 'hommes', 'libres', x.libres_h, 'manquants', x.manquants_h),
                     pg_catalog.jsonb_build_object('genre', 'femmes', 'libres', x.libres_f, 'manquants', x.manquants_f))
                   || CASE WHEN x.besoin_i > 0 THEN pg_catalog.jsonb_build_array(
                        pg_catalog.jsonb_build_object('genre', 'indetermine', 'libres', 0, 'manquants', x.manquants_i))
                      ELSE '[]'::jsonb END) ORDER BY x.rn)
               FROM pg x WHERE x.rn <= v_taille), '[]'::jsonb),
             'total', (SELECT pg_catalog.count(*)::integer FROM v),
             'suivant', (SELECT CASE WHEN pg_catalog.count(*) > v_taille
                                     THEN (SELECT private.ge_curseur_coder(z.k, z.cid) FROM pg z WHERE z.rn = v_taille) END
                           FROM pg),
             'taille', v_taille,
             'resume', (SELECT pg_catalog.jsonb_build_object(
                          'classes', coalesce(pg_catalog.sum(r.classes), 0)::integer,
                          'classesSansEnseignant', coalesce(pg_catalog.sum(r.attente), 0)::integer,
                          'classesSousMinimum', coalesce(pg_catalog.sum(r.sous_minimum), 0)::integer,
                          'demandesEnAttente', coalesce(pg_catalog.sum(r.demandes), 0)::integer,
                          'enseignantsLibres', coalesce(pg_catalog.sum(r.libres_h + r.libres_f), 0)::integer,
                          'enseignantsManquants', coalesce(pg_catalog.sum(r.manquants), 0)::integer) FROM v r),
             'compteurs', (SELECT pg_catalog.jsonb_build_object(
                          'penurie', pg_catalog.count(*) FILTER (WHERE a.penurie),
                          'sousMinimum', pg_catalog.count(*) FILTER (WHERE a.sous_minimum > 0),
                          'sansEnseignant', pg_catalog.count(*) FILTER (WHERE a.attente > 0)) FROM f a))
      INTO v_res;
    RETURN v_res;
  END IF;

  WITH e AS (
    SELECT x.id, x.libelle, x.numero, x.type_public, x.genre_public, x.mixte, x.langue_code, x.programme_niveau_id,
           x.teacher_id, x.capacite, x.effectif, x.created_at, x.timezone_iana, x.phase, x.signaux, x.a_surveiller,
           CASE WHEN x.mixte THEN 'mixte' ELSE coalesce(x.genre_public, 'indetermine') END AS genre,
           gg.weekday::integer AS wd, gg.hour_local::integer AS hl,
           t.first_name, t.last_name, tp.titre AS ens_titre
      FROM private.cl_etat(v_jour) x
      JOIN public.groupes gg ON gg.id = x.id
      LEFT JOIN public.profiles t ON t.id = x.teacher_id
      LEFT JOIN public.teacher_profiles tp ON tp.profile_id = x.teacher_id
  ), f AS (
    SELECT e.*,
           CASE v_tri
             WHEN 'horaire' THEN pg_catalog.lpad(e.wd::text, 2, '0') || pg_catalog.lpad(e.hl::text, 2, '0')
                                 || private.cand_normaliser(e.libelle) || ' ' || pg_catalog.lpad(coalesce(e.numero, 0)::text, 6, '0')
             WHEN 'creation' THEN pg_catalog.to_char(e.created_at AT TIME ZONE 'UTC', 'YYYYMMDDHH24MISSUS')
             ELSE private.cand_normaliser(e.libelle) || ' ' || pg_catalog.lpad(coalesce(e.numero, 0)::text, 6, '0')
           END AS k
      FROM e
     WHERE (v_type IS NULL OR e.type_public = v_type)
       AND (v_genre IS NULL OR e.genre = v_genre)
       AND (v_langue IS NULL OR e.langue_code = v_langue)
       AND (v_fuseau IS NULL OR e.timezone_iana = v_fuseau)
       AND (v_ens IS NULL OR e.teacher_id = v_ens)
       AND (v_etape IS NULL OR e.programme_niveau_id = v_etape)
       AND (v_remp IS NULL OR (v_remp = 'pleine' AND e.capacite > 0 AND e.effectif >= e.capacite)
                           OR (v_remp = 'avec_places' AND e.effectif < e.capacite))
       AND (v_j IS NULL OR e.wd = v_j OR EXISTS (SELECT 1 FROM public.groupe_creneaux c WHERE c.groupe_id = e.id AND c.weekday = v_j))
       AND (v_h IS NULL OR e.hl = v_h OR EXISTS (SELECT 1 FROM public.groupe_creneaux c WHERE c.groupe_id = e.id AND c.hour_local = v_h))
       AND (v_rech IS NULL OR pg_catalog.strpos(
              private.cand_normaliser(e.libelle || ' ' || coalesce(e.numero, 0)::text || ' n ' || coalesce(e.numero, 0)::text
                || ' ' || coalesce(e.first_name, '') || ' ' || coalesce(e.last_name, '') || ' ' || coalesce(e.ens_titre, '')),
              v_rech) > 0)
  ), v AS (
    SELECT f.*, pg_catalog.count(*) OVER () AS tot
      FROM f
     WHERE CASE v_vue
             WHEN 'ouvertes' THEN f.phase <> 'fermee'
             WHEN 'sans_enseignant' THEN f.phase = 'sans_enseignant'
             WHEN 'places_libres' THEN f.phase <> 'fermee' AND f.effectif < f.capacite
             WHEN 'sous_minimum' THEN 'sous_minimum' = ANY (f.signaux)
             WHEN 'a_surveiller' THEN f.a_surveiller
             WHEN 'fermees' THEN f.phase = 'fermee'
             ELSE true END
  ), pg AS (
    SELECT v.*, pg_catalog.row_number() OVER (ORDER BY v.k, v.id) AS rn
      FROM v
     WHERE v_cle IS NULL OR (v.k, v.id) > (v_cle, v_cid)
     ORDER BY v.k, v.id
     LIMIT v_taille + 1
  ), lg AS (
    SELECT l.id, l.ligne FROM private.cl_lignes_json(
      ARRAY(SELECT z.id FROM pg z WHERE z.rn <= v_taille), v_jour, v_masque) l
  )
  SELECT pg_catalog.jsonb_build_object(
           'vue', v_vue,
           'lignes', coalesce((SELECT pg_catalog.jsonb_agg(l.ligne ORDER BY z.rn)
                                 FROM pg z JOIN lg l ON l.id = z.id WHERE z.rn <= v_taille), '[]'::jsonb),
           'total', (SELECT pg_catalog.count(*)::integer FROM v),
           'suivant', (SELECT CASE WHEN pg_catalog.count(*) > v_taille
                                   THEN (SELECT private.ge_curseur_coder(z.k, z.id) FROM pg z WHERE z.rn = v_taille) END
                         FROM pg),
           'taille', v_taille,
           'compteurs', (SELECT pg_catalog.jsonb_build_object(
                           'ouvertes', pg_catalog.count(*) FILTER (WHERE f.phase <> 'fermee'),
                           'sansEnseignant', pg_catalog.count(*) FILTER (WHERE f.phase = 'sans_enseignant'),
                           'placesLibres', pg_catalog.count(*) FILTER (WHERE f.phase <> 'fermee' AND f.effectif < f.capacite),
                           'sousMinimum', pg_catalog.count(*) FILTER (WHERE 'sous_minimum' = ANY (f.signaux)),
                           'aSurveiller', pg_catalog.count(*) FILTER (WHERE f.a_surveiller),
                           'fermees', pg_catalog.count(*) FILTER (WHERE f.phase = 'fermee'),
                           'toutes', pg_catalog.count(*)) FROM f),
           'facettes', pg_catalog.jsonb_build_object(
             'jours', coalesce((SELECT pg_catalog.jsonb_agg(DISTINCT s.j ORDER BY s.j)
                                  FROM (SELECT e.wd AS j FROM e UNION SELECT c.weekday::integer FROM public.groupe_creneaux c
                                         JOIN e ON e.id = c.groupe_id) s), '[]'::jsonb),
             'heures', coalesce((SELECT pg_catalog.jsonb_agg(DISTINCT s.h ORDER BY s.h)
                                  FROM (SELECT e.hl AS h FROM e UNION SELECT c.hour_local::integer FROM public.groupe_creneaux c
                                         JOIN e ON e.id = c.groupe_id) s), '[]'::jsonb),
             'fuseaux', coalesce((SELECT pg_catalog.jsonb_agg(DISTINCT e.timezone_iana ORDER BY e.timezone_iana) FROM e), '[]'::jsonb),
             'genres', coalesce((SELECT pg_catalog.jsonb_agg(DISTINCT e.genre ORDER BY e.genre) FROM e), '[]'::jsonb),
             'langues', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('code', q.code, 'nom', q.nom) ORDER BY q.code)
                                    FROM (SELECT DISTINCT e.langue_code AS code,
                                                 (SELECT l.nom_humain FROM public.langues_cours l WHERE l.code = e.langue_code) AS nom
                                            FROM e WHERE e.langue_code IS NOT NULL) q), '[]'::jsonb),
             'enseignants', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', q.id,
                                         'libelle', CASE WHEN v_masque THEN NULL ELSE q.lib END) ORDER BY q.lib, q.id)
                                        FROM (SELECT DISTINCT e.teacher_id AS id,
                                                     pg_catalog.btrim(coalesce(e.first_name, '') || ' ' || coalesce(e.last_name, '')) AS lib
                                                FROM e WHERE e.teacher_id IS NOT NULL) q), '[]'::jsonb)))
    INTO v_res;
  RETURN v_res;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. L'apercu "heure de La Mecque" d'un creneau a la minute
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.apercu_creneau_academie_minutes(
  p_fuseau text, p_weekday integer, p_heure integer, p_minute integer, p_fuseau_creneau text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
DECLARE
  v_academie text := coalesce(p_fuseau_creneau, private.fuseau_academie());
  v_maintenant timestamptz := pg_catalog.now();
  v_actuel timestamptz;
  v_t_personne timestamptz;
  v_t_creneau timestamptz;
  v_transition timestamptz;
  v_avant timestamptz;
  v_apres timestamptz;
  v_change boolean := false;
  v_date text;
  v_jour_apres integer;
  v_heure_apres text;
BEGIN
  IF NOT coalesce(public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'apercu non autorise' USING ERRCODE = '42501';
  END IF;
  IF p_fuseau IS NULL OR NOT app_private.fuseau_connu(p_fuseau)
     OR NOT app_private.fuseau_connu(v_academie)
     OR p_weekday IS NULL OR p_weekday NOT BETWEEN 1 AND 7
     OR p_heure IS NULL OR p_heure NOT BETWEEN 0 AND 23
     OR p_minute IS NULL OR p_minute NOT IN (0, 15, 30, 45) THEN
    RAISE EXCEPTION 'apercu : parametres invalides' USING ERRCODE = '22023';
  END IF;
  v_actuel := private.hmc_instant(p_weekday, p_heure, p_minute, v_academie, 0, v_maintenant);
  -- Le meme calcul que private.changement_heure_cours, a la minute : le premier changement d'heure des deux fuseaux.
  v_t_personne := (private.fuseau_info(p_fuseau, v_maintenant) ->> 'prochain_changement')::timestamptz;
  v_t_creneau := (private.fuseau_info(v_academie, v_maintenant) ->> 'prochain_changement')::timestamptz;
  v_transition := LEAST(v_t_personne, v_t_creneau);
  IF v_transition IS NOT NULL THEN
    SELECT pg_catalog.max(o.debut) FILTER (WHERE o.debut < v_transition),
           pg_catalog.min(o.debut) FILTER (WHERE o.debut >= v_transition)
      INTO v_avant, v_apres
      FROM (SELECT private.hmc_instant(p_weekday, p_heure, p_minute, v_academie, k, v_maintenant) AS debut
              FROM pg_catalog.generate_series(-1, 60) AS k) o;
    IF v_avant IS NOT NULL AND v_apres IS NOT NULL
       AND (pg_catalog.date_part('isodow', v_avant AT TIME ZONE p_fuseau)
              IS DISTINCT FROM pg_catalog.date_part('isodow', v_apres AT TIME ZONE p_fuseau)
            OR pg_catalog.to_char(v_avant AT TIME ZONE p_fuseau, 'HH24:MI')
              IS DISTINCT FROM pg_catalog.to_char(v_apres AT TIME ZONE p_fuseau, 'HH24:MI')) THEN
      v_change := true;
      v_date := pg_catalog.to_char(v_transition AT TIME ZONE p_fuseau, 'YYYY-MM-DD');
      v_jour_apres := pg_catalog.date_part('isodow', v_apres AT TIME ZONE p_fuseau)::integer;
      v_heure_apres := pg_catalog.to_char(v_apres AT TIME ZONE p_fuseau, 'HH24:MI');
    END IF;
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'fuseau', p_fuseau,
    'academie', v_academie,
    'maintenant', pg_catalog.to_char(v_actuel AT TIME ZONE p_fuseau, 'HH24:MI'),
    'jour_maintenant', pg_catalog.date_part('isodow', v_actuel AT TIME ZONE p_fuseau)::integer,
    'meme', NOT v_change,
    'date_changement', v_date,
    'jour_apres', v_jour_apres,
    'heure_apres', v_heure_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 7. Droits (ceux de la fonction de meme role, copies), commentaires, empreintes, controle final
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_p record;
  v_role text;
BEGIN
  FOR v_p IN
    SELECT * FROM (VALUES
      ('public.ajouter_creneau_classe_admin(uuid,integer,integer,integer,integer)', 'public.ajouter_creneau_classe_admin(uuid,integer,integer,integer)',
       'CAPACITE:classes.gerer', 'Ajouter un creneau a une classe, a la minute (R-08).'),
      ('public.modifier_creneau_classe_admin(uuid,integer,integer,integer,integer,integer,text,integer)', 'public.modifier_creneau_classe_admin(uuid,integer,integer,integer,integer,integer,text)',
       'ADMIN_ONLY', 'Deplacer un creneau ou changer sa minute et sa duree (R-08).'),
      ('public.ajouter_creneau_classe_fuseau(uuid,integer,integer,integer,text,integer)', 'public.ajouter_creneau_classe_fuseau(uuid,integer,integer,integer,text)',
       'ADMIN_ONLY', 'Ajouter un creneau saisi dans un fuseau, a la minute (R-08).'),
      ('public.modifier_creneau_classe_fuseau(uuid,integer,integer,integer,integer,integer,text,text,integer)', 'public.modifier_creneau_classe_fuseau(uuid,integer,integer,integer,integer,integer,text,text)',
       'ADMIN_ONLY', 'Deplacer un creneau saisi dans un fuseau, a la minute (R-08).'),
      ('public.groupes_admin_avec_minutes()', 'public.groupes_admin()',
       'ROLE_POSITIVE_TEMPLATE', 'Les classes de la direction, sans enseignant comprises, avec leur minute (R-08).'),
      ('public.apercu_creneau_academie_minutes(text,integer,integer,integer,text)', 'public.apercu_creneau_academie(text,integer,integer,text)',
       'COMPTE_VALIDE', 'Apercu de l''heure de La Mecque d''un creneau a la minute (R-08).'),
      ('app_private.creneaux_de_classe_minutes(uuid)', 'app_private.creneaux_de_classe(uuid)', 'PRIVATE_HELPER', 'Creneaux d''une classe a la minute.'),
      ('private.horaire_vers_fuseau_classe_minutes(uuid,integer,integer,integer,text)', 'private.horaire_vers_fuseau_classe(uuid,integer,integer,text)',
       'PRIVATE_HELPER', 'Heure d''un fuseau rendue dans celui de la classe, a la minute.'),
      ('private.cl_par_horaire_minutes()', 'private.cl_par_horaire()', 'PRIVATE_HELPER', 'Pilotage par horaire, a la minute.')
    ) AS x(nouvelle, modele, garde, mot)
  LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', pg_catalog.to_regprocedure(v_p.nouvelle));
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', pg_catalog.to_regprocedure(v_p.nouvelle));
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        IF pg_catalog.has_function_privilege(v_role, pg_catalog.to_regprocedure(v_p.modele), 'EXECUTE') THEN
          EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO %I', pg_catalog.to_regprocedure(v_p.nouvelle), v_role);
        ELSE
          EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', pg_catalog.to_regprocedure(v_p.nouvelle), v_role);
        END IF;
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', pg_catalog.to_regprocedure(v_p.nouvelle),
      pg_catalog.format('RESTES-CL: guard_type=%s; owner=postgres; search_path=""; date=2026-12-11. %s', v_p.garde, v_p.mot));
  END LOOP;
END
$droits$;

DO $empreintes$
DECLARE
  f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOR f IN SELECT pg_catalog.to_regprocedure(e.signature) FROM rcl2_empreintes e LOOP
    v_com := pg_catalog.obj_description(f, 'pg_proc');
    IF v_com LIKE '%md5_functiondef=%' THEN
      v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f)));
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', f, v_com);
    END IF;
  END LOOP;
END
$empreintes$;

DO $postflight$
DECLARE
  v_ligne record;
  v_sig text;
BEGIN
  FOR v_ligne IN SELECT * FROM rcl2_empreintes LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_ligne.signature))
       IS DISTINCT FROM v_ligne.apres THEN
      RAISE EXCEPTION 'RESTES-CL 2 : % n''a pas l''empreinte attendue apres ce fichier', v_ligne.signature;
    END IF;
  END LOOP;
  FOREACH v_sig IN ARRAY ARRAY[
    'public.ajouter_creneau_classe_admin(uuid,integer,integer,integer,integer)',
    'public.modifier_creneau_classe_admin(uuid,integer,integer,integer,integer,integer,text,integer)',
    'public.ajouter_creneau_classe_fuseau(uuid,integer,integer,integer,text,integer)',
    'public.modifier_creneau_classe_fuseau(uuid,integer,integer,integer,integer,integer,text,text,integer)',
    'public.groupes_admin_avec_minutes()',
    'public.apercu_creneau_academie_minutes(text,integer,integer,integer,text)',
    'private.horaire_vers_fuseau_classe_minutes(uuid,integer,integer,integer,text)',
    'private.cl_par_horaire_minutes()'] LOOP
    IF pg_catalog.to_regprocedure(v_sig) IS NULL THEN
      RAISE EXCEPTION 'RESTES-CL 2 : % est absente', v_sig;
    END IF;
    IF NOT coalesce((SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
                       FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_sig)), false) THEN
      RAISE EXCEPTION 'RESTES-CL 2 : % doit etre SECURITY DEFINER avec search_path vide', v_sig;
    END IF;
    IF pg_catalog.has_function_privilege('anon', pg_catalog.to_regprocedure(v_sig), 'EXECUTE') THEN
      RAISE EXCEPTION 'RESTES-CL 2 : anon ne doit pas pouvoir executer %', v_sig;
    END IF;
  END LOOP;
  IF NOT pg_catalog.has_function_privilege('authenticated', 'public.groupes_admin_avec_minutes()', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.modifier_creneau_classe_admin(uuid,integer,integer,integer,integer,integer,text,integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.cl_par_horaire_minutes()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'app_private.creneaux_de_classe_minutes(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'RESTES-CL 2 : droits inattendus';
  END IF;
END
$postflight$;
