-- GE V1-S-MOTEURS : le jeu de reference des moteurs (MOTEURS.md §8.1) : 44 cas.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Rien ne survit : chaque cas est
-- une sous-transaction annulee. Un cas rouge ecrit son motif ; le script echoue a la fin s'il en reste un.
-- Aucun nom reel. Tranches d'age de la base : enfant_6_9 (ordre 1), enfant_10_13 (2), ado_14_17 (3), adulte_18_plus.
-- Langues de la base : francais, english, ar, ... (« anglais » n'existe pas).
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

-- ===== Cas 1 : horaire identique devant horaire a une heure
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(); c1 := pg_temp.classe_c(18); c2 := pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'bande' = 'conseille', 'C1 conseillee');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne(r, c1), 'HORAIRE_IDENTIQUE'), 'HORAIRE_IDENTIQUE');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c2) ->> 'bande' = 'possible', 'C2 possible, pas ecartee');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne(r, c2), 'HORAIRE_PROCHE'), 'HORAIRE_PROCHE sur C2');
  PERFORM pg_temp.verifier((r -> 'meta' -> 'compte' ->> 'total') = '2', 'deux lignes');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 2 : la classe la plus proche de son plafond (R2), l'autre jamais absente
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; ec numeric; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(); c1 := pg_temp.classe_c(18, 4); c2 := pg_temp.classe_c(18, 2, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne(r, c1), 'PLACE_DERNIERE'), 'PLACE_DERNIERE');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c2) ->> 'bande' = 'possible', 'C2 possible');
  ec := (pg_temp.ligne(r, c1) ->> 'score')::numeric - (pg_temp.ligne(r, c2) ->> 'score')::numeric;
  PERFORM pg_temp.verifier(ec BETWEEN 0.0416 AND 0.0418, 'ecart 0,042 : ' || ec);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 3 : classe pleine montree bloquee ; une autre est conseillee
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(); c1 := pg_temp.classe_c(18, 5); c2 := pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'bande' = 'ne_convient_pas', 'C1 presente en ne_convient_pas');
  PERFORM pg_temp.verifier('CLASSE_PLEINE' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'blocages')), 'CLASSE_PLEINE');
  PERFORM pg_temp.verifier(r -> 'suite' ->> 'code' <> 'LIBERER_UNE_PLACE', 'suite pas LIBERER');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 4 : seule classe pleine
DO $cas$ DECLARE e uuid; c1 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(); c1 := pg_temp.classe_c(18, 5);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(r -> 'meta' ->> 'aucun_conseil' = 'AUCUNE_COMPATIBLE', 'AUCUNE_COMPATIBLE : ' || (r -> 'meta')::text);
  PERFORM pg_temp.verifier(r -> 'suite' ->> 'code' = 'LIBERER_UNE_PLACE', 'LIBERER_UNE_PLACE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 5 : la soeur est deja dans C1 ; C2 identique sans elle
DO $cas$ DECLARE f uuid; e uuid; s uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.eleve_e(f);
  s := pg_temp.mk_eleve('Soeurfixture', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  c1 := pg_temp.classe_c(18); c2 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 1);
  PERFORM pg_temp.membre(c1, s);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier('FRATRIE_MEME_CLASSE' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'blocages')), 'FRATRIE_MEME_CLASSE');
  PERFORM pg_temp.verifier(position('Soeurfixture' in r::text) = 0, 'aucun nom de la fratrie dans la reponse');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 6 : adulte titulaire, sa fille dans C ; classe d'adultes A1
