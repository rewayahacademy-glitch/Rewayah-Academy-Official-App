-- GESTION-CLASSES OF-S1 : scenarios de la migration 20261210198600 (public.entretiens_a_faire).
-- Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une transaction annulee.
--  A. l'ordre : (a) segment sans recrute, femmes d'abord, (b) demande en attente et non latente seule, (c) couverture
--     des heures, (d) anciennete ; et la regle de la couverture : toutes avant aucune.
--  B. le genre : un homme ne debloque jamais un segment de filles ou de femmes.
--  C. un recrute (candidature confirmee ou enseignant importe) n'est jamais liste ; il compte dans le segment.
--  D. un candidat refuse, retire, en pause, restreint, a piece non approuvee, a debut inconnu, ou deja planifie, jamais liste.
--  E. la demande latente : un eleve place dans sa seconde langue compte pour sa premiere ; une personne en attente compte
--     dans sa premiere langue.
--  F. l'arabe est une langue de cours (GUIDE-PRIME) : pour le candidat comme pour la demande.
--  G. la porte : refus sans la capacite, refus pour anon, droits d'execution, direction d'un seul cote.
--  H. la pagination par curseur et la limite serveur.
--  I. la liste vide, dans ses trois etats.
--  J. l'en-tete de totaux (dont le compteur "aucun entretien planifie") et ce que la planification existante recoit.
--  K. la mesure : 400 candidats, 50 eleves sans classe (un appel par page).
--  O. le nombre de personnes debloquees ; P. un recrute au plafond de classes ne couvre plus ;
--  Q. la porte d'un porteur de mission (lire ET planifier_entretien) ;
--  R. le reglage du plafond ecrit en texte, et les noms egaux a ceux de private.cand_ligne_json.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans la migration 20261210198600.
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

-- Un super-administrateur (lit les deux cotes, exception de lecture).
CREATE FUNCTION pg_temp.super() RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.admin();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO private.super_admin_kyc (profile_id) VALUES (v);
  INSERT INTO public.app_config (key, value) VALUES ('kyc_exception_super_admin', 'true'::jsonb)
    ON CONFLICT (key) DO UPDATE SET value = 'true'::jsonb;
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Le jeton d'un compte donne (role de l'application).
CREATE FUNCTION pg_temp.agir_comme(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_id, 'app_metadata', pg_catalog.jsonb_build_object('role', p_role))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_id::text, true);
END $$;

-- Un candidat enseignant : compte, piece approuvee, candidature, reponses du questionnaire.
-- Rend l'identifiant de la CANDIDATURE.
CREATE FUNCTION pg_temp.cand(p_genre text, p_langs text[], p_publics text[], p_anciennete_jours integer DEFAULT 0,
  p_etape text DEFAULT 'verifications', p_etat text DEFAULT 'entretien_a_planifier', p_issue text DEFAULT 'en_cours',
  p_disp jsonb DEFAULT '[]'::jsonb, p_tz text DEFAULT 'Europe/Paris', p_debut text DEFAULT 'immediat')
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, ARRAY[]::text[], 'Candidat'); c uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, recue_le)
  VALUES (c, 'enseignant', v, p_genre::public.gender, 'Candidat Fixture', p_etape,
          CASE WHEN p_etape = 'confirmee' THEN NULL ELSE p_etat END, p_issue, 'invitation',
          pg_catalog.clock_timestamp() - make_interval(days => p_anciennete_jours, hours => 1));
  INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
  VALUES (c, 'fixture', pg_catalog.jsonb_build_object(
            'languesExplication', pg_catalog.to_jsonb(p_langs), 'publics', pg_catalog.to_jsonb(p_publics),
            'debutPossible', p_debut, 'classesSouhaitees', '2', 'fuseauIana', p_tz,
            'disponibilitesDeclarees', p_disp), 'candidat', pg_catalog.clock_timestamp());
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN c;
END $$;

-- Un enseignant recrute : p_avec_cand vrai = candidature confirmee ; faux = enseignant importe (aucune candidature).
CREATE FUNCTION pg_temp.recrute(p_genre text, p_langs text[], p_publics text[] DEFAULT NULL, p_avec_cand boolean DEFAULT true)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, p_langs, 'Recrute'); c uuid := gen_random_uuid();
BEGIN
  IF p_avec_cand THEN
    PERFORM set_config('session_replication_role', 'replica', true);
    INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source)
    VALUES (c, 'enseignant', v, p_genre::public.gender, 'Recrute Fixture', 'confirmee', NULL, 'en_cours', 'invitation');
    INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source)
    VALUES (c, 'fixture', pg_catalog.jsonb_build_object('languesExplication', pg_catalog.to_jsonb(p_langs),
              'publics', pg_catalog.to_jsonb(coalesce(p_publics, ARRAY['6_9', '10_13', '14_17', 'adultes'])),
              'debutPossible', 'immediat', 'fuseauIana', 'Europe/Paris', 'disponibilitesDeclarees', '[]'::jsonb),
            'candidat');
    PERFORM set_config('session_replication_role', 'origin', true);
  END IF;
  RETURN v;
END $$;

-- Les candidatures de la liste, dans l'ordre rendu.
CREATE FUNCTION pg_temp.ids(p_res jsonb) RETURNS uuid[] LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.array_agg((x -> 'candidat' ->> 'id')::uuid ORDER BY o), '{}'::uuid[])
    FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') WITH ORDINALITY l(x, o) $$;

