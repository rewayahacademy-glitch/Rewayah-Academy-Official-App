-- VT-DEMANDE-RANG : scenarios de la migration 20261210209100 (a pertinence egale, une place qui porte des demandes vivantes
-- passe devant ; sa carte dit "Ce creneau ouvre plus vite", jamais un nombre de familles).
-- Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une sous-transaction annulee.
--  0. installation : reglage vitrine.poids_demandes seme a 1 et valide (0 a 100, un nombre) ; fonctions privees ;
--     la cle publique ouvre_plus_vite est un booleen.
--  A. deux creneaux publies de meme pertinence : sans demande, l'ordre du moteur ; une demande vivante d'une autre famille
--     sur le second le fait passer devant et lui donne le badge, jamais un nombre dans la reponse publique.
--  B. ce qui ne compte pas : la demande de l'eleve lui-meme, d'un garcon, d'une autre tranche, d'un adulte.
--  C. le voeu de la famille d'abord : le creneau voulu reste devant le creneau qui porte des demandes.
--  D. les vraies classes d'abord : la place d'une classe ouverte ne bouge pas, et une classe ne porte jamais le badge.
--  E. le poids : 0 eteint tout (ordre d'avant, aucun badge) ; 2 range 2 demandes avant 1 ; 1 les met a egalite.
--  F. les cellules (VT-STOCK) : apres le voeu, la cellule qui porte des demandes passe devant, avec le badge ; poids 0 :
--     ordre de VT-STOCK, aucun badge.
--  G. la vitrine de la direction (profil) porte le meme badge que celle de la famille.
--  H. un creneau publie a 21:30 (HORAIRES-MINUTES) : la demande prise sur sa carte porte sa minute (CY-S2) ; tant qu'une
--     classe ne porte pas de minute, il ne peut pas ouvrir : ni badge, ni passage devant ; la cellule de 21:00 non plus.
--  K. la mesure : vitrine_pour_eleve avec 400 candidats, 12 creneaux publies et 30 demandes vivantes.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans 20261210209100.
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

-- Une demande vivante d'une autre famille (une fillette de 6 a 9 ans par defaut), a Paris.
CREATE FUNCTION pg_temp.autre(p_jours integer[], p_heure integer, p_genre text DEFAULT 'female',
  p_cohorte text DEFAULT 'enfant_6_9', p_type text DEFAULT 'minor', p_public text DEFAULT 'enfant') RETURNS uuid LANGUAGE sql AS $$
  SELECT pg_temp.mk_demande(pg_temp.mk_eleve('Autre', p_genre, p_type, p_cohorte, 'francais', 'lecture_lente'),
                            p_jours, ARRAY(SELECT p_heure FROM pg_catalog.unnest(p_jours)), 'Europe/Paris', p_public, 'francais',
                            'lecture_lente') $$;

-- Le reglage du poids (superutilisateur : le declencheur de validation s'applique).
CREATE FUNCTION pg_temp.poids(p_n integer) RETURNS void LANGUAGE sql AS $$
  UPDATE public.app_config SET value = pg_catalog.to_jsonb(p_n) WHERE key = 'vitrine.poids_demandes' $$;

-- Les cartes internes d'un eleve (cartes puis cellules), comme le recalcul du choix.
CREATE FUNCTION pg_temp.internes(p_eleve uuid, p_voeu jsonb DEFAULT NULL) RETURNS jsonb LANGUAGE sql AS $$
  SELECT private.vitrine_completer(private.vitrine_cartes(p_eleve, NULL, p_voeu), p_eleve, NULL, p_voeu) -> 'cartes' $$;
-- La position (1, 2, ...) d'une carte dans une liste, par son jeton interne (cle jeton) ou public (cle carte).
CREATE FUNCTION pg_temp.pos(p_cartes jsonb, p_jeton text) RETURNS integer LANGUAGE sql AS $$
  SELECT e.o::integer FROM pg_catalog.jsonb_array_elements(p_cartes) WITH ORDINALITY e(c, o)
   WHERE coalesce(e.c ->> 'jeton', e.c ->> 'carte') = p_jeton $$;
-- La carte interne d'une offre.
CREATE FUNCTION pg_temp.de_offre(p_cartes jsonb, p_offre uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT c FROM pg_catalog.jsonb_array_elements(p_cartes) c WHERE c ->> 'offre' = p_offre::text $$;
-- La carte publique de jeton p_jeton.
CREATE FUNCTION pg_temp.publique(p_res jsonb, p_jeton text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT c FROM pg_catalog.jsonb_array_elements(p_res -> 'cartes') c WHERE c ->> 'carte' = p_jeton $$;
-- La cellule interne d'un creneau (jours, heure a Paris).
CREATE FUNCTION pg_temp.cellule(p_cartes jsonb, p_jours integer[], p_heure integer) RETURNS jsonb LANGUAGE sql AS $$
  SELECT c FROM pg_catalog.jsonb_array_elements(p_cartes) c
   WHERE c ->> 'sorte' = 'cellule' AND (c -> 'source_creneaux' -> 0 ->> 'heure')::integer = p_heure
     AND ARRAY(SELECT (z ->> 'jour')::integer FROM pg_catalog.jsonb_array_elements(c -> 'source_creneaux') z ORDER BY 1) = p_jours $$;
-- Le nombre de cartes qui disent "ouvre plus vite".
CREATE FUNCTION pg_temp.badges(p_cartes jsonb) RETURNS integer LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM pg_catalog.jsonb_array_elements(p_cartes) c WHERE (c ->> 'ouvre_plus_vite')::boolean $$;

-- ===== 0. L'installation
DO $cas$ DECLARE v_code text; e uuid; r jsonb; BEGIN
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'vitrine.poids_demandes') = '1'::jsonb, 'reglage seme a 1');
  FOREACH v_code IN ARRAY ARRAY['101', '-1', '1.5', '"2"', 'true', 'null'] LOOP
    PERFORM pg_temp.verifier(pg_temp.erreur_de(pg_catalog.format(
      'UPDATE public.app_config SET value = %L::jsonb WHERE key = ''vitrine.poids_demandes''', v_code)) = '22023',
      'valeur refusee : ' || v_code);
  END LOOP;
  PERFORM pg_temp.verifier(pg_temp.erreur_de('UPDATE public.app_config SET value = ''0''::jsonb WHERE key = ''vitrine.poids_demandes''') = 'aucune erreur'
    AND pg_temp.erreur_de('UPDATE public.app_config SET value = ''100''::jsonb WHERE key = ''vitrine.poids_demandes''') = 'aucune erreur',
    '0 et 100 acceptes');
  PERFORM pg_temp.verifier(
    NOT has_function_privilege('authenticated', 'private.vitrine_cartes(uuid,text,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.vitrine_cellules(uuid,text,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.vitrine_projeter(jsonb,text,integer)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'private.vitrine_cartes(uuid,text,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'private.vitrine_projeter(jsonb,text,integer)', 'EXECUTE'), 'fonctions privees');
  -- La cle publique : un booleen, sur chaque carte.
  PERFORM pg_temp.mk_offre(pg_temp.admin(), 'enfant', 'francais', ARRAY[1, 3, 5], 17);
  e := pg_temp.famille();
  r := pg_temp.vitrine(e, NULL, NULL, 24);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'cartes') > 0
    AND (SELECT bool_and(pg_catalog.jsonb_typeof(c -> 'ouvre_plus_vite') = 'boolean') FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c),
    'ouvre_plus_vite booleen sur chaque carte : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('0-installation', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A. Deux creneaux de meme pertinence
DO $cas$ DECLARE adm uuid; oa uuid; ob uuid; e uuid; k jsonb; ka jsonb; kb jsonb; r jsonb; v_ch text[]; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00'));
  oa := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 17);
  ob := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2, 4, 6], 18);
  e := pg_temp.famille();
  k := pg_temp.internes(e);
  ka := pg_temp.de_offre(k, oa); kb := pg_temp.de_offre(k, ob);
  PERFORM pg_temp.verifier(ka IS NOT NULL AND kb IS NOT NULL AND ka ->> 'bande' = kb ->> 'bande', 'deux creneaux, meme bande');
  PERFORM pg_temp.verifier(pg_temp.pos(k, ka ->> 'jeton') < pg_temp.pos(k, kb ->> 'jeton'), 'sans demande : A (publie d''abord) devant B');
  PERFORM pg_temp.verifier(pg_temp.badges(k) = 0, 'sans demande : aucun badge');
  -- Une autre fillette demande le creneau de B.
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18);
  k := pg_temp.internes(e);
  ka := pg_temp.de_offre(k, oa); kb := pg_temp.de_offre(k, ob);
  PERFORM pg_temp.verifier(pg_temp.pos(k, kb ->> 'jeton') < pg_temp.pos(k, ka ->> 'jeton'), 'une demande sur B : B devant A');
  PERFORM pg_temp.verifier((kb ->> 'ouvre_plus_vite')::boolean AND NOT (ka ->> 'ouvre_plus_vite')::boolean, 'badge sur B seulement');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(k) c
                                        WHERE c ->> 'sorte' = 'cellule' AND c ->> 'jeton' = kb ->> 'jeton'),
    'la cellule du meme creneau n''est pas ajoutee (la carte de B la remplace)');
  -- Publique : le badge, dans le meme ordre ; jamais un nombre de demandes.
  r := pg_temp.vitrine(e, NULL, NULL, 24);
  PERFORM pg_temp.verifier((pg_temp.publique(r, kb ->> 'jeton') ->> 'ouvre_plus_vite')::boolean
    AND NOT (pg_temp.publique(r, ka ->> 'jeton') ->> 'ouvre_plus_vite')::boolean
    AND pg_temp.pos(r -> 'cartes', kb ->> 'jeton') < pg_temp.pos(r -> 'cartes', ka ->> 'jeton'), 'publique : B devant, avec le badge');
  v_ch := pg_temp.chemins(r);
  PERFORM pg_temp.verifier(NOT (v_ch && ARRAY['cartes[].demandes', 'cartes[].demandes_vivantes', 'cartes[].places_restantes',
                                              'cartes[].rang', 'cartes[].score']), 'aucun nombre de demandes : ' || v_ch::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A-creneaux', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. Ce qui ne compte pas
DO $cas$ DECLARE adm uuid; oa uuid; ob uuid; e uuid; k jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9', 'adultes'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00'));
  oa := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 17);
  ob := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2, 4, 6], 18);
  e := pg_temp.famille();
  -- Sur B : un garcon, une fillette d'une autre tranche, un adulte.
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18, 'male');
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18, 'female', 'enfant_10_13');
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18, 'female', 'adulte_18_plus', 'autonomous', 'adulte');
  k := pg_temp.internes(e);
  PERFORM pg_temp.verifier(pg_temp.badges(k) = 0, 'aucun badge : ' || coalesce((SELECT string_agg(c ->> 'sorte', ',') FROM jsonb_array_elements(k) c
                                                                                  WHERE (c ->> 'ouvre_plus_vite')::boolean), ''));
  PERFORM pg_temp.verifier(pg_temp.pos(k, pg_temp.de_offre(k, oa) ->> 'jeton') < pg_temp.pos(k, pg_temp.de_offre(k, ob) ->> 'jeton'),
    'ordre inchange : A devant B');
  -- La demande de l'eleve elle-meme sur B : elle devient son voeu (le moteur range B devant), jamais un badge.
  PERFORM pg_temp.mk_demande(e, ARRAY[2, 4, 6], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  k := pg_temp.internes(e);
  PERFORM pg_temp.verifier(pg_temp.badges(k) = 0, 'sa propre demande : aucun badge');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-ne-compte-pas', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. Le voeu de la famille d'abord
DO $cas$ DECLARE adm uuid; oa uuid; ob uuid; e uuid; k jsonb; v jsonb := '{"creneaux":[{"jour":1,"heure":17},{"jour":3,"heure":17},{"jour":5,"heure":17}]}'; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00'));
  oa := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 17);
  ob := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2, 4, 6], 18);
  e := pg_temp.famille();
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18);
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18);
  k := pg_temp.internes(e, v);
  PERFORM pg_temp.verifier(pg_temp.pos(k, pg_temp.de_offre(k, oa) ->> 'jeton') = 1, 'le creneau voulu (A) en tete');
  PERFORM pg_temp.verifier((pg_temp.de_offre(k, ob) ->> 'ouvre_plus_vite')::boolean, 'B garde son badge');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-voeu-d-abord', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. Les vraies classes d'abord
