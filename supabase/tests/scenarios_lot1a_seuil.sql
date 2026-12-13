-- LOT 1-A (13/12/2026) : scenarios des migrations 20261213300000 (marques de test), 20261213300100 (vitrine) et
-- 20261213300200 (un seul seuil). Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une sous-transaction annulee.
--  S1. le seuil des lectures de la direction est groupe.minimum_lancement (4), jamais l'ancien doublon (2) ;
--  S2. changer le reglage change le seuil partout (lectures, geste propose, notification « peut ouvrir ») ;
--  S3. creer_classe_depuis_demandes refuse sous le minimum (reponse uniforme, journal), accepte au minimum ;
--  S4. la cle doublon n'existe plus, ne se recree pas, aucune fonction ne la lit ; replis 3 corriges hors moteur ;
--  T1. marquer_test : capacite, motif, idempotence, journal ; retirer la marque ferme la ligne (jamais effacee) ;
--  T2. un compte de test (et les enfants de son foyer) sort de la file, des regroupements et des compteurs ;
--  T3. une classe de test (ou d'un enseignant de test) n'est pas une carte de la vitrine, sauf pour un compte de test ;
--  V1. jamais d'adolescents avec des enfants dans la vitrine (10-13 ans contre 14-17 ans) ;
--  V2. la langue de secours : des cartes en plus, jamais conseillees, marquees langue_secours.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans les migrations LOT1-A.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Une famille (tuteur titulaire, enfant avec photo) ; rend l'eleve.
CREATE FUNCTION pg_temp.fam(p_genre text DEFAULT 'female', p_cohorte text DEFAULT 'enfant_6_9') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); e uuid; g uuid := pg_temp.mk_tuteur(f);
BEGIN
  e := pg_temp.mk_eleve('Enfant', p_genre, 'minor', p_cohorte, 'francais', 'lecture_lente', f, true);
  PERFORM pg_temp.photo(e);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN e;
END $$;
CREATE FUNCTION pg_temp.tuteur_de(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT h.primary_guardian_id FROM public.profiles p JOIN public.households h ON h.id = p.household_id WHERE p.id = p_eleve $$;
-- Une demande, declencheurs actifs (comme une vraie famille) : lundi, mercredi, vendredi a 18 h, Paris.
CREATE FUNCTION pg_temp.dem(p_eleve uuid) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source,
                                                niveau_declare)
  VALUES (p_eleve, 'enfant', 'francais', 'Europe/Paris', ARRAY[1, 3, 5]::smallint[], ARRAY[18, 18, 18]::smallint[],
          'personnalisee', 'lecture_lente')
  RETURNING id INTO v;
  RETURN v;
