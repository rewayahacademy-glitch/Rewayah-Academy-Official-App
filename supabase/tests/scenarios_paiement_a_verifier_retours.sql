-- PAIEMENT A VERIFIER (25/12/2026), migrations 20261226390215 a 390237 : l'argent qui repart et la banque qui se prononce.
--   1. compte puis rembourse = un paiement ordinaire rembourse, total et partiel ;   2. la part jamais comptee est rendue d'abord ;
--   3. refus de la banque ;   4. contestation et remboursement ;   5. aucune coupure sans raison ;   6. jamais comptee ;
--   7. demande de renseignement puis perdue, gagnee ou close, paiement ordinaire et a verifier, dans le desordre ;
--   8. page de resultat pendant une contestation, et l'issue de chaque cas pour chaque contestation ;   9. « peut-etre compte deux fois » : les deux cotes de la borne.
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
CREATE FUNCTION pg_temp.coupe(p int) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN RETURN EXISTS (SELECT 1 FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(p) AND retabli_le IS NULL); END $$;
-- La tache du matin, j jours apres aujourd'hui. Les rappels ecrits ce jour-la gardent leur jour.
CREATE FUNCTION pg_temp.matin(j int) RETURNS void LANGUAGE sql AS $$ SELECT private.fac_traiter_relances(private.fac_aujourdhui() + j) $$;
CREATE FUNCTION pg_temp.jour(j int) RETURNS text LANGUAGE sql AS $$ SELECT to_char(private.fac_aujourdhui() + j, 'YYYY-MM-DD') $$;

-- Lus apres le geste, meme dans la meme ligne.
CREATE FUNCTION pg_temp.sol(p int) RETURNS bigint LANGUAGE plpgsql AS $$ BEGIN RETURN essai.solde(p); END $$;
-- Recu p_recu, dont p_compte est compte par la direction.
CREATE FUNCTION pg_temp.compte(p int, p_recu bigint, p_compte bigint) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.verifier(p, 4000);
  UPDATE public.paiements_a_verifier SET recu_mineur = p_recu WHERE commande_id = (SELECT id FROM c WHERE n = p);
  IF p_compte > 0 THEN PERFORM essai.vrai(pg_temp.saisir(p, p_compte) = 'ok', 'fixture : compte, foyer '||p); END IF;
