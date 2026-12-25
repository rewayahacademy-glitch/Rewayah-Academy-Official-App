-- PAIEMENT A VERIFIER (25/12/2026), migrations 20261226390220 a 390237 : ce qu'on dit est vrai, et rien ne se coupe sans rappel.
--   1. compte en partie : l'avis dit ce qui reste et jusqu'a quand, un vrai rappel part, puis seulement la coupure ;
--   2. clos par motif ;   3. a jour ;   4. contestation : compte puis conteste, gagnee ;   5. contestee sans etre comptee, puis
--   perdue ;   6. gagnee sans avoir ete comptee ;   7. compte puis rendu : une alerte par remboursement ;   8. essai ;
--   9. deux fois la meme somme ;   10. page de resultat, listes, garantie.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
INSERT INTO public.app_config(key, value) VALUES ('paiement.delai_jours', '4') ON CONFLICT (key) DO UPDATE SET value = '4';
CREATE TEMP TABLE c(n int PRIMARY KEY, id uuid, reference text, du bigint);
GRANT SELECT ON c TO authenticated, service_role;
-- Une commande, puis Stripe encaisse p_somme au lieu de la somme demandee. Une relance d'avant existe deja.
CREATE FUNCTION pg_temp.verifier(p int, p_somme bigint, p_env text DEFAULT 'live', p_devise text DEFAULT 'usd') RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record; v text;
BEGIN
  PERFORM essai.creer_foyer(p), essai.creer_eleve(p,1,'doit','ordinaire');
  SET LOCAL session_replication_role = replica;
  UPDATE public.factures_mensuelles SET emise_le = now() - interval '21 days' WHERE profile_id = essai.eleve(p);
  SET LOCAL session_replication_role = origin;
  SELECT * INTO a FROM essai.ouvrir(p, essai.recap(p, essai.choix(p)), 'cs_v_'||p);
  PERFORM essai.vrai(a.dit = 'formulaire ouvert', 'fixture : formulaire ouvert, foyer '||p||' : '||a.dit);
  UPDATE public.commandes_recharge SET environnement = p_env WHERE id = a.c;
  INSERT INTO c SELECT p, id, reference, private.fac_reste_a_payer(essai.eleve(p)) FROM public.commandes_recharge WHERE id = a.c;
  INSERT INTO public.relances_paiement (facture_id, profile_id, action, jours_avant, jour, cree_le)
  SELECT id, profile_id, 'relance', 0, mois, now() - interval '20 days' FROM public.factures_mensuelles
   WHERE profile_id = essai.eleve(p) AND mois = essai.mois() ON CONFLICT DO NOTHING;
  UPDATE public.relances_paiement SET cree_le = now() - interval '20 days', jour = essai.mois() WHERE profile_id = essai.eleve(p) AND action = 'relance';
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.recharge_evenement_stripe('evt_v_'||p,'checkout.session.completed',p_env,a.c,'cs_v_'||p,'pi_cs_v_'||p,'paid',p_somme,p_devise);
  EXECUTE 'RESET ROLE';
  PERFORM essai.vrai(v = 'montant_incoherent', 'fixture : encaisse autrement, foyer '||p||' : '||v);
