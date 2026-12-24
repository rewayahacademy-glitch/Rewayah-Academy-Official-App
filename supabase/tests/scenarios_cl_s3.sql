-- GESTION-CLASSES CL-S3 GESTES : scenarios des migrations 20261210201000 a 20261210201300.
--  A. creer_classe : origine main (langue, niveau, capacite des debutants), refus (collaborateur sans la capacite, anon,
--     enseignant, tuteur), idempotence, regle de langue de l'enseignant, origines regroupement, proposition et offre.
--  B. changer_enseignant_classe : premiere affectation, changement, refus, idempotence.
--  C. regler_classe et modifier_creneaux_classe : chaque reglage, atomicite, refus.
--  D. fermer_classe : nature, motif pose sur chaque seance annulee, deja_decide, refus.
--  E. fixer_date_seance et designer_remplacant : capacite seances.gerer (collaborateur par defaut), refus, idempotence.
--  F. Journal, notifications, catalogue des gestes, droits (anon, service_role), anciennes fonctions qui repondent toujours.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule. Donnees fictives seulement.
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

CREATE FUNCTION pg_temp.ok(p_cond boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  IF NOT coalesce(p_cond, false) THEN RAISE EXCEPTION 'CL-S3 ROUGE : %', p_msg; END IF;
END $f$;
GRANT EXECUTE ON FUNCTION pg_temp.ok(boolean, text) TO PUBLIC;

CREATE FUNCTION pg_temp.agir(p_uid uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $f$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_uid, 'role', 'authenticated',
      'app_metadata', pg_catalog.jsonb_build_object('role', p_role))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
END $f$;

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

-- Un appel de geste sous le role authenticated, au nom d'une personne ; rend la reponse.
CREATE FUNCTION pg_temp.geste(p_uid uuid, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $f$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.agir(p_uid, p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $f$;

-- Un appel qui doit etre refuse : 42501 (capacite absente) sous authenticated, privilege absent sous anon.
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
  IF v_passe THEN RAISE EXCEPTION 'CL-S3 ROUGE : % : l''appel aurait du etre refuse (42501)', p_etiquette; END IF;
END $f$;

-- Un appel d'une ANCIENNE fonction qui doit etre refuse, quel que soit le code (elles levent une exception ordinaire).
CREATE FUNCTION pg_temp.refuse_exc(p_uid uuid, p_role text, p_sql text, p_etiquette text) RETURNS void LANGUAGE plpgsql AS $f$
DECLARE v_passe boolean := false;
BEGIN
  PERFORM pg_temp.agir(p_uid, p_role);
  BEGIN
    EXECUTE CASE WHEN p_role = 'anon' THEN 'SET LOCAL ROLE anon' ELSE 'SET LOCAL ROLE authenticated' END;
    EXECUTE p_sql;
    v_passe := true;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    EXECUTE 'RESET ROLE';
  END;
  IF v_passe THEN RAISE EXCEPTION 'CL-S3 ROUGE : % : l''appel aurait du etre refuse', p_etiquette; END IF;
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

CREATE FUNCTION pg_temp.journal(p_geste text, p_issue text, p_classe uuid) RETURNS integer LANGUAGE sql AS $f$
  SELECT count(*)::integer FROM private.ge_journal j WHERE j.geste = p_geste AND j.issue = p_issue AND j.cible_type = 'classe'
     AND (p_classe IS NULL OR j.cible_id = p_classe) $f$;

-- Appel textuel d'un geste : SELECT public.<nom>(<args>) avec les arguments deja cites.
CREATE FUNCTION pg_temp.gc(p_nom text, VARIADIC p_args text[]) RETURNS text LANGUAGE sql AS $f$
  SELECT 'SELECT public.' || p_nom || '(' || array_to_string(p_args, ', ') || ')' $f$;

BEGIN;
CREATE TEMP TABLE cx (cle text PRIMARY KEY, id uuid);
GRANT SELECT ON cx TO PUBLIC;

-- ============================================================================ Acteurs
DO $setup$
DECLARE
  v_admin uuid; v_b uuid; v_c uuid; v_ens uuid; v_tut uuid; t1 uuid; t2 uuid; tp uuid; t3 uuid;
BEGIN
  v_admin := pg_temp.admin();
  v_b := pg_temp.mk_personne('associe', 'Collab Defaut');        -- defauts du catalogue : seances.gerer oui, classes.gerer non
  v_c := pg_temp.mk_personne('associe', 'Collab Gerer');         -- classes.gerer et classes.placer accordees
  PERFORM pg_temp.accorder(v_c, 'classes.gerer', v_admin);
  PERFORM pg_temp.accorder(v_c, 'classes.placer', v_admin);
  v_ens := pg_temp.mk_personne('teacher', 'Enseignant');
  v_tut := pg_temp.mk_personne('guardian', 'Tuteur');
  t1 := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  t2 := pg_temp.mk_ens('female', ARRAY['francais'], 'Autre');
  tp := pg_temp.mk_ens('female', ARRAY['poular'], 'Peule');
  t3 := pg_temp.mk_ens('female', ARRAY['francais'], 'Troisieme');
  PERFORM pg_temp.mk_dispo(t3, ARRAY[2], ARRAY[19]);
  PERFORM pg_temp.mk_dispo(pg_temp.mk_ens('female', ARRAY['francais'], 'Troisieme'), ARRAY[2], ARRAY[19]);
  INSERT INTO cx VALUES ('admin', v_admin), ('b', v_b), ('c', v_c), ('ens', v_ens), ('tut', v_tut), ('t1', t1), ('t2', t2), ('tp', tp), ('t3', t3);
  RAISE NOTICE 'CL-S3 OK 0 : acteurs et capacites';
END
$setup$;

-- ============================================================================ A. creer_classe
DO $a$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_c uuid := pg_temp.cx('c');
  v_ens uuid := pg_temp.cx('ens'); v_tut uuid := pg_temp.cx('tut');
  t1 uuid := pg_temp.cx('t1'); t2 uuid := pg_temp.cx('t2'); tp uuid := pg_temp.cx('tp');
  v_cle uuid := gen_random_uuid(); v_r jsonb; v_r2 jsonb; v_id uuid; v_g public.groupes; v_sql text; v_donnees jsonb;
BEGIN
  v_donnees := pg_catalog.jsonb_build_object('type_public', 'enfant', 'genre', 'femmes', 'langue', 'francais',
    'niveau', 'lecture_lente', 'libelle', 'CLS3 main', 'enseignant', t1, 'fuseau', 'Europe/Paris',
    'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 1, 'heure', 18, 'duree', 60)));
  v_sql := pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main', v_donnees::text, 'ouverture de la classe', v_cle::text);

  -- Refus : collaborateur sans classes.gerer, anon, enseignant, tuteur : rien n'est cree.
  PERFORM pg_temp.refuse(v_b, 'associe', v_sql, 'collaborateur sans classes.gerer');
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'tuteur');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.groupes WHERE teacher_id = t1), 'A1 aucun refus ne cree de classe');

  -- Nominal : la direction.
  v_r := pg_temp.geste(v_admin, 'admin', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND NOT (v_r ->> 'rejoue')::boolean, 'A2 creer_classe main : fait (' || v_r::text || ')');
  v_id := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_id;
  PERFORM pg_temp.ok(v_g.langue_code = 'francais' AND v_g.niveau = 'lecture_lente' AND v_g.teacher_id = t1 AND v_g.etat = 'active'
                     AND v_g.genre_public = 'femmes' AND v_g.seuil_max = 5, 'A3 langue, niveau, enseignant, genre, capacite 5 (public enfant)');
  PERFORM pg_temp.ok((SELECT count(*) FROM public.sessions s WHERE s.groupe_id = v_id) > 0, 'A4 les seances sont materialisees');
  PERFORM pg_temp.ok(v_r -> 'donnees' ->> 'phase' IS NOT NULL, 'A5 la phase est rendue');
  PERFORM pg_temp.ok(pg_temp.journal('creer_classe', 'fait', v_id) = 1, 'A6 une ligne au journal des gestes, cible classe');
  PERFORM pg_temp.ok((SELECT count(*) FROM public.audit_logs WHERE action = 'creer_classe' AND row_id = v_id::text) = 1, 'A7 audit_logs : une ligne creer_classe');
  INSERT INTO cx VALUES ('classe_main', v_id);

  -- Idempotence : meme cle, memes parametres : rejoue, une seule classe ; meme cle, autre chose : cle_deja_utilisee.
  v_r2 := pg_temp.geste(v_admin, 'admin', v_sql);
  PERFORM pg_temp.ok((v_r2 ->> 'rejoue')::boolean AND v_r2 -> 'donnees' -> 'classe' ->> 'id' = v_id::text, 'A8 meme cle : reponse rejouee');
  PERFORM pg_temp.ok((SELECT count(*) FROM public.groupes WHERE teacher_id = t1) = 1
                     AND pg_temp.journal('creer_classe', 'fait', NULL) = 1, 'A9 rejeu : ni seconde classe ni seconde ligne');
  v_r2 := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
            (v_donnees || '{"libelle":"autre"}')::text, 'ouverture de la classe', v_cle::text));
  PERFORM pg_temp.ok(v_r2 ->> 'code' = 'cle_deja_utilisee' AND NOT (v_r2 ->> 'ok')::boolean, 'A10 meme cle, autre parametre : cle_deja_utilisee');

  -- Parametres : motif, origine, langue inconnue, niveau inconnu, creneaux.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main', v_donnees::text, ' ', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'motif_requis', 'A11 motif requis');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'ailleurs', v_donnees::text, 'x motif', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'parametre_invalide' AND v_r -> 'params' ->> 'champ' = 'p_origine', 'A12 origine inconnue');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main', (v_donnees || '{"langue":"klingon"}')::text, 'x motif', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'langue_inconnue', 'A13 langue hors de langues_cours : refusee');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main', (v_donnees || '{"niveau":"expert"}')::text, 'x motif', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'parametre_invalide' AND v_r -> 'params' ->> 'champ' = 'niveau', 'A14 niveau inconnu');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main', (v_donnees || '{"creneaux":[{"jour":9,"heure":18}]}')::text, 'x motif', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'creneaux_invalides', 'A15 creneau hors bornes : code stable (' || v_r::text || ')');

  -- Debutants : capacite lue dans groupe.capacite_debutant.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           (v_donnees || '{"niveau":"debut_lettres","libelle":"CLS3 debutants","creneaux":[{"jour":2,"heure":10,"duree":60}]}')::text, 'classe de debutants', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT seuil_max FROM public.groupes WHERE id = (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid) = public.app_config_int('groupe.capacite_debutant', 4),
    'A16 classe de debutants : capacite = groupe.capacite_debutant (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           (v_donnees || '{"niveau":"debut_lettres","capacite":5,"libelle":"CLS3 debutants 5","creneaux":[{"jour":3,"heure":10,"duree":60}]}')::text, 'classe de debutants', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'capacite_debutant' AND NOT EXISTS (SELECT 1 FROM public.groupes WHERE libelle = 'CLS3 debutants 5'), 'A17 debutants a 5 : refuse, rien cree');
  PERFORM pg_temp.ok(EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'creer_classe' AND issue = 'refuse'), 'A18 les refus metier sont au journal');

  -- Regle de langue de l'enseignant : une enseignante qui ne parle pas la langue est refusee ; la classe n'existe pas.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           (v_donnees || pg_catalog.jsonb_build_object('enseignant', tp, 'libelle', 'CLS3 langue', 'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 4, 'heure', 11, 'duree', 60))))::text,
           'enseignante de la mauvaise langue', gen_random_uuid()::text));
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND NOT EXISTS (SELECT 1 FROM public.groupes WHERE libelle = 'CLS3 langue'),
    'A19 enseignante qui ne parle pas la langue : refusee, aucune classe (' || v_r::text || ')');

  -- Le collaborateur qui a classes.gerer cree une classe : les anciennes fonctions lisent la capacite, plus le role.
  v_r := pg_temp.geste(v_c, 'associe', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           (v_donnees || pg_catalog.jsonb_build_object('enseignant', t2, 'libelle', 'CLS3 collab', 'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 5, 'heure', 14, 'duree', 60))))::text,
           'creation par le collaborateur', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean, 'A20 le collaborateur muni de classes.gerer cree une classe (' || v_r::text || ')');
  RAISE NOTICE 'CL-S3 OK A : creer_classe main, refus, idempotence, debutants, langue, collaborateur';
END
$a$;

-- ============================================================================ A bis. creer_classe : proposition, regroupement, offre
DO $a2$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_c uuid := pg_temp.cx('c');
  t1 uuid := pg_temp.cx('t1'); t2 uuid := pg_temp.cx('t2');
  v_r jsonb; v_id uuid; e1 uuid; e2 uuid; e3 uuid; v_sql text; v_d jsonb; v_rid uuid; v_offre uuid; o1 uuid; o2 uuid;
BEGIN
  -- Proposition : la classe et ses eleves, tout ou rien. Un enfant sans photo est refuse par la porte du placement.
  e1 := pg_temp.mk_eleve('Prop1', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  e2 := pg_temp.mk_eleve('Prop2', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  e3 := pg_temp.mk_eleve('Prop3', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET photo_storage_key = 'photos/' || id::text || '.jpg' WHERE id IN (e1, e2);
  UPDATE public.profiles SET photo_storage_key = NULL WHERE id = e3;
  UPDATE public.student_profiles SET avatar_storage_key = NULL WHERE profile_id = e3;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_d := pg_catalog.jsonb_build_object('type_public', 'enfant', 'genre', 'femmes', 'langue', 'francais', 'niveau', 'lecture_lente',
    'libelle', 'CLS3 proposition', 'enseignant', t2, 'fuseau', 'Europe/Paris',
    'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 6, 'heure', 9, 'duree', 60)));
  -- refus : un des eleves est refuse, rien n'est cree, pas de placement.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'proposition',
           (v_d || pg_catalog.jsonb_build_object('eleves', pg_catalog.jsonb_build_array(e1, e3)))::text, 'proposition du moteur', gen_random_uuid()::text));
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'placement_impossible'
                     AND NOT EXISTS (SELECT 1 FROM public.groupes WHERE libelle = 'CLS3 proposition')
                     AND NOT EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id IN (e1, e3) AND left_at IS NULL),
    'A21 proposition avec un eleve refuse : tout est annule (' || v_r::text || ')');
  -- le collaborateur sans classes.placer ne peut pas placer par une proposition
  PERFORM pg_temp.refuse(v_b, 'associe', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'proposition',
           (v_d || pg_catalog.jsonb_build_object('eleves', pg_catalog.jsonb_build_array(e1)))::text, 'proposition du moteur', gen_random_uuid()::text), 'collaborateur sans capacite');
  v_r := pg_temp.geste(v_c, 'associe', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'proposition',
           (v_d || pg_catalog.jsonb_build_object('eleves', pg_catalog.jsonb_build_array(e1, e2)))::text, 'proposition du moteur', gen_random_uuid()::text));
  v_id := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT count(*) FROM public.groupe_membres WHERE groupe_id = v_id AND left_at IS NULL) = 2,
    'A22 proposition : la classe est creee avec ses deux eleves (' || v_r::text || ')');

  -- Regroupement : la creation passe par creer_classe_depuis_regroupement, langue et niveau y sont deja ecrits.
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'placement.photo_enfant_obligatoire';
  INSERT INTO public.app_config (key, value) VALUES ('groupe.capacite_enfant', '2'::jsonb) ON CONFLICT (key) DO UPDATE SET value = '2'::jsonb;
  PERFORM set_config('session_replication_role', 'origin', true);
  o1 := pg_temp.mk_eleve('Reg1', 'female', 'minor', 'enfant_10_13', 'francais', 'debut_lettres');
  o2 := pg_temp.mk_eleve('Reg2', 'female', 'minor', 'enfant_10_13', 'francais', 'debut_lettres');
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.demandes_horaires_famille (id, eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, etat, niveau_declare)
  SELECT gen_random_uuid(), x, 'enfant', 'francais', 'Europe/Paris', ARRAY[2]::smallint[], ARRAY[19]::smallint[], 'personnalisee', 'envoyee', 'debut_lettres'
    FROM unnest(ARRAY[o1, o2]) x;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_rid := public.c11bis_id_regroupement(public.c11bis_cle_regroupement('enfant', 'francais', ARRAY[2]::smallint[], ARRAY[19]::smallint[], 'Europe/Paris', 'femmes', 'debut_lettres'));
  PERFORM pg_temp.refuse(v_b, 'associe', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'regroupement',
           pg_catalog.jsonb_build_object('regroupement', v_rid)::text, 'depuis un regroupement', gen_random_uuid()::text), 'regroupement : collaborateur sans capacite');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'regroupement',
           pg_catalog.jsonb_build_object('regroupement', gen_random_uuid())::text, 'depuis un regroupement', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'regroupement_introuvable', 'A23 regroupement inconnu : refuse avec un code stable (' || v_r::text || ')');
  v_r := pg_temp.geste(v_c, 'associe', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'regroupement',
           pg_catalog.jsonb_build_object('regroupement', v_rid, 'libelle', 'CLS3 regroupement')::text, 'depuis un regroupement', gen_random_uuid()::text));
  v_id := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT langue_code = 'francais' AND niveau = 'debut_lettres' AND teacher_id IS NULL AND etat = 'en_attente_enseignant'
                                                    FROM public.groupes WHERE id = v_id)
                     AND v_r -> 'donnees' ->> 'phase' = 'sans_enseignant'
                     AND (SELECT count(*) FROM public.groupe_membres WHERE groupe_id = v_id AND left_at IS NULL) = 2,
    'A24 regroupement : classe sans enseignant, langue et niveau du regroupement, deux eleves (' || v_r::text || ')');
  INSERT INTO cx VALUES ('classe_rg', v_id);
  PERFORM pg_temp.ok(EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'classe_validee' AND n.params ->> 'groupe_id' = v_id::text)
                     OR NOT EXISTS (SELECT 1 FROM public.households h JOIN public.profiles p ON p.household_id = h.id WHERE p.id IN (o1, o2) AND h.primary_guardian_id IS NOT NULL),
    'A25 les familles du regroupement sont prevenues (classe_validee) quand elles ont un tuteur principal');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'placement.photo_enfant_obligatoire';
  DELETE FROM public.app_config WHERE key = 'groupe.capacite_enfant';
  PERFORM set_config('session_replication_role', 'origin', true);

  -- Offre : publier_groupe_depuis_offre ; langue de l'offre, offre_id pose.
  PERFORM pg_temp.mk_dispo(t2, ARRAY[2, 4], ARRAY[17, 17]);
  o1 := pg_temp.mk_eleve('Off1', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  o2 := pg_temp.mk_eleve('Off2', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET photo_storage_key = 'photos/' || id::text || '.jpg' WHERE id IN (o1, o2);
  v_offre := gen_random_uuid();
  INSERT INTO public.offres_horaires (id, type_public, langue_code, fuseau_iana, jours, heure_locale, duree_minutes, etat, created_by, publiee_at, publiee_par)
  VALUES (v_offre, 'enfant', 'francais', 'Europe/Paris', ARRAY[2, 4]::smallint[], 17, 60, 'publiee', v_admin, now(), v_admin);
  INSERT INTO public.intentions_horaire (id, eleve_id, offre_id, fuseau_affiche, heure_affichee, jours_affiches, etat, created_by)
  SELECT gen_random_uuid(), x, v_offre, 'Europe/Paris', 17, ARRAY[2, 4]::smallint[], 'enregistree', v_admin FROM unnest(ARRAY[o1, o2]) x;
  INSERT INTO public.app_config (key, value) VALUES ('groupe.minimum_lancement', '2'::jsonb) ON CONFLICT (key) DO UPDATE SET value = '2'::jsonb;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'offre',
           pg_catalog.jsonb_build_object('offre', gen_random_uuid(), 'enseignant', t2, 'eleves', pg_catalog.jsonb_build_array(o1, o2))::text, 'depuis une offre', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'offre_introuvable', 'A26 offre inconnue : code stable (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'offre',
           pg_catalog.jsonb_build_object('offre', v_offre, 'enseignant', t2, 'libelle', 'CLS3 offre', 'eleves', pg_catalog.jsonb_build_array(o1, o2))::text, 'depuis une offre', gen_random_uuid()::text));
  v_id := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT offre_id = v_offre AND langue_code = 'francais' FROM public.groupes WHERE id = v_id)
                     AND (SELECT count(*) FROM public.groupe_membres WHERE groupe_id = v_id AND left_at IS NULL) = 2,
    'A27 offre : classe creee, offre_id et langue poses, deux eleves (' || v_r::text || ')');
  RAISE NOTICE 'CL-S3 OK A bis : proposition (tout ou rien), regroupement, offre';
