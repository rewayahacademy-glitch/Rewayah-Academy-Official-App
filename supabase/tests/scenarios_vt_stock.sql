-- VT-STOCK-S : scenarios des migrations 20261210205000 (cellules), 20261210205100 (genre) et 20261210205200 (activation).
-- Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une sous-transaction annulee.
--  A. reglage eteint : la vitrine et le choix sont exactement ceux d'avant VT-STOCK.
--  B. reglage allume : les cellules et leurs nombres ; une cellule sans enseignant n'existe pas ; la regle de nuit ; le seuil.
--  C. le classement avec un voeu (triplet identique, puis heure la plus proche, puis deux jours communs) ; heure sans place.
--  D. sans doublon : une classe ouverte et un creneau publie restent en tete, leur cellule n'est pas ajoutee.
--  E. choisir une cellule : une demande personnalisee aux jours et a l'heure de la cellule ; idempotence.
--  F. une cellule perimee (plus assez d'enseignants, ou reglage eteint) : carte_perimee ; les prealables restent (photo).
--  G. renseigner_genre_eleve : le tuteur une fois, l'adulte pour lui-meme ; refuse a un etranger et quand le genre est pose.
--  H. adultes : seance de 90 minutes et regle de nuit des adultes.
--  K. la mesure : environ 400 candidats aux heures declarees realistes.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans les migrations VT-STOCK.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Un candidat enseignant pret (etape verifications) : meme definition que scenarios_of_s4a.sql.
CREATE FUNCTION pg_temp.cand(p_genre text, p_langs text[], p_publics text[], p_disp jsonb DEFAULT '[]'::jsonb,
  p_tz text DEFAULT 'Europe/Paris', p_etape text DEFAULT 'verifications', p_etat text DEFAULT 'entretien_a_planifier')
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, ARRAY[]::text[], 'Candidat'); c uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, recue_le)
  VALUES (c, 'enseignant', v, p_genre::public.gender, 'Candidat Fixture', p_etape, p_etat, 'en_cours', 'invitation',
          pg_catalog.clock_timestamp() - interval '1 hour');
  INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
  VALUES (c, 'fixture', pg_catalog.jsonb_build_object(
            'languesExplication', pg_catalog.to_jsonb(p_langs), 'publics', pg_catalog.to_jsonb(p_publics),
            'debutPossible', 'immediat', 'classesSouhaitees', '2', 'fuseauIana', p_tz,
            'disponibilitesDeclarees', p_disp), 'candidat', pg_catalog.clock_timestamp());
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Les memes heures (p_debut a p_fin) les jours p_jours.
CREATE FUNCTION pg_temp.disp(p_jours integer[], p_debut text, p_fin text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j, 'debut', p_debut, 'fin', p_fin) ORDER BY j)
    FROM pg_catalog.unnest(p_jours) j $$;

-- La famille d'une fillette de 6 a 9 ans (photo), connectee comme son tuteur. Rend l'eleve.
CREATE FUNCTION pg_temp.famille(p_genre text DEFAULT 'female', p_photo boolean DEFAULT true) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); e uuid; g uuid := pg_temp.mk_tuteur(f);
BEGIN
  e := pg_temp.mk_eleve('Enfant', p_genre, 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, p_photo);
  IF p_photo THEN PERFORM pg_temp.photo(e); END IF;
  PERFORM pg_temp.etre_tuteur(g, f);
  RETURN e;
END $$;

-- Le decor : deux candidates francaises (6-9 ans) libres tous les jours de 8 h a 22 h ; une troisieme lundi, mercredi et
-- vendredi de 18 h a 19 h ; une quatrieme seulement de 22 h a minuit (la nuit des enfants) ; et des candidats qui ne comptent
-- pas pour une fillette (un homme, une candidate des adultes seulement). Rend les deux premieres.
CREATE FUNCTION pg_temp.decor() RETURNS uuid[] LANGUAGE plpgsql AS $$
DECLARE t1 uuid; t2 uuid;
BEGIN
  t1 := pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  t2 := pg_temp.cand('female', ARRAY['francais', 'english'], ARRAY['6_9', '10_13'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,3,5], '18:00', '19:00'));
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '22:00', '24:00'));
  PERFORM pg_temp.cand('male', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '06:00', '22:00'));
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['adultes'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '06:00', '22:00'));
  RETURN ARRAY[t1, t2];
END $$;

-- Jours (tries) et heure d'une carte interne (source_creneaux, Paris) ou publique (creneaux chez la famille).
CREATE FUNCTION pg_temp.jours_de(p_cren jsonb) RETURNS integer[] LANGUAGE sql AS $$
  SELECT ARRAY(SELECT (z ->> 'jour')::integer FROM pg_catalog.jsonb_array_elements(p_cren) z ORDER BY 1) $$;
