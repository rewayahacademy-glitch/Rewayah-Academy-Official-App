-- GE V1-S-MOTEURS (2/6) : le noyau prive des moteurs (sujet, classes, notation, ordre).
-- Specification : docs/current/GESTION-ELEVES/MOTEURS.md §1 a §3.2, §5.1.
-- Toutes STABLE, SECURITY DEFINER, search_path vide, aucun EXECUTE client. Aucune table, aucun cache (§2).

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.moteur_version()') IS NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : migration 20261210150000 absente';
  END IF;
  IF pg_catalog.to_regprocedure('private.moteur_sujets(text,uuid[],uuid[])') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-MOTEURS : noyau deja installe';
  END IF;
END
$preflight$;

CREATE FUNCTION private.moteur_niveau_n(p_niveau text)
RETURNS integer
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT pg_catalog.array_position(ARRAY['debut_lettres', 'lettres_avec_aide', 'lecture_lente',
                                         'lecture_courante', 'memorisation_partielle'], p_niveau);
$f$;

-- Les eleves partis (table du socle : lue seulement si elle existe).
CREATE FUNCTION private.moteur_partis()
RETURNS uuid[]
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE v uuid[];
BEGIN
  IF pg_catalog.to_regclass('public.eleve_departs') IS NULL THEN
    RETURN '{}'::uuid[];
  END IF;
  EXECUTE 'SELECT coalesce(array_agg(eleve_id), ''{}''::uuid[]) FROM public.eleve_departs '
          'WHERE annule_le IS NULL AND reinscrit_le IS NULL AND date_effet <= private.jour_academie()' INTO v;
  RETURN v;
END;
$f$;

