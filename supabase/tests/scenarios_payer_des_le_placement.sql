-- PAYER DES LE PLACEMENT (01/01/2027) : la facture et l'avis partent au placement, avec ou sans enseignant ; rien ne se
-- ferme pendant l'attente ; les cours non donnes avant le premier enseignant restent au solde, une seule fois.
\set ON_ERROR_STOP on
BEGIN;
\ir _paiement_fixtures.sql
CREATE FUNCTION pg_temp.vrai(p boolean, l text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', l; END IF; RAISE NOTICE 'OK %', l; END $$;
CREATE FUNCTION pg_temp.regler(p boolean) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.app_config (key, value) VALUES ('paiement.premier_avant_cours', to_jsonb(p))
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value $$;
CREATE FUNCTION pg_temp.attendus(n int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; BEGIN PERFORM essai.qui(essai.titulaire(n), 'guardian', essai.foyer(n));
  SET LOCAL ROLE authenticated; v := public.paiements_attendus(); RESET ROLE; RETURN v; END $$;
CREATE FUNCTION pg_temp.avis(n int) RETURNS SETOF public.notifications LANGUAGE sql AS $$
  SELECT * FROM public.notifications WHERE evenement = 'paiement_relance' AND destinataire = essai.titulaire(n) $$;
CREATE FUNCTION pg_temp.du(n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$
  SELECT coalesce(sum(total_mineur), 0)::bigint FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n, k) AND statut = 'a_financer' $$;
CREATE FUNCTION pg_temp.factures(n int, k int DEFAULT 1) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(CASE WHEN mois = essai.mois() THEN 'm0' WHEN mois > essai.mois() THEN 'm+' ELSE 'm-' END || ':' || statut || ':' || total_mineur, ' ' ORDER BY mois, emise_le)
    FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n, k) $$;
-- L'enseignant arrive maintenant ; ou, avec p_le, un jour choisi du mois, et c'est le calcul du matin qui refait la facture.
CREATE FUNCTION pg_temp.enseignant(n int, k int, p_le timestamptz DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO auth.users(id,email) VALUES (essai.prof(n,k),'pa'||n||'-'||k||'@test.invalid');
  INSERT INTO public.profiles(id,immutable_id,role,household_id,first_name,last_name,account_status,gender,created_at)
  VALUES (essai.prof(n,k),'ES-ENA-'||lpad(n::text,3,'0')||k,'teacher',NULL,'Prof','ES','provisional_active','female',now()-interval '100 days');
  IF p_le IS NULL THEN
    UPDATE public.groupes SET teacher_id = essai.prof(n,k), etat = 'active' WHERE id = essai.classe(n,k);
    RETURN;
  END IF;
  ALTER TABLE public.groupes DISABLE TRIGGER cl_noter_affectation_enseignant;
  UPDATE public.groupes SET teacher_id = essai.prof(n,k), etat = 'active' WHERE id = essai.classe(n,k);
  ALTER TABLE public.groupes ENABLE TRIGGER cl_noter_affectation_enseignant;
  INSERT INTO private.cl_affectations_enseignant (groupe_id, affecte_le) VALUES (essai.classe(n,k), p_le)
  ON CONFLICT (groupe_id) DO UPDATE SET affecte_le = EXCLUDED.affecte_le;
  PERFORM private.fac_emettre_facture(essai.eleve(n,k), essai.mois(), NULL);
  PERFORM private.fac_financer_profil(essai.eleve(n,k));
END $$;
-- Recule les factures d'un mois : le mois a tourne.
CREATE FUNCTION pg_temp.tourner(n int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
  UPDATE public.factures_mensuelles SET mois = (mois - interval '1 month')::date, emise_le = emise_le - interval '25 days' WHERE profile_id = essai.eleve(n);
  ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
  UPDATE public.groupe_membres SET joined_at = joined_at - interval '1 month' WHERE student_id = essai.eleve(n);
  UPDATE private.factures_en_attente_enseignant SET depuis = depuis - interval '1 month', fini_le = fini_le - interval '25 days'
   WHERE facture_id IN (SELECT id FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n));
  UPDATE private.cl_affectations_enseignant SET affecte_le = affecte_le - interval '1 month'
   WHERE groupe_id IN (SELECT groupe_id FROM public.groupe_membres WHERE student_id = essai.eleve(n));
END $$;
CREATE TEMP TABLE prix AS SELECT 5500::bigint AS enfant;
-- Le prix depuis un instant, comme la facture le calcule.
CREATE FUNCTION pg_temp.part(n int, p_le timestamptz, p_prix bigint) RETURNS bigint LANGUAGE sql AS $$
  SELECT p_prix * count(*) FILTER (WHERE s.debut >= p_le) / count(*) FROM private.rch_seances_mois(essai.classe(n), essai.mois()) s $$;
SELECT essai.creer_foyer(n) FROM generate_series(1, 14) n;

-- 0. Reglage eteint : rien ne change, une classe sans enseignant n'est pas facturee.
SELECT pg_temp.regler(false);
SELECT essai.creer_eleve(1, 1, 'attente_classe', 'ordinaire');
SELECT pg_temp.vrai(NOT private.fac_emettre_facture(essai.eleve(1), essai.mois(), NULL) AND pg_temp.factures(1) IS NULL
  AND NOT EXISTS (SELECT 1 FROM pg_temp.avis(1)) AND pg_temp.attendus(1) = '[]', 'eteint : ni facture, ni avis, ni bandeau');

-- Avant l'allumage, l'apercu dit qui et combien ; l'allumage fait exactement cela. Foyer 15 : trois enfants, l'aine dans une classe
-- qui attend. 16 : prix particulier. 17 : offert. 18 : a jour. 19 : plus de creneau ce mois-ci. 20 : ancien mois sans cours.
SELECT essai.creer_foyer(n) FROM generate_series(15, 20) n;
SELECT essai.creer_eleve(15, 1, 'attente_classe', 'ordinaire'), essai.creer_eleve(15, 2, 'doit', 'ordinaire'), essai.creer_eleve(15, 3, 'attente_classe', 'ordinaire'),
  essai.creer_eleve(16, 1, 'attente_classe', 'special_500'), essai.creer_eleve(17, 1, 'attente_classe', 'offert'), essai.creer_eleve(18, 1, 'doit', 'ordinaire'),
  essai.creer_eleve(19, 1, 'attente_classe', 'ordinaire'), essai.creer_eleve(20, 1, 'doit', 'ordinaire');
SELECT essai.regler(18, 'cs_test_dixhuit'); RESET ROLE;
UPDATE public.groupe_membres SET joined_at = essai.mois() + interval '1 month' - interval '1 minute' WHERE student_id = essai.eleve(19);
SELECT pg_temp.tourner(20);
CREATE TEMP TABLE apercu AS SELECT * FROM private.fac_allumage_apercu();
SELECT pg_temp.regler(true);
CREATE TEMP TABLE reel AS SELECT DISTINCT (n.params ->> 'eleve_id')::uuid AS eleve_id, (n.params ->> 'montant_mineur')::bigint AS montant_mineur, n.params ->> 'devise' AS devise
  FROM public.notifications n WHERE n.evenement = 'paiement_relance' AND n.params ->> 'portee' = 'premier';
SELECT pg_temp.vrai(NOT EXISTS ((SELECT eleve_id, montant_mineur, devise FROM apercu WHERE prevenu) EXCEPT SELECT * FROM reel)
  AND NOT EXISTS (SELECT * FROM reel EXCEPT (SELECT eleve_id, montant_mineur, devise FROM apercu WHERE prevenu)) AND (SELECT count(*) FROM reel) = 7,
  'l''apercu et l''allumage disent la meme chose : ' || (SELECT string_agg(left(eleve_id::text, 8) || right(eleve_id::text, 2) || '=' || montant_mineur, ' ' ORDER BY eleve_id) FROM apercu WHERE prevenu)
  || ' / ' || (SELECT string_agg(left(eleve_id::text, 8) || right(eleve_id::text, 2) || '=' || montant_mineur, ' ' ORDER BY eleve_id) FROM reel));
SELECT pg_temp.vrai((SELECT mois FROM apercu WHERE eleve_id = essai.eleve(20)) = ARRAY[essai.mois()] AND pg_temp.factures(20) ~ '^m-:a_financer:5500 m0:a_financer:5500$'
  AND NOT EXISTS (SELECT 1 FROM apercu WHERE eleve_id IN (essai.eleve(17), essai.eleve(18))), 'l''ancien mois sans cours n''est pas compte ; offert et a jour absents');
-- 3 (relecture). L'ancien mois mis de cote : le bandeau et la page ne demandent que le mois en cours, et le paiement le regle, lui.
SELECT pg_temp.vrai(pg_temp.attendus(20) -> 0 -> 'mois' = jsonb_build_array(essai.mois()::text) AND (pg_temp.attendus(20) -> 0 -> 'montant' ->> 'mineur')::int = 5500, 'bandeau : le mois en cours seul');
SELECT essai.regler(20, 'cs_test_vingt'); RESET ROLE;
SELECT pg_temp.vrai(pg_temp.factures(20) = 'm-:a_financer:5500 m0:financee:5500' AND essai.solde(20) = 0 AND private.fac_etat_paiement(essai.eleve(20)) = 'paye'
  AND pg_temp.attendus(20) = '[]', 'le paiement regle le mois en cours, jamais l''ancien : ' || pg_temp.factures(20));
UPDATE public.app_config SET value = to_jsonb(now() - interval '9 days') WHERE key = 'paiement.premier_avant_cours_depuis';
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '20 days' WHERE profile_id = essai.eleve(20) AND mois < essai.mois();
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
SELECT private.fac_traiter_relances((essai.mois() + interval '20 days')::date);
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(20)) AND NOT private.fac_eleve_suspendu(essai.eleve(20)), 'neuf jours apres, sa porte reste ouverte');
SELECT pg_temp.regler(false); SELECT pg_temp.regler(true);

