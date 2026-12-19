-- H3 CANAUX (17/12/2026) : migrations 20261217300000 et 20261217300100.
-- Prouve :
--   1. un modele « jamais de courriel » ne cree aucune ligne, par le pont des notifications comme par appel direct ;
--      l'incident de seance de la direction arrive dans l'application (notification) a la place ;
--   2. un modele permis cree une ligne (trace, argent) ;
--   3. DIR-3 : le controle et la comptabilite recoivent au plus un courriel automatique par 24 h ; depuis le 19/12/2026
--      (migration 20261221400000, scenarios_dir3_resume_quotidien.sql), la direction n'en recoit plus aucun par fait :
--      son resume quotidien les reprend (les rappels d'entretien et les categories compte et facturation ne sont pas
--      vises) ;
--   4. NOT-2 : un modele d'information n'ecrit qu'un courriel par adresse et par 24 h ;
--   5. NOT-1 : une diffusion de 800 personnes n'ecrit aucun courriel sans l'option « courriel » ; avec l'option, au-dela
--      du seuil les lignes portent `diffusion` (envoi groupe) ; en dessous, non ;
--   6. push : une alerte passe avant une diffusion ; un abonnement refuse (403) est retire seulement quand c'est
--      sans danger pour les autres.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H3 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H3 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('a3300000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;

-- Fixtures : A direction, T1 et T2 enseignants, G tuteur, C controle, 800 enseignants de diffusion (D0001..D0800).
INSERT INTO auth.users (id, email) VALUES
 (pg_temp.u('1'), 'h3-a@test.invalid'), (pg_temp.u('2'), 'h3-t1@test.invalid'),
 (pg_temp.u('3'), 'h3-t2@test.invalid'), (pg_temp.u('4'), 'h3-g@test.invalid'),
 (pg_temp.u('5'), 'h3-c@test.invalid');
INSERT INTO auth.users (id, email)
SELECT pg_temp.u((1000 + i)::text), 'h3-d' || i || '@test.invalid' FROM generate_series(1, 800) i;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('1'), 'RA-26-3301', 'admin', NULL, 'Fixture', 'A', 'active', 'male'),
 (pg_temp.u('2'), 'RA-26-3302', 'teacher', NULL, 'Fixture', 'T1', 'provisional_active', 'female'),
 (pg_temp.u('3'), 'RA-26-3303', 'teacher', NULL, 'Fixture', 'T2', 'provisional_active', 'male'),
 (pg_temp.u('4'), 'RA-26-3304', 'guardian', pg_temp.u('f1'), 'Fixture', 'G', 'active', 'male'),
 (pg_temp.u('5'), 'RA-26-3305', 'controller', NULL, 'Fixture', 'C', 'active', 'female');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u((1000 + i)::text), 'RA-26-4' || lpad(i::text, 3, '0'), 'teacher', NULL, 'Fixture', 'D' || i, 'provisional_active', 'male'
  FROM generate_series(1, 800) i;
-- H15 (18/12/2026, 20261218500000) : la direction de ce scenario a un push qui marche (un abonnement actif) : elle
-- n'a donc aucun courriel. Sans push, l'alerte lui part aussi par courriel de repli (scenarios_h15_repli.sql,
-- scenarios_h2_presence.sql).
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
VALUES (pg_temp.u('1'), 'https://fcm.googleapis.com/fcm/send/h3-direction', repeat('A', 87), repeat('B', 22));

-- 0. Les reglages existent.
SELECT pg_temp.vrai(public.app_config_int('notifications.seuil_diffusion', 0) = 50, 'seuil de diffusion a 50');
SELECT pg_temp.vrai('remplacement_pre_alerte' = ANY (private.app_config_liste('courriels.modeles_jamais')), 'liste « jamais » lue');

