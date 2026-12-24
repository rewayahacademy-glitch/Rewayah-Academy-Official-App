-- PAIEMENT S1c (24/12/2026), migration 20261226390200 : un mois d'avance reste paye tant que de l'argent le couvre.
--   1. trois mois payes ensemble, dont le total ne se divise pas par trois ;
--   2. le mois du et l'avance payes separement, puis le mois du rendu ;   3. la banque refuse, ou contestation gagnee ;
--   4. rendu en partie, prix differents, deux mois d'avance dans un autre paiement.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n) FROM generate_series(1,12) n;
CREATE TEMP TABLE p (n int, quoi text, c uuid, m bigint);
CREATE FUNCTION pg_temp.dans(p_k int) RETURNS date LANGUAGE sql AS $$ SELECT (essai.mois() + make_interval(months => p_k))::date $$;
CREATE FUNCTION pg_temp.payes(p_n int) RETURNS int LANGUAGE sql AS $$
  SELECT coalesce(sum(nb_mois),0)::int FROM public.engagements_prepaiement WHERE profile_id = essai.eleve(p_n) AND annule_le IS NULL $$;
CREATE FUNCTION pg_temp.du(p_n int) RETURNS bigint LANGUAGE sql AS $$ SELECT (private.rch_dette(essai.eleve(p_n))->>'totalMineur')::bigint $$;
CREATE FUNCTION pg_temp.offre(p_n int) RETURNS bigint LANGUAGE sql AS $$ SELECT montant FROM private.rch_options(essai.eleve(p_n)) WHERE nb_mois=1 $$;
CREATE FUNCTION pg_temp.f(p_n int, p_mois date) RETURNS text LANGUAGE sql AS $$
  SELECT total_mineur||' '||statut FROM public.factures_mensuelles WHERE profile_id=essai.eleve(p_n) AND mois=p_mois AND statut<>'annulee' $$;
