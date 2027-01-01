-- PAIEMENT S2d (25/12/2026), migration 20261226390465 : une somme « a verifier », comptee par la direction, puis rendue.
-- L'argent est chez Stripe : la direction le rend la-bas et le note dans l'application, dans un ordre ou dans l'autre. Il ne
-- sort du compte de l'eleve qu'une fois. Foyers fictifs, transaction annulee.
--   1. note, puis l'avis de Stripe ;   2. en partie ;   3. l'avis d'abord ;   4. demande de la famille ;   5. refus de la banque ;
--   6. contestation ouverte, gagnee, perdue ;   7. deux enfants, deux comptes ;   8. compte en partie, dossier ouvert ;
--   9. un paiement ordinaire note a la main ne change pas.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
CREATE TEMP TABLE c(n int PRIMARY KEY, id uuid, reference text);
GRANT SELECT ON c TO authenticated, service_role;
CREATE FUNCTION pg_temp.appel(p_qui uuid, p_role text, p_foyer uuid, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_d text;
BEGIN
  PERFORM essai.qui(p_qui, p_role, p_foyer);
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated'; EXECUTE p_sql INTO v; EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_d = PG_EXCEPTION_DETAIL;
    IF SQLSTATE IN ('42703', '42883', '42P01', '42601', '23514', '23505') THEN RAISE; END IF;
    v := jsonb_build_object('refus', SQLSTATE, 'detail', v_d);
  END;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.direction(p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT pg_temp.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, p_sql) $$;
CREATE FUNCTION pg_temp.famille(p int, p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT pg_temp.appel(essai.titulaire(p), 'guardian', essai.foyer(p), p_sql) $$;
-- Stripe a encaisse p_recu au lieu de la somme demandee.
CREATE FUNCTION pg_temp.encaisse(p int, p_recu bigint, p_enfants int DEFAULT 1) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record; v jsonb := '[]'; t text;
BEGIN
  PERFORM essai.creer_foyer(p);
  FOR k IN 1..p_enfants LOOP PERFORM essai.creer_eleve(p,k,'doit','ordinaire'); END LOOP;
  FOR k IN 1..p_enfants LOOP v := v || essai.choix(p,k); END LOOP;
  SELECT * INTO a FROM essai.ouvrir(p, essai.recap(p, v), 'cs_d_'||p);
  UPDATE public.commandes_recharge SET environnement = 'live' WHERE id = a.c;
  INSERT INTO c SELECT p, id, reference FROM public.commandes_recharge WHERE id = a.c;
  EXECUTE 'SET LOCAL ROLE service_role';
  t := public.recharge_evenement_stripe('evt_d_'||p,'checkout.session.completed','live',a.c,'cs_d_'||p,'pi_d_'||p,'paid',p_recu,'usd');
  EXECUTE 'RESET ROLE';
  PERFORM essai.vrai(t = 'montant_incoherent', 'fixture : encaisse autrement, foyer '||p||' : '||t);
END $$;
CREATE FUNCTION pg_temp.compter(p int, p_somme bigint, k int DEFAULT 1) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  v := pg_temp.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,%s,''USD'',%L,gen_random_uuid()))', essai.eleve(p,k), p_somme, (SELECT reference FROM c WHERE n=p)));
  PERFORM essai.vrai(v ->> 'refus' IS NULL, 'fixture : compte, foyer '||p||' : '||v::text);
  RETURN (SELECT max(entry_id) FROM public.paiements_saisis WHERE profile_id = essai.eleve(p,k));
