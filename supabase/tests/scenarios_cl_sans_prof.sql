-- CL-SANS-PROF : scenarios des migrations 20261210208000, 20261210208100 et 20261210208200.
--  A. Creer une classe sans enseignant : feuille de la direction (creer_classe_creneaux_admin) et geste creer_classe
--     (main, proposition) ; la classe est en_attente_enseignant, sans seance ; refus (collaborateur sans classes.gerer,
--     anon, enseignant, tuteur) ; l'enseignant donne reste verifie.
--  B. Placer a la main dans une classe sans enseignant : placer_eleve et ajouter_eleve_groupe ; refus sans la capacite.
--  C. A8 : aucune facture tant que la classe attend son premier enseignant ; un eleve d'une classe tenue est facture.
--  D. Affecter l'enseignant plus tard (changer_enseignant_classe) : les seances apparaissent, la classe devient
--     facturable, le premier mois ne compte aucun creneau d'avant l'affectation (notee par un declencheur) ; l'explication
--     du prorata montree a la famille dit les memes chiffres. Une classe nee avec son enseignant ne change pas.
--  E. La famille : classes_attente_enseignant_foyer (tuteur, eleve, refus) ; notification qui ouvre l'accueil.
--  F. Les chemins d'avant : avec enseignant, rien ne change ; droits.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule. Donnees fictives seulement.
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

CREATE FUNCTION pg_temp.ok(p_cond boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  IF NOT coalesce(p_cond, false) THEN RAISE EXCEPTION 'CL-SANS-PROF ROUGE : %', p_msg; END IF;
END $f$;
GRANT EXECUTE ON FUNCTION pg_temp.ok(boolean, text) TO PUBLIC;

-- Les revendications du jeton : role, et foyer quand il y en a un (app_household_id lit le jeton).
CREATE FUNCTION pg_temp.agir(p_uid uuid, p_role text, p_foyer uuid DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_uid, 'role', 'authenticated',
      'app_metadata', pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object('role', p_role, 'household_id', p_foyer)))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
END $f$;