-- 1. Modeles interdits : aucune ligne, appel direct.
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'remplacement_pre_alerte', 'h3-t1@test.invalid', pg_temp.u('2'),
  '{}'::jsonb, 'h3:pre:1') IS NULL, 'pre-alerte directe : NULL');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'remplacement_avertissement', 'h3-t1@test.invalid', pg_temp.u('2'),
  '{}'::jsonb, 'h3:avert:1') IS NULL, 'avertissement direct : NULL');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'remplacement_personne_en_salle', 'h3-a@test.invalid', pg_temp.u('1'),
  jsonb_build_object('session_id', pg_temp.u('5'), 'classe', 'X'), 'a3bis-alerte:h3:1') IS NULL,
  'personne en salle : pas de courriel a la direction');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'seance_reportee_direction', 'h3-a@test.invalid', pg_temp.u('1'),
  jsonb_build_object('session_id', pg_temp.u('6'), 'classe', 'X'), 'snt-report:h3:1') IS NULL,
  'seance reportee direction : pas de courriel');
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants WHERE destinataire_adresse LIKE 'h3-%') = 0,
  'aucune ligne apres les quatre modeles interdits');
-- ... et l'incident de la direction est dans l'application.
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('1')
  AND n.evenement = 'remplacement_personne_en_salle' AND n.params ->> 'portee' = 'direction'),
  'personne en salle : notification de la direction');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('1')
  AND n.evenement = 'seance_reportee' AND n.params ->> 'portee' = 'direction'),
  'seance reportee : notification de la direction');
-- Une seconde alerte pour la meme seance ne double pas la notification.
SELECT public.courriel_enfiler('classes', 'remplacement_personne_en_salle', 'h3-a@test.invalid', pg_temp.u('1'),
  jsonb_build_object('session_id', pg_temp.u('5')), 'a3bis-alerte:h3:2');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications n WHERE n.destinataire = pg_temp.u('1')
  AND n.evenement = 'remplacement_personne_en_salle') = 1, 'pas de doublon de la notification');

-- 1 bis. Par le pont : la table de decision et le declencheur.
SELECT pg_temp.vrai(NOT private.notification_avec_courriel('remplacement_pre_alerte', NULL), 'decision : pre-alerte sans courriel');
SELECT pg_temp.vrai(NOT private.notification_avec_courriel('remplacement_avertissement', NULL), 'decision : avertissement sans courriel');
SELECT pg_temp.vrai(private.notification_avec_courriel('seance_annulee', NULL), 'decision : seance annulee garde son courriel');
INSERT INTO public.notifications (destinataire, evenement, params, destination)
SELECT pg_temp.u((1000 + i)::text), 'remplacement_pre_alerte', jsonb_build_object('session_id', pg_temp.u('5')),
       '/enseignant/journee/remplacements'
  FROM generate_series(1, 300) i;
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'remplacement_pre_alerte') = 300,
  '300 notifications de pre-alerte');
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants WHERE donnees ->> 'session_id' = pg_temp.u('5')::text) = 0,
  'pre-alerte a 300 enseignants : 0 courriel');

-- 2. Un modele permis cree une ligne.
SELECT pg_temp.vrai(public.courriel_enfiler('facturation', 'paiement_recu', 'h3-g@test.invalid', pg_temp.u('4'),
  '{}'::jsonb, 'h3:paiement:1') IS NOT NULL, 'paiement recu : une ligne');

-- 3. DIR-3. Le controle : un courriel automatique par 24 h (H3, inchange).
SELECT pg_temp.vrai(public.courriel_enfiler('recrutement', 'message_candidat_recu', 'h3-c@test.invalid', pg_temp.u('5'),
  '{}'::jsonb, 'h3:mc:1') IS NOT NULL, 'controle : premier courriel du jour');
SELECT pg_temp.vrai(public.courriel_enfiler('recrutement', 'message_candidat_recu', 'h3-c@test.invalid', pg_temp.u('5'),
  '{}'::jsonb, 'h3:mc:2') IS NULL, 'controle : second courriel du jour refuse');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'creneau_change', 'h3-c@test.invalid', pg_temp.u('5'),
  '{}'::jsonb, 'h3:cc:1') IS NULL, 'controle : tout courriel automatique de classe compte dans le meme jour');
SELECT pg_temp.vrai(public.courriel_enfiler('compte', 'compte_corrige', 'h3-c@test.invalid', pg_temp.u('5'),
  '{}'::jsonb, 'h3:compte:c') IS NOT NULL, 'controle : un courriel de compte n''est pas vise');
