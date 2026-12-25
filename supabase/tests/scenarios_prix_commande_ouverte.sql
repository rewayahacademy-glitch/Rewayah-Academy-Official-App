-- Migration 20261226390240 :
--   1. cours individuel : une page de paiement ouverte garde son prix, le nouveau prix part du mois d'apres ;
--   2. un mois d'avance d'un autre paiement ne redevient paye que si l'argent libre le couvre en entier ;
--   3. un refus de la banque reserve la commande, puis le numero du remboursement.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n) FROM generate_series(1,16) n;
SELECT essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(1,9) n;
UPDATE public.groupes SET format='individuel', seuil_max=1 WHERE id IN (SELECT essai.classe(n) FROM generate_series(1,9) n);
-- Le mois est du, pas encore facture (sauf 7 : facture, c'est le mois suivant qui se paie).
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET statut='annulee', financee_le=NULL, annulee_le=now(), motif_annulation='essai'
 WHERE profile_id IN (SELECT essai.eleve(n) FROM generate_series(1,9) n WHERE n<>7);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
CREATE FUNCTION pg_temp.fixer(n int, p bigint) RETURNS date LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated'; v := public.cours_individuel_fixer_prix(essai.classe(n),p); EXECUTE 'RESET ROLE';
  -- Le mois ou le prix lu par la direction devient p.
  RETURN CASE WHEN (v->>'prix_mineur')::bigint = p THEN essai.mois() ELSE (v->>'prix_suivant_le')::date END;
END $$;
-- Ce que la direction lit avant de changer le prix : le mois, et s'il est repousse par une page ouverte.
CREATE FUNCTION pg_temp.lu(n int) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated'; v := public.cours_individuel(essai.classe(n)); EXECUTE 'RESET ROLE';
  RETURN (v->>'effet_le')||' '||(v->>'page_ouverte');
END $$;
CREATE FUNCTION pg_temp.dans(k int) RETURNS date LANGUAGE sql AS $$ SELECT (essai.mois()+make_interval(months=>k))::date $$;
CREATE FUNCTION pg_temp.prix(n int, k int) RETURNS bigint LANGUAGE sql AS $$ SELECT private.ind_prix(essai.classe(n), pg_temp.dans(k)) $$;
CREATE FUNCTION pg_temp.du(n int) RETURNS bigint LANGUAGE sql AS $$ SELECT (private.rch_dette(essai.eleve(n))->>'totalMineur')::bigint $$;
CREATE FUNCTION pg_temp.f(n int, k int) RETURNS text LANGUAGE sql AS $$
  SELECT total_mineur||' '||statut FROM public.factures_mensuelles WHERE profile_id=essai.eleve(n) AND mois=pg_temp.dans(k) AND statut<>'annulee' $$;
CREATE TEMP TABLE c(n int, id uuid);
CREATE FUNCTION pg_temp.ouvrir(p_n int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record;
BEGIN
  SELECT * INTO a FROM essai.ouvrir(p_n, essai.recap(p_n, essai.choix(p_n)), 'cs_o_'||p_n);
  PERFORM essai.vrai(a.dit = 'formulaire ouvert', 'ouverture '||p_n||' : '||a.dit);
  -- Tout l'essai tient dans une transaction : la page est nee « au debut », l'avis de Stripe arrive apres.
  UPDATE public.commandes_recharge SET session_ouverte_le = now() WHERE id = a.c;
  INSERT INTO c VALUES (p_n, a.c);
END $$;
CREATE FUNCTION pg_temp.avis(p_n int, p_type text) RETURNS text LANGUAGE sql AS $$ SELECT essai.evenement(id, p_type, 'cs_o_'||p_n) FROM c WHERE n=p_n $$;

-- 1. La page est ouverte a 79 $, le prix passe a 99 $, les 79 $ arrivent
SELECT essai.vrai(pg_temp.du(1)=7900, '1 : 79 $ dus, pas encore factures');
SELECT essai.vrai(pg_temp.lu(1)=essai.mois()||' false', '1 : sans page, ce mois-ci : '||pg_temp.lu(1));
SELECT pg_temp.ouvrir(1);
SELECT essai.vrai(pg_temp.lu(1)=pg_temp.dans(1)||' true', '1 : page ouverte, le mois prochain et pourquoi : '||pg_temp.lu(1));
SELECT essai.vrai(pg_temp.fixer(1,9900)=pg_temp.dans(1), '1 : la direction lit le mois prochain');
SELECT essai.vrai(pg_temp.avis(1,'checkout.session.completed')='credite', '1 : paye');
SELECT essai.vrai(pg_temp.f(1,0)='7900 financee' AND pg_temp.du(1)=0 AND essai.solde(1)=0, '1 : facture a 79 $, rien d''autre n''est du : '||coalesce(pg_temp.f(1,0),'-'));
SELECT essai.vrai(pg_temp.prix(1,0)=7900 AND pg_temp.prix(1,1)=9900, '1 : la paie lit le meme prix que la facture');
SELECT essai.vrai(essai.offre(1) LIKE '1 mois%= 99.00%', '1 : le mois prochain a 99 $ : '||essai.offre(1));

-- 1 bis. Prix plus bas : la meme regle
SELECT pg_temp.ouvrir(2);
SELECT essai.vrai(pg_temp.fixer(2,6000)=pg_temp.dans(1), '1b : plus bas, le mois prochain aussi');
SELECT pg_temp.avis(2,'checkout.session.completed');
SELECT essai.vrai(pg_temp.f(2,0)='7900 financee' AND pg_temp.du(2)=0 AND essai.solde(2)=0 AND essai.offre(2) LIKE '1 mois%= 60.00%', '1b : 79 $ ce mois, 60 $ ensuite');

-- 1 ter. La page expire sans paiement : ce mois garde son prix ; pose de nouveau, le prix part de ce mois-ci
SELECT pg_temp.ouvrir(3);
SELECT essai.vrai(pg_temp.fixer(3,9900)=pg_temp.dans(1), '1c : page ouverte');
SELECT essai.vrai(pg_temp.avis(3,'checkout.session.expired')='perime' AND pg_temp.lu(3)=essai.mois()||' false', '1c : expiree');
SELECT essai.vrai(pg_temp.du(3)=7900, '1c : expiree, 79 $ dus');
SELECT essai.vrai(pg_temp.fixer(3,9900)=essai.mois(), '1c : pose de nouveau, ce mois-ci');
SELECT essai.vrai(pg_temp.du(3)=9900 AND pg_temp.prix(3,1)=9900, '1c : pose de nouveau, 99 $ des ce mois');

-- 1 quater. Perimee chez nous, Stripe n'a encore rien dit : elle peut etre payee
SELECT pg_temp.ouvrir(4);
UPDATE public.commandes_recharge SET etat='stale', motif='session_expiree' WHERE id=(SELECT id FROM c WHERE n=4);
SELECT essai.vrai(pg_temp.fixer(4,9900)=pg_temp.dans(1), '1d : encore payable, elle garde son prix');
SELECT essai.vrai(pg_temp.avis(4,'checkout.session.completed')='credite', '1d : payee en retard');
SELECT essai.vrai(pg_temp.f(4,0)='7900 financee' AND pg_temp.du(4)=0, '1d : rien d''autre n''est du');

-- L'avis « expiree » d'une page remplacee ne ferme pas la page qui la remplace.
SELECT essai.creer_eleve(16,1,'a_jour','ordinaire');
UPDATE public.groupes SET format='individuel', seuil_max=1 WHERE id=essai.classe(16);
SELECT pg_temp.ouvrir(16);
SELECT pg_temp.avis(16,'checkout.session.expired');
SELECT public.recharge_remplacer_session(id, essai.titulaire(16), 'cs_o_16', 'cs_o_16b', 'https://checkout.stripe.com/c/16b', 'live') FROM c WHERE n=16;
UPDATE public.commandes_recharge SET etat='stale', motif='session_expiree' WHERE id=(SELECT id FROM c WHERE n=16);
SELECT essai.vrai(pg_temp.fixer(16,9900)=pg_temp.dans(2), '1d : la page de remplacement garde son prix');

-- 1 quinquies. Une commande sans page de paiement n'est pas ouverte ; sa page ne s'ouvre plus a l'ancien prix
INSERT INTO c SELECT 5, essai.commande(5, essai.recap(5, essai.choix(5)));
SELECT essai.vrai(pg_temp.fixer(5,9900)=essai.mois(), '1e : pas de page, le prix part ce mois-ci');
DO $$ BEGIN
  BEGIN PERFORM essai.attacher(5, (SELECT id FROM c WHERE n=5), 'cs_o_5');
  EXCEPTION WHEN SQLSTATE '22023' THEN EXECUTE 'RESET ROLE'; RETURN; END;
  RAISE EXCEPTION 'ROUGE : 1e : la page s''ouvre a l''ancien prix';
END $$;

-- 1 sexies. Refusee par la banque : plus ouverte
SELECT pg_temp.ouvrir(6);
SELECT pg_temp.avis(6,'checkout.session.async_payment_failed');
SELECT essai.vrai(pg_temp.fixer(6,9900)=essai.mois(), '1f : paiement refuse, le prix part ce mois-ci');

-- 1 septies. La page porte le mois prochain : le prix part du mois d'apres
SELECT pg_temp.ouvrir(7);
SELECT essai.vrai(pg_temp.fixer(7,9900)=pg_temp.dans(2), '1g : apres le mois qu''elle porte');
SELECT pg_temp.avis(7,'checkout.session.completed');
SELECT private.fac_emettre_facture(essai.eleve(7),pg_temp.dans(1),NULL), private.fac_financer_profil(essai.eleve(7));
SELECT essai.vrai(pg_temp.f(7,1)='7900 financee' AND pg_temp.prix(7,1)=7900 AND pg_temp.prix(7,2)=9900, '1g : facture et paie a 79 $');

-- 1 octies. La page d'une autre famille, ou d'un eleve parti de la classe, ne retient rien
SELECT pg_temp.ouvrir(8);
SELECT essai.vrai(pg_temp.fixer(9,9900)=essai.mois(), '1h : la page d''un autre foyer ne compte pas');
UPDATE public.groupe_membres SET left_at=now(), left_by='a0000000-0000-4000-8000-000000000001', left_reason='essai' WHERE student_id=essai.eleve(8);
SELECT essai.vrai(private.ind_effet(essai.classe(8))=essai.mois(), '1h : eleve parti');
-- La page et le prix se reservent la classe, dans le meme ordre.
SELECT essai.vrai((SELECT prosrc FROM pg_proc WHERE oid=f::regprocedure) ~ 'private.rch_reserver_classes\(p_commande\)(.|\n)*rch_commande_payable', '1i : '||f)
  FROM unnest(ARRAY['public.recharge_attacher_session(uuid,uuid,text,text,text)','public.recharge_remplacer_session(uuid,uuid,text,text,text,text)']) f;

-- 2. Un centime libre ne remet pas « payee » l'avance d'un autre paiement
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(10,15) n;
CREATE TEMP TABLE p (n int, quoi text, c uuid);
CREATE FUNCTION pg_temp.payer(p_n int, p_quoi text, p_nb int DEFAULT NULL, p_total bigint DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record; v_cs text := 'cs_p_'||p_n||p_quoi;
BEGIN
  SELECT * INTO a FROM essai.ouvrir(p_n, essai.recap(p_n, essai.choix(p_n,1,p_nb)), v_cs);
  UPDATE public.commandes_recharge_allocations SET montant_mineur = coalesce(p_total, montant_mineur) WHERE commande_id = a.c;
  UPDATE public.commandes_recharge SET total_mineur = coalesce(p_total, total_mineur) WHERE id = a.c;
  PERFORM essai.vrai(essai.payer(a.c, v_cs) = 'credite', 'paye, eleve '||p_n);
  INSERT INTO p VALUES (p_n, p_quoi, a.c);
END $$;
CREATE FUNCTION pg_temp.refuse(p_n int, p_quoi text, p_montant bigint, p_k text DEFAULT '') RETURNS text LANGUAGE sql AS $$
  SELECT public.remboursement_echec_stripe('evt_e'||p_k||p_n||p_quoi,'refund.failed',environnement,'re_'||p_k||p_n||p_quoi,paiement_prestataire,p_montant,'usd','failed','unknown')
    FROM public.commandes_recharge WHERE id = (SELECT c FROM p WHERE n=p_n AND quoi=p_quoi) $$;
CREATE FUNCTION pg_temp.payes(p_n int) RETURNS int LANGUAGE sql AS $$
  SELECT coalesce(sum(nb_mois),0)::int FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(p_n) AND annule_le IS NULL $$;
CREATE FUNCTION pg_temp.offre(p_n int) RETURNS bigint LANGUAGE sql AS $$ SELECT montant FROM private.rch_options(essai.eleve(p_n)) WHERE nb_mois=1 $$;
SELECT pg_temp.payer(n,'du'), pg_temp.payer(n,'avance') FROM generate_series(10,12) n;
SELECT essai.rembourser((SELECT c FROM p WHERE n=x AND quoi='du'), 5500, 'p_'||x) FROM generate_series(10,12) x;
SELECT essai.vrai(pg_temp.payes(n)=0 AND pg_temp.offre(n)=5500, '2 : 55 $ rendus, l''avance est de nouveau proposee, '||n) FROM generate_series(10,12) n;
SELECT pg_temp.refuse(10,'du',1), pg_temp.refuse(11,'du',5499), pg_temp.refuse(12,'du',5500);
SELECT essai.vrai(pg_temp.payes(10)=0 AND essai.solde(10)=1 AND pg_temp.offre(10)=5499, '2 : un centime revenu, 54,99 $ proposes');
SELECT essai.vrai(pg_temp.payes(11)=0 AND essai.solde(11)=5499, '2 : a un centime pres, pas payee');
SELECT essai.vrai(pg_temp.payes(12)=1 AND essai.solde(12)=5500 AND pg_temp.offre(12) IS NULL, '2 : tout est revenu, elle est payee');
SELECT essai.vrai(pg_temp.refuse(11,'du',1,'b') LIKE 'echec_%', '2 : le centime manquant revient');
SELECT essai.vrai(pg_temp.payes(11)=1 AND essai.solde(11)=5500, '2 : elle est de nouveau payee');
-- Deux mois d'avance : l'argent n'en couvre qu'un, un seul revient.
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'paiement.mois_max';
SELECT pg_temp.payer(n,'du',0) FROM generate_series(13,15) n;
SELECT pg_temp.payer(13,'avance',2), pg_temp.payer(14,'avance',2,11001), pg_temp.payer(15,'avance',2);
SELECT essai.vrai(pg_temp.payes(n)=2, '2 : deux mois d''avance, '||n) FROM generate_series(13,15) n;
SELECT essai.rembourser((SELECT c FROM p WHERE n=13 AND quoi='du'), 5500, 'p_13');
SELECT essai.vrai(pg_temp.payes(13)=1, '2 : 55 $ rendus, un mois sur deux');
SELECT pg_temp.refuse(13,'du',5499);
SELECT essai.vrai(pg_temp.payes(13)=1, '2 : a un centime pres, le second mois reste propose');
SELECT pg_temp.refuse(13,'du',1,'b');
SELECT essai.vrai(pg_temp.payes(13)=2, '2 : tout est revenu, les deux mois sont payes');
-- 110,01 $ pour deux mois : le centime d'arrondi compte dans le second.
UPDATE public.engagements_prepaiement SET annule_le = now() WHERE profile_id = essai.eleve(14);
SELECT essai.rembourser((SELECT c FROM p WHERE n=14 AND quoi='du'), 1, 'p_14');
SELECT essai.vrai(essai.solde(14)=11000 AND pg_temp.payes(14)=1, '2 : 110 $ libres pour 110,01 $, un seul mois');
-- Un mois d'avance deja facture et regle ne se couvre pas une seconde fois.
SELECT private.fac_emettre_facture(essai.eleve(15),pg_temp.dans(1),NULL), private.fac_financer_profil(essai.eleve(15));
UPDATE public.engagements_prepaiement SET annule_le = now() WHERE profile_id = essai.eleve(15);
SELECT private.rch_accorder_mois_rendus((SELECT c FROM p WHERE n=15 AND quoi='du'));
SELECT essai.vrai(pg_temp.payes(15)=2 AND essai.solde(15)=5500, '2 : le mois facture ne compte plus, l''autre est couvert');
UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'paiement.mois_max';

-- 3. Le refus de la banque reserve la commande, puis le numero du remboursement, comme les autres avis
SELECT essai.vrai((SELECT strpos(prosrc,'p_paiement IS NOT NULL FOR UPDATE') BETWEEN 1 AND strpos(prosrc,'remboursement_echec:') FROM pg_proc
  WHERE oid='public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)'::regprocedure), '3 : la commande, puis le numero');
\o
SELECT 'PRIX D''UNE COMMANDE OUVERTE : scenarios verts' AS resultat;
ROLLBACK;
