-- HORAIRES-MINUTES : scenarios de la migration 20261210209000 (un creneau publie et un voeu a la minute).
-- Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une sous-transaction annulee.
--  0. installation : colonne, regle, droits de lecture et d'execution ; surcharges a la minute 0 identiques a l'heure.
--  A. le geste de la direction : creer_offre_horaire a la minute (7 arguments) ; l'appel a six arguments inchange ;
--     minute hors du quart d'heure refusee ; un compte qui n'est pas la direction refuse.
--  B. la vitrine de la famille : la carte d'un creneau publie a 21:30 porte la minute, chez la famille (Paris, Londres,
--     Saint-Jean de Terre-Neuve) ; son jeton n'est pas celui de la cellule de 21:00.
--  C. le voeu a la minute : controle (0, 15, 30, 45 ; un nombre) ; la minute compte dans le classement (identique a 21:30,
--     proche a 21:00) ; « heure la plus proche » des cellules mesuree en minutes ; aucune cellule a 21:30 inventee.
--  D. sans minute, rien ne change : cartes, voeu, lecture chez la famille, comptes d'enseignants.
--  E. choisir la carte de 21:30 : l'heure de la famille lue a la minute pres ; la demande porte sa minute
--     (minutes_locales, CY-S2) quand elle n'est pas 0 chez la famille, sans cle de regroupement, avec le jeton de la carte ;
--     un voeu personnalise a la minute refuse.
--  F. une offre a la minute ne devient pas une classe a l'heure entiere (publier_groupe_depuis_offre).
--  H. les enseignants comptes pour 21:30 : 21 h ET 22 h couvertes (candidat, recrute) ; chevauchement a la minute.
--  K. la mesure : vitrine_pour_eleve avec 400 candidats, 12 creneaux publies dont 6 a la minute.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans 20261210209000.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Un candidat enseignant pret (etape verifications) : meme definition que scenarios_vt_stock.sql.
CREATE FUNCTION pg_temp.cand(p_genre text, p_langs text[], p_publics text[], p_disp jsonb DEFAULT '[]'::jsonb,
  p_tz text DEFAULT 'Europe/Paris') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, ARRAY[]::text[], 'Candidat'); c uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, recue_le)
  VALUES (c, 'enseignant', v, p_genre::public.gender, 'Candidat Fixture', 'verifications', 'entretien_a_planifier', 'en_cours',
          'invitation', pg_catalog.clock_timestamp() - interval '1 hour');
  INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
  VALUES (c, 'fixture', pg_catalog.jsonb_build_object(
            'languesExplication', pg_catalog.to_jsonb(p_langs), 'publics', pg_catalog.to_jsonb(p_publics),
            'debutPossible', 'immediat', 'classesSouhaitees', '2', 'fuseauIana', p_tz,
            'disponibilitesDeclarees', p_disp), 'candidat', pg_catalog.clock_timestamp());
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.disp(p_jours integer[], p_debut text, p_fin text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j, 'debut', p_debut, 'fin', p_fin) ORDER BY j)
    FROM pg_catalog.unnest(p_jours) j $$;

-- La famille d'une fillette de 6 a 9 ans (photo), connectee comme son tuteur. Rend l'eleve.
CREATE FUNCTION pg_temp.famille() RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); e uuid; g uuid := pg_temp.mk_tuteur(f);
BEGIN
  e := pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, true);
  PERFORM pg_temp.photo(e);
  PERFORM pg_temp.etre_tuteur(g, f);
  RETURN e;
END $$;

-- Une offre publiee a la minute (le geste de la direction, puis la publication), comme le fait l'ecran de la direction.
CREATE FUNCTION pg_temp.offre_minute(p_jours integer[], p_heure integer, p_minute integer, p_public text DEFAULT 'enfant')
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  SET LOCAL ROLE authenticated;
  v := public.creer_offre_horaire(p_public, 'francais', 'Europe/Paris', p_jours::smallint[], p_heure::smallint,
                                  p_minute::smallint, NULL::smallint);
  PERFORM public.publier_offre_horaire(v);
  RESET ROLE;
  RETURN v;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;

-- Le code SQLSTATE du geste de la direction a la minute p_minute, appele comme l'application (role authenticated).
CREATE FUNCTION pg_temp.essai_creer(p_minute smallint) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_code text;
BEGIN
  BEGIN
    SET LOCAL ROLE authenticated;
    PERFORM public.creer_offre_horaire('enfant', 'francais', 'Europe/Paris', ARRAY[1, 2, 4]::smallint[], 9::smallint, p_minute,
                                       NULL::smallint);
    RESET ROLE;
    RETURN 'aucune erreur';
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE;
    RETURN v_code;
  END;
END $$;

