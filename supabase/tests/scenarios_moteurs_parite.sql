-- GE V1-S-MOTEURS : test de parite entre les moteurs et les portes (MOTEURS.md §8.4).
--  * moteur (b) « compatible » (aucun blocage) <=> app_private.verifier_affectation_enseignant ne leve rien ;
--  * moteur (a) « compatible et prerequis vides » <=> private.ge_placement_refus rend une liste vide.
-- Chaque paire (enseignant, classe) et (eleve, classe) d'un jeu qui couvre chaque contrainte est comparee.
-- Une divergence est un echec : c'est ce test qui empeche un moteur et sa porte de deriver l'un de l'autre.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule.
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

CREATE TEMP TABLE divergences (cote text, sujet text, classe text, moteur text, porte text);
CREATE TEMP TABLE compte (cote text, paires integer);

-- ===== Enseignants x classes
DO $parite$ DECLARE
  t uuid[]; c uuid[]; v_r jsonb; v_ligne jsonb; v_moteur boolean; v_porte boolean; v_err text; i integer; j integer; v_n integer := 0;
  v_autre uuid; v_exp boolean; v_div jsonb := '[]'::jsonb;
BEGIN
  PERFORM pg_temp.admin();
  t[1] := pg_temp.ens_dispo('female');                                   -- parfaite
  t[2] := pg_temp.ens_dispo('male');                                     -- genre
  t[3] := pg_temp.ens_dispo('female', ARRAY['english']);                 -- langue
  t[4] := pg_temp.ens_dispo('female');                                   -- piece non validee
  t[5] := pg_temp.ens_dispo('female');                                   -- acces expire
  t[6] := pg_temp.ens_dispo('female'); PERFORM pg_temp.charger(t[6], 3); -- trois classes
  t[7] := pg_temp.mk_ens('female', ARRAY['francais']); PERFORM pg_temp.mk_dispo(t[7], ARRAY[1], ARRAY[18]);  -- disponibilite partielle
  t[8] := pg_temp.mk_ens('female', ARRAY['francais']);                   -- aucune disponibilite
  t[9] := pg_temp.ens_dispo('female');                                   -- une classe a la meme heure
  v_autre := pg_temp.mk_classe('Classe de T9', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, t[9]);
  t[10] := pg_temp.ens_dispo('female');                                  -- plafond horaire
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.teacher_profiles SET kyc_status = 'pending' WHERE profile_id = t[4];
  UPDATE public.profiles SET access_until = now() - interval '1 day' WHERE id = t[5];
  UPDATE public.teacher_profiles SET weekly_hours_cap = 1 WHERE profile_id = t[10];
  PERFORM set_config('session_replication_role', 'origin', true);
  c[1] := pg_temp.mk_classe('A femmes francais', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  c[2] := pg_temp.mk_classe('B hommes francais', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  c[3] := pg_temp.mk_classe('C mixte english', 'adulte', 'indetermine', 'english', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 6, NULL, true);
  c[4] := pg_temp.mk_classe('D londres', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[17], 'Europe/London', 5, NULL);
  c[5] := pg_temp.mk_classe('E sans genre', 'enfant', NULL, 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, NULL);
  FOR j IN 1 .. 5 LOOP
    FOREACH v_exp IN ARRAY ARRAY[true, false] LOOP
      v_r := public.enseignants_conseilles(p_classe_id => c[j], p_exiger_disponibilites => v_exp, p_taille => 50);
      FOR i IN 1 .. 10 LOOP
        v_ligne := pg_temp.ligne_ens(v_r, t[i]);
        v_moteur := pg_catalog.jsonb_array_length(v_ligne -> 'blocages') = 0;
        BEGIN
          PERFORM app_private.verifier_affectation_enseignant(c[j], t[i], v_exp);
          v_porte := true; v_err := NULL;
        EXCEPTION WHEN OTHERS THEN v_porte := false; v_err := SQLERRM;
        END;
        v_n := v_n + 1;
        IF v_moteur IS DISTINCT FROM v_porte THEN
          v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('enseignant', 'T' || i, 'c' || j || CASE WHEN v_exp THEN ' (dispo exigee)' ELSE '' END,
            CASE WHEN v_moteur THEN 'compatible' ELSE 'bloque ' || (v_ligne -> 'blocages')::text END,
            CASE WHEN v_porte THEN 'passe' ELSE 'refuse : ' || v_err END));
        END IF;
      END LOOP;
    END LOOP;
  END LOOP;
  RAISE EXCEPTION 'FIN';
EXCEPTION WHEN OTHERS THEN
  INSERT INTO compte VALUES ('enseignant x classe', v_n);
  INSERT INTO divergences SELECT x ->> 0, x ->> 1, x ->> 2, x ->> 3, x ->> 4 FROM pg_catalog.jsonb_array_elements(v_div) x;
  IF SQLERRM <> 'FIN' THEN INSERT INTO divergences VALUES ('erreur', 'enseignants', '', SQLERRM, ''); END IF;
END $parite$;

-- ===== Eleves x classes (la porte : private.ge_placement_refus)
DO $parite$ DECLARE
  s uuid[]; c uuid[]; v_r jsonb; v_ligne jsonb; v_moteur boolean; v_porte boolean; v_refus text[]; i integer; j integer; v_n integer := 0;
  f uuid; ens uuid; v_pre jsonb; v_div jsonb := '[]'::jsonb;
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_placement_refus(uuid,uuid)') IS NULL THEN
    v_div := pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('absent', 'private.ge_placement_refus', '', 'non teste', 'la porte de PLACEMENT n''est pas installee'));
    RAISE EXCEPTION 'FIN';
  END IF;
  PERFORM pg_temp.admin();
  ens := pg_temp.mk_ens('female', ARRAY['francais']);
  f := pg_temp.mk_foyer();
  s[1] := pg_temp.eleve_e();                                                       -- fille normale
  s[2] := pg_temp.mk_eleve('Garcon', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  s[3] := pg_temp.mk_eleve('Adulte', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');
  s[4] := pg_temp.mk_eleve('Soeur', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  s[5] := pg_temp.mk_eleve('Photo', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', NULL, false);   -- sans photo
  s[6] := pg_temp.mk_eleve('Deja', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');                    -- deja en classe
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
  -- M4 bis (29/11) : une classe VIDE sans genre regle accepte (le premier eleve fixe son genre) ; une classe NON vide sans genre regle refuse
  c[7] := pg_temp.mk_classe('Vide sans genre', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[7], ARRAY[18], 'Europe/Paris', 5, ens);
  c[8] := pg_temp.mk_classe('Non vide sans genre', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c[8], 1);
  c[9] := pg_temp.mk_classe('Adultes vide sans genre', 'adulte', 'indetermine', 'francais', 'lecture_lente', ARRAY[7], ARRAY[10], 'Europe/Paris', 6, ens);
  -- la photo : la porte de PLACEMENT lit profiles.photo_storage_key ; les moteurs lisent student_profiles.avatar_storage_key
  -- (PHOTOS-1, une seule source par personne). On pose les deux cles pour comparer les AUTRES regles ; l'ecart de source est
  -- compte a part (cas « Photo », s[5]).
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles p SET photo_storage_key = sp.avatar_storage_key FROM public.student_profiles sp
   WHERE sp.profile_id = p.id AND sp.avatar_storage_key IS NOT NULL AND p.id = ANY (s);
  PERFORM set_config('session_replication_role', 'origin', true);
  FOR i IN 1 .. 6 LOOP
    v_r := public.classes_conseillees(p_eleve_id => s[i], p_taille => 50);
    v_pre := v_r -> 'sujet' -> 'prerequis';
    FOR j IN 1 .. 9 LOOP
      v_ligne := pg_temp.ligne(v_r, c[j]);
      IF v_ligne IS NULL THEN CONTINUE; END IF;  -- la classe actuelle sort de l'univers
      v_moteur := pg_catalog.jsonb_array_length(v_ligne -> 'blocages') = 0 AND pg_catalog.jsonb_array_length(v_pre) = 0;
      v_refus := private.ge_placement_refus(s[i], c[j]);
      v_porte := coalesce(pg_catalog.cardinality(v_refus), 0) = 0;
      v_n := v_n + 1;
      IF v_moteur IS DISTINCT FROM v_porte THEN
        v_div := v_div || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_array('eleve', 'S' || i, 'c' || j,
          CASE WHEN v_moteur THEN 'compatible' ELSE 'bloque ' || (v_ligne -> 'blocages')::text || ' prerequis ' || v_pre::text END,
          CASE WHEN v_porte THEN 'passe' ELSE 'refuse : ' || pg_catalog.array_to_string(v_refus, ',') END));
      END IF;
    END LOOP;
  END LOOP;
  RAISE EXCEPTION 'FIN';
EXCEPTION WHEN OTHERS THEN
  INSERT INTO compte VALUES ('eleve x classe', v_n);
  INSERT INTO divergences SELECT x ->> 0, x ->> 1, x ->> 2, x ->> 3, x ->> 4 FROM pg_catalog.jsonb_array_elements(v_div) x;
  IF SQLERRM <> 'FIN' THEN INSERT INTO divergences VALUES ('erreur', 'eleves', '', SQLERRM, ''); END IF;
END $parite$;

-- Divergence CONNUE tant que la porte de PLACEMENT (#734) n'applique pas M4 bis (arbitrage du 29/11) : une classe VIDE dont le genre
-- n'est pas regle est « possible » pour les moteurs (le premier eleve fixe son genre) ; la porte la refuse encore
-- (genre_classe_a_regler). Elle disparait d'elle-meme quand les deux branches sont reunies ; si elle subsiste, le test echoue
-- des que la porte aura ete alignee et qu'une AUTRE divergence apparait. Elle est montree, jamais cachee.
CREATE TEMP TABLE divergences_connues AS
  SELECT * FROM divergences WHERE cote = 'eleve' AND moteur = 'compatible' AND porte = 'refuse : genre_classe_a_regler' AND classe IN ('c7', 'c9');
DELETE FROM divergences d USING divergences_connues k WHERE d.cote = k.cote AND d.sujet = k.sujet AND d.classe = k.classe;
SELECT * FROM compte;
SELECT 'DIVERGENCE CONNUE (a fermer par PLACEMENT)' AS statut, * FROM divergences_connues ORDER BY 2, 3;
SELECT * FROM divergences ORDER BY 1, 2, 3;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM divergences) THEN RAISE EXCEPTION 'PARITE ROUGE : % divergence(s)', (SELECT pg_catalog.count(*) FROM divergences); END IF;
END $verdict$;