CREATE FUNCTION pg_temp.ligne_de(p_res jsonb, p_cand uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') x WHERE (x -> 'candidat' ->> 'id')::uuid = p_cand $$;

CREATE FUNCTION pg_temp.attend_erreur(p_sql text, p_etat text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN false;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE = p_etat;
END $$;


-- Les noms rendus sont ceux de private.cand_ligne_json (la liste des candidatures) : si la regle change, ce test tombe.
CREATE FUNCTION pg_temp.noms_ok(p_res jsonb) RETURNS boolean LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.bool_and(
           (x -> 'candidat' -> 'nomComplet') IS NOT DISTINCT FROM (private.cand_ligne_json(k) -> 'nomComplet')
           AND (x -> 'candidat' -> 'nomLatin') IS NOT DISTINCT FROM (private.cand_ligne_json(k) -> 'nomLatin')), true)
    FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') x
    JOIN public.candidatures k ON k.id = (x -> 'candidat' ->> 'id')::uuid $$;

-- ===== A. L'ordre
BEGIN;
DO $a$
DECLARE
  v_adm uuid; v_res jsonb;
  f1 uuid; f2 uuid; f3 uuid; f4 uuid; f5 uuid; m1 uuid; m2 uuid;
  v_t uuid; v_cl uuid; v_el uuid; v_ap uuid;
BEGIN
  v_adm := pg_temp.super();
  -- La demande : deux filles de 10 a 13 ans en francais, un garcon de 6 a 9 ans en poular, un garcon de 10 a 13 ans en francais.
  PERFORM pg_temp.mk_eleve('Fille A', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_eleve('Fille B', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_eleve('Garcon C', 'male', 'minor', 'enfant_6_9', 'poular', 'lecture_lente');
  PERFORM pg_temp.mk_eleve('Garcon D', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  -- Une demande latente seule : une fille de 10 a 13 ans placee en francais, qui voulait l'anglais.
  v_el := pg_temp.mk_eleve('Fille E', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  v_cl := pg_temp.mk_classe('OF A', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  PERFORM pg_temp.membre(v_cl, v_el);
  v_ap := pg_temp.mk_apprenant('Fille E2', 11, 'female', 'lecture_lente', 'english', ARRAY[]::text[], 'Europe/Paris');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.candidature_apprenants SET profil_eleve_id = v_el, langue_demandee = 'english' WHERE id = v_ap;
  PERFORM set_config('session_replication_role', 'origin', true);
  -- Une apprenante de 6 a 9 ans en francais qui n'a donne que le soir (heures donnees : la couverture se compare).
  PERFORM pg_temp.mk_apprenant('Fille F', 7, 'female', 'lecture_lente', 'francais', ARRAY['soir'], 'Europe/Paris');
  -- Un recrute couvre le segment des garcons de 6 a 9 ans en poular.
  v_t := pg_temp.recrute('male', ARRAY['poular'], ARRAY['6_9']);

  -- Les candidats.
  f1 := pg_temp.cand('female', ARRAY['francais'], ARRAY['10_13'], 10);
  f2 := pg_temp.cand('female', ARRAY['francais'], ARRAY['10_13'], 50);
  f3 := pg_temp.cand('female', ARRAY['english'], ARRAY['10_13'], 90);
  f4 := pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], 5,
    p_disp => '[{"jour":1,"debut":"18:00","fin":"21:00"},{"jour":2,"debut":"18:00","fin":"21:00"},{"jour":3,"debut":"18:00","fin":"21:00"}]'::jsonb);
  f5 := pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], 200,
    p_disp => '[{"jour":1,"debut":"06:00","fin":"10:00"},{"jour":2,"debut":"06:00","fin":"10:00"},{"jour":3,"debut":"06:00","fin":"10:00"}]'::jsonb);
  m1 := pg_temp.cand('male', ARRAY['poular'], ARRAY['6_9'], 300);
  m2 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 20);

  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[f2, f1, f4, f5, f3, m2, m1],
    'A1 : ordre attendu f2, f1, f4, f5, f3, m2, m1 ; obtenu ' || pg_temp.ids(v_res)::text);
  -- (a) m1 est dans un segment qui a un recrute : apres m2 (segment sans recrute), malgre son anciennete.
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, m1) -> 'principal' ->> 'recrutes')::integer = 1
    AND (pg_temp.ligne_de(v_res, m2) -> 'principal' ->> 'recrutes')::integer = 0, 'A2 : le compte de recrutes du segment');
  -- (b) f3 ne vit que de la demande latente : son segment n'a personne en attente.
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, f3) -> 'principal' ->> 'enAttente')::integer = 0
    AND (pg_temp.ligne_de(v_res, f3) -> 'principal' ->> 'demandeLatente')::integer = 1, 'A3 : demande latente de f3 ' || coalesce((pg_temp.ligne_de(v_res, f3) -> 'principal')::text, 'absent'));
  -- (c) la couverture des heures, rendue.
  PERFORM pg_temp.verifier(pg_temp.ligne_de(v_res, f4) -> 'principal' ->> 'couvertureHeures' = 'toutes'
    AND pg_temp.ligne_de(v_res, f5) -> 'principal' ->> 'couvertureHeures' = 'aucune'
    AND pg_temp.ligne_de(v_res, f1) -> 'principal' ->> 'couvertureHeures' = 'non_donnees',
    'A4 : couverture ' || (pg_temp.ligne_de(v_res, f4) -> 'principal')::text || (pg_temp.ligne_de(v_res, f5) -> 'principal')::text);
  -- Le nombre de personnes debloquees (2 contre 1) passe avant la couverture des heures : f1 et f2 avant f4.
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, f1) ->> 'personnesDebloquees')::integer = 2
    AND (pg_temp.ligne_de(v_res, f4) ->> 'personnesDebloquees')::integer = 1, 'A4b : personnes debloquees');
  -- (d) l'anciennete : f2 (50 jours) avant f1 (10 jours), a tout le reste egal ; et elle est rendue.
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, f2) ->> 'ancienneteJours')::integer = 50, 'A5 : anciennete en jours');
  -- Un segment est rendu en codes, pas en phrases.
  PERFORM pg_temp.verifier(pg_temp.ligne_de(v_res, f1) -> 'principal' ->> 'segment' = 'filles:enfant_10_13:francais'
    AND (pg_temp.ligne_de(v_res, f1) -> 'principal' ->> 'enAttente')::integer = 2, 'A6 : segment ' || (pg_temp.ligne_de(v_res, f1) -> 'principal')::text);
  PERFORM pg_temp.verifier(pg_temp.noms_ok(v_res), 'A8 : les noms different de private.cand_ligne_json');
  -- Le determinisme : deux appels, meme reponse.
  PERFORM pg_temp.verifier(public.entretiens_a_faire(50) = v_res, 'A7 : deux appels differents');
  RAISE NOTICE 'A (ordre) : ok';
