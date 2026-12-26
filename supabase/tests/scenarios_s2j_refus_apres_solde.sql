-- PAIEMENT S2j (migration 20261226398997) : un remboursement refuse par la banque laisse le meme etat, quel que soit le chemin (envoye
-- par l'application, ou fait depuis le tableau de bord Stripe) et quel que soit l'ordre des deux avis.
-- Sans 20261226398997, les groupes 1, 2, 3, 4 et 6 sont ROUGES. Donnees fictives, tout est annule a la fin.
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
-- p_nb mois payes pour chacun des p_enfants.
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
CREATE FUNCTION essai.etat(p int, i int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT 'compte '||private.fac_solde_profil(essai.eleve(p,i))
  ||' | mois '||coalesce((SELECT string_agg(to_char(mois,'MM')||' '||statut||' '||total_mineur, ', ' ORDER BY mois, emise_le) FROM public.factures_mensuelles WHERE profile_id=essai.eleve(p,i)),'-')
  ||' | avance '||coalesce((SELECT string_agg(to_char(mois_debut,'MM')||'x'||nb_mois||CASE WHEN annule_le IS NULL THEN '' ELSE ' close' END, ', ' ORDER BY mois_debut) FROM public.engagements_prepaiement WHERE profile_id=essai.eleve(p,i)),'-')
  ||' | offert '||coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w JOIN public.demandes_remboursement d ON d.id=w.reference_id WHERE w.reference_type='adjustment' AND w.beneficiaire_id=essai.eleve(p,i)),0)
  ||' | garde '||coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w JOIN public.demandes_remboursement d ON d.garde_entry_id=w.id WHERE w.beneficiaire_id=essai.eleve(p,i)),0)
  ||' | '||coalesce((SELECT string_agg(private.remb_etape(d)||CASE WHEN sorti_le IS NOT NULL THEN ' sorti' ELSE '' END||CASE WHEN cloture_le IS NOT NULL THEN ' clos' ELSE '' END, ', ' ORDER BY demande_le) FROM public.demandes_remboursement d WHERE profile_id=essai.eleve(p,i)),'-')
  ||' | reste '||private.remb_reste(essai.entree(p,i))
  ||' | coupe '||(SELECT count(*) FROM public.acces_suspensions_paiement WHERE profile_id=essai.eleve(p,i) AND retabli_le IS NULL)
  ||' | dir '||(SELECT count(*) FROM public.notifications WHERE evenement='remboursement_echec' AND destinataire='a0000000-0000-4000-8000-000000000001' AND params->>'commande_id'=(SELECT c::text FROM essai.k WHERE n=p)) $$;
GRANT USAGE ON SCHEMA essai TO authenticated, service_role; GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;
GRANT ALL ON ALL TABLES IN SCHEMA essai TO authenticated, service_role; GRANT ALL ON ALL SEQUENCES IN SCHEMA essai TO authenticated, service_role;
CREATE FUNCTION essai.etape(p int, i int DEFAULT 1) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(private.remb_etape(d),'+' ORDER BY demande_le) FROM public.demandes_remboursement d WHERE profile_id=essai.eleve(p,i) $$;

CREATE FUNCTION essai.ancien(p int, p_cumul bigint) RETURNS text LANGUAGE sql AS $$  -- l'avis lu par la fonction Edge d'avant : le seul cumul
  SELECT public.remboursement_evenement_stripe('evt_w_'||nextval('essai.evt'),'charge.refunded','live',(SELECT pi FROM essai.k WHERE n=p),p_cumul,'usd') $$;
CREATE FUNCTION essai.litige(p int, p_type text, p_somme bigint, p_statut text) RETURNS text LANGUAGE sql AS $$
  SELECT public.remboursement_evenement_stripe('evt_l_'||nextval('essai.evt'),p_type,'live',(SELECT pi FROM essai.k WHERE n=p),p_somme,'usd','dp_'||p,p_statut) $$;
