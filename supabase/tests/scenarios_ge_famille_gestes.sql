-- GE V1-FAMILLE-GESTES (29/11/2026) : scenarios de K7 (le tuteur suit aussi des cours), de lire_famille (role, profil
-- retire, profil d'eleve de chaque adulte, doubles retires) et du geste « Profil en double » (K11) avec son inverse.
--   0. Droits : les trois gestes ne sont executables que par authenticated, les aides privees par personne ; catalogue.
--   1. K7 : reussi (profil autonomous adulte_18_plus, titulaire_profile_id = la personne, langue, niveau, role et
--      titulaire du foyer inchanges, journal, audit, notification, avant et apres), visible dans Eleves sans classe et
--      dans lire_famille ; rejoue (meme cle) ; meme cle et autres valeurs ; nouvelle cle (deja_fait) ; autre personne
--      (deja_decide) ; refus a_retablir, deja eleve, mineur, autre role, langue et niveau invalides ; sans capacite ;
--      collaborateur qui a la capacite.
--   2. K2 sur une titulaire tutrice qui apprend : role et titulaire gardes ; lire_famille dit profilRetire, puis
--      apprend apres retablir_profil_eleve. Second adulte qui apprend, autres adultes (qui apprend, retire).
--   3. Profil en double : famille A (double mineur de la titulaire qui apprend : factures du double annulees, mois
--      courant compris car la titulaire y est aussi facturee, mois a venir ; celles de la titulaire et son credit
--      intacts ; seances passees gardees ; place hors classe a venir comptee et non touchee ; aucune ligne de
--      retraits_comptes ; banni puis retabli ; pause annulee qui ne revient pas), famille B (double sans historique,
--      retire par un collaborateur qui a la capacite), refus pour chaque historique (dont une commande de recharge en
--      cours), refus si le double est le titulaire, un compte de l'equipe rattache a un foyer, un tuteur qui a recu un
--      profil par K7, la personne qui agit, une autre famille, un profil garde non eleve, une seance en cours, sans
--      capacite ; factures (K11 precise) : mois passe sans facture du garde refuse (facture_sans_equivalent), annule
--      des que le garde y est facture, mois a venir annule seul, remise de fratrie a revoir ; rejeu ; deja_fait avec un
--      autre profil garde ; inverse (factures et pauses restent annulees) ; lire_famille doublesRetires.
--   3 bis. V1-DOUBLE-VERROUS (20261210198200) : l'ordre des verrous du geste lu dans son code (verrou consultatif du
--      foyer, commandes en cours, facturation, puis lignes du foyer et des profils ; preuve a deux sessions dans
--      concurrence_ge_double_verrous.sh) ; rangARevoir et rangARevoirProfils avec trois enfants et deux mois.
--   3 ter. V1-GESTES-SUITE (20261210198400) : la bourse du double. Une bourse retiree ne compte pas ; une bourse active
--      sans equivalent chez le garde refuse (bourse_a_reporter : aucune bourse, autre nature, mois non couverts, bourse
--      retiree du garde, pour mille plus petit, autre montant ou autre devise), ou reste dans historique_a_fusionner
--      avec un autre historique ; une bourse equivalente (meme nature, mois couverts, remise au moins egale, ou meme
--      montant) est fermee par le geste (retiree_le, retiree_par, gardee dans avant.annule.bourses), rouverte par
--      l'inverse, sauf si le profil porte entre-temps une autre bourse active ; verrou des bourses apres les profils.
--   4. Rien n'est supprime : les comptes de lignes des tables touchees ne baissent jamais.
-- Rejoue sur une base neuve, apres stub_auth.sql, toutes les migrations et les migrations du lot. Tout est annule a
-- la fin. Un echec leve 'GE-FAMILLE ROUGE : ...'. Donnees de test seulement, aucun nom reel.
BEGIN;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'GE-FAMILLE ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'GE-FAMILLE OK : %', p_label;
END $$;

CREATE FUNCTION pg_temp.moi(p_uid uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_j text := jsonb_build_object('app_metadata', jsonb_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_uid::text, true);
  PERFORM set_config('test.uid', p_uid::text, true);
  PERFORM set_config('request.jwt.claims', v_j, true);
  PERFORM set_config('test.jwt', v_j, true);
END $$;

CREATE FUNCTION pg_temp.refus_sql(p_sql text, p_etat text, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'GE-FAMILLE ROUGE : % (aucun refus)', p_label USING ERRCODE = 'XX999';
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = 'XX999' THEN RAISE; END IF;
    IF SQLSTATE <> p_etat THEN
      RAISE EXCEPTION 'GE-FAMILLE ROUGE : % (% au lieu de %)', p_label, SQLSTATE, p_etat;
    END IF;
  END;
  RAISE NOTICE 'GE-FAMILLE OK : %', p_label;
END $$;

CREATE FUNCTION pg_temp.n_journal(p_geste text) RETURNS bigint
LANGUAGE sql AS $$ SELECT count(*) FROM private.ge_journal j WHERE j.geste = p_geste AND j.issue = 'fait' $$;

CREATE FUNCTION pg_temp.p(p_n integer) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT ('fa000000-0000-4000-8000-0000000000' || lpad(p_n::text, 2, '0'))::uuid $$;

CREATE FUNCTION pg_temp.f(p_n text) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT ('fa0000ff-0000-4000-8000-0000000000' || p_n)::uuid $$;

-- ---------------------------------------------------------------------------
-- Fixtures
-- ---------------------------------------------------------------------------
-- Le schema auth de Supabase porte banned_until (absent du stub) : le geste du double le lit au catalogue.
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS banned_until timestamptz;

INSERT INTO auth.users (id, email) SELECT pg_temp.p(n), 'ge-famille-' || n || '@example.test'
  FROM unnest(ARRAY[1, 2, 3, 4, 5, 11, 12, 21, 22, 23, 30, 31, 32, 33, 41, 42, 51, 52, 53, 61, 62, 63, 71, 72]) AS n;

INSERT INTO public.households (id, timezone, usage_inscription) VALUES
  (pg_temp.f('01'), 'Europe/Paris', 'famille'),  -- F1 : titulaire qui apprend, un enfant
  (pg_temp.f('02'), 'Europe/Paris', 'famille'),  -- F2 : titulaire et second adulte sans profil d'eleve, un enfant
  (pg_temp.f('03'), 'Europe/Paris', 'famille'),  -- F3 : titulaire, second adulte, un adulte de role eleve, un enfant
  (pg_temp.f('0a'), 'Europe/Paris', 'famille'),  -- famille A : la titulaire qui apprend et son double mineur
  (pg_temp.f('0b'), 'Europe/Paris', 'famille'),  -- famille B : deux profils du meme garcon
  (pg_temp.f('0c'), 'Europe/Paris', 'famille'),  -- famille C : un double, pour les refus d'historique
  (pg_temp.f('0d'), 'Europe/Paris', 'famille');  -- famille D : un enfant d'une autre famille

INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at) VALUES
  (pg_temp.p(1), 'GEFA00000001', 'admin', NULL, 'Direction', 'Un', 'active', 'male', now() - interval '9 days'),
  (pg_temp.p(2), 'GEFA00000002', 'admin', NULL, 'Direction', 'Deux', 'active', 'female', now() - interval '9 days'),
  (pg_temp.p(3), 'GEFA00000003', 'associe', NULL, 'Collab', 'Sans', 'active', 'male', now() - interval '9 days'),
  (pg_temp.p(4), 'GEFA00000004', 'associe', NULL, 'Collab', 'Avec', 'active', 'female', now() - interval '9 days'),
  (pg_temp.p(5), 'GEFA00000005', 'teacher', NULL, 'Prof', 'Test', 'pending_kyc', 'male', now() - interval '9 days'),
  (pg_temp.p(11), 'GEFA00000011', 'guardian', pg_temp.f('01'), 'Aicha', 'Testun', 'active', 'female', now() - interval '8 days'),
  (pg_temp.p(12), 'GEFA00000012', 'student', pg_temp.f('01'), 'Bilal', 'Testun', 'active', 'male', now() - interval '7 days'),
  (pg_temp.p(21), 'GEFA00000021', 'guardian', pg_temp.f('02'), 'Bouchra', 'Testdeux', 'active', 'female', now() - interval '8 days'),
  (pg_temp.p(22), 'GEFA00000022', 'guardian', pg_temp.f('02'), 'Chafik', 'Testdeux', 'active', 'male', now() - interval '7 days'),
  (pg_temp.p(23), 'GEFA00000023', 'student', pg_temp.f('02'), 'Dina', 'Testdeux', 'active', 'female', now() - interval '6 days'),
  (pg_temp.p(30), 'GEFA00000030', 'guardian', pg_temp.f('03'), 'Driss', 'Testtrois', 'active', 'male', now() - interval '8 days'),
  (pg_temp.p(33), 'GEFA00000033', 'guardian', pg_temp.f('03'), 'Emna', 'Testtrois', 'active', 'female', now() - interval '7 days'),
  (pg_temp.p(31), 'GEFA00000031', 'student', pg_temp.f('03'), 'Farid', 'Testtrois', 'active', 'male', now() - interval '6 days'),
  (pg_temp.p(32), 'GEFA00000032', 'student', pg_temp.f('03'), 'Ghali', 'Testtrois', 'active', 'male', now() - interval '5 days'),
  (pg_temp.p(41), 'GEFA00000041', 'guardian', pg_temp.f('0a'), 'Hiba', 'Testa', 'active', 'female', now() - interval '8 days'),
  (pg_temp.p(42), 'GEFA00000042', 'student', pg_temp.f('0a'), 'Hiba', 'Testa', 'active', 'female', now() - interval '7 days'),
  (pg_temp.p(51), 'GEFA00000051', 'guardian', pg_temp.f('0b'), 'Hamid', 'Testb', 'active', 'male', now() - interval '8 days'),
  (pg_temp.p(52), 'GEFA00000052', 'student', pg_temp.f('0b'), 'Ilyas', 'Testb', 'active', 'male', now() - interval '7 days'),
  (pg_temp.p(53), 'GEFA00000053', 'student', pg_temp.f('0b'), 'Ilyas', 'Testb', 'active', 'male', now() - interval '6 days'),
  (pg_temp.p(61), 'GEFA00000061', 'guardian', pg_temp.f('0c'), 'Jamal', 'Testc', 'active', 'male', now() - interval '8 days'),
  (pg_temp.p(62), 'GEFA00000062', 'student', pg_temp.f('0c'), 'Karim', 'Testc', 'active', 'male', now() - interval '7 days'),
  (pg_temp.p(63), 'GEFA00000063', 'student', pg_temp.f('0c'), 'Karim', 'Testc', 'active', 'male', now() - interval '6 days'),
  (pg_temp.p(71), 'GEFA00000071', 'guardian', pg_temp.f('0d'), 'Lamia', 'Testd', 'active', 'female', now() - interval '8 days'),
  -- Un compte de la direction rattache par erreur a la famille A, avec un profil d'eleve : jamais un double.
  (pg_temp.p(72), 'GEFA00000072', 'admin', pg_temp.f('0a'), 'Direction', 'Rattachee', 'active', 'female', now() - interval '8 days');

UPDATE public.households h SET primary_guardian_id = x.t
  FROM (VALUES (pg_temp.f('01'), pg_temp.p(11)), (pg_temp.f('02'), pg_temp.p(21)), (pg_temp.f('03'), pg_temp.p(30)),
               (pg_temp.f('0a'), pg_temp.p(41)), (pg_temp.f('0b'), pg_temp.p(51)), (pg_temp.f('0c'), pg_temp.p(61)),
               (pg_temp.f('0d'), pg_temp.p(71))) AS x(f, t)
 WHERE h.id = x.f;

INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy, titulaire_profile_id, cohorte) VALUES
  (pg_temp.p(11), 'autonomous', 'standard', 'forbidden', pg_temp.p(11), 'adulte_18_plus'),
  (pg_temp.p(12), 'minor', 'child', 'forbidden', NULL, NULL),
  (pg_temp.p(23), 'minor', 'child', 'forbidden', NULL, NULL),
  (pg_temp.p(31), 'autonomous', 'standard', 'forbidden', NULL, 'adulte_18_plus'),
  (pg_temp.p(32), 'minor', 'child', 'forbidden', NULL, NULL),
  (pg_temp.p(41), 'autonomous', 'standard', 'forbidden', pg_temp.p(41), 'adulte_18_plus'),
  (pg_temp.p(42), 'minor', 'child', 'forbidden', NULL, NULL),
  (pg_temp.p(52), 'minor', 'child', 'forbidden', NULL, NULL),
  (pg_temp.p(53), 'minor', 'child', 'forbidden', NULL, NULL),
  (pg_temp.p(62), 'minor', 'child', 'forbidden', NULL, NULL),
  (pg_temp.p(63), 'minor', 'child', 'forbidden', NULL, NULL),
  (pg_temp.p(72), 'autonomous', 'standard', 'forbidden', NULL, 'adulte_18_plus');