END $$;
CREATE FUNCTION pg_temp.saisir(p int, p_somme bigint, p_ref text DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM public.enregistrer_paiement(essai.eleve(p),p_somme,'USD',coalesce(p_ref,(SELECT reference FROM c WHERE n=p)),gen_random_uuid());
  EXECUTE 'RESET ROLE'; RETURN 'ok';
EXCEPTION WHEN OTHERS THEN EXECUTE 'RESET ROLE'; RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.clore(p int, p_motif text DEFAULT 'regle autrement') RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM public.paiement_a_verifier_clore((SELECT id FROM c WHERE n=p), p_motif);
  EXECUTE 'RESET ROLE'; RETURN 'clos';
EXCEPTION WHEN OTHERS THEN EXECUTE 'RESET ROLE'; RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.stripe(p int, p_type text, p_evt text, p_somme bigint, p_statut text DEFAULT NULL, p_env text DEFAULT 'live', p_devise text DEFAULT 'usd')
RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe(p_evt,'charge.'||p_type,p_env,'pi_cs_v_'||p,p_somme,p_devise,
    CASE WHEN p_type <> 'refunded' THEN 'dp_'||p END,p_statut,CASE WHEN p_type = 'dispute.closed' THEN 1500 END);
  EXECUTE 'RESET ROLE'; RETURN v;
END $$;
CREATE FUNCTION pg_temp.dossier(p int, k int DEFAULT 1) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin'); EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.fiche_eleve_direction(essai.eleve(p,k)) #> '{paiement,a_verifier,0}'; EXECUTE 'RESET ROLE'; RETURN v;
END $$;
CREATE FUNCTION pg_temp.suivi(p int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui(essai.titulaire(p),'guardian',essai.foyer(p)); EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.recharge_suivre((SELECT id FROM c WHERE n=p)); EXECUTE 'RESET ROLE'; RETURN v;
END $$;
CREATE FUNCTION pg_temp.avis(p int, p_evt text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications WHERE destinataire = essai.titulaire(p) AND evenement = p_evt $$;
CREATE FUNCTION pg_temp.dernier(p int, p_evt text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT params FROM public.notifications WHERE destinataire = essai.titulaire(p) AND evenement = p_evt ORDER BY id DESC LIMIT 1 $$;
CREATE FUNCTION pg_temp.alertes(p int, p_sujet text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.n = p
   WHERE x.evenement = 'application_souci' AND x.params->>'sujet' = p_sujet AND x.destinataire = 'a0000000-0000-4000-8000-000000000001' $$;
CREATE FUNCTION pg_temp.coupe(p int) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(p) AND retabli_le IS NULL) $$;
-- La tache du matin, j jours apres aujourd'hui. Les rappels ecrits ce jour-la gardent leur jour.
CREATE FUNCTION pg_temp.matin(j int) RETURNS void LANGUAGE sql AS $$ SELECT private.fac_traiter_relances(private.fac_aujourdhui() + j) $$;
CREATE FUNCTION pg_temp.jour(j int) RETURNS text LANGUAGE sql AS $$ SELECT to_char(private.fac_aujourdhui() + j, 'YYYY-MM-DD') $$;

-- 1. Compte en partie : la famille lit ce qui reste et jusqu'a quand ; un rappel ; la coupure ensuite, jamais avant
SELECT pg_temp.verifier(1, 4000);
SELECT essai.vrai(pg_temp.dossier(1)->>'peut_etre_compte' = 'true' AND pg_temp.dossier(1)->'issue' = 'null' AND pg_temp.dossier(1)->'date_limite' = 'null'
  AND (pg_temp.dossier(1)->>'reste_a_payer_mineur')::bigint = du, '1 : ouvert, il peut etre compte') FROM c WHERE n=1;
SELECT essai.vrai(pg_temp.saisir(1, 4000) = 'ok', '1 : compte');
SELECT essai.vrai(pg_temp.avis(1,'paiement_verifie') = 1, '1 : un avis de cloture');
SELECT essai.vrai(a->>'a_jour' = 'false' AND (a->>'reste_mineur')::bigint = du - 4000 AND a->>'devise' = 'USD' AND a->>'issue' = 'compte'
  AND a->>'date_limite' = pg_temp.jour(4) AND a->>'frais_mineur' = '0', '1 : l''avis dit ce qui reste et jusqu''a quand : '||a::text)
  FROM c, pg_temp.dernier(1,'paiement_verifie') a WHERE n=1;
SELECT essai.vrai((d->>'reste_a_payer_mineur')::bigint = du - 4000 AND d->>'date_limite' = pg_temp.jour(4) AND d->>'issue' = 'compte' AND d->>'refus_compte' = 'clos'
  AND d->>'a_jour' = 'false', '1 : le dossier dit la meme chose') FROM c, pg_temp.dossier(1) d WHERE n=1;
SELECT pg_temp.matin(0);
SELECT essai.vrai(pg_temp.avis(1,'paiement_relance') = 0 AND NOT pg_temp.coupe(1), '1 : le jour de la cloture, l''avis suffit');
SELECT pg_temp.matin(1), pg_temp.matin(1);
SELECT essai.vrai(pg_temp.avis(1,'paiement_relance') = 1 AND pg_temp.dernier(1,'paiement_relance')->>'jours_avant' = '3', '1 : le lendemain, un vrai rappel, une fois : '||coalesce(pg_temp.dernier(1,'paiement_relance')::text,'aucun'));
SELECT pg_temp.matin(4);
SELECT essai.vrai(NOT pg_temp.coupe(1), '1 : le dernier jour pour payer, l''acces reste');
SELECT pg_temp.matin(5);
SELECT essai.vrai(pg_temp.coupe(1) AND pg_temp.avis(1,'paiement_relance') = 1, '1 : apres, la regle ordinaire');

-- 2. Clos par motif, et la tache du matin n'est pas passee pendant dix jours : le rappel d'abord, le delai ensuite
SELECT pg_temp.verifier(2, 4000);
SELECT essai.vrai(pg_temp.clore(2) = 'clos', '2 : clos par motif');
SELECT essai.vrai((a->>'reste_mineur')::bigint = du AND a->>'issue' = 'motif' AND a->>'date_limite' = pg_temp.jour(4), '2 : tout reste a payer')
  FROM c, pg_temp.dernier(2,'paiement_verifie') a WHERE n=2;
INSERT INTO public.app_config(key, value) VALUES ('paiement.premier_avant_cours', 'true') ON CONFLICT (key) DO UPDATE SET value = 'true';
SELECT essai.vrai(private.fac_etat_paiement(essai.eleve(2)) = 'a_payer', '2 : ni « en retard » pendant ce delai');
UPDATE public.app_config SET value = 'false' WHERE key = 'paiement.premier_avant_cours';
SELECT pg_temp.matin(10);
SELECT essai.vrai(NOT pg_temp.coupe(2) AND pg_temp.avis(2,'paiement_relance') = 1, '2 : jamais coupe sans rappel');
SELECT pg_temp.matin(13);
SELECT essai.vrai(NOT pg_temp.coupe(2) AND pg_temp.dossier(2)->>'date_limite' = pg_temp.jour(13), '2 : le delai part du rappel');
SELECT pg_temp.matin(14);
SELECT essai.vrai(pg_temp.coupe(2), '2 : puis la coupure');

-- 3. A jour : l'avis le dit, sans date ; des frais de famille encore dus ne sont pas « a jour »
SELECT pg_temp.verifier(3, 1000), pg_temp.verifier(4, 1000);
UPDATE public.paiements_a_verifier SET recu_mineur = c.du FROM c WHERE c.id = commande_id AND n IN (3, 4);
SELECT essai.vrai(pg_temp.saisir(3, du) = 'ok', '3 : compte en entier') FROM c WHERE n=3;
SELECT essai.vrai(a->>'a_jour' = 'true' AND a->>'reste_mineur' = '0' AND NOT a ? 'date_limite', '3 : a jour : '||a::text) FROM pg_temp.dernier(3,'paiement_verifie') a;
SELECT pg_temp.matin(1);
SELECT essai.vrai(pg_temp.avis(3,'paiement_relance') = 0, '3 : aucun rappel');
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif) VALUES (essai.foyer(4), 1500, 'USD', 'frais_contestation_perdue');
SELECT pg_temp.saisir(4, du) FROM c WHERE n=4;
SELECT essai.vrai(a->>'a_jour' = 'false' AND a->>'frais_mineur' = '1500' AND a->>'reste_mineur' = '0' AND NOT a ? 'date_limite', '3 : des frais restent dus') FROM pg_temp.dernier(4,'paiement_verifie') a;

-- 4. Compte en entier, puis conteste : la somme sort du solde, l'acces est suspendu ; gagnee, tout revient seul, une fois
CREATE TEMP TABLE avant AS SELECT essai.solde(3) AS solde, (SELECT count(*) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(3) AND statut = 'financee') AS payees;
SELECT essai.vrai(payees = 1 AND NOT pg_temp.coupe(3), '4 : avant, le mois est paye') FROM avant;
SELECT essai.vrai(pg_temp.stripe(3,'dispute.created','evt_o3',du,'needs_response') = 'litige_ouvert', '4 : conteste') FROM c WHERE n=3;
SELECT essai.vrai(essai.solde(3) = avant.solde AND (SELECT statut FROM public.factures_mensuelles WHERE profile_id = essai.eleve(3) AND mois = essai.mois()) = 'a_financer'
  AND private.fac_reste_a_payer(essai.eleve(3)) = du, '4 : la somme est sortie, le mois est du') FROM avant, c WHERE n=3;
SELECT essai.vrai(pg_temp.coupe(3) AND pg_temp.avis(3,'acces_suspendu_paiement') = 1 AND pg_temp.avis(3,'litige_ouvert') = 1, '4 : suspendu tout de suite, dit une fois');
SELECT essai.vrai(NOT x.params ? 'montant_mineur' AND (x.params->>'a_verifier')::boolean, '4 : l''avis, sans somme') FROM public.notifications x WHERE x.evenement = 'litige_ouvert' AND x.destinataire = essai.titulaire(3);
SELECT essai.vrai(pg_temp.saisir(3, 100) = 'PV001', '4 : contestee, elle ne se compte plus');
SELECT essai.vrai(pg_temp.dossier(3)->>'refus_compte' = 'contestation' AND NOT (pg_temp.dossier(3)->>'peut_etre_compte')::boolean AND pg_temp.dossier(3)->'date_limite' = 'null', '4 : le dossier le dit');
SELECT essai.vrai(pg_temp.stripe(3,'dispute.closed','evt_g3',du,'won') = 'litige_gagne', '4 : gagnee') FROM c WHERE n=3;
SELECT essai.vrai(essai.solde(3) = solde AND NOT pg_temp.coupe(3) AND private.fac_reste_a_payer(essai.eleve(3)) = 0, '4 : tout revient seul') FROM avant;
SELECT essai.vrai(pg_temp.stripe(3,'dispute.closed','evt_g3',du,'won') = 'doublon' AND pg_temp.stripe(3,'dispute.closed','evt_g3b',du,'won') = 'litige_deja_clos'
  AND essai.solde(3) = solde, '4 : une seule fois') FROM avant, c WHERE n=3;
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.dettes_famille WHERE household_id = essai.foyer(3)), '4 : gagnee, aucuns frais');
SELECT pg_temp.matin(1), pg_temp.matin(9);
SELECT essai.vrai(NOT pg_temp.coupe(3), '4 : jamais coupe apres avoir gagne');

-- 5. Jamais compte, conteste puis perdu : suspendu, le mois redevient payable, les frais une seule fois
SELECT pg_temp.verifier(5, 4000);
SELECT essai.vrai(essai.offre(5) = 'rien a payer', '5 : en verification, rien a payer');
SELECT essai.vrai(pg_temp.stripe(5,'dispute.created','evt_o5',4000,'warning_needs_response') = 'enquete' AND NOT pg_temp.coupe(5) AND pg_temp.dossier(5)->>'peut_etre_compte' = 'true',
  '5 : une demande de renseignement ne change rien');
UPDATE public.litiges_paiement SET id = 'dp_5_enquete', statut = 'enquete_close', clos_le = now() WHERE id = 'dp_5';
SELECT essai.vrai(pg_temp.stripe(5,'dispute.created','evt_o5b',4000,'needs_response') = 'litige_ouvert' AND pg_temp.coupe(5), '5 : suspendu des l''ouverture');
SELECT essai.vrai(pg_temp.saisir(5, 4000) = 'PV001' AND pg_temp.clore(5) = 'PV001' AND essai.solde(5) = 0, '5 : ni comptee ni close pendant l''examen');
SELECT essai.vrai(essai.offre(5) <> 'rien a payer', '5 : le mois peut etre paye autrement, comme un impaye');
SELECT pg_temp.matin(2);
SELECT essai.vrai(pg_temp.coupe(5), '5 : la tache du matin ne rend pas l''acces');
SELECT essai.vrai(pg_temp.stripe(5,'dispute.closed','evt_p5',4000,'lost') = 'litige_perdu' AND pg_temp.stripe(5,'dispute.closed','evt_p5b',4000,'lost') = 'litige_deja_clos', '5 : perdue');
SELECT essai.vrai(count(*) = 1 AND sum(montant_mineur) = 1500 AND min(motif) = 'frais_contestation_perdue', '5 : les frais, a la famille, une fois') FROM public.dettes_famille WHERE household_id = essai.foyer(5);
SELECT essai.vrai(essai.solde(5) = 0 AND pg_temp.dossier(5)->>'issue' = 'contestation_perdue' AND pg_temp.dossier(5)->>'clos_comment' = 'conteste'
  AND pg_temp.avis(5,'paiement_verifie') = 0 AND pg_temp.coupe(5) AND pg_temp.saisir(5, 4000) = 'PV001', '5 : jamais au solde d''un enfant, l''issue est dite');
SELECT private.pav_alerter(now() + interval '3 days');
SELECT essai.vrai(pg_temp.alertes(5,'paiement_a_verifier') = 1, '5 : plus d''alerte de verification');

-- 6. Jamais compte, conteste puis gagne : l'acces revient, la verification reprend, puis se compte
SELECT pg_temp.verifier(6, 4000), pg_temp.stripe(6,'dispute.created','evt_o6',4000,'needs_response');
SELECT essai.vrai(pg_temp.coupe(6) AND pg_temp.stripe(6,'dispute.closed','evt_g6',4000,'won') = 'litige_gagne' AND NOT pg_temp.coupe(6) AND essai.solde(6) = 0, '6 : l''acces revient seul');
SELECT pg_temp.matin(9);
SELECT essai.vrai(NOT pg_temp.coupe(6) AND essai.offre(6) = 'rien a payer', '6 : la verification reprend');
SELECT essai.vrai(pg_temp.saisir(6, 4000) = 'ok', '6 : comptable');
SELECT essai.vrai(essai.solde(6) = 4000, '6 : et se compte');
-- Comptee en partie du mois, contestee, gagnee : ce qui restait du a de nouveau son delai et son rappel
SELECT essai.vrai(pg_temp.stripe(6,'dispute.created','evt_o6c',4000,'needs_response') = 'litige_deja_ouvert', '6 : la meme contestation ne se rouvre pas');
SELECT pg_temp.verifier(7, 4000), pg_temp.saisir(7, 4000), pg_temp.matin(1), pg_temp.stripe(7,'dispute.created','evt_o7',4000,'needs_response');
SELECT essai.vrai(essai.solde(7) = 0 AND pg_temp.coupe(7), '6 : comptee, le mois pas couvert : sortie du solde et suspendu');
SELECT pg_temp.stripe(7,'dispute.closed','evt_g7',4000,'won');
SELECT essai.vrai(essai.solde(7) = 4000 AND NOT pg_temp.coupe(7) AND pg_temp.avis(7,'paiement_relance') = 1, '6 : tout revient');
-- Comptee il y a dix jours, relancee le lendemain, contestee, puis gagnee aujourd'hui.
UPDATE public.paiements_a_verifier SET clos_le = now() - interval '10 days' FROM c WHERE c.id = commande_id AND n = 7;
UPDATE public.relances_paiement SET cree_le = now() - interval '9 days', jour = private.fac_aujourdhui() - 9 WHERE profile_id = essai.eleve(7) AND action = 'rappel';
SELECT pg_temp.matin(1);
SELECT essai.vrai(NOT pg_temp.coupe(7) AND pg_temp.avis(7,'paiement_relance') = 2, '6 : un nouveau rappel avant toute coupure');

-- 7. Compte, puis rembourse chez Stripe : la direction est prevenue a chaque remboursement, une fois
SELECT pg_temp.verifier(8, 4000), pg_temp.saisir(8, 4000);
SELECT essai.vrai(pg_temp.stripe(8,'refunded','evt_r8a',1000) = 'rembourse' AND pg_temp.alertes(8,'paiement_rendu_et_compte') = 1 AND pg_temp.dossier(8)->>'double_mineur' = '1000', '7 : une part, une alerte');
SELECT essai.vrai(pg_temp.stripe(8,'refunded','evt_r8a',1000) = 'doublon' AND pg_temp.stripe(8,'refunded','evt_r8b',1000) = 'deja_rembourse' AND pg_temp.alertes(8,'paiement_rendu_et_compte') = 1, '7 : la meme, pas deux');
SELECT essai.vrai(pg_temp.stripe(8,'refunded','evt_r8c',4000) = 'rembourse' AND pg_temp.alertes(8,'paiement_rendu_et_compte') = 2 AND pg_temp.dossier(8)->>'double_mineur' = '4000', '7 : le reste, une seconde alerte');
SELECT private.pav_alerter(now() + interval '1 hour');
SELECT essai.vrai(pg_temp.alertes(8,'paiement_rendu_et_compte') = 2, '7 : pas de repetition le meme jour');
SELECT essai.vrai(essai.solde(8) = 4000 AND pg_temp.clore(8,'repris sur le solde') = 'clos' AND pg_temp.dossier(8)->>'double_mineur' = '0', '7 : rien ne bouge tout seul, elle le regle');
SELECT private.pav_alerter(now() + interval '3 days');
SELECT essai.vrai(pg_temp.alertes(8,'paiement_rendu_et_compte') = 2, '7 : regle, plus d''alerte');

-- 8. Un paiement d'essai n'agit pas sur la famille
SELECT pg_temp.verifier(9, 4000, 'test');
SELECT essai.vrai(essai.offre(9) <> 'rien a payer' AND private.pav_ouvert(essai.eleve(9)) IS NULL AND pg_temp.avis(9,'paiement_a_verifier') = 0 AND pg_temp.alertes(9,'paiement_a_verifier') = 0, '8 : ni blocage, ni avis, ni alerte');
SELECT essai.vrai(pg_temp.saisir(9, 4000) = '22023' AND essai.solde(9) = 0 AND (pg_temp.dossier(9)->>'essai')::boolean AND pg_temp.dossier(9)->>'refus_compte' = 'essai', '8 : aucun argent recu, il ne se compte pas');
SELECT essai.vrai(pg_temp.stripe(9,'dispute.created','evt_o9',4000,'needs_response','test') = 'etat_failed' AND NOT pg_temp.coupe(9) AND NOT EXISTS (SELECT 1 FROM public.dettes_famille WHERE household_id = essai.foyer(9)), '8 : une contestation d''essai ne coupe personne');
SELECT essai.vrai(NOT pg_temp.suivi(9) ? 'verification', '8 : la page de resultat ne la montre pas');
SELECT pg_temp.matin(9);
SELECT essai.vrai(pg_temp.coupe(9), '8 : la regle ordinaire s''applique');
SELECT essai.vrai(pg_temp.stripe(9,'refunded','evt_r9',4000,NULL,'test') = 'rembourse' AND pg_temp.avis(9,'remboursement_effectue') = 0, '8 : aucun avis de remboursement');
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif) VALUES (essai.foyer(9), 700, 'USD', 'frais_contestation_perdue');
UPDATE public.commandes_recharge SET dettes_famille_ids = ARRAY(SELECT id FROM public.dettes_famille WHERE household_id = essai.foyer(9)) FROM c WHERE c.id = commandes_recharge.id AND n = 9;
UPDATE public.paiements_a_verifier SET clos_le = NULL, clos_comment = NULL FROM c WHERE c.id = commande_id AND n = 9;
SELECT essai.vrai(private.dette_famille_ouverte(essai.foyer(9)) = 700, '8 : des frais dans un paiement d''essai restent dus');