CREATE FUNCTION essai.dit(p_vu text, p_voulu text, p_dit text) RETURNS void LANGUAGE sql AS $$ SELECT essai.vrai(p_vu IS NOT DISTINCT FROM p_voulu, p_dit||' : '||coalesce(p_vu,'rien')) $$;
CREATE FUNCTION essai.court(p int, i int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT 'compte '||x[1]||', offert '||x[2]||', '||x[3]||', reste '||x[4]||', direction '||x[5] FROM (SELECT ARRAY[
    private.fac_solde_profil(essai.eleve(p,i))::text,
    coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w JOIN public.demandes_remboursement d ON d.id=w.reference_id WHERE w.reference_type='adjustment' AND w.beneficiaire_id=essai.eleve(p,i)),0)::text,
    coalesce((SELECT string_agg(private.remb_etape(d),'+' ORDER BY demande_le) FROM public.demandes_remboursement d WHERE profile_id=essai.eleve(p,i)),'aucune'),
    private.remb_reste(essai.entree(p,i))::text,
    (SELECT count(*) FROM public.notifications WHERE evenement='remboursement_echec' AND destinataire='a0000000-0000-4000-8000-000000000001' AND params->>'commande_id'=(SELECT c::text FROM essai.k WHERE n=p))::text] AS x) y $$;
-- Une heure passe, pour tout ce qui touche ce paiement.
CREATE FUNCTION essai.attendre(p int) RETURNS void LANGUAGE plpgsql AS $$ DECLARE v uuid := (SELECT c FROM essai.k WHERE n=p); BEGIN
  UPDATE public.demandes_remboursement SET decide_le = decide_le - interval '1 hour' WHERE commande_id = v;
  UPDATE public.remboursements_demandes SET demande_le = demande_le - interval '1 hour' WHERE commande_id = v;
  UPDATE public.remboursements_paiement SET cree_le = cree_le - interval '1 hour' WHERE commande_id = v;
  UPDATE public.paiement_webhooks SET recu_le = recu_le - interval '1 hour' WHERE commande_id = v; END $$;
CREATE TEMP TABLE d(n int, k int, id uuid);
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;