-- 1. L'allumage couvre la classe sans enseignant deja placee ; un placement neuf aussi.
SELECT pg_temp.vrai(pg_temp.du(1) > 0 AND (SELECT count(*) FROM pg_temp.avis(1)) = 1, 'allume : la famille deja placee est prevenue une fois');
SELECT essai.creer_eleve(n, 1, 'attente_classe', CASE n WHEN 4 THEN 'special_980' WHEN 5 THEN 'offert' ELSE 'ordinaire' END) FROM generate_series(2, 8) n;
SELECT pg_temp.vrai((SELECT count(*) FROM pg_temp.avis(2)) = 1
  AND (SELECT params ->> 'eleve_prenom' = 'Eleve2_1' AND (params ->> 'montant_mineur')::bigint = pg_temp.du(2) AND params ->> 'devise' = 'USD'
         AND (params ->> 'attend_enseignant')::boolean AND params ->> 'limite_local' IS NOT NULL AND params ->> 'fuseau' = 'Europe/Paris'
         AND params -> 'creneau' -> 'jours' = '[3]' AND params -> 'creneau' -> 'heures_locales' = '[9]' FROM pg_temp.avis(2)),
  'un avis : l''eleve, la somme, le jour, l''heure, la date limite');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire IN (SELECT essai.eleve(n) FROM generate_series(1, 8) n)
  AND (evenement = 'paiement_relance' OR params ? 'montant_mineur')), 'l''enfant ne lit rien de l''argent');