END $$;
CREATE TEMP TABLE e(n int, k int, id bigint, PRIMARY KEY (n, k));
CREATE FUNCTION pg_temp.e(p int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$ SELECT id FROM e WHERE e.n = p AND e.k = $2 $$;
-- Un foyer d'un enfant, p_recu recu, tout compte (ou p_compte).
CREATE FUNCTION pg_temp.foyer(p int, p_recu bigint, p_compte bigint DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.encaisse(p, p_recu); INSERT INTO e VALUES (p, 1, pg_temp.compter(p, coalesce(p_compte, p_recu))); END $$;
CREATE FUNCTION pg_temp.noter(p_entry bigint, p_somme bigint, p_raison text DEFAULT 'autre', p_reste boolean DEFAULT false) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.direction(format('SELECT public.remboursement_rendre(%s,%L,%L,''essai'',%L,''rendu chez Stripe'',gen_random_uuid())', p_entry, p_somme, p_raison, p_reste)) $$;
-- Onze minutes passent.
CREATE FUNCTION pg_temp.attendre(p int) RETURNS void LANGUAGE sql AS $$
  UPDATE public.demandes_remboursement SET decide_le = decide_le - interval '11 minutes' WHERE household_id = essai.foyer(p) AND decide_le IS NOT NULL;
  UPDATE public.remboursements_paiement SET cree_le = cree_le - interval '11 minutes' WHERE commande_id = (SELECT id FROM c WHERE n = p) $$;
-- Les avis de Stripe. La liste entiere des remboursements (la fonction Edge de ce lot), ou le seul cumul (celle d'avant).
CREATE TEMP TABLE re(n int, id text PRIMARY KEY, montant bigint, statut text DEFAULT 'succeeded', rang serial);
CREATE SEQUENCE pg_temp.evt; GRANT USAGE ON SEQUENCE pg_temp.evt TO service_role;
CREATE FUNCTION pg_temp.avis(p int, p_voie text DEFAULT 'neuf', p_evt text DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE t text; v jsonb; s bigint; e text := coalesce(p_evt, 'evt_r_'||nextval('pg_temp.evt'));
BEGIN
  SELECT jsonb_agg(jsonb_build_object('id',id,'montant',montant,'statut',statut,'demande',NULL,'cause',NULL) ORDER BY rang), sum(montant) INTO v, s FROM re WHERE n = p;
  EXECUTE 'SET LOCAL ROLE service_role';
  t := CASE WHEN p_voie = 'neuf' THEN public.remboursement_charge_stripe(e,'live','pi_d_'||p,'usd',v)
            ELSE public.remboursement_evenement_stripe(e,'charge.refunded','live','pi_d_'||p,s,'usd') END;
  EXECUTE 'RESET ROLE'; RETURN t;
END $$;
CREATE FUNCTION pg_temp.stripe_rend(p int, p_id text, p_somme bigint, p_voie text DEFAULT 'neuf') RETURNS text LANGUAGE plpgsql AS $$
BEGIN INSERT INTO re(n,id,montant) VALUES (p,p_id,p_somme); RETURN pg_temp.avis(p,p_voie); END $$;
CREATE FUNCTION pg_temp.refuse(p int, p_id text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE t text; s bigint;
BEGIN
  UPDATE re SET statut = 'failed' WHERE id = p_id RETURNING montant INTO s; EXECUTE 'SET LOCAL ROLE service_role';
  t := public.remboursement_echec_stripe('evt_x_'||p_id,'refund.failed','live',p_id,'pi_d_'||p,s,'usd','failed','declined');
  EXECUTE 'RESET ROLE'; RETURN t;
END $$;
CREATE FUNCTION pg_temp.litige(p int, p_type text, p_somme bigint, p_statut text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE t text;
BEGIN
  EXECUTE 'SET LOCAL ROLE service_role';
  t := public.remboursement_evenement_stripe('evt_l_'||nextval('pg_temp.evt'),'charge.dispute.'||p_type,'live','pi_d_'||p,p_somme,'usd','dp_d_'||p,p_statut,CASE WHEN p_type = 'closed' THEN 1500 END);
  EXECUTE 'RESET ROLE'; RETURN t;
END $$;
-- Ce qui est vraiment sorti du compte de l'eleve pour ce paiement, et ce qui peut encore se rendre dans l'application.
CREATE FUNCTION pg_temp.sorti(p int, k int DEFAULT 1) RETURNS bigint LANGUAGE plpgsql AS $$ BEGIN RETURN
  coalesce((SELECT sum(amount_minor) FROM public.wallet_entries WHERE beneficiaire_id = essai.eleve(p,k) AND reference_type = 'refund'),0)
  - coalesce((SELECT sum(amount_minor) FROM public.wallet_entries WHERE beneficiaire_id = essai.eleve(p,k) AND reference_type = 'credit' AND reference_id = (SELECT id FROM c WHERE n = p)),0); END $$;
CREATE FUNCTION pg_temp.est(p int, p_sorti bigint, p_reste bigint, p_dit text, k int DEFAULT 1) RETURNS void LANGUAGE sql AS $$
  SELECT essai.vrai(pg_temp.sorti(p,k) = p_sorti AND private.remb_reste(pg_temp.e(p,k)) = p_reste,
    p_dit||' : sorti '||pg_temp.sorti(p,k)||', reste '||private.remb_reste(pg_temp.e(p,k))) $$;
CREATE FUNCTION pg_temp.etape(p int) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(private.remb_etape(d), ',' ORDER BY d.demande_le) FROM public.demandes_remboursement d WHERE d.household_id = essai.foyer(p) $$;
CREATE FUNCTION pg_temp.dit(p_vu text, p_attendu text, p_dit text) RETURNS void LANGUAGE sql AS $$ SELECT essai.vrai(p_vu IS NOT DISTINCT FROM p_attendu, p_dit||' : '||coalesce(p_vu,'rien')) $$;
CREATE FUNCTION pg_temp.dossier(p int) RETURNS text LANGUAGE sql AS $$
  SELECT 'rendu '||rendu_mineur||', compte '||compte_mineur||', '||coalesce(clos_comment,'ouvert') FROM public.paiements_a_verifier JOIN c ON c.id = commande_id WHERE c.n = p $$;

-- 1. Note dans l'application, puis l'avis de Stripe : une seule sortie, par les deux voies, et l'avis rejoue
SELECT pg_temp.foyer(n, 10000) FROM generate_series(101,102) n;
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(n), 10000) ->> 'refus', NULL, '1 : la direction note le remboursement') FROM generate_series(101,102) n;
SELECT pg_temp.est(n, 10000, 0, '1 : note, sorti une fois') FROM generate_series(101,102) n;
SELECT pg_temp.stripe_rend(101, 're_101', 10000), pg_temp.stripe_rend(102, 're_102', 10000, 'ancien');
SELECT pg_temp.avis(101), pg_temp.avis(102, 'ancien');
SELECT pg_temp.est(n, 10000, 0, '1 : l''avis de Stripe ne le ressort pas') FROM generate_series(101,102) n;
SELECT pg_temp.dit(pg_temp.dossier(101), 'rendu 10000, compte 0, compte', '1 : le dossier');
SELECT pg_temp.dit(pg_temp.etape(101), 'remboursee', '1 : la demande');

-- 2. En partie : 4 000 notes puis rendus, puis tout le reste rendu chez Stripe sans rien noter
SELECT pg_temp.foyer(201, 10000), pg_temp.noter(pg_temp.e(201), 4000), pg_temp.stripe_rend(201, 're_201a', 4000);
SELECT pg_temp.est(201, 4000, 6000, '2 : une partie, une fois');
SELECT pg_temp.stripe_rend(201, 're_201b', 6000);
SELECT pg_temp.est(201, 10000, 0, '2 : le reste, une fois');
-- Deux parts notees avant le moindre avis, rendues chez Stripe en une fois
SELECT pg_temp.foyer(202, 10000), pg_temp.noter(pg_temp.e(202), 3000), pg_temp.attendre(202), pg_temp.noter(pg_temp.e(202), 2000);
SELECT pg_temp.stripe_rend(202, 're_202', 5000);
SELECT pg_temp.est(202, 5000, 5000, '2 : deux parts notees, un seul avis');

-- 3. L'avis de Stripe d'abord, puis la direction veut le noter
SELECT pg_temp.foyer(301, 10000), pg_temp.stripe_rend(301, 're_301', 4000);
SELECT pg_temp.est(301, 4000, 6000, '3 : l''avis a sorti la part');
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(301), 4000) ->> 'refus', 'RB013', '3 : la meme somme, a l''instant');
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(301), 1000) ->> 'refus', 'RB013', '3 : une autre somme, a l''instant');
SELECT pg_temp.attendre(301);
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(301), 4000) ->> 'refus', 'RB013', '3 : la meme somme, plus tard');
SELECT pg_temp.est(301, 4000, 6000, '3 : rien ne ressort');
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(301), 1000) ->> 'refus', NULL, '3 : une autre part, plus tard, se rend');
SELECT pg_temp.stripe_rend(301, 're_301b', 1000);
SELECT pg_temp.est(301, 5000, 5000, '3 : cette part, une fois');
SELECT pg_temp.foyer(302, 10000), pg_temp.stripe_rend(302, 're_302', 10000), pg_temp.attendre(302);
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(302), 10000) ->> 'refus', 'RB007', '3 : tout est deja rendu');

