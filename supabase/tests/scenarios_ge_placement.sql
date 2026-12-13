-- GESTION-ELEVES V1-S-PLACEMENT (29/11/2026) : scenarios de acceptation, CONTRAT-V1 §3.3.
--   A. PL-0 : un associe qui n'a que les capacites d'admission decide les demandes de famille ou d'adulte et ne lit
--      AUCUNE candidature d'enseignant (cinq lectures, une par une, plus le moteur de gestes) ; retrait de capacite.
--   B. ge_placement_refus : un cas de refus et un de reussite par regle (mixite eteinte puis allumee).
--   C. Les gestes : placer_eleve, placer_plusieurs, accepter_et_placer (succes partiel), retirer_de_classe,
--      enregistrer_depart / annuler_depart / tache des departs echus, regler_mixite_enfants, lire_reglages_placement :
--      reussite, refus, idempotence (meme cle rejouee, meme cle autre chose), capacite absente, role refuse.
--   D. Les portes existantes : ajouter_eleve_groupe (photo, type, genre), transferer_eleve et fusionner_classes
--      (fratrie, genre, photo ; rien n'est deplace au premier conflit).
-- Rejoue sur une base neuve, apres stub_auth.sql, toutes les migrations (socle compris). Tout est annule a la fin.
-- Un echec leve 'GE-PLACEMENT ROUGE : ...'. Aucun nom reel de personne.
\o /dev/null
BEGIN;
-- MIX-ACTIVER (20261210207400, 03/12/2026) allume classes.mixite_enfants ; ce scenario part d'un reglage eteint.
UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'classes.mixite_enfants';

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'GE-PLACEMENT ROUGE : %', p_label; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.u(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT pg_catalog.md5('ge-pl-' || p_n)::uuid $$;
CREATE FUNCTION pg_temp.k(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT pg_catalog.md5('ge-pl-cle-' || p_n)::uuid $$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := CASE WHEN p_id IS NULL THEN '{}'
                ELSE pg_catalog.json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal2',
                       'app_metadata', pg_catalog.json_build_object('role', p_role))::text END;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.uid', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

-- Un appel sous le role authenticated, au nom d'un compte ; rend le jsonb.
CREATE FUNCTION pg_temp.en(p_id uuid, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;

-- Un appel qui doit etre refuse avec ce code SQLSTATE.
CREATE FUNCTION pg_temp.refus_en(p_id uuid, p_role text, p_sql text, p_code text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_passe boolean := false; v_code text; v_msg text;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated';
    EXECUTE p_sql;
    v_passe := true;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE; v_msg := SQLERRM;
  END;
  EXECUTE 'RESET ROLE';
  IF v_passe THEN RAISE EXCEPTION 'GE-PLACEMENT ROUGE : % (aucun refus)', p_label; END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'GE-PLACEMENT ROUGE : % (code % au lieu de % : %)', p_label, v_code, p_code, v_msg;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Aujourd'hui, dans le fuseau de l'academie (comme les fonctions).
CREATE FUNCTION pg_temp.jour() RETURNS date LANGUAGE sql STABLE AS $$
  SELECT (pg_catalog.now() AT TIME ZONE coalesce(
    (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC'))::date $$;

CREATE FUNCTION pg_temp.membre(p_eleve uuid, p_classe uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM public.groupe_membres m
                  WHERE m.student_id = p_eleve AND m.groupe_id = p_classe AND m.left_at IS NULL) $$;

-- ------------------------------------------------------------------------------------------------------------
-- Fixtures. admin a1 ; associes : h3 (capacites par defaut), h5 (classes.placer retiree), h6 (inscriptions.decider
-- retiree) ; tuteur g1 ; un enseignant te et sa candidature (cote de h3) ; enfants k1 (garcon) et k2 (fille), freres ;
-- k3 (garcon), k4 (fille sans photo), k5 (compte desactive) ; une adulte u1 ; classes cf (filles), cm (garcons),
-- ci (indetermine), ca (adulte, femmes), cp (indetermine, 1 place), cx (cloturee), p1 et p2 (paralleles).
-- ------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email) SELECT pg_temp.u(s), 'gepl-' || s || '@test.invalid'
  FROM unnest(ARRAY['a1','h3','h5','h6','g1','te','k1','k2','k3','k4','k5','u1','g2']) AS s;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('foyer1'), 'Europe/Paris'),
  (pg_temp.u('foyer2'), 'Europe/Paris'), (pg_temp.u('foyer3'), 'Europe/Paris'), (pg_temp.u('foyer4'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender,
                             photo_storage_key) VALUES
 (pg_temp.u('a1'), 'GEPL-ADM-0001', 'admin', NULL, 'Direction', 'Essai', 'active', 'male', NULL),
 (pg_temp.u('h3'), 'GEPL-ASS-0003', 'associe', NULL, 'Collab', 'Trois', 'active', 'female', NULL),
 (pg_temp.u('h5'), 'GEPL-ASS-0005', 'associe', NULL, 'Collab', 'Cinq', 'active', 'female', NULL),
 (pg_temp.u('h6'), 'GEPL-ASS-0006', 'associe', NULL, 'Collab', 'Six', 'active', 'female', NULL),
 (pg_temp.u('g1'), 'GEPL-TUT-0001', 'guardian', pg_temp.u('foyer1'), 'Tuteur', 'Un', 'active', 'female', NULL),
 (pg_temp.u('g2'), 'GEPL-TUT-0002', 'guardian', pg_temp.u('foyer3'), 'Tuteur', 'Deux', 'active', 'female', NULL),
 (pg_temp.u('te'), 'GEPL-ENS-0001', 'teacher', NULL, 'Candidat', 'Enseignant', 'pending_kyc', 'female', NULL),
 (pg_temp.u('k1'), 'GEPL-ELE-0001', 'student', pg_temp.u('foyer1'), 'Garcon', 'Un', 'active', 'male', 'photos/k1.jpg'),
 (pg_temp.u('k2'), 'GEPL-ELE-0002', 'student', pg_temp.u('foyer1'), 'Fille', 'Deux', 'active', 'female', 'photos/k2.jpg'),
 (pg_temp.u('k3'), 'GEPL-ELE-0003', 'student', pg_temp.u('foyer2'), 'Garcon', 'Trois', 'active', 'male', 'photos/k3.jpg'),
 (pg_temp.u('k4'), 'GEPL-ELE-0004', 'student', pg_temp.u('foyer3'), 'Fille', 'Quatre', 'active', 'female', NULL),
 (pg_temp.u('k5'), 'GEPL-ELE-0005', 'student', pg_temp.u('foyer4'), 'Garcon', 'Cinq', 'disabled', 'male', 'photos/k5.jpg'),
 (pg_temp.u('u1'), 'GEPL-ADU-0001', 'student', pg_temp.u('foyer4'), 'Adulte', 'Une', 'active', 'female', NULL);
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
SELECT pg_temp.u(s), t::public.student_type, 'standard', 'forbidden'
  FROM (VALUES ('k1','minor'),('k2','minor'),('k3','minor'),('k4','minor'),('k5','minor'),('u1','autonomous')) v(s, t);
UPDATE public.households SET primary_guardian_id = pg_temp.u('g1') WHERE id = pg_temp.u('foyer1');
UPDATE public.households SET primary_guardian_id = pg_temp.u('g2') WHERE id = pg_temp.u('foyer3');

INSERT INTO public.groupes (id, teacher_id, etat, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana,
                            langue_code, genre_public, niveau) VALUES
 (pg_temp.u('cf'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL filles', 3, 18, 'Europe/Paris', 'francais', 'femmes', 'debut_lettres'),
 (pg_temp.u('cm'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL garcons', 4, 18, 'Europe/Paris', 'francais', 'hommes', 'debut_lettres'),
 (pg_temp.u('ci'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL indetermine', 5, 18, 'Europe/Paris', 'francais', 'indetermine', 'debut_lettres'),
 (pg_temp.u('ca'), NULL, 'en_attente_enseignant', 'adulte', 3, 'GEPL adultes', 6, 18, 'Europe/Paris', 'francais', 'femmes', 'debut_lettres'),
 (pg_temp.u('cp'), NULL, 'en_attente_enseignant', 'enfant', 1, 'GEPL une place', 7, 18, 'Europe/Paris', 'francais', 'indetermine', 'debut_lettres'),
 (pg_temp.u('p1'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL parallele un', 1, 17, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('p2'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL parallele deux', 1, 17, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('p3'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL parallele trois', 1, 17, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('p4'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL parallele quatre', 1, 17, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('p5'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL parallele cinq', 1, 17, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('p6'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL parallele six', 1, 17, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('cx'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL cloturee', 2, 18, 'Europe/Paris', 'francais', 'indetermine', 'debut_lettres');
UPDATE public.groupes SET ended_at = now(), ended_by = pg_temp.u('a1'), end_reason = 'essai' WHERE id = pg_temp.u('cx');

-- Retraits de capacites (les valeurs par defaut de l'associe sont : tout ce qui est « oui » au contrat).
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle) VALUES
 (pg_temp.u('h5'), 'classes.placer', 'retiree', pg_temp.u('a1'), 'essai de retrait', pg_temp.k('ret5')),
 (pg_temp.u('h6'), 'inscriptions.decider', 'retiree', pg_temp.u('a1'), 'essai de retrait', pg_temp.k('ret6'));

-- Une candidature d'enseignant, du cote de h3 (femme) : la cible de PL-0.
INSERT INTO public.candidatures (id, profile_id, type_code, genre, nom_complet, etape, etat, issue, en_pause, source)
VALUES (pg_temp.u('cand-ens'), pg_temp.u('te'), 'enseignant', 'female', 'Candidat Enseignant', 'prequalification',
        'en_examen', 'en_cours', false, 'lien_public');
INSERT INTO public.candidature_contacts (candidature_id, courriel, telephone)
VALUES (pg_temp.u('cand-ens'), 'ens-gepl@exemple.invalid', '+33000000000');

-- ============================================================================================================
-- B. ge_placement_refus (appelee en postgres : la fonction est privee).
-- ============================================================================================================
DO $b$
DECLARE
  v_r text[];
BEGIN
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai(v_r = ARRAY[]::text[], 'B1. une fille avec photo entre dans la classe des filles : aucune raison');
  v_r := private.ge_placement_refus(pg_temp.u('k1'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai(v_r = ARRAY['genre_incompatible'], 'B2. un garcon dans la classe des filles : genre_incompatible (mixite eteinte)');
  v_r := private.ge_placement_refus(pg_temp.u('k4'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai(v_r = ARRAY['photo_manquante'], 'B3. une fille sans photo : photo_manquante (F1)');
  v_r := private.ge_placement_refus(pg_temp.u('u1'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai('type_incompatible' = ANY (v_r), 'B4. une adulte dans une classe d''enfants : type_incompatible');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('ca'));
  PERFORM pg_temp.vrai('type_incompatible' = ANY (v_r), 'B5. une enfant dans une classe d''adultes : type_incompatible');
  v_r := private.ge_placement_refus(pg_temp.u('u1'), pg_temp.u('ca'));
  PERFORM pg_temp.vrai(v_r = ARRAY[]::text[], 'B6. l''adulte entre dans la classe d''adultes de son genre');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('cx'));
  PERFORM pg_temp.vrai('classe_fermee' = ANY (v_r), 'B7. une classe cloturee : classe_fermee');
  v_r := private.ge_placement_refus(pg_temp.u('k5'), pg_temp.u('cm'));
  PERFORM pg_temp.vrai('eleve_non_officiel' = ANY (v_r), 'B8. un compte desactive : eleve_non_officiel');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), '00000000-0000-0000-0000-000000000001'::uuid);
  PERFORM pg_temp.vrai(v_r = ARRAY['classe_introuvable'], 'B9. une classe inconnue : classe_introuvable');

  -- classe_pleine et deja_en_classe (cp n'a qu'une place).
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('cp'), pg_temp.u('k3'));
  v_r := private.ge_placement_refus(pg_temp.u('k4'), pg_temp.u('cp'));
  PERFORM pg_temp.vrai('classe_pleine' = ANY (v_r), 'B10. une classe sans place : classe_pleine');
  v_r := private.ge_placement_refus(pg_temp.u('k3'), pg_temp.u('cm'));
  PERFORM pg_temp.vrai('deja_en_classe' = ANY (v_r), 'B11. un eleve deja en classe : deja_en_classe');
  -- D3 (decision du directeur du 29/10) : une classe indeterminee non mixte n'accueille personne, quel que soit l'eleve.
  UPDATE public.groupes SET seuil_max = 3 WHERE id = pg_temp.u('cp');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('cp'));
  PERFORM pg_temp.vrai('genre_classe_a_regler' = ANY (v_r), 'B12. classe indeterminee non mixte : une fille est refusee (genre_classe_a_regler)');
  v_r := private.ge_placement_refus(pg_temp.u('k1'), pg_temp.u('cp'));
  PERFORM pg_temp.vrai('genre_classe_a_regler' = ANY (v_r), 'B13. ... et un garcon aussi');
  v_r := private.ge_placement_refus(pg_temp.u('u1'), pg_temp.u('cp'));
  PERFORM pg_temp.vrai('genre_classe_a_regler' = ANY (v_r), 'B13b. ... et un adulte (la regle porte sur la classe)');
  -- Un enfant de genre inconnu n'echappe pas a la regle.
  UPDATE public.profiles SET gender = NULL WHERE id = pg_temp.u('k3');
  v_r := private.ge_placement_refus(pg_temp.u('k3'), pg_temp.u('cp'));
  PERFORM pg_temp.vrai('genre_eleve_inconnu' = ANY (v_r), 'B13c. un enfant de genre inconnu dans une classe indeterminee (seul membre) : genre_eleve_inconnu');
  v_r := private.ge_placement_refus(pg_temp.u('k3'), pg_temp.u('cm'));
  PERFORM pg_temp.vrai('genre_incompatible' = ANY (v_r), 'B13d. un enfant de genre inconnu dans une classe de garcons : refuse');
  UPDATE public.profiles SET gender = 'male' WHERE id = pg_temp.u('k3');
  -- Une classe sans genre (NULL) : meme refus.
  UPDATE public.groupes SET genre_public = NULL WHERE id = pg_temp.u('cp');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('cp'));
  PERFORM pg_temp.vrai('genre_classe_a_regler' = ANY (v_r), 'B13e. une classe sans genre : genre_classe_a_regler');
  UPDATE public.groupes SET genre_public = 'indetermine' WHERE id = pg_temp.u('cp');
  -- D4 : classe d'enfants mixte, reglage eteint : fermee. Reglage allume : plus aucun des deux codes.
  UPDATE public.groupes SET mixte = true WHERE id = pg_temp.u('cp');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('cp'));
  PERFORM pg_temp.vrai(v_r = ARRAY['mixite_enfants_fermee'], 'B13f. classe d''enfants mixte, mixite eteinte : mixite_enfants_fermee seule');

  -- Fratrie : k1 dans ci, donc k2 refusee dans ci (meme foyer, deux enfants).
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('ci'), pg_temp.u('k1'));
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('ci'));
  PERFORM pg_temp.vrai('fratrie_meme_classe' = ANY (v_r), 'B14. le frere est deja dans la classe : fratrie_meme_classe');
  v_r := private.ge_placement_refus(pg_temp.u('k3'), pg_temp.u('ci'));
  PERFORM pg_temp.vrai(NOT ('fratrie_meme_classe' = ANY (v_r)), 'B15. un enfant d''un autre foyer : pas de fratrie');

  -- Mixite des enfants allumee : la classe mixte accepte filles et garcons ; une classe d'un genre precis reste d'un genre (D2).
  UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'classes.mixite_enfants';
  v_r := private.ge_placement_refus(pg_temp.u('k1'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai('genre_incompatible' = ANY (v_r), 'B16. mixite allumee : la classe des filles reste refusee a un garcon (D2)');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('cp'));
  PERFORM pg_temp.vrai(NOT ('genre_incompatible' = ANY (v_r) OR 'genre_classe_a_regler' = ANY (v_r) OR 'mixite_enfants_fermee' = ANY (v_r)),
    'B17. mixite allumee : une fille dans la classe mixte qui a deja un garcon');
  v_r := private.ge_placement_refus(pg_temp.u('u1'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai('type_incompatible' = ANY (v_r), 'B18. mixite allumee : la regle du type ne bouge pas');
  UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'classes.mixite_enfants';
  UPDATE public.groupes SET mixte = false WHERE id = pg_temp.u('cp');

  -- F1 reglable : placement.photo_enfant_obligatoire (vrai par defaut, seme par la migration).
  PERFORM pg_temp.vrai((SELECT value FROM public.app_config WHERE key = 'placement.photo_enfant_obligatoire') = 'true'::jsonb,
    'B18b. le reglage de la photo est seme a vrai');
  UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'placement.photo_enfant_obligatoire';
  v_r := private.ge_placement_refus(pg_temp.u('k4'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai(NOT ('photo_manquante' = ANY (v_r)), 'B18c. photo non obligatoire : une enfant sans photo n''est plus refusee');
  DELETE FROM public.app_config WHERE key = 'placement.photo_enfant_obligatoire';
  v_r := private.ge_placement_refus(pg_temp.u('k4'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai('photo_manquante' = ANY (v_r), 'B18d. reglage absent : photo obligatoire par defaut');
  INSERT INTO public.app_config (key, value) VALUES ('placement.photo_enfant_obligatoire', 'true'::jsonb);

  -- Depart ouvert : passe (date future) puis echu.
  INSERT INTO public.eleve_departs (eleve_id, foyer_id, nature, date_effet, motif, enregistre_par)
  VALUES (pg_temp.u('k4'), pg_temp.u('foyer3'), 'autre', pg_temp.jour() + 5, 'essai de depart futur', pg_temp.u('a1'));
  v_r := private.ge_placement_refus(pg_temp.u('k4'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai(NOT ('eleve_non_officiel' = ANY (v_r)), 'B19. un depart a date future ne rend pas l''eleve non officiel');
  UPDATE public.eleve_departs SET date_effet = pg_temp.jour() - 1 WHERE eleve_id = pg_temp.u('k4');
  v_r := private.ge_placement_refus(pg_temp.u('k4'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai('eleve_non_officiel' = ANY (v_r), 'B20. un depart echu : eleve_non_officiel');
  UPDATE public.eleve_departs SET annule_le = now(), annule_par = pg_temp.u('a1'), annule_motif = 'essai' WHERE eleve_id = pg_temp.u('k4');

  -- Le premier code de la liste est le code du refus : l'ordre est celui du contrat.
  v_r := private.ge_placement_refus(pg_temp.u('k5'), pg_temp.u('cx'));
  PERFORM pg_temp.vrai(v_r[1] = 'eleve_non_officiel' AND v_r[2] = 'classe_fermee', 'B21. l''ordre des raisons suit le contrat');

  -- Droits : privee, aucun role de l'API.
  PERFORM pg_temp.vrai(NOT pg_catalog.has_function_privilege('authenticated', 'private.ge_placement_refus(uuid,uuid)', 'EXECUTE')
    AND NOT pg_catalog.has_function_privilege('anon', 'private.ge_placement_refus(uuid,uuid)', 'EXECUTE')
    AND NOT pg_catalog.has_function_privilege('service_role', 'private.ge_placement_refus(uuid,uuid)', 'EXECUTE'),
    'B22. ge_placement_refus : aucun EXECUTE pour les roles de l''API');
END
$b$;
DELETE FROM public.groupe_membres WHERE groupe_id IN (pg_temp.u('cp'), pg_temp.u('ci'));

-- ============================================================================================================
-- A. PL-0 : un associe sans mission, avec les capacites d'admission, ne lit AUCUNE candidature d'enseignant.
-- ============================================================================================================
SELECT pg_temp.refus_en(pg_temp.u('h3'), 'associe', 'SELECT public.lister_candidatures(''{}''::jsonb, ''recente'', 1)', '42501',
  'A1. lister_candidatures : un associe sans mission est refuse');
SELECT pg_temp.refus_en(pg_temp.u('h3'), 'associe',
  pg_catalog.format('SELECT public.lire_candidature(%L::uuid)', pg_temp.u('cand-ens')), '42501',
  'A2. lire_candidature : refuse (aucune ligne d''enseignant)');
SELECT pg_temp.refus_en(pg_temp.u('h3'), 'associe',
  pg_catalog.format('SELECT public.lire_contact_candidature(%L::uuid)', pg_temp.u('cand-ens')), '42501',
  'A3. lire_contact_candidature : refuse (aucun contact d''enseignant)');
SELECT pg_temp.refus_en(pg_temp.u('h3'), 'associe',
  'SELECT public.selection_resultats_file(''{}''::jsonb, ''recente'')', '42501',
  'A4. selection_resultats_file : refuse');
SELECT pg_temp.refus_en(pg_temp.u('h3'), 'associe',
  pg_catalog.format('SELECT public.voisins_candidature(reference, ''{}''::jsonb, ''recente'') FROM public.candidatures WHERE id = %L',
                    pg_temp.u('cand-ens')), '42501',
  'A5. voisins_candidature : refuse (aucun voisin d''enseignant)');

-- La troisieme branche de mission_acteur existe (c'est elle que PL-0 ajoute) ; elle n'ouvre rien d'autre.
DO $a$
DECLARE
  v_n integer;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u('h3'), 'associe');
  SELECT count(*) INTO v_n FROM private.mission_acteur();
  PERFORM pg_temp.vrai(v_n = 1, 'A6. mission_acteur rend une ligne pour l''associe qui a une capacite d''admission');
  PERFORM pg_temp.qui(pg_temp.u('h5'), 'associe');
  SELECT count(*) INTO v_n FROM private.mission_acteur();
  PERFORM pg_temp.vrai(v_n = 1, 'A7. ... et pour l''associe qui garde inscriptions.decider (h5 n''a perdu que classes.placer)');
  PERFORM pg_temp.qui(pg_temp.u('g1'), 'guardian');
  SELECT count(*) INTO v_n FROM private.mission_acteur();
  PERFORM pg_temp.vrai(v_n = 0, 'A8. mission_acteur ne rend rien pour un tuteur');
  PERFORM pg_temp.qui(pg_temp.u('a1'), 'admin');
  SELECT count(*) INTO v_n FROM private.mission_acteur();
  PERFORM pg_temp.vrai(v_n = 1, 'A9. mission_acteur : la direction n''a toujours qu''une ligne (pas de doublon)');

END
$a$;

DO $a2$
DECLARE
  v_g text;
  v_r jsonb;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u('h3'), 'associe');
  FOREACH v_g IN ARRAY ARRAY['accepter_admission','annuler_admission','rouvrir_admission','refuser','preciser_admission',
                             'valider_piece','planifier_entretien'] LOOP
    v_r := private.candidature_geste_ouvrir(pg_temp.u('cand-ens'), v_g, 'direction', pg_temp.u('h3'), 1,
                                             'gepl-cle-' || v_g || '-ens', 'motif', NULL);
    PERFORM pg_temp.vrai(v_r ? 'erreur' AND NOT (v_r ? 'ok'),
      'A10. candidature_geste_ouvrir : le geste ' || v_g || ' est refuse sur une candidature d''enseignant (' || coalesce(v_r ->> 'erreur', '?') || ')');
  END LOOP;
  PERFORM pg_temp.vrai(NOT private.ge_admission_droit(pg_temp.u('cand-ens'), 'accepter_admission'),
    'A11. ge_admission_droit : faux pour une candidature d''enseignant, meme avec la capacite');
END
$a2$;


-- B23. horaire_impossible : une seance a venir de l'eleve (hors de la classe) chevauche le creneau de la classe.
DO $b23$
DECLARE
  v_jour date := pg_temp.jour();
  v_mercredi timestamptz;
  v_s uuid;
  v_r text[];
BEGIN
  -- Le prochain mercredi (cf : jour 3, 18 h, Europe/Paris), 18 h 15 : chevauche le creneau de cf.
  v_mercredi := ((v_jour + ((3 - extract(isodow FROM v_jour)::int + 7) % 7 + 7))::timestamp + time '18:15')
                AT TIME ZONE 'Europe/Paris';
  INSERT INTO public.sessions (teacher_id, started_at, ended_at, session_type)
  VALUES (pg_temp.u('te'), v_mercredi, v_mercredi + interval '45 minutes', 'reunion') RETURNING id INTO v_s;
  INSERT INTO public.session_participants (session_id, profile_id, role) VALUES (v_s, pg_temp.u('k2'), 'student');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('cf'));
  PERFORM pg_temp.vrai('horaire_impossible' = ANY (v_r), 'B23. une seance a venir qui chevauche le creneau : horaire_impossible');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('cm'));
  PERFORM pg_temp.vrai(NOT ('horaire_impossible' = ANY (v_r)), 'B24. une classe a un autre creneau : pas de conflit d''horaire');
  DELETE FROM public.session_participants WHERE session_id = v_s;
  DELETE FROM public.sessions WHERE id = v_s;
END
$b23$;

-- ============================================================================================================
-- C. Les gestes.
-- ============================================================================================================
CREATE FUNCTION pg_temp.appel(p_qui text, p_role text, p_sql text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, p_sql) $$;
CREATE FUNCTION pg_temp.f(p_sql text, VARIADIC p_args text[]) RETURNS text LANGUAGE plpgsql AS $$
BEGIN RETURN pg_catalog.format(p_sql, VARIADIC p_args); END $$;

-- C1. placer_eleve
DO $c1$
DECLARE
  v jsonb;
BEGIN
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('cf')::text, 'placement d''essai', pg_temp.k('c1')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait' AND NOT (v ->> 'rejoue')::boolean
    AND v ->> 'message' = 'ge.codes.fait' AND v #>> '{donnees,phase}' = 'en_classe'
    AND (v #>> '{donnees,classe,id}')::uuid = pg_temp.u('cf') AND pg_temp.membre(pg_temp.u('k2'), pg_temp.u('cf')),
    'C1. placer_eleve : une fille avec photo est placee par un associe (capacite par defaut)');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('cf')::text, 'placement d''essai', pg_temp.k('c1')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND (v ->> 'rejoue')::boolean
    AND (SELECT count(*) FROM public.groupe_membres WHERE student_id = pg_temp.u('k2') AND groupe_id = pg_temp.u('cf')) = 1,
    'C2. la meme cle rejouee rend la meme reponse (rejoue) sans second placement');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('cm')::text, 'placement d''essai', pg_temp.k('c1')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'cle_deja_utilisee', 'C3. la meme cle avec une autre classe : cle_deja_utilisee');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('cf')::text, 'placement d''essai', pg_temp.k('c1b')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'deja_fait', 'C4. une autre cle, deja dans cette classe : deja_fait (rien ecrit)');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k1')::text, pg_temp.u('cf')::text, 'placement d''essai', pg_temp.k('c2')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'genre_incompatible'
    AND v #> '{params,raisons}' @> '["genre_incompatible", "fratrie_meme_classe"]'::jsonb AND NOT pg_temp.membre(pg_temp.u('k1'), pg_temp.u('cf')),
    'C5. un garcon dans la classe des filles : refus genre_incompatible, la liste des raisons est rendue');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k4')::text, pg_temp.u('cf')::text, 'placement d''essai', pg_temp.k('c3')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'photo_manquante', 'C6. une enfant sans photo : refus photo_manquante (F1)');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k4')::text, pg_temp.u('cf')::text, '  ', pg_temp.k('c4')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'motif_requis', 'C7. sans motif : motif_requis');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(NULL, %L, %L, %L)', pg_temp.u('cf')::text, 'placement d''essai', pg_temp.k('c5')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'parametre_invalide', 'C8. un eleve nul : parametre_invalide');
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.ge_journal WHERE geste = 'placer_eleve' AND issue = 'fait') = 1
    AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'placer_eleve' AND issue = 'refuse') >= 3,
    'C9. le journal garde la reussite et les refus metier');
END
$c1$;
SELECT pg_temp.refus_en(pg_temp.u('h5'), 'associe',
  pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('cm')::text, 'essai', pg_temp.k('c6')::text), '42501',
  'C10. placer_eleve : un associe a qui on a retire classes.placer est refuse');
SELECT pg_temp.refus_en(pg_temp.u('g1'), 'guardian',
  pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('cm')::text, 'essai', pg_temp.k('c7')::text), '42501',
  'C11. placer_eleve : un tuteur est refuse');
SELECT pg_temp.refus_en(pg_temp.u('a1'), 'admin',
  pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, NULL)', pg_temp.u('k3')::text, pg_temp.u('cm')::text, 'essai'), '22023',
  'C12. placer_eleve : une cle nulle leve 22023');
SELECT pg_temp.vrai(NOT pg_catalog.has_function_privilege('anon', 'public.placer_eleve(uuid,uuid,text,uuid)', 'EXECUTE')
  AND pg_catalog.has_function_privilege('authenticated', 'public.placer_eleve(uuid,uuid,text,uuid)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('service_role', 'public.placer_eleve(uuid,uuid,text,uuid)', 'EXECUTE'),
  'C13. droits : authenticated seulement');

-- C14. placer_plusieurs (succes partiel ligne par ligne)
DO $c14$
DECLARE
  v jsonb;
BEGIN
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.placer_plusieurs(%L::jsonb, %L, %L)',
    pg_catalog.jsonb_build_array(
      pg_catalog.jsonb_build_object('eleve', pg_temp.u('k1'), 'classe', pg_temp.u('cm')),
      pg_catalog.jsonb_build_object('eleve', pg_temp.u('k2'), 'classe', pg_temp.u('cm')),
      pg_catalog.jsonb_build_object('eleve', pg_temp.u('k3'), 'classe', pg_temp.u('cm')))::text,
    'placement groupe d''essai', pg_temp.k('pp1')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait_partiel'
    AND (v #>> '{params,places}')::int = 2 AND (v #>> '{params,refuses}')::int = 1
    AND pg_catalog.jsonb_array_length(v #> '{donnees,lignes}') = 3
    AND pg_temp.membre(pg_temp.u('k1'), pg_temp.u('cm')) AND pg_temp.membre(pg_temp.u('k3'), pg_temp.u('cm'))
    AND pg_temp.membre(pg_temp.u('k2'), pg_temp.u('cf')),
    'C14. placer_plusieurs : deux places, un refuse (deja en classe), ok vrai, aucune ligne n''annule les autres');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v #> '{donnees,lignes}') l
                         WHERE (l ->> 'eleve')::uuid = pg_temp.u('k2') AND l ->> 'code' = 'deja_en_classe' AND NOT (l ->> 'ok')::boolean),
    'C15. ... la ligne refusee dit pourquoi');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.placer_plusieurs(%L::jsonb, %L, %L)',
    pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('eleve', pg_temp.u('k2'), 'classe', pg_temp.u('cm')))::text,
    'placement groupe d''essai', pg_temp.k('pp2')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'aucun_place'
    AND pg_catalog.jsonb_array_length(v #> '{donnees,lignes}') = 1, 'C16. placer_plusieurs : rien de place : aucun_place, ok faux, lignes rendues');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.placer_plusieurs(%L::jsonb, %L, %L)', '[]', 'x motif', pg_temp.k('pp3')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'parametre_invalide', 'C17. placer_plusieurs : zero ligne : parametre_invalide');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.placer_plusieurs(%L::jsonb, %L, %L)',
    (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('eleve', pg_temp.u('k1'), 'classe', pg_temp.u('cm'))) FROM generate_series(1, 51))::text,
    'x motif', pg_temp.k('pp4')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'parametre_invalide', 'C18. placer_plusieurs : 51 lignes : parametre_invalide');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.placer_plusieurs(%L::jsonb, %L, %L)',
    pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('eleve', pg_temp.u('k2'), 'classe', pg_temp.u('cm')))::text,
    'placement groupe d''essai', pg_temp.k('pp2')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'aucun_place' AND NOT (v ->> 'rejoue')::boolean,
    'C19. un refus n''est pas enregistre : la meme cle renvoyee est reevaluee');
END
$c14$;

-- C20. retirer_de_classe
DO $c20$
DECLARE
  v jsonb;
BEGIN
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.retirer_de_classe(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('cm')::text, 'essai de retrait', pg_temp.k('r1')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'pas_dans_cette_classe', 'C20. retirer_de_classe : pas membre de cette classe : refus');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.retirer_de_classe(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('cf')::text, 'essai de retrait', pg_temp.k('r2')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait' AND v #>> '{donnees,phase}' = 'accepte_sans_classe'
    AND NOT pg_temp.membre(pg_temp.u('k2'), pg_temp.u('cf'))
    AND (SELECT left_reason FROM public.groupe_membres WHERE student_id = pg_temp.u('k2') AND groupe_id = pg_temp.u('cf')) = 'essai de retrait',
    'C21. retirer_de_classe : l''eleve redevient sans classe, motif garde');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.retirer_de_classe(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('cf')::text, 'essai de retrait', pg_temp.k('r2')::text));
  PERFORM pg_temp.vrai((v ->> 'rejoue')::boolean, 'C22. retirer_de_classe : la cle rejouee ne retire pas deux fois');
END
$c20$;
SELECT pg_temp.refus_en(pg_temp.u('h5'), 'associe',
  pg_temp.f('SELECT public.retirer_de_classe(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('cm')::text, 'essai', pg_temp.k('r3')::text), '42501',
  'C23. retirer_de_classe : sans classes.placer, refuse');

-- C24. depart date
DO $c24$
DECLARE
  v jsonb;
  v_n integer;
BEGIN
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.enregistrer_depart(%L, %L::date, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.jour()::text, 'depart_famille', 'la famille part', pg_temp.k('d1')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND (v #>> '{donnees,sortieImmediate}')::boolean
    AND NOT pg_temp.membre(pg_temp.u('k3'), pg_temp.u('cm')) AND (v #>> '{donnees,facturesOuvertes}')::int >= 0
    AND EXISTS (SELECT 1 FROM public.eleve_departs WHERE eleve_id = pg_temp.u('k3') AND annule_le IS NULL AND date_effet = pg_temp.jour()),
    'C24. enregistrer_depart a la date du jour : la sortie de classe est immediate, une ligne de depart');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.enregistrer_depart(%L, %L::date, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.jour()::text, 'autre', 'second essai', pg_temp.k('d2')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' IN ('deja_parti', 'eleve_non_officiel'), 'C25. un second depart : refuse (' || (v ->> 'code') || ')');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.enregistrer_depart(%L, %L::date, %L, %L, %L)', pg_temp.u('k1')::text, (pg_temp.jour() + 3)::text, 'radiation', 'essai', pg_temp.k('d3')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'parametre_invalide' AND v #>> '{params,champ}' = 'p_nature', 'C26. la nature radiation est refusee (vague 2)');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.enregistrer_depart(%L, %L::date, %L, %L, %L)', pg_temp.u('k1')::text, (pg_temp.jour() - 1)::text, 'autre', 'essai', pg_temp.k('d4')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'parametre_invalide' AND v #>> '{params,champ}' = 'p_date_effet', 'C27. une date passee : parametre_invalide');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.enregistrer_depart(%L, %L::date, %L, %L, %L)', pg_temp.u('k1')::text, (pg_temp.jour() + 93)::text, 'autre', 'essai', pg_temp.k('d5')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'parametre_invalide', 'C28. au-dela de 92 jours : parametre_invalide');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.enregistrer_depart(%L, %L::date, %L, %L, %L)', pg_temp.u('k5')::text, pg_temp.jour()::text, 'autre', 'essai', pg_temp.k('d6')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'eleve_non_officiel', 'C29. un eleve hors de l''effectif officiel : eleve_non_officiel');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.enregistrer_depart(%L, %L::date, %L, %L, %L)', pg_temp.u('k1')::text, (pg_temp.jour() + 10)::text, 'fin_parcours', 'fin de parcours', pg_temp.k('d7')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND NOT (v #>> '{donnees,sortieImmediate}')::boolean AND pg_temp.membre(pg_temp.u('k1'), pg_temp.u('cm')),
    'C30. un depart a date future : l''eleve reste en classe jusqu''a la date');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('g1') AND n.evenement = 'eleve_depart_enregistre'
                                AND n.params ->> 'prenom' = 'Garcon')
    AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire IN (pg_temp.u('k1'), pg_temp.u('k3')) AND n.evenement = 'eleve_depart_enregistre'),
    'C30b. la famille est prevenue du depart (notification au tuteur, jamais a l''enfant, jamais le motif)');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'eleve_depart_enregistre' AND n.params::text LIKE '%fin de parcours%'),
    'C30c. le motif interne n''est dans aucune notification');
  PERFORM pg_temp.vrai(private.ge_departs_echus() = 0 AND pg_temp.membre(pg_temp.u('k1'), pg_temp.u('cm')), 'C31. la tache du jour ne touche pas un depart pas encore echu');
  UPDATE public.eleve_departs SET date_effet = pg_temp.jour() - 1 WHERE eleve_id = pg_temp.u('k1') AND annule_le IS NULL;
  v_n := private.ge_departs_echus();
  PERFORM pg_temp.vrai(v_n = 1 AND NOT pg_temp.membre(pg_temp.u('k1'), pg_temp.u('cm')), 'C32. la tache du jour sort de classe l''eleve dont le depart est echu');
  PERFORM pg_temp.vrai(private.ge_departs_echus() = 0, 'C33. ... et elle est idempotente');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.annuler_depart(%L, %L, %L)', pg_temp.u('k1')::text, 'la famille reste', pg_temp.k('d8')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND NOT pg_temp.membre(pg_temp.u('k1'), pg_temp.u('cm'))
    AND EXISTS (SELECT 1 FROM public.eleve_departs WHERE eleve_id = pg_temp.u('k1') AND annule_le IS NOT NULL),
    'C34. annuler_depart : le depart est annule, l''eleve n''est pas remis en classe');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.annuler_depart(%L, %L, %L)', pg_temp.u('k1')::text, 'encore', pg_temp.k('d9')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'introuvable', 'C35. annuler_depart : plus de depart ouvert : introuvable');
END
$c24$;
SELECT pg_temp.refus_en(pg_temp.u('g1'), 'guardian',
  pg_temp.f('SELECT public.enregistrer_depart(%L, %L::date, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.jour()::text, 'autre', 'essai', pg_temp.k('d10')::text), '42501',
  'C36. enregistrer_depart : un tuteur est refuse (la direction enregistre, la famille decide)');

-- C37. mixite
SELECT pg_temp.refus_en(pg_temp.u('h3'), 'associe', pg_temp.f('SELECT public.regler_mixite_enfants(true, %L, %L)', 'essai de reglage', pg_temp.k('m1')::text), '42501',
  'C37. regler_mixite_enfants : un associe est refuse meme avec les capacites par defaut (non delegable)');
DO $c38$
DECLARE
  v jsonb;
BEGIN
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_mixite_enfants(true, %L, %L)', 'les familles le demandent', pg_temp.k('m2')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait'
    AND (SELECT value FROM public.app_config WHERE key = 'classes.mixite_enfants') = 'true'::jsonb, 'C38. le super administrateur allume la mixite des enfants');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_mixite_enfants(true, %L, %L)', 'deja allume', pg_temp.k('m3')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'deja_fait', 'C39. le meme etat : deja_fait');
  v := pg_temp.appel('h3', 'associe', 'SELECT public.lire_reglages_placement()');
  PERFORM pg_temp.vrai((v ->> 'mixiteEnfants')::boolean, 'C40. lire_reglages_placement : un associe lit le reglage');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k1')::text, pg_temp.u('cf')::text, 'mixite allumee', pg_temp.k('m4')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'genre_incompatible',
    'C41. mixite allumee : un garcon reste refuse dans la classe des filles (D2 : la mixite n''ouvre que les classes mixtes)');
  UPDATE public.groupes SET mixte = true WHERE id = pg_temp.u('ci');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k1')::text, pg_temp.u('ci')::text, 'mixite allumee', pg_temp.k('m4b')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND pg_temp.membre(pg_temp.u('k1'), pg_temp.u('ci')),
    'C41b. mixite allumee : un garcon est place dans une classe d''enfants mixte');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_mixite_enfants(false, %L, %L)', 'retour en arriere', pg_temp.k('m5')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND pg_temp.membre(pg_temp.u('k1'), pg_temp.u('ci')),
    'C42. mixite eteinte de nouveau : personne n''est sorti d''une classe deja mixte');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('ci')::text, 'mixite eteinte', pg_temp.k('m4c')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v #> '{params,raisons}' @> '["mixite_enfants_fermee"]'::jsonb,
    'C42b. mixite eteinte : la classe mixte est fermee aux nouveaux enfants (mixite_enfants_fermee)');
  -- retour a l'etat d'avant pour la suite : k1 dans la classe des filles, la classe ci non mixte.
  UPDATE public.groupe_membres SET left_at = now(), left_by = pg_temp.u('a1'), left_reason = 'essai' WHERE student_id = pg_temp.u('k1') AND groupe_id = pg_temp.u('ci');
  UPDATE public.groupes SET mixte = false WHERE id = pg_temp.u('ci');
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('cf'), pg_temp.u('k1'));
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_mixite_enfants(NULL, %L, %L)', 'essai nul', pg_temp.k('m6')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'parametre_invalide', 'C43. un reglage nul : parametre_invalide');
END
$c38$;
SELECT pg_temp.refus_en(pg_temp.u('g1'), 'guardian', 'SELECT public.lire_reglages_placement()', '42501', 'C44. lire_reglages_placement : un tuteur est refuse');