CREATE FUNCTION pg_temp.une_heure(p_cren jsonb) RETURNS integer LANGUAGE sql AS $$
  SELECT CASE WHEN pg_catalog.count(DISTINCT (z ->> 'heure')::integer) = 1 THEN pg_catalog.min((z ->> 'heure')::integer) END
    FROM pg_catalog.jsonb_array_elements(p_cren) z $$;
-- La position (1, 2, ...) dans une liste de cartes de la carte a ces jours et cette heure (0 si absente).
CREATE FUNCTION pg_temp.pos(p_cartes jsonb, p_jours integer[], p_h integer) RETURNS integer LANGUAGE sql AS $$
  SELECT coalesce((SELECT e.o::integer FROM pg_catalog.jsonb_array_elements(p_cartes) WITH ORDINALITY e(c, o)
                    WHERE pg_temp.jours_de(coalesce(e.c -> 'source_creneaux', e.c -> 'creneaux')) = p_jours
                      AND pg_temp.une_heure(coalesce(e.c -> 'source_creneaux', e.c -> 'creneaux')) = p_h
                    ORDER BY e.o LIMIT 1), 0) $$;
CREATE FUNCTION pg_temp.a(p_cartes jsonb, p_i integer) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.jours_de(coalesce(p_cartes -> (p_i - 1) -> 'source_creneaux', p_cartes -> (p_i - 1) -> 'creneaux'))::text || '@'
         || pg_temp.une_heure(coalesce(p_cartes -> (p_i - 1) -> 'source_creneaux', p_cartes -> (p_i - 1) -> 'creneaux')) $$;
-- L'interne complete (ce que lit la projection et le choix), sans garde : lu en superutilisateur.
CREATE FUNCTION pg_temp.interne(p_eleve uuid, p_voeu jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE sql AS $$
  SELECT private.vitrine_completer(private.vitrine_cartes(p_eleve, NULL, p_voeu), p_eleve, NULL, p_voeu) -> 'cartes' $$;
-- Le genre, comme la famille (role authenticated, JWT deja pose).
CREATE FUNCTION pg_temp.genre(p_eleve uuid, p_genre text, p_cle uuid DEFAULT gen_random_uuid()) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.renseigner_genre_eleve(p_eleve, p_genre, p_cle);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;

-- ===== 0. L'installation : reglages, validation, droits
DO $cas$ DECLARE v_code text; BEGIN
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'vitrine.source_cellules') = 'true'::jsonb,
    'vitrine.source_cellules allume par 20261210205200');
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'vitrine.cellules_min_enseignants') = '1'::jsonb,
    'vitrine.cellules_min_enseignants = 1');
  v_code := pg_temp.erreur_de('SELECT pg_temp.regler(''vitrine.cellules_min_enseignants'', ''0''::jsonb)');
  PERFORM pg_temp.verifier(v_code = '22023', 'un seuil de 0 enseignant est refuse : ' || v_code);
  v_code := pg_temp.erreur_de('SELECT pg_temp.regler(''vitrine.source_cellules'', ''"oui"''::jsonb)');
  PERFORM pg_temp.verifier(v_code = '22023', 'source_cellules non booleen refuse : ' || v_code);
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'public.renseigner_genre_eleve(uuid,text,uuid)', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.renseigner_genre_eleve(uuid,text,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.vitrine_cellules(uuid,text,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.vitrine_completer(jsonb,uuid,text,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'private.vitrine_cellules(uuid,text,jsonb)', 'EXECUTE'), 'droits');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('0-installation', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A. Eteint : rien ne change (meme projection que l'ancien corps de vitrine_pour, meme choix)
DO $cas$ DECLARE adm uuid; e uuid; r_off jsonb; r_ref jsonb; r_on jsonb; k text; c uuid; t uuid; i integer; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.decor();
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  c := pg_temp.mk_classe('Ouverte', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2, 4, 6], ARRAY[19, 19, 19], 'Europe/Paris', 5, t);
  PERFORM pg_temp.remplir(c, 1, 'female');
  e := pg_temp.famille();
  PERFORM pg_temp.regler('vitrine.source_cellules', 'false'::jsonb);
  r_off := pg_temp.vitrine(e, NULL, NULL, 24);
  -- L'ancien corps de private.vitrine_pour : vitrine_projeter(vitrine_cartes(...)).
  r_ref := private.vitrine_projeter(private.vitrine_cartes(e, NULL, NULL), NULL, 24);
  PERFORM pg_temp.verifier(r_off = r_ref, 'eteint : la vitrine est celle d''avant : ' || r_off::text || ' / ' || r_ref::text);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r_off -> 'cartes') = 2, 'eteint : deux cartes (classe, creneau) : ' || r_off::text);
  PERFORM pg_temp.verifier(pg_temp.interne(e) = private.vitrine_cartes(e, NULL, NULL) -> 'cartes', 'eteint : l''interne n''est pas complete');
  -- Allume : les deux cartes d'avant restent en tete, identiques ; les cellules suivent.
  PERFORM pg_temp.regler('vitrine.source_cellules', 'true'::jsonb);
  r_on := pg_temp.vitrine(e, NULL, NULL, 24);
  FOR i IN 0 .. 1 LOOP
    PERFORM pg_temp.verifier(r_on -> 'cartes' -> i = r_off -> 'cartes' -> i, 'allume : la carte ' || i || ' d''avant reste en tete');
  END LOOP;
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r_on -> 'cartes') = 24 AND r_on -> 'cartes' -> 2 ->> 'etat' = 'place',
    'allume : des cellules suivent : ' || (r_on -> 'cartes' -> 2)::text);
  -- Eteint, le jeton d'une cellule ne se choisit pas : carte_perimee.
  k := r_on -> 'cartes' -> 2 ->> 'carte';
  PERFORM pg_temp.regler('vitrine.source_cellules', 'false'::jsonb);
  PERFORM pg_temp.verifier(pg_temp.choisir(e, k) ->> 'code' = 'carte_perimee', 'eteint : une cellule ne se choisit pas');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.eleve_id = e), 'eteint : aucune demande');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A-eteint-identique', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. Allume : les cellules, leurs nombres, la nuit, le seuil