CREATE FUNCTION pg_temp.commande(p_n int, p_quoi text) RETURNS uuid LANGUAGE sql AS $$ SELECT c FROM p WHERE n=p_n AND quoi=p_quoi $$;
CREATE FUNCTION pg_temp.payer(p_n int, p_quoi text, p_nb int DEFAULT NULL, p_total bigint DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
DECLARE a record; v_cs text := 'cs_v_'||p_n||p_quoi;
BEGIN
  SELECT * INTO a FROM essai.ouvrir(p_n, essai.recap(p_n, essai.choix(p_n,1,p_nb)), v_cs);
  IF p_total IS NOT NULL THEN
    UPDATE public.commandes_recharge_allocations SET montant_mineur = p_total WHERE commande_id = a.c;
    UPDATE public.commandes_recharge SET total_mineur = p_total WHERE id = a.c;
  END IF;
  PERFORM essai.vrai(essai.payer(a.c, v_cs) = 'credite', 'paye, eleve '||p_n);
  INSERT INTO p VALUES (p_n, p_quoi, a.c, (SELECT total_mineur FROM public.commandes_recharge WHERE id = a.c));
END $$;
CREATE FUNCTION pg_temp.rendre(p_n int, p_quoi text, p_montant bigint) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.vrai(essai.rembourser(pg_temp.commande(p_n,p_quoi), p_montant, 'v_'||p_n||p_quoi||p_montant) LIKE 'rembourse%', 'rendu, eleve '||p_n);
END $$;
CREATE FUNCTION pg_temp.banque_refuse(p_n int, p_quoi text, p_montant bigint) RETURNS text LANGUAGE sql AS $$
  SELECT public.remboursement_echec_stripe('evt_ev'||p_n||p_quoi,'refund.failed',environnement,'re_v'||p_n||p_quoi,paiement_prestataire,p_montant,'usd','failed','unknown')
    FROM public.commandes_recharge WHERE id = pg_temp.commande(p_n,p_quoi) $$;

-- 1. Trois mois payes 100,01 $ : un tiers rendu (33,33 $), il reste deux mois ; deux tiers, un ; trois tiers, aucun
UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'paiement.mois_max';
SELECT essai.creer_eleve(1,1,'a_jour','ordinaire');
SELECT pg_temp.payer(1,'a',3,10001);
SELECT essai.vrai(pg_temp.payes(1)=3 AND essai.solde(1)=10001, '1 : trois mois payes');
SELECT pg_temp.rendre(1,'a',3333);
SELECT essai.vrai(pg_temp.payes(1)=2, '1 : un mois rendu, il en reste deux');
SELECT essai.vrai((SELECT mois_debut=pg_temp.dans(3) FROM private.rch_options(essai.eleve(1)) WHERE nb_mois=1), '1 : le troisieme mois est de nouveau propose');
SELECT pg_temp.rendre(1,'a',6666);
SELECT essai.vrai(pg_temp.payes(1)=1, '1 : deux mois rendus, il en reste un');
SELECT pg_temp.rendre(1,'a',9999);
SELECT essai.vrai(pg_temp.payes(1)=0, '1 : trois mois rendus, les 2 centimes d''arrondi ne sont pas un mois');
SELECT essai.vrai(pg_temp.banque_refuse(1,'a',9999) LIKE 'echec_%', '1 : la banque refuse');
SELECT essai.vrai(pg_temp.payes(1)=3 AND (SELECT total_mineur=10001 FROM public.engagements_prepaiement WHERE profile_id=essai.eleve(1)),
  '1 : tout est de nouveau paye, au centime pres');
UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'paiement.mois_max';

-- 2. Le mois du paye, puis l'avance dans un second paiement ; le mois du est rendu
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(2,8) n;
SELECT pg_temp.payer(n,'du'), pg_temp.payer(n,'avance') FROM generate_series(2,6) n;
SELECT essai.vrai(pg_temp.payes(n)=1 AND essai.solde(n)=5500 AND NOT EXISTS (SELECT 1 FROM private.rch_options(essai.eleve(n))), '2 : tout est paye, eleve '||n)
  FROM generate_series(2,6) n;
SELECT pg_temp.rendre(2,'du',(SELECT m FROM p WHERE n=2 AND quoi='du'));
SELECT essai.vrai(pg_temp.du(2)=0 AND pg_temp.offre(2)=5500 AND pg_temp.payes(2)=0 AND essai.solde(2)=0,
  '2 : 55 $ rendus, 55 $ de nouveau a payer tout de suite, sans attendre la facture');
SELECT pg_temp.payer(2,'reprise');
SELECT private.fac_emettre_facture(essai.eleve(2),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(2));
SELECT essai.vrai(pg_temp.f(2,essai.suivant())='5500 financee' AND pg_temp.du(2)=0 AND essai.solde(2)=0, '2 : repaye une fois, rien d''autre n''est du');
-- L'avance rendue a son tour : le mois du redevient a payer, jamais plus que ce qui a ete rendu.
SELECT pg_temp.rendre(3,'du',5500), pg_temp.rendre(3,'avance',5500);
SELECT essai.vrai(pg_temp.du(3)=5500 AND pg_temp.f(3,essai.mois())='5500 a_financer' AND essai.solde(3)=0 AND pg_temp.payes(3)=0, '2 : les deux rendus');

-- 3. L'argent revient : le mois d'avance est de nouveau paye
SELECT pg_temp.rendre(4,'du',5500);
SELECT essai.vrai(pg_temp.payes(4)=0, '3 : rendu');
SELECT essai.vrai(pg_temp.banque_refuse(4,'du',5500) LIKE 'echec_%', '3 : la banque refuse');
SELECT essai.vrai(pg_temp.payes(4)=1 AND essai.solde(4)=5500 AND pg_temp.offre(4) IS NULL AND pg_temp.du(4)=0, '3 : l''avance est de nouveau payee');
SELECT essai.vrai(public.remboursement_evenement_stripe('evt_v5o','charge.dispute.created',environnement,paiement_prestataire,total_mineur,'usd','du_v5','needs_response')='litige_ouvert','3 : contestee')
  FROM public.commandes_recharge WHERE id=pg_temp.commande(5,'du');
SELECT essai.vrai(pg_temp.payes(5)=0 AND pg_temp.offre(5)=5500, '3 : contestation ouverte');
SELECT essai.vrai(public.remboursement_evenement_stripe('evt_v5g','charge.dispute.closed',environnement,paiement_prestataire,total_mineur,'usd','du_v5','won')='litige_gagne','3 : gagnee')
  FROM public.commandes_recharge WHERE id=pg_temp.commande(5,'du');
SELECT essai.vrai(pg_temp.payes(5)=1 AND essai.solde(5)=5500 AND pg_temp.offre(5) IS NULL, '3 : contestation gagnee');

-- 4. Rendu en partie : l'avance reste payee, sa facture demandera la difference
SELECT pg_temp.rendre(6,'du',2000);
SELECT essai.vrai(pg_temp.payes(6)=1 AND pg_temp.offre(6) IS NULL, '4 : en partie, l''avance reste payee');
SELECT private.fac_emettre_facture(essai.eleve(6),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(6));
SELECT essai.vrai(pg_temp.du(6)=2000, '4 : il manque exactement 20 $');
-- Un mois du plus petit que l'avance (27,50 $, premier mois entame) : l'avance reste payee, la facture demande 27,50 $.
SELECT essai.creer_eleve(9,1,'doit','ordinaire');
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET total_mineur=2750 WHERE profile_id=essai.eleve(9) AND statut='a_financer';
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
SELECT pg_temp.payer(9,'du');
SELECT pg_temp.payer(9,'avance');
SELECT essai.vrai((SELECT m FROM p WHERE n=9 AND quoi='du')=2750 AND essai.solde(9)=5500, '4 : 27,50 $ puis 55 $ payes');
SELECT pg_temp.rendre(9,'du',2750);
SELECT essai.vrai(pg_temp.payes(9)=1 AND pg_temp.offre(9) IS NULL AND pg_temp.du(9)=0 AND essai.solde(9)=2750, '4 : rien a payer tout de suite');
SELECT private.fac_emettre_facture(essai.eleve(9),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(9));
SELECT essai.vrai(pg_temp.du(9)=2750 AND pg_temp.offre(9) IS NULL, '4 : la facture suivante demande les 27,50 $');
-- L'avance payee moins cher que le mois du : 55 $ rendus, 25 $ dus et 30 $ d'avance.
SELECT pg_temp.payer(7,'du');
INSERT INTO public.bourses_eleves(profile_id,montant_mineur,devise,mois_debut,mois_fin,motif,accordee_par,nature)
VALUES (essai.eleve(7),3000,'USD',essai.suivant(),pg_temp.dans(6),'essai','a0000000-0000-4000-8000-000000000001','prix_special');
SELECT pg_temp.payer(7,'avance');
SELECT essai.vrai(essai.solde(7)=3000, '4 : avance a 30 $');
SELECT pg_temp.rendre(7,'du',5500);
SELECT essai.vrai(pg_temp.payes(7)=0 AND pg_temp.du(7)=2500 AND pg_temp.f(7,essai.mois())='5500 a_financer', '4 : 25 $ dus tout de suite');
SELECT pg_temp.payer(7,'reste');
SELECT essai.vrai(pg_temp.du(7)=0 AND pg_temp.offre(7)=3000 AND essai.solde(7)=0, '4 : puis 30 $, soit 55 $ en tout');
-- Deux mois d'avance dans un autre paiement : seul le plus lointain redevient payable.
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'paiement.mois_max';
SELECT pg_temp.payer(8,'du',0), pg_temp.payer(8,'avance',2);
SELECT essai.vrai(pg_temp.payes(8)=2 AND essai.solde(8)=11000, '4 : deux mois d''avance');
SELECT pg_temp.rendre(8,'du',5500);
SELECT essai.vrai(pg_temp.payes(8)=1 AND essai.solde(8)=5500
  AND (SELECT mois_debut=pg_temp.dans(2) AND montant=5500 FROM private.rch_options(essai.eleve(8)) WHERE nb_mois=1), '4 : le plus lointain, lui seul');
SELECT essai.vrai(pg_temp.banque_refuse(8,'du',5500) LIKE 'echec_%', '4 : la banque refuse');
SELECT essai.vrai(pg_temp.payes(8)=2 AND essai.solde(8)=11000, '4 : les deux mois sont de nouveau payes');
UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'paiement.mois_max';
\o
SELECT 'S1C AVANCE COUVERTE : scenarios verts' AS resultat;
ROLLBACK;