-- ============================================================================================================
-- C45. accepter_et_placer (de vraies demandes, par inscrire_titulaire).
-- ============================================================================================================
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS created_at timestamptz;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS updated_at timestamptz;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS instance_id uuid;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS aud varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS role varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS encrypted_password varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS raw_user_meta_data jsonb;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS confirmation_token varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS recovery_token varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change_token_new varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_sso_user boolean NOT NULL DEFAULT false;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_anonymous boolean NOT NULL DEFAULT false;
DO $conf$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'auth' AND table_name = 'users' AND column_name = 'confirmed_at') THEN
    ALTER TABLE auth.users ADD COLUMN confirmed_at timestamptz GENERATED ALWAYS AS (email_confirmed_at) STORED;
  END IF;
END $conf$;
UPDATE auth.users SET created_at = now() WHERE created_at IS NULL;
CREATE TABLE IF NOT EXISTS auth.identities (
  provider_id text NOT NULL, user_id uuid NOT NULL REFERENCES auth.users(id), identity_data jsonb NOT NULL, provider text NOT NULL,
  last_sign_in_at timestamptz, created_at timestamptz, updated_at timestamptz,
  email text GENERATED ALWAYS AS (lower(identity_data ->> 'email')) STORED, id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY);
INSERT INTO auth.users (id, email, created_at) SELECT pg_temp.u(s), 'gepl-' || s || '@test.invalid', now()
  FROM unnest(ARRAY['fam1','fam2','fam3','fam4']) AS s;

