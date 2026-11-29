-- GESTION-CLASSES CL-S1 CORRECTIFS : scenarios de la migration 20261210198500.
--  A. AR2 : un candidat en recrutement est refuse par la porte et absent des lectures ; un enseignant confirme et un
--     enseignant importe (sans candidature) passent ; une classe deja tenue n'est pas touchee ; l'aide dit la meme chose
--     que private.lp_phase.
--  B. La photo : une seule regle (avatar de student_profiles, repli sur la photo du profil) pour la porte, le moteur, les
--     signaux et la vitrine ; le chemin de l'application (public.poser_photo_eleve) rend l'enfant placable.
--  D. AR2 dans le remplacement (eligibilite, compatibilite, liste des remplacants possibles).
--  C. AR3 : le nom de la banque d'un autre genre est remplace quand le premier eleve fixe le genre ; un nom saisi ne l'est
--     jamais ; la banque epuisee laisse le nom et le dit au journal.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule.
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

BEGIN;

CREATE FUNCTION pg_temp.mk_cand(p_profil uuid, p_etape text, p_issue text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (type_code, profile_id, genre, nom_complet, etape, etat, issue, source)
  VALUES ('enseignant', p_profil, 'female', 'Candidat Fixture', p_etape,
          CASE p_etape WHEN 'prequalification' THEN 'en_examen' WHEN 'verifications' THEN 'en_examen' END,
          p_issue, 'invitation');
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;

-- ===== A. AR2 : l'eligibilite des enseignants
DO $a$
DECLARE
  v_admin uuid; t_cand uuid; t_ver uuid; t_conf uuid; t_imp uuid; t_ref uuid; t_ret uuid; t_tenu uuid;
  c uuid; c_tenue uuid; v_r jsonb; v_ligne jsonb; v_msg text; v_ids uuid[]; i integer;
BEGIN
  v_admin := pg_temp.admin();
  t_cand := pg_temp.ens_dispo('female');   -- prequalification
  t_ver  := pg_temp.ens_dispo('female');   -- verifications
  t_conf := pg_temp.ens_dispo('female');   -- en cours, confirmee
  t_imp  := pg_temp.ens_dispo('female');   -- importe : aucune candidature
  t_ref  := pg_temp.ens_dispo('female');   -- candidature refusee
  t_ret  := pg_temp.ens_dispo('female');   -- candidature retiree
  PERFORM pg_temp.mk_cand(t_cand, 'prequalification', 'en_cours');
  PERFORM pg_temp.mk_cand(t_ver,  'verifications',    'en_cours');
  PERFORM pg_temp.mk_cand(t_conf, 'confirmee',        'en_cours');
  PERFORM pg_temp.mk_cand(t_ref,  'verifications',    'refusee');
  PERFORM pg_temp.mk_cand(t_ret,  'prequalification', 'retiree');
  c := pg_temp.mk_classe('CL-S1 A', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);

  -- La porte : refuse un candidat, laisse passer les deux autres.
  FOREACH t_tenu IN ARRAY ARRAY[t_cand, t_ver, t_ref, t_ret] LOOP
    BEGIN
      PERFORM app_private.verifier_affectation_enseignant(c, t_tenu, true);
      RAISE EXCEPTION 'A1 : la porte a laisse passer un candidat';
    EXCEPTION WHEN OTHERS THEN
      IF SQLERRM NOT LIKE 'enseignant pas encore recrute%' THEN RAISE EXCEPTION 'A1 : refus inattendu : %', SQLERRM; END IF;
    END;
  END LOOP;
  PERFORM app_private.verifier_affectation_enseignant(c, t_conf, true);
  PERFORM app_private.verifier_affectation_enseignant(c, t_imp, true);
  -- Un enseignant absent garde son message d'avant.
  BEGIN
    PERFORM app_private.verifier_affectation_enseignant(c, NULL, true);
    RAISE EXCEPTION 'A1 : un enseignant nul a passe';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'classe ou enseignant absent' THEN RAISE EXCEPTION 'A1 : message nul inattendu : %', SQLERRM; END IF;
  END;

  -- L'aide dit la meme chose que lp_phase : "candidat" <=> non recrute.
  PERFORM pg_temp.verifier(NOT private.enseignant_recrute(t_cand) AND NOT private.enseignant_recrute(t_ver)
    AND NOT private.enseignant_recrute(t_ref) AND NOT private.enseignant_recrute(t_ret)
    AND private.enseignant_recrute(t_conf) AND private.enseignant_recrute(t_imp)
    AND NOT private.enseignant_recrute(NULL), 'A2 : l''aide se trompe');
  PERFORM pg_temp.verifier(NOT EXISTS (
    SELECT 1 FROM public.candidatures k
     WHERE k.type_code = 'enseignant' AND k.profile_id = ANY (ARRAY[t_cand, t_ver, t_conf, t_ref, t_ret])
       AND (private.lp_phase(k) ->> 'phase' = 'candidat') = private.enseignant_recrute(k.profile_id)),
    'A3 : l''aide diverge de private.lp_phase');

  -- Le moteur : le blocage nomme, et rien d'autre pour les eligibles ; parite avec la porte pour les six.
  FOREACH t_tenu IN ARRAY ARRAY[t_cand, t_ver, t_conf, t_imp, t_ref, t_ret] LOOP
    FOR i IN 1 .. 2 LOOP
      v_r := public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => (i = 1), p_taille => 50);
      v_ligne := pg_temp.ligne_ens(v_r, t_tenu);
      PERFORM pg_temp.verifier(v_ligne IS NOT NULL, 'A4 : ligne absente');
      PERFORM pg_temp.verifier(
        ('CANDIDAT_EN_RECRUTEMENT' = ANY (pg_temp.codes(v_ligne, 'blocages'))) = NOT private.enseignant_recrute(t_tenu),
        'A4 : blocage CANDIDAT_EN_RECRUTEMENT absent ou en trop');
      BEGIN
        PERFORM app_private.verifier_affectation_enseignant(c, t_tenu, (i = 1));
        PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(v_ligne -> 'blocages') = 0, 'A5 : parite : la porte passe, le moteur bloque');
      EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE 'A5%' THEN RAISE; END IF;
        PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(v_ligne -> 'blocages') > 0, 'A5 : parite : la porte refuse (' || SQLERRM || '), le moteur ne bloque pas');
      END;
    END LOOP;
  END LOOP;
  -- Mode remplacement : le blocage joue aussi.
  -- (la liste de remplacement n'est pas montee ici : la classe est en attente ; le blocage est commun aux modes, relu dans la definition)
  PERFORM pg_temp.verifier(pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
    WHERE p.oid = 'public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)'::pg_catalog.regprocedure),
    'CANDIDAT_EN_RECRUTEMENT') < pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p
    WHERE p.oid = 'public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)'::pg_catalog.regprocedure),
    'OCCUPE_A_CETTE_HEURE'), 'A6 : le blocage doit preceder la separation des modes');

  -- Les lectures : enseignants_pour_classe (par la porte), enseignants_pour_public, enseignants_pour.
  SELECT pg_catalog.array_agg(x.teacher_id) INTO v_ids FROM public.enseignants_pour_classe(c) x;
  PERFORM pg_temp.verifier(v_ids @> ARRAY[t_conf, t_imp] AND NOT (v_ids && ARRAY[t_cand, t_ver, t_ref, t_ret]),
    'A7 : enseignants_pour_classe');
  SELECT pg_catalog.array_agg(x.teacher_id) INTO v_ids FROM public.enseignants_pour_public('enfant') x;
  PERFORM pg_temp.verifier(v_ids @> ARRAY[t_conf, t_imp] AND NOT (v_ids && ARRAY[t_cand, t_ver, t_ref, t_ret]),
    'A8 : enseignants_pour_public');
  SELECT pg_catalog.array_agg(x.teacher_id) INTO v_ids FROM public.enseignants_pour(pg_temp.eleve_e()) x;
  PERFORM pg_temp.verifier(v_ids @> ARRAY[t_conf, t_imp] AND NOT (v_ids && ARRAY[t_cand, t_ver, t_ref, t_ret]),
    'A9 : enseignants_pour');

  -- Une classe deja tenue par un candidat n'est ni retiree ni bloquee (la base, appelee par les declencheurs d'horaire
  -- et par regler_genre_classe_admin, ne regarde pas le recrutement).
  t_tenu := pg_temp.ens_dispo('female');
  c_tenue := pg_temp.mk_classe('CL-S1 A tenue', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, t_tenu);
  PERFORM pg_temp.mk_cand(t_tenu, 'prequalification', 'en_cours');
  PERFORM pg_temp.verifier((SELECT g.teacher_id FROM public.groupes g WHERE g.id = c_tenue) = t_tenu, 'A10 : la classe tenue a change');
  PERFORM app_private.verifier_affectation_enseignant_base(c_tenue, t_tenu, false);
  BEGIN
    PERFORM app_private.verifier_affectation_enseignant(c_tenue, t_tenu, false);
    RAISE EXCEPTION 'A10 : la porte n''a pas refuse le re-assignement d''un candidat';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM NOT LIKE 'enseignant pas encore recrute%' THEN RAISE EXCEPTION 'A10 : %', SQLERRM; END IF;
  END;
  RAISE NOTICE 'A (AR2) : ok';