DO $cas$ DECLARE f uuid; m uuid; fille uuid; c uuid; a1 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  m := pg_temp.mk_eleve('Titulaire', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente', f);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET role = 'guardian' WHERE id = m;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.mk_demande(m, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'adulte', 'francais', 'lecture_lente');
  fille := pg_temp.mk_eleve('Fille', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  c := pg_temp.classe_c(18); PERFORM pg_temp.membre(c, fille);
  a1 := pg_temp.mk_classe('Classe adultes', 'adulte', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18],
          'Europe/Paris', 6, pg_temp.mk_ens('female', ARRAY['francais']));
  PERFORM pg_temp.remplir(a1, 3, 'female', 'adulte_18_plus', 'autonomous');
  r := public.classes_conseillees(p_eleve_id => m);
  PERFORM pg_temp.verifier(r -> 'sujet' ->> 'type_public' = 'adulte', 'lue comme adulte malgre son role');
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = a1::text, 'rang 1 attendu A1');
  PERFORM pg_temp.verifier('PUBLIC_DIFFERENT' = ANY (pg_temp.codes(pg_temp.ligne(r, c), 'blocages')), 'C PUBLIC_DIFFERENT');
  PERFORM pg_temp.verifier(NOT ('FRATRIE_MEME_CLASSE' = ANY (pg_temp.codes(pg_temp.ligne(r, c), 'blocages'))), 'pas de fratrie pour un adulte');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 7 : un garcon ; C1 filles, C2 garcons
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Garcon', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(e, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  c1 := pg_temp.classe_c(18);
  c2 := pg_temp.mk_classe('Classe garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18],
          'Europe/Paris', 5, pg_temp.mk_ens('male', ARRAY['francais']), false, 1);
  PERFORM pg_temp.remplir(c2, 3, 'male');
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier('GENRE_INCOMPATIBLE' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'blocages')), 'GENRE_INCOMPATIBLE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('7', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 8 : classe mixte d'enfants, reglage eteint
-- SCENARIOS-ROUGES (11/12/2026) : MIX-ACTIVER (20261210207400, directeur, 03/12/2026) allume classes.mixite_enfants par
-- defaut ; le cas l'eteint lui-meme, comme scenarios_cl_s2.sql (annule avec le cas).
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'classes.mixite_enfants';
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.mk_classe('Classe mixte', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18],
          'Europe/Paris', 5, pg_temp.mk_ens('female', ARRAY['francais']), true);
  c2 := pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier('MIXITE_ENFANTS_FERMEE' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'blocages')), 'MIXITE_ENFANTS_FERMEE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('8', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 9 : le meme, reglage de mixite allume
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  e := pg_temp.eleve_e();
  c1 := pg_temp.mk_classe('Classe mixte', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18],
          'Europe/Paris', 5, pg_temp.mk_ens('female', ARRAY['francais']), true);
  PERFORM pg_temp.remplir(c1, 3, 'female');
  c2 := pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1 (mixte, meme horaire)');
  PERFORM pg_temp.verifier(NOT ('MIXITE_ENFANTS_FERMEE' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'blocages'))), 'C1 plus bloquee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('9', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 10 : genre de la classe a regler (M4 bis du 29/11) : vide = possible avec reserve, non vide = bloquee
