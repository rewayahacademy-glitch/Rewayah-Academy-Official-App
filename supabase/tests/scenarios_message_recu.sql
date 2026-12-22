-- MESSAGE-RECU (22/12/2026, LG-1 et LG-8) : la famille, l'enseignant et le candidat prevenus d'un message ; les alertes
-- d'une seance fermees avec elle (migration 20261222200000).
-- Prouve :
--   1. un message de l'enseignant cree UNE alerte chez le tuteur du foyer, vers sa conversation, a faire, sans nom ni
--      texte ; ni l'auteur, ni l'enfant mineur n'en recoivent ;
--   2. trois messages : une seule alerte ouverte ; l'alerte du telephone est mise en file ; aucun courriel ;
--   3. la lecture ferme l'alerte ; le message suivant en rouvre une ;
--   4. la reponse du tuteur previent l'enseignant, vers son espace ;
--   5. la direction ecrit a un candidat : il est prevenu vers /attente ; la direction n'a pas de seconde alerte ;
--   6. une seance qui se termine ferme ses alertes ; celle d'une seance a venir reste ouverte.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'MESSAGE-RECU ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.en_tant_que(p_qui text, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('app_metadata',
  pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_qui, true);
  PERFORM set_config('test.uid', p_qui, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.en_tant_que(text, text) TO authenticated;

INSERT INTO auth.users (id, email) VALUES
 ('7c700000-0000-4000-8000-0000000000a1', 'mr-a1@test.invalid'),
 ('7c700000-0000-4000-8000-0000000000b1', 'mr-h1@test.invalid'),
 ('7c700000-0000-4000-8000-0000000000b2', 'mr-sa@test.invalid'),
 ('7c700000-0000-4000-8000-0000000000c1', 'mr-c1@test.invalid'),
 ('7c700000-0000-4000-8000-0000000000c2', 'mr-c2@test.invalid'),
 ('7c700000-0000-4000-8000-0000000000e1', 'mr-g1@test.invalid'),
 ('7c700000-0000-4000-8000-0000000000e2', 'mr-s1@test.invalid'),
 ('7c700000-0000-4000-8000-0000000000d2', 'mr-t2@test.invalid');
INSERT INTO public.households (id, timezone) VALUES
 ('7c700000-0000-4000-8000-0000000000f1', 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 ('7c700000-0000-4000-8000-0000000000a1', 'RA-26-7701', 'admin', NULL, 'Amina', 'TR', 'active', 'female'),
 ('7c700000-0000-4000-8000-0000000000b1', 'RA-26-7702', 'admin', NULL, 'Bilal', 'TR', 'active', 'male'),
 ('7c700000-0000-4000-8000-0000000000b2', 'RA-26-7703', 'admin', NULL, 'Sami', 'TR', 'active', 'male'),
 ('7c700000-0000-4000-8000-0000000000c1', 'RA-26-7704', 'teacher', NULL, 'Khadija', 'TR', 'pending_kyc', 'female'),
 ('7c700000-0000-4000-8000-0000000000c2', 'RA-26-7705', 'teacher', NULL, 'Maryam', 'TR', 'pending_kyc', 'female'),
 ('7c700000-0000-4000-8000-0000000000e1', 'RA-26-7706', 'guardian', '7c700000-0000-4000-8000-0000000000f1', 'Samir', 'TR', 'active', 'male'),
 ('7c700000-0000-4000-8000-0000000000e2', 'RA-26-7707', 'student', '7c700000-0000-4000-8000-0000000000f1', 'Ilyas', 'TR', 'active', 'male'),
 ('7c700000-0000-4000-8000-0000000000d2', 'RA-26-7708', 'teacher', NULL, 'Hafsa', 'TR', 'provisional_active', 'female');
INSERT INTO private.super_admin_kyc (profile_id) VALUES ('7c700000-0000-4000-8000-0000000000b2');
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source) VALUES
 ('7c700000-0000-4000-8000-000000000101', 'enseignant', '7c700000-0000-4000-8000-0000000000c1', 'female',
  'Fixture MR un', 'verifications', 'entretien_a_planifier', 'en_cours', 'lien_public'),
 ('7c700000-0000-4000-8000-000000000102', 'enseignant', '7c700000-0000-4000-8000-0000000000c2', 'female',
  'Fixture MR deux', 'verifications', 'entretien_a_planifier', 'en_cours', 'lien_public');

INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
VALUES ('7c700000-0000-4000-8000-0000000000e1', 'https://fcm.googleapis.com/fcm/send/fixture-mr',
        repeat('A', 87), repeat('B', 22));


CREATE FUNCTION pg_temp.n(p_qui text, p_ouvertes boolean DEFAULT true) RETURNS integer
LANGUAGE sql AS $$
  SELECT count(*)::integer FROM public.notifications n
   WHERE n.destinataire = ('7c700000-0000-4000-8000-0000000000' || p_qui)::uuid
     AND n.evenement = 'message_recu'
     AND (NOT p_ouvertes OR (n.geste_fait_le IS NULL AND n.ecartee_le IS NULL)) $$;
CREATE FUNCTION pg_temp.ecrit(p_qui text, p_cle text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.com_messages (fil_id, auteur_id, cle_idempotence, texte)
  VALUES ('7c700000-0000-4000-8000-000000000201', ('7c700000-0000-4000-8000-0000000000' || p_qui)::uuid,
          ('7c700000-0000-4000-8000-00000000' || p_cle)::uuid, 'Message de recette.') $$;

INSERT INTO public.com_fils (id, type_objet, objet_id, partie_a_nature, partie_a_id, partie_b_nature, partie_b_id)
VALUES ('7c700000-0000-4000-8000-000000000201', 'eleve', '7c700000-0000-4000-8000-0000000000e2',
        'foyer', '7c700000-0000-4000-8000-0000000000f1', 'profil', '7c700000-0000-4000-8000-0000000000d2');

SELECT pg_temp.ecrit('d2', 'b001');
SELECT pg_temp.vrai(pg_temp.n('e1') = 1 AND pg_temp.n('d2') = 0 AND pg_temp.n('e2') = 0,
  '1. le tuteur est prevenu ; ni l''auteur ni l''enfant');
SELECT pg_temp.vrai((SELECT n.geste_requis
                        AND n.destination = '/tuteur/messages/7c700000-0000-4000-8000-000000000201'
                        AND NOT (n.params ? 'texte') AND NOT (n.params ? 'prenom')
                       FROM public.notifications n
                      WHERE n.destinataire = '7c700000-0000-4000-8000-0000000000e1' AND n.evenement = 'message_recu'),
  '1. vers sa conversation, a faire, sans nom ni texte');

SELECT pg_temp.ecrit('d2', 'b002');
SELECT pg_temp.ecrit('d2', 'b003');
SELECT pg_temp.vrai(pg_temp.n('e1', false) = 1, '2. trois messages, une seule alerte');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.push_sortants s
    WHERE s.destinataire = '7c700000-0000-4000-8000-0000000000e1' AND s.evenement = 'message_recu'
      AND s.tag = 'messages') = 1
  AND NOT EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'message_recu'),
  '2. une alerte du telephone, aucun courriel');

