-- VERSEMENTS AUX ENSEIGNANTS : les outils communs à scenarios_versements_ordres.sql (lot 1) et à
-- scenarios_versements_gestes.sql (lot 2). Inclus par \ir, en tête. Rien n'est écrit ici : seulement des fonctions
-- temporaires. Aucune donnée réelle : noms inventés, adresses @test.invalid, références de compte fictives.
-- Le montant dû vient du vrai relevé de paie (une prime par enseignant) : aucune fonction n'est remplacée.

-- ------------------------------------------------------------------
-- Appeler, vérifier, poser les personnes et les réglages
-- ------------------------------------------------------------------
-- Une séquence survit au ROLLBACK : elle compte les contrôles passés.
CREATE TEMP SEQUENCE controles;
GRANT USAGE ON SEQUENCE controles TO anon;

CREATE FUNCTION pg_temp.id(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS
  $$ SELECT ('5e100000-0000-4000-8000-0000000000' || p)::uuid $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'VERSEMENTS ROUGE : %', p_label;
  END IF;
  PERFORM pg_catalog.nextval('controles');
  RAISE NOTICE 'OK %', p_label;
END $$;

-- L'appel d'une personne connectée, comme par la passerelle : son résultat, ou {"code", "refus"} si le serveur refuse.
CREATE FUNCTION pg_temp.par(p_qui text, p_role text, p_sql text, p_aal text DEFAULT 'aal2') RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE
  v_qui text := CASE WHEN p_qui IS NULL THEN '' ELSE '5e100000-0000-4000-8000-0000000000' || p_qui END;
  v_jwt text := pg_catalog.json_build_object('sub', v_qui, 'aal', p_aal,
                  'app_metadata', pg_catalog.json_build_object('role', p_role))::text;
  v jsonb;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', v_qui, true);
  PERFORM pg_catalog.set_config('test.uid', v_qui, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
EXCEPTION WHEN OTHERS THEN
  RETURN pg_catalog.jsonb_build_object('code', SQLSTATE, 'refus', SQLERRM);
END $$;

-- Une réponse attendue refusée : p_attendu est un code (42501, RV001) ou une clé (versement_...).
CREATE FUNCTION pg_temp.refus(p_reponse jsonb, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_reponse IS NULL OR NOT (p_reponse ? 'refus')
     OR p_attendu NOT IN (p_reponse ->> 'code', p_reponse ->> 'refus') THEN
    RAISE EXCEPTION 'VERSEMENTS ROUGE : % (attendu %, rendu %)', p_label, p_attendu, p_reponse;
  END IF;
  PERFORM pg_catalog.nextval('controles');
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Une écriture directe, sans passer par les fonctions, attendue refusée.
CREATE FUNCTION pg_temp.refus_direct(p_sql text, p_attendu text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v jsonb;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    v := pg_catalog.jsonb_build_object('code', SQLSTATE, 'refus', SQLERRM);
  END;
  PERFORM pg_temp.refus(v, p_attendu, p_label);
END $$;

-- Les textes d'appel.
CREATE FUNCTION pg_temp.preparer(p_ens text, p_voie text, p_cle text, p_motif text DEFAULT NULL, p_mois date DEFAULT '2026-10-01')
RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.versement_ordre_preparer(%L, %L, %L, %L, %L)',
    pg_temp.id(p_ens), p_mois, p_voie, pg_temp.id(p_cle), p_motif) $$;
CREATE FUNCTION pg_temp.decider(p_ordre jsonb, p_decision text, p_cle text, p_motif text DEFAULT NULL)
RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.finance_validation_decider(%L, %L, %L, %L)',
    p_ordre ->> 'validationId', p_decision, p_motif, pg_temp.id(p_cle)) $$;
CREATE FUNCTION pg_temp.annuler(p_ordre jsonb, p_motif text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT public.versement_ordre_annuler(%L, %L)', p_ordre ->> 'id', p_motif) $$;
CREATE FUNCTION pg_temp.export() RETURNS text LANGUAGE sql AS
  $$ SELECT 'SELECT public.versement_export_wise(DATE ''2026-10-01'')'::text $$;
CREATE FUNCTION pg_temp.passer(p_ordre jsonb, p_etat text, p_suite text DEFAULT '') RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('UPDATE public.versement_ordres SET etat = %L %s WHERE id = %L', p_etat, p_suite, p_ordre ->> 'id') $$;
-- L'état d'un ordre et de sa demande, lus dans les tables.
CREATE FUNCTION pg_temp.etats(p_ordre jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT o.etat || '/' || v.etat FROM public.versement_ordres o JOIN public.finance_validations v ON v.id = o.validation_id
   WHERE o.id = (p_ordre ->> 'id')::uuid $$;
-- Où est un enseignant dans le fichier Wise rendu : 'fichier', ou la raison de sa mise à part.
CREATE FUNCTION pg_temp.place(p_export jsonb, p_ens text) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(
    (SELECT m ->> 'raison' FROM pg_catalog.jsonb_array_elements(p_export -> 'manquants') m
      WHERE m ->> 'enseignantId' = pg_temp.id(p_ens)::text),
    (SELECT 'fichier' FROM pg_catalog.jsonb_array_elements(p_export -> 'lignes') l
      WHERE l::text LIKE '%vo-' || p_ens || '@test.invalid%')) $$;
-- Une séance tenue de b4, une élève présente du début à la fin, sans point de fin de séance.
CREATE FUNCTION pg_temp.seance(p_id text, p_debut timestamptz) RETURNS void LANGUAGE sql AS $$
  SET LOCAL session_replication_role = replica;
  INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, finance_started_at, finance_ended_at, status, groupe_id)
  VALUES (pg_temp.id(p_id), pg_temp.id('b4'), p_debut, p_debut + interval '1 hour', p_debut, p_debut + interval '1 hour',
          'ended', pg_temp.id('51'));
  INSERT INTO public.session_participants(session_id, profile_id, role)
  VALUES (pg_temp.id(p_id), pg_temp.id('e1'), 'student');
  INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts)
  SELECT pg_temp.id(p_id), pg_temp.id(p), t::public.session_event_type, p_debut + sorti * interval '1 hour'
    FROM (VALUES ('joined', 0), ('left', 1)) AS x(t, sorti), unnest(ARRAY['b4', 'e1']) p ORDER BY sorti;
  SET LOCAL session_replication_role = origin $$;

-- a1, a2 : direction ; ac, ad : comptabilité ; c1 : contrôle ; d1 : tuteur ; e1 : élève ; b1 à b7 : enseignants.
-- Dû d'octobre 2026 : b1 120 $, b2 90 $, b3 300 $, b5 40 $, b6 150 $, b7 70 $ ; de novembre : b4 50 $.
CREATE FUNCTION pg_temp.poser() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO auth.users(id, email)
  SELECT pg_temp.id(x), 'vo-' || x || '@test.invalid'
    FROM unnest(ARRAY['a1','a2','ac','ad','c1','d1','e1','b1','b2','b3','b4','b5','b6','b7']) AS x;
  INSERT INTO public.households(id, timezone) VALUES (pg_temp.id('f1'), 'Europe/Paris');
  INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
  SELECT pg_temp.id(x.id), 'VO-' || upper(x.id), x.role::public.app_role,
         CASE WHEN x.role IN ('guardian', 'student') THEN pg_temp.id('f1') END, x.prenom, 'Essai',
         (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
         'female'::public.gender
    FROM (VALUES ('a1','admin','Aicha'), ('a2','admin','Khadija'), ('ac','accountant','Karima'),
                 ('ad','accountant','Salma'), ('c1','controller','Nour'), ('d1','guardian','Amina'),
                 ('e1','student','Yasmine'), ('b1','teacher','Fatou'), ('b2','teacher','Mariam'),
                 ('b3','teacher','Hawa'), ('b4','teacher','Safia'), ('b5','teacher','Zahra'),
                 ('b6','teacher','Rokia'), ('b7','teacher','Leila')) AS x(id, role, prenom);
  INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
  VALUES (pg_temp.id('e1'), 'minor'::public.student_type, 'standard'::public.interface_mode);
  INSERT INTO public.revenus_enseignant_autres(enseignant_id, mois, nature, libelle, montant_minor, devise,
                                               cle_idempotence, attribue_par)
  SELECT pg_temp.id(x.e), x.mois::date, 'prime', 'Prime d''essai', x.montant, 'USD', 'vo-prime-' || x.e, pg_temp.id('a1')
    FROM (VALUES ('b1','2026-10-01',12000), ('b2','2026-10-01',9000), ('b3','2026-10-01',30000),
                 ('b4','2026-11-01',5000), ('b5','2026-10-01',4000), ('b6','2026-10-01',15000),
                 ('b7','2026-10-01',7000)) AS x(e, mois, montant);
  -- Un compte chez Stripe pour chacune, sauf b5 ; b1 en a un aussi chez Payoneer.
  INSERT INTO public.versement_beneficiaires(enseignant_id, voie, environnement, reference_prestataire, reference_moyen,
                                             pays, devise, quatre_derniers, etat_prestataire, valide_par, valide_le)
  SELECT pg_temp.id(x.e), x.voie, 'reel', x.voie || '_compte_' || x.e, 'moyen_' || x.e || '_a', 'SN', 'XOF', '0001', 'pret',
         pg_temp.id('a1'), pg_catalog.now()
    FROM (VALUES ('b1','stripe'), ('b2','stripe'), ('b3','stripe'), ('b4','stripe'), ('b6','stripe'), ('b7','stripe'),
                 ('b1','payoneer')) AS x(e, voie);
  -- Des coordonnées bancaires validées pour b1, b2 et b7 : la voie Wise d'aujourd'hui.
  INSERT INTO public.versement_coordonnees(id, profile_id, prestataire, devise_cible, titulaire, numero_compte, swift,
                                           adresse_pays, adresse_ville, adresse_ligne, valide_le, valide_par)
  SELECT pg_temp.id(x.c), pg_temp.id(x.e), 'wise', 'USD', x.nom || ' Essai', '0000' || x.c || '1234', 'ABCDSNDA', 'SN',
         'Dakar', 'Plateau', pg_catalog.now(), pg_temp.id('a1')
    FROM (VALUES ('b1','91','Fatou'), ('b2','92','Mariam'), ('b7','97','Leila')) AS x(e, c, nom);
END $$;
-- La direction allume Stripe, Payoneer et Wise, et pose les plafonds : 200 $ par versement, 250 $ par jour.
CREATE FUNCTION pg_temp.ouvrir() RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.app_config(key, value)
  VALUES ('versement.stripe_actif', 'true'), ('versement.payoneer_actif', 'true'), ('versement.wise_actif', 'true'),
         ('versement.plafond_unitaire_mineur', '20000'), ('versement.plafond_jour_mineur', '25000')
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value $$;

-- ------------------------------------------------------------------
-- Deux vraies sessions (dblink)
-- ------------------------------------------------------------------
-- Une session de plus, avec l'outil d'appel de celle-ci.
CREATE FUNCTION pg_temp.session(p_nom text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM dblink_connect(p_nom, pg_catalog.format('dbname=%s user=%s port=%s host=%s', pg_catalog.current_database(),
    current_user, pg_catalog.current_setting('port'),
    pg_catalog.split_part(pg_catalog.current_setting('unix_socket_directories'), ',', 1)));
  PERFORM dblink_exec(p_nom, pg_catalog.regexp_replace(
    pg_catalog.pg_get_functiondef('pg_temp.par(text,text,text,text)'::regprocedure), 'pg_temp_[0-9]+\.', 'pg_temp.'));
END $$;
CREATE FUNCTION pg_temp.texte(p_qui text, p_role text, p_sql text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_catalog.format('SELECT pg_temp.par(%L, %L, %L)', p_qui, p_role, p_sql) $$;
-- Un appel seul, validé.
CREATE FUNCTION pg_temp.seul(p_qui text, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v jsonb;
BEGIN
  PERFORM pg_temp.session('seul');
  SELECT t.r INTO v FROM dblink('seul', pg_temp.texte(p_qui, p_role, p_sql)) AS t(r jsonb);
  PERFORM dblink_disconnect('seul');
  RETURN v;
END $$;
-- Vrai dès que p_n appels attendent un verrou de geste ; faux au bout de cinq secondes.
CREATE FUNCTION pg_temp.attendre(p_n integer) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  FOR i IN 1..100 LOOP
    IF (SELECT count(*) FROM pg_catalog.pg_locks l JOIN pg_catalog.pg_database d ON d.oid = l.database
         WHERE d.datname = pg_catalog.current_database() AND l.locktype = 'advisory' AND NOT l.granted) = p_n THEN
      RETURN true;
    END IF;
    PERFORM pg_catalog.pg_sleep(0.05);
  END LOOP;
  RETURN false;
END $$;
-- La première session appelle et garde sa transaction ouverte ; la seconde appelle pendant ce temps. p_ensemble : cette
-- session-ci tient d'abord le verrou commun, et le rend quand les deux appels sont en route.
CREATE FUNCTION pg_temp.croiser(p_1 text, p_2 text, p_ensemble boolean DEFAULT false) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE
  v_1 jsonb;
  v_2 jsonb;
  v_attend boolean := true;
BEGIN
  PERFORM pg_temp.session('un');
  PERFORM pg_temp.session('deux');
  IF p_ensemble THEN
    PERFORM pg_catalog.pg_advisory_lock(pg_catalog.hashtextextended('versements', 0));
    PERFORM dblink_send_query('un', p_1);
    v_attend := pg_temp.attendre(1);
  ELSE
    PERFORM dblink_exec('un', 'BEGIN');
    SELECT t.r INTO v_1 FROM dblink('un', p_1) AS t(r jsonb);
  END IF;
  PERFORM dblink_send_query('deux', p_2);
  v_attend := v_attend AND pg_temp.attendre(CASE WHEN p_ensemble THEN 2 ELSE 1 END);
  IF p_ensemble THEN
    PERFORM pg_catalog.pg_advisory_unlock(pg_catalog.hashtextextended('versements', 0));
    SELECT t.r INTO v_1 FROM dblink_get_result('un') AS t(r jsonb);
  ELSE
    PERFORM dblink_exec('un', 'COMMIT');
  END IF;
  SELECT t.r INTO v_2 FROM dblink_get_result('deux') AS t(r jsonb);
  PERFORM dblink_disconnect('un');
  PERFORM dblink_disconnect('deux');
  RETURN pg_catalog.jsonb_build_object('attend', v_attend, 'un', v_1, 'deux', v_2);
END $$;