END
$a2$;

-- ============================================================================ B. changer_enseignant_classe
DO $b$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_c uuid := pg_temp.cx('c');
  v_ens uuid := pg_temp.cx('ens'); v_tut uuid := pg_temp.cx('tut');
  t1 uuid := pg_temp.cx('t1'); t2 uuid := pg_temp.cx('t3'); tp uuid := pg_temp.cx('tp');
  v_rg uuid := pg_temp.cx('classe_rg'); v_cle uuid := gen_random_uuid(); v_r jsonb; v_r2 jsonb; v_sql text; v_n integer;
BEGIN
  PERFORM pg_temp.mk_dispo(t1, ARRAY[2], ARRAY[19]);
  PERFORM pg_temp.mk_dispo(tp, ARRAY[2], ARRAY[19]);
  PERFORM pg_temp.mk_dispo(t2, ARRAY[2], ARRAY[19]);
  v_sql := pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', v_rg::text, t1::text, 'premiere affectation', v_cle::text);
  PERFORM pg_temp.refuse(v_b, 'associe', v_sql, 'collaborateur sans classes.gerer');
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'tuteur');
  PERFORM pg_temp.ok((SELECT teacher_id IS NULL FROM public.groupes WHERE id = v_rg), 'B1 les refus n''affectent personne');

  -- Une enseignante qui ne parle pas la langue de la classe : refusee, la classe reste sans enseignant.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', v_rg::text, tp::text, 'essai', gen_random_uuid()::text));
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND (SELECT teacher_id IS NULL FROM public.groupes WHERE id = v_rg), 'B2 mauvaise langue : refusee (' || v_r::text || ')');

  -- Premiere affectation (classe sans enseignant) par le collaborateur qui a classes.gerer.
  v_r := pg_temp.geste(v_c, 'associe', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND (v_r -> 'donnees' ->> 'ancien') IS NULL AND v_r -> 'donnees' ->> 'nouveau' = t1::text,
    'B3 premiere affectation : fait (' || v_r::text || ')');
  PERFORM pg_temp.ok((SELECT teacher_id = t1 AND etat = 'active' FROM public.groupes WHERE id = v_rg), 'B4 la classe devient active avec son enseignant');
  PERFORM pg_temp.ok((SELECT count(*) FROM public.sessions WHERE groupe_id = v_rg AND teacher_id = t1) > 0, 'B5 les seances sont generees pour l''enseignant');
  v_r2 := pg_temp.geste(v_c, 'associe', v_sql);
  PERFORM pg_temp.ok((v_r2 ->> 'rejoue')::boolean, 'B6 meme cle : rejoue');
  v_r2 := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', v_rg::text, t1::text, 'deja', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r2 ->> 'code' = 'deja_fait' AND (v_r2 ->> 'ok')::boolean, 'B7 meme enseignant : deja_fait');

  -- Changement d'enseignant : les seances futures suivent, l'ancien est dit.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', v_rg::text, t2::text, 'depart de l''enseignante', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_r -> 'donnees' ->> 'ancien' = t1::text AND v_r -> 'donnees' ->> 'nouveau' = t2::text
                     AND (v_r -> 'donnees' ->> 'seancesReaffectees')::integer > 0, 'B8 changement : fait (' || v_r::text || ')');
  SELECT count(*) INTO v_n FROM public.sessions WHERE groupe_id = v_rg AND status = 'planned' AND started_at > now() AND teacher_id <> t2;
  PERFORM pg_temp.ok(v_n = 0 AND (SELECT teacher_id = t2 FROM public.groupes WHERE id = v_rg), 'B9 toutes les seances a venir sont au nouvel enseignant');
  PERFORM pg_temp.ok(pg_temp.journal('changer_enseignant_classe', 'fait', v_rg) = 2 AND pg_temp.journal('changer_enseignant_classe', 'refuse', v_rg) >= 1, 'B10 journal : deux faits, au moins un refus');
  -- Classe fermee ou inconnue.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', gen_random_uuid()::text, t1::text, 'x motif', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'introuvable', 'B11 classe inconnue : introuvable');
  -- Une enseignante deja occupee a l'heure : refus par la porte existante, rien ne bouge.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', v_rg::text, tp::text, 'essai', gen_random_uuid()::text));
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND (SELECT teacher_id = t2 FROM public.groupes WHERE id = v_rg), 'B12 mauvaise langue (reaffectation) : refusee, titulaire inchange (' || v_r::text || ')');
  RAISE NOTICE 'CL-S3 OK B : changer_enseignant_classe';
