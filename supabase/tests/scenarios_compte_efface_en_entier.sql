-- DONNEES-1223, 0 (23/12/2026 ; migration 20261226190000) : un compte supprimé l'est en entier.
--   A. l'anonymisation existante vide aussi la candidature, les contrats, le versement et les courriels ;
--   B. la personne d'à côté ne bouge pas ; rien n'est retiré (mêmes nombres de lignes) ; rejouable ;
--   C. un compte effacé avant ce lot se complète ; aucune porte cliente.
-- Tout est annulé à la fin.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'COMPTE EFFACE ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.p(n integer) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT ('cefe0000-0000-4000-8000-' || pg_catalog.lpad(n::text, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.c(n integer) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT ('cefecccc-0000-4000-8000-' || pg_catalog.lpad(n::text, 12, '0'))::uuid $$;
-- Tout ce qui parle de la personne n, dans les tables de ce lot.
CREATE FUNCTION pg_temp.tout(n integer) RETURNS text
LANGUAGE sql AS $$
  SELECT pg_catalog.concat_ws('|',
    (SELECT to_jsonb(x)::text FROM public.candidatures x WHERE x.id = pg_temp.c(n)),
    (SELECT to_jsonb(x)::text FROM public.candidature_contacts x WHERE x.candidature_id = pg_temp.c(n)),
    (SELECT to_jsonb(x)::text FROM public.candidature_reponses x WHERE x.candidature_id = pg_temp.c(n)),
    (SELECT to_jsonb(x)::text FROM public.teacher_profiles x WHERE x.profile_id = pg_temp.p(n)),
    (SELECT to_jsonb(x)::text FROM private.contrats_identites x WHERE x.profile_id = pg_temp.p(n)),
    (SELECT to_jsonb(x)::text FROM public.versement_coordonnees x WHERE x.profile_id = pg_temp.p(n)),
    (SELECT string_agg(to_jsonb(x)::text, '|') FROM public.courriels_sortants x WHERE x.destinataire_profil = pg_temp.p(n)),
    (SELECT string_agg(to_jsonb(x)::text, '|') FROM public.courriel_jetons_desinscription x WHERE x.adresse LIKE '%-' || n || '@test.invalid'))
$$;

SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email) SELECT pg_temp.p(n), 'zahra-' || n || '@test.invalid' FROM generate_series(1, 3) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT pg_temp.p(n), 'CEFE-000' || n, 'teacher', 'Zahra', 'Fictive', 'pending_kyc', 'female' FROM generate_series(1, 3) n;
INSERT INTO public.teacher_profiles (profile_id, mot_presentation, pays_residence)
SELECT pg_temp.p(n), 'Je suis Zahra', 'FR' FROM generate_series(1, 3) n;
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, photo_cle_figee)
SELECT pg_temp.c(n), 'enseignant', pg_temp.p(n), 'female', 'Zahra Fictive', 'prequalification', 'a_completer', 'en_cours',
       'lien_public', pg_temp.p(n) || '/photo.jpg' FROM generate_series(1, 3) n;
INSERT INTO public.candidature_contacts (candidature_id, courriel, telephone)
SELECT pg_temp.c(n), 'zahra-' || n || '@test.invalid', '+3360000000' || n FROM generate_series(1, 3) n;
INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
SELECT pg_temp.c(n), 'v1', '{"parcours": "Zahra a appris a Fes"}', 'candidat', now() FROM generate_series(1, 3) n;
INSERT INTO private.contrats_identites (profile_id, nom_latin, naissance, nationalite, adresse)
SELECT pg_temp.p(n), 'Zahra Fictive', '1990-01-01', 'FR', '1 rue Zahra' FROM generate_series(1, 3) n;
INSERT INTO public.versement_coordonnees (profile_id, prestataire, devise_cible, titulaire, iban, compte_a_mon_nom, active)
SELECT pg_temp.p(n), 'wise', 'EUR', 'Zahra Fictive', 'FR7600000000000' || n, true, true FROM generate_series(1, 3) n;
INSERT INTO public.courriels_sortants (categorie, modele, destinataire_adresse, destinataire_profil, donnees, origine, statut, envoye_le, langue)
SELECT (SELECT code FROM public.courriel_categories ORDER BY code LIMIT 1), 'essai_efface', 'zahra-' || n || '@test.invalid',
       pg_temp.p(n), '{"prenom": "Zahra"}', 'auto', s, CASE s WHEN 'envoye' THEN now() END, 'fr'
  FROM generate_series(1, 3) n, unnest(ARRAY['envoye', 'en_attente']) s;
