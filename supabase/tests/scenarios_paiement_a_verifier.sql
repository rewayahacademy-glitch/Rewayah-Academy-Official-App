-- PAIEMENT A VERIFIER (25/12/2026), migrations 20261226390220 (la sortie) et 390225 (le blocage).
--   1. bloque : les enfants du paiement n'ont rien a payer, le frere hors du paiement paie ; formulaires deja ouverts ;
--   2. rendu : en deux fois, avis doubles et en desordre, remboursement refuse apres coup, puis refait ;
--   3. compte : reference du paiement, jamais plus que le reste, jamais une autre famille ; puis rendu quand meme ;
--   4. clos avec un motif : la direction seule ;   5. autre devise ;   6. acces, rappels, demande de payer ;
--   7. frais de famille ;   8. la banque refuse, puis encaisse une autre somme.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(1,9) n;
SELECT essai.creer_eleve(1,2,'doit','ordinaire'), essai.creer_eleve(1,3,'doit','ordinaire'), essai.creer_eleve(7,2,'a_jour','ordinaire');
CREATE TEMP TABLE c(n int PRIMARY KEY, id uuid, reference text);
GRANT SELECT ON c TO authenticated, service_role;
CREATE FUNCTION pg_temp.ouvrir(n int, p_choix jsonb) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record;
BEGIN
  SELECT * INTO a FROM essai.ouvrir(n, essai.recap(n, p_choix), 'cs_v_'||n);
  PERFORM essai.vrai(a.dit = 'formulaire ouvert', 'fixture : formulaire ouvert, foyer '||n||' : '||a.dit);
  INSERT INTO c SELECT n, id, reference FROM public.commandes_recharge WHERE id = a.c;
