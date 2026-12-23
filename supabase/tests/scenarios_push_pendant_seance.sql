-- Pendant une seance, une notification du telephone qui ne la concerne pas attend la sortie (directeur, 23/12/2026).
-- Migration 20261226215000. Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'PUSH SEANCE ROUGE : %', p_label; END IF;
  RAISE NOTICE 'PUSH SEANCE OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('c2310000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
-- Les evenements reserves par un passage du travailleur, pour cette personne.
CREATE FUNCTION pg_temp.passage() RETURNS text[] LANGUAGE sql AS $$
  SELECT coalesce(array_agg(x ->> 'evenement' ORDER BY x ->> 'evenement'), '{}')
    FROM jsonb_array_elements(public.push_reserver(100)) x $$;

-- Un compte et un appareil d'essai ; la file ne contient que ses lignes.
SET LOCAL session_replication_role = replica;
DELETE FROM public.push_sortants;
INSERT INTO auth.users (id, email) VALUES (pg_temp.u('1'), 'push-seance@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status)
VALUES (pg_temp.u('1'), 'RA-PUSH-SEANCE', 'teacher', 'Essai', 'Seance', 'active')
ON CONFLICT (id) DO UPDATE SET role = 'teacher', account_status = 'active';
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
VALUES (pg_temp.u('1'), 'https://fcm.googleapis.com/fcm/send/push-seance', repeat('A', 87), repeat('A', 22));
INSERT INTO public.salle_appareils (session_id, profile_id, appareil, libelle)
VALUES (pg_temp.u('9'), pg_temp.u('1'), pg_temp.u('8'), 'Essai');
INSERT INTO public.push_sortants (notification_id, destinataire, evenement, destination)
SELECT gen_random_uuid(), pg_temp.u('1'), e, '/enseignant/journee'
  FROM unnest(ARRAY['annonce_direction', 'message_recu', 'paiement_recu', 'remplacement_propose', 'seance_annulee',
                    'push_essai', 'signalement_eleve_recu', 'application_souci', 'litige_ouvert']) e;

SELECT pg_temp.vrai(private.est_en_salle(pg_temp.u('1')), 'la personne est en salle');
-- Les trois alertes ont une ligne et une categorie qui attendrait : sans l'exception, elles seraient retenues.
SELECT pg_temp.vrai((SELECT count(*) = 3 AND bool_and(categorie NOT IN ('classes', 'remplacements'))
                       FROM private.push_evenements
                      WHERE evenement IN ('signalement_eleve_recu', 'application_souci', 'litige_ouvert')),
  'signalement, panne et litige : connus, hors des classes et des remplacements');
SELECT pg_temp.vrai(pg_temp.passage() = ARRAY['application_souci', 'litige_ouvert', 'push_essai', 'remplacement_propose',
                                              'seance_annulee', 'signalement_eleve_recu'],
  'en salle : la seance, le remplacement, l''essai, le signalement, la panne et le litige partent tout de suite');
SELECT pg_temp.vrai((SELECT count(*) = 3 AND bool_and(tentatives = 0) FROM public.push_sortants
                      WHERE statut = 'en_attente'), 'annonce, message et paiement attendent, sans tentative perdue');
SELECT pg_temp.vrai(pg_temp.passage() = '{}', 'encore en salle : toujours rien');

-- Elle quitte la salle.
UPDATE public.salle_appareils SET cede_le = clock_timestamp() WHERE profile_id = pg_temp.u('1');
SELECT pg_temp.vrai(pg_temp.passage() = ARRAY['annonce_direction', 'message_recu', 'paiement_recu'],
  'a la sortie : ce qui attendait part');

-- L'appareil s'est tu sans dire au revoir : la ligne ne reste pas bloquee.
UPDATE public.salle_appareils SET cede_le = NULL, battement_le = now() - interval '1 hour'
 WHERE profile_id = pg_temp.u('1');
SELECT pg_temp.vrai(NOT private.est_en_salle(pg_temp.u('1')), 'un appareil muet ne retient rien');

SELECT pg_temp.vrai(NOT has_function_privilege('authenticated', 'private.est_en_salle(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.est_en_salle(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.push_reserver(integer)', 'EXECUTE'),
  'fonctions fermees aux clients');
ROLLBACK;
