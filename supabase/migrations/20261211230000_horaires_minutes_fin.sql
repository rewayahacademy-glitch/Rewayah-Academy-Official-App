-- HORAIRES-MINUTES-FIN (R-08-FIN, 11/12/2026) : les derniers restes des horaires a la minute, apres #820 (creneaux publies et
-- demandes), #840 (creation d'une classe) et #855 (RESTES-CL : predicat d'affectation, modifier l'horaire, pilotage par horaire).
-- Directeur, 01/12/2026 : "Je veux changer un creneau et choisir 21h 30 mais je ne vois nulle part ou choisir les minutes."
-- Les trois restes nommes par 20261211150100 (section "CE QUI EST FAUX, INCONNU OU NON PROUVE") :
--   * le pilotage compte les enseignants LIBRES et OCCUPES a l'heure de depart : une classe a 18:30 occupait "l'heure 18" ;
--   * app_private.creneaux_recurrents_se_chevauchent_durees (deux creneaux d'une meme classe, proposition d'enseignants) ignore la minute ;
--   * les lecteurs d'affichage (pilotage_admin_page, fiche_eleve_direction, mes_donnees_export, enseignants_pour_classe,
--     enseignants_pour_public) arrondissent a l'heure.
--
-- Ce que pose ce fichier (additif, rejouable ; CREATE OR REPLACE sur des signatures qui ne changent pas, nouveautes par leur nom) :
--   1. app_private.fenetre_hebdo_reference : la fenetre [debut, debut + duree) d'un creneau hebdomadaire, a la minute, sur une des
--      quatre semaines de reference du pilotage (12/01, 16/03, 13/07, 26/10/2026, comme app_private.instant_hebdo_utc).
--   2. app_private.creneaux_recurrents_se_chevauchent_durees_minutes : le recouvrement de deux creneaux hebdomadaires a la minute
--      (dix arguments ; la fonction a huit arguments reste pour ses autres appelants).
--   3. private.cl_par_horaire_minutes : les enseignants libres d'un horaire sont ceux dont les heures declarees COUVRENT toute
--      la fenetre de la seance (la meme regle que le predicat d'affectation) sur les quatre semaines de reference, et ne
--      croisent, sur aucune des quatre, un creneau deja pris (classes actives, chacune a sa minute et a sa duree, et cours
--      individuels). Avant : "declare a la meme heure UTC et pas de classe qui commence a cette heure-la". A l'heure pleine et pour une seance de 60 minutes ou moins, le meme
--      compte ; pour une seance plus longue (adultes, 90 minutes), il faut aussi l'heure declaree suivante, comme le predicat.
--   4. public.pilotage_admin_page (meme signature) lit private.cl_par_horaire_minutes : meme compte que la vue "par horaire" de
--      lister_classes ; chaque ligne rend aussi "minute", et l'id d'une ligne a une minute non nulle porte "|minute"
--      (l'id d'une ligne a l'heure pleine ne change pas).
--   5. public.enseignants_pour_classe et public.enseignants_pour_public : les creneaux pris des classes sont lus a la minute
--      (recouvrement a la minute ; "minute_local" dans creneaux_pris, quand elle n'est pas 0). Les disponibilites declarees restent des heures entieres.
--   6. app_private.verifier_horaire_contre_seances_planifiees : les creneaux d'une meme classe se comparent a la minute (17:30 de
--      45 minutes et 18:00 le meme jour se chevauchent, ce que l'heure pleine ne voyait pas).
--   7. public.fiche_eleve_direction (creneaux : "minute") et public.mes_donnees_export (classes : "minute_locale") rendent la
--      minute du creneau. Des cles en plus, rien de retire ; "minute" (fiche) et "minute_local" (creneaux_pris) n'apparaissent
--      que pour une minute non nulle : la reponse d'un creneau a l'heure pleine est celle d'avant, octet pour octet.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Rien n'est essaye par le directeur en production.
--   * LES DISPONIBILITES DECLAREES RESTENT DES HEURES ENTIERES (weekly_availability : une ligne = une heure). Decision de ce lot,
--     pas un oubli : c'est une grille a cases d'une heure (enseignant et famille), la declaration n'a pas de minute a saisir ;
--     la couverture se mesure deja a la minute CONTRE ces heures (une seance 18:30-19:15 demande les cases 18 et 19). Une grille
--     a la minute demanderait une colonne, une nouvelle unicite, 41 fichiers qui lisent la table et un nouvel ecran : un lot
--     a part, sur ordre du directeur.
--   * Le pilotage reste un compte sur quatre semaines de reference (une par saison de changement d'heure), pas sur 52 semaines :
--     libre = couvert sur les quatre, croise sur aucune (comme avant : meme instant UTC sur les quatre pour etre libre, une seule
--     coincidence suffisait a occuper).
--   * Les cours individuels (teacher_student_assignments) comptent maintenant comme occupes dans le pilotage, comme dans le
--     predicat d'affectation (avant : ignores). Un enseignant qui n'en a pas : aucun changement.
--   * private.priere_lecture_creneau et public.priere_lecture_classe (lecture de la priere sur un creneau) restent a l'heure
--     pleine : toute la projection de la priere (private.priere_projection, priere_occurrences, priere_heures_classees) prend une
--     heure. Hors de ce lot (zone priere), a reprendre avec elle.
--   * private.annoncer_changements_heure (annonce d'un changement d'heure d'ete) et private.notifier_classe_groupes (declencheur de
--     notification) lisent l'heure : la premiere decide d'un decalage d'UNE heure (la minute ne change pas la decision), la seconde
--     est appelee apres les gestes de la direction, qui notifient eux-memes. Non retouchees.
--   * Les declencheurs groupes_horaire_verifie_enseignant et groupe_creneaux_verifie_enseignant ne se declenchent toujours pas sur
--     minute_local seule : le geste modifier_creneau_classe_admin (8 arguments) rejoue le predicat apres avoir ecrit la minute
--     (20261211150100). Une ecriture directe de minute_local, hors geste, ne serait pas controlee. Pas de declencheur ajoute :
--     une ecriture en deux temps (creneau puis ancre) y verrait deux instants pour une seule classe.
--   * private.cl_par_horaire (sans minute) reste en place, plus appelee par lister_classes.
--   * Les parcours d'avant les classes (enseignants_pour, attribuer_eleve, prendre_eleve, enseignants_conseilles, materialiser_seances,
--     offres_compatibles) lisent des heures declarees ou des classes a l'heure : non retouches ici.
--
-- FICHIER SANS EFFACEMENT (mots d'effacement : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII
-- dans le code executable.

-- Les fonctions dont le corps est reecrit en entier : elles doivent exister (RESTES-CL, 20261211150100, les a posees ou retouchees).
CREATE TEMP TABLE hmf_empreintes (signature text PRIMARY KEY);
INSERT INTO hmf_empreintes (signature) VALUES
  ('private.cl_par_horaire_minutes()'),
  ('public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)');

DO $preflight$
DECLARE
  v_ligne record;
  v_vu text;
BEGIN
  FOR v_ligne IN SELECT * FROM hmf_empreintes LOOP
    IF pg_catalog.to_regprocedure(v_ligne.signature) IS NULL THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES-FIN : % est absente (installer d''abord 20261211150100)', v_ligne.signature;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.hmc_instant(integer,integer,integer,text,integer,timestamp with time zone)') IS NULL
     OR pg_catalog.to_regprocedure('app_private.creneaux_de_classe_minutes(uuid)') IS NULL THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES-FIN : installer d''abord HORAIRES-MINUTES-CLASSES (20261210216000) et RESTES-CL (20261211150100)';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. et 2. Les aides a la minute
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_private.fenetre_hebdo_reference(
  p_jour integer, p_heure integer, p_minute integer, p_fuseau text, p_lundi date, p_duree integer)
RETURNS tstzrange
LANGUAGE sql
STABLE
SET search_path = ''
AS $f$
  -- Le lundi de reference, plus (jour - 1) jours, a l'heure et a la minute du fuseau : l'instant UTC de debut ; la fenetre dure
  -- p_duree minutes, bornee a gauche et ouverte a droite (deux seances bout a bout ne se croisent pas).
  SELECT pg_catalog.tstzrange(d.debut, d.debut + pg_catalog.make_interval(mins => p_duree), '[)')
    FROM (SELECT ((p_lundi + (p_jour - 1)) + pg_catalog.make_interval(hours => p_heure, mins => coalesce(p_minute, 0)))
                   AT TIME ZONE p_fuseau AS debut) d;
$f$;

CREATE OR REPLACE FUNCTION app_private.creneaux_recurrents_se_chevauchent_durees_minutes(
  p_jour_a integer, p_heure_a integer, p_minute_a integer, p_tz_a text, p_duree_a integer,
  p_jour_b integer, p_heure_b integer, p_minute_b integer, p_tz_b text, p_duree_b integer
) RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = ''
AS $f$
  -- La fonction a huit arguments, la minute en plus : les deux creneaux se comparent comme des instants, sur 52 semaines, chaque
  -- semaine de A contre la semaine de B qui la precede, la meme, la suivante (changements d'heure).
  SELECT EXISTS (
    SELECT 1
    FROM pg_catalog.generate_series(0, 51) AS semaine_a(n)
    CROSS JOIN LATERAL pg_catalog.generate_series(greatest(0, semaine_a.n - 1), least(51, semaine_a.n + 1)) AS semaine_b(n)
    WHERE private.hmc_instant(p_jour_a, p_heure_a, p_minute_a, p_tz_a, semaine_a.n, pg_catalog.now())
            < private.hmc_instant(p_jour_b, p_heure_b, p_minute_b, p_tz_b, semaine_b.n, pg_catalog.now())
              + pg_catalog.make_interval(mins => p_duree_b)
      AND private.hmc_instant(p_jour_b, p_heure_b, p_minute_b, p_tz_b, semaine_b.n, pg_catalog.now())
            < private.hmc_instant(p_jour_a, p_heure_a, p_minute_a, p_tz_a, semaine_a.n, pg_catalog.now())
              + pg_catalog.make_interval(mins => p_duree_a)
  );
$f$;

-- ---------------------------------------------------------------------------
-- 3. Le pilotage par horaire : libres et occupes a la minute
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
           greatest(1, public.app_config_int('groupe.capacite_adulte', 6)) AS v_cap_adulte,
           greatest(1, public.app_config_int('session_duration_minutes', 60)) AS v_duree_individuelle
  ), semaines AS MATERIALIZED (
    -- Les quatre semaines de reference de app_private.instant_hebdo_utc (une par saison de changement d'heure).
    SELECT v.n, v.lundi FROM (VALUES (1, date '2026-01-12'), (2, date '2026-03-16'), (3, date '2026-07-13'), (4, date '2026-10-26')) v(n, lundi)
  ), classes AS MATERIALIZED (
    SELECT g.type_public AS type, g.weekday::integer AS jour, g.hour_local::integer AS heure, g.minute_local::integer AS minute,
           g.timezone_iana AS fuseau, coalesce(g.genre_public, 'indetermine') AS genre,
           g.seuil_max::integer AS capacite, g.teacher_id,
           coalesce(gc.duree_minutes::integer, app_private.duree_seance_minutes(g.offre_id, g.type_public)) AS duree,
           (SELECT pg_catalog.count(*)::integer FROM public.groupe_membres m
             WHERE m.groupe_id = g.id AND m.left_at IS NULL) AS membres
      FROM public.groupes g
      LEFT JOIN public.groupe_creneaux gc ON gc.groupe_id = g.id AND gc.weekday = g.weekday AND gc.hour_local = g.hour_local
     WHERE g.ended_at IS NULL
  ), demandes AS MATERIALIZED (
    SELECT d.type_public AS type, premier.jour, premier.heure, premier.minute, d.fuseau_iana AS fuseau,
           app_private.duree_seance_minutes(NULL, d.type_public) AS duree
      FROM public.demandes_horaires_famille d
      CROSS JOIN LATERAL (
        SELECT u.j::integer AS jour, u.h::integer AS heure, coalesce(u.m, 0)::integer AS minute
          FROM ROWS FROM (pg_catalog.unnest(d.jours), pg_catalog.unnest(d.heures_locales), pg_catalog.unnest(d.minutes_locales)) AS u(j, h, m)
         ORDER BY u.j, u.h, coalesce(u.m, 0) LIMIT 1) premier
     WHERE d.etat = 'envoyee'
  ), cles AS MATERIALIZED (
    -- Une cle par horaire a la minute ; la duree de la seance est celle de ses classes (la plus longue), a defaut celle du public.
    SELECT k.type, k.jour, k.heure, k.minute, k.fuseau, pg_catalog.max(k.duree) AS duree
      FROM (SELECT type, jour, heure, minute, fuseau, duree FROM classes
            UNION ALL SELECT type, jour, heure, minute, fuseau, duree FROM demandes) k
     GROUP BY k.type, k.jour, k.heure, k.minute, k.fuseau
  ), enseignants AS MATERIALIZED (
    -- Les heures declarees d'un enseignant valide, une ligne par semaine de reference : les cases d'une heure qui se touchent
    -- ne font qu'une plage (une seance de 90 minutes tient sur deux cases consecutives).
    SELECT p.id, CASE p.gender WHEN 'male' THEN 'hommes' ELSE 'femmes' END AS genre, s.n AS sem, s.lundi,
           pg_catalog.range_agg(app_private.fenetre_hebdo_reference(wa.weekday::integer, wa.hour_local::integer, 0,
                                                                    wa.timezone_iana, s.lundi, 60)) AS plages
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id
      JOIN public.weekly_availability wa ON wa.profile_id = p.id
      CROSS JOIN semaines s
     WHERE p.role = 'teacher' AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND p.gender IS NOT NULL
       AND tp.deleted_at IS NULL AND tp.kyc_status = 'approved'
     GROUP BY p.id, p.gender, s.n, s.lundi
  ), occupes AS MATERIALIZED (
    -- Les creneaux deja pris d'un enseignant, a la minute et a la duree de chacun : classes actives (tous leurs creneaux) et cours
    -- individuels (comme le predicat d'affectation), fondus en une plage par enseignant et par semaine de reference.
    SELECT o.id, o.sem, pg_catalog.range_agg(o.fenetre) AS occ
      FROM (
        SELECT g.teacher_id AS id, s.n AS sem,
               app_private.fenetre_hebdo_reference(c.jour, c.heure, c.minute, g.timezone_iana, s.lundi, c.duree) AS fenetre
          FROM public.groupes g
          CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) c
          CROSS JOIN semaines s
         WHERE g.ended_at IS NULL AND g.teacher_id IS NOT NULL AND g.etat = 'active'
        UNION ALL
        SELECT tsa.teacher_id, s.n,
               app_private.fenetre_hebdo_reference(wa.weekday::integer, wa.hour_local::integer, 0, wa.timezone_iana, s.lundi,
                                                   (SELECT cfg.v_duree_individuelle FROM cfg))
          FROM public.teacher_student_assignments tsa
          JOIN public.weekly_availability wa ON wa.profile_id = tsa.student_id
          CROSS JOIN semaines s
         WHERE tsa.ended_at IS NULL
      ) o
     GROUP BY o.id, o.sem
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
               -- Libre : sur les QUATRE semaines de reference, ses heures declarees couvrent toute la fenetre [debut, debut + duree)
               -- de la seance, et sur AUCUNE un de ses creneaux pris (a la minute et a la duree de chacun) ne la croise. Comme avant :
               -- il fallait le meme instant UTC sur les quatre semaines pour etre libre (un horaire qui ne coincide qu'une moitie
               -- de l'annee, avant et apres un changement d'heure, ne compte pas), et une seule coincidence suffisait a occuper.
               (SELECT pg_catalog.count(*)::integer FROM (
                  SELECT e.id
                    FROM enseignants e
                    CROSS JOIN LATERAL (SELECT app_private.fenetre_hebdo_reference(k.jour, k.heure, k.minute, k.fuseau, e.lundi, k.duree) AS w) f
                    LEFT JOIN occupes o ON o.id = e.id AND o.sem = e.sem
                   WHERE e.genre = 'hommes'
                   GROUP BY e.id
                  HAVING pg_catalog.bool_and(e.plages @> f.w)
                     AND NOT pg_catalog.bool_or(coalesce(o.occ && f.w, false))) q) AS libres_h,
               (SELECT pg_catalog.count(*)::integer FROM (
                  SELECT e.id
                    FROM enseignants e
                    CROSS JOIN LATERAL (SELECT app_private.fenetre_hebdo_reference(k.jour, k.heure, k.minute, k.fuseau, e.lundi, k.duree) AS w) f
                    LEFT JOIN occupes o ON o.id = e.id AND o.sem = e.sem
                   WHERE e.genre = 'femmes'
                   GROUP BY e.id
                  HAVING pg_catalog.bool_and(e.plages @> f.w)
                     AND NOT pg_catalog.bool_or(coalesce(o.occ && f.w, false))) q) AS libres_f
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

-- ---------------------------------------------------------------------------
-- 4. Le pilotage de la direction, sur la meme source que la vue "par horaire"
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.pilotage_admin_page(p_page integer DEFAULT 1, p_taille integer DEFAULT 25, p_type text DEFAULT NULL::text, p_jour integer DEFAULT NULL::integer, p_heure integer DEFAULT NULL::integer, p_fuseau text DEFAULT NULL::text, p_signal text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'pilotage reserve a la direction active' USING ERRCODE = '42501';
  END IF;
  IF p_page IS NULL OR p_page < 1 OR p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 100
     OR (p_type IS NOT NULL AND p_type NOT IN ('enfant', 'adulte'))
     OR (p_jour IS NOT NULL AND p_jour NOT BETWEEN 1 AND 7)
     OR (p_heure IS NOT NULL AND p_heure NOT BETWEEN 0 AND 23)
     OR (p_signal IS NOT NULL AND p_signal NOT IN ('penurie', 'sous_minimum', 'attente_enseignant')) THEN
    RAISE EXCEPTION 'filtre de pilotage invalide' USING ERRCODE = '22023';
  END IF;

  -- HORAIRES-MINUTES-FIN : les lignes viennent de private.cl_par_horaire_minutes (une ligne par horaire A LA MINUTE), la meme
  -- source que la vue "par horaire" de lister_classes ; ici, les filtres, le tri et la page.
  RETURN (
    WITH signalees AS MATERIALIZED (
      SELECT x.*
        FROM private.cl_par_horaire_minutes() x
    ),
    autres_axes AS MATERIALIZED (
      SELECT s.* FROM signalees s
      WHERE (p_type IS NULL OR s.type = p_type)
        AND (p_jour IS NULL OR s.jour = p_jour)
        AND (p_heure IS NULL OR s.heure = p_heure)
        AND (p_fuseau IS NULL OR s.fuseau = p_fuseau)
    ),
    retenues AS MATERIALIZED (
      SELECT a.* FROM autres_axes a
      WHERE p_signal IS NULL
         OR (p_signal = 'penurie' AND a.penurie)
         OR (p_signal = 'sous_minimum' AND a.sous_minimum > 0)
         OR (p_signal = 'attente_enseignant' AND a.attente > 0)
    ),
    pagination AS (
      SELECT count(*)::integer AS total,
             least(p_page, greatest(1, ((count(*)::integer + p_taille - 1) / p_taille))) AS page
      FROM retenues
    ),
    page_lignes AS (
      SELECT r.*, pg_catalog.row_number() OVER (
               ORDER BY r.penurie DESC, r.manquants DESC, r.attente DESC, r.jour, r.heure, r.minute, r.id) AS rang
      FROM retenues r
      ORDER BY r.penurie DESC, r.manquants DESC, r.attente DESC, r.jour, r.heure, r.minute, r.id
      OFFSET ((SELECT page FROM pagination) - 1) * p_taille LIMIT p_taille
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'id', l.id, 'jour', l.jour, 'heure', l.heure, 'minute', l.minute, 'fuseau', l.fuseau,
                 'type', l.type, 'classes', l.classes, 'effectif', l.effectif,
                 'capacite', l.capacite, 'classes_sous_minimum', l.sous_minimum,
                 'classes_attente_enseignant', l.attente,
                 'demandes_en_attente', l.demandes,
                 'par_genre',
                   pg_catalog.jsonb_build_array(
                     pg_catalog.jsonb_build_object('genre', 'hommes', 'libres', l.libres_h, 'manquants', l.manquants_h),
                     pg_catalog.jsonb_build_object('genre', 'femmes', 'libres', l.libres_f, 'manquants', l.manquants_f))
                   || CASE WHEN l.besoin_i > 0 THEN pg_catalog.jsonb_build_array(
                        pg_catalog.jsonb_build_object('genre', 'indetermine', 'libres', 0, 'manquants', l.manquants_i))
                      ELSE '[]'::jsonb END)
               ORDER BY l.rang)
        FROM page_lignes l), '[]'::jsonb),
      'total', (SELECT total FROM pagination),
      'page', (SELECT page FROM pagination),
      'taille', p_taille,
      'resume', (
        SELECT pg_catalog.jsonb_build_object(
                 'classes', coalesce(sum(r.classes), 0),
                 'classes_attente_enseignant', coalesce(sum(r.attente), 0),
                 'classes_sous_minimum', coalesce(sum(r.sous_minimum), 0),
                 'demandes_en_attente', coalesce(sum(r.demandes), 0),
                 'enseignants_libres', coalesce(sum(r.libres_h + r.libres_f), 0),
                 'enseignants_manquants', coalesce(sum(r.manquants), 0))
        FROM retenues r),
      'compteurs', (
        SELECT pg_catalog.jsonb_build_object(
                 'penurie', count(*) FILTER (WHERE a.penurie),
                 'sous_minimum', count(*) FILTER (WHERE a.sous_minimum > 0),
                 'attente_enseignant', count(*) FILTER (WHERE a.attente > 0))
        FROM autres_axes a),
      'jours', coalesce((SELECT pg_catalog.jsonb_agg(DISTINCT s.jour ORDER BY s.jour) FROM signalees s), '[]'::jsonb),
      'heures', coalesce((SELECT pg_catalog.jsonb_agg(DISTINCT s.heure ORDER BY s.heure) FROM signalees s), '[]'::jsonb),
      'fuseaux', coalesce((SELECT pg_catalog.jsonb_agg(DISTINCT s.fuseau ORDER BY s.fuseau) FROM signalees s), '[]'::jsonb),
      'total_sans_filtre', (SELECT count(*) FROM signalees)
    )
  );
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. a 7. Les lecteurs, retouches par remplacement exact de passages (la migration s'arrete si un passage n'est pas trouve le
--    nombre de fois attendu ; rejouable : un passage deja remplace est reconnu et laisse tel quel).
-- ---------------------------------------------------------------------------
CREATE FUNCTION pg_temp.remplacer(p_f pg_catalog.regprocedure, p_avant text, p_apres text, p_n integer)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_avant, ''))) / pg_catalog.length(p_avant);
  IF v_n = 0 AND pg_catalog.strpos(v_def, p_apres) > 0 THEN
    RETURN;
  END IF;
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES-FIN : % : passage trouve % fois au lieu de %, migration a revoir : %',
      p_f, v_n, p_n, pg_catalog.left(p_avant, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_avant, p_apres);
