-- PAIEMENT S2c (25/12/2026) : un remboursement s'ecrit une fois, pour le bon eleve. Foyers fictifs, transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
\ir _paiement_fixtures.sql
CREATE TEMP TABLE q(cle text PRIMARY KEY, c uuid);
CREATE FUNCTION essai.c(p text) RETURNS uuid LANGUAGE sql AS $$ SELECT c FROM q WHERE cle = p $$;
CREATE FUNCTION essai.p(p text, n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$
  SELECT entry_id FROM public.commandes_recharge_allocations WHERE commande_id = essai.c(p) AND profile_id = essai.eleve(n,k) $$;
CREATE FUNCTION essai.appel(p_qui uuid, p_role text, p_foyer uuid, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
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
CREATE FUNCTION essai.famille(n int, p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT essai.appel(essai.titulaire(n), 'guardian', essai.foyer(n), p_sql) $$;
CREATE FUNCTION essai.direction(p_sql text) RETURNS jsonb LANGUAGE sql AS $$ SELECT essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, p_sql) $$;
-- Onze minutes passent sur les gestes de ce paiement : un second geste, voulu, redevient possible.
CREATE FUNCTION essai.vieillir(p bigint) RETURNS void LANGUAGE sql AS $$
  UPDATE public.remboursements_demandes SET demande_le = demande_le - interval '11 minutes'
   WHERE id IN (SELECT remboursement_id FROM public.demandes_remboursement WHERE entry_id = p);
  UPDATE public.demandes_remboursement SET decide_le = decide_le - interval '11 minutes' WHERE entry_id = p AND decide_le IS NOT NULL $$;
CREATE FUNCTION essai.rendre(p bigint, p_montant bigint, p_raison text, p_mot text DEFAULT NULL, p_reste boolean DEFAULT NULL) RETURNS jsonb LANGUAGE sql AS $$
  SELECT essai.direction(format('SELECT public.remboursement_rendre(%s,%L,%L,%L,%L,NULL,gen_random_uuid())', p, p_montant, p_raison, p_mot, p_reste)) $$;
CREATE FUNCTION essai.decider(p_d uuid, p_quoi text, p_motif text DEFAULT NULL) RETURNS jsonb LANGUAGE sql AS $$
  SELECT essai.direction(format('SELECT public.remboursement_demande_decider(%L,%L,NULL,NULL,%L,NULL,gen_random_uuid())', p_d, p_quoi, p_motif)) $$;
CREATE FUNCTION essai.demander(n int, p bigint, p_raison text, p_mot text DEFAULT NULL) RETURNS jsonb LANGUAGE sql AS $$
  SELECT essai.famille(n, format('SELECT public.remboursement_demander(%s,%L,%L,gen_random_uuid())', p, p_raison, p_mot)) $$;
CREATE FUNCTION essai.raison(p jsonb, p_code text) RETURNS jsonb LANGUAGE sql AS $$ SELECT r FROM jsonb_array_elements(p -> 'raisons') r WHERE r ->> 'code' = p_code $$;
CREATE TEMP TABLE r(cle text PRIMARY KEY, v jsonb);
CREATE FUNCTION essai.r(p text) RETURNS jsonb LANGUAGE sql AS $$ SELECT v FROM r WHERE cle = p $$;
-- Le remboursement d'un enfant chez Stripe : numero, demande, somme, statut.
CREATE TEMP TABLE stripe(c uuid, id text PRIMARY KEY, demande uuid, montant bigint, statut text DEFAULT 'succeeded', rang serial);
GRANT ALL ON stripe TO service_role;
CREATE FUNCTION essai.creer_re(p_c uuid, n int, k int, p_id text, p_note boolean) RETURNS void LANGUAGE plpgsql AS $$
DECLARE d public.remboursements_demandes;
BEGIN
  SELECT * INTO d FROM public.remboursements_demandes WHERE commande_id = p_c AND profile_id = essai.eleve(n,k) AND etat = 'confirmee';
  INSERT INTO stripe(c,id,demande,montant) VALUES (p_c, p_id, d.id, d.montant_mineur);
  IF p_note THEN PERFORM public.remboursement_resultat_stripe(d.id, p_id, NULL); END IF;
END $$;
-- L'avis d'un remboursement. « ancien » : la fonction Edge d'avant (le cumul au moment de l'avis, l'eleve reconnu) ;
-- « neuf » : tous les remboursements du paiement, dans leur etat du moment.
CREATE FUNCTION essai.avis(p_voie text, p_id text, p_evt text DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE s stripe; x public.commandes_recharge; v text; v_cumul bigint; v_liste jsonb; v_evt text := coalesce(p_evt, 'evt_' || p_id); v_profil uuid;
BEGIN
  SELECT * INTO s FROM stripe WHERE id = p_id; SELECT * INTO x FROM public.commandes_recharge WHERE id = s.c;
  SELECT sum(t.montant) INTO v_cumul FROM stripe t WHERE t.c = s.c AND t.rang <= s.rang;
  SELECT jsonb_agg(jsonb_build_object('id',t.id,'montant',t.montant,'statut',t.statut,'demande',t.demande,'cause',NULL)) INTO v_liste FROM stripe t WHERE t.c = s.c;
  EXECUTE 'SET LOCAL ROLE service_role';
  IF p_voie = 'neuf' THEN
    v := public.remboursement_charge_stripe(v_evt, x.environnement, x.paiement_prestataire, 'usd', v_liste);
  ELSE
    v_profil := public.remboursement_reconnaitre_stripe(p_id, s.demande, x.paiement_prestataire, s.montant, x.environnement);
    v := public.remboursement_evenement_stripe(v_evt, 'charge.refunded', x.environnement, x.paiement_prestataire, v_cumul, 'usd', NULL, NULL, NULL, v_profil);
    PERFORM public.remboursement_solder_stripe(p_id);
  END IF;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION essai.refuse(p_id text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE s stripe; x public.commandes_recharge; v text;
BEGIN
  UPDATE stripe SET statut = 'failed' WHERE id = p_id RETURNING * INTO s; SELECT * INTO x FROM public.commandes_recharge WHERE id = s.c;
  EXECUTE 'SET LOCAL ROLE service_role';
  v := public.remboursement_echec_stripe('evt_x_'||p_id, 'refund.failed', x.environnement, p_id, x.paiement_prestataire, s.montant, 'usd', 'failed', 'declined');
  EXECUTE 'RESET ROLE'; RETURN v;
END $$;
-- Un foyer de p_nb enfants, un seul paiement.
CREATE FUNCTION essai.ensemble(n int, p_nb int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v jsonb := '[]'; v_c uuid;
BEGIN
  PERFORM essai.creer_foyer(n);
  FOR k IN 1..p_nb LOOP PERFORM essai.creer_eleve(n,k,'doit','ordinaire'); END LOOP;
  FOR k IN 1..p_nb LOOP v := v || essai.choix(n,k); END LOOP;
  SELECT o.c INTO v_c FROM essai.ouvrir(n, essai.recap(n, v), 'cs_s2c_'||n) o;
  PERFORM essai.payer(v_c, 'cs_s2c_'||n);
  INSERT INTO q VALUES ('f'||n, v_c);
END $$;
CREATE FUNCTION essai.net(n int, k int) RETURNS bigint LANGUAGE sql AS $$ SELECT private.fac_rendu_net(essai.p('f'||n,n,k)) $$;
-- Ce que la base dit : par enfant, rendu et etat de l'envoi.
CREATE FUNCTION essai.etat(n int, p_nb int) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(k||':'||essai.net(n,k)||':'||coalesce((SELECT string_agg(d.etat,',' ORDER BY d.demande_le) FROM public.remboursements_demandes d WHERE d.commande_id = essai.c('f'||n) AND d.profile_id = essai.eleve(n,k)),'-'), ' ' ORDER BY k) FROM generate_series(1,p_nb) k $$;
CREATE FUNCTION essai.payes(n int, k int) RETURNS bigint LANGUAGE sql AS $$ SELECT montant_mineur FROM public.commandes_recharge_allocations WHERE entry_id = essai.p('f'||n,n,k) $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role, anon;

-- ------------------------------------------------------------------
-- 1. Trois enfants, un paiement : les six ordres d'arrivee, par les deux voies, chaque avis rejoue
-- ------------------------------------------------------------------
CREATE TEMP TABLE ordres(no int, voie text, o int[]);
INSERT INTO ordres SELECT row_number() OVER (), v, o FROM (VALUES ('ancien'),('neuf')) x(v), (VALUES (ARRAY[1,2,3]),(ARRAY[1,3,2]),(ARRAY[2,1,3]),(ARRAY[2,3,1]),(ARRAY[3,1,2]),(ARRAY[3,2,1])) y(o);
DO $$
DECLARE x record; k int; n int; v_attendu text; v_id text;
BEGIN
  FOR x IN SELECT * FROM ordres LOOP
    n := x.no; PERFORM essai.ensemble(n, 3);
    FOR k IN 1..3 LOOP PERFORM essai.vrai(essai.rendre(essai.p('f'||n,n,k), NULL, 'retractation') ->> 'refus' IS NULL, '1 : accepte'); PERFORM essai.creer_re(essai.c('f'||n), n, k, 're_'||n||'_'||k, true); END LOOP;
    v_attendu := (SELECT string_agg(j||':'||essai.payes(n,j)||':remboursee',' ' ORDER BY j) FROM generate_series(1,3) j);
    FOREACH k IN ARRAY x.o LOOP
      v_id := 're_'||n||'_'||k;
      PERFORM essai.avis(x.voie, v_id); PERFORM essai.avis(x.voie, v_id); PERFORM essai.avis(x.voie, v_id, 'encore_'||v_id);
    END LOOP;
    PERFORM essai.vrai(essai.etat(n,3) = v_attendu, '1 : '||x.voie||' '||x.o::text||' : '||essai.etat(n,3));
    PERFORM essai.vrai((SELECT count(*) = 3 AND count(DISTINCT demande_id) = 3 AND sum(montant_mineur) = (SELECT sum(montant) FROM stripe WHERE c = essai.c('f'||n)) FROM public.remboursements_paiement WHERE commande_id = essai.c('f'||n)), '1 : une ecriture par enfant '||x.o::text);
    -- Tout est rendu : aucun second ordre.
    FOR k IN 1..3 LOOP PERFORM essai.vieillir(essai.p('f'||n,n,k)); PERFORM essai.vrai(essai.rendre(essai.p('f'||n,n,k), 1, 'autre', 'x', true) ->> 'refus' = 'RB007', '1 : aucun second ordre'); END LOOP;
  END LOOP;
END $$;

-- ------------------------------------------------------------------
-- 2. A mi-chemin : une demande n'est « remboursee » que si SA somme est ecrite
-- ------------------------------------------------------------------
DO $$
DECLARE n int; v text;
BEGIN
  FOREACH n IN ARRAY ARRAY[21,22] LOOP
    v := CASE n WHEN 21 THEN 'ancien' ELSE 'neuf' END;
    PERFORM essai.ensemble(n, 2);
    PERFORM essai.rendre(essai.p('f'||n,n,1), NULL, 'retractation'); PERFORM essai.creer_re(essai.c('f'||n), n, 1, 're_'||n||'_1', true);
    PERFORM essai.rendre(essai.p('f'||n,n,2), NULL, 'retractation'); PERFORM essai.creer_re(essai.c('f'||n), n, 2, 're_'||n||'_2', true);
    PERFORM essai.avis(v, 're_'||n||'_2');
    PERFORM essai.vrai(essai.net(n,2) = essai.payes(n,2), '2 : le second d''abord '||v||' : '||essai.etat(n,2));
    PERFORM essai.vrai(NOT EXISTS (SELECT 1 FROM public.remboursements_demandes d WHERE d.commande_id = essai.c('f'||n) AND d.etat = 'remboursee'
       AND private.fac_rendu_net((SELECT entry_id FROM public.commandes_recharge_allocations a WHERE a.commande_id = d.commande_id AND a.profile_id = d.profile_id)) < d.montant_mineur), '2 : jamais soldee sans ecriture '||v);
    PERFORM essai.vrai(private.remb_reste(essai.p('f'||n,n,1)) = 0, '2 : la part du premier est en route ou rendue, jamais proposee '||v);
  END LOOP;
END $$;

-- ------------------------------------------------------------------
-- 3. Quatre enfants, sommes partielles, un remboursement fait dans le tableau de bord, un refus de la banque
-- ------------------------------------------------------------------
DO $$
DECLARE n int; v text; a text; ordre int[]; i int; j int := 30; v_ref text;
BEGIN
  FOREACH v IN ARRAY ARRAY['ancien','neuf'] LOOP
    v_ref := NULL;
    FOREACH ordre SLICE 1 IN ARRAY ARRAY[ARRAY[1,2,3,4],ARRAY[4,3,2,1],ARRAY[3,1,4,2],ARRAY[2,4,1,3]] LOOP
      j := j + 1; n := j; PERFORM essai.ensemble(n, 4);
      FOR i IN 1..4 LOOP PERFORM essai.rendre(essai.p('f'||n,n,i), 1000 * i, 'autre', 'Une part.', true); PERFORM essai.creer_re(essai.c('f'||n), n, i, 're_'||n||'_'||i, true); END LOOP;
      FOREACH i IN ARRAY ordre LOOP PERFORM essai.avis(v, 're_'||n||'_'||i); END LOOP;
      a := essai.etat(n,4); v_ref := coalesce(v_ref, a);
      PERFORM essai.vrai(a = v_ref AND a = '1:1000:remboursee 2:2000:remboursee 3:3000:remboursee 4:4000:remboursee', '3 : parts '||v||ordre::text||' : '||a);
      -- Une seconde part, pour le premier seulement.
      PERFORM essai.vieillir(essai.p('f'||n,n,1));
      PERFORM essai.vrai(essai.rendre(essai.p('f'||n,n,1), 500, 'autre', 'Encore.', true) ->> 'refus' IS NULL, '3 : une seconde part');
      PERFORM essai.creer_re(essai.c('f'||n), n, 1, 're_'||n||'_5', true); PERFORM essai.avis(v, 're_'||n||'_5');
      PERFORM essai.vrai(essai.net(n,1) = 1500 AND essai.net(n,4) = 4000, '3 : seconde part '||v||' : '||essai.etat(n,4));
      -- La banque refuse celle du troisieme : lui seul la retrouve.
      PERFORM essai.refuse('re_'||n||'_3'); PERFORM essai.avis(v, 're_'||n||'_3', 'apres_'||n);
      PERFORM essai.vrai(essai.net(n,1) = 1500 AND essai.net(n,2) = 2000 AND essai.net(n,3) = 0 AND essai.net(n,4) = 4000
        AND essai.etat(n,4) LIKE '%3:0:echec%', '3 : refus '||v||' : '||essai.etat(n,4));
    END LOOP;
  END LOOP;
END $$;
-- Le tableau de bord d'abord, puis une demande, avis a l'envers : la demande garde son argent, le reste est au prorata.
DO $$
DECLARE n int; v text; v_total bigint;
BEGIN
  FOREACH n IN ARRAY ARRAY[41,42] LOOP
    v := CASE n WHEN 41 THEN 'ancien' ELSE 'neuf' END; PERFORM essai.ensemble(n, 2);
    INSERT INTO stripe(c,id,demande,montant) VALUES (essai.c('f'||n), 'bord_'||n, NULL, 1000);
    PERFORM essai.rendre(essai.p('f'||n,n,2), essai.payes(n,2) - 1000, 'autre', 'Presque tout.', true); PERFORM essai.creer_re(essai.c('f'||n), n, 2, 're_'||n||'_2', true);
    PERFORM essai.avis(v, 're_'||n||'_2'); PERFORM essai.avis(v, 'bord_'||n);
    SELECT sum(montant) INTO v_total FROM stripe WHERE c = essai.c('f'||n);
    PERFORM essai.vrai(essai.net(n,1) + essai.net(n,2) = v_total AND essai.net(n,2) >= essai.payes(n,2) - 1000
      AND (SELECT bool_and(etat = 'remboursee') FROM public.remboursements_demandes WHERE commande_id = essai.c('f'||n)), '3 : tableau de bord '||v||' : '||essai.etat(n,2));
  END LOOP;
END $$;
-- L'avis arrive avant que l'application ait note l'envoi, ou apres un envoi note en echec a tort.
DO $$
DECLARE n int := 43; v_d uuid;
BEGIN
  PERFORM essai.ensemble(n, 3);
  PERFORM essai.rendre(essai.p('f43',n,1), NULL, 'retractation'); PERFORM essai.creer_re(essai.c('f43'), n, 1, 're_43_1', false);
  PERFORM essai.avis('neuf', 're_43_1');
  PERFORM essai.rendre(essai.p('f43',n,2), NULL, 'retractation'); PERFORM essai.creer_re(essai.c('f43'), n, 2, 're_43_2', false);
  SELECT demande INTO v_d FROM stripe WHERE id = 're_43_2'; PERFORM public.remboursement_resultat_stripe(v_d, NULL, 'coupure');
  PERFORM essai.vrai(essai.etat(n,2) LIKE '%echec', '3 : fixture : note en echec : '||essai.etat(n,2));
  PERFORM essai.avis('neuf', 're_43_2');
  PERFORM essai.vrai(essai.etat(n,3) = '1:'||essai.payes(n,1)||':remboursee 2:'||essai.payes(n,2)||':remboursee 3:0:-', '3 : reconnu quand meme : '||essai.etat(n,3));
END $$;
-- Un remboursement du tableau de bord ne prend pas l'argent promis a un autre enfant.
DO $$
BEGIN
  PERFORM essai.ensemble(44, 2); PERFORM essai.rendre(essai.p('f44',44,2), essai.payes(44,2), 'autre', 'Tout.', true);
  INSERT INTO stripe(c,id,demande,montant) VALUES (essai.c('f44'), 'bord_44', NULL, essai.payes(44,1));
  PERFORM essai.avis('neuf', 'bord_44');
  PERFORM essai.vrai(essai.etat(44,2) = '1:'||essai.payes(44,1)||':- 2:0:confirmee', '3 : promis au second : '||essai.etat(44,2));
  -- Une demande envoyee ne se solde pas tant que sa somme n'est pas ecrite.
  PERFORM essai.creer_re(essai.c('f44'), 44, 2, 're_44', true); PERFORM public.remboursement_solder_stripe('re_44');
  PERFORM essai.vrai(essai.etat(44,2) LIKE '%2:0:envoyee', '3 : pas d''ecriture, pas soldee : '||essai.etat(44,2));
END $$;

-- Un remboursement du tableau de bord, puis refuse par la banque : la demande d'un enfant garde le sien.
DO $$
BEGIN
  PERFORM essai.ensemble(45, 2);
  INSERT INTO stripe(c,id,demande,montant) VALUES (essai.c('f45'), 'bord_45', NULL, 2000);
  PERFORM essai.avis('neuf', 'bord_45');
  PERFORM essai.vrai(essai.net(45,1) + essai.net(45,2) = 2000 AND essai.net(45,1) > 0 AND essai.net(45,2) > 0, '3 : au prorata : '||essai.etat(45,2));
  PERFORM essai.rendre(essai.p('f45',45,1), 3000, 'autre', 'Une part.', true);
  PERFORM essai.creer_re(essai.c('f45'), 45, 1, 're_45', true); PERFORM essai.avis('neuf', 're_45');
  PERFORM essai.refuse('bord_45');
  PERFORM essai.vrai(essai.etat(45,2) = '1:3000:remboursee 2:0:-', '3 : le tableau de bord refuse : '||essai.etat(45,2));
  PERFORM essai.avis('neuf', 'bord_45', 'encore_45');
  PERFORM essai.vrai(essai.etat(45,2) = '1:3000:remboursee 2:0:-', '3 : et son avis rejoue : '||essai.etat(45,2));
END $$;

-- Le refus de la banque arrive avant l'avis du remboursement : rien n'est retire, ni la premiere fois ni au rejeu.
DO $refus$
DECLARE v text;
BEGIN
  PERFORM essai.ensemble(47, 2);
  PERFORM essai.rendre(essai.p('f47',47,1), NULL, 'retractation');
  PERFORM essai.creer_re(essai.c('f47'), 47, 1, 're_47', true);
  INSERT INTO stripe(c,id,demande,montant) VALUES (essai.c('f47'), 'bord_47', NULL, 2000);
  FOREACH v IN ARRAY ARRAY['re_47','bord_47'] LOOP PERFORM essai.refuse(v); END LOOP;
  FOREACH v IN ARRAY ARRAY['re_47','bord_47','re_47'] LOOP
    PERFORM essai.avis('neuf', v);
    PERFORM essai.vrai(essai.etat(47,2) = '1:0:echec 2:0:-', '3 : refus avant l''avis '||v||' : '||essai.etat(47,2));
  END LOOP;
END $refus$;

-- ------------------------------------------------------------------
-- 4. Une reponse perdue de Stripe
-- ------------------------------------------------------------------
SELECT essai.ensemble(50,1);
INSERT INTO r SELECT 'k50', essai.rendre(essai.p('f50',50), NULL, 'retractation');
CREATE FUNCTION essai.env(p text) RETURNS uuid LANGUAGE sql AS $$ SELECT (essai.r(p) #>> '{remboursement,remboursementId}')::uuid $$;
SELECT essai.vrai(public.remboursement_envoi_commencer(essai.env('k50')) = '{"etat":"confirmee","premier":true}', '4 : premier envoi');
SELECT essai.vrai(public.remboursement_envoi_incertain(essai.env('k50'), 'coupure') = 'confirmee', '4 : la demande reste la meme');
INSERT INTO r SELECT 'l50', x FROM jsonb_array_elements(essai.direction(format('SELECT public.finance_validations_lister(NULL,''remboursement'',%L)', essai.eleve(50)))) x;
SELECT essai.vrai(essai.r('l50') #>> '{remboursement,etape}' = 'acceptee' AND essai.r('l50') #>> '{remboursement,aEnvoyer}' = 'true' AND essai.r('l50') #>> '{remboursement,incertainLe}' IS NOT NULL
  AND essai.r('l50') #>> '{remboursement,remboursementId}' = essai.env('k50')::text, '4 : la direction lit qu''on ne sait pas encore : ' || essai.r('l50')::text);
SELECT essai.vrai(essai.famille(50,'SELECT public.mes_demandes_remboursement()') #>> '{0,etat}' = 'acceptee', '4 : la famille lit « acceptee »');
SELECT essai.vrai(essai.decider((essai.r('k50') ->> 'id')::uuid, 'accepter') ->> 'refus' = 'RV003' AND essai.rendre(essai.p('f50',50), 100, 'autre', 'x', true) ->> 'refus' = 'RB013'
  AND (SELECT count(*) = 1 FROM public.remboursements_demandes WHERE commande_id = essai.c('f50')), '4 : aucun second ordre tant qu''on ne sait pas');
SELECT essai.vieillir(essai.p('f50',50));
SELECT essai.vrai(essai.rendre(essai.p('f50',50), 100, 'autre', 'x', true) ->> 'refus' = 'RB004', '4 : ni plus tard, tant qu''on ne sait pas');
SELECT essai.vrai(public.remboursement_envoi_commencer(essai.env('k50')) = '{"etat":"confirmee","premier":false}', '4 : un renvoi relit d''abord');
SELECT essai.creer_re(essai.c('f50'), 50, 1, 're_50', true);
SELECT essai.vrai(essai.avis('neuf','re_50') = 'rembourse', '4 : retrouve');
SELECT essai.vrai(essai.net(50,1) = 5500, '4 : rendu une fois : ' || essai.etat(50,1));
SELECT essai.vrai(essai.famille(50,'SELECT public.mes_demandes_remboursement()') #>> '{0,etat}' = 'remboursee', '4 : puis remboursee');
-- L'argent deja rendu a cet enfant ne repart pas.
SELECT essai.ensemble(51,1);
INSERT INTO r SELECT 'k51', essai.rendre(essai.p('f51',51), 3000, 'autre', 'Une part.', true);
INSERT INTO stripe(c,id,demande,montant) VALUES (essai.c('f51'), 'bord_51', NULL, 2600);
SELECT essai.avis('neuf','bord_51');
SELECT essai.vrai(public.remboursement_envoi_commencer(essai.env('k51')) ->> 'etat' <> 'confirmee', '4 : jamais plus que ce qui reste : ' || essai.etat(51,1));
SELECT essai.vrai(NOT has_function_privilege('authenticated', f, 'EXECUTE') AND NOT has_function_privilege('anon', f, 'EXECUTE') AND has_function_privilege('service_role', f, 'EXECUTE'), '4 : reserve au serveur')
  FROM unnest(ARRAY['public.remboursement_charge_stripe(text,text,text,text,jsonb)','public.remboursement_envoi_commencer(uuid)','public.remboursement_envoi_incertain(uuid,text)']) f;

-- ------------------------------------------------------------------
-- 5. Le credit de parrainage n'est pas convertible en argent
-- ------------------------------------------------------------------
CREATE FUNCTION essai.vieillir(c uuid, p_jours int) RETURNS void LANGUAGE sql AS $$
  UPDATE public.commandes_recharge SET confirme_le = confirme_le - make_interval(days => p_jours), cree_le = cree_le - make_interval(days => p_jours) WHERE id = c $$;
CREATE FUNCTION essai.parrainer(n int, m int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE 'SET LOCAL session_replication_role = replica';
  INSERT INTO public.parrainages(parrain_household_id, filleul_household_id, enregistre_par) VALUES (essai.foyer(n), essai.foyer(m), 'a0000000-0000-4000-8000-000000000001');
  EXECUTE 'SET LOCAL session_replication_role = origin';
  PERFORM private.fac_crediter_parrainage(essai.foyer(m));
END $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role, anon;
SELECT essai.ensemble(n,1) FROM generate_series(60,63) n;
-- Le foyer 60 parraine le 61 : 20 $ de credit chacun. Le mois commence est paye, il reste 20 $ au compte.
SELECT essai.parrainer(60,61);
SELECT essai.vrai(essai.solde(60) = 2000 AND essai.solde(61) = 2000 AND private.fac_credit_parrainage(essai.eleve(60)) = 2000, '5 : fixture : ' || essai.argent(60));
SELECT essai.vieillir(essai.c('f60'), 40), essai.vieillir(essai.c('f61'), 40);
INSERT INTO r SELECT 'p60', essai.direction(format('SELECT public.remboursement_prevoir(%s)', essai.p('f60',60)));
SELECT essai.vrai(essai.raison(essai.r('p60'),'autre') #>> '{montant,mineur}' = '0' AND essai.raison(essai.r('p60'),'autre') #>> '{creditParrainage,mineur}' = '2000'
  AND essai.raison(essai.r('p60'),'arret') ->> 'cause' = 'mois_commence', '5 : le credit n''est pas rendu en argent, la direction le lit : ' || essai.r('p60')::text);
SELECT essai.vrai(essai.famille(60, format('SELECT public.remboursement_prevoir(%s)', essai.p('f60',60)))::text !~ 'creditParrainage', '5 : la famille ne lit pas ce champ');
-- Un mois paye d'avance, avec ce credit au compte : l'argent verse est rendu, le credit reste.
INSERT INTO q SELECT 'avance', essai.regler(61,'cs_s2c_61b');
SELECT essai.vrai(essai.raison(y.x,'arret') #>> '{montant,mineur}' = y.verse::text, '5 : le mois a venir : ' || y.verse || y.x::text)
  FROM (SELECT essai.direction(format('SELECT public.remboursement_prevoir(%s)', essai.p('avance',61))) AS x,
               (SELECT montant_mineur FROM public.commandes_recharge_allocations WHERE entry_id = essai.p('avance',61)) AS verse) y;
SELECT private.fac_emettre_facture(essai.eleve(61), essai.suivant(), NULL); SELECT private.fac_financer_profil(essai.eleve(61));
-- Le mois a venir, paye pour partie par le credit : seul l'argent verse se rend.
SELECT essai.vrai(private.fac_credit_parrainage(essai.eleve(61)) = 2000 AND private.remb_a_venir(essai.p('avance',61)) = (SELECT montant_mineur FROM public.commandes_recharge_allocations WHERE entry_id = essai.p('avance',61)),
  '5 : le mois a venir facture : ' || private.remb_a_venir(essai.p('avance',61)) || ' ' || essai.argent(61));
-- Un autre credit (sans parrainage) : comme avant, rien ne change.
INSERT INTO public.wallet_entries(wallet_id,amount_minor,currency,reference_type,beneficiaire_id,confirme_par_prestataire_le)
  SELECT w.id, 2000, w.currency, 'credit', essai.eleve(62), clock_timestamp() FROM public.wallets w WHERE w.household_id = essai.foyer(62);
SELECT essai.vrai(private.fac_credit_parrainage(essai.eleve(62)) = 0, '5 : un credit saisi autrement n''est pas un parrainage');
-- Sans parrainage, le champ n'existe pas.
SELECT essai.vrai(NOT essai.raison(essai.direction(format('SELECT public.remboursement_prevoir(%s)', essai.p('f63',63))),'autre') ? 'creditParrainage', '5 : sans credit, aucun champ');

-- ------------------------------------------------------------------
-- 6. Un arret dont la fin payee est loin : la demande se decide
-- ------------------------------------------------------------------
SELECT essai.ensemble(70,1);
INSERT INTO public.app_config(key,value) VALUES('paiement.mois_max','6'::jsonb) ON CONFLICT(key) DO UPDATE SET value = excluded.value;
CREATE TEMP TABLE o70 AS SELECT * FROM essai.ouvrir(70, essai.recap(70, essai.choix(70,1,(SELECT max(nb_mois) FROM private.rch_options(essai.eleve(70))))),'cs_s2c_70b');
SELECT essai.payer(c,'cs_s2c_70b') FROM o70;
UPDATE public.app_config SET value = '7'::jsonb WHERE key = 'paiement.mois_max';
INSERT INTO q SELECT 'apres70', essai.regler(70,'cs_s2c_70c');
INSERT INTO r SELECT 'd70', essai.demander(70, essai.p('apres70',70), 'arret');
SELECT essai.vrai((essai.r('d70') ->> 'etat') = 'demandee' AND private.remb_fin_payee(essai.p('apres70',70)) > private.jour_academie() + 92, '6 : fixture : ' || essai.r('d70')::text);
INSERT INTO r SELECT 'k70', essai.decider((essai.r('d70') ->> 'id')::uuid, 'accepter');
SELECT essai.vrai(essai.r('k70') ->> 'etat' = 'validee' AND essai.r('k70') #>> '{remboursement,departAEnregistrer}' = 'true' AND essai.r('k70') #>> '{remboursement,finLe}' IS NOT NULL
  AND essai.r('k70') #>> '{remboursement,aEnvoyer}' = 'true', '6 : acceptee, la fin reste a enregistrer : ' || essai.r('k70')::text);
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.eleve_departs WHERE eleve_id = essai.eleve(70)), '6 : aucun depart invente');

-- ------------------------------------------------------------------
-- 7. La meme verite partout
-- ------------------------------------------------------------------
-- Une demande nee d'un depart : la famille ne l'a pas faite, elle ne la lit nulle part ; la direction la lit.
SELECT essai.ensemble(80,1);
SELECT essai.vieillir(essai.c('f80'), 40);
INSERT INTO q SELECT 'f80b', essai.regler(80,'cs_s2c_80b');
INSERT INTO public.eleve_departs(eleve_id,foyer_id,nature,date_effet,motif,enregistre_par)
VALUES (essai.eleve(80),essai.foyer(80),'depart_famille',private.jour_academie(),'essai','a0000000-0000-4000-8000-000000000001');
SELECT essai.vrai(EXISTS (SELECT 1 FROM public.demandes_remboursement WHERE entry_id = essai.p('f80b',80) AND origine = 'depart' AND etat = 'ouverte'), '7 : fixture');
SELECT essai.vrai(essai.famille(80, format('SELECT public.remboursement_prevoir(%s)', essai.p('f80b',80))) -> 'demande' = 'null'::jsonb
  AND essai.famille(80,'SELECT public.mes_demandes_remboursement()') = '[]'::jsonb, '7 : la famille : aucune demande, aux deux endroits');
SELECT essai.vrai(essai.direction(format('SELECT public.remboursement_prevoir(%s)', essai.p('f80b',80))) #>> '{demande,remboursement,origine}' = 'depart', '7 : la direction la lit');
-- Une contestation ouverte : la vraie cause.
SELECT essai.ensemble(81,1);
SELECT public.remboursement_evenement_stripe('evt_lit_81','charge.dispute.created',c.environnement,c.paiement_prestataire,c2.m,'usd','dp_81','needs_response',NULL,NULL)
  FROM public.commandes_recharge c, LATERAL (SELECT sum(montant_mineur)::bigint AS m FROM public.commandes_recharge_allocations WHERE commande_id = c.id) c2 WHERE c.id = essai.c('f81');
SELECT essai.vrai(essai.raison(x,'autre') ->> 'cause' = 'contestation_ouverte' AND essai.raison(x,'retractation') ->> 'cause' = 'contestation_ouverte', '7 : contestation : ' || x::text)
  FROM (SELECT essai.famille(81, format('SELECT public.remboursement_prevoir(%s)', essai.p('f81',81))) AS x) y;
-- La banque refuse : la place payee d'avance n'est plus « remboursee ».
SELECT essai.creer_foyer(n) FROM generate_series(82,83) n;
SELECT essai.creer_eleve(n,1,'demande','ordinaire') FROM generate_series(82,83) n;
INSERT INTO q SELECT 'f'||n, essai.regler(n,'cs_s2c_'||n) FROM generate_series(82,83) n;
INSERT INTO public.garanties_demande(demande_id, profile_id, household_id, commande_id, montant_mineur, devise, etat, motif)
SELECT d.id, d.eleve_id, essai.foyer(n), essai.c('f'||n), 5500, 'USD', v.etat, v.motif
  FROM (VALUES (82,'a_rembourser','retrait_famille'),(83,'en_reserve',NULL)) v(n,etat,motif) JOIN public.demandes_horaires_famille d ON d.eleve_id = essai.eleve(v.n)
  ON CONFLICT (commande_id, profile_id) DO UPDATE SET etat = excluded.etat, motif = excluded.motif;
SELECT essai.rendre(essai.p('f'||n,n), 5500, 'autre', 'Tout.', true) FROM generate_series(82,83) n;
SELECT essai.creer_re(essai.c('f'||n), n, 1, 're_'||n, true) FROM generate_series(82,83) n;
SELECT essai.avis('neuf','re_'||n) FROM generate_series(82,83) n;
SELECT essai.vrai((SELECT count(*) = 2 FROM public.garanties_demande WHERE commande_id IN (essai.c('f82'),essai.c('f83')) AND etat = 'remboursee'), '7 : fixture : deux places remboursees');
SELECT essai.refuse('re_82'), essai.refuse('re_83');
SELECT essai.vrai((SELECT etat = 'a_rembourser' AND motif = 'retrait_famille' FROM public.garanties_demande WHERE commande_id = essai.c('f82'))
  AND (SELECT etat = 'en_reserve' AND motif IS NULL FROM public.garanties_demande WHERE commande_id = essai.c('f83')), '7 : la banque refuse : la place reprend son etat : '
  || (SELECT string_agg(etat||coalesce(motif,''),' ') FROM public.garanties_demande WHERE commande_id IN (essai.c('f82'),essai.c('f83'))));

-- ------------------------------------------------------------------
-- 8. Deux personnes de la direction, dont une avec un ecran perime : par carte, un seul geste
-- ------------------------------------------------------------------
DO $perime$
DECLARE a jsonb; b jsonb; e1 bigint; e2 bigint;
BEGIN
  PERFORM essai.ensemble(90, 2); e1 := essai.p('f90',90,1); e2 := essai.p('f90',90,2);
  a := essai.rendre(e1, 2000, 'autre', 'Une part.', true);
  b := essai.rendre(e1, 2000, 'autre', 'La meme.', true);
  PERFORM essai.vrai(a ->> 'refus' IS NULL AND b ->> 'id' = a ->> 'id' AND b #>> '{remboursement,remboursementId}' = a #>> '{remboursement,remboursementId}', '8 : avant l''envoi, la meme somme rend le meme geste : '||b::text);
  PERFORM essai.creer_re(essai.c('f90'), 90, 1, 're_90', true); PERFORM essai.avis('neuf', 're_90');
  b := essai.rendre(e1, 2000, 'autre', 'La meme.', true);
  PERFORM essai.vrai(b ->> 'id' = a ->> 'id' AND b #>> '{remboursement,aEnvoyer}' = 'false', '8 : une fois rendu, la meme somme ne repart pas : '||b::text);
  PERFORM essai.vrai(essai.rendre(e1, 1500, 'autre', 'Autre somme.', true) ->> 'refus' = 'RB013', '8 : une autre somme');
  PERFORM essai.vrai(essai.etat(90,2) = '1:2000:remboursee 2:0:-', '8 : un seul geste : '||essai.etat(90,2));
  PERFORM essai.vrai(essai.rendre(e2, 2000, 'autre', 'L''autre enfant.', true) ->> 'refus' IS NULL, '8 : l''autre enfant n''est pas arrete');
  -- Un second remboursement partiel, voulu, reste possible apres le delai.
  PERFORM essai.vieillir(e1);
  a := essai.rendre(e1, 2000, 'autre', 'Une seconde part.', true);
  PERFORM essai.vrai(a ->> 'refus' IS NULL AND a ->> 'id' <> b ->> 'id' AND a #>> '{remboursement,aEnvoyer}' = 'true', '8 : apres le delai : '||a::text);
  PERFORM essai.creer_re(essai.c('f90'), 90, 1, 're_90b', true); PERFORM essai.avis('neuf', 're_90b');
  PERFORM essai.vrai(essai.net(90,1) = 4000, '8 : deux parts : '||essai.etat(90,2));
  -- La banque refuse : ce geste n'arrete pas le suivant.
  PERFORM essai.refuse('re_90b');
  PERFORM essai.vrai(essai.rendre(e1, 1000, 'autre', 'Une autre part.', true) ->> 'refus' IS NULL, '8 : un geste refuse n''arrete rien');
END $perime$;
-- « Deja fait » : meme somme, meme raison et meme choix de classe. Une autre decision se dit, elle ne se perd pas.
DO $decision$
DECLARE a jsonb; b jsonb; e bigint;
BEGIN
  PERFORM essai.ensemble(91, 4); e := essai.p('f91',91,1);
  a := essai.rendre(e, 2000, 'autre', 'Une part.', true);
  b := essai.rendre(e, 2000, 'academie_arrete', NULL, false);
  PERFORM essai.vrai(b ->> 'refus' = 'RB013' AND b ->> 'detail' = a ->> 'id', '8 : l''academie arrete, l''eleve sort : '||b::text);
  b := essai.rendre(e, NULL, 'retractation');
  PERFORM essai.vrai(b ->> 'refus' = 'RB013', '8 : une retractation sans somme : '||b::text);
  b := essai.rendre(e, 2000, 'autre', 'Une part.', false);
  PERFORM essai.vrai(b ->> 'refus' = 'RB013', '8 : meme raison, l''autre choix de classe : '||b::text);
  PERFORM essai.vrai(essai.rendre(e, 2000, 'academie_arrete', NULL, true) ->> 'refus' = 'RB013', '8 : meme classe, une autre raison');
  PERFORM essai.vrai((SELECT count(*) = 1 FROM public.demandes_remboursement WHERE entry_id = e), '8 : rien d''autre ne s''ecrit');
  PERFORM essai.vrai(essai.rendre(e, 2000, 'autre', 'Une part.', true) ->> 'id' = a ->> 'id', '8 : la meme decision');
  -- Une retractation envoyee deux fois, sans somme puis avec la somme retenue : le meme geste.
  e := essai.p('f91',91,2); a := essai.rendre(e, NULL, 'retractation');
  PERFORM essai.vrai(a ->> 'refus' IS NULL AND essai.rendre(e, NULL, 'retractation') ->> 'id' = a ->> 'id'
    AND essai.rendre(e, essai.payes(91,2), 'retractation', NULL, false) ->> 'id' = a ->> 'id'
    AND essai.rendre(e, essai.payes(91,2), 'autre', 'x', false) ->> 'refus' = 'RB013', '8 : la meme retractation : '||a::text);
  -- La somme conseillee n'est pas celle qui a ete rendue : une somme absente n'est pas « deja fait ».
  e := essai.p('f91',91,3); a := essai.rendre(e, 1000, 'autre', 'Une part.', true);
  PERFORM essai.vrai(a ->> 'refus' IS NULL AND essai.rendre(e, NULL, 'autre', 'x', true) ->> 'refus' = 'RB013', '8 : une somme absente se compare a la somme conseillee : '||a::text);
END $decision$;
ROLLBACK;
