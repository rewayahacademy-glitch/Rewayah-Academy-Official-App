-- GE V2-VITRINE VT-S1, criteres 5 et 6.
--   5 PARITE : pour chaque eleve et chaque classe d'un jeu qui couvre chaque contrainte, tout candidat rendu par la vitrine
--     (vue interne, avec les identifiants) passe la porte private.ge_placement_refus (liste vide ; pour l'eleve sans photo, la
--     seule raison est photo_manquante, qui est un PREREQUIS dit a la famille et non un filtre), et toute classe que la porte
--     refuse est absente. Dans l'autre sens, toute classe que la porte laisse passer, que le moteur ne bloque pas (la tranche
--     d'age D7 et la nuit D8 sont des regles du moteur que la porte ne connait pas) et que la famille a le droit de voir (meme
--     langue, genre deja fixe) a sa carte.
--   6 MEME ORDRE : classes_conseillees (direction) et la vitrine (famille) donnent le meme ordre de creneaux pour le meme sujet
--     et les memes donnees, avec et sans creneaux publies dans la vitrine (un creneau publie ne change jamais l'ordre des classes).
-- Une divergence est un echec. Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE TEMP TABLE divergences (critere text, sujet text, detail text);
CREATE TEMP TABLE compte (critere text, valeur integer);

-- La cle d'un creneau : « jour@heure/fuseau, ... » trie, la meme pour une ligne du moteur et une carte interne.
CREATE FUNCTION pg_temp.cle_creneaux(p_creneaux jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.string_agg((c ->> 'jour') || '@' || (c ->> 'heure') || '/' || (c ->> 'fuseau'), ',' ORDER BY (c ->> 'jour')::integer, (c ->> 'heure')::integer), '')
    FROM pg_catalog.jsonb_array_elements(p_creneaux) c $$;

DO $parite$ DECLARE
  adm uuid; ens uuid; f uuid; s uuid[]; c uuid[]; i integer; j integer; k integer; v_n integer := 0; v_div jsonb := '[]'::jsonb;
  v_int jsonb; v_dir jsonb; v_refus text[]; v_ligne jsonb; v_groupes uuid[]; v_cles_cartes text[]; v_ordre_dir text[]; v_ordre_fam text[];
  v_attendu_refus text[]; v_pre jsonb; v_avec_offres boolean; v_nb_ordres integer := 0; v_nb_classes_a_voir integer := 0;
BEGIN
  adm := pg_temp.admin();
  ens := pg_temp.mk_ens('female', ARRAY['francais']);
  f := pg_temp.mk_foyer();
  s[1] := pg_temp.eleve_e();
  s[2] := pg_temp.mk_eleve('Garcon', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  s[3] := pg_temp.mk_eleve('Adulte', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
  s[4] := pg_temp.mk_eleve('Soeur', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  s[5] := pg_temp.mk_eleve('Sans photo', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', NULL, false);
  s[6] := pg_temp.mk_eleve('Deja', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(s[2], ARRAY[2], ARRAY[18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(s[3], ARRAY[3], ARRAY[18], 'Europe/Paris', 'adulte', 'francais', 'lecture_lente');
  PERFORM pg_temp.mk_demande(s[4], ARRAY[1, 3], ARRAY[18, 17], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  c[1] := pg_temp.mk_classe('E filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[1], 2);
  c[2] := pg_temp.mk_classe('E garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ens);
  c[3] := pg_temp.mk_classe('Adultes femmes', 'adulte', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[18], 'Europe/Paris', 6, ens);
  c[4] := pg_temp.mk_classe('Pleine', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[4], 5);
  c[5] := pg_temp.mk_classe('Mixte enfants', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[5], ARRAY[18], 'Europe/Paris', 5, ens, true);
  c[6] := pg_temp.mk_classe('Avec la soeur', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[6], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.membre(c[6], pg_temp.mk_eleve('Autre soeur', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f));
  PERFORM pg_temp.membre(c[1], s[6]);
  c[7] := pg_temp.mk_classe('Vide sans genre', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[7], ARRAY[18], 'Europe/Paris', 5, ens);
  c[8] := pg_temp.mk_classe('Non vide sans genre', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[8], 1);
  c[9] := pg_temp.mk_classe('Adultes vide sans genre', 'adulte', 'indetermine', 'francais', 'lecture_lente', ARRAY[7], ARRAY[10], 'Europe/Paris', 6, ens);
  c[10] := pg_temp.mk_classe('Nuit', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[2], 'Europe/Paris', 5, ens);
  c[11] := pg_temp.mk_classe('Ados', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[19], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[11], 2, 'female', 'ado_14_17');
  c[12] := pg_temp.mk_classe('English', 'enfant', 'femmes', 'english', 'lecture_lente', ARRAY[4], ARRAY[17], 'Europe/Paris', 5, ens);
  c[13] := pg_temp.mk_classe('Proche de E filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[17], 'Europe/Paris', 5, NULL);
  PERFORM pg_temp.remplir(c[13], 3);
  c[14] := pg_temp.mk_classe('Meme creneau que E filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens, false, 5);
  -- la photo : la porte lit profiles.photo_storage_key, le moteur student_profiles.avatar_storage_key : on pose les deux (sauf s[5])
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles p SET photo_storage_key = sp.avatar_storage_key FROM public.student_profiles sp
   WHERE sp.profile_id = p.id AND sp.avatar_storage_key IS NOT NULL AND p.id = ANY (s);
  PERFORM set_config('session_replication_role', 'origin', true);

  FOR k IN 1 .. 2 LOOP
    v_avec_offres := (k = 2);
    IF v_avec_offres THEN
      -- trois creneaux publies : un sur le creneau de c[1] (fusionne avec ses classes), deux libres (dont un meilleur que toute classe)
      PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1], 18);
      PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2], 18);
      PERFORM pg_temp.mk_offre(adm, 'adulte', 'francais', ARRAY[3], 18);
    END IF;
    FOR i IN 1 .. 6 LOOP
      v_int := private.vitrine_cartes(s[i], NULL, NULL);
      v_dir := public.classes_conseillees(p_eleve_id => s[i], p_taille => 50);
      v_pre := v_int -> 'prerequis';
      IF i = 6 THEN
        -- l'eleve deja en classe : prerequis DEJA_EN_CLASSE, aucune carte
        IF pg_catalog.jsonb_array_length(v_int -> 'cartes') <> 0 OR NOT (v_pre @> '[{"code":"DEJA_EN_CLASSE"}]'::jsonb) THEN
          v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('5', 'S6', 'un eleve deja en classe recoit des cartes ou pas le prerequis'));
        END IF;
        CONTINUE;
      END IF;
      IF i = 5 AND NOT (v_pre @> '[{"code":"PHOTO_ENFANT_MANQUANTE"}]'::jsonb) THEN
        v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('5', 'S5', 'le prerequis photo manque'));
      END IF;
      v_attendu_refus := CASE WHEN i = 5 THEN ARRAY['photo_manquante'] ELSE ARRAY[]::text[] END;
      SELECT coalesce(pg_catalog.array_agg((e.x ->> 'groupe')::uuid), '{}'::uuid[]) INTO v_groupes
        FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') e(x) WHERE e.x ->> 'sorte' = 'classe';
      SELECT coalesce(pg_catalog.array_agg(pg_temp.cle_creneaux(e.x -> 'source_creneaux')), '{}'::text[]) INTO v_cles_cartes
        FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') e(x);

      -- 5a : tout candidat rendu passe la porte
      FOR j IN 1 .. coalesce(pg_catalog.cardinality(v_groupes), 0) LOOP
        v_n := v_n + 1;
        v_refus := private.ge_placement_refus(s[i], v_groupes[j]);
        IF v_refus IS DISTINCT FROM v_attendu_refus THEN
          v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('5', 'S' || i,
            'une classe rendue est refusee par la porte : ' || pg_catalog.array_to_string(v_refus, ',')));
        END IF;
      END LOOP;
      -- 5b : toute classe que la porte refuse est absente ; toute classe que la porte laisse passer (et que la famille peut voir) a sa carte
      FOR j IN 1 .. 14 LOOP
        v_n := v_n + 1;
        v_ligne := (SELECT e.x FROM pg_catalog.jsonb_array_elements(v_dir -> 'lignes') e(x) WHERE e.x ->> 'classe_id' = c[j]::text);
        IF v_ligne IS NULL THEN CONTINUE; END IF;   -- la classe actuelle sort de l'univers
        v_refus := private.ge_placement_refus(s[i], c[j]);
        IF pg_catalog.cardinality(v_refus) > 0 AND NOT (v_refus = ARRAY['photo_manquante']) AND c[j] = ANY (v_groupes) THEN
          v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('5', 'S' || i, 'c' || j || ' est refusee (' || pg_catalog.array_to_string(v_refus, ',') || ') et rendue'));
        END IF;
        IF (pg_catalog.cardinality(v_refus) = 0 OR v_refus = ARRAY['photo_manquante'])
           AND pg_catalog.jsonb_array_length(v_ligne -> 'blocages') = 0   -- la tranche d'age (D7) et la nuit (D8) sont des regles du moteur, que la porte ne connait pas
           AND (v_ligne -> 'classe' ->> 'langue_code') = 'francais'
           AND NOT (v_ligne -> 'reserves' @> '[{"code":"GENRE_FIXE_PAR_LE_PREMIER_ELEVE"}]'::jsonb)
           AND NOT (pg_temp.cle_creneaux(v_ligne -> 'classe' -> 'creneaux') = ANY (v_cles_cartes)) THEN
          v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('5', 'S' || i, 'c' || j || ' passe la porte et n''a pas de carte pour son creneau'));
        END IF;
        v_nb_classes_a_voir := v_nb_classes_a_voir + 1;
      END LOOP;

      -- 6 : le meme ordre de creneaux (les classes de la famille, dans l'ordre du moteur de la direction)
      SELECT coalesce(pg_catalog.array_agg(q.cle ORDER BY q.premier), '{}'::text[]) INTO v_ordre_dir FROM (
        SELECT pg_temp.cle_creneaux(e.x -> 'classe' -> 'creneaux') AS cle, pg_catalog.min((e.x ->> 'rang')::integer) AS premier
          FROM pg_catalog.jsonb_array_elements(v_dir -> 'lignes') e(x)
         WHERE pg_catalog.jsonb_array_length(e.x -> 'blocages') = 0
           AND (e.x -> 'classe' ->> 'langue_code') = 'francais'
           AND NOT (e.x -> 'reserves' @> '[{"code":"GENRE_FIXE_PAR_LE_PREMIER_ELEVE"}]'::jsonb)
         GROUP BY 1) q;
      SELECT coalesce(pg_catalog.array_agg(pg_temp.cle_creneaux(e.x -> 'source_creneaux') ORDER BY e.o), '{}'::text[]) INTO v_ordre_fam
        FROM pg_catalog.jsonb_array_elements(v_int -> 'cartes') WITH ORDINALITY e(x, o) WHERE e.x ->> 'sorte' = 'classe';
      v_nb_ordres := v_nb_ordres + 1;
      IF v_ordre_dir IS DISTINCT FROM v_ordre_fam THEN
        v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('6', 'S' || i || CASE WHEN v_avec_offres THEN ' avec offres' ELSE '' END,
          'direction ' || pg_catalog.array_to_string(v_ordre_dir, ' | ') || ' ; famille ' || pg_catalog.array_to_string(v_ordre_fam, ' | ')));
      END IF;
      -- 6 bis : le rang d'une carte de classe est celui de sa classe dans la reponse de la direction
      IF pg_catalog.cardinality(v_ordre_dir) < 2 AND i IN (1, 4) THEN
        v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('6', 'S' || i, 'jeu trop pauvre : moins de deux creneaux ranges'));
      END IF;
    END LOOP;
  END LOOP;
  RAISE EXCEPTION 'FIN';
EXCEPTION WHEN OTHERS THEN
  INSERT INTO compte VALUES ('5 paires eleve x classe', v_n);
  INSERT INTO compte VALUES ('6 ordres compares', v_nb_ordres);
  INSERT INTO divergences SELECT x ->> 0, x ->> 1, x ->> 2 FROM pg_catalog.jsonb_array_elements(v_div) x;
  IF SQLERRM <> 'FIN' THEN INSERT INTO divergences VALUES ('erreur', '', SQLERRM); END IF;
END $parite$;

SELECT * FROM compte;
SELECT * FROM divergences ORDER BY 1, 2, 3;
DO $verdict$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM compte WHERE critere LIKE '6%' AND valeur >= 10) THEN RAISE EXCEPTION 'PARITE : le jeu n''a pas tourne'; END IF;
  IF EXISTS (SELECT 1 FROM divergences) THEN RAISE EXCEPTION 'PARITE ROUGE : % divergence(s)', (SELECT pg_catalog.count(*) FROM divergences); END IF;
END $verdict$;