END $a$;
ROLLBACK;

-- ===== B. Le genre
BEGIN;
DO $b$
DECLARE v_res jsonb; h1 uuid; h2 uuid; f1 uuid;
BEGIN
  PERFORM pg_temp.super();
  PERFORM pg_temp.mk_eleve('Fille A', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_eleve('Femme B', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
  h1 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13', 'adultes'], 400);
  h2 := pg_temp.cand('male', ARRAY['francais', 'english', 'poular'], ARRAY['6_9', '10_13', '14_17', 'adultes'], 500);
  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = '{}'::uuid[] AND (v_res ->> 'vide')::boolean, 'B1 : un homme debloque des filles ou des femmes');
  f1 := pg_temp.cand('female', ARRAY['francais'], ARRAY['adultes'], 1);
  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[f1]
    AND pg_temp.ligne_de(v_res, f1) -> 'principal' ->> 'segment' = 'femmes:adulte_18_plus:francais', 'B2 : la candidate des femmes');
  RAISE NOTICE 'B (genre) : ok';
END $b$;
ROLLBACK;

-- ===== C. Un recrute n'est jamais liste
BEGIN;
DO $c$
DECLARE v_res jsonb; r1 uuid; r2 uuid; c1 uuid; c_conf uuid;
BEGIN
  PERFORM pg_temp.super();
  PERFORM pg_temp.mk_eleve('Garcon A', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  r1 := pg_temp.recrute('male', ARRAY['francais'], NULL, true);     -- candidature confirmee
  r2 := pg_temp.recrute('male', ARRAY['francais'], NULL, false);    -- importe, sans candidature
  c_conf := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 100, 'confirmee');  -- confirmee : hors de la file
  c1 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1);
  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[c1], 'C1 : seul le candidat en file ; obtenu ' || pg_temp.ids(v_res)::text);
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, c1) -> 'principal' ->> 'recrutes')::integer = 2,
    'C2 : les deux recrutes comptent dans le segment : ' || (pg_temp.ligne_de(v_res, c1) -> 'principal')::text);
  -- Trois recrutes en tout : c_conf l'est aussi (candidature confirmee) ; sans langue dans sa fiche d'enseignant, il ne
  -- couvre aucun segment (les langues d'un recrute se lisent dans teacher_profiles.languages, comme les moteurs).
  PERFORM pg_temp.verifier((v_res -> 'totaux' ->> 'recrutes')::integer = 3, 'C3 : total des recrutes');
  RAISE NOTICE 'C (recrutes) : ok';
END $c$;
ROLLBACK;

-- ===== D. Les candidats qui ne sont pas prets
BEGIN;
DO $d$
DECLARE v_res jsonb; ok uuid; refuse uuid; retire uuid; pause uuid; restreint uuid; piece uuid; inconnu uuid; planifie uuid; prequal uuid; c_brouillon uuid;
BEGIN
  PERFORM pg_temp.super();
  PERFORM pg_temp.mk_eleve('Garcon A', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  ok := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1);
  refuse := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1, p_issue => 'refusee');
  retire := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1, p_issue => 'retiree');
  pause := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1);
  restreint := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1);
  piece := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1);
  inconnu := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1, p_debut => 'inconnu');
  planifie := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1, p_etat => 'entretien_planifie');
  prequal := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1, p_etape => 'prequalification', p_etat => 'en_examen');
  c_brouillon := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 1);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.candidatures SET en_pause = true WHERE id = pause;
  UPDATE public.candidatures SET restreinte = true, restriction_cause = 'manuelle' WHERE id = restreint;
  UPDATE public.teacher_profiles SET kyc_status = 'pending'
   WHERE profile_id = (SELECT profile_id FROM public.candidatures WHERE id = piece);
  -- Une seule reponse, et c'est un brouillon : rien de soumis, rien a lire.
  UPDATE public.candidature_reponses SET brouillon = true, envoye_le = NULL, source = 'candidat' WHERE candidature_id = c_brouillon;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[ok], 'D1 : seul le candidat pret ; obtenu ' || pg_temp.ids(v_res)::text);
  PERFORM pg_temp.verifier((v_res -> 'totaux' ->> 'prets')::integer = 1, 'D2 : le total ne compte que les prets');
  PERFORM pg_temp.verifier((v_res -> 'totaux' ->> 'entretiensPlanifies')::integer = 1, 'D3 : le compteur des entretiens planifies');
  RAISE NOTICE 'D (non prets) : ok';
