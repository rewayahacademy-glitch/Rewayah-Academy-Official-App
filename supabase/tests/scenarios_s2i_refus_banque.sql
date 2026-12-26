-- PAIEMENT S2i (26/12/2026), migration 20261226398995 : la banque refuse un remboursement ; la demande refusee le reste, la part
-- offerte compte une fois, la famille l'apprend une fois. Foyers fictifs, transaction annulee.
--   1. note, refuse, note de nouveau ;   2. refuse, puis rendu chez Stripe sans nouvelle note ;   3. deux parts, une refusee ;
--   4. un remboursement de Stripe seul, refuse ;   5. deux enfants ;   6. droits.
-- Les deux avis en meme temps : supabase/tests/concurrence_refus_banque.sh.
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


CREATE FUNCTION pg_temp.vues(p int) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(string_agg((e #>> '{montant,mineur}')||' '||(e ->> 'etat')||CASE WHEN ((e ->> 'echecLe') IS NOT NULL) = (e ->> 'etat' = 'echec')
           AND ((e ->> 'rembourseLe') IS NOT NULL) = (e ->> 'etat' = 'remboursee') THEN '' ELSE ' DATE FAUSSE' END, ', ' ORDER BY o), 'rien')
    FROM jsonb_array_elements(pg_temp.famille(p, 'SELECT public.mes_demandes_remboursement()')) WITH ORDINALITY x(e, o) $$;
CREATE FUNCTION pg_temp.refus_dits(p int) RETURNS text LANGUAGE sql AS $$
  SELECT count(*)||coalesce(' : '||string_agg(params ->> 'montant_mineur', ',' ORDER BY id), '') FROM public.notifications
   WHERE evenement = 'remboursement_demande' AND params ->> 'etat' = 'echec' AND destinataire = essai.titulaire(p) $$;
CREATE FUNCTION pg_temp.offert(p int) RETURNS bigint LANGUAGE sql AS $$
  SELECT coalesce(sum(w.amount_minor), 0)::bigint FROM public.demandes_remboursement d JOIN public.wallet_entries w
      ON w.reference_type = 'adjustment' AND w.reference_id = d.id WHERE d.household_id = essai.foyer(p) $$;

-- 1. Note, refuse, note de nouveau, l'eleve garde sa classe : un seul « rembourse », une seule part offerte
SELECT pg_temp.foyer(1, 10000), pg_temp.noter(pg_temp.e(1), 10000, 'autre', true), pg_temp.stripe_rend(1, 're_1', 10000);
SELECT essai.vrai(pg_temp.offert(1) > 0, '1 : une part est offerte');
CREATE TEMP TABLE offre AS SELECT pg_temp.offert(1) AS somme, essai.solde(1) AS compte;
SELECT pg_temp.refuse(1, 're_1');
SELECT pg_temp.dit(pg_temp.vues(1), '10000 echec', '1 : la famille lit le refus'), pg_temp.dit(pg_temp.refus_dits(1), '1 : 10000', '1 : elle est prevenue');
SELECT pg_temp.attendre(1), pg_temp.noter(pg_temp.e(1), 10000, 'autre', true), pg_temp.stripe_rend(1, 're_1b', 10000), pg_temp.avis(1);
SELECT pg_temp.est(1, 10000, 0, '1 : sorti une fois'), pg_temp.dit(pg_temp.vues(1), '10000 remboursee, 10000 echec', '1 : un seul remboursement effectue');
SELECT pg_temp.dit(pg_temp.offert(1)::text, somme::text, '1 : la part offerte compte une fois'), pg_temp.dit(essai.solde(1)::text, compte::text, '1 : le compte') FROM offre;
SELECT pg_temp.refuse(1, 're_1b');
SELECT pg_temp.dit(pg_temp.vues(1), '10000 echec, 10000 echec', '1 : refuse encore'), pg_temp.dit(pg_temp.refus_dits(1), '2 : 10000,10000', '1 : un avis par refus');
SELECT pg_temp.est(1, 0, 10000, '1 : tout est revenu'), pg_temp.dit(pg_temp.offert(1)::text, '0', '1 : plus rien d''offert');

-- 2. Refuse, puis rendu dans le tableau de bord de Stripe sans nouvelle note : la meme demande est rendue
SELECT pg_temp.foyer(2, 10000), pg_temp.noter(pg_temp.e(2), 10000, 'autre', true), pg_temp.stripe_rend(2, 're_2', 10000), pg_temp.refuse(2, 're_2');
SELECT pg_temp.stripe_rend(2, 're_2b', 10000);
SELECT pg_temp.est(2, 10000, 0, '2 : sorti une fois'), pg_temp.dit(pg_temp.vues(2), '10000 remboursee', '2 : rendue');
SELECT pg_temp.dit(pg_temp.offert(2)::text, somme::text, '2 : la part offerte est revenue'), pg_temp.dit(essai.solde(2)::text, compte::text, '2 : le compte') FROM offre;

-- 3. Deux parts notees : la banque refuse la premiere, la seconde reste rendue
SELECT pg_temp.foyer(3, 10000), pg_temp.noter(pg_temp.e(3), 3000), pg_temp.stripe_rend(3, 're_3a', 3000), pg_temp.attendre(3), pg_temp.noter(pg_temp.e(3), 2000), pg_temp.stripe_rend(3, 're_3b', 2000);
SELECT pg_temp.refuse(3, 're_3a');
SELECT pg_temp.est(3, 2000, 8000, '3 : la premiere est revenue'), pg_temp.dit(pg_temp.vues(3), '2000 remboursee, 3000 echec', '3 : chacune dit la verite');
-- Une seule fois chez Stripe pour les deux : refusees ensemble
SELECT pg_temp.foyer(4, 10000), pg_temp.noter(pg_temp.e(4), 3000), pg_temp.attendre(4), pg_temp.noter(pg_temp.e(4), 2000), pg_temp.stripe_rend(4, 're_4', 5000), pg_temp.refuse(4, 're_4');
SELECT pg_temp.dit(pg_temp.vues(4), '2000 echec, 3000 echec', '3 : les deux'), pg_temp.dit(pg_temp.refus_dits(4), '1 : 5000', '3 : un seul avis');

-- 4. Rendu chez Stripe seul, puis une autre part notee : le refus de la premiere ne touche pas la seconde
SELECT pg_temp.foyer(5, 10000), pg_temp.stripe_rend(5, 're_5a', 5000), pg_temp.attendre(5), pg_temp.noter(pg_temp.e(5), 4000), pg_temp.stripe_rend(5, 're_5b', 4000);
SELECT pg_temp.refuse(5, 're_5a');
SELECT pg_temp.est(5, 4000, 6000, '4 : la part notee reste rendue'), pg_temp.dit(pg_temp.vues(5), '4000 remboursee', '4 : la demande aussi'), pg_temp.dit(pg_temp.refus_dits(5), '1 : 5000', '4 : la famille connaissait ce remboursement');
-- Refuse avant d'etre annonce, sans demande : la famille n'en a jamais rien su, elle ne recoit rien
SELECT pg_temp.foyer(6, 10000); INSERT INTO re(n,id,montant) VALUES (6,'re_6',4000);
SELECT pg_temp.refuse(6, 're_6'), pg_temp.avis(6), pg_temp.dit(pg_temp.refus_dits(6), '0', '4 : aucun avis');

-- 5. Deux enfants, un remboursement chez Stripe : un seul avis, la somme entiere, jamais a un enfant
SELECT pg_temp.encaisse(7, 10000, 2);
INSERT INTO e SELECT 7, 1, pg_temp.compter(7, 6000, 1); INSERT INTO e SELECT 7, 2, pg_temp.compter(7, 4000, 2);
SELECT pg_temp.stripe_rend(7, 're_7', 10000), pg_temp.refuse(7, 're_7');
SELECT pg_temp.dit(pg_temp.refus_dits(7), '1 : 10000', '5 : un avis pour le foyer');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'remboursement_demande' AND params ->> 'etat' = 'echec'
  AND destinataire NOT IN (SELECT id FROM public.profiles WHERE role = 'guardian')), '5 : jamais a un enfant');
