-- PAIEMENT S2a (24/12/2026) : la bonne somme a rendre. Foyers fictifs, transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
\ir _paiement_fixtures.sql

-- Une seance suivie dans le mois en cours (l'heure exacte ne prouve rien) ; rend l'identifiant.
CREATE FUNCTION essai.suivie(n int, k int, p_no int, p_mois date DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid; v_d timestamptz := coalesce(p_mois, essai.mois()) + interval '36 hours' + make_interval(hours => 2 * p_no);
BEGIN
  EXECUTE 'SET LOCAL session_replication_role = replica';  -- ni horaire, ni paie : seulement le fait d'avoir suivi
  INSERT INTO public.sessions(teacher_id, started_at, ended_at) VALUES (essai.prof(n,k), v_d, v_d + interval '1 hour') RETURNING id INTO v;
  INSERT INTO public.session_participants(session_id, profile_id, role, entered_at) VALUES (v, essai.eleve(n,k), 'student', v_d);
  EXECUTE 'SET LOCAL session_replication_role = origin';
  RETURN v;
END $$;
CREATE FUNCTION essai.vieillir(c uuid, p_jours int) RETURNS void LANGUAGE sql AS $$
  UPDATE public.commandes_recharge SET confirme_le = confirme_le - make_interval(days => p_jours), cree_le = cree_le - make_interval(days => p_jours) WHERE id = c $$;
CREATE FUNCTION essai.montant(c uuid, n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$
  SELECT (private.fn115c_montant_propose(c, essai.eleve(n,k)) ->> 'montant_mineur')::bigint $$;
CREATE FUNCTION essai.paye(c uuid, n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$
  SELECT montant_mineur FROM public.commandes_recharge_allocations WHERE commande_id = c AND profile_id = essai.eleve(n,k) $$;
CREATE TEMP TABLE q(cle text PRIMARY KEY, c uuid);
GRANT SELECT ON q TO PUBLIC;
CREATE FUNCTION essai.c(p text) RETURNS uuid LANGUAGE sql AS $$ SELECT c FROM q WHERE cle = p $$;
SELECT essai.creer_foyer(n) FROM generate_series(1,15) n;

-- ------------------------------------------------------------------
-- 1. Une seance suivie : le prix paye du mois divise par 13, arrondi pour la famille
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(1,1,'doit','ordinaire'), essai.creer_eleve(2,1,'doit','special_500'), essai.creer_eleve(3,1,'doit','offert');
-- Le mois en cours est facture en entier (l'eleve est entre le mois d'avant).
INSERT INTO q SELECT 'ordinaire', essai.regler(1,'cs_s2a_1');
INSERT INTO q SELECT 'special', essai.regler(2,'cs_s2a_2');
SELECT essai.vrai(essai.paye(essai.c('ordinaire'),1) = 5500 AND essai.paye(essai.c('special'),2) = 500, '1 : fixture : 55 $ et 5 $ payes');
SELECT essai.vrai(essai.montant(essai.c('ordinaire'),1) = 5500, '1 : aucune seance suivie : tout');
SELECT essai.suivie(1,1,i), essai.suivie(2,1,i) FROM generate_series(1,2) i;
SELECT essai.vrai(essai.montant(essai.c('ordinaire'),1) = 5500 - 2 * 423, '1 : deux seances a 55 / 13 = 4,23 $, arrondi pour la famille');
SELECT essai.vrai(essai.montant(essai.c('special'),2) = 500 - 2 * 38, '1 : prix special 5 $ : deux seances a 0,38 $, jamais au tarif public');
SELECT essai.vrai((SELECT p.seances_par_mois = 13 FROM private.fac_politique_au(essai.mois()) p), '1 : le diviseur est le reglage de la politique');
SELECT essai.suivie(1,1,i) FROM generate_series(3,14) i;
SELECT essai.vrai(essai.montant(essai.c('ordinaire'),1) = 0, '1 : quatorze seances suivies : zero, jamais moins');
SELECT essai.vrai(private.fac_prix_seance_a_retirer(essai.eleve(3), essai.mois(), private.fac_politique_au(essai.mois())) = 0,
  '1 : une seance d''un mois offert ne retire rien');

-- ------------------------------------------------------------------
-- 2. Apres le delai : l'argent pas encore utilise et le mois a venir
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(4,1,'doit','ordinaire');
INSERT INTO q SELECT 'utilise', essai.regler(4,'cs_s2a_4');
SELECT essai.vieillir(essai.c('utilise'), 40);
SELECT essai.vrai(essai.rendu(essai.c('utilise'),4) = '0.00 (hors_delai)', '2 : le mois commence est du');
INSERT INTO q SELECT 'avenir', essai.regler(4,'cs_s2a_4b');
SELECT essai.vrai(essai.montant(essai.c('avenir'),4) = 5500 AND essai.montant(essai.c('utilise'),4) = 0,
  '2 : le mois a venir paye se rend en entier, et lui seul');
SELECT private.fac_emettre_facture(essai.eleve(4),essai.suivant(),NULL);
SELECT private.fac_financer_profil(essai.eleve(4));
SELECT essai.vrai(essai.solde(4) = 0 AND essai.montant(essai.c('avenir'),4) = 5500, '2 : le meme, deja facture');
-- De l'argent en trop, sans mois a payer : il appartient au dernier paiement.
SELECT essai.creer_eleve(5,1,'a_jour','ordinaire');
INSERT INTO q SELECT 'ancien', essai.regler(5,'cs_s2a_5');
SELECT essai.vieillir(essai.c('ancien'), 60);
UPDATE public.engagements_prepaiement SET annule_le = now() WHERE commande_id = essai.c('ancien');
UPDATE public.commandes_recharge_allocations SET mois_debut = NULL, nb_mois = NULL WHERE commande_id = essai.c('ancien');
SELECT essai.vrai(essai.rendu(essai.c('ancien'),5) = '55.00 (prepaiement)', '2 : 55 $ au solde, aucun mois a payer : proposes');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id)
SELECT w.id, 5500, 'USD', 'debit', essai.eleve(5) FROM public.wallets w WHERE w.household_id = essai.foyer(5);
INSERT INTO q SELECT 'recent', essai.regler(5,'cs_s2a_5b');
UPDATE public.engagements_prepaiement SET annule_le = now() WHERE commande_id = essai.c('recent');
UPDATE public.commandes_recharge_allocations SET mois_debut = NULL, nb_mois = NULL WHERE commande_id = essai.c('recent');
SELECT essai.vieillir(essai.c('recent'), 30);
SELECT essai.vrai(essai.montant(essai.c('recent'),5) = 5500 AND essai.montant(essai.c('ancien'),5) = 0,
  '2 : 55 $ restent, un mois a servi : le dernier seul les propose');
SELECT essai.qui('a0000000-0000-4000-8000-000000000001','admin');
SET LOCAL ROLE authenticated;
SELECT public.remboursement_confirmer(essai.c('recent'), essai.eleve(5), 5500, gen_random_uuid());
RESET ROLE;
SELECT essai.vrai(essai.montant(essai.c('recent'),5) = 0 AND essai.montant(essai.c('ancien'),5) = 0,
  '2 : une demande en cours : le meme argent ne se propose nulle part une seconde fois');

-- ------------------------------------------------------------------
-- 3. Un paiement note a la main compte
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(6,1,'doit','ordinaire');
SELECT essai.qui('a0000000-0000-4000-8000-000000000001','admin');
SET LOCAL ROLE authenticated;
SELECT public.enregistrer_paiement(essai.eleve(6), 5500, 'USD', 'essai', gen_random_uuid());
RESET ROLE;
SELECT essai.suivie(6,1,i) FROM generate_series(1,3) i;
INSERT INTO q SELECT 'apres_main', essai.regler(6,'cs_s2a_6');
UPDATE public.paiements_saisis SET saisi_le = saisi_le - interval '1 day' WHERE profile_id = essai.eleve(6);
SELECT essai.vrai(essai.montant(essai.c('apres_main'),6) = 5500, '3 : les seances couvertes par le paiement note a la main ne se retirent pas du suivant');
UPDATE public.paiements_saisis SET saisi_le = now() - interval '40 days' WHERE profile_id = essai.eleve(6);
SELECT essai.vrai(private.fn115c_montant_propose(essai.c('apres_main'), essai.eleve(6)) ->> 'regle' <> 'delai', '3 : le delai court depuis le premier paiement, meme note a la main');

-- ------------------------------------------------------------------
-- 4. Ce qui est revenu redevient remboursable, et un nouveau remboursement s'ecrit
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(7,1,'doit','ordinaire');
INSERT INTO q SELECT 'echec', essai.regler(7,'cs_s2a_7');
SELECT essai.vrai(essai.rembourser(essai.c('echec'), 5500, 'e7a') = 'rembourse', '4 : rendu');
SELECT essai.vrai(essai.montant(essai.c('echec'),7) = 0, '4 : rendu, plus rien a rendre');
SET LOCAL ROLE service_role;
SELECT public.remboursement_echec_stripe('evt_s2a_f7','refund.failed','live','re_7a','pi_cs_s2a_7',5500,'usd','failed','expired_or_canceled_card');
RESET ROLE;
SELECT essai.vrai(essai.montant(essai.c('echec'),7) = 5500 AND essai.solde(7) = 0 AND private.fac_reste_remboursable(essai.c('echec')) = 5500, '4 : refuse par la banque : de nouveau remboursable');
SELECT essai.vrai(essai.rembourser(essai.c('echec'), 5500, 'e7b') = 'rembourse', '4 : le nouveau remboursement s''ecrit');
SELECT essai.vrai(essai.montant(essai.c('echec'),7) = 0 AND private.fac_reste_remboursable(essai.c('echec')) = 0
  AND (SELECT sum(private.bf1_montant_signe(reference_type,amount_minor)) = 0 FROM public.wallet_entries WHERE beneficiaire_id = essai.eleve(7) AND reference_type IN ('credit','refund')),
  '4 : paye une fois, rendu une fois : zero');
SELECT essai.vrai(essai.rembourser(essai.c('echec'), 5500, 'e7c') = 'deja_rembourse', '4 : jamais deux fois');
-- L'avis dit la somme vraiment rendue ; quand rien n'est rendu, personne ne recoit d'avis.
CREATE TEMP TABLE avis_avant AS SELECT count(*) AS nb FROM public.notifications WHERE evenement = 'remboursement_effectue';
SELECT essai.vrai(essai.rembourser(essai.c('echec'), 6000, 'e7d') = 'rembourse_plafonne' AND (SELECT count(*) = (SELECT nb FROM avis_avant) FROM public.notifications WHERE evenement = 'remboursement_effectue'), '4 : rien de rendu, aucun avis');
-- Le premier paiement, rendu puis refuse par la banque, couvre de nouveau les seances suivies : le second se rend en entier.
SELECT essai.creer_eleve(15,1,'doit','ordinaire');
INSERT INTO q SELECT 'premier', essai.regler(15,'cs_s2a_15a');
INSERT INTO q SELECT 'second', essai.regler(15,'cs_s2a_15b');
UPDATE public.commandes_recharge SET confirme_le = confirme_le - interval '1 day' WHERE id = essai.c('premier');
SELECT essai.suivie(15,1,1);
SELECT essai.vrai(essai.montant(essai.c('second'),15) = 5500, '4 : la seance se retire du premier paiement');
SELECT essai.vrai(essai.rembourser(essai.c('premier'), 5500, 'e15a') = 'rembourse', '4 : le premier est rendu');
SET LOCAL ROLE service_role;
SELECT public.remboursement_echec_stripe('evt_s2a_f15','refund.failed','live','re_15a','pi_cs_s2a_15a',5500,'usd','failed','expired_or_canceled_card');
RESET ROLE;
SELECT essai.vrai(essai.montant(essai.c('second'),15) = 5500, '4 : refuse par la banque, le premier couvre de nouveau la seance : ' || essai.montant(essai.c('second'),15));
-- Deux enfants payes ensemble, une part rendue, refusee par la banque, puis refaite.
SELECT essai.creer_eleve(14,k,'doit','ordinaire') FROM generate_series(1,2) k;
INSERT INTO q SELECT 'echec2', c FROM essai.ouvrir(14, essai.recap(14, essai.choix(14,1) || essai.choix(14,2)), 'cs_s2a_14');
SELECT essai.payer(essai.c('echec2'), 'cs_s2a_14');
SELECT essai.vrai(essai.rembourser(essai.c('echec2'), 2000, 'e14a') = 'rembourse', '4 : une part rendue');
SET LOCAL ROLE service_role;
SELECT public.remboursement_echec_stripe('evt_s2a_f14','refund.failed','live','re_14a','pi_cs_s2a_14',2000,'usd','failed','expired_or_canceled_card');
RESET ROLE;
SELECT essai.vrai(essai.rembourser(essai.c('echec2'), 2000, 'e14b') = 'rembourse', '4 : une part refusee puis refaite s''ecrit');
SELECT essai.vrai((SELECT sum(private.fac_rendu_net(entry_id)) = 2000 FROM public.commandes_recharge_allocations WHERE commande_id = essai.c('echec2')), '4 : rendue une fois');

SELECT essai.creer_eleve(8,1,'doit','ordinaire');
INSERT INTO q SELECT 'litige', essai.regler(8,'cs_s2a_8');
SET LOCAL ROLE service_role;
SELECT public.remboursement_evenement_stripe('evt_s2a_d8','charge.dispute.created','live','pi_cs_s2a_8',5500,'usd','dp_s2a_8','needs_response');
SELECT public.remboursement_evenement_stripe('evt_s2a_d8b','charge.dispute.closed','live','pi_cs_s2a_8',5500,'usd','dp_s2a_8','won',0);
RESET ROLE;
SELECT essai.vrai(essai.montant(essai.c('litige'),8) = 5500, '4 : contestation gagnee : de nouveau remboursable');
SELECT essai.vrai(essai.rembourser(essai.c('litige'), 5500, 'e8') = 'rembourse', '4 : et le remboursement s''ecrit');
SELECT essai.vrai(essai.montant(essai.c('litige'),8) = 0, '4 : plus rien a rendre ensuite');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'remboursement_effectue' AND coalesce((params->>'montant_mineur')::bigint,0) = 0),
  '4 : aucun avis ne dit « 0 $ rendu »');

-- ------------------------------------------------------------------
-- 5. Stripe repond avant l'application : le bon eleve
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(9,1,'doit','ordinaire'), essai.creer_eleve(9,2,'doit','ordinaire');
CREATE TEMP TABLE o AS SELECT * FROM essai.ouvrir(9, essai.recap(9, essai.choix(9,1) || essai.choix(9,2)), 'cs_s2a_9');
SELECT essai.payer(c,'cs_s2a_9') FROM o;
INSERT INTO q SELECT 'deux', c FROM o;
SELECT set_config('essai.m', essai.montant(essai.c('deux'),9,2)::text, true);
SELECT essai.qui('a0000000-0000-4000-8000-000000000001','admin');
SET LOCAL ROLE authenticated;
SELECT set_config('essai.d', public.remboursement_confirmer(essai.c('deux'), essai.eleve(9,2), current_setting('essai.m')::bigint, gen_random_uuid())::text, true);
RESET ROLE;
SET LOCAL ROLE service_role;
SELECT essai.vrai(public.remboursement_reconnaitre_stripe('re_9', gen_random_uuid(), 'pi_cs_s2a_9', current_setting('essai.m')::bigint, 'live') IS NULL, '5 : demande inconnue : pas crue');
SELECT essai.vrai(public.remboursement_reconnaitre_stripe('re_9', current_setting('essai.d')::uuid, 'pi_autre', current_setting('essai.m')::bigint, 'live') IS NULL, '5 : autre paiement : pas crue');
SELECT essai.vrai(public.remboursement_reconnaitre_stripe('re_9', current_setting('essai.d')::uuid, 'pi_cs_s2a_9', current_setting('essai.m')::bigint - 1, 'live') IS NULL, '5 : autre montant : pas crue');
SELECT essai.vrai(public.remboursement_reconnaitre_stripe('re_9', current_setting('essai.d')::uuid, 'pi_cs_s2a_9', current_setting('essai.m')::bigint, 'test') IS NULL, '5 : autre environnement : pas crue');
SELECT essai.vrai(public.remboursement_reconnaitre_stripe('re_9', current_setting('essai.d')::uuid, 'pi_cs_s2a_9', current_setting('essai.m')::bigint, 'live') = essai.eleve(9,2), '5 : la bonne : le bon eleve');
SELECT essai.vrai(public.remboursement_reconnaitre_stripe('re_9', current_setting('essai.d')::uuid, 'pi_cs_s2a_9', current_setting('essai.m')::bigint, 'live') = essai.eleve(9,2), '5 : redemande : la meme reponse');
SELECT public.remboursement_evenement_stripe('evt_s2a_9','charge.refunded','live','pi_cs_s2a_9',current_setting('essai.m')::bigint,'usd',p_profil := essai.eleve(9,2));
SELECT public.remboursement_solder_stripe('re_9');
SELECT essai.vrai(public.remboursement_resultat_stripe(current_setting('essai.d')::uuid, 're_9', NULL) = 'remboursee', '5 : l''application note ensuite le meme identifiant, sans rien defaire');
RESET ROLE;
SELECT essai.vrai(essai.montant(essai.c('deux'),9,1) = essai.paye(essai.c('deux'),9,1) AND essai.montant(essai.c('deux'),9,2) = 0, '5 : seul le bon eleve est debite');
SELECT essai.vrai(NOT has_function_privilege('authenticated','public.remboursement_reconnaitre_stripe(text,uuid,text,bigint,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.remboursement_reconnaitre_stripe(text,uuid,text,bigint,text)','EXECUTE'), '5 : reserve au serveur');

-- ------------------------------------------------------------------
-- 6. Ce qui etait en base avant ce lot
-- ------------------------------------------------------------------
-- Rendu en entier, mais sa ligne d'avance n'a jamais ete annulee : elle ne prend pas l'argent du paiement suivant.
SELECT essai.creer_eleve(10,1,'a_jour','ordinaire');
INSERT INTO q SELECT 'rendu', essai.regler(10,'cs_s2a_10');
SELECT essai.vieillir(essai.c('rendu'), 60);
SELECT essai.rembourser(essai.c('rendu'), 5500, 'r10');
UPDATE public.engagements_prepaiement SET annule_le = now() WHERE profile_id = essai.eleve(10);
INSERT INTO q SELECT 'repaye', essai.regler(10,'cs_s2a_10b');
SELECT essai.vieillir(essai.c('repaye'), 30);
UPDATE public.engagements_prepaiement SET annule_le = now() WHERE commande_id = essai.c('repaye');
UPDATE public.engagements_prepaiement SET annule_le = NULL WHERE commande_id = essai.c('rendu');
SELECT private.rch_accorder_mois_rendus(essai.c('rendu'));  -- ce que l'installation de S1a fait de ces paiements
SELECT essai.vrai(essai.montant(essai.c('repaye'),10) = 5500 AND essai.montant(essai.c('rendu'),10) = 0,
  '6 : l''avance deja rendue ne compte plus : ' || essai.rendu(essai.c('repaye'),10));
SELECT private.fac_emettre_facture(essai.eleve(10),essai.suivant(),NULL);
SELECT private.fac_financer_profil(essai.eleve(10));
SELECT essai.vrai(essai.solde(10) = 0 AND essai.montant(essai.c('repaye'),10) = 5500, '6 : le meme, le mois a venir deja facture : ' || essai.rendu(essai.c('repaye'),10));

-- Un prix special paye sans ligne d'avance : le mois commence n'est jamais dans la somme, l'argent ne se propose qu'une fois.
SELECT essai.creer_eleve(11,1,'doit','special_500');
INSERT INTO q SELECT 'commence', essai.regler(11,'cs_s2a_11');
UPDATE public.commandes_recharge_allocations SET mois_debut = essai.mois(), nb_mois = 1, dette_mineur = 0 WHERE commande_id = essai.c('commence');
SELECT essai.vieillir(essai.c('commence'), 40);
SELECT essai.vrai(essai.montant(essai.c('commence'),11) = 0, '6 : prix special, mois commence : rien apres 14 jours');
INSERT INTO q SELECT 'a_suivre', essai.regler(11,'cs_s2a_11b');
SELECT essai.vieillir(essai.c('a_suivre'), 20);
UPDATE public.engagements_prepaiement SET annule_le = now() WHERE profile_id = essai.eleve(11);
SELECT essai.vrai(essai.montant(essai.c('commence'),11) = 0 AND essai.montant(essai.c('a_suivre'),11) = 500,
  '6 : le mois commence 0, le mois a venir 5 $ : ' || essai.rendu(essai.c('commence'),11) || ' / ' || essai.rendu(essai.c('a_suivre'),11));

-- Un paiement pour un mois du et un mois d'avance (reglage a deux mois) : l'avance seule se propose, puis plus rien.
UPDATE public.app_config SET value = to_jsonb(2) WHERE key = 'paiement.mois_max';
SELECT essai.creer_eleve(12,1,'doit','ordinaire');
CREATE TEMP TABLE o2 AS SELECT * FROM essai.ouvrir(12, essai.recap(12, essai.choix(12,1,1)), 'cs_s2a_12');
SELECT essai.payer(c,'cs_s2a_12') FROM o2;
INSERT INTO q SELECT 'mixte', c FROM o2;
SELECT essai.vieillir(essai.c('mixte'), 30);
SELECT essai.vrai(essai.paye(essai.c('mixte'),12) = 11000 AND essai.montant(essai.c('mixte'),12) = 5500, '6 : du et avance : 55 $');
SELECT private.fac_emettre_facture(essai.eleve(12),essai.suivant(),NULL);
SELECT private.fac_financer_profil(essai.eleve(12));
SELECT essai.rembourser(essai.c('mixte'), 5500, 'r12');
SELECT essai.vrai((SELECT statut = 'financee' FROM public.factures_mensuelles WHERE profile_id = essai.eleve(12) AND mois = essai.mois())
  AND (SELECT statut = 'a_financer' FROM public.factures_mensuelles WHERE profile_id = essai.eleve(12) AND mois = essai.suivant() AND statut <> 'annulee')
  AND essai.montant(essai.c('mixte'),12) = 0, '6 : l''avance rendue : le mois a venir redevient a payer, le mois commence reste paye : ' || essai.argent(12));

-- Le meme cas, l'avance rendue avant que le mois suivant soit facture : ce mois se propose de nouveau, une fois.
SELECT essai.creer_eleve(13,1,'doit','ordinaire');
CREATE TEMP TABLE o3 AS SELECT * FROM essai.ouvrir(13, essai.recap(13, essai.choix(13,1,1)), 'cs_s2a_13');
SELECT essai.payer(c,'cs_s2a_13') FROM o3;
SELECT essai.rembourser(c, 5500, 'r13') FROM o3;
SELECT essai.vrai(essai.offre(13) LIKE '1 mois ('||to_char(essai.suivant(),'YYYY-MM')||') = 55.00%' AND essai.solde(13) = 0, '6 : avance rendue avant la facture : ' || essai.offre(13) || essai.argent(13));

-- Pourquoi une somme se rend en entier : une place payee d'avance, ou de l'argent qui ne paie aucun mois.
SELECT essai.vrai(private.fn115c_montant_propose(essai.c('repaye'),essai.eleve(10)) @> '{"regle":"garantie","pour_une_demande":false}'
               OR private.fn115c_montant_propose(essai.c('repaye'),essai.eleve(10)) @> '{"regle":"prepaiement"}', '6 : argent sans mois : ' || private.fn115c_montant_propose(essai.c('repaye'),essai.eleve(10))::text);

\o
SELECT 'S2A somme a rendre : scenarios verts' AS resultat;
ROLLBACK;
