-- PAIEMENT S1a (24/12/2026) : la paie quand un prix special est retire apres le paiement du mois.
-- Le mois paye reste paye : l'eleve absent compte pour moitie, 0,95 $ (avant 20261226390000 : 0,00 $, la facture
-- revenait au plein tarif et restait impayee). Une paie deja ecrite et versee ne bouge pas.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
\ir _paie_fixtures.sql
CREATE FUNCTION pg_temp.retirer(n int) RETURNS void LANGUAGE sql AS $$
  UPDATE public.bourses_eleves SET retiree_le = now(), retiree_par = 'a0000000-0000-4000-8000-000000000001' WHERE profile_id = essai.eleve(n) $$;
CREATE FUNCTION pg_temp.facturer(n int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN PERFORM private.fac_emettre_facture(essai.eleve(n),essai.suivant(),NULL); PERFORM private.fac_financer_profil(essai.eleve(n)); END $$;
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'a_jour','special_500') FROM generate_series(1,2) n;
SELECT essai.regler(n,'cs_paie_a'||n) FROM generate_series(1,2) n;

-- 1 : le prix est retire avant la facture du mois paye. Seance 1 : absent ; seance 2 : present.
SELECT pg_temp.retirer(1), pg_temp.facturer(1);
SELECT essai.tenir(1,1,essai.suivant()+1,false), essai.tenir(1,2,essai.suivant()+2,true);
-- 2 : la seance est tenue et sa paie versee, puis le prix est retire.
SELECT pg_temp.facturer(2);
SELECT essai.tenir(2,1,essai.suivant()+1,false);
CREATE TEMP TABLE v AS SELECT essai.verser(2,essai.suivant()) AS verse, essai.empreinte(2) AS e;
SELECT pg_temp.retirer(2);
\o
SELECT 'prix retire' AS cas, essai.paie(1,1) AS absent, essai.paie(1,2) AS present, essai.paie(2,1) AS deja_verse, essai.relancer(2,1) AS relance;
\o /dev/null
SELECT essai.vrai(essai.paie(1,1) = 95, 'prix retire apres paiement, eleve absent : 0,95 $');
SELECT essai.vrai(essai.paie(1,2) = 190, 'prix retire apres paiement, eleve present : 1,90 $, comme avant');
SELECT essai.vrai(verse = 95 AND essai.paie(2,1) = 95 AND essai.empreinte(2) = e, 'paie versee : rien ne bouge, meme relancee') FROM v;
\o
SELECT 'S1A PAIE PRIX RETIRE : scenarios verts' AS resultat;
ROLLBACK;