-- 9. La meme somme saisie sans reference, puis comptee : la direction est avertie, avant et apres
SELECT pg_temp.verifier(10, 4000), pg_temp.saisir(10, 4000, 'carte');
SELECT essai.vrai(pg_temp.dossier(10)->>'double_possible_mineur' = '4000' AND pg_temp.dossier(10)->'issue' = 'null', '9 : averti avant de compter');
SELECT pg_temp.saisir(10, 4000);
SELECT essai.vrai(pg_temp.dossier(10)->>'double_possible_mineur' = '4000' AND pg_temp.alertes(10,'paiement_peut_etre_compte_deux_fois') = 1, '9 : et apres');
CREATE TEMP TABLE clos AS SELECT clos_le FROM public.paiements_a_verifier JOIN c ON c.id = commande_id WHERE n = 10;
SELECT essai.vrai(pg_temp.clore(10,'deux paiements differents') = 'clos' AND pg_temp.dossier(10)->>'double_possible_mineur' = '0'
  AND v.clos_le = clos.clos_le AND pg_temp.avis(10,'paiement_verifie') = 1, '9 : elle le regle, sans nouvel avis ni nouveau delai') FROM clos, public.paiements_a_verifier v JOIN c ON c.id = v.commande_id WHERE n = 10;

-- 10. La page de resultat, les listes, la garantie de demande
SELECT essai.creer_foyer(12), essai.creer_eleve(12,1,'doit','ordinaire');
SELECT pg_temp.verifier(11, 4000);
SELECT essai.vrai(v->'verification' ? 'issue' AND v#>'{verification,issue}' = 'null' AND v#>'{verification,a_jour}' = 'null' AND v->>'etat' = 'failed' AND v->>'motif' = 'montant_incoherent', '10 : ouvert, vide') FROM pg_temp.suivi(11) v;
INSERT INTO public.demandes_horaires_famille(eleve_id,type_public,langue_code,fuseau_iana,jours,heures_locales,source)
VALUES (essai.eleve(11),'enfant','francais','Europe/Paris',ARRAY[1]::smallint[],ARRAY[10]::smallint[],'personnalisee');
SELECT essai.vrai(pg_temp.dossier(11) -> 'sans_garantie' = 'false', '10 : en classe, aucune garantie ne manque');
CREATE FUNCTION pg_temp.liste(p int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin'); EXECUTE 'SET LOCAL ROLE authenticated';
  SELECT e INTO v FROM jsonb_array_elements(public.eleves_pour_paiement()) e WHERE e->>'profilId' = essai.eleve(p)::text; EXECUTE 'RESET ROLE'; RETURN v;
END $$;
SELECT essai.vrai((pg_temp.liste(11)->>'aVerifier')::boolean AND pg_temp.liste(12)->'aVerifier' = 'false' AND pg_temp.liste(9)->'aVerifier' = 'false' AND pg_temp.liste(5)->'aVerifier' = 'false', '10 : la liste marque l''eleve en verification, lui seul');
SELECT essai.vrai(private.bf1_finance_profil(essai.eleve(11))->>'etat' = 'en_confirmation' AND private.bf1_finance_profil(essai.eleve(11))->'manque' = 'null'
  AND private.bf1_finance_profil(essai.eleve(12))->>'etat' <> 'en_confirmation', '10 : la famille ne lit pas « a payer » pour lui');
SELECT essai.vrai(NOT private.ge_en_retard(essai.eleve(11)) AND NOT coalesce((SELECT retard FROM private.ge_eleves_phases(private.ge_jour()) WHERE eleve_id = essai.eleve(11)), false), '10 : ni « en retard » dans les listes');
SELECT pg_temp.saisir(11, 4000);
SELECT essai.vrai((v#>>'{verification,reste_a_payer_mineur}')::bigint = du - 4000 AND v#>>'{verification,date_limite}' = pg_temp.jour(4) AND v#>>'{verification,issue}' = 'compte'
  AND v#>>'{verification,a_jour}' = 'false' AND v#>>'{verification,reste_a_payer_devise}' = 'USD', '10 : clos, la meme verite que l''avis') FROM c, pg_temp.suivi(11) v WHERE n=11;
SELECT essai.vrai(NOT private.rch_suivi_json(id) ? 'verification' AND private.pav_verification(essai.foyer(1)) = '{}'::jsonb, '10 : rien pour une autre commande') FROM c WHERE n=11;
-- Une demande sans classe : un paiement ordinaire creerait une garantie, « Compter » non ; le dossier le dit avant
SELECT pg_temp.verifier(13, 4000);
SELECT essai.creer_eleve(13,2,'demande','ordinaire');
INSERT INTO public.commandes_recharge_allocations(commande_id, rang, profile_id, montant_mineur, formule, dette_mineur) SELECT id, 2, essai.eleve(13,2), 5060, 'libre', 0 FROM c WHERE n = 13;
SELECT essai.vrai((pg_temp.dossier(13,2)->>'sans_garantie')::boolean AND pg_temp.dossier(13,1)->'sans_garantie' = 'false', '10 : la garantie manquerait, pour lui seul');
SELECT pg_temp.clore(13);
SELECT essai.vrai(pg_temp.dossier(13,2)->'sans_garantie' = 'false', '10 : clos, il n''y a plus rien a prevenir');
-- Une autre devise contestee : l'avis de la banque est suivi, rien ne sort d'un solde
SELECT pg_temp.verifier(14, 5500, 'live', 'eur');
SELECT essai.vrai(pg_temp.dossier(14)->>'refus_compte' = 'devise' AND pg_temp.stripe(14,'dispute.created','evt_o14',5500,'needs_response','live','eur') = 'litige_ouvert' AND pg_temp.coupe(14)
  AND pg_temp.dossier(14)#>>'{contestation,devise}' = 'EUR' AND essai.solde(14) = 0, '10 : contestee dans une autre devise');
SELECT essai.vrai((SELECT count(*) FROM private.notifications_echecs) = 0, 'aucun avis perdu');
\o
SELECT 'PAIEMENT A VERIFIER, VERITE : scenarios verts' AS resultat;
ROLLBACK;
