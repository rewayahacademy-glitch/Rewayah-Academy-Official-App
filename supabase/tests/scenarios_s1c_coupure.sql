-- PAIEMENT S1c (24/12/2026), migration 20261226390200 : ne pas couper a tort.
--   1. rendre un mois ne rouvre ni ne coupe un autre mois ; un mois commence et rendu coupe (01/11/2026) ;
--   2. la facture rouverte prend le prix en vigueur ;   3. un petit reste : ni relance, ni coupure ;
--   4. avis de la banque en retard ;   5. acces coupes avant ce lot.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n) FROM generate_series(1,20) n;
CREATE FUNCTION pg_temp.f(n int, m date) RETURNS text LANGUAGE sql AS $$
  SELECT total_mineur||' '||statut FROM public.factures_mensuelles WHERE profile_id=essai.eleve(n) AND mois=m AND statut<>'annulee' $$;
CREATE FUNCTION pg_temp.coupe(n int) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement WHERE profile_id=essai.eleve(n) AND retabli_le IS NULL) $$;
CREATE FUNCTION pg_temp.total(c uuid) RETURNS bigint LANGUAGE sql AS $$ SELECT total_mineur FROM public.commandes_recharge WHERE id=c $$;
CREATE FUNCTION pg_temp.accorder(n int, p_nature text, p_pm int, p_montant bigint) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.bourses_eleves(profile_id,pour_mille,montant_mineur,devise,mois_debut,mois_fin,motif,accordee_par,nature)
  VALUES (essai.eleve(n),p_pm,p_montant,CASE WHEN p_montant IS NOT NULL THEN 'USD' END,essai.mois(),essai.suivant(),'essai','a0000000-0000-4000-8000-000000000001',p_nature) $$;