INSERT INTO public.com_lectures (fil_id, profile_id, lu_jusqu_au)
VALUES ('7c700000-0000-4000-8000-000000000201', '7c700000-0000-4000-8000-0000000000e1', clock_timestamp());
SELECT pg_temp.vrai(pg_temp.n('e1') = 0, '3. la lecture ferme l''alerte');
SELECT pg_temp.ecrit('d2', 'b004');
SELECT pg_temp.vrai(pg_temp.n('e1') = 1 AND pg_temp.n('e1', false) = 2, '3. le message suivant en rouvre une');

SELECT pg_temp.ecrit('e1', 'b005');
SELECT pg_temp.vrai(pg_temp.n('d2') = 1
  AND (SELECT n.destination = '/enseignant/messages/7c700000-0000-4000-8000-000000000201' FROM public.notifications n
        WHERE n.destinataire = '7c700000-0000-4000-8000-0000000000d2' AND n.evenement = 'message_recu'),
  '4. la reponse du tuteur previent l''enseignant, dans son espace');

SET LOCAL ROLE authenticated;
DO $c5$
DECLARE
  v_id uuid;
BEGIN
  PERFORM pg_temp.en_tant_que('7c700000-0000-4000-8000-0000000000c1', 'teacher');
  v_id := (public.com_ouvrir_conversation('candidature', '7c700000-0000-4000-8000-000000000101', 'administration') ->> 'id')::uuid;
  PERFORM set_config('test.fil', v_id::text, true);
  PERFORM public.com_envoyer_message(v_id, 'Bonjour.', '7c700000-0000-4000-8000-00000000a001');
  PERFORM pg_temp.en_tant_que('7c700000-0000-4000-8000-0000000000a1', 'admin');
  PERFORM public.com_envoyer_message(v_id, 'Bonjour, merci.', '7c700000-0000-4000-8000-00000000a002');
END
$c5$;
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.n('c1') = 1 AND pg_temp.n('c2') = 0 AND pg_temp.n('a1') = 0 AND pg_temp.n('b2') = 0
  AND (SELECT n.destination = '/attente/messages/' || current_setting('test.fil') FROM public.notifications n
        WHERE n.destinataire = '7c700000-0000-4000-8000-0000000000c1' AND n.evenement = 'message_recu'),
  '5. le candidat est prevenu dans son espace d''attente ; la direction garde son propre circuit');

-- 6. Deux seances du meme enseignant, chacune avec une alerte ouverte.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type) VALUES
 ('7c700000-0000-4000-8000-000000000301', '7c700000-0000-4000-8000-0000000000d2',
  now() - interval '3 hours', now() - interval '2 hours', 'planned', 'standard'),
 ('7c700000-0000-4000-8000-000000000302', '7c700000-0000-4000-8000-0000000000d2',
  now() + interval '2 days', now() + interval '2 days 1 hour', 'planned', 'standard');
INSERT INTO public.notifications (destinataire, evenement, params, destination)
SELECT '7c700000-0000-4000-8000-0000000000d2', e, jsonb_build_object('session_id', s), '/enseignant/journee'
  FROM unnest(ARRAY['remplacement_pre_alerte', 'remplacement_avertissement']) e,
       unnest(ARRAY['7c700000-0000-4000-8000-000000000301', '7c700000-0000-4000-8000-000000000302']) s;
CREATE FUNCTION pg_temp.ouvertes(p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT count(*)::integer FROM public.notifications n
   WHERE n.params ->> 'session_id' = '7c700000-0000-4000-8000-000000000' || p_seance
     AND n.evenement LIKE 'remplacement%' AND n.geste_requis AND n.geste_fait_le IS NULL $$;
SELECT pg_temp.vrai(pg_temp.ouvertes('301') = 2 AND pg_temp.ouvertes('302') = 2, '6. fixture : deux alertes par seance');
UPDATE public.sessions SET status = 'teacher_absent' WHERE id = '7c700000-0000-4000-8000-000000000301';
SELECT pg_temp.vrai(pg_temp.ouvertes('301') = 0 AND pg_temp.ouvertes('302') = 2,
  '6. la seance passee ferme ses alertes, la seance a venir garde les siennes');

ROLLBACK;