-- 4. La famille demande, la direction accepte et note, puis l'avis
SELECT pg_temp.foyer(401, 10000);
SELECT pg_temp.dit(pg_temp.famille(401, format('SELECT public.remboursement_demander(%s,''autre'',''essai'',gen_random_uuid())', pg_temp.e(401))) ->> 'refus', NULL, '4 : la famille demande');
SELECT pg_temp.dit(pg_temp.direction(format('SELECT public.remboursement_demande_decider(%L,''accepter'',10000,false,''essai'',''rendu chez Stripe'',gen_random_uuid())', d.id)) ->> 'refus', NULL, '4 : la direction accepte')
  FROM public.demandes_remboursement d WHERE d.household_id = essai.foyer(401);
SELECT pg_temp.stripe_rend(401, 're_401', 10000);
SELECT pg_temp.est(401, 10000, 0, '4 : une fois'), pg_temp.dit(pg_temp.etape(401), 'remboursee', '4 : la famille lit rembourse');
-- Stripe a rendu avant la decision : la demande ne s'accepte pas une seconde fois
SELECT pg_temp.foyer(402, 10000);
SELECT pg_temp.famille(402, format('SELECT public.remboursement_demander(%s,''autre'',''essai'',gen_random_uuid())', pg_temp.e(402)));
SELECT pg_temp.stripe_rend(402, 're_402', 3000), pg_temp.attendre(402);
SELECT pg_temp.dit(pg_temp.direction(format('SELECT public.remboursement_demande_decider(%L,''accepter'',3000,false,''essai'',''x'',gen_random_uuid())', d.id)) ->> 'refus', 'RB013', '4 : deja rendu chez Stripe')
  FROM public.demandes_remboursement d WHERE d.household_id = essai.foyer(402);
