-- Cas 25 a 34 du jeu de reference des moteurs : moteur (b), les enseignants (MOTEURS.md §8.1).
-- Inclus par scenarios_moteurs_reference.sql (\ir) apres _moteurs_fixtures.sql.

-- ===== Cas 25 : charge (AUCUNE_CLASSE) : T1 sans classe devant T2 a deux classes
DO $cas$ DECLARE c uuid; t1 uuid; t2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  c := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'francais', 'lecture_lente', 5, true);
  t1 := pg_temp.ens_dispo('female'); t2 := pg_temp.ens_dispo('female'); PERFORM pg_temp.charger(t2, 2);
  r := public.enseignants_conseilles(p_classe_id => c);
  PERFORM pg_temp.verifier(r -> 'moteur' ->> 'mode' = 'creation', 'mode creation');
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t1::text, 'rang 1 attendu T1');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne_ens(r, t1), 'AUCUNE_CLASSE'), 'AUCUNE_CLASSE');
  PERFORM pg_temp.verifier(pg_temp.ligne_ens(r, t2) IS NOT NULL, 'T2 presente');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('25', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 26 : un enseignant (homme) parfait pour une classe de filles : present, bloque
DO $cas$ DECLARE c uuid; t1 uuid; t2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  c := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'francais', 'lecture_lente', 5, true);
  t1 := pg_temp.ens_dispo('male'); t2 := pg_temp.mk_ens('female', ARRAY['francais']); PERFORM pg_temp.mk_dispo(t2, ARRAY[1, 3], ARRAY[18, 18]);
  r := public.enseignants_conseilles(p_classe_id => c, p_exiger_disponibilites => false);
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t2::text, 'rang 1 attendu T2');
  PERFORM pg_temp.verifier('GENRE_INCOMPATIBLE' = ANY (pg_temp.codes(pg_temp.ligne_ens(r, t1), 'blocages')), 'T1 GENRE_INCOMPATIBLE');
  PERFORM pg_temp.verifier(pg_temp.ligne_ens(r, t2) ->> 'bande' IN ('conseille', 'possible'), 'T2 non bloque');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('26', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 27 : plafond de classes
DO $cas$ DECLARE c uuid; t1 uuid; t2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  c := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'francais', 'lecture_lente', 5, true);
  t1 := pg_temp.ens_dispo('female'); PERFORM pg_temp.charger(t1, 3);
  t2 := pg_temp.ens_dispo('female'); PERFORM pg_temp.charger(t2, 1);
  r := public.enseignants_conseilles(p_classe_id => c);
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t2::text, 'rang 1 attendu T2');
  PERFORM pg_temp.verifier('PLAFOND_CLASSES' = ANY (pg_temp.codes(pg_temp.ligne_ens(r, t1), 'blocages')), 'PLAFOND_CLASSES');
  PERFORM pg_temp.verifier((pg_temp.ligne_ens(r, t1) -> 'blocages' -> 0 -> 'valeurs' ->> 'classes') = '3', '3 sur 3');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('27', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 28 : chevauchement entre fuseaux (Paris 18 h = Londres 17 h)
DO $cas$ DECLARE c uuid; t1 uuid; t2 uuid; r jsonb; autre uuid; BEGIN
  PERFORM pg_temp.admin();
  c := pg_temp.mk_classe('Classe cible', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[17], 'Europe/London', 5, NULL);
  PERFORM pg_temp.remplir(c, 3);
  t1 := pg_temp.mk_ens('female', ARRAY['francais']); PERFORM pg_temp.mk_dispo(t1, ARRAY[1], ARRAY[18]);
  autre := pg_temp.mk_classe('Classe de T1', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, t1);
  t2 := pg_temp.mk_ens('female', ARRAY['francais']); PERFORM pg_temp.mk_dispo(t2, ARRAY[1], ARRAY[18]);
  r := public.enseignants_conseilles(p_classe_id => c);
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t2::text, 'rang 1 attendu T2');
  PERFORM pg_temp.verifier('CHEVAUCHE_UNE_CLASSE' = ANY (pg_temp.codes(pg_temp.ligne_ens(r, t1), 'blocages')), 'CHEVAUCHE_UNE_CLASSE');
  PERFORM pg_temp.verifier((pg_temp.ligne_ens(r, t1) -> 'blocages' -> 0 -> 'valeurs' ->> 'classe_id') = autre::text
    AND (pg_temp.ligne_ens(r, t1) -> 'blocages' -> 0 -> 'valeurs' ->> 'jour') = '1'
    AND (pg_temp.ligne_ens(r, t1) -> 'blocages' -> 0 -> 'valeurs' ->> 'heure') = '18', 'classe, jour, heure du conflit');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('28', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 29 : langue non enseignee
DO $cas$ DECLARE c uuid; t1 uuid; t2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  c := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'francais', 'lecture_lente', 5, true);
  t1 := pg_temp.ens_dispo('female', ARRAY['english']); t2 := pg_temp.ens_dispo('female', ARRAY['francais']);
  r := public.enseignants_conseilles(p_classe_id => c);
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t2::text, 'rang 1 attendu T2');
  PERFORM pg_temp.verifier('LANGUE_NON_ENSEIGNEE' = ANY (pg_temp.codes(pg_temp.ligne_ens(r, t1), 'blocages')), 'LANGUE_NON_ENSEIGNEE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('29', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 30 : reaffectation : celui qui connait la classe (4 seances tenues en remplacement)
DO $cas$ DECLARE c uuid; t0 uuid; t1 uuid; t2 uuid; r jsonb; i integer; s uuid; BEGIN
  PERFORM pg_temp.admin();
  t0 := pg_temp.ens_dispo('female');
  c := pg_temp.classe_c(18, 3, t0);
  t1 := pg_temp.ens_dispo('female'); t2 := pg_temp.ens_dispo('female');
  FOR i IN 1 .. 4 LOOP
    s := pg_temp.mk_session(c, t0, pg_catalog.now() - make_interval(days => i * 3), 60, 'ended');
    PERFORM pg_temp.mk_remplacement(s, t0, t1);
  END LOOP;
  r := public.enseignants_conseilles(p_classe_id => c);
  PERFORM pg_temp.verifier(r -> 'moteur' ->> 'mode' = 'reaffectation', 'mode reaffectation');
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t1::text, 'rang 1 attendu T1');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne_ens(r, t1), 'CONNAIT_LA_CLASSE'), 'CONNAIT_LA_CLASSE');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne_ens(r, t2), 'NE_CONNAIT_PAS_LA_CLASSE'), 'NE_CONNAIT_PAS_LA_CLASSE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('30', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 31 : reaffectation : le titulaire sort de l'univers
DO $cas$ DECLARE c uuid; t0 uuid; t1 uuid; t2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  t0 := pg_temp.ens_dispo('female'); c := pg_temp.classe_c(18, 3, t0);
  t1 := pg_temp.ens_dispo('female'); t2 := pg_temp.ens_dispo('female');
  r := public.enseignants_conseilles(p_classe_id => c);
  PERFORM pg_temp.verifier(pg_temp.ligne_ens(r, t0) IS NULL, 'titulaire absent des lignes');
  PERFORM pg_temp.verifier((r -> 'meta' -> 'compte' ->> 'total')::integer =
    (SELECT pg_catalog.count(*) - 1 FROM public.profiles WHERE role = 'teacher' AND deleted_at IS NULL), 'total = enseignants - 1');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('31', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 32 : remplacement : le genre et la langue sont des preferences, pas des filtres
DO $cas$ DECLARE c uuid; t0 uuid; t1 uuid; t2 uuid; t3 uuid; s uuid; r jsonb; d timestamptz; autre uuid; BEGIN
  PERFORM pg_temp.admin();
  d := pg_catalog.date_trunc('day', pg_catalog.now()) + interval '3 days 16 hours';
  t0 := pg_temp.mk_ens('female', ARRAY['francais']); c := pg_temp.classe_c(18, 3, t0);
  s := pg_temp.mk_session(c, t0, d);
  t1 := pg_temp.mk_ens('male', ARRAY['francais']); t2 := pg_temp.mk_ens('female', ARRAY['english']); t3 := pg_temp.mk_ens('female', ARRAY['francais']);
  autre := pg_temp.mk_classe('Classe de T3', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, t3);
  PERFORM pg_temp.mk_session(autre, t3, d, 60);
  r := public.enseignants_conseilles(p_session_id => s);
  PERFORM pg_temp.verifier(r -> 'moteur' ->> 'mode' = 'remplacement', 'mode remplacement');
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t2::text, 'rang 1 attendu T2 (rang 2)');
  PERFORM pg_temp.verifier((pg_temp.ligne_ens(r, t2) ->> 'rang_remplacement') = '2' AND (pg_temp.ligne_ens(r, t1) ->> 'rang_remplacement') = '3', 'rangs 2 et 3');
  PERFORM pg_temp.verifier('OCCUPE_A_CETTE_HEURE' = ANY (pg_temp.codes(pg_temp.ligne_ens(r, t3), 'blocages')), 'T3 OCCUPE_A_CETTE_HEURE');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(pg_temp.ligne_ens(r, t1) -> 'blocages') = 0, 'T1 non bloque : le genre est souple');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne_ens(r, t1), 'RANG_LANGUE'), 'raison RANG_LANGUE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('32', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 33 : remplacement : le maximum de classes ne s'applique pas