-- Hors 24 h : de nouveau permis.
UPDATE public.courriels_sortants SET cree_le = now() - interval '25 hours' WHERE cle_idempotence = 'h3:mc:1';
SELECT pg_temp.vrai(public.courriel_enfiler('recrutement', 'message_candidat_recu', 'h3-c@test.invalid', pg_temp.u('5'),
  '{}'::jsonb, 'h3:mc:3') IS NOT NULL, 'controle : le lendemain, de nouveau un courriel');
-- La direction (DIR-3, 19/12/2026) : plus aucun courriel automatique d'information par fait, des le premier ; le
-- courriel de compte et le rappel d'entretien restent.
SELECT pg_temp.vrai(public.courriel_enfiler('recrutement', 'message_candidat_recu', 'h3-a@test.invalid', pg_temp.u('1'),
  '{}'::jsonb, 'h3:mc:a1') IS NULL, 'direction : aucun courriel par fait, des le premier du jour');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'creneau_change', 'h3-a@test.invalid', pg_temp.u('1'),
  '{}'::jsonb, 'h3:cc:a1') IS NULL, 'direction : aucun courriel automatique de classe');
SELECT pg_temp.vrai(public.courriel_enfiler('compte', 'compte_corrige', 'h3-a@test.invalid', pg_temp.u('1'),
  '{}'::jsonb, 'h3:compte:1') IS NOT NULL, 'direction : un courriel de compte n''est pas vise');
SELECT pg_temp.vrai(public.courriel_enfiler('recrutement', 'entretien_rappel_direction', 'h3-a@test.invalid', pg_temp.u('1'),
  '{}'::jsonb, 'h3:rappel:1') IS NOT NULL, 'direction : un rappel d''entretien n''est pas vise');
-- Une enseignante n'est pas visee par DIR-3.
SELECT pg_temp.vrai(public.courriel_enfiler('recrutement', 'message_candidat_recu', 'h3-t1@test.invalid', pg_temp.u('2'),
  '{}'::jsonb, 'h3:mc:t1') IS NOT NULL
  AND public.courriel_enfiler('recrutement', 'message_candidat_recu', 'h3-t1@test.invalid', pg_temp.u('2'),
  '{}'::jsonb, 'h3:mc:t2') IS NOT NULL, 'DIR-3 ne vise que la direction, le controle et la comptabilite');

-- 4. NOT-2.
SELECT pg_temp.vrai(public.courriel_enfiler('inscription', 'horaire_ouvert', 'h3-g@test.invalid', pg_temp.u('4'),
  '{}'::jsonb, 'h3:ho:1') IS NOT NULL, 'information : premier courriel du jour');
SELECT pg_temp.vrai(public.courriel_enfiler('inscription', 'places_disponibles', 'h3-g@test.invalid', pg_temp.u('4'),
  '{}'::jsonb, 'h3:ho:2') IS NULL, 'information : second courriel du jour refuse');
SELECT pg_temp.vrai(public.courriel_enfiler('inscription', 'horaire_ouvert', 'h3-t2@test.invalid', pg_temp.u('3'),
  '{}'::jsonb, 'h3:ho:3') IS NOT NULL, 'information : une autre personne en recoit un');
SELECT pg_temp.vrai(public.courriel_enfiler('facturation', 'paiement_relance', 'h3-g@test.invalid', pg_temp.u('4'),
  '{}'::jsonb, 'h3:pr:1') IS NOT NULL, 'l''argent n''est pas limite a un par jour');

-- 5. NOT-1 : diffusion de 800 personnes.
INSERT INTO public.com_annonces (id, auteur_id, audience, titre, texte, diffusee_le, programmee, cle_idempotence) VALUES
 (pg_temp.u('a1'), pg_temp.u('1'), 'enseignants', 'Diffusion', 'Bonjour a toute l''equipe', now() - interval '1 minute', false, gen_random_uuid()),
 (pg_temp.u('a2'), pg_temp.u('1'), 'enseignants', 'Importante', 'Information importante', now() - interval '1 minute', false, gen_random_uuid()),
 (pg_temp.u('a3'), pg_temp.u('1'), 'enseignants', 'Petite', 'Petit groupe', now() - interval '1 minute', false, gen_random_uuid());
