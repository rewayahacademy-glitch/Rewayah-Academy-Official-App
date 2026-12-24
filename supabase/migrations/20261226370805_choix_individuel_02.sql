DO $m$ DECLARE t text := $charge$
-- Le pilotage des horaires de classe ne compte pas une demande individuelle.
CREATE OR REPLACE FUNCTION private.cl_par_horaire_minutes()
 RETURNS TABLE(id text, type text, jour integer, heure integer, minute integer, fuseau text, classes integer, effectif integer, capacite integer, sous_minimum integer, attente integer, demandes integer, libres_h integer, libres_f integer, manquants_h integer, manquants_f integer, manquants_i integer, besoin_i integer, manquants integer, penurie boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  WITH cfg AS (
    SELECT public.app_config_int('groupe.minimum_lancement', 4) AS v_minimum,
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
     WHERE d.etat = 'envoyee' AND d.format = 'classe'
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
$charge$; BEGIN IF pg_catalog.md5(t) <> 'f185547100655372aa3cc2ac4b8ffd8b' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.cl_par_horaire()')) IS DISTINCT FROM 'd7532f0e68b2c5b0df992803dbf852bf' THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.cl_par_horaire_minutes()')) = '71dff96267bc68743673a4f5a0ffcda3' THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
