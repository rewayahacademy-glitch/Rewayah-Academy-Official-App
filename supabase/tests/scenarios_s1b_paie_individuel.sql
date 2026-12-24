-- PAIEMENT S1b (24/12/2026) : la paie d'un cours individuel dont le mois suivant est deja paye quand son prix change.
-- La famille a paye ce mois 79 $ ; l'enseignante garde sa part de 79 $ ce mois-la, puis suit le nouveau prix (60 $) : 8,20 $
-- puis 6,23 $ la seance d'une heure, 4,10 $ si l'eleve est absent du mois paye.
-- Avant 20261226390110 : 6,23 $ et 3,12 $ dans le mois paye 79 $. Le taux par heure n'est pas touche ici.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
\ir _paie_fixtures.sql
CREATE FUNCTION pg_temp.fixer(n int, p bigint) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated'; PERFORM public.cours_individuel_fixer_prix(essai.classe(n),p); EXECUTE 'RESET ROLE';
END $$;
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(1,2) n;
UPDATE public.groupes SET format='individuel', seuil_max=1 WHERE id IN (essai.classe(1),essai.classe(2));
SELECT essai.regler(1,'cs_paie_b1');

-- 1 : le mois suivant est paye, le prix passe de 79 $ a 60 $. Mois paye : seances 1 (present) et 2 (absent) ; mois d'apres : 3.
SELECT pg_temp.fixer(1,6000);
SELECT private.fac_emettre_facture(essai.eleve(1),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(1));
SELECT essai.tenir(1,1,essai.suivant()+1,true), essai.tenir(1,2,essai.suivant()+2,false),
       essai.tenir(1,3,(essai.suivant()+interval '1 month')::date+1,true);
-- 2 : rien n'est facture ce mois-ci ; la seance est tenue et versee, puis le prix change pour ce mois meme.
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET statut='annulee', financee_le=NULL, annulee_le=now(), motif_annulation='essai' WHERE profile_id=essai.eleve(2);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
SELECT essai.tenir(2,1,essai.mois()+1,true);
CREATE TEMP TABLE v AS SELECT essai.verser(2,essai.mois()) AS verse, essai.empreinte(2) AS e;
SELECT pg_temp.fixer(2,6000);
SELECT essai.vrai(private.ind_prix(essai.classe(2),essai.mois()) = 6000, 'fixture : le prix change bien ce mois-ci');
\o
SELECT 'individuel' AS cas, essai.paie(1,1) AS present, essai.paie(1,2) AS absent, essai.paie(1,3) AS mois_d_apres,
       essai.paie(2,1) AS deja_verse, essai.relancer(2,1) AS relance;
\o /dev/null
SELECT essai.vrai(essai.paie(1,1) = private.ind_taux_heure(essai.classe(1),'v2.3.0',7900), 'mois paye 79 $ : la part de 79 $');
SELECT essai.vrai(essai.paie(1,2) = round(private.ind_taux_heure(essai.classe(1),'v2.3.0',7900)/2.0), 'mois paye 79 $, absent : la moitie');
SELECT essai.vrai(essai.paie(1,3) = private.ind_taux_heure(essai.classe(1),'v2.3.0',6000), 'mois d''apres : la part de 60 $');
SELECT essai.vrai(essai.paie(1,1) > essai.paie(1,3), 'le prix du mois paye n''est pas le nouveau');
SELECT essai.vrai(essai.paie(2,1) = verse AND essai.empreinte(2) = e, 'paie versee : rien ne bouge, meme relancee') FROM v;
\o
SELECT 'S1B PAIE INDIVIDUEL : scenarios verts' AS resultat;
ROLLBACK;
