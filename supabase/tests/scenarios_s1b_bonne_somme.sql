-- PAIEMENT S1b (24/12/2026), migration 20261226390100 : la somme annoncee est la somme due et la somme debitee.
--   1. le solde se deduit du mois propose ;   4. un retour est une premiere entree, un transfert ne change rien ;
--   2. un petit reste s'ajoute au mois suivant ;   5. Finances et Paiement disent la meme somme ;
--   3. l'offre d'un mois est sa facture, a tous les prix ;   6. avis en retard, solde qui bouge, formulaire d'avant.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n) FROM generate_series(1,30) n;
CREATE FUNCTION pg_temp.crediter(n int, p bigint) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id, confirme_par_prestataire_le)
  SELECT (private.fac_portefeuille(essai.foyer(n),'USD')).id, p, 'USD', 'credit', gen_random_uuid(), essai.eleve(n), now() $$;
CREATE FUNCTION pg_temp.offre(n int, p_nb int) RETURNS bigint LANGUAGE sql AS $$
  SELECT montant FROM private.rch_options(essai.eleve(n)) WHERE nb_mois = p_nb $$;
CREATE FUNCTION pg_temp.du(n int) RETURNS bigint LANGUAGE sql AS $$ SELECT (private.rch_dette(essai.eleve(n))->>'totalMineur')::bigint $$;
CREATE FUNCTION pg_temp.manque(n int) RETURNS bigint LANGUAGE sql AS $$
  SELECT coalesce((private.bf1_finance_profil(essai.eleve(n))->'manque'->>'mineur')::bigint,0) $$;
CREATE FUNCTION pg_temp.facture(n int, m date) RETURNS text LANGUAGE sql AS $$
  SELECT total_mineur||' '||statut FROM public.factures_mensuelles WHERE profile_id=essai.eleve(n) AND mois=m AND statut<>'annulee' $$;

-- 1. L'argent deja verse se deduit, le mois se note a son prix entier
SELECT essai.creer_eleve(n,1,'a_jour',p) FROM (VALUES (1,'ordinaire'),(2,'special_500'),(3,'ordinaire')) x(n,p);
SELECT essai.creer_eleve(4,1,'demande','ordinaire');
SELECT pg_temp.crediter(1,1000), pg_temp.crediter(2,100), pg_temp.crediter(4,1000);
SELECT essai.vrai(pg_temp.offre(1,1)=4500, '1 : 55 $ moins 10 $ deja verses');
SELECT essai.vrai(pg_temp.offre(2,1)=400, '1 : 5 $ moins 1 $ deja verse');
SELECT essai.vrai(pg_temp.offre(3,1)=5500, '1 : sans solde, 55 $ comme avant');
SELECT essai.vrai(pg_temp.offre(4,1)=4500, '1 : le premier mois d''une demande, solde deduit');
SELECT essai.vrai((SELECT sum((l->'montant'->>'mineur')::bigint) = o.avance AND o.avance = o.montant
                     FROM jsonb_array_elements(o.avance_detail->'lignes') l), '1 : les lignes font la somme, eleve '||n)
  FROM generate_series(1,4) n, private.rch_options(essai.eleve(n)) o;
SELECT essai.regler(n,'cs_b1_'||n) FROM generate_series(1,3) n;
SELECT essai.vrai(essai.offre(n)='rien a payer' AND essai.solde(n)=p
     AND (SELECT total_mineur FROM public.engagements_prepaiement WHERE profile_id=essai.eleve(n))=p, '1 : note au prix entier, eleve '||n)
  FROM (VALUES (1,5500),(2,500),(3,5500)) x(n,p);
SELECT private.fac_emettre_facture(essai.eleve(n),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(n)) FROM generate_series(1,3) n;
SELECT essai.vrai(pg_temp.facture(n,essai.suivant())=p||' financee' AND essai.solde(n)=0 AND pg_temp.du(n)=0,
  '1 : la facture prend le mois entier, le solde redescend a zero, eleve '||n) FROM (VALUES (1,5500),(2,500),(3,5500)) x(n,p);

