-- PRIX MINIMUM (25/12/2026), migration 20261226390130 : un prix special que la carte refuserait n'est pas accorde.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n) FROM generate_series(1,12) n;
SELECT essai.creer_eleve(n,1,'a_jour','ordinaire') FROM generate_series(1,7) n;
CREATE FUNCTION pg_temp.accorder(n int, p_nature text, p_pm int, p_montant bigint) RETURNS text LANGUAGE plpgsql AS $$
DECLARE m date := essai.mois();
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin');
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM public.accorder_tarif_particulier(essai.eleve(n),p_nature,p_pm,p_montant,m,'essai');
  EXECUTE 'RESET ROLE'; RETURN 'ok';
EXCEPTION WHEN OTHERS THEN EXECUTE 'RESET ROLE'; RETURN SQLSTATE; END $$;
SELECT essai.vrai(pg_temp.accorder(1,'prix_special',NULL,49)='BO004', '0,49 $ : refuse');
SELECT essai.vrai(pg_temp.accorder(1,'prix_special',NULL,50)='ok', '0,50 $ : accorde');
SELECT essai.vrai(pg_temp.accorder(2,'prix_special',999,NULL)='BO004', '99,9 pour cent de 55 $ : refuse');
SELECT essai.vrai(pg_temp.accorder(3,'prix_special',990,NULL)='ok', '99 pour cent de 55 $ (0,55 $) : accorde');
SELECT essai.vrai(pg_temp.accorder(4,'acces_offert',NULL,NULL)='ok', 'acces offert : accorde');
SELECT essai.vrai(pg_temp.accorder(5,'prix_special',NULL,0)='22023', '0 $ : le refus d''avant');
SELECT essai.vrai(pg_temp.accorder(6,'prix_special',NULL,5500)='BO003', 'le tarif lui-meme : le refus d''avant');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.bourses_eleves WHERE profile_id IN (essai.eleve(2),essai.eleve(5),essai.eleve(6))), 'un refus n''ecrit rien');
-- Le prix n'est pas connu : sans classe, il veut un cours individuel. Une reduction ne se refuse pas a tort.
SELECT essai.creer_eleve(n,1,'demande','ordinaire') FROM generate_series(8,11) n;
UPDATE public.student_profiles SET format_souhaite='individuel' WHERE profile_id=essai.eleve(8);
UPDATE public.demandes_horaires_famille SET format='individuel', duree_minutes=45, seances_semaine=3, prix_mineur=7900 WHERE eleve_id=essai.eleve(9);
SELECT essai.vrai(pg_temp.accorder(8,'prix_special',999,NULL)='ok', 'cours individuel souhaite, prix inconnu : accorde');
SELECT essai.vrai(pg_temp.accorder(9,'prix_special',999,NULL)='ok', 'demande d''un cours individuel, prix inconnu : accorde');
SELECT essai.vrai(pg_temp.accorder(10,'prix_special',999,NULL)='BO004', 'sans classe, prix de classe connu : refuse');
SELECT essai.vrai(pg_temp.accorder(11,'prix_special',NULL,49)='BO004', 'sans classe, une somme sous le minimum : refuse');
-- Un cours individuel ouvert a son prix : 99,5 pour cent de 79 $ font 0,40 $, pas 99 pour cent.
SELECT essai.creer_eleve(12,1,'a_jour','ordinaire');
UPDATE public.groupes SET format='individuel', seuil_max=1 WHERE id=essai.classe(12);
SELECT essai.vrai(pg_temp.accorder(12,'prix_special',995,NULL)='BO004', 'cours individuel ouvert : refuse');
SELECT essai.vrai(pg_temp.accorder(12,'prix_special',990,NULL)='ok', 'cours individuel ouvert, 0,79 $ : accorde');
\o
SELECT 'S1B PRIX MINIMUM : scenarios verts' AS resultat;
ROLLBACK;