END $d$;
ROLLBACK;

-- ===== E. La demande latente et la premiere langue
BEGIN;
DO $e$
DECLARE v_res jsonb; c_pou uuid; c_fr uuid; v_ap uuid; v_el uuid; v_cl uuid; v_seg jsonb;
BEGIN
  PERFORM pg_temp.super();
  -- Une famille veut le francais, puis le poular : elle attend, comptee pour le francais.
  v_ap := pg_temp.mk_apprenant('Garcon A', 8, 'male', 'lecture_lente', 'poular', ARRAY[]::text[], 'Europe/Paris');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.candidature_apprenants SET langue_demandee = 'francais', langue_secours = 'poular' WHERE id = v_ap;
  PERFORM set_config('session_replication_role', 'origin', true);
  -- Un eleve place en poular mais qui voulait le francais : demande latente du francais.
  v_el := pg_temp.mk_eleve('Garcon B', 'male', 'minor', 'enfant_6_9', 'poular', 'lecture_lente');
  v_cl := pg_temp.mk_classe('OF E', 'enfant', 'hommes', 'poular', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  PERFORM pg_temp.membre(v_cl, v_el);
  v_ap := pg_temp.mk_apprenant('Garcon B2', 8, 'male', 'lecture_lente', 'poular', ARRAY[]::text[], 'Europe/Paris');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.candidature_apprenants SET profil_eleve_id = v_el, langue_demandee = 'francais', langue_secours = 'poular' WHERE id = v_ap;
  PERFORM set_config('session_replication_role', 'origin', true);
  c_fr := pg_temp.cand('male', ARRAY['francais'], ARRAY['6_9'], 3);
  c_pou := pg_temp.cand('male', ARRAY['poular'], ARRAY['6_9'], 3);
  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[c_fr], 'E1 : le candidat francophone seulement ; obtenu ' || pg_temp.ids(v_res)::text);
  v_seg := pg_temp.ligne_de(v_res, c_fr) -> 'principal';
  PERFORM pg_temp.verifier((v_seg ->> 'enAttente')::integer = 1 AND (v_seg ->> 'demandeLatente')::integer = 1
    AND v_seg ->> 'segment' = 'garcons:enfant_6_9:francais', 'E2 : une attente et une latente, en francais : ' || v_seg::text);
  PERFORM pg_temp.verifier((v_res -> 'totaux' ->> 'elevesPlacesDansLeurSecondeLangue')::integer = 1, 'E3 : compteur des places en seconde langue');
  RAISE NOTICE 'E (latente) : ok';
END $e$;
ROLLBACK;

-- ===== F. L'arabe est une langue de cours (GUIDE-PRIME, 11/12/2026 : le guide de l'enseignant prime ; la
-- decision du 22/10 est caduque)
BEGIN;
DO $f$
DECLARE v_res jsonb; ar_seul uuid; ar_fr uuid;
BEGIN
  PERFORM pg_temp.super();
  PERFORM pg_temp.mk_eleve('Garcon A', 'male', 'minor', 'enfant_10_13', 'ar', 'lecture_lente');
  PERFORM pg_temp.mk_eleve('Garcon B', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  ar_seul := pg_temp.cand('male', ARRAY['ar'], ARRAY['10_13'], 100);
  ar_fr := pg_temp.cand('male', ARRAY['ar', 'francais'], ARRAY['10_13'], 1);
  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[ar_fr, ar_seul], 'F1 : les deux candidats sont listes, celui qui debloque deux demandes d''abord ; obtenu ' || pg_temp.ids(v_res)::text);
  PERFORM pg_temp.verifier(pg_temp.ligne_de(v_res, ar_fr) -> 'langues' = '["ar", "francais"]'::jsonb
    AND pg_temp.ligne_de(v_res, ar_seul) -> 'langues' = '["ar"]'::jsonb, 'F2 : l''arabe est une langue du candidat');
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, ar_seul) -> 'principal' ->> 'enAttente')::integer = 1
    AND pg_temp.ligne_de(v_res, ar_seul) -> 'principal' ->> 'langue' = 'ar', 'F3 : la demande en arabe est rangee');
  PERFORM pg_temp.verifier((v_res -> 'totaux' ->> 'horsLangueDeCours')::integer = 0, 'F4 : aucune demande hors langue de cours');
  RAISE NOTICE 'F (arabe) : ok';
END $f$;
ROLLBACK;