INSERT INTO public.com_annonce_destinataires (annonce_id, profile_id)
SELECT pg_temp.u('a1'), pg_temp.u((1000 + i)::text) FROM generate_series(1, 800) i;
INSERT INTO public.com_annonce_destinataires (annonce_id, profile_id)
SELECT pg_temp.u('a2'), pg_temp.u((1000 + i)::text) FROM generate_series(1, 800) i;
INSERT INTO public.com_annonce_destinataires (annonce_id, profile_id)
SELECT pg_temp.u('a3'), pg_temp.u((1000 + i)::text) FROM generate_series(1, 5) i;
INSERT INTO public.com_annonce_envois (annonce_id, publics, cotes, destinataires, courriel) VALUES
 (pg_temp.u('a1'), ARRAY['equipe'], ARRAY['male']::public.gender[], 800, false),
 (pg_temp.u('a2'), ARRAY['equipe'], ARRAY['male']::public.gender[], 800, true),
 (pg_temp.u('a3'), ARRAY['equipe'], ARRAY['male']::public.gender[], 5, true);
SELECT private.com_annonce_distribuer(pg_temp.u('a1'));
SELECT pg_temp.vrai((SELECT notifiees FROM public.com_annonce_envois WHERE annonce_id = pg_temp.u('a1')) = 800,
  'diffusion de 800 : 800 notifications (cloche et push)');
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants WHERE cle_idempotence LIKE 'annonce:' || pg_temp.u('a1')::text || '%') = 0,
  'diffusion de 800 sans option courriel : 0 courriel');
SELECT private.com_annonce_distribuer(pg_temp.u('a2'));
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants WHERE cle_idempotence LIKE 'annonce:' || pg_temp.u('a2')::text || '%'
  AND donnees ? 'diffusion') = 800, 'diffusion importante : 800 lignes marquees « diffusion » (envoi groupe)');
SELECT private.com_annonce_distribuer(pg_temp.u('a3'));
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants WHERE cle_idempotence LIKE 'annonce:' || pg_temp.u('a3')::text || '%') = 5
  AND NOT EXISTS (SELECT 1 FROM public.courriels_sortants WHERE cle_idempotence LIKE 'annonce:' || pg_temp.u('a3')::text || '%'
                    AND donnees ? 'diffusion'), 'petit groupe : 5 courriels non marques');
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants WHERE modele LIKE 'remplacement%') = 0,
  'aucun courriel de remplacement dans toute la file');

-- 6. Push : priorite et abonnements refuses.
INSERT INTO public.abonnements_push (id, profile_id, endpoint, p256dh, auth) VALUES
 (pg_temp.u('b1'), pg_temp.u('2'), 'https://fcm.googleapis.com/fcm/send/h3-un',
  repeat('A', 87), repeat('B', 22)),
 (pg_temp.u('b2'), pg_temp.u('2'), 'https://fcm.googleapis.com/fcm/send/h3-deux',
  repeat('C', 87), repeat('D', 22)),
 (pg_temp.u('b3'), pg_temp.u('3'), 'https://fcm.googleapis.com/fcm/send/h3-trois',
  repeat('E', 87), repeat('F', 22));
-- Le trigger des notifications a deja pose des lignes pour T1 et T2 si elles ont des abonnements ; on repart a zero.
UPDATE public.push_sortants SET statut = 'sans_appareil';
INSERT INTO public.notifications (id, destinataire, evenement, params, destination) VALUES
 (pg_temp.u('c1'), pg_temp.u('2'), 'annonce_direction', '{"titre":"t","extrait":"e"}', '/enseignant/journee'),
 (pg_temp.u('c2'), pg_temp.u('3'), 'remplacement_pre_alerte', jsonb_build_object('session_id', pg_temp.u('5')),
  '/enseignant/journee/remplacements');
UPDATE public.push_sortants SET prochaine_tentative = now() - interval '1 hour'
 WHERE notification_id = pg_temp.u('c1');
SELECT pg_temp.vrai((SELECT count(*) FROM public.push_sortants WHERE notification_id IN (pg_temp.u('c1'), pg_temp.u('c2'))
  AND statut = 'en_attente') = 2, 'deux push en attente (annonce plus ancienne, alerte plus recente)');