DO $cas$ DECLARE e uuid; cel jsonb; r jsonb; n integer; BEGIN
  PERFORM pg_temp.decor();
  e := pg_temp.famille();
  cel := private.vitrine_cellules(e, NULL, NULL);
  -- 35 triplets x 14 heures (8 h a 21 h) : ni 22 h ni 23 h (nuit des enfants, malgre la quatrieme candidate), ni 7 h (personne).
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(cel) = 490, '490 cellules attendues : ' || pg_catalog.jsonb_array_length(cel));
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(DISTINCT pg_temp.jours_de(c -> 'source_creneaux')) FROM pg_catalog.jsonb_array_elements(cel) c) = 35,
    'les 35 triplets');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(cel) c
                                        WHERE pg_temp.une_heure(c -> 'source_creneaux') NOT BETWEEN 8 AND 21), 'aucune heure hors 8 h - 21 h');
  PERFORM pg_temp.verifier(pg_temp.pos(cel, ARRAY[1, 3, 5], 7) = 0 AND pg_temp.pos(cel, ARRAY[1, 3, 5], 22) = 0,
    'cellule sans enseignant (7 h) ou de nuit (22 h) absente');
  -- Sans voeu : le plus d'enseignants d'abord (lundi-mercredi-vendredi 18 h : 3), puis l'ordre des jours et l'heure.
  PERFORM pg_temp.verifier(pg_temp.a(cel, 1) = '{1,3,5}@18' AND (cel -> 0 ->> 'nb_enseignants')::integer = 3,
    'sans voeu, la premiere cellule est {1,3,5}@18 avec 3 enseignants : ' || pg_temp.a(cel, 1) || ' ' || (cel -> 0)::text);
  PERFORM pg_temp.verifier(pg_temp.a(cel, 2) = '{1,2,3}@8' AND (cel -> 1 ->> 'nb_enseignants')::integer = 2, 'puis {1,2,3}@8 : ' || pg_temp.a(cel, 2));
  PERFORM pg_temp.verifier(cel -> 0 ->> 'sorte' = 'cellule' AND cel -> 0 ->> 'etat' = 'place'
    AND pg_catalog.jsonb_array_length(cel -> 0 -> 'source_creneaux') = 3
    AND (cel -> 0 -> 'source_creneaux' -> 0 ->> 'duree')::integer = 60 AND cel -> 0 -> 'source_creneaux' -> 0 ->> 'fuseau' = 'Europe/Paris'
    AND (cel -> 0 ->> 'nb_langues')::integer = 2 AND cel -> 0 -> 'langues' = '["english", "francais"]'::jsonb
    AND cel -> 0 ->> 'langue' = 'francais' AND cel -> 0 ->> 'jeton' ~ '^[0-9a-f]{32}$', 'forme de la cellule : ' || (cel -> 0)::text);
  -- Le jeton est stable (deux appels) et celui des autres cartes : md5(type|langue|signature).
  PERFORM pg_temp.verifier(private.vitrine_cellules(e, NULL, NULL) = cel, 'deux appels, memes cellules');
  PERFORM pg_temp.verifier(cel -> 0 ->> 'jeton' = pg_catalog.md5('enfant|francais|' || private.moteur_signature(
    private.moteur_plat(private.moteur_lundis(), ARRAY[1, 3, 5], ARRAY[18, 18, 18], ARRAY['Europe/Paris', 'Europe/Paris', 'Europe/Paris']))),
    'jeton = md5(type|langue|signature)');
  -- La vitrine publique : premiere carte {1,3,5}@18, etat place, 3 enseignants, aucun enseignant nomme ; page de 12.
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(pg_temp.a(r -> 'cartes', 1) = '{1,3,5}@18' AND r -> 'cartes' -> 0 ->> 'etat' = 'place'
    AND (r -> 'cartes' -> 0 ->> 'nb_enseignants')::integer = 3 AND r -> 'cartes' -> 0 -> 'enseignant' = 'null'::jsonb
    AND pg_catalog.jsonb_array_length(r -> 'cartes') = 12 AND (r -> 'page' ->> 'fin')::boolean = false,
    'vitrine publique : ' || (r -> 'cartes' -> 0)::text);
  PERFORM pg_temp.verifier(r::text !~* 'candidat|recrut|Fixture|cellule', 'aucun mot interne ni nom : ' || r::text);
  -- Le seuil : au moins 3 enseignants, une seule cellule.
  PERFORM pg_temp.regler('vitrine.cellules_min_enseignants', '3'::jsonb);
  cel := private.vitrine_cellules(e, NULL, NULL);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(cel) = 1 AND pg_temp.a(cel, 1) = '{1,3,5}@18', 'seuil 3 : une cellule : ' || cel::text);
  -- Un garcon : seul le candidat homme compte (16 heures de 6 h a 21 h ; 35 x 16 = 560 cellules a 1 enseignant).
  PERFORM pg_temp.regler('vitrine.cellules_min_enseignants', '1'::jsonb);
  e := pg_temp.famille('male');
  cel := private.vitrine_cellules(e, NULL, NULL);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(cel) = 560 AND (cel -> 0 ->> 'nb_enseignants')::integer = 1,
    'garcon : 560 cellules a 1 enseignant : ' || pg_catalog.jsonb_array_length(cel));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-cellules-nombres', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. Le classement avec un voeu