SELECT pg_temp.vrai(pg_temp.du(5) = 0 AND NOT EXISTS (SELECT 1 FROM pg_temp.avis(5)) AND pg_temp.attendus(5) = '[]', 'acces offert : rien');
-- L'avis de la classe ne part pas en plus, pour le payeur seulement.
INSERT INTO public.notifications (destinataire, evenement, params, destination) VALUES
  (essai.titulaire(2), 'classe_validee', jsonb_build_object('groupe_id', essai.classe(2)), '/tuteur'),
  (essai.titulaire(2), 'classe_validee', jsonb_build_object('groupe_id', essai.classe(3)), '/tuteur'),
  (essai.titulaire(5), 'classe_validee', jsonb_build_object('groupe_id', essai.classe(5)), '/tuteur'),
  (essai.eleve(2), 'eleve_inscrit', jsonb_build_object('groupe_id', essai.classe(2)), '/eleve');
SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement IN ('classe_validee', 'classe_creee', 'eleve_inscrit')
    AND destinataire = essai.titulaire(2) AND params ->> 'groupe_id' = essai.classe(2)::text) = 0
  AND (SELECT count(*) FROM public.notifications WHERE evenement = 'classe_validee' AND destinataire IN (essai.titulaire(2), essai.titulaire(5))) = 2
  AND EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'eleve_inscrit' AND destinataire = essai.eleve(2)),
  'un seul avis par classe au payeur ; l''autre classe, l''acces offert et l''enfant gardent le leur');
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants c WHERE c.modele = 'paiement_relance'
  AND c.donnees ->> 'eleve_id' = essai.eleve(2)::text AND c.destinataire_profil = essai.titulaire(2)) = 1, 'et un courriel');

-- 2. Pendant l'attente, les trois jours passent et rien ne se ferme.
UPDATE public.app_config SET value = to_jsonb(now() - interval '9 days') WHERE key = 'paiement.premier_avant_cours_depuis';
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '9 days' WHERE profile_id IN (essai.eleve(2), essai.eleve(7));
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
SELECT private.fac_traiter_relances((essai.mois() + interval '20 days')::date);
SELECT pg_temp.vrai(private.acces_paye(essai.eleve(2)) AND NOT private.fac_eleve_suspendu(essai.eleve(2))
  AND NOT (pg_temp.attendus(2) -> 0 ->> 'ferme')::boolean
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'acces_suspendu_paiement' AND destinataire = essai.titulaire(2)),
  'aucun cours n''existe : rien n''est ferme, rien ne le dit');
SELECT pg_temp.enseignant(7, 1);
SELECT pg_temp.vrai((SELECT teacher_id IS NOT NULL FROM public.groupes WHERE id = essai.classe(7)) AND private.acces_paye(essai.eleve(7))
  AND (pg_temp.attendus(7) = '[]' OR (pg_temp.attendus(7) -> 0 ->> 'limite')::timestamptz > now() + interval '71 hours'),
  'l''enseignant s''affecte sans paiement ; les trois jours repartent de son arrivee');
SELECT private.fac_traiter_relances((essai.mois() + interval '20 days')::date);
SELECT pg_temp.vrai(NOT private.fac_eleve_suspendu(essai.eleve(7)), 'la tache du matin n''y coupe pas non plus');
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '4 days' WHERE profile_id = essai.eleve(7);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
UPDATE private.factures_en_attente_enseignant SET fini_le = now() - interval '4 days' WHERE fini_le IS NOT NULL;
SELECT pg_temp.vrai(NOT private.acces_paye(essai.eleve(7)) OR pg_temp.factures(7) ~ 'm0:financee:0 m\+:a_financer', 'quatre jours apres, l''entree est fermee');

-- 3. Paye, puis l'enseignant arrive au milieu du mois : l'ecart reste au solde, une seule fois.
SELECT essai.regler(3, 'cs_test_trois');
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.du(3) = 0 AND essai.solde(3) = 0 AND essai.offre(3) = 'rien a payer' AND pg_temp.attendus(3) = '[]', 'paye : plus rien n''est propose');
CREATE TEMP TABLE avant AS SELECT total_mineur AS t FROM public.factures_mensuelles WHERE profile_id = essai.eleve(3) AND statut = 'financee';
SELECT pg_temp.enseignant(3, 1, essai.mois() + interval '15 days');
SELECT pg_temp.vrai((SELECT total_mineur FROM public.factures_mensuelles WHERE profile_id = essai.eleve(3) AND statut = 'financee')
    = pg_temp.part(3, essai.mois() + interval '15 days', 5500)
  AND essai.solde(3) = (SELECT t FROM avant) - pg_temp.part(3, essai.mois() + interval '15 days', 5500) AND essai.solde(3) > 0,
  'la facture repart du jour de l''enseignant, l''ecart est au solde : ' || pg_temp.factures(3));
CREATE TEMP TABLE apres AS SELECT essai.solde(3) AS s, pg_temp.factures(3) AS f;
SELECT private.fac_refaire_apres_attente(essai.eleve(3)), private.fac_emettre_facture(essai.eleve(3), essai.mois(), NULL);
UPDATE private.cl_affectations_enseignant SET affecte_le = essai.mois() + interval '25 days' WHERE groupe_id = essai.classe(3);
SELECT private.fac_refaire_apres_attente(essai.eleve(3));
SELECT pg_temp.vrai(essai.solde(3) = (SELECT s FROM apres) AND pg_temp.factures(3) = (SELECT f FROM apres), 'rejoue, ou enseignant change : aucun second credit');
SELECT pg_temp.vrai((SELECT private.fac_argent_inutilise(a.commande_id, a.profile_id) <= (SELECT s FROM apres)
  FROM public.commandes_recharge_allocations a WHERE a.profile_id = essai.eleve(3)), 'remboursement : au plus ce qui reste au solde, jamais deux fois');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.audit_logs WHERE action = 'facture_attente_enseignant_refaite'), 'au journal');
