-- RESTES-CL (R-07 et R-08, 11/12/2026) : scenarios des migrations 20261211150000_restes_cl_demande_classe_sans_prof
-- et 20261211150100_restes_cl_horaires_minutes. Prenoms et noms FICTIFS. Chaque cas est une sous-transaction annulee.
--  A. R-07a : la notification d'UNE demande porte l'adresse de la demande (cloche ET file d'envoi poussee) ; regroupee,
--     l'adresse de la page ; l'adresse d'une demande est admise par le CHECK, une adresse mal formee refusee.
--  B. R-07b : la lecture d'une demande en entier rend attente_depassee (vrai au-dela de 48 h) et alerte_heures.
--  C. R-07c : groupes_admin() rend une classe sans enseignant (teacher_id nul) ; groupes_admin_avec_minutes aussi, avec minute.
--  D. R-07d : affecter un enseignant sans disponibilite declaree : fait, avec l'avertissement ; avec la disponibilite : sans ;
--     tout le reste du predicat refuse encore (chevauchement).
--  E. R-08 predicat : une classe a 18:30 demande la disponibilite des heures 18 ET 19 ; une classe a 19:15 chevauche celle de
--     18:30 (refus), une classe a 19:30 non ; message "heure H:MM" a la minute, "heure H" a l'heure pleine.
--  F. R-08 modifier l'horaire : la minute change seule, l'ancre la prend, les seances renaissent a la nouvelle minute ;
--     ajouter un creneau a 20:45 ; deplacer l'ancre avec une minute ; variantes avec fuseau ; retirer l'ancre : la classe
--     prend la minute de l'autre creneau ; minute 20 refusee ; les anciennes signatures gardent l'heure pleine.
--  G. R-08 pilotage par horaire : 18:30 a sa ligne, 18:00 la sienne ; l'id d'une ligne a l'heure pleine ne change pas.
--  H. R-08 apercu : l'heure de La Mecque a la minute ; a la minute 0, la meme reponse qu'avant.
--  I. Droits : aucune des nouvelles fonctions n'est executable par anon.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans les deux migrations.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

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
    pg_catalog.jsonb_build_object('sub', p_admin, 'role', 'authenticated',
      'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_admin::text, true);
END $$;
-- Une famille (tuteur titulaire, enfant avec photo) ; rend l'eleve.
CREATE FUNCTION pg_temp.fam(p_fuseau text DEFAULT 'Europe/Paris') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); e uuid; g uuid;
BEGIN
  e := pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, true);
  PERFORM pg_temp.photo(e);
  g := pg_temp.mk_tuteur(f);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.households SET primary_guardian_id = g, timezone = p_fuseau WHERE id = f;
  UPDATE auth.users SET email = 'tuteur-' || g::text || '@exemple.invalid' WHERE id = g;
  UPDATE public.student_profiles SET annee_naissance = 2018 WHERE profile_id = e;
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN e;
END $$;
CREATE FUNCTION pg_temp.tuteur_de(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT h.primary_guardian_id FROM public.profiles p JOIN public.households h ON h.id = p.household_id WHERE p.id = p_eleve $$;
CREATE FUNCTION pg_temp.foyer(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT p.household_id FROM public.profiles p WHERE p.id = p_eleve $$;
-- Une demande, declencheurs actifs, a p_heure:p_minute dans p_fuseau, les memes jours.
CREATE FUNCTION pg_temp.dem(p_eleve uuid, p_jours integer[], p_heure integer, p_minute integer DEFAULT 0,
  p_fuseau text DEFAULT 'Europe/Paris') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales,
                                                minutes_locales, source, niveau_declare)
  VALUES (p_eleve, 'enfant', 'francais', p_fuseau, p_jours::smallint[],
          pg_catalog.array_fill(p_heure, ARRAY[pg_catalog.cardinality(p_jours)])::smallint[],
          CASE WHEN p_minute <> 0 THEN pg_catalog.array_fill(p_minute, ARRAY[pg_catalog.cardinality(p_jours)])::smallint[] END,
          'personnalisee', 'lecture_lente')
  RETURNING id INTO v;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.cle(p_d uuid) RETURNS text LANGUAGE sql AS $$
  SELECT v.cle FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = p_d $$;
-- Les debuts (heure de Paris, HH24:MI) des seances vivantes d'une classe, distincts.
CREATE FUNCTION pg_temp.debuts(p_classe uuid) RETURNS text[] LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.array_agg(DISTINCT pg_catalog.to_char(s.started_at AT TIME ZONE 'Europe/Paris', 'HH24:MI')),
                  '{}'::text[])
    FROM public.sessions s WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL $$;
