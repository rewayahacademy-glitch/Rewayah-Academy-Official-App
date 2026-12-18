-- H14 (18/12/2026) : les notifications atteignent les gens.
--
-- Ce que le scenario prouve (H14-A, migration 20261218800000) :
--   A1. un refus 403 d'Apple ne retire jamais l'abonnement, meme quand l'envoi a reussi ailleurs (Android) ou que le
--       service accepte d'autres personnes ; un refus 403 de FCM garde la regle de H3 ;
--   A2. la notification d'essai : refusee a un compte que le push n'accepte pas, rien sans appareil abonne, une
--       notification a l'appelant seul et sa ligne de file (meme categorie coupee), une par minute au plus, sans
--       courriel, fermee a anon.
--
-- Et (H14, migration 20261218800100) :
--   B1. le candidat enseignant (pending_kyc, candidature enseignant) peut abonner son appareil ; un compte pending_kyc
--       sans candidature d'enseignant ne le peut pas ; `push_compte_autorise` est inchangee ;
--   B2. ses reglages : autorise, candidat, le moment « candidature », la seule categorie « admissions » ;
--   B3. une nouvelle de son dossier lui est poussee, rien d'autre ; la categorie coupee arrete aussi son dossier ;
--   B4. son essai mene a sa page (/attente) ;
--   B5. les moments : l'equipe et la premiere classe de l'enseignant, la classe de l'enfant pour la famille.
--
-- Base PostgreSQL jetable apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H14 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$
  SELECT pg_catalog.md5('h14-' || p)::uuid
$$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', pg_catalog.json_build_object(
    'aal', 'aal1', 'app_metadata', pg_catalog.json_build_object('role', p_role))::text, true);
END $$;

