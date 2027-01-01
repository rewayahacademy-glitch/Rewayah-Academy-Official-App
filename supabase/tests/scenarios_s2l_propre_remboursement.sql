-- PAIEMENT S2l (migration 20261226400430) : une demande dont le propre remboursement a reussi n'est jamais remise en « echec » par le
-- refus d'un autre, et l'argent de chaque enfant reste juste. Reponse de Stripe perdue, remboursements faits dans Stripe puis refuses.
-- Sans 20261226400430, les groupes 1, 2, 4 et 5 sont ROUGES. Donnees fictives, tout est annule a la fin.
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;
\o /dev/null
\ir _paiement_fixtures.sql
CREATE FUNCTION essai.appel(p_qui uuid, p_role text, p_foyer uuid, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN PERFORM essai.qui(p_qui, p_role, p_foyer); EXECUTE 'SET LOCAL ROLE authenticated'; EXECUTE p_sql INTO v; EXECUTE 'RESET ROLE'; RETURN v; END $$;
CREATE FUNCTION essai.direction(p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT essai.appel('a0000000-0000-4000-8000-000000000001','admin',NULL,p_sql) $$;
CREATE TABLE essai.k(n int PRIMARY KEY, c uuid, pi text);
CREATE TABLE essai.re(n int, id text PRIMARY KEY, montant bigint, statut text DEFAULT 'succeeded', demande uuid, rang serial);
CREATE SEQUENCE essai.evt;
CREATE FUNCTION essai.paye(p int, p_etat text DEFAULT 'doit', p_enfants int DEFAULT 1) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record; v jsonb := '[]';
BEGIN
  PERFORM essai.creer_foyer(p);
  FOR i IN 1..p_enfants LOOP PERFORM essai.creer_eleve(p,i,p_etat,'ordinaire'); END LOOP;
  FOR i IN 1..p_enfants LOOP v := v || essai.choix(p,i); END LOOP;
  SELECT * INTO a FROM essai.ouvrir(p, essai.recap(p, v), 'cs_z_'||p);
  PERFORM essai.payer(a.c, 'cs_z_'||p);
  INSERT INTO essai.k SELECT p, a.c, paiement_prestataire FROM public.commandes_recharge WHERE id = a.c;
END $$;
CREATE FUNCTION essai.entree(p int, i int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$ SELECT entry_id FROM public.commandes_recharge_allocations a JOIN essai.k ON k.c = a.commande_id WHERE k.n = p AND a.profile_id = essai.eleve(p,i) $$;
CREATE FUNCTION essai.rend(p int, p_somme bigint, p_raison text, p_reste boolean, i int DEFAULT 1) RETURNS uuid LANGUAGE sql AS $$
  SELECT (essai.direction(format('SELECT public.remboursement_rendre(%s,%L,%L,''essai'',%L,NULL,gen_random_uuid())', essai.entree(p,i), p_somme, p_raison, p_reste)) #>> '{remboursement,remboursementId}')::uuid $$;
CREATE FUNCTION essai.envoi(p_d uuid, p_id text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN PERFORM public.remboursement_envoi_commencer(p_d);
  RETURN public.remboursement_resultat_stripe(p_d, p_id, CASE WHEN p_id IS NULL THEN 'refus net' END); END $$;
CREATE FUNCTION essai.stripe(p int, p_id text, p_somme bigint, p_demande uuid DEFAULT NULL) RETURNS void LANGUAGE sql AS $$ INSERT INTO essai.re(n,id,montant,demande) VALUES (p,p_id,p_somme,p_demande) $$;
CREATE FUNCTION essai.avis(p int, p_evt text DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE t text; v jsonb;
BEGIN
  SELECT jsonb_agg(jsonb_build_object('id',id,'montant',montant,'statut',statut,'demande',demande,'cause',NULL) ORDER BY rang) INTO v FROM essai.re WHERE n = p;
  EXECUTE 'SET LOCAL ROLE service_role';
  t := public.remboursement_charge_stripe(coalesce(p_evt,'evt_z_'||nextval('essai.evt')),'live',(SELECT pi FROM essai.k WHERE n=p),'usd',v);
  EXECUTE 'RESET ROLE'; RETURN t; END $$;
CREATE FUNCTION essai.refus(p int, p_id text, p_evt text DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE t text; s bigint;
BEGIN
  UPDATE essai.re SET statut='failed' WHERE id=p_id RETURNING montant INTO s;
  EXECUTE 'SET LOCAL ROLE service_role';
  t := public.remboursement_echec_stripe(coalesce(p_evt,'evt_y_'||nextval('essai.evt')),'refund.failed','live',p_id,(SELECT pi FROM essai.k WHERE n=p),s,'usd','failed','declined');
  EXECUTE 'RESET ROLE'; RETURN t; END $$;
CREATE FUNCTION essai.renvoi(p_d uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT (essai.direction(format('SELECT public.remboursement_demande_decider(%L,''accepter'',NULL,NULL,NULL,NULL,gen_random_uuid())',(SELECT id FROM public.demandes_remboursement WHERE remboursement_id=p_d))) #>> '{remboursement,remboursementId}')::uuid $$;
-- Comme la fonction Edge : avant un refus, la demande que Stripe nomme est reconnue.
CREATE FUNCTION essai.refuse(p int, p_id text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE r essai.re; BEGIN SELECT * INTO r FROM essai.re WHERE id = p_id;
  IF r.demande IS NOT NULL THEN PERFORM public.remboursement_reconnaitre_stripe(r.id, r.demande, (SELECT pi FROM essai.k WHERE n=p), r.montant, 'live'); END IF;
  PERFORM essai.refus(p, p_id); END $$;
-- Une decision dont l'envoi part et dont la reponse se perd ; notee ou non.
CREATE FUNCTION essai.perdue(p int, p_somme bigint, p_enfants int DEFAULT 1, p_note boolean DEFAULT true) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid; BEGIN PERFORM essai.paye(p, 'doit', p_enfants); v := essai.rend(p, p_somme, 'autre', true);
  PERFORM public.remboursement_envoi_commencer(v); IF p_note THEN PERFORM public.remboursement_envoi_incertain(v, 'essai'); END IF; RETURN v; END $$;
-- Un remboursement fait dans Stripe, lu tout de suite.
CREATE FUNCTION essai.tableau(p int, p_id text, p_somme bigint) RETURNS void LANGUAGE plpgsql AS $$ BEGIN PERFORM essai.stripe(p, p_id, p_somme); PERFORM essai.avis(p); END $$;
CREATE FUNCTION essai.renvoie(p_d uuid) RETURNS text LANGUAGE plpgsql AS $$ BEGIN PERFORM essai.renvoi(p_d); RETURN 'nouvel envoi'; EXCEPTION WHEN SQLSTATE 'RV003' THEN RETURN 'aucun renvoi'; END $$;
-- L'etat de la demande, ce qui reste rendu a chaque enfant, et ce que ferait un nouvel envoi.
CREATE FUNCTION essai.dit(p int, p_d uuid, p_enfants int, p_voulu text, p_quoi text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text; BEGIN
  SELECT r.etat INTO v FROM public.remboursements_demandes r WHERE r.id = p_d;
  v := v || ', rendu ' || (SELECT string_agg(private.fac_rendu_net(essai.entree(p,i))::text, ' et ' ORDER BY i) FROM generate_series(1,p_enfants) i) || ', ' || essai.renvoie(p_d);
  PERFORM essai.vrai(v = p_voulu, p_quoi || ' : ' || v); END $$;
GRANT USAGE ON SCHEMA essai TO authenticated, service_role; GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;
GRANT ALL ON ALL TABLES IN SCHEMA essai TO authenticated, service_role; GRANT ALL ON ALL SEQUENCES IN SCHEMA essai TO authenticated, service_role;
CREATE TEMP TABLE d(n int PRIMARY KEY, v uuid);

-- 1. Les deux autres refuses AVANT que Stripe nomme le sien : jamais « echec », rien a renvoyer comme neuf ; l'envoi relit d'abord Stripe.
INSERT INTO d VALUES (10, essai.perdue(10, 2000));
SELECT essai.tableau(10,'a10',2000);
SELECT essai.vrai((SELECT etat FROM public.remboursements_demandes WHERE id=(SELECT v FROM d WHERE n=10)) = 'remboursee', '1 : l''autre remboursement couvre la demande');
SELECT essai.refuse(10,'a10');
SELECT essai.dit(10,(SELECT v FROM d WHERE n=10),1,'confirmee, rendu 0, aucun renvoi','1 : le premier refuse');
SELECT essai.vrai((public.remboursement_envoi_commencer((SELECT v FROM d WHERE n=10))) = '{"etat":"confirmee","premier":false}', '1 : un nouvel essai relit d''abord Stripe');
SELECT essai.tableau(10,'b10',2000), essai.refuse(10,'b10');
SELECT essai.dit(10,(SELECT v FROM d WHERE n=10),1,'confirmee, rendu 0, aucun renvoi','1 : le second refuse');
SELECT essai.stripe(10,'z10',2000,(SELECT v FROM d WHERE n=10)), essai.avis(10);
SELECT essai.dit(10,(SELECT v FROM d WHERE n=10),1,'remboursee, rendu 2000, aucun renvoi','1 : le sien est nomme');

-- 2. Le sien nomme avant les deux refus, un enfant puis deux : chaque somme a son enfant.
INSERT INTO d VALUES (20, essai.perdue(20, 1500)), (21, essai.perdue(21, 1500, 2));
SELECT essai.tableau(20,'a20',1500), essai.tableau(20,'b20',1500), essai.tableau(21,'a21',3500), essai.tableau(21,'b21',3500);
SELECT essai.stripe(20,'z20',1500,(SELECT v FROM d WHERE n=20)), essai.stripe(21,'z21',1500,(SELECT v FROM d WHERE n=21));
SELECT essai.avis(20), essai.avis(21), essai.avis(20), essai.avis(21);
SELECT essai.vrai(count(*) = 2, '2 : la somme de la demande est ecrite a son eleve') FROM public.remboursements_paiement rp JOIN d ON d.v = rp.demande_id WHERE d.n IN (20,21) AND rp.montant_mineur = 1500;
SELECT essai.refuse(20,'a20'), essai.refuse(20,'b20'), essai.refuse(21,'b21'), essai.refuse(21,'a21');
SELECT essai.dit(20,(SELECT v FROM d WHERE n=20),1,'remboursee, rendu 1500, aucun renvoi','2 : un enfant, les deux autres refuses');
SELECT essai.dit(21,(SELECT v FROM d WHERE n=21),2,'remboursee, rendu 1500 et 0, aucun renvoi','2 : deux enfants, les deux autres refuses');

-- 3. Le sien vraiment refuse, les autres aussi : « echec », tout est revenu, la direction peut renvoyer.
INSERT INTO d VALUES (30, essai.perdue(30, 1500)), (31, essai.perdue(31, 1500, 2));
SELECT essai.tableau(30,'a30',1500), essai.tableau(31,'a31',5000);
SELECT essai.stripe(30,'z30',1500,(SELECT v FROM d WHERE n=30)), essai.stripe(31,'z31',1500,(SELECT v FROM d WHERE n=31));
SELECT essai.avis(30), essai.avis(31);
SELECT essai.refuse(30,'a30'), essai.refuse(31,'a31');
SELECT essai.refuse(30,'z30'), essai.refuse(31,'z31');
SELECT essai.dit(30,(SELECT v FROM d WHERE n=30),1,'echec, rendu 0, nouvel envoi','3 : le sien refuse en dernier');
SELECT essai.dit(31,(SELECT v FROM d WHERE n=31),2,'echec, rendu 0 et 0, nouvel envoi','3 : deux enfants, le sien refuse en dernier');

-- 4. Le sien refuse d'abord (vu, puis jamais vu), un autre la couvre toujours : rien n'est repris, elle reste rendue. L'autre refuse : « echec ».
INSERT INTO d VALUES (40, essai.perdue(40, 1500)), (41, essai.perdue(41, 1500));
SELECT essai.tableau(40,'a40',1500), essai.tableau(41,'a41',1500);
SELECT essai.stripe(40,'z40',1500,(SELECT v FROM d WHERE n=40)), essai.stripe(41,'z41',1500,(SELECT v FROM d WHERE n=41));
SELECT essai.avis(40);
SELECT essai.refuse(40,'z40'), essai.refuse(41,'z41');
SELECT essai.dit(40,(SELECT v FROM d WHERE n=40),1,'remboursee, rendu 1500, aucun renvoi','4 : le sien vu puis refuse');
SELECT essai.dit(41,(SELECT v FROM d WHERE n=41),1,'remboursee, rendu 1500, aucun renvoi','4 : le sien refuse sans avoir ete vu');
SELECT essai.refuse(40,'a40'), essai.refuse(41,'a41');
SELECT essai.dit(40,(SELECT v FROM d WHERE n=40),1,'echec, rendu 0, nouvel envoi','4 : puis l''autre refuse');
SELECT essai.dit(41,(SELECT v FROM d WHERE n=41),1,'echec, rendu 0, nouvel envoi','4 : jamais vu, puis l''autre refuse');

-- 5. L'envoi commence, l'application s'arrete avant de noter quoi que ce soit : le meme doute.
INSERT INTO d VALUES (50, essai.perdue(50, 2000, 1, false));
SELECT essai.tableau(50,'a50',2000), essai.refuse(50,'a50');
SELECT essai.dit(50,(SELECT v FROM d WHERE n=50),1,'confirmee, rendu 0, aucun renvoi','5 : envoi sans reponse notee');

-- 6. Le meme etat final, quel que soit l'ordre des avis.
INSERT INTO d VALUES (60, essai.perdue(60, 2000, 2)), (61, essai.perdue(61, 2000, 2)), (62, essai.perdue(62, 2000, 2));
SELECT essai.tableau(n,'a'||n,4500) FROM (VALUES (60),(61),(62)) x(n);
SELECT essai.stripe(n,'z'||n,2000,(SELECT v FROM d WHERE d.n=x.n)) FROM (VALUES (60),(61),(62)) x(n);
SELECT essai.avis(60), essai.refuse(60,'a60');
SELECT essai.refuse(61,'a61'), essai.avis(61);
SELECT essai.refuse(62,'a62'), essai.tableau(62,'b62',4500), essai.refuse(62,'b62'), essai.avis(62);
SELECT essai.dit(n,v,2,'remboursee, rendu 2000 et 0, aucun renvoi','6 : ordre '||n) FROM d WHERE n BETWEEN 60 AND 62 ORDER BY n;

-- 7. Rien n'est parti (refus net a l'envoi) : comme avant, l'autre refuse la remet en « echec ». Une demande jamais envoyee aussi.
SELECT essai.paye(70), essai.paye(71);
INSERT INTO d VALUES (70, essai.rend(70,2000,'autre',true)), (71, essai.rend(71,2000,'autre',true));
SELECT essai.envoi((SELECT v FROM d WHERE n=70), NULL);
SELECT essai.tableau(n,'a'||n,2000), essai.refuse(n,'a'||n) FROM (VALUES (70),(71)) x(n);
SELECT essai.dit(n,v,1,'echec, rendu 0, nouvel envoi','7 : rien n''etait parti, '||n) FROM d WHERE n IN (70,71) ORDER BY n;

-- 8. Une autre somme, un autre paiement ou un autre environnement ne se rattachent jamais a la demande.
INSERT INTO d VALUES (80, essai.perdue(80, 2000));
SELECT essai.tableau(80,'a80',2000);
SELECT essai.vrai(public.remboursement_reconnaitre_stripe('x80',(SELECT v FROM d WHERE n=80),(SELECT pi FROM essai.k WHERE n=80),1999,'live') IS NULL
  AND public.remboursement_reconnaitre_stripe('x80',(SELECT v FROM d WHERE n=80),(SELECT pi FROM essai.k WHERE n=10),2000,'live') IS NULL
  AND public.remboursement_reconnaitre_stripe('x80',(SELECT v FROM d WHERE n=80),(SELECT pi FROM essai.k WHERE n=80),2000,'test') IS NULL
  AND (SELECT stripe_remboursement IS NULL AND etat='remboursee' FROM public.remboursements_demandes WHERE id=(SELECT v FROM d WHERE n=80)), '8 : aucun faux rattachement');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p, unnest(ARRAY['anon','authenticated','service_role']) r
  WHERE p.pronamespace = 'private'::regnamespace AND p.proname IN ('remb_lier_soldee','remb_couverte','remb_soldee_refusee','remb_solder') AND has_function_privilege(r, p.oid, 'EXECUTE')), '8 : les fonctions sont fermees');
\o
SELECT 'PAIEMENT S2l : scenarios verts' AS resultat;
ROLLBACK;