END;
$function$;

-- 6. Les creneaux d'une meme classe, a la minute. Les deux lignes d'un meme (jour, heure) sont le meme creneau (cle unique) :
--    pendant une ecriture en deux temps l'ancre et son creneau peuvent porter deux minutes, elles ne se comparent pas entre elles.
SELECT pg_temp.remplacer('app_private.verifier_horaire_contre_seances_planifiees(uuid)',
  $a$    WITH c AS (SELECT * FROM app_private.creneaux_de_classe(p_groupe_id))
    SELECT 1
    FROM c a
    JOIN c b ON (a.jour, a.heure) < (b.jour, b.heure)
    WHERE app_private.creneaux_recurrents_se_chevauchent_durees(
            a.jour, a.heure, v_g.timezone_iana, a.duree,
            b.jour, b.heure, v_g.timezone_iana, b.duree)$a$,
  $b$    WITH c AS (SELECT * FROM app_private.creneaux_de_classe_minutes(p_groupe_id))
    SELECT 1
    FROM c a
    JOIN c b ON (a.jour, a.heure) < (b.jour, b.heure)
    WHERE app_private.creneaux_recurrents_se_chevauchent_durees_minutes(
            a.jour, a.heure, a.minute, v_g.timezone_iana, a.duree,
            b.jour, b.heure, b.minute, v_g.timezone_iana, b.duree)$b$, 1);