DO $cas$ DECLARE e uuid; c1 uuid; c1b uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.mk_classe('Classe sans genre vide', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18],
          'Europe/Paris', 5, pg_temp.mk_ens('female', ARRAY['francais']), false);
  c1b := pg_temp.mk_classe('Classe sans genre non vide', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18],
          'Europe/Paris', 5, pg_temp.mk_ens('female', ARRAY['francais']), false, 2);
  PERFORM pg_temp.remplir(c1b, 2);
  c2 := pg_temp.classe_c(19, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier('GENRE_CLASSE_A_REGLER' = ANY (pg_temp.codes(pg_temp.ligne(r, c1b), 'blocages')), 'non vide : GENRE_CLASSE_A_REGLER');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(pg_temp.ligne(r, c1) -> 'blocages') = 0, 'vide : plus bloquee');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'bande' = 'possible', 'vide : possible, jamais conseillee');
  PERFORM pg_temp.verifier('GENRE_FIXE_PAR_LE_PREMIER_ELEVE' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'reserves'))
    AND pg_temp.a_raison(pg_temp.ligne(r, c1), 'GENRE_FIXE_PAR_LE_PREMIER_ELEVE'), 'reserve et raison « le premier eleve fixe le genre »');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('10', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 11 : une famille de New York ; C1 Paris, C2 Londres : meme instant toute l'annee
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; v_exp jsonb; l1 jsonb; l2 jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Newyorkaise', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(e, ARRAY[1], ARRAY[12], 'America/New_York', 'enfant', 'francais', 'lecture_lente');
  c1 := pg_temp.mk_classe('Classe Paris', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5,
          pg_temp.mk_ens('female', ARRAY['francais']), false, 0);
  PERFORM pg_temp.remplir(c1, 4);
  c2 := pg_temp.mk_classe('Classe Londres', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[17], 'Europe/London', 5,
          pg_temp.mk_ens('female', ARRAY['francais']), false, 1);
  PERFORM pg_temp.remplir(c2, 2);
  r := public.classes_conseillees(p_eleve_id => e);
  v_exp := private.moteur_ressemblance_horaire(
    pg_catalog.jsonb_build_object('creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('m', to_jsonb(private.moteur_minutes(1, 12, 'America/New_York'))))),
    pg_catalog.jsonb_build_object('creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('m', to_jsonb(private.moteur_minutes(1, 18, 'Europe/Paris'))))));
  l1 := pg_temp.ligne(r, c1); l2 := pg_temp.ligne(r, c2);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1 (remplissage)');
  PERFORM pg_temp.verifier(pg_temp.a_raison(l1, 'HORAIRE_PROCHE') AND pg_temp.a_raison(l1, 'HORAIRE_DECALE_SELON_SAISON'), 'C1 PROCHE + DECALE');
  PERFORM pg_temp.verifier(pg_temp.a_raison(l2, 'HORAIRE_PROCHE') AND pg_temp.a_raison(l2, 'HORAIRE_DECALE_SELON_SAISON'), 'C2 PROCHE + DECALE');
  PERFORM pg_temp.verifier((pg_temp.raison(l1, 'HORAIRE_PROCHE') -> 'note')::numeric = (v_exp ->> 's')::numeric, 'S calculee = ' || (v_exp ->> 's'));
  PERFORM pg_temp.verifier((pg_temp.raison(l1, 'HORAIRE_PROCHE') -> 'valeurs' ->> 's_max')::numeric = (v_exp ->> 's_max')::numeric
    AND (pg_temp.raison(l1, 'HORAIRE_PROCHE') -> 'valeurs' ->> 's_min')::numeric = (v_exp ->> 's_min')::numeric, 's_min, s_max');
  PERFORM pg_temp.verifier((v_exp ->> 's')::numeric = 0.95 AND (v_exp ->> 's_min')::numeric = 0.5 AND (v_exp ->> 's_max')::numeric = 1, 'valeurs de MOTEURS.md : 0,95 / 0,5 / 1');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('11', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 12 : une famille de Paris ; Paris 18 h et Londres 17 h coincident toute l'annee
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.mk_eleve('Parisienne', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(e, ARRAY[1], ARRAY[18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  c1 := pg_temp.mk_classe('Classe Paris', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5,
          pg_temp.mk_ens('female', ARRAY['francais']), false, 0);
  PERFORM pg_temp.remplir(c1, 3);
  c2 := pg_temp.mk_classe('Classe Londres', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[17], 'Europe/London', 5,
          pg_temp.mk_ens('female', ARRAY['francais']), false, 5);
  PERFORM pg_temp.remplir(c2, 3);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'bande' = 'conseille' AND pg_temp.ligne(r, c2) ->> 'bande' = 'conseille', 'deux conseillees');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne(r, c1), 'HORAIRE_IDENTIQUE') AND pg_temp.a_raison(pg_temp.ligne(r, c2), 'HORAIRE_IDENTIQUE'), 'HORAIRE_IDENTIQUE deux fois');
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'anciennete departage');
  PERFORM pg_temp.verifier((r -> 'meta' ->> 'conseilles') = '2', 'meta.conseilles = 2');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('12', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 13 : tranche d'age trop eloignee (ecart 2)
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.classe_c(18, 3, NULL, 'ado_14_17'); c2 := pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier('TRANCHE_AGE_TROP_ELOIGNEE' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'blocages')), 'TRANCHE_AGE_TROP_ELOIGNEE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('13', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 14 : meme tranche contre tranche voisine
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.classe_c(18, 3, NULL, 'enfant_10_13'); c2 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne(r, c2), 'AGE_MEME_TRANCHE') AND pg_temp.a_raison(pg_temp.ligne(r, c1), 'AGE_TRANCHE_VOISINE'), 'codes age');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'bande' = 'possible', 'C1 possible');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('14', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 15 : le niveau exact a une heure passe devant l'horaire exact a deux crans
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'francais', 'debut_lettres'); c2 := pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c2) ->> 'score' = '0.8021' AND pg_temp.ligne(r, c1) ->> 'score' = '0.7844',
    'scores 0,8021 et 0,7844 : ' || (pg_temp.ligne(r, c2) ->> 'score') || ' / ' || (pg_temp.ligne(r, c1) ->> 'score'));
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'bande' = 'conseille', 'C1 reste conseillee (dans la marge)');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('15', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 16 : langue differente = reserve, jamais « conseillee »
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'english'); c2 := pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c2::text, 'rang 1 attendu C2');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'bande' = 'possible', 'C1 possible');
  PERFORM pg_temp.verifier('LANGUE_DIFFERENTE' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'reserves')), 'reserve LANGUE_DIFFERENTE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('16', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 17 : classe en attente d'enseignant : valide, jamais bloquee
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.classe_c(18); c2 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 1, 'francais', 'lecture_lente', 5, true);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne(r, c1), 'ENSEIGNANT_EN_PLACE'), 'ENSEIGNANT_EN_PLACE');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c2) ->> 'bande' = 'possible' AND pg_temp.a_raison(pg_temp.ligne(r, c2), 'EN_ATTENTE_ENSEIGNANT'), 'C2 possible et en attente');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(pg_temp.ligne(r, c2) -> 'blocages') = 0, 'C2 jamais bloquee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('17', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 18 : sans photo : prerequis, meme rang
DO $cas$ DECLARE e uuid; e2 uuid; c1 uuid; r jsonb; r2 jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(NULL, false); e2 := pg_temp.eleve_e(NULL, true); c1 := pg_temp.classe_c(18);
  r := public.classes_conseillees(p_eleve_id => e); r2 := public.classes_conseillees(p_eleve_id => e2);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text AND pg_temp.ligne(r, c1) ->> 'bande' = 'conseille', 'C1 conseillee');
  PERFORM pg_temp.verifier('PHOTO_ENFANT_MANQUANTE' = ANY (pg_temp.codes(r -> 'sujet', 'prerequis')), 'prerequis photo');
  PERFORM pg_temp.verifier((r -> 'sujet' ->> 'placement_possible') = 'false', 'placement_possible = false');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'score' = pg_temp.ligne(r2, c1) ->> 'score', 'meme score avec photo');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('18', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 19 : acceptee sans demande d'horaire : horaire inconnu et neutre
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(NULL, true, false);
  c1 := pg_temp.classe_c(18); c2 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 1, 'francais', 'lecture_courante');
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne(r, c1), 'HORAIRE_INCONNU') AND pg_temp.a_raison(pg_temp.ligne(r, c2), 'HORAIRE_INCONNU'), 'HORAIRE_INCONNU');
  PERFORM pg_temp.verifier((pg_temp.ligne(r, c1) ->> 'completude')::numeric < 1, 'completude < 1');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('19', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 20 : apprenante d'une demande (moments « soir »)
DO $cas$ DECLARE a uuid; c1 uuid; c2 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  a := pg_temp.mk_apprenant('Apprenante', 9, 'female', 'lecture_lente', 'francais', ARRAY['soir'], 'Europe/Paris');
  c1 := pg_temp.classe_c(18); c2 := pg_temp.classe_c(10, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_apprenant_id => a);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1');
  PERFORM pg_temp.verifier(pg_temp.a_raison(pg_temp.ligne(r, c1), 'HORAIRE_PAR_MOMENTS'), 'HORAIRE_PAR_MOMENTS');
  PERFORM pg_temp.verifier('PAS_ENCORE_ACCEPTE' = ANY (pg_temp.codes(r -> 'sujet', 'prerequis')), 'PAS_ENCORE_ACCEPTE');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c2) IS NOT NULL, 'C2 presente');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('20', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 21 : horaire de nuit pour un enfant
DO $cas$ DECLARE e uuid; c1 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.mk_classe('Classe de nuit', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[23], 'Europe/Paris', 5,
          pg_temp.mk_ens('female', ARRAY['francais']));
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(r -> 'meta' ->> 'aucun_conseil' = 'AUCUNE_COMPATIBLE', 'AUCUNE_COMPATIBLE');
  PERFORM pg_temp.verifier('HORAIRE_DE_NUIT' = ANY (pg_temp.codes(pg_temp.ligne(r, c1), 'blocages')), 'HORAIRE_DE_NUIT');
  PERFORM pg_temp.verifier((pg_temp.ligne(r, c1) -> 'blocages' -> 0 -> 'valeurs' ->> 'heure_locale') = '23', 'heure locale 23');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('21', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 22 : deja en classe, mode transfert : la classe actuelle est rendue a part
DO $cas$ DECLARE e uuid; c0 uuid; c1 uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(); c0 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0); PERFORM pg_temp.membre(c0, e);
  c1 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 1);
  r := public.classes_conseillees(p_eleve_id => e, p_mode => 'transfert');
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c0) IS NULL, 'C0 absente des lignes');
  PERFORM pg_temp.verifier(r -> 'sujet' ->> 'classe_actuelle' = c0::text, 'classe_actuelle rendue');
  PERFORM pg_temp.verifier(NOT ('DEJA_EN_CLASSE' = ANY (pg_temp.codes(r -> 'sujet', 'prerequis'))), 'pas de prerequis en transfert');
  PERFORM pg_temp.verifier('DEJA_EN_CLASSE' = ANY (pg_temp.codes(public.classes_conseillees(p_eleve_id => e) -> 'sujet', 'prerequis')), 'prerequis en placement');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('22', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 23 : la famille a une dette ouverte : prerequis, rang inchange
DO $cas$ DECLARE f uuid; e uuid; c1 uuid; r jsonb; r0 jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.eleve_e(f); c1 := pg_temp.classe_c(18);
  r0 := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.mk_dette(f);
  r := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r) = c1::text, 'rang 1 attendu C1');
  PERFORM pg_temp.verifier('FAMILLE_EN_DETTE' = ANY (pg_temp.codes(r -> 'sujet', 'prerequis')), 'FAMILLE_EN_DETTE');
  PERFORM pg_temp.verifier(pg_temp.ligne(r, c1) ->> 'score' = pg_temp.ligne(r0, c1) ->> 'score', 'rang et score inchanges');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('23', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 24 : 21 classes compatibles, deux pages par curseur
DO $cas$ DECLARE e uuid; i integer; r1 jsonb; r2 jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  FOR i IN 1 .. 21 LOOP PERFORM pg_temp.classe_c(18, 2, NULL, 'enfant_6_9', i); END LOOP;
  r1 := public.classes_conseillees(p_eleve_id => e, p_taille => 20);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r1 -> 'lignes') = 20 AND r1 -> 'page' ->> 'curseur_suivant' IS NOT NULL, 'page 1 : 20 lignes et un curseur');
  r2 := public.classes_conseillees(p_eleve_id => e, p_taille => 20, p_curseur => r1 -> 'page' ->> 'curseur_suivant');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r2 -> 'lignes') = 1 AND (r2 -> 'page' ->> 'fin') = 'true', 'page 2 : 1 ligne, fin');
  PERFORM pg_temp.verifier((SELECT pg_catalog.array_agg((x ->> 'rang')::integer ORDER BY (x ->> 'rang')::integer) FROM pg_catalog.jsonb_array_elements(r1 -> 'lignes' || (r2 -> 'lignes')) x)
    = (SELECT pg_catalog.array_agg(g) FROM pg_catalog.generate_series(1, 21) g), 'rang continu de 1 a 21');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(DISTINCT x ->> 'classe_id') FROM pg_catalog.jsonb_array_elements(r1 -> 'lignes' || (r2 -> 'lignes')) x) = 21, 'aucun doublon');
  PERFORM pg_temp.verifier(r1 -> 'meta' -> 'compte' ->> 'total' = '21' AND r2 -> 'meta' -> 'compte' ->> 'total' = '21', 'total 21 sur les deux pages');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('24', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

\ir _moteurs_cas_enseignants.sql
\ir _moteurs_cas_semblables.sql

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas::integer;
SELECT pg_catalog.count(*) FILTER (WHERE ok) || ' cas verts sur ' || pg_catalog.count(*) AS bilan FROM pg_temp.resultats;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'MOTEURS ROUGE : des cas echouent'; END IF;
END $verdict$;