END $$;
-- Stripe encaisse p_somme au lieu de la somme demandee.
CREATE FUNCTION pg_temp.encaisser(p int, p_somme bigint, p_devise text DEFAULT 'usd') RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.recharge_evenement_stripe('evt_v_'||p,'checkout.session.completed','live',(SELECT id FROM c WHERE n=p),'cs_v_'||p,'pi_cs_v_'||p,'paid',p_somme,p_devise);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.rendre(p int, p_cumul bigint, p_evt text, p_devise text DEFAULT 'usd') RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_evenement_stripe(p_evt,'charge.refunded','live','pi_cs_v_'||p,p_cumul,p_devise);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.refuser(p int, p_somme bigint, p_re text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_echec_stripe('evt_'||p_re,'refund.failed','live',p_re,'pi_cs_v_'||p,p_somme,'usd','failed','lost_or_stolen_card');
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
-- « recu 1.00, rendu 0.00, compte 0.00, ouvert »
CREATE FUNCTION pg_temp.cas(p int) RETURNS text LANGUAGE sql AS $$
  SELECT 'recu '||coalesce(recu_mineur::text,'?')||', rendu '||rendu_mineur||', compte '||compte_mineur||', '||coalesce(clos_comment,'ouvert')
    FROM public.paiements_a_verifier JOIN c ON c.id = commande_id WHERE c.n = p $$;
CREATE FUNCTION pg_temp.cas_est(p int, p_attendu text, p_dit text) RETURNS void LANGUAGE sql AS $$
  SELECT essai.vrai(pg_temp.cas(p) = p_attendu, p_dit||' : '||coalesce(pg_temp.cas(p),'aucune ligne')) $$;
-- La direction (ou une autre personne) saisit un paiement recu ; rend « ok » ou le refus.
CREATE FUNCTION pg_temp.saisir(p int, p_somme bigint, p_ref text, p_devise text DEFAULT 'USD') RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM public.enregistrer_paiement(essai.eleve(p),p_somme,p_devise,p_ref,gen_random_uuid());
  EXECUTE 'RESET ROLE';
  RETURN 'ok';
EXCEPTION WHEN OTHERS THEN EXECUTE 'RESET ROLE'; RETURN SQLERRM;
END $$;
CREATE FUNCTION pg_temp.clore(p int, p_motif text, p_qui uuid DEFAULT 'a0000000-0000-4000-8000-000000000001', p_role text DEFAULT 'admin')
RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui(p_qui, p_role, CASE WHEN p_role IN ('guardian','student') THEN essai.foyer(p) END);
  EXECUTE CASE WHEN p_role = 'anon' THEN 'SET LOCAL ROLE anon' ELSE 'SET LOCAL ROLE authenticated' END;
  v := public.paiement_a_verifier_clore((SELECT id FROM c WHERE n=p), p_motif);
  EXECUTE 'RESET ROLE';
  RETURN CASE WHEN (v->>'nouveau')::boolean THEN 'clos' ELSE 'deja clos' END;
EXCEPTION WHEN OTHERS THEN EXECUTE 'RESET ROLE'; RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.page(n int, k int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui(essai.titulaire(n),'guardian',essai.foyer(n));
  EXECUTE 'SET LOCAL ROLE authenticated';
  SELECT e INTO v FROM jsonb_array_elements(public.recharge_beneficiaires()) e WHERE e->>'id' = essai.eleve(n,k)::text;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.avis(p int, p_evt text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications WHERE destinataire = essai.titulaire(p) AND evenement = p_evt $$;

-- 1. Deux enfants dans le paiement, un frere dehors. Avant : une page restee ouverte, et un formulaire deja ouvert.
SELECT pg_temp.ouvrir(1, essai.choix(1,1)||essai.choix(1,2));
-- Un seul formulaire ouvert par foyer : le premier est perime sans nouvelle de Stripe, la famille en ouvre un second.
UPDATE public.commandes_recharge SET etat = 'stale' FROM c WHERE c.id = commandes_recharge.id AND n = 1;
CREATE TEMP TABLE avant AS SELECT essai.recap(1, essai.choix(1,1)) AS page, (essai.ouvrir(1, essai.recap(1, essai.choix(1,2)), 'cs_deja')).c AS deja;
SELECT essai.vrai(pg_temp.encaisser(1, 100) = 'montant_incoherent', '1 : une autre somme est encaissee');
SELECT pg_temp.cas_est(1, 'recu 100, rendu 0, compte 0, ouvert', '1 : ce que Stripe a recu est garde');
SELECT essai.vrai(essai.solde(1,1) = 0 AND essai.solde(1,2) = 0, '1 : rien n''est credite tout seul');
SELECT essai.vrai(essai.offre(1,1) = 'rien a payer' AND essai.offre(1,2) = 'rien a payer', '1 : les deux enfants n''ont rien a payer');
SELECT essai.vrai(pg_temp.page(1,k)->'options' = '[]' AND pg_temp.page(1,k)->'montantsProposes' = '[]'
  AND pg_temp.page(1,k)#>>'{aVerifier,reference}' = (SELECT reference FROM c WHERE n=1)
  AND (pg_temp.page(1,k)#>'{aVerifier,recu}') IS NOT NULL AND pg_temp.page(1,k)#>>'{limite,code}' IS DISTINCT FROM 'rien_a_payer',
  '1 : la page dit pourquoi, enfant '||k) FROM generate_series(1,2) k;
SELECT essai.vrai((essai.ouvrir(1, page, 'cs_page')).dit LIKE 'REFUS a la commande%', '1 : la page restee ouverte ne paie plus') FROM avant;
SELECT essai.vrai(essai.payer(deja, 'cs_deja') = 'credite', '1 : le formulaire deja ouvert, paye la bonne somme, est credite') FROM avant;
SELECT essai.vrai(private.fac_deja_paye(essai.eleve(1,2)), '1 : sur le compte de cet enfant');
SELECT essai.vrai(essai.offre(1,1) = 'rien a payer' AND pg_temp.cas(1) LIKE '%ouvert',
  '1 : ce paiement ne regle pas l''autre');
SELECT essai.vrai(essai.offre(1,3) <> 'rien a payer' AND pg_temp.page(1,3)->'aVerifier' = 'null', '1 : le frere hors du paiement peut payer');
SELECT essai.regler(1, 'cs_frere', 3);
SELECT essai.vrai(private.fac_deja_paye(essai.eleve(1,3)), '1 : et son paiement est credite');

-- 2. Rendu par la direction dans Stripe
SELECT pg_temp.ouvrir(2, essai.choix(2)), essai.vrai(pg_temp.encaisser(2, 100) = 'montant_incoherent', '2 : encaisse');
SELECT essai.vrai(pg_temp.rendre(2, 40, 'evt_r2a') = 'rembourse', '2 : premiere part');
SELECT pg_temp.cas_est(2, 'recu 100, rendu 40, compte 0, ouvert', '2 : une part rendue ne ferme pas');
SELECT essai.vrai(pg_temp.rendre(2, 100, 'evt_r2b') = 'rembourse', '2 : le reste');
SELECT pg_temp.cas_est(2, 'recu 100, rendu 100, compte 0, rendu', '2 : tout est rendu, le cas se ferme');
SELECT essai.vrai(pg_temp.rendre(2, 100, 'evt_r2b') = 'doublon' AND pg_temp.rendre(2, 40, 'evt_r2c') = 'deja_rembourse',
  '2 : le meme avis deux fois, et un avis plus ancien, ne changent rien');
SELECT pg_temp.cas_est(2, 'recu 100, rendu 100, compte 0, rendu', '2 : toujours ferme');
SELECT essai.vrai(pg_temp.avis(2, 'remboursement_effectue') = 2, '2 : la famille est prevenue de chaque remboursement');
SELECT essai.vrai(essai.solde(2) = 0 AND essai.offre(2) <> 'rien a payer', '2 : aucun solde ne bouge, le mois redevient payable');
SELECT essai.vrai(pg_temp.refuser(2, 100, 're_2') = 'echec_note', '2 : la banque refuse le remboursement');
SELECT pg_temp.cas_est(2, 'recu 100, rendu 0, compte 0, ouvert', '2 : le cas se rouvre');
SELECT essai.vrai(essai.offre(2) = 'rien a payer', '2 : et ne se paie de nouveau pas deux fois');
SELECT pg_temp.rendre(2, 100, 'evt_r2d');
SELECT pg_temp.cas_est(2, 'recu 100, rendu 0, compte 0, ouvert', '2 : un avis en retard ne le referme pas');
SELECT essai.vrai(pg_temp.rendre(2, 250, 'evt_r2e') = 'rembourse', '2 : rendu de nouveau, jamais note au-dela du recu');
SELECT pg_temp.cas_est(2, 'recu 100, rendu 100, compte 0, rendu', '2 : ferme pour de bon');
-- Le refus arrive avant l'avis du remboursement
SELECT pg_temp.ouvrir(3, essai.choix(3)), pg_temp.encaisser(3, 100), pg_temp.refuser(3, 100, 're_3'), pg_temp.rendre(3, 100, 'evt_r3');
SELECT pg_temp.cas_est(3, 'recu 100, rendu 0, compte 0, ouvert', '2 : refus arrive en premier');
-- L'avis d'une autre devise n'est pas compte
SELECT essai.vrai(pg_temp.rendre(3, 200, 'evt_r3e', 'eur') = 'devise_differente', '2 : autre devise');

-- 3. Compte sur le solde, avec la reference du paiement
SELECT pg_temp.ouvrir(4, essai.choix(4)), pg_temp.encaisser(4, 1000);
SELECT essai.vrai(pg_temp.saisir(5, 100, (SELECT reference FROM c WHERE n=4)) LIKE '%autre famille%', '3 : la reference d''une autre famille est refusee');
SELECT essai.vrai(pg_temp.saisir(4, 600, 'Stripe '||lower(reference)) = 'ok', '3 : une part est comptee') FROM c WHERE n=4;
SELECT pg_temp.cas_est(4, 'recu 1000, rendu 0, compte 600, ouvert', '3 : le reste demeure');
SELECT essai.vrai(pg_temp.saisir(4, 600, reference) LIKE 'plus que ce qui reste%', '3 : jamais plus que le reste') FROM c WHERE n=4;
SELECT essai.vrai(pg_temp.saisir(4, 400, reference) = 'ok', '3 : le reste est compte') FROM c WHERE n=4;
SELECT pg_temp.cas_est(4, 'recu 1000, rendu 0, compte 1000, compte', '3 : tout est compte, le cas se ferme');
SELECT essai.vrai((SELECT clos_par FROM public.paiements_a_verifier JOIN c ON c.id=commande_id WHERE n=4) = 'a0000000-0000-4000-8000-000000000001', '3 : par qui');
SELECT essai.vrai((SELECT sum(amount_minor) FROM public.wallet_entries WHERE beneficiaire_id=essai.eleve(4) AND reference_type='credit') = 1000, '3 : 1000 credites, pas plus');
SELECT essai.vrai(pg_temp.saisir(4, 100, reference) LIKE '%deja verifie%', '3 : un cas ferme ne se compte plus') FROM c WHERE n=4;
SELECT essai.vrai(pg_temp.saisir(4, 100, 'virement du mois') = 'ok', '3 : une saisie ordinaire passe comme avant');
SELECT essai.vrai(essai.offre(4) <> 'rien a payer', '3 : la famille paie ce qui manque');
-- Rendu quand meme : la somme sort seule du solde, il ne reste rien a regler
SELECT pg_temp.rendre(4, 1000, 'evt_r4');
SELECT pg_temp.cas_est(4, 'recu 1000, rendu 1000, compte 0, compte', '3 : compte et rendu, tout est sorti');
SELECT essai.vrai(essai.solde(4) = 100 AND pg_temp.clore(4, 'repris sur le solde') = 'deja clos', '3 : seule la saisie ordinaire reste');

-- 4. Clos avec un motif
SELECT pg_temp.ouvrir(5, essai.choix(5)), pg_temp.encaisser(5, 100);
INSERT INTO auth.users(id,email) VALUES ('ac000000-0000-4000-8000-000000000001','cpt@test.invalid');
INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender)
VALUES ('ac000000-0000-4000-8000-000000000001','ES-CPT-0001','accountant','Compta','ES','active','female');
SELECT essai.vrai(pg_temp.clore(5, 'je ferme ce cas', q, r) = '42501', '4 : refuse a '||r)
  FROM (VALUES (essai.titulaire(5),'guardian'),(essai.second(5),'guardian'),(essai.eleve(5),'student'),(essai.prof(5),'teacher'),
               ('ac000000-0000-4000-8000-000000000001'::uuid,'accountant'),(NULL,'anon')) x(q,r);
SELECT essai.vrai(pg_temp.clore(5, '   ab  ') = '22023' AND pg_temp.clore(5, NULL) = '22023', '4 : un motif est obligatoire');
SELECT pg_temp.cas_est(5, 'recu 100, rendu 0, compte 0, ouvert', '4 : rien n''est clos sans la direction');
SELECT essai.vrai(pg_temp.clore(5, 'rendu en especes') = 'clos' AND pg_temp.clore(5, 'autre motif') = 'deja clos', '4 : clos une fois');
SELECT essai.vrai(clos_motif = 'rendu en especes' AND clos_par = 'a0000000-0000-4000-8000-000000000001' AND clos_le IS NOT NULL,
  '4 : qui, quand, pourquoi') FROM public.paiements_a_verifier JOIN c ON c.id=commande_id WHERE n=5;
SELECT essai.vrai(EXISTS (SELECT 1 FROM public.audit_logs a JOIN c ON c.id::text = a.row_id AND n=5 WHERE a.action = 'paiement_a_verifier_clos'
  AND a.actor = 'a0000000-0000-4000-8000-000000000001'), '4 : journal');
SELECT essai.vrai(essai.offre(5) <> 'rien a payer' AND essai.solde(5) = 0, '4 : le mois redevient payable, rien n''est credite');

-- 5. Une autre devise : ni compte, ni ferme tout seul
SELECT pg_temp.ouvrir(6, essai.choix(6)), pg_temp.encaisser(6, 5500, 'eur');
SELECT essai.vrai(pg_temp.saisir(6, 5500, reference) LIKE '%autre devise%', '5 : ne se compte pas') FROM c WHERE n=6;
SELECT essai.vrai(pg_temp.rendre(6, 5500, 'evt_r6', 'eur') = 'rembourse', '5 : rendu note');
SELECT pg_temp.cas_est(6, 'recu 5500, rendu 5500, compte 0, ouvert', '5 : la direction clot elle-meme');
SELECT essai.vrai(pg_temp.clore(6, 'rendu en euros') = 'clos', '5 : clos');

-- 6. Acces, rappels, demande de payer
SELECT pg_temp.ouvrir(8, essai.choix(8));
INSERT INTO public.acces_suspensions_paiement(profile_id, facture_id, jour)
SELECT profile_id, id, private.fac_aujourdhui() FROM public.factures_mensuelles WHERE profile_id = essai.eleve(8) AND mois = essai.mois();
SELECT pg_temp.encaisser(8, 100);
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(8) AND retabli_le IS NULL), '6 : l''acces coupe est rendu');
SELECT essai.vrai(pg_temp.avis(8, 'acces_retabli_paiement') = 0, '6 : sans dire que le paiement est recu');
-- Un enfant entre en classe : le premier paiement ne se demande pas s'il est en cours de verification.
INSERT INTO public.app_config(key, value) VALUES ('paiement.premier_avant_cours', 'true') ON CONFLICT (key) DO UPDATE SET value = 'true';
-- 31/12/2026 : le delai part de l'allumage ; ici, le reglage est allume depuis longtemps.
UPDATE public.app_config SET value = to_jsonb(now() - interval '60 days') WHERE key = 'paiement.premier_avant_cours_depuis';
SELECT essai.creer_eleve(3,2,'demande','ordinaire');
INSERT INTO public.commandes_recharge_allocations(commande_id, rang, profile_id, montant_mineur, formule, dette_mineur)
SELECT id, 2, essai.eleve(3,2), 5060, 'libre', 0 FROM c WHERE n = 3;
CREATE TEMP TABLE rappels AS SELECT pg_temp.avis(3,'paiement_relance') AS n;
INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES (essai.classe(3,1), essai.eleve(3,2));
SELECT essai.vrai(pg_temp.avis(3,'paiement_relance') = n, '6 : aucun rappel a l''entree en classe') FROM rappels;
SELECT essai.creer_eleve(3,3,'doit','ordinaire');
SELECT essai.vrai(pg_temp.avis(3,'paiement_relance') > n, '6 : la soeur hors du paiement recoit le sien') FROM rappels;
CREATE FUNCTION pg_temp.demander(p int) RETURNS int LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin'); EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.demander_paiement_maintenant(essai.eleve(p)); EXECUTE 'RESET ROLE';
  RETURN (v->>'avertis')::int;
END $$;
SELECT essai.vrai(pg_temp.demander(8) = 0 AND pg_temp.demander(9) > 0, '6 : la direction ne redemande pas ce paiement');
-- Un rappel d'avant, une facture ancienne : la coupure serait due.
SET LOCAL session_replication_role = replica;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '40 days' WHERE profile_id IN (essai.eleve(8), essai.eleve(9));
SET LOCAL session_replication_role = origin;
SELECT essai.vrai(private.fac_etat_paiement(essai.eleve(8)) = 'a_payer' AND private.fac_etat_paiement(essai.eleve(9)) = 'en_retard',
  '6 : pas « en retard » pendant la verification');
INSERT INTO public.relances_paiement (facture_id, profile_id, action, jours_avant, jour)
SELECT id, profile_id, 'relance', 0, mois FROM public.factures_mensuelles WHERE profile_id IN (essai.eleve(8), essai.eleve(9)) AND mois = essai.mois()
-- La demande de payer ci-dessus a deja ecrit un rappel date du jour : il est mis au 1er du mois, sinon, des le 26, la coupure n'est plus due le 28.
ON CONFLICT (facture_id, jours_avant) WHERE action = 'relance' DO UPDATE SET jour = excluded.jour;
CREATE FUNCTION pg_temp.coupe(p int) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  PERFORM private.fac_traiter_relances((essai.mois() + interval '27 days')::date);
  RETURN EXISTS (SELECT 1 FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(p) AND retabli_le IS NULL);
END $$;
SELECT essai.vrai(NOT pg_temp.coupe(8), '6 : jamais coupe pendant la verification');
SELECT essai.vrai(pg_temp.coupe(9), '6 : une famille qui n''a pas paye est coupee comme avant');
SELECT essai.vrai(pg_temp.clore(8, 'somme gardee ailleurs') = 'clos' AND NOT pg_temp.coupe(8), '6 : clos, le delai de paiement commence');
UPDATE public.paiements_a_verifier SET clos_le = now() - interval '30 days' FROM c WHERE c.id = commande_id AND n = 8;
SELECT essai.vrai(pg_temp.coupe(8), '6 : passe ce delai, la regle ordinaire reprend');

-- 7. Des frais de famille dans le paiement : ils ne sont pas demandes deux fois, le frere peut payer d'avance
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif) VALUES (essai.foyer(7), 1500, 'USD', 'frais_contestation_perdue');
SELECT pg_temp.ouvrir(7, essai.choix(7,1));
UPDATE public.commandes_recharge x SET dette_famille_mineur = d.montant_mineur, dettes_famille_ids = ARRAY[d.id]
  FROM c, public.dettes_famille d WHERE c.n = 7 AND x.id = c.id AND d.household_id = essai.foyer(7)
   AND x.dettes_famille_ids IS DISTINCT FROM ARRAY[d.id];