SELECT pg_temp.est(402, 3000, 7000, '4 : rien ne ressort');

-- 5. La banque refuse le remboursement
SELECT pg_temp.foyer(n, 10000) FROM generate_series(501,505) n;
SELECT pg_temp.noter(pg_temp.e(501), 4000), pg_temp.stripe_rend(501, 're_501', 4000), pg_temp.refuse(501, 're_501');
SELECT pg_temp.est(501, 0, 10000, '5 : note, avis, refus : tout est revenu, tout se rend encore');
SELECT pg_temp.dit(pg_temp.etape(501), 'echec', '5 : la demande dit le refus');
SELECT pg_temp.dit(pg_temp.dossier(501), 'rendu 0, compte 10000, compte', '5 : le dossier');
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(501), 4000) ->> 'refus', NULL, '5 : la direction recommence');
SELECT pg_temp.stripe_rend(501, 're_501b', 4000), pg_temp.avis(501);
SELECT pg_temp.est(501, 4000, 6000, '5 : recommence, une fois');
-- Le refus avant l'avis du remboursement
SELECT pg_temp.noter(pg_temp.e(502), 4000); INSERT INTO re(n,id,montant) VALUES (502,'re_502',4000);
SELECT pg_temp.refuse(502, 're_502'), pg_temp.avis(502);
SELECT pg_temp.est(502, 0, 10000, '5 : refus avant l''avis');
-- Rien de note : refus d'un remboursement de Stripe seul
SELECT pg_temp.stripe_rend(503, 're_503', 10000), pg_temp.refuse(503, 're_503');
SELECT pg_temp.est(503, 0, 10000, '5 : rendu chez Stripe seul, refuse');
SELECT pg_temp.stripe_rend(503, 're_503b', 10000);
SELECT pg_temp.est(503, 10000, 0, '5 : rendu de nouveau, une fois');
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(503), 1) ->> 'refus', 'RB007', '5 : plus rien a noter');
SELECT essai.vrai((SELECT sum(a.montant_mineur - private.fac_rendu_net(a.entry_id)) FROM c CROSS JOIN LATERAL private.fac_credits_commande(c.id) a WHERE c.n = 501 AND a.entry_id IS NOT NULL) = 6000,
  '5 : ce que la banque a renvoye ne s''ajoute pas a ce qui reste a rendre');