-- Un prix particulier : jamais plus que ce qui a ete paye.
SELECT pg_temp.vrai(pg_temp.du(4) BETWEEN 1 AND 200, 'prix particulier : ' || pg_temp.factures(4));
SELECT pg_temp.enseignant(4, 1, essai.mois() + interval '15 days');
SELECT pg_temp.vrai(essai.solde(4) = 0 AND (SELECT count(*) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(4) AND statut <> 'annulee') = 1,
  'impaye : la facture baisse, rien n''est credite : ' || pg_temp.factures(4));
SELECT pg_temp.enseignant(5, 1, essai.mois() + interval '15 days');
SELECT pg_temp.vrai(essai.solde(5) = 0, 'acces offert : aucun credit');

-- 4. Le mois entier passe sans enseignant.
SELECT essai.regler(6, 'cs_test_six'); RESET ROLE;
CREATE TEMP TABLE six AS SELECT total_mineur AS t FROM public.factures_mensuelles WHERE profile_id = essai.eleve(6) AND statut = 'financee';
SELECT pg_temp.tourner(6), pg_temp.tourner(8);
SELECT private.fac_emettre_facture(essai.eleve(6), essai.mois(), NULL), private.fac_emettre_facture(essai.eleve(6), essai.suivant(), NULL),
       private.fac_emettre_facture(essai.eleve(8), essai.suivant(), NULL);
SELECT pg_temp.vrai(pg_temp.factures(6) !~ 'm0|m\+' AND pg_temp.du(6) = 0, 'mois d''attente paye : aucun second mois demande');
SELECT pg_temp.vrai(pg_temp.factures(8) !~ 'm\+', 'impaye : jamais deux mois a la fois');
SELECT private.fac_emettre_facture(essai.eleve(8), essai.mois(), NULL);
SELECT pg_temp.vrai(pg_temp.factures(8) ~ 'm-:annulee' AND (SELECT count(*) = 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(8) AND statut = 'a_financer'),
  'impaye : le mois sans cours s''efface devant le nouveau : ' || pg_temp.factures(8));
SELECT pg_temp.enseignant(6, 1);
SELECT pg_temp.vrai(pg_temp.factures(6) ~ 'm-:annulee' AND pg_temp.factures(6) ~ 'm0:financee'
  AND essai.solde(6) + (SELECT sum(total_mineur) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(6) AND statut = 'financee') = (SELECT t FROM six),
  'l''enseignant arrive : tout le mois paye sert au mois des cours : ' || pg_temp.factures(6));

-- 5. Fratrie : chacun son avis ; plus de creneau ce mois-ci : le mois suivant.
SELECT essai.creer_eleve(9, k, 'attente_classe', 'ordinaire') FROM generate_series(1, 2) k;
SELECT pg_temp.vrai((SELECT count(DISTINCT params ->> 'eleve_id') FROM pg_temp.avis(9)) = 2 AND jsonb_array_length(pg_temp.attendus(9)) = 2, 'deux enfants : deux avis, deux lignes');
SELECT essai.creer_eleve(10, 1, 'attente_classe', 'ordinaire');
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET statut = 'annulee', annulee_le = now() WHERE profile_id = essai.eleve(10);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
UPDATE public.groupe_membres SET joined_at = essai.mois() + interval '1 month' - interval '1 minute' WHERE student_id = essai.eleve(10);
SELECT pg_temp.vrai(private.fac_demander_premier(essai.eleve(10)) AND pg_temp.factures(10) ~ 'm0:financee:0 m\+:a_financer:5500', 'plus aucun creneau : le mois suivant, entier : ' || pg_temp.factures(10));

-- 6. Deux classes, dont une qui a son enseignant : l'eleve n'attend pas. Transfert vers une classe qui en a un.
SELECT essai.creer_eleve(11, 1, 'attente_classe', 'ordinaire'); SELECT essai.regler(11, 'cs_test_onze'); RESET ROLE;
SELECT essai.creer_eleve(12, 1, 'doit', 'ordinaire');
SELECT pg_temp.vrai(private.cl_eleve_attend(essai.eleve(11)) AND NOT private.cl_eleve_attend(essai.eleve(12)), 'qui attend');
UPDATE public.groupe_membres SET left_at = now(), left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id = essai.eleve(11);
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES (essai.classe(12), essai.eleve(11), essai.mois() + interval '15 days');
SELECT pg_temp.vrai((SELECT total_mineur FROM public.factures_mensuelles WHERE profile_id = essai.eleve(11) AND statut = 'financee')
    = pg_temp.part(12, essai.mois() + interval '15 days', 5500) AND essai.solde(11) > 0, 'transfert : seuls les cours de la nouvelle classe comptent : ' || pg_temp.factures(11));

-- 7. L'allumage ne reclame pas un ancien mois sans cours ; un ancien mois avec cours, si.
SELECT pg_temp.regler(false);
SELECT essai.creer_eleve(n, 1, 'doit', 'ordinaire') FROM generate_series(13, 14) n;
SELECT pg_temp.tourner(13), pg_temp.tourner(14);
CREATE FUNCTION pg_temp.cours(n int, p_le timestamptz) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.sessions DISABLE TRIGGER USER;
  INSERT INTO public.sessions (groupe_id, teacher_id, started_at, ended_at, status, session_type)
  VALUES (essai.classe(n), essai.prof(n), p_le, p_le + interval '1 hour', 'ended', 'child');
  ALTER TABLE public.sessions ENABLE TRIGGER USER;