-- Rang d'une etape du programme, dans sa version (§3.1).
CREATE FUNCTION private.moteur_etapes()
RETURNS TABLE (niveau_id uuid, version_id uuid, rang integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT n.id, n.version_id,
         (pg_catalog.row_number() OVER (PARTITION BY n.version_id ORDER BY coalesce(c.ordre, 0), n.ordre, n.id))::integer
    FROM public.programme_niveaux n
    LEFT JOIN public.programme_cycles c ON c.version_id = n.version_id AND c.code = coalesce(n.cycle_code, n.cycle);
$f$;

-- Creneaux a plat : quatre minutes de semaine par creneau, dans l'ordre des tableaux passes.
CREATE FUNCTION private.moteur_plat(p_lundis date[], p_jours integer[], p_heures integer[], p_fuseaux text[])
RETURNS integer[]
LANGUAGE sql STABLE SET search_path = ''
AS $f$
  SELECT coalesce(pg_catalog.array_agg(w.m ORDER BY k.o, w.o), '{}'::integer[])
    FROM ROWS FROM (pg_catalog.unnest(p_jours), pg_catalog.unnest(p_heures), pg_catalog.unnest(p_fuseaux)) WITH ORDINALITY k(j, h, f, o)
    CROSS JOIN LATERAL pg_catalog.unnest(private.moteur_minutes_ref(p_lundis, k.j, k.h, k.f)) WITH ORDINALITY w(m, o);
$f$;

-- Signature d'horaire (§1.1) : « r1:m,m/r2:m,m/r3:.../r4:... », stable toute l'annee.
CREATE FUNCTION private.moteur_signature(p_m integer[])
RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT pg_catalog.string_agg('r' || r || ':' || (
           SELECT pg_catalog.string_agg(v::text, ',' ORDER BY v)
             FROM pg_catalog.generate_series(0, pg_catalog.cardinality(p_m) / 4 - 1) i,
                  LATERAL (SELECT p_m[i * 4 + r] AS v) x), '/' ORDER BY r)
    FROM pg_catalog.generate_series(1, 4) r
   WHERE pg_catalog.cardinality(p_m) >= 4;
$f$;

-- Une plage d'heures circulaire [debut, fin) : l'heure h y est-elle ?
CREATE FUNCTION private.moteur_dans_plage(p_heure numeric, p_debut numeric, p_fin numeric)
RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT CASE WHEN p_debut = p_fin THEN false
              WHEN p_debut < p_fin THEN p_heure >= p_debut AND p_heure < p_fin
              ELSE p_heure >= p_debut OR p_heure < p_fin END;
$f$;

-- D8 : un creneau de la classe commence-t-il, chez le sujet, dans la plage de nuit ? Rend le premier cas, ou NULL.
CREATE FUNCTION private.moteur_nuit(p_jours integer[], p_heures integer[], p_src text, p_dst text, p_plage integer[])
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_l date[] := private.moteur_lundis();
  i integer; r integer; v_m integer[];
BEGIN
  IF p_dst IS NULL OR p_plage[1] = p_plage[2] THEN RETURN NULL; END IF;
  FOR i IN 1 .. coalesce(pg_catalog.cardinality(p_jours), 0) LOOP
    v_m := private.moteur_minutes_du_jour(v_l, p_jours[i], p_heures[i], p_src, p_dst);
    FOR r IN 1 .. 4 LOOP
      IF private.moteur_dans_plage((v_m[r] / 60)::numeric, p_plage[1], p_plage[2]) THEN
        RETURN pg_catalog.jsonb_build_object('jour', p_jours[i], 'heure', p_heures[i],
          'heure_locale', v_m[r] / 60, 'minute_locale', v_m[r] % 60, 'saison', r);
      END IF;
    END LOOP;
  END LOOP;
  RETURN NULL;
END;
$f$;

-- Part ponderee (par saison) des creneaux d'une classe dont l'heure de debut, chez l'apprenant, est dans un de ses moments.
CREATE FUNCTION private.moteur_part_moments(p_moments text[], p_dst text, p_jours integer[], p_heures integer[], p_src text)
RETURNS numeric
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_l date[] := private.moteur_lundis();
  v_w numeric[] := private.moteur_poids_saisons();
  v_def jsonb := private.moteur_reglage('moteur.horaire.moments');
  i integer; r integer; v_m integer[]; v_dans numeric := 0; v_n integer;
  mo text; ok boolean;
BEGIN
  v_n := coalesce(pg_catalog.cardinality(p_jours), 0);
  IF v_n = 0 OR p_dst IS NULL THEN RETURN NULL; END IF;
  FOR i IN 1 .. v_n LOOP
    v_m := private.moteur_minutes_du_jour(v_l, p_jours[i], p_heures[i], p_src, p_dst);
    FOR r IN 1 .. 4 LOOP
      ok := false;
      FOREACH mo IN ARRAY p_moments LOOP
        IF v_def ? mo
           AND (v_m[r])::numeric >= ((v_def -> mo ->> 0)::numeric * 60)
           AND (v_m[r])::numeric < ((v_def -> mo ->> 1)::numeric * 60) THEN
          ok := true;
        END IF;
      END LOOP;
      IF ok THEN v_dans := v_dans + v_w[r]; END IF;
    END LOOP;
  END LOOP;
  RETURN v_dans / v_n;
END;
$f$;

-- Part ponderee des creneaux d'une classe couverts par les heures declarees (chacune dure 60 minutes ; la
-- seance doit tenir dans des heures consecutives).
CREATE FUNCTION private.moteur_part_dispos(p_dispo integer[], p_c integer[], p_durees integer[])
RETURNS numeric
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_w numeric[] := private.moteur_poids_saisons();
  nc integer := coalesce(pg_catalog.cardinality(p_c), 0) / 4;
  nd integer := coalesce(pg_catalog.cardinality(p_dispo), 0) / 4;
  i integer; r integer; j integer; k integer; t integer; couvre boolean; ok boolean; total numeric := 0;