-- Une premiere part rendue chez Stripe, puis une autre, notee, que la banque refuse
SELECT pg_temp.stripe_rend(505, 're_505a', 5000), pg_temp.attendre(505), pg_temp.noter(pg_temp.e(505), 4000), pg_temp.stripe_rend(505, 're_505b', 4000);
SELECT pg_temp.est(505, 9000, 1000, '5 : deux parts, chacune une fois'), pg_temp.dit(pg_temp.etape(505), 'remboursee', '5 : la seconde est rendue');
SELECT pg_temp.refuse(505, 're_505b');
SELECT pg_temp.est(505, 5000, 5000, '5 : la seconde est revenue, la premiere reste rendue'), pg_temp.dit(pg_temp.etape(505), 'echec', '5 : la demande dit le refus de la seconde');
-- Une part offerte (l'eleve garde sa classe) ne reste pas quand l'argent revient
SELECT pg_temp.noter(pg_temp.e(504), 10000, 'autre', true), pg_temp.stripe_rend(504, 're_504', 10000);
SELECT essai.vrai((SELECT geste_mineur FROM public.demandes_remboursement WHERE entry_id = pg_temp.e(504)) > 0, '5 : une part est offerte');
SELECT essai.vrai(essai.solde(504) >= 0, '5 : la part offerte couvre le mois');
SELECT pg_temp.refuse(504, 're_504');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.demandes_remboursement d JOIN public.wallet_entries w ON w.reference_type = 'adjustment' AND w.reference_id = d.id
                               WHERE d.entry_id = pg_temp.e(504) GROUP BY d.id HAVING sum(w.amount_minor) <> 0), '5 : refus, la part offerte est reprise');

-- 6. Une contestation
SELECT pg_temp.foyer(n, 10000) FROM generate_series(601,605) n;
SELECT pg_temp.dit(pg_temp.litige(601, 'created', 10000, 'needs_response'), 'litige_ouvert', '6 : ouverte');
SELECT pg_temp.est(601, 10000, 0, '6 : ouverte, sortie une fois');
SELECT pg_temp.dit(pg_temp.noter(pg_temp.e(601), 1000) ->> 'refus', 'RB007', '6 : rien ne se rend pendant l''examen');
SELECT pg_temp.dit((SELECT r ->> 'cause' FROM jsonb_array_elements(pg_temp.famille(601, format('SELECT public.remboursement_prevoir(%s)', pg_temp.e(601))) -> 'raisons') r WHERE r ->> 'code' = 'autre'),
  'contestation_ouverte', '6 : la famille lit pourquoi');
SELECT pg_temp.litige(601, 'closed', 10000, 'won');
SELECT pg_temp.est(601, 0, 10000, '6 : gagnee, tout se rend de nouveau');
SELECT pg_temp.noter(pg_temp.e(601), 10000), pg_temp.stripe_rend(601, 're_601', 10000);
SELECT pg_temp.est(601, 10000, 0, '6 : gagnee puis rendue, une fois');
SELECT pg_temp.litige(602, 'created', 10000, 'needs_response'), pg_temp.litige(602, 'closed', 10000, 'lost');
SELECT pg_temp.est(602, 10000, 0, '6 : perdue, une fois');
SELECT pg_temp.litige(603, 'created', 10000, 'warning_needs_response');
SELECT pg_temp.est(603, 0, 10000, '6 : un renseignement ne sort rien');
SELECT pg_temp.dit(pg_temp.litige(603, 'closed', 10000, 'lost'), 'litige_perdu', '6 : un renseignement perdu est une perte');
SELECT pg_temp.est(603, 10000, 0, '6 : perdue sans ouverture, une fois');
SELECT pg_temp.noter(pg_temp.e(604), 4000), pg_temp.stripe_rend(604, 're_604', 4000), pg_temp.litige(604, 'created', 10000, 'needs_response');
SELECT pg_temp.est(604, 10000, 0, '6 : note 4 000, puis conteste : le reste seulement');
SELECT pg_temp.litige(604, 'closed', 10000, 'won');
SELECT pg_temp.est(604, 4000, 6000, '6 : gagnee, la part notee reste rendue');
SELECT pg_temp.dit(pg_temp.etape(604), 'remboursee', '6 : la demande reste remboursee');
SELECT pg_temp.noter(pg_temp.e(605), 4000), pg_temp.litige(605, 'created', 10000, 'needs_response'), pg_temp.stripe_rend(605, 're_605', 4000), pg_temp.litige(605, 'closed', 10000, 'won');
SELECT pg_temp.est(605, 4000, 6000, '6 : l''avis pendant l''examen, puis gagnee');