END $$;
SELECT pg_temp.cours(14, essai.mois() - interval '10 days');
SELECT pg_temp.vrai((SELECT array_agg(eleve_id) FROM private.fac_impayes_sans_cours() WHERE eleve_id IN (essai.eleve(13), essai.eleve(14))) = ARRAY[essai.eleve(13)], 'reconnu : un seul mois sans cours');
SELECT pg_temp.regler(true);
SELECT pg_temp.vrai((SELECT (params ->> 'montant_mineur')::int FROM pg_temp.avis(13)) = 5500 AND (SELECT (params ->> 'montant_mineur')::int FROM pg_temp.avis(14)) = 11000
  AND (SELECT (payload ->> 'sans_cours')::int FROM public.audit_logs WHERE action = 'premier_paiement_allume' ORDER BY id DESC LIMIT 1) >= 1,
  'l''avis dit le seul mois en cours ; un mois ou un cours a ete donne reste du');

-- Les vieux mois, et celui d'une ancienne classe fermee, annules a la main avec leur phrase : l'allumage ne demande alors que
-- le mois en cours, depuis l'entree dans la classe d'aujourd'hui.
SELECT pg_temp.regler(false);
DO $$ BEGIN PERFORM private.fac_annuler_attente(id, 'essai') FROM public.factures_mensuelles WHERE profile_id = essai.eleve(13) AND mois = essai.mois() AND statut = 'a_financer'; END $$;
DELETE FROM public.notifications WHERE destinataire = essai.titulaire(13);
UPDATE public.groupe_membres SET left_at = essai.mois() - interval '3 days', left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id = essai.eleve(13);
INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur)
VALUES (essai.eleve(13), essai.foyer(13), essai.mois(), (private.fac_politique_au(essai.mois())).version, 'USD', 1, '[]', 5500);
INSERT INTO public.groupes (id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, etat)
VALUES (essai.classe(13, 2), 'enfant', 5, 'Nouvelle classe', 2, 9, 'Europe/Paris', 'en_attente_enseignant');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES (essai.classe(13, 2), essai.eleve(13), essai.mois() + interval '15 days');
WITH a AS (
  UPDATE public.factures_mensuelles
     SET statut = 'annulee', annulee_le = clock_timestamp(), annulee_par = 'a0000000-0000-4000-8000-000000000001', motif_annulation = 'essai'
   WHERE profile_id = essai.eleve(13) AND statut = 'a_financer' AND mois IN ((essai.mois() - interval '1 month')::date, essai.mois())
  RETURNING id, mois, total_mineur)
SELECT mois, total_mineur, public.log_sensitive_access('facture_annulee_direction', 'factures_mensuelles', id::text,
         jsonb_build_object('mois', mois, 'montant_mineur', total_mineur)) FROM a;
SELECT pg_temp.vrai((SELECT count(*) FROM public.audit_logs WHERE action = 'facture_annulee_direction') = 2, 'deux factures annulees, au journal');
SELECT pg_temp.regler(true);
SELECT pg_temp.vrai((SELECT count(*) FROM pg_temp.avis(13)) = 1
  AND (SELECT array_agg(mois) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(13) AND statut = 'a_financer') = ARRAY[essai.mois()]
  AND pg_temp.du(13) = (SELECT 5500 * count(*) FILTER (WHERE s.debut >= essai.mois() + interval '15 days') / count(*)
                          FROM private.rch_seances_mois(essai.classe(13, 2), essai.mois()) s),
  'vieux mois annules : seul le mois en cours, depuis la nouvelle classe : ' || pg_temp.factures(13));

-- RELECTURE DU 01/01/2027, point par point (le 3 est plus haut).
SELECT essai.creer_foyer(n) FROM generate_series(21, 40) n;
-- 1. L'enseignant arrive avant tout cours manque : le mois suivant, le mois donne reste du, ou paye. Un second enseignant n'y change rien.
SELECT essai.creer_eleve(n, 1, 'attente_classe', 'ordinaire') FROM generate_series(21, 22) n;
SELECT essai.regler(22, 'cs_test_p1'); RESET ROLE;
SELECT pg_temp.enseignant(n, 1, essai.mois()::timestamptz - interval '1 day') FROM generate_series(21, 22) n;
SELECT pg_temp.vrai(pg_temp.factures(21) = 'm0:a_financer:5500' AND pg_temp.factures(22) = 'm0:financee:5500', '1 : aucun cours manque, rien a refaire');
SELECT pg_temp.cours(n, essai.mois() + interval '2 days') FROM generate_series(21, 22) n;
SELECT pg_temp.tourner(21), pg_temp.tourner(22);
UPDATE public.sessions SET started_at = started_at - interval '1 month', ended_at = ended_at - interval '1 month' WHERE groupe_id IN (essai.classe(21), essai.classe(22));
SELECT private.fac_emettre_facture(essai.eleve(n), essai.mois(), NULL) FROM generate_series(21, 22) n;
SELECT pg_temp.vrai(pg_temp.factures(21) = 'm-:a_financer:5500 m0:a_financer:5500', '1, impaye, le mois suivant : la dette reste : ' || pg_temp.factures(21));
SELECT pg_temp.vrai(pg_temp.factures(22) = 'm-:financee:5500 m0:a_financer:5500' AND essai.solde(22) = 0, '1, paye, le mois suivant : aucun mois gratuit : ' || pg_temp.factures(22));
UPDATE private.cl_affectations_enseignant SET affecte_le = essai.mois() + interval '20 days' WHERE groupe_id IN (essai.classe(21), essai.classe(22));
SELECT private.fac_refaire_apres_attente(essai.eleve(21)), private.fac_refaire_apres_attente(essai.eleve(22));
SELECT private.fac_emettre_facture(essai.eleve(n), essai.mois(), NULL) FROM generate_series(21, 22) n;
SELECT pg_temp.vrai(pg_temp.factures(21) = 'm-:a_financer:5500 m0:a_financer:5500' AND pg_temp.factures(22) = 'm-:financee:5500 m0:a_financer:5500', '1 : un second enseignant ne credite rien');