CREATE FUNCTION pg_temp.nb_seances(p_classe uuid) RETURNS integer LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.sessions s WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL $$;
CREATE FUNCTION pg_temp.feuille(p_ens uuid, p_creneaux text) RETURNS uuid LANGUAGE sql AS $$
  SELECT (pg_temp.q(pg_catalog.format(
    'SELECT to_jsonb(public.creer_classe_creneaux_admin(%L::uuid, %L, NULL, NULL::smallint, %L, %L::jsonb, %L))',
    p_ens, 'enfant', 'Europe/Paris', p_creneaux, 'femmes')) #>> '{}')::uuid $$;

-- Un compteur de lignes de la liste des classes pour la direction (vue par_horaire), en JSON.
CREATE FUNCTION pg_temp.par_horaire() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q('SELECT public.lister_classes(''par_horaire'', NULL, ''{}''::jsonb, NULL, NULL, 100)') $$;
-- Les debuts (heure de Paris) des seances NON annulees d'une classe, distincts.
CREATE FUNCTION pg_temp.debuts_vivants(p_classe uuid) RETURNS text[] LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.array_agg(DISTINCT pg_catalog.to_char(s.started_at AT TIME ZONE 'Europe/Paris', 'HH24:MI')), '{}'::text[])
    FROM public.sessions s WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL AND s.status <> 'canceled' $$;
-- Une classe sans enseignant, a l'heure et a la minute donnees (geste creer_classe).
CREATE FUNCTION pg_temp.classe_sans_prof(p_jour integer, p_heure integer, p_minute integer) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
         pg_catalog.format('{"type_public":"enfant","genre":"femmes","langue":"francais","creneaux":[{"jour":%s,"heure":%s,"minute":%s,"duree":60}]}',
           p_jour, p_heure, p_minute), 'classe sans enseignant', gen_random_uuid()));
  IF NOT (r ->> 'ok')::boolean THEN RAISE EXCEPTION 'creer_classe : %', r; END IF;
  RETURN (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
END $$;
CREATE FUNCTION pg_temp.affecter(p_classe uuid, p_ens uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q(pg_catalog.format('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)',
    p_classe, p_ens, 'affectation d''essai', gen_random_uuid())) $$;

-- ===== A. R-07a : la notification d'une demande ouvre la demande, aussi par la file poussee
DO $cas$ DECLARE adm uuid; e1 uuid; e2 uuid; d1 uuid; d2 uuid; v_n record; v_push text; v_code text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
  VALUES (adm, 'https://push.exemple.invalid/' || gen_random_uuid()::text, pg_catalog.rpad('A', 90, 'a'), pg_catalog.rpad('b', 20, 'b'));
  e1 := pg_temp.fam();
  d1 := pg_temp.dem(e1, ARRAY[1, 3], 18, 0);
  SELECT n.destination, (n.params ->> 'nb')::integer AS nb, n.params ->> 'derniere_id' AS demande, n.id AS id INTO v_n
    FROM public.notifications n WHERE n.destinataire = adm AND n.evenement = 'creneaux_nouvelles_demandes'
   ORDER BY n.cree_le DESC LIMIT 1;
  PERFORM pg_temp.verifier(v_n.nb = 1 AND v_n.demande = d1::text AND v_n.destination = '/admin/operations/demandes-creneaux/' || d1::text,
    'une demande : la notification ouvre la demande : ' || coalesce(v_n.destination, 'rien'));
  SELECT s.destination INTO v_push FROM public.push_sortants s WHERE s.notification_id = v_n.id;
  PERFORM pg_temp.verifier(v_push = '/admin/operations/demandes-creneaux/' || d1::text,
    'la file poussee porte la meme adresse : ' || coalesce(v_push, 'aucune ligne'));
  -- Une deuxieme demande regroupe la notification : elle ouvre la page, la meme ligne est mise a jour.
  e2 := pg_temp.fam();
  d2 := pg_temp.dem(e2, ARRAY[1, 3], 18, 0);
  SELECT n.destination, (n.params ->> 'nb')::integer AS nb, n.id AS id INTO v_n
    FROM public.notifications n WHERE n.destinataire = adm AND n.evenement = 'creneaux_nouvelles_demandes'
   ORDER BY n.cree_le DESC LIMIT 1;
  PERFORM pg_temp.verifier(v_n.nb = 2 AND v_n.destination = '/admin/operations/demandes-creneaux',
    'deux demandes : la notification regroupee ouvre la page : ' || coalesce(v_n.destination, 'rien'));
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) = 1 FROM public.notifications n
                             WHERE n.destinataire = adm AND n.evenement = 'creneaux_nouvelles_demandes'),
    'une seule notification regroupee');
  -- Le CHECK : l'adresse d'une demande est admise, une adresse mal formee refusee.
  v_code := pg_temp.erreur_de(pg_catalog.format(
    'INSERT INTO public.notifications (destinataire, evenement, destination) VALUES (%L, %L, %L)',
    adm, 'creneaux_resume_matin', '/admin/operations/demandes-creneaux/pas-un-uuid'));
  PERFORM pg_temp.verifier(v_code = '23514', 'adresse mal formee refusee : ' || v_code);
  v_code := pg_temp.erreur_de(pg_catalog.format(
    'INSERT INTO public.notifications (destinataire, evenement, destination) VALUES (%L, %L, %L)',
    adm, 'creneaux_resume_matin', '/admin/operations/demandes-creneaux/' || d1::text));
  PERFORM pg_temp.verifier(v_code = 'aucune erreur', 'adresse d''une demande admise : ' || v_code);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A-notification-demande', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. R-07b : attente depassee et delai prevu sur la demande en entier
