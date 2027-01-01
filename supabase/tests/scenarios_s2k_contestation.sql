-- PAIEMENT S2k (migrations 20261226400400 a 400420) : une contestation et un remboursement du meme paiement font le meme compte, quel que
-- soit l'ordre des avis. Chaque cas est joue deux fois : les avis lus au fur et a mesure des faits, puis tous les faits d'abord et les avis
-- dans un autre ordre ; les deux familles doivent finir pareil, eleve par eleve, et l'argent compte doit etre celui que Stripe detient.
-- Sans ces migrations, les groupes 1 a 9 et 12 ont des ROUGES. Donnees fictives, tout est annule a la fin.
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
CREATE TABLE essai.av(p int, n int, genre text, charge jsonb, PRIMARY KEY(p,n));
CREATE FUNCTION essai.liste(p int) RETURNS jsonb LANGUAGE sql AS $$ SELECT coalesce(jsonb_agg(jsonb_build_object('id',id,'montant',montant,'statut',statut,'demande',demande,'cause',NULL) ORDER BY rang),'[]') FROM essai.re WHERE n = p $$;
-- Un fait : « R enfant somme reste » (t : l'eleve reste), « H somme » (tableau de bord Stripe), « X rang » (la banque refuse le fait de ce rang),
-- « E somme » (enquete), « O somme » (contestation), « W » gagnee, « L » perdue, « F » enquete close.
CREATE FUNCTION essai.fait(p int, f text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE x text[] := string_to_array(f,' '); k int := (SELECT count(*)+1 FROM essai.av a WHERE a.p = fait.p); v uuid; s text; r record; m bigint;
BEGIN
  CASE x[1]
  WHEN 'R' THEN v := essai.rend(p, x[3]::bigint, 'autre', x[4]::boolean, x[2]::int);
    IF v IS NULL THEN RAISE EXCEPTION 'demande refusee'; END IF;
    s := 're_'||p||'_'||k; PERFORM essai.envoi(v, s); PERFORM essai.stripe(p, s, x[3]::bigint, v);
    INSERT INTO essai.av VALUES (p,k,'rendu',essai.liste(p));
  WHEN 'H' THEN PERFORM essai.stripe(p, 're_'||p||'_'||k, x[2]::bigint); INSERT INTO essai.av VALUES (p,k,'rendu',essai.liste(p));
  WHEN 'X' THEN UPDATE essai.re SET statut='failed' WHERE id = 're_'||p||'_'||x[2] RETURNING * INTO r;
    INSERT INTO essai.av VALUES (p,k,'refus',jsonb_build_object('id',r.id,'montant',r.montant));
  ELSE m := coalesce(x[2]::bigint, (SELECT (charge->>'montant')::bigint FROM essai.av a WHERE a.p=fait.p AND genre='litige' ORDER BY a.n DESC LIMIT 1));
    INSERT INTO essai.av VALUES (p,k,'litige',jsonb_build_object('montant',m,'type',CASE WHEN x[1] IN ('E','O') THEN 'created' ELSE 'closed' END,
      'statut',CASE x[1] WHEN 'E' THEN 'warning_needs_response' WHEN 'O' THEN 'needs_response' WHEN 'W' THEN 'won' WHEN 'F' THEN 'warning_closed' ELSE 'lost' END));
  END CASE;
END $$;
-- fige : la liste des remboursements telle qu'elle etait au moment du fait ; sinon celle de maintenant
CREATE FUNCTION essai.lire(p int, k int, fige boolean DEFAULT false) RETURNS text LANGUAGE plpgsql AS $$
DECLARE a essai.av; t text; pay text := (SELECT pi FROM essai.k WHERE n=p);
BEGIN
  SELECT * INTO a FROM essai.av z WHERE z.p = lire.p AND z.n = k;
  EXECUTE 'SET LOCAL ROLE service_role';
  IF a.genre='rendu' THEN t := public.remboursement_charge_stripe('ev_'||p||'_'||k,'live',pay,'usd',CASE WHEN fige THEN a.charge ELSE essai.liste(p) END);
  ELSIF a.genre='refus' THEN t := public.remboursement_echec_stripe('ev_'||p||'_'||k,'refund.failed','live',a.charge->>'id',pay,(a.charge->>'montant')::bigint,'usd','failed','declined');
  ELSE t := public.remboursement_evenement_stripe('ev_'||p||'_'||k,'charge.dispute.'||(a.charge->>'type'),'live',pay,(a.charge->>'montant')::bigint,'usd','dp_'||p,a.charge->>'statut',CASE WHEN a.charge->>'statut'='lost' THEN 1500 END);
  END IF;
  EXECUTE 'RESET ROLE'; RETURN t; END $$;
CREATE FUNCTION essai.monde(p int, enfants int, etats text, faits text[], ordre int[], fige boolean DEFAULT false) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i int; BEGIN
  PERFORM essai.paye(p, etats, enfants);
  FOR i IN 1..cardinality(faits) LOOP
    IF faits[i] <> '' THEN PERFORM essai.fait(p, faits[i]); END IF;
    IF ordre IS NULL THEN PERFORM essai.lire(p, i); END IF;
  END LOOP;
  IF ordre IS NOT NULL THEN FOREACH i IN ARRAY ordre LOOP PERFORM essai.lire(p, i, fige); END LOOP; END IF;
END $$;
CREATE FUNCTION essai.vu(p int, enfants int) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(split_part(essai.etat(p,i),' | dir ',1), E'\n     ' ORDER BY i) FROM generate_series(1,enfants) i $$;
-- ce que l'application compte encore pour ce paiement, et ce que Stripe en detient
CREATE FUNCTION essai.tient(p int) RETURNS text LANGUAGE sql AS $$
  SELECT (SELECT sum(a.montant_mineur - private.fac_rendu_net(a.entry_id)) FROM public.commandes_recharge_allocations a JOIN essai.k ON k.c=a.commande_id WHERE k.n=p)
  ||' / '||greatest((SELECT sum(a.montant_mineur) FROM public.commandes_recharge_allocations a JOIN essai.k ON k.c=a.commande_id WHERE k.n=p)
    - coalesce((SELECT sum(montant) FROM essai.re WHERE n=p AND statut='succeeded'),0)
    - CASE WHEN EXISTS (SELECT 1 FROM essai.av a WHERE a.p=tient.p AND charge->>'statut'='won') OR NOT EXISTS (SELECT 1 FROM essai.av a WHERE a.p=tient.p AND charge->>'statut' IN ('needs_response','lost')) THEN 0
           ELSE (SELECT max((charge->>'montant')::bigint) FROM essai.av a WHERE a.p=tient.p AND genre='litige') END, 0) $$;
GRANT ALL ON ALL TABLES IN SCHEMA essai TO authenticated, service_role; GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;
-- Les deux familles, comparees ; p_ordre : l'ordre de lecture des avis, un avis peut y etre deux fois.
CREATE FUNCTION essai.pareil(p int, enfants int, etats text, faits text[], ordre int[], fige boolean, p_dit text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.monde(p, enfants, etats, faits, NULL); PERFORM essai.monde(p+1, enfants, etats, faits, ordre, fige);
  PERFORM essai.vrai(essai.vu(p,enfants) = essai.vu(p+1,enfants), p_dit||', avis lus '||ordre::text||' : '||essai.vu(p+1,enfants)||' ; voulu : '||essai.vu(p,enfants));
  PERFORM essai.vrai(split_part(essai.tient(p+1),' / ',1) = split_part(essai.tient(p+1),' / ',2), p_dit||', avis lus '||ordre::text||' : compte / Stripe '||essai.tient(p+1));
  PERFORM essai.vrai(NOT EXISTS (SELECT 1 FROM public.remboursements_demandes d JOIN essai.k ON k.c = d.commande_id WHERE k.n = p+1 AND d.etat = 'envoyee'),
    p_dit||', avis lus '||ordre::text||' : une demande reste envoyee');
END $$;
CREATE FUNCTION essai.ordres(n int) RETURNS SETOF int[] LANGUAGE sql AS $$
  WITH RECURSIVE o(x) AS (SELECT ARRAY[i] FROM generate_series(1,n) i UNION ALL SELECT x||i FROM o, generate_series(1,n) i WHERE cardinality(x)<n AND NOT i=ANY(x)) SELECT x FROM o WHERE cardinality(x)=n ORDER BY x $$;
CREATE SEQUENCE essai.famille INCREMENT 2;
GRANT ALL ON ALL TABLES IN SCHEMA essai TO authenticated, service_role; GRANT ALL ON ALL SEQUENCES IN SCHEMA essai TO authenticated, service_role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;

-- 1. Deux enfants ; 55 $ rendus pour le premier, qui part ; contestation de 50 $, gagnee. Tous les ordres.
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,O 5000,W}',o,false,'gagnee, le premier part') FROM essai.ordres(3) o;
-- Et ce que cela veut dire : le premier n'a plus rien, le second a son mois paye et son acces.
SELECT essai.monde(900,2,'doit','{R 1 5500 f,O 5000,W}','{2,1,3}');
SELECT essai.vrai(essai.etat(900,1) LIKE 'compte 0 | mois % annulee 5500 |%remboursee sorti clos | reste 0 | coupe 0 |%', 'l''enfant rembourse : '||essai.etat(900,1));
SELECT essai.vrai(essai.etat(900,2) LIKE 'compte 0 | mois % financee 5060 |%| reste 5060 | coupe 0 |%', 'l''autre enfant ne doit rien et garde son acces : '||essai.etat(900,2));
-- Tant qu'elle est ouverte, l'acces de l'enfant concerne est suspendu, comme pour un impaye.
SELECT essai.monde(902,2,'doit','{R 1 5500 f,O 5000}','{2,1}');
SELECT essai.vrai(essai.etat(902,2) LIKE 'compte 60 | mois % a_financer 5060 |%| reste 60 | coupe 1 |%', 'contestation ouverte : '||essai.etat(902,2));

-- 2. Contestation gagnee, puis la banque refuse le remboursement : la somme revient au compte du premier. Tous les ordres.
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,O 5060,W,X 1}',o,o[1]%2=0,'gagnee puis refus') FROM essai.ordres(4) o;
SELECT essai.monde(904,2,'doit','{R 1 5500 f,O 5060,W,X 1}','{2,1,3,4}');
SELECT essai.vrai(essai.etat(904,1) LIKE 'compte 5500 |%echec sorti clos | reste 5500 | coupe 0 |%' AND essai.etat(904,2) LIKE 'compte 0 | mois % financee 5060 |%| coupe 0 |%', 'refus : '||essai.vu(904,2));

-- 3. Contestation perdue ; les frais vont a la famille, une fois. Tous les ordres.
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,O 5060,L}',o,true,'perdue') FROM essai.ordres(3) o;
SELECT essai.vrai(count(*) = 6 AND min(n) = 1 AND max(n) = 1, 'les frais, une fois par famille') FROM (SELECT count(*) AS n FROM public.dettes_famille d
  JOIN essai.k ON k.c = d.commande_id AND k.n BETWEEN 62 AND 72 AND k.n%2 = 0 WHERE d.motif = 'frais_contestation_perdue' AND d.montant_mineur = 1500 GROUP BY k.n) x;