CREATE FUNCTION pg_temp.mk_personne(p_role text, p_prenom text, p_foyer uuid DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $f$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(v);
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  VALUES (v, 'FXP' || pg_temp.alea(13), p_role::public.app_role, p_foyer, p_prenom, 'Fixture', 'active', 'female');
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $f$;

-- Un appel sous le role authenticated, au nom d'une personne ; rend la reponse.
CREATE FUNCTION pg_temp.geste(p_uid uuid, p_role text, p_sql text, p_foyer uuid DEFAULT NULL) RETURNS jsonb LANGUAGE plpgsql AS $f$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.agir(p_uid, p_role, p_foyer);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $f$;

-- Un appel qui doit etre refuse par 42501 : capacite absente sous authenticated, privilege absent sous anon.
CREATE FUNCTION pg_temp.refuse(p_uid uuid, p_role text, p_sql text, p_etiquette text) RETURNS void LANGUAGE plpgsql AS $f$
DECLARE v_passe boolean := false;
BEGIN
  PERFORM pg_temp.agir(p_uid, p_role);
  BEGIN
    EXECUTE CASE WHEN p_role = 'anon' THEN 'SET LOCAL ROLE anon' ELSE 'SET LOCAL ROLE authenticated' END;
    EXECUTE p_sql;
    v_passe := true;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN insufficient_privilege THEN
    EXECUTE 'RESET ROLE';
  END;
  IF v_passe THEN RAISE EXCEPTION 'CL-SANS-PROF ROUGE : % : l''appel aurait du etre refuse (42501)', p_etiquette; END IF;
END $f$;

CREATE FUNCTION pg_temp.accorder(p_profil uuid, p_capacite text, p_par uuid) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
  VALUES (p_profil, p_capacite, 'accordee', p_par, 'fixture', gen_random_uuid());
END $f$;

CREATE FUNCTION pg_temp.cx(p_cle text) RETURNS uuid LANGUAGE plpgsql AS $f$
DECLARE v uuid;
BEGIN SELECT id INTO v FROM cx WHERE cle = p_cle; RETURN v; END $f$;

CREATE FUNCTION pg_temp.f(p_modele text, VARIADIC p_args text[]) RETURNS text LANGUAGE plpgsql AS $f$
BEGIN RETURN pg_catalog.format(p_modele, VARIADIC p_args); END $f$;

CREATE FUNCTION pg_temp.seances(p_classe uuid) RETURNS integer LANGUAGE sql AS $f$
  SELECT count(*)::integer FROM public.sessions s WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL $f$;

BEGIN;
CREATE TEMP TABLE cx (cle text PRIMARY KEY, id uuid);
GRANT SELECT ON cx TO PUBLIC;

-- ============================================================================ Acteurs
DO $setup$
DECLARE
  v_admin uuid; v_b uuid; v_c uuid; v_ens uuid; v_tut uuid; v_foyer uuid; t1 uuid; t2 uuid;
BEGIN
  v_admin := pg_temp.admin();
  v_b := pg_temp.mk_personne('associe', 'Collab Defaut');        -- defauts : classes.placer oui, classes.gerer non
  v_c := pg_temp.mk_personne('associe', 'Collab Gerer');         -- classes.gerer accordee
  PERFORM pg_temp.accorder(v_c, 'classes.gerer', v_admin);
  v_ens := pg_temp.mk_personne('teacher', 'Enseignant');
  v_foyer := pg_temp.mk_foyer();
  v_tut := pg_temp.mk_personne('guardian', 'Tuteur', v_foyer);
  t1 := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  t2 := pg_temp.mk_ens('female', ARRAY['francais'], 'Controle');
  INSERT INTO cx VALUES ('admin', v_admin), ('b', v_b), ('c', v_c), ('ens', v_ens), ('tut', v_tut), ('foyer', v_foyer),
                        ('t1', t1), ('t2', t2);
  RAISE NOTICE 'CL-SANS-PROF OK 0 : acteurs';
END
$setup$;

-- ============================================================================ A. Creer sans enseignant
DO $a$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_c uuid := pg_temp.cx('c');
  v_ens uuid := pg_temp.cx('ens'); v_tut uuid := pg_temp.cx('tut'); t1 uuid := pg_temp.cx('t1');
  v_sql text; v_id uuid; v_g public.groupes; v_r jsonb; v_donnees jsonb; e1 uuid; e2 uuid; v_passe boolean;
BEGIN
  -- A1. La feuille de la direction, sans enseignant.
  v_sql := pg_temp.f('SELECT to_jsonb(public.creer_classe_creneaux_admin(NULL::uuid, %L, %L, NULL::smallint, %L, %L::jsonb, %L))',
    'enfant', 'CLSP feuille', 'Europe/Paris', '[{"jour":1,"heure":17,"duree":60},{"jour":4,"heure":17,"duree":60}]', 'femmes');
  PERFORM pg_temp.refuse(v_b, 'associe', v_sql, 'A1a feuille : collaborateur sans classes.gerer');
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'A1b feuille : anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'A1c feuille : enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'A1d feuille : tuteur');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.groupes WHERE libelle = 'CLSP feuille'), 'A1e aucun refus ne cree de classe');
  v_id := (pg_temp.geste(v_admin, 'admin', v_sql) #>> '{}')::uuid;
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_id;
  PERFORM pg_temp.ok(v_g.teacher_id IS NULL AND v_g.etat = 'en_attente_enseignant' AND v_g.genre_public = 'femmes'
                     AND v_g.seuil_max = 5 AND v_g.ended_at IS NULL, 'A1f feuille sans enseignant : classe en_attente_enseignant');
  PERFORM pg_temp.ok((SELECT count(*) FROM public.groupe_creneaux c WHERE c.groupe_id = v_id) = 2
                     AND (SELECT count(*) FROM public.groupe_creneaux c WHERE c.groupe_id = v_id AND c.duree_minutes = 60) = 2,
                     'A1g ses deux creneaux et leur duree');
  PERFORM pg_temp.ok(pg_temp.seances(v_id) = 0, 'A1h aucune seance sans enseignant');
  PERFORM pg_temp.ok(EXISTS (SELECT 1 FROM public.audit_logs a WHERE a.action = 'groupe_cree' AND a.row_id = v_id::text
                               AND a.payload -> 'teacher_id' = 'null'::jsonb), 'A1i audit groupe_cree, sans enseignant');
  INSERT INTO cx VALUES ('classe_feuille', v_id);

  -- A2. La feuille, avec l'identifiant d'un compte qui n'est pas enseignant (un tuteur) : refus inchange.
  v_passe := true;
  BEGIN
    PERFORM pg_temp.geste(v_admin, 'admin', pg_temp.f(
      'SELECT to_jsonb(public.creer_classe_creneaux_admin(%L::uuid, %L, %L, NULL::smallint, %L, %L::jsonb, %L))',
      v_tut::text, 'enfant', 'CLSP pas enseignant', 'Europe/Paris', '[{"jour":2,"heure":17,"duree":60}]', 'femmes'));
  EXCEPTION WHEN OTHERS THEN
    EXECUTE 'RESET ROLE';
    v_passe := false;
    PERFORM pg_temp.ok(SQLERRM = 'cet enseignant n''existe pas ou son compte n''est pas valide', 'A2a message inchange (' || SQLERRM || ')');
  END;
  PERFORM pg_temp.ok(NOT v_passe AND NOT EXISTS (SELECT 1 FROM public.groupes WHERE libelle = 'CLSP pas enseignant'),
                     'A2b un compte qui n''est pas enseignant reste refuse');

  -- A3. Le geste creer_classe, origine main, sans la cle enseignant.
  v_donnees := pg_catalog.jsonb_build_object('type_public', 'enfant', 'genre', 'femmes', 'langue', 'francais',
    'niveau', 'lecture_lente', 'libelle', 'CLSP geste', 'fuseau', 'Europe/Paris',
    'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 2, 'heure', 18, 'duree', 60)));
  v_sql := pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main', v_donnees::text,
                     'enseignant a venir', gen_random_uuid()::text);
  PERFORM pg_temp.refuse(v_b, 'associe', v_sql, 'A3a geste : collaborateur sans classes.gerer');
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'A3b geste : anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'A3c geste : enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'A3d geste : tuteur');
  v_r := pg_temp.geste(v_admin, 'admin', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait', 'A3e geste sans enseignant : fait (' || v_r::text || ')');
  PERFORM pg_temp.ok((v_r -> 'donnees' ->> 'attend_enseignant')::boolean, 'A3f la reponse dit que la classe attend son enseignant');
  v_id := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_id;
  PERFORM pg_temp.ok(v_g.teacher_id IS NULL AND v_g.etat = 'en_attente_enseignant' AND v_g.langue_code = 'francais'
                     AND v_g.niveau = 'lecture_lente', 'A3g en_attente_enseignant, langue et niveau poses');
  PERFORM pg_temp.ok(pg_temp.seances(v_id) = 0, 'A3h aucune seance');
  PERFORM pg_temp.ok((SELECT count(*) FROM private.ge_journal j WHERE j.geste = 'creer_classe' AND j.issue = 'fait'
                       AND j.cible_id = v_id) = 1, 'A3i une ligne au journal des gestes');
  INSERT INTO cx VALUES ('classe_geste', v_id);

  -- A4. Le collaborateur qui a classes.gerer cree aussi sans enseignant ; enseignant vide = absent.
  v_r := pg_temp.geste(v_c, 'associe', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           (v_donnees || '{"enseignant":"","libelle":"CLSP collab","creneaux":[{"jour":3,"heure":18,"duree":60}]}')::text,
           'enseignant a venir', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (v_r -> 'donnees' ->> 'attend_enseignant')::boolean,
                     'A4 collaborateur classes.gerer, enseignant vide : fait, la classe attend (' || v_r::text || ')');

  -- A5. Un enseignant donne qui n'est pas un uuid : parametre_invalide, comme avant.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           (v_donnees || '{"enseignant":"pas-un-uuid","libelle":"CLSP mauvais"}')::text, 'essai', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'parametre_invalide' AND v_r -> 'params' ->> 'champ' = 'enseignant'
                     AND NOT EXISTS (SELECT 1 FROM public.groupes WHERE libelle = 'CLSP mauvais'), 'A5 enseignant illisible : refuse');

  -- A6. Origine proposition, sans enseignant, avec deux eleves : la classe et ses deux eleves, sans seance.
  e1 := pg_temp.mk_eleve('Prop1', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  e2 := pg_temp.mk_eleve('Prop2', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'proposition',
           (v_donnees || pg_catalog.jsonb_build_object('libelle', 'CLSP proposition', 'eleves', pg_catalog.jsonb_build_array(e1, e2),
              'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 5, 'heure', 18, 'duree', 60))))::text,
           'proposition sans enseignant', gen_random_uuid()::text));
  v_id := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (v_r -> 'donnees' ->> 'attend_enseignant')::boolean
                     AND (SELECT count(*) FROM public.groupe_membres m WHERE m.groupe_id = v_id AND m.left_at IS NULL) = 2
                     AND pg_temp.seances(v_id) = 0, 'A6 proposition sans enseignant : deux eleves places, aucune seance (' || v_r::text || ')');
  INSERT INTO cx VALUES ('classe_prop', v_id), ('e1', e1), ('e2', e2);
  RAISE NOTICE 'CL-SANS-PROF OK A : creer une classe sans enseignant';
END
$a$;

-- ============================================================================ B. Placer a la main
DO $b$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_ens uuid := pg_temp.cx('ens');
  v_tut uuid := pg_temp.cx('tut'); v_foyer uuid := pg_temp.cx('foyer'); v_classe uuid := pg_temp.cx('classe_geste');
  e3 uuid; e4 uuid; v_r jsonb; v_sql text;
BEGIN
  e3 := pg_temp.mk_eleve('Place3', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  e4 := pg_temp.mk_eleve('Place4', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', v_foyer);
  -- La classe a ete creee "avant" (une classe nee dans la meme transaction ne notifie pas l'arrivee d'un eleve).
  UPDATE public.groupes SET created_at = pg_catalog.now() - interval '1 day' WHERE id = v_classe;

  -- B1. placer_eleve : refus sans la capacite (enseignant, tuteur, anon).
  v_sql := pg_temp.f('SELECT public.placer_eleve(%L::uuid, %L::uuid, %L, %L::uuid)', e3::text, v_classe::text,
                     'place en attendant l''enseignant', gen_random_uuid()::text);
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'B1a placer : enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'B1b placer : tuteur');
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'B1c placer : anon');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.student_id = e3), 'B1d aucun refus ne place');

  -- B2. Le collaborateur par defaut (classes.placer) place dans la classe sans enseignant.
  v_r := pg_temp.geste(v_b, 'associe', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait', 'B2 placer_eleve dans une classe sans enseignant : fait (' || v_r::text || ')');
  PERFORM pg_temp.ok(private.ge_placement_refus(e4, v_classe) = ARRAY[]::text[], 'B3 ge_placement_refus : aucune raison de refuser');

  -- B4. ajouter_eleve_groupe (l'ancienne porte de la fiche de classe).
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT to_jsonb(public.ajouter_eleve_groupe(%L::uuid, %L::uuid, %L))',
           v_classe::text, e4::text, 'place depuis la classe'));
  PERFORM pg_temp.ok(EXISTS (SELECT 1 FROM public.groupe_membres m WHERE m.groupe_id = v_classe AND m.student_id = e4 AND m.left_at IS NULL),
                     'B4 ajouter_eleve_groupe dans une classe sans enseignant');
  PERFORM pg_temp.ok(pg_temp.seances(v_classe) = 0, 'B5 toujours aucune seance');
  INSERT INTO cx VALUES ('e3', e3), ('e4', e4);
  RAISE NOTICE 'CL-SANS-PROF OK B : placer a la main';