-- La carte (interne, superutilisateur) d'une offre.
CREATE FUNCTION pg_temp.carte_offre(p_eleve uuid, p_offre uuid, p_voeu jsonb DEFAULT NULL, p_fuseau text DEFAULT NULL)
RETURNS jsonb LANGUAGE sql AS $$
  SELECT c FROM pg_catalog.jsonb_array_elements(
           private.vitrine_completer(private.vitrine_cartes(p_eleve, p_fuseau, p_voeu), p_eleve, p_fuseau, p_voeu) -> 'cartes') c
   WHERE c ->> 'offre' = p_offre::text $$;
-- La carte publique de jeton p_jeton.
CREATE FUNCTION pg_temp.publique(p_res jsonb, p_jeton text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT c FROM pg_catalog.jsonb_array_elements(p_res -> 'cartes') c WHERE c ->> 'carte' = p_jeton $$;
-- Le code du critere horaire d'une carte interne.
CREATE FUNCTION pg_temp.code_horaire(p_carte jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT c ->> 'code' FROM pg_catalog.jsonb_array_elements(p_carte -> 'crit') c
   WHERE c ->> 'critere' = 'horaire' AND (c ->> 'poids')::numeric > 0 LIMIT 1 $$;
-- Le rang (1, 2, ...) d'une carte dans l'interne.
CREATE FUNCTION pg_temp.rang_de(p_cartes jsonb, p_jeton text) RETURNS integer LANGUAGE sql AS $$
  SELECT e.o::integer FROM pg_catalog.jsonb_array_elements(p_cartes) WITH ORDINALITY e(c, o) WHERE e.c ->> 'jeton' = p_jeton $$;
CREATE FUNCTION pg_temp.heure_de(p_cartes jsonb, p_i integer) RETURNS text LANGUAGE sql AS $$
  SELECT ARRAY(SELECT (z ->> 'jour')::integer FROM pg_catalog.jsonb_array_elements(p_cartes -> (p_i - 1) -> 'source_creneaux') z ORDER BY 1)::text
         || '@' || (p_cartes -> (p_i - 1) -> 'source_creneaux' -> 0 ->> 'heure')
         || coalesce(':' || (p_cartes -> (p_i - 1) -> 'source_creneaux' -> 0 ->> 'minute'), '') $$;

-- L'heure de 21:30 a Paris, cette semaine, a Saint-Jean de Terre-Neuve : 17 ; 18 entre le changement d'heure du Canada et celui
-- de l'Europe (deux semaines en mars, une a l'automne).
CREATE FUNCTION pg_temp.saint_jean() RETURNS integer LANGUAGE sql AS $$
  SELECT pg_catalog.date_part('hour', (pg_catalog.date_trunc('week', private.jour_academie()::timestamp) + time '21:30')
                                      AT TIME ZONE 'Europe/Paris' AT TIME ZONE 'America/St_Johns')::integer $$;

-- ===== 0. L'installation
DO $cas$ DECLARE v_code text; l date[] := private.moteur_lundis(); BEGIN
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM information_schema.columns
                                    WHERE table_schema = 'public' AND table_name = 'offres_horaires' AND column_name = 'minute_locale'
                                      AND is_nullable = 'NO' AND column_default = '0'), 'colonne minute_locale, NOT NULL, defaut 0');
  PERFORM pg_temp.mk_offre(pg_temp.admin(), 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  v_code := pg_temp.erreur_de('UPDATE public.offres_horaires SET minute_locale = 20');
  PERFORM pg_temp.verifier(v_code = '23514', 'minute 20 refusee par la regle : ' || v_code);
  PERFORM pg_temp.verifier(has_column_privilege('authenticated', 'public.offres_horaires', 'minute_locale', 'SELECT')
    AND NOT has_column_privilege('anon', 'public.offres_horaires', 'minute_locale', 'SELECT'), 'lecture de la minute : authenticated, pas anon');
  PERFORM pg_temp.verifier(
    has_function_privilege('authenticated', 'public.creer_offre_horaire(text,text,text,smallint[],smallint,smallint,smallint)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.creer_offre_horaire(text,text,text,smallint[],smallint,smallint,smallint)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.moteur_minutes_ref(date[],integer,integer,text,integer)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.moteur_plat(date[],integer[],integer[],text[],integer[])', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.moteur_chez(integer,integer,text,text,integer)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.vitrine_creneaux_minute(jsonb,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'private.vitrine_creneaux_minute(jsonb,uuid)', 'EXECUTE'), 'droits des fonctions');
  -- A la minute 0, les surcharges rendent exactement les versions a l'heure.
  PERFORM pg_temp.verifier(private.moteur_plat(l, ARRAY[1, 3, 5], ARRAY[21, 21, 21], ARRAY['Europe/Paris', 'Europe/Paris', 'Europe/Paris'], ARRAY[0, 0, 0])
                           = private.moteur_plat(l, ARRAY[1, 3, 5], ARRAY[21, 21, 21], ARRAY['Europe/Paris', 'Europe/Paris', 'Europe/Paris']),
    'moteur_plat a la minute 0 = a l''heure');
  PERFORM pg_temp.verifier(private.moteur_chez(3, 21, 'Europe/Paris', 'America/New_York', 0) = private.moteur_chez(3, 21, 'Europe/Paris', 'America/New_York'),
    'moteur_chez a la minute 0 = a l''heure');
  PERFORM pg_temp.verifier(private.moteur_chez(3, 21, 'Europe/Paris', 'America/St_Johns', 30) ->> 'heure' = pg_temp.saint_jean()::text
    AND private.moteur_chez(3, 21, 'Europe/Paris', 'America/St_Johns', 30) ->> 'minute' = '0'
    AND private.moteur_chez(3, 21, 'Europe/Paris', 'America/St_Johns') ->> 'minute' = '30', '21:30 a Paris = 17:00 a Saint-Jean ; 21:00 = 16:30');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('0-installation', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A. Le geste de la direction
DO $cas$ DECLARE adm uuid; o uuid; o6 uuid; v_code text; f uuid; g uuid; BEGIN
  adm := pg_temp.admin();
  o := pg_temp.offre_minute(ARRAY[1, 3, 5], 21, 30);
  PERFORM pg_temp.verifier((SELECT minute_locale = 30 AND heure_locale = 21 AND etat = 'publiee' AND duree_minutes = 60
                              FROM public.offres_horaires WHERE id = o), 'offre 21:30 creee et publiee');
  -- L'appel positionnel a six arguments garde sa cible (aucune ambiguite) et pose la minute 0.
  SET LOCAL ROLE authenticated;
  o6 := public.creer_offre_horaire('enfant', 'francais', 'Europe/Paris', ARRAY[2, 4, 6]::smallint[], 18::smallint, NULL::smallint);
  RESET ROLE;
  PERFORM pg_temp.verifier((SELECT minute_locale FROM public.offres_horaires WHERE id = o6) = 0, 'six arguments : minute 0');
  -- Minute hors du quart d'heure, minute nulle : refusees.
  v_code := pg_temp.essai_creer(20::smallint);
  PERFORM pg_temp.verifier(v_code = '22023', 'minute 20 refusee : ' || v_code);
  v_code := pg_temp.essai_creer(NULL::smallint);
  PERFORM pg_temp.verifier(v_code = '22023', 'minute nulle refusee : ' || v_code);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.offres_horaires WHERE heure_locale = 9), 'aucune offre creee par un refus');
  -- Un tuteur ne cree pas d'offre (porte de la version a six arguments).
  f := pg_temp.mk_foyer(); g := pg_temp.mk_tuteur(f); PERFORM pg_temp.etre_tuteur(g, f);
  v_code := pg_temp.essai_creer(30::smallint);
  PERFORM pg_temp.verifier(v_code <> 'aucune erreur', 'un tuteur est refuse : ' || v_code);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN RESET ROLE; INSERT INTO pg_temp.resultats VALUES ('A-geste-direction', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. La vitrine de la famille
DO $cas$ DECLARE adm uuid; o uuid; e uuid; k jsonb; r jsonb; cel jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '23:00'));
  o := pg_temp.offre_minute(ARRAY[1, 3, 5], 21, 30);
  e := pg_temp.famille();
  k := pg_temp.carte_offre(e, o);
  PERFORM pg_temp.verifier(k IS NOT NULL AND k ->> 'sorte' = 'creneau', 'la carte du creneau 21:30 existe : ' || coalesce(k::text, 'rien'));
  PERFORM pg_temp.verifier((SELECT bool_and((z ->> 'minute')::integer = 30 AND (z ->> 'heure')::integer = 21)
                              FROM pg_catalog.jsonb_array_elements(k -> 'source_creneaux') z), 'source_creneaux porte 21:30 : ' || (k -> 'source_creneaux')::text);
  -- Son jeton n'est pas celui de la cellule {1,3,5}@21 (qui reste une carte a part, aux heures entieres).
  cel := private.vitrine_cellules(e, NULL, NULL);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(cel) c
                                    WHERE c -> 'source_creneaux' -> 0 ->> 'heure' = '21'
                                      AND ARRAY(SELECT (z ->> 'jour')::integer FROM pg_catalog.jsonb_array_elements(c -> 'source_creneaux') z ORDER BY 1) = ARRAY[1, 3, 5]
                                      AND c ->> 'jeton' <> k ->> 'jeton'), 'la cellule de 21:00 garde son jeton');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(cel) c, pg_catalog.jsonb_array_elements(c -> 'source_creneaux') z
                                        WHERE z ? 'minute'), 'aucune cellule a la minute (heures declarees entieres)');
  -- Publique, a Paris : 21:30.
  r := pg_temp.vitrine(e, NULL, NULL, 24);
  PERFORM pg_temp.verifier((SELECT bool_and((z ->> 'heure')::integer = 21 AND (z ->> 'minute')::integer = 30)
                              FROM pg_catalog.jsonb_array_elements(pg_temp.publique(r, k ->> 'jeton') -> 'creneaux') z),
    'Paris : 21:30 : ' || coalesce((pg_temp.publique(r, k ->> 'jeton') -> 'creneaux')::text, 'carte absente'));
  PERFORM pg_temp.verifier((pg_temp.publique(r, k ->> 'jeton') ->> 'nb_enseignants')::integer = 1, 'une enseignante couvre 21 h et 22 h');
  -- A Londres : 20:30 ; a Saint-Jean de Terre-Neuve : 17:00.
  r := pg_temp.vitrine(e, NULL, 'Europe/London', 24);
  PERFORM pg_temp.verifier((SELECT bool_and((z ->> 'heure')::integer = 20 AND (z ->> 'minute')::integer = 30)
                              FROM pg_catalog.jsonb_array_elements(pg_temp.publique(r, k ->> 'jeton') -> 'creneaux') z), 'Londres : 20:30');
  r := pg_temp.vitrine(e, NULL, 'America/St_Johns', 24);
  PERFORM pg_temp.verifier((SELECT bool_and((z ->> 'heure')::integer = pg_temp.saint_jean() AND (z ->> 'minute')::integer = 0)
                              FROM pg_catalog.jsonb_array_elements(pg_temp.publique(r, k ->> 'jeton') -> 'creneaux') z),
    'Saint-Jean : 17:00 : ' || coalesce((pg_temp.publique(r, k ->> 'jeton') -> 'creneaux')::text, 'carte absente'));
  PERFORM pg_temp.verifier(r::text !~* 'minute_locale|offre_id', 'aucun nom de colonne dans la vitrine');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-vitrine-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. Le voeu a la minute
