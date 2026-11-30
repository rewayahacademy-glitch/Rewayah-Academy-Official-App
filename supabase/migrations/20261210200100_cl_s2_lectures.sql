-- GESTION-CLASSES CL-S2 LECTURES (2/4) : `lister_classes` (liste a curseur, recherche, filtres, vues, vue « par horaire »)
-- et `dossier_classe` (une seule lecture pour le dossier d'une classe). LECTURES SEULEMENT (STABLE), `classes.voir`.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--  1. Les noms des eleves ne sont rendus qu'a qui a `eleves.voir` (sinon `null`, identifiants et photo seulement) ; la liste
--     des classes n'exige que `classes.voir`. C'est un choix du lot, a defaire en une ligne si le pilote veut autre chose.
--  2. « Heure chez la personne qui regarde » et « heure de La Mecque » : le serveur rend l'heure de la classe et son fuseau
--     IANA ; la conversion (saisons comprises) est faite par l'ecran.
--  3. La vue `par_horaire` reprend sans changement la logique de `pilotage_admin_page` (corps installe relu en production
--     le 30/11/2026) ; la capacite d'enseignants libres lit toujours `kyc_status = 'approved'` et les disponibilites
--     declarees, SANS la phase de recrutement (private.enseignant_recrute). Ecart connu, a corriger dans un lot a part.
--  4. Presence d'un eleve a une seance : la decision de la direction (`session_presence_override`) si elle existe, sinon
--     `presente` si un evenement `joined` existe, sinon `absente`. `public.etat_presence` n'est pas appelee : elle refuse
--     tout role autre que admin et controller, donc un collaborateur de la direction.
--  5. Le journal du dossier est borne (20 gestes, 20 mouvements, 10 remplacements) ; la suite se lit par `journal_gestes`.
-- Sans BEGIN ni COMMIT de premier niveau. Fonctions privees : aucun EXECUTE pour les roles de l'API.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.cl_etat(date,uuid[])') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_curseur_lire(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_curseur_coder(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_journal_json(bigint,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_marque_famille(uuid,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_phase(uuid,date)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_signaux(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.photo_eleve_cle(text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.cand_normaliser(text)') IS NULL
     OR pg_catalog.to_regprocedure('app_private.duree_seance_minutes(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('app_private.instant_hebdo_utc(integer,integer,text)') IS NULL
     OR pg_catalog.to_regprocedure('app_private.instants_se_croisent(text,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.agent_identite_masquee()') IS NULL
     OR pg_catalog.to_regclass('public.classe_mouvements') IS NULL
     OR pg_catalog.to_regclass('public.remplacements_seance') IS NULL THEN
    RAISE EXCEPTION 'CL-S2 : une dependance manque (20261210200000 d''abord, puis le socle et CL-S1)';
  END IF;
  IF pg_catalog.to_regprocedure('public.lister_classes(text,text,jsonb,text,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-S2 : lectures deja installees';
  END IF;
END
$preflight$;

-- Les creneaux hebdomadaires de plusieurs classes, en une requete : [{jour, heure, duree}] par classe, dans le fuseau de
-- la classe (meme union que le moteur : l'ancre de la classe et ses creneaux).
CREATE FUNCTION private.cl_creneaux_de(p_ids uuid[])
RETURNS TABLE (groupe_id uuid, creneaux jsonb)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT g.id,
         pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'jour', a.jour, 'heure', a.heure,
           'duree', coalesce(gc.duree_minutes::integer, app_private.duree_seance_minutes(g.offre_id, g.type_public)))
           ORDER BY a.jour, a.heure)
    FROM public.groupes g
    CROSS JOIN LATERAL (
      SELECT g.weekday::integer AS jour, g.hour_local::integer AS heure
      UNION
      SELECT c.weekday::integer, c.hour_local::integer FROM public.groupe_creneaux c WHERE c.groupe_id = g.id) a
    LEFT JOIN public.groupe_creneaux gc ON gc.groupe_id = g.id AND gc.weekday = a.jour AND gc.hour_local = a.heure
   WHERE g.id = ANY (p_ids)
   GROUP BY g.id;
$f$;

-- La ligne d'une classe, telle que la liste et le dossier la lisent : une seule forme.
CREATE FUNCTION private.cl_lignes_json(p_ids uuid[], p_jour date, p_masque boolean)
RETURNS TABLE (id uuid, ligne jsonb)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  SELECT e.id,
         pg_catalog.jsonb_build_object(
           'id', e.id, 'libelle', e.libelle, 'numero', e.numero,
           'phase', e.phase, 'signaux', pg_catalog.to_jsonb(e.signaux), 'aSurveiller', e.a_surveiller,
           'type', e.type_public,
           'genre', CASE WHEN e.mixte THEN 'mixte' ELSE coalesce(e.genre_public, 'indetermine') END,
           'mixte', e.mixte,
           'langue', CASE WHEN e.langue_code IS NULL THEN NULL
                          ELSE pg_catalog.jsonb_build_object('code', e.langue_code,
                                 'nom', (SELECT l.nom_humain FROM public.langues_cours l WHERE l.code = e.langue_code)) END,
           'niveau', e.niveau,
           'etape', CASE WHEN e.programme_niveau_id IS NULL THEN NULL
                         ELSE pg_catalog.jsonb_build_object('id', e.programme_niveau_id,
                                'nom', (SELECT n.nom_humain FROM public.programme_niveaux n WHERE n.id = e.programme_niveau_id)) END,
           'effectif', e.effectif, 'capacite', e.capacite, 'places', greatest(e.capacite - e.effectif, 0),
           'fuseau', e.timezone_iana,
           'creneaux', coalesce(cr.creneaux, '[]'::jsonb),
           'enseignant', CASE WHEN e.teacher_id IS NULL THEN NULL
                              ELSE pg_catalog.jsonb_build_object(
                                'id', e.teacher_id,
                                'prenom', CASE WHEN p_masque THEN NULL ELSE t.first_name END,
                                'nom', CASE WHEN p_masque THEN NULL ELSE t.last_name END,
                                'titre', tp.titre,
                                'photo', tp.photo_storage_key IS NOT NULL) END,
           'mesures', pg_catalog.jsonb_build_object(
                        'seancesAReprogrammer', e.n_reprogrammer, 'choixFamilles', e.n_choix,
                        'horaireNeConvientPas', e.n_horaire, 'elevesSansEtape', e.n_sans_etape,
                        'joursSansEnseignant', e.jours_sans_enseignant),
           'creeLe', e.created_at, 'finLe', e.ended_at, 'motifFin', e.end_reason)
    FROM private.cl_etat(p_jour, p_ids) e
    LEFT JOIN private.cl_creneaux_de(p_ids) cr ON cr.groupe_id = e.id
    LEFT JOIN public.profiles t ON t.id = e.teacher_id
    LEFT JOIN public.teacher_profiles tp ON tp.profile_id = e.teacher_id;
$f$;

-- La vue « par horaire » : la logique de `pilotage_admin_page`, sans pagination ni filtre (relue en production le
-- 30/11/2026). Une ligne par (public, jour, heure, fuseau) qui porte une classe ou une demande.
CREATE FUNCTION private.cl_par_horaire()
RETURNS TABLE (
  id text, type text, jour integer, heure integer, fuseau text, classes integer, effectif integer, capacite integer,
  sous_minimum integer, attente integer, demandes integer, libres_h integer, libres_f integer,
  manquants_h integer, manquants_f integer, manquants_i integer, besoin_i integer, manquants integer, penurie boolean)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $f$
  WITH cfg AS (
    SELECT public.app_config_int('groupe.minimum_lancement', 3) AS v_minimum,
           greatest(1, public.app_config_int('groupe.capacite_enfant', 5)) AS v_cap_enfant,
           greatest(1, public.app_config_int('groupe.capacite_adulte', 6)) AS v_cap_adulte
  ), classes AS MATERIALIZED (
    SELECT g.type_public AS type, g.weekday::integer AS jour, g.hour_local::integer AS heure,
           g.timezone_iana AS fuseau, coalesce(g.genre_public, 'indetermine') AS genre,
           g.seuil_max::integer AS capacite, g.teacher_id,
           (SELECT pg_catalog.count(*)::integer FROM public.groupe_membres m
             WHERE m.groupe_id = g.id AND m.left_at IS NULL) AS membres
      FROM public.groupes g
     WHERE g.ended_at IS NULL
  ), demandes AS MATERIALIZED (
    SELECT d.type_public AS type, premier.jour, premier.heure, d.fuseau_iana AS fuseau
      FROM public.demandes_horaires_famille d
      CROSS JOIN LATERAL (
        SELECT u.j::integer AS jour, u.h::integer AS heure
          FROM ROWS FROM (pg_catalog.unnest(d.jours), pg_catalog.unnest(d.heures_locales)) AS u(j, h)
         ORDER BY u.j, u.h LIMIT 1) premier
     WHERE d.etat = 'envoyee'
  ), cles AS MATERIALIZED (
    SELECT k.*, app_private.instant_hebdo_utc(k.jour, k.heure, k.fuseau) AS instant
      FROM (SELECT type, jour, heure, fuseau FROM classes
            UNION SELECT type, jour, heure, fuseau FROM demandes) k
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
        SELECT k.type, k.jour, k.heure, k.fuseau,
               CASE k.type WHEN 'enfant' THEN (SELECT cfg.v_cap_enfant FROM cfg) ELSE (SELECT cfg.v_cap_adulte FROM cfg) END AS cap_type,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau)) AS classes,
               (SELECT coalesce(pg_catalog.sum(c.membres), 0)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau)) AS effectif,
               (SELECT coalesce(pg_catalog.sum(c.capacite), 0)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau)) AS capacite,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau) AND c.membres < (SELECT cfg.v_minimum FROM cfg)) AS sous_minimum,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'hommes') AS attente_h,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'femmes') AS attente_f,
               (SELECT pg_catalog.count(*)::integer FROM classes c WHERE (c.type, c.jour, c.heure, c.fuseau) = (k.type, k.jour, k.heure, k.fuseau) AND c.teacher_id IS NULL AND c.genre = 'indetermine') AS attente_i,
               (SELECT pg_catalog.count(*)::integer FROM demandes d WHERE (d.type, d.jour, d.heure, d.fuseau) = (k.type, k.jour, k.heure, k.fuseau)) AS demandes,
               (SELECT pg_catalog.count(*)::integer FROM enseignants e WHERE e.instant = k.instant AND e.genre = 'hommes'
                  AND NOT EXISTS (SELECT 1 FROM occupes o WHERE o.id = e.id
                                    AND app_private.instants_se_croisent(o.instant, k.instant))) AS libres_h,
               (SELECT pg_catalog.count(*)::integer FROM enseignants e WHERE e.instant = k.instant AND e.genre = 'femmes'
                  AND NOT EXISTS (SELECT 1 FROM occupes o WHERE o.id = e.id
                                    AND app_private.instants_se_croisent(o.instant, k.instant))) AS libres_f
          FROM cles k
      ) c
  )
  SELECT l.type || '|' || l.jour || '|' || l.heure || '|' || l.fuseau, l.type, l.jour, l.heure, l.fuseau,
         l.classes, l.effectif, l.capacite, l.sous_minimum, l.attente, l.demandes, l.libres_h, l.libres_f,
         l.manquants_h, l.manquants_f, l.manquants_i, l.besoin_i,
         l.manquants_h + l.manquants_f + l.manquants_i,
         (l.manquants_h + l.manquants_f + l.manquants_i) > 0
    FROM lignes l;
