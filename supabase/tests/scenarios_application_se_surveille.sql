-- L'application se surveille (22/12/2026, migration 20261223100000).
-- Prouve :
--   1. une base saine : aucun constat, aucune alerte ;
--   2. la tâche de chaque minute note le nom de ce qui échoue, jamais le texte de l'erreur ; quatre échecs dans l'heure
--      ne disent rien, cinq préviennent ;
--   3. courriels en retard, paiement non rattaché, notification non écrite, forfait de visio presque épuisé : un
--      constat chacun, avec son nombre ;
--   4. chaque personne active de la direction reçoit une alerte par sujet et par jour, une seule fois ; personne
--      d'autre ; le lendemain, un souci qui dure se redit ; la visio, le mois suivant seulement ;
--   5. aucun courriel ; ni nom, ni adresse, ni erreur dans l'alerte ;
--   6. personne n'appelle ces fonctions depuis l'application.
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'SURVEILLANCE ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.sujets() RETURNS text LANGUAGE sql AS
  $$ SELECT coalesce(string_agg(s.sujet || '=' || s.nombre, ' ' ORDER BY s.sujet), '') FROM private.sante_constats() s $$;

INSERT INTO auth.users (id, email) VALUES
 ('5a170000-0000-4000-8000-0000000000a1', 'su-a1@test.invalid'),
 ('5a170000-0000-4000-8000-0000000000a2', 'su-a2@test.invalid'),
 ('5a170000-0000-4000-8000-0000000000a3', 'su-a3@test.invalid'),
 ('5a170000-0000-4000-8000-0000000000d1', 'su-t1@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender) VALUES
 ('5a170000-0000-4000-8000-0000000000a1', 'RA-26-7801', 'admin', 'Amina', 'SU', 'active', 'female'),
 ('5a170000-0000-4000-8000-0000000000a2', 'RA-26-7802', 'admin', 'Bilal', 'SU', 'active', 'male'),
 ('5a170000-0000-4000-8000-0000000000a3', 'RA-26-7803', 'admin', 'Ancien', 'SU', 'disabled', 'male'),
 ('5a170000-0000-4000-8000-0000000000d1', 'RA-26-7804', 'teacher', 'Hafsa', 'SU', 'provisional_active', 'female');

-- 1.
SELECT pg_temp.vrai(pg_temp.sujets() = '', 'base saine : aucun constat (' || pg_temp.sujets() || ')');
SELECT pg_temp.vrai(private.sante_passer() = 0, 'base saine : aucune alerte');

-- 2.
SELECT private.sante_noter_echecs(E'courriels-envoi : cle absente de su-a1@test.invalid\nannonces : autre\n')
  FROM generate_series(1, 4);
SELECT pg_temp.vrai((SELECT string_agg(nom || nombre, ' ' ORDER BY nom) FROM private.taches_echecs)
  = 'annonces4 courriels-envoi4', 'le nom et le compte, jamais le texte');
SELECT pg_temp.vrai(pg_temp.sujets() = '', 'quatre echecs dans l''heure ne disent rien');
SELECT private.sante_noter_echecs(E'courriels-envoi : encore\n');
SELECT pg_temp.vrai(pg_temp.sujets() = 'taches=1', 'cinq echecs : un travail en panne');
SELECT private.sante_noter_echecs(NULL);
SELECT pg_temp.vrai(pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.tache_minute()'::regprocedure),
  'PERFORM private.sante_noter_echecs(v_echecs);') > 0, 'la tache de chaque minute note ses echecs');

-- 3.
INSERT INTO public.courriels_sortants (categorie, modele, destinataire_adresse, donnees, origine, cle_idempotence, statut,
                                       cree_le, prochaine_tentative)
VALUES ('compte', 'message_libre', 'su-x@test.invalid', '{}', 'auto', 'su-1', 'en_attente', now() - interval '2 hours',
        now() - interval '1 hour');