-- 5a. enseignants_pour_classe : les creneaux pris (avec leur minute) et le recouvrement a la minute.
SELECT pg_temp.remplacer('public.enseignants_pour_classe(uuid)',
  $a$             'timezone_iana', busy.timezone_iana
           ) ORDER BY busy.weekday, busy.hour_local), '[]'::jsonb)$a$,
  $b$             'timezone_iana', busy.timezone_iana
           ) || CASE WHEN busy.minute_local <> 0 THEN pg_catalog.jsonb_build_object('minute_local', busy.minute_local)
                     ELSE '{}'::pg_catalog.jsonb END
           ORDER BY busy.weekday, busy.hour_local, busy.minute_local), '[]'::jsonb)$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_classe(uuid)',
  $a$      SELECT DISTINCT slots.weekday, slots.hour_local, g.timezone_iana
      FROM public.groupes g
      CROSS JOIN LATERAL (
        SELECT g.weekday, g.hour_local
        UNION
        SELECT gc.weekday, gc.hour_local
        FROM public.groupe_creneaux gc WHERE gc.groupe_id = g.id
      ) slots
      WHERE g.teacher_id = v_teacher.id
        AND g.ended_at IS NULL AND g.etat = 'active'
      UNION
      SELECT wa.weekday, wa.hour_local, wa.timezone_iana$a$,
  $b$      SELECT DISTINCT slots.jour AS weekday, slots.heure AS hour_local, slots.minute AS minute_local, g.timezone_iana
      FROM public.groupes g
      CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) slots
      WHERE g.teacher_id = v_teacher.id
        AND g.ended_at IS NULL AND g.etat = 'active'
      UNION
      SELECT wa.weekday::integer, wa.hour_local::integer, 0, wa.timezone_iana$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_classe(uuid)',
  $a$        CROSS JOIN LATERAL app_private.creneaux_de_classe(g.id) slots
        WHERE g.teacher_id = v_teacher.id
          AND g.ended_at IS NULL AND g.etat = 'active'
          AND app_private.creneaux_recurrents_se_chevauchent_durees(
            wa.weekday, wa.hour_local, wa.timezone_iana, v_duree,
            slots.jour, slots.heure, g.timezone_iana, slots.duree
          )$a$,
  $b$        CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) slots
        WHERE g.teacher_id = v_teacher.id
          AND g.ended_at IS NULL AND g.etat = 'active'
          AND app_private.creneaux_recurrents_se_chevauchent_durees_minutes(
            wa.weekday, wa.hour_local, 0, wa.timezone_iana, v_duree,
            slots.jour, slots.heure, slots.minute, g.timezone_iana, slots.duree
          )$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_classe(uuid)',
  $a$          AND app_private.creneaux_recurrents_se_chevauchent_durees(
            wa.weekday, wa.hour_local, wa.timezone_iana, v_duree,
            busy.weekday, busy.hour_local, busy.timezone_iana, v_duree_individuelle
          )$a$,
  $b$          AND app_private.creneaux_recurrents_se_chevauchent_durees_minutes(
            wa.weekday, wa.hour_local, 0, wa.timezone_iana, v_duree,
            busy.weekday, busy.hour_local, 0, busy.timezone_iana, v_duree_individuelle
          )$b$, 1);