CREATE FUNCTION pg_temp.p256(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT pg_catalog.rpad('B' || pg_catalog.md5(p), 87, 'x')
$$;
CREATE FUNCTION pg_temp.au(p text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT pg_catalog.left(pg_catalog.md5('auth' || p), 22)
$$;

-- ---------------------------------------------------------------------------
-- Fixtures
--   a1 : direction active (un iPhone et un Android) ; p1 : enseignant (un iPhone) ; p2 : enseignant
--   (un Android) ; t1 : tuteur actif, sans appareil ; e1 : enfant de f1.
-- ---------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT pg_temp.id(x), 'h14-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1', 'p1', 'p2', 't1', 'e1']) AS x;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.id('f1'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.id(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NULL THEN NULL ELSE pg_temp.id(x.foyer) END,
       x.prenom, 'Push', x.statut::public.account_status, x.genre::public.gender
  FROM (VALUES
    ('a1', 'H14-ADM-0001', 'admin', NULL, 'Direction', 'active', 'male'),
    ('p1', 'H14-ENS-0001', 'teacher', NULL, 'Maryam', 'provisional_active', 'female'),
    ('p2', 'H14-ENS-0002', 'teacher', NULL, 'Salma', 'provisional_active', 'female'),
    ('t1', 'H14-TUT-0001', 'guardian', 'f1', 'Amina', 'active', 'female'),
    ('e1', 'H14-ELE-0001', 'student', 'f1', 'Yasmine', 'active', 'female'))
    AS x(id, mat, role, foyer, prenom, statut, genre);
UPDATE public.households SET primary_guardian_id = pg_temp.id('t1') WHERE id = pg_temp.id('f1');
INSERT INTO public.student_profiles (profile_id, student_type) VALUES (pg_temp.id('e1'), 'minor');

INSERT INTO public.abonnements_push (id, profile_id, endpoint, p256dh, auth) VALUES
 (pg_temp.id('b-a1-iphone'), pg_temp.id('a1'), 'https://web.push.apple.com/QGh14-a1', pg_temp.p256('1'), pg_temp.au('1')),
 (pg_temp.id('b-a1-android'), pg_temp.id('a1'), 'https://fcm.googleapis.com/fcm/send/h14-a1', pg_temp.p256('2'), pg_temp.au('2')),
 (pg_temp.id('b-p1-iphone'), pg_temp.id('p1'), 'https://web.push.apple.com/QGh14-p1', pg_temp.p256('3'), pg_temp.au('3')),
 (pg_temp.id('b-p2-android'), pg_temp.id('p2'), 'https://fcm.googleapis.com/fcm/send/h14-p2', pg_temp.p256('4'), pg_temp.au('4'));

-- Une ligne de file, reservee, pour une personne.
CREATE FUNCTION pg_temp.ligne(p_qui text, p_cle text, p_tentatives integer) RETURNS uuid
LANGUAGE plpgsql AS $$
DECLARE
  v uuid;
BEGIN
  INSERT INTO public.notifications (id, destinataire, evenement, params, destination)
  VALUES (pg_temp.id(p_cle), pg_temp.id(p_qui), 'seance_annulee', '{}'::jsonb, '/enseignant/journee');
  INSERT INTO public.push_sortants (notification_id, destinataire, evenement, destination)
  VALUES (pg_temp.id(p_cle), pg_temp.id(p_qui), 'seance_annulee', '/enseignant/journee')
  ON CONFLICT (notification_id) DO NOTHING;
  UPDATE public.push_sortants SET statut = 'envoi', reserve_le = now(), tentatives = p_tentatives
   WHERE notification_id = pg_temp.id(p_cle) RETURNING id INTO v;
  RETURN v;
END $$;

-- ---------------------------------------------------------------------------
-- A1. Un refus d'Apple ne retire jamais l'abonnement
-- ---------------------------------------------------------------------------
-- La direction : Android recoit, l'iPhone est refuse (403). H3 retirait l'iPhone ; H14 le garde.
SELECT public.push_consigner(pg_temp.ligne('a1', 'n-a1', 1), true, NULL, '{}'::uuid[]);
SELECT public.push_consigner_refus((SELECT id FROM public.push_sortants WHERE notification_id = pg_temp.id('n-a1')),
  ARRAY[pg_temp.id('b-a1-iphone')], true);
SELECT pg_temp.vrai((SELECT retire_le IS NULL FROM public.abonnements_push WHERE id = pg_temp.id('b-a1-iphone')),
  'A1 : Android recoit, l''iPhone refuse (403) reste abonne');

-- L'enseignant p1 : son seul iPhone refuse au dernier essai, alors que d'autres personnes recoivent (envoi recent).
SELECT public.push_consigner(pg_temp.ligne('p1', 'n-p1', 5), false, 'http 403 BadJwtToken', '{}'::uuid[]);
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.push_sortants WHERE statut = 'envoye'
                             AND destinataire <> pg_temp.id('p1') AND envoye_le > now() - interval '30 days'),
  'A1 : quelqu''un d''autre a recu recemment (condition de retrait de H3 reunie)');
SELECT pg_temp.vrai(public.push_consigner_refus(
    (SELECT id FROM public.push_sortants WHERE notification_id = pg_temp.id('n-p1')),
    ARRAY[pg_temp.id('b-p1-iphone')], false) = 0, 'A1 : refus d''Apple au dernier essai : rien n''est retire');
SELECT pg_temp.vrai((SELECT retire_le IS NULL FROM public.abonnements_push WHERE id = pg_temp.id('b-p1-iphone')),
  'A1 : dernier essai refuse par Apple (BadJwtToken), l''iPhone reste abonne');

-- L'enseignante p2 : son Android refuse (403) au dernier essai, d'autres recoivent : la regle de H3 s'applique.
SELECT public.push_consigner(pg_temp.ligne('p2', 'n-p2', 5), false, 'http 403', '{}'::uuid[]);
SELECT pg_temp.vrai(public.push_consigner_refus(
    (SELECT id FROM public.push_sortants WHERE notification_id = pg_temp.id('n-p2')),
    ARRAY[pg_temp.id('b-p2-android')], false) = 1, 'A1 : refus de FCM au dernier essai : un abonnement retire');
