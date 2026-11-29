-- Cas 35 a 44 du jeu de reference des moteurs : moteur (c) et reglages (MOTEURS.md §8.1).
-- Le minimum de lancement vaut 3 dans la specification ; la base le seme a 4 : chaque cas du moteur (c) le fixe a 3.

-- ===== Cas 35 : 7 filles de meme cle : une proposition prete de 5, une incomplete de 2
DO $cas$ DECLARE i integer; r jsonb; g jsonb; BEGIN
  PERFORM pg_temp.admin(); PERFORM pg_temp.regler('groupe.minimum_lancement', '3'::jsonb);
  FOR i IN 1 .. 7 LOOP PERFORM pg_temp.fille('Fille' || i, NULL, 'enfant_6_9', 'lecture_lente', make_interval(days => 20 - i)); END LOOP;
  r := public.regroupements_conseilles();
  g := r -> 'groupes' -> 0;
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'groupes') = 1, 'un seul groupe');
  PERFORM pg_temp.verifier((g -> 'propositions' -> 0 ->> 'etat') = 'prete' AND (g -> 'propositions' -> 0 ->> 'taille') = '5', 'prete de 5');
  PERFORM pg_temp.verifier((g -> 'propositions' -> 1 ->> 'etat') = 'incomplete' AND (g -> 'propositions' -> 1 ->> 'taille') = '2'
    AND (g -> 'propositions' -> 1 ->> 'manque') = '1', 'incomplete de 2, manque 1');
  PERFORM pg_temp.verifier(g ->> 'taille' = '7' AND g ->> 'capacite' = '5' AND g ->> 'minimum' = '3', 'taille, capacite, minimum');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('35', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 36 : deux soeurs ne sont jamais dans le meme paquet
DO $cas$ DECLARE f uuid; a1 uuid; a2 uuid; r jsonb; g jsonb; p1 jsonb; p2 jsonb; BEGIN
  PERFORM pg_temp.admin(); PERFORM pg_temp.regler('groupe.minimum_lancement', '3'::jsonb);
  f := pg_temp.mk_foyer();
  PERFORM pg_temp.fille('Un', NULL, 'enfant_6_9', 'lecture_lente', interval '20 days');
  a1 := pg_temp.fille('SoeurA', f, 'enfant_6_9', 'lecture_lente', interval '19 days');
  a2 := pg_temp.fille('SoeurB', f, 'enfant_6_9', 'lecture_lente', interval '18 days');
  PERFORM pg_temp.fille('Deux', NULL, 'enfant_6_9', 'lecture_lente', interval '17 days');
  PERFORM pg_temp.fille('Trois', NULL, 'enfant_6_9', 'lecture_lente', interval '16 days');
  PERFORM pg_temp.fille('Quatre', NULL, 'enfant_6_9', 'lecture_lente', interval '15 days');
  r := public.regroupements_conseilles(); g := r -> 'groupes' -> 0;
  p1 := g -> 'propositions' -> 0; p2 := g -> 'propositions' -> 1;
  PERFORM pg_temp.verifier(p1 ->> 'etat' = 'prete' AND p1 ->> 'taille' = '5', 'prete de 5');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_catalog.jsonb_array_elements(p1 -> 'membres') m WHERE m ->> 'id' IN (a1::text, a2::text)) = 1, 'une seule soeur dans la prete');
  PERFORM pg_temp.verifier(p2 ->> 'etat' = 'incomplete' AND p2 ->> 'taille' = '1' AND p2 ->> 'manque' = '2', 'la seconde soeur seule, manque 2');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('36', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 37 : deux groupes voisins se completent, sans se fondre
DO $cas$ DECLARE r jsonb; g1 jsonb; g2 jsonb; k1a uuid; k2a uuid; BEGIN
  PERFORM pg_temp.admin(); PERFORM pg_temp.regler('groupe.minimum_lancement', '3'::jsonb);
  k1a := pg_temp.fille('K1a', NULL, 'enfant_6_9', 'lecture_lente', interval '9 days'); PERFORM pg_temp.fille('K1b', NULL, 'enfant_6_9', 'lecture_lente', interval '8 days');
  k2a := pg_temp.fille('K2a', NULL, 'enfant_6_9', 'lecture_courante', interval '7 days'); PERFORM pg_temp.fille('K2b', NULL, 'enfant_6_9', 'lecture_courante', interval '6 days');
  r := public.regroupements_conseilles();
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'groupes') = 2, 'deux groupes distincts');
  g1 := pg_temp.groupe_de(r, k1a); g2 := pg_temp.groupe_de(r, k2a);
  PERFORM pg_temp.verifier(g1 ->> 'groupe_cle' <> g2 ->> 'groupe_cle', 'cles differentes');
  PERFORM pg_temp.verifier(g1 -> 'propositions' -> 0 ->> 'etat' = 'prete_avec_ecarts' AND g2 -> 'propositions' -> 0 ->> 'etat' = 'prete_avec_ecarts', 'les deux prete_avec_ecarts');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(g1 -> 'propositions' -> 0 -> 'complements') = 2, 'deux complements');
  PERFORM pg_temp.verifier(g1 -> 'propositions' -> 0 -> 'complements' -> 0 -> 'ecarts' @> '[{"code":"NIVEAU_VOISIN"}]'::jsonb, 'NIVEAU_VOISIN sur le complement');
  PERFORM pg_temp.verifier((g1 -> 'voisins' -> 0 ->> 'similarite')::numeric = 0.8, 'voisins a 0,80');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('37', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 38 : Paris 18 h et Londres 17 h dans le meme groupe ; New York 12 h voisin, decale selon la saison
DO $cas$ DECLARE a uuid; b uuid; c uuid; r jsonb; ga jsonb; gc jsonb; BEGIN
  PERFORM pg_temp.admin(); PERFORM pg_temp.regler('groupe.minimum_lancement', '3'::jsonb);
  a := pg_temp.fille('Paris', NULL, 'enfant_6_9', 'lecture_lente', interval '9 days', ARRAY[1], ARRAY[18], 'Europe/Paris');
  b := pg_temp.fille('Londres', NULL, 'enfant_6_9', 'lecture_lente', interval '8 days', ARRAY[1], ARRAY[17], 'Europe/London');
  c := pg_temp.fille('NewYork', NULL, 'enfant_6_9', 'lecture_lente', interval '7 days', ARRAY[1], ARRAY[12], 'America/New_York');
  r := public.regroupements_conseilles();
  ga := pg_temp.groupe_de(r, a); gc := pg_temp.groupe_de(r, c);
  PERFORM pg_temp.verifier(pg_temp.groupe_de(r, b) ->> 'groupe_cle' = ga ->> 'groupe_cle', 'Paris et Londres : meme groupe');
  PERFORM pg_temp.verifier(ga ->> 'taille' = '2' AND gc ->> 'taille' = '1' AND ga ->> 'groupe_cle' <> gc ->> 'groupe_cle', 'New York a part');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(ga -> 'voisins') v
     WHERE v ->> 'groupe_cle' = gc ->> 'groupe_cle' AND v -> 'ecarts' @> '[{"code":"HORAIRE_DECALE_SELON_SAISON"}]'::jsonb), 'New York voisin, decale selon la saison');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('38', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 39 : une classe ouverte de meme cle a de la place : placer d'abord, ne pas creer
DO $cas$ DECLARE c uuid; r jsonb; BEGIN
  PERFORM pg_temp.admin(); PERFORM pg_temp.regler('groupe.minimum_lancement', '3'::jsonb);
  PERFORM pg_temp.fille('A', NULL, 'enfant_6_9', 'lecture_lente', interval '9 days'); PERFORM pg_temp.fille('B', NULL, 'enfant_6_9', 'lecture_lente', interval '8 days');
  PERFORM pg_temp.fille('C', NULL, 'enfant_6_9', 'lecture_lente', interval '7 days');
  c := pg_temp.mk_classe('Classe ouverte', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, pg_temp.mk_ens('female', ARRAY['francais']));
  PERFORM pg_temp.remplir(c, 3);
  r := public.regroupements_conseilles();
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'groupes' -> 0 -> 'classes_ouvertes_meme_cle') = 1
    AND r -> 'groupes' -> 0 -> 'classes_ouvertes_meme_cle' -> 0 ->> 'classe_id' = c::text
    AND r -> 'groupes' -> 0 -> 'classes_ouvertes_meme_cle' -> 0 ->> 'places' = '2', 'classes_ouvertes_meme_cle : la classe et ses 2 places');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('39', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 40 : graine E, action placer : un garcon de meme horaire est hors du bloc
DO $cas$ DECLARE e uuid; g uuid; r jsonb; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  g := pg_temp.mk_eleve('Garcon', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(g, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  r := public.profils_semblables(p_eleve_id => e, p_action => 'placer');
  SELECT x INTO l FROM pg_catalog.jsonb_array_elements(r -> 'lignes') x WHERE x ->> 'id' = g::text;
  PERFORM pg_temp.verifier(l ->> 'bande' = 'ne_convient_pas' AND l -> 'blocages' @> '[{"code":"AUTRE_GENRE"}]'::jsonb, 'garcon ne_convient_pas AUTRE_GENRE : ' || coalesce(l::text, 'absent'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('40', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 41 : la meme graine, action message : le garcon est conseille ; deux freres = un destinataire
DO $cas$ DECLARE e uuid; g uuid; f uuid; g2 uuid; r jsonb; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e(); f := pg_temp.mk_foyer();
  g := pg_temp.mk_eleve('Garcon', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  g2 := pg_temp.mk_eleve('Frere', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  PERFORM pg_temp.mk_demande(g, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(g2, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  r := public.profils_semblables(p_eleve_id => e, p_action => 'message');
  SELECT x INTO l FROM pg_catalog.jsonb_array_elements(r -> 'lignes') x WHERE x ->> 'id' = g::text;
  PERFORM pg_temp.verifier(l ->> 'bande' = 'conseille', 'garcon conseille pour un message');
  PERFORM pg_temp.verifier(l -> 'prerequis' @> '[{"code":"MINEUR_MESSAGE_AU_FOYER"}]'::jsonb, 'prerequis MINEUR_MESSAGE_AU_FOYER');
  PERFORM pg_temp.verifier((r -> 'selection_proposee' ->> 'destinataires') = '1', 'deux freres = un destinataire : ' || (r -> 'selection_proposee')::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('41', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 42 : 9 profils identiques : la selection proposee prend les 4 plus anciens (5 - la graine)
DO $cas$ DECLARE e uuid; i integer; ids uuid[] := '{}'; r jsonb; sel text[]; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  FOR i IN 1 .. 9 LOOP
    ids := ids || pg_temp.fille('Pareille' || i, NULL, 'enfant_6_9', 'lecture_lente', make_interval(days => 40 - i), ARRAY[1, 3, 5], ARRAY[18, 18, 18]);
  END LOOP;
  r := public.profils_semblables(p_eleve_id => e, p_action => 'placer');
  SELECT pg_catalog.array_agg(x ->> 'id' ORDER BY x ->> 'id') INTO sel FROM pg_catalog.jsonb_array_elements(r -> 'selection_proposee' -> 'ids') x;
  PERFORM pg_temp.verifier((r -> 'selection_proposee' ->> 'taille') = '4' AND (r -> 'selection_proposee' ->> 'limite') = '4', 'selection de 4 : ' || (r -> 'selection_proposee')::text);
  PERFORM pg_temp.verifier(sel = (SELECT pg_catalog.array_agg(u::text ORDER BY u::text) FROM pg_catalog.unnest(ids[1:4]) u), 'les 4 demandes les plus anciennes');
  PERFORM pg_temp.verifier((r -> 'meta' ->> 'conseilles') = '9', 'les 9 restent conseille');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_catalog.jsonb_array_elements(r -> 'lignes') x WHERE (x ->> 'dans_la_selection_proposee')::boolean) = 4, '5 hors selection');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('42', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 43 : un seul reglage change le rang 1, sans migration
DO $cas$ DECLARE e uuid; c1 uuid; c2 uuid; r1 jsonb; r2 jsonb; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  c1 := pg_temp.classe_c(18, 3, NULL, 'enfant_6_9', 0, 'francais', 'lecture_courante'); c2 := pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  r1 := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r1) = c1::text, 'par defaut : C1 (83 contre 77 sur 96)');
  PERFORM pg_temp.regler('moteur.classes.poids', '{"horaire":0,"niveau":22,"age":14,"remplissage":10,"langue":10,"enseignant":6,"fratrie_enseignant":4}'::jsonb);
  r2 := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_temp.rang1(r2) = c2::text, 'poids horaire a 0 : C2');
  PERFORM pg_temp.verifier(r1 -> 'moteur' ->> 'reglages' <> r2 -> 'moteur' ->> 'reglages', 'l''empreinte des reglages a change');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('43', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Cas 44 : determinisme : deux appels, la meme reponse (hors calcule_le)
DO $cas$ DECLARE e uuid; c uuid; t uuid; r1 jsonb; r2 jsonb; BEGIN
  PERFORM pg_temp.admin(); PERFORM pg_temp.regler('groupe.minimum_lancement', '3'::jsonb);
  e := pg_temp.eleve_e(); PERFORM pg_temp.classe_c(18); PERFORM pg_temp.classe_c(17, 3, NULL, 'enfant_6_9', 1);
  c := pg_temp.classe_c(18, 2, NULL, 'enfant_6_9', 2, 'francais', 'lecture_lente', 5, true);
  PERFORM pg_temp.ens_dispo('female'); PERFORM pg_temp.ens_dispo('female');
  PERFORM pg_temp.fille('Pareille1', NULL, 'enfant_6_9', 'lecture_lente', interval '5 days'); PERFORM pg_temp.fille('Pareille2', NULL, 'enfant_6_9', 'lecture_lente', interval '4 days');
  r1 := public.classes_conseillees(p_eleve_id => e); r2 := public.classes_conseillees(p_eleve_id => e);
  PERFORM pg_temp.verifier((r1 #- '{moteur,calcule_le}')::text = (r2 #- '{moteur,calcule_le}')::text, 'classes_conseillees deterministe');
  r1 := public.enseignants_conseilles(p_classe_id => c); r2 := public.enseignants_conseilles(p_classe_id => c);
  PERFORM pg_temp.verifier((r1 #- '{moteur,calcule_le}')::text = (r2 #- '{moteur,calcule_le}')::text, 'enseignants_conseilles deterministe');
  r1 := public.profils_semblables(p_eleve_id => e, p_action => 'placer'); r2 := public.profils_semblables(p_eleve_id => e, p_action => 'placer');
  PERFORM pg_temp.verifier((r1 #- '{moteur,calcule_le}')::text = (r2 #- '{moteur,calcule_le}')::text, 'profils_semblables deterministe');
  r1 := public.regroupements_conseilles(); r2 := public.regroupements_conseilles();
  PERFORM pg_temp.verifier((r1 #- '{moteur,calcule_le}')::text = (r2 #- '{moteur,calcule_le}')::text, 'regroupements_conseilles deterministe');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('44', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;