BEGIN
  IF nc = 0 OR nd = 0 THEN RETURN NULL; END IF;
  FOR r IN 1 .. 4 LOOP
    FOR i IN 0 .. nc - 1 LOOP
      ok := true;
      FOR k IN 0 .. ((p_durees[i + 1] + 59) / 60) - 1 LOOP
        t := p_c[i * 4 + r] + 60 * k;
        couvre := false;
        FOR j IN 0 .. nd - 1 LOOP
          IF ((t - p_dispo[j * 4 + r]) % 10080 + 10080) % 10080 < 60 THEN couvre := true; EXIT; END IF;
        END LOOP;
        IF NOT couvre THEN ok := false; EXIT; END IF;
      END LOOP;
      IF ok THEN total := total + v_w[r] / nc; END IF;
    END LOOP;
  END LOOP;
  RETURN total;
END;
$f$;

-- Le sujet normalise (§3.1) : eleves et apprenants d'une demande, une seule forme.
-- p_univers : 'ids' (les tableaux), 'sans_classe' (univers du moteur c) ou 'tous'.
CREATE TYPE private.moteur_sujet_t AS (
  sorte text, id uuid, foyer uuid, prenom text, nom text, matricule text,
  type_public text, genre text, cohorte text, cohorte_ordre integer, langue text,
  niveau_declare text, niveau_n integer, etape_niveau uuid, etape_version uuid, etape_rang integer,
  fuseau text, voeu_mode text, voeu_m integer[], voeu_creneaux jsonb, voeu_moments text[],
  photo boolean, classe_actuelle uuid, demande_le timestamptz, compte_valide boolean, incoherent boolean);
ALTER TYPE private.moteur_sujet_t OWNER TO postgres;
REVOKE ALL ON TYPE private.moteur_sujet_t FROM PUBLIC;

CREATE FUNCTION private.moteur_sujets(p_univers text, p_eleves uuid[] DEFAULT NULL, p_apprenants uuid[] DEFAULT NULL)
RETURNS SETOF private.moteur_sujet_t
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_l date[] := private.moteur_lundis();
  v_partis uuid[] := private.moteur_partis();