DO $cas$ DECLARE adm uuid; oa uuid; ob uuid; e uuid; ka jsonb; kb jsonb; cel jsonb; r jsonb; v_code text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '23:00'));
  oa := pg_temp.offre_minute(ARRAY[1, 3, 5], 21, 30);
  ob := pg_temp.offre_minute(ARRAY[1, 3, 5], 19, 0);
  e := pg_temp.famille();
  -- Le controle du voeu.
  PERFORM pg_temp.verifier(private.vitrine_voeu_valide('{"creneaux":[{"jour":3,"heure":21,"minute":30},{"jour":1,"heure":21,"minute":30}]}')
                           = '{"creneaux":[{"jour":1,"heure":21,"minute":30},{"jour":3,"heure":21,"minute":30}]}'::jsonb, 'voeu 21:30 accepte, trie');
  PERFORM pg_temp.verifier(private.vitrine_voeu_valide('{"creneaux":[{"jour":1,"heure":21,"minute":0}]}') = '{"creneaux":[{"jour":1,"heure":21}]}'::jsonb,
    'minute 0 : aucune cle (forme d''avant)');
  v_code := pg_temp.erreur_de($q$SELECT private.vitrine_voeu_valide('{"creneaux":[{"jour":1,"heure":21,"minute":20}]}')$q$);
  PERFORM pg_temp.verifier(v_code = '22023', 'minute 20 refusee : ' || v_code);
  v_code := pg_temp.erreur_de($q$SELECT private.vitrine_voeu_valide('{"creneaux":[{"jour":1,"heure":21,"minute":"30"}]}')$q$);
  PERFORM pg_temp.verifier(v_code = '22023', 'minute en texte refusee : ' || v_code);
  -- La minute compte des deux cotes : voeu 21:30 = identique au creneau 21:30 ; voeu 21:00 = seulement proche.
  ka := pg_temp.carte_offre(e, oa, '{"creneaux":[{"jour":1,"heure":21,"minute":30},{"jour":3,"heure":21,"minute":30},{"jour":5,"heure":21,"minute":30}]}');
  PERFORM pg_temp.verifier(pg_temp.code_horaire(ka) = 'HORAIRE_IDENTIQUE',
    'voeu 21:30 : creneau 21:30 identique : ' || coalesce(pg_temp.code_horaire(ka), 'aucun'));
  ka := pg_temp.carte_offre(e, oa, '{"creneaux":[{"jour":1,"heure":21},{"jour":3,"heure":21},{"jour":5,"heure":21}]}');
  PERFORM pg_temp.verifier(pg_temp.code_horaire(ka) <> 'HORAIRE_IDENTIQUE', 'voeu 21:00 : creneau 21:30 pas identique : ' || pg_temp.code_horaire(ka));
  -- Le creneau 21:30 passe devant celui de 19:00 pour un voeu a 21:30.
  r := private.vitrine_cartes(e, NULL, '{"creneaux":[{"jour":1,"heure":21,"minute":30},{"jour":3,"heure":21,"minute":30},{"jour":5,"heure":21,"minute":30}]}');
  ka := (SELECT c FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'offre' = oa::text);
  kb := (SELECT c FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'offre' = ob::text);
  PERFORM pg_temp.verifier((ka ->> 'rang')::integer < (kb ->> 'rang')::integer, 'voeu 21:30 : 21:30 avant 19:00');
  PERFORM pg_temp.verifier(r -> 'sujet' -> 'voeu_creneaux' -> 0 = '{"jour":1,"heure":21,"minute":30}'::jsonb,
    'le voeu rendu garde sa minute : ' || (r -> 'sujet' -> 'voeu_creneaux')::text);
  -- Les cellules, voeu a 20:30 : 20 h et 21 h sont a egalite (30 minutes), puis 19 h (90 minutes) ; a l'heure seule, 19 h
  -- serait passee devant 21 h et 20 h aurait ete « conseillee ». Aucune cellule n'est inventee a 20:30.
  cel := private.vitrine_cellules(e, NULL, '{"creneaux":[{"jour":1,"heure":20,"minute":30},{"jour":3,"heure":20,"minute":30},{"jour":5,"heure":20,"minute":30}]}');
  PERFORM pg_temp.verifier(pg_temp.heure_de(cel, 1) = '{1,3,5}@20' AND pg_temp.heure_de(cel, 2) = '{1,3,5}@21' AND pg_temp.heure_de(cel, 3) = '{1,3,5}@19',
    'cellules les plus proches de 20:30 : ' || pg_temp.heure_de(cel, 1) || ' ' || pg_temp.heure_de(cel, 2) || ' ' || pg_temp.heure_de(cel, 3));
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(cel) c WHERE (c ->> 'conseillee')::boolean),
    'aucune cellule conseillee pour 20:30 (aucune n''est a 20:30)');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(cel) c, pg_catalog.jsonb_array_elements(c -> 'source_creneaux') z
                                        WHERE z ? 'minute'), 'aucune cellule a la minute');
  -- La vitrine publique accepte le voeu a la minute.
  r := pg_temp.vitrine(e, '{"creneaux":[{"jour":1,"heure":21,"minute":30},{"jour":3,"heure":21,"minute":30},{"jour":5,"heure":21,"minute":30}]}', NULL, 12);
  PERFORM pg_temp.verifier(r -> 'cartes' -> 0 -> 'creneaux' -> 0 ->> 'minute' = '30'
    AND r -> 'cartes' -> 0 -> 'raisons' @> '[{"code":"HORAIRE_IDENTIQUE","sens":"plus"}]'::jsonb,
    'publique : la premiere carte est 21:30, horaire identique : ' || (r -> 'cartes' -> 0)::text);
  PERFORM pg_temp.verifier(r -> 'sujet' -> 'voeu' -> 'creneaux' -> 0 ->> 'minute' = '30', 'publique : le voeu garde sa minute');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-voeu-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. Sans minute, rien ne change
