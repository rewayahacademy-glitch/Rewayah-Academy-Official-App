-- LES LIVRES RESTENT OUVERTS (directeur, 01/01/2027 ; 20261226401900) : un impaye ferme l'entree en cours, jamais un livre.
-- Ce scenario echoue si un livre redevient ferme pour impaye, ou si l'appareil de l'enfant n'a pas la liste de son parent.
\set ON_ERROR_STOP on
BEGIN;
\ir _paiement_fixtures.sql
CREATE FUNCTION pg_temp.vrai(p boolean, l text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', l; END IF; RAISE NOTICE 'OK %', l; END $$;

-- Les cinq livres de classe, ouverts aux inscrits comme en production, et le Coran.
INSERT INTO auth.users(id,email) VALUES ('a1000000-0000-4000-8000-000000000001','direction-livres@test.invalid');
INSERT INTO public.profiles(id,immutable_id,role,first_name,last_name,account_status,gender)
VALUES ('a1000000-0000-4000-8000-000000000001','LO-ADM-0001','admin','Direction','LO','active','female');
SELECT app_private.library_semer_coran(), app_private.library_semer_livres_classe();
\ir ../migrations/20261226280100_livres_de_classe_ouverts.sql

-- Ce que la personne connectee lit : la liste, la table, chaque livre par son identifiant, et la reprise. Quatre portes, une reponse.
CREATE FUNCTION pg_temp.lus() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_liste text; v_table text; v_un text;
BEGIN
  SET LOCAL ROLE authenticated;
  SELECT coalesce(string_agg(x ->> 'title', ' | ' ORDER BY x ->> 'id'), 'rien') INTO v_liste FROM jsonb_array_elements(public.bibliotheque_catalogue_lecteur()) x;
  SELECT coalesce(string_agg(r.title, ' | ' ORDER BY r.id::text), 'rien') INTO v_table FROM public.library_resource r;
  RESET ROLE;
  SELECT coalesce(string_agg(r.title, ' | ' ORDER BY r.id::text), 'rien') INTO v_un FROM public.library_resource r WHERE private.n4_ressource_lisible(r.id);
  IF v_liste <> v_table OR v_liste <> v_un THEN RAISE EXCEPTION 'ROUGE : liste %, table %, un par un %', v_liste, v_table, v_un; END IF;
  RETURN v_liste;
END $$;
CREATE FUNCTION pg_temp.chez_eleve(n int, k int DEFAULT 1) RETURNS text LANGUAGE plpgsql AS $$
BEGIN PERFORM essai.qui(essai.eleve(n,k), 'student', essai.foyer(n)); RETURN pg_temp.lus(); END $$;
CREATE FUNCTION pg_temp.chez_parent(n int) RETURNS text LANGUAGE plpgsql AS $$
BEGIN PERFORM essai.qui(essai.titulaire(n), 'guardian', essai.foyer(n)); RETURN pg_temp.lus(); END $$;
CREATE FUNCTION pg_temp.acces(n int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; BEGIN PERFORM essai.qui(essai.eleve(n), 'student', essai.foyer(n));
  SET LOCAL ROLE authenticated; v := public.mon_acces(); RESET ROLE; RETURN v; END $$;
CREATE TEMP TABLE tous AS SELECT string_agg(title, ' | ' ORDER BY id::text) AS t, count(*) AS n FROM public.library_resource;
SELECT pg_temp.vrai(n = 6, 'six livres : ' || t) FROM tous;

-- 1 coupe ; 2 premier paiement en retard ; 3 a jour ; 4 sans classe ; 5 adulte coupe ; 6 attend son enseignant ; 7 aucun eleve.
INSERT INTO public.app_config (key, value) VALUES ('paiement.premier_avant_cours', 'true'::jsonb) ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
SELECT essai.creer_foyer(n) FROM generate_series(1, 7) n;
SELECT essai.creer_eleve(1, 1, 'doit', 'ordinaire'), essai.creer_eleve(2, 1, 'doit', 'ordinaire'), essai.creer_eleve(3, 1, 'a_jour', 'ordinaire'),
  essai.creer_eleve(4, 1, 'demande', 'ordinaire'), essai.creer_eleve(5, 1, 'doit', 'ordinaire'), essai.creer_eleve(6, 1, 'attente_classe', 'ordinaire');
UPDATE public.student_profiles SET student_type = 'autonomous', cohorte = 'adulte_18_plus' WHERE profile_id = essai.eleve(5);
INSERT INTO public.acces_suspensions_paiement(profile_id, facture_id, jour)
SELECT f.profile_id, f.id, private.fac_aujourdhui() FROM public.factures_mensuelles f WHERE f.profile_id IN (essai.eleve(1), essai.eleve(5)) AND f.statut = 'a_financer';
UPDATE public.app_config SET value = to_jsonb(now() - interval '40 days') WHERE key = 'paiement.premier_avant_cours_depuis';
ALTER TABLE public.factures_mensuelles DISABLE TRIGGER USER;
UPDATE public.factures_mensuelles SET emise_le = now() - interval '30 days' WHERE profile_id = essai.eleve(2);
ALTER TABLE public.factures_mensuelles ENABLE TRIGGER USER;

-- L'entree en cours : fermee aux trois qui doivent, et leur appareil le sait ; ouverte aux autres.
SELECT pg_temp.vrai(private.fac_eleve_suspendu(essai.eleve(1)) AND NOT private.fac_eleve_suspendu(essai.eleve(2)) AND private.fac_etat_paiement(essai.eleve(2)) = 'en_retard',
  '1 est coupe ; 2 ne l''est pas, son premier paiement est en retard');
SELECT pg_temp.vrai(pg_temp.acces(n) ->> 'seancesPayantesOuvertes' = 'false', 'entree en cours fermee, et dite : ' || n) FROM unnest(ARRAY[1, 2, 5]) n;
SELECT pg_temp.vrai(pg_temp.acces(n) ->> 'seancesPayantesOuvertes' IS NULL, 'entree en cours ouverte : ' || n) FROM unnest(ARRAY[3, 4, 6]) n;
SELECT pg_temp.vrai(pg_temp.acces(1) ->> 'place' IS NULL AND pg_temp.acces(1) ->> 'gereSonAcces' = 'false'
  AND pg_temp.acces(5) ->> 'place' = 'suspendu_paiement', 'la cause va a l''adulte, jamais a l''enfant');
SELECT essai.qui(essai.eleve(1), 'student', essai.foyer(1));
DO $porte$ BEGIN
  SET LOCAL ROLE authenticated;
  PERFORM public.seance_a_rejoindre(essai.classe(1));
  RAISE EXCEPTION 'ROUGE : l''eleve coupe entre en cours';
EXCEPTION WHEN insufficient_privilege THEN
  IF SQLERRM <> 'AccesSuspenduPaiement' THEN RAISE; END IF;
END $porte$;
RESET ROLE;

-- Les livres : tous, pour chacun, chez l'eleve comme chez son parent, livre par livre.
SELECT pg_temp.vrai(pg_temp.chez_eleve(e) = t, 'appareil de l''eleve ' || e || ' : ' || pg_temp.chez_eleve(e)) FROM tous, generate_series(1, 6) e;
SELECT pg_temp.vrai(pg_temp.chez_parent(n) = pg_temp.chez_eleve(n), 'la meme liste chez le parent : ' || n) FROM generate_series(1, 6) n;
SELECT pg_temp.vrai(pg_temp.chez_parent(7) <> t, 'un parent sans eleve n''y gagne rien : ' || pg_temp.chez_parent(7)) FROM tous;

-- Ouvrir un livre, entree fermee.
SELECT essai.qui(essai.eleve(1), 'student', essai.foyer(1));
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.bibliotheque_version_lecteur('c1a55e00-0000-4000-8000-000000000002') IS NOT NULL, 'le livre « Apprendre a lire » s''ouvre, entree fermee');
RESET ROLE;

-- Ce qui ne change pas : un livre pas encore ouvert, un age, un compte clos.
SAVEPOINT bornes;
UPDATE public.library_resource SET access_policy = 'admin' WHERE id = 'c1a55e00-0000-4000-8000-000000000004';
SELECT pg_temp.vrai(pg_temp.chez_eleve(n) NOT LIKE '%La prière%', 'un livre pas encore ouvert reste ferme : ' || n) FROM unnest(ARRAY[1, 3]) n;
UPDATE public.library_resource SET tranches = ARRAY['adulte_18_plus'] WHERE id = 'c1a55e00-0000-4000-8000-000000000003';
SELECT pg_temp.vrai(pg_temp.chez_eleve(1) NOT LIKE '%ablutions%' AND pg_temp.chez_eleve(5) LIKE '%ablutions%', 'l''age garde sa regle');
ROLLBACK TO bornes;
UPDATE public.profiles SET access_until = now() - interval '1 day' WHERE id = essai.eleve(3);
DO $clos$ BEGIN
  PERFORM pg_temp.chez_eleve(3);
  RAISE EXCEPTION 'ROUGE : un compte ferme lit';
EXCEPTION WHEN insufficient_privilege THEN NULL;
END $clos$;
ROLLBACK;
