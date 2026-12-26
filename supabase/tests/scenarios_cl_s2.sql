-- GESTION-CLASSES CL-S2 LECTURES : scenarios des migrations 20261210200000 a 20261210200300.
--  A. Phase et signaux d'une classe : chaque phase, la priorite, chaque signal, la phase fermee sans signal.
--  B. lister_classes : refus (anon, enseignant, tuteur), droit du collaborateur, vues, filtres, recherche, erreurs de
--     parametre, compteurs.
--  C. Curseur : stabilite (aucune ligne perdue ni doublee, total constant, une classe creee entre deux pages ne casse pas).
--  D. Vue « par horaire » : parite avec pilotage_admin_page (corps installe).
--  E. dossier_classe : refus, introuvable, chaque section, noms selon eleves.voir.
--  F. Compteurs de la barre : les NULL du domaine Classes sont remplis, valeurs justes.
--  G. Moteur inverse : refus, parite avec classes_conseillees (bande, score, completude, blocages, reserves, raisons), public
--     ecarte, balayage borne, curseur, prerequis (photo).
--  H. Mesures sur 500 classes (millisecondes en NOTICE « MESURE »).
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule. Donnees fictives seulement.
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

CREATE FUNCTION pg_temp.ok(p_cond boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  IF NOT coalesce(p_cond, false) THEN RAISE EXCEPTION 'CL-S2 ROUGE : %', p_msg; END IF;
END $f$;
GRANT EXECUTE ON FUNCTION pg_temp.ok(boolean, text) TO PUBLIC;

-- MIX-ACTIVER (20261210207400, 03/12/2026) allume classes.mixite_enfants ; chaque partie part d'un reglage eteint, et l'annule avec
-- le reste : le scenario qui passe apres sur la meme base retrouve la valeur d'origine.
CREATE FUNCTION pg_temp.depart() RETURNS void LANGUAGE sql AS $f$
  UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'classes.mixite_enfants' $f$;

-- Agir comme une personne : p_role = admin, associe, teacher, guardian.
CREATE FUNCTION pg_temp.agir(p_uid uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_uid, 'app_metadata', pg_catalog.jsonb_build_object('role', p_role))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
END $f$;
GRANT EXECUTE ON FUNCTION pg_temp.agir(uuid, text) TO PUBLIC;

CREATE FUNCTION pg_temp.mk_personne(p_role text, p_prenom text) RETURNS uuid LANGUAGE plpgsql AS $f$
DECLARE v uuid := gen_random_uuid(); v_f uuid := CASE WHEN p_role = 'guardian' THEN pg_temp.mk_foyer() END;
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(v);
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  VALUES (v, 'FXP' || pg_temp.alea(13), p_role::public.app_role, v_f, p_prenom, 'Fixture', 'active', 'female');
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $f$;

CREATE FUNCTION pg_temp.sig(p_classe uuid) RETURNS text[] LANGUAGE sql AS $f$
  SELECT private.cl_signaux(p_classe, private.ge_jour()) $f$;
CREATE FUNCTION pg_temp.phase(p_classe uuid) RETURNS text LANGUAGE sql AS $f$
  SELECT private.cl_phase(p_classe, private.ge_jour()) $f$;

CREATE FUNCTION pg_temp.fermer(p_classe uuid, p_par uuid) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.groupes SET ended_at = pg_catalog.clock_timestamp(), ended_by = p_par, end_reason = 'fixture' WHERE id = p_classe;
  PERFORM set_config('session_replication_role', 'origin', true);
END $f$;

CREATE FUNCTION pg_temp.fermeture(p_classe uuid, p_par uuid) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.calendrier_ecole (type, categorie, titre, du, au, portee, groupe_id, publie, cree_par)
  VALUES ('fermeture', 'autre', 'Fixture', private.ge_jour() - 1, private.ge_jour() + 1, 'classe', p_classe, true, p_par);
  PERFORM set_config('session_replication_role', 'origin', true);
END $f$;

-- Midi (heure de la classe) du jour de l'academie : une seance « aujourd'hui » quel que soit le fuseau.
CREATE FUNCTION pg_temp.midi(p_fuseau text) RETURNS timestamptz LANGUAGE sql AS $f$
  SELECT (private.ge_jour()::timestamp + interval '12 hours') AT TIME ZONE p_fuseau $f$;

CREATE FUNCTION pg_temp.candidature_ens(p_profil uuid, p_etape text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (type_code, profile_id, genre, nom_complet, etape, etat, issue, source)
  VALUES ('enseignant', p_profil, 'female', 'Candidat Fixture', p_etape,
          CASE p_etape WHEN 'confirmee' THEN NULL ELSE 'en_examen' END, 'en_cours', 'invitation');
  PERFORM set_config('session_replication_role', 'origin', true);
END $f$;

CREATE FUNCTION pg_temp.mk_etape(p_nom text) RETURNS uuid LANGUAGE plpgsql AS $f$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.programme_niveaux (id, version_id, code_technique, nom_humain, cycle, ordre)
  VALUES (v, gen_random_uuid(), 'fx_' || pg_temp.alea(8), p_nom, 'fixture', 1);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $f$;

CREATE FUNCTION pg_temp.poser_etape(p_classe uuid, p_niveau uuid) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.groupes SET programme_niveau_id = p_niveau WHERE id = p_classe;
  INSERT INTO public.eleve_etape_en_cours (student_id, niveau_id, cohorte, entree_etape_le, entree_niveau_le, origine)
  SELECT gm.student_id, p_niveau, 'enfant_6_9', now(), now(), 'classe' FROM public.groupe_membres gm WHERE gm.groupe_id = p_classe AND gm.left_at IS NULL
  ON CONFLICT (student_id) DO NOTHING;
  PERFORM set_config('session_replication_role', 'origin', true);
END $f$;

CREATE FUNCTION pg_temp.ligne_classe(p_res jsonb, p_id uuid) RETURNS jsonb LANGUAGE sql AS $f$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') x WHERE x ->> 'id' = p_id::text $f$;

-- Mot de passe de la base : les rôles de l'API (anon, authenticated) existent par stub_auth.sql.

-- ============================================================================ A. Phase et signaux
BEGIN;
SELECT pg_temp.depart();
DO $a$
DECLARE
  v_admin uuid; t uuid; t_cand uuid; t_conf uuid; v_min integer; v_jour date := private.ge_jour();
  k_sans uuid; k_pas uuid; k_act uuid; k_fer uuid; k_pause uuid; k_fer_pause uuid; k_pleine uuid; k_vide uuid;
  k_langue uuid; k_genre uuid; k_premier uuid; k_mixte uuid; k_rep uuid; k_abs uuid; k_nonrec uuid; k_choix uuid;
  k_hor uuid; k_propre uuid; k_rec uuid; s uuid; e uuid; niv uuid; v_sig text[]; v_r jsonb;
BEGIN
  v_admin := pg_temp.admin();
  v_min := public.app_config_int('groupe.minimum_lancement', 3);
  t := pg_temp.mk_ens('female', ARRAY['francais']);

  -- Chaque phase.
  k_sans := pg_temp.mk_classe('A sans', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, NULL);
  k_pas := pg_temp.mk_classe('A pas', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, t);
  k_act := pg_temp.mk_classe('A act', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[18], 'Europe/Paris', 5, t);
  s := pg_temp.mk_session(k_act, t, now() - interval '3 days', 60, 'ended');
  k_fer := pg_temp.mk_classe('A fer', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[18], 'Europe/Paris', 5, t);
  PERFORM pg_temp.fermer(k_fer, v_admin);
  k_pause := pg_temp.mk_classe('A pause', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[5], ARRAY[18], 'Europe/Paris', 5, t);
  PERFORM pg_temp.fermeture(k_pause, v_admin);
  k_fer_pause := pg_temp.mk_classe('A ferpause', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[6], ARRAY[18], 'Europe/Paris', 5, t);
  PERFORM pg_temp.fermeture(k_fer_pause, v_admin);
  PERFORM pg_temp.fermer(k_fer_pause, v_admin);
  PERFORM pg_temp.ok(pg_temp.phase(k_sans) = 'sans_enseignant', 'phase sans_enseignant');
  PERFORM pg_temp.ok(pg_temp.phase(k_pas) = 'pas_encore_commencee', 'phase pas_encore_commencee');
  PERFORM pg_temp.ok(pg_temp.phase(k_act) = 'active', 'phase active (une seance tenue)');
  PERFORM pg_temp.ok(pg_temp.phase(k_fer) = 'fermee', 'phase fermee');
  PERFORM pg_temp.ok(pg_temp.phase(k_pause) = 'en_pause', 'phase en_pause (fermeture du calendrier visant la classe)');
  PERFORM pg_temp.ok(pg_temp.phase(k_fer_pause) = 'fermee', 'priorite : fermee avant en_pause');
  PERFORM pg_temp.ok(pg_temp.phase(gen_random_uuid()) IS NULL, 'phase d''une classe inconnue : NULL');
  -- Sans enseignant l'emporte sur en pause ? Non : l'ordre est Fermee, En pause, Sans enseignant.
  k_hor := pg_temp.mk_classe('A sanspause', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[7], ARRAY[18], 'Europe/Paris', 5, NULL);
  PERFORM pg_temp.fermeture(k_hor, v_admin);
  PERFORM pg_temp.ok(pg_temp.phase(k_hor) = 'en_pause', 'priorite : en_pause avant sans_enseignant');
  PERFORM pg_temp.ok(pg_temp.sig(k_fer) = '{}'::text[], 'une classe fermee ne porte aucun signal');
  PERFORM pg_temp.ok('sans_enseignant' = ANY (pg_temp.sig(k_sans)), 'signal sans_enseignant');
  PERFORM pg_temp.ok((SELECT e2.jours_sans_enseignant FROM private.cl_etat(v_jour, ARRAY[k_sans]) e2) IS NOT NULL, 'jours sans enseignant mesures');
  PERFORM pg_temp.ok((SELECT e2.jours_sans_enseignant FROM private.cl_etat(v_jour, ARRAY[k_pas]) e2) IS NULL, 'pas de jours sans enseignant quand il y en a un');
  RAISE NOTICE 'CL-S2 OK A1 : phases fermee, en_pause, sans_enseignant, pas_encore_commencee, active et leur priorite';

  -- Chaque signal.
  k_pleine := pg_temp.mk_classe('S pleine', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[10], 'Europe/Paris', 2, t);
  PERFORM pg_temp.remplir(k_pleine, 2);
  v_sig := pg_temp.sig(k_pleine);
  PERFORM pg_temp.ok('pleine' = ANY (v_sig) AND NOT 'places_libres' = ANY (v_sig) AND 'sous_minimum' = ANY (v_sig), 'signaux pleine et sous_minimum');
  k_vide := pg_temp.mk_classe('S vide', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[11], 'Europe/Paris', 5, t);
  v_sig := pg_temp.sig(k_vide);
  PERFORM pg_temp.ok('vide' = ANY (v_sig) AND 'places_libres' = ANY (v_sig) AND 'sous_minimum' = ANY (v_sig), 'signaux vide, places_libres');
  k_langue := pg_temp.mk_classe('S langue', 'enfant', 'femmes', NULL, 'lecture_lente', ARRAY[1], ARRAY[12], 'Europe/Paris', 5, t);
  PERFORM pg_temp.ok('langue_a_poser' = ANY (pg_temp.sig(k_langue)), 'signal langue_a_poser');
  PERFORM pg_temp.ok(NOT 'langue_a_poser' = ANY (pg_temp.sig(k_vide)), 'pas de langue_a_poser quand la langue est posee');
  k_genre := pg_temp.mk_classe('S genre', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1], ARRAY[13], 'Europe/Paris', 5, t);
  PERFORM pg_temp.remplir(k_genre, 1);
  PERFORM pg_temp.ok('genre_a_regler' = ANY (pg_temp.sig(k_genre)) AND NOT 'premier_eleve_fixera_genre' = ANY (pg_temp.sig(k_genre)),
                     'signal genre_a_regler (classe non vide, genre indetermine, non mixte)');
  k_premier := pg_temp.mk_classe('S premier', 'enfant', NULL, 'francais', 'lecture_lente', ARRAY[1], ARRAY[14], 'Europe/Paris', 5, t);
  PERFORM pg_temp.ok('premier_eleve_fixera_genre' = ANY (pg_temp.sig(k_premier)) AND NOT 'genre_a_regler' = ANY (pg_temp.sig(k_premier)),
                     'signal premier_eleve_fixera_genre (classe vide)');
  k_mixte := pg_temp.mk_classe('S mixte', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1], ARRAY[15], 'Europe/Paris', 5, t, true);
  PERFORM pg_temp.ok('mixte_enfants_ferme' = ANY (pg_temp.sig(k_mixte)) AND NOT 'genre_a_regler' = ANY (pg_temp.sig(k_mixte)),
                     'signal mixte_enfants_ferme (reglage eteint) sans genre_a_regler');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  PERFORM pg_temp.ok(NOT 'mixte_enfants_ferme' = ANY (pg_temp.sig(k_mixte)), 'mixte_enfants_ferme disparait quand le reglage est allume');
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);

  k_rep := pg_temp.mk_classe('S rep', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, t);
  s := pg_temp.mk_session(k_rep, t, now() - interval '2 days', 60, 'teacher_absent');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id) VALUES (s, k_rep, t);
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.ok('seances_a_reprogrammer' = ANY (pg_temp.sig(k_rep)), 'signal seances_a_reprogrammer');
  PERFORM pg_temp.ok((SELECT e2.n_reprogrammer FROM private.cl_etat(v_jour, ARRAY[k_rep]) e2) = 1, 'mesure : une seance a reprogrammer');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.seances_reportees SET seance_nouvelle_id = s, fixee_le = now(), fixee_par = v_admin WHERE groupe_id = k_rep;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.ok(NOT 'seances_a_reprogrammer' = ANY (pg_temp.sig(k_rep)), 'le signal se leve quand la nouvelle date est fixee');

  k_abs := pg_temp.mk_classe('S abs', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[11], 'Europe/Paris', 5, t);
  s := pg_temp.mk_session(k_abs, t, pg_temp.midi('Europe/Paris'), 60, 'teacher_absent');
  PERFORM pg_temp.ok('enseignant_absent_aujourdhui' = ANY (pg_temp.sig(k_abs)), 'signal enseignant_absent_aujourdhui');
  t_conf := pg_temp.mk_ens('female', ARRAY['francais']);
  PERFORM pg_temp.mk_remplacement(s, t, t_conf);
  PERFORM pg_temp.ok(NOT 'enseignant_absent_aujourdhui' = ANY (pg_temp.sig(k_abs)), 'le signal se leve quand un remplacement est pris');

  t_cand := pg_temp.mk_ens('female', ARRAY['francais']);
  PERFORM pg_temp.candidature_ens(t_cand, 'verifications');
  k_nonrec := pg_temp.mk_classe('S nonrec', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[12], 'Europe/Paris', 5, t_cand);
  PERFORM pg_temp.ok('enseignant_non_recrute' = ANY (pg_temp.sig(k_nonrec)) AND NOT 'enseignant_non_recrute' = ANY (pg_temp.sig(k_vide)),
                     'signal enseignant_non_recrute (candidat en recrutement) ; un enseignant importe n''en porte pas');
  PERFORM pg_temp.candidature_ens(t_conf, 'confirmee');
  k_rec := pg_temp.mk_classe('S rec', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[13], 'Europe/Paris', 5, t_conf);
  PERFORM pg_temp.ok(NOT 'enseignant_non_recrute' = ANY (pg_temp.sig(k_rec)), 'un candidat confirme n''en porte pas');

  k_choix := pg_temp.mk_classe('S choix', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[10], 'Europe/Paris', 5, t);
  e := pg_temp.eleve_e();
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.demandes_horaires_famille SET source = 'classe', groupe_souhaite_id = k_choix WHERE eleve_id = e;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.ok('choix_familles_attente' = ANY (pg_temp.sig(k_choix)), 'signal choix_familles_attente');
  PERFORM pg_temp.ok((SELECT e2.n_choix FROM private.cl_etat(v_jour, ARRAY[k_choix]) e2) = 1, 'mesure : un choix de famille');

  k_hor := pg_temp.mk_classe('S hor', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[11], 'Europe/Paris', 5, t);
  e := pg_temp.mk_eleve('Insatisfait', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.membre(k_hor, e);
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.matching_requests (kind, subject_profile_id, rule_key, rule_value, reason, requested_by, requester_role)
  VALUES ('horaire_insatisfait', e, 'offre_horaire', '{}'::jsonb, 'fixture', v_admin, 'guardian');
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.ok('horaire_ne_convient_pas' = ANY (pg_temp.sig(k_hor)), 'signal horaire_ne_convient_pas');

  PERFORM pg_temp.ok('etape_a_poser' = ANY (pg_temp.sig(k_vide)) AND 'eleves_sans_etape' = ANY (pg_temp.sig(k_hor)), 'signaux etape_a_poser et eleves_sans_etape');

  -- Une classe sans aucun signal d'action : seuls les signaux d'information restent, et elle n'est pas « a surveiller ».
  niv := pg_temp.mk_etape('Etape fixture');
  k_propre := pg_temp.mk_classe('S propre', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[10], 'Europe/Paris', 6, t_conf);
  PERFORM pg_temp.remplir(k_propre, v_min);
  PERFORM pg_temp.poser_etape(k_propre, niv);
  v_sig := pg_temp.sig(k_propre);
  PERFORM pg_temp.ok(v_sig <@ ARRAY['places_libres', 'pleine', 'premier_eleve_fixera_genre'], 'classe propre : seulement des signaux d''information (' || v_sig::text || ')');
  PERFORM pg_temp.ok(NOT (SELECT e2.a_surveiller FROM private.cl_etat(v_jour, ARRAY[k_propre]) e2), 'classe propre : pas a surveiller');
  PERFORM pg_temp.ok((SELECT e2.a_surveiller FROM private.cl_etat(v_jour, ARRAY[k_sans]) e2), 'classe sans enseignant : a surveiller');
  -- La phase et les signaux de la liste, du dossier et des fonctions privees sont la meme valeur.
  PERFORM pg_temp.agir(v_admin, 'admin');
  v_r := public.lister_classes('toutes', NULL, '{}'::jsonb, 'nom', NULL, 100);
  PERFORM pg_temp.ok((pg_temp.ligne_classe(v_r, k_rep) ->> 'phase') = pg_temp.phase(k_rep)
                     AND (pg_temp.ligne_classe(v_r, k_rep) -> 'signaux') = pg_catalog.to_jsonb(pg_temp.sig(k_rep)), 'liste et fonctions privees : meme phase, memes signaux');
  PERFORM pg_temp.ok((public.dossier_classe(k_hor) -> 'classe' ->> 'phase') = pg_temp.phase(k_hor)
                     AND (public.dossier_classe(k_hor) -> 'classe' -> 'signaux') = pg_catalog.to_jsonb(pg_temp.sig(k_hor)), 'dossier et fonctions privees : meme phase, memes signaux');
  RAISE NOTICE 'CL-S2 OK A2 : seize signaux, leur levee, la classe propre, et la meme valeur dans la liste, le dossier et les fonctions privees';
END
$a$;
ROLLBACK;

-- ============================================================================ B. lister_classes : refus, vues, filtres
BEGIN;
SELECT pg_temp.depart();
DO $b$
DECLARE
  v_admin uuid; v_asso uuid; v_ens uuid; v_tut uuid; v_r jsonb; v_n integer; t uuid; c1 uuid; c2 uuid; c3 uuid; c4 uuid;
  v_msg text;
BEGIN
  v_admin := pg_temp.admin();
  v_asso := pg_temp.mk_personne('associe', 'Collab');
  v_ens := pg_temp.mk_personne('teacher', 'Enseignant');
  v_tut := pg_temp.mk_personne('guardian', 'Tuteur');
  t := pg_temp.mk_ens('male', ARRAY['francais'], 'Titulaire');
  c1 := pg_temp.mk_classe('B garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, t);
  c2 := pg_temp.mk_classe('B adultes', 'adulte', 'indetermine', 'english', 'lecture_lente', ARRAY[2, 4], ARRAY[20, 20], 'Europe/London', 6, NULL, true);
  c3 := pg_temp.mk_classe('B filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[9], 'Europe/Paris', 2, NULL);
  PERFORM pg_temp.remplir(c3, 2);
  c4 := pg_temp.mk_classe('B fermee', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[5], ARRAY[9], 'Europe/Paris', 5, t);
  PERFORM pg_temp.fermer(c4, v_admin);

  -- Refus : anon, enseignant, tuteur ; ouvert a la direction et au collaborateur (classes.voir par defaut).
  PERFORM pg_temp.agir(v_admin, 'admin');
  BEGIN
    SET LOCAL ROLE anon;
    PERFORM public.lister_classes();
    RESET ROLE;
    RAISE EXCEPTION 'CL-S2 ROUGE : anon lit les classes';
  EXCEPTION WHEN insufficient_privilege THEN RESET ROLE;
  END;
  BEGIN
    SET LOCAL ROLE anon;
    PERFORM public.dossier_classe(c1);
    RESET ROLE;
    RAISE EXCEPTION 'CL-S2 ROUGE : anon lit un dossier';
  EXCEPTION WHEN insufficient_privilege THEN RESET ROLE;
  END;
  PERFORM pg_temp.agir(v_ens, 'teacher');
  BEGIN
    SET LOCAL ROLE authenticated;
    PERFORM public.lister_classes();
    RESET ROLE;
    RAISE EXCEPTION 'CL-S2 ROUGE : un enseignant lit les classes';
  EXCEPTION WHEN insufficient_privilege THEN RESET ROLE;
  END;
  BEGIN
    SET LOCAL ROLE authenticated;
    PERFORM public.dossier_classe(c1);
    RESET ROLE;
    RAISE EXCEPTION 'CL-S2 ROUGE : un enseignant lit un dossier';
  EXCEPTION WHEN insufficient_privilege THEN RESET ROLE;
  END;
  PERFORM pg_temp.agir(v_tut, 'guardian');
  BEGIN
    SET LOCAL ROLE authenticated;
    PERFORM public.lister_classes();
    RESET ROLE;
    RAISE EXCEPTION 'CL-S2 ROUGE : un tuteur lit les classes';
  EXCEPTION WHEN insufficient_privilege THEN RESET ROLE;
  END;
  PERFORM pg_temp.agir(v_asso, 'associe');
  SET LOCAL ROLE authenticated;
  v_r := public.lister_classes('toutes');
  RESET ROLE;
  PERFORM pg_temp.ok((v_r ->> 'total')::integer >= 4, 'le collaborateur (classes.voir par defaut) lit la liste');
  RAISE NOTICE 'CL-S2 OK B1 : refus anon, enseignant, tuteur ; accord direction et collaborateur';

  PERFORM pg_temp.agir(v_admin, 'admin');
  SET LOCAL ROLE authenticated;
  -- Vues.
  v_r := public.lister_classes('ouvertes');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c4) IS NULL AND pg_temp.ligne_classe(v_r, c1) IS NOT NULL, 'vue ouvertes : sans les fermees');
  v_r := public.lister_classes('fermees');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c4) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'vue fermees');
  v_r := public.lister_classes('sans_enseignant');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c2) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'vue sans_enseignant');
  v_r := public.lister_classes('places_libres');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c1) IS NOT NULL AND pg_temp.ligne_classe(v_r, c3) IS NULL, 'vue places_libres : une classe pleine en est absente');
  v_r := public.lister_classes('sous_minimum');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c3) IS NOT NULL, 'vue sous_minimum');
  v_r := public.lister_classes('a_surveiller');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c2) IS NOT NULL, 'vue a_surveiller');
  v_r := public.lister_classes('toutes');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c4) IS NOT NULL AND (v_r -> 'compteurs' ->> 'toutes')::integer = (v_r ->> 'total')::integer, 'vue toutes et compteur toutes');
  v_n := (SELECT pg_catalog.count(*)::integer FROM pg_catalog.jsonb_array_elements(public.lister_classes('toutes', NULL, '{}', 'nom', NULL, 100) -> 'lignes') x
           WHERE x ->> 'phase' = 'fermee');
  PERFORM pg_temp.ok(v_n >= 1 AND (v_r -> 'compteurs' ->> 'fermees')::integer = v_n
                     AND (v_r -> 'compteurs' ->> 'ouvertes')::integer = (v_r ->> 'total')::integer - v_n,
                     'compteurs des vues');
  -- Filtres.
  v_r := public.lister_classes('toutes', NULL, '{"type":"adulte"}');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c2) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'filtre type');
  v_r := public.lister_classes('toutes', NULL, '{"genre":"hommes"}');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c1) IS NOT NULL AND pg_temp.ligne_classe(v_r, c3) IS NULL, 'filtre genre hommes');
  v_r := public.lister_classes('toutes', NULL, '{"genre":"mixte"}');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c2) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'filtre genre mixte');
  v_r := public.lister_classes('toutes', NULL, '{"langue":"english"}');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c2) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'filtre langue');
  v_r := public.lister_classes('toutes', NULL, '{"jour":4}');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c2) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'filtre jour (un creneau secondaire compte)');
  v_r := public.lister_classes('toutes', NULL, '{"heure":9}');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c3) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'filtre heure');
  v_r := public.lister_classes('toutes', NULL, '{"fuseau":"Europe/London"}');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c2) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'filtre fuseau');
  v_r := public.lister_classes('toutes', NULL, pg_catalog.jsonb_build_object('enseignant', t));
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c1) IS NOT NULL AND pg_temp.ligne_classe(v_r, c2) IS NULL, 'filtre enseignant');
  v_r := public.lister_classes('toutes', NULL, '{"remplissage":"pleine"}');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c3) IS NOT NULL AND pg_temp.ligne_classe(v_r, c1) IS NULL, 'filtre remplissage pleine');
  -- Recherche : nom, numero, nom de l'enseignant ; moins de deux signes ignoree.
  v_r := public.lister_classes('toutes', 'B garcons');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c1) IS NOT NULL AND pg_temp.ligne_classe(v_r, c2) IS NULL, 'recherche par nom');
  v_r := public.lister_classes('toutes', 'titulaire');
  PERFORM pg_temp.ok(pg_temp.ligne_classe(v_r, c1) IS NOT NULL AND pg_temp.ligne_classe(v_r, c2) IS NULL, 'recherche par prenom de l''enseignant');
  v_r := public.lister_classes('toutes', 'b');
  PERFORM pg_temp.ok((v_r ->> 'total')::integer = (public.lister_classes('toutes') ->> 'total')::integer, 'une recherche d''un seul signe est ignoree');
  -- Forme de la ligne.
  v_r := pg_temp.ligne_classe(public.lister_classes('toutes'), c2);
  PERFORM pg_temp.ok((v_r -> 'creneaux') @> '[{"jour":2,"heure":20},{"jour":4,"heure":20}]'::jsonb AND v_r ->> 'fuseau' = 'Europe/London'
                     AND v_r ->> 'genre' = 'mixte' AND v_r -> 'enseignant' = 'null'::jsonb AND (v_r ->> 'capacite')::integer = 6,
                     'forme de la ligne (creneaux, fuseau, genre mixte, sans enseignant)');
  -- Erreurs de parametre : 22023.
  FOREACH v_msg IN ARRAY ARRAY['vue', 'tri', 'filtre_cle', 'filtre_type', 'filtre_jour', 'filtre_uuid', 'curseur', 'filtre_objet'] LOOP
    BEGIN
      IF v_msg = 'vue' THEN PERFORM public.lister_classes('nimporte');
      ELSIF v_msg = 'tri' THEN PERFORM public.lister_classes('toutes', NULL, '{}', 'taille');
      ELSIF v_msg = 'filtre_cle' THEN PERFORM public.lister_classes('toutes', NULL, '{"x":1}');
      ELSIF v_msg = 'filtre_type' THEN PERFORM public.lister_classes('toutes', NULL, '{"type":"robot"}');
      ELSIF v_msg = 'filtre_jour' THEN PERFORM public.lister_classes('toutes', NULL, '{"jour":9}');
      ELSIF v_msg = 'filtre_uuid' THEN PERFORM public.lister_classes('toutes', NULL, '{"enseignant":"pas-un-uuid"}');
      ELSIF v_msg = 'curseur' THEN PERFORM public.lister_classes('toutes', NULL, '{}', 'nom', 'pas-un-curseur');
      ELSE PERFORM public.lister_classes('toutes', NULL, '[]');
      END IF;
      RAISE EXCEPTION 'CL-S2 ROUGE : le parametre % est accepte', v_msg;
    EXCEPTION WHEN invalid_parameter_value THEN NULL;
    END;
  END LOOP;
  RESET ROLE;
  RAISE NOTICE 'CL-S2 OK B2 : vues, compteurs, onze filtres et recherches, forme de la ligne, huit erreurs de parametre en 22023';