END $a$;

-- ===== B. La photo : une seule regle (avatar de student_profiles, repli sur la photo du profil), pour la porte, le moteur,
--         les signaux et la vitrine
DO $b$
DECLARE
  ens uuid; cl uuid; s_aucune uuid; s_avatar uuid; s_profil uuid; s_deux uuid; s_vide uuid; s_app uuid; v_s uuid;
  v_r jsonb; v_ligne jsonb; v_moteur boolean; v_porte boolean; v_attendu boolean; v_n integer := 0;
  v_foyer uuid; v_tuteur uuid; v_refus text[]; v_vit jsonb;
BEGIN
  PERFORM pg_temp.admin();
  ens := pg_temp.mk_ens('female', ARRAY['francais']);
  cl := pg_temp.mk_classe('CL-S1 B', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  s_aucune := pg_temp.eleve_e(NULL, false);            -- ni avatar ni photo de profil
  s_avatar := pg_temp.eleve_e(NULL, true);              -- avatar seul (student_profiles) : ou l'application ecrit la photo
  s_profil := pg_temp.eleve_e(NULL, false);             -- photo de profil seule : repli
  s_deux   := pg_temp.eleve_e(NULL, true);
  s_vide   := pg_temp.eleve_e(NULL, false);             -- cles faites d'espaces : pas une photo
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET photo_storage_key = 'photos/' || s_profil::text || '/p.jpg' WHERE id = s_profil;
  UPDATE public.profiles SET photo_storage_key = 'photos/' || s_deux::text || '/p.jpg' WHERE id = s_deux;
  UPDATE public.student_profiles SET avatar_storage_key = '   ' WHERE profile_id = s_vide;
  UPDATE public.profiles SET photo_storage_key = '  ' WHERE id = s_vide;
  PERFORM set_config('session_replication_role', 'origin', true);
  FOREACH v_s IN ARRAY ARRAY[s_aucune, s_avatar, s_profil, s_deux, s_vide] LOOP
    v_r := public.classes_conseillees(p_eleve_id => v_s, p_taille => 50);
    v_ligne := pg_temp.ligne(v_r, cl);
    PERFORM pg_temp.verifier(v_ligne IS NOT NULL, 'B1 : classe absente de la liste');
    v_moteur := pg_catalog.jsonb_array_length(v_ligne -> 'blocages') = 0
                AND pg_catalog.jsonb_array_length(v_r -> 'sujet' -> 'prerequis') = 0;
    v_refus := private.ge_placement_refus(v_s, cl);
    v_porte := coalesce(pg_catalog.cardinality(v_refus), 0) = 0;
    v_attendu := (v_s = s_avatar OR v_s = s_profil OR v_s = s_deux);
    v_n := v_n + 1;
    PERFORM pg_temp.verifier(v_moteur = v_porte, 'B2 : parite photo rompue pour le cas ' || v_n
      || ' (moteur ' || v_moteur || ', porte ' || v_porte || ')');
    PERFORM pg_temp.verifier(v_porte = v_attendu, 'B3 : la porte n''a pas la valeur attendue pour le cas ' || v_n);
    PERFORM pg_temp.verifier(('photo_manquante' = ANY (private.ge_signaux(v_s))) = NOT v_attendu,
      'B4 : le signal photo_manquante ne suit pas la regle pour le cas ' || v_n);
    PERFORM pg_temp.verifier((private.vitrine_cartes(v_s, 'Europe/Paris', NULL) -> 'sujet' ->> 'photo')::boolean = v_attendu,
      'B5 : la vitrine ne suit pas la regle pour le cas ' || v_n);
  END LOOP;

  -- Le chemin de l'application : le tuteur pose la photo de son enfant par public.poser_photo_eleve.
  v_foyer := pg_temp.mk_foyer();
  s_app := pg_temp.mk_eleve('Enfant du tuteur', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', v_foyer, false);
  v_tuteur := gen_random_uuid();
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(v_tuteur);
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  VALUES (v_tuteur, 'FXG' || pg_temp.alea(13), 'guardian', v_foyer, 'Tuteur', 'Fixture', 'active', 'female');
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.mk_demande(s_app, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  PERFORM pg_temp.verifier('photo_manquante' = ANY (private.ge_placement_refus(s_app, cl)), 'B7 : sans photo, la porte devrait refuser');
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', v_tuteur,
    'app_metadata', pg_catalog.jsonb_build_object('role', 'guardian', 'household_id', v_foyer))::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_tuteur::text, true);
  PERFORM public.poser_photo_eleve(s_app, s_app::text || '/photo.jpg');
  PERFORM pg_temp.verifier((SELECT sp.avatar_storage_key FROM public.student_profiles sp WHERE sp.profile_id = s_app) IS NOT NULL
    AND (SELECT p.photo_storage_key FROM public.profiles p WHERE p.id = s_app) IS NULL,
    'B8 : poser_photo_eleve n''ecrit pas la ou on le croit');
  PERFORM pg_temp.verifier(NOT ('photo_manquante' = ANY (private.ge_placement_refus(s_app, cl))),
    'B9 : un enfant dont le tuteur a pose la photo est encore refuse (photo_manquante)');
  PERFORM pg_temp.verifier(NOT ('photo_manquante' = ANY (private.ge_signaux(s_app))), 'B10 : signal photo_manquante en trop');
  PERFORM pg_temp.admin();
  v_r := public.classes_conseillees(p_eleve_id => s_app, p_taille => 50);
  v_ligne := pg_temp.ligne(v_r, cl);
  PERFORM pg_temp.verifier(v_ligne IS NOT NULL AND pg_catalog.jsonb_array_length(v_ligne -> 'blocages') = 0
    AND pg_catalog.jsonb_array_length(v_r -> 'sujet' -> 'prerequis') = 0, 'B11 : le moteur ne dit pas placement possible');
  RAISE NOTICE 'B (photo) : ok';
END $b$;

-- ===== C. AR3 : le nom de la banque quand le premier eleve fixe le genre
DO $c$
DECLARE
  v_admin uuid; fille uuid; garcon uuid; k_banque uuid; k_ok uuid; k_saisi uuid; k_renomme uuid; k_vide uuid;
  v_nom_avant text; v_banque_avant smallint; v_g public.groupes%ROWTYPE; v_genre_nom text; v_n integer; v_res text;
BEGIN
  v_admin := pg_temp.admin();
  fille := pg_temp.mk_eleve('Fille', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  garcon := pg_temp.mk_eleve('Garcon', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');

  -- C1 : une classe vide, nommee par la banque avec un nom d'homme, genre non regle ; une fille arrive.
  INSERT INTO public.groupes (teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, etat, genre_public, mixte)
  VALUES (NULL, 'enfant', 5, '', 1, 9, 'Europe/Paris', 'en_attente_enseignant', 'hommes', false) RETURNING id INTO k_banque;
  UPDATE public.groupes SET genre_public = 'indetermine' WHERE id = k_banque;
  SELECT * INTO v_g FROM public.groupes WHERE id = k_banque;
  PERFORM pg_temp.verifier(v_g.nom_banque_id IS NOT NULL, 'C0 : la classe n''a pas de nom de la banque');
  SELECT b.genre INTO v_genre_nom FROM private.noms_classes b WHERE b.id = v_g.nom_banque_id;
  PERFORM pg_temp.verifier(v_genre_nom = 'hommes', 'C0 : nom de la banque attendu masculin');
  v_nom_avant := v_g.libelle; v_banque_avant := v_g.nom_banque_id;
  v_res := private.ge_fixer_genre_classe(fille, k_banque);
  SELECT * INTO v_g FROM public.groupes WHERE id = k_banque;
  SELECT b.genre INTO v_genre_nom FROM private.noms_classes b WHERE b.id = v_g.nom_banque_id AND b.nom_fr = v_g.libelle;
  PERFORM pg_temp.verifier(v_res = 'femmes' AND v_g.genre_public = 'femmes', 'C1 : le genre n''est pas fixe');
  PERFORM pg_temp.verifier(v_g.libelle <> v_nom_avant AND v_genre_nom = 'femmes', 'C1 : le nom n''est pas passe a la banque des filles');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.ge_journal j
     WHERE j.geste = 'nom_banque_rectifie' AND j.cible_id = k_banque AND j.issue = 'fait'
       AND j.details ->> 'nomAvant' = v_nom_avant AND j.details ->> 'nomApres' = v_g.libelle), 'C1 : pas de trace au journal');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM public.groupes g
     WHERE g.ended_at IS NULL AND pg_catalog.lower(g.libelle) = pg_catalog.lower(v_g.libelle)) = 1, 'C1 : nom en double');

  -- C2 : un nom saisi par la direction n'est jamais touche (meme masculin, meme classe vide).
  INSERT INTO public.groupes (teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, etat, genre_public, mixte)
  VALUES (NULL, 'enfant', 5, 'Classe de la direction CL-S1', 2, 9, 'Europe/Paris', 'en_attente_enseignant', 'indetermine', false)
  RETURNING id INTO k_saisi;
  PERFORM pg_temp.verifier((SELECT g.nom_banque_id IS NULL FROM public.groupes g WHERE g.id = k_saisi), 'C2 : un nom saisi porte un marqueur de banque');
  v_res := private.ge_fixer_genre_classe(fille, k_saisi);
  PERFORM pg_temp.verifier(v_res = 'femmes' AND (SELECT g.libelle FROM public.groupes g WHERE g.id = k_saisi) = 'Classe de la direction CL-S1',
    'C2 : un nom saisi a ete touche');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'nom_banque_rectifie' AND j.cible_id = k_saisi), 'C2 : trace en trop');

  -- C3 : un nom de la banque que la direction a ensuite renomme n'est plus de la banque.
  INSERT INTO public.groupes (teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, etat, genre_public, mixte)
  VALUES (NULL, 'enfant', 5, '', 3, 9, 'Europe/Paris', 'en_attente_enseignant', 'hommes', false) RETURNING id INTO k_renomme;
  UPDATE public.groupes SET genre_public = 'indetermine' WHERE id = k_renomme;
  UPDATE public.groupes SET libelle = 'Renommee par la direction CL-S1' WHERE id = k_renomme;
  v_res := private.ge_fixer_genre_classe(fille, k_renomme);
  PERFORM pg_temp.verifier((SELECT g.libelle FROM public.groupes g WHERE g.id = k_renomme) = 'Renommee par la direction CL-S1',
    'C3 : un nom renomme a ete touche');

  -- C4 : un nom de la banque du bon genre reste.
  INSERT INTO public.groupes (teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, etat, genre_public, mixte)
  VALUES (NULL, 'enfant', 5, '', 4, 9, 'Europe/Paris', 'en_attente_enseignant', 'hommes', false) RETURNING id INTO k_ok;
  UPDATE public.groupes SET genre_public = 'indetermine' WHERE id = k_ok;
  SELECT g.libelle INTO v_nom_avant FROM public.groupes g WHERE g.id = k_ok;
  v_res := private.ge_fixer_genre_classe(garcon, k_ok);
  PERFORM pg_temp.verifier(v_res = 'hommes' AND (SELECT g.libelle FROM public.groupes g WHERE g.id = k_ok) = v_nom_avant,
    'C4 : un nom du bon genre a change');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'nom_banque_rectifie' AND j.cible_id = k_ok), 'C4 : trace en trop');

  -- C5 : la banque des filles epuisee : le nom reste, le journal le dit (rien ne casse).
  UPDATE private.noms_classes SET genre = 'hommes', rang = rang + 1000 WHERE genre = 'femmes';   -- annule a la fin
  INSERT INTO public.groupes (teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, etat, genre_public, mixte)
  VALUES (NULL, 'enfant', 5, '', 5, 9, 'Europe/Paris', 'en_attente_enseignant', 'hommes', false) RETURNING id INTO k_vide;
  UPDATE public.groupes SET genre_public = 'indetermine' WHERE id = k_vide;
  SELECT g.libelle INTO v_nom_avant FROM public.groupes g WHERE g.id = k_vide;
  v_res := private.ge_fixer_genre_classe(fille, k_vide);
  PERFORM pg_temp.verifier(v_res = 'femmes' AND (SELECT g.libelle FROM public.groupes g WHERE g.id = k_vide) = v_nom_avant,
    'C5 : le nom a change alors que la banque est epuisee');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.ge_journal j
     WHERE j.geste = 'nom_banque_rectifie' AND j.cible_id = k_vide AND j.issue = 'refuse' AND j.code = 'aucun_nom_libre'), 'C5 : pas de trace');
  RAISE NOTICE 'C (AR3) : ok';
