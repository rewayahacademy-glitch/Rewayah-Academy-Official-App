-- GESTION-CLASSES CL-S2 LECTURES (1/4) : la phase et les signaux d'une classe (ETUDE-DOMAINE §2.1 et §2.2).
-- LECTURES SEULEMENT : fonctions privees STABLE, aucune ecriture, aucune donnee touchee, aucune retouche d'une fonction
-- existante. Une seule verite, `private.cl_etat`, lue en bloc par les listes et le dossier ; `private.cl_phase` et
-- `private.cl_signaux` en sont les deux entrees d'une classe.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--  1. « Sans enseignant depuis n jours » : aucune date d'affectation n'est gardee (l'historique des titulaires n'existe pas,
--     etude §2.5) ; n = jours depuis la creation de la classe tant qu'elle est sans enseignant.
--  2. « Horaire ne convient pas » : la table `matching_requests` (kind `horaire_insatisfait`, statut `pending`) vise un
--     eleve, pas une classe ; le signal compte les demandes en attente d'eleves qui sont dans la classe aujourd'hui.
--  3. « Enseignant absent aujourd'hui, remplacement non pourvu » : une seance du jour (fuseau de la classe) en etat
--     `teacher_absent` sans evenement `remplacement_pris`. Le statut `teacher_absent` est pose par le serveur de salle ;
--     avant lui, une absence deja declaree se lit dans le compteur des remplacements, pas ici.
--  4. Signaux d'information (jamais « a surveiller ») : pleine, places_libres, premier_eleve_fixera_genre.
--  5. Jamais dans un signal de classe : l'argent d'une famille, un motif d'absence, un signalement sur un enfant, une note
--     interne (MOTEURS.md §1.5).
-- Sans BEGIN ni COMMIT de premier niveau. Fonctions privees : aucun EXECUTE pour les roles de l'API.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.enseignant_recrute(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.jour_ferme_pour_classe(date,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.moteur_reglage(text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('app_private.classes_numerotees()') IS NULL
     OR pg_catalog.to_regprocedure('public.app_config_int(text,integer)') IS NULL
     OR pg_catalog.to_regprocedure('private.exiger_capacite(text)') IS NULL
     OR pg_catalog.to_regclass('public.seances_reportees') IS NULL
     OR pg_catalog.to_regclass('public.matching_requests') IS NULL
     OR pg_catalog.to_regclass('public.eleve_etape_en_cours') IS NULL THEN
    RAISE EXCEPTION 'CL-S2 : une dependance manque (CL-S1 d''abord : 20261210198500_cl_s1_correctifs.sql)';
  END IF;
  IF pg_catalog.to_regprocedure('private.cl_etat(date,uuid[])') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-S2 : phase et signaux deja installes';
  END IF;
END
$preflight$;