END $$;
-- Un paiement ordinaire, regle par la famille.
CREATE FUNCTION pg_temp.ordinaire(p int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  PERFORM essai.creer_foyer(p), essai.creer_eleve(p,1,'doit','ordinaire');
  v := essai.regler(p, 'cs_v_'||p);
  INSERT INTO c SELECT p, id, reference, total_mineur FROM public.commandes_recharge WHERE id = v;
END $$;
CREATE FUNCTION pg_temp.refuser(p int, p_somme bigint, p_re text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_echec_stripe('evt_'||p_re,'refund.failed','live',p_re,'pi_cs_v_'||p,p_somme,'usd','failed','declined');
  EXECUTE 'RESET ROLE'; RETURN v;
END $$;
CREATE FUNCTION pg_temp.etat(p int) RETURNS text LANGUAGE sql AS $$
  SELECT 'rendu '||rendu_mineur||', compte '||compte_mineur||', '||coalesce(clos_comment,'ouvert')||', solde '||pg_temp.sol(p)
    FROM public.paiements_a_verifier JOIN c ON c.id = commande_id WHERE c.n = p $$;
CREATE FUNCTION pg_temp.etat_est(p int, p_attendu text, p_dit text) RETURNS void LANGUAGE sql AS $$
  SELECT essai.vrai(pg_temp.etat(p) = p_attendu, p_dit||' : '||coalesce(pg_temp.etat(p),'aucune ligne')) $$;
CREATE TEMP TABLE repere(id uuid PRIMARY KEY);
CREATE FUNCTION pg_temp.reperer() RETURNS void LANGUAGE sql AS $$ INSERT INTO repere SELECT id FROM public.notifications ON CONFLICT DO NOTHING $$;
-- Tout ce qu'une famille voit : le solde, les factures, l'acces, les avis recus depuis le repere.
CREATE FUNCTION pg_temp.famille(p int) RETURNS text LANGUAGE sql AS $$
  SELECT 'solde '||pg_temp.sol(p)
    ||' ; factures '||(SELECT string_agg(mois||' '||total_mineur||' '||statut, ', ' ORDER BY mois) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(p) AND statut <> 'annulee')
    ||' ; coupe '||pg_temp.coupe(p)||' '||(SELECT count(*) FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(p))
    ||' ; doit '||private.fac_reste_a_payer(essai.eleve(p))
    ||' ; avis '||coalesce((SELECT string_agg(evenement||coalesce(' '||(params->>'montant_mineur'),''), ', ' ORDER BY evenement, params->>'montant_mineur') FROM public.notifications
                             WHERE destinataire = essai.titulaire(p) AND id NOT IN (SELECT id FROM repere)), 'aucun') $$;

-- 1. Meme somme, meme mois : un paiement ordinaire et un paiement compte, rembourses pareil
SELECT pg_temp.ordinaire(1);
SELECT pg_temp.compte(2, du, du) FROM c WHERE n = 1;
SELECT essai.vrai(pg_temp.sol(1) = 0 AND pg_temp.sol(2) = 0 AND private.fac_reste_a_payer(essai.eleve(2)) = 0, '1 : les deux mois sont payes');
CREATE TEMP TABLE clos AS SELECT clos_par, clos_le FROM public.paiements_a_verifier JOIN c ON c.id = commande_id WHERE n = 2;
SELECT pg_temp.reperer();
SELECT essai.vrai(pg_temp.stripe(1,'refunded','evt_a1',1500) = 'rembourse' AND pg_temp.stripe(2,'refunded','evt_a2',1500) = 'rembourse', '1 : une part');
SELECT essai.vrai(pg_temp.famille(1) = pg_temp.famille(2), '1 : partiel, la meme chose : '||pg_temp.famille(1)||' / '||pg_temp.famille(2));
SELECT essai.vrai(pg_temp.coupe(2) AND pg_temp.famille(2) LIKE '%remboursement_effectue 1500%', '1 : le mois n''est plus couvert, coupe tout de suite : '||pg_temp.famille(2));
SELECT essai.vrai(pg_temp.dossier(2)->'date_limite' = 'null', '1 : deja suspendu, aucune date a annoncer');
SELECT pg_temp.matin(1);
SELECT essai.vrai(pg_temp.famille(1) = pg_temp.famille(2) AND pg_temp.coupe(2), '1 : le matin ne rend pas l''acces : '||pg_temp.famille(1)||' / '||pg_temp.famille(2));
SELECT essai.vrai(pg_temp.stripe(1,'refunded','evt_b1',du) = 'rembourse' AND pg_temp.stripe(2,'refunded','evt_b2',du) = 'rembourse', '1 : tout') FROM c WHERE n = 1;
SELECT essai.vrai(pg_temp.famille(1) = pg_temp.famille(2) AND pg_temp.sol(2) = 0, '1 : total, la meme chose : '||pg_temp.famille(1)||' / '||pg_temp.famille(2));
SELECT essai.vrai(pg_temp.stripe(2,'refunded','evt_b2',du) = 'doublon' AND pg_temp.stripe(2,'refunded','evt_b3',du) = 'deja_rembourse' AND pg_temp.stripe(1,'refunded','evt_b4',du) = 'deja_rembourse', '1 : rejoue') FROM c WHERE n = 1;
SELECT essai.vrai(pg_temp.famille(1) = pg_temp.famille(2) AND pg_temp.avis(2,'remboursement_effectue') = 2, '1 : une seule fois, deux avis pour deux remboursements');
SELECT essai.vrai(pg_temp.dossier(2)->>'issue' = 'rendu' AND pg_temp.dossier(2)->>'clos_comment' = 'compte' AND v.clos_par = k.clos_par AND v.clos_le = k.clos_le,
  '1 : l''issue dit rendu ; qui avait compte et quand restent ecrits') FROM clos k, public.paiements_a_verifier v JOIN c ON c.id = v.commande_id WHERE n = 2;
SELECT pg_temp.matin(1), pg_temp.matin(9);
SELECT essai.vrai(pg_temp.famille(1) = pg_temp.famille(2), '1 : ni rappel ni delai de plus : '||pg_temp.famille(1)||' / '||pg_temp.famille(2));

-- 2. La part jamais comptee est rendue d'abord : elle ne debite rien ; seul le depassement sort
SELECT pg_temp.compte(3, 4000, 2500);
SELECT essai.vrai(pg_temp.stripe(3,'refunded','evt_c1',1000) = 'rembourse', '2 : rendu avant d''avoir tout compte');
SELECT pg_temp.etat_est(3, 'rendu 1000, compte 2500, ouvert, solde 2500', '2 : rien ne sort');
SELECT essai.vrai(pg_temp.saisir(3, 501) = '22023' AND pg_temp.saisir(3, 300) = 'ok', '2 : ce qui reste se compte');
SELECT essai.vrai(pg_temp.stripe(3,'refunded','evt_c2',1700) = 'rembourse', '2 : rendu apres');
SELECT pg_temp.etat_est(3, 'rendu 1700, compte 2300, rendu, solde 2300', '2 : 200 restaient, 500 sortent');
SELECT essai.vrai(pg_temp.stripe(3,'refunded','evt_c3',1200) = 'deja_rembourse' AND pg_temp.stripe(3,'refunded','evt_c4',4000) = 'rembourse', '2 : un avis en retard, puis tout');
SELECT pg_temp.etat_est(3, 'rendu 4000, compte 0, rendu, solde 0', '2 : jamais plus que ce qui a ete compte');
SELECT essai.vrai((SELECT sum(montant_mineur) FROM public.remboursements_paiement JOIN c ON c.id = commande_id WHERE n = 3) = 2800, '2 : sorti au total ce qui a ete compte');
-- Deux enfants, au prorata, comme pour un paiement ordinaire
SELECT pg_temp.compte(4, 4000, 3000);
SELECT essai.creer_eleve(4,2,'attente_classe','ordinaire');
SELECT essai.qui('a0000000-0000-4000-8000-000000000001','admin');
SELECT public.enregistrer_paiement(essai.eleve(4,2),1000,'USD',reference,gen_random_uuid()) FROM c WHERE n = 4;
SELECT pg_temp.stripe(4,'refunded','evt_d1',2000);
SELECT essai.vrai(essai.solde(4,1) = 1500 AND essai.solde(4,2) = 500, '2 : deux enfants, chacun sa part : '||essai.solde(4,1)||' et '||essai.solde(4,2));

-- Mois paye, une part encore a verifier : le remboursement clot le cas et coupe ; la cloture ne rend pas l'acces
SELECT pg_temp.verifier(13, 4000);
UPDATE public.paiements_a_verifier SET recu_mineur = du + 1000 FROM c WHERE c.id = commande_id AND n = 13;
SELECT pg_temp.saisir(13, du) FROM c WHERE n = 13;
SELECT pg_temp.stripe(13,'refunded','evt_d13',du) FROM c WHERE n = 13;
SELECT essai.vrai(pg_temp.sol(13) = 1000 AND pg_temp.coupe(13) AND pg_temp.dossier(13)->>'clos_comment' = 'rendu' AND pg_temp.dossier(13)->'date_limite' = 'null', '2 : clos et coupe : '||pg_temp.etat(13));
SELECT pg_temp.matin(1);
SELECT essai.vrai(pg_temp.coupe(13), '2 : le matin ne rend pas l''acces');
-- Somme recue inconnue : rien ne se compte, rien ne sort
SELECT pg_temp.compte(14, 4000, 1000);
UPDATE public.paiements_a_verifier SET recu_mineur = NULL FROM c WHERE c.id = commande_id AND n = 14;
SELECT essai.vrai(pg_temp.saisir(14, 100) = '22023' AND pg_temp.stripe(14,'refunded','evt_d14',500) = 'rembourse' AND pg_temp.sol(14) = 1000, '2 : somme inconnue : '||pg_temp.etat(14));

-- 3. La banque refuse le remboursement : la part sortie revient, et elle seule
SELECT pg_temp.compte(5, 4000, 2500), pg_temp.stripe(5,'refunded','evt_e1',3000);
SELECT pg_temp.etat_est(5, 'rendu 3000, compte 1000, rendu, solde 1000', '3 : 1500 sortent');
SELECT essai.vrai(pg_temp.refuser(5, 3000, 're_e1') = 'echec_repris' AND pg_temp.refuser(5, 3000, 're_e1') = 'doublon', '3 : refuse');
SELECT pg_temp.etat_est(5, 'rendu 0, compte 2500, ouvert, solde 2500', '3 : tout revient, le cas se rouvre');
SELECT essai.vrai(pg_temp.stripe(5,'refunded','evt_e2',3000) = 'deja_rembourse', '3 : l''ancien avis en retard ne ressort rien');
SELECT essai.vrai(pg_temp.stripe(5,'refunded','evt_e3',7000) = 'rembourse', '3 : rendu de nouveau, cette fois pour de bon');
SELECT pg_temp.etat_est(5, 'rendu 4000, compte 0, rendu, solde 0', '3 : tout sort, une fois');
SELECT pg_temp.compte(6, 4000, 4000), pg_temp.refuser(6, 4000, 're_f1'), pg_temp.stripe(6,'refunded','evt_f1',4000);
SELECT pg_temp.etat_est(6, 'rendu 0, compte 4000, compte, solde 4000', '3 : le refus arrive avant le remboursement');
-- Comme un paiement ordinaire
SELECT pg_temp.ordinaire(7);
SELECT pg_temp.compte(8, du, du) FROM c WHERE n = 7;
SELECT pg_temp.reperer();
SELECT pg_temp.stripe(7,'refunded','evt_g7',du), pg_temp.stripe(8,'refunded','evt_g8',du), pg_temp.refuser(7,du,'re_g7'), pg_temp.refuser(8,du,'re_g8') FROM c WHERE n = 7;
SELECT essai.vrai(pg_temp.famille(7) = pg_temp.famille(8) AND NOT pg_temp.coupe(8) AND private.fac_reste_a_payer(essai.eleve(8)) = 0 AND pg_temp.dossier(8)->>'issue' = 'compte',
  '3 : l''argent revient, le mois est paye : '||pg_temp.famille(7)||' / '||pg_temp.famille(8));

-- 4. Contestation et remboursement
SELECT pg_temp.compte(9, 4000, 4000);
SELECT pg_temp.stripe(9,'dispute.created','evt_h1',4000,'needs_response'), pg_temp.stripe(9,'dispute.closed','evt_h2',4000,'won');
SELECT essai.vrai(pg_temp.sol(9) = 4000 AND pg_temp.stripe(9,'refunded','evt_h3',1500) = 'rembourse', '4 : gagnee, puis rembourse en partie');
SELECT pg_temp.etat_est(9, 'rendu 1500, compte 2500, compte, solde 2500', '4 : la part sort');
SELECT pg_temp.stripe(9,'refunded','evt_h4',4000);
SELECT pg_temp.etat_est(9, 'rendu 4000, compte 0, compte, solde 0', '4 : puis tout, une fois');
SELECT pg_temp.compte(10, 4000, 4000);
SELECT pg_temp.stripe(10,'refunded','evt_i1',1500), pg_temp.stripe(10,'dispute.created','evt_i2',2500,'needs_response');
SELECT essai.vrai(pg_temp.sol(10) = 0, '4 : rembourse puis conteste : le reste sort, pas plus');
SELECT pg_temp.stripe(10,'dispute.closed','evt_i3',2500,'won');
SELECT pg_temp.etat_est(10, 'rendu 1500, compte 2500, compte, solde 2500', '4 : gagnee, seul le reste revient');
-- L'avis de remboursement arrive pendant l'examen de la banque
SELECT pg_temp.compte(11, 4000, 4000);
SELECT pg_temp.stripe(11,'dispute.created','evt_j1',4000,'needs_response'), pg_temp.stripe(11,'refunded','evt_j2',1000);
SELECT essai.vrai(pg_temp.sol(11) = 0, '4 : deja sorti, rien de plus');
SELECT pg_temp.stripe(11,'dispute.closed','evt_j3',4000,'won');
SELECT pg_temp.etat_est(11, 'rendu 1000, compte 3000, compte, solde 3000', '4 : gagnee, sauf ce qui a ete rendu');
-- Contestation partielle perdue, puis le reste rembourse
SELECT pg_temp.compte(12, 4000, 4000);
SELECT pg_temp.stripe(12,'dispute.created','evt_k1',1000,'needs_response'), pg_temp.stripe(12,'dispute.closed','evt_k2',1000,'lost');
SELECT essai.vrai(pg_temp.sol(12) = 3000 AND pg_temp.stripe(12,'refunded','evt_k3',3000) = 'rembourse' AND pg_temp.sol(12) = 0, '4 : partielle perdue, le reste rendu');
SELECT essai.vrai(pg_temp.saisir(12, 100) = 'PV001', '4 : rien de plus ne se compte');

-- 5. Compte puis rembourse : aucune coupure sans raison
SELECT pg_temp.verifier(20, 4000);  -- mois offert
UPDATE public.paiements_a_verifier SET recu_mineur = 1000 WHERE commande_id = (SELECT id FROM c WHERE n = 20);
SELECT pg_temp.saisir(20, 1000);
INSERT INTO public.bourses_eleves(profile_id,pour_mille,mois_debut,mois_fin,motif,accordee_par,nature)
VALUES (essai.eleve(20),1000,essai.mois(),(essai.mois()+interval '11 months')::date,'essai','a0000000-0000-4000-8000-000000000001','acces_offert');
SELECT pg_temp.stripe(20,'refunded','evt_l20',1000);
SELECT essai.vrai(pg_temp.sol(20) = 0 AND NOT pg_temp.coupe(20), '5 : mois offert, pas de coupure');
SELECT pg_temp.compte(21, 4000, 4000);  -- le mois en cours est paye, seul le mois a venir ne l'est plus
SELECT private.fac_emettre_facture(essai.eleve(21), essai.suivant(), NULL);
SELECT pg_temp.saisir(21, 2 * du - 4000, 'virement') FROM c WHERE n = 21;
SELECT essai.vrai(count(*) = 2, '5 : les deux mois sont payes') FROM public.factures_mensuelles WHERE profile_id = essai.eleve(21) AND statut = 'financee';
SELECT pg_temp.stripe(21,'refunded','evt_l21',4000);
SELECT essai.vrai(count(*) = 1 AND min(mois) = essai.suivant() AND NOT pg_temp.coupe(21), '5 : le mois a venir redevient du, sans coupure') FROM public.factures_mensuelles WHERE profile_id = essai.eleve(21) AND statut = 'a_financer';
SELECT pg_temp.compte(22, 4000, 4000);  -- couvert par un autre versement
SELECT pg_temp.saisir(22, du, 'virement') FROM c WHERE n = 22;
SELECT pg_temp.stripe(22,'refunded','evt_l22',4000);
SELECT essai.vrai(pg_temp.sol(22) = 0 AND private.fac_reste_a_payer(essai.eleve(22)) = 0 AND NOT pg_temp.coupe(22), '5 : un autre versement couvre le mois');
SELECT pg_temp.compte(23, 4000, 4000);  -- il manque moins que le minimum d'une carte
SELECT pg_temp.saisir(23, du - 4000 + 3990, 'virement') FROM c WHERE n = 23;
SELECT pg_temp.stripe(23,'refunded','evt_l23',4000);
SELECT essai.vrai((SELECT statut FROM public.factures_mensuelles WHERE profile_id = essai.eleve(23) AND mois = essai.mois()) = 'a_financer' AND pg_temp.sol(23) = du - 10 AND NOT pg_temp.coupe(23), '5 : un reste qu''une carte refuse ne coupe pas') FROM c WHERE n = 23;

-- 6. Jamais comptee, puis remboursee : personne n'est coupe le jour meme
SELECT pg_temp.compte(24, 4000, 0);
SELECT essai.vrai(pg_temp.stripe(24,'refunded','evt_m24',4000) = 'rembourse' AND NOT pg_temp.coupe(24) AND pg_temp.sol(24) = 0, '6 : rien ne sort, rien n''est coupe');
SELECT pg_temp.matin(0);
SELECT essai.vrai(NOT pg_temp.coupe(24) AND pg_temp.avis(24,'paiement_relance') = 0, '6 : le jour meme');
SELECT pg_temp.matin(1), pg_temp.matin(4);
SELECT essai.vrai(NOT pg_temp.coupe(24) AND pg_temp.avis(24,'paiement_relance') = 1, '6 : un rappel d''abord');
SELECT pg_temp.matin(5);
SELECT essai.vrai(pg_temp.coupe(24), '6 : puis la regle ordinaire, apres le delai');

-- 7. Demande de renseignement, puis la fin, sous le meme identifiant
CREATE FUNCTION pg_temp.contestation(p int) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce((SELECT string_agg(l.statut||' '||l.montant_mineur||' frais '||coalesce(l.frais_mineur::text,'-'), ', ') FROM public.litiges_paiement l JOIN c ON c.id = l.commande_id WHERE n = p),'aucune')
      ||', sorti '||coalesce((SELECT sum(montant_mineur) FROM public.remboursements_paiement r JOIN c ON c.id = r.commande_id WHERE n = p AND origine = 'litige'), 0)
      ||', frais dus '||coalesce((SELECT string_agg(montant_mineur::text,'+') FROM public.dettes_famille WHERE household_id = essai.foyer(p)),'0')
      ||', coupe '||pg_temp.coupe(p) $$;
CREATE FUNCTION pg_temp.contestation_est(p int, p_attendu text, p_dit text) RETURNS void LANGUAGE sql AS $$
  SELECT essai.vrai(pg_temp.contestation(p) = p_attendu, p_dit||' : '||pg_temp.contestation(p)) $$;
CREATE FUNCTION pg_temp.renseignement() RETURNS void LANGUAGE plpgsql AS $$
DECLARE k int; p int; m bigint; t text;
BEGIN
  FOR k IN 0..1 LOOP  -- 0 : paiement ordinaire ; 1 : paiement a verifier, compte en entier
    FOR p IN SELECT 30 + 10 * k + g FROM generate_series(0, 7) g LOOP
      IF k = 0 THEN PERFORM pg_temp.ordinaire(p); ELSE PERFORM pg_temp.compte(p, (SELECT du FROM c WHERE n = 30), (SELECT du FROM c WHERE n = 30)); END IF;
    END LOOP;
    SELECT du INTO m FROM c WHERE n = 30; p := 30 + 10 * k; t := CASE k WHEN 0 THEN '7 ordinaire, ' ELSE '7 a verifier, ' END;
    -- a. renseignement puis perdue
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.created','evt_na'||p,m,'warning_needs_response') = 'enquete', t||'a : renseignement');
    PERFORM pg_temp.contestation_est(p, 'enquete '||m||' frais -, sorti 0, frais dus 0, coupe false', t||'a : rien ne bouge');
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.closed','evt_nb'||p,m,'lost') = 'litige_perdu', t||'a : perdue');
    PERFORM pg_temp.contestation_est(p, 'perdu '||m||' frais 1500, sorti '||m||', frais dus 1500, coupe true', t||'a : une perte');
    PERFORM essai.vrai(pg_temp.avis(p,'litige_ouvert') = 1 AND pg_temp.avis(p,'litige_clos') = 1, t||'a : dit une fois');
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.closed','evt_nb'||p,m,'lost') = 'doublon' AND pg_temp.stripe(p,'dispute.closed','evt_nc'||p,m,'lost') = 'litige_deja_clos'
      AND pg_temp.stripe(p,'dispute.created','evt_nd'||p,m,'needs_response') = 'litige_deja_ouvert' AND pg_temp.stripe(p,'dispute.created','evt_ne'||p,m,'warning_needs_response') = 'litige_deja_ouvert', t||'a : rejouee');
    PERFORM pg_temp.contestation_est(p, 'perdu '||m||' frais 1500, sorti '||m||', frais dus 1500, coupe true', t||'a : une seule fois');
    IF k = 1 THEN PERFORM essai.vrai(pg_temp.saisir(p, 100) = 'PV001' AND pg_temp.dossier(p)->>'issue' = 'contestation_perdue' AND pg_temp.sol(p) = 0, t||'a : ne se compte plus'); END IF;
    -- b. renseignement, contestation, perdue
    p := p + 1; PERFORM pg_temp.stripe(p,'dispute.created','evt_na'||p,m,'warning_needs_response');
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.created','evt_nb'||p,m,'needs_response') = 'litige_ouvert' AND pg_temp.stripe(p,'dispute.created','evt_nc'||p,m,'needs_response') = 'litige_deja_ouvert', t||'b : devient une contestation, une fois');
    PERFORM pg_temp.contestation_est(p, 'ouvert '||m||' frais -, sorti '||m||', frais dus 0, coupe true', t||'b : ouverte');
    PERFORM pg_temp.stripe(p,'dispute.closed','evt_nd'||p,m,'lost');
    PERFORM pg_temp.contestation_est(p, 'perdu '||m||' frais 1500, sorti '||m||', frais dus 1500, coupe true', t||'b : perdue');
    -- c. renseignement, contestation, gagnee
    p := p + 1; PERFORM pg_temp.stripe(p,'dispute.created','evt_na'||p,m,'warning_needs_response'), pg_temp.stripe(p,'dispute.created','evt_nb'||p,m,'needs_response');
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.closed','evt_nc'||p,m,'won') = 'litige_gagne', t||'c : gagnee');
    PERFORM essai.vrai(pg_temp.sol(p) = 0 AND private.fac_reste_a_payer(essai.eleve(p)) = 0, t||'c : tout revient');
    PERFORM pg_temp.contestation_est(p, 'gagne '||m||' frais -, sorti '||m||', frais dus 0, coupe false', t||'c : aucuns frais');
    -- d. renseignement puis gagnee ; l'ouverture arrive en retard
    p := p + 1; PERFORM pg_temp.reperer(), pg_temp.stripe(p,'dispute.created','evt_na'||p,m,'warning_needs_response');
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.closed','evt_nb'||p,m,'won') = 'enquete_close' AND pg_temp.stripe(p,'dispute.created','evt_nc'||p,m,'needs_response') = 'litige_deja_ouvert'
      AND pg_temp.stripe(p,'dispute.closed','evt_nd'||p,m,'won') = 'litige_deja_clos', t||'d : gagnee apres renseignement');
    PERFORM essai.vrai(pg_temp.famille(p) LIKE 'solde 0 ; %; coupe false 0 ; doit 0 ; avis aucun', t||'d : rien ne bouge : '||pg_temp.famille(p));
    -- e. renseignement close sans suite, puis perdue quand meme
    p := p + 1; PERFORM pg_temp.stripe(p,'dispute.created','evt_na'||p,m,'warning_needs_response');
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.closed','evt_nb'||p,m,'warning_closed') = 'enquete_close', t||'e : close sans suite');
    PERFORM pg_temp.contestation_est(p, 'enquete_close '||m||' frais -, sorti 0, frais dus 0, coupe false', t||'e : rien ne bouge');
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.closed','evt_nc'||p,m,'lost') = 'litige_perdu', t||'e : perdue vaut perdue');
    PERFORM pg_temp.contestation_est(p, 'perdu '||m||' frais 1500, sorti '||m||', frais dus 1500, coupe true', t||'e : une perte');
    -- f. la fin arrive seule, puis les ouvertures
    p := p + 1;
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.closed','evt_na'||p,m,'lost') = 'litige_perdu' AND pg_temp.stripe(p,'dispute.created','evt_nb'||p,m,'warning_needs_response') = 'litige_deja_ouvert'
      AND pg_temp.stripe(p,'dispute.created','evt_nc'||p,m,'needs_response') = 'litige_deja_ouvert', t||'f : dans le desordre');
    PERFORM pg_temp.contestation_est(p, 'perdu '||m||' frais 1500, sorti '||m||', frais dus 1500, coupe true', t||'f : une perte');
    -- g. gagnee, inconnue ici ; puis l'ouverture
    p := p + 1; PERFORM pg_temp.reperer();
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.closed','evt_na'||p,m,'won') = 'litige_gagne' AND pg_temp.stripe(p,'dispute.created','evt_nb'||p,m,'needs_response') = 'litige_deja_ouvert', t||'g : gagnee avant l''ouverture');
    PERFORM essai.vrai(pg_temp.famille(p) LIKE 'solde 0 ; %; coupe false 0 ; doit 0 ; avis aucun', t||'g : rien ne bouge : '||pg_temp.famille(p));
    -- h. ouverte deja perdue
    p := p + 1;
    PERFORM essai.vrai(pg_temp.stripe(p,'dispute.created','evt_na'||p,m,'lost') = 'litige_ouvert' AND pg_temp.stripe(p,'dispute.closed','evt_nb'||p,m,'lost') = 'litige_perdu', t||'h : perdue d''emblee');
    PERFORM pg_temp.contestation_est(p, 'perdu '||m||' frais 1500, sorti '||m||', frais dus 1500, coupe true', t||'h : une perte');
  END LOOP;