SELECT pg_temp.vrai((SELECT motif_retrait = 'expire' FROM public.abonnements_push WHERE id = pg_temp.id('b-p2-android')),
  'A1 : un refus de FCM au dernier essai, d''autres recoivent : retire (H3 inchange)');
-- Un Apple mort (410) reste retire par push_consigner, comme avant.
SELECT public.push_consigner(pg_temp.ligne('p1', 'n-p1-mort', 1), false, 'abonnement retire (410)',
  ARRAY[pg_temp.id('b-p1-iphone')]);
SELECT pg_temp.vrai((SELECT retire_le IS NOT NULL FROM public.abonnements_push WHERE id = pg_temp.id('b-p1-iphone')),
  'A1 : un iPhone mort (410) est retire par push_consigner');

-- ---------------------------------------------------------------------------
-- A2. La notification d'essai
-- ---------------------------------------------------------------------------
-- Un enfant (compte que le push n'accepte pas) : refuse.
SELECT pg_temp.qui(pg_temp.id('e1'), 'student');
DO $$
BEGIN
  PERFORM public.push_essai();
  RAISE EXCEPTION 'H14 ROUGE : A2 un enfant a pu demander un essai';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'OK A2 : un enfant ne demande pas d''essai';
END $$;

-- Le tuteur sans appareil : rien n'est pose.
SELECT pg_temp.qui(pg_temp.id('t1'), 'guardian');
SELECT pg_temp.vrai(public.push_essai() = '{"envoye": false, "appareils": 0}'::jsonb
                    AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'push_essai'),
  'A2 : sans appareil abonne, rien n''est pose');

-- La direction, categorie « suivi » coupee : l'essai part quand meme, a elle seule, sans courriel.
INSERT INTO public.push_preferences (profile_id, categorie, actif) VALUES (pg_temp.id('a1'), 'suivi', false);
SELECT pg_temp.qui(pg_temp.id('a1'), 'admin');
SELECT pg_temp.vrai(public.push_essai() = '{"envoye": true, "appareils": 2}'::jsonb,
  'A2 : la direction demande un essai, ses deux appareils abonnes');
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.notifications WHERE evenement = 'push_essai') = 1
                    AND (SELECT destinataire = pg_temp.id('a1') AND destination = '/admin'
                           FROM public.notifications WHERE evenement = 'push_essai'),
  'A2 : une notification, a l''appelant seul, vers son accueil');
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.push_sortants s
                       JOIN public.notifications n ON n.id = s.notification_id
                      WHERE n.evenement = 'push_essai' AND s.statut = 'en_attente' AND s.tag = 'push_essai') = 1,
  'A2 : sa ligne de file, meme categorie coupee');
SELECT pg_temp.vrai(public.push_essai() = '{"envoye": true, "appareils": 2, "deja": true}'::jsonb
                    AND (SELECT pg_catalog.count(*) FROM public.notifications WHERE evenement = 'push_essai') = 1,
  'A2 : un second appui dans la minute ne double pas l''essai');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'push_essai'),
  'A2 : aucun courriel');
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.push_essai()', 'EXECUTE')
                    AND has_function_privilege('authenticated', 'public.push_essai()', 'EXECUTE'),
  'A2 : push_essai fermee a anon, ouverte aux comptes connectes');