-- Classes : celle de la famille A (la titulaire ET son double), celle du garcon de la famille B.
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public) VALUES
  ('fa0000c1-0000-4000-8000-00000000000a', pg_temp.p(5), 'adulte', 5, 'GE classe A', 2, 18, 'Europe/Paris', 'indetermine'),
  ('fa0000c1-0000-4000-8000-00000000000b', pg_temp.p(5), 'enfant', 5, 'GE classe B', 3, 17, 'Europe/Paris', 'indetermine');
INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES
  ('fa0000c1-0000-4000-8000-00000000000a', pg_temp.p(41)),
  ('fa0000c1-0000-4000-8000-00000000000a', pg_temp.p(42)),
  ('fa0000c1-0000-4000-8000-00000000000b', pg_temp.p(52));

-- Seances passees : la titulaire de A dans deux, son double dans une ; le garcon de B dans une.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
  ('fa0000e1-0000-4000-8000-000000000001', pg_temp.p(5), now() - interval '7 days', now() - interval '7 days' + interval '1 hour',
   'ended', 'standard', 'fa0000c1-0000-4000-8000-00000000000a'),
  ('fa0000e1-0000-4000-8000-000000000002', pg_temp.p(5), now() - interval '3 days', now() - interval '3 days' + interval '1 hour',
   'ended', 'standard', 'fa0000c1-0000-4000-8000-00000000000a'),
  ('fa0000e1-0000-4000-8000-000000000003', pg_temp.p(5), now() - interval '2 days', now() - interval '2 days' + interval '1 hour',
   'ended', 'standard', 'fa0000c1-0000-4000-8000-00000000000b');
-- Une seance a venir, a 3 h (UTC) : jamais a l'heure d'une classe. Posee « dans quatre jours a la meme heure », elle tombait
-- sur le cours du mardi ou du mercredi quand le scenario etait joue le vendredi ou le samedi en fin d'apres-midi.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
  ('fa0000e1-0000-4000-8000-000000000004', pg_temp.p(5), date_trunc('day', now()) + interval '4 days 3 hours',
   date_trunc('day', now()) + interval '4 days 4 hours', 'planned', 'standard', NULL);
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
  ('fa0000e1-0000-4000-8000-000000000004', pg_temp.p(42), 'student'),
  ('fa0000e1-0000-4000-8000-000000000001', pg_temp.p(41), 'student'),
  ('fa0000e1-0000-4000-8000-000000000001', pg_temp.p(42), 'student'),
  ('fa0000e1-0000-4000-8000-000000000002', pg_temp.p(41), 'student'),
  ('fa0000e1-0000-4000-8000-000000000003', pg_temp.p(52), 'student');

-- Factures : famille A facturee deux fois (le mois courant et le suivant, pour la titulaire ET pour son double) ; le
-- garcon de B, le mois courant. Depuis H1-TER (18/12/2026), une facture de 0 $ se ferme des son emission : les
-- factures « a financer » de ce scenario ont donc un montant.
INSERT INTO public.factures_mensuelles (id, profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
VALUES
  ('fa0000f1-0000-4000-8000-000000000001', pg_temp.p(41), pg_temp.f('0a'), private.fac_mois_courant(), 'v2.2.0', 'USD', 1, '[]'::jsonb, 6500, 'a_financer'),
  ('fa0000f1-0000-4000-8000-000000000002', pg_temp.p(41), pg_temp.f('0a'), (private.fac_mois_courant() + interval '1 month')::date, 'v2.2.0', 'USD', 1, '[]'::jsonb, 6500, 'a_financer'),
  ('fa0000f1-0000-4000-8000-000000000003', pg_temp.p(42), pg_temp.f('0a'), private.fac_mois_courant(), 'v2.2.0', 'USD', 2, '[]'::jsonb, 5060, 'a_financer'),
  ('fa0000f1-0000-4000-8000-000000000004', pg_temp.p(42), pg_temp.f('0a'), (private.fac_mois_courant() + interval '1 month')::date, 'v2.2.0', 'USD', 2, '[]'::jsonb, 5060, 'a_financer'),
  ('fa0000f1-0000-4000-8000-000000000005', pg_temp.p(52), pg_temp.f('0b'), private.fac_mois_courant(), 'v2.2.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer');

-- Une pause acceptee, a venir, du double de A (annulee par le retrait, elle ne revient pas avec l'inverse).
INSERT INTO public.pauses_eleve (student_id, type, debut, fin, statut, acceptation, motif, decidee_par, decidee_par_nom)
VALUES (pg_temp.p(42), 'exception', (private.fac_mois_courant() + interval '2 months')::date,
        (private.fac_mois_courant() + interval '3 months - 1 day')::date,
        'acceptee', 'direction', 'Fixture pause', pg_temp.p(1), 'Direction Un');

-- Le credit de 30 USD sur le compte de la titulaire de A, et une ligne de progression du double de B. Ces deux tables
-- portent des cles etrangeres et des gardes de tresorerie hors de propos ici : posees en mode replica (fixture seule).
SELECT set_config('session_replication_role', 'replica', true);
INSERT INTO public.wallets (id, household_id, currency) VALUES ('fa0000aa-0000-4000-8000-00000000000a', pg_temp.f('0a'), 'USD');
INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, beneficiaire_id)
VALUES ('fa0000aa-0000-4000-8000-00000000000a', 3000, 'USD', 'credit', pg_temp.p(41));
INSERT INTO public.progression_historique (student_id, niveau_id, type_mouvement, decide_par, motif)
VALUES (pg_temp.p(53), gen_random_uuid(), 'diagnostic_initial', pg_temp.p(1), 'Fixture');
SELECT set_config('session_replication_role', 'origin', true);

-- Les droits : le collaborateur « Avec » recoit la capacite, « Sans » ne l'a pas.
INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
VALUES (pg_temp.p(4), 'comptes.corriger', 'accordee', pg_temp.p(1), 'Fixture', gen_random_uuid());

CREATE TEMP TABLE avant_famille AS
SELECT (SELECT count(*) FROM public.profiles) AS profils,
       (SELECT count(*) FROM public.student_profiles) AS eleves,
       (SELECT count(*) FROM public.groupe_membres) AS membres,
       (SELECT count(*) FROM public.factures_mensuelles) AS factures,
       (SELECT count(*) FROM public.session_participants) AS participants,
       (SELECT count(*) FROM public.wallet_entries) AS portefeuille,
       (SELECT count(*) FROM public.households) AS foyers;

-- ---------------------------------------------------------------------------
-- 0. Droits et catalogue
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
  v_r text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.ajouter_profil_eleve_adulte(uuid,text,text,text,uuid)',
                             'public.retirer_profil_double(uuid,uuid,text,uuid)',
                             'public.retablir_profil_double(uuid,text,uuid)',
                             'public.lire_famille(uuid)', 'public.apercu_correction(text,uuid,jsonb)'] LOOP
    PERFORM pg_temp.vrai(has_function_privilege('authenticated', v_f, 'EXECUTE')
      AND NOT has_function_privilege('anon', v_f, 'EXECUTE') AND NOT has_function_privilege('service_role', v_f, 'EXECUTE')
      AND NOT has_function_privilege('agent_ro', v_f, 'EXECUTE'), 'droits de ' || v_f);
  END LOOP;
  FOR v_f IN SELECT p.oid::regprocedure::text FROM pg_proc p
              WHERE p.pronamespace = 'private'::regnamespace
                AND (p.proname LIKE 'ge\_famille\_%' OR p.proname LIKE 'ge\_double\_%') LOOP
    FOREACH v_r IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      PERFORM pg_temp.vrai(NOT has_function_privilege(v_r, v_f, 'EXECUTE'), v_r || ' ne peut pas executer ' || v_f);
    END LOOP;
  END LOOP;
  PERFORM pg_temp.vrai((SELECT count(*) FROM private.gestes_catalogue
                         WHERE lot = 'V1-FAMILLE-GESTES' AND capacite = 'comptes.corriger' AND agent = 'jamais') = 3,
    'le catalogue des gestes a ses trois lignes (K7, retrait et retablissement du double)');
  PERFORM pg_temp.vrai((SELECT provolatile FROM pg_proc WHERE oid = 'public.lire_famille(uuid)'::regprocedure) = 'v'
    AND (SELECT provolatile FROM pg_proc WHERE oid = 'public.ajouter_profil_eleve_adulte(uuid,text,text,text,uuid)'::regprocedure) = 'v'
    AND (SELECT provolatile FROM pg_proc WHERE oid = 'public.retirer_profil_double(uuid,uuid,text,uuid)'::regprocedure) = 'v'
    AND (SELECT provolatile FROM pg_proc WHERE oid = 'public.retablir_profil_double(uuid,text,uuid)'::regprocedure) = 'v'
    AND (SELECT provolatile FROM pg_proc WHERE oid = 'public.apercu_correction(text,uuid,jsonb)'::regprocedure) = 's',
    'lire_famille et les gestes sont VOLATILE, l''apercu reste STABLE');
END
$droits$;