DO $cas$ DECLARE e uuid; cel jsonb; r jsonb; BEGIN
  PERFORM pg_temp.decor();
  e := pg_temp.famille();
  cel := private.vitrine_cellules(e, NULL, '{"creneaux":[{"jour":2,"heure":10},{"jour":4,"heure":10},{"jour":6,"heure":10}]}'::jsonb);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(cel) = 490, 'le voeu range, il ne filtre pas');
  PERFORM pg_temp.verifier(pg_temp.a(cel, 1) = '{2,4,6}@10' AND pg_temp.a(cel, 2) = '{2,4,6}@9' AND pg_temp.a(cel, 3) = '{2,4,6}@11'
    AND pg_temp.a(cel, 14) = '{2,4,6}@21',
    'triplet identique, heure identique puis la plus proche : ' || pg_temp.a(cel, 1) || ' ' || pg_temp.a(cel, 2) || ' ' || pg_temp.a(cel, 3) || ' ' || pg_temp.a(cel, 14));
  PERFORM pg_temp.verifier(pg_temp.a(cel, 15) = '{1,2,4}@10', 'puis deux jours communs, a l''heure du voeu : ' || pg_temp.a(cel, 15));
  PERFORM pg_temp.verifier((cel -> 0 ->> 'conseillee')::boolean AND cel -> 0 ->> 'bande' = 'conseille'
    AND NOT (cel -> 1 ->> 'conseillee')::boolean AND cel -> 0 -> 'crit' -> 0 ->> 'code' = 'HORAIRE_IDENTIQUE', 'la cellule du voeu est conseillee');
  -- Avec un nombre d'enseignants different a egalite de pertinence, le plus grand d'abord : {1,3,5}@18 avant {1,3,5}@17.
  cel := private.vitrine_cellules(e, NULL, '{"creneaux":[{"jour":1,"heure":17},{"jour":3,"heure":19},{"jour":5,"heure":18}]}'::jsonb);
  PERFORM pg_temp.verifier(pg_temp.a(cel, 1) = '{1,3,5}@17' OR pg_temp.a(cel, 1) = '{1,3,5}@18', 'triplet identique d''abord : ' || pg_temp.a(cel, 1));
  PERFORM pg_temp.verifier(pg_temp.a(cel, 1) = '{1,3,5}@18' AND pg_temp.a(cel, 2) = '{1,3,5}@17' AND pg_temp.a(cel, 3) = '{1,3,5}@19',
    'meme ecart : le nombre d''enseignants departage : ' || pg_temp.a(cel, 1) || ' ' || pg_temp.a(cel, 2) || ' ' || pg_temp.a(cel, 3));
  -- Une heure sans place (22 h, la nuit des enfants) : les places reelles les plus proches, jamais rien.
  r := pg_temp.vitrine(e, '{"creneaux":[{"jour":2,"heure":22},{"jour":4,"heure":22},{"jour":6,"heure":22}]}'::jsonb);
  PERFORM pg_temp.verifier(pg_temp.a(r -> 'cartes', 1) = '{2,4,6}@21' AND pg_temp.a(r -> 'cartes', 2) = '{2,4,6}@20',
    'heure sans place : les plus proches : ' || pg_temp.a(r -> 'cartes', 1) || ' ' || pg_temp.a(r -> 'cartes', 2));
  -- La raison permise « HORAIRE_IDENTIQUE » est montree sur la carte du voeu (liste blanche existante).
  r := pg_temp.vitrine(e, '{"creneaux":[{"jour":2,"heure":10},{"jour":4,"heure":10},{"jour":6,"heure":10}]}'::jsonb);
  PERFORM pg_temp.verifier((r -> 'cartes' -> 0 ->> 'conseillee')::boolean
    AND r -> 'cartes' -> 0 -> 'raisons' @> '[{"code":"HORAIRE_IDENTIQUE","sens":"plus"}]'::jsonb, 'raison de la carte du voeu : ' || (r -> 'cartes' -> 0)::text);
  -- La demande vivante du dossier sert de voeu quand la vitrine n'en donne pas.
  PERFORM pg_temp.mk_demande(e, ARRAY[2, 4, 6], ARRAY[10, 10, 10], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  cel := private.vitrine_cellules(e, NULL, NULL);
  PERFORM pg_temp.verifier(pg_temp.a(cel, 1) = '{2,4,6}@10', 'la demande du dossier range les cellules : ' || pg_temp.a(cel, 1));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-classement-voeu', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. Sans doublon : la classe ouverte et le creneau publie restent en tete, une seule carte par horaire
DO $cas$ DECLARE adm uuid; e uuid; t uuid; c uuid; o uuid; cartes jsonb; r jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.decor();
  o := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  c := pg_temp.mk_classe('Ouverte', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2, 4, 6], ARRAY[19, 19, 19], 'Europe/Paris', 5, t);
  PERFORM pg_temp.remplir(c, 1, 'female');
  e := pg_temp.famille();
  cartes := pg_temp.interne(e);
  PERFORM pg_temp.verifier(cartes -> 0 ->> 'sorte' = 'classe' AND cartes -> 1 ->> 'sorte' = 'creneau', 'classe puis creneau en tete : '
    || (cartes -> 0 ->> 'sorte') || ' ' || (cartes -> 1 ->> 'sorte'));
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_catalog.jsonb_array_elements(cartes) x
                             WHERE pg_temp.jours_de(x -> 'source_creneaux') = ARRAY[1, 3, 5] AND pg_temp.une_heure(x -> 'source_creneaux') = 18) = 1,
    '{1,3,5}@18 : une seule carte (le creneau publie)');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_catalog.jsonb_array_elements(cartes) x
                             WHERE pg_temp.jours_de(x -> 'source_creneaux') = ARRAY[2, 4, 6] AND pg_temp.une_heure(x -> 'source_creneaux') = 19) = 1,
    '{2,4,6}@19 : une seule carte (la classe)');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM pg_catalog.jsonb_array_elements(cartes) x WHERE x ->> 'sorte' = 'cellule') = 488
    AND pg_catalog.jsonb_array_length(cartes) = 490, '488 cellules + 2 cartes : ' || pg_catalog.jsonb_array_length(cartes));
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(DISTINCT x ->> 'jeton') FROM pg_catalog.jsonb_array_elements(cartes) x) = 490, 'jetons uniques');
  PERFORM pg_temp.verifier((cartes -> 2 ->> 'rang')::integer > (cartes -> 1 ->> 'rang')::integer, 'les cellules sont rangees apres');
  -- Publiquement : la classe et le creneau d'abord, puis les cellules.
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(pg_temp.a(r -> 'cartes', 1) = '{2,4,6}@19' AND pg_temp.a(r -> 'cartes', 2) = '{1,3,5}@18'
    AND (r -> 'cartes' -> 1 ->> 'nb_enseignants')::integer = 3 AND pg_temp.pos(r -> 'cartes', ARRAY[1, 3, 5], 18) = 2,
    'publique : ' || pg_temp.a(r -> 'cartes', 1) || ' ' || pg_temp.a(r -> 'cartes', 2));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-sans-doublon', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. Choisir une cellule
