-- UNE-FAMILLE-A-PAYE (02/01/2027), migration 20261226402700 : la direction apprend qu'une famille a paye.
--   1. un eleve : un avis, sa somme, son prenom, son dossier ; push, jamais de courriel ; la famille garde le sien ;
--   2. deux eleves : un seul avis, leur nombre, la page de la famille ;
--   3. l'echec d'une autre famille reste a traiter, celui de la meme famille se clot ;
--   4. un doublon n'ecrit rien ;  5. un essai ne previent personne ;  6. un avis impossible n'empeche pas le paiement.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(1,6) n;
SELECT essai.creer_eleve(2,2,'doit','ordinaire');
INSERT INTO public.abonnements_push(profile_id, endpoint, p256dh, auth)
VALUES ('a0000000-0000-4000-8000-000000000001', 'https://fcm.googleapis.com/fcm/send/essai-dir', repeat('A',87), repeat('A',22));
CREATE TEMP TABLE c(cle text, n int, id uuid);
CREATE FUNCTION pg_temp.ouvre(p_cle text, p_n int) RETURNS void LANGUAGE sql AS $$
  INSERT INTO c SELECT p_cle, p_n, (essai.ouvrir(p_n, essai.recap(p_n, essai.choix(p_n)), 'cs_'||p_cle)).c $$;
CREATE FUNCTION pg_temp.paie(p_cle text, p_evt text DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT essai.evenement(c.id,'checkout.session.completed','cs_'||p_cle, coalesce(p_evt,'evt_'||p_cle), o.total_mineur)
    FROM c JOIN public.commandes_recharge o ON o.id=c.id WHERE c.cle=p_cle $$;
CREATE FUNCTION pg_temp.avis(p_cle text, p_evt text DEFAULT 'paiement_recu') RETURNS SETOF public.notifications LANGUAGE sql AS $$
  SELECT x.* FROM public.notifications x JOIN c ON c.id::text = x.params->>'commande_id' AND c.cle=p_cle
   WHERE x.evenement=p_evt AND x.destinataire='a0000000-0000-4000-8000-000000000001' $$;

-- Deux paiements refuses d'abord : les familles 1 et 3.
SELECT pg_temp.ouvre('r1',1), pg_temp.ouvre('r3',3);
SELECT essai.evenement(id,'checkout.session.async_payment_failed','cs_'||cle) FROM c;
SELECT essai.vrai((SELECT count(*) FROM public.notifications WHERE evenement='paiement_echoue' AND params->>'portee'='direction' AND geste_fait_le IS NULL)=2,
  '0 : deux echecs attendent la direction');

-- 1. La famille 1 paie pour un eleve
SELECT pg_temp.ouvre('un',1);
SELECT essai.vrai(pg_temp.paie('un')='credite', '1 : paiement credite');
SELECT essai.vrai((SELECT count(*) FROM pg_temp.avis('un'))=1, '1 : un seul avis a la direction');
SELECT essai.vrai((SELECT a.params->>'portee'='direction' AND a.params->>'eleve'='Eleve1_1' AND NOT a.params ? 'nombre'
    AND (a.params->>'montant_mineur')::bigint = o.total_mineur AND a.params->>'devise'=o.devise
    AND a.destination='/admin/eleves/'||essai.eleve(1)::text AND NOT a.geste_requis
  FROM pg_temp.avis('un') a JOIN public.commandes_recharge o ON o.id::text=a.params->>'commande_id'), '1 : la somme, le prenom, son dossier');
SELECT essai.vrai((SELECT count(*) FROM public.push_sortants f WHERE f.evenement='paiement_recu' AND f.destinataire='a0000000-0000-4000-8000-000000000001')=1, '1 : un push');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.courriels_sortants m WHERE m.modele='paiement_recu' AND m.destinataire_profil='a0000000-0000-4000-8000-000000000001'), '1 : aucun courriel');
SELECT essai.vrai((SELECT count(*) FROM public.notifications x JOIN c ON c.id::text=x.params->>'commande_id' AND c.cle='un'
  WHERE x.evenement='paiement_recu' AND x.destinataire IN (essai.titulaire(1),essai.second(1)) AND NOT x.params ? 'portee')=2, '1 : la famille garde le sien');

-- 3. Ce paiement ne clot que l'echec de la meme famille
SELECT essai.vrai((SELECT geste_fait_le IS NOT NULL FROM pg_temp.avis('r1','paiement_echoue')), '3 : l''echec de la famille 1 est clos');
SELECT essai.vrai((SELECT geste_fait_le IS NULL FROM pg_temp.avis('r3','paiement_echoue')), '3 : celui de la famille 3 reste a traiter');

-- 2. Deux eleves, un seul avis
INSERT INTO c SELECT 'deux', 2, (essai.ouvrir(2, essai.recap(2, essai.choix(2,1) || essai.choix(2,2)), 'cs_deux')).c;
SELECT essai.vrai(pg_temp.paie('deux')='credite', '2 : paiement credite');
SELECT essai.vrai((SELECT count(*)=1 AND bool_and((params->>'nombre')::int=2 AND NOT params ? 'eleve' AND destination='/admin/familles/'||essai.foyer(2)::text)
  FROM pg_temp.avis('deux')), '2 : un avis pour deux eleves, la page de la famille');

-- 4. Le meme evenement, puis un second pour la meme commande
SELECT essai.vrai(pg_temp.paie('un')='doublon' AND pg_temp.paie('un','evt_bis')='deja_credite', '4 : doublons reconnus');
SELECT essai.vrai((SELECT count(*) FROM pg_temp.avis('un'))=1, '4 : rien de plus');

-- 5. Un essai
SELECT pg_temp.ouvre('essai',4);
UPDATE public.commandes_recharge SET environnement='test' WHERE id=(SELECT id FROM c WHERE cle='essai');
SELECT essai.vrai(private.direction_dire_paiement(id)=0, '5 : un essai ne previent personne') FROM c WHERE cle='essai';

-- 6. L'avis echoue, le paiement passe
SELECT pg_temp.ouvre('casse',5);
CREATE OR REPLACE FUNCTION private.direction_dire_paiement(p_commande uuid) RETURNS integer LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'panne'; END $$;
SELECT essai.vrai(pg_temp.paie('casse')='credite', '6 : le paiement est credite malgre tout');
SELECT essai.vrai((SELECT count(*) FROM pg_temp.avis('casse'))=0, '6 : aucun avis');
\o
SELECT 'UNE FAMILLE A PAYE : scenarios verts' AS resultat;
ROLLBACK;