-- 2. Un reste qu'une carte refuse
SELECT essai.creer_eleve(5,1,'a_jour','ordinaire'), essai.creer_eleve(6,1,'doit','ordinaire'), essai.creer_eleve(7,1,'doit','ordinaire');
SELECT pg_temp.crediter(5,5470);
SELECT essai.vrai(essai.offre(5)='rien a payer', '2 : 0,30 $ ne se propose pas');
SELECT private.fac_emettre_facture(essai.eleve(5),essai.suivant(),NULL);
SELECT essai.vrai(essai.offre(5)='rien a payer' AND pg_temp.manque(5)=0,
  '2 : le mois a venir facture a 0,30 $ pres : ni seul, ni avec le mois d''apres');
CREATE TEMP TABLE d AS SELECT split_part(pg_temp.facture(6,essai.mois()),' ',1)::bigint AS du;
SELECT essai.vrai(d.du > 100, '2 : fixture') FROM d;
SELECT pg_temp.crediter(6,d.du-30), pg_temp.crediter(7,d.du-50) FROM d;
SELECT essai.vrai(pg_temp.offre(6,0) IS NULL AND pg_temp.offre(6,1)=5530 AND pg_temp.manque(6)=0, '2 : 0,30 $ s''ajoute au mois suivant');
SELECT essai.vrai(pg_temp.offre(7,0)=50 AND pg_temp.offre(7,1) IS NULL AND pg_temp.manque(7)=50, '2 : 0,50 $ se paie seul');
SELECT essai.regler(6,'cs_b2_6');
SELECT private.fac_emettre_facture(essai.eleve(6),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(6));
SELECT essai.vrai(pg_temp.facture(6,essai.mois()) LIKE '% financee' AND pg_temp.facture(6,essai.suivant())='5500 financee' AND essai.solde(6)=0,
  '2 : les deux mois sont regles, rien ne reste');

-- 3. L'offre d'un mois est sa facture
SELECT essai.creer_eleve(n,1,'a_jour',p) FROM (VALUES (8,'ordinaire'),(9,'special_500'),(10,'special_980'),(11,'bourse_300')) x(n,p);
SELECT essai.vrai(pg_temp.offre(n,1)=essai.facture_a_venir(n), '3 : offre = facture, eleve '||n) FROM generate_series(8,11) n;
SELECT essai.vrai(private.fac_prix_accorde(essai.eleve(n),essai.suivant(),'USD',5500)=essai.facture_a_venir(n),
  '3 : une seule formule, eleve '||n) FROM generate_series(9,11) n;

-- 4. Retour, transfert. Entree au 16 du mois ; la facture d'il y a trois mois existe.
SELECT essai.creer_eleve(n,1,'attente_classe','ordinaire') FROM generate_series(12,14) n;
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(22,24) n;  -- leurs classes, avec enseignante
CREATE FUNCTION pg_temp.parcours(n int, p_debut1 timestamptz, p_fin1 timestamptz, p_debut2 timestamptz, p_ancienne date) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  UPDATE public.groupe_membres SET joined_at=p_debut1, left_at=p_fin1, left_by=CASE WHEN p_fin1 IS NOT NULL THEN 'a0000000-0000-4000-8000-000000000001'::uuid END,
         left_reason=CASE WHEN p_fin1 IS NOT NULL THEN 'essai' END WHERE student_id=essai.eleve(n);
  IF p_ancienne IS NOT NULL THEN
    INSERT INTO public.factures_mensuelles(profile_id,household_id,mois,politique_version,devise,rang_familial,lignes,total_mineur,statut,financee_le)
    VALUES (essai.eleve(n),essai.foyer(n),p_ancienne,(private.fac_politique_au(essai.mois())).version,'USD',1,'[]'::jsonb,0,'financee',now());
  END IF;
  INSERT INTO public.groupe_membres(groupe_id,student_id,joined_at) VALUES (essai.classe(n+10),essai.eleve(n),p_debut2);
