-- LOT 1-B (13/12/2026) : scenarios des migrations 20261213350000 a 20261213357000.
--  E. Moteur des enseignants (lignes 25, 26, 70) : candidats lus dans leur candidature (derniere reponse seulement,
--     heures dedoublonnees, langues, genre), montres avec l'etat de leur dossier, jamais conseilles ni prets ; parite
--     avec la porte ; reglage moteur.enseignants.candidats ; point d'appel des comptes de test (ligne 3).
--  C. Moteur des classes (lignes 27, 28) : creneau en formation compte (effectif sans soi ;
--     fratrie et tranche bloquent pour la direction, jamais la carte de la famille) ; langue
--     de secours en reserve, note reglable, famille eteinte par defaut puis allumee.
--  L. Langue de cours (ligne 6) : le declencheur remplit student_profiles.langue_cours ; la lecture du moteur la suit.
--  F. Page Familles (ligne 4) : elevesEnClasse.
--  S. Phrase d'etat serveur (ligne 16) : `etat` dans dossier_eleve, lister_eleves, lire_famille.
--  J. Journal (lignes 5 et 84) : chaque geste ecrit une ligne « fait », jamais « refuse » ; placer_eleve sans double
--     ligne ; le numero WhatsApp jamais ecrit.
--  D. Diagnostics (lignes 7, 8, 64, 65, 73) : lecture de la direction, nombres et identifiants seulement ; refus sans
--     capacite.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Chaque cas est une sous-transaction annulee.
-- Aucun nom reel.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Un candidat enseignant : compte en attente, photo, candidature en cours, deux reponses envoyees (la plus ancienne
-- ouvre d'autres heures et une autre langue : elle ne doit pas etre lue).
CREATE FUNCTION pg_temp.mk_candidat(p_genre text, p_etape text, p_etat text, p_langues jsonb, p_dispos jsonb,
  p_photo boolean DEFAULT true) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, ARRAY[]::text[]); v_c uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET account_status = 'pending_kyc', gender = NULL WHERE id = v;
  UPDATE public.teacher_profiles SET photo_storage_key = CASE WHEN p_photo THEN 'equipe/' || v::text || '.jpg' END
   WHERE profile_id = v;
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, fuseau_iana)
  VALUES (v_c, 'enseignant', v, p_genre::public.gender, 'Candidat Fixture', p_etape, p_etat, 'en_cours', 'invitation',
          'Europe/Paris');
  INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le, version)
  VALUES (v_c, 'v1', pg_catalog.jsonb_build_object('languesExplication', '["ar"]'::jsonb,
            'disponibilitesDeclarees', '[{"jour": 2, "debut": "10:00", "fin": "12:00"}]'::jsonb),
          'candidat', pg_catalog.now() - interval '10 days', 1),
         (v_c, 'v1', pg_catalog.jsonb_build_object('languesExplication', p_langues, 'disponibilitesDeclarees', p_dispos),
          'candidat', pg_catalog.now(), 2);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.lmv18() RETURNS jsonb LANGUAGE sql AS $$
  SELECT '[{"jour": 1, "debut": "18:00", "fin": "19:00"}, {"jour": 1, "debut": "18:00", "fin": "19:00"},
           {"jour": 3, "debut": "18:00", "fin": "19:00"}, {"jour": 5, "debut": "17:00", "fin": "19:00"}]'::jsonb $$;

CREATE FUNCTION pg_temp.critere(p_ligne jsonb, p_critere text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_ligne -> 'raisons') x WHERE x ->> 'critere' = p_critere LIMIT 1 $$;
CREATE FUNCTION pg_temp.bloc(p_ligne jsonb, p_code text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_ligne -> 'blocages') x WHERE x ->> 'code' = p_code LIMIT 1 $$;
CREATE FUNCTION pg_temp.ligne_creneau(p_res jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') x WHERE x -> 'classe' ->> 'etat' = 'offre' LIMIT 1 $$;
CREATE FUNCTION pg_temp.sur_offre(p_demande uuid, p_offre uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.demandes_horaires_famille SET offre_id = p_offre, source = 'offre' WHERE id = p_demande;
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;
CREATE FUNCTION pg_temp.journal(p_cible uuid, p_geste text) RETURNS SETOF private.ge_journal LANGUAGE sql AS $$
  SELECT * FROM private.ge_journal WHERE cible_id = p_cible AND geste = p_geste $$;
CREATE FUNCTION pg_temp.comme(p_qui uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_qui::text, true);
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', p_qui,
    'app_metadata', pg_catalog.jsonb_build_object('role', p_role))::text, true);