-- L'eleve n paie le mois en cours sur facture, puis le mois suivant d'avance ; la facture du mois suivant est emise.
CREATE TEMP TABLE p(n int, c1 uuid, c2 uuid);
CREATE FUNCTION pg_temp.deux_mois(n int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE c1 uuid; c2 uuid;
BEGIN
  c1 := essai.regler(n,'cs_c_'||n||'_1'); c2 := essai.regler(n,'cs_c_'||n||'_2');
  PERFORM private.fac_emettre_facture(essai.eleve(n),essai.suivant(),NULL); PERFORM private.fac_financer_profil(essai.eleve(n));
  INSERT INTO p VALUES (n,c1,c2);
END $$;

-- 1. Deux mois payes ; on en rend un
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(1,6) n;
SELECT pg_temp.deux_mois(n) FROM generate_series(1,6) n;
SELECT essai.vrai(pg_temp.f(n,essai.mois()) LIKE '% financee' AND pg_temp.f(n,essai.suivant())='5500 financee', '1 : fixture') FROM generate_series(1,6) n;
SELECT essai.vrai(essai.rembourser(c2,pg_temp.total(c2),'c1')='rembourse', '1 : le mois a venir est rendu') FROM p WHERE n=1;
SELECT essai.vrai(pg_temp.f(1,essai.mois()) LIKE '% financee' AND pg_temp.f(1,essai.suivant())='5500 a_financer' AND NOT pg_temp.coupe(1),
  '1 : le mois en cours reste paye, les cours continuent');
SELECT essai.vrai(essai.rembourser(c1,pg_temp.total(c1),'c2')='rembourse', '1 : le mois en cours est rendu') FROM p WHERE n=2;
SELECT essai.vrai(pg_temp.f(2,essai.mois()) LIKE '% a_financer' AND pg_temp.f(2,essai.suivant())='5500 financee' AND pg_temp.coupe(2),
  '1 : c''est ce mois-la qui se rouvre et se coupe, le mois suivant reste paye');
SELECT essai.vrai(essai.rembourser(c1,pg_temp.total(c1),'c3a')='rembourse' AND essai.rembourser(c2,pg_temp.total(c2),'c3b')='rembourse', '1 : les deux') FROM p WHERE n=3;
SELECT essai.vrai(pg_temp.f(3,essai.mois()) LIKE '% a_financer' AND pg_temp.f(3,essai.suivant())='5500 a_financer' AND pg_temp.coupe(3) AND essai.solde(3)=0,
  '1 : les deux mois rendus sont a payer');
-- Rendu, repaye, puis l'autre mois rendu : le mois repaye ne bouge pas.
SELECT essai.vrai(essai.rembourser(c1,pg_temp.total(c1),'c4a')='rembourse', '1 : rendu') FROM p WHERE n=4;
SELECT essai.regler(4,'cs_c_4_3');
SELECT essai.vrai(NOT pg_temp.coupe(4) AND pg_temp.f(4,essai.mois()) LIKE '% financee', '1 : repaye, l''acces revient');
SELECT essai.vrai(essai.rembourser(c2,pg_temp.total(c2),'c4b')='rembourse', '1 : l''autre rendu') FROM p WHERE n=4;
SELECT essai.vrai(pg_temp.f(4,essai.mois()) LIKE '% financee' AND pg_temp.f(4,essai.suivant())='5500 a_financer' AND NOT pg_temp.coupe(4), '1 : le mois repaye ne bouge pas');

-- 2. Le prix en vigueur
SELECT pg_temp.accorder(5,'acces_offert',1000,NULL), pg_temp.accorder(6,'prix_special',NULL,1000);
SELECT essai.vrai(essai.rembourser(c1,pg_temp.total(c1),'c5')='rembourse', '2 : rendu apres l''accord') FROM p WHERE n IN (5);
SELECT essai.vrai(essai.rembourser(c1,pg_temp.total(c1),'c6')='rembourse', '2 : rendu apres l''accord') FROM p WHERE n IN (6);
SELECT essai.vrai(pg_temp.f(5,essai.mois())='0 financee' AND NOT pg_temp.coupe(5) AND (private.rch_dette(essai.eleve(5))->>'totalMineur')::bigint=0,
  '2 : exonere, rien n''est redemande ni coupe');
SELECT essai.vrai(pg_temp.f(6,essai.mois())='1000 a_financer' AND private.fac_reste_a_payer(essai.eleve(6))=1000, '2 : prix special, 10 $ demandes');

-- 3. Un petit reste : jour apres jour, ni avis ni coupure ; au-dela, les regles d'avant
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(7,8) n;
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id, confirme_par_prestataire_le)
SELECT (private.fac_portefeuille(essai.foyer(n),'USD')).id, private.fac_reste_a_payer(essai.eleve(n))-r, 'USD', 'credit', gen_random_uuid(), essai.eleve(n), now()
  FROM (VALUES (7,49),(8,50)) x(n,r);
SELECT private.fac_traiter_relances((essai.mois()+j)::date) FROM generate_series(0,27) j;
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.relances_paiement WHERE profile_id=essai.eleve(7)) AND NOT pg_temp.coupe(7), '3 : 0,49 $ : ni avis ni coupure');
SELECT essai.vrai(EXISTS (SELECT 1 FROM public.relances_paiement WHERE profile_id=essai.eleve(8) AND action='relance') AND pg_temp.coupe(8), '3 : 0,50 $ : avis puis coupure, comme avant');

-- Avis envoye pour un vrai reste, puis un versement laisse 0,49 $ : la passe de nuit ne coupe pas.
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(13,14) n;
CREATE FUNCTION pg_temp.laisser(n int, r bigint, p_type text DEFAULT 'credit') RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id, confirme_par_prestataire_le)
  SELECT (private.fac_portefeuille(essai.foyer(n),'USD')).id, private.fac_reste_a_payer(essai.eleve(n))-r, 'USD', p_type, gen_random_uuid(), essai.eleve(n),
         CASE WHEN p_type='credit' THEN now() END $$;