-- Les enfants nes de l'acceptation ont une photo (sinon aucun placement ne peut aboutir : F1).
CREATE FUNCTION public.gepl_photo_auto() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.role = 'student' AND NEW.photo_storage_key IS NULL THEN
    NEW.photo_storage_key := 'photos/auto.jpg';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER gepl_photo_auto BEFORE INSERT ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.gepl_photo_auto();

SELECT pg_temp.en(pg_temp.u('fam1'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('famille', 'Mariama', 'Essai', 'female', 'Europe/Paris', true,
  '[{"prenom": "Amina", "age": 9, "genre": "female", "niveau": "lecture_lente", "objectif": "devenir_fluide", "moments": ["soir"], "langue": "francais"},
    {"prenom": "Yusuf", "age": 12, "genre": "male", "niveau": "lettres_avec_aide", "objectif": "indecis", "moments": ["matin"], "langue": "francais"}]'::jsonb))$$);
SELECT pg_temp.en(pg_temp.u('fam2'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('famille', 'Salma', 'Simple', 'female', 'Europe/Paris', true,
  '[{"prenom": "Nour", "age": 8, "genre": "female", "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb))$$);
SELECT pg_temp.en(pg_temp.u('fam3'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('famille', 'Khadija', 'Refus', 'female', 'Europe/Paris', true,
  '[{"prenom": "Sana", "age": 8, "genre": "female", "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb))$$);
SELECT pg_temp.en(pg_temp.u('fam4'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('moi', 'Layla', 'Adulte', 'female', 'Europe/Paris', false,
  '[{"est_titulaire": true, "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb))$$);

CREATE FUNCTION pg_temp.demande(p_n text) RETURNS public.candidatures LANGUAGE sql STABLE AS $$
  SELECT c FROM public.candidatures c WHERE c.profile_id = pg_temp.u(p_n) $$;
CREATE FUNCTION pg_temp.appr(p_n text, p_prenom text) RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT a.id FROM public.candidature_apprenants a JOIN public.candidatures c ON c.id = a.candidature_id
   WHERE c.profile_id = pg_temp.u(p_n) AND (a.prenom = p_prenom OR (p_prenom IS NULL AND a.est_titulaire)) $$;

DO $c45$
DECLARE
  v jsonb;
  d public.candidatures;
  v_plac text;
  v_amina uuid;
BEGIN
  d := pg_temp.demande('fam3');
  v_plac := pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('fam3', 'Sana'), 'classe', pg_temp.u('cf')))::text;
  -- h5 a perdu classes.placer : refuse, et RIEN n'est accepte.
  PERFORM pg_temp.refus_en(pg_temp.u('h5'), 'associe', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, v_plac, 'essai', pg_temp.k('ap0')::text),
    '42501', 'C45. accepter_et_placer avec des placements : sans classes.placer, refuse');
  PERFORM pg_temp.vrai((pg_temp.demande('fam3')).etape = 'recue', 'C46. ... et la demande n''a pas ete acceptee');
  -- h6 a perdu inscriptions.decider.
  PERFORM pg_temp.refus_en(pg_temp.u('h6'), 'associe', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, '[]', 'essai', pg_temp.k('ap00')::text),
    '42501', 'C47. accepter_et_placer : sans inscriptions.decider, refuse');
  PERFORM pg_temp.refus_en(pg_temp.u('h6'), 'associe', pg_temp.f('SELECT public.accepter_admission(%L, %L::int, %L)', d.id::text, d.version::text, 'gepl-h6-acc'),
    '42501', 'C48. accepter_admission (porte existante) : sans inscriptions.decider, refuse aussi');

  -- Acceptation simple par un associe (aucun placement, aucun motif).
  d := pg_temp.demande('fam2');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, NULL, %L)', d.id::text, d.version::text, '[]', pg_temp.k('ap1')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait' AND v #>> '{donnees,demande,etape}' = 'confirmee'
    AND (SELECT etape FROM public.candidatures WHERE id = d.id) = 'confirmee' AND v #> '{donnees,lignes}' = '[]'::jsonb,
    'C49. accepter_et_placer sans placement : un associe accepte (acceptation simple, sans motif)');

  -- Acceptation et placements, succes partiel : une placee, une refusee (genre), une ligne inconnue.
  d := pg_temp.demande('fam1');
  v_plac := pg_catalog.jsonb_build_array(
    pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('fam1', 'Amina'), 'classe', pg_temp.u('cf')),
    pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('fam1', 'Yusuf'), 'classe', pg_temp.u('cf')),
    pg_catalog.jsonb_build_object('apprenant', pg_temp.u('apprenant-inconnu'), 'classe', pg_temp.u('cf')))::text;
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, v_plac, 'acceptation et placement', pg_temp.k('ap2')::text));
  SELECT a.profil_eleve_id INTO v_amina FROM public.candidature_apprenants a WHERE a.id = pg_temp.appr('fam1', 'Amina');
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait_partiel' AND (v #>> '{params,places}')::int = 1 AND (v #>> '{params,refuses}')::int = 2
    AND v #>> '{donnees,demande,etape}' = 'confirmee' AND pg_temp.membre(v_amina, pg_temp.u('cf'))
    AND (SELECT etape FROM public.candidatures WHERE id = d.id) = 'confirmee',
    'C50. accepter_et_placer : acceptee, une placee, deux refusees : fait_partiel, ok vrai, l''acceptation n''est pas annulee');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v #> '{donnees,lignes}') l
                         WHERE (l ->> 'apprenant')::uuid = pg_temp.appr('fam1', 'Yusuf') AND l ->> 'code' = 'genre_incompatible')
    AND EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v #> '{donnees,lignes}') l WHERE l ->> 'code' = 'introuvable'),
    'C51. ... chaque ligne refusee porte son code (genre_incompatible, introuvable)');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, v_plac, 'acceptation et placement', pg_temp.k('ap2')::text));
  PERFORM pg_temp.vrai((v ->> 'rejoue')::boolean AND (SELECT count(*) FROM public.groupe_membres WHERE student_id = v_amina AND left_at IS NULL) = 1,
    'C52. accepter_et_placer : la meme cle rejouee ne refait rien');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, '[]', 'x motif', pg_temp.k('ap3')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'deja_decide', 'C53. une autre personne a deja decide (version perimee) : deja_decide');
  PERFORM pg_temp.vrai(v #>> '{params,par}' IS NOT NULL AND v #>> '{params,le}' IS NOT NULL,
    'C53b. deja_decide renseigne par et le (ici depuis le journal du geste : ' || coalesce(v #>> '{params,par}', '?') || ')');
  -- Branche de secours : decision prise hors du journal des gestes (ancienne porte) ; l'auteur vient de candidature_evenements.
  DELETE FROM private.ge_journal WHERE cible_type = 'demande' AND cible_id = d.id;
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, '[]', 'x motif', pg_temp.k('ap3b')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'deja_decide'
    AND v #>> '{params,par}' IS NOT NULL AND v #>> '{params,le}' IS NOT NULL
    AND EXISTS (SELECT 1 FROM public.candidature_evenements e WHERE e.candidature_id = d.id AND e.type = 'transition' AND e.auteur_id IS NOT NULL),
    'C53c. deja_decide sans ligne au journal des gestes : par et le lus dans candidature_evenements');
  d := pg_temp.demande('fam1');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, '[]', 'x motif', pg_temp.k('ap4')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'etat_incompatible', 'C54. version a jour mais deja acceptee : etat_incompatible');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, 1, %L::jsonb, %L, %L)', pg_temp.u('demande-inconnue')::text, '[]', 'x motif', pg_temp.k('ap5')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'introuvable', 'C55. une demande inconnue : introuvable');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, 1, %L::jsonb, NULL, %L)', pg_temp.u('demande-inconnue')::text, pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('apprenant', pg_temp.u('x'), 'classe', pg_temp.u('cf')))::text, pg_temp.k('ap6')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'motif_requis', 'C56. des placements sans motif : motif_requis');

  -- Un associe avec les capacites par defaut accepte ET place ; l'adulte entre dans la classe d'adultes.
  d := pg_temp.demande('fam3');
  v_plac := pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('fam3', 'Sana'), 'classe', pg_temp.u('cf')))::text;
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, v_plac, 'acceptation et placement', pg_temp.k('ap7')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait', 'C57. un associe accepte et place une fillette dans la classe des filles : fait');
  d := pg_temp.demande('fam4');
  v_plac := pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('fam4', NULL), 'classe', pg_temp.u('ca')))::text;
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)', d.id::text, d.version::text, v_plac, 'acceptation et placement', pg_temp.k('ap8')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait'
    AND pg_temp.membre((SELECT a.profil_eleve_id FROM public.candidature_apprenants a WHERE a.id = pg_temp.appr('fam4', NULL)), pg_temp.u('ca')),
    'C58. une adulte qui apprend pour elle-meme est acceptee et placee dans la classe d''adultes');