BEGIN
  RETURN QUERY
  WITH b AS (
    SELECT p.id AS pid, p.household_id, p.first_name, p.last_name, p.immutable_id, p.gender::text AS gen,
           sp.student_type::text AS st, sp.cohorte AS coh, ca.ordre::integer AS coh_ordre,
           coalesce(sp.langue_cours, dh.langue_code) AS lang,
           coalesce(sp.niveau_declare, dh.niveau_declare) AS niv,
           ee.niveau_id AS en, et.version_id AS ev, et.rang AS er,
           dh.fuseau_iana AS dh_fuseau, h.timezone AS h_fuseau,
           dh.id AS dh_id, dh.jours::integer[] AS dh_jours, dh.heures_locales::integer[] AS dh_heures,
           da.j AS da_j, da.h AS da_h, da.f AS da_f,
           (sp.avatar_storage_key IS NOT NULL) AS photo, gm.groupe_id AS cl,
           coalesce(dh.created_at, p.created_at) AS dem,
           (p.access_until IS NULL OR p.access_until > pg_catalog.now()) AS valide,
           ((sp.student_type = 'minor' AND sp.cohorte = 'adulte_18_plus')
            OR (sp.student_type = 'autonomous' AND sp.cohorte IS NOT NULL AND sp.cohorte <> 'adulte_18_plus')) AS inc
      FROM public.profiles p
      JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
      LEFT JOIN public.cohortes_age ca ON ca.code = sp.cohorte
      LEFT JOIN public.households h ON h.id = p.household_id
      LEFT JOIN LATERAL (
        SELECT d.* FROM public.demandes_horaires_famille d
         WHERE d.eleve_id = p.id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')
         ORDER BY d.created_at DESC, d.id LIMIT 1) dh ON true
      LEFT JOIN LATERAL (
        SELECT pg_catalog.array_agg(w.weekday::integer ORDER BY w.weekday, w.hour_local) AS j,
               pg_catalog.array_agg(w.hour_local::integer ORDER BY w.weekday, w.hour_local) AS h,
               pg_catalog.array_agg(w.timezone_iana ORDER BY w.weekday, w.hour_local) AS f
          FROM public.weekly_availability w WHERE w.profile_id = p.id) da ON true
      LEFT JOIN public.eleve_etape_en_cours ee ON ee.student_id = p.id
      LEFT JOIN private.moteur_etapes() et ON et.niveau_id = ee.niveau_id
      LEFT JOIN public.groupe_membres gm ON gm.student_id = p.id AND gm.left_at IS NULL
     WHERE p.deleted_at IS NULL AND p.account_status <> 'disabled'
       AND NOT (p.id = ANY (v_partis))
       AND ((p_univers = 'ids' AND p.id = ANY (coalesce(p_eleves, '{}'::uuid[])))
            OR (p_univers = 'sans_classe' AND gm.groupe_id IS NULL)
            OR p_univers = 'tous')
  ), eleves AS (
    SELECT 'eleve'::text AS sorte, b.pid AS id, b.household_id AS foyer, b.first_name AS prenom, b.last_name AS nom,
           b.immutable_id AS matricule,
           CASE b.st WHEN 'minor' THEN 'enfant' ELSE 'adulte' END AS type_public,
           b.gen AS genre, b.coh AS cohorte, b.coh_ordre AS cohorte_ordre, b.lang AS langue,
           b.niv AS niveau_declare, private.moteur_niveau_n(b.niv) AS niveau_n,
           b.en AS etape_niveau, b.ev AS etape_version, b.er AS etape_rang,
           private.moteur_fuseau_valide(coalesce(b.dh_fuseau, b.h_fuseau)) AS fuseau,
           CASE WHEN b.dh_id IS NOT NULL AND coalesce(pg_catalog.cardinality(b.dh_jours), 0) > 0 THEN 'demande'
                WHEN coalesce(pg_catalog.cardinality(b.da_j), 0) > 0 THEN 'disponibilites'
                ELSE 'inconnu' END AS voeu_mode,
           CASE WHEN b.dh_id IS NOT NULL AND coalesce(pg_catalog.cardinality(b.dh_jours), 0) > 0 THEN
                  private.moteur_plat(v_l,
                    (SELECT pg_catalog.array_agg(x.j ORDER BY x.j, x.h) FROM ROWS FROM (pg_catalog.unnest(b.dh_jours), pg_catalog.unnest(b.dh_heures)) x(j, h)),
                    (SELECT pg_catalog.array_agg(x.h ORDER BY x.j, x.h) FROM ROWS FROM (pg_catalog.unnest(b.dh_jours), pg_catalog.unnest(b.dh_heures)) x(j, h)),
                    (SELECT pg_catalog.array_agg(b.dh_fuseau ORDER BY x.j, x.h) FROM ROWS FROM (pg_catalog.unnest(b.dh_jours), pg_catalog.unnest(b.dh_heures)) x(j, h)))
                WHEN coalesce(pg_catalog.cardinality(b.da_j), 0) > 0 THEN private.moteur_plat(v_l, b.da_j, b.da_h, b.da_f)
                ELSE '{}'::integer[] END AS voeu_m,
           CASE WHEN b.dh_id IS NOT NULL THEN
                  (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', x.j, 'heure', x.h) ORDER BY x.j, x.h), '[]'::jsonb)
                     FROM ROWS FROM (pg_catalog.unnest(b.dh_jours), pg_catalog.unnest(b.dh_heures)) x(j, h))
                ELSE '[]'::jsonb END AS voeu_creneaux,
           '{}'::text[] AS voeu_moments,
           b.photo, b.cl AS classe_actuelle, b.dem AS demande_le, b.valide AS compte_valide, b.inc AS incoherent
      FROM b
  ), appr AS (
    SELECT 'apprenant'::text AS sorte, a.id, hp.household_id AS foyer, a.prenom, NULL::text AS nom, NULL::text AS matricule,
           CASE WHEN a.est_titulaire THEN 'adulte' ELSE 'enfant' END AS type_public,
           coalesce(a.genre::text, c.genre::text) AS genre,
           CASE WHEN a.est_titulaire THEN 'adulte_18_plus' ELSE k.code END AS cohorte,
           CASE WHEN a.est_titulaire THEN (SELECT z.ordre::integer FROM public.cohortes_age z WHERE z.code = 'adulte_18_plus') ELSE k.ordre::integer END AS cohorte_ordre,
           a.langue_code AS langue, a.niveau_declare, private.moteur_niveau_n(a.niveau_declare) AS niveau_n,
           NULL::uuid, NULL::uuid, NULL::integer,
           private.moteur_fuseau_valide(coalesce(c.fuseau_iana, hh.timezone)) AS fuseau,
           CASE WHEN coalesce(pg_catalog.cardinality(a.moments), 0) > 0 THEN 'moments' ELSE 'inconnu' END AS voeu_mode,
           '{}'::integer[] AS voeu_m, '[]'::jsonb AS voeu_creneaux, coalesce(a.moments, '{}'::text[]) AS voeu_moments,
           false AS photo, NULL::uuid AS classe_actuelle, c.recue_le AS demande_le, true AS compte_valide, false AS incoherent
      FROM public.candidature_apprenants a
      JOIN public.candidatures c ON c.id = a.candidature_id AND c.issue = 'en_cours'
      LEFT JOIN public.profiles hp ON hp.id = c.profile_id
      LEFT JOIN public.households hh ON hh.id = hp.household_id
      LEFT JOIN LATERAL (SELECT z.* FROM public.cohortes_age z
                          WHERE z.actif AND z.type_public = 'enfant' AND a.age BETWEEN z.age_min AND z.age_max_inclus
                          ORDER BY z.ordre LIMIT 1) k ON true
     WHERE a.profil_eleve_id IS NULL AND (pg_catalog.to_jsonb(a) ->> 'retire_le') IS NULL
       AND ((p_univers = 'ids' AND a.id = ANY (coalesce(p_apprenants, '{}'::uuid[])))
            OR p_univers IN ('sans_classe', 'tous'))
  )
  SELECT * FROM eleves UNION ALL SELECT * FROM appr;