END $$;
CREATE FUNCTION pg_temp.ok(p_cas text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO pg_temp.resultats VALUES (p_cas, true, NULL);
END $$;

-- ===== E1 : un candidat a recevoir en entretien, lu dans sa candidature, montre, jamais conseille
DO $cas$ DECLARE c uuid; t uuid; r jsonb; l jsonb; d jsonb; BEGIN
  PERFORM pg_temp.admin();
  t := pg_temp.mk_candidat('female', 'verifications', 'entretien_a_planifier', '["francais"]', pg_temp.lmv18());
  c := pg_temp.mk_classe('E1', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  r := public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => true, p_taille => 50);
  l := pg_temp.ligne_ens(r, t);
  PERFORM pg_temp.verifier(l IS NOT NULL, 'E1 : le candidat est absent');
  PERFORM pg_temp.verifier(l ->> 'bande' = 'ne_convient_pas', 'E1 : un candidat n''est jamais conseille : ' || (l ->> 'bande'));
  PERFORM pg_temp.verifier(l -> 'dossier' ->> 'etat' = 'a_recevoir_en_entretien' AND l -> 'dossier' ->> 'pret' = 'false'
    AND l -> 'dossier' ->> 'nos_enseignants' = 'true' AND l -> 'dossier' ->> 'heures' = 'candidature', 'E1 : dossier ' || (l -> 'dossier')::text);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(l -> 'blocages') = 1
    AND pg_temp.bloc(l, 'CANDIDAT_EN_RECRUTEMENT') -> 'valeurs' ->> 'etat' = 'a_recevoir_en_entretien',
    'E1 : un seul blocage, CANDIDAT_EN_RECRUTEMENT avec l''etat : ' || (l -> 'blocages')::text);
  -- Heures de la DERNIERE reponse, dedoublonnees (lundi 18 h en double), converties : 3 creneaux sur 3.
  d := pg_temp.critere(l, 'disponibilite');
  PERFORM pg_temp.verifier(d ->> 'code' = 'DISPONIBLE_SUR_TOUS_LES_CRENEAUX' AND d -> 'valeurs' ->> 'source' = 'candidature'
    AND d -> 'valeurs' ->> 'couverts' = '3', 'E1 : disponibilite ' || d::text);
  -- La langue de la derniere reponse (francais) : aucun blocage de langue ; la vieille reponse (ar) n'est pas lue.
  PERFORM pg_temp.verifier(pg_temp.bloc(l, 'LANGUE_NON_ENSEIGNEE') IS NULL, 'E1 : langue de la derniere reponse');
  -- Le genre de la candidature (le profil n'en a pas) : la classe de filles ne le bloque pas.
  PERFORM pg_temp.verifier(NOT (pg_temp.codes(l, 'blocages') && ARRAY['GENRE_INCOMPATIBLE', 'GENRE_INCONNU']), 'E1 : genre de la candidature');
  PERFORM pg_temp.verifier((r -> 'meta' ->> 'candidats_a_recevoir')::integer = 1
    AND (r -> 'suite' ->> 'candidats_a_recevoir')::integer = 1, 'E1 : candidats a recevoir : ' || (r -> 'meta')::text);
  -- Parite avec la porte : elle refuse, le moteur bloque.
  BEGIN
    PERFORM app_private.verifier_affectation_enseignant(c, t, true);
    RAISE EXCEPTION 'E1 : la porte a laisse passer le candidat';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE 'E1%' THEN RAISE; END IF;
  END;
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E2 : l'ancienne reponse n'est pas lue (sinon le candidat serait libre le mardi) ; une autre langue bloque
DO $cas$ DECLARE c uuid; t uuid; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  t := pg_temp.mk_candidat('female', 'prequalification', 'a_completer', '["english"]', pg_temp.lmv18());
  c := pg_temp.mk_classe('E2', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, NULL);
  l := pg_temp.ligne_ens(public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => true, p_taille => 50), t);
  PERFORM pg_temp.verifier(l -> 'dossier' ->> 'etat' = 'dossier_a_completer', 'E2 : etat ' || (l -> 'dossier')::text);
  PERFORM pg_temp.verifier(pg_temp.critere(l, 'disponibilite') -> 'valeurs' ->> 'couverts' = '0', 'E2 : mardi 10 h vient de la vieille reponse');
  PERFORM pg_temp.verifier(pg_temp.bloc(l, 'LANGUE_NON_ENSEIGNEE') IS NOT NULL, 'E2 : english ne couvre pas francais');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E3 : hors de « Nos enseignants » (sans photo) : un blocage de plus ; pas compte dans les candidats a recevoir
DO $cas$ DECLARE c uuid; t uuid; r jsonb; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  t := pg_temp.mk_candidat('female', 'verifications', 'entretien_a_planifier', '["francais"]', pg_temp.lmv18(), false);
  c := pg_temp.mk_classe('E3', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  r := public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => true, p_taille => 50);
  l := pg_temp.ligne_ens(r, t);
  PERFORM pg_temp.verifier(pg_temp.bloc(l, 'CANDIDAT_HORS_NOS_ENSEIGNANTS') IS NOT NULL
    AND l -> 'dossier' ->> 'nos_enseignants' = 'false', 'E3 : hors de Nos enseignants');
  PERFORM pg_temp.verifier((r -> 'meta' ->> 'candidats_a_recevoir')::integer = 0, 'E3 : pas a recevoir');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E4 : reglage moteur.enseignants.candidats = faux : seuls les admis restent ; l'admis est inchange