DO $cas$ DECLARE e uuid; r jsonb; r2 jsonb; k text; cle uuid := gen_random_uuid(); d public.demandes_horaires_famille; j jsonb; BEGIN
  PERFORM pg_temp.decor();
  e := pg_temp.famille();
  r := pg_temp.vitrine(e, '{"creneaux":[{"jour":2,"heure":10},{"jour":4,"heure":10},{"jour":6,"heure":10}]}'::jsonb);
  k := r -> 'cartes' -> 0 ->> 'carte';
  r := pg_temp.choisir(e, k, cle, '{"creneaux":[{"jour":2,"heure":10},{"jour":4,"heure":10},{"jour":6,"heure":10}]}'::jsonb);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'demande_envoyee' AND r -> 'donnees' ->> 'etat' = 'place', 'choix : ' || r::text);
  SELECT x.* INTO d FROM public.demandes_horaires_famille x WHERE x.eleve_id = e;
  PERFORM pg_temp.verifier(d.source = 'personnalisee' AND d.jours = ARRAY[2, 4, 6]::smallint[] AND d.heures_locales = ARRAY[10, 10, 10]::smallint[]
    AND d.fuseau_iana = 'Europe/Paris' AND d.offre_id IS NULL AND d.groupe_souhaite_id IS NULL AND d.etat = 'envoyee'
    AND d.langue_code = 'francais' AND d.type_public = 'enfant', 'la demande porte les jours et l''heure de la cellule : ' || pg_catalog.to_jsonb(d)::text);
  SELECT x.details INTO j FROM private.ge_journal x WHERE x.cible_id = e AND x.geste = 'choisir_carte_vitrine' AND x.issue = 'fait';
  PERFORM pg_temp.verifier(j ->> 'sorte_carte' = 'cellule' AND j ->> 'carte' = k AND j ->> 'etat_carte' = 'place', 'journal : ' || j::text);
  -- La meme cle : la meme reponse, rejouee ; une autre cle, la meme cellule : deja fait, aucune seconde demande.
  r2 := pg_temp.choisir(e, k, cle, '{"creneaux":[{"jour":2,"heure":10},{"jour":4,"heure":10},{"jour":6,"heure":10}]}'::jsonb);
  PERFORM pg_temp.verifier((r2 ->> 'rejoue')::boolean AND r2 -> 'donnees' = r -> 'donnees', 'rejoue : ' || r2::text);
  r2 := pg_temp.choisir(e, k);
  PERFORM pg_temp.verifier((r2 ->> 'ok')::boolean AND r2 ->> 'code' = 'deja_fait', 'meme cellule, autre cle : deja_fait : ' || r2::text);
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM public.demandes_horaires_famille x WHERE x.eleve_id = e) = 1, 'une seule demande');
  -- Une autre cellule (la deuxieme : la demande du dossier range desormais {2,4,6}@10 en tete) remplace la demande en attente.
  k := pg_temp.vitrine(e) -> 'cartes' -> 1 ->> 'carte';
  r2 := pg_temp.choisir(e, k);
  PERFORM pg_temp.verifier((r2 ->> 'ok')::boolean AND r2 ->> 'code' = 'demande_envoyee', 'autre cellule : ' || r2::text);
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM public.demandes_horaires_famille x WHERE x.eleve_id = e AND x.etat = 'envoyee') = 1,
    'une seule demande vivante');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-choisir-cellule', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F. Cellule perimee, prealables