-- ---------------------------------------------------------------------------
-- B. Les candidats et les moments (H14)
--   c1 : candidat enseignant (pending_kyc, candidature enseignant, un Android) ; c2 : compte enseignant pending_kyc
--   sans candidature ; g1 : famille pending_kyc (candidature famille).
-- ---------------------------------------------------------------------------
RESET ROLE;
SELECT pg_temp.qui(NULL, 'anon');
INSERT INTO auth.users (id, email)
SELECT pg_temp.id(x), 'h14-' || x || '@test.invalid' FROM unnest(ARRAY['c1', 'c2', 'g1']) AS x;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.id('f2'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES (pg_temp.id('c1'), 'H14-CAN-0001', 'teacher', NULL, 'Candidate', 'Push', 'pending_kyc', 'female'),
       (pg_temp.id('c2'), 'H14-CAN-0002', 'teacher', NULL, 'Sans', 'Dossier', 'pending_kyc', 'female'),
       (pg_temp.id('g1'), 'H14-FAM-0001', 'guardian', pg_temp.id('f2'), 'Famille', 'Attente', 'pending_kyc', 'female');
INSERT INTO public.candidatures (type_code, profile_id, genre, nom_complet, source)
VALUES ('enseignant', pg_temp.id('c1'), 'female', 'Candidate Push', 'lien_public'),
       ('famille', pg_temp.id('g1'), 'female', 'Famille Attente', 'lien_public');

SELECT pg_temp.vrai(private.push_compte_candidat(pg_temp.id('c1'))
                    AND NOT private.push_compte_autorise(pg_temp.id('c1'))
                    AND NOT private.push_compte_candidat(pg_temp.id('c2'))
                    AND NOT private.push_compte_candidat(pg_temp.id('g1'))
                    AND NOT private.push_peut_s_abonner(pg_temp.id('c2'))
                    AND NOT private.push_peut_s_abonner(pg_temp.id('g1')),
  'B1 : seul le candidat enseignant est un candidat ; push_compte_autorise inchangee');

SELECT pg_temp.qui(pg_temp.id('c1'), 'teacher');
SELECT public.push_inscrire('https://fcm.googleapis.com/fcm/send/h14-c1', pg_temp.p256('c1'), pg_temp.au('c1'), 'Android');
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.abonnements_push
                      WHERE profile_id = pg_temp.id('c1') AND retire_le IS NULL) = 1,
  'B1 : le candidat enseignant abonne son appareil');
SELECT pg_temp.qui(pg_temp.id('c2'), 'teacher');
DO $$
BEGIN
  PERFORM public.push_inscrire('https://fcm.googleapis.com/fcm/send/h14-c2', pg_temp.p256('c2'), pg_temp.au('c2'), NULL);
  RAISE EXCEPTION 'H14 ROUGE : B1 un compte pending_kyc sans candidature a abonne un appareil';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'OK B1 : un compte pending_kyc sans candidature d''enseignant n''abonne rien';
END $$;

SELECT pg_temp.qui(pg_temp.id('c1'), 'teacher');
SELECT pg_temp.vrai((SELECT (r ->> 'autorise')::boolean AND (r ->> 'candidat')::boolean
                            AND r -> 'moments' = '["candidature"]'::jsonb
                            AND r -> 'categories' = '[{"code": "admissions", "actif": true}]'::jsonb
                            AND (r ->> 'cetAppareil')::boolean
                       FROM (SELECT public.push_mes_reglages('https://fcm.googleapis.com/fcm/send/h14-c1') AS r) x),
  'B2 : reglages du candidat : autorise, candidat, moment candidature, categorie admissions seule');
SELECT pg_temp.qui(pg_temp.id('c2'), 'teacher');
SELECT pg_temp.vrai((SELECT NOT (r ->> 'autorise')::boolean AND r -> 'moments' = '[]'::jsonb
                       FROM (SELECT public.push_mes_reglages(NULL) AS r) x),
  'B2 : un compte pending_kyc sans candidature : rien d''autorise, aucun moment');

RESET ROLE;
SELECT pg_temp.qui(NULL, 'anon');
INSERT INTO public.notifications (id, destinataire, evenement, params, destination)
VALUES (pg_temp.id('n-c1-retenu'), pg_temp.id('c1'), 'retenu_entretien', '{}'::jsonb, '/attente/entretien'),
       (pg_temp.id('n-c1-classe'), pg_temp.id('c1'), 'seance_annulee', '{}'::jsonb, '/enseignant/journee');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.push_sortants WHERE notification_id = pg_temp.id('n-c1-retenu'))
                    AND NOT EXISTS (SELECT 1 FROM public.push_sortants
                                     WHERE notification_id = pg_temp.id('n-c1-classe')),
  'B3 : la nouvelle de son dossier lui est poussee, une notification d''un autre sujet non');