SELECT pg_temp.vrai((public.push_reserver(1) -> 0 ->> 'evenement') = 'remplacement_pre_alerte',
  'l''alerte passe avant la diffusion, meme plus recente');

-- Refus 403 : le service a accepte l'autre abonnement de la personne -> le refuse est retire.
INSERT INTO public.notifications (id, destinataire, evenement, params, destination) VALUES
 (pg_temp.u('c3'), pg_temp.u('2'), 'remplacement_pre_alerte', jsonb_build_object('session_id', pg_temp.u('7')),
  '/enseignant/journee/remplacements');
UPDATE public.push_sortants SET statut = 'envoi', reserve_le = now(), tentatives = 1 WHERE notification_id = pg_temp.u('c3');
SELECT public.push_consigner((SELECT id FROM public.push_sortants WHERE notification_id = pg_temp.u('c3')),
  true, NULL, '{}'::uuid[]);
SELECT public.push_consigner_refus((SELECT id FROM public.push_sortants WHERE notification_id = pg_temp.u('c3')),
  ARRAY[pg_temp.u('b2')], true);
SELECT pg_temp.vrai((SELECT retire_le IS NOT NULL AND motif_retrait = 'expire' FROM public.abonnements_push WHERE id = pg_temp.u('b2')),
  '403 sur un abonnement, 2xx sur l''autre : le refuse est retire');
SELECT pg_temp.vrai((SELECT retire_le IS NULL FROM public.abonnements_push WHERE id = pg_temp.u('b1')),
  'l''abonnement accepte reste');

-- Refus 403 partout, personne d'autre n'a recu depuis 30 jours (sauf c3 de T1 ci-dessus : on le vieillit) : rien n'est retire.
UPDATE public.push_sortants SET envoye_le = now() - interval '40 days' WHERE statut = 'envoye';
INSERT INTO public.notifications (id, destinataire, evenement, params, destination) VALUES
 (pg_temp.u('c4'), pg_temp.u('3'), 'remplacement_pre_alerte', jsonb_build_object('session_id', pg_temp.u('8')),
  '/enseignant/journee/remplacements');
UPDATE public.push_sortants SET statut = 'envoi', reserve_le = now(), tentatives = 5 WHERE notification_id = pg_temp.u('c4');
SELECT public.push_consigner((SELECT id FROM public.push_sortants WHERE notification_id = pg_temp.u('c4')),
  false, 'http 403', '{}'::uuid[]);
SELECT public.push_consigner_refus((SELECT id FROM public.push_sortants WHERE notification_id = pg_temp.u('c4')),
  ARRAY[pg_temp.u('b3')], false);
SELECT pg_temp.vrai((SELECT retire_le IS NULL FROM public.abonnements_push WHERE id = pg_temp.u('b3')),
  'nos cles peut-etre en cause (personne n''a recu depuis 30 jours) : rien n''est retire');
-- Quelqu'un d'autre a recu recemment : le refus est donc propre a l'abonnement, retire au dernier essai.
UPDATE public.push_sortants SET envoye_le = now() WHERE notification_id = pg_temp.u('c3');
SELECT public.push_consigner_refus((SELECT id FROM public.push_sortants WHERE notification_id = pg_temp.u('c4')),
  ARRAY[pg_temp.u('b3')], false);
SELECT pg_temp.vrai((SELECT retire_le IS NOT NULL FROM public.abonnements_push WHERE id = pg_temp.u('b3')),
  'dernier essai refuse, le service accepte les autres : l''abonnement est retire');
-- Avant le dernier essai : rien.
SELECT pg_temp.vrai(public.push_consigner_refus(NULL, ARRAY[pg_temp.u('b1')], false) = 0, 'sans ligne : rien');
-- Droits : fermee au client.
SELECT pg_temp.vrai(NOT has_function_privilege('authenticated', 'public.push_consigner_refus(uuid,uuid[],boolean)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.push_consigner_refus(uuid,uuid[],boolean)', 'EXECUTE'),
  'push_consigner_refus fermee a anon et authenticated');

ROLLBACK;
