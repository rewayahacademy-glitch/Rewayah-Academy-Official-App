-- PAIEMENT A VERIFIER (25/12/2026), migration 20261226390230 : les avis, l'alerte de chaque jour, le dossier.
--   1. la famille : ne pas payer une seconde fois ; la direction et la comptabilite : une alerte vers le dossier ;
--   2. refuse, puis encaisse une autre somme : tout le monde est prevenu ;   3. une alerte par paiement et par jour ;
--   4. la fin : rendu, compte, motif, compte et rendu ;   5. un paiement d'essai ;   6. sans enfant ;   7. le dossier.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(1,6) n;
SELECT essai.creer_eleve(1,2,'doit','ordinaire');
INSERT INTO auth.users(id,email) VALUES ('ac000000-0000-4000-8000-000000000001','cpt@test.invalid');
INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender)
VALUES ('ac000000-0000-4000-8000-000000000001','ES-CPT-0001','accountant','Compta','ES','active','female');
INSERT INTO public.abonnements_push(profile_id, endpoint, p256dh, auth)
SELECT q, 'https://fcm.googleapis.com/fcm/send/essai-'||q, repeat('A',87), repeat('A',22)
  FROM (SELECT essai.titulaire(n) q FROM generate_series(1,6) n UNION ALL SELECT 'a0000000-0000-4000-8000-000000000001') x;
CREATE TEMP TABLE c(n int PRIMARY KEY, id uuid);
INSERT INTO c SELECT n, (essai.ouvrir(n, essai.recap(n, essai.choix(n)), 'cs_w_'||n)).c FROM generate_series(1,6) n;
SELECT essai.vrai((SELECT count(*) FROM c JOIN public.commandes_recharge o ON o.id=c.id AND o.etat='awaiting_confirmation')=6, 'fixture : six formulaires');
CREATE FUNCTION pg_temp.encaisser(p int) RETURNS text LANGUAGE sql AS $$
  SELECT essai.evenement(id,'checkout.session.completed','cs_w_'||p,'evt_w_'||p,100) FROM c WHERE n=p $$;
CREATE FUNCTION pg_temp.famille(p int, p_portee text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.n = p
   WHERE x.evenement=CASE p_portee WHEN 'verifie' THEN 'paiement_verifie' ELSE 'paiement_a_verifier' END AND x.destinataire IN (essai.titulaire(p),essai.second(p)) $$;
CREATE FUNCTION pg_temp.alertes(p int, p_sujet text DEFAULT 'paiement_a_verifier', p_qui uuid DEFAULT 'a0000000-0000-4000-8000-000000000001')
RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.n = p
   WHERE x.evenement='application_souci' AND x.params->>'sujet'=p_sujet AND x.destinataire=p_qui $$;
CREATE FUNCTION pg_temp.clore(p int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin'); EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM public.paiement_a_verifier_clore((SELECT id FROM c WHERE n=p),'verifie avec la famille'); EXECUTE 'RESET ROLE';
END $$;
GRANT SELECT ON c TO authenticated, service_role;

-- 1. Une autre somme encaissee
SELECT pg_temp.encaisser(1);
SELECT essai.vrai(pg_temp.famille(1,'a_verifier') = 2, '1 : les deux parents, une fois chacun');
SELECT essai.vrai(count(*) = 0, '1 : jamais « votre paiement n''a pas abouti »') FROM public.notifications WHERE evenement='paiement_echoue';
SELECT essai.vrai(bool_and(NOT x.params ?| ARRAY['montant_mineur','prenom','nom'] AND x.destination = '/tuteur/foyer/recharge'),
  '1 : ni nom ni montant') FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND n=1 WHERE x.evenement='paiement_a_verifier';
SELECT essai.vrai((SELECT count(*) FROM public.push_sortants WHERE evenement='paiement_a_verifier' AND destinataire=essai.titulaire(1))=1
  AND (SELECT count(*) FROM public.courriels_sortants WHERE modele='paiement_a_verifier' AND destinataire_profil IN (essai.titulaire(1),essai.second(1)))=2,
  '1 : par push et par courriel');
SELECT essai.vrai(pg_temp.alertes(1) = 1 AND pg_temp.alertes(1,'paiement_a_verifier','ac000000-0000-4000-8000-000000000001') = 1,
  '1 : la direction et la comptabilite, une fois');
SELECT essai.vrai(count(*) = 1 AND bool_and(x.destination = '/admin/eleves/'||essai.eleve(1) AND NOT x.params ?| ARRAY['montant_mineur','prenom','nom']),
  '1 : l''alerte mene au dossier de l''enfant, sans nom ni montant') FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND n=1
  WHERE x.evenement='application_souci' AND x.destinataire='a0000000-0000-4000-8000-000000000001';
SELECT essai.vrai((SELECT count(*) FROM public.push_sortants WHERE evenement='application_souci' AND destinataire='a0000000-0000-4000-8000-000000000001')=1, '1 : l''alerte part aussi sur le telephone');
-- Le meme avis de Stripe, deux fois, puis un second avis
SELECT essai.vrai(pg_temp.encaisser(1) = 'doublon', '1 : doublon');
SELECT essai.evenement(id,'checkout.session.async_payment_succeeded','cs_w_1','evt_w_1b',100) FROM c WHERE n=1;
SELECT essai.vrai(pg_temp.famille(1,'a_verifier') = 2 AND pg_temp.alertes(1) = 1, '1 : rien de plus');

-- 2. Refuse par la banque, puis encaisse pour une autre somme (« failed » reste « failed »)
SELECT essai.evenement(id,'checkout.session.async_payment_failed','cs_w_2') FROM c WHERE n=2;
SELECT essai.vrai((SELECT count(*) FROM public.notifications WHERE evenement='paiement_echoue' AND params->>'commande_id'=c.id::text) = 4, '2 : le refus est dit, comme avant') FROM c WHERE n=2;
SELECT essai.vrai(pg_temp.encaisser(2) = 'montant_incoherent', '2 : puis encaisse');
SELECT essai.vrai(pg_temp.famille(2,'a_verifier') = 2 AND pg_temp.alertes(2) = 1, '2 : la famille et la direction sont prevenues');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement='paiement_echoue' AND params->>'commande_id'=c.id::text AND geste_fait_le IS NULL),
  '2 : « n''a pas abouti » n''est plus a traiter') FROM c WHERE n=2;