END
$b$;

-- Les declencheurs de notification de classe sont differes (au COMMIT) : on les fait partir ici, pendant que la classe
-- n'a pas encore d'enseignant (E1 lit leur destination).
SET CONSTRAINTS ALL IMMEDIATE;
SET CONSTRAINTS ALL DEFERRED;

-- ============================================================================ C. A8 : aucune facture tant qu'elle attend
DO $c$
DECLARE
  v_classe uuid := pg_temp.cx('classe_geste'); e3 uuid := pg_temp.cx('e3'); e4 uuid := pg_temp.cx('e4');
  e1 uuid := pg_temp.cx('e1'); t2 uuid := pg_temp.cx('t2');
  v_mois date := private.fac_mois_courant(); v_tenue uuid; e5 uuid; v_res jsonb; v_emis boolean;
BEGIN
  PERFORM pg_temp.ok(private.cl_attend_premier_enseignant(v_classe), 'C1 la classe attend son premier enseignant');
  PERFORM pg_temp.ok(NOT private.cl_adhesion_facturable(e3, v_mois), 'C2 adhesion non facturable');
  PERFORM pg_temp.ok(NOT private.fac_emettre_facture(e3, v_mois, NULL), 'C3 fac_emettre_facture : rien a emettre');
  v_res := private.fac_emettre_factures_du_mois(v_mois, NULL);
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id IN (e1, e3, e4)),
                     'C4 emission du mois : aucune facture pour les eleves des classes sans enseignant (' || v_res::text || ')');

  -- C5. Controle : une classe tenue (enseignant, une seance passee) : son eleve est facture.
  v_tenue := pg_temp.mk_classe('CLSP tenue', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[16],
                               'Europe/Paris', 5, t2);
  PERFORM pg_temp.mk_session(v_tenue, t2, pg_catalog.now() - interval '20 days', 60, 'ended');
  e5 := pg_temp.mk_eleve('Tenue5', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.membre(v_tenue, e5);
  PERFORM pg_temp.ok(NOT private.cl_attend_premier_enseignant(v_tenue) AND private.cl_adhesion_facturable(e5, v_mois),
                     'C5a une classe avec enseignant : facturable');
  -- L'appel d'abord, puis la lecture : l'ordre d'evaluation d'un AND n'est pas garanti en SQL.
  v_emis := private.fac_emettre_facture(e5, v_mois, NULL);
  PERFORM pg_temp.ok(v_emis AND EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = e5 AND f.mois = v_mois),
                     'C5b l''eleve d''une classe avec enseignant est facture comme avant');

  -- C6. Une classe sans enseignant qui a deja tenu une seance (enseignant parti) n'attend pas son PREMIER enseignant.
  UPDATE public.groupes SET teacher_id = NULL, etat = 'en_attente_enseignant' WHERE id = v_tenue;
  PERFORM pg_temp.ok(NOT private.cl_attend_premier_enseignant(v_tenue), 'C6 enseignant parti apres une seance tenue : reste facturable');
  INSERT INTO cx VALUES ('e5', e5), ('tenue', v_tenue);
  RAISE NOTICE 'CL-SANS-PROF OK C : A8, aucune facture tant que la classe attend';