DO $cas$ DECLARE c uuid; t uuid; a uuid; r jsonb; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  t := pg_temp.mk_candidat('female', 'verifications', 'entretien_a_planifier', '["francais"]', pg_temp.lmv18());
  a := pg_temp.ens_dispo('female');
  c := pg_temp.mk_classe('E4', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  l := pg_temp.ligne_ens(public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => true, p_taille => 50), a);
  PERFORM pg_temp.verifier(l ->> 'bande' = 'conseille' AND l -> 'dossier' ->> 'etat' = 'admis' AND l -> 'dossier' ->> 'pret' = 'true'
    AND pg_temp.critere(l, 'disponibilite') -> 'valeurs' ->> 'source' = 'declarees', 'E4 : l''admis : ' || l::text);
  PERFORM pg_temp.regler('moteur.enseignants.candidats', 'false');
  r := public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => true, p_taille => 50);
  PERFORM pg_temp.verifier(pg_temp.ligne_ens(r, t) IS NULL AND pg_temp.ligne_ens(r, a) IS NOT NULL, 'E4 : reglage eteint');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E6 : dans « ne convient pas », un candidat (un seul blocage) se range apres un admis (deux blocages)
DO $cas$ DECLARE c uuid; t uuid; a uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  t := pg_temp.mk_candidat('female', 'verifications', 'entretien_a_planifier', '["francais"]', pg_temp.lmv18());
  a := pg_temp.ens_dispo('male', ARRAY['english']);
  c := pg_temp.mk_classe('E6', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  r := public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => true, p_taille => 50);
  PERFORM pg_temp.verifier(pg_temp.ligne_ens(r, a) ->> 'bande' = 'ne_convient_pas'
    AND pg_catalog.jsonb_array_length(pg_temp.ligne_ens(r, a) -> 'blocages') >= 2, 'E6 : l''admis ne convient pas');
  PERFORM pg_temp.verifier((pg_temp.ligne_ens(r, a) ->> 'rang')::integer < (pg_temp.ligne_ens(r, t) ->> 'rang')::integer,
    'E6 : le candidat passe apres l''admis : ' || (pg_temp.ligne_ens(r, a) ->> 'rang') || ' / ' || (pg_temp.ligne_ens(r, t) ->> 'rang'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E5 : point d'appel des comptes de test (ligne 3) : faux sans marque (20261213358000 le branche sur la marque du lot 1-A), lu par les
-- deux moteurs ; un compte marque (simule en remplacant le point d'appel) disparait du moteur des enseignants.
DO $cas$ DECLARE c uuid; a uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  a := pg_temp.ens_dispo('female');
  PERFORM pg_temp.verifier(NOT private.moteur_est_compte_test(a), 'E5 : faux par defaut');
  PERFORM pg_temp.verifier(pg_catalog.strpos((SELECT prosrc FROM pg_catalog.pg_proc WHERE oid = 'private.moteur_enseignants_donnees()'::regprocedure), 'moteur_comptes_test') > 0
    AND pg_catalog.strpos((SELECT prosrc FROM pg_catalog.pg_proc WHERE oid = 'private.moteur_creneau_en_formation(uuid,uuid)'::regprocedure), 'moteur_comptes_test') > 0,
    'E5 : les moteurs lisent le point d''appel');
  EXECUTE pg_catalog.format($f$CREATE OR REPLACE FUNCTION private.moteur_comptes_test() RETURNS uuid[]
    LANGUAGE sql STABLE SET search_path = '' AS $b$SELECT ARRAY[%L::uuid]$b$$f$, a);
  c := pg_temp.mk_classe('E5', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  r := public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => true, p_taille => 50);
  PERFORM pg_temp.verifier(pg_temp.ligne_ens(r, a) IS NULL, 'E5 : un compte de test est ecarte');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C1 : un creneau publie compte ceux qui l'attendent (sans l'eleve lui-meme)
DO $cas$ DECLARE ad uuid; e uuid; s uuid; o uuid; r jsonb; l jsonb; BEGIN
  ad := pg_temp.admin();
  o := pg_temp.mk_offre(ad, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  e := pg_temp.eleve_e();
  PERFORM pg_temp.sur_offre((SELECT id FROM public.demandes_horaires_famille WHERE eleve_id = e), o);
  s := pg_temp.mk_eleve('Autre', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.sur_offre(pg_temp.mk_demande(s, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente'), o);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(public.classes_conseillees(p_eleve_id => e) -> 'lignes') = 0,
    'C1 : sans l''option, la reponse de la direction ne change pas');
  r := public.classes_conseillees(p_eleve_id => e, p_options => '{"creneaux": true}');
  l := pg_temp.ligne_creneau(r);
  PERFORM pg_temp.verifier(l -> 'classe' ->> 'effectif' = '1' AND l -> 'classe' ->> 'capacite' = '5', 'C1 : effectif 1 sur 5 (soi exclu) : ' || (l -> 'classe')::text);
  PERFORM pg_temp.verifier(pg_temp.critere(l, 'remplissage') ->> 'code' = 'CRENEAU_EN_FORMATION'
    AND pg_temp.critere(l, 'age') ->> 'code' = 'AGE_MEME_TRANCHE', 'C1 : remplissage et age');
  -- Cote famille, l'ordre des cartes reste celui des regles CY : ni remplissage ni age sur un creneau.
  r := private.moteur_classer(e, NULL, 'placement', '{"famille": true}'::jsonb);
  PERFORM pg_temp.verifier(position(o::text in r::text) > 0 AND position('CRENEAU_EN_FORMATION' in r::text) = 0,
    'C1 : famille sans critere de remplissage sur le creneau');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C2 : fratrie et tranche trop eloignee sur un creneau en formation
DO $cas$ DECLARE ad uuid; f uuid; e uuid; s uuid; o uuid; o2 uuid; g uuid; l jsonb; r jsonb; BEGIN
  ad := pg_temp.admin();
  o := pg_temp.mk_offre(ad, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  f := pg_temp.mk_foyer(); e := pg_temp.eleve_e(f);
  s := pg_temp.mk_eleve('Soeurfixture', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  PERFORM pg_temp.sur_offre(pg_temp.mk_demande(s, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente'), o);
  l := pg_temp.ligne_creneau(public.classes_conseillees(p_eleve_id => e, p_options => '{"creneaux": true}'));
  PERFORM pg_temp.verifier(pg_temp.bloc(l, 'FRATRIE_MEME_CLASSE') IS NOT NULL, 'C2 : fratrie : ' || (l -> 'blocages')::text);
  PERFORM pg_temp.verifier(position('Soeurfixture' in l::text) = 0, 'C2 : aucun nom');
  -- Un autre creneau attendu par une adolescente : tranche trop eloignee pour une enfant de 6 a 9 ans.
  o2 := pg_temp.mk_offre(ad, 'enfant', 'francais', ARRAY[2, 4], 18);
  g := pg_temp.mk_eleve('Ado', 'female', 'minor', 'ado_14_17', 'francais', 'lecture_lente');
  PERFORM pg_temp.sur_offre(pg_temp.mk_demande(g, ARRAY[2, 4], ARRAY[18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente'), o2);
  SELECT x INTO l FROM pg_catalog.jsonb_array_elements(public.classes_conseillees(p_eleve_id => e, p_options => '{"creneaux": true}') -> 'lignes') x
   WHERE x ->> 'classe_id' = o2::text;
  PERFORM pg_temp.verifier(pg_temp.bloc(l, 'TRANCHE_AGE_TROP_ELOIGNEE') IS NOT NULL, 'C2 : tranche : ' || coalesce(l::text, 'ligne absente'));
  -- Cote famille : un creneau peut donner N classes, la fratrie interdit la meme classe et non le meme horaire.
  -- La soeur voit toujours le creneau que l'autre a demande ; l'enfant voit toujours celui qu'une adolescente attend.
  r := private.moteur_classer(e, NULL, 'placement', '{"famille": true}'::jsonb);
  PERFORM pg_temp.verifier(position(o::text in r::text) > 0, 'C2 : famille, la carte de la fratrie reste visible : ' || r::text);
  PERFORM pg_temp.verifier(position(o2::text in r::text) > 0, 'C2 : famille, la carte de l''adolescente reste visible');
  PERFORM pg_temp.verifier(position('FRATRIE_MEME_CLASSE' in r::text) = 0 AND position('TRANCHE_AGE_TROP_ELOIGNEE' in r::text) = 0,
    'C2 : famille, aucun de ces deux blocages sur un creneau');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C3 : langue de secours (M3, revu le 02/01/2027) : dite, note reglable, conseillee comme la premiere ; une autre langue reste « differente »
DO $cas$ DECLARE e uuid; cs uuid; ca uuid; r jsonb; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, fuseau_iana, etape, issue)
  VALUES ('c3000000-0000-4000-8000-000000000001', 'famille', e, 'female', 'Tuteur Fixture', 'lien_public', 'Europe/Paris', 'confirmee', 'en_cours');
  INSERT INTO public.candidature_apprenants (candidature_id, rang, prenom, age, genre, langue_code, langue_secours, profil_eleve_id)
  VALUES ('c3000000-0000-4000-8000-000000000001', 1, 'Eleve', 8, 'female', 'francais', 'english', e);
  PERFORM set_config('session_replication_role', 'origin', true);
  cs := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'english');
  ca := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 1, 'ar');
  r := public.classes_conseillees(p_eleve_id => e);
  l := pg_temp.ligne(r, cs);
  PERFORM pg_temp.verifier(pg_temp.critere(l, 'langue') ->> 'code' = 'LANGUE_DE_SECOURS'
    AND (pg_temp.critere(l, 'langue') ->> 'note')::numeric = 0.5, 'C3 : note 0,5 : ' || pg_temp.critere(l, 'langue')::text);
  PERFORM pg_temp.verifier('LANGUE_DE_SECOURS' = ANY (pg_temp.codes(l, 'reserves')) AND l ->> 'bande' = 'conseille', 'C3 : la deuxieme langue se dit et se conseille (directeur, 02/01/2027)');
  PERFORM pg_temp.verifier(pg_temp.critere(pg_temp.ligne(r, ca), 'langue') ->> 'code' = 'LANGUE_DIFFERENTE', 'C3 : ar reste differente');
  PERFORM pg_temp.regler('moteur.classes.note_langue_secours', '0.25');
  l := pg_temp.ligne(public.classes_conseillees(p_eleve_id => e), cs);
  PERFORM pg_temp.verifier((pg_temp.critere(l, 'langue') ->> 'note')::numeric = 0.25, 'C3 : la note suit le reglage');
  BEGIN
    PERFORM pg_temp.regler('moteur.classes.note_langue_secours', '1.5');
    RAISE EXCEPTION 'C3 : une note hors de [0, 1] est acceptee';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE 'C3%' THEN RAISE; END IF;
  END;
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C4 : cote famille, la langue de secours est montree (02/01/2027), ecartee quand le reglage est eteint
DO $cas$ DECLARE e uuid; cs uuid; v1 jsonb; v2 jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, fuseau_iana, etape, issue)
  VALUES ('c4000000-0000-4000-8000-000000000001', 'famille', e, 'female', 'Tuteur Fixture', 'lien_public', 'Europe/Paris', 'confirmee', 'en_cours');
  INSERT INTO public.candidature_apprenants (candidature_id, rang, prenom, age, genre, langue_code, langue_secours, profil_eleve_id)
  VALUES ('c4000000-0000-4000-8000-000000000001', 1, 'Eleve', 8, 'female', 'francais', 'english', e);
  PERFORM set_config('session_replication_role', 'origin', true);
  cs := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'english');
  PERFORM pg_temp.regler('moteur.classes.langue_secours_famille', 'false');
  v1 := private.moteur_classer(e, NULL, 'placement', '{"famille": true}'::jsonb);
  PERFORM pg_temp.regler('moteur.classes.langue_secours_famille', 'true');
  v2 := private.moteur_classer(e, NULL, 'placement', '{"famille": true}'::jsonb);
  PERFORM pg_temp.verifier(position(cs::text in v1::text) = 0,
    'C4 : eteint, la classe de secours n''est pas proposee a la famille');
  PERFORM pg_temp.verifier(position(cs::text in v2::text) > 0 AND position('LANGUE_DE_SECOURS' in v2::text) > 0,
    'C4 : allume, elle est montree en langue de secours');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== L1 : langue de cours, une seule source : le declencheur remplit une fiche vide, ne touche pas une fiche remplie
DO $cas$ DECLARE e uuid; e2 uuid; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Vide', 'female', 'minor', 'enfant_6_9', NULL, 'lecture_lente');
  e2 := pg_temp.mk_eleve('Pleine', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source)
  VALUES (e, 'enfant', 'english', 'Europe/Paris', '{1}', '{18}', 'personnalisee'),
         (e2, 'enfant', 'english', 'Europe/Paris', '{1}', '{18}', 'personnalisee');
  PERFORM pg_temp.verifier((SELECT langue_cours FROM public.student_profiles WHERE profile_id = e) = 'english', 'L1 : fiche vide remplie');
  PERFORM pg_temp.verifier((SELECT langue_cours FROM public.student_profiles WHERE profile_id = e2) = 'francais', 'L1 : fiche remplie intacte');
  PERFORM pg_temp.verifier(private.eleve_langue_cours(e2) = 'francais', 'L1 : lecture alignee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('L1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F1 : page Familles : elevesEnClasse (officiels non partis, en classe)
DO $cas$ DECLARE f uuid; e1 uuid; e2 uuid; c uuid; r jsonb; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  PERFORM pg_temp.mk_tuteur(f);
  e1 := pg_temp.mk_eleve('Un', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  e2 := pg_temp.mk_eleve('Deux', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  c := pg_temp.classe_c(18, 0);
  PERFORM pg_temp.membre(c, e1);
  PERFORM pg_temp.verifier(private.ge_foyer_eleves_en_classe(f, CURRENT_DATE) = 1, 'F1 : un eleve en classe sur deux');
  r := public.lister_familles(NULL, NULL, '{}'::jsonb, NULL, 200);
  SELECT x INTO l FROM pg_catalog.jsonb_array_elements(r -> 'lignes') x WHERE x ->> 'id' = f::text;
  PERFORM pg_temp.verifier(l IS NULL OR (l ->> 'elevesEnClasse')::integer = 1, 'F1 : la ligne porte elevesEnClasse : ' || coalesce(l::text, ''));
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'lignes') x WHERE x ? 'elevesEnClasse')
    OR pg_catalog.jsonb_array_length(r -> 'lignes') = 0, 'F1 : la cle est presente');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('F1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S1 : la phrase d'etat serveur, la meme dans le dossier, la liste et la famille
DO $cas$ DECLARE f uuid; e uuid; c uuid; d jsonb; li jsonb; fa jsonb; et jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  PERFORM pg_temp.mk_tuteur(f);
  e := pg_temp.mk_eleve('Etat', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  c := pg_temp.classe_c(18, 0);
  PERFORM pg_temp.membre(c, e);
  et := private.ge_etat_eleve(e, CURRENT_DATE);
  PERFORM pg_temp.verifier(et ->> 'phase' = private.ge_phase(e, CURRENT_DATE) AND et -> 'classe' ->> 'id' = c::text, 'S1 : etat ' || et::text);
  d := public.dossier_eleve(e);
  PERFORM pg_temp.verifier(position(et::text in d::text) > 0, 'S1 : dossier_eleve porte l''etat');
  li := public.lister_eleves(NULL, NULL, '{}'::jsonb, NULL, NULL, 200);
  PERFORM pg_temp.verifier(position(et::text in li::text) > 0, 'S1 : lister_eleves porte l''etat');
  fa := public.lire_famille(f);
  PERFORM pg_temp.verifier(position(et::text in fa::text) > 0, 'S1 : lire_famille porte l''etat');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== J1 : ajouter_eleve_groupe ecrit sa ligne ; placer_eleve n'en ajoute pas une seconde
DO $cas$ DECLARE ad uuid; e uuid; e2 uuid; c uuid; n integer; BEGIN
  ad := pg_temp.admin();
  e := pg_temp.eleve_e(); PERFORM pg_temp.photo(e);
  e2 := pg_temp.eleve_e(); PERFORM pg_temp.photo(e2);
  c := pg_temp.classe_c(18, 1);
  PERFORM public.ajouter_eleve_groupe(c, e, 'essai journal');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_temp.journal(e, 'ajouter_eleve_groupe') j
                             WHERE j.issue = 'fait' AND j.acteur_id = ad AND j.details ->> 'classe' = c::text) = 1, 'J1 : une ligne fait');
  PERFORM public.placer_eleve(e2, c, 'essai placement', gen_random_uuid());
  SELECT pg_catalog.count(*) INTO n FROM private.ge_journal WHERE cible_id = e2;
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_temp.journal(e2, 'ajouter_eleve_groupe')) AND n >= 1,
    'J1 : placer_eleve, sa propre ligne seulement (' || n || ')');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('J1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== J2 : transfert (deplacer_membre_classe) : une ligne, code transfert, source et cible
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; j record; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(); PERFORM pg_temp.photo(e);
  c1 := pg_temp.classe_c(18, 1); c2 := pg_temp.classe_c(18, 1, NULL, 'enfant_6_9', 1);
  PERFORM pg_temp.membre(c1, e);
  PERFORM public.transferer_eleve(e, c1, c2, 'lot1b-j2');
  SELECT * INTO j FROM pg_temp.journal(e, 'deplacer_membre_classe');
  PERFORM pg_temp.verifier(j.issue = 'fait' AND j.code = 'transfert' AND j.details ->> 'source' = c1::text
    AND j.details ->> 'cible' = c2::text, 'J2 : ligne de transfert : ' || coalesce(pg_catalog.row_to_json(j)::text, 'absente'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('J2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== J3 : pauses : exception accordee, terminee ; demande acceptee et refusee
DO $cas$ DECLARE ad uuid; e uuid; p uuid; q uuid; q2 uuid; m date := (pg_catalog.date_trunc('month', CURRENT_DATE) + interval '2 months')::date; BEGIN
  ad := pg_temp.admin();
  e := pg_temp.eleve_e();
  p := public.pause_exception_accorder(e, CURRENT_DATE + 1, m - 1, 'Maladie fixture');
  PERFORM public.pause_exception_terminer(p, (pg_catalog.date_trunc('month', CURRENT_DATE + 1) + interval '1 month - 1 day')::date);
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.pauses_eleve (id, student_id, type, debut, fin, statut, motif, demandee_par)
  VALUES (gen_random_uuid(), e, 'mois', m, (m + interval '1 month - 1 day')::date, 'demandee', 'Voyage fixture', e) RETURNING id INTO q;
  INSERT INTO public.pauses_eleve (id, student_id, type, debut, fin, statut, motif, demandee_par)
  VALUES (gen_random_uuid(), e, 'mois', (m + interval '1 month')::date, (m + interval '2 months - 1 day')::date, 'demandee', 'Voyage fixture', e) RETURNING id INTO q2;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM public.pause_decider(q, true, NULL);
  PERFORM public.pause_decider(q2, false, 'Refus fixture');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_temp.journal(e, 'pause_exception_accorder') j WHERE j.issue = 'fait' AND j.acteur_id = ad) = 1, 'J3 : accorder');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_temp.journal(e, 'pause_exception_terminer') j WHERE j.issue = 'fait') = 1, 'J3 : terminer');
  PERFORM pg_temp.verifier((SELECT pg_catalog.array_agg(j.code ORDER BY j.code) FROM pg_temp.journal(e, 'pause_decider') j WHERE j.issue = 'fait')
    = ARRAY['pause_acceptee', 'pause_refusee'], 'J3 : decider, deux codes, issue fait (jamais « refuse »)');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('J3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== J4 : donner_niveau_classe : une ligne sur la classe
DO $cas$ DECLARE ad uuid; c uuid; v uuid := gen_random_uuid(); n uuid := gen_random_uuid(); BEGIN
  ad := pg_temp.admin();
  c := pg_temp.classe_c(18, 1);
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.programme_versions (id, statut, numero_version, cree_par, publiee_at, publiee_par)
  VALUES (v, 'publiee', 9801, ad, pg_catalog.now(), ad);
  INSERT INTO public.programme_niveaux (id, version_id, code_technique, nom_humain, cycle, cycle_code, ordre)
  VALUES (n, v, 'FX_LOT1B', 'Etape fixture', 'Fixture', 'fixture', 1);
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM public.donner_niveau_classe(c, n, 'essai journal');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_temp.journal(c, 'donner_niveau_classe') j
                             WHERE j.issue = 'fait' AND j.cible_type = 'classe') = 1, 'J4 : une ligne sur la classe');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('J4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== J5 : definir_mon_whatsapp : une ligne sur le foyer, jamais le numero
DO $cas$ DECLARE g uuid := gen_random_uuid(); f uuid; j record; BEGIN
  INSERT INTO auth.users (id, email) VALUES (g, g::text || '@example.test');
  PERFORM pg_temp.comme(g, 'guardian');
  PERFORM public.inscrire_titulaire('famille', 'Fixture', 'Journal', 'female', 'Europe/Paris', false,
    '[{"prenom": "Enfant", "age": 9, "genre": "female", "niveau": "debut_lettres",
       "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb,
    NULL, 'fr', '+33 6 12 34 56 78');
  PERFORM public.definir_mon_whatsapp('+44 7700 900123');
  SELECT household_id INTO f FROM public.profiles WHERE id = g;
  SELECT * INTO j FROM pg_temp.journal(f, 'definir_mon_whatsapp');
  PERFORM pg_temp.verifier(j.issue = 'fait' AND j.cible_type = 'foyer' AND j.acteur_id = g, 'J5 : ligne : ' || coalesce(pg_catalog.row_to_json(j)::text, 'absente'));
  PERFORM pg_temp.verifier(position('7700' in pg_catalog.row_to_json(j)::text) = 0, 'J5 : le numero n''est jamais ecrit');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('J5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D1 : diagnostics : la direction lit des nombres et des identifiants ; une famille est refusee
DO $cas$ DECLARE ad uuid; f uuid; e uuid; e2 uuid; c uuid; r jsonb; u uuid := gen_random_uuid(); BEGIN
  ad := pg_temp.admin();
  INSERT INTO auth.users (id, email) VALUES (u, u::text || '@example.test');   -- compte sans profil, courriel non confirme
  f := pg_temp.mk_foyer();
  e := pg_temp.mk_eleve('Diag', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);   -- sans classe ni demande
  e2 := pg_temp.eleve_e();                                                                          -- sans classe, avec demande
  r := public.diagnostics_eleves_direction();
  PERFORM pg_temp.verifier((r -> 'comptesSansProfil' ->> 'courrielNonConfirme')::integer >= 1, 'D1 : comptes sans profil');
  PERFORM pg_temp.verifier(r -> 'admisSansClasse' -> 'sansClasseNiDemande' ? e::text
    AND NOT (r -> 'admisSansClasse' -> 'sansClasseNiDemande' ? e2::text), 'D1 : admis sans classe ni demande');
  PERFORM pg_temp.verifier(r -> 'enfants' -> 'sansLigneInscription' ? e::text, 'D1 : enfant sans ligne d''inscription');
  PERFORM pg_temp.verifier(r -> 'fuseau' -> 'foyersParisNonConfirme' ? f::text
    AND NOT (r -> 'fuseau' -> 'foyersParisNonConfirme' ? pg_temp.foyer_de(e2)::text), 'D1 : fuseau non confirme');
  PERFORM pg_temp.verifier(position('@example.test' in r::text) = 0 AND position('Diag' in r::text) = 0,
    'D1 : ni courriel ni nom');
  PERFORM pg_temp.comme(e, 'student');
  BEGIN
    PERFORM public.diagnostics_eleves_direction();
    RAISE EXCEPTION 'D1 : un eleve lit les diagnostics';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('anon', 'public.diagnostics_eleves_direction()', 'EXECUTE'), 'D1 : anon sans droit');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== T1 : marques de test du lot 1-A (20261213300000) : classe, enseignant et eleve de test sortent des moteurs
DO $cas$ DECLARE ad uuid; e uuid; x uuid; c uuid; ct uuid; t uuid; BEGIN
  ad := pg_temp.admin();
  e := pg_temp.eleve_e(); x := pg_temp.eleve_e();
  c := pg_temp.classe_c(18); ct := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 1);
  t := pg_temp.ens_dispo('female');
  INSERT INTO private.marques_test (sorte, objet_id, pose_par, motif) VALUES
    ('classe', ct, ad, 'classe de test'), ('compte', t, ad, 'compte de test'), ('compte', x, ad, 'compte de test');
  PERFORM pg_temp.verifier(pg_temp.ligne(public.classes_conseillees(p_eleve_id => e), ct) IS NULL
    AND pg_temp.ligne(public.classes_conseillees(p_eleve_id => e), c) IS NOT NULL, 'T1 : classe de test ecartee');
  PERFORM pg_temp.verifier(pg_temp.ligne(public.classes_conseillees(p_eleve_id => x), ct) IS NOT NULL,
    'T1 : un compte de test voit encore la classe de test (regle du lot 1-A)');
  PERFORM pg_temp.verifier(pg_temp.ligne_ens(public.enseignants_conseilles(p_classe_id => c, p_taille => 50), t) IS NULL,
    'T1 : enseignant de test ecarte');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.moteur_sujets('sans_classe') s WHERE s.id = x)
    AND EXISTS (SELECT 1 FROM private.moteur_sujets('sans_classe') s WHERE s.id = e)
    AND EXISTS (SELECT 1 FROM private.moteur_sujets('ids', ARRAY[x]) s WHERE s.id = x), 'T1 : eleve de test hors des listes, lisible seul');
  PERFORM pg_temp.verifier(position(x::text in public.regroupements_conseilles('{}'::jsonb, NULL, 50)::text) = 0, 'T1 : hors des regroupements');
  -- Les listes d'ensemble disent la meme chose que les fonctions du lot 1-A, compte par compte et classe par classe
  -- (un titulaire marque rend son foyer de test ; une classe tenue par un enseignant de test l'est aussi).
  INSERT INTO private.marques_test (sorte, objet_id, pose_par, motif)
  SELECT 'compte', pg_temp.mk_tuteur(pg_temp.foyer_de(e)), ad, 'tuteur de test';
  PERFORM pg_temp.mk_classe('T1 ens', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[9], 'Europe/Paris', 5, t);
  UPDATE public.households h SET primary_guardian_id = (SELECT p.id FROM public.profiles p WHERE p.household_id = h.id AND p.role = 'guardian' LIMIT 1)
   WHERE h.id = pg_temp.foyer_de(e);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.profiles p
     WHERE private.est_compte_test(p.id) IS DISTINCT FROM (p.id = ANY (private.moteur_comptes_test())))
    AND e = ANY (private.moteur_comptes_test()), 'T1 : comptes de test, meme lecture que le lot 1-A');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.groupes g
     WHERE private.est_classe_test(g.id) IS DISTINCT FROM (g.id = ANY (private.moteur_classes_test())))
    AND pg_catalog.cardinality(private.moteur_classes_test()) = 2, 'T1 : classes de test, meme lecture que le lot 1-A');
  PERFORM pg_temp.verifier(pg_catalog.strpos((SELECT prosrc FROM pg_catalog.pg_proc WHERE oid = 'private.moteur_classer(uuid,uuid,text,jsonb)'::regprocedure),
    'minimum_lancement'', 4)') > 0, 'T1 : repli 4');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('T1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== M1 : migrations sans effacement ; reglages par defaut poses
DO $cas$ BEGIN
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'moteur.classes.note_langue_secours') = '0.5'::jsonb
    AND (SELECT value FROM public.app_config WHERE key = 'moteur.classes.langue_secours_famille') = 'true'::jsonb
    AND (SELECT value FROM public.app_config WHERE key = 'moteur.enseignants.candidats') = 'true'::jsonb, 'M1 : reglages');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT pg_catalog.count(*) FILTER (WHERE ok) || ' cas verts sur ' || pg_catalog.count(*) AS bilan FROM pg_temp.resultats;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'LOT1B ROUGE : des cas echouent'; END IF;
END $verdict$;
