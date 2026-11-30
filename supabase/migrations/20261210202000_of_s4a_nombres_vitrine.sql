-- GESTION-CLASSES OF-S4a (30/11/2026) : les nombres de la carte de la vitrine, cote serveur
-- (docs/current/GESTION-CLASSES/MOTEUR-OFFRE.md C.2 et C.3, amendes par ETUDE-DOMAINE.md 7, D9 et D10).
--
-- Ce que la carte de la famille lira :
--   * nb_enseignants : le nombre de personnes distinctes qui, pour CE creneau, CE public et la langue de la carte,
--     (1) sont recrutees (private.enseignant_recrute, compte actif, piece approuvee) OU ont une candidature d'enseignant
--     en cours a l'etape `verifications` (la definition de « candidat pret » d'OF-S1, 20261210198600) ;
--     (2) sont du genre de l'eleve (un homme pour un garcon ou un homme, une femme pour une fille ou une femme) ;
--     (3) ont declare le public de l'eleve (tranche d'age, ou adultes) ; un enseignant importe sans candidature n'a rien
--         declare : il couvre les quatre tranches (comme OF-S1) ;
--     (4) parlent la langue de la carte, l'arabe ne comptant jamais (D6) ;
--     (5) ont declare l'heure du creneau, la meme heure les jours du rythme, dans leur fuseau, convertie aux QUATRE
--         semaines de reference de private.moteur_lundis() (hiver et ete) : les minutes de semaine UTC doivent etre
--         egales les quatre semaines. Un candidat declare des heures COUVERTES : toutes les heures touchees par la seance
--         (deux pour 90 minutes) doivent l'etre ; un recrute declare des heures de DEBUT (weekly_availability) : l'heure
--         de debut suffit (c'est ce que lit le moteur enseignants_conseilles) ;
--     (6) ne sont pas deja occupees a cette heure par une classe active (chevauchement en minutes, aux quatre semaines) ;
--         la classe de la carte elle-meme ne compte pas comme une occupation (son enseignant se compte) ;
--     (7) pour un recrute : il a encore de la place (classes actives sous enseignant.classes_max, comme OF-S1), sauf pour
--         l'enseignant de la classe de la carte.
--     PLAFOND (MOTEUR-OFFRE C.2, « au-dela de 20 : Plus de 20 ») : le serveur rend au plus 21 ; 21 se lit « Plus de 20 ».
--     Le reste de C.2 (le nombre n'est montre qu'a partir de 3, « Des enseignants peuvent enseigner » pour 1 ou 2) est un
--     choix de MOTS : l'ecran le lit sur le nombre exact (0, 1, 2, 3 ... 20, 21).
--   * nb_langues et langues : le nombre et les codes des langues de cours (hors arabe) dans lesquelles ce creneau
--     aurait au moins un enseignant, pour ce public et ce genre ; l'ecran traduit les codes.
--   * Cles NULL (jamais un zero faux) quand le serveur ne peut pas calculer : eleve sans genre ou sans tranche d'age,
--     carte sans langue (nb_enseignants seulement).
--
-- GARDE-FOUS : aucun nom, aucun identifiant de personne, aucun nombre d'eleves ni de familles : ce sont des nombres
-- d'enseignants et des codes de langue. Une classe ne s'ouvre toujours qu'avec un enseignant RECRUTE : la porte du
-- placement (AR2, private.ge_placement_refus) n'est pas touchee, ni l'etat des cartes, ni le seuil d'ouverture (D13).
--
-- PERFORMANCE : un seul calcul en ensembles par PAGE de cartes (jamais un calcul par carte ni par candidat) : les heures
-- declarees sont lues une fois, chaque conversion de fuseau est faite une fois par combinaison distincte (jour, heure,
-- fuseau). Aucune vue materialisee : voir la mesure dans supabase/tests/scenarios_of_s4a.sql et dans la PR.
--
-- Retouche PAR ANCRAGE de private.vitrine_projeter (corps lu en production le 30/11/2026) : trois ancres, chacune
-- trouvee une seule fois, sinon la migration s'arrete. Aucun droit ne change. Sans BEGIN ni COMMIT de premier niveau.
-- Aucun caractere non ASCII dans le code. Aucun effacement.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.vitrine_projeter(jsonb,text,integer)',
    'private.enseignant_recrute(uuid)',
    'private.moteur_lundis()',
    'private.moteur_minutes_ref(date[],integer,integer,text)',
    'private.moteur_fuseau_valide(text)',
    'private.cand_indisponible(public.candidatures)',
    'app_private.classes_actives_enseignant(uuid,uuid)',
    'app_private.classes_max_par_enseignant()',
    'app_private.duree_seance_minutes(uuid,text)',
    'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'OF-S4a : % est absente (installer d''abord la vitrine VT-S1 et OF-S1)', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.of_nombres_cartes(uuid,jsonb)') IS NOT NULL
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure),
                          'nb_enseignants') > 0 THEN
    RAISE EXCEPTION 'OF-S4a : deja installee';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Le calcul : une page de cartes en entree, un objet {jeton: {nb_enseignants, nb_langues, langues}} en sortie