CREATE FUNCTION pg_temp.frais() RETURNS bigint LANGUAGE sql AS $$ SELECT total FROM private.dette_famille_ouvertes(essai.foyer(7),'USD') $$;
SELECT essai.vrai(pg_temp.frais() = 1500, '7 : avant, les frais sont demandes');
-- La soeur a une page ouverte avec ces memes frais, d'avant l'encaissement.
CREATE TEMP TABLE soeur AS SELECT essai.commande(7, essai.recap(7, essai.choix(7,2))) AS id;
SELECT essai.vrai((SELECT dette_famille_mineur FROM public.commandes_recharge WHERE id = soeur.id) = 1500, '7 : sa commande porte les frais') FROM soeur;
SELECT pg_temp.encaisser(7, 100);
SELECT essai.vrai(NOT private.rch_commande_payable(id), '7 : son formulaire ne s''ouvre plus avec ces frais') FROM soeur;
SELECT essai.creer_eleve(7,3,'demande','ordinaire');  -- un enfant, une demande : ces frais deja verses ne bloquent rien
SELECT essai.vrai(pg_temp.frais() = 0, '7 : ils ne sont plus demandes');
SELECT essai.qui(essai.titulaire(7),'guardian',essai.foyer(7));
SELECT essai.vrai((public.ma_dette_famille()->>'a_verifier')::boolean, '7 : la famille lit qu''ils sont a verifier');
-- D'autres frais, eux, restent dus et se paient avec l'avance.
INSERT INTO public.dettes_famille (household_id, montant_mineur, devise, motif) VALUES (essai.foyer(7), 500, 'USD', 'frais_contestation_perdue');
SELECT essai.regler(7, 'cs_f7', 2);
SELECT essai.vrai(EXISTS (SELECT 1 FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(7,2)), '7 : la soeur paie d''avance');
SELECT essai.vrai(pg_temp.clore(7, 'somme rendue') = 'clos' AND pg_temp.frais() = 1500, '7 : clos, ils sont de nouveau demandes');

