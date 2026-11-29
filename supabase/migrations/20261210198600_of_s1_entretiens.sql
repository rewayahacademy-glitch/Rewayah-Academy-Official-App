-- GESTION-CLASSES OF-S1 (29/11/2026) : la lecture de l'offre et la liste "Entretiens a faire en premier", pour la
-- direction (docs/current/GESTION-CLASSES/MOTEUR-OFFRE.md, section M.2, M.4, M.6, M.7 point 3, M.8).
--
-- Pourquoi : en production, 4 enseignants recrutes (tous des hommes), 369 candidats prets qui n'attendent plus que
-- l'entretien (63 femmes, 306 hommes), aucun entretien jamais planifie, 11 eleves sans classe. Aucune classe de filles
-- ou de femmes ne peut ouvrir sans l'entretien d'une candidate. Cette lecture dit a la direction quels candidats
-- debloqueraient le plus de demande reelle.
--
-- Ce lot est ADDITIF et en LECTURE : une fonction publique (public.entretiens_a_faire) et une aide privee
-- (private.of_cote). Aucune table, aucune ecriture, aucune donnee de personne touchee, aucune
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
--   * le nom tel que la direction le voit dans la liste des candidatures (nom_complet, et le nom latin selon la regle de
--     private.cand_ligne_json, recopiee en deux lignes parce que cette fonction coute plusieurs millisecondes par ligne).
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
--   * Ordre (M.7 point 3, arbitre par le pilote le 29/11 ; le titre de M.7 dit "qui debloqueraient le plus de demande") :
--     (a) segment sans recrute qui ait de la place (classes actives sous enseignant.classes_max), les femmes d'abord pour
--     les filles et les femmes ; (b) des personnes y attendent vraiment, avant la seule demande latente ; puis le nombre
--     de personnes debloquees, decroissant ; (c) la couverture des heures des familles (toutes, une partie, aucune
--     donnee, aucune couverte) ; (d) l'anciennete de la candidature, puis l'identifiant. Le detail est en tete de la fonction.
--   * Un recrute ne compte pour un segment que s'il a encore de la place (M.2, "capacite restante") : les aides de la
--     porte du placement, app_private.classes_actives_enseignant et app_private.classes_max_par_enseignant (reglage
--     enseignant.classes_max, 3 par defaut, borne de 1 a 80, nombre ecrit en nombre ou en texte). Les heures prises
--     d'un recrute ne sont pas lues (M.4, non fait).
--   * La porte : la direction active (son cote, ou le super-administrateur) ; un porteur de mission doit avoir les
--     gestes `lire` ET `planifier_entretien` sur le dossier.
--   * Les heures declarees des candidats sont des heures COUVERTES par une seance, dans le fuseau du questionnaire
--     (fuseauIana, confirme par la personne) : pour des adultes (90 minutes), l'heure suivante doit l'etre aussi.
--
-- Donnees reelles (lecture seule, 29/11) : les familles ne donnent presque aucune heure (aucune demande d'horaire,
-- trois apprenants avec des "moments", aucune disponibilite d'eleve). La couverture des heures vaut donc presque
-- toujours "non_donnees", une donnee absente est neutre et DITE (M.1, principe 4). Elle ne bloque ni ne classe a tort.
--
-- Performance : un seul calcul borne, en ensembles, sans boucle sur la liste ni fonction appelee par paire. Les heures
-- declarees ne sont lues que pour les candidats d'un segment qui porte des heures, et chaque conversion de fuseau est
-- faite une fois par combinaison distincte. Les jointures se font par egalite (genre, langue, tranche), jamais par
-- tableau. Mesures dans supabase/tests/scenarios_of_s1_entretiens.sql (cas K : 400 candidats, 50 eleves sans classe).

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
    'private.nom_est_latin(text)',
    'app_private.classes_actives_enseignant(uuid,uuid)',
    'app_private.classes_max_par_enseignant()',
    'public.planifier_entretien(uuid,timestamptz,integer,uuid[],integer,text)',
    'public.app_role()',
    'public.app_account_valid()'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'OF-S1 : % est absente, installer d''abord CL-S1 (20261210198500) et les moteurs', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('public.entretiens_a_faire(integer,uuid)') IS NOT NULL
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
-- 3. La lecture de la direction : "Entretiens a faire en premier"
-- ---------------------------------------------------------------------------
-- p_limite : 10 par defaut, 50 au plus (limite serveur, rendue dans "limite").
-- p_curseur : l'identifiant de candidature de la derniere ligne recue (rendu dans "suivant") ; un curseur qui n'est
--   plus dans la liste rend {"erreur": "curseur_perime"} : l'ecran reprend au debut.
-- Rend un objet : totaux (en-tete), lignes, suivant, limite, vide, raisonVide.
--
-- L'ORDRE (M.7 point 3, arbitre par le pilote le 29/11 : le titre dit "qui debloqueraient le plus de demande") :
--   (a) le segment n'a aucun recrute qui ait encore de la place (classes actives sous enseignant.classes_max),
--       les femmes d'abord pour les filles et les femmes ;
--   (b) des personnes y ATTENDENT vraiment (avant la seule demande latente) ;
--   puis le nombre de personnes debloquees, decroissant : la somme (en attente + demande latente) des segments
--       qu'il peut ouvrir et qui n'ont aucun recrute avec de la place ;
--   (c) la couverture des heures des familles (toutes, une partie, aucune donnee, aucune couverte) ;
--   (d) l'anciennete de la candidature, puis l'identifiant.
-- Le segment "principal" d'un candidat est son meilleur selon les memes cles : (a), (b), personnes, couverture.
--
-- La couverture des heures est calculee en ensembles : chaque heure declaree est convertie une seule fois par
-- combinaison distincte (jour, heure, fuseau du candidat) et (jour, heure, fuseau du candidat, fuseau de la famille),
-- jamais par paire (candidat, segment).
--
-- La porte : la direction active (son cote, ou le super-administrateur) ; un porteur de mission doit en plus avoir les
-- gestes `lire` ET `planifier_entretien` sur le dossier (comme lister_candidatures pour la lecture).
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
  v_lundis date[] := private.moteur_lundis();
  v_def jsonb := private.moteur_reglage('moteur.horaire.moments');
  v_max integer;
  v_res jsonb;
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
  -- Le plafond de classes par enseignant : l'aide de la porte (reglage enseignant.classes_max, 3 par defaut, borne de 1 a 80).
  v_max := app_private.classes_max_par_enseignant();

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
       AND (v_direction OR (private.mission_droit_dossier(c.id, 'lire')
                            AND private.mission_droit_dossier(c.id, 'planifier_entretien')))
  ),
  cand_k AS MATERIALIZED (
    -- Une ligne par (candidat, langue de cours qu'il explique, tranche d'age qu'il declare enseigner) : la jointure
    -- avec les segments se fait ensuite par egalite sur (genre, langue, tranche), jamais par tableau.
    SELECT DISTINCT c.id, c.genre, c.recue_le, l.v AS lang, pub.cohorte
      FROM cand c
      CROSS JOIN LATERAL pg_catalog.jsonb_array_elements_text(
        CASE WHEN pg_catalog.jsonb_typeof(c.rep -> 'languesExplication') = 'array'
             THEN c.rep -> 'languesExplication' ELSE '[]'::jsonb END) l(v)
      JOIN lc ON lc.code = l.v
      CROSS JOIN LATERAL pg_catalog.jsonb_array_elements_text(
        CASE WHEN pg_catalog.jsonb_typeof(c.rep -> 'publics') = 'array'
             THEN c.rep -> 'publics' ELSE '[]'::jsonb END) e(v)
      JOIN pub ON pub.code_public = e.v
  ),
  rec AS MATERIALIZED (
    -- Les enseignants recrutes (private.enseignant_recrute) : compte actif, piece approuvee. Un enseignant importe sans
    -- candidature ne declare pas ses publics : une donnee absente est neutre, il couvre les quatre tranches.
    -- "place" : il a encore de la place, ses classes actives sont sous enseignant.classes_max (M.2, capacite restante).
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
                    (SELECT pg_catalog.array_agg(pub.cohorte) FROM pub)) AS cohortes,
           app_private.classes_actives_enseignant(p.id, NULL) < v_max AS place
      FROM public.profiles p
      JOIN public.teacher_profiles tp ON tp.profile_id = p.id AND tp.deleted_at IS NULL
     WHERE p.role = 'teacher'::public.app_role AND p.deleted_at IS NULL AND p.gender IS NOT NULL
       AND p.account_status IN ('active'::public.account_status, 'provisional_active'::public.account_status)
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
       AND tp.kyc_status = 'approved'
       -- Ecarte d'abord, par un index, ceux que la regle refuse a coup sur (une candidature d'enseignant qui n'est pas
       -- confirmee) ; la regle unique, private.enseignant_recrute, decide ensuite.
       AND CASE WHEN EXISTS (SELECT 1 FROM public.candidatures k0
                              WHERE k0.profile_id = p.id AND k0.type_code = 'enseignant' AND k0.etape <> 'confirmee')
                THEN false ELSE private.enseignant_recrute(p.id) END
  ),
  attente AS MATERIALIZED (
    -- Les personnes qui attendent une classe : leur PREMIERE langue (langue demandee, sinon la langue de la fiche).
    SELECT s.id, s.genre, s.type_public, s.cohorte,
           coalesce(a.langue_demandee, s.langue) AS langue,
           CASE WHEN s.voeu_mode IN ('demande', 'disponibilites') AND pg_catalog.cardinality(s.voeu_m) > 0
                  THEN s.voeu_mode
                WHEN s.voeu_mode = 'moments' AND pg_catalog.cardinality(s.voeu_moments) > 0 AND s.fuseau IS NOT NULL
                  THEN 'moments'
           END AS hmode,
           s.voeu_m AS hm, s.voeu_moments AS hmo, s.fuseau AS hf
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
    SELECT t.id, t.genre, private.of_cote(t.genre, t.type_public) AS cote, t.cohorte, t.langue,
           t.hmode, t.hm, t.hmo, t.hf, 'attente'::text AS sorte
      FROM attente t
    UNION ALL
    SELECT t.id, t.genre, private.of_cote(t.genre, t.type_public), t.cohorte, t.langue,
           NULL::text, NULL::integer[], NULL::text[], NULL::text, 'latente'::text
      FROM latente t
  ),
  classables AS MATERIALIZED (
    SELECT t.* FROM personnes t
     WHERE t.cote IS NOT NULL AND t.cohorte IS NOT NULL AND t.langue IN (SELECT code FROM lc)
  ),
  seg AS (
    SELECT z.cote, z.genre AS genre_ens, z.cohorte, z.langue,
           pg_catalog.count(*) FILTER (WHERE z.sorte = 'attente')::integer AS attente,
           pg_catalog.count(*) FILTER (WHERE z.sorte = 'latente')::integer AS latente
      FROM classables z
     GROUP BY z.cote, z.genre, z.cohorte, z.langue
  ),
  seg_rec AS MATERIALIZED (
    SELECT s.*,
           (SELECT pg_catalog.count(*) FROM rec r
             WHERE r.place AND r.genre = s.genre_ens AND s.langue = ANY (r.langs)
               AND s.cohorte = ANY (r.cohortes))::integer AS recrutes
      FROM seg s
  ),
  paires AS MATERIALIZED (
    SELECT k.id, k.genre, k.recue_le, s.cote, s.cohorte, s.langue, s.attente, s.latente, s.recrutes
      FROM cand_k k
      JOIN seg_rec s ON s.genre_ens = k.genre AND s.langue = k.lang AND s.cohorte = k.cohorte
  ),
  -- La couverture des heures, en ensembles. Une ligne par (paire, personne qui a donne des heures).
  pc AS MATERIALIZED (
    SELECT p.id AS cid, p.cote, p.cohorte, p.langue, h.hmode, h.hm, h.hmo, h.hf
      FROM paires p
      JOIN classables h ON h.cote = p.cote AND h.cohorte = p.cohorte AND h.langue = p.langue AND h.hmode IS NOT NULL
  ),
  cand_tz AS MATERIALIZED (
    SELECT c.id, private.moteur_fuseau_valide(c.rep ->> 'fuseauIana') AS tz, c.rep
      FROM cand c JOIN (SELECT DISTINCT x.cid FROM pc x) u ON u.cid = c.id
  ),
  -- Une ligne par heure entiere declaree (jour ISO, heure, fuseau du candidat).
  slots AS MATERIALIZED (
    SELECT t.id, (d.value ->> 'jour')::integer AS jour, h.h, t.tz
      FROM cand_tz t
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
  combos AS MATERIALIZED (
    SELECT DISTINCT s.jour, s.h, s.tz FROM slots s
  ),
  cmin AS MATERIALIZED (
    SELECT c.jour, c.h, c.tz, private.moteur_minutes_ref(v_lundis, c.jour, c.h, c.tz) AS mins FROM combos c
  ),
  cset AS MATERIALIZED (
    SELECT s.id, pg_catalog.array_agg(m.m) AS mins
      FROM slots s
      JOIN cmin c ON c.jour = s.jour AND c.h = s.h AND c.tz = s.tz
      CROSS JOIN LATERAL pg_catalog.unnest(c.mins) m(m)
     GROUP BY s.id
  ),
  famtz AS (
    SELECT DISTINCT p.hf AS f FROM pc p WHERE p.hmode = 'moments'
  ),
  loc AS MATERIALIZED (
    SELECT c.jour, c.h, c.tz, f.f, private.moteur_minutes_du_jour(v_lundis, c.jour, c.h, c.tz, f.f) AS mins
      FROM combos c CROSS JOIN famtz f
  ),
  win AS (
    SELECT k.key AS mo, (k.value ->> 0)::numeric * 60 AS lo, (k.value ->> 1)::numeric * 60 AS hi
      FROM pg_catalog.jsonb_each(v_def) k
  ),
  -- (candidat, fuseau de la famille, moment) couvert : au moins trois jours ont une heure declaree dans la fenetre.
  mcov AS MATERIALIZED (
    SELECT s.id, l.f, w.mo
      FROM slots s
      JOIN loc l ON l.jour = s.jour AND l.h = s.h AND l.tz = s.tz
      CROSS JOIN win w
     WHERE EXISTS (SELECT 1 FROM pg_catalog.unnest(l.mins) u WHERE u >= w.lo AND u < w.hi)
     GROUP BY s.id, l.f, w.mo
    HAVING pg_catalog.count(DISTINCT s.jour) >= 3
  ),
  statut AS (
    -- Un voeu doit etre couvert en entier ; des disponibilites, des qu'une heure se recoupe ; une seance d'adultes
    -- touche aussi l'heure suivante. Un fuseau illisible chez le candidat : rien a comparer (aucune ligne).
    SELECT p.cid, p.cote, p.cohorte, p.langue,
           CASE WHEN p.hmode IN ('demande', 'disponibilites') THEN
             (SELECT CASE WHEN t.tot = 0 THEN NULL
                          WHEN (p.hmode = 'disponibilites' AND t.ok > 0) OR (p.hmode = 'demande' AND t.ok = t.tot) THEN 'tout'
                          WHEN t.ok > 0 THEN 'un' ELSE 'non' END
                FROM (SELECT pg_catalog.count(*) AS tot,
                             pg_catalog.count(*) FILTER (
                               WHERE x.x = ANY (cs.mins)
                                 AND (p.cohorte <> 'adulte_18_plus' OR ((x.x + 60) % 10080) = ANY (cs.mins))) AS ok
                        FROM pg_catalog.unnest(p.hm) x(x)) t)
           ELSE
             (SELECT CASE WHEN t.tot = 0 THEN NULL WHEN t.ok = t.tot THEN 'tout' WHEN t.ok > 0 THEN 'un' ELSE 'non' END
                FROM (SELECT pg_catalog.count(*) AS tot,
                             pg_catalog.count(*) FILTER (
                               WHERE EXISTS (SELECT 1 FROM mcov m WHERE m.id = p.cid AND m.f = p.hf AND m.mo = w.mo)) AS ok
                        FROM win w WHERE w.mo = ANY (p.hmo)) t)
           END AS statut
      FROM pc p
      JOIN cand_tz tz ON tz.id = p.cid AND tz.tz IS NOT NULL
      LEFT JOIN cset cs ON cs.id = p.cid
  ),
  couv AS (
    SELECT s.cid, s.cote, s.cohorte, s.langue,
           CASE WHEN pg_catalog.count(s.statut) = 0 THEN 'non_donnees'
                WHEN pg_catalog.count(*) FILTER (WHERE s.statut = 'tout') = pg_catalog.count(s.statut) THEN 'toutes'
                WHEN pg_catalog.count(*) FILTER (WHERE s.statut IN ('tout', 'un')) > 0 THEN 'une_partie'
                ELSE 'aucune' END AS couverture
      FROM statut s
     GROUP BY s.cid, s.cote, s.cohorte, s.langue
  ),
  paires_r AS MATERIALIZED (
    SELECT q.*,
           pg_catalog.row_number() OVER (
             PARTITION BY q.id
             ORDER BY (q.recrutes = 0) DESC, (q.attente > 0) DESC, (q.attente + q.latente) DESC,
                      CASE q.couverture WHEN 'toutes' THEN 0 WHEN 'une_partie' THEN 1
                                        WHEN 'non_donnees' THEN 2 ELSE 3 END,
                      q.cote, q.cohorte, q.langue) AS ordre,
           -- Le nombre de personnes debloquees : les segments du candidat qu'aucun recrute avec de la place n'enseigne.
           coalesce(pg_catalog.sum(q.attente + q.latente) FILTER (WHERE q.recrutes = 0)
                      OVER (PARTITION BY q.id), 0)::integer AS personnes
      FROM (SELECT p.*, coalesce(v.couverture, 'non_donnees') AS couverture
              FROM paires p
              LEFT JOIN couv v ON v.cid = p.id AND v.cote = p.cote AND v.cohorte = p.cohorte AND v.langue = p.langue) q
  ),
  debloque AS MATERIALIZED (
    SELECT p.id,
           pg_catalog.jsonb_agg(
             pg_catalog.jsonb_build_object(
               'segment', p.cote || ':' || p.cohorte || ':' || p.langue,
               'cote', p.cote, 'tranche', p.cohorte, 'langue', p.langue,
               'enAttente', p.attente, 'demandeLatente', p.latente, 'recrutes', p.recrutes,
               'couvertureHeures', p.couverture)
             ORDER BY p.ordre) FILTER (WHERE p.ordre <= 5) AS segments,
           pg_catalog.count(*)::integer AS nb_segments,
           pg_catalog.max(p.personnes) AS personnes
      FROM paires_r p
     GROUP BY p.id
  ),
  classes AS MATERIALIZED (
    SELECT p.id,
           pg_catalog.row_number() OVER (
             ORDER BY (p.recrutes = 0) DESC,
                      (p.genre = 'female') DESC,
                      (p.attente > 0) DESC,
                      p.personnes DESC,
                      CASE p.couverture WHEN 'toutes' THEN 0 WHEN 'une_partie' THEN 1
                                        WHEN 'non_donnees' THEN 2 ELSE 3 END,
                      p.recue_le, p.id)::integer AS rang
      FROM paires_r p
     WHERE p.ordre = 1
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
  ),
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
               'nomComplet', k.nom_complet,
               -- Comme private.cand_ligne_json (le nom que la direction voit dans la liste des candidatures).
               'nomLatin', CASE WHEN k.nom_latin IS NOT NULL THEN k.nom_latin
                                WHEN private.nom_est_latin(k.nom_complet) THEN k.nom_complet END),
             'langues', (SELECT pg_catalog.to_jsonb(pg_catalog.array_agg(x.lang ORDER BY x.lang))
                           FROM (SELECT DISTINCT y.lang FROM cand_k y WHERE y.id = pg.id) x),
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
  )
  SELECT pg_catalog.jsonb_build_object(
           'totaux', pg_catalog.jsonb_build_object(
             'prets', st.prets, 'femmes', st.femmes, 'hommes', st.hommes,
             'candidatsUtiles', st.utiles,
             'entretiensPlanifies', pl.planifies, 'entretiensDejaPlanifies', pl.deja_planifies,
             'creneauxLibres', pl.creneaux_libres,
             'elevesEnAttente', d.en_attente, 'elevesPlacesDansLeurSecondeLangue', d.latentes,
             'horsLangueDeCours', d.hors_langue, 'sansSegment', d.sans_segment,
             'recrutes', (SELECT pg_catalog.count(*)::integer FROM rec),
             'recrutesAuPlafond', (SELECT pg_catalog.count(*)::integer FROM rec WHERE NOT place)),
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
  IF pg_catalog.has_function_privilege('authenticated', 'private.of_cote(text,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'OF-S1 : une aide privee est executable';
  END IF;
END
$postflight$;