-- ===== G. La porte
BEGIN;
DO $g$
DECLARE v_adm uuid; v_eleve uuid; v_res jsonb; h1 uuid; f1 uuid; v_ok boolean;
BEGIN
  PERFORM pg_temp.mk_eleve('Garcon A', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_eleve('Fille A', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  h1 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 5);
  f1 := pg_temp.cand('female', ARRAY['francais'], ARRAY['10_13'], 5);
  -- Les droits d'execution (la preuve est has_function_privilege).
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'public.entretiens_a_faire(integer,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('agent_ro', 'public.entretiens_a_faire(integer,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('service_role', 'public.entretiens_a_faire(integer,uuid)', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.entretiens_a_faire(integer,uuid)', 'EXECUTE'), 'G1 : droits d''execution');
  PERFORM pg_temp.verifier(NOT has_function_privilege('authenticated', 'private.of_cote(text,text)', 'EXECUTE'), 'G2 : l''aide privee');
  PERFORM pg_temp.verifier((SELECT p.prosecdef AND p.provolatile = 's' AND p.proconfig = ARRAY['search_path=""']
    FROM pg_proc p WHERE p.oid = 'public.entretiens_a_faire(integer,uuid)'::regprocedure), 'G3 : SECURITY DEFINER, STABLE, search_path vide');
  -- Anonyme : refuse.
  SET LOCAL ROLE anon;
  v_ok := pg_temp.attend_erreur('SELECT public.entretiens_a_faire(10)', '42501');
  RESET ROLE;
  PERFORM pg_temp.verifier(v_ok, 'G4 : anon doit etre refuse');
  -- Un eleve connecte, sans la capacite : refuse.
  v_eleve := pg_temp.mk_eleve('Eleve', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.agir_comme(v_eleve, 'student');
  PERFORM pg_temp.verifier(pg_temp.attend_erreur('SELECT public.entretiens_a_faire(10)', '42501'), 'G5 : un eleve doit etre refuse');
  -- Personne de connecte : refuse.
  PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM pg_temp.verifier(pg_temp.attend_erreur('SELECT public.entretiens_a_faire(10)', '42501'), 'G6 : sans jeton');
  -- Une direction (femme), sans l'exception super-admin : ne lit que son cote, jamais les candidats hommes.
  v_adm := pg_temp.admin();
  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[f1] AND (v_res -> 'totaux' ->> 'hommes')::integer = 0
    AND (v_res -> 'totaux' ->> 'femmes')::integer = 1, 'G7 : une direction ne voit que son cote ; obtenu ' || v_res::text);
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, f1) -> 'planification' ->> 'peutPlanifier')::boolean, 'G8 : elle peut planifier son cote');
  -- Le super-administrateur lit les deux cotes.
  PERFORM pg_temp.super();
  v_res := public.entretiens_a_faire(50);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) @> ARRAY[f1, h1] AND (v_res -> 'totaux' ->> 'hommes')::integer = 1, 'G9 : le super-administrateur lit les deux cotes');
  RAISE NOTICE 'G (porte) : ok';
END $g$;
ROLLBACK;