END;
$f$;

-- Prerequis du sujet (§3.1) : montres une fois, ne changent ni le rang ni les bandes.
CREATE FUNCTION private.moteur_prerequis(p_sorte text, p_type text, p_photo boolean, p_genre text,
  p_compte_valide boolean, p_foyer uuid, p_classe_actuelle uuid, p_incoherent boolean, p_mode text)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('code', c.code) ORDER BY c.o), '[]'::jsonb)
    FROM (VALUES
      (1, 'PAS_ENCORE_ACCEPTE', p_sorte = 'apprenant'),
      (2, 'PHOTO_ENFANT_MANQUANTE', p_sorte = 'eleve' AND p_type = 'enfant' AND NOT coalesce(p_photo, false)),
      (3, 'GENRE_INCONNU', p_genre IS NULL),
      (4, 'COMPTE_NON_VALIDE', p_sorte = 'eleve' AND NOT coalesce(p_compte_valide, true)),
      (5, 'FAMILLE_EN_DETTE', p_foyer IS NOT NULL AND private.dette_famille_ouverte(p_foyer) > 0),
      (6, 'DEJA_EN_CLASSE', p_classe_actuelle IS NOT NULL AND p_mode IS DISTINCT FROM 'transfert'),
      (7, 'DOSSIER_INCOHERENT', coalesce(p_incoherent, false))
    ) c(o, code, ok)
   WHERE c.ok;
$f$;

