-- PAIEMENT S2b (24/12/2026) : demander, decider, rendre. Foyers fictifs, transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
\ir _paiement_fixtures.sql

CREATE FUNCTION essai.suivie(n int, k int, p_no int, p_mois date DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid; v_d timestamptz := coalesce(p_mois, essai.mois()) + interval '36 hours' + make_interval(hours => 2 * p_no);
BEGIN
  EXECUTE 'SET LOCAL session_replication_role = replica';
  INSERT INTO public.sessions(teacher_id, started_at, ended_at) VALUES (essai.prof(n,k), v_d, v_d + interval '1 hour') RETURNING id INTO v;
  INSERT INTO public.session_participants(session_id, profile_id, role, entered_at) VALUES (v, essai.eleve(n,k), 'student', v_d);
  EXECUTE 'SET LOCAL session_replication_role = origin';
  RETURN v;
END $$;
CREATE FUNCTION essai.vieillir(c uuid, p_jours int) RETURNS void LANGUAGE sql AS $$
  UPDATE public.commandes_recharge SET confirme_le = confirme_le - make_interval(days => p_jours), cree_le = cree_le - make_interval(days => p_jours) WHERE id = c $$;
CREATE TEMP TABLE q(cle text PRIMARY KEY, c uuid);
CREATE FUNCTION essai.c(p text) RETURNS uuid LANGUAGE sql AS $$ SELECT c FROM q WHERE cle = p $$;
-- L'identifiant du paiement d'un eleve dans une commande.
CREATE FUNCTION essai.p(p text, n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$
  SELECT entry_id FROM public.commandes_recharge_allocations WHERE commande_id = essai.c(p) AND profile_id = essai.eleve(n,k) $$;
-- Un appel, comme l'application : la reponse, ou « CODE [detail] ». Un refus n'ecrit rien.
CREATE FUNCTION essai.appel(p_qui uuid, p_role text, p_foyer uuid, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_d text;
BEGIN
  PERFORM essai.qui(p_qui, p_role, p_foyer);
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated';
    EXECUTE p_sql INTO v;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_d = PG_EXCEPTION_DETAIL;
    IF SQLSTATE IN ('42703', '42883', '42P01', '42601', '23514', '23505') THEN RAISE; END IF;
    v := jsonb_build_object('refus', SQLSTATE, 'detail', v_d);
  END;
  RETURN v;
END $$;
CREATE FUNCTION essai.famille(n int, p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT essai.appel(essai.titulaire(n), 'guardian', essai.foyer(n), p_sql) $$;
CREATE FUNCTION essai.direction(p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, p_sql) $$;
CREATE FUNCTION essai.demander(n int, p bigint, p_raison text, p_mot text DEFAULT NULL, p_cle uuid DEFAULT gen_random_uuid()) RETURNS jsonb LANGUAGE sql AS $$
  SELECT essai.famille(n, format('SELECT public.remboursement_demander(%s,%L,%L,%L)', p, p_raison, p_mot, p_cle)) $$;
CREATE FUNCTION essai.decider(p_d uuid, p_quoi text, p_montant bigint DEFAULT NULL, p_reste boolean DEFAULT NULL, p_motif text DEFAULT NULL, p_ref text DEFAULT NULL, p_cle uuid DEFAULT gen_random_uuid()) RETURNS jsonb LANGUAGE sql AS $$
  SELECT essai.direction(format('SELECT public.remboursement_demande_decider(%L,%L,%L,%L,%L,%L,%L)', p_d, p_quoi, p_montant, p_reste, p_motif, p_ref, p_cle)) $$;
-- Onze minutes passent sur les gestes de ce paiement : un second geste, voulu, redevient possible.
CREATE FUNCTION essai.vieillir(p bigint) RETURNS void LANGUAGE sql AS $$
  UPDATE public.remboursements_demandes SET demande_le = demande_le - interval '11 minutes'
   WHERE id IN (SELECT remboursement_id FROM public.demandes_remboursement WHERE entry_id = p);
  UPDATE public.demandes_remboursement SET decide_le = decide_le - interval '11 minutes' WHERE entry_id = p AND decide_le IS NOT NULL $$;
CREATE FUNCTION essai.rendre(p bigint, p_montant bigint, p_raison text, p_mot text DEFAULT NULL, p_reste boolean DEFAULT NULL, p_ref text DEFAULT NULL, p_cle uuid DEFAULT gen_random_uuid()) RETURNS jsonb LANGUAGE sql AS $$
  SELECT essai.direction(format('SELECT public.remboursement_rendre(%s,%L,%L,%L,%L,%L,%L)', p, p_montant, p_raison, p_mot, p_reste, p_ref, p_cle)) $$;
CREATE FUNCTION essai.raison(p jsonb, p_code text) RETURNS jsonb LANGUAGE sql AS $$ SELECT r FROM jsonb_array_elements(p -> 'raisons') r WHERE r ->> 'code' = p_code $$;
CREATE FUNCTION essai.en_classe(n int, k int DEFAULT 1) RETURNS boolean LANGUAGE sql AS $$ SELECT EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id = essai.eleve(n,k) AND left_at IS NULL) $$;
CREATE FUNCTION essai.avis(p_qui uuid, p_etat text) RETURNS int LANGUAGE sql AS $$
  SELECT count(*)::int FROM public.notifications WHERE destinataire = p_qui AND evenement = 'remboursement_demande' AND (params ->> 'etat') IS NOT DISTINCT FROM p_etat $$;
-- L'argent part et arrive : la fonction Edge note l'envoi, Stripe confirme.
CREATE FUNCTION essai.arrive(p_c uuid, p_montant bigint, p_id text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.remboursement_resultat_stripe(d.id, 're_' || p_id, NULL) FROM (SELECT id FROM public.remboursements_demandes WHERE commande_id = p_c AND etat = 'confirmee') d;
  EXECUTE 'RESET ROLE';
  v := essai.rembourser(p_c, p_montant, p_id);
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.remboursement_solder_stripe('re_' || p_id);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION essai.banque_refuse(p_c uuid, p_montant bigint, p_id text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; k public.commandes_recharge;
BEGIN
  SELECT * INTO k FROM public.commandes_recharge WHERE id = p_c;
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_echec_stripe('evt_x_' || p_id, 'refund.failed', k.environnement, 're_' || p_id, k.paiement_prestataire, p_montant, 'usd', 'failed', 'expired_or_canceled_card');
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION essai.fin() RETURNS date LANGUAGE sql AS $$ SELECT (essai.suivant() - 1)::date $$;
-- Le mois commence est paye, rien n'est a payer, le solde est a zero, l'acces est ouvert, aucune relance.
CREATE FUNCTION essai.paye(n int) RETURNS boolean LANGUAGE sql AS $$
  SELECT essai.solde(n) = 0 AND EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n) AND mois = essai.mois() AND statut = 'financee' AND total_mineur > 0)
     AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n) AND statut = 'a_financer')
     AND NOT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(n))
     AND NOT EXISTS (SELECT 1 FROM public.relances_paiement WHERE profile_id = essai.eleve(n)) $$;
CREATE FUNCTION essai.gestes(n int) RETURNS bigint LANGUAGE sql AS $$
  SELECT coalesce(sum(w.amount_minor),0)::bigint FROM public.wallet_entries w JOIN public.demandes_remboursement d ON d.id = w.reference_id AND w.reference_type = 'adjustment' WHERE d.profile_id = essai.eleve(n) $$;
CREATE TEMP TABLE r(cle text PRIMARY KEY, v jsonb);
CREATE FUNCTION essai.r(p text) RETURNS jsonb LANGUAGE sql AS $$ SELECT v FROM r WHERE cle = p $$;
CREATE FUNCTION essai.rid(p text) RETURNS uuid LANGUAGE sql AS $$ SELECT (v ->> 'id')::uuid FROM r WHERE cle = p $$;
-- La demande, telle que la famille la lit dans sa liste.
CREATE FUNCTION essai.lue(n int, p text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM jsonb_array_elements(essai.famille(n, 'SELECT public.mes_demandes_remboursement()')) x WHERE x ->> 'id' = essai.r(p) ->> 'id' $$;
SELECT essai.creer_foyer(n) FROM generate_series(1,62) n;

-- ------------------------------------------------------------------
-- 1. Dans les 14 jours : la famille lit la somme, demande, la direction accepte, l'eleve sort, l'argent part
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(1,1,'doit','ordinaire');
INSERT INTO q SELECT 'a', essai.regler(1,'cs_s2b_1');
SELECT essai.suivie(1,1,i) FROM generate_series(1,2) i;
INSERT INTO r SELECT 'prevoir1', essai.famille(1, format('SELECT public.remboursement_prevoir(%s)', essai.p('a',1)));
SELECT essai.vrai(essai.r('prevoir1') ->> 'dansDelai' = 'true' AND essai.raison(essai.r('prevoir1'),'retractation') #>> '{montant,mineur}' = '4654'
  AND essai.raison(essai.r('prevoir1'),'retractation') ->> 'classe' = 'sort' AND essai.raison(essai.r('prevoir1'),'retractation') -> 'articles' = '[7]'
  AND (essai.raison(essai.r('prevoir1'),'retractation') ->> 'seancesSuivies')::int = 2, '1 : la famille lit la somme, l''article et la sortie avant de demander : ' || essai.r('prevoir1')::text);
SELECT essai.vrai(essai.raison(essai.r('prevoir1'),'pas_commence') ->> 'cause' = 'cours_commences'
  AND essai.raison(essai.r('prevoir1'),'double') ->> 'cause' = 'un_seul_paiement'
  AND essai.raison(essai.r('prevoir1'),'mauvaise_somme') ->> 'cause' = 'somme_conforme'
  AND essai.raison(essai.r('prevoir1'),'arret') ->> 'cause' = 'mois_commence'
  AND essai.raison(essai.r('prevoir1'),'autre') -> 'montant' = 'null'::jsonb AND essai.raison(essai.r('prevoir1'),'autre') ->> 'droit' = 'false'
  AND essai.raison(essai.r('prevoir1'),'academie_arrete') IS NULL
  AND essai.r('prevoir1') -> 'jamais' = '[{"code": "seance_manquee", "articles": [10]}, {"code": "seance_annulee", "articles": [10]}]'::jsonb,
  '1 : chaque raison dit ce que le contrat prevoit');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.demandes_remboursement), '1 : regarder n''ecrit rien');