DO $cas$ DECLARE adm uuid; o uuid; e uuid; k jsonb; c jsonb; n1 jsonb; n2 jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 3, 5], '18:00', '19:00'));
  o := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  e := pg_temp.famille();
  k := pg_temp.carte_offre(e, o);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(k -> 'source_creneaux') z WHERE z ? 'minute'),
    'creneau a l''heure : aucune cle minute');
  PERFORM pg_temp.verifier(k ->> 'jeton' = pg_catalog.md5('enfant|francais|' || private.moteur_signature(
    private.moteur_plat(private.moteur_lundis(), ARRAY[1, 3, 5], ARRAY[18, 18, 18], ARRAY['Europe/Paris', 'Europe/Paris', 'Europe/Paris']))),
    'jeton d''avant');
  c := '[{"jour":1,"heure":18,"duree":60,"fuseau":"Europe/Paris"}]'::jsonb;
  PERFORM pg_temp.verifier(private.moteur_creneaux_chez(c, 'America/St_Johns')
    = pg_catalog.jsonb_build_array(c -> 0 || pg_catalog.jsonb_build_object('chez_le_sujet', private.moteur_chez(1, 18, 'Europe/Paris', 'America/St_Johns'))),
    'lecture chez la famille sans minute : l''ancienne');
  -- Les comptes d'enseignants : une cle minute a 0 donne le meme compte que sans cle.
  n1 := private.of_nombres_profil('female', 'enfant_6_9', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jeton', 'x', 'langue', 'francais',
          'creneaux', '[{"jour":1,"heure":18,"duree":60,"fuseau":"Europe/Paris"},{"jour":3,"heure":18,"duree":60,"fuseau":"Europe/Paris"}]'::jsonb)));
  n2 := private.of_nombres_profil('female', 'enfant_6_9', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jeton', 'x', 'langue', 'francais',
          'creneaux', '[{"jour":1,"heure":18,"minute":0,"duree":60,"fuseau":"Europe/Paris"},{"jour":3,"heure":18,"minute":0,"duree":60,"fuseau":"Europe/Paris"}]'::jsonb)));
  PERFORM pg_temp.verifier(n1 = n2 AND (n1 -> 'x' ->> 'nb_enseignants')::integer = 1, 'comptes identiques sans minute : ' || n1::text || ' / ' || n2::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-sans-minute-identique', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. Choisir la carte de 21:30
DO $cas$ DECLARE adm uuid; o uuid; e uuid; e2 uuid; r jsonb; k text; k2 text; d public.demandes_horaires_famille%ROWTYPE;
  d2 public.demandes_horaires_famille%ROWTYPE; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '23:00'));
  o := pg_temp.offre_minute(ARRAY[1, 3, 5], 21, 30);
  e := pg_temp.famille();
  PERFORM pg_temp.regler('vitrine.source_cellules', 'false'::jsonb);
  r := pg_temp.vitrine(e, NULL, 'America/St_Johns', 12);
  k := (SELECT c ->> 'carte' FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c -> 'creneaux' -> 0 ->> 'heure' = pg_temp.saint_jean()::text);
  PERFORM pg_temp.verifier(k IS NOT NULL, 'la carte 17:00 chez la famille de Saint-Jean : ' || r::text);
  r := pg_temp.choisir(e, k, gen_random_uuid(), NULL, 'America/St_Johns');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'demande_envoyee', 'demande envoyee : ' || r::text);
  SELECT x.* INTO d FROM public.demandes_horaires_famille x WHERE x.eleve_id = e AND x.etat = 'envoyee';
  -- 17 h, jamais 16 ; a cheval sur un changement d'heure, celle du prochain cours de chaque jour.
  PERFORM pg_temp.verifier(d.source = 'offre' AND d.offre_id = o AND d.jours = ARRAY[1, 3, 5]::smallint[]
    AND d.heures_locales = ARRAY(SELECT pg_catalog.date_part('hour', private.hmc_instant(x.j, 21, 30, 'Europe/Paris', 0, pg_catalog.now()) AT TIME ZONE 'America/St_Johns')::smallint
                                   FROM pg_catalog.unnest(ARRAY[1, 3, 5]) WITH ORDINALITY x(j, o) ORDER BY x.o)
    AND d.fuseau_iana = 'America/St_Johns',
    'demande : l''heure du prochain cours chez la famille (21:30 a Paris) : ' || d.heures_locales::text);
  PERFORM pg_temp.verifier(d.minutes_locales IS NULL, '17:00 pile chez la famille : aucune minute : ' || coalesce(d.minutes_locales::text, 'NULL'));
  -- Un voeu personnalise a la minute : refuse, jamais ramene a l'heure.
  r := pg_temp.choisir(e, 'personnalise', gen_random_uuid(), '{"creneaux":[{"jour":2,"heure":17,"minute":30}]}', 'Europe/Paris');
  PERFORM pg_temp.verifier(r ->> 'code' = 'minute_non_prise' AND NOT (r ->> 'ok')::boolean, 'voeu personnalise a la minute refuse : ' || r::text);
  -- Une famille de Paris prend la meme carte : 21:30 chez elle, la minute dans la demande (CY-S2), le jeton de la carte (la
  -- vitrine la compte sur le creneau de 21:30). HORAIRES-MINUTES classes (20261210216000) : la demande a desormais une cle
  -- de regroupement, faite des instants de 21:30 (jamais celle de 21:00).
  e2 := pg_temp.famille();
  r := pg_temp.vitrine(e2, NULL, 'Europe/Paris', 12);
  k2 := (SELECT c ->> 'carte' FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c
          WHERE c -> 'creneaux' -> 0 ->> 'heure' = '21' AND c -> 'creneaux' -> 0 ->> 'minute' = '30');
  PERFORM pg_temp.verifier(k2 IS NOT NULL, 'la carte 21:30 chez la famille de Paris : ' || r::text);
  r := pg_temp.choisir(e2, k2, gen_random_uuid(), NULL, 'Europe/Paris');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'demande envoyee (Paris) : ' || r::text);
  SELECT x.* INTO d2 FROM public.demandes_horaires_famille x WHERE x.eleve_id = e2 AND x.etat = 'envoyee';
  PERFORM pg_temp.verifier(d2.heures_locales = ARRAY[21, 21, 21]::smallint[] AND d2.minutes_locales = ARRAY[30, 30, 30]::smallint[],
    'demande a 21:30 : ' || d2.heures_locales::text || ' / ' || coalesce(d2.minutes_locales::text, 'NULL'));
  PERFORM pg_temp.verifier(private.cy_cle_demande(d2.id) IS NOT NULL
    AND private.cy_cle_demande(d2.id) IS DISTINCT FROM private.cy_cle('enfant', 'female', 'francais', 'enfant_6_9',
          private.moteur_plat(private.moteur_lundis(), ARRAY[1, 3, 5], ARRAY[21, 21, 21],
                              ARRAY['Europe/Paris', 'Europe/Paris', 'Europe/Paris'])),
    'une cle de regroupement a 21:30, jamais celle de 21:00');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.cy_vivantes('enfant', 'francais', 'female', 'enfant_6_9') v
                                    WHERE v.id = d2.id AND v.jeton = k2 AND v.cle = private.cy_cle_demande(d2.id)),
    'cy_vivantes : le jeton de la carte de 21:30, et la meme cle que cy_cle_demande');
  -- Le meme choix une seconde fois : deja fait, aucune seconde demande.
  r := pg_temp.choisir(e2, k2, gen_random_uuid(), NULL, 'Europe/Paris');
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_fait'
    AND (SELECT count(*) FROM public.demandes_horaires_famille x WHERE x.eleve_id = e2) = 1, 'meme carte : deja fait : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-choisir-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F. Une offre a la minute ne devient pas une classe a l'heure entiere