END $c$;

-- ===== D. AR2 dans le remplacement : un candidat en recrutement n'est ni eligible ni compatible
DO $d$
DECLARE
  t_titulaire uuid; t_cand uuid; t_conf uuid; t_imp uuid; c uuid; v_seance uuid; v_liste jsonb;
BEGIN
  PERFORM pg_temp.admin();
  t_titulaire := pg_temp.ens_dispo('female');
  t_cand := pg_temp.ens_dispo('female');
  t_conf := pg_temp.ens_dispo('female');
  t_imp  := pg_temp.ens_dispo('female');
  PERFORM pg_temp.mk_cand(t_cand, 'verifications', 'en_cours');
  PERFORM pg_temp.mk_cand(t_conf, 'confirmee', 'en_cours');
  c := pg_temp.mk_classe('CL-S1 D', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, t_titulaire);
  v_seance := gen_random_uuid();
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, groupe_id)
  VALUES (v_seance, t_titulaire, pg_catalog.now() + interval '3 days', pg_catalog.now() + interval '3 days 1 hour', 'planned', c);
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier(private.remplacant_eligible_sans_genre(v_seance, t_conf)
    AND private.remplacant_eligible_sans_genre(v_seance, t_imp)
    AND NOT private.remplacant_eligible_sans_genre(v_seance, t_cand), 'D1 : remplacant_eligible_sans_genre');
  PERFORM pg_temp.verifier(public.remplacement_enseignant_compatible(v_seance, t_conf)
    AND public.remplacement_enseignant_compatible(v_seance, t_imp)
    AND NOT public.remplacement_enseignant_compatible(v_seance, t_cand), 'D2 : remplacement_enseignant_compatible');
  v_liste := public.remplacants_possibles_seance(v_seance);
  PERFORM pg_temp.verifier(v_liste @> pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('enseignant_id', t_conf))
    AND v_liste @> pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('enseignant_id', t_imp))
    AND NOT (v_liste @> pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('enseignant_id', t_cand))),
    'D3 : remplacants_possibles_seance ' || v_liste::text);
  RAISE NOTICE 'D (remplacement) : ok';
END $d$;

ROLLBACK;
SELECT 'CL-S1 : tous les scenarios sont verts' AS verdict;