END
$b$;
ROLLBACK;

-- ============================================================================ C. Curseur
BEGIN;
SELECT pg_temp.depart();
DO $c$
DECLARE
  v_admin uuid; v_r jsonb; v_cur text; v_ids uuid[] := '{}'; v_vus uuid[] := '{}'; i integer; v_total integer; v_tri text;
  v_page integer := 0; v_nouvelle uuid; v_ligne jsonb; v_tous uuid[];
BEGIN
  v_admin := pg_temp.admin();
  FOR i IN 1 .. 11 LOOP
    v_ids := v_ids || pg_temp.mk_classe('C classe ' || lpad(i::text, 2, '0'), 'enfant', 'femmes', 'francais', 'lecture_lente',
                                         ARRAY[1 + i % 7], ARRAY[8 + i % 5], 'Europe/Paris', 5, NULL, false, i);
  END LOOP;
  FOREACH v_tri IN ARRAY ARRAY['nom', 'horaire', 'creation'] LOOP
    v_vus := '{}'; v_cur := NULL; v_page := 0;
    LOOP
      v_r := public.lister_classes('toutes', 'classe', '{}', v_tri, v_cur, 3);
      v_page := v_page + 1;
      v_total := (v_r ->> 'total')::integer;
      FOR v_ligne IN SELECT x FROM pg_catalog.jsonb_array_elements(v_r -> 'lignes') x LOOP
        v_vus := v_vus || (v_ligne ->> 'id')::uuid;
      END LOOP;
      v_cur := v_r ->> 'suivant';
      EXIT WHEN v_cur IS NULL;
      -- Une classe creee entre deux pages ne perd ni ne double aucune ligne (elle arrive apres ou avant, jamais deux fois).
      IF v_page = 2 AND v_tri = 'nom' THEN
        v_nouvelle := pg_temp.mk_classe('C classe 00 nouvelle', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[8], 'Europe/Paris', 5, NULL, false, 99);
      END IF;
      PERFORM pg_temp.ok(v_page < 40, 'le curseur avance');
    END LOOP;
    PERFORM pg_temp.ok(v_total >= 11, 'total conforme (' || v_tri || ')');
    PERFORM pg_temp.ok((SELECT pg_catalog.count(DISTINCT x) FROM pg_catalog.unnest(v_vus) x) = pg_catalog.cardinality(v_vus),
                       'aucune ligne doublee (' || v_tri || ')');
    PERFORM pg_temp.ok(v_ids <@ v_vus, 'aucune ligne perdue (' || v_tri || ')');
  END LOOP;
  -- Sans changement entre les pages : le total est constant et le parcours rend exactement le total.
  v_vus := '{}'; v_cur := NULL;
  LOOP
    v_r := public.lister_classes('toutes', NULL, '{}', 'nom', v_cur, 4);
    FOR v_ligne IN SELECT x FROM pg_catalog.jsonb_array_elements(v_r -> 'lignes') x LOOP
      v_vus := v_vus || (v_ligne ->> 'id')::uuid;
    END LOOP;
    v_cur := v_r ->> 'suivant';
    EXIT WHEN v_cur IS NULL;
  END LOOP;
  PERFORM pg_temp.ok(pg_catalog.cardinality(v_vus) = (public.lister_classes('toutes', NULL, '{}', 'nom', NULL, 100) ->> 'total')::integer,
                     'le parcours rend exactement le total');
  -- L'ordre par nom est l'ordre des noms.
  v_r := public.lister_classes('toutes', 'classe', '{}', 'nom', NULL, 100);
  PERFORM pg_temp.ok((SELECT pg_catalog.array_agg(x ->> 'libelle' ORDER BY o) FROM pg_catalog.jsonb_array_elements(v_r -> 'lignes') WITH ORDINALITY q(x, o))
                     = (SELECT pg_catalog.array_agg(x ->> 'libelle' ORDER BY private.cand_normaliser(x ->> 'libelle'), (x ->> 'numero')::integer)
                          FROM pg_catalog.jsonb_array_elements(v_r -> 'lignes') x), 'tri par nom');
  RAISE NOTICE 'CL-S2 OK C : curseur stable en trois tris (aucune ligne perdue ni doublee, meme avec une classe creee entre deux pages)';