END
$c45$;

-- ============================================================================================================
-- D. Les portes existantes alignees : ajouter_eleve_groupe, transferer_eleve, fusionner_classes.
-- ============================================================================================================
CREATE FUNCTION pg_temp.message_refus(p_qui text, p_role text, p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_m text;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p_qui), p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  BEGIN
    EXECUTE p_sql;
    EXECUTE 'RESET ROLE';
    RETURN NULL;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_m = MESSAGE_TEXT;
    EXECUTE 'RESET ROLE';
    RETURN v_m;
  END;
END $$;

UPDATE public.eleve_departs SET annule_le = now(), annule_par = pg_temp.u('a1'), annule_motif = 'essai' WHERE eleve_id = pg_temp.u('k3') AND annule_le IS NULL;
DO $d$
DECLARE
  v_m text;
BEGIN
  UPDATE public.groupes SET seuil_max = 6 WHERE id = pg_temp.u('cf');
  PERFORM pg_temp.vrai(pg_temp.message_refus('h3', 'associe', pg_temp.f('SELECT public.ajouter_eleve_groupe(%L, %L, %L)', pg_temp.u('cf')::text, pg_temp.u('k4')::text, 'essai porte'))
    = 'placement refuse : photo_manquante', 'D1. ajouter_eleve_groupe : une enfant sans photo est refusee');
  PERFORM pg_temp.vrai(pg_temp.message_refus('h3', 'associe', pg_temp.f('SELECT public.ajouter_eleve_groupe(%L, %L, %L)', pg_temp.u('ci')::text, pg_temp.u('u1')::text, 'essai porte'))
    = 'cet eleve n''existe pas ou son compte n''est pas valide', 'D2. ajouter_eleve_groupe : une adulte dans une classe d''enfants est refusee (message historique de D5 garde)');
  PERFORM pg_temp.vrai(pg_temp.message_refus('h3', 'associe', pg_temp.f('SELECT public.ajouter_eleve_groupe(%L, %L, %L)', pg_temp.u('ca')::text, pg_temp.u('k4')::text, 'essai porte'))
    = 'placement refuse : type_incompatible', 'D2b. ajouter_eleve_groupe : une enfant dans une classe d''adultes est refusee (nouveau)');
  PERFORM pg_temp.vrai(pg_temp.message_refus('h5', 'associe', pg_temp.f('SELECT public.ajouter_eleve_groupe(%L, %L, %L)', pg_temp.u('cm')::text, pg_temp.u('k3')::text, 'essai porte'))
    LIKE 'ajout d''un eleve a un groupe reserve%', 'D3. ajouter_eleve_groupe : sans classes.placer, refuse (message historique garde)');
  PERFORM pg_temp.vrai(pg_temp.message_refus('g1', 'guardian', pg_temp.f('SELECT public.ajouter_eleve_groupe(%L, %L, %L)', pg_temp.u('cm')::text, pg_temp.u('k3')::text, 'essai porte'))
    LIKE 'ajout d''un eleve a un groupe reserve%', 'D4. ajouter_eleve_groupe : un tuteur est refuse');
  PERFORM pg_temp.vrai(pg_temp.message_refus('a1', 'admin', pg_temp.f('SELECT public.ajouter_eleve_groupe(%L, %L, %L)', pg_temp.u('cm')::text, pg_temp.u('k4')::text, 'essai porte'))
    = 'placement refuse : genre_incompatible', 'D5. ajouter_eleve_groupe : la direction non plus ne place pas une fille dans la classe des garcons');
  v_m := pg_temp.message_refus('a1', 'admin', pg_temp.f('SELECT public.ajouter_eleve_groupe(%L, %L, %L)', pg_temp.u('cm')::text, pg_temp.u('k3')::text, 'essai porte'));
  PERFORM pg_temp.vrai(v_m IS NULL AND pg_temp.membre(pg_temp.u('k3'), pg_temp.u('cm')),
    'D6. ajouter_eleve_groupe : un garcon avec photo entre dans la classe des garcons (' || coalesce(v_m, 'ok') || ')');
  PERFORM pg_temp.vrai(pg_temp.message_refus('h5', 'associe', pg_temp.f('SELECT public.retirer_eleve_groupe(%L, %L, %L)', pg_temp.u('cm')::text, pg_temp.u('k3')::text, 'essai'))
    LIKE 'retrait d''un eleve d''un groupe reserve%', 'D7. retirer_eleve_groupe : sans classes.placer, refuse');
  v_m := pg_temp.message_refus('h3', 'associe', pg_temp.f('SELECT public.retirer_eleve_groupe(%L, %L, %L)', pg_temp.u('cm')::text, pg_temp.u('k3')::text, 'essai'));
  PERFORM pg_temp.vrai(v_m IS NULL AND NOT pg_temp.membre(pg_temp.u('k3'), pg_temp.u('cm')),
    'D8. retirer_eleve_groupe : un associe qui a classes.placer retire (' || coalesce(v_m, 'ok') || ')');