-- ---------------------------------------------------------------------------
-- 1. K7 : le tuteur suit aussi des cours
-- ---------------------------------------------------------------------------
CREATE TEMP TABLE ctx AS SELECT gen_random_uuid() AS cle_k7, gen_random_uuid() AS cle_k2, gen_random_uuid() AS cle_double,
  gen_random_uuid() AS cle_retab;

DO $k7$
DECLARE
  v_c ctx;
  v_r jsonb;
  v_l jsonb;
  v_n bigint;
  v_eleves bigint;
BEGIN
  SELECT * INTO v_c FROM ctx;
  -- Sans la capacite : refus 42501 (tuteur, collaborateur sans la capacite, anonyme).
  PERFORM pg_temp.moi(pg_temp.p(21), 'guardian');
  PERFORM pg_temp.refus_sql(format('SELECT public.ajouter_profil_eleve_adulte(%L, %L, NULL, %L, %L)',
    pg_temp.p(21), 'francais', 'motif valide', gen_random_uuid()), '42501', 'K7 : un tuteur est refuse');
  PERFORM pg_temp.moi(pg_temp.p(3), 'associe');
  PERFORM pg_temp.refus_sql(format('SELECT public.ajouter_profil_eleve_adulte(%L, %L, NULL, %L, %L)',
    pg_temp.p(21), 'francais', 'motif valide', gen_random_uuid()), '42501', 'K7 : un collaborateur sans la capacite est refuse');
  PERFORM pg_temp.refus_sql(format('SELECT public.apercu_correction(%L, %L, %L)',
    'ajouter_profil_eleve_adulte', pg_temp.p(21), '{"langue_cours":"francais"}'), '42501', 'K7 : l''apercu aussi est garde');

  -- L'apercu dit que le geste est possible, sans rien ecrire.
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');
  v_r := public.apercu_correction('ajouter_profil_eleve_adulte', pg_temp.p(21), '{"langue_cours":"francais","niveau":"lecture_lente"}');
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean AND v_r -> 'blocage' = 'null'::jsonb
    AND NOT EXISTS (SELECT 1 FROM public.student_profiles WHERE profile_id = pg_temp.p(21)), 'K7 : apercu possible, rien d''ecrit');

  v_eleves := (SELECT count(*) FROM public.student_profiles);
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(21), 'francais', 'lecture_lente',
                                            'La titulaire veut aussi suivre des cours', v_c.cle_k7);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND NOT (v_r ->> 'rejoue')::boolean
    AND v_r #>> '{donnees,profil}' = pg_temp.p(21)::text AND v_r #>> '{donnees,langueCours}' = 'francais'
    AND v_r #>> '{donnees,niveau}' = 'lecture_lente', 'K7 : reponse uniforme, fait');
  PERFORM pg_temp.vrai((SELECT student_type = 'autonomous' AND cohorte = 'adulte_18_plus' AND titulaire_profile_id = pg_temp.p(21)
                               AND langue_cours = 'francais' AND niveau_declare = 'lecture_lente' AND deleted_at IS NULL
                               AND interface_mode = 'standard'
                          FROM public.student_profiles WHERE profile_id = pg_temp.p(21)),
    'K7 : profil d''eleve adulte cree comme creer_profil_eleve_titulaire (titulaire_profile_id = la personne)');
  PERFORM pg_temp.vrai((SELECT role = 'guardian' AND household_id = pg_temp.f('02') FROM public.profiles WHERE id = pg_temp.p(21))
    AND (SELECT primary_guardian_id = pg_temp.p(21) FROM public.households WHERE id = pg_temp.f('02')),
    'K7 : role de tuteur et titulaire du foyer inchanges');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'ajouter_profil_eleve_adulte' AND j.issue = 'fait'
                                  AND j.cible_type = 'eleve' AND j.cible_id = pg_temp.p(21) AND j.foyer_id = pg_temp.f('02')
                                  AND j.acteur_id = pg_temp.p(1)), 'K7 : journal des gestes (eleve, famille)');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.audit_logs l WHERE l.action = 'ajouter_profil_eleve_adulte'
                                  AND l.row_id = pg_temp.p(21)::text), 'K7 : audit_logs');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.p(21)
                                  AND n.evenement = 'compte_corrige' AND n.params ->> 'nature' = 'profil_eleve_ajoute'
                                  AND n.destination = '/tuteur'), 'K7 : la personne est prevenue');
  PERFORM pg_temp.vrai((SELECT avant -> 'profil_eleve' = 'null'::jsonb AND apres #>> '{profil_eleve,type}' = 'autonomous'
                               AND journal_id IS NOT NULL
                          FROM private.corrections_comptes WHERE cle = v_c.cle_k7), 'K7 : avant et apres gardes, relies au journal');
  -- Elle apparait dans Eleves, sans classe.
  v_l := public.lister_eleves('sans_classe', NULL, '{}'::jsonb, 'nom', NULL, 100);
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(v_l -> 'lignes') e WHERE e ->> 'id' = pg_temp.p(21)::text),
    'K7 : la personne apparait dans Eleves, vue « sans classe »');
  v_l := public.lire_famille(pg_temp.f('02'));
  PERFORM pg_temp.vrai((v_l #>> '{titulaire,apprend}')::boolean AND v_l #>> '{titulaire,role}' = 'guardian'
    AND NOT (v_l #>> '{titulaire,profilRetire}')::boolean AND v_l #>> '{titulaire,eleve,id}' = pg_temp.p(21)::text
    AND v_l #>> '{titulaire,eleve,phase}' = 'accepte_sans_classe' AND v_l #> '{titulaire,eleve,classe}' = 'null'::jsonb,
    'K7 : lire_famille montre le profil d''eleve dans la carte du titulaire');

  -- Rejeu : meme cle, memes valeurs.
  v_n := pg_temp.n_journal('ajouter_profil_eleve_adulte');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(21), 'francais', 'lecture_lente',
                                            'La titulaire veut aussi suivre des cours', v_c.cle_k7);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r ->> 'rejoue')::boolean AND pg_temp.n_journal('ajouter_profil_eleve_adulte') = v_n
    AND (SELECT count(*) FROM public.student_profiles) = v_eleves + 1, 'K7 : rejeu de la meme cle, rien n''est refait');
  -- Meme cle, autres valeurs.
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(21), 'english', NULL, 'La titulaire veut aussi suivre des cours', v_c.cle_k7);
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'cle_deja_utilisee', 'K7 : meme cle, autres valeurs : refus');
  -- Deja eleve : nouvelle cle, meme personne qui decide (deja_fait), puis une autre personne (deja_decide). Rien d'ecrit.
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(21), 'francais', NULL, 'Encore une fois', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_fait'
    AND (SELECT count(*) FROM public.student_profiles) = v_eleves + 1, 'K7 : deja eleve, meme personne : deja_fait, rien d''ecrit');
  PERFORM pg_temp.moi(pg_temp.p(2), 'admin');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(21), 'francais', NULL, 'Encore une fois', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_decide' AND v_r #>> '{params,par}' = 'Direction U.',
    'K7 : deja eleve, une autre personne a decide : deja_decide');
  -- Deja eleve depuis l'inscription (aucun geste avant) : deja_fait, rien d'ecrit.
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(11), 'francais', NULL, 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_fait'
    AND (SELECT count(*) FROM private.corrections_comptes WHERE profile_id = pg_temp.p(11)) = 0,
    'K7 : refus de recreer un profil a une personne deja eleve (deja_fait, rien d''ecrit)');

  -- Mineur, autre role, sans famille, valeurs invalides.
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(23), 'francais', NULL, 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'pas_adulte', 'K7 : refus pour un mineur (pas_adulte)');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(31), 'francais', NULL, 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'etat_incompatible' AND v_r #>> '{params,etat}' = 'role',
    'K7 : refus pour un compte de role eleve');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(5), 'francais', NULL, 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'etat_incompatible' AND v_r #>> '{params,etat}' = 'role',
    'K7 : refus pour un compte d''enseignant');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(22), 'xx', NULL, 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'parametre_invalide' AND v_r #>> '{params,champ}' = 'langue_cours',
    'K7 : une langue que l''inscription ne propose pas est refusee');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(22), NULL, NULL, 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r #>> '{params,champ}' = 'langue_cours', 'K7 : la langue est obligatoire');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(22), 'francais', 'niveau_imaginaire', 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r #>> '{params,champ}' = 'niveau', 'K7 : un niveau inconnu est refuse');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(22), 'francais', NULL, 'ab', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'motif_requis', 'K7 : motif trop court');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.student_profiles WHERE profile_id = pg_temp.p(22)), 'K7 : les refus n''ont rien ecrit');

  -- Le collaborateur qui a la capacite agit, sur le second adulte (niveau facultatif).
  PERFORM pg_temp.moi(pg_temp.p(4), 'associe');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(22), 'english', NULL, 'Le second adulte suit aussi des cours', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (SELECT langue_cours = 'english' AND niveau_declare IS NULL
                                                      FROM public.student_profiles WHERE profile_id = pg_temp.p(22)),
    'K7 : un collaborateur qui a la capacite agit (niveau facultatif)');
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');
  v_l := public.lire_famille(pg_temp.f('02'));
  PERFORM pg_temp.vrai(v_l #>> '{secondAdulte,id}' = pg_temp.p(22)::text AND (v_l #>> '{secondAdulte,apprend}')::boolean
    AND v_l #>> '{secondAdulte,role}' = 'guardian' AND v_l #>> '{secondAdulte,eleve,id}' = pg_temp.p(22)::text
    AND v_l #>> '{secondAdulte,matricule}' = 'GEFA00000022' AND NOT (v_l #>> '{secondAdulte,profilRetire}')::boolean
    AND jsonb_array_length(v_l -> 'autresAdultes') = 0,
    'lire_famille : le second adulte qui apprend porte son profil d''eleve dans sa carte');
END
$k7$;

-- ---------------------------------------------------------------------------
-- 2. K2 sur une titulaire tutrice qui apprend ; profilRetire ; retablir ; autres adultes
-- ---------------------------------------------------------------------------
DO $k2$
DECLARE
  v_c ctx;
  v_r jsonb;
  v_l jsonb;