-- 1. La direction rend 30 $, l'eleve reste ; l'envoi est refuse net ; elle rend depuis Stripe ; la demande est soldee ; la banque refuse.
SELECT essai.paye(1); INSERT INTO d SELECT 1,1,essai.rend(1,3000,'autre',true); SELECT essai.envoi(id,NULL) FROM d WHERE n=1;
SELECT essai.stripe(1,'s1',3000), essai.avis(1);
SELECT essai.dit(essai.court(1),'compte 0, offert 3000, remboursee, reste 2500, direction 1','1a : rendu depuis Stripe, la demande est soldee');
SELECT essai.refus(1,'s1','evt_s1');
SELECT essai.dit(essai.court(1),'compte 0, offert 0, echec, reste 5500, direction 2','1b : la banque refuse, la part offerte est reprise');
SELECT essai.refus(1,'s1','evt_s1'), essai.refus(1,'s1'), essai.avis(1);
SELECT essai.dit(essai.court(1),'compte 0, offert 0, echec, reste 5500, direction 2','1c : les avis rejoues ne changent rien, la demande n''est pas soldee de nouveau');
SELECT essai.attendre(1); INSERT INTO d SELECT 1,2,essai.renvoi((SELECT id FROM d WHERE n=1 AND k=1)); SELECT essai.envoi(id,'s1b'), essai.stripe(1,'s1b',3000,id) FROM d WHERE n=1 AND k=2; SELECT essai.avis(1);
SELECT essai.dit(essai.court(1),'compte 0, offert 3000, remboursee, reste 2500, direction 2','1d : le nouvel envoi reussit, une seule part offerte');
-- L'autre ordre : le refus d'abord, l'avis ensuite.
SELECT essai.paye(2); INSERT INTO d SELECT 2,1,essai.rend(2,3000,'autre',true); SELECT essai.envoi(id,NULL) FROM d WHERE n=2;
SELECT essai.stripe(2,'s2',3000), essai.refus(2,'s2'); SELECT essai.avis(2);
SELECT essai.dit(essai.court(2),'compte 0, offert 0, echec, reste 5500, direction 2','1e : le refus d''abord, meme etat');
-- La fonction Edge d'avant n'envoie que le cumul : meme resultat.
SELECT essai.paye(3); INSERT INTO d SELECT 3,1,essai.rend(3,3000,'autre',true); SELECT essai.envoi(id,NULL) FROM d WHERE n=3;
SELECT essai.stripe(3,'s3',3000), essai.ancien(3,3000), essai.refus(3,'s3');
SELECT essai.dit(essai.court(3),'compte 0, offert 0, echec, reste 5500, direction 2','1f : par l''ancien avis');
-- Un remboursement sans rapport, vu AVANT la decision, de la meme somme ; puis refuse : la demande soldee ne bouge pas.
SELECT essai.paye(4); SELECT essai.stripe(4,'libre4',2000), essai.avis(4);
INSERT INTO d SELECT 4,1,essai.rend(4,2000,'autre',true); SELECT essai.envoi(id,NULL) FROM d WHERE n=4; SELECT essai.stripe(4,'s4',2000), essai.avis(4);
SELECT essai.dit(essai.etape(4),'remboursee','1g : soldee');
SELECT essai.refus(4,'libre4');
SELECT essai.vrai(essai.court(4) LIKE '%offert 2000, remboursee, reste 3500%', '1g : le refus d''un remboursement sans rapport ne touche aucune demande : '||essai.court(4));
SELECT essai.refus(4,'s4');
SELECT essai.vrai(essai.court(4) LIKE '%offert 0, echec, reste 5500%', '1h : le refus du sien la touche : '||essai.court(4));
-- Sans rapport, fait APRES : non plus.
SELECT essai.paye(5); INSERT INTO d SELECT 5,1,essai.rend(5,2000,'autre',true); SELECT essai.envoi(id,NULL) FROM d WHERE n=5;
SELECT essai.stripe(5,'s5',2000), essai.avis(5); SELECT essai.stripe(5,'libre5',1000), essai.avis(5); SELECT essai.refus(5,'libre5');
SELECT essai.vrai(essai.court(5) LIKE '%offert 2000, remboursee, reste 3500%', '1i : fait apres, sans rapport : '||essai.court(5));
-- Deux demandes soldees l'une apres l'autre ; la banque refuse la premiere, plus petite que la seconde.
SELECT essai.paye(6); INSERT INTO d SELECT 6,1,essai.rend(6,1000,'autre',true); SELECT essai.envoi(id,NULL) FROM d WHERE n=6; SELECT essai.stripe(6,'s6a',1000), essai.avis(6), essai.attendre(6);
INSERT INTO d SELECT 6,2,essai.rend(6,4000,'autre',true); SELECT essai.envoi(id,NULL) FROM d WHERE n=6 AND k=2; SELECT essai.stripe(6,'s6b',4000), essai.avis(6); SELECT essai.refus(6,'s6a');
SELECT essai.vrai(essai.court(6) LIKE '%offert 4000, echec+remboursee, reste 1500%', '1j : deux demandes, chacune son refus : '||essai.court(6));
-- Deux enfants, tout le paiement rendu depuis Stripe.
SELECT essai.paye(7,'doit',2); INSERT INTO d SELECT 7,i,essai.rend(7,private.remb_reste(essai.entree(7,i)),'autre',true,i) FROM generate_series(1,2) i; SELECT essai.envoi(id,NULL) FROM d WHERE n=7;
SELECT essai.stripe(7,'s7',10560), essai.avis(7);
SELECT essai.dit(essai.etape(7,1)||' '||essai.etape(7,2),'remboursee remboursee','1k : deux enfants, soldes');
SELECT essai.refus(7,'s7');
SELECT essai.vrai(essai.court(7,i) LIKE 'compte 0, offert 0, echec, reste '||m||'%', '1k : enfant '||i||' : '||essai.court(7,i)) FROM (VALUES (1,5500),(2,5060)) x(i,m);