-- Acces.
SELECT essai.vrai(essai.appel(essai.second(1),'guardian',essai.foyer(1), format('SELECT public.remboursement_prevoir(%s)', essai.p('a',1))) ->> 'refus' = '42501', '1 : le second parent est refuse');
SELECT essai.vrai(essai.appel(essai.eleve(1),'student',essai.foyer(1), format('SELECT public.remboursement_prevoir(%s)', essai.p('a',1))) ->> 'refus' = '42501', '1 : un enfant est refuse');
SELECT essai.vrai(essai.appel(essai.eleve(1),'student',essai.foyer(1), 'SELECT public.mes_demandes_remboursement()') ->> 'refus' = '42501', '1 : un enfant ne lit aucune demande');
SELECT essai.vrai(essai.appel(essai.prof(1),'teacher',NULL, format('SELECT public.remboursement_demander(%s,NULL,NULL,gen_random_uuid())', essai.p('a',1))) ->> 'refus' = '42501', '1 : un enseignant est refuse');
SELECT essai.vrai(essai.demander(2, essai.p('a',1), 'retractation') ->> 'refus' = '42501', '1 : une autre famille est refusee');
SELECT essai.vrai(essai.famille(1, format('SELECT public.remboursement_rendre(%s,1,NULL,NULL,NULL,NULL,gen_random_uuid())', essai.p('a',1))) ->> 'refus' = '42501', '1 : une famille ne rend rien elle-meme');
-- Sans raison dans les 14 jours : une annulation. Deux clics, deux cles : une demande.
INSERT INTO r SELECT 'd1', essai.demander(1, essai.p('a',1), NULL);
SELECT essai.vrai(essai.r('d1') ->> 'raison' = 'retractation' AND essai.r('d1') ->> 'etat' = 'demandee' AND essai.r('d1') #>> '{montant,mineur}' = '4654', '1 : demande : ' || essai.r('d1')::text);
SELECT essai.vrai(essai.demander(1, essai.p('a',1), 'retractation') ->> 'id' = essai.r('d1') ->> 'id' AND (SELECT count(*) = 1 FROM public.demandes_remboursement), '1 : un second clic retrouve la meme demande');
SELECT essai.vrai(essai.avis('a0000000-0000-4000-8000-000000000001', NULL) = 1 AND essai.avis(essai.titulaire(1), NULL) = 0, '1 : la direction est prevenue une fois, la famille pas encore');
SELECT essai.vrai(essai.famille(1, format('SELECT public.remboursement_demande_decider(%L,''accepter'',NULL,NULL,NULL,NULL,gen_random_uuid())', essai.rid('d1'))) ->> 'refus' = '42501', '1 : la famille ne decide pas');
-- « A valider ».
INSERT INTO r SELECT 'liste1', essai.direction('SELECT public.finance_validations_lister(''en_attente'', NULL, NULL)');
SELECT essai.vrai((SELECT count(*) = 1 FROM jsonb_array_elements(essai.r('liste1')) x WHERE x ->> 'id' = essai.r('d1') ->> 'id' AND x ->> 'nature' = 'remboursement'
  AND x -> 'actions' = '["accepter"]' AND x #>> '{remboursement,dansDelai}' = 'true' AND x #>> '{remboursement,conseille,mineur}' = '4654'
  AND x #>> '{remboursement,refusPossible}' = 'false' AND x #>> '{remboursement,classe}' = 'sort'), '1 : la direction lit la demande dans « A valider » : ' || essai.r('liste1')::text);
SELECT essai.vrai(essai.decider(essai.rid('d1'), 'refuser', NULL, NULL, 'non') ->> 'refus' = 'RB005', '1 : une annulation dans les 14 jours ne se refuse pas');
SELECT essai.vrai(essai.decider(essai.rid('d1'), 'accepter', 4000) ->> 'refus' = 'RB006', '1 : ni somme rabotee');
SELECT essai.vrai(essai.decider(essai.rid('d1'), 'accepter', 5501, NULL, 'plus') ->> 'refus' = 'RB007', '1 : jamais plus que paye');
SELECT essai.vrai(essai.decider(essai.rid('d1'), 'accepter', 5500) ->> 'refus' = 'RV002', '1 : au-dessus de la somme conseillee, une raison ecrite');
SELECT essai.vrai(essai.decider(essai.rid('d1'), 'accepter', NULL, true) ->> 'refus' = 'RB012', '1 : l''eleve ne reste pas');
-- L'ancienne application ne passe pas a cote de la demande.
SELECT essai.vrai(essai.direction(format('SELECT to_jsonb(public.remboursement_confirmer(%L,%L,4654,gen_random_uuid()))', essai.c('a'), essai.eleve(1))) ->> 'refus' = 'RB010', '1 : un remboursement direct est refuse quand la famille attend une reponse');
INSERT INTO r SELECT 'k1', essai.decider(essai.rid('d1'), 'accepter', NULL, NULL, NULL, NULL, '11111111-0000-4000-8000-000000000001');
SELECT essai.vrai(essai.r('k1') ->> 'etat' = 'validee' AND essai.r('k1') #>> '{remboursement,aEnvoyer}' = 'true' AND essai.r('k1') #>> '{remboursement,etape}' = 'acceptee', '1 : acceptee, a envoyer : ' || essai.r('k1')::text);
SELECT essai.vrai(NOT essai.en_classe(1) AND essai.r('k1') #>> '{remboursement,sortiLe}' IS NOT NULL, '1 : l''eleve a quitte sa classe dans le meme geste');
SELECT essai.vrai((SELECT count(*) = 1 AND min(montant_mineur) = 4654 FROM public.remboursements_demandes WHERE id = (essai.r('k1') #>> '{remboursement,remboursementId}')::uuid AND etat = 'confirmee'), '1 : le remboursement existant est confirme');
SELECT essai.vrai(essai.decider(essai.rid('d1'), 'accepter', NULL, NULL, NULL, NULL, '11111111-0000-4000-8000-000000000001') ->> 'id' = essai.r('d1') ->> 'id'
  AND (SELECT count(*) = 1 FROM public.remboursements_demandes), '1 : rejouer la meme decision ne rend rien de plus');
SELECT essai.vrai(essai.decider(essai.rid('d1'), 'accepter') ->> 'refus' = 'RV003', '1 : une seconde personne lit « deja decidee »');
SELECT essai.vrai(essai.avis(essai.titulaire(1), 'acceptee') = 1 AND essai.avis(essai.second(1), 'acceptee') = 0 AND essai.avis(essai.eleve(1), 'acceptee') = 0
  AND essai.avis(essai.prof(1), 'acceptee') = 0, '1 : celui qui paie est prevenu, et lui seul');
SELECT essai.vrai((SELECT NOT (n.params::text ~ 'rembours|montant|4654|raison') FROM public.notifications n WHERE n.destinataire = essai.prof(1) ORDER BY n.cree_le DESC LIMIT 1) IS NOT FALSE, '1 : l''enseignant ne lit ni pourquoi ni combien');
SELECT essai.arrive(essai.c('a'), 4654, 's2b1');
SELECT essai.vrai(essai.famille(1,'SELECT public.mes_demandes_remboursement()') #>> '{0,etat}' = 'remboursee', '1 : la famille lit « rembourse »');
SELECT essai.vrai(essai.solde(1) = 0 AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(1) AND statut = 'a_financer')
  AND (SELECT count(*) = 1 AND sum(amount_minor) = 846 FROM public.wallet_entries WHERE beneficiaire_id = essai.eleve(1) AND reference_type = 'debit' AND reference_id = essai.rid('d1')),
  '1 : les deux seances suivies sont gardees une fois, plus rien a payer : ' || essai.argent(1));
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(1) AND statut = 'financee' AND total_mineur > 0), '1 : aucune facture payee inventee pour la paie');
SELECT essai.vrai(private.fac_emettre_facture(essai.eleve(1), essai.mois(), NULL) IS NULL OR NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(1) AND statut = 'a_financer'), '1 : aucune facture ne revient');

-- ------------------------------------------------------------------
-- 2. Apres 14 jours : le mois commence est du ; « autre » ; refus lu, puis acceptee
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(3,1,'doit','ordinaire');
INSERT INTO q SELECT 'b', essai.regler(3,'cs_s2b_3');
SELECT essai.vieillir(essai.c('b'), 40);
SELECT essai.vrai(essai.demander(3, essai.p('b',3), NULL) ->> 'refus' = 'RB001', '2 : une raison est demandee');
SELECT essai.vrai(essai.demander(3, essai.p('b',3), 'retractation') @> '{"refus":"RB002","detail":"delai_passe"}', '2 : le delai est passe');
SELECT essai.vrai(essai.demander(3, essai.p('b',3), 'arret') @> '{"refus":"RB002","detail":"mois_commence"}', '2 : un arret ne rend pas un mois commence');
SELECT essai.vrai(essai.demander(3, essai.p('b',3), 'autre') ->> 'refus' = 'RB003', '2 : « autre » s''explique');
SELECT essai.vrai(essai.demander(3, essai.p('b',3), 'academie_arrete', 'x') ->> 'refus' = '22023', '2 : une raison de la direction n''est pas a la famille');
INSERT INTO r SELECT 'd2', essai.demander(3, essai.p('b',3), 'autre', 'Un empêchement.');
SELECT essai.vrai(essai.r('d2') -> 'montant' = 'null'::jsonb, '2 : aucune somme promise');
SELECT essai.vrai(essai.decider(essai.rid('d2'), 'refuser') ->> 'refus' = 'RV002', '2 : un refus s''explique');
INSERT INTO r SELECT 'k2', essai.decider(essai.rid('d2'), 'refuser', NULL, NULL, 'Le mois est commencé.');
SELECT essai.vrai(essai.famille(3,'SELECT public.mes_demandes_remboursement()') #>> '{0,motif}' = 'Le mois est commencé.' AND essai.avis(essai.titulaire(3),'refusee') = 1, '2 : la famille lit le motif du refus');
INSERT INTO r SELECT 'd2b', essai.demander(3, essai.p('b',3), 'autre', 'Voici le justificatif.');
SELECT essai.vrai(essai.r('d2b') ->> 'id' <> essai.r('d2') ->> 'id', '2 : elle redemande');
SELECT essai.vrai(essai.decider(essai.rid('d2b'), 'accepter', 3000, NULL, 'Geste') ->> 'refus' = 'RB008', '2 : la direction choisit pour la classe');
SELECT essai.vrai(essai.decider(essai.rid('d2b'), 'accepter', 3000, false) ->> 'refus' = 'RV002', '2 : une raison ecrite au-dela de la somme conseillee');
INSERT INTO r SELECT 'k2b', essai.decider(essai.rid('d2b'), 'accepter', 3000, true, 'Geste de la direction');
SELECT essai.vrai(essai.r('k2b') ->> 'etat' = 'validee' AND essai.en_classe(3), '2 : acceptee, l''eleve reste');
SELECT essai.vrai(essai.famille(3,'SELECT public.mes_demandes_remboursement()')::text !~ 'Geste', '2 : le mot de la direction n''est pas montre');
SELECT essai.arrive(essai.c('b'), 3000, 's2b2');
SELECT essai.vrai(essai.lue(3,'d2b') ->> 'etat' = 'remboursee', '2 : refusee, puis redemandee, puis remboursee');
SELECT essai.vrai(essai.paye(3) AND essai.gestes(3) = 3000, '2 : un geste : le mois reste paye, acces ouvert, solde a zero : ' || essai.argent(3));
SELECT essai.vrai((SELECT count(*) = 1 FROM public.wallet_entries e WHERE e.beneficiaire_id = essai.eleve(3) AND private.bf1_mouvement_json(e) @> jsonb_build_object('geste', true, 'demandeRemboursement', essai.rid('d2b'))), '2 : le journal dit le geste');
SELECT essai.vrai(essai.demander(3, essai.p('b',3), 'autre', 'Encore') ->> 'etat' = 'demandee', '2 : il reste 25 $');
SELECT essai.vrai((SELECT count(*) FROM public.demandes_remboursement WHERE entry_id = essai.p('b',3)) = 3, '2 : chaque demande est gardee');

-- ------------------------------------------------------------------
-- 3. La sortie avec « autre » : la part gardee, rien a payer ensuite
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(4,1,'doit','ordinaire');
INSERT INTO q SELECT 'c', essai.regler(4,'cs_s2b_4');
SELECT essai.vieillir(essai.c('c'), 40);
INSERT INTO r SELECT 'd3', essai.demander(4, essai.p('c',4), 'autre', 'Un déménagement.');
INSERT INTO r SELECT 'k3', essai.decider(essai.rid('d3'), 'accepter', 2000, false, 'Geste');
SELECT essai.vrai(essai.r('k3') ->> 'etat' = 'validee' AND NOT essai.en_classe(4), '3 : sorti : ' || essai.r('k3')::text);
SELECT essai.arrive(essai.c('c'), 2000, 's2b3');
SELECT essai.vrai(essai.solde(4) = 0 AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(4) AND statut = 'a_financer'),
  '3 : 20 $ rendus, 35 $ gardes, rien a payer : ' || essai.argent(4));

-- ------------------------------------------------------------------
-- 4. Pas commence, double, mauvaise somme, arret
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(5,1,'attente_classe','ordinaire');
INSERT INTO q SELECT 'd', essai.regler(5,'cs_s2b_5');
SELECT essai.vieillir(essai.c('d'), 60);
INSERT INTO r SELECT 'p4', essai.famille(5, format('SELECT public.remboursement_prevoir(%s)', essai.p('d',5)));
SELECT essai.vrai(essai.raison(essai.r('p4'),'pas_commence') @> '{"possible":true,"droit":true,"classe":"sort"}'
  AND (essai.raison(essai.r('p4'),'pas_commence') #>> '{montant,mineur}')::bigint = (essai.r('p4') #>> '{paye,mineur}')::bigint, '4 : cours jamais commence : tout : ' || essai.r('p4')::text);
INSERT INTO r SELECT 'd4', essai.demander(5, essai.p('d',5), 'pas_commence');
SELECT essai.vrai(essai.decider(essai.rid('d4'), 'refuser', NULL, NULL, 'x') ->> 'refus' = 'RB005', '4 : meme apres 14 jours, cela ne se refuse pas');
SELECT essai.vrai(essai.decider(essai.rid('d4'), 'accepter', NULL, true) ->> 'refus' = 'RB012', '4 : l''eleve ne reste pas');
SELECT essai.vrai(essai.decider(essai.rid('d4'), 'accepter') ->> 'etat' = 'validee', '4 : accepte');
SELECT essai.vrai(NOT essai.en_classe(5), '4 : la place dans la classe jamais commencee est rendue');
SELECT essai.arrive(essai.c('d'), 5500, 's2b4');
SELECT essai.vrai(essai.solde(5) = 0 AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(5) AND statut = 'a_financer'), '4 : rendu en entier, rien a payer : ' || essai.argent(5));

-- Une demande de classe, sans classe : elle se ferme avec le remboursement (art. 4), de meme pour une annulation (art. 7).
SELECT essai.creer_eleve(21,1,'demande','ordinaire'), essai.creer_eleve(22,1,'demande','ordinaire');
INSERT INTO q SELECT 'dc1', essai.regler(21,'cs_s2b_21');
INSERT INTO q SELECT 'dc2', essai.regler(22,'cs_s2b_22');
SELECT essai.vieillir(essai.c('dc1'), 60);
INSERT INTO r SELECT 'd21', essai.demander(21, essai.p('dc1',21), 'pas_commence');
INSERT INTO r SELECT 'd22', essai.demander(22, essai.p('dc2',22), 'retractation');
SELECT essai.vrai(essai.decider(essai.rid('d21'), 'accepter') ->> 'etat' = 'validee' AND essai.decider(essai.rid('d22'), 'accepter') ->> 'etat' = 'validee', '4 : acceptees');
SELECT essai.vrai((SELECT count(*) = 2 AND bool_and(etat = 'refusee' AND fermee_par IS NOT NULL) FROM public.demandes_horaires_famille WHERE eleve_id IN (essai.eleve(21),essai.eleve(22))), '4 : les demandes de classe sont fermees');
SELECT essai.arrive(essai.c('dc1'), 5500, 's2b21');
SELECT essai.vrai(essai.solde(21) = 0 AND NOT EXISTS (SELECT 1 FROM public.garanties_demande WHERE profile_id = essai.eleve(21) AND etat IN ('en_reserve','a_rembourser')), '4 : plus rien ne reste a rendre ni a payer : ' || essai.argent(21));

-- Deux paiements du meme mois : un en trop.
SELECT essai.creer_eleve(6,1,'doit','ordinaire');
INSERT INTO q SELECT 'e1', essai.regler(6,'cs_s2b_6a');
INSERT INTO q SELECT 'e2', essai.regler(6,'cs_s2b_6b');
UPDATE public.engagements_prepaiement SET annule_le = now() WHERE commande_id = essai.c('e2');
UPDATE public.commandes_recharge_allocations SET mois_debut = NULL, nb_mois = NULL WHERE commande_id = essai.c('e2');
SELECT essai.vieillir(essai.c('e1'), 41), essai.vieillir(essai.c('e2'), 40);
INSERT INTO r SELECT 'p4e2', essai.famille(6, format('SELECT public.remboursement_prevoir(%s)', essai.p('e2',6)));
INSERT INTO r SELECT 'p4e1', essai.famille(6, format('SELECT public.remboursement_prevoir(%s)', essai.p('e1',6)));
SELECT essai.vrai(essai.raison(essai.r('p4e2'),'double') @> '{"possible":true,"classe":"reste"}' AND essai.raison(essai.r('p4e2'),'double') #>> '{montant,mineur}' = '5500'
  AND essai.raison(essai.r('p4e1'),'double') ->> 'cause' = 'paie_un_mois', '4 : le paiement en trop, et lui seul : ' || essai.r('p4e2')::text || essai.r('p4e1')::text);
INSERT INTO r SELECT 'd4e', essai.demander(6, essai.p('e2',6), 'double');
SELECT essai.vrai(essai.decider(essai.rid('d4e'), 'accepter') ->> 'etat' = 'validee' AND essai.en_classe(6), '4 : double rendu, l''eleve reste');
SELECT essai.arrive(essai.c('e2'), 5500, 's2b6');
SELECT essai.vrai(essai.paye(6), '4 : double rendu : le mois reste paye, acces ouvert, solde a zero : ' || essai.argent(6));
SELECT essai.vrai(essai.gestes(6) = 0, '4 : un double n''est pas un geste');

-- Le prix convenu change apres le paiement : l'ecart.
SELECT essai.creer_eleve(7,1,'doit','ordinaire');
INSERT INTO q SELECT 'f', essai.regler(7,'cs_s2b_7');
INSERT INTO public.bourses_eleves(profile_id,pour_mille,mois_debut,mois_fin,motif,accordee_par,nature)
VALUES (essai.eleve(7),300,essai.mois(),(essai.mois()+interval '11 months')::date,'essai','a0000000-0000-4000-8000-000000000001','bourse');
INSERT INTO r SELECT 'p4f', essai.famille(7, format('SELECT public.remboursement_prevoir(%s)', essai.p('f',7)));
SELECT essai.vrai(essai.raison(essai.r('p4f'),'mauvaise_somme') #>> '{montant,mineur}' = '1650', '4 : 30 % de moins que paye : ' || essai.r('p4f')::text);
INSERT INTO r SELECT 'd4f', essai.demander(7, essai.p('f',7), 'mauvaise_somme');
SELECT essai.vrai(essai.decider(essai.rid('d4f'), 'accepter') ->> 'etat' = 'validee' AND essai.en_classe(7), '4 : l''ecart est rendu, l''eleve reste');
SELECT essai.arrive(essai.c('f'), 1650, 's2b7');
SELECT essai.vrai(essai.paye(7) AND essai.gestes(7) = 0, '4 : mauvaise somme : le mois reste paye, acces ouvert, solde a zero : ' || essai.argent(7));

-- Un arret : le mois a venir, pas le mois commence.
SELECT essai.creer_eleve(8,1,'doit','ordinaire');
INSERT INTO q SELECT 'g1', essai.regler(8,'cs_s2b_8a');
SELECT essai.vieillir(essai.c('g1'), 40);
INSERT INTO q SELECT 'g2', essai.regler(8,'cs_s2b_8b');
INSERT INTO r SELECT 'd4g', essai.demander(8, essai.p('g2',8), 'arret');
SELECT essai.vrai(essai.r('d4g') #>> '{montant,mineur}' = '5500' AND essai.demander(8, essai.p('g1',8), 'arret') ->> 'detail' = 'mois_commence', '4 : le mois a venir se rend, pas le mois commence');
SELECT essai.vrai(essai.decider(essai.rid('d4g'), 'accepter', 5000) ->> 'refus' = 'RB006', '4 : la somme du contrat est due');
-- Accepte le dernier soir, quand le jour de l'academie est deja le lendemain, il sort tout de suite (scenarios_s2e).
SELECT essai.vrai(essai.decider(essai.rid('d4g'), 'accepter') ->> 'etat' = 'validee' AND essai.en_classe(8) = (private.jour_academie() <= essai.fin()), '4 : la classe jusqu''a la fin du mois');
INSERT INTO r SELECT 'l4g', essai.lue(8,'d4g');
SELECT essai.vrai((SELECT count(*) = 1 AND bool_and(date_effet = essai.fin() + 1 AND nature = 'depart_famille') FROM public.eleve_departs WHERE eleve_id = essai.eleve(8) AND annule_le IS NULL)
  AND essai.r('l4g') ->> 'finLe' = essai.fin()::text AND essai.r('l4g') ->> 'classe' = 'fin_du_mois', '4 : le depart est enregistre au lendemain du dernier jour paye : ' || essai.r('l4g')::text);
SELECT essai.arrive(essai.c('g2'), 5500, 's2b8');
SELECT private.fac_emettre_facture(essai.eleve(8), essai.suivant(), NULL);
SELECT essai.vrai(essai.paye(8) AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(8) AND mois > essai.mois() AND statut <> 'annulee'), '4 : le mois commence reste paye, aucun mois apres : ' || essai.argent(8));
SELECT essai.vrai((SELECT count(*) = 1 FROM public.demandes_remboursement WHERE profile_id = essai.eleve(8)), '4 : le depart ne rouvre pas une demande');

-- Un depart plus tot est garde ; un depart plus tard est avance : jamais deux.
SELECT essai.creer_eleve(23,1,'doit','ordinaire'), essai.creer_eleve(24,1,'doit','ordinaire');
INSERT INTO q SELECT 'ar'||n||'a', essai.regler(n,'cs_s2b_'||n||'a') FROM generate_series(23,24) n;
SELECT essai.vieillir(essai.c('ar'||n||'a'), 40) FROM generate_series(23,24) n;
INSERT INTO q SELECT 'ar'||n||'b', essai.regler(n,'cs_s2b_'||n||'b') FROM generate_series(23,24) n;
SELECT essai.vrai(essai.direction(format('SELECT public.enregistrer_depart(%L,%L,''depart_famille'',''essai'',gen_random_uuid())', essai.eleve(n), v)) ->> 'ok' = 'true', '4 : fixture : depart ' || n)
  FROM (VALUES (23, essai.fin() + 1), (24, (essai.fin() + interval '20 days')::date)) x(n,v);
INSERT INTO r SELECT 'ar'||n, essai.demander(n, essai.p('ar'||n||'b',n), 'arret') FROM generate_series(23,24) n;
SELECT essai.vrai(essai.decider(essai.rid('ar'||n), 'accepter') ->> 'etat' = 'validee', '4 : arret accepte ' || n) FROM generate_series(23,24) n;
SELECT essai.vrai((SELECT count(*) = 1 AND bool_and(date_effet = essai.fin() + 1) FROM public.eleve_departs WHERE eleve_id = essai.eleve(n) AND annule_le IS NULL), '4 : un seul depart, au lendemain du dernier jour paye ' || n) FROM generate_series(23,24) n;
SELECT essai.vrai((SELECT count(*) = 1 FROM public.eleve_departs WHERE eleve_id = essai.eleve(23)), '4 : le depart deja enregistre n''est pas refait');
SELECT essai.arrive(essai.c('ar24b'), 5500, 's2b24');
SELECT private.fac_emettre_facture(essai.eleve(24), essai.suivant(), NULL);
SELECT essai.vrai(essai.paye(24) AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(24) AND mois > essai.mois() AND statut <> 'annulee'), '4 : le mois rendu ne redevient pas a payer : ' || essai.argent(24));

-- ------------------------------------------------------------------
-- 5. Le delai : commence le lendemain, compte a l'envoi
-- ------------------------------------------------------------------
SELECT essai.vrai(private.remb_fin_delai(essai.eleve(2), '2026-07-01 12:00+00', 14) = '2026-07-16 00:00+00', '5 : paye le 1er, ouvert jusqu''a la fin du 15');
SELECT essai.creer_eleve(9,1,'doit','ordinaire');
INSERT INTO q SELECT 'h', essai.regler(9,'cs_s2b_9');
SELECT essai.vieillir(essai.c('h'), 14);
INSERT INTO r SELECT 'd5', essai.demander(9, essai.p('h',9), 'autre', 'Au quatorzième jour.');
SELECT essai.vrai((SELECT dans_delai FROM public.demandes_remboursement WHERE id = essai.rid('d5')), '5 : le 14e jour compte');
SELECT essai.vieillir(essai.c('h'), 10);
SELECT essai.vrai(essai.decider(essai.rid('d5'), 'refuser', NULL, NULL, 'tard') ->> 'refus' = 'RB005'
  AND essai.decider(essai.rid('d5'), 'accepter', 100, false, 'peu') ->> 'refus' = 'RB006'
  AND essai.decider(essai.rid('d5'), 'accepter', NULL, false) #>> '{montant,mineur}' = '5500', '5 : demandee a temps, decidee dix jours plus tard : la somme du jour de la demande');

-- ------------------------------------------------------------------
-- 6. Deux enfants, un paiement ; prix special ; mois offert
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(10,1,'doit','ordinaire'), essai.creer_eleve(10,2,'doit','special_500');
CREATE TEMP TABLE o AS SELECT * FROM essai.ouvrir(10, essai.recap(10, essai.choix(10,1) || essai.choix(10,2)), 'cs_s2b_10');
SELECT essai.payer(c,'cs_s2b_10') FROM o;
INSERT INTO q SELECT 'deux', c FROM o;
INSERT INTO r SELECT 'd6', essai.demander(10, essai.p('deux',10,2), 'retractation');
SELECT essai.vrai(essai.r('d6') #>> '{montant,mineur}' = '500', '6 : la part de cet eleve, a son prix');
SELECT essai.vrai(essai.decider(essai.rid('d6'), 'accepter') ->> 'etat' = 'validee' AND essai.en_classe(10,1) AND NOT essai.en_classe(10,2), '6 : lui seul sort');
SELECT essai.vrai(essai.demander(10, essai.p('deux',10,1), 'retractation') #>> '{montant,mineur}' IS NOT NULL, '6 : l''autre reste entier');

-- ------------------------------------------------------------------
-- 7. Un paiement note a la main
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(11,1,'doit','ordinaire');
SELECT essai.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,5500,''USD'',''essai'',gen_random_uuid()))', essai.eleve(11)));
CREATE TEMP TABLE m AS SELECT entry_id FROM public.paiements_saisis WHERE profile_id = essai.eleve(11);
SELECT essai.suivie(11,1,1);
INSERT INTO r SELECT 'd7', essai.demander(11, (SELECT entry_id FROM m), 'retractation');
SELECT essai.vrai(essai.r('d7') #>> '{montant,mineur}' = '5077' AND essai.r('d7') ->> 'moyen' = 'autrement', '7 : meme regle : ' || essai.r('d7')::text);
SELECT essai.vrai(essai.decider(essai.rid('d7'), 'accepter') ->> 'refus' = 'RB009', '7 : la reference du paiement est demandee');
INSERT INTO r SELECT 'k7', essai.decider(essai.rid('d7'), 'accepter', NULL, NULL, NULL, 'VIR-1');
SELECT essai.vrai(essai.r('k7') #>> '{remboursement,etape}' = 'remboursee' AND essai.r('k7') #>> '{remboursement,aEnvoyer}' = 'false' AND essai.solde(11) = 0
  AND (SELECT count(*) = 1 FROM public.wallet_entries WHERE refund_of_entry_id = (SELECT entry_id FROM m) AND amount_minor = 5077), '7 : rendu autrement, au journal : ' || essai.argent(11));
-- Deux personnes de la direction, deux cles : un seul geste s'ecrit.
SELECT essai.vrai(essai.rendre((SELECT entry_id FROM m), 5077, 'retractation', NULL, NULL, 'VIR-1') ->> 'id' = essai.r('d7') ->> 'id'
  AND essai.rendre((SELECT entry_id FROM m), NULL, 'retractation', NULL, NULL, 'VIR-1') ->> 'id' = essai.r('d7') ->> 'id'
  AND essai.rendre((SELECT entry_id FROM m), 5077, 'autre', 'pas la meme raison', true, 'VIR-1') ->> 'refus' = 'RB013'
  AND essai.rendre((SELECT entry_id FROM m), 100, 'autre', 'encore', true, 'VIR-2') ->> 'refus' = 'RB013'
  AND (SELECT count(*) = 1 FROM public.wallet_entries WHERE refund_of_entry_id = (SELECT entry_id FROM m)), '7 : un second geste au meme moment n''ecrit rien');
UPDATE public.demandes_remboursement SET decide_le = decide_le - interval '11 minutes' WHERE id = essai.rid('d7');
SELECT essai.vrai(essai.rendre((SELECT entry_id FROM m), 424, 'autre', 'trop', true, 'VIR-2') ->> 'refus' = 'RB007', '7 : jamais plus que paye');

-- ------------------------------------------------------------------
-- 8. La direction rend d'elle-meme ; l'ancienne application ; la banque refuse
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(12,1,'doit','ordinaire');
INSERT INTO q SELECT 'i', essai.regler(12,'cs_s2b_12');
SELECT essai.vrai(essai.rendre(essai.p('i',12), 5500, 'autre') ->> 'refus' = 'RB003', '8 : « autre » s''explique aussi pour la direction');
SELECT essai.vrai(essai.rendre(essai.p('i',12), NULL, 'academie_arrete', NULL, false) ->> 'refus' = 'RB014' AND essai.rendre(essai.p('i',12), 5501, 'academie_arrete', NULL, false) ->> 'refus' = 'RB007', '8 : la direction saisit la somme');
INSERT INTO r SELECT 'k8', essai.rendre(essai.p('i',12), 5500, 'academie_arrete', NULL, false, NULL, '88888888-0000-4000-8000-000000000001');
SELECT essai.vrai(essai.r('k8') ->> 'etat' = 'validee' AND essai.r('k8') #>> '{montant,mineur}' = '5500' AND NOT essai.en_classe(12), '8 : l''academie arrete le cours : ' || essai.r('k8')::text);
SELECT essai.vrai(essai.rendre(essai.p('i',12), 5500, 'academie_arrete', NULL, false, NULL, '88888888-0000-4000-8000-000000000001') ->> 'id' = essai.r('k8') ->> 'id', '8 : double clic : une seule fois');
SELECT essai.vrai(essai.rendre(essai.p('i',12), 1, 'non_precisee', 'x') ->> 'refus' = 'RB013', '8 : un ecran perime : rendu a l''instant');
SELECT essai.vieillir(essai.p('i',12));
SELECT essai.vrai(essai.rendre(essai.p('i',12), 1, 'non_precisee', 'x') ->> 'refus' IN ('RB004','RB007'), '8 : un remboursement est deja en route');
UPDATE public.remboursements_demandes SET etat = 'echec' WHERE id = (essai.r('k8') #>> '{remboursement,remboursementId}')::uuid;
SELECT essai.vrai(essai.famille(12,'SELECT public.mes_demandes_remboursement()') #>> '{0,etat}' = 'echec', '8 : la banque a refuse, la famille le lit');
INSERT INTO r SELECT 'k8b', essai.decider(essai.rid('k8'), 'accepter');
SELECT essai.vrai(essai.r('k8b') #>> '{remboursement,aEnvoyer}' = 'true' AND essai.r('k8b') #>> '{remboursement,remboursementId}' <> essai.r('k8') #>> '{remboursement,remboursementId}'
  AND essai.r('k8b') #>> '{montant,mineur}' = '5500', '8 : un nouvel envoi, la meme somme : ' || essai.r('k8b')::text);
SELECT essai.creer_eleve(13,1,'doit','ordinaire');
INSERT INTO q SELECT 'j', essai.regler(13,'cs_s2b_13');
SELECT essai.vrai(essai.direction(format('SELECT to_jsonb(public.remboursement_confirmer(%L,%L,5500,gen_random_uuid()))', essai.c('j'), essai.eleve(13))) ->> 'refus' IS NULL, '8 : l''ancienne application rend encore');
SELECT essai.vrai((SELECT detail ->> 'raison' = 'non_precisee' FROM public.remboursements_demandes WHERE commande_id = essai.c('j')), '8 : l''ancienne application marche, « non precisee »');

-- ------------------------------------------------------------------
-- 9. Un depart, une suppression
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(14,1,'doit','ordinaire');
INSERT INTO q SELECT 'k1', essai.regler(14,'cs_s2b_14a');
SELECT essai.vieillir(essai.c('k1'), 40);
INSERT INTO q SELECT 'k2', essai.regler(14,'cs_s2b_14b');
SELECT private.fac_emettre_facture(essai.eleve(14),essai.suivant(),NULL);
INSERT INTO public.eleve_departs(eleve_id,foyer_id,nature,date_effet,motif,enregistre_par)
VALUES (essai.eleve(14),essai.foyer(14),'depart_famille',private.jour_academie(),'essai','a0000000-0000-4000-8000-000000000001');
SELECT essai.vrai((SELECT count(*) = 1 AND min(conseille_mineur) = 5500 AND min(entry_id) = essai.p('k2',14) FROM public.demandes_remboursement WHERE profile_id = essai.eleve(14) AND origine = 'depart' AND etat = 'ouverte'),
  '9 : un depart : une demande pour l''argent d''avance');
SELECT essai.vrai(essai.famille(14,'SELECT public.mes_demandes_remboursement()') = '[]'::jsonb, '9 : la famille n''a rien demande, elle ne lit rien encore');
SELECT essai.vrai(private.remb_parti(essai.eleve(14), essai.suivant()) AND private.remb_parti(essai.eleve(14), essai.mois()) = (private.jour_academie() <= essai.mois()), '9 : aucun mois apres le depart');
INSERT INTO r SELECT 'd9', to_jsonb(d) FROM public.demandes_remboursement d WHERE d.profile_id = essai.eleve(14) AND origine = 'depart';
SELECT essai.vrai(essai.decider(essai.rid('d9'), 'accepter') ->> 'etat' = 'validee', '9 : la direction accepte');
SELECT essai.vrai(essai.avis(essai.titulaire(14),'acceptee') = 1, '9 : la direction accepte, la famille est prevenue');
SELECT essai.arrive(essai.c('k2'), 5500, 's2b9');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(14) AND statut = 'a_financer') AND essai.solde(14) = 0, '9 : rien a payer : ' || essai.argent(14));
-- Un depart annule retire la demande.
SELECT essai.creer_eleve(15,1,'doit','ordinaire');
INSERT INTO q SELECT 'l', essai.regler(15,'cs_s2b_15');
INSERT INTO public.eleve_departs(eleve_id,foyer_id,nature,date_effet,motif,enregistre_par)
VALUES (essai.eleve(15),essai.foyer(15),'depart_famille',private.jour_academie(),'essai','a0000000-0000-4000-8000-000000000001');
UPDATE public.eleve_departs SET annule_le = now() WHERE eleve_id = essai.eleve(15);
SELECT essai.vrai((SELECT count(*) = 1 FROM public.demandes_remboursement WHERE profile_id = essai.eleve(15) AND etat = 'retiree'), '9 : depart annule : la demande est retiree');
-- Un eleve supprime : son argent se rend quand meme.
SELECT essai.creer_eleve(16,1,'doit','ordinaire');
INSERT INTO q SELECT 'n', essai.regler(16,'cs_s2b_16');
UPDATE public.profiles SET deleted_at = now() WHERE id = essai.eleve(16);
INSERT INTO private.retraits_comptes(profile_id, role_au_retrait, source, acteur, retire_le, anonymiser_le) VALUES (essai.eleve(16),'student','direction','a0000000-0000-4000-8000-000000000001',now(),now()+interval '30 days');
INSERT INTO r SELECT 'd9b', to_jsonb(d) FROM public.demandes_remboursement d WHERE d.profile_id = essai.eleve(16);
SELECT essai.vrai(essai.r('d9b') ->> 'raison' = 'depart' AND essai.decider(essai.rid('d9b'), 'accepter') ->> 'etat' = 'validee', '9 : eleve supprime : la direction decide');
SELECT essai.vrai(essai.arrive(essai.c('n'), 5500, 's2b16') = 'rembourse', '9 : la banque rend');
SELECT essai.vrai(private.fac_rendu_net(essai.p('n',16)) = 5500, '9 : et l''argent rendu s''ecrit');

-- ------------------------------------------------------------------
-- 10. Un eleve adulte ; rendu chez Stripe ; une demande qui n'a plus d'objet ; une dette d'avant
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(17,1,'doit','ordinaire'), essai.creer_eleve(17,2,'doit','ordinaire');
INSERT INTO q SELECT 'ad', essai.regler(17,'cs_s2b_17');
UPDATE public.student_profiles SET student_type = 'autonomous' WHERE profile_id = essai.eleve(17);
SELECT essai.vrai(essai.appel(essai.eleve(17),'student',essai.foyer(17), format('SELECT public.remboursement_prevoir(%s)', essai.p('ad',17))) ->> 'refus' = '42501', '10 : un adulte dont un autre a paye est refuse');
UPDATE public.commandes_recharge SET titulaire = essai.eleve(17) WHERE id = essai.c('ad');
INSERT INTO r SELECT 'd10', essai.appel(essai.eleve(17),'student',essai.foyer(17), format('SELECT public.remboursement_demander(%s,NULL,NULL,gen_random_uuid())', essai.p('ad',17)));
SELECT essai.vrai(essai.r('d10') ->> 'etat' = 'demandee', '10 : un adulte qui a paye demande : ' || essai.r('d10')::text);
SELECT essai.vrai(essai.decider(essai.rid('d10'), 'accepter') ->> 'etat' = 'validee', '10 : acceptee');
SELECT essai.vrai(essai.avis(essai.eleve(17),'acceptee') = 1 AND essai.avis(essai.titulaire(17),'acceptee') = 0, '10 : lui seul est prevenu');
SELECT essai.vrai(jsonb_array_length(essai.appel(essai.eleve(17),'student',essai.foyer(17),'SELECT public.mes_demandes_remboursement()')) = 1, '10 : il suit sa demande');

SELECT essai.creer_eleve(18,1,'doit','ordinaire');
INSERT INTO q SELECT 'st', essai.regler(18,'cs_s2b_18');
INSERT INTO r SELECT 'd11', essai.demander(18, essai.p('st',18), 'retractation');
SELECT essai.rembourser(essai.c('st'), 5500, 's2b18');
SELECT essai.vrai(essai.decider(essai.rid('d11'), 'accepter') ->> 'refus' = 'RB007', '10 : deja rendu : jamais deux fois');
SELECT essai.vrai(essai.decider(essai.rid('d11'), 'refuser', NULL, NULL, 'Déjà rendu.') ->> 'etat' = 'refusee', '10 : la demande sans objet se ferme');

SELECT essai.creer_eleve(19,1,'doit','ordinaire');
INSERT INTO q SELECT 'dt', essai.regler(19,'cs_s2b_19');
UPDATE public.groupe_membres SET joined_at = essai.mois() - interval '70 days' WHERE student_id = essai.eleve(19);
SELECT private.fac_emettre_facture(essai.eleve(19), (essai.mois() - interval '1 month')::date, NULL);
SELECT essai.vrai((SELECT count(*) = 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(19) AND statut = 'a_financer' AND mois < essai.mois()), '10 : fixture : une dette du mois d''avant');
INSERT INTO r SELECT 'k12', essai.rendre(essai.p('dt',19), 5500, 'academie_arrete', NULL, false);
SELECT essai.arrive(essai.c('dt'), (SELECT montant_mineur FROM public.demandes_remboursement WHERE id = essai.rid('k12')), 's2b19');
SELECT essai.vrai((SELECT count(*) = 1 AND bool_and(mois < essai.mois()) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(19) AND statut = 'a_financer'), '10 : la dette d''avant reste, rien d''autre : ' || essai.argent(19));

-- ------------------------------------------------------------------
-- 11. La place payee d'avance, rendue sans l'application ; les avis
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(20,1,'demande','ordinaire');
INSERT INTO q SELECT 'ga', essai.regler(20,'cs_s2b_20');
INSERT INTO public.garanties_demande(demande_id, profile_id, household_id, commande_id, montant_mineur, devise, etat, motif)
SELECT d.id, essai.eleve(20), essai.foyer(20), essai.c('ga'), 5500, 'USD', 'a_rembourser', 'retrait_famille'
  FROM public.demandes_horaires_famille d WHERE d.eleve_id = essai.eleve(20) ON CONFLICT (commande_id, profile_id)
  DO UPDATE SET etat = 'a_rembourser', motif = 'retrait_famille';
SELECT essai.vrai(private.fn115c_montant_propose(essai.c('ga'), essai.eleve(20)) @> '{"regle":"garantie","pour_une_demande":true}', '11 : la direction lit que c''est une place payee d''avance');
SELECT essai.rembourser(essai.c('ga'), 2000, 's2b20a');
SELECT essai.vrai((SELECT etat = 'a_rembourser' FROM public.garanties_demande WHERE commande_id = essai.c('ga')), '11 : rendue en partie : toujours a rembourser');
SELECT essai.rembourser(essai.c('ga'), 5500, 's2b20b');
SELECT essai.vrai((SELECT etat = 'remboursee' FROM public.garanties_demande WHERE commande_id = essai.c('ga')), '11 : rendue en entier chez Stripe : elle sort de « A rembourser »');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'remboursement_demande'
  AND destination IS DISTINCT FROM CASE WHEN params ->> 'portee' = 'foyer' THEN CASE WHEN destinataire = essai.eleve(17) THEN '/eleve/finances/mouvements' ELSE '/tuteur/compte/paiements' END ELSE '/admin/finance/paiements' END),
  '11 : la direction ouvre Paiements, la famille ses paiements');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications n JOIN public.profiles p ON p.id = n.destinataire
  JOIN public.student_profiles s ON s.profile_id = p.id AND s.student_type <> 'autonomous' WHERE n.evenement LIKE 'remboursement%'), '11 : jamais d''argent a un enfant');

-- ------------------------------------------------------------------
-- 12. Droits
-- ------------------------------------------------------------------
SELECT essai.vrai(essai.appel(essai.titulaire(1),'guardian',essai.foyer(1),'SELECT to_jsonb(count(*)) FROM public.demandes_remboursement') ->> 'refus' = '42501', '12 : la table ne se lit pas');
SELECT essai.vrai(essai.direction('SELECT public.finance_validations_lister(NULL, NULL, NULL)') #>> '{0,etat}' = 'en_attente', '12 : ce qui attend en tete');
SELECT essai.vrai(jsonb_array_length(essai.direction(format('SELECT public.finance_validation_journal(%L)', essai.rid('d1')))) = 2, '12 : le journal d''une demande');

-- ------------------------------------------------------------------
-- 13. Un geste (art. 15) : l'eleve reste, le mois reste paye
-- ------------------------------------------------------------------
-- En entier, decide par la direction ; la banque refuse, on renvoie.
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(25,33) n;
INSERT INTO q SELECT 'g'||n, essai.regler(n,'cs_s2b_g'||n) FROM generate_series(25,31) n;
SELECT essai.vieillir(essai.c('g'||n), 40) FROM generate_series(25,31) n;
INSERT INTO r SELECT 'g25', essai.rendre(essai.p('g25',25), 5500, 'autre', 'Un mois difficile.', true);
SELECT essai.vrai(essai.r('g25') ->> 'etat' = 'validee' AND essai.gestes(25) = 0 AND essai.r('g25') #>> '{remboursement,geste,mineur}' = '5500', '13 : tant que l''argent n''est pas parti, rien au journal : ' || essai.r('g25')::text);
SELECT essai.arrive(essai.c('g25'), 5500, 's2bg25');
SELECT essai.vrai(essai.paye(25) AND essai.gestes(25) = 5500 AND essai.en_classe(25), '13 : rendu en entier, le mois reste paye : ' || essai.argent(25));
SELECT essai.banque_refuse(essai.c('g25'), 5500, 's2bg25');
SELECT essai.vrai(essai.paye(25) AND essai.gestes(25) = 0, '13 : la banque refuse : le geste s''annule, rien n''est compte deux fois : ' || essai.argent(25));
SELECT essai.vrai(essai.decider(essai.rid('g25'), 'accepter') #>> '{remboursement,aEnvoyer}' = 'true', '13 : un nouvel envoi');
SELECT essai.arrive(essai.c('g25'), 5500, 's2bg25b');
SELECT essai.vrai(essai.paye(25) AND essai.gestes(25) = 5500, '13 : le nouvel envoi remet le geste : ' || essai.argent(25));
-- Le mois suivant est un mois ordinaire.
SELECT private.fac_emettre_facture(essai.eleve(25), essai.suivant(), NULL);
SELECT essai.vrai((SELECT count(*) = 1 AND min(statut) = 'a_financer' AND min(total_mineur) = 5500 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(25) AND mois = essai.suivant()), '13 : le mois suivant : son prix, ni plus ni moins : ' || essai.argent(25));

-- Deux gestes de suite, puis l'eleve sort : rien au compte, rien a payer.
INSERT INTO r SELECT 'g26a', essai.rendre(essai.p('g26',26), 1000, 'autre', 'Un.', true);
SELECT essai.arrive(essai.c('g26'), 1000, 's2bg26a');
SELECT essai.vieillir(essai.p('g26',26));
INSERT INTO r SELECT 'g26b', essai.rendre(essai.p('g26',26), 1500, 'autre', 'Deux.', true);
SELECT essai.arrive(essai.c('g26'), 2500, 's2bg26b');
SELECT essai.vrai(essai.paye(26) AND essai.gestes(26) = 2500, '13 : deux gestes : ' || essai.argent(26));
SELECT essai.vieillir(essai.p('g26',26));
INSERT INTO r SELECT 'g26c', essai.rendre(essai.p('g26',26), 3000, 'academie_arrete', 'Trois.', false);
SELECT essai.arrive(essai.c('g26'), 5500, 's2bg26c');
SELECT essai.vrai(essai.solde(26) = 0 AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(26) AND statut = 'a_financer'), '13 : puis la sortie : ' || essai.argent(26));

-- L'academie arrete un cours, l'eleve reste.
INSERT INTO r SELECT 'g27', essai.rendre(essai.p('g27',27), 2000, 'academie_arrete', 'Une partie du mois.', true);
SELECT essai.arrive(essai.c('g27'), 2000, 's2bg27');
SELECT essai.vrai(essai.paye(27) AND essai.gestes(27) = 2000, '13 : l''academie arrete, l''eleve reste : ' || essai.argent(27));

-- L'argent d'un mois a venir n'est pas offert : ce mois-la redevient normal.
INSERT INTO q SELECT 'g28b', essai.regler(28,'cs_s2b_g28b');
INSERT INTO r SELECT 'g28', essai.rendre(essai.p('g28b',28), 5500, 'autre', 'Le mois prochain.', true);
SELECT essai.arrive(essai.c('g28b'), 5500, 's2bg28');
SELECT essai.vrai(essai.paye(28) AND essai.gestes(28) = 0, '13 : le mois commence reste paye, rien d''offert : ' || essai.argent(28));
SELECT private.fac_emettre_facture(essai.eleve(28), essai.suivant(), NULL);
SELECT essai.vrai((SELECT count(*) = 1 AND min(statut) = 'a_financer' FROM public.factures_mensuelles WHERE profile_id = essai.eleve(28) AND mois = essai.suivant()), '13 : le mois a venir est a payer comme un autre');
-- Le meme, quand la facture a venir est deja payee.
INSERT INTO q SELECT 'g29b', essai.regler(29,'cs_s2b_g29b');
SELECT private.fac_emettre_facture(essai.eleve(29), essai.suivant(), NULL);
SELECT private.fac_financer_profil(essai.eleve(29));
SELECT essai.vrai((SELECT statut = 'financee' FROM public.factures_mensuelles WHERE profile_id = essai.eleve(29) AND mois = essai.suivant()), '13 : fixture : mois a venir paye : ' || essai.argent(29));
INSERT INTO r SELECT 'g29', essai.rendre(essai.p('g29b',29), 5500, 'autre', 'Le mois prochain.', true);
SELECT essai.arrive(essai.c('g29b'), 5500, 's2bg29');
SELECT essai.vrai(essai.gestes(29) = 0 AND essai.solde(29) = 0
  AND (SELECT string_agg(statut, ',' ORDER BY mois) = 'financee,a_financer' FROM public.factures_mensuelles WHERE profile_id = essai.eleve(29) AND statut <> 'annulee')
  AND NOT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement WHERE profile_id = essai.eleve(29)), '13 : seule la facture a venir se rouvre, l''acces reste ouvert : ' || essai.argent(29));

-- Un seul paiement plus grand que le mois commence : l'argent d'avance est rendu, le reste seul est offert.
SELECT essai.creer_eleve(34,1,'doit','ordinaire');
SELECT essai.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,11000,''USD'',''essai'',gen_random_uuid()))', essai.eleve(34)));
SELECT essai.vrai(essai.rendre((SELECT entry_id FROM public.paiements_saisis WHERE profile_id = essai.eleve(34)), 8000, 'autre', 'Une grande part.', true, 'VIR-G') ->> 'etat' = 'validee', '13 : grand paiement : accepte');
SELECT essai.vrai(essai.paye(34) AND essai.gestes(34) = 2500, '13 : 55 $ d''avance rendus, 25 $ offerts : ' || essai.argent(34));
SELECT private.fac_emettre_facture(essai.eleve(34), essai.suivant(), NULL);
SELECT private.fac_financer_profil(essai.eleve(34));
SELECT essai.vrai((SELECT statut = 'a_financer' FROM public.factures_mensuelles WHERE profile_id = essai.eleve(34) AND mois = essai.suivant()), '13 : le mois a venir redevient normal');

-- Tout rendu dans le tableau de bord juste apres l'accord : la demande est soldee, rien ne repart, le reste n'est pas offert.
INSERT INTO r SELECT 'g30', essai.rendre(essai.p('g30',30), 5500, 'autre', 'Tout.', true);
SELECT essai.rembourser(essai.c('g30'), 5500, 's2bg30');
SELECT essai.vrai(essai.paye(30) AND essai.gestes(30) = 5500
  AND (SELECT etat = 'remboursee' FROM public.remboursements_demandes WHERE commande_id = essai.c('g30')), '13 : rendu a la main : soldee : ' || essai.argent(30));
INSERT INTO r SELECT 'g31', essai.rendre(essai.p('g31',31), 1000, 'autre', 'Une part.', true);
SELECT essai.rembourser(essai.c('g31'), 5500, 's2bg31');
SELECT essai.vrai(essai.gestes(31) = 1000 AND (SELECT etat = 'remboursee' FROM public.remboursements_demandes WHERE commande_id = essai.c('g31'))
  AND essai.solde(31) >= 0, '13 : seule la part decidee est offerte : ' || essai.argent(31));

-- Un paiement note a la main : le geste s'ecrit tout de suite, en partie et en entier.
SELECT essai.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,5500,''USD'',''essai'',gen_random_uuid()))', essai.eleve(n))) FROM generate_series(32,33) n;
SELECT essai.vrai(essai.rendre((SELECT entry_id FROM public.paiements_saisis WHERE profile_id = essai.eleve(n)), v, 'autre', 'Geste.', true, 'VIR-G') ->> 'etat' = 'validee', '13 : saisi accepte ' || n) FROM (VALUES (32,2000),(33,5500)) x(n,v);
SELECT essai.vrai(essai.paye(n) AND essai.gestes(n) = v, '13 : saisi : le mois reste paye : ' || essai.argent(n)) FROM (VALUES (32,2000),(33,5500)) x(n,v);

-- ------------------------------------------------------------------
-- 14. Ce que les ecrans lisent
-- ------------------------------------------------------------------
-- Les deux issues : le chiffre lu est celui que l'acceptation applique. 40 et 41 : la direction rend d'elle-meme (deux
-- paiements notes d'un seul grand montant, une part d'avance) ; 42 et 43 : une demande « autre » dans les 14 jours.
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(40,46) n;
SELECT essai.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,11000,''USD'',''essai'',gen_random_uuid()))', essai.eleve(n))) FROM generate_series(40,43) n;
CREATE TEMP TABLE s AS SELECT n, (SELECT entry_id FROM public.paiements_saisis WHERE profile_id = essai.eleve(n)) AS e, n % 2 = 0 AS sort FROM generate_series(40,43) n;
SELECT essai.suivie(n,1,1) FROM generate_series(40,43) n;
INSERT INTO r SELECT 'i'||n, essai.raison(essai.direction(format('SELECT public.remboursement_prevoir(%s)', e)), 'autre') FROM s WHERE n < 42;
-- « L'academie arrete » : aucune somme conseillee, des faits, et la direction saisit.
SELECT essai.vrai(x -> 'montant' = 'null'::jsonb AND x ->> 'aSaisir' = 'true' AND NOT x ? 'issues' AND x ->> 'possible' = 'true' AND x ->> 'droit' = 'false'
  AND x #>> '{faits,paye,mineur}' = '11000' AND x #>> '{faits,reste,mineur}' = '11000' AND x #>> '{faits,moisAVenir,mineur}' = '5500'
  AND x #>> '{faits,seancesSuivies}' = '1' AND x #>> '{faits,seancesManquees}' = '0' AND (x #>> '{faits,seancesRestantes}')::int >= 0, '14 : l''academie arrete : ' || x::text)
  FROM (SELECT essai.raison(essai.direction(format('SELECT public.remboursement_prevoir(%s)', e)), 'academie_arrete') AS x FROM s WHERE n < 42) y;
INSERT INTO r SELECT 'dem'||n, essai.demander(n, e, 'autre', 'Un mot privé.') FROM s WHERE n >= 42;
INSERT INTO r SELECT 'l'||s.n, x FROM s, jsonb_array_elements(essai.direction('SELECT public.finance_validations_lister(''en_attente'',NULL,NULL)')) x WHERE x ->> 'id' = essai.r('dem'||s.n) ->> 'id';
INSERT INTO r SELECT 'i'||n, essai.r('l'||n) -> 'remboursement' FROM s WHERE n >= 42;
SELECT essai.vrai(essai.r('i'||n) #>> '{issues,sort,montant,mineur}' = '10577' AND essai.r('i'||n) #>> '{issues,reste,montant,mineur}' = '10577'
  AND essai.r('i'||n) #>> '{issues,reste,geste,mineur}' = '5077' AND essai.r('i'||n) #>> '{issues,reste,aVenir,mineur}' = '5500', '14 : les deux issues ' || n || ' : ' || essai.r('i'||n)::text) FROM s;
INSERT INTO r SELECT 'x'||n, CASE WHEN n < 42 THEN essai.rendre(e, 10577, 'academie_arrete', NULL, NOT sort, 'VIR-I') ELSE essai.decider(essai.rid('dem'||n), 'accepter', NULL, NOT sort, NULL, 'VIR-I') END FROM s;
SELECT essai.vrai((essai.r('x'||n) #> '{montant}') = (essai.r('i'||n) #> CASE WHEN sort THEN '{issues,sort,montant}'::text[] ELSE '{issues,reste,montant}' END)
  AND essai.gestes(n) = CASE WHEN sort THEN 0 ELSE (essai.r('i'||n) #>> '{issues,reste,geste,mineur}')::bigint END
  AND essai.solde(n) = 0 AND essai.en_classe(n) <> sort AND NOT (essai.r('x'||n) -> 'remboursement' ? 'issues'), '14 : applique comme annonce ' || n || ' : ' || essai.r('x'||n)::text || essai.argent(n)) FROM s;
SELECT private.fac_emettre_facture(essai.eleve(n), essai.suivant(), NULL) FROM s WHERE NOT sort;
SELECT essai.vrai((SELECT statut = 'a_financer' AND total_mineur = 5500 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n) AND mois = essai.suivant()), '14 : la part a venir redevient a payer ' || n) FROM s WHERE NOT sort;
-- Une petite somme, et l'eleve sort : le mois commence est garde, l'argent d'avance non rendu reste a la famille.
SELECT essai.creer_eleve(47,1,'doit','ordinaire');
SELECT essai.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,11000,''USD'',''essai'',gen_random_uuid()))', essai.eleve(47)));
UPDATE public.paiements_saisis SET saisi_le = saisi_le - interval '40 days' WHERE profile_id = essai.eleve(47);
SELECT essai.vrai(essai.rendre((SELECT entry_id FROM public.paiements_saisis WHERE profile_id = essai.eleve(47)), 2000, 'autre', 'Peu.', false, 'VIR-P') ->> 'etat' = 'validee', '14 : petite somme');
SELECT essai.vrai(essai.solde(47) = 3500, '14 : 110 $ payes, 20 $ rendus, 55 $ gardes : ' || essai.argent(47));
-- La famille ne lit jamais les issues ; une raison sans choix n'en a pas.
SELECT essai.vrai(essai.famille(42, format('SELECT public.remboursement_prevoir(%s)', (SELECT e FROM s WHERE n = 42)))::text !~ 'issues' AND essai.famille(42,'SELECT public.mes_demandes_remboursement()')::text !~ 'issues|geste|aVenir', '14 : jamais a la famille');
SELECT essai.vrai(NOT (essai.raison(essai.direction(format('SELECT public.remboursement_prevoir(%s)', (SELECT e FROM s WHERE n = 41))), 'arret') ? 'issues'), '14 : seulement quand la direction choisit');

-- Les paiements a rendre : l'ancienne lecture ne montre que la carte, la nouvelle montre tout ce qui reste.
SELECT essai.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,5500,''USD'',''essai'',gen_random_uuid()))', essai.eleve(44)));
INSERT INTO q SELECT 'v45', essai.regler(45,'cs_s2b_45');
SELECT essai.vieillir(essai.c('v45'), 40);
CREATE FUNCTION essai.lire(p text) RETURNS jsonb LANGUAGE sql AS $$ SELECT essai.direction('SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY to_jsonb(x)::text), ''[]'') FROM public.' || p || ' x') $$;
SELECT essai.vrai(essai.lire('remboursement_eleves_remboursables()')::text !~ essai.eleve(44)::text AND essai.lire(format('remboursement_paiements_eleve(%L)', essai.eleve(44))) = '[]'::jsonb, '14 : l''application d''avant ne propose pas un paiement note a la main');
SELECT essai.vrai(essai.lire('remboursement_eleves_remboursables(true)')::text ~ essai.eleve(44)::text AND essai.lire('remboursement_eleves_remboursables(true)')::text ~ essai.eleve(45)::text
  AND essai.lire('remboursement_eleves_remboursables(true)')::text !~ essai.eleve(25)::text, '14 : la nouvelle : tout ce qui reste, rien de ce qui est rendu');
