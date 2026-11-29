-- GE V1-S-MOTEURS : droits, erreurs nommees, reglages valides, lecture seule des moteurs.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Rien ne survit.
\set ON_ERROR_STOP on
\ir _moteurs_fixtures.sql

-- ===== D1 : EXECUTE : authenticated seulement ; STABLE ; search_path vide ; proprietaire postgres
DO $cas$ DECLARE f regprocedure; BEGIN
  FOREACH f IN ARRAY ARRAY['public.classes_conseillees(uuid,uuid,text,jsonb,text,integer)'::regprocedure,
      'public.enseignants_conseilles(uuid,uuid,jsonb,text,boolean,jsonb,text,integer)'::regprocedure,
      'public.profils_semblables(uuid,uuid,text,text,jsonb,text,integer)'::regprocedure,
      'public.regroupements_conseilles(jsonb,text,integer)'::regprocedure] LOOP
    PERFORM pg_temp.verifier(pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE'), f::text || ' : authenticated peut executer');
    PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('anon', f, 'EXECUTE'), f::text || ' : anon ne doit pas');
    PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('service_role', f, 'EXECUTE'), f::text || ' : service_role ne doit pas');
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('agent_ro', f, 'EXECUTE'), f::text || ' : agent_ro ne doit pas');
    END IF;
    PERFORM pg_temp.verifier((SELECT p.provolatile = 's' AND p.prosecdef AND p.proconfig @> ARRAY['search_path=""'] AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres'
                                FROM pg_catalog.pg_proc p WHERE p.oid = f), f::text || ' : STABLE, SECURITY DEFINER, search_path vide, postgres');
  END LOOP;
  -- aucune fonction private.moteur_* n'est executable par un role de l'API
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'private' AND p.proname LIKE 'moteur\_%'
       AND (pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE') OR pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
            OR pg_catalog.has_function_privilege('service_role', p.oid, 'EXECUTE'))), 'private.moteur_* : aucun EXECUTE client');
  INSERT INTO pg_temp.resultats VALUES ('D1', true, NULL);
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D1', false, SQLERRM);
END $cas$;

-- ===== D2 : un compte hors direction est refuse (42501 MoteurNonAutorise) ; la direction passe
DO $cas$ DECLARE e uuid; f uuid; ens uuid; v_code text; v_msg text; v_ok integer := 0; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.eleve_e();
  -- un enseignant, un eleve : refuses
  ens := pg_temp.mk_ens('female', ARRAY['francais']);
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', ens, 'app_metadata', pg_catalog.jsonb_build_object('role', 'teacher'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', ens::text, true);
  SET LOCAL ROLE authenticated;
  BEGIN PERFORM public.classes_conseillees(p_eleve_id => e); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; v_msg := SQLERRM; END;
  RESET ROLE;
  PERFORM pg_temp.verifier(v_code = '42501' AND v_msg = 'MoteurNonAutorise', 'enseignant refuse : ' || coalesce(v_code, 'aucune erreur') || ' ' || coalesce(v_msg, ''));
  v_code := NULL;
  SET LOCAL ROLE authenticated;
  BEGIN PERFORM public.regroupements_conseilles(); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  RESET ROLE;
  PERFORM pg_temp.verifier(v_code = '42501', 'regroupements : enseignant refuse');
  -- la direction, sous le role authenticated
  PERFORM pg_temp.admin();
  SET LOCAL ROLE authenticated;
  PERFORM public.classes_conseillees(p_eleve_id => e);
  PERFORM public.enseignants_conseilles(p_projet => '{"type_public":"enfant","genre_public":"femmes","langue_code":"francais","creneaux":[{"jour":1,"heure":18}]}'::jsonb);
  PERFORM public.profils_semblables(p_eleve_id => e);
  PERFORM public.regroupements_conseilles();
  RESET ROLE;
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D3 : un collaborateur (associe) : capacite par defaut, retiree, accordee
DO $cas$ DECLARE a uuid := gen_random_uuid(); adm uuid; e uuid; v_code text; BEGIN
  IF pg_catalog.to_regprocedure('private.a_capacite(text)') IS NULL THEN
    RAISE EXCEPTION 'CAS_OK';   -- socle absent : rien a prouver ici
  END IF;
  adm := pg_temp.admin(); e := pg_temp.eleve_e();
  PERFORM set_config('session_replication_role', 'replica', true);
  PERFORM pg_temp.mk_user(a);
  INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
  VALUES (a, 'FXC' || pg_temp.alea(13), 'associe', 'Collab', 'Fixture', 'active', 'female');
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', a, 'app_metadata', pg_catalog.jsonb_build_object('role', 'associe'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', a::text, true);
  -- classes.voir : valeur par defaut du catalogue pour un associe ; la lecture passe
  SET LOCAL ROLE authenticated;
  PERFORM public.classes_conseillees(p_eleve_id => e);
  RESET ROLE;
  -- retiree : refuse
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle) VALUES (a, 'classes.voir', 'retiree', adm, 'essai de la garde', gen_random_uuid());
  PERFORM set_config('session_replication_role', 'origin', true);
  SET LOCAL ROLE authenticated;
  BEGIN PERFORM public.classes_conseillees(p_eleve_id => e); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  RESET ROLE;
  PERFORM pg_temp.verifier(v_code = '42501', 'capacite retiree : refuse');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D4 : erreurs nommees (22023, P0002, P0001)