-- 3. Une alerte par paiement et par jour
CREATE FUNCTION pg_temp.passe(p_jour int, p_heure text) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v bigint := pg_temp.alertes(1);
BEGIN
  PERFORM private.sante_passer(((current_date + p_jour)::text||' '||p_heure||'+00')::timestamptz);
  RETURN pg_temp.alertes(1) - v;
END $$;
SELECT essai.vrai(pg_temp.passe(2,'10:00') = 1, '3 : deux jours apres, une alerte');
SELECT essai.vrai(pg_temp.passe(2,'11:00') = 0, '3 : pas deux le meme jour');
SELECT essai.vrai(pg_temp.passe(3,'00:30') = 0, '3 : pas une de plus dans la nuit');
SELECT essai.vrai(pg_temp.passe(3,'10:00') = 1, '3 : le lendemain, une');
SELECT essai.vrai(pg_temp.alertes(2) = 3, '3 : l''autre paiement a les siennes');
-- Le compteur general ne redit pas ces paiements ; il garde les avis sans dossier.
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM private.sante_constats(clock_timestamp() + interval '1 minute') WHERE sujet = 'paiements'), '3 : pas compte deux fois');
INSERT INTO public.paiement_webhooks (prestataire, environnement, evenement_id, type, issue)
VALUES ('stripe','live','evt_sans_dossier','checkout.session.completed','montant_incoherent');
SELECT essai.vrai((SELECT nombre FROM private.sante_constats(clock_timestamp() + interval '1 minute') WHERE sujet = 'paiements') = 1, '3 : un avis sans dossier compte toujours');

-- 4. La fin
SELECT essai.vrai(essai.rembourser(id, 100, 'w1') = 'rembourse', '4 : rendu') FROM c WHERE n=1;
SELECT essai.vrai(pg_temp.famille(1,'verifie') = 0 AND (SELECT count(*) FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND n=1
  WHERE x.evenement='remboursement_effectue' AND x.params->>'portee'='foyer') = 2, '4 : rendu, la famille lit le remboursement, rien d''autre');