SELECT essai.vrai(essai.lire('remboursement_eleves_remboursables(false)') = essai.lire('remboursement_eleves_remboursables()'), '14 : sans p_tout : comme avant');
SELECT essai.vrai(essai.lire(format('remboursement_paiements_eleve(%L)', essai.eleve(45))) #>> '{0,detail,paiement_id}' = essai.p('v45',45)::text, '14 : l''identifiant du paiement');
SELECT essai.vrai(essai.lire(format('remboursement_paiements_eleve(%L,true)', essai.eleve(44))) @> jsonb_build_array(jsonb_build_object('commande_id', NULL, 'paye_mineur', 5500, 'detail',
  jsonb_build_object('paiement_id', (SELECT entry_id::text FROM public.paiements_saisis WHERE profile_id = essai.eleve(44)), 'moyen', 'autrement', 'reste_mineur', 5500))), '14 : un paiement note a la main : ' || essai.lire(format('remboursement_paiements_eleve(%L,true)', essai.eleve(44)))::text);
SELECT essai.vrai(essai.famille(44, 'SELECT to_jsonb(count(*)) FROM public.remboursement_eleves_remboursables(true)') ->> 'refus' = '42501'
  AND essai.famille(44, format('SELECT to_jsonb(count(*)) FROM public.remboursement_paiements_eleve(%L,true)', essai.eleve(44))) ->> 'refus' = '42501', '14 : reserve a la direction');

-- La comptabilite : ni avis, ni demande, ni decision.
INSERT INTO auth.users(id,email) VALUES ('a0000000-0000-4000-8000-0000000000c1','cpt@test.invalid');
INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender) VALUES ('a0000000-0000-4000-8000-0000000000c1','ES-CPT-1','accountant','Compta','ES','active','female');
INSERT INTO r SELECT 'd45', essai.demander(45, essai.p('v45',45), 'autre', 'Un mot privé.');
SELECT essai.vrai(essai.avis('a0000000-0000-4000-8000-0000000000c1', NULL) = 0 AND (SELECT count(*) = 1 FROM public.notifications WHERE destinataire = 'a0000000-0000-4000-8000-000000000001' AND params ->> 'demande_id' = essai.r('d45') ->> 'id'), '14 : l''avis part a la direction seule');
SELECT essai.vrai(essai.appel('a0000000-0000-4000-8000-0000000000c1','accountant',NULL,'SELECT public.finance_validations_lister(NULL,NULL,NULL)') = '[]'::jsonb
  AND essai.appel('a0000000-0000-4000-8000-0000000000c1','accountant',NULL,format('SELECT public.remboursement_demande_decider(%L,''refuser'',NULL,NULL,''x'',NULL,gen_random_uuid())', essai.rid('d45'))) ->> 'refus' = '42501', '14 : la comptabilite ne lit que ce qu''elle a soumis, et ne decide pas');

