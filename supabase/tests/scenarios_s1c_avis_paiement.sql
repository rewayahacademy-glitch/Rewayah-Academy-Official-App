-- PAIEMENT S1c (25/12/2026), migration 20261226390205 : l'avis « Votre paiement n'a pas abouti ».
--   1. somme encaissee differente : rien a la famille (notification, push, courriel), la direction est prevenue une fois ;
--   2. paiement refuse par la banque : la famille et la direction sont prevenues, comme avant ;
--   3. autre devise : comme en 1 ;   4. un avis recu deux fois n'ecrit rien de plus.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(1,3) n;
-- Un telephone abonne pour chaque adulte et pour la direction : sans appareil, aucun push n'est mis en file.
INSERT INTO public.abonnements_push(profile_id, endpoint, p256dh, auth)
SELECT q, 'https://fcm.googleapis.com/fcm/send/essai-'||q, repeat('A',87), repeat('A',22)
  FROM (SELECT essai.titulaire(n) q FROM generate_series(1,3) n UNION ALL SELECT essai.second(n) FROM generate_series(1,3) n
        UNION ALL SELECT 'a0000000-0000-4000-8000-000000000001') x;
-- Cet avis ne part pas par courriel aujourd'hui : l'essai ouvre l'interrupteur pour prouver aussi ce canal.
INSERT INTO private.notification_courriel(evenement, portee, courriel) VALUES ('paiement_echoue','*',true)
ON CONFLICT (evenement, portee) DO UPDATE SET courriel = true;
CREATE TEMP TABLE c(n int, id uuid);
INSERT INTO c SELECT n, (essai.ouvrir(n, essai.recap(n, essai.choix(n)), 'cs_a_'||n)).c FROM generate_series(1,3) n;
GRANT SELECT ON c TO service_role;
CREATE FUNCTION pg_temp.famille(p int) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.n = p
   WHERE x.evenement='paiement_echoue' AND x.params->>'portee'='foyer' $$;
CREATE FUNCTION pg_temp.direction(p int) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.n = p
   -- Depuis 20261226390230, un paiement encaisse pour une autre somme l'alerte par « application_souci ».
   WHERE x.evenement IN ('paiement_echoue','application_souci') AND x.destinataire='a0000000-0000-4000-8000-000000000001' $$;
CREATE FUNCTION pg_temp.pushes(p int) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.push_sortants f WHERE f.evenement='paiement_echoue' AND f.destinataire IN (essai.titulaire(p),essai.second(p),essai.eleve(p)) $$;
CREATE FUNCTION pg_temp.courriels(p int) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants m WHERE m.modele='paiement_echoue' AND m.destinataire_profil IN (essai.titulaire(p),essai.second(p),essai.eleve(p)) $$;
CREATE FUNCTION pg_temp.motif(p int) RETURNS text LANGUAGE sql AS $$
  SELECT o.etat||':'||o.motif FROM public.commandes_recharge o JOIN c ON c.id=o.id AND c.n=p $$;

SELECT essai.vrai((SELECT count(*) FROM c WHERE id IS NOT NULL)=3, 'fixture : trois formulaires ouverts');

-- 1. Stripe encaisse une autre somme
SELECT essai.vrai(essai.evenement(id,'checkout.session.completed','cs_a_1','evt_a_1',100)='montant_incoherent'
  AND pg_temp.motif(1)='failed:montant_incoherent', '1 : la somme est vue comme differente') FROM c WHERE n=1;
SELECT essai.vrai(pg_temp.famille(1)=0, '1 : la famille ne lit pas que le paiement n''a pas abouti');
SELECT essai.vrai(pg_temp.pushes(1)=0 AND pg_temp.courriels(1)=0, '1 : ni push ni courriel');
SELECT essai.vrai(pg_temp.direction(1)=1, '1 : la direction est prevenue');

-- 2. La banque refuse le paiement
SELECT essai.vrai(essai.evenement(id,'checkout.session.async_payment_failed','cs_a_2') IS NOT NULL
  AND pg_temp.motif(2)='failed:paiement_refuse', '2 : le paiement est refuse') FROM c WHERE n=2;
SELECT essai.vrai(pg_temp.famille(2)=2, '2 : les deux parents sont prevenus, une fois chacun');
SELECT essai.vrai(pg_temp.pushes(2)=2 AND pg_temp.courriels(2)=2, '2 : chacun par push, et par courriel si l''interrupteur est ouvert');
SELECT essai.vrai(pg_temp.direction(2)=1, '2 : la direction aussi');

-- 3. La bonne somme, mais dans une autre devise
SET LOCAL ROLE service_role;
SELECT public.recharge_evenement_stripe('evt_a_3','checkout.session.completed','live',id,'cs_a_3','pi_cs_a_3','paid',5500,'eur') FROM c WHERE n=3;
RESET ROLE;
SELECT essai.vrai(pg_temp.motif(3)='failed:montant_incoherent' AND pg_temp.famille(3)=0 AND pg_temp.direction(3)=1,
  '3 : autre devise, la direction seule');

-- 4. Les memes evenements une seconde fois
SELECT essai.vrai(essai.evenement(id,'checkout.session.completed','cs_a_1','evt_a_1',100)='doublon', '4 : doublon') FROM c WHERE n=1;
SELECT essai.vrai(essai.evenement(id,'checkout.session.async_payment_succeeded','cs_a_1','evt_a_1b',100)='etat_failed', '4 : second avis') FROM c WHERE n=1;
SELECT essai.vrai(pg_temp.famille(1)=0 AND pg_temp.direction(1)=1, '4 : rien de plus');
\o
SELECT 'S1C AVIS PAIEMENT : scenarios verts' AS resultat;
ROLLBACK;