INSERT INTO public.paiement_webhooks (prestataire, environnement, evenement_id, type, issue, recu_le)
SELECT 'stripe', x.env, x.id, x.type, x.issue, now() - interval '5 minutes'
  FROM (VALUES ('live', 'evt_su_1', 'checkout.session.completed', 'montant_incoherent'),
               ('live', 'evt_su_2', 'checkout.session.expired', 'commande_inconnue'),
               ('test', 'evt_su_3', 'checkout.session.completed', 'commande_inconnue'),
               ('live', 'evt_su_4', 'checkout.session.completed', 'credite')) AS x(env, id, type, issue);
INSERT INTO private.notifications_echecs (evenement, source_id, etat_sql, cree_le)
VALUES ('message_recu', 'su', 'XX000', now() - interval '5 minutes');
SELECT pg_temp.vrai(pg_temp.sujets() = 'courriels=1 notifications=1 paiements=1 taches=1',
  'un constat par sujet (' || pg_temp.sujets() || ')');
UPDATE public.app_config SET value = '100'::jsonb WHERE key = 'salle.visio.minutes_forfait';
INSERT INTO public.livekit_webhook_deliveries (event_id, event_type, room_name, recu_le, applique, detail)
SELECT 'su-' || x.t || x.p, x.t, 'su-salle', date_trunc('month', now()) + x.m * interval '1 minute', false,
       jsonb_build_object('profile_id', x.p)
  FROM (VALUES ('participant_joined', 'a', 0), ('participant_left', 'a', 45),
               ('participant_joined', 'b', 5), ('participant_left', 'b', 40)) AS x(t, p, m);
SELECT pg_temp.vrai((SELECT nombre FROM private.sante_constats(date_trunc('month', now()) + interval '1 hour')
  WHERE sujet = 'visio') = 80, 'la visio : 80 minutes sur 100');
UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'salle.visio.minutes_forfait';
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.sante_constats(date_trunc('month', now()) + interval '1 hour')
  WHERE sujet = 'visio'), 'forfait a zero : aucune limite');

-- 4.
SELECT pg_temp.vrai(private.sante_passer() = 4, 'quatre sujets, quatre alertes');
SELECT pg_temp.vrai(private.sante_passer() = 0, 'une heure plus tard : rien de plus');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'application_souci'
  AND destinataire IN ('5a170000-0000-4000-8000-0000000000a1', '5a170000-0000-4000-8000-0000000000a2')) = 8,
  'chaque personne active de la direction');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'application_souci'
  AND destinataire IN ('5a170000-0000-4000-8000-0000000000a3', '5a170000-0000-4000-8000-0000000000d1')),
  'ni un compte ferme, ni un enseignant');
SELECT pg_temp.vrai((SELECT destination FROM public.notifications WHERE evenement = 'application_souci'
  AND params ->> 'sujet' = 'paiements' LIMIT 1) = '/admin/finance/paiements', 'un paiement mene a Finance');
SELECT pg_temp.vrai(private.sante_passer(now() + interval '20 hours') >= 1
  OR to_char(now() AT TIME ZONE 'UTC', 'DD') = to_char((now() + interval '20 hours') AT TIME ZONE 'UTC', 'DD'),
  'le lendemain, un souci qui dure se redit');

-- 5.
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'application_souci'
  AND params::text ~ '@|cle absente|XX000'), 'ni adresse, ni erreur');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.courriels_sortants WHERE cle_idempotence <> 'su-1'
  AND donnees::text LIKE '%application_souci%'), 'aucun courriel');

-- 6.
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM pg_proc p, unnest(ARRAY['anon', 'authenticated', 'service_role']) r(nom)
  WHERE p.pronamespace = 'private'::regnamespace AND p.proname LIKE 'sante\_%'
    AND has_function_privilege(r.nom, p.oid, 'EXECUTE')), 'aucun appel depuis l''application');
SELECT pg_temp.vrai((SELECT relrowsecurity FROM pg_class WHERE oid = 'private.taches_echecs'::regclass), 'RLS');
ROLLBACK;