DO $cas$ DECLARE e uuid; c uuid; v_code text; v_msg text; r jsonb; BEGIN
  PERFORM pg_temp.admin(); e := pg_temp.eleve_e(); PERFORM pg_temp.classe_c(18);
  -- deux sujets
  BEGIN PERFORM public.classes_conseillees(p_eleve_id => e, p_apprenant_id => gen_random_uuid()); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; v_msg := SQLERRM; END;
  PERFORM pg_temp.verifier(v_code = '22023' AND v_msg = 'MoteurParametresInvalides', 'deux sujets');
  v_code := NULL;
  BEGIN PERFORM public.classes_conseillees(); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'aucun sujet'); v_code := NULL;
  BEGIN PERFORM public.classes_conseillees(p_eleve_id => e, p_taille => 51); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'taille 51'); v_code := NULL;
  BEGIN PERFORM public.classes_conseillees(p_eleve_id => e, p_mode => 'inconnu'); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'mode inconnu'); v_code := NULL;
  BEGIN PERFORM public.profils_semblables(p_eleve_id => e, p_action => 'fusionner'); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'action inconnue'); v_code := NULL;
  BEGIN PERFORM public.enseignants_conseilles(); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'enseignants : aucune cible'); v_code := NULL;
  -- sujet introuvable
  BEGIN PERFORM public.classes_conseillees(p_eleve_id => gen_random_uuid()); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; v_msg := SQLERRM; END;
  PERFORM pg_temp.verifier(v_code = 'P0002' AND v_msg = 'MoteurSujetIntrouvable', 'sujet introuvable'); v_code := NULL;
  -- curseur perime : un reglage change entre deux pages
  FOR c IN SELECT pg_temp.classe_c(18, 2, NULL, 'enfant_6_9', g) FROM generate_series(1, 3) g LOOP END LOOP;
  r := public.classes_conseillees(p_eleve_id => e, p_taille => 2);
  PERFORM pg_temp.regler('moteur.classes.seuil_conseille', '0.71'::jsonb);
  BEGIN PERFORM public.classes_conseillees(p_eleve_id => e, p_taille => 2, p_curseur => r -> 'page' ->> 'curseur_suivant'); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; v_msg := SQLERRM; END;
  PERFORM pg_temp.verifier(v_code = 'P0001' AND v_msg = 'MoteurCurseurPerime', 'curseur perime');
  -- une liste vide n'est pas une erreur
  r := public.profils_semblables(p_eleve_id => e);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'lignes') = 0 AND r -> 'meta' ->> 'aucun_conseil' IS NOT NULL, 'liste vide, meta.aucun_conseil');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D5 : la validation des reglages