INSERT INTO public.courriel_jetons_desinscription (empreinte, adresse, categorie)
SELECT pg_catalog.decode(pg_catalog.md5('cefe' || n), 'hex'), 'zahra-' || n || '@test.invalid',
       (SELECT code FROM public.courriel_categories ORDER BY code LIMIT 1) FROM generate_series(1, 3) n;
SET LOCAL session_replication_role = origin;
CREATE TEMP TABLE voisine AS SELECT pg_temp.tout(2) AS avant;

\o
SELECT private.cpt_anonymiser(pg_temp.p(1));
SELECT pg_temp.vrai((SELECT nom_complet = 'Compte supprimé' AND photo_cle_figee IS NULL AND genre = 'female' AND etape = 'prequalification'
                       FROM public.candidatures WHERE id = pg_temp.c(1))
  AND (SELECT coalesce(courriel, courriel_brut, telephone, telephone_brut) IS NULL FROM public.candidature_contacts WHERE candidature_id = pg_temp.c(1)),
  'a1 : le nom, le courriel, le téléphone et la photo de la candidature sont partis ; son parcours reste');
-- Un seul courriel porte encore le nom : celui qui attend de partir.
SELECT pg_temp.vrai((SELECT count(*) FROM pg_catalog.regexp_matches(pg_temp.tout(1), 'zahra', 'gi')) = 2
  AND (SELECT statut = 'en_attente' FROM public.courriels_sortants WHERE destinataire_profil = pg_temp.p(1) AND donnees <> '{}'::jsonb),
  'a2 : le prénom ne se lit plus nulle part, sauf dans le courriel qui attend de partir');
SELECT pg_temp.vrai((SELECT iban IS NULL AND titulaire IS NULL AND NOT active AND retire_le IS NOT NULL
                       FROM public.versement_coordonnees WHERE profile_id = pg_temp.p(1)),
  'a3 : les coordonnées de versement sont parties');
SELECT pg_temp.vrai((SELECT avant FROM voisine) = pg_temp.tout(2), 'b1 : la personne d''à côté n''a pas bougé');
SELECT pg_temp.vrai((SELECT count(*) = 3 FROM public.candidature_contacts WHERE candidature_id = ANY (ARRAY[pg_temp.c(1), pg_temp.c(2), pg_temp.c(3)]))
  AND (SELECT count(*) = 6 FROM public.courriels_sortants WHERE destinataire_profil = ANY (ARRAY[pg_temp.p(1), pg_temp.p(2), pg_temp.p(3)])),
  'b2 : aucune ligne n''est retirée');
SELECT pg_temp.vrai(private.cpt_anonymiser_suite(pg_temp.p(1)) = 0, 'b3 : rejoué, zéro ligne changée');
UPDATE public.courriels_sortants SET statut = 'envoye', envoye_le = now() WHERE destinataire_profil = pg_temp.p(1) AND statut = 'en_attente';
SELECT pg_temp.vrai(private.cpt_anonymiser_suite(pg_temp.p(1)) = 1, 'b4 : le courriel parti ensuite se vide au passage suivant');
SELECT pg_temp.vrai(pg_temp.tout(1) !~* 'zahra', 'b4 bis : le prénom ne se lit plus nulle part');

-- Un compte effacé avant ce lot : l'adresse de connexion est déjà partie.
UPDATE auth.users SET email = 'efface-' || pg_temp.p(3) || '@invalide.rewayah.invalid' WHERE id = pg_temp.p(3);
SELECT pg_temp.vrai(private.cpt_anonymiser_suite(pg_temp.p(3)) > 0, 'c1 : un compte effacé avant ce lot se complète');
SELECT pg_temp.vrai((SELECT nom_complet = 'Compte supprimé' FROM public.candidatures WHERE id = pg_temp.c(3)), 'c1 bis : son nom est parti');
SELECT pg_temp.vrai(private.cpt_anonymiser_suite(NULL) = 0, 'c2 : sans personne, rien');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) r
    WHERE has_function_privilege(r, 'private.cpt_anonymiser_suite(uuid)', 'EXECUTE')), 'c3 : aucune porte cliente');

ROLLBACK;
SELECT 'COMPTE EFFACE EN ENTIER : TOUS LES SCENARIOS SONT PASSES' AS verdict;