-- L'etat de une ou de toutes les classes : phase, signaux, mesures. Une seule requete d'ensemble (aucune requete par
-- ligne), `p_classes` restreint a ces classes.
CREATE FUNCTION private.cl_etat(p_jour date, p_classes uuid[] DEFAULT NULL)
RETURNS TABLE (
  id uuid, libelle text, numero integer, type_public text, genre_public text, mixte boolean,
  langue_code text, niveau text, programme_niveau_id uuid, etat text, teacher_id uuid, capacite integer,
  effectif integer, created_at timestamptz, ended_at timestamptz, end_reason text, timezone_iana text,
  phase text, signaux text[], a_surveiller boolean,
  n_reprogrammer integer, n_choix integer, n_horaire integer, n_sans_etape integer, jours_sans_enseignant integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  WITH cfg AS (
    SELECT public.app_config_int('groupe.minimum_lancement', 3) AS minimum,
           coalesce((private.moteur_reglage('classes.mixite_enfants', 'false'::jsonb) #>> '{}')::boolean, false) AS mixite
  ), g AS (
    SELECT x.id, x.libelle, cn.numero, x.type_public, x.genre_public, x.mixte, x.langue_code, x.niveau,
           x.programme_niveau_id, x.etat, x.teacher_id, x.seuil_max::integer AS capacite, x.created_at, x.ended_at,
           x.end_reason, x.timezone_iana
      FROM public.groupes x
      LEFT JOIN app_private.classes_numerotees() cn ON cn.groupe_id = x.id
     WHERE p_classes IS NULL OR x.id = ANY (p_classes)
  ), m AS (
    SELECT gm.groupe_id, pg_catalog.count(*)::integer AS eff,
           (pg_catalog.count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM public.eleve_etape_en_cours ee
                                                           WHERE ee.student_id = gm.student_id)))::integer AS sans_etape
      FROM public.groupe_membres gm
     WHERE gm.left_at IS NULL AND gm.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY gm.groupe_id
  ), s AS (
    SELECT se.groupe_id,
           pg_catalog.bool_or(se.status = 'ended') AS tenue,
           pg_catalog.bool_or(se.status = 'teacher_absent'
                              AND (se.started_at AT TIME ZONE g1.timezone_iana)::date = p_jour
                              AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r
                                               WHERE r.session_id = se.id AND r.evenement = 'remplacement_pris')) AS absent_auj
      FROM public.sessions se
      JOIN g g1 ON g1.id = se.groupe_id
     WHERE se.deleted_at IS NULL
     GROUP BY se.groupe_id
  ), r AS (
    SELECT sr.groupe_id, pg_catalog.count(*)::integer AS n
      FROM public.seances_reportees sr
     WHERE sr.seance_nouvelle_id IS NULL AND sr.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY sr.groupe_id
  ), d AS (
    SELECT dh.groupe_souhaite_id AS groupe_id, pg_catalog.count(DISTINCT dh.eleve_id)::integer AS n
      FROM public.demandes_horaires_famille dh
     WHERE dh.etat = 'envoyee' AND dh.groupe_souhaite_id IN (SELECT g0.id FROM g g0)
     GROUP BY dh.groupe_souhaite_id
  ), h AS (
    SELECT gm.groupe_id, pg_catalog.count(DISTINCT mr.id)::integer AS n
      FROM public.matching_requests mr
      JOIN public.groupe_membres gm ON gm.student_id = mr.subject_profile_id AND gm.left_at IS NULL
     WHERE mr.kind = 'horaire_insatisfait' AND mr.status = 'pending' AND gm.groupe_id IN (SELECT g0.id FROM g g0)
     GROUP BY gm.groupe_id
  ), b AS (
    SELECT g.*, coalesce(m.eff, 0) AS eff, coalesce(m.sans_etape, 0) AS sans_etape,
           coalesce(s.tenue, false) AS tenue, coalesce(s.absent_auj, false) AS absent_auj,
           coalesce(r.n, 0) AS n_rep, coalesce(d.n, 0) AS n_cho, coalesce(h.n, 0) AS n_hor,
           CASE WHEN g.ended_at IS NOT NULL THEN 'fermee'
                WHEN private.jour_ferme_pour_classe(p_jour, g.id) THEN 'en_pause'
                WHEN g.etat = 'en_attente_enseignant' OR g.teacher_id IS NULL THEN 'sans_enseignant'
                WHEN NOT coalesce(s.tenue, false) THEN 'pas_encore_commencee'
                ELSE 'active' END AS ph,
           (g.genre_public IS NULL OR (g.genre_public = 'indetermine' AND NOT g.mixte)) AS genre_non_regle
      FROM g
      LEFT JOIN m ON m.groupe_id = g.id
      LEFT JOIN s ON s.groupe_id = g.id
      LEFT JOIN r ON r.groupe_id = g.id
      LEFT JOIN d ON d.groupe_id = g.id
      LEFT JOIN h ON h.groupe_id = g.id
  ), c AS (
    SELECT b.*,
           CASE WHEN b.ph = 'fermee' THEN '{}'::text[]
                ELSE (SELECT coalesce(pg_catalog.array_agg(v.code ORDER BY v.o), '{}'::text[])
                        FROM (VALUES
                          (1,  'pleine',                   b.capacite > 0 AND b.eff >= b.capacite),
                          (2,  'places_libres',            b.eff < b.capacite),
                          (3,  'vide',                     b.eff = 0),
                          (4,  'sous_minimum',             b.eff < (SELECT cfg.minimum FROM cfg)),
                          (5,  'sans_enseignant',          b.ph = 'sans_enseignant'),
                          (6,  'enseignant_absent_aujourdhui', b.absent_auj),
                          (7,  'seances_a_reprogrammer',   b.n_rep > 0),
                          (8,  'genre_a_regler',           b.eff > 0 AND b.genre_non_regle),
                          (9,  'premier_eleve_fixera_genre', b.eff = 0 AND b.genre_non_regle),
                          (10, 'mixte_enfants_ferme',      b.mixte AND b.type_public = 'enfant'
                                                           AND NOT (SELECT cfg.mixite FROM cfg)),
                          (11, 'langue_a_poser',           b.langue_code IS NULL),
                          (12, 'etape_a_poser',            b.programme_niveau_id IS NULL),
                          (13, 'eleves_sans_etape',        b.sans_etape > 0),
                          (14, 'choix_familles_attente',   b.n_cho > 0),
                          (15, 'horaire_ne_convient_pas',  b.n_hor > 0),
                          (16, 'enseignant_non_recrute',   b.teacher_id IS NOT NULL
                                                           AND NOT private.enseignant_recrute(b.teacher_id))
                        ) v(o, code, actif)
                       WHERE v.actif) END AS sg
      FROM b
  )
  SELECT c.id, c.libelle, c.numero, c.type_public, c.genre_public, c.mixte, c.langue_code, c.niveau,
         c.programme_niveau_id, c.etat, c.teacher_id, c.capacite, c.eff, c.created_at, c.ended_at, c.end_reason,
         c.timezone_iana, c.ph, c.sg,
         coalesce((SELECT pg_catalog.bool_or(x NOT IN ('pleine', 'places_libres', 'premier_eleve_fixera_genre'))
                     FROM pg_catalog.unnest(c.sg) x), false),
         c.n_rep, c.n_cho, c.n_hor, c.sans_etape,
         CASE WHEN c.ph = 'sans_enseignant'
              THEN greatest(0, p_jour - (c.created_at AT TIME ZONE 'UTC')::date) END
    FROM c;