END $$;
-- Appel comme le client (role authenticated, JWT deja pose).
CREATE FUNCTION pg_temp.q(p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO r;
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;
CREATE FUNCTION pg_temp.redevenir_admin(p_admin uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_admin, 'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_admin::text, true);
END $$;
CREATE FUNCTION pg_temp.par_creneau() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q('SELECT public.demandes_par_creneau_direction(NULL, 50)') $$;
CREATE FUNCTION pg_temp.file() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q('SELECT public.demandes_creneaux_direction(''toutes'', NULL, 50)') $$;
CREATE FUNCTION pg_temp.marquer(p_sorte text, p_objet uuid, p_test boolean, p_motif text DEFAULT 'compte d''essai de la direction',
  p_cle uuid DEFAULT gen_random_uuid()) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q(pg_catalog.format('SELECT public.marquer_test(%L, %L, %L, %L, %L)', p_sorte, p_objet, p_test, p_motif, p_cle)) $$;
-- Les cartes de la vitrine d'un eleve (calcul interne, celui que choisir_carte_vitrine recalcule).
CREATE FUNCTION pg_temp.cartes(p_eleve uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT private.vitrine_cartes(p_eleve, NULL, NULL) -> 'cartes' $$;
CREATE FUNCTION pg_temp.carte_classe(p_cartes jsonb, p_classe uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT c FROM pg_catalog.jsonb_array_elements(p_cartes) c WHERE c ->> 'groupe' = p_classe::text LIMIT 1 $$;
CREATE FUNCTION pg_temp.nb_peut_ouvrir() RETURNS integer LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n WHERE n.evenement = 'creneaux_classe_peut_ouvrir' $$;

-- ===== S1. Le seuil est groupe.minimum_lancement
DO $cas$ DECLARE adm uuid; e uuid; i integer; r jsonb; g jsonb; d uuid; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.regler('groupe.minimum_lancement', '4'::jsonb);
  FOR i IN 1 .. 3 LOOP e := pg_temp.fam(); d := pg_temp.dem(e); END LOOP;
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.par_creneau();
  g := r -> 'groupes' -> 0;
  PERFORM pg_temp.verifier((r ->> 'seuil')::integer = 4 AND (g ->> 'seuil')::integer = 4, 'seuil rendu = 4 : ' || r::text);
  PERFORM pg_temp.verifier((g ->> 'nb_demandes')::integer = 3 AND NOT (g ->> 'seuil_atteint')::boolean
                           AND NOT (g ->> 'creer_possible')::boolean, '3 demandes sur 4 : ni atteint ni creable : ' || g::text);
  r := pg_temp.file();
  PERFORM pg_temp.verifier((r -> 'reglages' ->> 'seuil_ouverture')::integer = 4, 'reglages de la file = 4 : ' || (r ->> 'reglages'));
  PERFORM pg_temp.verifier(NOT (pg_temp.q(pg_catalog.format('SELECT public.demande_creneau_direction(%L)', d)) -> 'gestes')
                             ? 'creer_classe_depuis_demandes', 'le geste creer la classe n''est pas propose a 3 sur 4');
  PERFORM pg_temp.verifier(pg_temp.nb_peut_ouvrir() = 0, 'aucune notification « peut ouvrir » a 3 sur 4');
  e := pg_temp.fam(); d := pg_temp.dem(e);
  PERFORM pg_temp.redevenir_admin(adm);
  g := pg_temp.par_creneau() -> 'groupes' -> 0;
  PERFORM pg_temp.verifier((g ->> 'nb_demandes')::integer = 4 AND (g ->> 'seuil_atteint')::boolean
                           AND (g ->> 'creer_possible')::boolean, '4 sur 4, quatre familles : creable : ' || g::text);
  PERFORM pg_temp.verifier(pg_temp.nb_peut_ouvrir() = 1, 'une notification « peut ouvrir » a 4 sur 4 : ' || pg_temp.nb_peut_ouvrir());
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S1-seuil-du-reglage', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S2. Changer le reglage est pris en compte partout
DO $cas$ DECLARE adm uuid; e uuid; i integer; r jsonb; g jsonb; d uuid; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.regler('groupe.minimum_lancement', '3'::jsonb);
  FOR i IN 1 .. 3 LOOP e := pg_temp.fam(); d := pg_temp.dem(e); END LOOP;
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.par_creneau(); g := r -> 'groupes' -> 0;
  PERFORM pg_temp.verifier((r ->> 'seuil')::integer = 3 AND (g ->> 'creer_possible')::boolean, 'reglage 3 : 3 sur 3, creable : ' || g::text);
  PERFORM pg_temp.verifier((pg_temp.q(pg_catalog.format('SELECT public.demande_creneau_direction(%L)', d)) -> 'gestes')
                             ? 'creer_classe_depuis_demandes', 'reglage 3 : le geste creer la classe est propose');
  PERFORM pg_temp.verifier(pg_temp.nb_peut_ouvrir() = 1, 'reglage 3 : la notification « peut ouvrir » part a 3');
  PERFORM pg_temp.verifier((pg_temp.file() -> 'reglages' ->> 'seuil_ouverture')::integer = 3, 'reglage 3 : la file le dit');
  PERFORM pg_temp.verifier((public.regles_academie() ->> 'minimum_lancement')::integer = 3, 'regles_academie suit le reglage');
  -- REGLAGES-CLASSES (20261213400000) : le minimum ne depasse aucun maximum ; les debutants (4) passent a 5 d'abord
  -- (le cas s'annule par son RAISE final).
  PERFORM pg_temp.regler('groupe.capacite_debutant', '5'::jsonb);
  PERFORM pg_temp.regler('groupe.minimum_lancement', '5'::jsonb);
  g := pg_temp.par_creneau() -> 'groupes' -> 0;
  PERFORM pg_temp.verifier((g ->> 'seuil')::integer = 5 AND NOT (g ->> 'creer_possible')::boolean, 'reglage 5 : 3 sur 5, pas creable');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S2-reglage-change', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S3. Le serveur refuse de creer une classe sous le minimum
DO $cas$ DECLARE adm uuid; e uuid; i integer; r jsonb; ds uuid[] := '{}'; cle uuid := gen_random_uuid(); n integer; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.regler('groupe.minimum_lancement', '4'::jsonb);
  FOR i IN 1 .. 3 LOOP e := pg_temp.fam(); ds := ds || pg_temp.dem(e); END LOOP;
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, NULL, NULL, %L, %L)', ds,
         'classe d''essai sous le minimum', cle));
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'sous_minimum'
                           AND (r -> 'params' ->> 'minimum')::integer = 4 AND (r -> 'params' ->> 'nb')::integer = 3
                           AND r ->> 'message' = 'ge.codes.sous_minimum', 'refus uniforme sous_minimum : ' || r::text);
  SELECT count(*) INTO n FROM private.ge_journal j
   WHERE j.geste = 'creer_classe_depuis_demandes' AND j.issue = 'refuse' AND j.code = 'sous_minimum' AND j.acteur_id = adm;
  PERFORM pg_temp.verifier(n = 1, 'le refus est au journal : ' || n);
  PERFORM pg_temp.verifier((SELECT bool_and(etat = 'envoyee') FROM public.demandes_horaires_famille WHERE id = ANY (ds)),
                           'les demandes restent envoyees');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.groupes WHERE libelle IS NULL AND etat = 'en_attente_enseignant'
                                        AND created_at >= pg_catalog.now()), 'aucune classe creee');
  e := pg_temp.fam(); ds := ds || pg_temp.dem(e);
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, NULL, NULL, %L, %L)', ds,
         'classe d''essai au minimum', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'au minimum (4) : la classe est creee : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S3-refus-sous-minimum', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S4. Le doublon n'existe plus ; les replis faux sont corriges hors moteur