-- L'autre parent n'apprend le refus que s'il avait lu « rembourse »
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications r WHERE r.evenement = 'remboursement_demande' AND r.params ->> 'etat' = 'echec'
  AND r.destinataire NOT IN (SELECT essai.titulaire(n) FROM generate_series(1,8) n)
  AND NOT EXISTS (SELECT 1 FROM public.notifications o WHERE o.destinataire = r.destinataire AND o.evenement = 'remboursement_effectue')), '5 : l''autre parent');
SELECT pg_temp.foyer(8, 10000), pg_temp.noter(pg_temp.e(8), 4000); INSERT INTO re(n,id,montant) VALUES (8,'re_8',4000);
SELECT pg_temp.refuse(8, 're_8'), pg_temp.avis(8), pg_temp.dit(pg_temp.refus_dits(8), '1 : 4000', '5 : refuse avant « rembourse », la personne qui paie le sait');
SELECT essai.vrai((SELECT count(*) FROM public.notifications WHERE foyer_id = essai.foyer(8) AND params ->> 'etat' = 'echec') = 1, '5 : et elle seule');

-- 6. Droits
SELECT essai.vrai(NOT has_function_privilege(r, f, 'EXECUTE'), '6 : ferme a '||r||' : '||f) FROM unnest(ARRAY['anon','authenticated','service_role']) r,
  unnest(ARRAY['private.remb_verifiee_refusee()','private.remb_verifiee_rendue()','private.remb_prevenir_refus(uuid,text,bigint)']) f;
\o
SELECT 'PAIEMENT S2i : scenarios verts' AS resultat;
ROLLBACK;