-- ---------------------------------------------------------------------------
-- p_cartes : tableau de {jeton, langue, groupe, creneaux:[{jour, heure, duree, fuseau}]} (la page rendue).
CREATE FUNCTION private.of_nombres_cartes(p_eleve uuid, p_cartes jsonb)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_lundis date[] := private.moteur_lundis();
  v_max integer := app_private.classes_max_par_enseignant();
  v_genre text;
  v_cohorte text;
  v_public text;
  v_res jsonb;
BEGIN
  IF p_eleve IS NULL OR p_cartes IS NULL OR pg_catalog.jsonb_typeof(p_cartes) <> 'array'
     OR pg_catalog.jsonb_array_length(p_cartes) = 0 THEN
    RETURN '{}'::jsonb;
  END IF;
  SELECT p.gender::text, sp.cohorte INTO v_genre, v_cohorte
    FROM public.profiles p
    JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
   WHERE p.id = p_eleve;
  v_public := CASE v_cohorte WHEN 'enfant_6_9' THEN '6_9' WHEN 'enfant_10_13' THEN '10_13'
                             WHEN 'ado_14_17' THEN '14_17' WHEN 'adulte_18_plus' THEN 'adultes' END;
  IF v_genre IS NULL OR v_public IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

  WITH
  lc AS (
    SELECT l.code FROM public.langues_cours l WHERE l.actif AND l.code <> 'ar'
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
           coalesce((z.x ->> 'duree')::integer, 60) AS duree
      FROM cartes c
      CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(
        CASE WHEN pg_catalog.jsonb_typeof(c.cren) = 'array' THEN c.cren ELSE '[]'::jsonb END) WITH ORDINALITY z(x, i)
      CROSS JOIN LATERAL pg_catalog.generate_series(0, (greatest(coalesce((z.x ->> 'duree')::integer, 60), 1) - 1) / 60) k(k)
     WHERE private.moteur_fuseau_valide(z.x ->> 'fuseau') IS NOT NULL
       AND (z.x ->> 'jour') ~ '^[1-7]$' AND (z.x ->> 'heure') ~ '^[0-9]{1,2}$'
  ),
  csm AS MATERIALIZED (
    SELECT s.*, private.moteur_minutes_ref(v_lundis, s.jour, s.h, s.tz) AS mins FROM cs s
  ),
  req AS (
    SELECT s.jeton, pg_catalog.count(*)::integer AS n_tout,
           pg_catalog.count(*) FILTER (WHERE s.k = 0)::integer AS n_debut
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
  mt AS MATERIALIZED (
    SELECT DISTINCT s.jeton, p.pid, p.kind, s.i, s.k
      FROM csm s
      JOIN cmin ON cmin.mins = s.mins
      JOIN ph p ON p.jour = cmin.jour AND p.h = cmin.h AND p.tz = cmin.tz
     WHERE p.kind = 'cand' OR s.k = 0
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
      JOIN rec_ok o ON o.pid = g.teacher_id
      CROSS JOIN LATERAL (
        SELECT a.j, a.h, coalesce(gc.duree_minutes::integer, app_private.duree_seance_minutes(g.offre_id, g.type_public)) AS d
          FROM (SELECT g.weekday::integer AS j, g.hour_local::integer AS h
                UNION SELECT c.weekday::integer, c.hour_local::integer
                        FROM public.groupe_creneaux c WHERE c.groupe_id = g.id) a
          LEFT JOIN public.groupe_creneaux gc ON gc.groupe_id = g.id AND gc.weekday = a.j AND gc.hour_local = a.h
         WHERE a.j IS NOT NULL AND a.h IS NOT NULL) s
     WHERE g.ended_at IS NULL AND g.etat = 'active' AND private.moteur_fuseau_valide(g.timezone_iana) IS NOT NULL
  ),
  busy AS (
    SELECT DISTINCT s.jeton, o.teacher_id AS pid
      FROM csm s
      JOIN occ o ON o.gid IS DISTINCT FROM s.groupe
     WHERE s.k = 0
       AND EXISTS (SELECT 1 FROM pg_catalog.generate_series(1, 4) r
                    WHERE ((s.mins[r] - o.mins[r]) % 10080 + 10080) % 10080 < o.d
                       OR ((o.mins[r] - s.mins[r]) % 10080 + 10080) % 10080 < s.duree)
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
$function$;
ALTER FUNCTION private.of_nombres_cartes(uuid, jsonb) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.of_nombres_cartes(uuid, jsonb) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- ---------------------------------------------------------------------------
-- 2. La liste blanche de la vitrine : trois cles de plus sur chaque carte (retouche par ancrage)
-- ---------------------------------------------------------------------------
CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'OF-S4a : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

DO $retouche$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
$a$  v_n integer;
BEGIN$a$,
$b$  v_n integer;
  v_nb jsonb;
BEGIN$b$,
    'declaration');
  -- Les nombres de la page, calcules UNE fois pour toutes ses cartes.
  v_def := pg_temp.remplacer(v_def,
$a$  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'carte', c.x ->> 'jeton',$a$,
$b$  v_nb := private.of_nombres_cartes(
            NULLIF(p_interne -> 'sujet' ->> 'id', '')::uuid,
            (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                      'jeton', q.x ->> 'jeton', 'langue', q.x ->> 'langue', 'groupe', q.x ->> 'groupe',
                      'creneaux', q.x -> 'source_creneaux') ORDER BY q.o), '[]'::jsonb)
               FROM (SELECT e0.x, e0.o FROM pg_catalog.jsonb_array_elements(p_interne -> 'cartes') WITH ORDINALITY e0(x, o)
                      WHERE e0.o > v_debut ORDER BY e0.o LIMIT p_taille) q));

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'carte', c.x ->> 'jeton',$b$,
    'calcul');
  v_def := pg_temp.remplacer(v_def,
$a$           'langue', c.x ->> 'langue',
$a$,
$b$           'langue', c.x ->> 'langue',
           'nb_enseignants', ((v_nb -> (c.x ->> 'jeton')) ->> 'nb_enseignants')::integer,
           'nb_langues', ((v_nb -> (c.x ->> 'jeton')) ->> 'nb_langues')::integer,
           'langues', v_nb -> (c.x ->> 'jeton') -> 'langues',
$b$,
    'cles');
  EXECUTE v_def;
END
$retouche$;

DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure := 'private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure;
  v_nb pg_catalog.regprocedure := 'private.of_nombres_cartes(uuid,jsonb)'::pg_catalog.regprocedure;
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_oid), 'nb_langues') = 0
     OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'OF-S4a : la retouche de vitrine_projeter n''est pas en place ou ses droits ont change';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_nb AND p.prosecdef
                   AND p.proowner = 'postgres'::pg_catalog.regrole AND p.proconfig @> ARRAY['search_path=""'])
     OR pg_catalog.has_function_privilege('anon', v_nb, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', v_nb, 'EXECUTE')
     OR pg_catalog.has_function_privilege('public', v_nb, 'EXECUTE') THEN
    RAISE EXCEPTION 'OF-S4a : droits ou attributs de of_nombres_cartes alteres';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'OF-S4a : anon peut executer vitrine_pour_eleve';
  END IF;
END
$postflight$;