-- ===== H. La pagination
BEGIN;
DO $h$
DECLARE v_res jsonb; v_tous uuid[] := '{}'; v_page uuid[]; v_cur uuid; v_n integer := 0; i integer; v_ids uuid[] := '{}'; v_pages integer := 0;
BEGIN
  PERFORM pg_temp.super();
  PERFORM pg_temp.mk_eleve('Fille A', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  FOR i IN 1 .. 12 LOOP
    v_ids := v_ids || pg_temp.cand('female', ARRAY['francais'], ARRAY['10_13'], i);
  END LOOP;
  v_res := public.entretiens_a_faire(5);
  PERFORM pg_temp.verifier((v_res ->> 'limite')::integer = 5 AND jsonb_array_length(v_res -> 'lignes') = 5 AND v_res ->> 'suivant' IS NOT NULL,
    'H1 : premiere page de 5 avec un curseur');
  -- Le defaut est de 10 lignes.
  PERFORM pg_temp.verifier(jsonb_array_length(public.entretiens_a_faire() -> 'lignes') = 10 AND (public.entretiens_a_faire() ->> 'limite')::integer = 10, 'H2 : defaut de 10');
  -- La limite serveur.
  PERFORM pg_temp.verifier((public.entretiens_a_faire(1000) ->> 'limite')::integer = 50 AND (public.entretiens_a_faire(0) ->> 'limite')::integer = 1,
    'H3 : limite bornee entre 1 et 50');
  -- On parcourt tout : 5 + 5 + 2, sans doublon, dans l'ordre complet.
  v_cur := NULL;
  LOOP
    v_res := public.entretiens_a_faire(5, v_cur);
    v_tous := v_tous || pg_temp.ids(v_res);
    v_pages := v_pages + 1;
    EXIT WHEN v_res ->> 'suivant' IS NULL;
    v_cur := (v_res ->> 'suivant')::uuid;
    EXIT WHEN v_pages > 10;
  END LOOP;
  PERFORM pg_temp.verifier(v_pages = 3 AND cardinality(v_tous) = 12 AND (SELECT count(DISTINCT x) FROM unnest(v_tous) x) = 12,
    'H4 : trois pages, douze lignes distinctes ; pages ' || v_pages || ' lignes ' || cardinality(v_tous));
  PERFORM pg_temp.verifier(pg_temp.noms_ok(public.entretiens_a_faire(50)), 'H5b : les noms different de private.cand_ligne_json');
  PERFORM pg_temp.verifier(v_tous = pg_temp.ids(public.entretiens_a_faire(50)), 'H5 : l''ordre par pages est l''ordre complet');
  -- Meme anciennete decroissante : la plus ancienne en premier (d).
  PERFORM pg_temp.verifier(v_tous[1] = v_ids[12] AND v_tous[12] = v_ids[1], 'H6 : la plus ancienne en tete');
  -- Un curseur qui n'est plus dans la liste.
  v_res := public.entretiens_a_faire(5, gen_random_uuid());
  PERFORM pg_temp.verifier(v_res ->> 'erreur' = 'curseur_perime', 'H7 : curseur perime');
  RAISE NOTICE 'H (pagination) : ok';
END $h$;
ROLLBACK;

-- ===== I. La liste vide
BEGIN;
DO $i$
DECLARE v_res jsonb;
BEGIN
  PERFORM pg_temp.super();
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((v_res ->> 'vide')::boolean AND v_res ->> 'raisonVide' = 'aucune_demande' AND v_res -> 'lignes' = '[]'::jsonb
    AND v_res ->> 'suivant' IS NULL, 'I1 : aucune demande ; obtenu ' || v_res::text);
  PERFORM pg_temp.mk_eleve('Fille A', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((v_res ->> 'vide')::boolean AND v_res ->> 'raisonVide' = 'aucun_candidat_pret', 'I2 : aucun candidat pret ; obtenu ' || (v_res ->> 'raisonVide'));
  PERFORM pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 3);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((v_res ->> 'vide')::boolean AND v_res ->> 'raisonVide' = 'aucun_candidat_ne_couvre_la_demande'
    AND (v_res -> 'totaux' ->> 'prets')::integer = 1 AND (v_res -> 'totaux' ->> 'candidatsUtiles')::integer = 0,
    'I3 : aucun candidat pret ne couvre la demande ; obtenu ' || v_res::text);
  RAISE NOTICE 'I (vide) : ok';
END $i$;
ROLLBACK;

-- ===== J. L'en-tete et la planification existante
BEGIN;
DO $j$
DECLARE v_res jsonb; f1 uuid; v_l jsonb; v_cr uuid;
BEGIN
  PERFORM pg_temp.super();
  PERFORM pg_temp.mk_eleve('Fille A', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  f1 := pg_temp.cand('female', ARRAY['francais'], ARRAY['10_13'], 3);
  PERFORM pg_temp.cand('female', ARRAY['english'], ARRAY['10_13'], 3);
  PERFORM pg_temp.cand('male', ARRAY['english'], ARRAY['10_13'], 3);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((v_res -> 'totaux' ->> 'prets')::integer = 3 AND (v_res -> 'totaux' ->> 'femmes')::integer = 2
    AND (v_res -> 'totaux' ->> 'hommes')::integer = 1 AND (v_res -> 'totaux' ->> 'entretiensPlanifies')::integer = 0
    AND (v_res -> 'totaux' ->> 'entretiensDejaPlanifies')::integer = 0 AND (v_res -> 'totaux' ->> 'creneauxLibres')::integer = 0
    AND (v_res -> 'totaux' ->> 'candidatsUtiles')::integer = 1 AND (v_res -> 'totaux' ->> 'elevesEnAttente')::integer = 1,
    'J1 : totaux ' || (v_res -> 'totaux')::text);
  v_l := pg_temp.ligne_de(v_res, f1);
  PERFORM pg_temp.verifier(v_l -> 'planification' ->> 'candidatureId' = f1::text AND (v_l -> 'planification' ->> 'version')::integer >= 1
    AND v_l -> 'planification' ->> 'cote' = 'female' AND (v_l -> 'planification' ->> 'creneauxOuverts')::boolean = false
    AND v_l -> 'planification' -> 'gestes' @> '["planifier_entretien","ouvrir_creneau_entretien"]'::jsonb
    AND v_l -> 'candidat' ->> 'nomComplet' = 'Candidat Fixture' AND v_l -> 'candidat' ->> 'reference' LIKE 'CAND-%',
    'J2 : planification ' || v_l::text);
  -- Un creneau d'entretien ouvert du cote et dans une langue du candidat : la liste le dit.
  v_cr := gen_random_uuid();
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.entretien_creneaux (id, cote, debut, duree_minutes, langues, ouvert_par)
  VALUES (v_cr, 'female', pg_catalog.now() + interval '3 days', 30, ARRAY['francais'], auth.uid());
  PERFORM set_config('session_replication_role', 'origin', true);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((v_res -> 'totaux' ->> 'creneauxLibres')::integer = 1, 'J3 : un creneau libre compte');
  RAISE NOTICE 'J (en-tete, planification) : ok';
END $j$;
ROLLBACK;

-- ===== K. La mesure : 400 candidats, 50 eleves sans classe
BEGIN;
DO $k$
DECLARE
  v_t0 timestamptz; v_ms numeric; v_res jsonb; v_cur uuid; i integer; v_genre text; v_langs text[]; v_pub text[]; v_nb integer;
  v_coh text[] := ARRAY['enfant_6_9', 'enfant_10_13', 'ado_14_17', 'adulte_18_plus'];
  v_lg text[] := ARRAY['francais', 'poular', 'english', 'francais'];
BEGIN
  PERFORM pg_temp.super();
  FOR i IN 1 .. 50 LOOP
    IF i % 5 = 0 THEN
      PERFORM pg_temp.mk_apprenant('Apprenant ' || i, 8, CASE WHEN i % 2 = 0 THEN 'female' ELSE 'male' END, 'lecture_lente',
                                   v_lg[1 + i % 4], ARRAY['soir'], 'Europe/Paris');
    ELSE
      PERFORM pg_temp.mk_eleve('Eleve ' || i, CASE WHEN i % 2 = 0 THEN 'female' ELSE 'male' END, 'minor',
                               v_coh[1 + i % 3], v_lg[1 + i % 4], 'lecture_lente');
    END IF;
  END LOOP;
  FOR i IN 1 .. 400 LOOP
    v_genre := CASE WHEN i % 6 = 0 THEN 'female' ELSE 'male' END;
    PERFORM pg_temp.cand(v_genre, ARRAY[v_lg[1 + i % 4], v_lg[1 + (i + 1) % 4]], ARRAY[(ARRAY['6_9', '10_13', '14_17', 'adultes'])[1 + i % 4], '10_13'],
      i % 120, p_disp => '[{"jour":1,"debut":"17:00","fin":"22:00"},{"jour":3,"debut":"17:00","fin":"22:00"},{"jour":5,"debut":"17:00","fin":"22:00"},{"jour":6,"debut":"17:00","fin":"22:00"}]'::jsonb);
  END LOOP;
  -- Les statistiques, comme l'autovacuum les aurait posees en production.
  ANALYZE;
  v_t0 := clock_timestamp();
  v_res := public.entretiens_a_faire(10);
  v_ms := extract(epoch FROM clock_timestamp() - v_t0) * 1000;
  v_nb := (v_res -> 'totaux' ->> 'prets')::integer;
  RAISE NOTICE 'K : % candidats prets, % utiles, 1re page de 10 en % ms', v_nb, v_res -> 'totaux' ->> 'candidatsUtiles', round(v_ms);
  PERFORM pg_temp.verifier(v_nb = 400 AND jsonb_array_length(v_res -> 'lignes') = 10, 'K1 : 400 candidats, 10 lignes');
  PERFORM pg_temp.verifier(pg_temp.noms_ok(v_res), 'K1b : les noms different de private.cand_ligne_json');
  PERFORM pg_temp.verifier(v_ms < 1000, 'K2 : 400 candidats, 50 eleves : ' || round(v_ms) || ' ms (budget CI 1000 ms)');
  -- Page 2 : un seul appel, avec le curseur de la page 1 (rendu par le premier appel).
  v_cur := (v_res ->> 'suivant')::uuid;
  v_t0 := clock_timestamp();
  v_res := public.entretiens_a_faire(10, v_cur);
  v_ms := extract(epoch FROM clock_timestamp() - v_t0) * 1000;
  RAISE NOTICE 'K : page 2 (un appel) en % ms', round(v_ms);
  v_t0 := clock_timestamp();
  v_res := public.entretiens_a_faire(50);
  v_ms := extract(epoch FROM clock_timestamp() - v_t0) * 1000;
  RAISE NOTICE 'K : limite 50 (un appel) en % ms', round(v_ms);
  RAISE NOTICE 'K (mesure) : ok';
END $k$;
ROLLBACK;

-- ===== O. Le nombre de personnes debloquees (cas O1 du relecteur) : 6 garcons qui attendent, 5 jours d'anciennete,
--        passent avant 1 garcon, 60 jours d'anciennete.
BEGIN;
DO $o$
DECLARE v_res jsonb; x uuid; y uuid; i integer;
BEGIN
  PERFORM pg_temp.super();
  FOR i IN 1 .. 6 LOOP
    PERFORM pg_temp.mk_eleve('Garcon ' || i, 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  END LOOP;
  PERFORM pg_temp.mk_eleve('Garcon Z', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  x := pg_temp.cand('male', ARRAY['francais'], ARRAY['6_9'], 5);
  y := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 60);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[x, y], 'O1 : les 6 d''abord ; obtenu ' || pg_temp.ids(v_res)::text);
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, x) ->> 'personnesDebloquees')::integer = 6, 'O2 : six personnes debloquees');
  RAISE NOTICE 'O (personnes debloquees) : ok';