-- 4. La contestation est ouverte entre le refus et son avis : ce que Stripe a repris n'est a personne. Tous les ordres, tout le paiement, une partie.
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,X 1,O 10560}',o,true,'ouverte apres le refus') FROM essai.ordres(3) o;
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,X 1,O 5000}',o,true,'ouverte apres le refus, une partie') FROM essai.ordres(3) o;
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 t,X 1,O 10560,L}',o,false,'ouverte apres le refus, perdue, l''eleve reste') FROM essai.ordres(4) o WHERE o[1] > 2;

-- 5. Une contestation plus haute que ce qui reste : la demande ne reste pas « envoyee » sans fin.
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,O 10560}',o,false,'plus haute que le reste') FROM essai.ordres(2) o;
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,O 6000,W}',o,false,'plus haute que le reste, gagnee') FROM essai.ordres(3) o;
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 t,O 6000,X 1,L}',o,true,'plus haute que le reste, refus') FROM essai.ordres(4) o WHERE o[1] = 2;

-- 6. Une enquete ne reprend rien ; close, rien ne change ; devenue contestation, elle se partage comme les autres.
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,E 5060,F}',o,false,'enquete close') FROM essai.ordres(3) o;
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{R 1 5500 f,E 5060,O 5060,W}',o,false,'enquete puis contestation') FROM essai.ordres(4) o WHERE o[1] IN (2,3) AND o[2] <> 1;