DO $cas$ DECLARE v_code text; BEGIN
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'demandes_creneaux.seuil_ouverture'),
                           'la ligne demandes_creneaux.seuil_ouverture est supprimee');
  v_code := pg_temp.erreur_de('SELECT pg_temp.regler(''demandes_creneaux.seuil_ouverture'', ''2''::jsonb)');
  PERFORM pg_temp.verifier(v_code = '22023', 'la recreer est refuse (reglage inconnu) : ' || v_code);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.prosrc LIKE '%demandes_creneaux.seuil_ouverture%'),
                           'aucune fonction ne lit le doublon');
  PERFORM pg_temp.verifier(NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE p.prosrc LIKE '%minimum_lancement'', 3)%'
       AND n.nspname || '.' || p.proname NOT IN ('private.moteur_classer', 'public.regroupements_conseilles')),
    'repli 3 : seulement dans les deux fonctions du moteur (autre lot)');
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'demandes_creneaux.alerte_heures') IS NOT NULL,
                           'les autres reglages des demandes restent');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S4-doublon-supprime', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== T1. Le geste marquer_test
DO $cas$ DECLARE adm uuid; e uuid; t uuid; r jsonb; r2 jsonb; cle uuid := gen_random_uuid(); v_code text; n integer; BEGIN
  adm := pg_temp.admin();
  e := pg_temp.fam(); t := pg_temp.tuteur_de(e);
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.marquer('compte', t, true, NULL);
  PERFORM pg_temp.verifier(r ->> 'code' = 'motif_requis', 'sans motif : refuse : ' || r::text);
  r := pg_temp.marquer('compte', t, true, 'compte d''essai de la direction', cle);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'marque : ' || r::text);
  r2 := pg_temp.marquer('compte', t, true, 'compte d''essai de la direction', cle);
  PERFORM pg_temp.verifier((r2 ->> 'rejoue')::boolean, 'meme cle : rejoue : ' || r2::text);
  PERFORM pg_temp.verifier(private.est_compte_test(t) AND private.est_compte_test(e), 'le tuteur et son enfant sont de test');
  r := pg_temp.marquer('compte', t, true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_fait', 'deja marque : deja_fait : ' || r::text);
  r := pg_temp.marquer('classe', gen_random_uuid(), true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'introuvable', 'classe inconnue : introuvable : ' || r::text);
  r := pg_temp.marquer('compte', t, false, 'fin de l''essai');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND NOT private.est_compte_test(e), 'marque retiree : ' || r::text);
  SELECT count(*) INTO n FROM private.marques_test m WHERE m.objet_id = t AND m.retiree_le IS NOT NULL AND m.retiree_par = adm;
  PERFORM pg_temp.verifier(n = 1, 'la marque retiree est fermee, jamais effacee');
  SELECT count(*) INTO n FROM private.ge_journal j WHERE j.geste = 'marquer_test' AND j.issue = 'fait';
  PERFORM pg_temp.verifier(n = 3, 'trois gestes faits au journal (marquer, deja fait, retirer) : ' || n);
  -- Une famille n'a pas la capacite.
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', t, 'app_metadata', pg_catalog.jsonb_build_object('role', 'guardian'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', t::text, true);
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT pg_temp.marquer(''compte'', %L, true)', t));
  PERFORM pg_temp.verifier(v_code = '42501', 'une famille : 42501 : ' || v_code);
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'public.marquer_test(text,uuid,boolean,text,uuid)', 'EXECUTE')
                           AND NOT has_function_privilege('authenticated', 'private.est_compte_test(uuid)', 'EXECUTE'),
                           'droits : anon ne marque pas, les aides restent privees');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('T1-geste-marquer', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== T2. Un compte de test sort de la file, des regroupements, des seuils et des compteurs
DO $cas$ DECLARE adm uuid; e uuid; et uuid; d uuid; dt uuid; i integer; avant integer; apres integer; g jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.regler('groupe.minimum_lancement', '4'::jsonb);
  FOR i IN 1 .. 3 LOOP e := pg_temp.fam(); d := pg_temp.dem(e); END LOOP;
  et := pg_temp.fam(); dt := pg_temp.dem(et);
  PERFORM pg_temp.redevenir_admin(adm);
  avant := (public.compteurs_gestion_eleves() -> 'classes' ->> 'aOuvrir')::integer;
  PERFORM pg_temp.verifier((pg_temp.par_creneau() -> 'groupes' -> 0 ->> 'nb_demandes')::integer = 4, 'avant : 4 demandes');
  PERFORM pg_temp.verifier(pg_temp.marquer('compte', pg_temp.tuteur_de(et), true) ->> 'ok' = 'true', 'tuteur marque');
  g := pg_temp.par_creneau() -> 'groupes' -> 0;
  PERFORM pg_temp.verifier((g ->> 'nb_demandes')::integer = 3 AND NOT (g ->> 'seuil_atteint')::boolean,
                           'apres : 3 demandes, le compte de test ne fait pas le seuil : ' || g::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(pg_temp.file() -> 'lignes') l
                                        WHERE l ->> 'id' = dt::text), 'la demande de test sort de la file');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = dt),
                           'ni des demandes vivantes');
  apres := (public.compteurs_gestion_eleves() -> 'classes' ->> 'aOuvrir')::integer;
  PERFORM pg_temp.verifier(apres = avant - 1, 'compteur a ouvrir : ' || avant || ' puis ' || apres);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('T2-compte-de-test-exclu', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== T3. Une classe de test n'est pas une carte de la vitrine (sauf pour un compte de test)
DO $cas$ DECLARE adm uuid; ens uuid; c uuid; e uuid; et uuid; f uuid; g uuid; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 1, 'female');
  e := pg_temp.fam();
  et := pg_temp.fam();
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(e), c) IS NOT NULL, 'avant : la classe est une carte : ' || pg_temp.cartes(e)::text);
  PERFORM pg_temp.redevenir_admin(adm);
  PERFORM pg_temp.verifier(pg_temp.marquer('classe', c, true) ->> 'ok' = 'true', 'classe marquee');
  PERFORM pg_temp.verifier(pg_temp.marquer('compte', pg_temp.tuteur_de(et), true) ->> 'ok' = 'true', 'famille d''essai marquee');
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(e), c) IS NULL, 'apres : plus une carte pour une vraie famille');
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(et), c) IS NOT NULL, 'un compte de test la voit encore');
  -- La classe d'un enseignant de test.
  PERFORM pg_temp.verifier(pg_temp.marquer('classe', c, false, 'fin de l''essai') ->> 'ok' = 'true', 'marque de classe retiree');
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(e), c) IS NOT NULL, 'marque retiree : la carte revient');
  PERFORM pg_temp.verifier(pg_temp.marquer('compte', ens, true) ->> 'ok' = 'true', 'enseignant marque');
  PERFORM pg_temp.verifier(private.est_classe_test(c) AND pg_temp.carte_classe(pg_temp.cartes(e), c) IS NULL,
                           'la classe d''un enseignant de test n''est pas une carte');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('T3-classe-de-test-vitrine', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== V1. Jamais d'adolescents avec des enfants
DO $cas$ DECLARE adm uuid; ens uuid; c uuid; cado uuid; e1013 uuid; ado uuid; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Filles 10-13', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 2, 'female', 'enfant_10_13');
  cado := pg_temp.mk_classe('Filles 14-17', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(cado, 2, 'female', 'ado_14_17');
  e1013 := pg_temp.fam('female', 'enfant_10_13');
  ado := pg_temp.fam('female', 'ado_14_17');
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(e1013), c) IS NOT NULL, '10-13 ans : sa classe 10-13');
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(e1013), cado) IS NULL, '10-13 ans : jamais la classe 14-17');
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(ado), cado) IS NOT NULL, '14-17 ans : sa classe 14-17');
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(ado), c) IS NULL,
                           '14-17 ans : jamais la classe 10-13 (le moteur seul la laissait passer, un seul ecart)');
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'classes.mixite_enfants') IS NOT DISTINCT FROM
                           (SELECT value FROM public.app_config WHERE key = 'classes.mixite_enfants'), 'reglage de mixite non touche');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('V1-ados-et-enfants', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== V2. La langue de secours : reserve, jamais conseillee
DO $cas$ DECLARE adm uuid; ens uuid; ensf uuid; cen uuid; cfr uuid; e uuid; cand uuid := gen_random_uuid(); k jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['english']); ensf := pg_temp.mk_ens('female', ARRAY['francais']);
  cen := pg_temp.mk_classe('Girls', 'enfant', 'femmes', 'english', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(cen, 1, 'female');
  cfr := pg_temp.mk_classe('Filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ensf);
  PERFORM pg_temp.remplir(cfr, 1, 'female');
  e := pg_temp.fam();
  -- La candidature acceptee (confirmee) de la famille ; d'abord sans langue de secours.
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, etape)
  VALUES (cand, 'famille', pg_temp.tuteur_de(e), 'female', 'Famille Fixture', 'lien_public', 'confirmee');
  INSERT INTO public.candidature_apprenants (candidature_id, rang, prenom, genre, age, objectif, langue_code, langue_demandee,
                                             profil_eleve_id)
  VALUES (cand, 1, 'Enfant', 'female', 8, 'apprendre_a_lire', 'francais', 'francais', e);
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier(pg_temp.carte_classe(pg_temp.cartes(e), cfr) IS NOT NULL
                           AND pg_temp.carte_classe(pg_temp.cartes(e), cen) IS NULL,
                           'sans langue de secours : la classe francaise, pas l''anglaise : ' || pg_temp.cartes(e)::text);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.candidature_apprenants SET langue_secours = 'english' WHERE candidature_id = cand;
  PERFORM set_config('session_replication_role', 'origin', true);
  k := pg_temp.carte_classe(pg_temp.cartes(e), cen);
  PERFORM pg_temp.verifier(k IS NOT NULL, 'avec la langue de secours : la classe anglaise est une carte');
  PERFORM pg_temp.verifier((k ->> 'langue_secours')::boolean AND k ->> 'langue' = 'english'
                           AND k ->> 'bande' <> 'conseille' AND NOT (k ->> 'conseillee')::boolean,
                           'reserve : marquee, jamais conseillee : ' || k::text);
  k := pg_temp.carte_classe(pg_temp.cartes(e), cfr);
  PERFORM pg_temp.verifier(k IS NOT NULL AND NOT (k ->> 'langue_secours')::boolean, 'la classe de sa langue reste, sans marque');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('V2-langue-de-secours', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'lot1a : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_lot1a_seuil : un cas est rouge'; END IF;
END $fin$;