-- 2. La classe ferme, ou l'eleve en sort, avant tout cours : rien n'est plus demande, ni relance, ni acces coupe. Paye : rien ne bouge.
SELECT essai.creer_eleve(n, 1, 'attente_classe', 'ordinaire') FROM generate_series(23, 27) n;
SELECT essai.regler(25, 'cs_test_p2'); RESET ROLE;
SELECT pg_temp.enseignant(26, 1, essai.mois()::timestamptz - interval '1 day'); SELECT pg_temp.cours(26, essai.mois() + interval '1 day');
SELECT pg_temp.enseignant(27, 1, essai.mois() + interval '15 days');
CREATE FUNCTION pg_temp.sortir(n int, p_fermer boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  UPDATE public.groupe_membres SET left_at = essai.mois() + interval '27 days', left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id = essai.eleve(n);
  IF p_fermer THEN
    UPDATE public.groupes SET ended_at = essai.mois() + interval '27 days', ended_by = 'a0000000-0000-4000-8000-000000000001', end_reason = 'essai' WHERE id = essai.classe(n);
  END IF;
END $$;
SELECT pg_temp.sortir(n, n <> 24) FROM generate_series(23, 27) n;
SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.vrai(pg_temp.factures(23) = 'm0:annulee:5500' AND pg_temp.factures(24) = 'm0:annulee:5500', '2 : classe fermee, ou eleve retire, avant tout cours : facture annulee');
SELECT pg_temp.vrai(pg_temp.factures(25) = 'm0:financee:5500', '2 : ce qui est paye ne bouge pas (remboursement existant)');
SELECT pg_temp.vrai(pg_temp.factures(26) = 'm0:a_financer:5500', '2 : un cours donne : la facture reste due');
SELECT pg_temp.vrai(pg_temp.du(27) = 0, '2 : enseignant arrive, mais aucun cours : rien n''est du : ' || pg_temp.factures(27));
SELECT private.fac_emission_planifiee(private.fac_aujourdhui()), private.fac_traiter_relances((essai.mois() + interval '20 days')::date);
SELECT pg_temp.vrai(pg_temp.du(23) = 0 AND pg_temp.du(24) = 0 AND pg_temp.du(27) = 0 AND NOT EXISTS (SELECT 1 FROM public.notifications
  WHERE evenement = 'acces_suspendu_paiement' AND destinataire IN (essai.titulaire(23), essai.titulaire(24), essai.titulaire(27))), '2 : le lendemain, rien ne renait, rien n''est coupe');

-- 6. Deux enfants dans la meme classe, l'un a l'acces offert : l'annonce de la classe reste ; les deux payants : un avis chacun, pas plus.
SELECT essai.creer_eleve(28, 1, 'attente_classe', 'ordinaire'), essai.creer_eleve(28, 2, 'demande', 'offert'), essai.creer_eleve(29, 1, 'attente_classe', 'ordinaire'), essai.creer_eleve(29, 2, 'demande', 'ordinaire');
SET CONSTRAINTS ALL IMMEDIATE;
DELETE FROM public.notifications WHERE destinataire IN (essai.titulaire(28), essai.titulaire(29));
SELECT private.fac_notifier_premier(essai.eleve(n), private.fac_premier_params(essai.eleve(n))) FROM generate_series(28, 29) n;
UPDATE public.groupe_membres SET joined_at = now() WHERE student_id IN (essai.eleve(28), essai.eleve(29));
SET CONSTRAINTS ALL DEFERRED;
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (essai.classe(28), essai.eleve(28, 2)), (essai.classe(29), essai.eleve(29, 2));
INSERT INTO public.notifications (destinataire, evenement, params, destination)
SELECT essai.titulaire(n), 'classe_creee', jsonb_build_object('groupe_id', essai.classe(n)), '/tuteur' FROM generate_series(28, 29) n;
INSERT INTO public.notifications (destinataire, evenement, params, destination)
SELECT essai.titulaire(28), 'tout_est_pret', jsonb_build_object('groupe_id', essai.classe(28), 'eleve_id', essai.eleve(28, k)), '/tuteur' FROM generate_series(1, 2) k;
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'classe_creee' AND destinataire = essai.titulaire(28)) = 1
  AND (SELECT array_agg(params ->> 'eleve_id') FROM public.notifications WHERE evenement = 'tout_est_pret' AND destinataire = essai.titulaire(28)) = ARRAY[essai.eleve(28, 2)::text]
  AND (SELECT count(*) FROM pg_temp.avis(28)) = 1, '6 : l''enfant a l''acces offert garde son annonce');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'classe_creee' AND destinataire = essai.titulaire(29)) AND (SELECT count(*) FROM pg_temp.avis(29)) = 2,
  '6 : deux payants : deux avis de paiement, aucun de plus');