DO $cas$ DECLARE e uuid; e2 uuid; t uuid[]; k text; r jsonb; BEGIN
  t := pg_temp.decor();
  e := pg_temp.famille();
  PERFORM pg_temp.regler('vitrine.cellules_min_enseignants', '2'::jsonb);
  k := pg_temp.vitrine(e, '{"creneaux":[{"jour":2,"heure":10},{"jour":4,"heure":10},{"jour":6,"heure":10}]}'::jsonb) -> 'cartes' -> 0 ->> 'carte';
  -- Une des deux candidates se met en pause : la cellule n'a plus qu'un enseignant, sous le seuil.
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.candidatures SET en_pause = true WHERE profile_id = t[1];
  PERFORM set_config('session_replication_role', 'origin', true);
  r := pg_temp.choisir(e, k);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'carte_perimee', 'cellule sous le seuil : carte_perimee : ' || r::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.eleve_id = e), 'aucune demande');
  -- Un jeton invente : carte_perimee.
  PERFORM pg_temp.verifier(pg_temp.choisir(e, pg_catalog.md5('enfant|francais|faux')) ->> 'code' = 'carte_perimee', 'jeton invente');
  -- Un enfant sans photo voit les cellules, mais le choix demande la photo d'abord (prealables inchanges).
  PERFORM pg_temp.regler('vitrine.cellules_min_enseignants', '1'::jsonb);
  e2 := pg_temp.famille('female', false);
  r := pg_temp.vitrine(e2);
  PERFORM pg_temp.verifier(pg_temp.a_prerequis(r, 'PHOTO_ENFANT_MANQUANTE') AND pg_catalog.jsonb_array_length(r -> 'cartes') > 0, 'sans photo : cartes et prealable');
  r := pg_temp.choisir(e2, r -> 'cartes' -> 0 ->> 'carte');
  PERFORM pg_temp.verifier(r ->> 'code' = 'photo_manquante', 'sans photo : photo_manquante : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('F-perimee-prealables', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== G. renseigner_genre_eleve
DO $cas$ DECLARE f uuid; g uuid; e uuid; f2 uuid; g2 uuid; a uuid; cle uuid := gen_random_uuid(); r jsonb; v_code text; BEGIN
  PERFORM pg_temp.decor();
  f := pg_temp.mk_foyer(); g := pg_temp.mk_tuteur(f);
  e := pg_temp.mk_eleve('Sans genre', NULL, 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, true);
  PERFORM pg_temp.photo(e);
  f2 := pg_temp.mk_foyer(); g2 := pg_temp.mk_tuteur(f2);
  -- Sans genre : aucune cellule (jamais un nombre faux).
  PERFORM pg_temp.verifier(private.vitrine_cellules(e, NULL, NULL) = '[]'::jsonb, 'sans genre : aucune cellule');
  -- Un etranger (tuteur d'un autre foyer) : 42501.
  PERFORM pg_temp.etre_tuteur(g2, f2);
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT pg_temp.genre(%L, %L)', e, 'female'));
  PERFORM pg_temp.verifier(v_code = '42501', 'etranger refuse : ' || v_code);
  -- Le tuteur du foyer : une fois.
  PERFORM pg_temp.etre_tuteur(g, f);
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT pg_temp.genre(%L, %L)', e, 'autre'));
  PERFORM pg_temp.verifier(v_code = '22023', 'genre invalide : ' || v_code);
  r := pg_temp.genre(e, 'female', cle);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'genre_renseigne', 'le tuteur renseigne : ' || r::text);
  PERFORM pg_temp.verifier((SELECT p.gender::text FROM public.profiles p WHERE p.id = e) = 'female', 'genre pose');
  PERFORM pg_temp.verifier((pg_temp.genre(e, 'female', cle) ->> 'rejoue')::boolean, 'meme cle : rejoue');
  r := pg_temp.genre(e, 'male');
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'genre_deja_renseigne', 'deja pose : refuse : ' || r::text);
  PERFORM pg_temp.verifier((SELECT p.gender::text FROM public.profiles p WHERE p.id = e) = 'female', 'le genre n''a pas change');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM private.ge_journal j WHERE j.cible_id = e AND j.geste = 'renseigner_genre_eleve') = 2,
    'journal : fait puis refuse');
  -- Avec son genre, l'eleve voit des cellules.
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(private.vitrine_cellules(e, NULL, NULL)) = 490, 'avec genre : 490 cellules');
  -- Un adulte sans genre, pour lui-meme.
  a := pg_temp.mk_eleve('Adulte', NULL, 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente', NULL, false);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.student_profiles SET titulaire_profile_id = a WHERE profile_id = a;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.etre_adulte(a);
  r := pg_temp.genre(a, 'male');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT p.gender::text FROM public.profiles p WHERE p.id = a) = 'male', 'l''adulte pour lui-meme : ' || r::text);
  -- L'adulte ne renseigne pas le genre d'un autre.
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT pg_temp.genre(%L, %L)', pg_temp.mk_eleve('Autre', NULL, 'minor', 'enfant_6_9', 'francais', 'lecture_lente'), 'female'));
  PERFORM pg_temp.verifier(v_code = '42501', 'l''adulte pour un autre : ' || v_code);
  -- anon : refuse.
  v_code := pg_temp.erreur_de(pg_catalog.format('SET LOCAL ROLE anon; SELECT public.renseigner_genre_eleve(%L, %L, gen_random_uuid())', e, 'female'));
  RESET ROLE;
  PERFORM pg_temp.verifier(v_code = '42501', 'anon : ' || v_code);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN RESET ROLE; INSERT INTO pg_temp.resultats VALUES ('G-genre', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== H. Adultes : 90 minutes, nuit des adultes (minuit a 4 h)
DO $cas$ DECLARE a uuid; cel jsonb; BEGIN
  -- Une candidate des adultes lundi, mercredi, vendredi de 21 h a minuit : 21 h et 22 h (deux heures couvertes), pas 23 h
  -- (la seconde heure, minuit, n'est pas declaree).
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['adultes'], pg_temp.disp(ARRAY[1, 3, 5], '21:00', '24:00'));
  a := pg_temp.adulte('female');
  PERFORM pg_temp.etre_adulte(a);
  cel := private.vitrine_cellules(a, NULL, NULL);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(cel) = 2 AND pg_temp.pos(cel, ARRAY[1, 3, 5], 21) > 0 AND pg_temp.pos(cel, ARRAY[1, 3, 5], 22) > 0,
    'adultes : {1,3,5}@21 et @22 : ' || cel::text);
  PERFORM pg_temp.verifier((cel -> 0 -> 'source_creneaux' -> 0 ->> 'duree')::integer = 90 AND cel -> 0 ->> 'type_public' = 'adulte', '90 minutes');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(pg_temp.vitrine(a) -> 'cartes') = 2, 'vitrine de l''adulte : 2 cartes');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('H-adultes', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== K. La mesure : 400 candidats aux heures declarees realistes, 8 recrutes, 12 creneaux publies
DO $cas$ DECLARE adm uuid; e uuid; i integer; r jsonb; t0 timestamptz; ms numeric[] := '{}'; ms_off numeric[] := '{}'; v_p text; n integer; BEGIN
  adm := pg_temp.admin();
  FOR i IN 0 .. 11 LOOP
    PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais',
      CASE i % 3 WHEN 0 THEN ARRAY[1, 3, 5] WHEN 1 THEN ARRAY[2, 4, 6] ELSE ARRAY[3, 6, 7] END, 16 + i % 5);
  END LOOP;
  -- Chaque candidat : quatre a six plages de deux a quatre heures, le soir en semaine et le jour le week-end, dans quatre fuseaux.
  FOR i IN 1 .. 400 LOOP
    PERFORM pg_temp.cand((ARRAY['male', 'female'])[1 + i % 2],
      CASE i % 5 WHEN 0 THEN ARRAY['francais'] WHEN 1 THEN ARRAY['english'] WHEN 2 THEN ARRAY['francais', 'english'] WHEN 3 THEN ARRAY['ar', 'francais'] ELSE ARRAY['poular'] END,
      CASE i % 4 WHEN 0 THEN ARRAY['6_9', '10_13'] WHEN 1 THEN ARRAY['10_13', '14_17'] WHEN 2 THEN ARRAY['6_9'] ELSE ARRAY['adultes', '6_9'] END,
      pg_catalog.jsonb_build_array(
        pg_catalog.jsonb_build_object('jour', 1 + i % 5, 'debut', lpad((16 + i % 4)::text, 2, '0') || ':00', 'fin', lpad((19 + i % 4)::text, 2, '0') || ':00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 2) % 5, 'debut', lpad((17 + i % 3)::text, 2, '0') || ':00', 'fin', lpad((20 + i % 3)::text, 2, '0') || ':00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 4) % 5, 'debut', lpad((16 + i % 4)::text, 2, '0') || ':00', 'fin', lpad((19 + i % 4)::text, 2, '0') || ':00'),
        pg_catalog.jsonb_build_object('jour', 6, 'debut', lpad((8 + i % 6)::text, 2, '0') || ':00', 'fin', lpad((12 + i % 6)::text, 2, '0') || ':00'),
        pg_catalog.jsonb_build_object('jour', 7, 'debut', lpad((9 + i % 5)::text, 2, '0') || ':00', 'fin', lpad((13 + i % 5)::text, 2, '0') || ':00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 1) % 5, 'debut', '18:00', 'fin', '21:00')),
      (ARRAY['Europe/Paris', 'Africa/Dakar', 'Europe/London', 'Africa/Casablanca'])[1 + i % 4]);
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
  n := pg_catalog.jsonb_array_length(pg_temp.interne(e));
  PERFORM pg_temp.regler('vitrine.source_cellules', 'false'::jsonb);
  FOR i IN 1 .. 3 LOOP
    t0 := clock_timestamp();
    PERFORM pg_temp.vitrine(e, NULL, NULL, 24);
    ms_off := ms_off || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  v_p := 'cartes internes ' || n || ', page ' || pg_catalog.jsonb_array_length(r -> 'cartes') || ', 1re carte nb_enseignants '
         || coalesce(r -> 'cartes' -> 0 ->> 'nb_enseignants', '-') || ' ; allume ms (5, tri) : '
         || (SELECT pg_catalog.string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM pg_catalog.unnest(ms) x)
         || ' ; eteint ms (3, tri) : ' || (SELECT pg_catalog.string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM pg_catalog.unnest(ms_off) x);
  RAISE NOTICE 'MESURE VT-STOCK : %', v_p;
  PERFORM pg_temp.verifier(n > 12, 'des cellules s''ajoutent aux creneaux : ' || v_p);
  PERFORM pg_temp.verifier((SELECT max(x) FROM pg_catalog.unnest(ms) x) < 2000, 'la vitrine allumee depasse 2 s : ' || v_p);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('K-mesure', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'vt_stock : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_vt_stock : un cas est rouge'; END IF;
END $fin$;
