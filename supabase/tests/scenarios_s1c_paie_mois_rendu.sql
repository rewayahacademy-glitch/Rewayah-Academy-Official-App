-- PAIEMENT S1c (24/12/2026) : la paie quand un mois est rendu a la famille et que l'eleve est absent.
-- Deux mois payes, le premier rendu : dans le mois rendu, l'absent ne compte plus (0,00 $) ; dans l'autre, paye, il
-- compte pour moitie (0,95 $). Avant 20261226390200, c'etait l'inverse : le mois le plus recent se rouvrait.
-- Une paie deja ecrite et versee ne bouge pas.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
\ir _paie_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(1,2) n;
CREATE TEMP TABLE p AS SELECT n, essai.regler(n,'cs_paie_c'||n||'_1') AS c1 FROM generate_series(1,2) n;
SELECT essai.regler(n,'cs_paie_c'||n||'_2') FROM generate_series(1,2) n;
SELECT private.fac_emettre_facture(essai.eleve(n),essai.suivant(),NULL), private.fac_financer_profil(essai.eleve(n)) FROM generate_series(1,2) n;
CREATE FUNCTION pg_temp.rendre(p_n int) RETURNS void LANGUAGE sql AS $$
  SELECT essai.vrai(essai.rembourser(c1,(SELECT total_mineur FROM public.commandes_recharge WHERE id=c1),'paie_c'||p_n)='rembourse','fixture : rendu') FROM p WHERE n=p_n $$;

-- 1 : le mois en cours est rendu, puis les seances. Mois rendu : 1 (absent), 2 (present) ; mois suivant : 3 (absent).
SELECT pg_temp.rendre(1);
SELECT essai.tenir(1,1,essai.mois()+1,false), essai.tenir(1,2,essai.mois()+2,true), essai.tenir(1,3,essai.suivant()+1,false);
-- 2 : la seance est tenue et versee, puis son mois est rendu.
SELECT essai.tenir(2,1,essai.mois()+1,false);
CREATE TEMP TABLE v AS SELECT essai.verser(2,essai.mois()) AS verse, essai.empreinte(2) AS e;
SELECT pg_temp.rendre(2);
\o
SELECT 'mois rendu' AS cas, essai.paie(1,1) AS absent_mois_rendu, essai.paie(1,2) AS present_mois_rendu,
       essai.paie(1,3) AS absent_autre_mois, essai.paie(2,1) AS deja_verse, essai.relancer(2,1) AS relance;
\o /dev/null
SELECT essai.vrai(essai.paie(1,1) = 0, 'mois rendu, eleve absent : rien');
SELECT essai.vrai(essai.paie(1,2) = 190, 'mois rendu, eleve present : 1,90 $, comme avant');
SELECT essai.vrai(essai.paie(1,3) = 95, 'l''autre mois reste paye, eleve absent : 0,95 $');
SELECT essai.vrai(verse = 95 AND essai.paie(2,1) = 95 AND essai.empreinte(2) = e, 'paie versee : rien ne bouge, meme relancee') FROM v;
\o
SELECT 'S1C PAIE MOIS RENDU : scenarios verts' AS resultat;
ROLLBACK;
