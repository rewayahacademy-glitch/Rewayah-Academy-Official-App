-- PAIEMENT S1b (24/12/2026), migration 20261226390110 : le nouveau prix d'un cours individuel part du premier mois sans
-- facture emise ni paiement recu, et la reponse lue par la direction porte ce mois-la.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n) FROM generate_series(1,4) n;
SELECT essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(1,4) n;
UPDATE public.groupes SET format='individuel', seuil_max=1 WHERE id IN (SELECT essai.classe(n) FROM generate_series(1,4) n);
CREATE FUNCTION pg_temp.fixer(n int, p bigint) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated'; v := public.cours_individuel_fixer_prix(essai.classe(n),p); EXECUTE 'RESET ROLE'; RETURN v;
END $$;
CREATE FUNCTION pg_temp.prix(n int, m date) RETURNS bigint LANGUAGE sql AS $$
  SELECT (private.fac_mensualite(essai.eleve(n),m,private.fac_politique_au(m),0,false)->>'total')::bigint $$;
CREATE FUNCTION pg_temp.dans(k int) RETURNS date LANGUAGE sql AS $$ SELECT (essai.mois()+make_interval(months=>k))::date $$;
-- 1 : seul le mois en cours est facture ; 2 : le mois suivant l'est aussi ; 3 : il est paye d'avance ; 4 : rien n'est facture.
SELECT private.fac_emettre_facture(essai.eleve(2),pg_temp.dans(1),NULL);
SELECT essai.regler(3,'cs_ind_3');
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET statut='annulee', financee_le=NULL, annulee_le=now(), motif_annulation='essai' WHERE profile_id=essai.eleve(4);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
CREATE TEMP TABLE avant AS SELECT (SELECT total_mineur FROM public.factures_mensuelles WHERE profile_id=essai.eleve(2) AND mois=pg_temp.dans(1)) AS f2, essai.solde(3) AS s3;
CREATE TEMP TABLE r AS SELECT x.n, x.k, pg_temp.fixer(x.n,6000) AS j FROM (VALUES (1,1),(2,2),(3,2),(4,0)) x(n,k);
SELECT essai.vrai(CASE WHEN k=0 THEN j->>'prix_mineur'='6000' AND j->>'prix_suivant_le' IS NULL
                       ELSE j->>'prix_mineur'='7900' AND j->>'prix_suivant_mineur'='6000' AND (j->>'prix_suivant_le')::date=pg_temp.dans(k) END
                  AND (j->>'effet_le')::date=pg_temp.dans(k), 'la direction lit le vrai mois, cours '||n) FROM r;
SELECT essai.vrai(pg_temp.prix(n,pg_temp.dans(k))=6000 AND (k=0 OR pg_temp.prix(n,pg_temp.dans(k-1))=7900), 'le prix change ce mois-la, cours '||n) FROM r;
SELECT essai.vrai((SELECT total_mineur FROM public.factures_mensuelles WHERE profile_id=essai.eleve(2) AND mois=pg_temp.dans(1))=f2 AND f2=7900,
  'une facture emise ne change jamais') FROM avant;
SELECT private.fac_emettre_facture(essai.eleve(3),pg_temp.dans(1),NULL), private.fac_financer_profil(essai.eleve(3));
SELECT essai.vrai(s3=7900 AND essai.solde(3)=0, 'le mois paye garde son prix') FROM avant;
-- Le prix change une seconde fois avant son effet : le mois reste le meme, le dernier prix gagne.
SELECT essai.vrai((pg_temp.fixer(2,6500)->>'prix_suivant_mineur')='6500' AND pg_temp.prix(2,pg_temp.dans(2))=6500, 'le dernier prix pose vaut');
-- Le meme prix pose pour le mois suivant, puis un vrai changement pour le mois d'apres : la direction lit le vrai changement.
SELECT essai.creer_foyer(6), essai.creer_eleve(6,1,'a_jour','ordinaire');
UPDATE public.groupes SET format='individuel', seuil_max=1 WHERE id=essai.classe(6);
SELECT pg_temp.fixer(6,7900);
SELECT private.fac_emettre_facture(essai.eleve(6),pg_temp.dans(1),NULL);
SELECT essai.vrai(j->>'prix_mineur'='7900' AND j->>'prix_suivant_mineur'='6000' AND (j->>'prix_suivant_le')::date=pg_temp.dans(2),
  'un prix identique ne cache pas le changement qui suit') FROM (SELECT pg_temp.fixer(6,6000) AS j) x;
-- Un prix accorde (40 $) sur un cours individuel : la meme somme dans l'offre, la facture et la formule unique.
SELECT essai.creer_foyer(5), essai.creer_eleve(5,1,'a_jour','ordinaire');
UPDATE public.groupes SET format='individuel', seuil_max=1 WHERE id=essai.classe(5);
CREATE FUNCTION pg_temp.offre5() RETURNS bigint LANGUAGE sql AS $$ SELECT montant FROM private.rch_options(essai.eleve(5)) WHERE nb_mois=1 $$;
SELECT essai.vrai(pg_temp.offre5()=7900 AND essai.facture_a_venir(5)=7900, 'sans accord : 79 $');
INSERT INTO public.bourses_eleves(profile_id,montant_mineur,devise,mois_debut,mois_fin,motif,accordee_par,nature)
VALUES (essai.eleve(5),4000,'USD',essai.mois(),pg_temp.dans(6),'essai','a0000000-0000-4000-8000-000000000001','prix_special');
SELECT essai.vrai(pg_temp.offre5()=4000 AND essai.facture_a_venir(5)=4000 AND private.fac_prix_accorde(essai.eleve(5),pg_temp.dans(1),'USD',7900)=4000,
  'prix accorde : 40 $ partout');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id, confirme_par_prestataire_le)
SELECT (private.fac_portefeuille(essai.foyer(5),'USD')).id, 1000, 'USD', 'credit', gen_random_uuid(), essai.eleve(5), now();
SELECT essai.vrai(pg_temp.offre5()=3000, 'prix accorde, 10 $ au solde : 30 $');
\o
SELECT 'S1B PRIX INDIVIDUEL : scenarios verts' AS resultat;
ROLLBACK;