BEGIN
  SELECT * INTO v_c FROM ctx;
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');
  v_l := public.lire_famille(pg_temp.f('01'));
  PERFORM pg_temp.vrai((v_l #>> '{titulaire,apprend}')::boolean AND v_l #>> '{titulaire,role}' = 'guardian'
    AND NOT (v_l #>> '{titulaire,profilRetire}')::boolean AND v_l #>> '{titulaire,eleve,id}' = pg_temp.p(11)::text
    AND jsonb_array_length(v_l -> 'enfants') = 1 AND jsonb_array_length(v_l -> 'autresAdultes') = 0,
    'lire_famille : la titulaire qui apprend, son profil d''eleve dans son noeud, jamais une personne de plus');

  v_r := public.retirer_profil_eleve(pg_temp.p(11), 'Elle veut etre tutrice seulement', v_c.cle_k2);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait', 'K2 sur la titulaire : fait');
  PERFORM pg_temp.vrai((SELECT role = 'guardian' FROM public.profiles WHERE id = pg_temp.p(11))
    AND (SELECT primary_guardian_id = pg_temp.p(11) FROM public.households WHERE id = pg_temp.f('01'))
    AND (SELECT deleted_at IS NOT NULL FROM public.student_profiles WHERE profile_id = pg_temp.p(11)),
    'K2 sur la titulaire : role de tuteur et titulaire du foyer gardes, profil d''eleve date');
  v_l := public.lire_famille(pg_temp.f('01'));
  PERFORM pg_temp.vrai(NOT (v_l #>> '{titulaire,apprend}')::boolean AND (v_l #>> '{titulaire,profilRetire}')::boolean
    AND v_l -> 'titulaire' -> 'eleve' = 'null'::jsonb, 'lire_famille : apres K2, profilRetire');
  -- K7 sur elle : a_retablir (l'ecran propose « Retablir », jamais deux gestes pour la meme chose).
  v_r := public.apercu_correction('ajouter_profil_eleve_adulte', pg_temp.p(11), '{"langue_cours":"francais"}');
  PERFORM pg_temp.vrai(NOT (v_r ->> 'possible')::boolean AND v_r #>> '{blocage,code}' = 'a_retablir', 'apercu K7 : a_retablir');
  v_r := public.ajouter_profil_eleve_adulte(pg_temp.p(11), 'francais', NULL, 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'a_retablir'
    AND (SELECT count(*) FROM public.student_profiles WHERE profile_id = pg_temp.p(11)) = 1, 'K7 : refus a_retablir, rien d''ecrit');
  -- Retablir : elle reapprend.
  v_r := public.retablir_profil_eleve(pg_temp.p(11), 'Retrait fait par erreur', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean, 'retablir_profil_eleve : fait');
  v_l := public.lire_famille(pg_temp.f('01'));
  PERFORM pg_temp.vrai((v_l #>> '{titulaire,apprend}')::boolean AND NOT (v_l #>> '{titulaire,profilRetire}')::boolean,
    'lire_famille : apres retablir, apprend');

  -- Autres adultes : un adulte de role eleve apprend ; apres K2 (il devient tuteur), il reste dans l'arbre, profil retire.
  v_l := public.lire_famille(pg_temp.f('03'));
  PERFORM pg_temp.vrai(v_l #>> '{secondAdulte,id}' = pg_temp.p(33)::text AND NOT (v_l #>> '{secondAdulte,apprend}')::boolean
    AND jsonb_array_length(v_l -> 'autresAdultes') = 1 AND v_l #>> '{autresAdultes,0,id}' = pg_temp.p(31)::text
    AND v_l #>> '{autresAdultes,0,role}' = 'student' AND (v_l #>> '{autresAdultes,0,apprend}')::boolean
    AND v_l #>> '{autresAdultes,0,eleve,id}' = pg_temp.p(31)::text AND NOT (v_l #>> '{autresAdultes,0,profilRetire}')::boolean,
    'lire_famille : un autre adulte qui apprend porte son role et son profil d''eleve');
  v_r := public.retirer_profil_eleve(pg_temp.p(31), 'Inscrit comme eleve par erreur', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (SELECT role = 'guardian' FROM public.profiles WHERE id = pg_temp.p(31)),
    'K2 sur un adulte de role eleve : il devient tuteur');
  v_l := public.lire_famille(pg_temp.f('03'));
  PERFORM pg_temp.vrai(v_l #>> '{secondAdulte,id}' = pg_temp.p(33)::text
    AND jsonb_array_length(v_l -> 'autresAdultes') = 1 AND v_l #>> '{autresAdultes,0,role}' = 'guardian'
    AND NOT (v_l #>> '{autresAdultes,0,apprend}')::boolean AND (v_l #>> '{autresAdultes,0,profilRetire}')::boolean,
    'lire_famille : apres le retrait, l''adulte reste dans l''arbre avec profilRetire (pour « Retablir »)');
END
$k2$;

-- ---------------------------------------------------------------------------
-- 3. Profil en double
-- ---------------------------------------------------------------------------
DO $double_a$
DECLARE
  v_c ctx;
  v_r jsonb;
  v_l jsonb;
  v_n bigint;
  v_portefeuille jsonb;
BEGIN
  SELECT * INTO v_c FROM ctx;
  PERFORM pg_temp.moi(pg_temp.p(3), 'associe');
  PERFORM pg_temp.refus_sql(format('SELECT public.retirer_profil_double(%L, %L, %L, %L)',
    pg_temp.p(42), pg_temp.p(41), 'motif valide', gen_random_uuid()), '42501', 'double : un collaborateur sans la capacite est refuse');
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');

  -- L'apercu : la classe quittee, chaque facture annulee avec son mois et son montant, les seances qui restent.
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(42), jsonb_build_object('garde', pg_temp.p(41)));
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean AND (v_r #>> '{effets,classesQuittees}')::int = 1
    AND (v_r #>> '{effets,facturesAnnulees}')::int = 2 AND jsonb_array_length(v_r #> '{effets,factures}') = 2
    AND (v_r #>> '{effets,factures,0,mois}')::date = private.fac_mois_courant()
    AND (v_r #>> '{effets,factures,0,totalMineur}')::int = 5060 AND v_r #>> '{effets,factures,0,devise}' = 'USD'
    AND (v_r #>> '{effets,seancesConservees}')::int = 1 AND (v_r #>> '{effets,seancesAVenirHorsClasse}')::int = 1
    AND jsonb_array_length(v_r #> '{effets,rangARevoir}') = 0,
    'apercu du double : classe, factures (mois, montant), seances gardees, place hors classe, pas de rang a revoir');
  PERFORM pg_temp.vrai(pg_temp.n_journal('retirer_profil_double') = 0
    AND (SELECT statut FROM public.factures_mensuelles WHERE id = 'fa0000f1-0000-4000-8000-000000000003') = 'a_financer',
    'l''apercu du double n''a rien ecrit');

  -- Refus : le double est le titulaire ; le garde n'est pas eleve ; autre famille ; meme profil.
  v_r := public.retirer_profil_double(pg_temp.p(41), pg_temp.p(42), 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'double_titulaire', 'double : le titulaire n''est jamais le double');
  v_r := public.retirer_profil_double(pg_temp.p(53), pg_temp.p(51), 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'garde_pas_eleve', 'double : le profil garde doit etre eleve');
  v_r := public.retirer_profil_double(pg_temp.p(42), pg_temp.p(52), 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'etat_incompatible' AND v_r #>> '{params,etat}' = 'autre_famille',
    'double : les deux profils sont de la meme famille');
  v_r := public.retirer_profil_double(pg_temp.p(42), pg_temp.p(42), 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'parametre_invalide', 'double : le double et le garde different');
  -- Seul un compte d'eleve est un double : ni un compte de l'equipe rattache a une famille, ni un tuteur qui apprend.
  v_r := public.retirer_profil_double(pg_temp.p(72), pg_temp.p(41), 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'etat_incompatible' AND v_r #>> '{params,etat}' = 'role'
    AND (SELECT deleted_at IS NULL AND account_status = 'active' FROM public.profiles WHERE id = pg_temp.p(72)),
    'double : un compte de la direction rattache a une famille, avec un profil d''eleve, est refuse (role)');
  v_r := public.retirer_profil_double(pg_temp.p(22), pg_temp.p(21), 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'etat_incompatible' AND v_r #>> '{params,etat}' = 'role'
    AND (SELECT deleted_at IS NULL FROM public.profiles WHERE id = pg_temp.p(22)),
    'double : un tuteur qui a recu un profil par K7 est refuse (role ; son geste est K2)');
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(22), jsonb_build_object('garde', pg_temp.p(21)));
  PERFORM pg_temp.vrai(NOT (v_r ->> 'possible')::boolean AND v_r #>> '{blocage,params,etat}' = 'role',
    'apercu du double : le meme refus de role');
  PERFORM pg_temp.moi(pg_temp.p(4), 'associe');
  v_r := public.retirer_profil_double(pg_temp.p(4), pg_temp.p(41), 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'etat_incompatible' AND v_r #>> '{params,etat}' = 'soi_meme',
    'double : la personne qui agit n''est jamais le double');
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');

  -- Famille A : le double mineur de la titulaire qui apprend. Le mois courant est une double facturation (la titulaire
  -- y a sa facture) ; le mois suivant est a venir.
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = pg_temp.p(41)
                                  AND mois = private.fac_mois_courant() AND statut <> 'annulee'),
    'double A : la titulaire est facturee le mois courant (double facturation)');
  v_portefeuille := (SELECT jsonb_agg(to_jsonb(w) ORDER BY w.id) FROM public.wallet_entries w);
  v_r := public.retirer_profil_double(pg_temp.p(42), pg_temp.p(41), 'Meme personne inscrite deux fois', v_c.cle_double);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'fait' AND (v_r #>> '{donnees,facturesAnnulees}')::int = 2
    AND (v_r #>> '{donnees,classesQuittees}')::int = 1 AND (v_r #>> '{donnees,seancesConservees}')::int = 1
    AND (v_r #>> '{donnees,seancesAVenirHorsClasse}')::int = 1 AND (v_r #>> '{donnees,pausesAnnulees}')::int = 1
    AND v_r #>> '{donnees,garde}' = pg_temp.p(41)::text, 'double A : reponse uniforme et comptes rendus');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NULL FROM public.session_participants
                         WHERE profile_id = pg_temp.p(42) AND session_id = 'fa0000e1-0000-4000-8000-000000000004')
    AND (SELECT statut = 'annulee' FROM public.pauses_eleve WHERE student_id = pg_temp.p(42)),
    'double A : la place hors classe a venir n''est pas touchee ; la pause est annulee');
  PERFORM pg_temp.vrai((SELECT bool_and(statut = 'annulee' AND motif_annulation = 'profil_double' AND annulee_par = pg_temp.p(1))
                          FROM public.factures_mensuelles WHERE profile_id = pg_temp.p(42))
    AND (SELECT count(*) FROM public.factures_mensuelles WHERE profile_id = pg_temp.p(42)) = 2,
    'double A : ses factures non financees annulees (mois courant compris), lignes conservees');
  PERFORM pg_temp.vrai((SELECT bool_and(statut = 'a_financer') FROM public.factures_mensuelles WHERE profile_id = pg_temp.p(41)),
    'double A : les factures de la titulaire sont intactes');
  PERFORM pg_temp.vrai((SELECT jsonb_agg(to_jsonb(w) ORDER BY w.id) FROM public.wallet_entries w) = v_portefeuille,
    'double A : le credit de la titulaire est intact');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NOT NULL AND account_status = 'disabled' AND access_until IS NOT NULL
                          FROM public.profiles WHERE id = pg_temp.p(42))
    AND (SELECT deleted_at IS NOT NULL FROM public.student_profiles WHERE profile_id = pg_temp.p(42))
    AND (SELECT banned_until = '2999-12-31 00:00:00+00'::timestamptz FROM auth.users WHERE id = pg_temp.p(42)),
    'double A : profil et profil d''eleve dates, compte desactive, acces ferme, connexion bannie (date finie)');
  PERFORM pg_temp.vrai((SELECT left_at IS NOT NULL FROM public.groupe_membres WHERE student_id = pg_temp.p(42))
    AND (SELECT left_at IS NULL FROM public.groupe_membres WHERE student_id = pg_temp.p(41)),
    'double A : le double quitte la classe, la titulaire y reste');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NULL FROM public.session_participants
                         WHERE profile_id = pg_temp.p(42) AND session_id = 'fa0000e1-0000-4000-8000-000000000001'),
    'double A : la seance passee et sa presence restent sur le double (rien sur la paie)');
  PERFORM pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.retraits_comptes WHERE profile_id = pg_temp.p(42)),
    'double A : aucune ligne de retraits_comptes (pas d''anonymisation)');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'retirer_profil_double' AND j.issue = 'fait'
                                  AND j.cible_id = pg_temp.p(42) AND j.foyer_id = pg_temp.f('0a'))
    AND EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'retirer_profil_double' AND j.issue = 'fait'
                   AND j.cible_id = pg_temp.p(41) AND j.foyer_id = pg_temp.f('0a') AND j.details ->> 'double' = pg_temp.p(42)::text),
    'double A : journal sur les deux profils et la famille');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.p(41)
                                  AND n.evenement = 'compte_corrige' AND n.params ->> 'nature' = 'profil_double_retire'),
    'double A : la titulaire est prevenue');
  PERFORM pg_temp.vrai((SELECT (avant ->> 'garde') = pg_temp.p(41)::text AND avant ? 'banni_avant' AND avant ? 'acces_avant'
                               AND jsonb_array_length(avant #> '{annule,factures}') = 2 AND journal_id IS NOT NULL
                          FROM private.corrections_comptes WHERE cle = v_c.cle_double),
    'double A : l''avant garde le bannissement, l''acces et les factures annulees');
  v_l := public.lire_famille(pg_temp.f('0a'));
  PERFORM pg_temp.vrai(jsonb_array_length(v_l -> 'enfants') = 0 AND jsonb_array_length(v_l -> 'doublesRetires') = 1
    AND v_l #>> '{doublesRetires,0,id}' = pg_temp.p(42)::text AND v_l #>> '{doublesRetires,0,garde}' = pg_temp.p(41)::text
    AND v_l #>> '{doublesRetires,0,prenom}' = 'Hiba' AND v_l #>> '{doublesRetires,0,gardePrenom}' = 'Hiba'
    AND v_l #>> '{doublesRetires,0,retireLe}' IS NOT NULL, 'lire_famille : le double retire, et qui est garde');

  -- Rejeu (meme cle) puis nouvelle cle (deja_fait).
  v_n := pg_temp.n_journal('retirer_profil_double');
  v_r := public.retirer_profil_double(pg_temp.p(42), pg_temp.p(41), 'Meme personne inscrite deux fois', v_c.cle_double);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r ->> 'rejoue')::boolean AND pg_temp.n_journal('retirer_profil_double') = v_n,
    'double A : rejeu de la meme cle, rien n''est refait');
  v_r := public.retirer_profil_double(pg_temp.p(42), pg_temp.p(41), 'Encore', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_fait', 'double A : nouvelle cle : deja_fait');
  v_r := public.retirer_profil_double(pg_temp.p(42), pg_temp.p(52), 'Encore', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_fait',
    'double A : deja retire, appele avec un autre profil garde : deja_fait, rien d''ecrit');

  -- L'inverse : tout ce que « avant » decrit revient ; les factures restent annulees, la reponse le dit.
  v_r := public.apercu_correction('retablir_profil_double', pg_temp.p(42), '{}'::jsonb);
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean AND (v_r #>> '{effets,facturesRestentAnnulees}')::int = 2
    AND (v_r #>> '{effets,classesNonRetablies}')::int = 1 AND (v_r #>> '{effets,pausesNonRetablies}')::int = 1,
    'apercu de l''inverse : factures, classe et pause ne reviennent pas');
  v_r := public.retablir_profil_double(pg_temp.p(42), 'Retrait fait par erreur', v_c.cle_retab);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r #>> '{donnees,facturesRestentAnnulees}')::int = 2
    AND (v_r #>> '{donnees,pausesNonRetablies}')::int = 1
    AND (SELECT statut = 'annulee' FROM public.pauses_eleve WHERE student_id = pg_temp.p(42)),
    'inverse : fait, la reponse dit que les factures et la pause restent annulees');
  PERFORM pg_temp.vrai((SELECT deleted_at IS NULL AND account_status = 'active' AND access_until IS NULL
                          FROM public.profiles WHERE id = pg_temp.p(42))
    AND (SELECT deleted_at IS NULL FROM public.student_profiles WHERE profile_id = pg_temp.p(42))
    AND (SELECT banned_until IS NULL FROM auth.users WHERE id = pg_temp.p(42))
    AND (SELECT bool_and(statut = 'annulee') FROM public.factures_mensuelles WHERE profile_id = pg_temp.p(42))
    AND NOT EXISTS (SELECT 1 FROM public.eleve_departs WHERE eleve_id = pg_temp.p(42) AND annule_le IS NULL),
    'inverse : profil, statut, acces, bannissement et depart d''avant ; factures toujours annulees');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.p(41)
                                  AND n.params ->> 'nature' = 'profil_double_retabli'), 'inverse : la titulaire est prevenue');
  v_l := public.lire_famille(pg_temp.f('0a'));
  PERFORM pg_temp.vrai(jsonb_array_length(v_l -> 'doublesRetires') = 0 AND jsonb_array_length(v_l -> 'enfants') = 1,
    'lire_famille : apres l''inverse, plus de double retire, l''enfant reparait');
  v_r := public.retablir_profil_double(pg_temp.p(42), 'Encore', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'deja_fait', 'inverse : nouvelle cle : deja_fait');
  v_r := public.retablir_profil_double(pg_temp.p(52), 'Pas un double', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r #>> '{params,etat}' = 'pas_un_double',
    'inverse : refuse pour un profil qui n''a pas ete retire comme double');

  -- Famille B : le double sans classe, sans facture, une seule ligne de progression ; retire par un collaborateur (non
  -- super administrateur) qui a la capacite comptes.corriger.
  PERFORM pg_temp.moi(pg_temp.p(4), 'associe');
  v_r := public.retirer_profil_double(pg_temp.p(53), pg_temp.p(52), 'Deux profils du meme garcon', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r #>> '{donnees,facturesAnnulees}')::int = 0
    AND (v_r #>> '{donnees,classesQuittees}')::int = 0
    AND (SELECT deleted_at IS NOT NULL FROM public.profiles WHERE id = pg_temp.p(53))
    AND (SELECT count(*) FROM public.progression_historique WHERE student_id = pg_temp.p(53)) = 1
    AND (SELECT left_at IS NULL FROM public.groupe_membres WHERE student_id = pg_temp.p(52))
    AND (SELECT statut = 'a_financer' FROM public.factures_mensuelles WHERE id = 'fa0000f1-0000-4000-8000-000000000005')
    AND EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'retirer_profil_double' AND j.cible_id = pg_temp.p(53)
                   AND j.acteur_id = pg_temp.p(4) AND j.issue = 'fait'),
    'double B : retire par le collaborateur, sa ligne de progression gardee ; le profil garde, sa classe et sa facture intacts');
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');
END
$double_a$;