DO $cas$ DECLARE adm uuid; o uuid; o0 uuid; t uuid; v_msg text; BEGIN
  adm := pg_temp.admin();
  o := pg_temp.offre_minute(ARRAY[1, 3, 5], 21, 30);
  o0 := pg_temp.offre_minute(ARRAY[2, 4, 6], 17, 0);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  BEGIN
    PERFORM public.publier_groupe_depuis_offre(o, t, 'Essai', ARRAY[]::uuid[]);
    v_msg := 'aucune erreur';
  EXCEPTION WHEN OTHERS THEN v_msg := SQLERRM;
  END;
  PERFORM pg_temp.verifier(v_msg LIKE 'OffreALaMinute%', 'offre 21:30 : refus OffreALaMinute : ' || v_msg);
  BEGIN
    PERFORM public.publier_groupe_depuis_offre(o0, t, 'Essai', ARRAY[]::uuid[]);
    v_msg := 'aucune erreur';
  EXCEPTION WHEN OTHERS THEN v_msg := SQLERRM;
  END;
  PERFORM pg_temp.verifier(v_msg LIKE 'un groupe se lance a partir de%', 'offre 17:00 : la regle d''avant parle : ' || v_msg);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.offre_id = o), 'aucune classe');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('F-classe-refusee', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== H. Les enseignants comptes pour 21:30
DO $cas$ DECLARE cren jsonb; n jsonb; rec1 uuid; rec2 uuid; rec3 uuid; rec4 uuid; BEGIN
  -- Une candidate de 21 h a 22 h seulement (ne couvre pas 22 h) ; une de 21 h a 23 h (couvre).
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 3, 5], '21:00', '22:00'));
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 3, 5], '21:00', '23:00'));
  cren := '[{"jour":1,"heure":21,"minute":30,"duree":60,"fuseau":"Europe/Paris"},{"jour":3,"heure":21,"minute":30,"duree":60,"fuseau":"Europe/Paris"},
            {"jour":5,"heure":21,"minute":30,"duree":60,"fuseau":"Europe/Paris"}]'::jsonb;
  n := private.of_nombres_profil('female', 'enfant_6_9', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jeton', 'x', 'langue', 'francais', 'creneaux', cren)));
  PERFORM pg_temp.verifier((n -> 'x' ->> 'nb_enseignants')::integer = 1, 'candidates : seule celle qui couvre 22 h compte : ' || n::text);
  n := private.of_nombres_profil('female', 'enfant_6_9', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jeton', 'x', 'langue', 'francais',
         'creneaux', '[{"jour":1,"heure":21,"duree":60,"fuseau":"Europe/Paris"},{"jour":3,"heure":21,"duree":60,"fuseau":"Europe/Paris"},{"jour":5,"heure":21,"duree":60,"fuseau":"Europe/Paris"}]'::jsonb)));
  PERFORM pg_temp.verifier((n -> 'x' ->> 'nb_enseignants')::integer = 2, 'a 21:00, les deux comptent : ' || n::text);
  -- Recrutees : 21 h seulement (non) ; 21 h et 22 h (oui) ; 21 h et 22 h mais une classe a 22:00 (occupee) ; 21 h et 22 h et une
  -- classe a 20:00 de 60 minutes (finie a 21:00 : libre).
  rec1 := pg_temp.mk_ens('female', ARRAY['francais'], 'Recrute'); PERFORM pg_temp.mk_dispo(rec1, ARRAY[1, 3, 5], ARRAY[21, 21, 21]);
  rec2 := pg_temp.mk_ens('female', ARRAY['francais'], 'Recrute'); PERFORM pg_temp.mk_dispo(rec2, ARRAY[1, 3, 5, 1, 3, 5], ARRAY[21, 21, 21, 22, 22, 22]);
  rec3 := pg_temp.mk_ens('female', ARRAY['francais'], 'Recrute'); PERFORM pg_temp.mk_dispo(rec3, ARRAY[1, 3, 5, 1, 3, 5], ARRAY[21, 21, 21, 22, 22, 22]);
  PERFORM pg_temp.mk_classe('Tardive', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[22], 'Europe/Paris', 5, rec3);
  rec4 := pg_temp.mk_ens('female', ARRAY['francais'], 'Recrute'); PERFORM pg_temp.mk_dispo(rec4, ARRAY[1, 3, 5, 1, 3, 5], ARRAY[21, 21, 21, 22, 22, 22]);
  PERFORM pg_temp.mk_classe('Avant', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[20], 'Europe/Paris', 5, rec4);
  n := private.of_nombres_profil('female', 'enfant_6_9', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jeton', 'x', 'langue', 'francais', 'creneaux', cren)));
  PERFORM pg_temp.verifier((n -> 'x' ->> 'nb_enseignants')::integer = 3, '1 candidate + 2 recrutees (rec2, rec4) : ' || n::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('H-enseignants-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== K. La mesure : 400 candidats, 8 recrutes, 12 creneaux publies dont 6 a la minute
DO $cas$ DECLARE adm uuid; e uuid; i integer; r jsonb; t0 timestamptz; ms numeric[] := '{}'; ms_v numeric[] := '{}'; v_p text; BEGIN
  adm := pg_temp.admin();
  FOR i IN 0 .. 11 LOOP
    PERFORM pg_temp.offre_minute(CASE i % 3 WHEN 0 THEN ARRAY[1, 3, 5] WHEN 1 THEN ARRAY[2, 4, 6] ELSE ARRAY[3, 6, 7] END,
                                 16 + i % 5, CASE WHEN i % 2 = 0 THEN 30 ELSE 0 END);
  END LOOP;
  FOR i IN 1 .. 400 LOOP
    PERFORM pg_temp.cand((ARRAY['male', 'female'])[1 + i % 2],
      CASE i % 5 WHEN 0 THEN ARRAY['francais'] WHEN 1 THEN ARRAY['english'] WHEN 2 THEN ARRAY['francais', 'english'] WHEN 3 THEN ARRAY['ar', 'francais'] ELSE ARRAY['poular'] END,
      CASE i % 4 WHEN 0 THEN ARRAY['6_9', '10_13'] WHEN 1 THEN ARRAY['10_13', '14_17'] WHEN 2 THEN ARRAY['6_9'] ELSE ARRAY['adultes', '6_9'] END,
      CASE i % 3
        WHEN 0 THEN pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00')
        WHEN 1 THEN pg_temp.disp(ARRAY[1, 2, 3, 4, 5], '17:00', '22:00') || pg_temp.disp(ARRAY[6, 7], '09:00', '13:00')
        ELSE pg_temp.disp(ARRAY[1 + i % 7, 1 + (i + 2) % 7, 1 + (i + 4) % 7, 1 + (i + 5) % 7], '16:00', '20:00') END,
      (ARRAY['Europe/Paris', 'Africa/Dakar', 'Europe/London', 'Africa/Casablanca'])[1 + (i / 7) % 4]);
  END LOOP;
  FOR i IN 1 .. 8 LOOP
    PERFORM pg_temp.mk_dispo(pg_temp.mk_ens('female', ARRAY['francais', 'english'], 'Recrute'), ARRAY[1, 3, 5], ARRAY[8 + i, 8 + i, 8 + i]);
  END LOOP;
  e := pg_temp.famille();
  r := pg_temp.vitrine(e, NULL, NULL, 24);   -- a blanc (plans)
  FOR i IN 1 .. 5 LOOP
    t0 := clock_timestamp();
    r := pg_temp.vitrine(e, NULL, NULL, 24);
    ms := ms || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  FOR i IN 1 .. 3 LOOP
    t0 := clock_timestamp();
    PERFORM pg_temp.vitrine(e, '{"creneaux":[{"jour":1,"heure":16,"minute":30},{"jour":3,"heure":16,"minute":30},{"jour":5,"heure":16,"minute":30}]}', NULL, 24);
    ms_v := ms_v || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  v_p := 'page ' || pg_catalog.jsonb_array_length(r -> 'cartes')
         || ' ; sans voeu ms (5, tri) : ' || (SELECT pg_catalog.string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM pg_catalog.unnest(ms) x)
         || ' ; voeu 16:30 ms (3, tri) : ' || (SELECT pg_catalog.string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM pg_catalog.unnest(ms_v) x);
  RAISE NOTICE 'MESURE HORAIRES-MINUTES : %', v_p;
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c, pg_catalog.jsonb_array_elements(c -> 'creneaux') z
                                    WHERE z ->> 'minute' = '30'), 'des cartes a la minute dans la page : ' || v_p);
  PERFORM pg_temp.verifier((SELECT max(x) FROM pg_catalog.unnest(ms || ms_v) x) < 2000, 'la vitrine depasse 2 s : ' || v_p);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('K-mesure', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'horaires_minutes : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_horaires_minutes : un cas est rouge'; END IF;
END $fin$;