END $o$;
ROLLBACK;

-- ===== P. Un recrute au plafond de classes ne couvre plus le segment
BEGIN;
DO $p$
DECLARE v_res jsonb; r uuid; c1 uuid; v_cl uuid;
BEGIN
  PERFORM pg_temp.super();
  PERFORM pg_temp.mk_eleve('Garcon A', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'enseignant.classes_max';
  IF NOT FOUND THEN INSERT INTO public.app_config (key, value) VALUES ('enseignant.classes_max', '1'::jsonb); END IF;
  PERFORM set_config('session_replication_role', 'origin', true);
  r := pg_temp.recrute('male', ARRAY['francais'], NULL, false);
  c1 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 3);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, c1) -> 'principal' ->> 'recrutes')::integer = 1
    AND (v_res -> 'totaux' ->> 'recrutesAuPlafond')::integer = 0, 'P1 : un recrute avec de la place couvre : ' || (v_res -> 'totaux')::text);
  -- Il prend sa premiere classe : il est au plafond (1), il ne couvre plus.
  v_cl := pg_temp.mk_classe('OF P', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[2, 4, 6], ARRAY[10, 10, 10], 'Europe/Paris', 5, r);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, c1) -> 'principal' ->> 'recrutes')::integer = 0
    AND (v_res -> 'totaux' ->> 'recrutesAuPlafond')::integer = 1 AND (v_res -> 'totaux' ->> 'recrutes')::integer = 1,
    'P2 : au plafond, il ne couvre plus : ' || (v_res -> 'totaux')::text);
  RAISE NOTICE 'P (plafond) : ok';
END $p$;
ROLLBACK;

