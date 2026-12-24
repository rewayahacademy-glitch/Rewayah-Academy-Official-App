-- PAIEMENT S1a (24/12/2026), migration 20261226390000 : un mois paye n'est plus payable.
--   1. la memoire du mois, a tous les prix ;             5. les offres : pas d'accumulation, solde qui couvre le mois ;
--   2. un seul paiement ouvert par foyer ;               6. le mois paye garde son prix ;
--   3. la commande relue a l'ouverture et a la reprise ; 7. le remboursement propose ;
--   4. le mois rendu, puis retabli ;                     8. le menage et les droits ;
--   9. un paiement differe refuse, en retard ou contredit ; 10. du et avance ensemble, plusieurs mois ;
--  11. les remboursements d'avant l'installation.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n) FROM generate_series(1,40) n;
CREATE FUNCTION pg_temp.paye(n int, p_mois date) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM public.engagements_prepaiement e WHERE e.profile_id = essai.eleve(n) AND e.annule_le IS NULL
                   AND p_mois >= e.mois_debut AND p_mois < (e.mois_debut + make_interval(months => e.nb_mois))::date) $$;
CREATE FUNCTION pg_temp.erreur(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'aucune'; EXCEPTION WHEN OTHERS THEN EXECUTE 'RESET ROLE'; RETURN SQLSTATE; END $$;
CREATE FUNCTION pg_temp.litige(c uuid, p_evt text, p_type text, p_statut text, p_montant bigint) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; x public.commandes_recharge;
BEGIN
  SELECT * INTO x FROM public.commandes_recharge WHERE id = c; EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe(p_evt, p_type, x.environnement, x.paiement_prestataire, p_montant, 'usd', 'du_'||x.id, p_statut);
  EXECUTE 'RESET ROLE'; RETURN v;
END $$;
CREATE FUNCTION pg_temp.echec(c uuid, p_montant bigint) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; x public.commandes_recharge;
BEGIN
  SELECT * INTO x FROM public.commandes_recharge WHERE id = c; EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_echec_stripe('evt_echec_'||c, 'refund.failed', x.environnement, 're_'||c, x.paiement_prestataire, p_montant, 'usd', 'failed', 'unknown');
  EXECUTE 'RESET ROLE'; RETURN v;
END $$;

-- ------------------------------------------------------------------
-- 1. La memoire : a tous les prix, un mois paye est note et n'est plus propose
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(1,1,'a_jour','ordinaire'), essai.creer_eleve(2,1,'a_jour','special_980'),
       essai.creer_eleve(3,1,'a_jour','special_500'), essai.creer_eleve(4,1,'a_jour','bourse_300');
SELECT essai.vrai(essai.offre(n) <> 'rien a payer', '1 : le mois suivant est propose, eleve '||n) FROM generate_series(1,4) n;
SELECT essai.regler(n,'cs_1_'||n) FROM generate_series(1,4) n;
SELECT essai.vrai(pg_temp.paye(n, essai.suivant()) AND essai.offre(n) = 'rien a payer' AND essai.debits(n) LIKE '1 debit%',
  '1 : paye, note, plus propose, eleve '||n) FROM generate_series(1,4) n;
SELECT essai.vrai(essai.facture_a_venir(n) = essai.solde(n), '1 : la facture du mois est la somme payee, eleve '||n)
  FROM generate_series(1,4) n;
SELECT essai.vrai(pg_temp.erreur(format($$INSERT INTO public.engagements_prepaiement
    (commande_id, profile_id, formule, mois_debut, nb_mois, total_mineur, devise, prix_mensuel_mineur)
    SELECT commande_id, profile_id, formule, mois_debut, nb_mois, total_mineur, devise, prix_mensuel_mineur
      FROM public.engagements_prepaiement WHERE profile_id = %L$$, essai.eleve(1))) IN ('23P01','23505'),
  '1 : le meme mois ne se note pas deux fois');

-- ------------------------------------------------------------------
-- 2. Un foyer, un paiement ouvert
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(5,1,'a_jour','ordinaire'), essai.creer_eleve(6,1,'doit','ordinaire');
CREATE TEMP TABLE o(n int, i int, c uuid, dit text);
DO $$ DECLARE a record; r1 uuid; r2 uuid; n int;
BEGIN
  FOREACH n IN ARRAY ARRAY[5,6] LOOP
    r1 := essai.recap(n, essai.choix(n)); r2 := essai.recap(n, essai.choix(n));
    SELECT * INTO a FROM essai.ouvrir(n, r1, 'cs_2_'||n||'a'); INSERT INTO o VALUES (n,1,a.c,a.dit);
    SELECT * INTO a FROM essai.ouvrir(n, r2, 'cs_2_'||n||'b'); INSERT INTO o VALUES (n,2,a.c,a.dit);
  END LOOP;
END $$;
SELECT essai.vrai((SELECT dit FROM o WHERE o.n = x AND i = 1) = 'formulaire ouvert'
  AND (SELECT dit FROM o WHERE o.n = x AND i = 2) = 'REFUS a la porte (23505)', '2 : un seul formulaire ouvert, foyer '||x)
  FROM unnest(ARRAY[5,6]) x;
-- La seconde commande nomme la premiere, que la fonction Edge ferme ; fermee, la seconde s'ouvre.
CREATE FUNCTION pg_temp.ouvertes(n int, p_c uuid) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; r public.commandes_recharge;
BEGIN
  SELECT * INTO r FROM public.commandes_recharge WHERE id = p_c;
  PERFORM essai.qui(essai.titulaire(n),'guardian',essai.foyer(n)); EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.recharge_payer(r.recapitulatif_id, r.cle); EXECUTE 'RESET ROLE'; RETURN v -> 'ouvertes';
END $$;
SELECT essai.vrai(pg_temp.ouvertes(5,(SELECT c FROM o WHERE n=5 AND i=2))
    = jsonb_build_array(jsonb_build_object('commandeId',(SELECT c FROM o WHERE n=5 AND i=1),'session','cs_2_5a')),
  '2 : l''autre paiement ouvert du foyer est nomme');
SELECT essai.vrai(essai.evenement((SELECT c FROM o WHERE n=5 AND i=1),'checkout.session.expired','cs_2_5a','fermeture-cs_2_5a') = 'perime'
  AND pg_temp.ouvertes(5,(SELECT c FROM o WHERE n=5 AND i=2)) = '[]'::jsonb, '2 : ferme, il n''est plus nomme');
SELECT essai.attacher(5,(SELECT c FROM o WHERE n=5 AND i=2),'cs_2_5b');
SELECT essai.vrai(essai.payer((SELECT c FROM o WHERE n=5 AND i=2),'cs_2_5b') = 'credite' AND essai.debits(5) LIKE '1 debit%',
  '2 : la commande suivante s''ouvre et se paie');

-- ------------------------------------------------------------------
-- 3. La commande est relue a l'ouverture et a la reprise
-- ------------------------------------------------------------------
SELECT essai.vrai(essai.payer((SELECT c FROM o WHERE n=6 AND i=1),'cs_2_6a') = 'credite', '3 : le mois du est paye');
SELECT essai.vrai(pg_temp.erreur(format('SELECT essai.attacher(6,%L,%L)',(SELECT c FROM o WHERE n=6 AND i=2),'cs_2_6b')) = '22023'
  AND (SELECT etat FROM public.commandes_recharge WHERE id = (SELECT c FROM o WHERE n=6 AND i=2)) = 'preparing',
  '3 : un mois paye entre-temps ne s''ouvre plus');
SELECT essai.creer_eleve(7,1,'a_jour','ordinaire'), essai.creer_eleve(8,1,'a_jour','ordinaire');
INSERT INTO o SELECT 7,1,(essai.ouvrir(7, essai.recap(7,essai.choix(7)),'cs_3_7')).c,NULL;
INSERT INTO o SELECT 8,1,(essai.ouvrir(8, essai.recap(8,essai.choix(8)),'cs_3_8')).c,NULL;
CREATE FUNCTION pg_temp.reprendre(p_n int, p_ancienne text, p_neuve text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v uuid := (SELECT c FROM o WHERE o.n = p_n AND i = 1);
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.recharge_remplacer_session(v,essai.titulaire(p_n),p_ancienne,p_neuve,'https://x/'||p_neuve,'live');
  EXECUTE 'RESET ROLE';
END $$;
SELECT essai.evenement((SELECT c FROM o WHERE n=7),'checkout.session.expired','cs_3_7');
SELECT pg_temp.reprendre(7,'cs_3_7','cs_3_7b');
SELECT essai.vrai((SELECT etat = 'awaiting_confirmation' AND motif IS NULL FROM public.commandes_recharge WHERE id=(SELECT c FROM o WHERE n=7))
  AND essai.payer((SELECT c FROM o WHERE n=7),'cs_3_7b') = 'credite', '3 : reprise apres l''avis d''expiration, le paiement est credite');
INSERT INTO public.bourses_eleves(profile_id,montant_mineur,devise,mois_debut,mois_fin,motif,accordee_par,nature)
VALUES (essai.eleve(8),500,'USD',essai.mois(),(essai.mois()+interval '11 months')::date,'essai','a0000000-0000-4000-8000-000000000001','prix_special');
SELECT essai.vrai(pg_temp.erreur($$SELECT pg_temp.reprendre(8,'cs_3_8','cs_3_8b')$$) = '22023',
  '3 : le prix a change, l''ancien montant ne se reprend pas');

-- ------------------------------------------------------------------
-- 4. Le mois rendu redevient payable ; l'argent revenu, il est de nouveau paye
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(9,1,'a_jour','ordinaire'), essai.creer_eleve(10,1,'a_jour','special_500'),
       essai.creer_eleve(11,1,'a_jour','ordinaire'), essai.creer_eleve(12,1,'a_jour','ordinaire');
CREATE TEMP TABLE p AS SELECT n, essai.regler(n,'cs_4_'||n) AS c, 0::bigint AS m FROM generate_series(9,12) n;
UPDATE p SET m = (SELECT total_mineur FROM public.commandes_recharge WHERE id = p.c);
SELECT essai.vrai(essai.rembourser(c, m, 'a'||n) = 'rembourse', '4 : rendu en entier, eleve '||n) FROM p WHERE n IN (9,10);
SELECT essai.vrai(NOT pg_temp.paye(n, essai.suivant())
  AND essai.offre(n) LIKE '1 mois ('||to_char(essai.suivant(),'YYYY-MM')||')%', '4 : payable de nouveau, eleve '||n)
  FROM p WHERE n IN (9,10);
SELECT essai.vrai(essai.rembourser(c, 1000, 'b'||n) = 'rembourse', '4 : rendu en partie') FROM p WHERE n = 11;
SELECT essai.vrai(pg_temp.paye(11, essai.suivant()), '4 : rendu en partie, le mois reste paye');
SELECT essai.vrai(pg_temp.echec(c, m) LIKE 'echec_%', '4 : remboursement refuse par la banque') FROM p WHERE n = 9;
SELECT essai.vrai(pg_temp.paye(n, essai.suivant()) AND essai.solde(n) = m AND essai.offre(n) = 'rien a payer',
  '4 : refuse par la banque, le mois est de nouveau paye') FROM p WHERE n = 9;
SELECT essai.vrai(pg_temp.litige(c,'evt_l1','charge.dispute.created','needs_response',m) = 'litige_ouvert', '4 : contestation') FROM p WHERE n = 12;
SELECT essai.vrai(NOT pg_temp.paye(12, essai.suivant()), '4 : contestation ouverte, le mois n''est plus paye');
SELECT essai.vrai(pg_temp.litige(c,'evt_l2','charge.dispute.closed','won',m) = 'litige_gagne', '4 : contestation gagnee') FROM p WHERE n = 12;
SELECT essai.vrai(pg_temp.paye(n, essai.suivant()) AND essai.solde(n) = m AND essai.offre(n) = 'rien a payer',
  '4 : contestation gagnee, le mois est de nouveau paye') FROM p WHERE n = 12;
SELECT essai.regler(10,'cs_4_10b');
SELECT essai.vrai(pg_temp.echec(c, m) LIKE 'echec_%', '4 : echec tardif') FROM p WHERE n = 10;
SELECT essai.vrai(essai.solde(n) = 2 * m AND essai.offre(n) = 'rien a payer'
  AND (SELECT count(*) = 1 FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(10) AND annule_le IS NULL),
  '4 : une seule memoire par mois, l''argent revenu reste au solde') FROM p WHERE n = 10;

-- ------------------------------------------------------------------
-- 5. Les offres
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(13,16) n;
SELECT essai.creer_eleve(17,1,'attente_classe','ordinaire');
CREATE FUNCTION pg_temp.credit(n int, p_montant bigint) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.wallet_entries(wallet_id,amount_minor,currency,reference_type,beneficiaire_id,confirme_par_prestataire_le)
  SELECT (private.fac_portefeuille(essai.foyer(n),'USD')).id, p_montant,'USD','credit',essai.eleve(n),now() $$;
SELECT pg_temp.credit(13, essai.facture_a_venir(13)), pg_temp.credit(14, essai.facture_a_venir(14) - 1000);
SELECT essai.vrai(essai.offre(13) = 'rien a payer', '5 : le solde couvre le mois, rien a payer');
SELECT essai.vrai(essai.offre(14) LIKE '1 mois%', '5 : le solde ne couvre pas tout, le mois reste payable');
SELECT pg_temp.credit(14, 1000);
SELECT essai.vrai(essai.offre(14) = 'rien a payer', '5 : couvert au centime, rien a payer');
-- Le premier mois sans date (classe sans enseignant) : paye, il attend au solde et n'est pas repropose.
SELECT essai.vrai(essai.offre(17) LIKE '1 mois (mois non fige)%', '5 : premier mois propose');
SELECT essai.regler(17,'cs_5_17');
SELECT essai.vrai(essai.offre(17) = 'rien a payer', '5 : premier mois paye, plus propose');
-- Le reglage borne le total paye d'avance, facture emise comprise.
UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'paiement.mois_max';
SELECT essai.vrai((SELECT max(nb_mois) = 3 FROM private.rch_options(essai.eleve(15))), '5 : reglage 3, trois mois au plus');
SELECT essai.regler(15,'cs_5_15');
SELECT essai.vrai((SELECT max(nb_mois) = 2 FROM private.rch_options(essai.eleve(15))), '5 : un mois paye, il en reste deux');
SELECT private.fac_emettre_facture(essai.eleve(16),essai.suivant(),NULL);
SELECT essai.vrai((SELECT max(nb_mois) = 2 AND min(nb_mois) = 0 FROM private.rch_options(essai.eleve(16))),
  '5 : facture du mois suivant emise et due, comptee une fois');
SELECT essai.regler(16,'cs_5_16');
SELECT essai.vrai((SELECT max(nb_mois) = 2 AND min(nb_mois) = 1 FROM private.rch_options(essai.eleve(16))), '5 : cette facture payee, il en reste deux');
UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'paiement.mois_max';
SELECT essai.vrai(essai.offre(15) = 'rien a payer' AND essai.offre(16) = 'rien a payer', '5 : reglage 1, un mois d''avance paye, rien de plus');

-- ------------------------------------------------------------------
-- 6. Un mois paye garde son prix
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(18,1,'a_jour','special_500'), essai.creer_eleve(19,1,'a_jour','special_500'), essai.creer_eleve(20,1,'a_jour','special_500');
SELECT essai.regler(n,'cs_6_'||n) FROM generate_series(18,20) n;
UPDATE public.bourses_eleves SET montant_mineur = 2000 WHERE profile_id = essai.eleve(18);
UPDATE public.bourses_eleves SET retiree_le = now(), retiree_par = 'a0000000-0000-4000-8000-000000000001' WHERE profile_id = essai.eleve(19);
UPDATE public.bourses_eleves SET montant_mineur = 200 WHERE profile_id = essai.eleve(20);
SELECT essai.vrai(essai.facture_a_venir(18) = 500 AND essai.facture_a_venir(19) = 500, '6 : prix releve ou retire, le mois paye garde son prix');
SELECT essai.vrai(essai.facture_a_venir(20) = 200, '6 : prix baisse, la baisse profite a la famille');
SELECT essai.vrai((SELECT sum((l->'montant'->>'mineur')::bigint) = 500 AND bool_or(l->>'nature' = 'remise_prepaiement')
    FROM jsonb_array_elements(private.fac_mensualite(essai.eleve(18),essai.suivant(),private.fac_politique_au(essai.suivant()),0,false)->'lignes') l),
  '6 : les lignes de la facture font le total');

-- ------------------------------------------------------------------
-- 7. Le remboursement propose
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(21,1,'a_jour','special_500');
CREATE TEMP TABLE q AS SELECT essai.regler(21,'cs_7_21') AS c;
SELECT essai.vrai(essai.rendu(c,21) LIKE '5.00%', '7 : paiement recent, propose en entier') FROM q;
-- Le meme, quarante jours apres et sans mois note.
UPDATE public.engagements_prepaiement SET profile_id = essai.eleve(20), mois_debut = DATE '2020-01-01' WHERE commande_id = (SELECT c FROM q);
UPDATE public.commandes_recharge SET confirme_le = confirme_le - interval '40 days', cree_le = cree_le - interval '40 days' WHERE id = (SELECT c FROM q);
SELECT essai.vrai(essai.rendu(c,21) = '5.00 (garantie)', '7 : encore au solde, il se propose en entier') FROM q;
SELECT private.fac_emettre_facture(essai.eleve(21),essai.suivant(),NULL);
SELECT private.fac_financer_profil(essai.eleve(21));
SELECT essai.vrai(essai.solde(21) = 0 AND essai.rendu(c,21) = '5.00 (prepaiement)', '7 : il paie un mois pas commence : rendu (S2a)') FROM q;
SET LOCAL session_replication_role = replica;  -- le temps passe : le mois facture devient le mois en cours
UPDATE public.factures_mensuelles SET mois = (mois - interval '1 month')::date WHERE profile_id = essai.eleve(21) AND mois = essai.mois();
UPDATE public.factures_mensuelles SET mois = essai.mois() WHERE profile_id = essai.eleve(21) AND mois = essai.suivant();
SET LOCAL session_replication_role = origin;
SELECT essai.vrai(essai.solde(21) = 0 AND essai.rendu(c,21) = '0.00 (hors_delai)', '7 : il a servi a un mois commence, les regles ordinaires s''appliquent') FROM q;

-- ------------------------------------------------------------------
-- 8. Le menage et les droits
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(22,1,'a_jour','ordinaire');
INSERT INTO o SELECT 22,1,(essai.ouvrir(22, essai.recap(22,essai.choix(22)),'cs_8_22')).c,NULL;
UPDATE public.commandes_recharge SET cree_le = clock_timestamp() - interval '50 minutes' WHERE id = (SELECT c FROM o WHERE n=22);
SELECT private.recharge_clore_abandonnees();
SELECT essai.vrai((SELECT etat FROM public.commandes_recharge WHERE id=(SELECT c FROM o WHERE n=22)) = 'awaiting_confirmation',
  '8 : formulaire ouvert a l''instant, la commande reste ouverte');
UPDATE public.commandes_recharge SET session_ouverte_le = clock_timestamp() - interval '40 minutes' WHERE id = (SELECT c FROM o WHERE n=22);
SELECT private.recharge_clore_abandonnees();
SELECT essai.vrai((SELECT etat FROM public.commandes_recharge WHERE id=(SELECT c FROM o WHERE n=22)) = 'stale',
  '8 : formulaire ouvert depuis 40 minutes, la commande se ferme');
SELECT essai.vrai(NOT has_function_privilege(r, f, 'EXECUTE'), '8 : '||f||' fermee a '||r)
  FROM unnest(ARRAY['anon','authenticated','service_role']) r,
       unnest(ARRAY['private.rch_accorder_mois_rendus(uuid)','private.rch_commande_payable(uuid)',
                    'private.rch_mois_avance_pris(date,jsonb)','private.rch_solde_libre(uuid)']) f;

-- ------------------------------------------------------------------
-- 9. Un paiement differe que la banque refuse
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(23,24) n;
INSERT INTO o SELECT n,1,(essai.ouvrir(n, essai.recap(n,essai.choix(n)),'cs_9_'||n)).c,NULL FROM generate_series(23,24) n;
CREATE FUNCTION pg_temp.etat(p_n int) RETURNS text LANGUAGE sql AS $$
  SELECT etat||coalesce(':'||motif,'') FROM public.commandes_recharge WHERE id = (SELECT c FROM o WHERE n = p_n AND i = 1) $$;
CREATE FUNCTION pg_temp.neuve(p_n int) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.ouvertes(p_n, essai.commande(p_n, essai.recap(p_n, essai.choix(p_n)))) $$;
UPDATE public.commandes_recharge SET session_ouverte_le = clock_timestamp() - interval '40 minutes', cree_le = clock_timestamp() - interval '40 minutes'
 WHERE id IN (SELECT c FROM o WHERE n IN (23,24));
SELECT private.recharge_clore_abandonnees();
SELECT essai.vrai(pg_temp.etat(23) = 'stale:session_expiree' AND jsonb_array_length(pg_temp.neuve(23)) = 1,
  '9 : le menage passe, la banque n''a pas repondu : ce paiement compte encore');
SELECT essai.vrai(essai.evenement((SELECT c FROM o WHERE n=23),'checkout.session.async_payment_failed','cs_9_23') = 'echec'
  AND pg_temp.etat(23) = 'failed:paiement_refuse' AND pg_temp.neuve(23) = '[]'::jsonb,
  '9 : la banque refuse apres le menage : dit refuse, le foyer peut payer autrement');
SELECT essai.vrai(essai.evenement((SELECT c FROM o WHERE n=23),'checkout.session.async_payment_succeeded','cs_9_23') = 'credite'
  AND pg_temp.paye(23, essai.suivant()) AND essai.debits(23) = '1 debit(s), 55.00 $', '9 : un succes apres le refus se credite');
SELECT essai.vrai(essai.evenement((SELECT c FROM o WHERE n=23),'checkout.session.async_payment_failed','cs_9_23','evt_refus_tardif') = 'etat_completed'
  AND essai.debits(23) = '1 debit(s), 55.00 $', '9 : un refus en retard ne defait pas un paiement credite');
-- Un refus recu avant ce lot sur une commande perimee : l'etat n'a pas bouge, l'avis suffit a liberer le foyer.
SELECT essai.evenement((SELECT c FROM o WHERE n=24),'checkout.session.async_payment_failed','cs_9_24');
UPDATE public.commandes_recharge SET etat = 'stale', motif = 'session_expiree' WHERE id = (SELECT c FROM o WHERE n=24);
SELECT essai.vrai(pg_temp.neuve(24) = '[]'::jsonb, '9 : un refus deja recu ne bloque plus');

-- ------------------------------------------------------------------
-- 10. Un mois du et une avance dans le meme paiement ; plusieurs mois d'avance
-- ------------------------------------------------------------------
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'paiement.mois_max';
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(25,28) n;
SELECT essai.creer_eleve(29,1,'a_jour','ordinaire');
CREATE FUNCTION pg_temp.payer_nb(p_n int, p_nb int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record;
BEGIN
  SELECT * INTO a FROM essai.ouvrir(p_n, essai.recap(p_n, essai.choix(p_n,1,p_nb)), 'cs_10_'||p_n);
  PERFORM essai.payer(a.c, 'cs_10_'||p_n); INSERT INTO p VALUES (p_n, a.c, (SELECT total_mineur FROM public.commandes_recharge WHERE id = a.c));
END $$;
SELECT pg_temp.payer_nb(n, 1) FROM generate_series(25,28) n;
SELECT essai.vrai(m = 11000 AND pg_temp.paye(n, essai.suivant()) AND essai.solde(n) = 5500, '10 : le du et l''avance payes ensemble, eleve '||n)
  FROM p WHERE n BETWEEN 25 AND 28;
CREATE FUNCTION pg_temp.du(p_n int) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(to_char(mois,'YYYY-MM')||' '||statut, ', ' ORDER BY mois) FROM public.factures_mensuelles
   WHERE profile_id = essai.eleve(p_n) AND total_mineur > 0 AND statut <> 'annulee' $$;
-- L'avance rendue : le mois du reste paye, le mois suivant est de nouveau propose.
SELECT essai.vrai(essai.rembourser(c, 5500, '10a') = 'rembourse', '10 : l''avis est lu, eleve 25') FROM p WHERE n = 25;
SELECT essai.vrai(NOT pg_temp.paye(25, essai.suivant()) AND essai.solde(25) = 0
  AND pg_temp.du(25) = to_char(essai.mois(),'YYYY-MM')||' financee'
  AND essai.offre(25) LIKE '1 mois ('||to_char(essai.suivant(),'YYYY-MM')||') = 55.00%', '10 : l''avance rendue redevient payable, elle seule') FROM p WHERE n = 25;
-- La banque refuse ce remboursement : l'avance est de nouveau payee.
SELECT essai.vrai(pg_temp.echec(c, 5500) LIKE 'echec_%', '10 : l''avis est lu, eleve 25') FROM p WHERE n = 25;
SELECT essai.vrai(pg_temp.paye(25, essai.suivant()) AND essai.solde(25) = 5500, '10 : rendu refuse par la banque') FROM p WHERE n = 25;
-- Rendue en partie : le mois reste paye, sa facture demandera la difference.
SELECT essai.vrai(essai.rembourser(c, 2000, '10b') = 'rembourse', '10 : l''avis est lu, eleve 26') FROM p WHERE n = 26;
SELECT essai.vrai(pg_temp.paye(26, essai.suivant()) AND essai.solde(26) = 3500, '10 : rendue en partie') FROM p WHERE n = 26;
SELECT private.fac_emettre_facture(essai.eleve(26), essai.suivant(), NULL);
SELECT essai.vrai(private.rch_dette(essai.eleve(26)) ->> 'totalMineur' = '2000', '10 : il manque exactement ce qui a ete rendu');
SELECT essai.vrai(essai.rembourser(c, 5500, '10c') = 'rembourse', '10 : l''avis est lu, eleve 26') FROM p WHERE n = 26;
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(26) AND annule_le IS NULL)
  AND private.rch_dette(essai.eleve(26)) ->> 'totalMineur' = '5500', '10 : puis le reste de l''avance') FROM p WHERE n = 26;
-- Plus que l'avance : elle sort d'abord, puis la facture du mois du se rouvre ; les deux mois redeviennent a payer.
SELECT essai.vrai(essai.rembourser(c, 8000, '10d') = 'rembourse', '10 : l''avis est lu, eleve 27') FROM p WHERE n = 27;
SELECT essai.vrai(NOT pg_temp.paye(27, essai.suivant())
  AND pg_temp.du(27) = to_char(essai.mois(),'YYYY-MM')||' a_financer' AND private.rch_dette(essai.eleve(27)) ->> 'totalMineur' = '2500',
  '10 : l''avance et une part du mois du rendues') FROM p WHERE n = 27;
SELECT essai.vrai(essai.rembourser(c, m, '10e') = 'rembourse', '10 : l''avis est lu, eleve 28') FROM p WHERE n = 28;
SELECT essai.vrai(NOT pg_temp.paye(28, essai.suivant())
  AND private.rch_dette(essai.eleve(28)) ->> 'totalMineur' = '5500', '10 : tout rendu, tout redevient a payer') FROM p WHERE n = 28;
-- Deux mois d'avance, un seul rendu : le plus lointain redevient payable, le premier garde son prix.
SELECT pg_temp.payer_nb(29, 2);
SELECT essai.vrai(essai.rembourser(c, 5500, '10f') = 'rembourse', '10 : l''avis est lu, eleve 29') FROM p WHERE n = 29;
SELECT essai.vrai(pg_temp.paye(29, essai.suivant())
  AND NOT pg_temp.paye(29, (essai.suivant() + interval '1 month')::date)
  AND essai.offre(29) LIKE '1 mois ('||to_char(essai.suivant() + interval '1 month','YYYY-MM')||') = 55.00%'
  AND essai.rendu(c,29) LIKE '55.00%' AND essai.facture_a_venir(29) = 5500, '10 : un mois sur deux rendu') FROM p WHERE n = 29;
UPDATE public.commandes_recharge SET confirme_le = confirme_le - interval '40 days', cree_le = cree_le - interval '40 days' WHERE id = (SELECT c FROM p WHERE n = 29);
SELECT essai.vrai(essai.rendu(c,29) LIKE '55.00%', '10 : apres le delai, le mois encore a venir reste proposable en entier') FROM p WHERE n = 29;
SELECT essai.vrai(pg_temp.echec(c, 5500) LIKE 'echec_%', '10 : l''avis est lu, eleve 29') FROM p WHERE n = 29;
SELECT essai.vrai(pg_temp.paye(29, (essai.suivant() + interval '1 month')::date)
  AND (SELECT nb_mois = 2 AND total_mineur = 11000 AND formule = 'avance' FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(29)),
  '10 : rendu refuse par la banque, les deux mois sont de nouveau payes') FROM p WHERE n = 29;
UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'paiement.mois_max';

-- ------------------------------------------------------------------
-- 11. Un mois rendu avant l'installation : la migration le marque a la date du remboursement
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(30,1,'a_jour','ordinaire');
INSERT INTO p SELECT 30, essai.regler(30,'cs_11_30'), 5500;
SELECT essai.rembourser(c, m, '11a') FROM p WHERE n = 30;
UPDATE public.remboursements_paiement SET cree_le = cree_le - interval '3 days' WHERE commande_id = (SELECT c FROM p WHERE n = 30);
UPDATE public.engagements_prepaiement SET annule_le = NULL WHERE profile_id = essai.eleve(30);
SELECT private.rch_accorder_mois_rendus(c) FROM p WHERE n = 30;
SELECT essai.vrai((SELECT e.annule_le = r.cree_le FROM public.engagements_prepaiement e JOIN public.remboursements_paiement r ON r.commande_id = e.commande_id
    WHERE e.profile_id = essai.eleve(30)) AND essai.offre(30) LIKE '1 mois ('||to_char(essai.suivant(),'YYYY-MM')||')%',
  '11 : marque a la date du remboursement, de nouveau payable');
\o
SELECT 'S1a MOIS PAYE : scenarios verts' AS resultat;
ROLLBACK;