DO $cas$ DECLARE adm uuid; ens uuid; c1 uuid; oa uuid; ob uuid; e uuid; k0 jsonb; k1 jsonb; j text; BEGIN
  adm := pg_temp.admin();
  ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c1 := pg_temp.mk_classe('Classe Fixture', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[19, 19, 19], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c1, 2, 'female');
  oa := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 17);
  ob := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2, 4, 6], 18);
  e := pg_temp.famille();
  -- Des demandes sur B et sur le creneau de la classe.
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18);
  PERFORM pg_temp.autre(ARRAY[1, 3, 5], 19);
  PERFORM pg_temp.poids(0);
  k0 := pg_temp.internes(e);
  PERFORM pg_temp.poids(1);
  k1 := pg_temp.internes(e);
  SELECT c ->> 'jeton' INTO j FROM pg_catalog.jsonb_array_elements(k1) c WHERE c ->> 'groupe' = c1::text;
  PERFORM pg_temp.verifier(j IS NOT NULL, 'la classe a sa carte');
  PERFORM pg_temp.verifier(pg_temp.pos(k1, j) = pg_temp.pos(k0, j), 'la classe garde sa place : ' || pg_temp.pos(k0, j) || ' -> ' || pg_temp.pos(k1, j));
  PERFORM pg_temp.verifier(pg_temp.pos(k1, j) < pg_temp.pos(k1, pg_temp.de_offre(k1, ob) ->> 'jeton'), 'la classe devant le creneau qui porte une demande');
  PERFORM pg_temp.verifier(NOT (SELECT (c ->> 'ouvre_plus_vite')::boolean FROM pg_catalog.jsonb_array_elements(k1) c WHERE c ->> 'jeton' = j),
    'une classe ne porte jamais le badge');
  PERFORM pg_temp.verifier((pg_temp.de_offre(k1, ob) ->> 'ouvre_plus_vite')::boolean, 'B porte le badge');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-classes-d-abord', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. Le poids