CREATE FUNCTION pg_temp.ecrit(n int, p_action text) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM public.relances_paiement WHERE profile_id=essai.eleve(n) AND action=p_action) $$;
SELECT private.fac_traiter_relances(essai.mois());
SELECT essai.vrai(pg_temp.ecrit(n,'relance') AND NOT pg_temp.coupe(n), '3 : avis envoye, eleve '||n) FROM generate_series(13,14) n;
SELECT pg_temp.laisser(13,49), pg_temp.laisser(14,50);
SELECT private.fac_traiter_relances((essai.mois()+j)::date) FROM generate_series(1,27) j;
SELECT essai.vrai(NOT pg_temp.ecrit(13,'suspension') AND NOT pg_temp.coupe(13), '3 : avis, puis 0,49 $ : jamais coupe');
SELECT essai.vrai(pg_temp.ecrit(14,'suspension') AND pg_temp.coupe(14), '3 : avis, puis 0,50 $ : coupe');
-- Le rappel avant l'echeance : sept jours avant le mois suivant.
SELECT essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(15,16) n;
SELECT private.fac_emettre_facture(essai.eleve(n),essai.suivant(),NULL) FROM generate_series(15,16) n;
SELECT pg_temp.laisser(15,49), pg_temp.laisser(16,50);
SELECT private.fac_traiter_relances(essai.suivant()-7);
SELECT essai.vrai(NOT pg_temp.ecrit(15,'relance') AND pg_temp.ecrit(16,'relance'), '3 : rappel avant l''echeance, a 0,50 $ seulement');
-- La direction demande le paiement a un eleve qui n'a encore rien paye.
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(17,18) n;
SELECT pg_temp.laisser(17,49,'adjustment'), pg_temp.laisser(18,50,'adjustment');
CREATE FUNCTION pg_temp.demander(n int) RETURNS int LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated'; v := public.demander_paiement_maintenant(essai.eleve(n)); EXECUTE 'RESET ROLE';
  RETURN (v->>'avertis')::int;
END $$;
SELECT essai.vrai(pg_temp.demander(17)=0, '3 : demande de la direction, 0,49 $ : aucun avis');
SELECT essai.vrai(NOT pg_temp.ecrit(17,'relance'), '3 : rien d''ecrit');
SELECT essai.vrai(pg_temp.demander(18)>0, '3 : demande de la direction, 0,50 $ : avis');
-- L'entree dans une classe, premier paiement avant les cours : un premier mois a 0,42 $ n'envoie pas d'avis.
SELECT essai.creer_eleve(n,1,'demande','ordinaire') FROM generate_series(19,20) n;
INSERT INTO public.bourses_eleves(profile_id,montant_mineur,devise,mois_debut,mois_fin,motif,accordee_par,nature)
SELECT essai.eleve(n),r,'USD',essai.mois(),essai.suivant(),'essai','a0000000-0000-4000-8000-000000000001','prix_special' FROM (VALUES (19,42),(20,50)) x(n,r);
UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'paiement.premier_avant_cours';
INSERT INTO public.groupe_membres(groupe_id,student_id,joined_at) SELECT essai.classe(n-2),essai.eleve(n),essai.mois()-interval '20 days' FROM generate_series(19,20) n;
UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'paiement.premier_avant_cours';
SELECT essai.vrai(pg_temp.f(19,essai.mois())='42 a_financer' AND pg_temp.f(20,essai.mois())='50 a_financer', '3 : entree, fixture');
SELECT essai.vrai(NOT pg_temp.ecrit(19,'relance') AND pg_temp.ecrit(20,'relance'), '3 : entree : aucun avis pour 0,42 $');