-- Les dates : seulement celles qui sont notees.
INSERT INTO q SELECT 'v46', essai.regler(46,'cs_s2b_46');
INSERT INTO r SELECT 'd46', essai.demander(46, essai.p('v46',46), 'retractation');
CREATE FUNCTION essai.dates(p text) RETURNS text LANGUAGE sql AS $$ SELECT concat_ws(',', CASE WHEN x ->> 'envoyeLe' IS NOT NULL THEN 'envoye' END, CASE WHEN x ->> 'rembourseLe' IS NOT NULL THEN 'rembourse' END, CASE WHEN x ->> 'echecLe' IS NOT NULL THEN 'echec' END) FROM essai.lue(46, p) x WHERE x ?& ARRAY['envoyeLe','rembourseLe','echecLe'] $$;
SELECT essai.vrai(essai.dates('d46') = '', '14 : demandee : aucune date');
SELECT essai.vrai(essai.decider(essai.rid('d46'), 'accepter') ->> 'etat' = 'validee', '14 : acceptee');
SELECT essai.vrai(essai.dates('d46') = '', '14 : acceptee, pas encore envoyee : aucune date');
SELECT public.remboursement_resultat_stripe(remboursement_id, 're_s2b46', NULL) FROM public.demandes_remboursement WHERE id = essai.rid('d46');
SELECT essai.vrai(essai.dates('d46') = 'envoye', '14 : envoyee : ' || essai.dates('d46'));
SELECT essai.rembourser(essai.c('v46'), 5500, 's2b46');
SELECT public.remboursement_solder_stripe('re_s2b46');
SELECT essai.vrai(essai.dates('d46') = 'rembourse' AND (essai.lue(46,'d46') ->> 'rembourseLe')::timestamptz = (SELECT cree_le FROM public.remboursements_paiement WHERE commande_id = essai.c('v46')), '14 : remboursee : la date de l''avis de Stripe : ' || essai.dates('d46'));
SELECT essai.banque_refuse(essai.c('v46'), 5500, 's2b46');
SELECT essai.vrai(essai.dates('d46') = 'echec' AND (essai.lue(46,'d46') ->> 'echecLe')::timestamptz = (SELECT cree_le FROM public.remboursements_echecs WHERE commande_id = essai.c('v46')), '14 : refusee par la banque : ' || essai.dates('d46'));
SELECT essai.vrai(essai.decider(essai.rid('d46'), 'accepter') ->> 'etat' = 'validee', '14 : renvoyee');
SELECT essai.vrai(essai.dates('d46') = '', '14 : renvoyee, pas encore partie : aucune date d''avant');
SELECT essai.arrive(essai.c('v46'), 5500, 's2b46b');
SELECT essai.vrai(essai.dates('d46') = 'rembourse' AND (essai.lue(46,'d46') ->> 'rembourseLe')::timestamptz = (SELECT max(cree_le) FROM public.remboursements_paiement WHERE commande_id = essai.c('v46')), '14 : la date du second envoi');
-- ------------------------------------------------------------------
-- 15. Ce que le relecteur cherche : donnees d'avant, avis en retard, paiement a plusieurs
-- ------------------------------------------------------------------
-- Deux enfants payes ensemble. Le premier sort, ses seances gardees ; le remboursement du second ne remet pas « paye » un
-- mois dont l'argent n'est plus la : s'il revient, son mois se paie.
SELECT essai.creer_eleve(48,1,'a_jour','ordinaire');
SELECT essai.creer_eleve(48,2,'a_jour','ordinaire');
CREATE TEMP TABLE o48 AS SELECT * FROM essai.ouvrir(48, essai.recap(48, essai.choix(48,1) || essai.choix(48,2)), 'cs_s2b_48');
SELECT essai.payer(c,'cs_s2b_48') FROM o48;
INSERT INTO q SELECT 'v48', c FROM o48;
SELECT essai.suivie(48,1,1);
INSERT INTO r SELECT 'd48', essai.demander(48, essai.p('v48',48,1), 'retractation');
SELECT essai.vrai(essai.decider(essai.rid('d48'), 'accepter') ->> 'etat' = 'validee', '15 : le premier enfant sort');
CREATE FUNCTION essai.arrive_pour(p_c uuid, n int, k int, p_cumul bigint, p_id text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; x public.commandes_recharge;
BEGIN
  SELECT * INTO x FROM public.commandes_recharge WHERE id = p_c;
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.remboursement_resultat_stripe(d.id, 're_' || p_id, NULL) FROM (SELECT id FROM public.remboursements_demandes WHERE commande_id = p_c AND profile_id = essai.eleve(n,k) AND etat = 'confirmee') d;
  v := public.remboursement_evenement_stripe('evt_r_'||p_id,'charge.refunded',x.environnement,x.paiement_prestataire,p_cumul,'usd',NULL,NULL,NULL,essai.eleve(n,k));
  PERFORM public.remboursement_solder_stripe('re_' || p_id);
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
GRANT EXECUTE ON FUNCTION essai.arrive_pour(uuid,int,int,bigint,text) TO service_role;
CREATE TEMP TABLE m48 AS SELECT montant_mineur AS m FROM public.demandes_remboursement WHERE id = essai.rid('d48');
SELECT essai.vrai(essai.arrive_pour(essai.c('v48'), 48, 1, (SELECT m FROM m48), 's2b48a') = 'rembourse', '15 : premier remboursement');
SELECT essai.vrai((SELECT annule_le IS NOT NULL FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(48,1)) AND essai.solde(48,1) = 0, '15 : son mois n''est plus paye : ' || essai.argent(48,1));
SELECT essai.vrai(essai.arrive_pour(essai.c('v48'), 48, 2, (SELECT m FROM m48) + 1000, 's2b48b') = 'rembourse', '15 : une part du second');
SELECT essai.vrai((SELECT annule_le IS NOT NULL FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(48,1)), '15 : le mois du premier reste a payer : ' || essai.argent(48,1));
SELECT essai.vrai((SELECT annule_le IS NULL FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(48,2)), '15 : celui du second reste paye en partie : ' || essai.argent(48,2));

-- L'application d'avant confirme sans demande et son envoi se perd : la direction le retrouve et le renvoie.
SELECT essai.creer_eleve(49,1,'a_jour','ordinaire');
INSERT INTO q SELECT 'v49', essai.regler(49,'cs_s2b_49');
INSERT INTO r SELECT 'c49', essai.direction(format('SELECT to_jsonb(public.remboursement_confirmer(%L,%L,5500,gen_random_uuid()))', essai.c('v49'), essai.eleve(49)));
INSERT INTO r SELECT 'l49', essai.direction(format('SELECT public.finance_validations_lister(NULL,''remboursement'',%L)', essai.eleve(49)));
SELECT essai.vrai(jsonb_array_length(essai.r('l49')) = 1 AND (essai.r('l49') #>> '{0,remboursement,aEnvoyer}')::boolean
  AND essai.r('l49') #>> '{0,remboursement,remboursementId}' = essai.r('c49') #>> '{}' AND essai.r('l49') #>> '{0,etat}' = 'validee'
  AND essai.r('l49') #>> '{0,raison}' = 'non_precisee', '15 : un remboursement confirme sans demande se lit et se renvoie : ' || essai.r('l49')::text);
SELECT essai.arrive(essai.c('v49'), 5500, 's2b49');
SELECT essai.vrai(essai.offre(49) LIKE '1 mois%' AND essai.solde(49) = 0, '15 : rendu, le mois redevient payable : ' || essai.offre(49));

-- Le journal du compte : un mois facture se lit comme un mois, avec sa date ; une seance reste une seance.
SELECT essai.creer_eleve(50,1,'doit','ordinaire');
SELECT essai.regler(50,'cs_s2b_50');
SELECT essai.vrai((SELECT private.bf1_mouvement_json(w) @> jsonb_build_object('nature','debit_periode','periode',to_char(essai.mois(),'YYYY-MM-DD'))
    FROM public.wallet_entries w JOIN public.factures_mensuelles f ON f.debit_entry_id = w.id WHERE f.profile_id = essai.eleve(50) AND f.total_mineur > 0),
  '15 : le debit d''un mois : ' || (SELECT string_agg(private.bf1_mouvement_json(w)::text, ' ') FROM public.wallet_entries w WHERE beneficiaire_id = essai.eleve(50)));
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id)
SELECT w.id, 1, 'USD', 'debit', essai.eleve(50) FROM public.wallets w WHERE w.household_id = essai.foyer(50);
SELECT essai.vrai((SELECT private.bf1_mouvement_json(w) @> '{"nature":"debit","periode":null}' FROM public.wallet_entries w WHERE beneficiaire_id = essai.eleve(50) ORDER BY id DESC LIMIT 1), '15 : un autre debit ne change pas');

-- Pourquoi la somme se rend en entier : une place payee d'avance, ou de l'argent sans mois.
SELECT essai.vrai(private.fn115c_montant_propose(essai.c('v45'), essai.eleve(45)) ? 'inutilise_mineur'
  AND (private.remb_saisi_propose((SELECT entry_id FROM public.paiements_saisis WHERE profile_id = essai.eleve(44))) -> 'inutilise_mineur') IS NOT NULL, '15 : la part pas encore utilisee, carte ou non');
SELECT essai.vrai((private.remb_saisi_propose(entry_id) ->> 'inutilise_mineur')::bigint
    = CASE WHEN private.remb_saisi_propose(entry_id) ->> 'regle' = 'prepaiement' THEN (private.remb_saisi_propose(entry_id) ->> 'montant_mineur')::bigint ELSE 0 END, '15 : inutilise, note a la main')
  FROM public.paiements_saisis WHERE profile_id IN (essai.eleve(44), essai.eleve(47));

-- ------------------------------------------------------------------
-- 16. Parti le jour dit, mais deja sans classe : l'argent attend quand meme la direction, une seule fois
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(51,52) n;
INSERT INTO q SELECT 'z'||n, essai.regler(n,'cs_s2b_'||n) FROM generate_series(51,52) n;
SELECT essai.vieillir(essai.c('z'||n), 3) FROM generate_series(51,52) n;
SELECT essai.vrai(essai.direction(format('SELECT public.enregistrer_depart(%L,%L,''depart_famille'',''essai'',gen_random_uuid())', essai.eleve(n), private.jour_academie() + 3)) ->> 'ok' = 'true', '16 : fixture : depart ' || n) FROM generate_series(51,52) n;
SELECT essai.vrai(essai.direction(format('SELECT public.retirer_de_classe(%L,%L,''essai'',gen_random_uuid())', essai.eleve(52),
  (SELECT groupe_id FROM public.groupe_membres WHERE student_id = essai.eleve(52) AND left_at IS NULL))) ->> 'ok' = 'true', '16 : fixture : sorti avant la date');
SELECT private.ge_departs_echus();
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.demandes_remboursement WHERE profile_id IN (essai.eleve(51), essai.eleve(52))), '16 : rien avant la date');
SET LOCAL session_replication_role = replica;
UPDATE public.eleve_departs SET date_effet = private.jour_academie() WHERE eleve_id IN (essai.eleve(51), essai.eleve(52));
SET LOCAL session_replication_role = origin;
SELECT private.ge_departs_echus();
SELECT private.ge_departs_echus();
SELECT essai.vrai((SELECT count(*) = 1 AND bool_and(origine = 'depart' AND etat = 'ouverte' AND conseille_mineur = 5500) FROM public.demandes_remboursement WHERE profile_id = essai.eleve(n)), '16 : une demande, une seule : ' || n) FROM generate_series(51,52) n;
UPDATE public.demandes_remboursement SET etat = 'retiree' WHERE profile_id = essai.eleve(52);
SELECT private.ge_departs_echus();
SELECT essai.vrai((SELECT count(*) = 1 FROM public.demandes_remboursement WHERE profile_id = essai.eleve(52)), '16 : une demande fermee ne revient pas');