SELECT pg_temp.qui(pg_temp.id('c1'), 'teacher');
SELECT public.push_regler_categorie('admissions', false);
RESET ROLE;
SELECT pg_temp.qui(NULL, 'anon');
INSERT INTO public.notifications (id, destinataire, evenement, params, destination)
VALUES (pg_temp.id('n-c1-pause'), pg_temp.id('c1'), 'candidature_en_pause', '{}'::jsonb, '/attente');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.push_sortants WHERE notification_id = pg_temp.id('n-c1-pause')),
  'B3 : la categorie « Demandes et dossiers » coupee, rien ne part');

SELECT pg_temp.qui(pg_temp.id('c1'), 'teacher');
SELECT pg_temp.vrai(public.push_essai() = '{"envoye": true, "appareils": 1}'::jsonb,
  'B4 : le candidat demande un essai');
SELECT pg_temp.vrai((SELECT destination = '/attente' FROM public.notifications
                      WHERE destinataire = pg_temp.id('c1') AND evenement = 'push_essai'),
  'B4 : l''essai du candidat mene a sa page');

-- B5. Les moments. p2 : enseignante, piece approuvee, une classe en cours ; t1 : famille dont l'enfant e1 est dans
-- cette classe ; p1 : enseignante sans piece approuvee ni classe.
RESET ROLE;
SELECT pg_temp.qui(NULL, 'anon');
INSERT INTO public.teacher_profiles (profile_id, kyc_status) VALUES (pg_temp.id('p2'), 'approved')
ON CONFLICT (profile_id) DO UPDATE SET kyc_status = 'approved';
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana,
                            genre_public, created_at)
VALUES (pg_temp.id('g-classe'), pg_temp.id('p2'), 'enfant', 5, 'H14 classe', 3, 18, 'Europe/Paris', 'femmes',
        now() - interval '1 day');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.id('g-classe'), pg_temp.id('e1'), now() - interval '1 day');

SELECT pg_temp.qui(pg_temp.id('p2'), 'teacher');
SELECT pg_temp.vrai((SELECT r -> 'moments' = '["equipe", "premiere_classe"]'::jsonb AND NOT (r ->> 'candidat')::boolean
                            AND pg_catalog.jsonb_array_length(r -> 'categories') = 5
                       FROM (SELECT public.push_mes_reglages(NULL) AS r) x),
  'B5 : l''enseignante de l''equipe qui a une classe : moments equipe et premiere_classe, cinq categories');
SELECT pg_temp.qui(pg_temp.id('p1'), 'teacher');
SELECT pg_temp.vrai((SELECT r -> 'moments' = '[]'::jsonb FROM (SELECT public.push_mes_reglages(NULL) AS r) x),
  'B5 : l''enseignante sans piece approuvee ni classe : aucun moment');
SELECT pg_temp.qui(pg_temp.id('t1'), 'guardian');
SELECT pg_temp.vrai((SELECT r -> 'moments' = '["classe_enfant"]'::jsonb FROM (SELECT public.push_mes_reglages(NULL) AS r) x),
  'B5 : la famille dont l''enfant est dans une classe : moment classe_enfant');
UPDATE public.groupe_membres SET left_at = now(), left_by = pg_temp.id('a1'), left_reason = 'essai H14'
 WHERE groupe_id = pg_temp.id('g-classe');
SELECT pg_temp.vrai((SELECT r -> 'moments' = '[]'::jsonb FROM (SELECT public.push_mes_reglages(NULL) AS r) x),
  'B5 : l''enfant sorti de la classe : plus de moment pour la famille');

ROLLBACK;