-- 7. Un eleve a jour passe dans une classe sans enseignant : seuls les creneaux passes sans enseignant sont credites, ce mois-ci et le suivant.
SELECT essai.creer_eleve(n, 1, 'doit', 'ordinaire') FROM generate_series(30, 32) n;
SELECT essai.regler(30, 'cs_test_p7a'), essai.regler(31, 'cs_test_p7b'); RESET ROLE;
SELECT essai.creer_foyer(n + 21) FROM generate_series(30, 32) n;
SELECT essai.creer_eleve(n + 21, 1, 'attente_classe', 'ordinaire') FROM generate_series(30, 32) n;
CREATE FUNCTION pg_temp.passer(n int, k int, p_le timestamptz) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  SET CONSTRAINTS ALL DEFERRED;
  UPDATE public.groupe_membres SET left_at = p_le, left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id = essai.eleve(n);
  INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES (essai.classe(k), essai.eleve(n), p_le);
  SET CONSTRAINTS ALL IMMEDIATE;
END $$;
SELECT pg_temp.passer(n, n + 21, essai.mois() + interval '8 days') FROM generate_series(30, 32) n;
SELECT pg_temp.vrai(pg_temp.factures(30) = 'm0:financee:5500' AND pg_temp.attendus(30) = '[]' AND essai.offre(30) = 'rien a payer', '7 : rien n''est redemande pendant l''attente');
CREATE FUNCTION pg_temp.manques(k int, p_de timestamptz, p_a timestamptz) RETURNS bigint LANGUAGE sql AS $$
  SELECT ceil(5500::numeric * count(*) FILTER (WHERE s.debut >= p_de AND s.debut < p_a) / count(*))::bigint FROM private.rch_seances_mois(essai.classe(k), essai.mois()) s $$;
SELECT pg_temp.enseignant(51, 1, essai.mois() + interval '22 days'); SELECT private.fac_emettre_facture(essai.eleve(30), essai.mois(), NULL);
SELECT pg_temp.vrai(essai.solde(30) = pg_temp.manques(51, essai.mois() + interval '8 days', essai.mois() + interval '22 days') AND essai.solde(30) BETWEEN 1 AND 5499
  AND pg_temp.factures(30) = 'm0:annulee:5500 m0:financee:' || (5500 - essai.solde(30)), '7, paye : les seuls creneaux sans enseignant : ' || pg_temp.factures(30));
SELECT private.fac_emettre_facture(essai.eleve(30), essai.mois(), NULL), private.fac_refaire_apres_attente(essai.eleve(30));
SELECT pg_temp.vrai(essai.solde(30) = pg_temp.manques(51, essai.mois() + interval '8 days', essai.mois() + interval '22 days'), '7 : une seule fois');
SELECT pg_temp.enseignant(53, 1, essai.mois() + interval '22 days'); SELECT private.fac_emettre_facture(essai.eleve(32), essai.mois(), NULL);
SELECT pg_temp.vrai(essai.solde(32) = 0 AND pg_temp.du(32) = 5500 - pg_temp.manques(53, essai.mois() + interval '8 days', essai.mois() + interval '22 days'), '7, impaye : la facture baisse : ' || pg_temp.factures(32));
-- Le mois tourne pendant l'attente : le mois neuf n'est pas demande ; a l'arrivee, chaque mois perd ses creneaux manques.
SELECT pg_temp.tourner(31);
SELECT private.fac_emission_planifiee(private.fac_aujourdhui());
SELECT pg_temp.vrai(pg_temp.factures(31) = 'm-:financee:5500', '7 : le mois tourne, rien de plus n''est demande : ' || pg_temp.factures(31));
SELECT pg_temp.enseignant(52, 1, essai.mois() + interval '9 days'); SELECT private.fac_emettre_facture(essai.eleve(31), essai.mois(), NULL);
SELECT pg_temp.vrai(pg_temp.factures(31) ~ '^m-:annulee:5500 m-:financee:[1-9][0-9]* m0:' AND (SELECT total_mineur FROM public.factures_mensuelles WHERE profile_id = essai.eleve(31) AND mois = essai.mois() AND statut <> 'annulee')
    = 5500 - pg_temp.manques(52, essai.mois(), essai.mois() + interval '9 days'), '7, sur deux mois : ' || pg_temp.factures(31));
SELECT pg_temp.vrai(5500 = essai.solde(31) + (SELECT sum(total_mineur) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(31) AND statut = 'financee'), '7 : pas un centime cree ni perdu');

-- Des cours suivis sans payer, puis une classe sans enseignant : quand le mois tourne, ce mois reste du ; a l'arrivee de
-- l'enseignant, il ne perd que ses creneaux passes sans lui. Jamais deux mois a la fois pendant l'attente (20261226401700).
SELECT essai.creer_foyer(n) FROM generate_series(61, 62) n;
SELECT essai.creer_eleve(61, 1, 'doit', 'ordinaire'), essai.creer_eleve(62, 1, 'attente_classe', 'ordinaire');
SELECT pg_temp.cours(61, essai.mois() + interval '2 days');
SELECT pg_temp.passer(61, 62, essai.mois() + interval '8 days');
SELECT pg_temp.tourner(61);
UPDATE public.sessions SET started_at = started_at - interval '1 month', ended_at = ended_at - interval '1 month' WHERE groupe_id = essai.classe(61) AND status = 'ended';
SELECT private.fac_emission_planifiee(private.fac_aujourdhui());
SELECT private.fac_emettre_facture(essai.eleve(61), essai.mois(), NULL), private.fac_emettre_facture(essai.eleve(61), essai.suivant(), NULL);
SELECT pg_temp.vrai(pg_temp.factures(61) = 'm-:a_financer:5500' AND (pg_temp.attendus(61) -> 0 -> 'montant' ->> 'mineur')::int = 5500,
  '7 : des cours donnes, ce mois reste du, et lui seul : ' || pg_temp.factures(61));