-- ------------------------------------------------------------------
-- 17. Le mois du et l'avance sont dans deux paiements ; le mois du est rendu
-- ------------------------------------------------------------------
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(53,55) n;
INSERT INTO q SELECT 'du'||n, essai.regler(n,'cs_s2b_du'||n) FROM generate_series(53,55) n;
INSERT INTO q SELECT 'av'||n, essai.regler(n,'cs_s2b_av'||n) FROM generate_series(53,55) n;
SELECT essai.vieillir(c, 40) FROM q WHERE cle IN ('du53','av53','du54','av54');
CREATE FUNCTION essai.avances(n int) RETURNS bigint LANGUAGE sql AS $$ SELECT count(*) FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(n) AND annule_le IS NULL $$;
SELECT essai.vrai(essai.avances(n) = 1 AND essai.solde(n) = 5500, '17 : le mois et l''avance sont payes, foyer ' || n) FROM generate_series(53,55) n;
-- Un geste, l'eleve reste : l'avance de l'autre paiement reste payee, avant et apres un refus de la banque.
SELECT essai.vrai(essai.rendre(essai.p('du53',53),5500,'autre','Geste.',true) ->> 'etat' = 'validee', '17 : geste accorde');
SELECT essai.vrai(essai.arrive(essai.c('du53'),5500,'g53') = 'rembourse', '17 : geste envoye');
SELECT essai.vrai(essai.avances(53) = 1 AND essai.solde(53) = 5500, '17 : un geste ne retire pas l''avance deja payee');
SELECT essai.vrai(essai.banque_refuse(essai.c('du53'),5500,'g53') = 'echec_repris' AND essai.avances(53) = 1 AND essai.solde(53) = 5500, '17 : la banque refuse le geste, l''avance reste payee');
-- L'eleve sort : l'argent de l'avance reste a rendre, dans et hors des 14 jours.
SELECT essai.vrai(essai.rendre(essai.p('du54',54),5500,'autre','Geste.',false) ->> 'etat' = 'validee' AND essai.arrive(essai.c('du54'),5500,'g54') = 'rembourse', '17 : rendu, l''eleve sort');
SELECT essai.vrai(essai.rendre(essai.p('du55',55),NULL,'retractation') ->> 'etat' = 'validee' AND essai.arrive(essai.c('du55'),5500,'g55') = 'rembourse', '17 : annule dans les 14 jours');
SELECT essai.vrai(essai.avances(n) = 1 AND (private.fn115c_montant_propose(essai.c('av'||n), essai.eleve(n)) ->> 'montant_mineur')::bigint = 5500
  AND essai.offre(n) = 'rien a payer', '17 : apres la sortie, l''avance reste a rendre et rien n''est a payer, foyer ' || n) FROM generate_series(54,55) n;