DO $cas$ DECLARE adm uuid; e1 uuid; d1 uuid; j jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  e1 := pg_temp.fam();
  d1 := pg_temp.dem(e1, ARRAY[2, 4], 17, 0);
  j := pg_temp.q(pg_catalog.format('SELECT public.demande_creneau_direction(%L)', d1));
  PERFORM pg_temp.verifier(j IS NOT NULL AND (j ->> 'alerte_heures')::integer = 48 AND (j ->> 'attente_depassee')::boolean IS FALSE,
    'demande fraiche : delai 48 h, pas depassee : ' || coalesce(j::text, 'rien'));
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.demandes_horaires_famille SET created_at = pg_catalog.now() - interval '50 hours' WHERE id = d1;
  PERFORM set_config('session_replication_role', 'origin', true);
  j := pg_temp.q(pg_catalog.format('SELECT public.demande_creneau_direction(%L)', d1));
  PERFORM pg_temp.verifier((j ->> 'attente_depassee')::boolean AND (j ->> 'alerte_heures')::integer = 48
    AND (j ->> 'attente_minutes')::bigint >= 50 * 60, 'apres 50 h : depassee : ' || j::text);
  PERFORM pg_temp.regler('demandes_creneaux.alerte_heures', '72'::jsonb);
  j := pg_temp.q(pg_catalog.format('SELECT public.demande_creneau_direction(%L)', d1));
  PERFORM pg_temp.verifier((j ->> 'alerte_heures')::integer = 72 AND NOT (j ->> 'attente_depassee')::boolean,
    'le reglage est lu : 72 h, 50 h ne depasse plus : ' || j::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-attente-depassee', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. R-07c : une classe sans enseignant est rendue par groupes_admin()
DO $cas$ DECLARE adm uuid; c uuid; c2 uuid; t uuid; j jsonb; l jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  c := pg_temp.classe_sans_prof(2, 18, 30);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  c2 := pg_temp.mk_classe('RCL avec prof', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[10], 'Europe/Paris', 5, t);
  j := pg_temp.q('SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x)) FROM public.groupes_admin() x');
  l := (SELECT x FROM pg_catalog.jsonb_array_elements(j) x WHERE x ->> 'groupe_id' = c::text);
  PERFORM pg_temp.verifier(l IS NOT NULL AND l ->> 'teacher_id' IS NULL AND l ->> 'teacher_prenom' IS NULL
    AND (l ->> 'actif')::boolean AND l ->> 'nombre_membres' = '0', 'groupes_admin() rend la classe sans enseignant : ' || coalesce(l::text, 'absente'));
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(j) x WHERE x ->> 'groupe_id' = c2::text AND x ->> 'teacher_id' = t::text),
    'la classe avec enseignant reste rendue, avec son enseignant');
  j := pg_temp.q('SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x)) FROM public.groupes_admin_avec_minutes() x');
  l := (SELECT x FROM pg_catalog.jsonb_array_elements(j) x WHERE x ->> 'groupe_id' = c::text);
  PERFORM pg_temp.verifier(l IS NOT NULL AND (l ->> 'minute_local')::integer = 30 AND (l ->> 'hour_local')::integer = 18 AND l ->> 'teacher_id' IS NULL,
    'groupes_admin_avec_minutes : 18:30 sans enseignant : ' || coalesce(l::text, 'absente'));
  l := (SELECT x FROM pg_catalog.jsonb_array_elements(j) x WHERE x ->> 'groupe_id' = c2::text);
  PERFORM pg_temp.verifier((l ->> 'minute_local')::integer = 0, 'une classe a l''heure pleine : minute 0');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-groupes-admin', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. R-07d : affecter un enseignant sans disponibilite declaree : on avertit