-- 7. Deux enfants, puis deux comptes pour le meme enfant
SELECT pg_temp.encaisse(701, 10000, 2);
INSERT INTO e SELECT 701, 1, pg_temp.compter(701, 6000, 1); INSERT INTO e SELECT 701, 2, pg_temp.compter(701, 4000, 2);
SELECT pg_temp.noter(pg_temp.e(701,2), 4000), pg_temp.stripe_rend(701, 're_701', 4000);
SELECT pg_temp.est(701, 0, 6000, '7 : l''autre enfant garde son argent'), pg_temp.est(701, 4000, 0, '7 : le bon enfant, une fois', 2);
SELECT pg_temp.refuse(701, 're_701');
SELECT pg_temp.est(701, 0, 6000, '7 : refus, rien pour l''autre'), pg_temp.est(701, 0, 4000, '7 : refus, revenu au bon enfant', 2);
SELECT pg_temp.encaisse(702, 10000);
INSERT INTO e SELECT 702, 1, pg_temp.compter(702, 6000); INSERT INTO e SELECT 702, 2, pg_temp.compter(702, 4000);
SELECT pg_temp.stripe_rend(702, 're_702', 10000), pg_temp.refuse(702, 're_702');
SELECT essai.vrai(pg_temp.sorti(702) = 0 AND private.remb_reste(pg_temp.e(702,1)) = 6000 AND private.remb_reste(pg_temp.e(702,2)) = 4000, '7 : deux comptes, jamais plus que chacun');
SELECT pg_temp.noter(pg_temp.e(702,1), 6000); SELECT pg_temp.noter(pg_temp.e(702,2), 4000);
SELECT pg_temp.stripe_rend(702, 're_702b', 10000);
SELECT essai.vrai(pg_temp.sorti(702) = 10000 AND private.remb_reste(pg_temp.e(702,1)) + private.remb_reste(pg_temp.e(702,2)) = 0, '7 : deux comptes rendus, une fois : '||pg_temp.sorti(702));

-- 8. Une partie seulement est comptee, le dossier est ouvert : la part notee est celle que Stripe rend d'abord
SELECT pg_temp.foyer(801, 10000, 6000), pg_temp.noter(pg_temp.e(801), 6000), pg_temp.stripe_rend(801, 're_801', 6000);
SELECT pg_temp.est(801, 6000, 0, '8 : une fois'), pg_temp.dit(pg_temp.dossier(801), 'rendu 6000, compte 0, ouvert', '8 : le reste attend la direction');
SELECT pg_temp.stripe_rend(801, 're_801b', 4000);
SELECT pg_temp.est(801, 6000, 0, '8 : la part jamais comptee ne sort de nulle part'), pg_temp.dit(pg_temp.dossier(801), 'rendu 10000, compte 0, rendu', '8 : le dossier se ferme');

-- 9. Un paiement ordinaire note a la main, sans reference de paiement a verifier : rien ne change
SELECT essai.creer_foyer(901), essai.creer_eleve(901,1,'doit','ordinaire');
SELECT pg_temp.direction(format('SELECT to_jsonb(public.enregistrer_paiement(%L,10000,''USD'',''VIR-901'',gen_random_uuid()))', essai.eleve(901)));
INSERT INTO e SELECT 901, 1, entry_id FROM public.paiements_saisis WHERE profile_id = essai.eleve(901);
SELECT pg_temp.noter(pg_temp.e(901), 4000);
SELECT pg_temp.est(901, 4000, 6000, '9 : un virement, comme avant'), pg_temp.dit(pg_temp.etape(901), 'remboursee', '9 : rendu');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.remboursements_paiement WHERE profile_id = essai.eleve(901)), '9 : rien n''est ecrit cote Stripe');
\o
SELECT 'PAIEMENT S2d : scenarios verts' AS resultat;
ROLLBACK;