END
$c$;
ROLLBACK;

-- ============================================================================ D. Vue « par horaire » : parite avec le pilotage
BEGIN;
SELECT pg_temp.depart();
DO $d$
DECLARE
  v_admin uuid; v_p jsonb; v_h jsonb; v_cur text; v_lignes jsonb := '[]'::jsonb; v_r jsonb; t uuid; l jsonb; m jsonb; v_n integer := 0;
  e uuid;
BEGIN
  v_admin := pg_temp.admin();
  t := pg_temp.mk_ens('female', ARRAY['francais']);
  PERFORM pg_temp.mk_dispo(t, ARRAY[1], ARRAY[18]);
  PERFORM pg_temp.mk_classe('D 1', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, NULL);
  PERFORM pg_temp.mk_classe('D 2', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, NULL);
  PERFORM pg_temp.mk_classe('D 3', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, NULL);
  PERFORM pg_temp.mk_classe('D 4', 'adulte', 'indetermine', 'francais', 'lecture_lente', ARRAY[3], ARRAY[20], 'Europe/Paris', 6, NULL);
  PERFORM pg_temp.mk_classe('D 5', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[5], ARRAY[9], 'Europe/Paris', 5, t);
  e := pg_temp.eleve_e();
  v_p := public.pilotage_admin_page(1, 100, NULL, NULL, NULL, NULL, NULL);
  v_cur := NULL;
  LOOP
    v_r := public.lister_classes('par_horaire', NULL, '{}', 'nom', v_cur, 2);
    v_lignes := v_lignes || (v_r -> 'lignes');
    v_cur := v_r ->> 'suivant';
    EXIT WHEN v_cur IS NULL;
  END LOOP;
  v_h := public.lister_classes('par_horaire', NULL, '{}', 'nom', NULL, 100);
  PERFORM pg_temp.ok(jsonb_array_length(v_lignes) = jsonb_array_length(v_p -> 'lignes') AND (v_h ->> 'total')::integer = (v_p ->> 'total')::integer,
                     'meme nombre de lignes que le pilotage (curseur de taille 2 compris)');
  FOR l IN SELECT x FROM pg_catalog.jsonb_array_elements(v_p -> 'lignes') x LOOP
    SELECT x INTO m FROM pg_catalog.jsonb_array_elements(v_lignes) x WHERE x ->> 'id' = l ->> 'id';
    PERFORM pg_temp.ok(m IS NOT NULL
      AND (m ->> 'classes') = (l ->> 'classes') AND (m ->> 'effectif') = (l ->> 'effectif') AND (m ->> 'capacite') = (l ->> 'capacite')
      AND (m ->> 'classesSousMinimum') = (l ->> 'classes_sous_minimum') AND (m ->> 'classesSansEnseignant') = (l ->> 'classes_attente_enseignant')
      AND (m ->> 'demandesEnAttente') = (l ->> 'demandes_en_attente')
      AND (SELECT pg_catalog.jsonb_agg(jsonb_build_object('genre', g ->> 'genre', 'libres', g -> 'libres', 'manquants', g -> 'manquants') ORDER BY g ->> 'genre')
             FROM pg_catalog.jsonb_array_elements(m -> 'parGenre') g)
          = (SELECT pg_catalog.jsonb_agg(jsonb_build_object('genre', g ->> 'genre', 'libres', g -> 'libres', 'manquants', g -> 'manquants') ORDER BY g ->> 'genre')
               FROM pg_catalog.jsonb_array_elements(l -> 'par_genre') g),
      'ligne du pilotage ' || (l ->> 'id') || ' differente');
    v_n := v_n + 1;
  END LOOP;
  PERFORM pg_temp.ok((v_h -> 'resume' ->> 'enseignantsManquants') = (v_p -> 'resume' ->> 'enseignants_manquants')
                     AND (v_h -> 'resume' ->> 'enseignantsLibres') = (v_p -> 'resume' ->> 'enseignants_libres')
                     AND (v_h -> 'resume' ->> 'demandesEnAttente') = (v_p -> 'resume' ->> 'demandes_en_attente'), 'resume identique');
  PERFORM pg_temp.ok((v_h -> 'compteurs' ->> 'penurie') = (v_p -> 'compteurs' ->> 'penurie'), 'compteur de penurie identique');
  -- L'ordre : penurie d'abord. Filtre par signal.
  PERFORM pg_temp.ok((v_h -> 'lignes' -> 0 ->> 'penurie')::boolean, 'la penurie vient en premier');
  v_r := public.lister_classes('par_horaire', NULL, '{"signal":"penurie"}');
  PERFORM pg_temp.ok((SELECT pg_catalog.bool_and((x ->> 'penurie')::boolean) FROM pg_catalog.jsonb_array_elements(v_r -> 'lignes') x), 'filtre signal penurie');
  v_r := public.lister_classes('par_horaire', NULL, '{"type":"adulte"}');
  PERFORM pg_temp.ok((SELECT pg_catalog.bool_and(x ->> 'type' = 'adulte') FROM pg_catalog.jsonb_array_elements(v_r -> 'lignes') x), 'filtre type');
  RAISE NOTICE 'CL-S2 OK D : la vue par horaire rend, ligne a ligne, ce que rend pilotage_admin_page (% horaires comparés)', v_n;