-- 5b. enseignants_pour_public : la meme chose, sur les series d'instants (une par creneau DISTINCT, minute comprise).
SELECT pg_temp.remplacer('public.enseignants_pour_public(text)',
  $a$    SELECT g.teacher_id AS enseignant, g.timezone_iana AS fuseau, s.jour, s.heure, s.duree
    FROM public.groupes g
    CROSS JOIN LATERAL app_private.creneaux_de_classe(g.id) s$a$,
  $b$    SELECT g.teacher_id AS enseignant, g.timezone_iana AS fuseau, s.jour, s.heure, s.minute, s.duree
    FROM public.groupes g
    CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) s$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_public(text)',
  $a$    SELECT x.jour, x.heure, x.fuseau,
           ARRAY(SELECT public.instant_creneau(x.jour, x.heure, x.fuseau, n)
                   FROM pg_catalog.generate_series(0, 51) AS n ORDER BY n) AS instants
    FROM (SELECT d.weekday::integer, d.hour_local::integer, d.timezone_iana FROM dispos d
          UNION SELECT c.jour, c.heure, c.fuseau FROM classes c
          UNION SELECT o.weekday::integer, o.hour_local::integer, o.timezone_iana FROM occupes o
         ) AS x(jour, heure, fuseau)$a$,
  $b$    SELECT x.jour, x.heure, x.minute, x.fuseau,
           ARRAY(SELECT private.hmc_instant(x.jour, x.heure, x.minute, x.fuseau, n, pg_catalog.now())
                   FROM pg_catalog.generate_series(0, 51) AS n ORDER BY n) AS instants
    FROM (SELECT d.weekday::integer, d.hour_local::integer, 0, d.timezone_iana FROM dispos d
          UNION SELECT c.jour, c.heure, c.minute, c.fuseau FROM classes c
          UNION SELECT o.weekday::integer, o.hour_local::integer, 0, o.timezone_iana FROM occupes o
         ) AS x(jour, heure, minute, fuseau)$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_public(text)',
  $a$JOIN series sa ON sa.jour = wa.weekday AND sa.heure = wa.hour_local AND sa.fuseau = wa.timezone_iana$a$,
  $b$JOIN series sa ON sa.jour = wa.weekday AND sa.heure = wa.hour_local AND sa.minute = 0 AND sa.fuseau = wa.timezone_iana$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_public(text)',
  $a$JOIN series sc ON sc.jour = c.jour AND sc.heure = c.heure AND sc.fuseau = c.fuseau$a$,
  $b$JOIN series sc ON sc.jour = c.jour AND sc.heure = c.heure AND sc.minute = c.minute AND sc.fuseau = c.fuseau$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_public(text)',
  $a$JOIN series so ON so.jour = o.weekday AND so.heure = o.hour_local AND so.fuseau = o.timezone_iana$a$,
  $b$JOIN series so ON so.jour = o.weekday AND so.heure = o.hour_local AND so.minute = 0 AND so.fuseau = o.timezone_iana$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_public(text)',
  $a$                    'weekday', b.weekday, 'hour_local', b.hour_local, 'timezone_iana', b.timezone_iana)
                  ORDER BY b.weekday, b.hour_local, b.timezone_iana)$a$,
  $b$                    'weekday', b.weekday, 'hour_local', b.hour_local, 'timezone_iana', b.timezone_iana)
                  || CASE WHEN b.minute_local <> 0 THEN pg_catalog.jsonb_build_object('minute_local', b.minute_local)
                          ELSE '{}'::pg_catalog.jsonb END
                  ORDER BY b.weekday, b.hour_local, b.minute_local, b.timezone_iana)$b$, 1);