SELECT essai.vrai(pg_temp.passe(5,'10:00') = 0, '4 : plus d''alerte');
SELECT pg_temp.clore(2);
SELECT essai.vrai(pg_temp.famille(2,'verifie') = 2, '4 : clos par la direction, la famille le sait');
SELECT pg_temp.clore(2);
SELECT essai.vrai(pg_temp.famille(2,'verifie') = 2, '4 : une seule fois');
SELECT pg_temp.encaisser(3);
SELECT essai.qui('a0000000-0000-4000-8000-000000000001','admin');
SELECT public.enregistrer_paiement(essai.eleve(3),100,'USD',(SELECT reference FROM public.commandes_recharge o JOIN c ON c.id=o.id AND n=3),gen_random_uuid());
SELECT essai.vrai(pg_temp.famille(3,'verifie') = 2 AND pg_temp.alertes(3,'paiement_rendu_et_compte') = 0, '4 : compte, la famille le sait');
SELECT essai.rembourser(id, 100, 'w3') FROM c WHERE n=3;
SELECT essai.vrai(pg_temp.alertes(3,'paiement_rendu_et_compte') = 1, '4 : compte et rendu, la direction est prevenue');
SELECT pg_temp.clore(3), private.pav_alerter(now() + interval '9 days');
SELECT essai.vrai(pg_temp.alertes(3,'paiement_rendu_et_compte') = 1 AND pg_temp.famille(3,'verifie') = 2, '4 : regle, plus rien');
-- Un remboursement refuse : le cas revient, l'alerte aussi
SET LOCAL ROLE service_role;
SELECT public.remboursement_echec_stripe('evt_re_w1','refund.failed','live','re_w1','pi_cs_w_1',100,'usd','failed','unknown');
RESET ROLE;
SELECT essai.vrai(pg_temp.passe(12,'10:00') = 1, '4 : remboursement refuse, l''alerte reprend');

-- 5. Un paiement d'essai n'alerte personne a la direction
UPDATE public.commandes_recharge SET environnement = 'test' FROM c WHERE c.id = commandes_recharge.id AND n = 4;
SET LOCAL ROLE service_role;
SELECT public.recharge_evenement_stripe('evt_w_4','checkout.session.completed','test',id,'cs_w_4','pi_w_4','paid',100,'usd') FROM c WHERE n=4;
RESET ROLE;
SELECT essai.vrai(EXISTS (SELECT 1 FROM public.paiements_a_verifier JOIN c ON c.id=commande_id AND n=4) AND pg_temp.alertes(4) = 0, '5 : essai');

-- 6. Un paiement sans enfant (des frais seulement) : l'alerte mene au dossier de la famille
SET LOCAL session_replication_role = replica;
UPDATE public.commandes_recharge_allocations SET commande_id = (SELECT id FROM c WHERE n=6) , rang = 9 WHERE commande_id = (SELECT id FROM c WHERE n=5);
SET LOCAL session_replication_role = origin;
SELECT pg_temp.encaisser(5);
SELECT essai.vrai((SELECT x.destination FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND n=5
  WHERE x.evenement='application_souci' AND x.destinataire='a0000000-0000-4000-8000-000000000001') = '/admin/familles/'||essai.foyer(5), '6 : dossier de la famille');
SELECT essai.vrai(pg_temp.famille(5,'a_verifier') = 1, '6 : la personne qui a paye est prevenue');

-- 7. Le dossier de l'enfant
CREATE FUNCTION pg_temp.dossier(p int, k int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin'); EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.fiche_eleve_direction(essai.eleve(p,k)) #> '{paiement,a_verifier}'; EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
SELECT essai.vrai(pg_temp.dossier(1,2) = '[]', '7 : rien chez le frere hors du paiement');
SELECT essai.vrai(jsonb_array_length(d) = 1 AND d->0->>'recu_mineur' = '100' AND d->0->>'reste_mineur' = '100' AND d->0->>'demande_mineur' = '5500'
  AND d->0->>'clos_le' IS NULL AND d->0->>'reference' LIKE 'RWY-%', '7 : ouvert : demande, recu, reste') FROM pg_temp.dossier(1,1) d;
SELECT essai.vrai(d->0->>'clos_comment' = 'motif' AND d->0->>'clos_motif' = 'verifie avec la famille' AND d->0->>'clos_par' = 'Direction ES'
  AND d->0->>'clos_le' IS NOT NULL, '7 : clos : qui, quand, pourquoi') FROM pg_temp.dossier(2,1) d;
SELECT essai.vrai(jsonb_array_length(pg_temp.dossier(5,1)) = 1, '7 : le paiement sans enfant se lit dans le dossier de la famille');
SELECT essai.vrai((SELECT count(*) FROM private.notifications_echecs) = 0, 'aucun avis perdu');
\o
SELECT 'PAIEMENT A VERIFIER, AVIS : scenarios verts' AS resultat;
ROLLBACK;