END
$d$;
ROLLBACK;

-- ============================================================================ E. dossier_classe
BEGIN;
SELECT pg_temp.depart();
DO $e$
DECLARE
  v_admin uuid; v_asso uuid; v_asso2 uuid; t uuid; c uuid; r jsonb; e1 uuid; e2 uuid; s1 uuid; s2 uuid; s3 uuid; sr uuid; v_f uuid; v_ph text;
BEGIN
  v_admin := pg_temp.admin();
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  c := pg_temp.mk_classe('E dossier', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3], ARRAY[18, 19], 'Europe/Paris', 5, t);
  e1 := pg_temp.mk_eleve('Premiere', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  v_f := pg_temp.foyer_de(e1);
  e2 := pg_temp.mk_eleve('Seconde', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', NULL, false);
  PERFORM pg_temp.membre(c, e1);
  PERFORM pg_temp.membre(c, e2);
  s1 := pg_temp.mk_session(c, t, now() - interval '9 days', 60, 'ended');
  s2 := pg_temp.mk_session(c, t, now() - interval '5 days', 60, 'ended');
  s3 := pg_temp.mk_session(c, t, now() + interval '2 days', 60, 'planned');
  sr := pg_temp.mk_session(c, t, now() - interval '1 day', 60, 'teacher_absent');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.session_events (session_id, profile_id, event_type, source) VALUES (s1, e1, 'joined', 'livekit_webhook'), (s2, e1, 'joined', 'livekit_webhook');
  INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id) VALUES (sr, c, t);
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.mk_remplacement(s2, t, pg_temp.mk_ens('female', ARRAY['francais']));

  v_ph := private.ge_phase(e1, private.ge_jour());
  PERFORM pg_temp.agir(v_admin, 'admin');
  SET LOCAL ROLE authenticated;
  r := public.dossier_classe(c);
  PERFORM pg_temp.ok(r -> 'classe' ->> 'id' = c::text AND r -> 'classe' ->> 'phase' = 'active', 'dossier : la classe et sa phase');
  PERFORM pg_temp.ok(jsonb_array_length(r -> 'eleves') = 2, 'dossier : deux eleves');
  PERFORM pg_temp.ok((SELECT x ->> 'prenom' FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x WHERE x ->> 'id' = e1::text) = 'Premiere'
                     AND (SELECT (x ->> 'photo')::boolean FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x WHERE x ->> 'id' = e1::text)
                     AND NOT (SELECT (x ->> 'photo')::boolean FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x WHERE x ->> 'id' = e2::text),
                     'dossier : prenom (direction), photo pour la regle unique');
  PERFORM pg_temp.ok((SELECT x -> 'famille' ->> 'id' FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x WHERE x ->> 'id' = e1::text) = v_f::text
                     AND (SELECT x ->> 'phase' FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x WHERE x ->> 'id' = e1::text) = v_ph,
                     'dossier : marque de famille et phase de l''eleve');
  PERFORM pg_temp.ok((SELECT jsonb_array_length(x -> 'presences') FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x WHERE x ->> 'id' = e1::text) = 2
                     AND (SELECT x -> 'presences' -> 0 ->> 'etat' FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x WHERE x ->> 'id' = e1::text) = 'presente'
                     AND (SELECT x -> 'presences' -> 0 ->> 'etat' FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x WHERE x ->> 'id' = e2::text) = 'absente',
                     'dossier : presences des dernieres seances tenues (presente, absente)');
  PERFORM pg_temp.ok(r -> 'enseignant' ->> 'id' = t::text AND (r -> 'enseignant' ->> 'recrute')::boolean AND (r -> 'enseignant' ->> 'classes')::integer = 1
                     AND (r -> 'enseignant' ->> 'classesMax')::integer >= 1 AND r -> 'enseignant' ->> 'prochaineSeance' IS NOT NULL
                     AND jsonb_array_length(r -> 'enseignant' -> 'remplacements') = 1, 'dossier : enseignant, charge, prochaine seance, remplacements');
  PERFORM pg_temp.ok(jsonb_array_length(r -> 'seances' -> 'aReprogrammer') = 1 AND jsonb_array_length(r -> 'seances' -> 'aVenir') = 1
                     AND jsonb_array_length(r -> 'seances' -> 'passees') >= 3
                     AND (SELECT (x ->> 'remplace')::boolean FROM pg_catalog.jsonb_array_elements(r -> 'seances' -> 'passees') x WHERE x ->> 'id' = s2::text)
                     AND (SELECT (x ->> 'presents')::integer FROM pg_catalog.jsonb_array_elements(r -> 'seances' -> 'passees') x WHERE x ->> 'id' = s1::text) = 1,
                     'dossier : seances a reprogrammer, a venir, passees (presents, remplacee)');
  PERFORM pg_temp.ok(r -> 'reglages' ->> 'capacite' = '5' AND r -> 'reglages' ->> 'nom' = (SELECT libelle FROM public.groupes WHERE id = c)
                     AND (r -> 'droits' ->> 'gerer')::boolean AND (r -> 'droits' ->> 'placer')::boolean AND (r -> 'droits' ->> 'voirEleves')::boolean,
                     'dossier : reglages et droits de la direction');
  PERFORM pg_temp.ok(jsonb_typeof(r -> 'journal' -> 'gestes') = 'array' AND jsonb_typeof(r -> 'journal' -> 'mouvements') = 'array'
                     AND jsonb_typeof(r -> 'demandes' -> 'choixFamilles') = 'array', 'dossier : journal et demandes presents');
  PERFORM pg_temp.ok(public.dossier_classe(gen_random_uuid()) IS NULL AND public.dossier_classe(NULL) IS NULL, 'dossier : classe inconnue ou nulle rend NULL');
  RESET ROLE;
  -- Collaborateur sans eleves.voir : classes.voir seul, les noms des eleves sont masques.
  v_asso := pg_temp.mk_personne('associe', 'Collab');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
  VALUES (v_asso, 'eleves.voir', 'retiree', v_admin, 'fixture', gen_random_uuid());
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.agir(v_asso, 'associe');
  SET LOCAL ROLE authenticated;
  r := public.dossier_classe(c);
  RESET ROLE;
  PERFORM pg_temp.ok(r IS NOT NULL AND NOT (r -> 'droits' ->> 'voirEleves')::boolean
                     AND (SELECT pg_catalog.bool_and(x -> 'prenom' = 'null'::jsonb AND x -> 'nom' = 'null'::jsonb AND x -> 'famille' ->> 'nom' IS NULL)
                            FROM pg_catalog.jsonb_array_elements(r -> 'eleves') x),
                     'sans eleves.voir : les noms des eleves et des familles ne sortent pas');
  RAISE NOTICE 'CL-S2 OK E : le dossier rend ses neuf sections ; refus anon et enseignant (B) ; classe inconnue : NULL ; noms masques sans eleves.voir';
END
$e$;
ROLLBACK;

-- ============================================================================ F. Compteurs de la barre
BEGIN;
SELECT pg_temp.depart();
DO $f$
DECLARE
  v_admin uuid; v_avant jsonb; v_apres jsonb; t uuid; c uuid; s uuid; e uuid; v_asso uuid;
BEGIN
  v_admin := pg_temp.admin();
  PERFORM pg_temp.agir(v_admin, 'admin');
  v_avant := public.compteurs_gestion_eleves() -> 'classes';
  PERFORM pg_temp.ok(v_avant IS NOT NULL AND v_avant ->> 'aOuvrir' IS NOT NULL AND v_avant ->> 'seancesReportees' IS NOT NULL
                     AND v_avant ->> 'aSurveiller' IS NOT NULL AND v_avant ->> 'remplacementsNonPourvus' IS NOT NULL
                     AND v_avant ->> 'creneauxBrouillon' IS NOT NULL, 'compteurs Classes : plus aucun NULL');
  t := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('F classe', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, NULL);
  s := pg_temp.mk_session(c, t, now() - interval '2 days', 60, 'teacher_absent');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id) VALUES (s, c, t);
  PERFORM set_config('session_replication_role', 'origin', true);
  e := pg_temp.eleve_e();
  s := pg_temp.mk_session(c, t, now() + interval '3 days', 60, 'planned');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence)
  VALUES (s, 'absence_declaree', t, t, gen_random_uuid());
  INSERT INTO public.offres_horaires (id, etat, type_public, langue_code, fuseau_iana, jours, heure_locale, duree_minutes)
  VALUES (gen_random_uuid(), 'brouillon', 'enfant', 'francais', 'Europe/Paris', ARRAY[1, 3, 5]::smallint[], 18, 60);
  PERFORM set_config('session_replication_role', 'origin', true);
  v_apres := public.compteurs_gestion_eleves() -> 'classes';
  PERFORM pg_temp.ok((v_apres ->> 'aOuvrir')::integer = (v_avant ->> 'aOuvrir')::integer + 1, 'aOuvrir : +1 pour une demande d''horaire envoyee');
  PERFORM pg_temp.ok((v_apres ->> 'seancesReportees')::integer = (v_avant ->> 'seancesReportees')::integer + 1, 'seancesReportees : +1');
  PERFORM pg_temp.ok((v_apres ->> 'remplacementsNonPourvus')::integer = (v_avant ->> 'remplacementsNonPourvus')::integer + 1, 'remplacementsNonPourvus : +1');
  PERFORM pg_temp.ok((v_apres ->> 'aSurveiller')::integer >= (v_avant ->> 'aSurveiller')::integer + 1, 'aSurveiller : la classe sans enseignant s''ajoute');
  PERFORM pg_temp.ok((v_apres ->> 'creneauxBrouillon')::integer = (v_avant ->> 'creneauxBrouillon')::integer + 1, 'creneauxBrouillon : +1');
  PERFORM pg_temp.ok((v_apres ->> 'seancesReportees')::integer = (SELECT pg_catalog.jsonb_array_length(public.lister_seances_reportees())),
                     'seancesReportees = la longueur de lister_seances_reportees');
  PERFORM pg_temp.ok((v_apres ->> 'aSurveiller')::integer = (public.lister_classes('a_surveiller') ->> 'total')::integer
                     AND (v_apres ->> 'aSurveiller')::integer = (public.lister_classes('toutes') -> 'compteurs' ->> 'aSurveiller')::integer,
                     'aSurveiller = le total de la vue a_surveiller');
  -- Sans classes.voir : les compteurs de la rubrique sont NULL ; les autres rubriques gardent leurs droits.
  v_asso := pg_temp.mk_personne('associe', 'Collab');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle) VALUES (v_asso, 'classes.voir', 'retiree', v_admin, 'fixture', gen_random_uuid());
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.agir(v_asso, 'associe');
  v_apres := public.compteurs_gestion_eleves();
  PERFORM pg_temp.ok(v_apres -> 'classes' = 'null'::jsonb AND v_apres -> 'eleves' <> 'null'::jsonb, 'sans classes.voir : classes = null, eleves gardes');
  RAISE NOTICE 'CL-S2 OK F : compteurs Classes remplis (aOuvrir, seancesReportees, aSurveiller, remplacementsNonPourvus, creneauxBrouillon), justes, null sans classes.voir';
