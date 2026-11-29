-- GESTION-CLASSES OF-S1 (29/11/2026) : la lecture de l'offre et la liste "Entretiens a faire en premier", pour la
-- direction (docs/current/GESTION-CLASSES/MOTEUR-OFFRE.md, section M.2, M.4, M.6, M.7 point 3, M.8).
--
-- Pourquoi : en production, 4 enseignants recrutes (tous des hommes), 369 candidats prets qui n'attendent plus que
-- l'entretien (63 femmes, 306 hommes), aucun entretien jamais planifie, 11 eleves sans classe. Aucune classe de filles
-- ou de femmes ne peut ouvrir sans l'entretien d'une candidate. Cette lecture dit a la direction quels candidats
-- debloqueraient le plus de demande reelle.
--
-- Ce lot est ADDITIF et en LECTURE : une fonction publique (public.entretiens_a_faire) et deux aides privees
-- (private.of_couverture, private.of_cote). Aucune table, aucune ecriture, aucune donnee de personne touchee, aucune
-- fonction existante retouchee (0 CREATE OR REPLACE sur un objet qui existe). Aucun calcul d'argent, aucun revenu
-- montre. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII. Mots d'effacement : 0.
--
-- Reutilise, sans les recopier :
--   * private.enseignant_recrute(uuid) (CL-S1, 20261210198500) : la seule regle du recrutement ;
--   * private.mission_acteur / mission_est_direction / mission_droit_dossier / mission_droit (BE-2a) : la porte de
--     lecture des candidatures (direction active du bon cote, super-admin, ou porteur de mission) ; AUCUNE capacite
--     du catalogue GE (private.capacites_catalogue) ne couvre le recrutement : la capacite de lire un dossier de
--     candidature est celle de public.capacites_candidatures (peutLire), que lister_candidatures applique deja ;
--   * private.moteur_sujets (les eleves sans classe et les apprenants de demandes en cours : memes personnes, memes
--     voeux que les moteurs), private.moteur_minutes_ref / moteur_minutes_du_jour / moteur_lundis / moteur_reglage /
--     moteur_fuseau_valide (le temps des moteurs : quatre semaines de reference) ;
--   * private.entretien_creneaux_ouverts_pour, private.candidature_langues, public.planifier_entretien et
--     public.ouvrir_creneau_entretien (V1-a, V1-b) : le geste de planification EXISTE ; la liste rend de quoi
--     l'ouvrir (identifiant, version, cote, langues, creneaux ouverts), jamais un second circuit ;
--   * private.cand_ligne_json : le nom tel que la direction le voit dans la liste des candidatures.
--
-- Regles lues dans MOTEUR-OFFRE.md :
--   * Un candidat "pret" : candidature d'enseignant en cours, etape verifications, etat entretien_a_planifier, ni en
--     pause, ni restreinte, ni indisponible, piece approuvee, debut possible connu (M.2). Un recrute (private.
--     enseignant_recrute) n'est jamais liste : seule une candidature non confirmee entre ici.
--   * Un segment est un cote (garcons, filles, hommes, femmes), une tranche d'age (cohortes_age) et une langue de
--     cours. Le genre de l'enseignant est celui du cote, sans exception (T) : un homme ne debloque jamais un segment de
--     filles ou de femmes.
--   * L'arabe n'est pas une langue de cours (D6, decision du 22/10) : ni pour le candidat, ni pour la demande. Une
--     demande dont la premiere langue est l'arabe est comptee a part (hors_langue_de_cours), jamais rangee.
--   * Demande latente (M.6, point 8) : la demande d'un segment est celle des personnes en attente (eleves sans classe
--     et apprenants d'une demande en cours) dans leur PREMIERE langue (langue demandee, sinon langue de la fiche),
--     plus celle des eleves deja places dans une autre langue que la premiere (demande latente de la premiere).
--   * Ordre (M.7 point 3) : (a) le segment a des personnes qui attendent et aucun recrute ne l'enseigne, les femmes
--     d'abord pour les filles et les femmes ; (b) la demande vient de personnes en attente dans cette langue (et non
--     de la seule demande latente) ; (c) les heures du candidat couvrent celles des familles (toutes, une partie, aucune
--     donnee, aucune couverte) ; (d) l'anciennete de la candidature. Le nombre de personnes d'un segment est rendu
--     pour que l'ecran le montre ; il ne classe pas (la regle de M.7 n'en fait pas une cle).
--   * Les heures declarees des candidats sont des heures COUVERTES par une seance, dans le fuseau du questionnaire
--     (fuseauIana, confirme par la personne) : pour des adultes (90 minutes), l'heure suivante doit l'etre aussi.
--
-- Donnees reelles (lecture seule, 29/11) : les familles ne donnent presque aucune heure (aucune demande d'horaire,
-- trois apprenants avec des "moments", aucune disponibilite d'eleve). La couverture des heures vaut donc presque
-- toujours "non_donnees", une donnee absente est neutre et DITE (M.1, principe 4). Elle ne bloque ni ne classe a tort.
--
-- Performance : un seul calcul borne, sans boucle sur la liste ; la couverture n'est evaluee que pour les paires
-- (candidat, segment) dont le segment porte des heures. Mesures dans supabase/tests/scenarios_of_s1_entretiens.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.enseignant_recrute(uuid)',
    'private.mission_acteur()',
    'private.mission_est_direction()',
    'private.mission_porteuse()',
    'private.mission_droit_dossier(uuid,text)',
    'private.mission_droit(uuid,text)',
    'private.moteur_sujets(text,uuid[],uuid[])',
    'private.moteur_lundis()',
    'private.moteur_reglage(text,jsonb)',
    'private.moteur_minutes_ref(date[],integer,integer,text)',
    'private.moteur_minutes_du_jour(date[],integer,integer,text,text)',
    'private.moteur_fuseau_valide(text)',
    'private.entretien_creneaux_ouverts_pour(public.candidatures)',
    'private.candidature_langues(uuid)',
    'private.cand_indisponible(public.candidatures)',
    'private.cand_ligne_json(public.candidatures)',
    'public.planifier_entretien(uuid,timestamptz,integer,uuid[],integer,text)',
    'public.app_role()',
    'public.app_account_valid()'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'OF-S1 : % est absente, installer d''abord CL-S1 (20261210198500) et les moteurs', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('public.entretiens_a_faire(integer,uuid)') IS NOT NULL
     OR pg_catalog.to_regprocedure('private.of_couverture(jsonb,text,jsonb)') IS NOT NULL
     OR pg_catalog.to_regprocedure('private.of_cote(text,text)') IS NOT NULL THEN
    RAISE EXCEPTION 'OF-S1 : deja installee';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Le cote d'une personne (garcons, filles, hommes, femmes) : une seule regle, ecrite ici
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.of_cote(p_genre text, p_type_public text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN p_genre = 'male' AND p_type_public = 'enfant' THEN 'garcons'
    WHEN p_genre = 'female' AND p_type_public = 'enfant' THEN 'filles'
    WHEN p_genre = 'male' AND p_type_public = 'adulte' THEN 'hommes'
    WHEN p_genre = 'female' AND p_type_public = 'adulte' THEN 'femmes'
  END;
$function$;
ALTER FUNCTION private.of_cote(text, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.of_cote(text, text) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- ---------------------------------------------------------------------------
-- 2. La couverture des heures : les heures declarees d'un candidat face a celles des familles d'un segment
-- ---------------------------------------------------------------------------
-- p_rep : les reponses du candidat (disponibilitesDeclarees, fuseauIana).
-- p_cohorte : la tranche du segment (une seance d'adultes touche deux heures).
-- p_personnes : un tableau d'objets {mode, m, mo, f} : mode 'demande' ou 'disponibilites' (m : les minutes de semaine UTC
--   des quatre semaines de reference) ou 'moments' (mo : matin, apres_midi, soir ; f : le fuseau de la famille).
-- Rend : 'toutes' (chaque personne qui a donne des heures est couverte), 'une_partie', 'aucune' (des heures donnees, aucune
-- couverte), 'non_donnees' (aucune heure donnee par les familles, ou fuseau du candidat illisible : rien a comparer).
-- Une personne qui a donne ses disponibilites (et non un voeu) est couverte des qu'une heure se recoupe ; un voeu doit
-- l'etre en entier ; un "moment" est couvert quand au moins trois jours de la semaine y ont une heure declaree.
CREATE FUNCTION private.of_couverture(p_rep jsonb, p_cohorte text, p_personnes jsonb)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_lundis date[] := private.moteur_lundis();
  v_tz text := private.moteur_fuseau_valide(p_rep ->> 'fuseauIana');
  v_def jsonb := private.moteur_reglage('moteur.horaire.moments');
  v_set integer[] := '{}'::integer[];
  v_js integer[] := '{}'::integer[];
  v_hs integer[] := '{}'::integer[];
  v_d jsonb;
  v_p jsonb;
  v_jour integer;
  v_a integer;
  v_b integer;
  v_h integer;
  v_m integer;
  v_i integer;
  v_k integer;
  v_fam text;
  v_mo text;
  v_masques integer[];
  v_moments text[];
  v_n integer := 0;
  v_tout integer := 0;
  v_un integer := 0;
  v_ok integer;
  v_tot integer;
  v_min integer[];
  v_adulte boolean := p_cohorte = 'adulte_18_plus';
BEGIN
  IF v_tz IS NULL
     OR pg_catalog.jsonb_typeof(p_personnes) IS DISTINCT FROM 'array'
     OR pg_catalog.jsonb_array_length(p_personnes) = 0 THEN
    RETURN 'non_donnees';
  END IF;

  -- Les heures declarees du candidat : une entree par heure entiere couverte.
  IF pg_catalog.jsonb_typeof(p_rep -> 'disponibilitesDeclarees') = 'array' THEN
    FOR v_d IN SELECT x FROM pg_catalog.jsonb_array_elements(p_rep -> 'disponibilitesDeclarees') x LOOP
      BEGIN
        v_jour := (v_d ->> 'jour')::integer;
        v_a := pg_catalog.substr(v_d ->> 'debut', 1, 2)::integer;
        v_b := pg_catalog.substr(v_d ->> 'fin', 1, 2)::integer;
        IF v_b = 0 THEN v_b := 24; END IF;
      EXCEPTION WHEN OTHERS THEN
        CONTINUE;
      END;
      IF v_jour NOT BETWEEN 1 AND 7 OR v_a NOT BETWEEN 0 AND 23 OR v_b NOT BETWEEN 1 AND 24 THEN
        CONTINUE;
      END IF;
      FOR v_h IN v_a .. v_b - 1 LOOP
        v_js := pg_catalog.array_append(v_js, v_jour);
        v_hs := pg_catalog.array_append(v_hs, v_h);
        v_set := v_set || private.moteur_minutes_ref(v_lundis, v_jour, v_h, v_tz);
      END LOOP;
    END LOOP;
  END IF;

  FOR v_p IN SELECT x FROM pg_catalog.jsonb_array_elements(p_personnes) x LOOP
    v_ok := 0;
    v_tot := 0;
    IF v_p ->> 'mode' IN ('demande', 'disponibilites')
       AND pg_catalog.jsonb_typeof(v_p -> 'm') = 'array' AND pg_catalog.jsonb_array_length(v_p -> 'm') > 0 THEN
      FOR v_m IN SELECT e::integer FROM pg_catalog.jsonb_array_elements_text(v_p -> 'm') e LOOP
        v_tot := v_tot + 1;
        -- Une seance d'adultes touche aussi l'heure suivante.
        IF v_m = ANY (v_set) AND (NOT v_adulte OR ((v_m + 60) % 10080) = ANY (v_set)) THEN
          v_ok := v_ok + 1;
        END IF;
      END LOOP;
      v_n := v_n + 1;
      IF (v_p ->> 'mode' = 'disponibilites' AND v_ok > 0) OR (v_p ->> 'mode' = 'demande' AND v_ok = v_tot) THEN
        v_tout := v_tout + 1;
      ELSIF v_ok > 0 THEN
        v_un := v_un + 1;
      END IF;
    ELSIF v_p ->> 'mode' = 'moments'
          AND pg_catalog.jsonb_typeof(v_p -> 'mo') = 'array' AND pg_catalog.jsonb_array_length(v_p -> 'mo') > 0
          AND private.moteur_fuseau_valide(v_p ->> 'f') IS NOT NULL THEN
      v_fam := v_p ->> 'f';
      -- Un seul passage sur les heures declarees : pour chaque moment de la personne, les jours (masque de 7 bits) ou
      -- une heure declaree tombe dans la fenetre du moment, a l'heure locale de la famille.
      v_masques := '{}'::integer[];
      v_moments := '{}'::text[];
      FOR v_mo IN SELECT e FROM pg_catalog.jsonb_array_elements_text(v_p -> 'mo') e LOOP
        IF v_def ? v_mo THEN
          v_moments := pg_catalog.array_append(v_moments, v_mo);
          v_masques := pg_catalog.array_append(v_masques, 0);
        END IF;
      END LOOP;
      v_tot := coalesce(pg_catalog.cardinality(v_moments), 0);
      IF v_tot > 0 THEN
        FOR v_i IN 1 .. coalesce(pg_catalog.cardinality(v_js), 0) LOOP
          v_min := private.moteur_minutes_du_jour(v_lundis, v_js[v_i], v_hs[v_i], v_tz, v_fam);
          FOR v_k IN 1 .. v_tot LOOP
            IF EXISTS (SELECT 1 FROM pg_catalog.unnest(v_min) u
                        WHERE u::numeric >= (v_def -> v_moments[v_k] ->> 0)::numeric * 60
                          AND u::numeric < (v_def -> v_moments[v_k] ->> 1)::numeric * 60) THEN
              v_masques[v_k] := v_masques[v_k] | (1 << (v_js[v_i] - 1));
            END IF;
          END LOOP;
        END LOOP;
        FOR v_k IN 1 .. v_tot LOOP
          -- Au moins trois jours differents (nombre de bits du masque).
          IF pg_catalog.length(pg_catalog.replace((v_masques[v_k])::bit(7)::text, '0', '')) >= 3 THEN
            v_ok := v_ok + 1;
          END IF;
        END LOOP;
        v_n := v_n + 1;
        IF v_ok = v_tot THEN
          v_tout := v_tout + 1;
        ELSIF v_ok > 0 THEN
          v_un := v_un + 1;
        END IF;
      END IF;
    END IF;
  END LOOP;

  IF v_n = 0 THEN RETURN 'non_donnees'; END IF;
  IF v_tout = v_n THEN RETURN 'toutes'; END IF;
  IF v_tout + v_un > 0 THEN RETURN 'une_partie'; END IF;
  RETURN 'aucune';
END;
$function$;
ALTER FUNCTION private.of_couverture(jsonb, text, jsonb) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.of_couverture(jsonb, text, jsonb) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- ---------------------------------------------------------------------------
-- 3. La lecture de la direction : "Entretiens a faire en premier"
-- ---------------------------------------------------------------------------
-- p_limite : 10 par defaut, 50 au plus (limite serveur, rendue dans "limite").
-- p_curseur : l'identifiant de candidature de la derniere ligne recue (rendu dans "suivant") ; un curseur qui n'est
--   plus dans la liste rend {"erreur": "curseur_perime"} : l'ecran reprend au debut.
-- Rend un objet : totaux (en-tete), lignes, suivant, limite, vide, raisonVide.
CREATE FUNCTION public.entretiens_a_faire(p_limite integer DEFAULT 10, p_curseur uuid DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_lecteur uuid;
  v_genre public.gender;
  v_super boolean;
  v_direction boolean;
  v_limite integer := least(greatest(coalesce(p_limite, 10), 1), 50);
  v_res jsonb;
  v_suivant uuid;
BEGIN
  IF NOT coalesce((public.app_role() = 'admin' OR private.mission_porteuse()) AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'entretiens a faire reserves a la direction active' USING ERRCODE = '42501';
  END IF;
  SELECT l.profile_id, l.genre, l.super_admin INTO v_lecteur, v_genre, v_super
    FROM private.mission_acteur() l;
  IF v_lecteur IS NULL OR NOT (coalesce(v_super, false) OR v_genre IS NOT NULL) THEN
    RAISE EXCEPTION 'genre du lecteur inconnu : aucune candidature lisible tant qu''il n''est pas renseigne'
      USING ERRCODE = '42501';
  END IF;
  v_super := coalesce(v_super, false);
  v_direction := private.mission_est_direction();

  WITH
  lc AS (
    -- Les langues de cours : actives, sauf l'arabe (D6, decision du 22/10).
    SELECT l.code FROM public.langues_cours l WHERE l.actif AND l.code <> 'ar'
  ),
  pub AS (
    SELECT v.p AS code_public, v.coh AS cohorte
      FROM (VALUES ('6_9', 'enfant_6_9'), ('10_13', 'enfant_10_13'),
                   ('14_17', 'ado_14_17'), ('adultes', 'adulte_18_plus')) v(p, coh)
  ),
  cand AS MATERIALIZED (
    SELECT c.id, c.genre::text AS genre, c.recue_le, r.reponses AS rep
      FROM public.candidatures c
      JOIN public.teacher_profiles tp ON tp.profile_id = c.profile_id AND tp.deleted_at IS NULL
      JOIN LATERAL (SELECT x.reponses FROM public.candidature_reponses x
                     WHERE x.candidature_id = c.id AND NOT x.brouillon
                     ORDER BY x.soumis_le DESC, x.id DESC LIMIT 1) r ON true
     WHERE c.type_code = 'enseignant' AND c.issue = 'en_cours' AND c.etape = 'verifications'
       AND c.etat = 'entretien_a_planifier'
       AND NOT c.en_pause AND NOT c.restreinte AND NOT private.cand_indisponible(c)
       AND tp.kyc_status = 'approved'
       AND coalesce(r.reponses ->> 'debutPossible', '') <> 'inconnu'
       AND (v_super OR c.genre = v_genre)
       AND (v_direction OR private.mission_droit_dossier(c.id, 'planifier_entretien'))
  ),
  cand_l AS (
    SELECT c.id, pg_catalog.array_agg(DISTINCT e.v) AS langs
      FROM cand c
      CROSS JOIN LATERAL pg_catalog.jsonb_array_elements_text(
        CASE WHEN pg_catalog.jsonb_typeof(c.rep -> 'languesExplication') = 'array'
             THEN c.rep -> 'languesExplication' ELSE '[]'::jsonb END) e(v)
      JOIN lc ON lc.code = e.v
     GROUP BY c.id
  ),
  cand_p AS (
    SELECT c.id, pg_catalog.array_agg(DISTINCT pub.cohorte) AS cohortes
      FROM cand c
      CROSS JOIN LATERAL pg_catalog.jsonb_array_elements_text(
        CASE WHEN pg_catalog.jsonb_typeof(c.rep -> 'publics') = 'array'
             THEN c.rep -> 'publics' ELSE '[]'::jsonb END) e(v)
      JOIN pub ON pub.code_public = e.v
     GROUP BY c.id
  ),
  rec AS (
    -- Les enseignants recrutes (private.enseignant_recrute) : compte actif, piece approuvee. Un enseignant importe sans
    -- candidature ne declare pas ses publics : une donnee absente est neutre, il couvre les quatre tranches.
    SELECT p.id, p.gender::text AS genre,
           coalesce((SELECT pg_catalog.array_agg(DISTINCT l.code) FROM lc l WHERE l.code = ANY (tp.languages)),
                    '{}'::text[]) AS langs,
           coalesce((SELECT pg_catalog.array_agg(DISTINCT pub.cohorte)
                       FROM public.candidature_reponses x
                       JOIN public.candidatures k ON k.id = x.candidature_id
                       CROSS JOIN LATERAL pg_catalog.jsonb_array_elements_text(
                         CASE WHEN pg_catalog.jsonb_typeof(x.reponses -> 'publics') = 'array'
                              THEN x.reponses -> 'publics' ELSE '[]'::jsonb END) e(v)
                       JOIN pub ON pub.code_public = e.v
                      WHERE k.profile_id = p.id AND k.type_code = 'enseignant' AND NOT x.brouillon
                        AND x.id = (SELECT y.id FROM public.candidature_reponses y
                                     WHERE y.candidature_id = k.id AND NOT y.brouillon
                                     ORDER BY y.soumis_le DESC, y.id DESC LIMIT 1)),
                    (SELECT pg_catalog.array_agg(pub.cohorte) FROM pub)) AS cohortes
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id AND tp.deleted_at IS NULL
     WHERE p.role = 'teacher'::public.app_role AND p.deleted_at IS NULL AND p.gender IS NOT NULL
       AND p.account_status IN ('active'::public.account_status, 'provisional_active'::public.account_status)
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND tp.kyc_status = 'approved'
       AND private.enseignant_recrute(p.id)
  ),
  attente AS MATERIALIZED (
    -- Les personnes qui attendent une classe : leur PREMIERE langue (langue demandee, sinon la langue de la fiche).
    SELECT s.id, s.genre, s.type_public, s.cohorte,
           coalesce(a.langue_demandee, s.langue) AS langue,
           CASE WHEN s.voeu_mode IN ('demande', 'disponibilites') AND pg_catalog.cardinality(s.voeu_m) > 0
                  THEN pg_catalog.jsonb_build_object('mode', s.voeu_mode, 'm', pg_catalog.to_jsonb(s.voeu_m))
                WHEN s.voeu_mode = 'moments' AND pg_catalog.cardinality(s.voeu_moments) > 0 AND s.fuseau IS NOT NULL
                  THEN pg_catalog.jsonb_build_object('mode', 'moments', 'mo', pg_catalog.to_jsonb(s.voeu_moments),
                                                     'f', s.fuseau)
           END AS heures
      FROM private.moteur_sujets('sans_classe') s
      LEFT JOIN LATERAL (
        SELECT x.langue_demandee
          FROM public.candidature_apprenants x
         WHERE ((s.sorte = 'apprenant' AND x.id = s.id)
                OR (s.sorte = 'eleve' AND x.profil_eleve_id = s.id AND x.retire_le IS NULL))
         ORDER BY x.cree_le DESC, x.id LIMIT 1) a ON true
     WHERE s.compte_valide
  ),
  latente AS (
    -- Les eleves deja places dans une autre langue que leur premiere : demande latente de la premiere (M.6, point 8).
    SELECT a.profil_eleve_id AS id, p.gender::text AS genre,
           CASE sp.student_type WHEN 'minor'::public.student_type THEN 'enfant' ELSE 'adulte' END AS type_public,
           sp.cohorte, a.langue_demandee AS langue
      FROM public.candidature_apprenants a
      JOIN public.profiles p ON p.id = a.profil_eleve_id AND p.deleted_at IS NULL
      JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
     WHERE a.retire_le IS NULL AND a.langue_demandee IS NOT NULL AND sp.langue_cours IS NOT NULL
       AND a.langue_demandee <> sp.langue_cours
       AND EXISTS (SELECT 1 FROM public.groupe_membres g WHERE g.student_id = p.id AND g.left_at IS NULL)
  ),
  personnes AS (
    SELECT t.id, t.genre, private.of_cote(t.genre, t.type_public) AS cote, t.cohorte, t.langue, t.heures,
           'attente'::text AS sorte
      FROM attente t
    UNION ALL
    SELECT t.id, t.genre, private.of_cote(t.genre, t.type_public), t.cohorte, t.langue, NULL::jsonb, 'latente'::text
      FROM latente t
  ),
  classables AS (
    SELECT t.* FROM personnes t
     WHERE t.cote IS NOT NULL AND t.cohorte IS NOT NULL AND t.langue IN (SELECT code FROM lc)
  ),
  seg AS (
    SELECT z.cote, z.genre AS genre_ens, z.cohorte, z.langue,
           pg_catalog.count(*) FILTER (WHERE z.sorte = 'attente')::integer AS attente,
           pg_catalog.count(*) FILTER (WHERE z.sorte = 'latente')::integer AS latente,
           pg_catalog.jsonb_agg(z.heures) FILTER (WHERE z.heures IS NOT NULL) AS heures
      FROM classables z
     GROUP BY z.cote, z.genre, z.cohorte, z.langue
  ),
  seg_rec AS MATERIALIZED (
    SELECT s.*,
           (SELECT pg_catalog.count(*) FROM rec r
             WHERE r.genre = s.genre_ens AND s.langue = ANY (r.langs) AND s.cohorte = ANY (r.cohortes))::integer AS recrutes
      FROM seg s
  ),
  paires AS MATERIALIZED (
    SELECT c.id, c.genre, c.recue_le, s.cote, s.cohorte, s.langue, s.attente, s.latente, s.recrutes,
           CASE WHEN s.heures IS NULL THEN 'non_donnees'
                ELSE private.of_couverture(c.rep, s.cohorte, s.heures) END AS couverture
      FROM cand c
      JOIN cand_l cl ON cl.id = c.id
      JOIN cand_p cp ON cp.id = c.id
      JOIN seg_rec s ON s.genre_ens = c.genre AND s.langue = ANY (cl.langs) AND s.cohorte = ANY (cp.cohortes)
  ),
  paires_r AS MATERIALIZED (
    SELECT p.*,
           pg_catalog.row_number() OVER (
             PARTITION BY p.id
             ORDER BY (p.recrutes = 0) DESC, (p.attente > 0) DESC,
                      CASE p.couverture WHEN 'toutes' THEN 0 WHEN 'une_partie' THEN 1
                                        WHEN 'non_donnees' THEN 2 ELSE 3 END,
                      (p.attente + p.latente) DESC, p.cote, p.cohorte, p.langue) AS ordre
      FROM paires p
  ),
  principal AS (
    SELECT p.* FROM paires_r p WHERE p.ordre = 1
  ),
  classes AS (
    SELECT p.id,
           pg_catalog.row_number() OVER (
             ORDER BY (p.recrutes = 0) DESC,
                      (p.genre = 'female') DESC,
                      (p.attente > 0) DESC,
                      CASE p.couverture WHEN 'toutes' THEN 0 WHEN 'une_partie' THEN 1
                                        WHEN 'non_donnees' THEN 2 ELSE 3 END,
                      p.recue_le, p.id)::integer AS rang
      FROM principal p
  ),
  debloque AS (
    SELECT p.id,
           pg_catalog.jsonb_agg(
             pg_catalog.jsonb_build_object(
               'segment', p.cote || ':' || p.cohorte || ':' || p.langue,
               'cote', p.cote, 'tranche', p.cohorte, 'langue', p.langue,
               'enAttente', p.attente, 'demandeLatente', p.latente, 'recrutes', p.recrutes,
               'couvertureHeures', p.couverture)
             ORDER BY p.ordre) FILTER (WHERE p.ordre <= 5) AS segments,
           pg_catalog.count(*)::integer AS nb_segments,
           pg_catalog.sum(p.attente + p.latente)::integer AS personnes
      FROM paires_r p
     GROUP BY p.id
  ),
  stats AS (
    SELECT pg_catalog.count(*)::integer AS prets,
           pg_catalog.count(*) FILTER (WHERE c.genre = 'female')::integer AS femmes,
           pg_catalog.count(*) FILTER (WHERE c.genre = 'male')::integer AS hommes,
           (SELECT pg_catalog.count(*)::integer FROM classes) AS utiles
      FROM cand c
  ),
  dem AS (
    SELECT (SELECT pg_catalog.count(*)::integer FROM attente) AS en_attente,
           (SELECT pg_catalog.count(*)::integer FROM latente) AS latentes,
           (SELECT pg_catalog.count(*)::integer FROM personnes t WHERE t.sorte = 'attente'
               AND t.langue IS NOT NULL AND t.langue NOT IN (SELECT code FROM lc)) AS hors_langue,
           (SELECT pg_catalog.count(*)::integer FROM personnes t WHERE t.sorte = 'attente'
               AND (t.cote IS NULL OR t.cohorte IS NULL OR t.langue IS NULL)) AS sans_segment
  ),
  plan AS (
    SELECT (SELECT pg_catalog.count(*)::integer FROM public.candidatures k
             WHERE k.type_code = 'enseignant' AND k.issue = 'en_cours' AND k.etat = 'entretien_planifie'
               AND (v_super OR k.genre = v_genre)) AS planifies,
           (SELECT pg_catalog.count(*)::integer FROM public.entretiens e
              JOIN public.candidatures k ON k.id = e.candidature_id
             WHERE k.type_code = 'enseignant' AND (v_super OR k.genre = v_genre)) AS deja_planifies,
           (SELECT pg_catalog.count(*)::integer FROM public.entretien_creneaux n
             WHERE n.session_id IS NULL AND n.annule_le IS NULL AND n.debut > pg_catalog.now()
               AND (v_super OR n.cote = v_genre)) AS creneaux_libres
  )
  ,
  cur AS (
    SELECT cl.rang FROM classes cl WHERE cl.id = p_curseur
  ),
  page AS (
    SELECT cl.rang, cl.id
      FROM classes cl
     WHERE cl.rang > coalesce((SELECT cu.rang FROM cur cu), 0)
     ORDER BY cl.rang
     LIMIT v_limite + 1
  ),
  lignes AS (
    SELECT pg.rang, pg.id,
           pg_catalog.jsonb_build_object(
             'rang', pg.rang,
             'candidat', pg_catalog.jsonb_build_object(
               'id', k.id, 'reference', k.reference, 'genre', k.genre::text,
               'nomComplet', (private.cand_ligne_json(k)) -> 'nomComplet',
               'nomLatin', (private.cand_ligne_json(k)) -> 'nomLatin'),
             'langues', pg_catalog.to_jsonb(cl2.langs),
             'principal', d.segments -> 0,
             'debloque', d.segments,
             'nbSegments', d.nb_segments,
             'personnesDebloquees', d.personnes,
             'ancienneteJours', pg_catalog.floor(extract(epoch FROM pg_catalog.now() - k.recue_le) / 86400)::integer,
             'planification', pg_catalog.jsonb_build_object(
               'candidatureId', k.id, 'version', k.version, 'cote', k.genre::text,
               'langues', pg_catalog.to_jsonb(private.candidature_langues(k.id)),
               'creneauxOuverts', private.entretien_creneaux_ouverts_pour(k),
               'peutPlanifier', private.mission_droit(k.id, 'planifier_entretien'),
               'gestes', pg_catalog.jsonb_build_array('planifier_entretien', 'ouvrir_creneau_entretien'))) AS j
      FROM page pg
      JOIN public.candidatures k ON k.id = pg.id
      JOIN debloque d ON d.id = pg.id
      JOIN cand_l cl2 ON cl2.id = pg.id
  )
  SELECT pg_catalog.jsonb_build_object(
           'totaux', pg_catalog.jsonb_build_object(
             'enAttenteEntretien', st.prets, 'femmes', st.femmes, 'hommes', st.hommes,
             'candidatsUtiles', st.utiles,
             'entretiensPlanifies', pl.planifies, 'entretiensDejaPlanifies', pl.deja_planifies,
             'creneauxLibres', pl.creneaux_libres,
             'elevesEnAttente', d.en_attente, 'elevesPlacesDansLeurSecondeLangue', d.latentes,
             'horsLangueDeCours', d.hors_langue, 'sansSegment', d.sans_segment,
             'recrutes', (SELECT pg_catalog.count(*)::integer FROM rec)),
           'lignes', coalesce((SELECT pg_catalog.jsonb_agg(l.j ORDER BY l.rang)
                                 FROM (SELECT x.j, x.rang FROM lignes x ORDER BY x.rang LIMIT v_limite) l), '[]'::jsonb),
           'suivant', CASE WHEN (SELECT pg_catalog.count(*) FROM lignes) > v_limite
                           THEN (SELECT x.id FROM lignes x ORDER BY x.rang OFFSET v_limite - 1 LIMIT 1) END,
           'limite', v_limite,
           'vide', st.utiles = 0,
           'raisonVide', CASE WHEN st.utiles > 0 THEN NULL
                              WHEN d.en_attente + d.latentes = 0 THEN 'aucune_demande'
                              WHEN st.prets = 0 THEN 'aucun_candidat_pret'
                              ELSE 'aucun_candidat_ne_couvre_la_demande' END,
           'erreur', CASE WHEN p_curseur IS NOT NULL AND NOT EXISTS (SELECT 1 FROM cur) THEN 'curseur_perime' END)
    INTO v_res
    FROM stats st, dem d, plan pl;

  RETURN v_res;
END;
$function$;
ALTER FUNCTION public.entretiens_a_faire(integer, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.entretiens_a_faire(integer, uuid) FROM PUBLIC, anon, service_role, agent_ro;
GRANT EXECUTE ON FUNCTION public.entretiens_a_faire(integer, uuid) TO authenticated;
COMMENT ON FUNCTION public.entretiens_a_faire(integer, uuid) IS
  'OF-S1 (29/11/2026, MOTEUR-OFFRE M.7 point 3) : la liste courte des candidats prets qui debloqueraient le plus de demande, avec en-tete de totaux, pagination par curseur (limite serveur 50). Lecture seule, sans argent. Must-pass: supabase/tests/scenarios_of_s1_entretiens.sql.';

-- ---------------------------------------------------------------------------
-- 4. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.entretiens_a_faire(integer,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('agent_ro', 'public.entretiens_a_faire(integer,uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', 'public.entretiens_a_faire(integer,uuid)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.entretiens_a_faire(integer,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'OF-S1 : droits d''execution inattendus sur entretiens_a_faire';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.of_couverture(jsonb,text,jsonb)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.of_cote(text,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'OF-S1 : une aide privee est executable';
  END IF;
END
$postflight$;