END
$d$;

-- Transfert et fusion : des classes paralleles (meme creneau, public, genre, langue, niveau), des etats « anciens »
-- (inseres sans passer par les portes, comme les donnees d'avant les regles).
DELETE FROM public.groupe_membres WHERE student_id IN (pg_temp.u('k1'), pg_temp.u('k2'), pg_temp.u('k3'), pg_temp.u('k4'));
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES
  (pg_temp.u('p1'), pg_temp.u('k2')), (pg_temp.u('p2'), pg_temp.u('k1')), (pg_temp.u('p3'), pg_temp.u('k3')),
  (pg_temp.u('p1'), pg_temp.u('k4'));
-- Les classes paralleles sont mixtes (D4 : fermees tant que la mixite des enfants est eteinte ; D3 : une classe
-- indeterminee non mixte n'accueille personne, ni par transfert ni par fusion).
UPDATE public.groupes SET mixte = true WHERE id IN (pg_temp.u('p1'), pg_temp.u('p2'), pg_temp.u('p3'), pg_temp.u('p4'), pg_temp.u('p5'), pg_temp.u('p6'));
DO $e$
DECLARE
  v jsonb;
BEGIN
  -- k2 (fille) vers p2 devenue une classe de garcons (ou est k1, son frere) : le genre d'abord (D2).
  UPDATE public.groupes SET genre_public = 'hommes' WHERE id IN (pg_temp.u('p1'), pg_temp.u('p2'));
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('p1')::text, pg_temp.u('p2')::text, 'gepl-t1'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refuse' AND v ->> 'raison' = 'autre' AND v ->> 'motif' = 'genre_incompatible' AND pg_temp.membre(pg_temp.u('k2'), pg_temp.u('p1')),
    'E1. transferer_eleve : une fille vers une classe ou est un garcon : genre_incompatible (forme actuelle du refus), rien n''est deplace');
  -- Classe indeterminee de nouveau, mixite allumee : le genre ne compte plus, la fratrie reste.
  UPDATE public.groupes SET genre_public = 'indetermine' WHERE id IN (pg_temp.u('p1'), pg_temp.u('p2'));
  UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'classes.mixite_enfants';
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('p1')::text, pg_temp.u('p2')::text, 'gepl-t2'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refuse' AND v ->> 'motif' = 'fratrie_meme_classe' AND pg_temp.membre(pg_temp.u('k2'), pg_temp.u('p1')),
    'E2. transferer_eleve : la soeur vers la classe de son frere : fratrie_meme_classe (mixite allumee, le genre ne compte plus)');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k4')::text, pg_temp.u('p1')::text, pg_temp.u('p4')::text, 'gepl-t3'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refuse' AND v ->> 'motif' = 'photo_manquante' AND pg_temp.membre(pg_temp.u('k4'), pg_temp.u('p1')),
    'E3. transferer_eleve : une enfant sans photo : photo_manquante');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('p3')::text, pg_temp.u('p4')::text, 'gepl-t4'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'fait' AND pg_temp.membre(pg_temp.u('k3'), pg_temp.u('p4')) AND NOT pg_temp.membre(pg_temp.u('k3'), pg_temp.u('p3')),
    'E4. transferer_eleve : le cas permis passe toujours (forme actuelle de la reponse)');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('p3')::text, pg_temp.u('p4')::text, 'gepl-t4'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'fait', 'E5. transferer_eleve : la cle rejouee rend la meme reponse');
  PERFORM pg_temp.refus_en(pg_temp.u('g1'), 'guardian', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('p4')::text, pg_temp.u('p3')::text, 'gepl-t5'), '42501',
    'E6. transferer_eleve : un tuteur est refuse');

  -- Fusion : p2 (k1) vers p1 (k2, k4) : k1 et k2 sont freres ; la fusion entiere est refusee.
  PERFORM pg_temp.refus_en(pg_temp.u('h3'), 'associe', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('p2')::text, pg_temp.u('p1')::text, 'gepl-f0'), '42501',
    'E7. fusionner_classes : classes.gerer n''est pas accordee par defaut a un associe');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('p2')::text, pg_temp.u('p1')::text, 'gepl-f1'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refusee' AND v ->> 'motif' = 'fratrie_meme_classe' AND v -> 'prenoms' @> '"Garcon"'::jsonb
    AND pg_temp.membre(pg_temp.u('k1'), pg_temp.u('p2')) AND (SELECT ended_at IS NULL FROM public.groupes WHERE id = pg_temp.u('p2')),
    'E8. fusionner_classes : un frere et sa soeur se retrouveraient ensemble : tout est refuse, rien n''est deplace, la classe n''est pas close');
  -- Deux freres DANS la source : conflit entre eleves deplaces, vers une cible vide.
  DELETE FROM public.groupe_membres WHERE student_id IN (pg_temp.u('k1'), pg_temp.u('k2'));
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('p5'), pg_temp.u('k1')), (pg_temp.u('p5'), pg_temp.u('k2'));
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('p5')::text, pg_temp.u('p6')::text, 'gepl-f2'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refusee' AND v ->> 'motif' = 'fratrie_meme_classe' AND pg_temp.membre(pg_temp.u('k1'), pg_temp.u('p5')),
    'E9. fusionner_classes : deux freres deja dans la source : fratrie_meme_classe entre eleves deplaces');
  -- Genre, mixite eteinte : un garcon et une fille de foyers differents se retrouveraient ensemble.
  UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'classes.mixite_enfants';
  DELETE FROM public.groupe_membres WHERE student_id IN (pg_temp.u('k1'), pg_temp.u('k2'), pg_temp.u('k3'), pg_temp.u('k4'));
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('p5'), pg_temp.u('k3')), (pg_temp.u('p5'), pg_temp.u('k4'));
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('p5')::text, pg_temp.u('p6')::text, 'gepl-f3'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refusee' AND v ->> 'motif' = 'mixite_enfants_fermee' AND pg_temp.membre(pg_temp.u('k3'), pg_temp.u('p5')),
    'E10. fusionner_classes vers une classe d''enfants mixte, mixite eteinte : mixite_enfants_fermee (forme refusee), rien n''est deplace');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('p5')::text, pg_temp.u('p6')::text, 'gepl-t6'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refuse' AND v ->> 'raison' = 'autre' AND v ->> 'motif' = 'mixite_enfants_fermee' AND pg_temp.membre(pg_temp.u('k3'), pg_temp.u('p5')),
    'E10b. transferer_eleve vers une classe d''enfants mixte, mixite eteinte : mixite_enfants_fermee (forme refuse), rien n''est deplace');
  -- D3 : la classe cible n'a pas de genre choisi (indeterminee, non mixte) et n'est pas vide (M4 bis : une classe vide fixerait son genre).
  UPDATE public.groupes SET mixte = false WHERE id = pg_temp.u('p6');
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('p6'), pg_temp.u('k1'));
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('p5')::text, pg_temp.u('p6')::text, 'gepl-f3b'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refusee' AND v ->> 'motif' = 'genre_classe_a_regler' AND pg_temp.membre(pg_temp.u('k3'), pg_temp.u('p5')),
    'E10c. fusionner_classes vers une classe sans genre choisi : genre_classe_a_regler, rien n''est deplace');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('p5')::text, pg_temp.u('p6')::text, 'gepl-t7'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refuse' AND v ->> 'raison' = 'autre' AND v ->> 'motif' = 'genre_classe_a_regler' AND pg_temp.membre(pg_temp.u('k3'), pg_temp.u('p5')),
    'E10d. transferer_eleve vers une classe sans genre choisi : genre_classe_a_regler, rien n''est deplace');
  -- Le cas permis : deux classes de garcons non mixtes.
  UPDATE public.groupes SET genre_public = 'hommes', mixte = false WHERE id IN (pg_temp.u('p5'), pg_temp.u('p6'));
  -- Le cas permis : une seule personne, sans conflit.
  DELETE FROM public.groupe_membres WHERE groupe_id = pg_temp.u('p5') AND student_id = pg_temp.u('k4');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('p5')::text, pg_temp.u('p6')::text, 'gepl-f4'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'faite' AND pg_temp.membre(pg_temp.u('k3'), pg_temp.u('p6'))
    AND (SELECT ended_at IS NOT NULL FROM public.groupes WHERE id = pg_temp.u('p5')), 'E11. fusionner_classes : le cas permis passe toujours');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('p5')::text, pg_temp.u('p6')::text, 'gepl-f4'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'faite', 'E12. fusionner_classes : la cle rejouee rend la meme reponse');