END
$c$;

-- ============================================================================ D. Affecter l'enseignant plus tard
DO $d$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_classe uuid := pg_temp.cx('classe_geste');
  e3 uuid := pg_temp.cx('e3'); e5 uuid := pg_temp.cx('e5'); t1 uuid := pg_temp.cx('t1');
  v_sql text; v_r jsonb; v_g public.groupes; v_premiere timestamptz; v_mois date; v_pol public.politiques_commerciales;
  v_calc jsonb; v_prorata jsonb; v_attendues integer; v_total integer; v_entree timestamptz; v_emis boolean;
  e7 uuid; v_quot uuid; v_t uuid; v_info jsonb;
BEGIN
  v_sql := pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', v_classe::text, t1::text,
                     'l''enseignante est trouvee', gen_random_uuid()::text);
  PERFORM pg_temp.refuse(v_b, 'associe', v_sql, 'D1 affecter : collaborateur sans classes.gerer');
  -- D1b. RESTES-CL R-07d (directeur, 01/12/2026 : "je dois pouvoir creer une classe sans prof"; 11/12/2026) : l'affectation
  -- d'une classe en attente n'exige plus de disponibilite declaree : elle est faite, et la reponse avertit (sansDisponibilite).
  -- Le cas est rejoue puis annule (sous-transaction) : la suite part de la classe qui attend toujours.
  BEGIN
    v_r := pg_temp.geste(v_admin, 'admin', v_sql);
    PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (v_r -> 'donnees' ->> 'sansDisponibilite')::boolean
                       AND (SELECT teacher_id = t1 AND etat = 'active' FROM public.groupes WHERE id = v_classe),
                       'D1b sans disponibilites declarees : affecte, avec l''avertissement (' || v_r::text || ')');
    RAISE EXCEPTION 'D1B_FIN';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'D1B_FIN' THEN RAISE; END IF;
  END;
  PERFORM pg_temp.ok((SELECT teacher_id IS NULL AND etat = 'en_attente_enseignant' FROM public.groupes WHERE id = v_classe),
                     'D1b annule : la classe attend toujours son enseignant');
  PERFORM pg_temp.mk_dispo(t1, ARRAY[2], ARRAY[18]);
  v_sql := pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', v_classe::text, t1::text,
                     'l''enseignante est trouvee', gen_random_uuid()::text);
  v_r := pg_temp.geste(v_admin, 'admin', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait', 'D2 changer_enseignant_classe : fait (' || v_r::text || ')');
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_classe;
  PERFORM pg_temp.ok(v_g.teacher_id = t1 AND v_g.etat = 'active', 'D3 la classe a son enseignant et devient active');
  PERFORM pg_temp.ok(pg_temp.seances(v_classe) > 0, 'D4 les seances apparaissent');
  PERFORM pg_temp.ok(NOT private.cl_attend_premier_enseignant(v_classe) AND private.cl_adhesion_facturable(e3, private.fac_mois_courant()),
                     'D5 la classe est facturable');

  -- D6. Facture emise des que la classe a son enseignant.
  v_emis := private.fac_emettre_facture(e3, private.fac_mois_courant(), NULL);
  PERFORM pg_temp.ok(v_emis AND EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = e3),
                     'D6 l''enseignant affecte : la facture est emise');

  -- D7. Le premier mois compte a partir de l'affectation de l'enseignante (ses seances naissent a ce moment), pas de
  -- l'entree de l'eleve. Une classe d'un creneau par jour, sans enseignant ; e7 y entre ; l'enseignante est affectee ;
  -- l'entree de e7 est reculee au premier du mois de l'affectation : les creneaux d'avant ne sont pas comptes.
  e7 := pg_temp.mk_eleve('Quotidien7', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'proposition',
           pg_catalog.jsonb_build_object('type_public', 'enfant', 'genre', 'femmes', 'langue', 'francais', 'libelle', 'CLSP quotidienne',
             'fuseau', 'Europe/Paris', 'eleves', pg_catalog.jsonb_build_array(e7),
             'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j, 'heure', 12, 'duree', 60))
                            FROM pg_catalog.generate_series(1, 7) j))::text,
           'classe de chaque jour', gen_random_uuid()::text));
  v_quot := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND pg_temp.seances(v_quot) = 0, 'D7a classe quotidienne sans enseignant (' || v_r::text || ')');
  v_t := pg_temp.mk_ens('female', ARRAY['francais'], 'Quotidienne');
  PERFORM pg_temp.mk_dispo(v_t, ARRAY[1, 2, 3, 4, 5, 6, 7], ARRAY[12, 12, 12, 12, 12, 12, 12]);
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)',
           v_quot::text, v_t::text, 'enseignante trouvee', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND pg_temp.seances(v_quot) > 0, 'D7b affectee : seances creees (' || v_r::text || ')');
  v_premiere := (SELECT a.affecte_le FROM private.cl_affectations_enseignant a WHERE a.groupe_id = v_quot);
  PERFORM pg_temp.ok(v_premiere IS NOT NULL
                     AND NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.groupe_id = v_quot AND s.started_at < v_premiere),
                     'D7b2 l''affectation est notee, et aucune seance de la classe n''est d''avant elle');
  v_mois := pg_catalog.date_trunc('month', v_premiere AT TIME ZONE private.bf1_fuseau_comptable())::date;
  PERFORM set_config('session_replication_role', 'replica', true);
  -- Le dernier jour du mois, apres midi, aucun creneau du mois ne reste : l'affectation se lit alors la veille.
  IF NOT EXISTS (SELECT 1 FROM private.rch_seances_mois(v_quot, v_mois) s WHERE s.debut >= v_premiere) THEN
    v_premiere := v_premiere - interval '1 day';
    UPDATE private.cl_affectations_enseignant SET affecte_le = v_premiere WHERE groupe_id = v_quot;
  END IF;
  UPDATE public.groupe_membres SET joined_at = (v_mois::timestamp AT TIME ZONE private.bf1_fuseau_comptable())
   WHERE groupe_id = v_quot AND student_id = e7;
  PERFORM set_config('session_replication_role', 'origin', true);
  SELECT count(*)::integer, (count(*) FILTER (WHERE s.debut >= v_premiere))::integer INTO v_total, v_attendues
    FROM private.rch_seances_mois(v_quot, v_mois) s;
  v_calc := private.fac_mensualite(e7, v_mois, private.fac_politique_au(v_mois), 1, true);
  SELECT l INTO v_prorata FROM pg_catalog.jsonb_array_elements(v_calc -> 'lignes') l WHERE l ->> 'nature' = 'prorata';
  PERFORM pg_temp.ok(v_attendues > 0 AND v_attendues <= v_total, 'D7c des creneaux a partir de l''affectation');
  IF v_attendues < v_total THEN
    -- Sans la retouche, l'entree reculee au premier du mois comptait tous les creneaux du mois (aucune ligne de prorata).
    PERFORM pg_temp.ok(v_prorata IS NOT NULL AND (v_prorata ->> 'seances_restantes')::integer = v_attendues
                       AND (v_prorata ->> 'seances_du_mois')::integer = v_total
                       AND v_prorata ->> 'entree_le' = pg_catalog.to_char((v_premiere AT TIME ZONE private.bf1_fuseau_comptable())::date, 'YYYY-MM-DD'),
                       'D7d prorata a partir de l''affectation (' || v_attendues || ' sur ' || v_total || ') : ' || v_calc::text);
    -- L'explication montree a la famille (rch_dette) dit le meme debut et les memes chiffres que la facture.
    v_info := private.rch_prorata_info(e7, v_mois);
    PERFORM pg_temp.ok(v_info ->> 'entreeLe' = v_prorata ->> 'entree_le'
                       AND (v_info ->> 'seancesRestantes')::integer = v_attendues
                       AND (v_info ->> 'seancesDuMois')::integer = v_total,
                       'D7e l''explication du prorata suit la facture (' || v_info::text || ')');
  ELSE
    -- L'affectation tombe avant le premier creneau de son mois : rien a retirer.
    PERFORM pg_temp.ok(v_prorata IS NULL, 'D7d affectation avant le premier creneau du mois : aucun prorata (' || v_calc::text || ')');
  END IF;

  -- D8. Classe avec enseignant des le depart (controle) : le debut reste l'entree de l'eleve.
  SELECT m.joined_at INTO v_entree FROM public.groupe_membres m WHERE m.student_id = e5 AND m.left_at IS NULL;
  v_mois := pg_catalog.date_trunc('month', v_entree AT TIME ZONE private.bf1_fuseau_comptable())::date;
  v_calc := private.fac_mensualite(e5, v_mois, private.fac_politique_au(v_mois), 1, true);
  SELECT l INTO v_prorata FROM pg_catalog.jsonb_array_elements(v_calc -> 'lignes') l WHERE l ->> 'nature' = 'prorata';
  PERFORM pg_temp.ok(v_prorata IS NULL OR v_prorata ->> 'entree_le'
                       = pg_catalog.to_char((v_entree AT TIME ZONE private.bf1_fuseau_comptable())::date, 'YYYY-MM-DD'),
                     'D8 classe deja tenue a l''entree : le prorata part de l''entree, comme avant (' || v_calc::text || ')');
  -- D8b. Une classe nee avec son enseignant n'a aucune date d'affectation notee : son calcul ne change pas, meme si
  -- l'entree de l'eleve precede sa premiere seance (cas du scenario paiement_famille, classes creees le jour meme).
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.cl_affectations_enseignant a
                                   JOIN public.groupe_membres m ON m.groupe_id = a.groupe_id
                                  WHERE m.student_id = e5 AND m.left_at IS NULL)
                     AND private.cl_debut_prorata(gen_random_uuid(), v_entree) = v_entree,
                     'D8b classe nee avec son enseignant : aucune affectation notee, le debut reste l''entree');
  RAISE NOTICE 'CL-SANS-PROF OK D : affecter l''enseignant plus tard';
