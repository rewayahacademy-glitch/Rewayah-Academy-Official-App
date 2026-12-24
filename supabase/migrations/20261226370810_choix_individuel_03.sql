DO $m$ DECLARE t text := $charge$
-- Le moteur des classes ne lit pas une demande individuelle comme un voeu de classe.
CREATE OR REPLACE FUNCTION private.moteur_sujets(p_univers text, p_eleves uuid[] DEFAULT NULL::uuid[], p_apprenants uuid[] DEFAULT NULL::uuid[])
 RETURNS SETOF private.moteur_sujet_t
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $function$
DECLARE
  v_l date[] := private.moteur_lundis();
  v_partis uuid[] := private.moteur_partis();
BEGIN
  RETURN QUERY
  WITH base AS (
    SELECT p0.* FROM public.profiles p0 WHERE p_univers = 'ids' AND p0.id = ANY (coalesce(p_eleves, '{}'::uuid[]))
    UNION ALL
    SELECT p0.* FROM public.profiles p0 WHERE p_univers = 'tous'
    UNION ALL
    SELECT p0.* FROM public.profiles p0 WHERE p_univers = 'sans_classe'
       AND NOT EXISTS (SELECT 1 FROM public.groupe_membres g0 WHERE g0.student_id = p0.id AND g0.left_at IS NULL)
  ), b AS (
    SELECT p.id AS pid, p.household_id, p.first_name, p.last_name, p.immutable_id, p.gender::text AS gen,
           sp.student_type::text AS st, sp.cohorte AS coh, ca.ordre::integer AS coh_ordre,
           sp.langue_cours AS lang, sec.s AS lang_sec,
           coalesce(sp.niveau_declare, dh.niveau_declare) AS niv,
           ee.niveau_id AS en, et.version_id AS ev, et.rang AS er,
           dh.fuseau_iana AS dh_fuseau, h.timezone AS h_fuseau,
           dh.id AS dh_id, dh.jours::integer[] AS dh_jours, dh.heures_locales::integer[] AS dh_heures,
           da.j AS da_j, da.h AS da_h, da.f AS da_f,
           (private.photo_eleve_cle(sp.avatar_storage_key, p.photo_storage_key) IS NOT NULL) AS photo, gm.groupe_id AS cl,
           coalesce(dh.created_at, p.created_at) AS dem,
           (p.access_until IS NULL OR p.access_until > pg_catalog.now()) AS valide,
           ((sp.student_type = 'minor' AND sp.cohorte = 'adulte_18_plus')
            OR (sp.student_type = 'autonomous' AND sp.cohorte IS NOT NULL AND sp.cohorte <> 'adulte_18_plus')) AS inc
      FROM base p
      JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
      LEFT JOIN public.cohortes_age ca ON ca.code = sp.cohorte
      LEFT JOIN public.households h ON h.id = p.household_id
      LEFT JOIN LATERAL (
        SELECT d.* FROM public.demandes_horaires_famille d
         WHERE d.eleve_id = p.id AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')
           AND NOT (d.format = 'individuel' AND d.etat = 'envoyee')
         ORDER BY d.created_at DESC, d.id LIMIT 1) dh ON true
      LEFT JOIN LATERAL (
        SELECT pg_catalog.array_agg(w.weekday::integer ORDER BY w.weekday, w.hour_local) AS j,
               pg_catalog.array_agg(w.hour_local::integer ORDER BY w.weekday, w.hour_local) AS h,
               pg_catalog.array_agg(w.timezone_iana ORDER BY w.weekday, w.hour_local) AS f
          FROM public.weekly_availability w WHERE w.profile_id = p.id) da ON true
      LEFT JOIN LATERAL (
        SELECT a.langue_secours AS s FROM public.candidature_apprenants a
         WHERE a.profil_eleve_id = p.id AND a.retire_le IS NULL
         ORDER BY a.cree_le DESC, a.id LIMIT 1) sec ON true
      LEFT JOIN public.eleve_etape_en_cours ee ON ee.student_id = p.id
      LEFT JOIN private.moteur_etapes() et ON et.niveau_id = ee.niveau_id
      LEFT JOIN public.groupe_membres gm ON gm.student_id = p.id AND gm.left_at IS NULL
     WHERE p.deleted_at IS NULL AND p.account_status <> 'disabled'
       AND NOT (p.id = ANY (v_partis))
       AND (p_univers = 'ids' OR NOT (p.id = ANY ((SELECT private.moteur_comptes_test())::uuid[])))
  ), mm AS MATERIALIZED (
    SELECT t.j, t.h, t.f, private.moteur_minutes_ref(v_l, t.j, t.h, t.f) AS m FROM (
      SELECT DISTINCT u.j, u.h, b.dh_fuseau AS f FROM b,
        ROWS FROM (pg_catalog.unnest(b.dh_jours), pg_catalog.unnest(b.dh_heures)) u(j, h) WHERE b.dh_id IS NOT NULL
      UNION
      SELECT DISTINCT u.j, u.h, u.f FROM b,
        ROWS FROM (pg_catalog.unnest(b.da_j), pg_catalog.unnest(b.da_h), pg_catalog.unnest(b.da_f)) u(j, h, f)) t
  ), cm AS MATERIALIZED (
    SELECT c.j, c.h, c.f,
           (SELECT coalesce(pg_catalog.array_agg(w.v ORDER BY u.j, u.h, w.o), '{}'::integer[])
              FROM ROWS FROM (pg_catalog.unnest(c.j), pg_catalog.unnest(c.h)) u(j, h)
              JOIN mm ON mm.j = u.j AND mm.h = u.h AND mm.f = c.f
              CROSS JOIN LATERAL pg_catalog.unnest(mm.m) WITH ORDINALITY w(v, o)) AS m,
           (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', x.j, 'heure', x.h) ORDER BY x.j, x.h), '[]'::jsonb)
              FROM ROWS FROM (pg_catalog.unnest(c.j), pg_catalog.unnest(c.h)) x(j, h)) AS cren
      FROM (SELECT DISTINCT b.dh_jours AS j, b.dh_heures AS h, b.dh_fuseau AS f FROM b WHERE b.dh_id IS NOT NULL) c
  ), cd AS MATERIALIZED (
    SELECT c.j, c.h, c.f,
           (SELECT coalesce(pg_catalog.array_agg(w.v ORDER BY u.j, u.h, w.o), '{}'::integer[])
              FROM ROWS FROM (pg_catalog.unnest(c.j), pg_catalog.unnest(c.h), pg_catalog.unnest(c.f)) u(j, h, f)
              JOIN mm ON mm.j = u.j AND mm.h = u.h AND mm.f = u.f
              CROSS JOIN LATERAL pg_catalog.unnest(mm.m) WITH ORDINALITY w(v, o)) AS m
      FROM (SELECT DISTINCT b.da_j AS j, b.da_h AS h, b.da_f AS f FROM b WHERE b.da_j IS NOT NULL) c
  ), fz AS MATERIALIZED (
    SELECT t.f, private.moteur_fuseau_valide(t.f) AS v FROM (SELECT DISTINCT coalesce(b.dh_fuseau, b.h_fuseau) AS f FROM b) t
  ), eleves AS (
    SELECT 'eleve'::text AS sorte, b.pid AS id, b.household_id AS foyer, b.first_name AS prenom, b.last_name AS nom,
           b.immutable_id AS matricule,
           CASE b.st WHEN 'minor' THEN 'enfant' ELSE 'adulte' END AS type_public,
           b.gen AS genre, b.coh AS cohorte, b.coh_ordre AS cohorte_ordre, b.lang AS langue,
           b.niv AS niveau_declare, private.moteur_niveau_n(b.niv) AS niveau_n,
           b.en AS etape_niveau, b.ev AS etape_version, b.er AS etape_rang,
           fz.v AS fuseau,
           CASE WHEN b.dh_id IS NOT NULL AND coalesce(pg_catalog.cardinality(b.dh_jours), 0) > 0 THEN 'demande'
                WHEN coalesce(pg_catalog.cardinality(b.da_j), 0) > 0 THEN 'disponibilites'
                ELSE 'inconnu' END AS voeu_mode,
           CASE WHEN b.dh_id IS NOT NULL AND coalesce(pg_catalog.cardinality(b.dh_jours), 0) > 0 THEN cm.m
                WHEN coalesce(pg_catalog.cardinality(b.da_j), 0) > 0 THEN cd.m
                ELSE '{}'::integer[] END AS voeu_m,
           CASE WHEN b.dh_id IS NOT NULL THEN coalesce(cm.cren, '[]'::jsonb) ELSE '[]'::jsonb END AS voeu_creneaux,
           '{}'::text[] AS voeu_moments,
           b.photo, b.cl AS classe_actuelle, b.dem AS demande_le, b.valide AS compte_valide, b.inc AS incoherent,
           b.lang_sec AS langue_secours
      FROM b
      LEFT JOIN fz ON fz.f IS NOT DISTINCT FROM coalesce(b.dh_fuseau, b.h_fuseau)
      LEFT JOIN cm ON b.dh_id IS NOT NULL AND cm.j = b.dh_jours AND cm.h = b.dh_heures AND cm.f = b.dh_fuseau
      LEFT JOIN cd ON cd.j = b.da_j AND cd.h = b.da_h AND cd.f = b.da_f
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
           false AS photo, NULL::uuid AS classe_actuelle, c.recue_le AS demande_le, true AS compte_valide, false AS incoherent,
           a.langue_secours
      FROM public.candidature_apprenants a
      JOIN public.candidatures c ON c.id = a.candidature_id AND c.issue = 'en_cours'
      LEFT JOIN public.profiles hp ON hp.id = c.profile_id
      LEFT JOIN public.households hh ON hh.id = hp.household_id
      LEFT JOIN LATERAL (SELECT z.* FROM public.cohortes_age z
                          WHERE z.actif AND z.type_public = 'enfant' AND a.age BETWEEN z.age_min AND z.age_max_inclus
                          ORDER BY z.ordre LIMIT 1) k ON true
     WHERE a.profil_eleve_id IS NULL AND (pg_catalog.to_jsonb(a) ->> 'retire_le') IS NULL
       AND ((p_univers = 'ids' AND a.id = ANY (coalesce(p_apprenants, '{}'::uuid[])))
            OR (p_univers IN ('sans_classe', 'tous') AND NOT (c.profile_id IS NOT NULL AND c.profile_id = ANY ((SELECT private.moteur_comptes_test())::uuid[]))))
  )
  SELECT * FROM eleves UNION ALL SELECT * FROM appr;
END;
$function$;
$charge$; BEGIN IF pg_catalog.md5(t) <> '95dfa5788328ea8e0d35fd6a30d68e1f' THEN RAISE EXCEPTION 'morceau 3 : texte abime, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.cl_par_horaire_minutes()')) IS DISTINCT FROM '71dff96267bc68743673a4f5a0ffcda3' THEN
  RAISE EXCEPTION 'morceau 3 : le morceau 2 n''est pas installe, rien n''est installe'; END IF;
IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure('private.moteur_sujets(text,uuid[],uuid[])')) = '8831d6f3a8634bd4784f5ad388d48d4f' THEN
  RAISE EXCEPTION 'morceau 3 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
