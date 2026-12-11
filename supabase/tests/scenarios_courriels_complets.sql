-- COURRIELS-COMPLETS (directeur, 11/12/2026 : « elargis ta liste ») : migration 20261211280000.
--   1. une notification passe a la file sa CLE d'evenement et ses `params`, jamais un texte compose : aucun
--      `sujet` ni `corps` dans les donnees (le texte est ecrit par langue dans `_shared/courriel/`) ;
--   2. la categorie des evenements nouveaux (expediteur, raison, desinscription) : inscription, facturation,
--      recrutement, compte, classes ;
--   3. l'interrupteur reste maitre : un evenement « application seulement » ne part pas ;
--   4. six evenements ne partent jamais par courriel, meme si une ligne de l'interrupteur les ouvre.
-- Tout est annule a la fin.
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

INSERT INTO auth.users(id, email) VALUES
  ('c0e20000-0000-4000-8000-0000000000a1', 'direction-cc@test.invalid'),
  ('c0e20000-0000-4000-8000-0000000000b1', 'tutrice-cc@test.invalid');
INSERT INTO public.households(id, timezone) VALUES ('c0e20000-0000-4000-8000-0000000000f1', 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT x.id::uuid, x.mat, x.role::public.app_role,
       CASE WHEN x.role <> 'admin' THEN 'c0e20000-0000-4000-8000-0000000000f1'::uuid END,
       x.prenom, 'CCL', 'active'::public.account_status, 'female'::public.gender
  FROM (VALUES
   ('c0e20000-0000-4000-8000-0000000000a1', 'CCL-ADM-01', 'admin', 'Direction'),
   ('c0e20000-0000-4000-8000-0000000000b1', 'CCL-TUT-01', 'guardian', 'Khadija')) AS x(id, mat, role, prenom);

-- Le test ouvre lui-meme les lignes de l'interrupteur dont il a besoin (annule a la fin).
INSERT INTO private.notification_courriel (evenement, portee, courriel) VALUES
  ('creneau_contre_propose', '*', true), ('paiement_echoue', '*', true), ('compte_corrige', '*', true),
  ('entretien_annule', '*', true), ('seance_terminee', '*', true), ('signalement_eleve_recu', '*', true),
  ('fuite_signalee', '*', true), ('annonce_direction', '*', true)
ON CONFLICT (evenement, portee) DO UPDATE SET courriel = excluded.courriel;

-- 1 et 2. Famille : un autre creneau propose.
INSERT INTO public.notifications(destinataire, evenement, params, destination)
VALUES ('c0e20000-0000-4000-8000-0000000000b1', 'creneau_contre_propose',
        '{"portee": "soi", "demande_id": "x1"}', '/tuteur/demandes');
SELECT pg_temp.vrai((SELECT count(*) = 1
                       AND bool_and(categorie = 'inscription' AND donnees->>'destination' = '/tuteur/demandes'
                                    AND donnees->>'demande_id' = 'x1' AND NOT donnees ? 'sujet' AND NOT donnees ? 'corps')
                       FROM public.courriels_sortants WHERE modele = 'creneau_contre_propose'),
                    '1 creneau contre-propose : la cle et les params, aucun texte, categorie inscription');

INSERT INTO public.notifications(destinataire, evenement, params, destination) VALUES
  ('c0e20000-0000-4000-8000-0000000000b1', 'paiement_echoue', '{}', '/tuteur/foyer/recharge'),
  ('c0e20000-0000-4000-8000-0000000000b1', 'compte_corrige', '{}', '/tuteur'),
  ('c0e20000-0000-4000-8000-0000000000a1', 'entretien_annule', '{"portee": "direction"}', '/admin/personnes/candidatures'),
  ('c0e20000-0000-4000-8000-0000000000b1', 'seance_terminee', '{"portee": "foyer"}', '/tuteur/suivi');
SELECT pg_temp.vrai((SELECT categorie FROM public.courriels_sortants WHERE modele = 'paiement_echoue') = 'facturation',
                    '2 paiement echoue : facturation');
SELECT pg_temp.vrai((SELECT categorie FROM public.courriels_sortants WHERE modele = 'compte_corrige') = 'compte',
                    '2 compte corrige : compte');
SELECT pg_temp.vrai((SELECT categorie FROM public.courriels_sortants WHERE modele = 'entretien_annule') = 'recrutement',
                    '2 entretien annule : recrutement');
SELECT pg_temp.vrai((SELECT categorie FROM public.courriels_sortants WHERE modele = 'seance_terminee') = 'classes',
                    '2 seance terminee : classes (inchange)');

-- 3. Un evenement laisse a « application seulement » ne part pas.
INSERT INTO public.notifications(destinataire, evenement, params, destination)
VALUES ('c0e20000-0000-4000-8000-0000000000b1', 'places_disponibles', '{}', '/tuteur/demandes');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.courriels_sortants WHERE modele = 'places_disponibles'),
                    '3 places disponibles : application seulement (interrupteur inchange)');

-- 4. Jamais par courriel, meme ouverts.
INSERT INTO public.notifications(destinataire, evenement, params, destination) VALUES
  ('c0e20000-0000-4000-8000-0000000000a1', 'signalement_eleve_recu', '{}', '/admin/alertes'),
  ('c0e20000-0000-4000-8000-0000000000a1', 'fuite_signalee', '{}', '/admin/equipe/signalements-contact'),
  ('c0e20000-0000-4000-8000-0000000000b1', 'annonce_direction', '{}', '/tuteur');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.courriels_sortants
                                 WHERE modele IN ('signalement_eleve_recu', 'fuite_signalee', 'annonce_direction')),
                    '4 signalement, fuite, annonce : jamais par courriel');

-- Aucune ligne venue d'une notification ne porte un texte compose.
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.courriels_sortants
                                 WHERE cle_idempotence LIKE 'notification:%' AND (donnees ? 'sujet' OR donnees ? 'corps')),
                    '1 aucune notification ne passe de sujet ni de corps');

\o
SELECT 'COURRIELS-COMPLETS : tous les controles sont verts' AS resultat;
ROLLBACK;