END
$e$;

-- Les empreintes F86 des commentaires suivent les definitions retouchees.
SELECT pg_temp.vrai(NOT EXISTS (
  SELECT 1 FROM pg_catalog.pg_proc p
   WHERE p.oid IN ('public.fusionner_classes(uuid,uuid,text)'::regprocedure, 'public.transferer_eleve(uuid,uuid,uuid,text)'::regprocedure,
                   'public.contacter_admission(uuid,text,text,text)'::regprocedure, 'public.demander_precisions_admission(uuid,text,integer,text)'::regprocedure)
     AND pg_catalog.obj_description(p.oid, 'pg_proc') NOT LIKE '%md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid)) || ';%'),
  'F1. les empreintes F86 des quatre fonctions retouchees sont a jour');
SELECT pg_temp.vrai(NOT EXISTS (
  SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname IN ('public', 'private') AND p.proname IN ('ajouter_eleve_groupe', 'retirer_eleve_groupe', 'transferer_eleve', 'fusionner_classes',
         'admission_garde', 'contacter_admission', 'demander_precisions_admission')
     AND pg_catalog.pg_get_functiondef(p.oid) LIKE '%app_role() = ''admin''%'),
  'F2. plus aucune des fonctions retouchees n''est gardee par le role admin');
SELECT pg_temp.vrai((SELECT count(*) FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname = 'public' AND p.proname IN ('ajouter_eleve_groupe', 'retirer_eleve_groupe', 'transferer_eleve', 'fusionner_classes')) = 4,
  'F3. une seule version de chaque fonction reste');

-- ============================================================================================================
-- G. Corrections de relecture (29/11) : agent par l'ancienne porte, « Creer la classe », verrous, journal.
-- ============================================================================================================
-- G1. Aucun agent (service_role) par l'ancienne porte ; la direction et les gestes, eux, y passent.
SELECT pg_temp.vrai(NOT pg_catalog.has_function_privilege('service_role', 'public.ajouter_eleve_groupe(uuid,uuid,text)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('service_role', 'public.retirer_eleve_groupe(uuid,uuid,text)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('anon', 'public.ajouter_eleve_groupe(uuid,uuid,text)', 'EXECUTE')
  AND pg_catalog.has_function_privilege('authenticated', 'public.ajouter_eleve_groupe(uuid,uuid,text)', 'EXECUTE'),
  'G1. service_role n''a plus EXECUTE sur ajouter_eleve_groupe ni retirer_eleve_groupe (authenticated l''a toujours)');
DO $g1b$
DECLARE
  v_code text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claims', '{"role":"service_role"}', true);
  EXECUTE 'SET LOCAL ROLE service_role';
  BEGIN
    PERFORM public.ajouter_eleve_groupe(pg_temp.u('cm'), pg_temp.u('k3'), 'essai agent');
    v_code := 'aucun refus';
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE;
  END;
  EXECUTE 'RESET ROLE';
  PERFORM pg_temp.vrai(v_code = '42501', 'G2. un appel reel sous service_role : permission refusee (42501), pas un refus metier');
END
$g1b$;

-- G3. « Creer la classe » : un enfant sans photo n'entre plus par ce chemin (F1), la creation entiere est refusee.
CREATE TEMP TABLE g_rg (cle text PRIMARY KEY, id uuid);
INSERT INTO auth.users (id, email) SELECT pg_temp.u(s), 'gepl-' || s || '@test.invalid' FROM unnest(ARRAY['rg1','rg2']) s;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('frg1'), 'Europe/Paris'), (pg_temp.u('frg2'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, photo_storage_key) VALUES
 (pg_temp.u('rg1'), 'GEPL-RG-0001', 'student', pg_temp.u('frg1'), 'Regroupee', 'Un', 'active', 'female', 'photos/rg1.jpg'),
 (pg_temp.u('rg2'), 'GEPL-RG-0002', 'student', pg_temp.u('frg2'), 'Regroupee', 'Deux', 'active', 'female', NULL);
UPDATE public.profiles SET photo_storage_key = NULL WHERE id = pg_temp.u('rg2');  -- (un declencheur d'essai plus haut pose une photo)
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy, langue_cours, cohorte, niveau_declare, objectif)
SELECT pg_temp.u(s), 'minor', 'child', 'forbidden', 'francais', 'enfant_10_13', 'debut_lettres', 'apprendre_a_lire' FROM unnest(ARRAY['rg1','rg2']) s;
INSERT INTO public.demandes_horaires_famille (id, eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, etat, groupe_id)
SELECT pg_temp.u('dem-' || s), pg_temp.u(s), 'enfant', 'francais', 'Europe/Paris', ARRAY[2]::smallint[], ARRAY[19]::smallint[], 'personnalisee', 'envoyee', NULL
  FROM unnest(ARRAY['rg1','rg2']) s;
-- REGLAGES-CLASSES (20261213400000) : le minimum (4) ne depasse aucun maximum ; il descend a 2 avant la capacite 2.
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'groupe.minimum_lancement';
INSERT INTO public.app_config (key, value) VALUES ('groupe.capacite_enfant', '2'::jsonb)
  ON CONFLICT (key) DO UPDATE SET value = '2'::jsonb;
INSERT INTO g_rg VALUES ('rid', public.c11bis_id_regroupement(public.c11bis_cle_regroupement(
  'enfant', 'francais', ARRAY[2]::smallint[], ARRAY[19]::smallint[], 'Europe/Paris', 'femmes', 'debut_lettres')));
DO $g3$
DECLARE
  v_m text;
  v_id uuid;
BEGIN
  v_m := pg_temp.message_refus('a1', 'admin', pg_temp.f('SELECT public.creer_classe_depuis_regroupement(%L::uuid, %L::uuid, %L)',
           (SELECT id FROM g_rg WHERE cle = 'rid')::text, pg_temp.k('rg1')::text, 'GEPL regroupement'));
  PERFORM pg_temp.vrai(v_m = 'placement refuse : photo_manquante',
    'G3. creer_classe_depuis_regroupement : un enfant sans photo est refuse par la porte (' || coalesce(v_m, 'aucun refus') || ')');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.libelle = 'GEPL regroupement'),
    'G4. ... et rien n''est cree : pas de classe');
  -- Photo non obligatoire : le meme regroupement passe, les deux enfants entrent.
  UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'placement.photo_enfant_obligatoire';
  v_id := (pg_temp.en(pg_temp.u('a1'), 'admin', pg_temp.f('SELECT to_jsonb(public.creer_classe_depuis_regroupement(%L::uuid, %L::uuid, %L))',
            (SELECT id FROM g_rg WHERE cle = 'rid')::text, pg_temp.k('rg2')::text, 'GEPL regroupement')) #>> '{}')::uuid;
  PERFORM pg_temp.vrai(v_id IS NOT NULL AND pg_temp.membre(pg_temp.u('rg1'), v_id) AND pg_temp.membre(pg_temp.u('rg2'), v_id),
    'G5. photo non obligatoire (reglage) : la classe est creee avec les deux enfants');
  UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'placement.photo_enfant_obligatoire';
END
$g3$;

-- G6. ajouter_eleve_groupe prend les verrous foyer, eleve, classe (le test a deux sessions est
--     supabase/tests/concurrence_ge_placement.sh, cas 4) ; ici : le corps les appelle, dans cet ordre.
SELECT pg_temp.vrai(
  pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''foyer''')
    BETWEEN 1 AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''eleve''')
  AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''eleve''')
    < pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''classe''')
  AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''classe''')
    < pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.ajouter_eleve_groupe(uuid,uuid,text)'::regprocedure), 'v_raisons := private.ge_placement_refus'),
  'G6. ajouter_eleve_groupe : verrous foyer, eleve, classe, puis les regles (meme ordre que placer_eleve)');

-- G7. Une exception inattendue de la porte est journalisee avant de devenir « placement_impossible ».
DO $g7$
DECLARE
  v_r jsonb;
  v_avant integer;
BEGIN
  SELECT count(*) INTO v_avant FROM private.ge_journal WHERE geste = 'placement_exception';
  -- Un motif vide fait lever la porte (« un motif est requis ») : appel direct de l'aide privee, sans passer par le geste.
  DELETE FROM public.groupe_membres WHERE student_id = pg_temp.u('k3') OR groupe_id = pg_temp.u('cm');
  PERFORM pg_temp.qui(pg_temp.u('a1'), 'admin');
  v_r := private.ge_pl_placer(pg_temp.u('k3'), pg_temp.u('cm'), '');
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'placement_impossible'
    AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'placement_exception' AND cible_id = pg_temp.u('k3')) = 1
    AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'placement_exception') = v_avant + 1,
    'G7. l''exception de la porte laisse une ligne au journal, puis placement_impossible');
END
$g7$;

-- G8. La tache des departs echus : un echec n'arrete pas la tournee ; la sortie laisse une ligne au journal.
CREATE FUNCTION pg_temp.refuse_k2() RETURNS trigger LANGUAGE plpgsql AS $t$
BEGIN
  IF NEW.student_id = pg_temp.u('k2') AND NEW.left_at IS NOT NULL THEN RAISE EXCEPTION 'echec d''essai'; END IF;
  RETURN NEW;
END $t$;
DO $g8$
DECLARE
  v_n integer;
BEGIN
  DELETE FROM public.groupe_membres WHERE student_id IN (pg_temp.u('k1'), pg_temp.u('k2'), pg_temp.u('k3'), pg_temp.u('k4'));
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('p1'), pg_temp.u('k2')), (pg_temp.u('p3'), pg_temp.u('k3'));
  UPDATE public.eleve_departs SET annule_le = now(), annule_par = pg_temp.u('a1'), annule_motif = 'essai'
   WHERE eleve_id IN (pg_temp.u('k2'), pg_temp.u('k3')) AND annule_le IS NULL;
  INSERT INTO public.eleve_departs (eleve_id, foyer_id, nature, date_effet, motif, enregistre_par) VALUES
    (pg_temp.u('k2'), pg_temp.u('foyer1'), 'autre', pg_temp.jour() - 1, 'depart echu essai', pg_temp.u('a1')),
    (pg_temp.u('k3'), pg_temp.u('foyer2'), 'autre', pg_temp.jour() - 1, 'depart echu essai', pg_temp.u('a1'));
  CREATE TRIGGER gepl_refuse_k2 BEFORE UPDATE ON public.groupe_membres FOR EACH ROW EXECUTE FUNCTION pg_temp.refuse_k2();
  v_n := private.ge_departs_echus();
  DROP TRIGGER gepl_refuse_k2 ON public.groupe_membres;
  PERFORM pg_temp.vrai(v_n = 1 AND pg_temp.membre(pg_temp.u('k2'), pg_temp.u('p1')) AND NOT pg_temp.membre(pg_temp.u('k3'), pg_temp.u('p3')),
    'G8. un echec n''arrete pas la tournee : k3 est sorti, k2 reste (' || v_n || ' sortie)');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'depart_echu' AND cible_id = pg_temp.u('k3')
                                AND issue = 'fait' AND code = 'sortie_de_classe')
    AND EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'depart_echu' AND cible_id = pg_temp.u('k2')
                 AND issue = 'refuse' AND code = 'sortie_impossible'),
    'G9. la tache laisse une ligne au journal par sortie, et une ligne « refuse » pour l''echec');
END
$g8$;

-- G10. Le reglage de la photo se change par un geste (capacite non delegable, comme la mixite), sans SQL.
DO $g10$
DECLARE
  v jsonb;
BEGIN
  v := pg_temp.appel('h3', 'associe', 'SELECT public.lire_reglages_placement()');
  PERFORM pg_temp.vrai((v ->> 'photoEnfantObligatoire')::boolean AND NOT (v ->> 'mixiteEnfants')::boolean,
    'G10. lire_reglages_placement rend aussi photoEnfantObligatoire (vrai par defaut)');
  PERFORM pg_temp.refus_en(pg_temp.u('h3'), 'associe', pg_temp.f('SELECT public.regler_photo_enfant_obligatoire(false, %L, %L)', 'essai de reglage', pg_temp.k('ph1')::text), '42501',
    'G11. regler_photo_enfant_obligatoire : un associe est refuse meme avec les capacites par defaut (non delegable)');
  PERFORM pg_temp.refus_en(pg_temp.u('g1'), 'guardian', pg_temp.f('SELECT public.regler_photo_enfant_obligatoire(false, %L, %L)', 'essai de reglage', pg_temp.k('ph1')::text), '42501',
    'G12. ... et un tuteur aussi');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_photo_enfant_obligatoire(false, %L, %L)', 'les familles n''ont pas encore de photo', pg_temp.k('ph2')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v ->> 'code' = 'fait' AND NOT (v #>> '{donnees,photoEnfantObligatoire}')::boolean
    AND (SELECT value FROM public.app_config WHERE key = 'placement.photo_enfant_obligatoire') = 'false'::jsonb,
    'G13. le super administrateur eteint l''obligation de la photo : fait, reglage ecrit');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'regler_photo_enfant_obligatoire' AND issue = 'fait' AND cible_type = 'reglage'
                                AND details = '{"avant": true, "apres": false}'::jsonb),
    'G14. le geste est au journal (avant, apres)');
  v := pg_temp.appel('h3', 'associe', 'SELECT public.lire_reglages_placement()');
  PERFORM pg_temp.vrai(NOT (v ->> 'photoEnfantObligatoire')::boolean, 'G15. lire_reglages_placement rend le reglage eteint');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_photo_enfant_obligatoire(false, %L, %L)', 'deja eteint', pg_temp.k('ph3')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'deja_fait', 'G16. le meme etat : deja_fait');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_photo_enfant_obligatoire(false, %L, %L)', 'les familles n''ont pas encore de photo', pg_temp.k('ph2')::text));
  PERFORM pg_temp.vrai((v ->> 'rejoue')::boolean, 'G17. la meme cle rejouee rend la meme reponse');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_photo_enfant_obligatoire(NULL, %L, %L)', 'essai nul', pg_temp.k('ph4')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'parametre_invalide', 'G18. un reglage nul : parametre_invalide');
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.regler_photo_enfant_obligatoire(true, %L, %L)', 'retour en arriere', pg_temp.k('ph5')::text));
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND (SELECT value FROM public.app_config WHERE key = 'placement.photo_enfant_obligatoire') = 'true'::jsonb,
    'G19. l''obligation est rallumee');
END
$g10$;

-- G20. retirer_eleve_groupe prend aussi les verrous foyer, eleve, classe avant d'ecrire.
SELECT pg_temp.vrai(
  pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''foyer''')
    BETWEEN 1 AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''eleve''')
  AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''eleve''')
    < pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''classe''')
  AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure), 'ge_verrouiller(''classe''')
    < pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.retirer_eleve_groupe(uuid,uuid,text)'::regprocedure), 'update public.groupe_membres'),
  'G20. retirer_eleve_groupe : verrous foyer, eleve, classe, puis l''ecriture');