END
$f$;
ROLLBACK;

-- ============================================================================ G. Moteur inverse
BEGIN;
SELECT pg_temp.depart();
DO $g$
DECLARE
  v_admin uuid; v_asso uuid; v_ens uuid; t uuid; c uuid; c2 uuid; c3 uuid; ce uuid; r jsonb; r2 jsonb; l jsonb; l2 jsonb;
  f1 uuid; f2 uuid; f3 uuid; f4 uuid; f5 uuid; ad uuid; gar uuid; v_n integer := 0; v_cur text; v_vus text[] := '{}'; v_page jsonb;
  x jsonb; e uuid;
BEGIN
  v_admin := pg_temp.admin();
  v_asso := pg_temp.mk_personne('associe', 'Collab');
  v_ens := pg_temp.mk_personne('teacher', 'Ens');
  t := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('G cible', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, t);
  PERFORM pg_temp.remplir(c, 3, 'female', 'enfant_6_9');
  c2 := pg_temp.mk_classe('G autre', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2, 4], ARRAY[18, 18], 'Europe/Paris', 5, t);
  PERFORM pg_temp.remplir(c2, 1, 'female', 'enfant_6_9');
  c3 := pg_temp.mk_classe('G garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, NULL);
  ce := pg_temp.mk_classe('G pleine', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 1, t);
  PERFORM pg_temp.remplir(ce, 1);
  f1 := pg_temp.fille('Fille Un');                                                        -- meme voeu, meme tranche
  f2 := pg_temp.fille('Fille Deux', NULL, 'enfant_10_13', 'debut_lettres', interval '3 days');  -- tranche et niveau eloignes
  f3 := pg_temp.fille('Fille Trois', NULL, 'enfant_6_9', 'lecture_lente', interval '2 days', ARRAY[2], ARRAY[10]); -- horaire sans rapport
  f4 := pg_temp.eleve_e(NULL, false);                                                      -- sans photo : prerequis
  f5 := pg_temp.fille('Garcon Un', NULL, 'enfant_6_9', 'lecture_lente', NULL, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'male');  -- genre
  ad := pg_temp.mk_eleve('Adulte', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente');   -- public ecarte avant le coeur
  PERFORM pg_temp.mk_demande(ad, ARRAY[1], ARRAY[18], 'Europe/Paris', 'adulte', 'francais', 'lecture_lente');
  gar := pg_temp.mk_eleve('Deja', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.membre(c2, gar);                                                         -- deja en classe : jamais propose

  PERFORM pg_temp.agir(v_admin, 'admin');
  -- Refus.
  BEGIN SET LOCAL ROLE anon; PERFORM public.eleves_conseilles_classe(c); RESET ROLE; RAISE EXCEPTION 'CL-S2 ROUGE : anon appelle le moteur inverse';
  EXCEPTION WHEN insufficient_privilege THEN RESET ROLE; END;
  PERFORM pg_temp.agir(v_ens, 'teacher');
  BEGIN SET LOCAL ROLE authenticated; PERFORM public.eleves_conseilles_classe(c); RESET ROLE; RAISE EXCEPTION 'CL-S2 ROUGE : un enseignant appelle le moteur inverse';
  EXCEPTION WHEN insufficient_privilege THEN RESET ROLE; END;
  PERFORM pg_temp.agir(v_admin, 'admin');
  SET LOCAL ROLE authenticated;
  FOREACH x IN ARRAY ARRAY['{"balayage":0}', '{"balayage":201}', '{"bandes":["autre"]}', '{"inconnue":1}', '[]']::jsonb[] LOOP
    BEGIN PERFORM public.eleves_conseilles_classe(c, x); RAISE EXCEPTION 'CL-S2 ROUGE : options % acceptees', x;
    EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  END LOOP;
  BEGIN PERFORM public.eleves_conseilles_classe(c, '{}', 'pas-un-curseur'); RAISE EXCEPTION 'CL-S2 ROUGE : curseur illisible accepte';
  EXCEPTION WHEN OTHERS THEN IF SQLSTATE NOT IN ('P0001', '22023') THEN RAISE; END IF; END;
  BEGIN PERFORM public.eleves_conseilles_classe(c, '{}', NULL, 0); RAISE EXCEPTION 'CL-S2 ROUGE : taille 0 acceptee';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  PERFORM pg_temp.ok(public.eleves_conseilles_classe(gen_random_uuid()) IS NULL, 'classe inconnue : NULL');
  RESET ROLE;
  RAISE NOTICE 'CL-S2 OK G1 : refus anon et enseignant, options invalides en 22023, classe inconnue NULL';

  SET LOCAL ROLE authenticated;
  r := public.eleves_conseilles_classe(c, '{}', NULL, 50);
  RESET ROLE;
  -- Parite : la ligne d'un eleve pour cette classe = la ligne de la classe dans classes_conseillees(eleve).
  FOREACH e IN ARRAY ARRAY[f1, f2, f3, f4, f5] LOOP
    SELECT z INTO l FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = e::text;
    PERFORM pg_temp.ok(l IS NOT NULL, 'l''eleve ' || e::text || ' est propose avec sa ligne');
    r2 := public.classes_conseillees(e, NULL, 'placement', '{}', NULL, 50);
    SELECT z INTO l2 FROM pg_catalog.jsonb_array_elements(r2 -> 'lignes') z WHERE z ->> 'classe_id' = c::text;
    PERFORM pg_temp.ok(l2 IS NOT NULL, 'classes_conseillees rend la classe pour ' || e::text);
    PERFORM pg_temp.ok(l ->> 'bande' = l2 ->> 'bande' AND l -> 'score' = l2 -> 'score' AND l -> 'completude' = l2 -> 'completude'
                       AND l -> 'blocages' = l2 -> 'blocages' AND l -> 'reserves' = l2 -> 'reserves' AND l -> 'raisons' = l2 -> 'raisons'
                       AND (l -> 'prerequis') = (r2 -> 'sujet' -> 'prerequis')
                       AND (l ->> 'placementPossible')::boolean = (r2 -> 'sujet' ->> 'placement_possible')::boolean,
                       'parite du moteur inverse avec classes_conseillees pour ' || e::text || ' : ' || (l ->> 'bande') || ' / ' || (l2 ->> 'bande'));
    v_n := v_n + 1;
  END LOOP;
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' IN (ad::text, gar::text)),
                     'un adulte (public ecarte) et un eleve deja en classe ne sont jamais proposes');
  PERFORM pg_temp.ok((r -> 'meta' ->> 'ecartesParPublic')::integer >= 1 AND NOT (r -> 'meta' ->> 'tronque')::boolean, 'meta : public ecarte compte, non tronque');
  -- Les bandes, l'ordre, les cas.
  PERFORM pg_temp.ok((SELECT z ->> 'bande' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f4::text) = 'conseille'
                     AND (SELECT z ->> 'bande' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f1::text) = 'conseille'
                     AND (SELECT z ->> 'bande' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f3::text) = 'possible'
                     AND (SELECT z -> 'reserves' -> 0 ->> 'code' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f3::text) = 'HORAIRE_SANS_RAPPORT'
                     AND (SELECT z ->> 'bande' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f2::text) = 'possible',
                     'voeu complet et voeu proche : conseillees ; horaire sans rapport et tranche eloignee : possibles');
  PERFORM pg_temp.ok((SELECT z ->> 'bande' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f5::text) = 'ne_convient_pas'
                     AND (SELECT z -> 'blocages' -> 0 ->> 'code' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f5::text) = 'GENRE_INCOMPATIBLE',
                     'un garcon : ne convient pas (GENRE_INCOMPATIBLE)');
  PERFORM pg_temp.ok((SELECT z -> 'prerequis' -> 0 ->> 'code' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f4::text) = 'PHOTO_ENFANT_MANQUANTE'
                     AND NOT (SELECT (z ->> 'placementPossible')::boolean FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z WHERE z -> 'eleve' ->> 'id' = f4::text),
                     'sans photo : prerequis PHOTO_ENFANT_MANQUANTE, placement impossible (meme regle que la porte)');
  PERFORM pg_temp.ok((SELECT z -> 'eleve' ->> 'id' FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z ORDER BY (z ->> 'rang')::integer LIMIT 1) = f4::text,
                     'le premier de la liste est un eleve conseille');
  PERFORM pg_temp.ok((SELECT pg_catalog.array_agg(z ->> 'bande' ORDER BY (z ->> 'rang')::integer) FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z)
                     = (SELECT pg_catalog.array_agg(b ORDER BY CASE b WHEN 'conseille' THEN 1 WHEN 'possible' THEN 2 ELSE 3 END)
                          FROM (SELECT z ->> 'bande' AS b FROM pg_catalog.jsonb_array_elements(r -> 'lignes') z) q), 'l''ordre suit les bandes');
  -- Bandes demandees, balayage borne, curseur.
  SET LOCAL ROLE authenticated;
  r2 := public.eleves_conseilles_classe(c, '{"bandes":["conseille"]}', NULL, 50);
  PERFORM pg_temp.ok((SELECT pg_catalog.bool_and(z ->> 'bande' = 'conseille') FROM pg_catalog.jsonb_array_elements(r2 -> 'lignes') z), 'option bandes');
  r2 := public.eleves_conseilles_classe(c, '{"balayage":2}', NULL, 50);
  PERFORM pg_temp.ok((r2 -> 'meta' ->> 'balayes')::integer <= 2 AND (r2 -> 'meta' ->> 'tronque')::boolean, 'balayage borne et dit tronque');
  v_cur := NULL;
  LOOP
    v_page := public.eleves_conseilles_classe(c, '{}', v_cur, 2);
    FOR l IN SELECT z FROM pg_catalog.jsonb_array_elements(v_page -> 'lignes') z LOOP v_vus := v_vus || (l -> 'eleve' ->> 'id'); END LOOP;
    v_cur := v_page -> 'page' ->> 'curseur_suivant';
    EXIT WHEN v_cur IS NULL;
  END LOOP;
  RESET ROLE;
  PERFORM pg_temp.ok(pg_catalog.cardinality(v_vus) = jsonb_array_length(r -> 'lignes') AND (SELECT pg_catalog.count(DISTINCT q) FROM pg_catalog.unnest(v_vus) q) = pg_catalog.cardinality(v_vus),
                     'curseur : toutes les lignes, sans doublon');
  -- Un reglage change entre deux pages : le curseur est periime.
  SET LOCAL ROLE authenticated;
  v_page := public.eleves_conseilles_classe(c, '{}', NULL, 2);
  RESET ROLE;
  PERFORM pg_temp.regler('moteur.note_neutre', '0.4'::jsonb);
  BEGIN
    SET LOCAL ROLE authenticated;
    PERFORM public.eleves_conseilles_classe(c, '{}', v_page -> 'page' ->> 'curseur_suivant', 2);
    RESET ROLE;
    RAISE EXCEPTION 'CL-S2 ROUGE : un curseur d''avant un changement de reglage est accepte';
  EXCEPTION WHEN SQLSTATE 'P0001' THEN RESET ROLE; END;
  -- Collaborateur : accepte, noms masques sans eleves.voir.
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle) VALUES (v_asso, 'eleves.voir', 'retiree', v_admin, 'fixture', gen_random_uuid());
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.agir(v_asso, 'associe');
  SET LOCAL ROLE authenticated;
  r2 := public.eleves_conseilles_classe(c);
  RESET ROLE;
  PERFORM pg_temp.ok(jsonb_array_length(r2 -> 'lignes') > 0 AND (SELECT pg_catalog.bool_and(z -> 'eleve' -> 'prenom' = 'null'::jsonb) FROM pg_catalog.jsonb_array_elements(r2 -> 'lignes') z),
                     'collaborateur sans eleves.voir : propositions sans noms');
  RAISE NOTICE 'CL-S2 OK G2 : parite du moteur inverse avec classes_conseillees sur % eleves (bande, score, completude, blocages, reserves, raisons, prerequis), public ecarte, bandes, balayage, curseur, curseur periime, noms masques', v_n;
END
$g$;
ROLLBACK;

-- ============================================================================ H. Mesures sur 500 classes
BEGIN;
SELECT pg_temp.depart();
DO $h$
DECLARE
  v_admin uuid; i integer; t uuid[]; c uuid; v_t0 timestamptz; v_ms numeric; r jsonb; v_c1 uuid; v_cur text; v_pages integer := 0;
  v_eleves uuid[] := '{}';
BEGIN
  v_admin := pg_temp.admin();
  FOR i IN 1 .. 20 LOOP t[i] := pg_temp.mk_ens(CASE WHEN i % 2 = 0 THEN 'male' ELSE 'female' END, ARRAY['francais']); END LOOP;
  FOR i IN 1 .. 500 LOOP
    c := pg_temp.mk_classe('H classe ' || lpad(i::text, 3, '0'), CASE WHEN i % 4 = 0 THEN 'adulte' ELSE 'enfant' END,
           CASE i % 3 WHEN 0 THEN 'hommes' WHEN 1 THEN 'femmes' ELSE 'indetermine' END, 'francais', 'lecture_lente',
           ARRAY[1 + i % 7, 1 + (i + 2) % 7], ARRAY[8 + i % 12, 8 + i % 12], 'Europe/Paris', 5, CASE WHEN i % 5 = 0 THEN NULL ELSE t[1 + i % 20] END, false, i);
    IF i % 2 = 0 THEN PERFORM pg_temp.remplir(c, 1 + i % 4, CASE i % 3 WHEN 0 THEN 'male' ELSE 'female' END); END IF;
    IF i = 250 THEN v_c1 := c; END IF;
  END LOOP;
  FOR i IN 1 .. 60 LOOP v_eleves := v_eleves || pg_temp.fille('Attente ' || i, NULL, 'enfant_6_9', 'lecture_lente', make_interval(mins => i)); END LOOP;
  PERFORM pg_temp.agir(v_admin, 'admin');
  SET LOCAL ROLE authenticated;

  v_t0 := clock_timestamp();
  r := public.lister_classes('ouvertes', NULL, '{}', 'nom', NULL, 50);
  v_ms := extract(milliseconds FROM clock_timestamp() - v_t0);
  RAISE NOTICE 'MESURE lister_classes(ouvertes, 50) sur 500 classes : % ms (total %)', round(v_ms, 1), r ->> 'total';
  v_t0 := clock_timestamp();
  r := public.lister_classes('toutes', 'classe', '{"type":"enfant","genre":"femmes"}', 'horaire', NULL, 50);
  RAISE NOTICE 'MESURE lister_classes(recherche + filtres, tri horaire) : % ms (total %)', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1), r ->> 'total';
  v_t0 := clock_timestamp();
  r := public.lister_classes('a_surveiller', NULL, '{}', 'nom', NULL, 50);
  RAISE NOTICE 'MESURE lister_classes(a_surveiller) : % ms (total %)', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1), r ->> 'total';
  v_t0 := clock_timestamp();
  LOOP
    r := public.lister_classes('toutes', NULL, '{}', 'nom', v_cur, 50);
    v_pages := v_pages + 1; v_cur := r ->> 'suivant'; EXIT WHEN v_cur IS NULL;
  END LOOP;
  RAISE NOTICE 'MESURE parcours complet par curseur de taille 50 : % pages en % ms', v_pages, round(extract(milliseconds FROM clock_timestamp() - v_t0), 1);
  v_t0 := clock_timestamp();
  r := public.lister_classes('par_horaire', NULL, '{}', 'nom', NULL, 50);
  RAISE NOTICE 'MESURE lister_classes(par_horaire) : % ms (total %)', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1), r ->> 'total';
  v_t0 := clock_timestamp();
  r := public.pilotage_admin_page(1, 50, NULL, NULL, NULL, NULL, NULL);
  RAISE NOTICE 'MESURE (reference) pilotage_admin_page : % ms (total %)', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1), r ->> 'total';
  v_t0 := clock_timestamp();
  r := public.dossier_classe(v_c1);
  RAISE NOTICE 'MESURE dossier_classe : % ms', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1);
  v_t0 := clock_timestamp();
  r := public.compteurs_gestion_eleves();
  RAISE NOTICE 'MESURE compteurs_gestion_eleves : % ms (aSurveiller %)', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1), r -> 'classes' ->> 'aSurveiller';
  v_t0 := clock_timestamp();
  r := public.eleves_conseilles_classe(v_c1, '{"balayage":10}', NULL, 20);
  RAISE NOTICE 'MESURE eleves_conseilles_classe (10 eleves balayes) : % ms (balayes %)', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1), r -> 'meta' ->> 'balayes';
  v_t0 := clock_timestamp();
  r := public.eleves_conseilles_classe(v_c1, '{"balayage":60}', NULL, 20);
  RAISE NOTICE 'MESURE eleves_conseilles_classe (60 eleves balayes) : % ms (balayes %)', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1), r -> 'meta' ->> 'balayes';
  v_t0 := clock_timestamp();
  r := public.classes_conseillees(v_eleves[1], NULL, 'placement', '{}', NULL, 50);
  RAISE NOTICE 'MESURE (reference) classes_conseillees pour un eleve : % ms', round(extract(milliseconds FROM clock_timestamp() - v_t0), 1);
  RESET ROLE;
END
$h$;
ROLLBACK;