-- 2. Un depart : meme etat dans les deux ordres, le mois reste annule (une avance, fermee), la somme attend au compte ; puis le renvoi.
CREATE FUNCTION essai.depart(p int, r text, p_reste boolean, p_etat text, p_somme bigint, p_ordre text, p_voie text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v uuid; s bigint; t text;
BEGIN
  PERFORM essai.paye(p, p_etat);
  IF r = 'depart' THEN
    PERFORM essai.direction(format('SELECT public.enregistrer_depart(%L,%L,''depart_famille'',''essai'',gen_random_uuid())',essai.eleve(p),private.jour_academie()));
    v := (essai.direction(format('SELECT public.remboursement_demande_decider(%L,''accepter'',NULL,NULL,NULL,NULL,gen_random_uuid())',(SELECT id FROM public.demandes_remboursement WHERE profile_id=essai.eleve(p)))) #>> '{remboursement,remboursementId}')::uuid;
  ELSE v := essai.rend(p, coalesce(p_somme, private.remb_reste(essai.entree(p))), r, p_reste); END IF;
  s := (SELECT montant_mineur FROM public.remboursements_demandes WHERE id = v);
  PERFORM essai.envoi(v, CASE WHEN p_voie = 'application' THEN 'p'||p END); PERFORM essai.stripe(p,'p'||p,s,CASE WHEN p_voie = 'application' THEN v END);
  IF p_ordre = 'rembourse' THEN PERFORM essai.avis(p); PERFORM essai.refus(p,'p'||p); ELSE PERFORM essai.refus(p,'p'||p); PERFORM essai.avis(p); END IF;
  PERFORM essai.refus(p,'p'||p); PERFORM essai.avis(p);
  PERFORM private.fac_financer_profil(essai.eleve(p));  -- la nuit passe : rien ne se repaie
  t := essai.etat(p); PERFORM essai.attendre(p);
  BEGIN v := essai.renvoi(v); EXCEPTION WHEN OTHERS THEN RETURN t||' => renvoi refuse : '||SQLERRM; END;
  PERFORM essai.envoi(v,'q'||p); PERFORM essai.stripe(p,'q'||p,s,v); PERFORM essai.avis(p);
  RETURN t||' => '||essai.etat(p);
END $$;
CREATE TEMP TABLE dep AS
SELECT x.*, 100+(row_number() OVER ())::int AS n, v, o FROM (VALUES ('autre',false,'doit',NULL::bigint),('autre',false,'doit',3000),('autre',false,'a_jour',NULL),('autre',false,'a_jour',2000),
  ('retractation',NULL,'doit',NULL),('retractation',NULL,'a_jour',NULL),('pas_commence',NULL,'doit',NULL),('academie_arrete',false,'doit',NULL),('arret',NULL,'a_jour',NULL),
  ('depart',NULL,'doit',NULL),('depart',NULL,'a_jour',NULL)) x(r,reste,etat,somme), (VALUES ('application'),('Stripe')) z(v), (VALUES ('rembourse'),('refuse')) y(o);
ALTER TABLE dep ADD vu text;
UPDATE dep SET vu = essai.depart(n,r,reste,etat,somme,o,v);
SELECT essai.vrai(count(DISTINCT vu) = 1, '2a : '||concat_ws(' ',r,etat,somme)||', envoi par '||v||', memes comptes dans les deux ordres : '||string_agg(DISTINCT vu,' / ')) FROM dep GROUP BY r,etat,somme,v ORDER BY r,etat,somme,v;
SELECT essai.vrai(vu LIKE 'compte '||coalesce(CASE WHEN etat='doit' THEN somme END,5500)||' | mois '||to_char(essai.mois(),'MM')||' %' AND vu ~ CASE WHEN etat='doit' THEN 'annulee 5500 .* => ' ELSE to_char(essai.suivant(),'MM')||'x1 close .* => ' END AND split_part(vu,' => ',1) !~ 'x1 \|' AND split_part(vu,' => ',1) ~ 'echec',
    '2b : '||concat_ws(' ',r,etat,somme,v,o)||', le mois reste annule, la somme attend : '||split_part(vu,' => ',1)) FROM dep ORDER BY n;
SELECT essai.vrai(split_part(vu,' => ',2) LIKE 'compte '||CASE WHEN etat='a_jour' AND somme IS NOT NULL THEN 5500-somme ELSE 0 END||' |%' AND split_part(vu,' => ',2) ~ 'remboursee', '2c : '||concat_ws(' ',r,etat,somme,v,o)||', le renvoi solde : '||split_part(vu,' => ',2)) FROM dep ORDER BY n;

-- 3. Une contestation prend l'argent avant l'avis du remboursement : depuis 20261226400410 le remboursement s'ecrit en entier, il n'y a plus rien a dire a la direction.
SELECT essai.paye(30,'doit',2); INSERT INTO d SELECT 30,1,essai.rend(30,5500,'autre',false,1); SELECT essai.envoi(id,'l30'), essai.stripe(30,'l30',5500,id) FROM d WHERE n=30;
SELECT essai.litige(30,'charge.dispute.created',5000,'needs_response'); SELECT essai.avis(30), essai.avis(30);
SELECT essai.vrai(essai.court(30) LIKE 'compte 0,%remboursee%direction 0', '3 : le remboursement s''ecrit en entier malgre la contestation, la demande est close : '||essai.court(30));
-- Un nouvel avis n'ecrit pas la demande une seconde fois (garde « deja ecrite » de fac_ecrire_demande, premiere partie).
SELECT essai.litige(30,'charge.dispute.closed',5000,'won'); CREATE TEMP TABLE ecrit AS SELECT count(*) AS n FROM public.remboursements_paiement WHERE demande_id=(SELECT id FROM d WHERE n=30);
SELECT essai.avis(30); SELECT essai.vrai((SELECT count(*) FROM public.remboursements_paiement WHERE demande_id=(SELECT id FROM d WHERE n=30)) = (SELECT n FROM ecrit) AND (SELECT n FROM ecrit) = 1, '3e : une demande deja ecrite ne s''ecrit pas deux fois');

-- 4. Un remboursement decide et un remboursement du tableau de bord : chaque somme va a son enfant.
SELECT essai.paye(40,'doit',2); INSERT INTO d SELECT 40,1,essai.rend(40,300,'autre',true,1);
SELECT essai.stripe(40,'t40',7000), essai.avis(40);
SELECT essai.dit((SELECT etat FROM public.remboursements_demandes WHERE id=(SELECT id FROM d WHERE n=40)),'remboursee','4 : une demande pas encore envoyee est soldee par Stripe');
SELECT essai.paye(41,'doit',2); SELECT essai.stripe(41,'t41',7000); CREATE TEMP TABLE vieille AS SELECT jsonb_agg(jsonb_build_object('id',id,'montant',montant,'statut',statut,'demande',demande,'cause',NULL)) AS l FROM essai.re WHERE n=41;
INSERT INTO d SELECT 41,1,essai.rend(41,300,'autre',true,1); SELECT essai.envoi(id,'t41b'), essai.stripe(41,'t41b',300,id) FROM d WHERE n=41;
SELECT public.remboursement_charge_stripe('evt_41','live',(SELECT pi FROM essai.k WHERE n=41),'usd',(SELECT l FROM vieille)); SELECT essai.avis(41);
SELECT essai.dit((SELECT string_agg(profile_id::text||' '||montant_mineur,', ') FROM public.remboursements_paiement WHERE demande_id=(SELECT id FROM d WHERE n=41)), essai.eleve(41,1)||' 300','4 : la somme decidee va a son enfant');
SELECT essai.vrai((SELECT sum(montant_mineur) FROM public.remboursements_paiement WHERE commande_id=(SELECT c FROM essai.k WHERE n=41)) = 7300, '4 : au total, ce que Stripe a rendu');
-- Garde « deja ecrite », seconde partie : l'ancien avis a reparti cette somme sans la reconnaitre ; le nouveau ne la recompte pas.
SELECT essai.paye(42,'doit',2); INSERT INTO d SELECT 42,1,essai.rend(42,3000,'autre',true,1); SELECT public.remboursement_envoi_commencer(id) FROM d WHERE n=42;
SELECT essai.ancien(42,3000); SELECT public.remboursement_resultat_stripe(id,'t42',NULL), essai.stripe(42,'t42',3000,id) FROM d WHERE n=42; SELECT essai.avis(42);
SELECT essai.dit((SELECT sum(montant_mineur) FROM public.remboursements_paiement WHERE commande_id=(SELECT c FROM essai.k WHERE n=42))||' '||(SELECT etat FROM public.remboursements_demandes WHERE id=(SELECT id FROM d WHERE n=42)),'3000 remboursee','4e : une somme deja ecrite par l''ancien avis ne se compte pas deux fois');

-- 5. Le renvoi ne depasse jamais ce qui reste : une part a ete rendue depuis Stripe entre-temps.
SELECT essai.paye(50); INSERT INTO d SELECT 50,1,essai.rend(50,5500,'autre',true); SELECT essai.envoi(id,NULL) FROM d WHERE n=50; SELECT essai.stripe(50,'u50',2000), essai.avis(50), essai.attendre(50);
INSERT INTO d SELECT 50,2,essai.renvoi((SELECT id FROM d WHERE n=50));
SELECT essai.dit((SELECT montant_mineur::text FROM public.remboursements_demandes WHERE id=(SELECT id FROM d WHERE n=50 AND k=2)),'3500','5 : le renvoi est plafonne a ce qui reste');

-- 6. La reponse de Stripe s'est perdue : l'avis de refus nomme sa demande (stripe-webhook la fait reconnaitre d'abord), dans les deux ordres.
CREATE FUNCTION essai.perdu(p int, p_ordre text) RETURNS text LANGUAGE plpgsql AS $$ DECLARE v uuid; BEGIN
  PERFORM essai.paye(p); v := essai.rend(p,5500,'autre',false); PERFORM public.remboursement_envoi_commencer(v); PERFORM public.remboursement_envoi_incertain(v,'essai');
  PERFORM essai.stripe(p,'i'||p,5500,v);
  IF p_ordre = 'rembourse' THEN PERFORM essai.avis(p); END IF;
  PERFORM public.remboursement_reconnaitre_stripe((SELECT id FROM essai.re WHERE n=p),v,(SELECT pi FROM essai.k WHERE n=p),5500,'live');
  PERFORM essai.refus(p,'i'||p);
  IF p_ordre <> 'rembourse' THEN PERFORM essai.avis(p); END IF;
  RETURN essai.etat(p); END $$;
CREATE TEMP TABLE perdu AS SELECT essai.perdu(60,'rembourse') AS a, essai.perdu(61,'refuse') AS b;
SELECT essai.vrai(a = b AND a LIKE 'compte 5500 |%annulee 5500 %echec%', '6 : reponse perdue, meme etat dans les deux ordres : '||a||' / '||b) FROM perdu;

SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p, unnest(ARRAY['anon','authenticated','service_role']) r WHERE p.oid IN ('private.remb_rendu_de(public.demandes_remboursement)'::regprocedure,
  'private.remb_soldee_refusee()'::regprocedure,'private.remb_refus_avant_avis(uuid,text,bigint,text)'::regprocedure,'private.fac_demande_deja_lue(uuid,text)'::regprocedure) AND has_function_privilege(r, p.oid, 'EXECUTE')), '7 : les fonctions neuves sont fermees');
\o
SELECT 'PAIEMENT S2j : scenarios verts' AS resultat;
ROLLBACK;