-- ============================================================================================================
-- H. Arbitrage M4 bis (29/11) : le premier eleve d'une classe VIDE non reglee en fixe le genre.
-- ============================================================================================================
INSERT INTO public.groupes (id, teacher_id, etat, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana,
                            langue_code, genre_public, niveau) VALUES
 (pg_temp.u('h-vide'),  NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL vide', 2, 15, 'Europe/Paris', 'francais', 'indetermine', 'debut_lettres'),
 (pg_temp.u('h-vide2'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL vide deux', 2, 16, 'Europe/Paris', 'francais', NULL, 'debut_lettres'),
 (pg_temp.u('h-vide3'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL vide trois', 2, 14, 'Europe/Paris', 'francais', 'indetermine', 'debut_lettres'),
 (pg_temp.u('h-occ'),   NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL occupee', 2, 13, 'Europe/Paris', 'francais', 'indetermine', 'debut_lettres'),
 (pg_temp.u('h-mixte'), NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL mixte', 2, 12, 'Europe/Paris', 'francais', 'indetermine', 'debut_lettres'),
 (pg_temp.u('h-ta'),    NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL source', 4, 10, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('h-tb'),    NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL cible', 4, 10, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('h-fa'),    NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL fusion source', 5, 10, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('h-fb'),    NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL fusion cible', 5, 10, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('h-fc'),    NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL fusion source deux', 6, 10, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente'),
 (pg_temp.u('h-fd'),    NULL, 'en_attente_enseignant', 'enfant', 3, 'GEPL fusion cible deux', 6, 10, 'Europe/Paris', 'francais', 'indetermine', 'lecture_lente');
UPDATE public.groupes SET mixte = true WHERE id = pg_temp.u('h-mixte');
DELETE FROM public.groupe_membres WHERE student_id IN (pg_temp.u('k1'), pg_temp.u('k2'), pg_temp.u('k3'), pg_temp.u('k4'));
DELETE FROM public.eleve_departs WHERE eleve_id IN (pg_temp.u('k1'), pg_temp.u('k2'), pg_temp.u('k3'), pg_temp.u('k4'));
UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'classes.mixite_enfants';
DO $h$
DECLARE
  v_r text[];
  v jsonb;
  v_genre text;
BEGIN
  -- Les regles : une classe vide non reglee laisse passer un eleve de genre connu.
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('h-vide'));
  PERFORM pg_temp.vrai(v_r = ARRAY[]::text[], 'H1. classe vide, indeterminee, non mixte : plus refusee pour une fille (' || coalesce(array_to_string(v_r, ','), '?') || ')');
  v_r := private.ge_placement_refus(pg_temp.u('k2'), pg_temp.u('h-vide2'));
  PERFORM pg_temp.vrai(v_r = ARRAY[]::text[], 'H2. classe vide sans genre (NULL) : idem');
  -- Genre inconnu : refus nomme, la classe reste intacte.
  UPDATE public.profiles SET gender = NULL WHERE id = pg_temp.u('k3');
  v_r := private.ge_placement_refus(pg_temp.u('k3'), pg_temp.u('h-vide'));
  PERFORM pg_temp.vrai(v_r = ARRAY['genre_eleve_inconnu'], 'H3. un eleve de genre inconnu dans une classe vide non reglee : genre_eleve_inconnu');
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('h-vide')::text, 'genre inconnu', pg_temp.k('h3')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'genre_eleve_inconnu'
    AND (SELECT genre_public FROM public.groupes WHERE id = pg_temp.u('h-vide')) = 'indetermine',
    'H4. placer_eleve : refus genre_eleve_inconnu, le genre de la classe n''est pas touche');
  UPDATE public.profiles SET gender = 'male' WHERE id = pg_temp.u('k3');
  -- Un refus pour une autre raison (photo) ne laisse pas de trace sur la classe.
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k4')::text, pg_temp.u('h-vide')::text, 'sans photo', pg_temp.k('h5')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'photo_manquante'
    AND (SELECT genre_public FROM public.groupes WHERE id = pg_temp.u('h-vide')) = 'indetermine',
    'H5. un refus (photo) ne fixe pas le genre de la classe');
  -- Le premier eleve fixe le genre, avec une ligne au journal.
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k2')::text, pg_temp.u('h-vide')::text, 'premiere eleve', pg_temp.k('h6')::text));
  SELECT genre_public INTO v_genre FROM public.groupes WHERE id = pg_temp.u('h-vide');
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND v_genre = 'femmes' AND pg_temp.membre(pg_temp.u('k2'), pg_temp.u('h-vide')),
    'H6. placer_eleve : la premiere eleve est placee, la classe devient « femmes » (' || coalesce(v_genre, '?') || ')');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'genre_fixe_par_premier_eleve' AND cible_type = 'classe'
                                AND cible_id = pg_temp.u('h-vide') AND motif = 'genre fixé par le premier élève'
                                AND details = pg_catalog.jsonb_build_object('eleve', pg_temp.u('k2'), 'avant', 'indetermine', 'apres', 'femmes')),
    'H7. une ligne au journal : motif automatique, avant, apres');
  -- Ensuite D2 s'applique normalement.
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_eleve(%L, %L, %L, %L)', pg_temp.u('k3')::text, pg_temp.u('h-vide')::text, 'garcon apres fille', pg_temp.k('h7')::text));
  PERFORM pg_temp.vrai(NOT (v ->> 'ok')::boolean AND v ->> 'code' = 'genre_incompatible', 'H8. ensuite, un garcon dans cette classe : genre_incompatible (D2)');
  -- Une classe NON vide non reglee reste refusee.
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('h-occ'), pg_temp.u('k3'));
  v_r := private.ge_placement_refus(pg_temp.u('k1'), pg_temp.u('h-occ'));
  PERFORM pg_temp.vrai('genre_classe_a_regler' = ANY (v_r), 'H9. une classe non vide non reglee : genre_classe_a_regler');
  -- La classe d'enfants mixte reste fermee, mixite eteinte.
  v_r := private.ge_placement_refus(pg_temp.u('k1'), pg_temp.u('h-mixte'));
  PERFORM pg_temp.vrai(v_r = ARRAY['mixite_enfants_fermee'], 'H10. classe d''enfants mixte, mixite eteinte : toujours mixite_enfants_fermee');
  -- placer_plusieurs : deux eleves de genres differents dans la meme classe vide : le premier (rang) fixe, le second est refuse.
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.placer_plusieurs(%L::jsonb, %L, %L)',
         pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('eleve', pg_temp.u('k1'), 'classe', pg_temp.u('h-vide3')),
                                      pg_catalog.jsonb_build_object('eleve', pg_temp.u('k2'), 'classe', pg_temp.u('h-vide3')))::text,
         'deux premiers', pg_temp.k('h8')::text));
  PERFORM pg_temp.vrai(v ->> 'code' = 'fait_partiel' AND (SELECT genre_public FROM public.groupes WHERE id = pg_temp.u('h-vide3')) = 'hommes'
    AND pg_temp.membre(pg_temp.u('k1'), pg_temp.u('h-vide3')),
    'H11. placer_plusieurs : le premier (garcon) fixe « hommes », la fille de la meme liste est refusee');