DO $cas$ DECLARE adm uuid; oa uuid; ob uuid; oc uuid; e uuid; k jsonb; r jsonb; pa integer; pb integer; pc integer; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00'));
  oa := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 17);
  ob := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2, 4, 6], 18);
  oc := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[3, 6, 7], 16);
  e := pg_temp.famille();
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18);
  PERFORM pg_temp.autre(ARRAY[3, 6, 7], 16);
  PERFORM pg_temp.autre(ARRAY[3, 6, 7], 16);
  -- Poids 1 (seme) : B et C a egalite (au moins une demande), dans l'ordre du moteur ; A derriere.
  k := pg_temp.internes(e);
  pa := pg_temp.pos(k, pg_temp.de_offre(k, oa) ->> 'jeton'); pb := pg_temp.pos(k, pg_temp.de_offre(k, ob) ->> 'jeton');
  pc := pg_temp.pos(k, pg_temp.de_offre(k, oc) ->> 'jeton');
  PERFORM pg_temp.verifier(pb < pc AND pc < pa, 'poids 1 : B, C, A : ' || pb || ' ' || pc || ' ' || pa);
  -- Poids 2 : C (deux demandes) devant B (une).
  PERFORM pg_temp.poids(2);
  k := pg_temp.internes(e);
  pa := pg_temp.pos(k, pg_temp.de_offre(k, oa) ->> 'jeton'); pb := pg_temp.pos(k, pg_temp.de_offre(k, ob) ->> 'jeton');
  pc := pg_temp.pos(k, pg_temp.de_offre(k, oc) ->> 'jeton');
  PERFORM pg_temp.verifier(pc < pb AND pb < pa, 'poids 2 : C, B, A : ' || pc || ' ' || pb || ' ' || pa);
  -- Poids 0 : l'ordre du moteur (A, B, C) et aucun badge, ni carte ni cellule, ni publique.
  PERFORM pg_temp.poids(0);
  k := pg_temp.internes(e);
  pa := pg_temp.pos(k, pg_temp.de_offre(k, oa) ->> 'jeton'); pb := pg_temp.pos(k, pg_temp.de_offre(k, ob) ->> 'jeton');
  pc := pg_temp.pos(k, pg_temp.de_offre(k, oc) ->> 'jeton');
  PERFORM pg_temp.verifier(pa < pb AND pb < pc, 'poids 0 : A, B, C : ' || pa || ' ' || pb || ' ' || pc);
  PERFORM pg_temp.verifier(pg_temp.badges(k) = 0, 'poids 0 : aucun badge interne');
  r := pg_temp.vitrine(e, NULL, NULL, 24);
  PERFORM pg_temp.verifier(pg_temp.badges(r -> 'cartes') = 0, 'poids 0 : aucun badge public');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-poids', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F. Les cellules