-- Refus pour chaque historique (famille C) : une ligne de chaque sorte, posee puis annulee ; l'apercu et le geste
-- refusent avec le nombre en parametre. La bourse a ses propres regles depuis 20261210198400 (section 3 ter).
DO $historique$
DECLARE
  v_cas record;
  v_r jsonb;
BEGIN
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(63), jsonb_build_object('garde', pg_temp.p(62)));
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean, 'famille C : sans historique, le retrait serait possible');
  FOR v_cas IN SELECT * FROM (VALUES
    -- Une facture financee porte de l'argent (son debit) ; un mois a 0 $ ferme n'en porte pas (H1-TER).
    ('facturesFinancees', $$WITH d AS (
                             INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type)
                             VALUES ('fa0000aa-0000-4000-8000-00000000000a', 5060, 'USD', 'debit') RETURNING id)
                           INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut, financee_le, debit_entry_id)
                           SELECT pg_temp.p(63), pg_temp.f('0c'), private.fac_mois_courant(), 'v2.2.0', 'USD', 2, '[]'::jsonb, 5060, 'financee', now(), d.id FROM d$$, 1),
    ('paiements', $$INSERT INTO public.paiements_saisis (cle, profile_id, entry_id, montant_mineur, devise, saisi_par)
                   VALUES (gen_random_uuid(), pg_temp.p(63), 1, 100, 'USD', pg_temp.p(1))$$, 1),
    ('paiements', $$INSERT INTO public.paiements_soumis (cle, validation_id, profile_id, montant_mineur, devise, soumis_par)
                   VALUES (gen_random_uuid(), gen_random_uuid(), pg_temp.p(63), 100, 'USD', pg_temp.p(61))$$, 1),
    ('portefeuille', $$INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, beneficiaire_id)
                      VALUES ('fa0000aa-0000-4000-8000-00000000000a', 100, 'USD', 'credit', pg_temp.p(63))$$, 1),
    ('evaluations', $$INSERT INTO public.evaluations (student_id, niveau_id, type, date_prevue)
                     VALUES (pg_temp.p(63), gen_random_uuid(), 'initiale', current_date)$$, 1),
    ('souratesValidees', $$INSERT INTO public.sourates_validees (student_id, sourate_numero, session_id, lesson_report_id, validee_par)
                          VALUES (pg_temp.p(63), 112, gen_random_uuid(), gen_random_uuid(), pg_temp.p(5))$$, 1),
    ('resumes', $$INSERT INTO public.seance_resumes (session_id, student_id, texte_famille, auteur_profile_id)
                 VALUES (gen_random_uuid(), pg_temp.p(63), 'Fixture', pg_temp.p(5))$$, 1),
    ('observations', $$INSERT INTO public.cahier_observations (lesson_report_id, session_id, student_id, nature)
                      VALUES (gen_random_uuid(), gen_random_uuid(), pg_temp.p(63), 'pret_bilan')$$, 1),
    ('devoirs', $$INSERT INTO public.learning_assignment (group_id, student_id, resource_id, purpose, starts_at, created_by, status)
                 VALUES (gen_random_uuid(), pg_temp.p(63), gen_random_uuid(), 'learn', now(), pg_temp.p(5), 'a_faire')$$, 1),
    ('notes', $$INSERT INTO private.notes_eleve (eleve_id, auteur_id, texte) VALUES (pg_temp.p(63), pg_temp.p(1), 'Fixture')$$, 1),
    ('progression', $$INSERT INTO public.progression_historique (student_id, niveau_id, type_mouvement, decide_par, motif)
                     SELECT pg_temp.p(63), gen_random_uuid(), 'diagnostic_initial', pg_temp.p(1), 'Fixture' FROM generate_series(1, 2)$$, 2),
    ('messages', $$INSERT INTO public.com_messages (fil_id, auteur_id, cle_idempotence, texte)
                  VALUES (gen_random_uuid(), pg_temp.p(63), gen_random_uuid(), 'Fixture')$$, 1),
    ('paiementsEnCours', $$WITH c AS (
                            INSERT INTO public.commandes_recharge (reference, recapitulatif_id, titulaire, household_id, cle,
                                                                   devise, total_mineur, rail, etat)
                            VALUES ('GEFA-CMD-1', gen_random_uuid(), pg_temp.p(61), pg_temp.f('0c'), gen_random_uuid(),
                                    'USD', 5500, 'web_stripe', 'awaiting_confirmation')
                            RETURNING id)
                          INSERT INTO public.commandes_recharge_allocations (commande_id, rang, profile_id, montant_mineur, formule, nb_mois)
                          SELECT c.id, 1, pg_temp.p(63), 5500, 'mois', 1 FROM c$$, 1)
  ) AS x(cle, sql, n) LOOP
    BEGIN
      PERFORM set_config('session_replication_role', 'replica', true);
      EXECUTE v_cas.sql;
      PERFORM set_config('session_replication_role', 'origin', true);
      v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(63), jsonb_build_object('garde', pg_temp.p(62)));
      PERFORM pg_temp.vrai(NOT (v_r ->> 'possible')::boolean AND v_r #>> '{blocage,code}' = 'historique_a_fusionner'
        AND (v_r #>> ARRAY['blocage', 'params', v_cas.cle])::int = v_cas.n,
        'refus historique_a_fusionner (apercu) : ' || v_cas.cle);
      v_r := public.retirer_profil_double(pg_temp.p(63), pg_temp.p(62), 'Motif valide', gen_random_uuid());
      PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'historique_a_fusionner'
        AND (v_r #>> ARRAY['params', v_cas.cle])::int = v_cas.n
        AND (SELECT deleted_at IS NULL FROM public.profiles WHERE id = pg_temp.p(63)),
        'refus historique_a_fusionner (geste, rien d''ecrit) : ' || v_cas.cle);
      RAISE EXCEPTION 'retour' USING ERRCODE = 'GEF01';
    EXCEPTION WHEN SQLSTATE 'GEF01' THEN
      NULL;
    END;
  END LOOP;
  -- Une seance en cours (du double ou du garde) bloque.
  BEGIN
    INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type)
    VALUES ('fa0000e1-0000-4000-8000-0000000000cc', pg_temp.p(5), now() - interval '10 minutes', now() + interval '50 minutes',
            'in_progress', 'standard');
    INSERT INTO public.session_participants (session_id, profile_id, role)
    VALUES ('fa0000e1-0000-4000-8000-0000000000cc', pg_temp.p(62), 'student');
    v_r := public.retirer_profil_double(pg_temp.p(63), pg_temp.p(62), 'Motif valide', gen_random_uuid());
    PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'seance_en_cours', 'double : refus si une seance est en cours');
    RAISE EXCEPTION 'retour' USING ERRCODE = 'GEF01';
  EXCEPTION WHEN SQLSTATE 'GEF01' THEN
    NULL;
  END;
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(63), jsonb_build_object('garde', pg_temp.p(62)));
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean, 'famille C : les lignes de fixture sont bien annulees');
END
$historique$;