-- 7. Trois enfants, deux remboursements ; le troisieme n'a rien demande. Des avis lus deux fois.
SELECT essai.pareil(nextval('essai.famille')::int,3,'doit','{R 1 5500 f,R 2 2000 t,O 7735,W}',o||o[1:2],false,'trois enfants') FROM essai.ordres(4) o WHERE o[1] IN (3,4);
SELECT essai.pareil(nextval('essai.famille')::int,3,'a_jour','{R 1 5500 f,R 2 2000 t,O 4000,X 2}',o||o[1:2],true,'trois enfants, un refus') FROM essai.ordres(4) o WHERE o[1] = 3;
SELECT essai.monde(906,3,'doit','{R 1 5500 f,R 2 2000 t,O 7735,W}','{3,1,2,4}');
SELECT essai.vrai(essai.etat(906,3) LIKE 'compte 0 | mois % financee 4675 |%| coupe 0 |%', 'le troisieme : '||essai.etat(906,3));

-- 8. Un seul enfant, et une somme rendue depuis le tableau de bord Stripe.
SELECT essai.pareil(nextval('essai.famille')::int,1,'doit','{R 1 3000 t,O 2500,X 1,W}',o,false,'un enfant') FROM essai.ordres(4) o WHERE o[1] = 2;
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{H 3000,O 7560,W}',o,false,'tableau de bord') FROM essai.ordres(3) o;
SELECT essai.pareil(nextval('essai.famille')::int,2,'doit','{H 3000,O 10560,W}',o,false,'tableau de bord, contestation du tout') FROM essai.ordres(3) o;