DO $cas$ DECLARE adm uuid; c uuid; t_sans uuid; t_avec uuid; r jsonb; v_code text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  c := pg_temp.classe_sans_prof(2, 18, 30);
  t_sans := pg_temp.mk_ens('female', ARRAY['francais'], 'SansDispo');
  r := pg_temp.affecter(c, t_sans);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'sansDisponibilite')::boolean, 'affecte, avec l''avertissement : ' || r::text);
  PERFORM pg_temp.verifier((SELECT g.teacher_id = t_sans AND g.etat = 'active' FROM public.groupes g WHERE g.id = c)
    AND pg_temp.debuts_vivants(c) = ARRAY['18:30'], 'la classe est active, ses seances naissent a 18:30 : ' || pg_temp.debuts_vivants(c)::text);
  PERFORM pg_temp.verifier((SELECT (j.details ->> 'sans_disponibilite')::boolean
                              FROM private.ge_journal j WHERE j.geste = 'changer_enseignant_classe' AND j.cible_id = c ORDER BY j.cree_le DESC LIMIT 1),
    'le journal du geste le dit');
  -- Avec la disponibilite des heures 18 et 19 (la classe dure de 18:30 a 19:30) : pas d'avertissement.
  c := pg_temp.classe_sans_prof(3, 18, 30);
  t_avec := pg_temp.mk_ens('female', ARRAY['francais'], 'AvecDispo');
  PERFORM pg_temp.mk_dispo(t_avec, ARRAY[3, 3], ARRAY[18, 19]);
  r := pg_temp.affecter(c, t_avec);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND NOT (r -> 'donnees' ->> 'sansDisponibilite')::boolean, 'disponible : aucun avertissement : ' || r::text);
  -- Disponible a 18 h seulement : la fin de la classe (19:30) n'est pas couverte : avertissement, mais affecte.
  c := pg_temp.classe_sans_prof(4, 18, 30);
  t_avec := pg_temp.mk_ens('female', ARRAY['francais'], 'Partielle');
  PERFORM pg_temp.mk_dispo(t_avec, ARRAY[4], ARRAY[18]);
  r := pg_temp.affecter(c, t_avec);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'sansDisponibilite')::boolean, 'disponibilite partielle : avertissement : ' || r::text);
  -- Le reste du predicat refuse encore : un enseignant qui a deja une classe sur ce creneau.
  c := pg_temp.classe_sans_prof(2, 18, 30);
  r := pg_temp.affecter(c, t_sans);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'chevauchement', 'chevauchement toujours refuse : ' || r::text);
  PERFORM pg_temp.verifier((SELECT g.teacher_id IS NULL AND g.etat = 'en_attente_enseignant' FROM public.groupes g WHERE g.id = c), 'la classe attend toujours');
  -- Un enseignant d'une autre langue : refuse.
  t_avec := pg_temp.mk_ens('female', ARRAY['anglais'], 'Anglophone');
  r := pg_temp.affecter(c, t_avec);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'regle_refusee', 'langue : refuse : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-affecter-sans-disponibilite', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. R-08 : le predicat d'affectation mesure a la minute