$f$;

-- La phase d'une classe (une seule valeur) : fermee, en_pause, sans_enseignant, pas_encore_commencee, active.
-- Priorite : Fermee, En pause, Sans enseignant, Pas encore commencee, Active (ETUDE §2.1).
CREATE FUNCTION private.cl_phase(p_classe uuid, p_jour date)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT e.phase FROM private.cl_etat(p_jour, ARRAY[p_classe]) e;
$f$;

-- Les signaux d'une classe : plusieurs a la fois, liste fermee, vide pour une classe fermee.
CREATE FUNCTION private.cl_signaux(p_classe uuid, p_jour date)
RETURNS text[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT e.signaux FROM private.cl_etat(p_jour, ARRAY[p_classe]) e;
$f$;

REVOKE ALL ON FUNCTION private.cl_etat(date, uuid[]) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.cl_phase(uuid, date) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.cl_signaux(uuid, date) FROM PUBLIC, anon, authenticated;

DO $postflight$
DECLARE
  s text;
  v_oid pg_catalog.regprocedure;
BEGIN
  FOREACH s IN ARRAY ARRAY['private.cl_etat(date,uuid[])', 'private.cl_phase(uuid,date)', 'private.cl_signaux(uuid,date)'] LOOP
    v_oid := s::pg_catalog.regprocedure;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'CL-S2 : % n''est pas SECURITY DEFINER, proprietaire postgres, search_path vide', s;
    END IF;
    IF pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'CL-S2 : % est ouverte a un role de l''API', s;
    END IF;
  END LOOP;
END
$postflight$;