-- Factures (K11 precise par le pilote) : une vraie dette ne disparait jamais.
DO $factures$
DECLARE
  v_r jsonb;
  v_passe date := (private.fac_mois_courant() - interval '1 month')::date;
  v_futur date := (private.fac_mois_courant() + interval '2 months')::date;
BEGIN
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');
  -- Un mois passe ou seul le double est facture : refus, le mois en parametre, rien d'ecrit.
  INSERT INTO public.factures_mensuelles (id, profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
  VALUES ('fa0000f1-0000-4000-8000-0000000000c1', pg_temp.p(63), pg_temp.f('0c'), v_passe, 'v2.2.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer');
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(63), jsonb_build_object('garde', pg_temp.p(62)));
  PERFORM pg_temp.vrai(NOT (v_r ->> 'possible')::boolean AND v_r #>> '{blocage,code}' = 'facture_sans_equivalent'
    AND (v_r #>> '{blocage,params,mois,0}')::date = v_passe, 'apercu du double : un mois passe sans facture du garde est refuse');
  v_r := public.retirer_profil_double(pg_temp.p(63), pg_temp.p(62), 'Motif valide', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'facture_sans_equivalent'
    AND (SELECT statut = 'a_financer' FROM public.factures_mensuelles WHERE id = 'fa0000f1-0000-4000-8000-0000000000c1')
    AND (SELECT deleted_at IS NULL FROM public.profiles WHERE id = pg_temp.p(63)),
    'double : une vraie dette d''un mois passe ne disparait jamais (facture_sans_equivalent, rien d''ecrit)');
  -- Le garde est facture le meme mois, avec un rang plus grand : double facturation, et la remise reste a revoir.
  INSERT INTO public.factures_mensuelles (id, profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
  VALUES ('fa0000f1-0000-4000-8000-0000000000c2', pg_temp.p(62), pg_temp.f('0c'), v_passe, 'v2.2.0', 'USD', 2, '[]'::jsonb, 5060, 'a_financer');
  -- Un mois a venir ou seul le double est facture : annule.
  INSERT INTO public.factures_mensuelles (id, profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
  VALUES ('fa0000f1-0000-4000-8000-0000000000c3', pg_temp.p(63), pg_temp.f('0c'), v_futur, 'v2.2.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer');
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(63), jsonb_build_object('garde', pg_temp.p(62)));
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean AND (v_r #>> '{effets,facturesAnnulees}')::int = 2
    AND jsonb_array_length(v_r #> '{effets,rangARevoir}') = 1 AND (v_r #>> '{effets,rangARevoir,0}')::date = v_passe,
    'apercu du double : le mois passe (le garde y est facture) et le mois a venir ; la remise du garde reste a revoir');
  v_r := public.retirer_profil_double(pg_temp.p(63), pg_temp.p(62), 'Meme enfant inscrit deux fois', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r #>> '{donnees,facturesAnnulees}')::int = 2
    AND (v_r #>> '{donnees,rangARevoir,0}')::date = v_passe
    AND (SELECT statut = 'annulee' FROM public.factures_mensuelles WHERE id = 'fa0000f1-0000-4000-8000-0000000000c1')
    AND (SELECT statut = 'annulee' FROM public.factures_mensuelles WHERE id = 'fa0000f1-0000-4000-8000-0000000000c3')
    AND (SELECT statut = 'a_financer' AND rang_familial = 2 FROM public.factures_mensuelles WHERE id = 'fa0000f1-0000-4000-8000-0000000000c2'),
    'double C : double facturation annulee, mois a venir annule ; la facture du garde et son rang intacts (rien recalcule)');
END
$factures$;

-- ---------------------------------------------------------------------------
-- 3 bis. V1-DOUBLE-VERROUS (20261210198200) : ordre des verrous, rang de fratrie a revoir sur toute la famille
-- ---------------------------------------------------------------------------
-- L'ordre des verrous du geste, lu dans son code : le verrou consultatif du foyer, les commandes de recharge en cours
-- (FOR UPDATE), la facturation des mois, puis seulement private.ge_verrouiller (les lignes du foyer et des profils).
-- La preuve avec deux sessions reelles (webhook, facturation, placement, autre commande de la famille) est dans
-- supabase/tests/concurrence_ge_double_verrous.sh : une seule session ne peut pas attendre une autre.
DO $verrous$
DECLARE
  v_src text := (SELECT p.prosrc FROM pg_proc p WHERE p.oid = 'public.retirer_profil_double(uuid,uuid,text,uuid)'::regprocedure);
  v_adv integer := strpos(v_src, 'hashtextextended(''ge:foyer:'' || v_foyer::text, 0)');
  v_cmd integer := strpos(v_src, 'FROM public.commandes_recharge c');
  v_fac integer := strpos(v_src, '''facturation:'' || v_foyer::text');
  v_gev integer := strpos(v_src, 'private.ge_verrouiller(');
BEGIN
  PERFORM pg_temp.vrai(0 < v_adv AND v_adv < v_cmd AND v_cmd < v_fac AND v_fac < v_gev,
    'double : verrou consultatif du foyer, puis commandes en cours, puis facturation, puis lignes du foyer et des profils');
  PERFORM pg_temp.vrai(strpos(v_src, 'FOR UPDATE OF c') > 0 AND strpos(v_src, 'c.household_id = v_foyer') > 0
    AND strpos(v_src, 'a.profile_id IN (p_double, p_garde)') > 0,
    'double : les commandes verrouillees sont celles en cours de la famille, du double et du garde');
  PERFORM pg_temp.vrai(strpos(v_src, '''etat'', ''etat_change''') > 0
    AND strpos(v_src, 'une commande qui change d''etat attend la fin du geste, et inversement') = 0,
    'double : l''etat relu apres les verrous (refus etat_change), l''ancien commentaire faux est retire');
END
$verrous$;

-- Famille E : le double (rang 2 le mois courant, rang 1 le mois suivant), le profil garde (rang 3 le mois courant, pas
-- facture le mois suivant), un troisieme enfant (rang 4 le mois courant, rang 2 le mois suivant), un enfant de rang 1
-- (non concerne) et une facture annulee de rang 5 (non concernee). Avant 20261210198200, seul le mois courant et
-- seulement le garde etaient signales ; le troisieme enfant perd lui aussi un rang les deux mois.
DO $rang_famille$
DECLARE
  v_r jsonb;
  v_m0 date := private.fac_mois_courant();
  v_m1 date := (private.fac_mois_courant() + interval '1 month')::date;
  v_attendu jsonb;
BEGIN
  INSERT INTO auth.users (id, email) SELECT pg_temp.p(n), 'ge-famille-' || n || '@example.test'
    FROM unnest(ARRAY[81, 82, 83, 84, 85, 86]) AS n;
  INSERT INTO public.households (id, timezone, usage_inscription) VALUES (pg_temp.f('0e'), 'Europe/Paris', 'famille');
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at) VALUES
    (pg_temp.p(81), 'GEFA00000081', 'guardian', pg_temp.f('0e'), 'Nadia', 'Teste', 'active', 'female', now() - interval '9 days'),
    (pg_temp.p(82), 'GEFA00000082', 'student', pg_temp.f('0e'), 'Omar', 'Teste', 'active', 'male', now() - interval '8 days'),
    (pg_temp.p(83), 'GEFA00000083', 'student', pg_temp.f('0e'), 'Rayan', 'Teste', 'active', 'male', now() - interval '7 days'),
    (pg_temp.p(84), 'GEFA00000084', 'student', pg_temp.f('0e'), 'Rayan', 'Teste', 'active', 'male', now() - interval '6 days'),
    (pg_temp.p(85), 'GEFA00000085', 'student', pg_temp.f('0e'), 'Salma', 'Teste', 'active', 'female', now() - interval '5 days'),
    (pg_temp.p(86), 'GEFA00000086', 'student', pg_temp.f('0e'), 'Yasmine', 'Teste', 'active', 'female', now() - interval '4 days');
  UPDATE public.households SET primary_guardian_id = pg_temp.p(81) WHERE id = pg_temp.f('0e');
  INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
  SELECT pg_temp.p(n), 'minor', 'child', 'forbidden' FROM unnest(ARRAY[82, 83, 84, 85, 86]) AS n;
  INSERT INTO public.factures_mensuelles (id, profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut, annulee_le)
  VALUES
    ('fa0000f1-0000-4000-8000-0000000000e1', pg_temp.p(82), pg_temp.f('0e'), v_m0, 'v2.2.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer', NULL),
    ('fa0000f1-0000-4000-8000-0000000000e2', pg_temp.p(83), pg_temp.f('0e'), v_m0, 'v2.2.0', 'USD', 2, '[]'::jsonb, 5060, 'a_financer', NULL),
    ('fa0000f1-0000-4000-8000-0000000000e3', pg_temp.p(84), pg_temp.f('0e'), v_m0, 'v2.2.0', 'USD', 3, '[]'::jsonb, 4620, 'a_financer', NULL),
    ('fa0000f1-0000-4000-8000-0000000000e4', pg_temp.p(85), pg_temp.f('0e'), v_m0, 'v2.2.0', 'USD', 4, '[]'::jsonb, 4620, 'a_financer', NULL),
    ('fa0000f1-0000-4000-8000-0000000000e5', pg_temp.p(86), pg_temp.f('0e'), v_m0, 'v2.2.0', 'USD', 5, '[]'::jsonb, 4620, 'annulee', now()),
    ('fa0000f1-0000-4000-8000-0000000000e6', pg_temp.p(83), pg_temp.f('0e'), v_m1, 'v2.2.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer', NULL),
    ('fa0000f1-0000-4000-8000-0000000000e7', pg_temp.p(85), pg_temp.f('0e'), v_m1, 'v2.2.0', 'USD', 2, '[]'::jsonb, 5060, 'a_financer', NULL),
    -- Une autre famille, le mois suivant, de rang plus grand : jamais comptee.
    ('fa0000f1-0000-4000-8000-0000000000e8', pg_temp.p(52), pg_temp.f('0b'), v_m1, 'v2.2.0', 'USD', 9, '[]'::jsonb, 4620, 'a_financer', NULL);

  v_attendu := jsonb_build_array(
    jsonb_build_object('mois', v_m0, 'profils', jsonb_build_array(pg_temp.p(84), pg_temp.p(85))),
    jsonb_build_object('mois', v_m1, 'profils', jsonb_build_array(pg_temp.p(85))));
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(83), jsonb_build_object('garde', pg_temp.p(84)));
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean
    AND v_r #> '{effets,rangARevoir}' = jsonb_build_array(v_m0, v_m1)
    AND v_r #> '{effets,rangARevoirProfils}' = v_attendu,
    'apercu du double : rang a revoir les deux mois, pour le garde et le troisieme enfant (pas l''enfant de rang 1, ni '
    || 'la facture annulee, ni une autre famille)');
  v_r := public.retirer_profil_double(pg_temp.p(83), pg_temp.p(84), 'Meme enfant inscrit deux fois', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r #>> '{donnees,facturesAnnulees}')::int = 2
    AND v_r #> '{donnees,rangARevoir}' = jsonb_build_array(v_m0, v_m1)
    AND v_r #> '{donnees,rangARevoirProfils}' = v_attendu,
    'double E : la reponse dit les mois et, pour chaque mois, les profils dont la remise reste a revoir');
  PERFORM pg_temp.vrai(
    (SELECT array_agg(rang_familial ORDER BY id) FROM public.factures_mensuelles
      WHERE id IN ('fa0000f1-0000-4000-8000-0000000000e1', 'fa0000f1-0000-4000-8000-0000000000e3',
                   'fa0000f1-0000-4000-8000-0000000000e4', 'fa0000f1-0000-4000-8000-0000000000e7')) = ARRAY[1, 3, 4, 2]
    AND (SELECT bool_and(statut = 'a_financer') FROM public.factures_mensuelles
          WHERE id IN ('fa0000f1-0000-4000-8000-0000000000e1', 'fa0000f1-0000-4000-8000-0000000000e3',
                       'fa0000f1-0000-4000-8000-0000000000e4', 'fa0000f1-0000-4000-8000-0000000000e7'))
    AND (SELECT bool_and(statut = 'annulee' AND motif_annulation = 'profil_double') FROM public.factures_mensuelles
          WHERE id IN ('fa0000f1-0000-4000-8000-0000000000e2', 'fa0000f1-0000-4000-8000-0000000000e6')),
    'double E : rien n''est recalcule, les factures et les rangs des autres enfants sont intacts');
END
$rang_famille$;

-- ---------------------------------------------------------------------------
-- 3 ter. V1-GESTES-SUITE (20261210198400) : la bourse du double
-- ---------------------------------------------------------------------------
-- Famille F : la titulaire (91), le profil garde (92) et son double (93), sans facture. Le double porte une bourse
-- retiree (ancienne), puis une bourse active (acces offert, 100 %, trois mois) ; le garde recoit enfin la meme,
-- accordee la meme minute (la forme du cas releve en production le 29/11, aucune donnee reelle).
DO $bourse$
DECLARE
  v_r jsonb;
  v_m0 date := private.fac_mois_courant();
  v_m1 date := (private.fac_mois_courant() + interval '1 month')::date;
  v_m2 date := (private.fac_mois_courant() + interval '2 months')::date;
  v_bd uuid := 'fa0000b0-0000-4000-8000-000000000093';
  v_bdr uuid := 'fa0000b0-0000-4000-8000-000000000193';
  v_bg uuid := 'fa0000b0-0000-4000-8000-000000000092';
  v_accordee timestamptz := date_trunc('minute', now()) - interval '1 day';
  v_ancienne timestamptz;
  v_cle uuid := gen_random_uuid();
  v_n bigint;
  v_cas record;
BEGIN
  INSERT INTO auth.users (id, email) SELECT pg_temp.p(n), 'ge-famille-' || n || '@example.test'
    FROM unnest(ARRAY[91, 92, 93]) AS n;
  INSERT INTO public.households (id, timezone, usage_inscription) VALUES (pg_temp.f('0f'), 'Europe/Paris', 'famille');
  INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, created_at) VALUES
    (pg_temp.p(91), 'GEFA00000091', 'guardian', pg_temp.f('0f'), 'Zineb', 'Testf', 'active', 'female', now() - interval '9 days'),
    (pg_temp.p(92), 'GEFA00000092', 'student', pg_temp.f('0f'), 'Adam', 'Testf', 'active', 'male', now() - interval '8 days'),
    (pg_temp.p(93), 'GEFA00000093', 'student', pg_temp.f('0f'), 'Adam', 'Testf', 'active', 'male', now() - interval '7 days');
  UPDATE public.households SET primary_guardian_id = pg_temp.p(91) WHERE id = pg_temp.f('0f');
  INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
  SELECT pg_temp.p(n), 'minor', 'child', 'forbidden' FROM unnest(ARRAY[92, 93]) AS n;
  INSERT INTO public.bourses_eleves (id, profile_id, nature, pour_mille, mois_debut, mois_fin, motif, accordee_par,
                                     accordee_le, retiree_par, retiree_le)
  VALUES (v_bdr, pg_temp.p(93), 'bourse', 500, (v_m0 - interval '3 months')::date, (v_m0 - interval '1 month')::date,
          'Fixture ancienne', pg_temp.p(1), now() - interval '100 days', pg_temp.p(1), now() - interval '40 days');
  v_ancienne := (SELECT retiree_le FROM public.bourses_eleves WHERE id = v_bdr);
  PERFORM pg_temp.moi(pg_temp.p(1), 'admin');

  -- Une bourse retiree du double ne compte pas.
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(93), jsonb_build_object('garde', pg_temp.p(92)));
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean AND (v_r #>> '{effets,boursesFermees}')::int = 0,
    'bourse : une bourse retiree du double ne compte pas (le retrait est possible, rien a fermer)');

  -- Une bourse active du double, sans bourse chez le garde : refus bourse_a_reporter, rien d'ecrit.
  INSERT INTO public.bourses_eleves (id, profile_id, nature, pour_mille, mois_debut, mois_fin, motif, accordee_par, accordee_le)
  VALUES (v_bd, pg_temp.p(93), 'acces_offert', 1000, v_m0, v_m2, 'Fixture', pg_temp.p(1), v_accordee);
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(93), jsonb_build_object('garde', pg_temp.p(92)));
  PERFORM pg_temp.vrai(NOT (v_r ->> 'possible')::boolean AND v_r #>> '{blocage,code}' = 'bourse_a_reporter'
    AND (v_r #>> '{blocage,params,bourses}')::int = 1 AND (v_r #>> '{effets,boursesFermees}')::int = 0,
    'bourse (apercu) : une bourse active du double sans bourse chez le garde refuse (bourse_a_reporter)');
  v_n := pg_temp.n_journal('retirer_profil_double');
  v_r := public.retirer_profil_double(pg_temp.p(93), pg_temp.p(92), 'Meme enfant inscrit deux fois', gen_random_uuid());
  PERFORM pg_temp.vrai(NOT (v_r ->> 'ok')::boolean AND v_r ->> 'code' = 'bourse_a_reporter'
    AND (SELECT deleted_at IS NULL FROM public.profiles WHERE id = pg_temp.p(93))
    AND (SELECT retiree_le IS NULL FROM public.bourses_eleves WHERE id = v_bd)
    AND pg_temp.n_journal('retirer_profil_double') = v_n,
    'bourse (geste) : refus bourse_a_reporter, le profil et sa bourse intacts');

  -- Avec un autre historique, la fusion reste le refus, et la bourse a reporter est dans ses parametres.
  BEGIN
    INSERT INTO private.notes_eleve (eleve_id, auteur_id, texte) VALUES (pg_temp.p(93), pg_temp.p(1), 'Fixture');
    v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(93), jsonb_build_object('garde', pg_temp.p(92)));
    PERFORM pg_temp.vrai(NOT (v_r ->> 'possible')::boolean AND v_r #>> '{blocage,code}' = 'historique_a_fusionner'
      AND (v_r #>> '{blocage,params,notes}')::int = 1 AND (v_r #>> '{blocage,params,bourses}')::int = 1,
      'bourse : avec un autre historique, refus historique_a_fusionner (bourses = 1 dans les parametres)');
    RAISE EXCEPTION 'retour' USING ERRCODE = 'GEF01';
  EXCEPTION WHEN SQLSTATE 'GEF01' THEN
    NULL;
  END;

  -- Ce que le garde porte : chaque cas pose (et la bourse du double ajustee) puis annule ; l'apercu seul.
  FOR v_cas IN SELECT * FROM (VALUES
    ('autre nature', 'acces_offert', 1000, NULL::bigint, NULL::text, v_m0, v_m2,
     'prix_special', 1000, NULL::bigint, NULL::text, v_m0, v_m2, false, false),
    ('mois de fin non couvert', 'acces_offert', 1000, NULL, NULL, v_m0, v_m2,
     'acces_offert', 1000, NULL, NULL, v_m0, v_m1, false, false),
    ('mois de debut non couvert', 'acces_offert', 1000, NULL, NULL, v_m0, v_m2,
     'acces_offert', 1000, NULL, NULL, v_m1, v_m2, false, false),
    ('bourse retiree du garde', 'acces_offert', 1000, NULL, NULL, v_m0, v_m2,
     'acces_offert', 1000, NULL, NULL, v_m0, v_m2, true, false),
    ('pour mille plus petit', 'prix_special', 500, NULL, NULL, v_m0, v_m2,
     'prix_special', 400, NULL, NULL, v_m0, v_m2, false, false),
    ('pour mille plus grand, mois plus larges', 'prix_special', 500, NULL, NULL, v_m0, v_m1,
     'prix_special', 600, NULL, NULL, (v_m0 - interval '1 month')::date, v_m2, false, true),
    ('montant dans une autre devise', 'prix_special', NULL, 4000::bigint, 'USD', v_m0, v_m2,
     'prix_special', NULL, 4000::bigint, 'EUR', v_m0, v_m2, false, false),
    ('autre montant', 'prix_special', NULL, 4000::bigint, 'USD', v_m0, v_m2,
     'prix_special', NULL, 3500::bigint, 'USD', v_m0, v_m2, false, false),
    ('pour mille face a un montant', 'prix_special', NULL, 4000::bigint, 'USD', v_m0, v_m2,
     'prix_special', 1000, NULL, NULL, v_m0, v_m2, false, false),
    ('meme montant, meme devise', 'prix_special', NULL, 4000::bigint, 'USD', v_m0, v_m2,
     'prix_special', NULL, 4000::bigint, 'USD', v_m0, v_m2, false, true)
  ) AS x(label, d_nature, d_pm, d_montant, d_devise, d_debut, d_fin,
         g_nature, g_pm, g_montant, g_devise, g_debut, g_fin, g_retiree, equivalente) LOOP
    BEGIN
      UPDATE public.bourses_eleves
         SET nature = v_cas.d_nature, pour_mille = v_cas.d_pm, montant_mineur = v_cas.d_montant, devise = v_cas.d_devise,
             mois_debut = v_cas.d_debut, mois_fin = v_cas.d_fin
       WHERE id = v_bd;
      INSERT INTO public.bourses_eleves (profile_id, nature, pour_mille, montant_mineur, devise, mois_debut, mois_fin,
                                         motif, accordee_par, retiree_par, retiree_le)
      VALUES (pg_temp.p(92), v_cas.g_nature, v_cas.g_pm, v_cas.g_montant, v_cas.g_devise, v_cas.g_debut, v_cas.g_fin,
              'Fixture', pg_temp.p(1), CASE WHEN v_cas.g_retiree THEN pg_temp.p(1) END,
              CASE WHEN v_cas.g_retiree THEN now() END);
      v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(93), jsonb_build_object('garde', pg_temp.p(92)));
      IF v_cas.equivalente THEN
        PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean AND (v_r #>> '{effets,boursesFermees}')::int = 1,
          'bourse equivalente (apercu possible, bourse fermee) : ' || v_cas.label);
      ELSE
        PERFORM pg_temp.vrai(NOT (v_r ->> 'possible')::boolean AND v_r #>> '{blocage,code}' = 'bourse_a_reporter'
          AND (v_r #>> '{effets,boursesFermees}')::int = 0,
          'bourse a reporter (apercu refuse) : ' || v_cas.label);
      END IF;
      RAISE EXCEPTION 'retour' USING ERRCODE = 'GEF01';
    EXCEPTION WHEN SQLSTATE 'GEF01' THEN
      NULL;
    END;
  END LOOP;

  -- Le garde porte la meme bourse, accordee la meme minute : le retrait la ferme sur le double, jamais chez le garde.
  INSERT INTO public.bourses_eleves (id, profile_id, nature, pour_mille, mois_debut, mois_fin, motif, accordee_par, accordee_le)
  VALUES (v_bg, pg_temp.p(92), 'acces_offert', 1000, v_m0, v_m2, 'Fixture', pg_temp.p(1), v_accordee);
  v_r := public.apercu_correction('retirer_profil_double', pg_temp.p(93), jsonb_build_object('garde', pg_temp.p(92)));
  PERFORM pg_temp.vrai((v_r ->> 'possible')::boolean AND (v_r #>> '{effets,boursesFermees}')::int = 1
    AND (SELECT retiree_le IS NULL FROM public.bourses_eleves WHERE id = v_bd),
    'bourse (apercu) : la meme bourse chez le garde, le retrait est possible et fermerait celle du double ; rien d''ecrit');
  v_r := public.retirer_profil_double(pg_temp.p(93), pg_temp.p(92), 'Meme enfant inscrit deux fois', v_cle);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r #>> '{donnees,boursesFermees}')::int = 1
    AND (SELECT retiree_le IS NOT NULL AND retiree_par = pg_temp.p(1) FROM public.bourses_eleves WHERE id = v_bd)
    AND (SELECT retiree_le IS NULL FROM public.bourses_eleves WHERE id = v_bg)
    AND (SELECT retiree_le = v_ancienne FROM public.bourses_eleves WHERE id = v_bdr)
    AND (SELECT deleted_at IS NOT NULL FROM public.profiles WHERE id = pg_temp.p(93)),
    'bourse (geste) : la bourse du double fermee (retiree_le, retiree_par), celle du garde active, l''ancienne intacte');
  PERFORM pg_temp.vrai(
    (SELECT c.avant #> '{annule,bourses}' FROM private.corrections_comptes c
      WHERE c.profile_id = pg_temp.p(93) AND c.geste = 'retirer_profil_double') = jsonb_build_array(v_bd),
    'bourse : l''identifiant de la bourse fermee est garde pour l''inverse (avant.annule.bourses)');
  v_n := pg_temp.n_journal('retirer_profil_double');
  v_r := public.retirer_profil_double(pg_temp.p(93), pg_temp.p(92), 'Meme enfant inscrit deux fois', v_cle);
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r ->> 'rejoue')::boolean AND (v_r #>> '{donnees,boursesFermees}')::int = 1
    AND pg_temp.n_journal('retirer_profil_double') = v_n,
    'bourse : rejeu (meme cle), meme reponse, rien de plus');

  -- L'inverse ne rouvre pas la bourse si le profil en porte entre-temps une autre active (une seule par profil).
  BEGIN
    INSERT INTO public.bourses_eleves (profile_id, nature, pour_mille, mois_debut, mois_fin, motif, accordee_par)
    VALUES (pg_temp.p(93), 'bourse', 250, v_m1, v_m2, 'Fixture', pg_temp.p(1));
    v_r := public.retablir_profil_double(pg_temp.p(93), 'Retrait fait par erreur', gen_random_uuid());
    PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r #>> '{donnees,boursesRouvertes}')::int = 0
      AND (SELECT retiree_le IS NOT NULL FROM public.bourses_eleves WHERE id = v_bd),
      'bourse : l''inverse ne rouvre pas la bourse quand une autre est active sur le profil');
    RAISE EXCEPTION 'retour' USING ERRCODE = 'GEF01';
  EXCEPTION WHEN SQLSTATE 'GEF01' THEN
    NULL;
  END;

  -- L'inverse rouvre la bourse fermee par le retrait, et elle seule.
  v_r := public.retablir_profil_double(pg_temp.p(93), 'Retrait fait par erreur', gen_random_uuid());
  PERFORM pg_temp.vrai((v_r ->> 'ok')::boolean AND (v_r #>> '{donnees,boursesRouvertes}')::int = 1
    AND (SELECT retiree_le IS NULL AND retiree_par IS NULL FROM public.bourses_eleves WHERE id = v_bd)
    AND (SELECT retiree_le IS NULL FROM public.bourses_eleves WHERE id = v_bg)
    AND (SELECT retiree_le = v_ancienne FROM public.bourses_eleves WHERE id = v_bdr)
    AND (SELECT deleted_at IS NULL FROM public.profiles WHERE id = pg_temp.p(93)),
    'bourse (inverse) : la bourse du double rouverte, celle du garde et l''ancienne inchangees');
END
$bourse$;

-- Le verrou des bourses, lu dans le code : apres les profils et avant la relecture de l'etat (retrait), apres le profil
-- (inverse) ; l'ordre de 20261210198200 est garde.
DO $verrou_bourses$
DECLARE
  v_src text := (SELECT p.prosrc FROM pg_proc p WHERE p.oid = 'public.retirer_profil_double(uuid,uuid,text,uuid)'::regprocedure);
  v_inv text := (SELECT p.prosrc FROM pg_proc p WHERE p.oid = 'public.retablir_profil_double(uuid,text,uuid)'::regprocedure);
  v_gev integer := strpos(v_src, 'private.ge_verrouiller(''eleve'', p_garde); END IF;');
  v_bou integer := strpos(v_src, 'WHERE b.profile_id IN (p_double, p_garde) AND b.retiree_le IS NULL');
  v_relu integer := strpos(v_src, '-- L''etat relu apres tous les verrous');
  v_inv_bou integer := strpos(v_inv, 'FROM public.bourses_eleves b WHERE b.profile_id = p_double ORDER BY b.id FOR UPDATE');
BEGIN
  PERFORM pg_temp.vrai(0 < v_gev AND v_gev < v_bou AND v_bou < v_relu
    AND 0 < strpos(v_inv, 'private.ge_verrouiller(''eleve'', p_double)')
    AND strpos(v_inv, 'private.ge_verrouiller(''eleve'', p_double)') < v_inv_bou,
    'bourse : les bourses sont verrouillees apres les profils (retrait et inverse)');
END
$verrou_bourses$;

-- ---------------------------------------------------------------------------
-- 4. Rien n'est supprime
-- ---------------------------------------------------------------------------
DO $rien$
DECLARE
  v_a avant_famille;
BEGIN
  SELECT * INTO v_a FROM avant_famille;
  PERFORM pg_temp.vrai((SELECT count(*) FROM public.profiles) >= v_a.profils
    AND (SELECT count(*) FROM public.student_profiles) >= v_a.eleves
    AND (SELECT count(*) FROM public.groupe_membres) >= v_a.membres
    AND (SELECT count(*) FROM public.factures_mensuelles) >= v_a.factures
    AND (SELECT count(*) FROM public.session_participants) >= v_a.participants
    AND (SELECT count(*) FROM public.wallet_entries) >= v_a.portefeuille
    AND (SELECT count(*) FROM public.households) >= v_a.foyers, 'aucune ligne supprimee dans les tables touchees');
END
$rien$;

ROLLBACK;