-- Les classes ouvertes (§3.2).
CREATE FUNCTION private.moteur_classes()
RETURNS TABLE (
  id uuid, libelle text, numero integer, type_public text, genre_public text, mixte boolean, langue_code text,
  niveau_texte text, niveau_n integer, source_niveau text, programme_niveau_id uuid, etape_version uuid, etape_rang integer,
  etat text, teacher_id uuid, seuil_max integer, timezone_iana text, created_at timestamptz, offre_id uuid,
  effectif integer, cohortes_membres integer[], niveaux_membres integer[], foyers_enfants uuid[],
  jours integer[], heures integer[], durees integer[], m integer[],
  ens_prenom text, ens_nom text, ens_titre text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
DECLARE
  v_l date[] := private.moteur_lundis();
BEGIN
  RETURN QUERY
  SELECT g.id, g.libelle, cn.numero::integer, g.type_public, g.genre_public, g.mixte, g.langue_code,
         g.niveau,
         CASE WHEN g.niveau IS NOT NULL THEN private.moteur_niveau_n(g.niveau)
              WHEN pg_catalog.cardinality(mb.niveaux) > 0 THEN
                (SELECT x FROM pg_catalog.unnest(mb.niveaux) x ORDER BY x
                  OFFSET ((pg_catalog.cardinality(mb.niveaux) + 1) / 2 - 1) LIMIT 1)
              ELSE NULL END,
         CASE WHEN g.niveau IS NOT NULL THEN 'classe'
              WHEN pg_catalog.cardinality(mb.niveaux) > 0 THEN 'membres' ELSE NULL END,
         g.programme_niveau_id, et.version_id, et.rang,
         g.etat, g.teacher_id, g.seuil_max::integer, g.timezone_iana, g.created_at, g.offre_id,
         mb.eff, mb.cohortes, mb.niveaux, mb.foyers,
         sl.j, sl.h, sl.d, private.moteur_plat(v_l, sl.j, sl.h, sl.f),
         tp.first_name, tp.last_name, tpp.titre
    FROM public.groupes g
    LEFT JOIN app_private.classes_numerotees() cn ON cn.groupe_id = g.id
    LEFT JOIN private.moteur_etapes() et ON et.niveau_id = g.programme_niveau_id
    LEFT JOIN public.profiles tp ON tp.id = g.teacher_id
    LEFT JOIN public.teacher_profiles tpp ON tpp.profile_id = g.teacher_id
    CROSS JOIN LATERAL (
      SELECT pg_catalog.count(*)::integer AS eff,
             coalesce(pg_catalog.array_agg(ca.ordre::integer) FILTER (WHERE sp.student_type = 'minor' AND ca.ordre IS NOT NULL), '{}'::integer[]) AS cohortes,
             coalesce(pg_catalog.array_agg(private.moteur_niveau_n(sp.niveau_declare)) FILTER (WHERE sp.niveau_declare IS NOT NULL), '{}'::integer[]) AS niveaux,
             coalesce(pg_catalog.array_agg(DISTINCT pr.household_id) FILTER (WHERE sp.student_type = 'minor' AND pr.household_id IS NOT NULL), '{}'::uuid[]) AS foyers
        FROM public.groupe_membres gm
        JOIN public.profiles pr ON pr.id = gm.student_id
        LEFT JOIN public.student_profiles sp ON sp.profile_id = pr.id
        LEFT JOIN public.cohortes_age ca ON ca.code = sp.cohorte
       WHERE gm.groupe_id = g.id AND gm.left_at IS NULL) mb
    CROSS JOIN LATERAL (
      SELECT pg_catalog.array_agg(s.jour ORDER BY s.jour, s.heure) AS j,
             pg_catalog.array_agg(s.heure ORDER BY s.jour, s.heure) AS h,
             pg_catalog.array_agg(s.duree ORDER BY s.jour, s.heure) AS d,
             pg_catalog.array_agg(g.timezone_iana ORDER BY s.jour, s.heure) AS f
        FROM app_private.creneaux_de_classe(g.id) s) sl
   WHERE g.ended_at IS NULL
   ORDER BY g.created_at, g.id;
END;
$f$;

-- La notation (§1.2) : p_crit = [{critere, code, etat 'connu'|'inconnu', note, poids, valeurs, sens?}] (les critères sans objet n'y sont pas).
CREATE FUNCTION private.moteur_noter(p_crit jsonb, p_neutre numeric)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  WITH c AS (
    SELECT x ->> 'critere' AS critere, x ->> 'code' AS code, x ->> 'etat' AS etat,
           (x ->> 'poids')::numeric AS w,
           CASE WHEN x ->> 'etat' = 'connu' THEN (x ->> 'note')::numeric ELSE p_neutre END AS n,
           coalesce(x -> 'valeurs', '{}'::jsonb) AS valeurs, x ->> 'sens' AS sens_force, o
      FROM pg_catalog.jsonb_array_elements(p_crit) WITH ORDINALITY e(x, o)
  ), t AS (
    SELECT coalesce(pg_catalog.sum(w), 0) AS sw,
           coalesce(pg_catalog.sum(w) FILTER (WHERE etat = 'connu'), 0) AS sc FROM c
  ), r AS (
    SELECT c.*, CASE WHEN t.sw = 0 THEN 0 ELSE pg_catalog.round(c.w * c.n / t.sw, 4) END AS apport,
           coalesce(c.sens_force, CASE WHEN c.etat <> 'connu' THEN 'inconnu' WHEN c.n >= 0.75 THEN 'plus'
                                       WHEN c.n <= 0.25 THEN 'moins' ELSE 'neutre' END) AS sens
      FROM c CROSS JOIN t
  )
  SELECT pg_catalog.jsonb_build_object(
    'score', CASE WHEN t.sw = 0 THEN p_neutre
                  ELSE pg_catalog.round((SELECT pg_catalog.sum(w * n) FROM c) / t.sw, 4) END,
    'completude', CASE WHEN t.sw = 0 THEN 0 ELSE pg_catalog.round(t.sc / t.sw, 4) END,
    'raisons', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
        'code', r.code, 'critere', r.critere, 'sens', r.sens, 'etat', r.etat,
        'note', pg_catalog.round(r.n, 4), 'poids', r.w, 'apport', r.apport, 'valeurs', r.valeurs)
        ORDER BY CASE r.sens WHEN 'plus' THEN 1 WHEN 'neutre' THEN 2 WHEN 'inconnu' THEN 2 ELSE 3 END,
                 r.apport DESC, r.critere, r.o)
       FROM r), '[]'::jsonb))
  FROM t;