END $$;
SELECT pg_temp.renseignement();
-- Jamais compte : renseignement puis perdue, rien ne sort d'un solde, l'acces suit
SELECT pg_temp.compte(50, 4000, 0);
SELECT essai.vrai(pg_temp.stripe(50,'dispute.created','evt_o50',4000,'warning_needs_response') = 'enquete' AND pg_temp.dossier(50)->'issue' = 'null' AND pg_temp.suivi(50)#>'{verification,issue}' = 'null', '7 : un renseignement n''est pas une contestation');
SELECT essai.vrai(pg_temp.stripe(50,'dispute.closed','evt_p50',4000,'lost') = 'litige_perdu' AND pg_temp.sol(50) = 0 AND pg_temp.coupe(50) AND pg_temp.saisir(50, 4000) = 'PV001', '7 : jamais compte, perdue');
SELECT pg_temp.contestation_est(50, 'perdu 4000 frais 1500, sorti 0, frais dus 1500, coupe true', '7 : les frais, une fois');
SELECT pg_temp.etat_est(50, 'rendu 0, compte 0, conteste, solde 0', '7 : le cas est clos');

-- 8. La page de resultat pendant une contestation
SELECT pg_temp.compte(51, 4000, 0);
SELECT essai.vrai(pg_temp.suivi(51)->'verification' ? 'issue' AND NOT EXISTS (SELECT 1 FROM jsonb_each(pg_temp.suivi(51)->'verification') e WHERE e.value <> 'null'), '8 : ouvert sans contestation, tout est vide');
SELECT pg_temp.stripe(51,'dispute.created','evt_o51',4000,'needs_response');
SELECT essai.vrai(v->>'issue' = 'contestation' AND v->>'a_jour' = 'false' AND (v->>'reste_a_payer_mineur')::bigint = du AND v->>'reste_a_payer_devise' = 'USD' AND v->>'frais_mineur' = '0' AND v->'date_limite' = 'null'
  AND pg_temp.dossier(51)->>'issue' = 'contestation' AND pg_temp.coupe(51), '8 : elle dit ce qui reste, sans date : '||v::text) FROM c, LATERAL (SELECT pg_temp.suivi(51)->'verification' AS v) x WHERE n = 51;
SELECT pg_temp.stripe(51,'dispute.closed','evt_g51',4000,'won');
SELECT essai.vrai(pg_temp.suivi(51)#>'{verification,issue}' = 'null' AND pg_temp.dossier(51)->'issue' = 'null', '8 : gagnee, la verification reprend');

-- 8 bis. Chaque cas, chaque contestation : l'issue dite s'accorde avec ce que la page Payer propose
-- Le cas « conteste » est celui d'un paiement ouvert ou compte, conteste et perdu en tout.
CREATE FUNCTION pg_temp.tableau() RETURNS void LANGUAGE plpgsql AS $$
DECLARE cas text; litige text; p int := 60; base text; attendue text; d jsonb; v jsonb; b jsonb; o text; t text; perdue_en_tout boolean;
BEGIN
  FOREACH cas IN ARRAY ARRAY['ouvert','compte','rendu','motif'] LOOP
    FOREACH litige IN ARRAY ARRAY['aucune','enquete','ouverte','gagnee','perdue en tout','perdue en partie'] LOOP
      p := p + 1; t := '8 bis, '||cas||' et contestation '||litige||' : ';
      PERFORM pg_temp.compte(p, 4000, CASE cas WHEN 'compte' THEN 4000 ELSE 0 END);
      IF cas = 'rendu' THEN PERFORM pg_temp.stripe(p,'refunded','evt_q'||p,4000); ELSIF cas = 'motif' THEN PERFORM pg_temp.clore(p); END IF;
      base := nullif(cas, 'ouvert'); perdue_en_tout := litige = 'perdue en tout';
      IF litige = 'enquete' THEN PERFORM pg_temp.stripe(p,'dispute.created','evt_r'||p,4000,'warning_needs_response');
      ELSIF litige <> 'aucune' THEN PERFORM pg_temp.stripe(p,'dispute.created','evt_r'||p,CASE litige WHEN 'perdue en partie' THEN 1000 ELSE 4000 END,'needs_response'); END IF;
      IF litige = 'gagnee' THEN
        PERFORM essai.vrai(pg_temp.dossier(p)->>'issue' = 'contestation', t||'pendant l''examen'), pg_temp.stripe(p,'dispute.closed','evt_s'||p,4000,'won');
      ELSIF litige LIKE 'perdue%' THEN PERFORM pg_temp.stripe(p,'dispute.closed','evt_s'||p,CASE litige WHEN 'perdue en partie' THEN 1000 ELSE 4000 END,'lost'); END IF;
      attendue := CASE WHEN litige = 'ouverte' THEN 'contestation' WHEN litige LIKE 'perdue%' THEN 'contestation_perdue' ELSE base END;
      d := pg_temp.dossier(p); v := pg_temp.suivi(p)->'verification'; o := essai.offre(p);
      PERFORM essai.qui(essai.titulaire(p),'guardian',essai.foyer(p)); EXECUTE 'SET LOCAL ROLE authenticated';
      b := public.recharge_beneficiaires()->0; EXECUTE 'RESET ROLE';
      PERFORM essai.vrai(d->>'issue' IS NOT DISTINCT FROM attendue AND v ? 'issue' AND v->>'issue' IS NOT DISTINCT FROM attendue, t||'issue '||coalesce(d->>'issue','vide')||' et '||coalesce(v->>'issue','vide'));
      PERFORM essai.vrai((attendue IS NULL) = (o = 'rien a payer') AND (attendue IS NULL) = (b->>'aVerifier' IS NOT NULL)
        AND (attendue IS NULL) = (jsonb_array_length(b->'montantsProposes') = 0), t||'la page Payer : '||o||', a verifier '||coalesce(b->>'aVerifier','non'));
      PERFORM essai.vrai(CASE WHEN attendue IS NULL OR attendue LIKE 'contestation%' THEN d->'date_limite' = 'null' AND v->'date_limite' = 'null'
        ELSE d->>'date_limite' = pg_temp.jour(4) AND v->>'date_limite' = pg_temp.jour(4) AND NOT pg_temp.coupe(p) END, t||'date '||coalesce(d->>'date_limite','aucune'));
      PERFORM essai.vrai((d->>'clos_comment' = 'conteste') IS NOT DISTINCT FROM (CASE WHEN cas IN ('ouvert','compte') AND perdue_en_tout THEN true WHEN cas = 'ouvert' THEN NULL ELSE false END), t||'cloture '||coalesce(d->>'clos_comment','aucune'));
      PERFORM essai.vrai(pg_temp.coupe(p) = (litige = 'ouverte' OR litige LIKE 'perdue%'), t||'acces');
    END LOOP;
  END LOOP;
END $$;
SELECT pg_temp.tableau();
-- Une contestation gagnee dont l'ouverture n'est jamais venue ne rend pas un acces coupe pour un impaye
SELECT pg_temp.compte(90, 4000, 0), pg_temp.clore(90), pg_temp.matin(1), pg_temp.matin(5);
SELECT essai.vrai(pg_temp.coupe(90), '8 ter : impaye, coupe');
UPDATE public.paiements_a_verifier SET clos_le = clos_le - interval '10 days' FROM c WHERE c.id = commande_id AND n = 90;
UPDATE public.relances_paiement SET cree_le = cree_le - interval '9 days', jour = jour - 9 WHERE profile_id = essai.eleve(90) AND action = 'rappel';
SELECT pg_temp.stripe(90,'dispute.closed','evt_t90',4000,'won');
SELECT pg_temp.matin(0);
SELECT essai.vrai(pg_temp.coupe(90), '8 ter : il le reste');

-- 9. « Peut-etre compte deux fois » : jusqu'a paiement.delai_jours apres la fin du mois, pas apres
SELECT pg_temp.compte(52, 4000, 4000), pg_temp.saisir(52, 4000, 'virement');
CREATE FUNCTION pg_temp.saisie_le(p_jour date) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  UPDATE public.paiements_saisis SET saisi_le = p_jour::timestamp AT TIME ZONE private.bf1_fuseau_comptable() + interval '12 hours'
   WHERE profile_id = essai.eleve(52) AND reference = 'virement';
  RETURN pg_temp.dossier(52)->>'double_possible_mineur';
END $$;
SELECT essai.vrai(pg_temp.saisie_le(essai.suivant() + 3) = '4000', '9 : quatre jours apres la fin du mois, signalee');
SELECT essai.vrai(pg_temp.saisie_le(essai.suivant() + 4) = '0', '9 : le lendemain, muette');
UPDATE public.commandes_recharge_allocations SET mois_debut = essai.suivant() FROM c WHERE c.id = commande_id AND n = 52;
SELECT essai.vrai(pg_temp.saisie_le(essai.suivant() + 4) = '4000', '9 : un paiement pour le mois suivant garde ce mois entier');
SELECT essai.vrai((SELECT count(*) FROM private.notifications_echecs) = 0, 'aucun avis perdu');
\o
SELECT 'PAIEMENT A VERIFIER, RETOURS : scenarios verts' AS resultat;
ROLLBACK;