END
$d$;

-- ============================================================================ E. La famille
DO $e$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_tut uuid := pg_temp.cx('tut'); v_foyer uuid := pg_temp.cx('foyer');
  v_ens uuid := pg_temp.cx('ens'); v_classe uuid := pg_temp.cx('classe_feuille'); e4 uuid := pg_temp.cx('e4');
  v_classe_geste uuid := pg_temp.cx('classe_geste'); e6 uuid; v_lignes jsonb; v_autre uuid; v_tut2 uuid;
BEGIN
  -- E1. La notification de l'arrivee de e4 (classe sans enseignant, B4 ; notifier_classe la dit classe_creee pour une
  -- famille qui decouvre la classe) ouvre l'accueil de la famille, pas /tuteur/classes/<id>.
  PERFORM pg_temp.ok(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = v_tut
                               AND n.evenement IN ('eleve_inscrit', 'classe_creee')
                               AND n.destination = '/tuteur' AND n.params ->> 'groupe_id' = v_classe_geste::text),
                     'E1 notification d''arrivee dans une classe sans enseignant : destination /tuteur ('
                     || coalesce((SELECT string_agg(n.evenement || ' ' || n.destination, ', ') FROM public.notifications n
                                   WHERE n.destinataire = v_tut), 'aucune') || ')');

  -- E2. Le tuteur lit la classe sans enseignant de son eleve : e6 est place dans la classe de la feuille.
  e6 := pg_temp.mk_eleve('Attente6', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', v_foyer);
  PERFORM pg_temp.membre(v_classe, e6);
  v_lignes := pg_temp.geste(v_tut, 'guardian',
    'SELECT coalesce(jsonb_agg(to_jsonb(x)), ''[]''::jsonb) FROM public.classes_attente_enseignant_foyer() x', v_foyer);
  PERFORM pg_temp.ok(pg_catalog.jsonb_array_length(v_lignes) = 1
                     AND v_lignes -> 0 ->> 'eleve_id' = e6::text AND v_lignes -> 0 ->> 'groupe_id' = v_classe::text
                     AND v_lignes -> 0 ->> 'libelle' = 'CLSP feuille'
                     AND pg_catalog.jsonb_array_length(v_lignes -> 0 -> 'creneaux') = 2
                     AND v_lignes -> 0 -> 'creneaux' -> 0 ->> 'prochaine' ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$',
                     'E2 le tuteur lit la classe sans enseignant (et pas celle qui a maintenant son enseignant) : ' || v_lignes::text);

  -- E3. L'eleve lui-meme (compte de l'eleve) la lit aussi.
  v_lignes := pg_temp.geste(e6, 'student',
    'SELECT coalesce(jsonb_agg(to_jsonb(x)), ''[]''::jsonb) FROM public.classes_attente_enseignant_foyer() x', v_foyer);
  PERFORM pg_temp.ok(pg_catalog.jsonb_array_length(v_lignes) = 1 AND v_lignes -> 0 ->> 'eleve_id' = e6::text, 'E3 l''eleve lit sa classe');

  -- E4. Un autre foyer ne voit rien ; l'enseignant, la direction et anon sont refuses.
  v_autre := pg_temp.mk_foyer();
  v_tut2 := pg_temp.mk_personne('guardian', 'Autre tuteur', v_autre);
  v_lignes := pg_temp.geste(v_tut2, 'guardian',
    'SELECT coalesce(jsonb_agg(to_jsonb(x)), ''[]''::jsonb) FROM public.classes_attente_enseignant_foyer() x', v_autre);
  PERFORM pg_temp.ok(pg_catalog.jsonb_array_length(v_lignes) = 0, 'E4a un autre foyer ne lit rien');
  PERFORM pg_temp.refuse(v_ens, 'teacher', 'SELECT * FROM public.classes_attente_enseignant_foyer()', 'E4b enseignant');
  PERFORM pg_temp.refuse(v_admin, 'admin', 'SELECT * FROM public.classes_attente_enseignant_foyer()', 'E4c direction');
  PERFORM pg_temp.refuse(v_admin, 'anon', 'SELECT * FROM public.classes_attente_enseignant_foyer()', 'E4d anon');
  RAISE NOTICE 'CL-SANS-PROF OK E : la famille';