SELECT pg_temp.remplacer('public.enseignants_pour_public(text)',
  $a$             SELECT DISTINCT s.weekday, s.hour_local, g.timezone_iana
             FROM public.groupes g
             CROSS JOIN LATERAL (
               SELECT g.weekday, g.hour_local
               UNION SELECT gc.weekday, gc.hour_local FROM public.groupe_creneaux gc WHERE gc.groupe_id = g.id
             ) s$a$,
  $b$             SELECT DISTINCT s.jour AS weekday, s.heure AS hour_local, s.minute AS minute_local, g.timezone_iana
             FROM public.groupes g
             CROSS JOIN LATERAL app_private.creneaux_de_classe_minutes(g.id) s$b$, 1);

-- 7. La minute dans la fiche de l'eleve (direction) et dans l'export des donnees personnelles.
SELECT pg_temp.remplacer('public.fiche_eleve_direction(uuid)',
  $a$'jour', k.weekday, 'heure', k.hour_local, 'duree', k.duree_minutes)$a$,
  $b$'jour', k.weekday, 'heure', k.hour_local, 'duree', k.duree_minutes)
                 || CASE WHEN k.minute_local <> 0 THEN pg_catalog.jsonb_build_object('minute', k.minute_local)
                         ELSE '{}'::pg_catalog.jsonb END$b$, 1);