DO $cas$ DECLARE adm uuid; t uuid; c uuid; c2 uuid; v_msg text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Minutes');
  PERFORM pg_temp.mk_dispo(t, ARRAY[2, 2], ARRAY[18, 19]);
  c := pg_temp.classe_sans_prof(2, 18, 30);
  -- Disponible 18 h et 19 h : une classe de 18:30 a 19:30 est couverte.
  PERFORM app_private.verifier_affectation_enseignant_base(c, t, true);
  -- Disponible 18 h seulement : non couverte, le message dit "18:30".
  c2 := pg_temp.classe_sans_prof(5, 18, 30);
  PERFORM pg_temp.mk_dispo(t, ARRAY[5], ARRAY[18]);
  v_msg := pg_temp.erreur_de(pg_catalog.format('SELECT app_private.verifier_affectation_enseignant_base(%L, %L, true)', c2, t));
  PERFORM pg_temp.verifier(v_msg <> 'aucune erreur', 'non couverte : refus (' || v_msg || ')');
  BEGIN
    PERFORM app_private.verifier_affectation_enseignant_base(c2, t, true);
  EXCEPTION WHEN OTHERS THEN
    PERFORM pg_temp.verifier(SQLERRM LIKE 'enseignant non disponible: jour 5, heure 18:30,%', 'message a la minute : ' || SQLERRM);
  END;
  -- A l'heure pleine, le message d'avant : "heure 20".
  c2 := pg_temp.classe_sans_prof(6, 20, 0);
  BEGIN
    PERFORM app_private.verifier_affectation_enseignant_base(c2, t, true);
    PERFORM pg_temp.verifier(false, 'devait refuser (aucune disponibilite le samedi)');
  EXCEPTION WHEN OTHERS THEN
    PERFORM pg_temp.verifier(SQLERRM LIKE 'enseignant non disponible: jour 6, heure 20,%', 'message a l''heure pleine inchange : ' || SQLERRM);
  END;
  -- Collision a la minute : l'enseignant tient mardi 18:30-19:30 ; une classe a 19:15 le chevauche (a l'heure pleine, 18-19
  -- et 19-20 ne se chevauchaient pas : c'etait accepte a tort), une classe a 19:30 non.
  PERFORM pg_temp.affecter(c, t);
  PERFORM pg_temp.mk_dispo(t, ARRAY[2, 2], ARRAY[20, 21]);
  c2 := pg_temp.classe_sans_prof(2, 19, 15);
  v_msg := pg_temp.erreur_de(pg_catalog.format('SELECT app_private.verifier_affectation_enseignant_base(%L, %L, false)', c2, t));
  PERFORM pg_temp.verifier(v_msg <> 'aucune erreur', '19:15 chevauche 18:30-19:30 : ' || v_msg);
  c2 := pg_temp.classe_sans_prof(2, 19, 30);
  v_msg := pg_temp.erreur_de(pg_catalog.format('SELECT app_private.verifier_affectation_enseignant_base(%L, %L, false)', c2, t));
  PERFORM pg_temp.verifier(v_msg = 'aucune erreur', '19:30 ne chevauche pas : ' || v_msg);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-predicat-minutes', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F. R-08 : modifier l'horaire d'une classe existante, a la minute