-- ===== Q. La porte d'un porteur de mission : il faut `lire` ET `planifier_entretien`
BEGIN;
DO $q$
DECLARE v_adm uuid; v_p uuid; v_m uuid; f1 uuid; v_res jsonb;
BEGIN
  v_adm := pg_temp.admin();
  PERFORM pg_temp.mk_eleve('Fille A', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  f1 := pg_temp.cand('female', ARRAY['francais'], ARRAY['10_13'], 3);
  v_p := pg_temp.mk_ens('female', ARRAY['francais'], 'Porteuse');
  v_m := gen_random_uuid();
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO private.missions (id, nom, gestes, cree_par, cle_creation)
  VALUES (v_m, 'Mission fixture', ARRAY['planifier_entretien'], v_adm, gen_random_uuid());
  INSERT INTO private.mission_attributions (mission_id, profile_id, accorde_par, debut, perimetre, cle_accord)
  VALUES (v_m, v_p, v_adm, pg_catalog.clock_timestamp() - interval '1 hour', '{"cote":"female"}'::jsonb, gen_random_uuid());
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.agir_comme(v_p, 'teacher');
  -- Seulement planifier_entretien : aucune ligne, aucun total.
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = '{}'::uuid[] AND (v_res -> 'totaux' ->> 'prets')::integer = 0,
    'Q1 : un porteur sans `lire` ne voit rien ; obtenu ' || v_res::text);
  -- Avec `lire` en plus : la ligne apparait, et il peut planifier.
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE private.missions SET gestes = ARRAY['lire', 'planifier_entretien'] WHERE id = v_m;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = ARRAY[f1]
    AND (pg_temp.ligne_de(v_res, f1) -> 'planification' ->> 'peutPlanifier')::boolean, 'Q2 : lire + planifier ; obtenu ' || v_res::text);
  -- Seulement `lire` : il voit la ligne, mais ne peut pas planifier (la liste est pour planifier : aucune ligne).
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE private.missions SET gestes = ARRAY['lire'] WHERE id = v_m;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier(pg_temp.ids(v_res) = '{}'::uuid[], 'Q3 : lire seul ne suffit pas ; obtenu ' || v_res::text);
  RAISE NOTICE 'Q (missions) : ok';
END $q$;
ROLLBACK;

-- ===== R. Le reglage du plafond ecrit en texte, et les trois formes du nom
BEGIN;
DO $r$
DECLARE v_res jsonb; r uuid; c1 uuid; c2 uuid; c3 uuid; c4 uuid; v_cl uuid;
BEGIN
  PERFORM pg_temp.super();
  PERFORM pg_temp.mk_eleve('Garcon A', 'male', 'minor', 'enfant_10_13', 'francais', 'lecture_lente');
  -- Le reglage ecrit en texte : "2" est lu comme 2 (la porte accepte un nombre ecrit en texte).
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.app_config SET value = '"2"'::jsonb WHERE key = 'enseignant.classes_max';
  IF NOT FOUND THEN INSERT INTO public.app_config (key, value) VALUES ('enseignant.classes_max', '"2"'::jsonb); END IF;
  PERFORM set_config('session_replication_role', 'origin', true);
  r := pg_temp.recrute('male', ARRAY['francais'], NULL, false);
  c1 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 3);
  PERFORM pg_temp.mk_classe('OF R1', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[2, 4, 6], ARRAY[10, 10, 10], 'Europe/Paris', 5, r);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, c1) -> 'principal' ->> 'recrutes')::integer = 1
    AND (v_res -> 'totaux' ->> 'recrutesAuPlafond')::integer = 0,
    'R1 : une classe sur un plafond "2" : il a encore de la place : ' || (v_res -> 'totaux')::text);
  PERFORM pg_temp.mk_classe('OF R2', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[11, 11, 11], 'Europe/Paris', 5, r);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier((pg_temp.ligne_de(v_res, c1) -> 'principal' ->> 'recrutes')::integer = 0
    AND (v_res -> 'totaux' ->> 'recrutesAuPlafond')::integer = 1,
    'R2 : deux classes sur un plafond "2" : au plafond : ' || (v_res -> 'totaux')::text);
  -- Un plafond hors bornes est borne par la porte (0 devient 1) : une classe suffit.
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'enseignant.classes_max';
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier(app_private.classes_max_par_enseignant() = 1, 'R3 : la porte borne 0 a 1');
  -- Les trois formes du nom : latin, non latin sans nom latin, non latin avec nom latin.
  c2 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 4);
  c3 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 5);
  c4 := pg_temp.cand('male', ARRAY['francais'], ARRAY['10_13'], 6);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.candidatures SET nom_complet = U&'\0645\062D\0645\062F' WHERE id = c3;
  UPDATE public.candidatures SET nom_complet = U&'\0645\062D\0645\062F', nom_latin = 'Nom Latin Fixture',
         nom_latin_confirme_le = pg_catalog.now() WHERE id = c4;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_res := public.entretiens_a_faire(10);
  PERFORM pg_temp.verifier(jsonb_array_length(v_res -> 'lignes') >= 4 AND pg_temp.noms_ok(v_res),
    'R4 : les noms different de private.cand_ligne_json : ' || (v_res -> 'lignes' -> 0 -> 'candidat')::text);
  PERFORM pg_temp.verifier(pg_temp.ligne_de(v_res, c4) -> 'candidat' ->> 'nomLatin' = 'Nom Latin Fixture'
    AND pg_temp.ligne_de(v_res, c3) -> 'candidat' -> 'nomLatin' = 'null'::jsonb
    AND pg_temp.ligne_de(v_res, c2) -> 'candidat' ->> 'nomLatin' = 'Candidat Fixture', 'R5 : les trois formes du nom');
  RAISE NOTICE 'R (plafond en texte, noms) : ok';
END $r$;
ROLLBACK;

SELECT 'OF-S1 : tous les scenarios sont verts' AS verdict;