DO $cas$ DECLARE c uuid; t0 uuid; t1 uuid; s uuid; r jsonb; d timestamptz; BEGIN
  PERFORM pg_temp.admin();
  d := pg_catalog.date_trunc('day', pg_catalog.now()) + interval '3 days 16 hours';
  t0 := pg_temp.mk_ens('female', ARRAY['francais']); c := pg_temp.classe_c(18, 3, t0); s := pg_temp.mk_session(c, t0, d);
  t1 := pg_temp.mk_ens('female', ARRAY['francais']); PERFORM pg_temp.charger(t1, 3);
  r := public.enseignants_conseilles(p_session_id => s);
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t1::text AND (pg_temp.ligne_ens(r, t1) ->> 'rang_remplacement') = '1', 'T1 rang 1 malgre 3 classes');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(pg_temp.ligne_ens(r, t1) -> 'blocages') = 0, 'pas de PLAFOND_CLASSES en remplacement');
  PERFORM pg_temp.verifier(pg_temp.ligne_ens(r, t1) ->> 'bande' = 'conseille', 'T1 conseille');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('33', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 34 : enseigner deja a la soeur : souple, jamais bloquant
DO $cas$ DECLARE c uuid; f uuid; x uuid; y uuid; g uuid; t1 uuid; t2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  c := pg_temp.classe_c(18, 0, NULL, 'enfant_6_9', 0, 'francais', 'lecture_lente', 5, true);
  x := pg_temp.mk_eleve('Frere', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f); PERFORM pg_temp.membre(c, x);
  PERFORM pg_temp.remplir(c, 2);
  t1 := pg_temp.ens_dispo('female'); t2 := pg_temp.ens_dispo('female');
  g := pg_temp.mk_classe('Classe de T1', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[9], 'Europe/Paris', 5, t1);
  y := pg_temp.mk_eleve('Soeur', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f); PERFORM pg_temp.membre(g, y);
  PERFORM pg_temp.mk_classe('Classe de T2', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[9], 'Europe/Paris', 5, t2);
  r := public.enseignants_conseilles(p_classe_id => c);
  PERFORM pg_temp.verifier(pg_temp.rang1_ens(r) = t2::text, 'rang 1 attendu T2');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne_ens(r, t1), 'ENSEIGNE_DEJA_A_LA_FRATRIE'), 'ENSEIGNE_DEJA_A_LA_FRATRIE');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(pg_temp.ligne_ens(r, t1) -> 'blocages') = 0, 'T1 non bloquee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('34', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;