END
$e$;

-- ============================================================================ F. Les chemins d'avant, droits
DO $f$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); t1 uuid := pg_temp.cx('t1'); t3 uuid; v_id uuid; v_r jsonb; v_role text;
BEGIN
  t3 := pg_temp.mk_ens('female', ARRAY['francais'], 'Avec');
  v_id := (pg_temp.geste(v_admin, 'admin', pg_temp.f(
    'SELECT to_jsonb(public.creer_classe_creneaux_admin(%L::uuid, %L, %L, NULL::smallint, %L, %L::jsonb, %L))',
    t3::text, 'enfant', 'CLSP avec enseignant', 'Europe/Paris', '[{"jour":6,"heure":10,"duree":60}]', 'femmes')) #>> '{}')::uuid;
  PERFORM pg_temp.ok((SELECT teacher_id = t3 AND etat = 'active' FROM public.groupes WHERE id = v_id) AND pg_temp.seances(v_id) > 0,
                     'F1 feuille avec enseignant : active, seances creees (comme avant)');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           pg_catalog.jsonb_build_object('type_public', 'enfant', 'genre', 'femmes', 'langue', 'francais', 'libelle', 'CLSP geste avec',
             'enseignant', t3, 'fuseau', 'Europe/Paris',
             'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 7, 'heure', 10, 'duree', 60)))::text,
           'avec enseignant', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND NOT (v_r -> 'donnees' ->> 'attend_enseignant')::boolean
                     AND pg_temp.seances((v_r -> 'donnees' -> 'classe' ->> 'id')::uuid) > 0,
                     'F2 geste avec enseignant : active, seances, attend_enseignant faux (' || v_r::text || ')');

  FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      PERFORM pg_temp.ok(NOT has_function_privilege(v_role, 'public.classes_attente_enseignant_foyer()', 'EXECUTE')
                         AND NOT has_function_privilege(v_role, 'public.creer_classe(text,jsonb,text,uuid)', 'EXECUTE')
                         AND NOT has_function_privilege(v_role, 'public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)', 'EXECUTE'),
                         'F3 ' || v_role || ' n''execute aucun geste ni lecture du lot');
    END IF;
  END LOOP;
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      PERFORM pg_temp.ok(NOT has_function_privilege(v_role, 'private.cl_adhesion_facturable(uuid,date)', 'EXECUTE')
                         AND NOT has_function_privilege(v_role, 'private.cl_attend_premier_enseignant(uuid)', 'EXECUTE')
                         AND NOT has_function_privilege(v_role, 'private.cl_debut_prorata(uuid,timestamptz)', 'EXECUTE')
                         AND NOT has_function_privilege(v_role, 'private.cl_noter_affectation_enseignant()', 'EXECUTE')
                         AND NOT has_function_privilege(v_role, 'private.rch_prorata_info(uuid,date)', 'EXECUTE')
                         AND NOT has_table_privilege(v_role, 'private.cl_affectations_enseignant', 'SELECT')
                         AND NOT has_table_privilege(v_role, 'private.cl_affectations_enseignant', 'INSERT')
                         AND NOT has_table_privilege(v_role, 'private.cl_affectations_enseignant', 'UPDATE')
                         AND NOT has_function_privilege(v_role, 'private.fac_emettre_facture(uuid,date,uuid)', 'EXECUTE'),
                         'F4 ' || v_role || ' n''execute aucune aide privee');
    END IF;
  END LOOP;
  PERFORM pg_temp.ok((SELECT c.parametres -> 1 ->> 'sens' LIKE '%enseignant (facultatif%' FROM private.gestes_catalogue c WHERE c.nom = 'creer_classe'),
                     'F5 le catalogue dit que l''enseignant est facultatif');
  -- F6. Regle 29 (performance) : le filtre des adhesions par eleve et date d'entree a son index, et il sert.
  PERFORM pg_temp.ok(pg_catalog.to_regclass('public.groupe_membres_eleve_entree_idx') IS NOT NULL
                     AND (SELECT i.indisvalid FROM pg_catalog.pg_index i
                           WHERE i.indexrelid = 'public.groupe_membres_eleve_entree_idx'::regclass),
                     'F6 index groupe_membres_eleve_entree_idx present et valide');
  RAISE NOTICE 'CL-SANS-PROF OK F : chemins d''avant et droits';
END
$f$;
ROLLBACK;