SELECT essai.vrai(essai.rendre(essai.p('av'||n,n),NULL,CASE n WHEN 54 THEN 'arret' ELSE 'retractation' END) ->> 'etat' = 'validee'
  AND essai.arrive(essai.c('av'||n),5500,'h'||n) = 'rembourse', '17 : l''avance est rendue, foyer ' || n) FROM generate_series(54,55) n;
SELECT essai.vrai(essai.avances(n) = 0 AND essai.solde(n) = 0 AND essai.offre(n) = 'rien a payer', '17 : tout est rendu, rien n''est du, foyer ' || n) FROM generate_series(54,55) n;

-- ------------------------------------------------------------------
-- 18. Relances, avis et l'ancien bouton « Valider »
-- ------------------------------------------------------------------
-- Deux factures du mois prochain ; un des deux eleves n'est plus en classe : lui seul ne recoit pas de relance.
SELECT essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(56,57) n;
SELECT private.fac_emettre_facture(essai.eleve(n), essai.suivant(), NULL) FROM generate_series(56,57) n;
SET LOCAL session_replication_role = replica;
UPDATE public.groupe_membres SET left_at = now(), left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id = essai.eleve(56) AND left_at IS NULL;
SET LOCAL session_replication_role = origin;
SELECT essai.vrai((SELECT count(*) = 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n) AND mois = essai.suivant() AND statut = 'a_financer' AND total_mineur > 0), '18 : fixture : facture du mois prochain, ' || n) FROM generate_series(56,57) n;
SELECT private.fac_traiter_relances(essai.suivant() - j) FROM (SELECT DISTINCT unnest(p.jours_relance) AS j FROM public.politiques_commerciales p JOIN public.factures_mensuelles f ON f.politique_version = p.version AND f.profile_id = essai.eleve(57)) x;
SELECT essai.vrai(EXISTS (SELECT 1 FROM public.relances_paiement WHERE profile_id = essai.eleve(57) AND action = 'relance')
  AND NOT EXISTS (SELECT 1 FROM public.relances_paiement WHERE profile_id = essai.eleve(56)), '18 : pas de relance pour un eleve sorti');