DO $cas$ DECLARE e uuid; k jsonb; c jsonb; i integer; prem jsonb; v jsonb := '{"creneaux":[{"jour":2,"heure":10},{"jour":4,"heure":10},{"jour":6,"heure":10}]}'; BEGIN
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'vitrine.source_cellules') = 'true'::jsonb, 'cellules allumees');
  FOR i IN 1 .. 2 LOOP
    PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00'));
  END LOOP;
  e := pg_temp.famille();
  PERFORM pg_temp.autre(ARRAY[1, 3, 5], 19);
  k := pg_temp.internes(e);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(k) > 1 AND k -> 0 ->> 'sorte' = 'cellule', 'des cellules, sans carte');
  c := pg_temp.cellule(k, ARRAY[1, 3, 5], 19);
  PERFORM pg_temp.verifier(c IS NOT NULL AND pg_temp.pos(k, c ->> 'jeton') = 1, 'la cellule qui porte une demande en tete');
  PERFORM pg_temp.verifier((c ->> 'ouvre_plus_vite')::boolean AND pg_temp.badges(k) = 1, 'elle seule porte le badge');
  PERFORM pg_temp.verifier(NOT (c ->> 'dernieres_places')::boolean, 'deux enseignantes, une demande : pas encore les dernieres places');
  -- Le voeu d'abord : la cellule voulue en tete.
  k := pg_temp.internes(e, v);
  prem := k -> 0;
  PERFORM pg_temp.verifier(prem ->> 'jeton' = pg_temp.cellule(k, ARRAY[2, 4, 6], 10) ->> 'jeton', 'voeu : la cellule voulue en tete');
  -- Poids 0 : l'ordre de VT-STOCK, aucun badge.
  PERFORM pg_temp.poids(0);
  k := pg_temp.internes(e);
  PERFORM pg_temp.verifier(pg_temp.pos(k, pg_temp.cellule(k, ARRAY[1, 3, 5], 19) ->> 'jeton') > 1 AND pg_temp.badges(k) = 0,
    'poids 0 : la cellule ne passe plus devant, aucun badge');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('F-cellules', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== G. La vitrine de la direction
DO $cas$ DECLARE adm uuid; oa uuid; ob uuid; r jsonb; kb jsonb; ka jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00'));
  oa := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 17);
  ob := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2, 4, 6], 18);
  PERFORM pg_temp.autre(ARRAY[2, 4, 6], 18);
  SET LOCAL ROLE authenticated;
  r := public.vitrine_profil_direction('enfant_6_9', 'female', 'francais', 'Europe/Paris', NULL, NULL, 24);
  RESET ROLE;
  SELECT c INTO ka FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'offre' = oa::text;
  SELECT c INTO kb FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'offre' = ob::text;
  PERFORM pg_temp.verifier((kb ->> 'ouvre_plus_vite')::boolean AND NOT (ka ->> 'ouvre_plus_vite')::boolean
    AND pg_temp.pos(r -> 'cartes', kb ->> 'carte') < pg_temp.pos(r -> 'cartes', ka ->> 'carte'), 'direction : B devant, avec le badge : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN RESET ROLE; INSERT INTO pg_temp.resultats VALUES ('G-direction', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== H. Un creneau publie a 21:30
-- Deux creneaux publies a 21:30 (mardi-jeudi-samedi, lundi-mercredi-vendredi). Sans demande, leur ordre depend du jour
-- ou l'on rejoue (prochaine seance) : on prend celui qui est DERRIERE, on le fait demander, et il doit rester derriere.
DO $cas$ DECLARE adm uuid; o uuid; ob uuid; arr uuid; dev uuid; j_arr integer[]; e uuid; e2 uuid; r jsonb; k jsonb; k30 text;
  cel jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '23:00'));
  SET LOCAL ROLE authenticated;
  ob := public.creer_offre_horaire('enfant', 'francais', 'Europe/Paris', ARRAY[2, 4, 6]::smallint[], 21::smallint, 30::smallint,
                                   NULL::smallint);
  PERFORM public.publier_offre_horaire(ob);
  o := public.creer_offre_horaire('enfant', 'francais', 'Europe/Paris', ARRAY[1, 3, 5]::smallint[], 21::smallint, 30::smallint,
                                  NULL::smallint);
  PERFORM public.publier_offre_horaire(o);
  RESET ROLE;
  -- Une premiere famille de Paris : sans demande, lequel des deux est derriere ?
  e := pg_temp.famille();
  r := pg_temp.vitrine(e, NULL, 'Europe/Paris', 24);
  k := pg_temp.internes(e);
  PERFORM pg_temp.verifier(pg_temp.de_offre(k, o) IS NOT NULL AND pg_temp.de_offre(k, ob) IS NOT NULL
    AND pg_temp.badges(k) = 0, 'deux cartes de 21:30, aucun badge : ' || k::text);
  IF pg_temp.pos(k, pg_temp.de_offre(k, o) ->> 'jeton') > pg_temp.pos(k, pg_temp.de_offre(k, ob) ->> 'jeton') THEN
    arr := o; dev := ob; j_arr := ARRAY[1, 3, 5];
  ELSE
    arr := ob; dev := o; j_arr := ARRAY[2, 4, 6];
  END IF;
  -- Elle prend la carte de derriere.
  k30 := pg_temp.de_offre(k, arr) ->> 'jeton';
  PERFORM pg_temp.verifier(k30 IS NOT NULL AND pg_temp.publique(r, k30) IS NOT NULL, 'la carte de 21:30 : ' || r::text);
  r := pg_temp.choisir(e, k30, gen_random_uuid(), NULL, 'Europe/Paris');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'demande envoyee : ' || r::text);
  PERFORM pg_temp.verifier((SELECT d.minutes_locales FROM public.demandes_horaires_famille d WHERE d.eleve_id = e AND d.etat = 'envoyee')
    = ARRAY[30, 30, 30]::smallint[], 'la demande porte sa minute');
  -- La demande compte bien sur le jeton du creneau de 21:30 (CY-S2) ...
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.cy_demandes_par_jeton('enfant', 'francais', 'female', 'enfant_6_9', NULL) x
                                    WHERE x.jeton = k30 AND x.n = 1), 'comptee sur le jeton de 21:30');
  -- ... mais le creneau ne peut pas ouvrir (une classe ne porte pas de minute) : ni badge, ni passage devant l'autre.
  e2 := pg_temp.famille();
  k := pg_temp.internes(e2);
  PERFORM pg_temp.verifier(NOT (pg_temp.de_offre(k, arr) ->> 'ouvre_plus_vite')::boolean, 'aucun badge sur le creneau de 21:30');
  PERFORM pg_temp.verifier(pg_temp.pos(k, pg_temp.de_offre(k, arr) ->> 'jeton') > pg_temp.pos(k, pg_temp.de_offre(k, dev) ->> 'jeton'),
    'le creneau demande ne passe pas devant l''autre : ' || k::text);
  cel := pg_temp.cellule(k, j_arr, 21);
  PERFORM pg_temp.verifier(cel IS NULL OR NOT (cel ->> 'ouvre_plus_vite')::boolean, 'la cellule de 21:00 sans badge');
  r := pg_temp.vitrine(e2, NULL, 'Europe/Paris', 24);
  PERFORM pg_temp.verifier(pg_temp.badges(r -> 'cartes') = 0, 'aucun badge dans la reponse publique : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('H-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== K. La mesure
DO $cas$ DECLARE adm uuid; e uuid; r jsonb; i integer; t0 timestamptz; ms numeric[] := '{}'; ms_v numeric[] := '{}'; v_p text; BEGIN
  adm := pg_temp.admin();
  FOR i IN 0 .. 11 LOOP
    PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais',
      CASE i % 3 WHEN 0 THEN ARRAY[1, 3, 5] WHEN 1 THEN ARRAY[2, 4, 6] ELSE ARRAY[3, 6, 7] END, 16 + i % 5);
  END LOOP;
  FOR i IN 1 .. 400 LOOP
    PERFORM pg_temp.cand((ARRAY['male', 'female'])[1 + i % 2], ARRAY['francais'], ARRAY['6_9'],
      CASE i % 2 WHEN 0 THEN pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00')
                 ELSE pg_temp.disp(ARRAY[1, 2, 3, 4, 5], '17:00', '22:00') END);
  END LOOP;
  FOR i IN 1 .. 30 LOOP
    PERFORM pg_temp.autre(CASE i % 3 WHEN 0 THEN ARRAY[1, 3, 5] WHEN 1 THEN ARRAY[2, 4, 6] ELSE ARRAY[1, 2, 3] END, 17 + i % 4);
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
    PERFORM pg_temp.vitrine(e, '{"creneaux":[{"jour":1,"heure":17},{"jour":3,"heure":17},{"jour":5,"heure":17}]}', NULL, 24);
    ms_v := ms_v || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  v_p := 'page ' || pg_catalog.jsonb_array_length(r -> 'cartes') || ' dont ' || pg_temp.badges(r -> 'cartes') || ' badges'
         || ' ; sans voeu ms (5, tri) : ' || (SELECT pg_catalog.string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM pg_catalog.unnest(ms) x)
         || ' ; voeu 17:00 ms (3, tri) : ' || (SELECT pg_catalog.string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM pg_catalog.unnest(ms_v) x);
  RAISE NOTICE 'MESURE VT-DEMANDE-RANG : %', v_p;
  PERFORM pg_temp.verifier(pg_temp.badges(r -> 'cartes') > 0, 'des badges dans la page : ' || v_p);
  PERFORM pg_temp.verifier((SELECT max(x) FROM pg_catalog.unnest(ms || ms_v) x) < 2000, 'la vitrine depasse 2 s : ' || v_p);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('K-mesure', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'vt_demande_rang : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_vt_demande_rang : un cas est rouge'; END IF;
END $fin$;