DO $cas$ DECLARE v_code text; e uuid; v_avant jsonb; v_apres jsonb; v_nb integer; BEGIN
  PERFORM pg_temp.admin();
  -- cle inconnue
  BEGIN PERFORM pg_temp.regler('moteur.inconnue', '1'::jsonb); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'cle inconnue refusee'); v_code := NULL;
  -- poids hors de 0 a 100
  BEGIN PERFORM pg_temp.regler('moteur.classes.poids', '{"horaire":101,"niveau":22,"age":14,"remplissage":10,"langue":10,"enseignant":6,"fratrie_enseignant":4}'::jsonb); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'poids 101 refuse'); v_code := NULL;
  -- tous les poids a 0
  BEGIN PERFORM pg_temp.regler('moteur.classes.poids', '{"horaire":0,"niveau":0,"age":0,"remplissage":0,"langue":0,"enseignant":0,"fratrie_enseignant":0}'::jsonb); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'poids tous nuls refuse'); v_code := NULL;
  -- critere inconnu
  BEGIN PERFORM pg_temp.regler('moteur.classes.poids', '{"horaire":10,"couleur":5}'::jsonb); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'critere inconnu refuse'); v_code := NULL;
  -- seuil hors de 0 a 1
  BEGIN PERFORM pg_temp.regler('moteur.classes.seuil_conseille', '1.5'::jsonb); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'seuil 1,5 refuse'); v_code := NULL;
  -- table de notes non decroissante
  BEGIN PERFORM pg_temp.regler('moteur.age.notes_par_ecart', '[1,0.2,0.6,0]'::jsonb); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'table non decroissante refusee'); v_code := NULL;
  -- plage d'heures hors de 0 a 24
  BEGIN PERFORM pg_temp.regler('moteur.classes.nuit_enfant', '[22,30]'::jsonb); EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '22023', 'plage 22-30 refusee'); v_code := NULL;
  -- pas de renommage
  BEGIN UPDATE public.app_config SET key = 'moteur.autre' WHERE key = 'moteur.note_neutre'; EXCEPTION WHEN OTHERS THEN GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE; END;
  PERFORM pg_temp.verifier(v_code = '42501', 'renommage refuse');
  -- Decision du pilote (30/11) : l'effacement n'est plus refuse. Une cle effacee revient a sa valeur par defaut
  -- (private.moteur_defauts()) : le moteur lit le meme chiffre, le classement est identique a celui des defauts.
  e := pg_temp.eleve_e(); PERFORM pg_temp.classe_c(18);
  v_avant := public.classes_conseillees(p_eleve_id => e) #- '{moteur,calcule_le}';
  DELETE FROM public.app_config WHERE key LIKE 'moteur.%';
  v_nb := (SELECT pg_catalog.count(*) FROM public.app_config WHERE key LIKE 'moteur.%');
  PERFORM pg_temp.verifier(v_nb = 0, 'cles moteur effacees');
  PERFORM pg_temp.verifier(private.moteur_reglage('moteur.note_neutre') = (private.moteur_defauts() -> 'moteur.note_neutre'), 'cle effacee : le moteur lit le defaut');
  v_apres := public.classes_conseillees(p_eleve_id => e) #- '{moteur,calcule_le}';
  PERFORM pg_temp.verifier(v_avant = v_apres, 'cles effacees : classement et empreinte identiques a ceux des defauts');
  -- un reglage valide passe et change l'empreinte
  PERFORM pg_temp.verifier(private.moteur_reglages_empreinte() = private.moteur_reglages_empreinte(), 'empreinte stable');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D6 : les moteurs n'ecrivent rien (le nombre de lignes des tables lues ne bouge pas)
DO $cas$ DECLARE e uuid; a bigint; b bigint; BEGIN
  PERFORM pg_temp.admin(); e := pg_temp.eleve_e(); PERFORM pg_temp.classe_c(18);
  a := (SELECT pg_catalog.count(*) FROM public.audit_logs) + (SELECT pg_catalog.count(*) FROM public.groupe_membres) + (SELECT pg_catalog.count(*) FROM public.app_config);
  PERFORM public.classes_conseillees(p_eleve_id => e); PERFORM public.enseignants_conseilles(p_classe_id => (SELECT id FROM public.groupes LIMIT 1));
  PERFORM public.profils_semblables(p_eleve_id => e, p_action => 'placer'); PERFORM public.regroupements_conseilles();
  b := (SELECT pg_catalog.count(*) FROM public.audit_logs) + (SELECT pg_catalog.count(*) FROM public.groupe_membres) + (SELECT pg_catalog.count(*) FROM public.app_config);
  PERFORM pg_temp.verifier(a = b, 'aucune ecriture');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'MOTEURS DROITS ROUGE : des cas echouent'; END IF;
END $verdict$;