-- 8. La banque refuse, puis encaisse une autre somme
SELECT pg_temp.ouvrir(9, essai.choix(9));
SELECT essai.evenement(id, 'checkout.session.async_payment_failed', 'cs_v_9') FROM c WHERE n=9;
SELECT essai.vrai(etat = 'failed', '8 : refuse par la banque') FROM public.commandes_recharge JOIN c USING (id) WHERE n=9;
SELECT essai.vrai(essai.offre(9) <> 'rien a payer', '8 : refuse, le mois reste a payer');
SELECT essai.vrai(pg_temp.encaisser(9, 100) = 'montant_incoherent', '8 : puis encaisse autrement');
SELECT pg_temp.cas_est(9, 'recu 100, rendu 0, compte 0, ouvert', '8 : a verifier');
SELECT essai.vrai(essai.offre(9) = 'rien a payer', '8 : et rien n''est demande deux fois');

-- Personne ne lit ni n'ecrit la table hors du serveur
SELECT essai.vrai(NOT has_table_privilege(r, 'public.paiements_a_verifier', 'SELECT,INSERT,UPDATE'), 'table fermee a '||r)
  FROM unnest(ARRAY['anon','authenticated','service_role']) r;
SELECT essai.vrai(NOT has_function_privilege('anon', 'public.paiement_a_verifier_clore(uuid,text)', 'EXECUTE'), 'cloture fermee sans compte');
\o
SELECT 'PAIEMENT A VERIFIER : scenarios verts' AS resultat;
ROLLBACK;