END
$b$;

-- ============================================================================ C. regler_classe et modifier_creneaux_classe
DO $c$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_c uuid := pg_temp.cx('c');
  v_ens uuid := pg_temp.cx('ens'); v_tut uuid := pg_temp.cx('tut');
  v_main uuid := pg_temp.cx('classe_main'); v_rg uuid := pg_temp.cx('classe_rg'); v_cle uuid := gen_random_uuid();
  v_r jsonb; v_r2 jsonb; v_sql text; v_n integer; v_g public.groupes;
BEGIN
  v_sql := pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"nom":"CLS3 renommee","capacite":4}', 'reglage', v_cle::text);
  PERFORM pg_temp.refuse(v_b, 'associe', v_sql, 'collaborateur sans classes.gerer');
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'tuteur');
  v_r := pg_temp.geste(v_admin, 'admin', v_sql);
  SELECT g.* INTO v_g FROM public.groupes g WHERE g.id = v_main;
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_g.libelle = 'CLS3 renommee' AND v_g.seuil_max = 4, 'C1 nom et capacite regles (' || v_r::text || ')');
  v_r2 := pg_temp.geste(v_admin, 'admin', v_sql);
  PERFORM pg_temp.ok((v_r2 ->> 'rejoue')::boolean, 'C2 meme cle : rejoue');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"nom":"CLS3 renommee","capacite":4}', 'meme chose', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'deja_fait', 'C3 rien a changer : deja_fait');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"capacite":9}', 'trop', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'parametre_invalide', 'C4 capacite hors bornes');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"couleur":"rouge"}', 'inconnu', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'parametre_invalide' AND v_r -> 'params' ->> 'champ' = 'couleur', 'C5 cle inconnue');
  -- Langue : l'enseignante ne parle que le francais.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"langue":"english"}', 'langue', gen_random_uuid()::text));
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND (SELECT langue_code = 'francais' FROM public.groupes WHERE id = v_main), 'C6 langue que l''enseignante ne parle pas : refusee, langue inchangee (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"langue":"klingon"}', 'langue', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'langue_inconnue', 'C7 langue inconnue');
  -- Genre et mixite.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"genre":"mixte"}', 'mixite', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT mixte AND genre_public = 'indetermine' FROM public.groupes WHERE id = v_main), 'C8 genre mixte : classe mixte (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"genre":"femmes"}', 'retour', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT NOT mixte AND genre_public = 'femmes' FROM public.groupes WHERE id = v_main), 'C9 genre femmes');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '{"genre":"autre"}', 'x motif', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'genre_invalide', 'C10 genre invalide');
  -- Capacite sous l'effectif, et classe de debutants (classe du regroupement : 2 eleves, niveau debut_lettres, enseignante t2).
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_rg::text, '{"capacite":1}', 'sous effectif', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' IN ('capacite_sous_effectif', 'capacite_debutant'), 'C11 capacite sous l''effectif (ou debutants) : refusee (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_rg::text, '{"capacite":3}', 'debutants', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'capacite_debutant' AND (v_r -> 'params' ->> 'capacite')::integer = public.app_config_int('groupe.capacite_debutant', 4), 'C12 debutants : seule la capacite du reglage est admise');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.regler_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_rg::text, '{"capacite":4}', 'debutants', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT seuil_max = 4 FROM public.groupes WHERE id = v_rg), 'C13 debutants a la capacite du reglage : fait');
  PERFORM pg_temp.ok(pg_temp.journal('regler_classe', 'fait', v_main) = 3
                     AND (SELECT details -> 'avant' ->> 'nom' FROM private.ge_journal WHERE geste = 'regler_classe' AND issue = 'fait' AND cible_id = v_main ORDER BY id LIMIT 1) IS NOT NULL, 'C14 journal avec l''etat avant et apres');

  -- modifier_creneaux_classe (classe main : un creneau lundi 18 h).
  PERFORM pg_temp.mk_dispo(pg_temp.cx('t1'), ARRAY[1, 3, 4, 4, 5], ARRAY[18, 18, 18, 19, 8]);
  v_sql := pg_temp.f('SELECT public.modifier_creneaux_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '[{"op":"ajouter","jour":3,"heure":18,"duree":60}]', 'ajout', gen_random_uuid()::text);
  PERFORM pg_temp.refuse(v_b, 'associe', v_sql, 'creneaux : collaborateur sans classes.gerer');
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'creneaux : anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'creneaux : enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'creneaux : tuteur');
  v_r := pg_temp.geste(v_c, 'associe', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND pg_catalog.jsonb_array_length(v_r -> 'donnees' -> 'creneaux') = 2, 'C15 ajouter un creneau : fait (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.modifier_creneaux_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text,
           '[{"op":"modifier","jour":3,"heure":18,"nouveau_jour":4,"nouvelle_heure":18,"nouvelle_duree":90}]', 'deplacement', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND EXISTS (SELECT 1 FROM public.groupe_creneaux WHERE groupe_id = v_main AND weekday = 4 AND hour_local = 18 AND duree_minutes = 90)
                     AND NOT EXISTS (SELECT 1 FROM public.groupe_creneaux WHERE groupe_id = v_main AND weekday = 3), 'C16 deplacer un creneau (jour et duree) : fait (' || v_r::text || ')');
  -- Atomicite : la deuxieme operation echoue, la premiere est annulee.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.modifier_creneaux_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text,
           '[{"op":"ajouter","jour":5,"heure":8,"duree":60},{"op":"retirer","jour":6,"heure":23}]', 'tout ou rien', gen_random_uuid()::text));
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'creneau_introuvable' AND NOT EXISTS (SELECT 1 FROM public.groupe_creneaux WHERE groupe_id = v_main AND weekday = 5 AND hour_local = 8),
    'C17 une operation refusee annule les autres (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.modifier_creneaux_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text,
           '[{"op":"retirer","jour":4,"heure":18}]', 'retrait', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT count(*) FROM public.groupe_creneaux WHERE groupe_id = v_main) = 1, 'C18 retirer un creneau : fait (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.modifier_creneaux_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text,
           '[{"op":"retirer","jour":1,"heure":18}]', 'dernier', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'dernier_creneau', 'C19 le dernier creneau ne se retire pas');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.modifier_creneaux_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_main::text, '[]', 'vide', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'creneaux_invalides', 'C20 aucune operation : refuse');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.groupe_id = v_main AND s.status = 'canceled' AND s.motif_annulation IS NULL), 'C21 les seances annulees par un deplacement portent un motif');
  RAISE NOTICE 'CL-S3 OK C : regler_classe et modifier_creneaux_classe';