-- L'ancien bouton « Valider » decide une demande de remboursement, une fois.
SELECT essai.creer_eleve(58,1,'doit','ordinaire');
INSERT INTO q SELECT 'v58', essai.regler(58,'cs_s2b_58');
INSERT INTO r SELECT 'd58', essai.demander(58, essai.p('v58',58), NULL);
SELECT essai.vrai(essai.direction(format('SELECT public.finance_validation_decider(%L,''valider'',NULL,gen_random_uuid())', essai.rid('d58'))) ->> 'etat' = 'validee', '18 : « Valider » accepte la demande');
SELECT essai.vrai((SELECT count(*) = 1 AND bool_and(etat = 'acceptee') FROM public.demandes_remboursement WHERE profile_id = essai.eleve(58)), '18 : une demande, acceptee');
-- La direction est prevenue d'une demande, jamais de sa propre decision.
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'remboursement_demande' AND params ? 'remboursement_id'), '18 : aucun avis de sa propre decision');
-- Le push dit la decision (acceptee, refusee), sans somme ni raison.
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth) SELECT essai.titulaire(58), 'https://fcm.googleapis.com/fcm/send/s2b58', 'B' || repeat('A',86), repeat('A',22);
INSERT INTO public.push_sortants (notification_id, destinataire, evenement, portee, destination)
SELECT n.id, n.destinataire, n.evenement, 'foyer', n.destination FROM public.notifications n
 WHERE n.destinataire = essai.titulaire(58) AND n.evenement = 'remboursement_demande' AND n.params ? 'etat'
   AND NOT EXISTS (SELECT 1 FROM public.push_sortants s WHERE s.notification_id = n.id);