SELECT pg_temp.enseignant(62, 1, essai.mois() + interval '9 days'); SELECT private.fac_emettre_facture(essai.eleve(61), essai.mois(), NULL);
SELECT pg_temp.vrai((SELECT total_mineur FROM public.factures_mensuelles WHERE profile_id = essai.eleve(61) AND mois < essai.mois() AND statut = 'a_financer')
    = (SELECT 5500 - ceil(5500::numeric * count(*) FILTER (WHERE s.debut >= m.joined_at) / count(*))
         FROM private.rch_seances_mois(essai.classe(62), (essai.mois() - interval '1 month')::date) s,
              (SELECT joined_at FROM public.groupe_membres WHERE student_id = essai.eleve(61) AND left_at IS NULL) m),
  '7 : a l''arrivee de l''enseignant, il ne perd que les creneaux manques : ' || pg_temp.factures(61));
SELECT pg_temp.vrai((SELECT total_mineur FROM public.factures_mensuelles WHERE profile_id = essai.eleve(61) AND mois = essai.mois() AND statut = 'a_financer')
    = 5500 - pg_temp.manques(62, essai.mois(), essai.mois() + interval '9 days'), '7 : le mois en cours est alors demande, sans les creneaux manques');
-- Le meme, qui paie pendant l'attente : rien d'autre n'est demande avant l'enseignant, puis le seul mois des cours.
SELECT essai.creer_foyer(n) FROM generate_series(63, 64) n;
SELECT essai.creer_eleve(63, 1, 'doit', 'ordinaire'), essai.creer_eleve(64, 1, 'attente_classe', 'ordinaire');
SELECT pg_temp.cours(63, essai.mois() + interval '2 days');
SELECT pg_temp.passer(63, 64, essai.mois() + interval '8 days');
SELECT pg_temp.tourner(63);
UPDATE public.sessions SET started_at = started_at - interval '1 month', ended_at = ended_at - interval '1 month' WHERE groupe_id = essai.classe(63) AND status = 'ended';
SELECT private.fac_emettre_facture(essai.eleve(63), essai.mois(), NULL);
SELECT essai.regler(63, 'cs_test_un_mois'); RESET ROLE;
SELECT private.fac_emettre_facture(essai.eleve(63), essai.mois(), NULL);
SELECT pg_temp.vrai(pg_temp.factures(63) = 'm-:financee:5500' AND pg_temp.attendus(63) = '[]' AND essai.offre(63) = 'rien a payer', '7 : ce mois paye pendant l''attente, rien d''autre n''est demande');
SELECT pg_temp.enseignant(64, 1, essai.mois() + interval '9 days'); SELECT private.fac_emettre_facture(essai.eleve(63), essai.mois(), NULL);
SELECT pg_temp.vrai((SELECT sum(total_mineur) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(63) AND statut = 'financee') + essai.solde(63) = 5500
  AND (SELECT count(*) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(63) AND mois = essai.mois() AND statut <> 'annulee') = 1, '7 : puis le mois en cours, et pas un centime perdu : ' || pg_temp.factures(63));

-- 8. Allume, puis eteint : ce qui est note en attente reste protege, et credite a l'arrivee de l'enseignant.
SELECT essai.creer_eleve(n, 1, 'attente_classe', 'ordinaire') FROM generate_series(33, 34) n;
SELECT essai.regler(34, 'cs_test_p8'); RESET ROLE;
SELECT pg_temp.regler(false);
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '15 days' WHERE profile_id = essai.eleve(33);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;
SELECT private.fac_traiter_relances((essai.mois() + interval '20 days')::date);
SELECT private.fac_traiter_relances((essai.mois() + interval '27 days')::date);
SELECT pg_temp.vrai(NOT private.fac_eleve_suspendu(essai.eleve(33)) AND private.acces_paye(essai.eleve(33)) AND essai.offre(34) = 'rien a payer', '8 : eteint, ni coupure, ni second paiement propose');
SELECT pg_temp.enseignant(34, 1, essai.mois() + interval '15 days');
SELECT pg_temp.vrai(essai.solde(34) = 5500 - pg_temp.part(34, essai.mois() + interval '15 days', 5500) AND essai.solde(34) > 0, '8 : eteint, le credit arrive quand meme');
SELECT pg_temp.sortir(33, true); SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.vrai(pg_temp.du(33) = 0, '8 : eteint, la classe ferme : rien n''est du');
SELECT pg_temp.regler(true);

-- 9. Deux mois payables d'un coup : le mois d'attente n'est jamais compte deux fois.
INSERT INTO public.app_config (key, value) VALUES ('paiement.mois_max', '2') ON CONFLICT (key) DO UPDATE SET value = '2';
SELECT essai.creer_eleve(35, 1, 'attente_classe', 'ordinaire');
SELECT pg_temp.vrai(private.rch_mois_max() = 2 AND (SELECT array_agg(montant) FROM private.rch_options(essai.eleve(35))) = ARRAY[5500::bigint], '9 : un seul montant propose, 55');
SELECT essai.regler(35, 'cs_test_p9'); RESET ROLE;
SELECT pg_temp.vrai(pg_temp.factures(35) = 'm0:financee:5500' AND essai.solde(35) = 0 AND NOT EXISTS (SELECT 1 FROM private.rch_options(essai.eleve(35))), '9 : paye, plus rien n''est propose');
UPDATE public.app_config SET value = '1' WHERE key = 'paiement.mois_max';

-- La somme va au titulaire seul ; le second adulte garde l'avis de la classe.
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'paiement_relance' AND params ->> 'portee' = 'premier' AND destinataire IN (SELECT essai.second(n) FROM generate_series(1, 60) n)),
  'aucun avis de premier paiement au second adulte');
ROLLBACK;