DO $cas$ DECLARE adm uuid; t uuid; c uuid; n integer; v_code text; v_g record; v_paris timestamp; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Horaire');
  -- Disponibilites larges : toutes les heures utiles, tous les jours.
  PERFORM pg_temp.mk_dispo(t, ARRAY[1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,6,6,6,6,7,7,7,7], ARRAY[17,18,19,20,17,18,19,20,17,18,19,20,17,18,19,20,17,18,19,20,16,17,18,19,16,17,18,19]);
  c := pg_temp.feuille(t, '[{"jour":1,"heure":18,"duree":60},{"jour":4,"heure":18,"duree":60}]');
  PERFORM pg_temp.verifier(pg_temp.debuts_vivants(c) = ARRAY['18:00'], 'au depart, 18:00 : ' || pg_temp.debuts_vivants(c)::text);
  -- La minute change seule : le creneau d'ancrage (lundi 18:00) passe a 18:30.
  n := (pg_temp.q(pg_catalog.format('SELECT to_jsonb(public.modifier_creneau_classe_admin(%L::uuid, 1, 18, 1, 18, 60, %L, 30))', c, 'minute seule')) #>> '{}')::integer;
  SELECT g.minute_local AS m, g.hour_local AS h, g.weekday AS w INTO v_g FROM public.groupes g WHERE g.id = c;
  PERFORM pg_temp.verifier(v_g.m = 30 AND v_g.h = 18 AND v_g.w = 1, 'la classe (ancre) porte 18:30 : ' || v_g::text);
  PERFORM pg_temp.verifier((SELECT gc.minute_local = 30 FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = 1 AND gc.hour_local = 18),
    'son creneau aussi');
  PERFORM pg_temp.verifier((SELECT gc.minute_local = 0 FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = 4 AND gc.hour_local = 18),
    'l''autre creneau garde 18:00');
  PERFORM pg_temp.verifier((SELECT pg_catalog.bool_and(pg_catalog.to_char(s.started_at AT TIME ZONE 'Europe/Paris', 'HH24:MI') = '18:30')
                              FROM public.sessions s WHERE s.groupe_id = c AND s.deleted_at IS NULL AND s.status <> 'canceled'
                               AND pg_catalog.date_part('isodow', s.started_at AT TIME ZONE 'Europe/Paris') = 1)
    AND (SELECT pg_catalog.count(*) > 0 FROM public.sessions s WHERE s.groupe_id = c AND s.status <> 'canceled'
          AND pg_catalog.date_part('isodow', s.started_at AT TIME ZONE 'Europe/Paris') = 1)
    AND (SELECT pg_catalog.bool_and(pg_catalog.to_char(s.started_at AT TIME ZONE 'Europe/Paris', 'HH24:MI') = '18:00')
           FROM public.sessions s WHERE s.groupe_id = c AND s.status <> 'canceled'
            AND pg_catalog.date_part('isodow', s.started_at AT TIME ZONE 'Europe/Paris') = 4),
    'les seances du lundi naissent a 18:30, celles du jeudi restent a 18:00');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) > 0 FROM public.sessions s WHERE s.groupe_id = c AND s.status = 'canceled'
                              AND pg_catalog.to_char(s.started_at AT TIME ZONE 'Europe/Paris', 'HH24:MI') = '18:00'),
    'les seances a venir de 18:00 du lundi sont annulees (jamais effacees)');
  -- Rien ne change : 0.
  n := (pg_temp.q(pg_catalog.format('SELECT to_jsonb(public.modifier_creneau_classe_admin(%L::uuid, 1, 18, 1, 18, 60, %L, 30))', c, 'rien')) #>> '{}')::integer;
  PERFORM pg_temp.verifier(n = 0, 'meme creneau, meme minute : rien (0) : ' || n);
  -- Minute 20 et minute nulle : refusees.
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT public.modifier_creneau_classe_admin(%L::uuid, 1, 18, 1, 18, 60, %L, 20)', c, 'x'));
  PERFORM pg_temp.verifier(v_code = '22023', 'minute 20 refusee : ' || v_code);
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT public.modifier_creneau_classe_admin(%L::uuid, 1, 18, 1, 18, 60, %L, NULL)', c, 'x'));
  PERFORM pg_temp.verifier(v_code = '22023', 'minute absente refusee : ' || v_code);
  -- Ajouter un creneau a 20:45 le mercredi.
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.ajouter_creneau_classe_admin(%L::uuid, 3, 19, 60, 45)', c));
  PERFORM pg_temp.verifier((SELECT gc.minute_local = 45 FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = 3 AND gc.hour_local = 19)
    AND pg_temp.debuts_vivants(c) @> ARRAY['19:45'], 'creneau ajoute a 19:45 : ' || pg_temp.debuts_vivants(c)::text);
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT public.ajouter_creneau_classe_admin(%L::uuid, 3, 20, 60, 10)', c));
  PERFORM pg_temp.verifier(v_code = '22023', 'ajouter a la minute 10 : refuse : ' || v_code);
  -- Deplacer le creneau du jeudi (non ancre) au vendredi 17:15.
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.modifier_creneau_classe_admin(%L::uuid, 4, 18, 5, 17, 60, %L, 15)', c, 'deplacement'));
  PERFORM pg_temp.verifier((SELECT gc.minute_local = 15 FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = 5 AND gc.hour_local = 17)
    AND pg_temp.debuts_vivants(c) @> ARRAY['17:15'], 'jeudi 18:00 devient vendredi 17:15 : ' || pg_temp.debuts_vivants(c)::text);
  -- Le creneau d'ancrage est deplace avec une minute : la classe suit.
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.modifier_creneau_classe_admin(%L::uuid, 1, 18, 2, 18, 60, %L, 45)', c, 'ancre deplacee'));
  SELECT g.minute_local AS m, g.hour_local AS h, g.weekday AS w INTO v_g FROM public.groupes g WHERE g.id = c;
  PERFORM pg_temp.verifier(v_g.w = 2 AND v_g.h = 18 AND v_g.m = 45
    AND (SELECT gc.minute_local = 45 FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = 2 AND gc.hour_local = 18),
    'l''ancre est mardi 18:45 : ' || v_g::text);
  -- Variante avec fuseau (celui de la classe) : meme chemin.
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.modifier_creneau_classe_fuseau(%L::uuid, 5, 17, 5, 17, 60, %L, %L, 30)', c, 'avec fuseau', 'Europe/Paris'));
  PERFORM pg_temp.verifier((SELECT gc.minute_local = 30 FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = 5 AND gc.hour_local = 17),
    'modifier_creneau_classe_fuseau : 17:30');
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.ajouter_creneau_classe_fuseau(%L::uuid, 1, 17, 60, %L, 15)', c, 'Europe/Paris'));
  PERFORM pg_temp.verifier((SELECT gc.minute_local = 15 FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = 1 AND gc.hour_local = 17),
    'ajouter_creneau_classe_fuseau : 17:15');
  -- Heure saisie a Kolkata (UTC+5:30, sans heure d'ete) : 22:30 donne 18:00 l'hiver et 19:00 l'ete a Paris, une minute entiere :
  -- acceptee.
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.ajouter_creneau_classe_fuseau(%L::uuid, 6, 22, 60, %L, 30)', c, 'Asia/Kolkata'));
  v_paris := private.hmc_instant(6, 22, 30, 'Asia/Kolkata', 0, pg_catalog.now()) AT TIME ZONE 'Europe/Paris';
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) = 1 AND pg_catalog.bool_and(gc.minute_local = 0) FROM public.groupe_creneaux gc
                              WHERE gc.groupe_id = c AND gc.weekday = 6 AND gc.hour_local = pg_catalog.date_part('hour', v_paris)),
    'Kolkata 22:30 converti a l''heure de Paris, minute 0 : ' || pg_catalog.to_char(v_paris, 'HH24:MI'));
  -- Retirer le creneau d'ancrage (mardi 18:45) : l'ancre passe sur un autre creneau et prend sa minute.
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.retirer_creneau_classe_admin(%L::uuid, 2, 18, %L)', c, 'retrait de l''ancre'));
  SELECT g.minute_local AS m, g.hour_local AS h, g.weekday AS w INTO v_g FROM public.groupes g WHERE g.id = c;
  PERFORM pg_temp.verifier(v_g.m = (SELECT gc.minute_local FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = v_g.w AND gc.hour_local = v_g.h),
    'la classe porte la minute de son nouveau creneau d''ancrage : ' || v_g::text);
  -- Les anciennes signatures : heure pleine, comme avant.
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.ajouter_creneau_classe_admin(%L::uuid, 7, 17)', c));
  PERFORM pg_temp.verifier((SELECT gc.minute_local = 0 FROM public.groupe_creneaux gc WHERE gc.groupe_id = c AND gc.weekday = 7 AND gc.hour_local = 17),
    'ancienne signature : 17:00');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('F-modifier-horaire', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== G. R-08 : le pilotage par horaire a la minute
DO $cas$ DECLARE adm uuid; c1 uuid; c2 uuid; c3 uuid; j jsonb; l1 jsonb; l2 jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  c1 := pg_temp.classe_sans_prof(3, 18, 30);
  c2 := pg_temp.classe_sans_prof(3, 18, 0);
  c3 := pg_temp.classe_sans_prof(3, 18, 30);
  j := pg_temp.par_horaire();
  l1 := (SELECT x FROM pg_catalog.jsonb_array_elements(j -> 'lignes') x WHERE (x ->> 'jour')::integer = 3 AND (x ->> 'heure')::integer = 18 AND (x ->> 'minute')::integer = 30);
  l2 := (SELECT x FROM pg_catalog.jsonb_array_elements(j -> 'lignes') x WHERE (x ->> 'jour')::integer = 3 AND (x ->> 'heure')::integer = 18 AND (x ->> 'minute')::integer = 0);
  PERFORM pg_temp.verifier(l1 IS NOT NULL AND (l1 ->> 'classes')::integer >= 2 AND l2 IS NOT NULL AND (l2 ->> 'classes')::integer >= 1,
    '18:30 a sa ligne (au moins 2 classes), 18:00 la sienne : ' || coalesce(l1::text, 'rien') || ' / ' || coalesce(l2::text, 'rien'));
  PERFORM pg_temp.verifier(l2 ->> 'id' = 'enfant|3|18|Europe/Paris' AND l1 ->> 'id' = 'enfant|3|18|Europe/Paris|30',
    'l''id d''une ligne a l''heure pleine ne change pas : ' || (l2 ->> 'id') || ' / ' || (l1 ->> 'id'));
  PERFORM pg_temp.verifier((l1 ->> 'classesSansEnseignant')::integer >= 2, 'ses classes sans enseignant sont comptees');
  -- Un filtre sur l'heure garde les deux lignes.
  j := pg_temp.q('SELECT public.lister_classes(''par_horaire'', NULL, ''{"jour":3,"heure":18}''::jsonb, NULL, NULL, 100)');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(j -> 'lignes') >= 2, 'le filtre jour et heure garde les deux lignes : ' || coalesce((j ->> 'total'), 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('G-pilotage-par-horaire', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== H. R-08 : l'apercu "heure de La Mecque" a la minute
DO $cas$ DECLARE adm uuid; a jsonb; a0 jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  a := pg_temp.q('SELECT public.apercu_creneau_academie_minutes(''Asia/Kolkata'', 2, 18, 30, ''Europe/Paris'')');
  PERFORM pg_temp.verifier(a ->> 'maintenant' = pg_catalog.to_char(private.hmc_instant(2, 18, 30, 'Europe/Paris', 0, now()) AT TIME ZONE 'Asia/Kolkata', 'HH24:MI')
    AND (a ->> 'jour_maintenant')::integer = pg_catalog.date_part('isodow', private.hmc_instant(2, 18, 30, 'Europe/Paris', 0, now()) AT TIME ZONE 'Asia/Kolkata')::integer,
    'mardi 18:30 a Paris, vu de Kolkata : ' || a::text);
  -- A la minute 0 : la meme reponse que la fonction d'avant.
  a := pg_temp.q('SELECT public.apercu_creneau_academie_minutes(''Africa/Conakry'', 3, 18, 0, ''Europe/Paris'')');
  a0 := pg_temp.q('SELECT public.apercu_creneau_academie(''Africa/Conakry'', 3, 18, ''Europe/Paris'')');
  PERFORM pg_temp.verifier(a = a0, 'minute 0 : identique a apercu_creneau_academie : ' || a::text || ' / ' || a0::text);
  -- Un passage a l'heure d'ete : meme reponse que l'ancienne fonction, a la minute 0, pour un fuseau qui change.
  a := pg_temp.q('SELECT public.apercu_creneau_academie_minutes(''America/New_York'', 3, 18, 0, ''Europe/Paris'')');
  a0 := pg_temp.q('SELECT public.apercu_creneau_academie(''America/New_York'', 3, 18, ''Europe/Paris'')');
  PERFORM pg_temp.verifier(a = a0, 'minute 0 avec changement d''heure : identique : ' || a::text || ' / ' || a0::text);
  a := pg_temp.q('SELECT public.apercu_creneau_academie_minutes(''America/New_York'', 3, 18, 30, ''Europe/Paris'')');
  PERFORM pg_temp.verifier(a ->> 'maintenant' = pg_catalog.to_char(private.hmc_instant(3, 18, 30, 'Europe/Paris', 0, now()) AT TIME ZONE 'America/New_York', 'HH24:MI'),
    'New York, 18:30 a Paris : ' || a::text);
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT public.apercu_creneau_academie_minutes(''Asia/Kolkata'', 2, 18, 20, ''Europe/Paris'')') = '22023',
    'minute 20 refusee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('H-apercu-minutes', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== I. Les droits
DO $cas$ DECLARE v_sig text; BEGIN
  FOREACH v_sig IN ARRAY ARRAY[
    'public.ajouter_creneau_classe_admin(uuid,integer,integer,integer,integer)',
    'public.modifier_creneau_classe_admin(uuid,integer,integer,integer,integer,integer,text,integer)',
    'public.ajouter_creneau_classe_fuseau(uuid,integer,integer,integer,text,integer)',
    'public.modifier_creneau_classe_fuseau(uuid,integer,integer,integer,integer,integer,text,text,integer)',
    'public.groupes_admin_avec_minutes()', 'public.apercu_creneau_academie_minutes(text,integer,integer,integer,text)',
    'public.groupes_admin()', 'public.changer_enseignant_classe(uuid,uuid,text,uuid)'] LOOP
    PERFORM pg_temp.verifier(NOT has_function_privilege('anon', v_sig, 'EXECUTE') AND has_function_privilege('authenticated', v_sig, 'EXECUTE'),
      'droits de ' || v_sig);
  END LOOP;
  PERFORM pg_temp.verifier(NOT has_function_privilege('authenticated', 'private.cl_disponibilite_manque(uuid,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.cl_par_horaire_minutes()', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'app_private.creneaux_de_classe_minutes(uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'private.horaire_vers_fuseau_classe_minutes(uuid,integer,integer,integer,text)', 'EXECUTE'),
    'aides privees sans droit client');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('I-droits', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'restes_cl : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_restes_cl : un cas est rouge'; END IF;
END $fin$;
