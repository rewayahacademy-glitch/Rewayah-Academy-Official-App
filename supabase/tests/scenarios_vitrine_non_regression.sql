-- GE V2-VITRINE VT-S1 : classes_conseillees ne change pas. Le coeur private.moteur_classer en a repris le calcul ; la copie
-- figee de l'ancien corps (pg_temp.classes_conseillees_avant, extraite de 20261210152000) et la fonction installee donnent,
-- pour chaque sujet, chaque mode, chaque option et chaque page, EXACTEMENT la meme reponse (hors l'heure de calcul).
-- Le jeu couvre ce que les 44 cas de reference couvrent un a un : genre, mixite, pleine, fratrie, age, nuit, langue, niveau,
-- enseignant en attente, classe vide sans genre, apprenants non acceptes (moments), voeu simule, curseur.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Rien ne survit.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
\ir _vitrine_ancien_classes_conseillees.sql

CREATE TEMP TABLE diff (sujet text, mode text, options text, detail text);
CREATE TEMP TABLE compte (appels integer);

DO $nr$ DECLARE
  adm uuid; ens uuid; ens2 uuid; f uuid; s uuid[]; a uuid[]; c uuid[]; i integer; j integer; v_old jsonb; v_new jsonb; v_n integer := 0;
  v_opts jsonb[] := ARRAY['{}'::jsonb,
    '{"voeu":{"creneaux":[{"jour":2,"heure":20},{"jour":4,"heure":17}],"fuseau":"Europe/Paris"}}'::jsonb,
    '{"bandes":["conseille"]}'::jsonb, '{"bandes":["possible","ne_convient_pas"]}'::jsonb];
  v_modes text[] := ARRAY['placement', 'transfert'];
  v_cur_old text; v_cur_new text; v_div jsonb := '[]'::jsonb;
BEGIN
  adm := pg_temp.admin();
  ens := pg_temp.mk_ens('female', ARRAY['francais']); ens2 := pg_temp.mk_ens('male', ARRAY['francais', 'english']);
  f := pg_temp.mk_foyer();
  s[1] := pg_temp.eleve_e();
  s[2] := pg_temp.mk_eleve('Garcon', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(s[2], ARRAY[2, 4], ARRAY[18, 17], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  s[3] := pg_temp.mk_eleve('Adulte', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(s[3], ARRAY[3], ARRAY[18], 'Europe/Paris', 'adulte', 'francais', 'lecture_lente');
  s[4] := pg_temp.mk_eleve('Soeur', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  s[5] := pg_temp.mk_eleve('Sans photo', 'female', 'minor', 'enfant_10_13', 'english', 'debut_lettres', NULL, false);
  s[6] := pg_temp.mk_eleve('Deja', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  s[7] := pg_temp.mk_eleve('Sans voeu', 'female', 'minor', 'ado_14_17', 'francais', 'memorisation_partielle');
  a[1] := pg_temp.mk_apprenant('Apprenante', 8, 'female', 'lecture_lente', 'francais', ARRAY['soir'], 'Europe/Paris');
  a[2] := pg_temp.mk_apprenant('Adulte demande', NULL, 'male', 'lecture_courante', 'francais', ARRAY['matin', 'soir'], 'Africa/Dakar', true);
  c[1] := pg_temp.mk_classe('E filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[1], 2);
  c[2] := pg_temp.mk_classe('E garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[2, 4], ARRAY[18, 17], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[2], 1, 'male');
  c[3] := pg_temp.mk_classe('Adultes femmes', 'adulte', 'femmes', 'francais', 'lecture_courante', ARRAY[3], ARRAY[18], 'Europe/Paris', 6, ens);
  c[4] := pg_temp.mk_classe('Pleine', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[4], 5);
  c[5] := pg_temp.mk_classe('Mixte enfants', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[5], ARRAY[18], 'Europe/Paris', 5, ens, true);
  c[6] := pg_temp.mk_classe('Avec la soeur', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[6], ARRAY[18], 'Europe/Paris', 5, ens2);
  PERFORM pg_temp.membre(c[6], pg_temp.mk_eleve('Autre soeur', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f));
  PERFORM pg_temp.membre(c[1], s[6]);
  c[7] := pg_temp.mk_classe('Vide sans genre', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[7], ARRAY[18], 'Europe/Paris', 5, ens);
  c[8] := pg_temp.mk_classe('Non vide sans genre', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[8], 1);
  c[9] := pg_temp.mk_classe('Nuit', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[2], 'Europe/Paris', 5, ens);
  c[10] := pg_temp.mk_classe('Ados', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[19], 'Europe/Paris', 5, NULL);
  PERFORM pg_temp.remplir(c[10], 2, 'female', 'ado_14_17');
  c[11] := pg_temp.mk_classe('English', 'enfant', 'femmes', 'english', 'debut_lettres', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, ens2);
  c[12] := pg_temp.mk_classe('Dakar adultes', 'adulte', 'hommes', 'francais', 'lecture_courante', ARRAY[1], ARRAY[8], 'Africa/Dakar', 6, ens2);
  -- cinq classes pleines de petits voisins pour que la page de 3 ait une suite
  FOR i IN 1 .. 5 LOOP
    PERFORM pg_temp.mk_classe('Voisine ' || i, 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1 + (i % 6)], ARRAY[16 + i], 'Europe/Paris', 5, ens);
  END LOOP;

  FOR i IN 1 .. 9 LOOP
    FOR j IN 1 .. array_length(v_modes, 1) LOOP
      FOR k IN 1 .. array_length(v_opts, 1) LOOP
        v_n := v_n + 1;
        IF i <= 7 THEN
          v_old := pg_temp.classes_conseillees_avant(p_eleve_id => s[i], p_mode => v_modes[j], p_options => v_opts[k], p_taille => 50);
          v_new := public.classes_conseillees(p_eleve_id => s[i], p_mode => v_modes[j], p_options => v_opts[k], p_taille => 50);
        ELSE
          v_old := pg_temp.classes_conseillees_avant(p_apprenant_id => a[i - 7], p_mode => v_modes[j], p_options => v_opts[k], p_taille => 50);
          v_new := public.classes_conseillees(p_apprenant_id => a[i - 7], p_mode => v_modes[j], p_options => v_opts[k], p_taille => 50);
        END IF;
        IF (v_old #- '{moteur,calcule_le}') IS DISTINCT FROM (v_new #- '{moteur,calcule_le}') THEN
          v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('S' || i, v_modes[j], v_opts[k]::text, 'reponses differentes'));
        END IF;
      END LOOP;
      -- les pages (taille 3) : chaque page, jusqu'a la fin
      v_cur_old := NULL; v_cur_new := NULL;
      FOR k IN 1 .. 12 LOOP
        v_n := v_n + 1;
        IF i <= 7 THEN
          v_old := pg_temp.classes_conseillees_avant(p_eleve_id => s[i], p_mode => v_modes[j], p_curseur => v_cur_old, p_taille => 3);
          v_new := public.classes_conseillees(p_eleve_id => s[i], p_mode => v_modes[j], p_curseur => v_cur_new, p_taille => 3);
        ELSE
          v_old := pg_temp.classes_conseillees_avant(p_apprenant_id => a[i - 7], p_mode => v_modes[j], p_curseur => v_cur_old, p_taille => 3);
          v_new := public.classes_conseillees(p_apprenant_id => a[i - 7], p_mode => v_modes[j], p_curseur => v_cur_new, p_taille => 3);
        END IF;
        IF (v_old #- '{moteur,calcule_le}') IS DISTINCT FROM (v_new #- '{moteur,calcule_le}') THEN
          v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('S' || i, v_modes[j], 'page ' || k, 'pages differentes'));
        END IF;
        v_cur_old := v_old -> 'page' ->> 'curseur_suivant'; v_cur_new := v_new -> 'page' ->> 'curseur_suivant';
        EXIT WHEN v_cur_old IS NULL;
      END LOOP;
    END LOOP;
  END LOOP;
  -- le jeu n'est pas vide : la premiere eleve voit au moins dix classes
  IF pg_catalog.jsonb_array_length(public.classes_conseillees(p_eleve_id => s[1], p_taille => 50) -> 'lignes') < 10 THEN
    v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('S1', '', '', 'jeu trop petit'));
  END IF;
  RAISE EXCEPTION 'FIN';
EXCEPTION WHEN OTHERS THEN
  INSERT INTO compte VALUES (v_n);
  INSERT INTO diff SELECT x ->> 0, x ->> 1, x ->> 2, x ->> 3 FROM pg_catalog.jsonb_array_elements(v_div) x;
  IF SQLERRM <> 'FIN' THEN INSERT INTO diff VALUES ('erreur', '', '', SQLERRM); END IF;
END $nr$;

SELECT 'appels compares : ' || appels AS compte FROM compte;
SELECT * FROM diff;
DO $verdict$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM compte WHERE appels > 100) THEN RAISE EXCEPTION 'NON-REGRESSION : le jeu n''a pas tourne'; END IF;
  IF EXISTS (SELECT 1 FROM diff) THEN RAISE EXCEPTION 'NON-REGRESSION ROUGE : % difference(s)', (SELECT pg_catalog.count(*) FROM diff); END IF;
END $verdict$;