END
$h$;

-- Transfert et fusion vers une classe vide non reglee.
DO $h2$
DECLARE
  v jsonb;
BEGIN
  DELETE FROM public.groupe_membres WHERE student_id IN (pg_temp.u('k1'), pg_temp.u('k2'), pg_temp.u('k3'), pg_temp.u('k4'));
  UPDATE public.profiles SET photo_storage_key = 'photos/k4.jpg' WHERE id = pg_temp.u('k4');
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('h-ta'), pg_temp.u('k4'));
  v := pg_temp.appel('h3', 'associe', pg_temp.f('SELECT public.transferer_eleve(%L, %L, %L, %L)', pg_temp.u('k4')::text, pg_temp.u('h-ta')::text, pg_temp.u('h-tb')::text, 'gepl-h-t1'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'fait' AND (SELECT genre_public FROM public.groupes WHERE id = pg_temp.u('h-tb')) = 'femmes',
    'H12. transferer_eleve vers une classe vide non reglee : fait, la classe devient « femmes » (' || coalesce(v::text, '?') || ')');
  DELETE FROM public.groupe_membres WHERE student_id IN (pg_temp.u('k1'), pg_temp.u('k3'), pg_temp.u('k4'));
  -- Fusion d'un seul genre : fixe.
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('h-fa'), pg_temp.u('k3'));
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('h-fa')::text, pg_temp.u('h-fb')::text, 'gepl-h-f1'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'faite' AND (SELECT genre_public FROM public.groupes WHERE id = pg_temp.u('h-fb')) = 'hommes',
    'H13. fusionner_classes vers une classe vide non reglee, un seul genre : faite, la classe devient « hommes » (' || coalesce(v::text, '?') || ')');
  -- Fusion de deux genres : refusee, la cible reste non reglee, rien n'est deplace.
  INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (pg_temp.u('h-fc'), pg_temp.u('k4')), (pg_temp.u('h-fc'), pg_temp.u('k1'));
  v := pg_temp.appel('a1', 'admin', pg_temp.f('SELECT public.fusionner_classes(%L, %L, %L)', pg_temp.u('h-fc')::text, pg_temp.u('h-fd')::text, 'gepl-h-f2'));
  PERFORM pg_temp.vrai(v ->> 'statut' = 'refusee' AND v ->> 'motif' = 'genre_incompatible'
    AND (SELECT genre_public FROM public.groupes WHERE id = pg_temp.u('h-fd')) = 'indetermine'
    AND pg_temp.membre(pg_temp.u('k4'), pg_temp.u('h-fc')),
    'H14. fusionner_classes de deux genres vers une classe vide non reglee : refusee, rien n''est deplace ni fixe');
END
$h2$;


ROLLBACK;