-- 9. Rien de nouveau pour la famille : les memes avis que dans l'ordre des faits, et la contestation annoncee une seule fois a la direction.
SELECT essai.monde(908,2,'doit','{R 1 5500 f,O 5000,W}',NULL), essai.monde(909,2,'doit','{R 1 5500 f,O 5000,W}','{2,1,3}');
CREATE FUNCTION essai.avis_de(p int) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(evenement||' '||n, ', ' ORDER BY evenement) FROM (
  SELECT evenement, count(*) AS n FROM public.notifications WHERE destinataire = essai.titulaire(p) OR params->>'commande_id' = (SELECT c::text FROM essai.k WHERE n = p) GROUP BY evenement) x $$;
SELECT essai.vrai(essai.avis_de(908) = essai.avis_de(909), 'avis : '||essai.avis_de(909)||' ; voulu : '||essai.avis_de(908));
SELECT essai.vrai(count(*) = 1, 'contestation annoncee une fois a la direction : '||count(*)) FROM public.notifications n JOIN essai.k ON k.c::text = n.params->>'commande_id' AND k.n = 909
 WHERE n.evenement = 'litige_ouvert' AND n.destinataire = 'a0000000-0000-4000-8000-000000000001';

-- 10. La caisse : un repartage n'y laisse rien de plus, et n'est pas pris pour un paiement qui arrive (aucune paie en attente n'en part).
CREATE TABLE essai.reprises(o serial);
CREATE OR REPLACE FUNCTION private.h16bis_reprendre_paies(p_origine uuid, p_origine_type text) RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN INSERT INTO essai.reprises DEFAULT VALUES; RETURN 0; END $$;
SELECT essai.monde(910,2,'doit','{R 1 5500 f,O 10560,W}',NULL); CREATE TABLE essai.dans_l_ordre AS SELECT count(*) AS n FROM essai.reprises;
SELECT essai.monde(911,2,'doit','{R 1 5500 f,O 10560,W}','{2,1,3}');
SELECT essai.vrai((SELECT count(*) FROM essai.reprises) = 2*n, 'paies relancees : '||(SELECT count(*) FROM essai.reprises)||' pour deux familles, voulu '||2*n) FROM essai.dans_l_ordre;
CREATE FUNCTION essai.caisse(p int) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(x.coffre||' '||x.s, ', ' ORDER BY x.coffre) FROM (
  SELECT m.coffre, sum(CASE m.sens WHEN 'entree' THEN m.montant_ref_minor ELSE -m.montant_ref_minor END) AS s FROM public.tresorerie_mouvements m
    JOIN public.wallet_entries w ON w.id::text = m.source_id JOIN public.wallets l ON l.id = w.wallet_id AND l.household_id = essai.foyer(p)
   WHERE m.source_type IN ('encaissement','remboursement') GROUP BY m.coffre) x $$;
SELECT essai.vrai(essai.caisse(910) = essai.caisse(911), 'caisse : '||essai.caisse(911)||' ; voulu : '||essai.caisse(910));

-- 11. Le partage tombe juste, et personne d'autre que le serveur ne l'appelle.
SELECT essai.vrai(private.litige_partage(ARRAY[5500,5060]::bigint[], ARRAY[5500,0]::bigint[], 5000) = ARRAY[0,5000]::bigint[], 'de cote d''abord');
SELECT essai.vrai(private.litige_partage(ARRAY[5500,5060]::bigint[], ARRAY[5500,0]::bigint[], 6000) = ARRAY[940,5060]::bigint[], 'puis sur ce qui etait de cote');
SELECT essai.vrai(private.litige_partage(ARRAY[5500,5060]::bigint[], ARRAY[0,0]::bigint[], 5000) = ARRAY[2604,2396]::bigint[], 'a la proportion');
SELECT essai.vrai(private.litige_partage(ARRAY[0,0]::bigint[], ARRAY[0,0]::bigint[], 5000) = ARRAY[0,0]::bigint[], 'rien ne reste');
SELECT essai.vrai(count(*) = 10 AND NOT bool_or(has_function_privilege('anon', p.oid, 'execute') OR has_function_privilege('authenticated', p.oid, 'execute')
  OR has_function_privilege('service_role', p.oid, 'execute')), 'fonctions fermees') FROM pg_proc p WHERE p.pronamespace = 'private'::regnamespace
  AND p.proname IN ('litige_partage','litige_restes','litige_prendre','litige_lacher','litige_degager','litige_ajuster','litige_suites','litige_sorti','litige_tranches','litige_lu');

-- 12. Ce que lisent la famille et la direction : un repartage n'y ajoute rien, ni un paiement, ni un remboursement, ni un total.
-- Ce que la famille lit : pour un enfant, les paiements et les remboursements de sa liste ; et si la somme de toutes les lignes est son solde.
CREATE FUNCTION essai.lignes(p int, i int) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg(m->>'nature'||' '||(m#>>'{montant,mineur}'), ', ' ORDER BY m->>'nature', (m#>>'{montant,mineur}')::bigint) FILTER (WHERE m->>'nature' IN ('recharge','remboursement')),'-')
    ||CASE WHEN sum((m#>>'{montant,mineur}')::bigint) = private.fac_solde_profil(essai.eleve(p,i)) THEN '' ELSE ' ; la somme des lignes n''est pas le solde' END
    FROM jsonb_array_elements(private.bf1_mouvements_profil(essai.eleve(p,i),200)) m $$;
CREATE FUNCTION essai.lu(p int, enfants int) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(essai.lignes(p,i), ' | ' ORDER BY i) FROM generate_series(1,enfants) i $$;
-- La caisse, en brut : ce qui est entre, ce qui est sorti.
CREATE FUNCTION essai.brut(p int) RETURNS text LANGUAGE sql AS $$ SELECT 'entre '||coalesce(sum(m.montant_ref_minor) FILTER (WHERE m.sens='entree'),0)||' sorti '||coalesce(sum(m.montant_ref_minor) FILTER (WHERE m.sens='sortie'),0)
  FROM public.tresorerie_mouvements m JOIN public.wallet_entries w ON w.id::text = m.source_id JOIN public.wallets l ON l.id = w.wallet_id AND l.household_id = essai.foyer(p)
 WHERE m.source_type IN ('encaissement','remboursement') AND m.coffre = 'fonds_clients_engages' $$;
CREATE FUNCTION essai.famille(p int, p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT essai.appel(essai.titulaire(p),'guardian',essai.foyer(p),p_sql) $$;
-- sans les identifiants ni les heures, qui changent d'une famille a l'autre
CREATE FUNCTION essai.nu(j jsonb) RETURNS text LANGUAGE sql AS $$ SELECT regexp_replace(regexp_replace(regexp_replace(regexp_replace(j::text,'[0-9a-f]{8}-[0-9a-f-]{27}','#','g'),
  '\d{4}-\d\d-\d\dT[0-9:.+Z-]+','h','g'),'"(id|paiement_id)": "\d+"','"\1": #','g'),'(Eleve|Classe essai )\d+','\1','g') $$;
CREATE FUNCTION essai.trie(j jsonb) RETURNS text LANGUAGE sql AS $$ SELECT string_agg(x, E'\n' ORDER BY x) FROM (SELECT essai.nu(e) AS x FROM jsonb_array_elements(j) e) y $$;
-- Tout ce qui lit ou compte ces ecritures, un lecteur par ligne.
CREATE FUNCTION essai.lecteurs(p int, enfants int) RETURNS TABLE(qui text, dit text) LANGUAGE plpgsql AS $$
DECLARE v_c uuid := (SELECT c FROM essai.k WHERE n = p); v_pi text := (SELECT pi FROM essai.k WHERE n = p);
BEGIN
  RETURN QUERY SELECT 'derniers mouvements du foyer', essai.trie(essai.famille(p,'SELECT public.derniers_mouvements_foyer(50)'));
  RETURN QUERY SELECT 'mouvements de l''enfant '||i, essai.trie(essai.famille(p,format('SELECT public.mouvements_profil_foyer(%L,200)',essai.eleve(p,i)))) FROM generate_series(1,enfants) i;
  RETURN QUERY SELECT 'paiements du foyer et etat du remboursement', essai.trie(essai.famille(p,'SELECT public.paiements_foyer()'));
  RETURN QUERY SELECT 'finances du foyer', essai.nu(essai.famille(p,'SELECT public.finances_foyer()'));
  RETURN QUERY SELECT 'fiche finance de l''enfant '||i, essai.nu(private.bf1_finance_profil(essai.eleve(p,i))) FROM generate_series(1,enfants) i;
  RETURN QUERY SELECT 'caisse en brut', essai.brut(p);
  RETURN QUERY SELECT 'recus', string_agg(coalesce((private.documents_commande_du_recu(a.entry_id) = v_c)::text,'-'), ',' ORDER BY a.profile_id) FROM public.commandes_recharge_allocations a WHERE a.commande_id = v_c;
  RETURN QUERY SELECT 'ce que la direction peut rendre, enfant '||i, essai.nu(essai.direction(format('SELECT coalesce(jsonb_agg(to_jsonb(x) - ''reference'' ORDER BY x.paye_mineur),''[]'') FROM public.remboursement_paiements_eleve(%L) x',essai.eleve(p,i)))) FROM generate_series(1,enfants) i;
  RETURN QUERY SELECT 'dates du remboursement', coalesce((SELECT string_agg((SELECT string_agg(k, ',' ORDER BY k) FROM jsonb_object_keys(jsonb_strip_nulls(private.remb_dates(d))) k), ' / ' ORDER BY d.demande_le) FROM public.demandes_remboursement d WHERE d.commande_id = v_c),'-');
  RETURN QUERY SELECT 'parrainage, enfant '||i, private.fac_credit_parrainage(essai.eleve(p,i))::text FROM generate_series(1,enfants) i;
  RETURN QUERY SELECT 'deja paye, attente, enfant '||i, private.fac_deja_paye(essai.eleve(p,i))||' '||private.fac_paiement_en_attente(essai.eleve(p,i)) FROM generate_series(1,enfants) i;
  RETURN QUERY SELECT 'paiements a verifier', count(*)::text FROM public.paiements_a_verifier v WHERE to_jsonb(v)::text LIKE '%'||v_c||'%' OR to_jsonb(v)::text LIKE '%'||v_pi||'%';
  RETURN QUERY SELECT 'complements demandes a la caisse', count(*)::text FROM public.tresorerie_mouvements m JOIN public.wallet_entries w ON w.id::text = m.source_id JOIN public.wallets l ON l.id = w.wallet_id AND l.household_id = essai.foyer(p) WHERE m.source_type NOT IN ('encaissement','remboursement');
  RETURN QUERY SELECT 'avis a la famille et a la direction', essai.avis_de(p);
  RETURN QUERY SELECT 'garanties et places', (SELECT count(*) FILTER (WHERE m.left_at IS NULL)||' places tenues sur '||count(*) FROM public.groupe_membres m WHERE m.student_id IN (SELECT essai.eleve(p,i) FROM generate_series(1,enfants) i));
END $$;
CREATE FUNCTION essai.meme_lecture(p int, enfants int, etats text, faits text[], ordre int[], p_dit text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.monde(p, enfants, etats, faits, NULL); PERFORM essai.monde(p+1, enfants, etats, faits, ordre, true);
  PERFORM essai.vrai(d.dit IS NOT DISTINCT FROM m.dit, '12, '||p_dit||' : '||d.qui||' : '||coalesce(m.dit,'-')||' ; voulu : '||coalesce(d.dit,'-')) FROM essai.lecteurs(p,enfants) d JOIN essai.lecteurs(p+1,enfants) m USING (qui);
END $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;
SELECT essai.meme_lecture(920,2,'doit','{R 1 5500 f,O 5000,W}','{2,1,3}','gagnee');
SELECT essai.meme_lecture(922,2,'doit','{R 1 5500 f,O 10560,W}','{2,1,3}','contestation du tout');
SELECT essai.meme_lecture(924,2,'doit','{R 1 3000 t,O 10560,L}','{2,1,3}','perdue');
SELECT essai.meme_lecture(926,3,'a_jour','{R 1 5500 f,R 2 2000 t,O 13235,W}','{3,1,2,4}','trois enfants, repartagee deux fois');
SELECT essai.meme_lecture(928,2,'doit','{R 1 5500 f,O 5060}','{2,1}','encore ouverte');
-- Le credit de parrainage, qui ne se rend pas en argent, garde sa somme : la part reprise un moment ne l'a pas depense.
CREATE FUNCTION essai.parraine(p int, faits text[], ordre int[]) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i int;
BEGIN
  PERFORM essai.paye(p, 'doit', 2); PERFORM essai.paye(p+50, 'doit', 1);
  EXECUTE 'SET LOCAL session_replication_role = replica';
  INSERT INTO public.parrainages(parrain_household_id, filleul_household_id, enregistre_par) VALUES (essai.foyer(p), essai.foyer(p+50), 'a0000000-0000-4000-8000-000000000001');
  EXECUTE 'SET LOCAL session_replication_role = origin';
  PERFORM private.fac_crediter_parrainage(essai.foyer(p+50));
  FOR i IN 1..cardinality(faits) LOOP PERFORM essai.fait(p, faits[i]); IF ordre IS NULL THEN PERFORM essai.lire(p, i); END IF; END LOOP;
  IF ordre IS NOT NULL THEN FOREACH i IN ARRAY ordre LOOP PERFORM essai.lire(p, i, true); END LOOP; END IF;
END $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;
SELECT essai.parraine(n,f,NULL), essai.parraine(n+1,f,o) FROM (VALUES (940,'{R 2 5060 f,O 1000}'::text[],'{2,1}'::int[]), (942,'{R 1 3000 t,O 6500,W}','{2,1,3}'), (944,'{R 1 5000 t,O 6000}','{2,1}'), (946,'{R 1 4500 t,O 5000,W}','{2,1,3}')) c(n,f,o);
SELECT essai.vrai(d.dit IS NOT DISTINCT FROM m.dit, '12, parrainage '||f.n||' : '||m.qui||' : '||coalesce(m.dit,'-')||' ; voulu : '||coalesce(d.dit,'-')) FROM (VALUES (940),(942),(944),(946)) f(n) CROSS JOIN LATERAL essai.lecteurs(f.n,2) d CROSS JOIN LATERAL (SELECT * FROM essai.lecteurs(f.n+1,2) x WHERE x.qui = d.qui) m;
-- Et ce que cela veut dire, en toutes lettres : un paiement, une somme tenue par la contestation, son retour ; rien d'autre.
SELECT essai.vrai(essai.lu(921,2) = 'recharge 5500, remboursement -5500 | recharge 5000, recharge 5060, remboursement -5000', '12, lu par la famille : '||essai.lu(921,2));
SELECT essai.vrai(essai.lu(929,2) = 'recharge 5500, remboursement -5500 | recharge 5060, remboursement -5060', '12, encore ouverte, lu par la famille : '||essai.lu(929,2));
-- Le tableau de bord de la direction : les entrees et les sorties du mois montent autant pour une famille que pour l'autre.
CREATE TABLE essai.mois(n serial, j jsonb);
INSERT INTO essai.mois(j) SELECT essai.direction('SELECT public.series_tresorerie()'); SELECT essai.monde(930,2,'doit','{R 1 5500 f,O 10560,W}',NULL);
INSERT INTO essai.mois(j) SELECT essai.direction('SELECT public.series_tresorerie()'); SELECT essai.monde(931,2,'doit','{R 1 5500 f,O 10560,W}','{2,1,3}');
INSERT INTO essai.mois(j) SELECT essai.direction('SELECT public.series_tresorerie()');
SELECT essai.vrai(bool_and(x[1] > 0 AND x[2]-x[1] = x[3]-x[2]), '12, tableau de bord de la direction : '||string_agg(k||' '||x[2]-x[1]||' puis '||x[3]-x[2], ', ' ORDER BY k))
  FROM (SELECT k, array_agg((j->k->>'mineur')::bigint ORDER BY n) AS x FROM essai.mois, unnest(ARRAY['entrees30Jours','sorties30Jours']) k GROUP BY k) y;
-- Une vraie entree d'argent, dans la meme transaction qu'un repartage, relance bien les paies : une famille de plus, un appel de plus par paiement.
CREATE TABLE essai.avant AS SELECT count(*) AS n FROM essai.reprises; SELECT essai.paye(932,'doit',1);
SELECT essai.vrai((SELECT count(*) FROM essai.reprises) > n, '12, un vrai paiement apres un repartage relance les paies') FROM essai.avant;
\o
SELECT 'VERT : contestation et remboursement, meme compte dans tous les ordres' AS verdict;
ROLLBACK;