END $$;
SELECT pg_temp.parcours(12, essai.mois()-interval '80 days', essai.mois()-interval '40 days', essai.mois()+interval '15 days', (essai.mois()-interval '3 months')::date);
SELECT pg_temp.parcours(13, essai.mois()-interval '80 days', essai.mois()+interval '15 days', essai.mois()+interval '15 days', (essai.mois()-interval '1 month')::date);
SELECT pg_temp.parcours(14, essai.mois()-interval '80 days', essai.mois()-interval '40 days', essai.mois()+interval '15 days', NULL);
SELECT essai.vrai(pg_temp.du(12) BETWEEN 1 AND 5499, '4 : un retour paie les seances restantes');
SELECT essai.vrai(pg_temp.du(12)=(SELECT 5500 * count(*) FILTER (WHERE s.debut >= essai.mois()+interval '15 days') / count(*)
                                    FROM private.rch_seances_mois(essai.classe(22),essai.mois()) s), '4 : le compte des seances');
SELECT essai.vrai(pg_temp.du(14)=(SELECT 5500 * count(*) FILTER (WHERE s.debut >= essai.mois()+interval '15 days') / count(*)
                                    FROM private.rch_seances_mois(essai.classe(24),essai.mois()) s), '4 : une premiere entree, comme avant');
SELECT essai.vrai(pg_temp.du(13)=5500, '4 : un transfert ne recalcule pas le mois');
CREATE TEMP TABLE avant AS SELECT n, pg_temp.du(n) AS du FROM generate_series(12,14) n;
SELECT private.fac_emettre_facture(essai.eleve(n),essai.mois(),NULL) FROM generate_series(12,14) n;
SELECT essai.vrai(pg_temp.facture(n,essai.mois())=du||' a_financer', '4 : la facture est la somme annoncee, eleve '||n) FROM avant;
SELECT private.fac_emettre_facture(essai.eleve(n),essai.suivant(),NULL) FROM generate_series(12,14) n;
SELECT essai.vrai(pg_temp.facture(n,essai.suivant())='5500 a_financer', '4 : le mois d''apres est entier, eleve '||n) FROM generate_series(12,14) n;

-- 5. Finances et Paiement
SELECT essai.vrai(pg_temp.manque(n)=pg_temp.du(n) AND pg_temp.offre(n,0)=pg_temp.du(n), '5 : la meme somme, deux mois dus, eleve '||n) FROM generate_series(12,14) n;
SELECT essai.creer_eleve(15,1,'doit','special_500'), essai.creer_eleve(16,1,'a_jour','ordinaire'), essai.creer_eleve(17,1,'doit','offert');
SELECT essai.vrai(pg_temp.manque(15)=pg_temp.du(15) AND pg_temp.du(15)>0, '5 : prix special');
SELECT essai.vrai(pg_temp.manque(n)=0 AND pg_temp.du(n)=0, '5 : a jour ou exonere, rien ne manque, eleve '||n) FROM (VALUES (16),(17)) x(n);
SELECT essai.vrai(private.fac_etat_paiement(essai.eleve(5))='paye', '5 : 0,30 $ ne se dit pas « a payer »');
SELECT essai.vrai(private.fac_etat_paiement(essai.eleve(15))='a_payer', '5 : un vrai reste se dit « a payer »');

-- Un reste de 0,30 $ : aucun montant suggere a la famille, et la limite de l'acces accorde compte le meme nombre de mois.
SELECT essai.creer_eleve(25,1,'doit','ordinaire'), essai.creer_eleve(26,1,'doit','ordinaire');
SELECT pg_temp.crediter(n, private.fac_reste_a_payer(essai.eleve(n)) - r) FROM (VALUES (25,30),(26,50)) x(n,r);
CREATE FUNCTION pg_temp.suggere(n int) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui(essai.titulaire(n),'guardian',essai.foyer(n));
  EXECUTE 'SET LOCAL ROLE authenticated'; v := public.recharge_beneficiaires(); EXECUTE 'RESET ROLE';
  RETURN coalesce(v->0->'montantSuggere'->>'mineur','aucun');
END $$;
SELECT essai.vrai(pg_temp.suggere(25)='aucun' AND pg_temp.suggere(26)='50', '5 : 0,30 $ ne se suggere pas, 0,50 $ si');
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'paiement.mois_max';
SELECT essai.creer_eleve(27,1,'doit','ordinaire');
INSERT INTO public.bourses_eleves(profile_id,montant_mineur,devise,mois_debut,mois_fin,motif,accordee_par,nature)
VALUES (essai.eleve(27),500,'USD',essai.suivant(),essai.suivant(),'essai','a0000000-0000-4000-8000-000000000001','prix_special');
SELECT pg_temp.crediter(27, private.fac_reste_a_payer(essai.eleve(27)) - 30);
SELECT essai.vrai((SELECT max(nb_mois)=1 FROM private.rch_options(essai.eleve(27))) AND private.rch_limite(essai.eleve(27))->>'code'='bourse_fin',
  '5 : un seul mois propose sur deux, et la famille lit pourquoi');
UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'paiement.mois_max';
-- Le prochain mois annonce par Finances prend le rang du mois qui vient (deuxieme enfant), comme l'offre.
SELECT essai.creer_eleve(28,1,'a_jour','ordinaire'), essai.creer_eleve(28,2,'a_jour','ordinaire');
SELECT pg_temp.crediter(28,1);
SELECT essai.vrai(o.montant < 5500 AND (private.bf1_finance_profil(essai.eleve(28,2))#>>'{prochainDebit,montant,mineur}')::bigint = o.montant,
  '5 : deuxieme enfant, Finances annonce la somme de l''offre') FROM private.rch_options(essai.eleve(28,2)) o WHERE o.nb_mois=1;
-- Premier paiement avant les cours (reglage de la direction), facture de plus de trois jours, aucun paiement encore.
UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'paiement.premier_avant_cours';
-- 31/12/2026 : le delai part de l'allumage ; ici, le reglage est allume depuis longtemps.
UPDATE public.app_config SET value = to_jsonb(now() - interval '60 days') WHERE key = 'paiement.premier_avant_cours_depuis';
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(29,30) n;
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '10 days' WHERE profile_id IN (essai.eleve(29),essai.eleve(30));
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id)
SELECT (private.fac_portefeuille(essai.foyer(n),'USD')).id, private.fac_reste_a_payer(essai.eleve(n))-r, 'USD', 'adjustment', gen_random_uuid(), essai.eleve(n)
  FROM (VALUES (29,42),(30,50)) x(n,r);