END
$c$;

-- ============================================================================ D. fermer_classe
DO $d$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_c uuid := pg_temp.cx('c');
  v_ens uuid := pg_temp.cx('ens'); v_tut uuid := pg_temp.cx('tut'); t2 uuid := pg_temp.cx('t2');
  v_rg uuid := pg_temp.cx('classe_rg'); v_collab uuid; v_cle uuid := gen_random_uuid();
  v_r jsonb; v_r2 jsonb; v_sql text; v_futures integer; v_membres integer; v_argent bigint;
BEGIN
  SELECT count(*) INTO v_futures FROM public.sessions s WHERE s.groupe_id = v_rg AND s.deleted_at IS NULL AND s.status IN ('planned', 'preflight') AND s.ended_at > now();
  SELECT count(*) INTO v_membres FROM public.groupe_membres WHERE groupe_id = v_rg AND left_at IS NULL;
  SELECT (SELECT count(*) FROM public.factures_mensuelles) + (SELECT count(*) FROM public.versements_paie) + (SELECT count(*) FROM public.remboursements_paiement) + (SELECT count(*) FROM public.repartitions_paiement) INTO v_argent;
  PERFORM pg_temp.ok(v_futures > 0 AND v_membres = 2, 'D0 la classe a des seances a venir (' || v_futures || ') et deux eleves');
  v_sql := pg_temp.f('SELECT public.fermer_classe(%L::uuid, %L, %L, %L::uuid)', v_rg::text, 'faute_eleves', 'trop peu d''eleves', v_cle::text);
  PERFORM pg_temp.refuse(v_b, 'associe', v_sql, 'collaborateur sans classes.gerer');
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'tuteur');
  PERFORM pg_temp.ok((SELECT ended_at IS NULL FROM public.groupes WHERE id = v_rg), 'D1 les refus ne ferment rien');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fermer_classe(%L::uuid, %L, %L, %L::uuid)', v_rg::text, 'depart', 'x motif', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'parametre_invalide' AND v_r -> 'params' ->> 'champ' = 'p_nature', 'D2 nature inconnue');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fermer_classe(%L::uuid, %L, %L, %L::uuid)', v_rg::text, 'fin', '', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'motif_requis', 'D3 motif requis');

  v_r := pg_temp.geste(v_admin, 'admin', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND v_r -> 'donnees' ->> 'phase' = 'fermee'
                     AND (v_r -> 'donnees' ->> 'seancesAnnulees')::integer = v_futures AND (v_r -> 'donnees' ->> 'elevesSortis')::integer = 2,
    'D4 fermeture : fait, ' || v_futures || ' seances annulees, 2 eleves sortis (' || v_r::text || ')');
  PERFORM pg_temp.ok((SELECT ended_at IS NOT NULL AND nature_fermeture = 'faute_eleves' AND end_reason = 'trop peu d''eleves' FROM public.groupes WHERE id = v_rg), 'D5 nature et motif poses sur la classe');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.groupe_membres WHERE groupe_id = v_rg AND left_at IS NULL), 'D6 les eleves sont sortis');
  PERFORM pg_temp.ok((SELECT count(*) FROM public.sessions s WHERE s.groupe_id = v_rg AND s.status = 'canceled' AND s.motif_annulation LIKE 'fermeture de la classe (faute_eleves) : %') = v_futures
                     AND NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.groupe_id = v_rg AND s.status = 'canceled' AND s.motif_annulation IS NULL),
    'D7 chaque seance annulee porte le motif de fermeture, aucune sans motif');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.groupe_id = v_rg AND s.status IN ('planned', 'preflight') AND s.ended_at > now()), 'D8 plus aucune seance a venir');
  v_r2 := pg_temp.geste(v_admin, 'admin', v_sql);
  PERFORM pg_temp.ok((v_r2 ->> 'rejoue')::boolean, 'D9 meme cle : rejoue, rien de refait');
  v_r2 := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fermer_classe(%L::uuid, %L, %L, %L::uuid)', v_rg::text, 'fin', 'deuxieme essai', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r2 ->> 'code' = 'deja_decide' AND NOT (v_r2 ->> 'ok')::boolean AND (v_r2 -> 'params' ->> 'par') IS NOT NULL, 'D10 une autre cle sur une classe deja fermee : deja_decide, avec qui (' || v_r2::text || ')');
  PERFORM pg_temp.ok(pg_temp.journal('fermer_classe', 'fait', v_rg) = 1, 'D11 une seule ligne au journal');
  PERFORM pg_temp.ok((SELECT count(*) FROM public.factures_mensuelles) + (SELECT count(*) FROM public.versements_paie) + (SELECT count(*) FROM public.remboursements_paiement) + (SELECT count(*) FROM public.repartitions_paiement) = v_argent,
    'D12 la fermeture n''ecrit aucune ligne de facture, de paie ni de remboursement');

  -- Le collaborateur avec classes.gerer ferme la classe de la creation par le collaborateur.
  SELECT g.id INTO v_collab FROM public.groupes g WHERE g.libelle = 'CLS3 collab';
  v_r := pg_temp.geste(v_c, 'associe', pg_temp.f('SELECT public.fermer_classe(%L::uuid, %L, %L, %L::uuid)', v_collab::text, 'erreur', 'creee par erreur', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (SELECT nature_fermeture = 'erreur' FROM public.groupes WHERE id = v_collab), 'D13 le collaborateur avec classes.gerer ferme une classe (' || v_r::text || ')');
  RAISE NOTICE 'CL-S3 OK D : fermer_classe';
END
$d$;

-- ============================================================================ E. fixer_date_seance et designer_remplacant
DO $e$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_c uuid := pg_temp.cx('c'); v_d uuid;
  v_ens uuid := pg_temp.cx('ens'); v_tut uuid := pg_temp.cx('tut'); t1 uuid := pg_temp.cx('t1'); t2 uuid := pg_temp.cx('t2'); tp uuid := pg_temp.cx('tp');
  v_main uuid := pg_temp.cx('classe_main'); s1 uuid; s2 uuid; s3 uuid; r1 uuid; r2 uuid; v_r jsonb; v_r2 jsonb; v_sql text; v_debut timestamptz; v_cle uuid := gen_random_uuid();
BEGIN
  -- Un collaborateur sans la capacite seances.gerer (retiree).
  v_d := pg_temp.mk_personne('associe', 'Collab Retire');
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
  VALUES (v_d, 'seances.gerer', 'retiree', v_admin, 'fixture', gen_random_uuid());
  PERFORM pg_temp.ok(private.a_capacite('seances.gerer') IS NOT NULL, 'E0 capacite connue');

  -- Deux seances non tenues par l'academie (reportees), deux autres a venir pour le remplacement.
  PERFORM set_config('session_replication_role', 'replica', true);
  SELECT s.id INTO s1 FROM public.sessions s WHERE s.groupe_id = v_main AND s.status = 'planned' AND s.started_at > now() ORDER BY s.started_at LIMIT 1;
  SELECT s.id INTO s2 FROM public.sessions s WHERE s.groupe_id = v_main AND s.status = 'planned' AND s.started_at > now() AND s.id <> s1 ORDER BY s.started_at LIMIT 1;
  UPDATE public.sessions SET status = 'teacher_absent' WHERE id IN (s1, s2);
  INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id) VALUES (s1, v_main, t1) RETURNING id INTO r1;
  INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id) VALUES (s2, v_main, t1) RETURNING id INTO r2;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_debut := date_trunc('day', now() + interval '20 days') + interval '3 hours';

  v_sql := pg_temp.f('SELECT public.fixer_date_seance(%L::uuid, %L::timestamptz, %L, %L::uuid)', r1::text, v_debut::text, 'rattrapage', v_cle::text);
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'fixer : anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'fixer : enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'fixer : tuteur');
  PERFORM pg_temp.refuse(v_d, 'associe', v_sql, 'fixer : collaborateur dont seances.gerer est retiree');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fixer_date_seance(%L::uuid, %L::timestamptz, %L, %L::uuid)', r1::text, (now() - interval '1 day')::text, 'passe', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'date_invalide', 'E1 date passee : date_invalide (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fixer_date_seance(%L::uuid, %L::timestamptz, %L, %L::uuid)', gen_random_uuid()::text, v_debut::text, 'xyz', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'introuvable', 'E2 seance reportee inconnue ' || v_r::text);
  -- Le collaborateur par defaut (seances.gerer au catalogue) peut fixer la date, sans classes.gerer (AR12).
  v_r := pg_temp.geste(v_b, 'associe', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND (v_r -> 'donnees' ->> 'seance') IS NOT NULL, 'E3 fixer la date par le collaborateur par defaut : fait (' || v_r::text || ')');
  PERFORM pg_temp.ok((SELECT seance_nouvelle_id = (v_r -> 'donnees' ->> 'seance')::uuid AND fixee_par = v_b FROM public.seances_reportees WHERE id = r1), 'E4 la seance reportee pointe la nouvelle seance, fixee par le collaborateur');
  v_r2 := pg_temp.geste(v_b, 'associe', v_sql);
  PERFORM pg_temp.ok((v_r2 ->> 'rejoue')::boolean, 'E5 meme cle : rejoue');
  v_r2 := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fixer_date_seance(%L::uuid, %L::timestamptz, %L, %L::uuid)', r1::text, (v_debut + interval '1 day')::text, 'autre date', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r2 ->> 'code' = 'deja_decide' AND NOT (v_r2 ->> 'ok')::boolean AND (v_r2 -> 'params' ->> 'par') IS NOT NULL, 'E6 une seance deja redatee : deja_decide (' || v_r2::text || ')');
  -- Sans motif : permis pour ce geste.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fixer_date_seance(%L::uuid, %L::timestamptz, NULL, %L::uuid)', r2::text, (v_debut + interval '2 days')::text, gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean, 'E7 le motif est facultatif pour fixer une date (' || v_r::text || ')');
  PERFORM pg_temp.ok(pg_temp.journal('fixer_date_seance', 'fait', v_main) = 2, 'E8 deux lignes au journal, cible la classe');

  -- designer_remplacant : une seance a venir de la classe (planned), l'enseignante t2 parle francais.
  SELECT s.id INTO s3 FROM public.sessions s WHERE s.groupe_id = v_main AND s.status = 'planned' AND s.started_at > now() + interval '2 days' ORDER BY s.started_at LIMIT 1;
  PERFORM pg_temp.ok(s3 IS NOT NULL, 'E9 une seance a venir existe');
  -- H25, H27 (19/12/2026) : une seance ou aucun eleve ne peut entrer n'a besoin d'aucun remplacant.
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.designer_remplacant(%L::uuid, %L::uuid, false, %L, %L::uuid)', s3::text, t2::text, 'sans eleve', gen_random_uuid()::text));
  PERFORM pg_temp.ok(NOT (v_r ->> 'ok')::boolean AND v_r -> 'params' ->> 'detail' LIKE 'RemplacementSansEleve%', 'E9 bis aucun eleve ne peut entrer : refusee (' || v_r::text || ')');
  PERFORM pg_temp.membre(v_main, pg_temp.mk_eleve('Presente', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente'));
  v_sql := pg_temp.f('SELECT public.designer_remplacant(%L::uuid, %L::uuid, false, %L, %L::uuid)', s3::text, t2::text, 'absence prevenue', gen_random_uuid()::text);
  PERFORM pg_temp.refuse(v_admin, 'anon', v_sql, 'remplacant : anon');
  PERFORM pg_temp.refuse(v_ens, 'teacher', v_sql, 'remplacant : enseignant');
  PERFORM pg_temp.refuse(v_tut, 'guardian', v_sql, 'remplacant : tuteur');
  PERFORM pg_temp.refuse(v_d, 'associe', v_sql, 'remplacant : seances.gerer retiree');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.designer_remplacant(%L::uuid, %L::uuid, false, %L, %L::uuid)', s3::text, pg_temp.mk_ens('male', ARRAY['francais'], 'Homme')::text, 'essai', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'remplacant_incompatible', 'E10 remplacante incompatible : refusee, code stable (' || v_r::text || ')');
  v_r := pg_temp.geste(v_b, 'associe', v_sql);
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean AND EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = s3 AND r.evenement = 'remplacement_designe_admin'
                                                         AND r.enseignant_remplacant_id = t2 AND r.acteur_id = v_b),
    'E11 designer un remplacant par le collaborateur par defaut : fait (' || v_r::text || ')');
  v_r2 := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.designer_remplacant(%L::uuid, %L::uuid, false, %L, %L::uuid)', s3::text, t2::text, 'deuxieme', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r2 ->> 'code' = 'remplacement_deja_pris' AND NOT (v_r2 ->> 'ok')::boolean, 'E12 deuxieme designation : remplacement_deja_pris (' || v_r2::text || ')');
  v_r2 := pg_temp.geste(v_b, 'associe', v_sql);
  PERFORM pg_temp.ok((v_r2 ->> 'rejoue')::boolean, 'E13 meme cle : rejoue');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.designer_remplacant(%L::uuid, %L::uuid, false, %L, %L::uuid)', gen_random_uuid()::text, t2::text, 'xyz', gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'code' = 'introuvable', 'E14 seance inconnue');
  RAISE NOTICE 'CL-S3 OK E : fixer_date_seance et designer_remplacant';
END
$e$;

-- ============================================================================ F. Notifications, journal, catalogue, droits, anciennes fonctions
DO $f$
DECLARE
  v_admin uuid := pg_temp.cx('admin'); v_b uuid := pg_temp.cx('b'); v_c uuid := pg_temp.cx('c');
  v_ens uuid := pg_temp.cx('ens'); v_tut uuid := pg_temp.cx('tut'); t2 uuid := pg_temp.cx('t2');
  t4 uuid; t5 uuid; v_g uuid; v_h uuid; v_e uuid; v_classe uuid; v_r jsonb; v_n integer; v_noms text[]; v_f pg_catalog.regprocedure;
  v_s uuid; v_old uuid; v_rep uuid; v_def text;
BEGIN
  -- F1. Notifications : la famille et les enseignants sont prevenus par les declencheurs existants, une seule fois.
  t4 := pg_temp.mk_ens('female', ARRAY['francais'], 'Quatrieme');
  t5 := pg_temp.mk_ens('female', ARRAY['francais'], 'Cinquieme');
  PERFORM pg_temp.mk_dispo(t4, ARRAY[1, 3], ARRAY[12, 12]);
  PERFORM pg_temp.mk_dispo(t5, ARRAY[1, 3], ARRAY[12, 12]);
  v_g := pg_temp.mk_personne('guardian', 'Tutrice Notif');
  SELECT household_id INTO v_h FROM public.profiles WHERE id = v_g;
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.households SET primary_guardian_id = v_g WHERE id = v_h;
  PERFORM set_config('session_replication_role', 'origin', true);
  v_e := pg_temp.mk_eleve('Notif', 'female', 'minor', 'enfant_10_13', 'francais', 'lecture_lente', v_h);
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
           pg_catalog.jsonb_build_object('type_public', 'enfant', 'genre', 'femmes', 'langue', 'francais', 'libelle', 'CLS3 notif', 'enseignant', t4,
             'creneaux', pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('jour', 1, 'heure', 12, 'duree', 60)))::text, 'notifications', gen_random_uuid()::text));
  v_classe := (v_r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.ok(v_classe IS NOT NULL, 'F1a classe de test creee (' || v_r::text || ')');
  SET CONSTRAINTS ALL IMMEDIATE;   -- les notifications de la creation partent avant l'arrivee de l'eleve
  PERFORM pg_temp.membre(v_classe, v_e);
  -- Les declencheurs de notification se taisent pour une classe toute neuve : on la vieillit.
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.groupes SET created_at = now() - interval '2 days' WHERE id = v_classe;
  PERFORM set_config('session_replication_role', 'origin', true);
  DELETE FROM public.notifications WHERE destinataire = v_g;
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.modifier_creneaux_classe(%L::uuid, %L::jsonb, %L, %L::uuid)', v_classe::text, '[{"op":"ajouter","jour":3,"heure":12,"duree":60}]', 'ajout', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean, 'F1b creneau ajoute (' || v_r::text || ')');
  SET CONSTRAINTS ALL IMMEDIATE;
  SELECT count(*) INTO v_n FROM public.notifications WHERE destinataire = v_g AND evenement = 'creneau_change';
  PERFORM pg_temp.ok(v_n = 1, 'F1c la famille est prevenue une fois d''un changement de creneau (' || v_n || ')');
  DELETE FROM public.notifications WHERE destinataire = v_g;
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', v_classe::text, t5::text, 'changement', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean, 'F1d enseignant change (' || v_r::text || ')');
  SET CONSTRAINTS ALL IMMEDIATE;
  SELECT count(*) INTO v_n FROM public.notifications WHERE destinataire = v_g AND evenement = 'enseignant_change';
  PERFORM pg_temp.ok(v_n = 1, 'F1e la famille est prevenue une fois du changement d''enseignant (' || v_n || ')');
  PERFORM pg_temp.ok(EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = t5), 'F1f le nouvel enseignant est prevenu');
  DELETE FROM public.notifications WHERE destinataire = v_g;
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT public.fermer_classe(%L::uuid, %L, %L, %L::uuid)', v_classe::text, 'fin', 'fin du parcours', gen_random_uuid()::text));
  PERFORM pg_temp.ok((v_r ->> 'ok')::boolean, 'F1g classe fermee (' || v_r::text || ')');
  SET CONSTRAINTS ALL IMMEDIATE;
  SELECT count(*) INTO v_n FROM public.notifications WHERE destinataire = v_g AND evenement = 'classe_supprimee';
  PERFORM pg_temp.ok(v_n = 1, 'F1h la famille est prevenue une fois de la fermeture (' || v_n || ')');

  -- F2. Le catalogue des gestes.
  PERFORM pg_temp.agir(v_admin, 'admin');
  SET LOCAL ROLE authenticated;
  v_r := public.catalogue_gestes();
  RESET ROLE;
  SELECT coalesce(array_agg(x ->> 'nom' ORDER BY x ->> 'nom'), ARRAY[]::text[]) INTO v_noms FROM pg_catalog.jsonb_array_elements(v_r) x WHERE x ->> 'lot' = 'CL-S3';
  PERFORM pg_temp.ok(v_noms = ARRAY['changer_enseignant_classe', 'creer_classe', 'designer_remplacant', 'fermer_classe', 'fixer_date_seance', 'modifier_creneaux_classe', 'regler_classe'],
    'F2a le super administrateur voit les sept gestes (' || v_noms::text || ')');
  PERFORM pg_temp.ok((SELECT bool_and(x ->> 'agent' = 'jamais') FROM pg_catalog.jsonb_array_elements(v_r) x WHERE x ->> 'lot' = 'CL-S3'), 'F2b aucun agent IA n''agit sur ces gestes (agent = jamais)');
  PERFORM pg_temp.agir(v_b, 'associe');
  SET LOCAL ROLE authenticated;
  v_r := public.catalogue_gestes();
  RESET ROLE;
  SELECT coalesce(array_agg(x ->> 'nom' ORDER BY x ->> 'nom'), ARRAY[]::text[]) INTO v_noms FROM pg_catalog.jsonb_array_elements(v_r) x WHERE x ->> 'lot' = 'CL-S3';
  PERFORM pg_temp.ok(v_noms = ARRAY['designer_remplacant', 'fixer_date_seance'], 'F2c le collaborateur par defaut ne voit que les deux gestes de seances (' || v_noms::text || ')');
  v_r := pg_temp.geste(v_b, 'associe', 'SELECT public.mes_capacites()');
  PERFORM pg_temp.ok(v_r -> 'capacites' ? 'seances.gerer' AND NOT (v_r -> 'capacites' ? 'classes.gerer'), 'F2d mes_capacites : seances.gerer par defaut, pas classes.gerer');

  -- F3. Droits : authenticated seulement.
  FOREACH v_f IN ARRAY ARRAY[
    'public.creer_classe(text,jsonb,text,uuid)'::pg_catalog.regprocedure,
    'public.changer_enseignant_classe(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.regler_classe(uuid,jsonb,text,uuid)'::pg_catalog.regprocedure,
    'public.modifier_creneaux_classe(uuid,jsonb,text,uuid)'::pg_catalog.regprocedure,
    'public.fermer_classe(uuid,text,text,uuid)'::pg_catalog.regprocedure,
    'public.fixer_date_seance(uuid,timestamptz,text,uuid)'::pg_catalog.regprocedure,
    'public.designer_remplacant(uuid,uuid,boolean,text,uuid)'::pg_catalog.regprocedure] LOOP
    PERFORM pg_temp.ok(pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
                       AND NOT pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
                       AND NOT pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
                       AND NOT pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE')
                       AND (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""'] AND p.provolatile = 'v' FROM pg_catalog.pg_proc p WHERE p.oid = v_f),
      'F3 droits et attributs de ' || v_f::text);
  END LOOP;
  PERFORM pg_temp.ok(NOT pg_catalog.has_function_privilege('authenticated', 'private.cl_code_refus(text)'::pg_catalog.regprocedure, 'EXECUTE')
                     AND NOT pg_catalog.has_function_privilege('anon', 'private.cl_niveaux_debutants()'::pg_catalog.regprocedure, 'EXECUTE'), 'F3b aides privees fermees');

  -- F4. Les anciennes fonctions repondent toujours : la direction, comme avant ; un collaborateur sans la capacite, refuse.
  v_old := (pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT to_jsonb(public.creer_classe_creneaux_admin(%L::uuid, %L, %L, 5::smallint, %L, %L::jsonb, %L, NULL::smallint))',
              t4::text, 'enfant', 'CLS3 ancienne', 'Europe/Paris', '[{"jour":2,"heure":13,"duree":60}]', 'femmes')) #>> '{}')::uuid;
  PERFORM pg_temp.ok(v_old IS NOT NULL AND EXISTS (SELECT 1 FROM public.groupes WHERE id = v_old AND teacher_id = t4), 'F4a creer_classe_creneaux_admin : la direction cree encore une classe');
  PERFORM pg_temp.refuse_exc(v_b, 'associe', pg_temp.f('SELECT public.reaffecter_enseignant_classe(%L::uuid, %L::uuid, %L)', v_old::text, t5::text, 'essai'), 'F4b reaffecter par un collaborateur sans classes.gerer');
  PERFORM pg_temp.refuse_exc(v_ens, 'teacher', pg_temp.f('SELECT public.cloturer_groupe(%L::uuid, %L)', v_old::text, 'essai'), 'F4c cloturer par un enseignant');
  PERFORM pg_temp.refuse_exc(v_tut, 'guardian', pg_temp.f('SELECT public.cloturer_groupe(%L::uuid, %L)', v_old::text, 'essai'), 'F4d cloturer par un tuteur');
  PERFORM pg_temp.refuse_exc(v_admin, 'anon', pg_temp.f('SELECT public.cloturer_groupe(%L::uuid, %L)', v_old::text, 'essai'), 'F4e cloturer par anon');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT to_jsonb(public.reaffecter_enseignant_classe(%L::uuid, %L::uuid, %L))', v_old::text, t4::text, 'meme titulaire'));
  PERFORM pg_temp.ok(v_r ->> 'etat' = 'deja_en_place', 'F4f reaffecter_enseignant_classe : meme forme de reponse qu''avant');
  PERFORM pg_temp.ok(pg_catalog.pg_get_function_result('public.cloturer_groupe(uuid,text)'::pg_catalog.regprocedure) = 'void'
                     AND pg_catalog.pg_get_function_result('public.reaffecter_enseignant_classe(uuid,uuid,text)'::pg_catalog.regprocedure) = 'jsonb'
                     AND pg_catalog.pg_get_function_result('public.fixer_nouvelle_date_seance(uuid,timestamptz)'::pg_catalog.regprocedure) = 'uuid', 'F4g les signatures et types de retour des anciennes fonctions n''ont pas change');
  -- designer_remplacant_admin (3 parametres) : le collaborateur par defaut (seances.gerer) l'appelle sans classes.gerer.
  SELECT s.id INTO v_s FROM public.sessions s WHERE s.groupe_id = v_old AND s.status = 'planned' AND s.started_at > now() + interval '2 days' ORDER BY s.started_at LIMIT 1;
  v_rep := pg_temp.mk_ens('female', ARRAY['francais'], 'Remplacante');
  PERFORM pg_temp.membre(v_old, pg_temp.mk_eleve('Ancienne', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente'));
  v_r := pg_temp.geste(v_b, 'associe', pg_temp.f('SELECT public.designer_remplacant_admin(%L::uuid, %L::uuid, %L::uuid)', v_s::text, v_rep::text, gen_random_uuid()::text));
  PERFORM pg_temp.ok(v_r ->> 'etat' = 'designe', 'F4h designer_remplacant_admin (ancienne fonction) : repond au collaborateur qui a seances.gerer (' || v_r::text || ')');
  v_r := pg_temp.geste(v_admin, 'admin', pg_temp.f('SELECT to_jsonb(public.cloturer_groupe(%L::uuid, %L))', v_old::text, 'ancienne fermeture'));
  PERFORM pg_temp.ok((SELECT ended_at IS NOT NULL FROM public.groupes WHERE id = v_old), 'F4i cloturer_groupe : la direction ferme encore une classe');

  -- F5. Le journal : une ligne par geste abouti, cible la classe, motif et details ; les refus metier aussi.
  PERFORM pg_temp.ok((SELECT count(DISTINCT geste) FROM private.ge_journal WHERE issue = 'fait' AND cible_type = 'classe'
                       AND geste IN ('creer_classe', 'changer_enseignant_classe', 'regler_classe', 'modifier_creneaux_classe', 'fermer_classe', 'fixer_date_seance', 'designer_remplacant')) = 7,
    'F5a les sept gestes ont ecrit au journal (cible classe)');
  PERFORM pg_temp.ok((SELECT count(*) FROM private.ge_journal WHERE issue = 'refuse' AND cible_type = 'classe') >= 10, 'F5b les refus metier sont journalises');
  PERFORM pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.ge_journal WHERE geste IN ('creer_classe', 'regler_classe', 'fermer_classe', 'changer_enseignant_classe', 'modifier_creneaux_classe') AND issue = 'fait' AND motif IS NULL),
    'F5c motif au journal pour les gestes qui l''exigent');
  RAISE NOTICE 'CL-S3 OK F : notifications, catalogue, droits, anciennes fonctions, journal';
END
$f$;
ROLLBACK;