$f$;

-- Les bandes, l'ordre et le rang (§1.3, §1.4). Chaque ligne porte : _eligible, _nb (blocages), _r (rang prioritaire
-- ou 0), score, _t (cle de depart, texte), _id. Rend le tableau trie, avec « bande » et « rang ».
CREATE FUNCTION private.moteur_ordonner(p_lignes jsonb, p_marge numeric)
RETURNS jsonb
LANGUAGE sql STABLE SET search_path = ''
AS $f$
  WITH l AS (
    SELECT x, (x ->> 'score')::numeric AS score, (x ->> '_eligible')::boolean AS elig,
           (x ->> '_nb')::integer AS nb, coalesce((x ->> '_r')::numeric, 0) AS rp
      FROM pg_catalog.jsonb_array_elements(p_lignes) e(x)
  ), s1 AS (SELECT pg_catalog.max(score) AS m FROM l WHERE elig), b AS (
    SELECT l.*, CASE WHEN l.nb > 0 THEN 3
                     WHEN l.elig AND l.score >= (SELECT m FROM s1) - p_marge THEN 1 ELSE 2 END AS bo
      FROM l
  ), o AS (
    SELECT b.*, (pg_catalog.row_number() OVER (
             ORDER BY b.bo, CASE WHEN b.bo = 3 THEN b.nb ELSE 0 END, b.rp, b.score DESC,
                      (b.x ->> '_t') COLLATE "C", (b.x ->> '_id') COLLATE "C"))::integer AS rang
      FROM b
  )
  SELECT coalesce(pg_catalog.jsonb_agg(o.x || pg_catalog.jsonb_build_object(
           'bande', CASE o.bo WHEN 1 THEN 'conseille' WHEN 2 THEN 'possible' ELSE 'ne_convient_pas' END,
           'rang', o.rang) ORDER BY o.rang), '[]'::jsonb)
    FROM o;
