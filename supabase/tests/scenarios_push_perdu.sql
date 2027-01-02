-- PUSH-PERDU (02/01/2027), migration 20261226402800 : le serveur dit quand le dernier appareil a ete perdu.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(1);
CREATE FUNCTION pg_temp.appareil(p text, p_retire interval, p_motif text) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.abonnements_push(profile_id, endpoint, p256dh, auth, retire_le, motif_retrait)
  VALUES (essai.titulaire(1), 'https://fcm.googleapis.com/fcm/send/'||p, repeat('A',87), repeat('A',22), now()-p_retire, p_motif) $$;
CREATE FUNCTION pg_temp.perdu() RETURNS jsonb LANGUAGE sql AS $$ SELECT public.push_mes_reglages(NULL)->'perduLe' $$;
SELECT essai.qui(essai.titulaire(1),'guardian',essai.foyer(1));
SELECT essai.vrai(pg_temp.perdu()='null'::jsonb, 'aucun appareil : rien de perdu');
SELECT pg_temp.appareil('a', interval '2 days', 'personne');
SELECT essai.vrai(pg_temp.perdu()='null'::jsonb, 'coupe par la personne : rien de perdu');
SELECT pg_temp.appareil('b', interval '1 day', 'expire');
SELECT essai.vrai(jsonb_typeof(pg_temp.perdu())='string', 'retire par le service : perdu, avec sa date');
SELECT pg_temp.appareil('c', interval '1 hour', 'personne');
SELECT essai.vrai(pg_temp.perdu()='null'::jsonb, 'coupe ensuite par la personne : son choix tient');
SELECT pg_temp.appareil('d', interval '1 minute', 'expire'), pg_temp.appareil('e', NULL, NULL);
SELECT essai.vrai(pg_temp.perdu()='null'::jsonb, 'un autre appareil recoit : rien de perdu');
\o
SELECT 'PUSH PERDU : scenarios verts' AS resultat;
ROLLBACK;