$f$;

-- ---------------------------------------------------------------------------
-- La liste des classes
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.lister_classes(
  p_vue text DEFAULT 'ouvertes',
  p_recherche text DEFAULT NULL,
  p_filtre jsonb DEFAULT '{}'::jsonb,
  p_tri text DEFAULT 'nom',
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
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

  -- La vue « par horaire » : une ligne par horaire et public (la logique du pilotage), curseur sur le rang.
  IF v_vue = 'par_horaire' THEN
    WITH h AS (
      SELECT x.*,
             (CASE WHEN x.penurie THEN '0' ELSE '1' END
              || pg_catalog.lpad((9999 - least(x.manquants, 9999))::text, 4, '0')
              || pg_catalog.lpad((9999 - least(x.attente, 9999))::text, 4, '0')
              || pg_catalog.lpad(x.jour::text, 2, '0') || pg_catalog.lpad(x.heure::text, 2, '0') || x.id) AS k,
             pg_catalog.md5(x.id)::uuid AS cid
        FROM private.cl_par_horaire() x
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
                 'id', x.id, 'jour', x.jour, 'heure', x.heure, 'fuseau', x.fuseau, 'type', x.type,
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
-- Le dossier d'une classe : une seule lecture
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.dossier_classe(p_classe uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('classes.voir');
  v_noms boolean := coalesce(private.a_capacite('eleves.voir'), false);
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_jour date := private.ge_jour();
  v_ligne jsonb;
  v_g public.groupes%ROWTYPE;
  v_seances jsonb;
  v_derniers uuid[];
  v_eleves jsonb;
  v_ens jsonb := NULL;
  v_classes_max integer := public.app_config_int('enseignant.classes_max', 3);
BEGIN
  IF p_classe IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT * INTO v_g FROM public.groupes x WHERE x.id = p_classe;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  SELECT l.ligne INTO v_ligne FROM private.cl_lignes_json(ARRAY[p_classe], v_jour, v_masque) l;

  -- Les quatre dernieres seances tenues, pour la presence des eleves.
  v_derniers := ARRAY(SELECT s.id FROM public.sessions s
                       WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL AND s.status = 'ended'
                       ORDER BY s.started_at DESC, s.id LIMIT 4);

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', m.eleve_id,
           'prenom', CASE WHEN v_noms AND NOT v_masque THEN m.prenom END,
           'nom', CASE WHEN v_noms AND NOT v_masque THEN m.nom END,
           'matricule', m.matricule,
           'photo', m.photo,
           'type', m.type,
           'phase', private.ge_phase(m.eleve_id, v_jour),
           'signaux', pg_catalog.to_jsonb(private.ge_signaux(m.eleve_id)),
           'entreLe', m.joined_at,
           'famille', CASE WHEN m.foyer IS NULL THEN NULL ELSE private.ge_marque_famille(m.foyer, NOT v_noms OR v_masque) END,
           'etape', CASE WHEN m.niveau_id IS NULL THEN NULL
                         ELSE pg_catalog.jsonb_build_object('id', m.niveau_id, 'entreLe', m.entree_etape_le,
                                'nom', (SELECT n.nom_humain FROM public.programme_niveaux n WHERE n.id = m.niveau_id)) END,
           'presences', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('seance', d.sid,
                           'etat', coalesce(
                             (SELECT o.etat::text FROM public.session_presence_override o
                               WHERE o.session_id = d.sid AND o.profile_id = m.eleve_id),
                             CASE WHEN EXISTS (SELECT 1 FROM public.session_events ev
                                                WHERE ev.session_id = d.sid AND ev.profile_id = m.eleve_id
                                                  AND ev.event_type = 'joined') THEN 'presente' ELSE 'absente' END))
                           ORDER BY d.o), '[]'::jsonb)
                          FROM pg_catalog.unnest(v_derniers) WITH ORDINALITY d(sid, o))) ORDER BY m.prenom, m.eleve_id), '[]'::jsonb)
    INTO v_eleves
    FROM (SELECT gm.student_id AS eleve_id, gm.joined_at, p.first_name AS prenom, p.last_name AS nom,
                 p.immutable_id AS matricule, p.household_id AS foyer,
                 private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NOT NULL AS photo,
                 CASE sp.student_type WHEN 'minor' THEN 'enfant' ELSE 'adulte' END AS type,
                 ee.niveau_id, ee.entree_etape_le
            FROM public.groupe_membres gm
            JOIN public.profiles p ON p.id = gm.student_id
            LEFT JOIN public.student_profiles sp ON sp.profile_id = p.id
            LEFT JOIN public.eleve_etape_en_cours ee ON ee.student_id = p.id
           WHERE gm.groupe_id = p_classe AND gm.left_at IS NULL) m;

  IF v_g.teacher_id IS NOT NULL THEN
    SELECT pg_catalog.jsonb_build_object(
             'id', t.id,
             'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
             'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END,
             'titre', tp.titre, 'photo', tp.photo_storage_key IS NOT NULL,
             'recrute', private.enseignant_recrute(t.id),
             'classes', (SELECT pg_catalog.count(*)::integer FROM public.groupes z
                          WHERE z.teacher_id = t.id AND z.ended_at IS NULL),
             'classesMax', v_classes_max,
             'prochaineSeance', (SELECT s.started_at FROM public.sessions s
                                  WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL
                                    AND s.status IN ('planned', 'preflight') AND s.started_at >= pg_catalog.now()
                                  ORDER BY s.started_at LIMIT 1),
             'remplacements', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                 'seance', r.session_id, 'evenement', r.evenement, 'le', r.cree_le,
                                 'remplacant', CASE WHEN r.enseignant_remplacant_id IS NULL OR v_masque THEN NULL
                                                    ELSE private.ge_par(r.enseignant_remplacant_id) END)
                                 ORDER BY r.cree_le DESC), '[]'::jsonb)
                                 FROM (SELECT x.* FROM public.remplacements_seance x
                                         JOIN public.sessions s ON s.id = x.session_id
                                        WHERE s.groupe_id = p_classe ORDER BY x.cree_le DESC LIMIT 10) r))
      INTO v_ens
      FROM public.profiles t
      LEFT JOIN public.teacher_profiles tp ON tp.profile_id = t.id
     WHERE t.id = v_g.teacher_id;
  END IF;

  SELECT pg_catalog.jsonb_build_object(
           'aReprogrammer', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                'id', sr.id, 'seance', sr.session_id, 'debut', s.started_at, 'fin', s.ended_at, 'motif', s.status::text,
                'creeLe', sr.cree_le) ORDER BY s.started_at, sr.id)
              FROM public.seances_reportees sr JOIN public.sessions s ON s.id = sr.session_id
             WHERE sr.groupe_id = p_classe AND sr.seance_nouvelle_id IS NULL), '[]'::jsonb),
           'aVenir', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                'id', q.id, 'debut', q.started_at, 'fin', q.ended_at, 'etat', q.status::text,
                'remplace', EXISTS (SELECT 1 FROM public.remplacements_seance r
                                     WHERE r.session_id = q.id AND r.evenement = 'remplacement_pris'),
                'fermee', EXISTS (SELECT 1 FROM public.seances_fermees sf
                                   WHERE sf.session_id = q.id AND sf.retablie_le IS NULL AND sf.abandonnee_le IS NULL))
                ORDER BY q.started_at, q.id)
              FROM (SELECT s.* FROM public.sessions s
                     WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL AND s.started_at >= pg_catalog.now() - interval '1 day'
                       AND s.started_at < pg_catalog.now() + interval '28 days'
                       AND s.status IN ('planned', 'preflight', 'in_progress')
                     ORDER BY s.started_at LIMIT 40) q), '[]'::jsonb),
           'passees', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                'id', q.id, 'debut', q.started_at, 'fin', q.ended_at, 'etat', q.status::text,
                'motifAnnulation', q.motif_annulation,
                'presents', (SELECT pg_catalog.count(DISTINCT ev.profile_id)::integer FROM public.session_events ev
                              WHERE ev.session_id = q.id AND ev.event_type = 'joined'
                                AND ev.profile_id IS DISTINCT FROM q.teacher_id
                                AND EXISTS (SELECT 1 FROM public.groupe_membres gm
                                             WHERE gm.groupe_id = p_classe AND gm.student_id = ev.profile_id)),
                'remplace', EXISTS (SELECT 1 FROM public.remplacements_seance r
                                     WHERE r.session_id = q.id AND r.evenement = 'remplacement_pris'))
                ORDER BY q.started_at DESC, q.id)
              FROM (SELECT s.* FROM public.sessions s
                     WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL AND s.started_at < pg_catalog.now()
                       AND s.status NOT IN ('planned', 'preflight', 'in_progress')
                     ORDER BY s.started_at DESC LIMIT 20) q), '[]'::jsonb))
    INTO v_seances;

  RETURN pg_catalog.jsonb_build_object(
    'classe', v_ligne,
    'eleves', v_eleves,
    'enseignant', v_ens,
    'seances', v_seances,
    'demandes', pg_catalog.jsonb_build_object(
      'choixFamilles', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                'eleve', d.eleve_id, 'prenom', CASE WHEN v_noms AND NOT v_masque THEN p.first_name END,
                'creeLe', d.created_at) ORDER BY d.created_at, d.id)
              FROM public.demandes_horaires_famille d JOIN public.profiles p ON p.id = d.eleve_id
             WHERE d.groupe_souhaite_id = p_classe AND d.etat = 'envoyee'), '[]'::jsonb),
      'horaireNeConvientPas', (v_ligne -> 'mesures' ->> 'horaireNeConvientPas')::integer),
    'reglages', pg_catalog.jsonb_build_object(
      'capacite', v_g.seuil_max, 'nom', v_g.libelle, 'genre', v_g.genre_public, 'mixte', v_g.mixte,
      'langue', v_g.langue_code, 'niveau', v_g.niveau, 'etape', v_g.programme_niveau_id,
      'nomBanque', v_g.nom_banque_id, 'offre', v_g.offre_id, 'observationSource', v_g.observation_source),
    'journal', pg_catalog.jsonb_build_object(
      'gestes', coalesce((SELECT pg_catalog.jsonb_agg(private.ge_journal_json(j.id, v_masque) ORDER BY j.cree_le DESC, j.id DESC)
                            FROM (SELECT x.id, x.cree_le FROM private.ge_journal x
                                   WHERE x.cible_type = 'classe' AND x.cible_id = p_classe
                                   ORDER BY x.cree_le DESC, x.id DESC LIMIT 20) j), '[]'::jsonb),
      'mouvements', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                'id', mv.id, 'nature', mv.nature, 'source', mv.source_id, 'cible', mv.cible_id, 'eleve', mv.eleve_id,
                'nombre', mv.nombre, 'le', mv.cree_le,
                'par', CASE WHEN v_masque THEN NULL ELSE private.ge_par(mv.acteur_id) END) ORDER BY mv.cree_le DESC, mv.id)
              FROM (SELECT x.* FROM public.classe_mouvements x
                     WHERE x.source_id = p_classe OR x.cible_id = p_classe
                     ORDER BY x.cree_le DESC LIMIT 20) mv), '[]'::jsonb)),
    'droits', pg_catalog.jsonb_build_object(
      'placer', coalesce(private.a_capacite('classes.placer'), false),
      'transferer', coalesce(private.a_capacite('classes.transferer'), false),
      'gerer', coalesce(private.a_capacite('classes.gerer'), false),
      'voirEleves', v_noms),
    'calculeLe', pg_catalog.clock_timestamp());
