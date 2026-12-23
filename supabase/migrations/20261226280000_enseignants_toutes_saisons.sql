-- LE NOMBRE D'ENSEIGNANTS D'UN CRENEAU, QUEL QUE SOIT LEUR FUSEAU (23/12/2026). La vitrine ne comptait pas un enseignant
-- libre toute l'annee des qu'il avait declare ses heures dans un fuseau qui ne change pas d'heure comme celui de la
-- famille (La Mecque et Paris). Les familles voyaient trop peu d'enseignants, et des creneaux manquaient.
-- Une seule fonction, meme signature, memes droits, aucune ligne ecrite. Un nombre ne peut qu'augmenter. Un enseignant
-- libre une saison seulement n'est toujours pas compte. Rejouable.

DO $avant$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = pg_catalog.to_regprocedure('private.of_nombres_profil(text,text,jsonb)')
                    AND (pg_catalog.md5(p.prosrc) = '6306e77718e519e8c7f7f238d78d37ba' OR p.prosrc LIKE '%couv AS MATERIALIZED%')) THEN
    RAISE EXCEPTION 'nombre d''enseignants : la fonction n''est pas dans l''etat attendu';
  END IF;
END
$avant$;

CREATE OR REPLACE FUNCTION private.of_nombres_profil(p_genre text, p_cohorte text, p_cartes jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
 SET jit TO 'off'
AS $f$
DECLARE
  v_lundis date[] := private.moteur_lundis();
  v_max integer := app_private.classes_max_par_enseignant();
  v_genre text := CASE WHEN p_genre IN ('male', 'female') THEN p_genre END;
  v_public text := CASE p_cohorte WHEN 'enfant_6_9' THEN '6_9' WHEN 'enfant_10_13' THEN '10_13'
                                  WHEN 'ado_14_17' THEN '14_17' WHEN 'adulte_18_plus' THEN 'adultes' END;
  v_res jsonb;
BEGIN
  IF p_cartes IS NULL OR pg_catalog.jsonb_typeof(p_cartes) <> 'array' OR pg_catalog.jsonb_array_length(p_cartes) = 0
     OR v_genre IS NULL OR v_public IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

  WITH
  lc AS (
    -- GUIDE-PRIME (11/12/2026) : l'arabe est une langue de cours.
    SELECT l.code FROM public.langues_cours l WHERE l.actif
  ),
  cartes AS MATERIALIZED (
    SELECT c.x ->> 'jeton' AS jeton, c.x ->> 'langue' AS langue, g.teacher_id AS ens_carte,
           NULLIF(c.x ->> 'groupe', '')::uuid AS groupe, c.x -> 'creneaux' AS cren
      FROM pg_catalog.jsonb_array_elements(p_cartes) c(x)
      LEFT JOIN public.groupes g ON g.id = NULLIF(c.x ->> 'groupe', '')::uuid
  ),
  -- Une ligne par heure touchee par une seance de la carte (60 minutes : une ; 90 minutes : deux). k = 0 : l'heure de debut.
  cs AS MATERIALIZED (
    SELECT c.jeton, c.groupe, z.i, k.k,
           (z.x ->> 'jour')::integer AS jour, (z.x ->> 'heure')::integer + k.k AS h, z.x ->> 'fuseau' AS tz,
           coalesce((z.x ->> 'duree')::integer, 60) AS duree,
           CASE WHEN (z.x ->> 'minute') ~ '^[0-5]?[0-9]$' THEN (z.x ->> 'minute')::integer ELSE 0 END AS mi
      FROM cartes c
      CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(
        CASE WHEN pg_catalog.jsonb_typeof(c.cren) = 'array' THEN c.cren ELSE '[]'::jsonb END) WITH ORDINALITY z(x, i)
      CROSS JOIN LATERAL pg_catalog.generate_series(0, (greatest(coalesce((z.x ->> 'duree')::integer, 60), 1) - 1
                                                 + CASE WHEN (z.x ->> 'minute') ~ '^[0-5]?[0-9]$' THEN (z.x ->> 'minute')::integer ELSE 0 END)
                                                / 60) k(k)
     WHERE private.moteur_fuseau_valide(z.x ->> 'fuseau') IS NOT NULL
       AND (z.x ->> 'jour') ~ '^[1-7]$' AND (z.x ->> 'heure') ~ '^[0-9]{1,2}$'
  ),
  csm AS MATERIALIZED (
    SELECT s.*, private.moteur_minutes_ref(v_lundis, s.jour, s.h, s.tz) AS mins FROM cs s
  ),
  req AS (
    SELECT s.jeton, pg_catalog.count(*)::integer AS n_tout,
           pg_catalog.count(*) FILTER (WHERE s.k = 0 OR (s.k = 1 AND s.mi > 0))::integer AS n_debut
      FROM csm s GROUP BY s.jeton
  ),
  -- Les candidats prets : la definition d'OF-S1 (etape verifications, entretien a planifier, ni en pause, ni restreinte,
  -- ni indisponible, piece approuvee, debut possible connu), sans le filtre de lecture de la direction.
  cand AS MATERIALIZED (
    SELECT DISTINCT c.profile_id AS pid, r.reponses AS rep
      FROM public.candidatures c
      JOIN public.teacher_profiles tp ON tp.profile_id = c.profile_id AND tp.deleted_at IS NULL
      JOIN LATERAL (SELECT x.reponses FROM public.candidature_reponses x
                     WHERE x.candidature_id = c.id AND NOT x.brouillon
                     ORDER BY x.soumis_le DESC, x.id DESC LIMIT 1) r ON true
     WHERE c.type_code = 'enseignant' AND c.issue = 'en_cours' AND c.etape = 'verifications'
       AND c.etat = 'entretien_a_planifier' AND c.genre::text = v_genre AND c.profile_id IS NOT NULL
       AND tp.kyc_status = 'approved'
       AND NOT c.en_pause AND NOT c.restreinte AND NOT private.cand_indisponible(c)
       AND coalesce(r.reponses ->> 'debutPossible', '') <> 'inconnu'
       AND pg_catalog.jsonb_typeof(r.reponses -> 'publics') = 'array'
       AND (r.reponses -> 'publics') @> pg_catalog.jsonb_build_array(v_public)
  ),
  cand_langs AS (
    SELECT DISTINCT c.pid, l.v AS lang
      FROM cand c
      CROSS JOIN LATERAL pg_catalog.jsonb_array_elements_text(
        CASE WHEN pg_catalog.jsonb_typeof(c.rep -> 'languesExplication') = 'array'
             THEN c.rep -> 'languesExplication' ELSE '[]'::jsonb END) l(v)
      JOIN lc ON lc.code = l.v
  ),
  -- Les heures COUVERTES declarees par un candidat (jour ISO, heure entiere, fuseau du questionnaire).
  cand_slots AS MATERIALIZED (
    SELECT t.pid, (d.value ->> 'jour')::integer AS jour, h.h, t.tz
      FROM (SELECT c.pid, c.rep, private.moteur_fuseau_valide(c.rep ->> 'fuseauIana') AS tz FROM cand c) t
      CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(
        CASE WHEN pg_catalog.jsonb_typeof(t.rep -> 'disponibilitesDeclarees') = 'array'
             THEN t.rep -> 'disponibilitesDeclarees' ELSE '[]'::jsonb END) d
      CROSS JOIN LATERAL (SELECT coalesce(pg_catalog.jsonb_typeof(d.value) = 'object'
                                          AND (d.value ->> 'jour') ~ '^[1-7]$'
                                          AND (d.value ->> 'debut') ~ '^([01][0-9]|2[0-3]):'
                                          AND (d.value ->> 'fin') ~ '^(([01][0-9]|2[0-3])|24):', false) AS ok) g
      CROSS JOIN LATERAL pg_catalog.generate_series(
        CASE WHEN g.ok THEN pg_catalog.substr(d.value ->> 'debut', 1, 2)::integer ELSE 1 END,
        CASE WHEN g.ok THEN CASE WHEN pg_catalog.substr(d.value ->> 'fin', 1, 2)::integer = 0 THEN 24
                                 ELSE pg_catalog.substr(d.value ->> 'fin', 1, 2)::integer END - 1
             ELSE 0 END) h(h)
     WHERE t.tz IS NOT NULL
  ),
  -- Les enseignants recrutes : la definition d'OF-S1 (compte actif, acces valide, piece approuvee, private.enseignant_recrute).
  rec AS MATERIALIZED (
    SELECT p.id AS pid, coalesce(tp.languages, '{}'::text[]) AS langs,
           app_private.classes_actives_enseignant(p.id, NULL) < v_max AS place,
           (SELECT pg_catalog.array_agg(DISTINCT e.v)
              FROM public.candidature_reponses x
              JOIN public.candidatures k ON k.id = x.candidature_id
              CROSS JOIN LATERAL pg_catalog.jsonb_array_elements_text(
                CASE WHEN pg_catalog.jsonb_typeof(x.reponses -> 'publics') = 'array'
                     THEN x.reponses -> 'publics' ELSE '[]'::jsonb END) e(v)
             WHERE k.profile_id = p.id AND k.type_code = 'enseignant' AND NOT x.brouillon
               AND e.v IN ('6_9', '10_13', '14_17', 'adultes')
               AND x.id = (SELECT y.id FROM public.candidature_reponses y
                            WHERE y.candidature_id = k.id AND NOT y.brouillon
                            ORDER BY y.soumis_le DESC, y.id DESC LIMIT 1)) AS publics
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id AND tp.deleted_at IS NULL
     WHERE p.role = 'teacher'::public.app_role AND p.deleted_at IS NULL AND p.gender::text = v_genre
       AND p.account_status IN ('active'::public.account_status, 'provisional_active'::public.account_status)
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND tp.kyc_status = 'approved'
       AND CASE WHEN EXISTS (SELECT 1 FROM public.candidatures k0
                              WHERE k0.profile_id = p.id AND k0.type_code = 'enseignant' AND k0.etape <> 'confirmee')
                THEN false ELSE private.enseignant_recrute(p.id) END
  ),
  rec_ok AS MATERIALIZED (
    -- Un recrute sans tranche declaree couvre les quatre (donnee absente, neutre : comme OF-S1).
    SELECT r.pid, r.place FROM rec r WHERE r.publics IS NULL OR v_public = ANY (r.publics)
  ),
  rec_langs AS (
    SELECT DISTINCT r.pid, l.code AS lang FROM rec r JOIN rec_ok o ON o.pid = r.pid
      CROSS JOIN LATERAL pg_catalog.unnest(r.langs) u(v) JOIN lc l ON l.code = u.v
  ),
  ph AS MATERIALIZED (
    SELECT s.pid, 'cand'::text AS kind, s.jour, s.h, s.tz FROM cand_slots s
    UNION ALL
    SELECT w.profile_id, 'rec', w.weekday::integer, w.hour_local::integer, w.timezone_iana
      FROM public.weekly_availability w JOIN rec_ok o ON o.pid = w.profile_id
     WHERE private.moteur_fuseau_valide(w.timezone_iana) IS NOT NULL
  ),
  cmin AS MATERIALIZED (
    SELECT c.jour, c.h, c.tz, private.moteur_minutes_ref(v_lundis, c.jour, c.h, c.tz) AS mins
      FROM (SELECT DISTINCT p.jour, p.h, p.tz FROM ph p) c
  ),
  -- Qui couvre chaque heure distincte des seances. Une heure est couverte quand elle l'est a CHACUNE des semaines de
  -- reference, par une heure declaree qui peut differer d'une saison a l'autre : 18 h a Paris est 20 h a La Mecque
  -- l'hiver et 19 h l'ete. Avant le 23/12/2026, une seule heure declaree devait convenir toute l'annee, ce qu'un fuseau
  -- sans heure d'ete ne permet jamais.
  cr AS MATERIALIZED (
    SELECT c.jour, c.h, c.tz, u.r, u.m
      FROM cmin c CROSS JOIN LATERAL pg_catalog.unnest(c.mins) WITH ORDINALITY u(m, r)
  ),
  couv AS MATERIALIZED (
    SELECT x.mins, p.pid, p.kind
      FROM (SELECT DISTINCT s.mins FROM csm s) x
      CROSS JOIN LATERAL pg_catalog.unnest(x.mins) WITH ORDINALITY u(m, r)
      JOIN cr ON cr.r = u.r AND cr.m = u.m
      JOIN ph p ON p.jour = cr.jour AND p.h = cr.h AND p.tz = cr.tz
     GROUP BY x.mins, p.pid, p.kind
    HAVING pg_catalog.count(DISTINCT u.r) = pg_catalog.cardinality(x.mins)
  ),
  mt AS MATERIALIZED (
    SELECT s.jeton, c.pid, c.kind, s.i, s.k
      FROM csm s
      JOIN couv c ON c.mins = s.mins
     WHERE c.kind = 'cand' OR s.k = 0 OR (s.k = 1 AND s.mi > 0)
  ),
  ok AS (
    SELECT m.jeton, m.pid, m.kind
      FROM mt m JOIN req r ON r.jeton = m.jeton
     GROUP BY m.jeton, m.pid, m.kind, r.n_tout, r.n_debut
    HAVING pg_catalog.count(*) >= CASE WHEN m.kind = 'cand' THEN r.n_tout ELSE r.n_debut END
  ),
  -- Les heures prises par une classe active (les recrutes seulement : un candidat n'a pas de classe).
  occ AS MATERIALIZED (
    SELECT g.id AS gid, g.teacher_id, s.d,
           private.moteur_minutes_ref(v_lundis, s.j, s.h, g.timezone_iana) AS mins
      FROM public.groupes g
      CROSS JOIN LATERAL (
        SELECT a.j, a.h, coalesce(gc.duree_minutes::integer, app_private.duree_seance_minutes(g.offre_id, g.type_public)) AS d
          FROM (SELECT g.weekday::integer AS j, g.hour_local::integer AS h
                UNION SELECT c.weekday::integer, c.hour_local::integer
                        FROM public.groupe_creneaux c WHERE c.groupe_id = g.id) a
          LEFT JOIN public.groupe_creneaux gc ON gc.groupe_id = g.id AND gc.weekday = a.j AND gc.hour_local = a.h
         WHERE a.j IS NOT NULL AND a.h IS NOT NULL) s
     -- CY-S1 (01/12/2026) : une classe active d'un recrute, ou une classe qui attend et porte deja son enseignant
     -- (candidat ou recrute), occupe le creneau.
     WHERE g.ended_at IS NULL AND g.teacher_id IS NOT NULL
       AND ((g.etat = 'active' AND EXISTS (SELECT 1 FROM rec_ok o WHERE o.pid = g.teacher_id))
            OR g.etat = 'en_attente_enseignant')
       AND private.moteur_fuseau_valide(g.timezone_iana) IS NOT NULL
  ),
  busy AS (
    SELECT DISTINCT s.jeton, o.teacher_id AS pid
      FROM csm s
      JOIN occ o ON o.gid IS DISTINCT FROM s.groupe
     WHERE s.k = 0
       AND EXISTS (SELECT 1 FROM pg_catalog.generate_series(1, 4) r
                    WHERE (((s.mins[r] + s.mi) - o.mins[r]) % 10080 + 10080) % 10080 < o.d
                       OR ((o.mins[r] - (s.mins[r] + s.mi)) % 10080 + 10080) % 10080 < s.duree)
  ),
  elig AS (
    SELECT k.jeton, l.lang, k.pid
      FROM ok k
      JOIN (SELECT pid, lang FROM cand_langs UNION ALL SELECT pid, lang FROM rec_langs) l ON l.pid = k.pid
      JOIN cartes c ON c.jeton = k.jeton
     WHERE NOT EXISTS (SELECT 1 FROM busy b WHERE b.jeton = k.jeton AND b.pid = k.pid)
       AND (k.kind = 'cand'
            OR EXISTS (SELECT 1 FROM rec_ok o WHERE o.pid = k.pid AND (o.place OR o.pid IS NOT DISTINCT FROM c.ens_carte)))
  ),
  cnt AS (
    SELECT e.jeton, e.lang, pg_catalog.count(DISTINCT e.pid)::integer AS n FROM elig e GROUP BY e.jeton, e.lang
  )
  SELECT coalesce(pg_catalog.jsonb_object_agg(c.jeton, pg_catalog.jsonb_build_object(
           'nb_enseignants', CASE WHEN c.langue IS NULL THEN NULL
                                  ELSE least(coalesce((SELECT n.n FROM cnt n WHERE n.jeton = c.jeton AND n.lang = c.langue), 0), 21) END,
           'nb_langues', (SELECT pg_catalog.count(*)::integer FROM cnt n WHERE n.jeton = c.jeton),
           'langues', coalesce((SELECT pg_catalog.jsonb_agg(n.lang ORDER BY n.lang) FROM cnt n WHERE n.jeton = c.jeton),
                               '[]'::jsonb))), '{}'::jsonb)
    INTO v_res
    FROM cartes c;
  RETURN v_res;
END;
$f$;

DO $apres$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'private.of_nombres_profil(text,text,jsonb)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.of_nombres_profil(text,text,jsonb)', 'EXECUTE') THEN
    RAISE EXCEPTION 'nombre d''enseignants : droits inattendus';
  END IF;
END
$apres$;