SELECT pg_temp.remplacer('public.fiche_eleve_direction(uuid)',
  $a$'jour', g.weekday, 'heure', g.hour_local, 'duree', NULL)))$a$,
  $b$'jour', g.weekday, 'heure', g.hour_local, 'duree', NULL)
               || CASE WHEN g.minute_local <> 0 THEN pg_catalog.jsonb_build_object('minute', g.minute_local)
                       ELSE '{}'::pg_catalog.jsonb END))$b$, 1);
SELECT pg_temp.remplacer('public.mes_donnees_export()',
  $a$'jour', g.weekday, 'heure_locale', g.hour_local, 'fuseau', g.timezone_iana,$a$,
  $b$'jour', g.weekday, 'heure_locale', g.hour_local, 'minute_locale', g.minute_local, 'fuseau', g.timezone_iana,$b$, 1);
SELECT pg_temp.remplacer('public.mes_donnees_export()',
  $a$'public', g.type_public, 'jour', g.weekday, 'heure_locale', g.hour_local,$a$,
  $b$'public', g.type_public, 'jour', g.weekday, 'heure_locale', g.hour_local, 'minute_locale', g.minute_local,$b$, 1);

-- ---------------------------------------------------------------------------
-- Droits des nouvelles aides (aucune n'est ouverte a un client), empreintes F86 des fonctions retouchees
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_sig text;
  v_role text;
BEGIN
  FOREACH v_sig IN ARRAY ARRAY[
    'app_private.fenetre_hebdo_reference(integer,integer,integer,text,date,integer)',
    'app_private.creneaux_recurrents_se_chevauchent_durees_minutes(integer,integer,integer,text,integer,integer,integer,integer,text,integer)'] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_sig);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_sig);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_sig, v_role);
      END IF;
    END LOOP;
  END LOOP;
  COMMENT ON FUNCTION app_private.fenetre_hebdo_reference(integer,integer,integer,text,date,integer) IS
    'HORAIRES-MINUTES-FIN: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; date=2026-12-11. La fenetre [debut, debut + duree) d''un creneau hebdomadaire a la minute, sur une semaine de reference du pilotage.';
  COMMENT ON FUNCTION app_private.creneaux_recurrents_se_chevauchent_durees_minutes(integer,integer,integer,text,integer,integer,integer,integer,text,integer) IS
    'HORAIRES-MINUTES-FIN: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; date=2026-12-11. Le recouvrement de deux creneaux hebdomadaires a la minute.';
  COMMENT ON FUNCTION private.cl_par_horaire_minutes() IS
    'HORAIRES-MINUTES-FIN: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; date=2026-12-11. Pilotage par horaire a la minute : enseignants libres = heures declarees couvrant toute la fenetre de la seance, sans creneau pris qui la croise.';