END;
$function$;

REVOKE ALL ON FUNCTION private.cl_creneaux_de(uuid[]) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
REVOKE ALL ON FUNCTION private.cl_lignes_json(uuid[], date, boolean) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
REVOKE ALL ON FUNCTION private.cl_par_horaire() FROM PUBLIC, anon, authenticated, service_role, agent_ro;
REVOKE ALL ON FUNCTION public.lister_classes(text, text, jsonb, text, text, integer) FROM PUBLIC, anon, service_role, agent_ro;
REVOKE ALL ON FUNCTION public.dossier_classe(uuid) FROM PUBLIC, anon, service_role, agent_ro;
GRANT EXECUTE ON FUNCTION public.lister_classes(text, text, jsonb, text, text, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.dossier_classe(uuid) TO authenticated;

DO $postflight$
DECLARE
  s text;
  v_oid pg_catalog.regprocedure;
  v_pub text[] := ARRAY['public.lister_classes(text,text,jsonb,text,text,integer)', 'public.dossier_classe(uuid)'];
  v_priv text[] := ARRAY['private.cl_creneaux_de(uuid[])', 'private.cl_lignes_json(uuid[],date,boolean)', 'private.cl_par_horaire()'];
BEGIN
  FOREACH s IN ARRAY v_pub || v_priv LOOP
    v_oid := s::pg_catalog.regprocedure;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'CL-S2 : % n''est pas SECURITY DEFINER, proprietaire postgres, search_path vide', s;
    END IF;
    IF pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'CL-S2 : % est ouverte a anon', s;
    END IF;
  END LOOP;
  FOREACH s IN ARRAY v_pub LOOP
    IF NOT pg_catalog.has_function_privilege('authenticated', s::pg_catalog.regprocedure, 'EXECUTE')
       OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = s::pg_catalog.regprocedure AND p.provolatile = 's') THEN
      RAISE EXCEPTION 'CL-S2 : % doit etre STABLE et ouverte a authenticated', s;
    END IF;
  END LOOP;
  FOREACH s IN ARRAY v_priv LOOP
    IF pg_catalog.has_function_privilege('authenticated', s::pg_catalog.regprocedure, 'EXECUTE') THEN
      RAISE EXCEPTION 'CL-S2 : % est ouverte a authenticated', s;
    END IF;
  END LOOP;
END
$postflight$;