-- 4. La banque refuse le remboursement, ou la contestation est gagnee, apres la coupure : l'acces revient seul
CREATE FUNCTION pg_temp.banque_refuse(c uuid, p_re text) RETURNS text LANGUAGE sql AS $$
  SELECT public.remboursement_echec_stripe('evt_'||p_re,'refund.failed',environnement,p_re,paiement_prestataire,total_mineur,'usd','failed','unknown')
    FROM public.commandes_recharge WHERE id=c $$;
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(9,12) n;
SELECT pg_temp.deux_mois(n) FROM generate_series(9,11) n;
SELECT essai.vrai(essai.rembourser(c1,pg_temp.total(c1),'d9')='rembourse','4 : rendu') FROM p WHERE n=9;
SELECT essai.vrai(pg_temp.coupe(9), '4 : mois en cours rendu, coupe');
SELECT essai.vrai(pg_temp.banque_refuse(c1,'re_d9')='echec_repris','4 : la banque refuse') FROM p WHERE n=9;
SELECT essai.vrai(NOT pg_temp.coupe(9) AND pg_temp.f(9,essai.mois()) LIKE '% financee', '4 : l''acces revient, le mois est de nouveau regle');
SELECT essai.vrai(essai.rembourser(c2,pg_temp.total(c2),'d9b')='rembourse','4 : l''autre mois rendu ensuite') FROM p WHERE n=9;
SELECT essai.vrai(pg_temp.f(9,essai.mois()) LIKE '% financee' AND pg_temp.f(9,essai.suivant())='5500 a_financer' AND NOT pg_temp.coupe(9),
  '4 : le mois dont le remboursement a echoue ne compte plus comme rendu');
SELECT essai.vrai(public.remboursement_evenement_stripe('evt_d10o','charge.dispute.created',environnement,paiement_prestataire,total_mineur,'usd','du_d10','needs_response')='litige_ouvert','4 : contestee')
  FROM p JOIN public.commandes_recharge k ON k.id=p.c1 WHERE n=10;
SELECT essai.vrai(pg_temp.coupe(10), '4 : contestation du mois en cours, coupe');
SELECT essai.vrai(public.remboursement_evenement_stripe('evt_d10g','charge.dispute.closed',environnement,paiement_prestataire,total_mineur,'usd','du_d10','won')='litige_gagne','4 : gagnee')
  FROM p JOIN public.commandes_recharge k ON k.id=p.c1 WHERE n=10;
SELECT essai.vrai(NOT pg_temp.coupe(10), '4 : contestation gagnee, l''acces revient');

-- 5. Coupe avant ce lot pour un mois a venir (11), ou pour un reste de 0,49 $ (12) : la passe de nuit rend l'acces
SELECT essai.vrai(essai.rembourser(c2,pg_temp.total(c2),'d11')='rembourse','5 : rendu') FROM p WHERE n=11;
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id, confirme_par_prestataire_le)
SELECT (private.fac_portefeuille(essai.foyer(12),'USD')).id, private.fac_reste_a_payer(essai.eleve(12))-49, 'USD', 'credit', gen_random_uuid(), essai.eleve(12), now();
INSERT INTO public.acces_suspensions_paiement(profile_id,facture_id,jour)
SELECT profile_id, id, essai.mois() FROM public.factures_mensuelles WHERE statut='a_financer' AND profile_id IN (essai.eleve(11),essai.eleve(12));
SELECT essai.vrai(pg_temp.coupe(11) AND pg_temp.coupe(12) AND pg_temp.coupe(3), '5 : fixture');
SELECT private.fac_traiter_relances((essai.mois()+1)::date);
SELECT essai.vrai(NOT pg_temp.coupe(11) AND NOT pg_temp.coupe(12), '5 : rendus');
SELECT essai.vrai(pg_temp.coupe(3), '5 : un mois commence et vraiment du reste coupe');
SELECT essai.vrai((private.rch_dette(essai.eleve(11))->>'totalMineur')::bigint=5500, '5 : le mois a venir reste a payer');
\o
SELECT 'S1C COUPURE : scenarios verts' AS resultat;
ROLLBACK;