$f$;

CREATE FUNCTION private.moteur_nettoyer(p_ligne jsonb)
RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT coalesce(pg_catalog.jsonb_object_agg(k, v), '{}'::jsonb)
    FROM pg_catalog.jsonb_each(p_ligne) e(k, v) WHERE k NOT LIKE '\_%';
$f$;

-- L'heure d'un creneau chez le sujet, pour la semaine en cours (§3.6).
CREATE FUNCTION private.moteur_chez(p_jour integer, p_heure integer, p_src text, p_dst text)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  WITH x AS (
    SELECT ((pg_catalog.date_trunc('week', private.jour_academie()::timestamp)::date + (p_jour - 1))
            + pg_catalog.make_interval(hours => p_heure)) AT TIME ZONE p_src AT TIME ZONE p_dst AS l
  ), m AS (SELECT private.moteur_minutes_du_jour(private.moteur_lundis(), p_jour, p_heure, p_src, p_dst) AS a)
  SELECT pg_catalog.jsonb_build_object(
           'jour', extract(isodow FROM x.l)::integer, 'heure', extract(hour FROM x.l)::integer,
           'minute', extract(minute FROM x.l)::integer,
           'varie_selon_saison', (SELECT pg_catalog.min(v) <> pg_catalog.max(v) FROM pg_catalog.unnest(m.a) v))
    FROM x CROSS JOIN m WHERE p_dst IS NOT NULL;
$f$;

-- La cle de regroupement (§5.4 temps 1) : type | cote | langue | signature | niveau. NULL si un element manque.
CREATE FUNCTION private.moteur_cle_regroupement(p_type text, p_genre text, p_langue text, p_m integer[], p_niveau text)
RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $f$
  SELECT CASE WHEN p_type IS NULL OR p_genre IS NULL OR p_langue IS NULL OR p_niveau IS NULL
                   OR coalesce(pg_catalog.cardinality(p_m), 0) < 4 THEN NULL
              ELSE p_type || '|' || (CASE p_genre WHEN 'male' THEN 'hommes' ELSE 'femmes' END) || '|' || p_langue || '|'
                   || private.moteur_signature(p_m) || '|' || p_niveau END;
$f$;

DO $postflight$
DECLARE
  v_f regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.moteur_niveau_n(text)', 'private.moteur_partis()', 'private.moteur_etapes()',
    'private.moteur_plat(date[],integer[],integer[],text[])', 'private.moteur_signature(integer[])',
    'private.moteur_dans_plage(numeric,numeric,numeric)', 'private.moteur_nuit(integer[],integer[],text,text,integer[])',
    'private.moteur_part_moments(text[],text,integer[],integer[],text)',
    'private.moteur_part_dispos(integer[],integer[],integer[])',
    'private.moteur_sujets(text,uuid[],uuid[])',
    'private.moteur_prerequis(text,text,boolean,text,boolean,uuid,uuid,boolean,text)', 'private.moteur_classes()',
    'private.moteur_noter(jsonb,numeric)', 'private.moteur_ordonner(jsonb,numeric)', 'private.moteur_nettoyer(jsonb)',
    'private.moteur_chez(integer,integer,text,text)',
    'private.moteur_cle_regroupement(text,text,text,integer[],text)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'GE-MOTEURS : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
END
$postflight$;