UPDATE public.push_sortants SET statut = 'en_attente', prochaine_tentative = now() - interval '1 day' WHERE destinataire = essai.titulaire(58);
CREATE TEMP TABLE pousse AS SELECT e FROM jsonb_array_elements(public.push_reserver(100)) e;
SELECT essai.vrai((SELECT count(*) > 0 AND bool_and(e ->> 'motif_code' = 'acceptee' AND e::text NOT LIKE '%5500%') FROM pousse WHERE e ->> 'evenement' = 'remboursement_demande'), '18 : le push dit la decision : ' || coalesce((SELECT jsonb_agg(e) FROM pousse)::text,'rien'));

-- ------------------------------------------------------------------
-- 19. La cloche : « Traiter la demande » tant que la demande attend, jamais apres (20261226390432)
-- ------------------------------------------------------------------
-- La direction de l'essai a-t-elle encore un geste a faire pour cette demande ? null : aucun avis.
CREATE FUNCTION essai.geste(p_d uuid) RETURNS boolean LANGUAGE sql AS $$
  SELECT bool_or(geste_requis AND geste_fait_le IS NULL AND ecartee_le IS NULL) FROM public.notifications
   WHERE destinataire = 'a0000000-0000-4000-8000-000000000001' AND evenement = 'remboursement_demande' AND params ->> 'demande_id' = p_d::text $$;
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(59,62) n;
INSERT INTO q SELECT 'cl'||n, essai.regler(n,'cs_s2b_cl'||n) FROM generate_series(59,62) n;
SELECT essai.vieillir(essai.c('cl'||n), 40) FROM generate_series(59,61) n;
INSERT INTO r SELECT 'cl'||n, essai.demander(n, essai.p('cl'||n,n), 'autre', 'Un mot.') FROM generate_series(59,61) n;
SELECT essai.vrai(essai.geste(essai.rid('cl'||n)), '19 : la direction a une demande a traiter, foyer ' || n) FROM generate_series(59,61) n;
UPDATE public.notifications SET lu_le = now() WHERE evenement = 'remboursement_demande' AND params ->> 'demande_id' = essai.rid('cl59')::text;
SELECT essai.vrai(essai.geste(essai.rid('cl59')), '19 : la lire ne la traite pas');
SELECT essai.vrai(essai.decider(essai.rid('cl59'), 'refuser') ->> 'refus' = 'RV002' AND essai.geste(essai.rid('cl59')), '19 : une decision qui n''aboutit pas laisse le geste');
SELECT essai.vrai(essai.decider(essai.rid('cl59'), 'refuser', NULL, NULL, 'Le mois est commence.') ->> 'etat' = 'refusee' AND NOT essai.geste(essai.rid('cl59')), '19 : refusee, plus rien a traiter');
SELECT essai.vrai(essai.decider(essai.rid('cl60'), 'accepter', 1000, true, 'Une part.') ->> 'etat' = 'validee' AND NOT essai.geste(essai.rid('cl60')), '19 : acceptee, plus rien a traiter');
SELECT essai.vrai(essai.geste(essai.rid('cl61')), '19 : la demande d''une autre famille attend toujours');
UPDATE public.demandes_remboursement SET etat = 'retiree' WHERE id = essai.rid('cl61');
SELECT essai.vrai(NOT essai.geste(essai.rid('cl61')), '19 : retiree, plus rien a traiter');
-- Un depart, deux paiements, un seul avis : il mene a la demande qui attend encore, et s'eteint avec la derniere.
INSERT INTO q SELECT 'cl62b', essai.regler(62,'cs_s2b_cl62b');
INSERT INTO public.eleve_departs(eleve_id,foyer_id,nature,date_effet,motif,enregistre_par)
VALUES (essai.eleve(62),essai.foyer(62),'depart_famille',private.jour_academie(),'essai','a0000000-0000-4000-8000-000000000001');
CREATE TEMP TABLE dep AS SELECT id, essai.geste(id) AS geste FROM public.demandes_remboursement WHERE profile_id = essai.eleve(62) AND origine = 'depart';
SELECT essai.vrai((SELECT count(*) = 2 AND count(*) FILTER (WHERE geste) = 1 FROM dep), '19 : un depart, deux demandes, un avis : ' || (SELECT jsonb_agg(dep) FROM dep)::text);
SELECT essai.vrai(essai.decider((SELECT id FROM dep WHERE geste), 'refuser', NULL, NULL, 'Garde.') ->> 'etat' = 'refusee'
  AND essai.geste((SELECT id FROM dep WHERE geste IS NOT TRUE)) AND essai.geste((SELECT id FROM dep WHERE geste)) IS NULL, '19 : l''avis mene a l''autre demande');
SELECT essai.vrai(essai.decider((SELECT id FROM dep WHERE geste IS NOT TRUE), 'refuser', NULL, NULL, 'Garde.') ->> 'etat' = 'refusee'
  AND NOT essai.geste((SELECT id FROM dep WHERE geste IS NOT TRUE)), '19 : la derniere est decidee, plus rien a traiter');
-- Pour toutes les demandes de cet essai : un geste chez la direction si, et seulement si, une demande attend. Jamais chez la famille.
SELECT essai.vrai(count(*) > 10 AND bool_and(CASE WHEN n.params ->> 'portee' = 'direction'
    THEN n.geste_requis AND (n.geste_fait_le IS NULL) = EXISTS (SELECT 1 FROM public.demandes_remboursement d
      WHERE d.etat = 'ouverte' AND n.params ->> 'source_id' = CASE WHEN d.origine = 'depart' THEN 'depart:' || d.profile_id::text ELSE d.id::text END)
    ELSE NOT n.geste_requis END), '19 : la cloche dit vrai pour toutes les demandes')
  FROM public.notifications n WHERE n.evenement = 'remboursement_demande';
\o
SELECT 'OK s2b demande' AS resultat;
ROLLBACK;