SELECT essai.vrai(NOT private.fac_deja_paye(essai.eleve(n)) AND private.fac_reste_a_payer(essai.eleve(n))=r, '5 : fixture, eleve '||n) FROM (VALUES (29,42),(30,50)) x(n,r);
SELECT essai.vrai(private.fac_etat_paiement(essai.eleve(29))<>'en_retard' AND private.acces_paye(essai.eleve(29)), '5 : 0,42 $ ne ferme pas l''acces');
SELECT essai.vrai(private.fac_etat_paiement(essai.eleve(30))='en_retard' AND NOT private.acces_paye(essai.eleve(30)), '5 : un vrai reste le ferme toujours');
-- La facture du mois a venir, emise d'avance, ne change rien : ce mois n'a pas commence. Meme passee le delai.
CREATE FUNCTION pg_temp.vieillir(n int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
  UPDATE public.factures_mensuelles SET emise_le = now() - interval '10 days' WHERE profile_id = essai.eleve(n);
  ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
END $$;
SELECT private.fac_emettre_facture(essai.eleve(n),essai.suivant(),NULL) FROM generate_series(29,30) n;
SELECT essai.vrai(private.fac_reste_a_payer(essai.eleve(29))=5542 AND private.acces_paye(essai.eleve(29)), '5 : mois a venir facture, acces garde');
SELECT essai.vrai(private.fac_etat_paiement(essai.eleve(29))='a_payer', '5 : il se dit a payer');
SELECT pg_temp.vieillir(29);
SELECT essai.vrai(private.acces_paye(essai.eleve(29)), '5 : mois a venir facture depuis dix jours, acces garde');
SELECT essai.vrai(NOT private.acces_paye(essai.eleve(30)), '5 : un vrai reste echu, plus le mois a venir : ferme');
-- 0,42 $ du mois passe, puis le mois en cours : l'acces suit le delai de la facture du mois en cours.
SELECT essai.creer_foyer(31), essai.creer_eleve(31,1,'doit','ordinaire');
INSERT INTO public.factures_mensuelles(profile_id,household_id,mois,politique_version,devise,rang_familial,lignes,total_mineur,statut,emise_le)
SELECT essai.eleve(31),essai.foyer(31),(essai.mois()-interval '1 month')::date,(private.fac_politique_au(essai.mois())).version,'USD',1,'[]'::jsonb,42,'a_financer',now()-interval '30 days';
SELECT essai.vrai(private.acces_paye(essai.eleve(31)), '5 : 0,42 $ ancien et facture du jour, acces garde');
SELECT pg_temp.vieillir(31);
SELECT essai.vrai(NOT private.acces_paye(essai.eleve(31)), '5 : le delai du mois en cours passe : ferme');
UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'paiement.premier_avant_cours';

-- 6. Le mois paye 45 $ par carte et 10 $ de solde
SELECT essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(18,21) n;
SELECT pg_temp.crediter(n,1000) FROM (VALUES (18),(19),(21)) x(n);
CREATE FUNCTION pg_temp.banque_refuse(c uuid, p_re text) RETURNS text LANGUAGE sql AS $$
  SELECT public.remboursement_echec_stripe('evt_'||p_re,'refund.failed',environnement,p_re,paiement_prestataire,total_mineur,'usd','failed','unknown')
    FROM public.commandes_recharge WHERE id=c $$;
-- 18 : rendu, puis la banque refuse ce remboursement : le mois garde son prix entier, la facture aussi.
CREATE TEMP TABLE c18 AS SELECT essai.regler(18,'cs_b6_18') AS c;
SELECT essai.vrai(essai.rembourser(c,4500,'b6_18')='rembourse','6 : rendu') FROM c18;
SELECT essai.vrai(pg_temp.offre(18,1)=4500, '6 : rendu, le mois redevient payable, solde deduit');
SELECT essai.vrai(pg_temp.banque_refuse(c,'re_b6_18')='echec_repris','6 : la banque refuse') FROM c18;
SELECT private.fac_emettre_facture(essai.eleve(18),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(18));
SELECT essai.vrai(pg_temp.facture(18,essai.suivant())='5500 financee' AND essai.solde(18)=0, '6 : 55 $, pas 45 $, et rien ne reste');
-- 19 : le formulaire est ouvert a 45 $, puis les 10 $ quittent le solde. L'argent recu compte ; il manque 10 $, dits.
CREATE TEMP TABLE c19 AS SELECT (essai.ouvrir(19,essai.recap(19,essai.choix(19)),'cs_b6_19')).c;
SELECT pg_temp.crediter(20,1);
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id)
SELECT (private.fac_portefeuille(essai.foyer(19),'USD')).id, 1000, 'USD', 'debit', gen_random_uuid(), essai.eleve(19);
SELECT essai.vrai(NOT private.rch_commande_payable(c), '6 : ce formulaire ne se rouvre pas a l''ancienne somme') FROM c19;
SELECT essai.vrai(essai.evenement(c,'checkout.session.expired','cs_b6_19')='perime' AND essai.payer(c,'cs_b6_19')='credite', '6 : paye en retard, credite') FROM c19;
SELECT private.fac_emettre_facture(essai.eleve(19),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(19));
SELECT essai.vrai(pg_temp.du(19)=1000 AND pg_temp.offre(19,0)=1000 AND pg_temp.manque(19)=1000, '6 : il manque exactement 10 $, la meme somme partout');
-- 21 : un formulaire d'avant ce lot, au prix plein malgre le solde : credite, et le trop paye reste au solde.
CREATE TEMP TABLE c21 AS SELECT (essai.ouvrir(21,essai.recap(21,essai.choix(21)),'cs_b6_21')).c;
UPDATE public.commandes_recharge_allocations SET montant_mineur=5500 WHERE commande_id=(SELECT c FROM c21);
UPDATE public.commandes_recharge SET total_mineur=5500 WHERE id=(SELECT c FROM c21);
SELECT essai.vrai(essai.payer(c,'cs_b6_21')='credite','6 : formulaire d''avant') FROM c21;
SELECT private.fac_emettre_facture(essai.eleve(21),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(21));
SELECT essai.vrai(pg_temp.facture(21,essai.suivant())='5500 financee' AND essai.solde(21)=1000, '6 : le mois est paye, les 10 $ restent a l''eleve');
\o
SELECT 'S1B BONNE SOMME : scenarios verts' AS resultat;
ROLLBACK;