END
$droits$;

DO $empreintes$
DECLARE
  f pg_catalog.regprocedure;
  v_com text;
BEGIN
  FOREACH f IN ARRAY ARRAY[
    'public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)'::pg_catalog.regprocedure,
    'public.enseignants_pour_classe(uuid)'::pg_catalog.regprocedure,
    'public.enseignants_pour_public(text)'::pg_catalog.regprocedure,
    'public.fiche_eleve_direction(uuid)'::pg_catalog.regprocedure,
    'public.mes_donnees_export()'::pg_catalog.regprocedure,
    'app_private.verifier_horaire_contre_seances_planifiees(uuid)'::pg_catalog.regprocedure] LOOP
    v_com := pg_catalog.obj_description(f, 'pg_proc');
    IF v_com ~ 'md5_functiondef=[0-9A-Za-z_]+' THEN
      EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', f,
        pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
          'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f))));
    END IF;
  END LOOP;
END
$empreintes$;

DO $postflight$
DECLARE
  v_sig text;
BEGIN
  FOREACH v_sig IN ARRAY ARRAY[
    'app_private.fenetre_hebdo_reference(integer,integer,integer,text,date,integer)',
    'app_private.creneaux_recurrents_se_chevauchent_durees_minutes(integer,integer,integer,text,integer,integer,integer,integer,text,integer)',
    'private.cl_par_horaire_minutes()'] LOOP
    IF pg_catalog.to_regprocedure(v_sig) IS NULL THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES-FIN : % est absente', v_sig;
    END IF;
    IF pg_catalog.has_function_privilege('anon', pg_catalog.to_regprocedure(v_sig), 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', pg_catalog.to_regprocedure(v_sig), 'EXECUTE') THEN
      RAISE EXCEPTION 'HORAIRES-MINUTES-FIN : un client ne doit pas pouvoir executer %', v_sig;
    END IF;
  END LOOP;
  IF NOT coalesce((SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
                     FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure('public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)')), false)
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.pilotage_admin_page(integer,integer,text,integer,integer,text,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'HORAIRES-MINUTES-FIN : pilotage_admin_page doit rester SECURITY DEFINER, search_path vide, ouverte a authenticated seul';
  END IF;
END
$postflight$;
