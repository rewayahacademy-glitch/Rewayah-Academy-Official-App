-- PAPIERS (02/01/2027) : la fiche enseignant lue par la direction. Transaction annulee ;
-- donnees fictives (memes fixtures que scenarios_h9bis_enseignants).
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.u(p integer, k text DEFAULT 'c') RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e6000000-0000-4000-8000-' || pg_catalog.substr(pg_catalog.md5(k || p::text), 1, 12))::uuid
$$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims',
    pg_catalog.json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal2',
      'app_metadata', pg_catalog.json_build_object('role', p_role))::text, true);
END $$;

-- Les lecteurs.
INSERT INTO auth.users (id, email) SELECT pg_temp.u(n, 'a'), 'fed-e-a' || n || '@test.invalid' FROM generate_series(1, 6) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES
 (pg_temp.u(1, 'a'), 'FED-A1', 'admin', 'Dir', 'Super', 'active', 'male'),
 (pg_temp.u(2, 'a'), 'FED-A2', 'admin', 'Dir', 'Femme', 'active', 'female'),
 (pg_temp.u(3, 'a'), 'FED-A3', 'admin', 'Dir', 'Homme', 'active', 'male'),
 (pg_temp.u(4, 'a'), 'FED-A4', 'admin', 'Dir', 'SansGenre', 'active', NULL),
 (pg_temp.u(5, 'a'), 'FED-T5', 'accountant', 'Compta', 'Ble', 'active', 'female');
INSERT INTO private.super_admin_kyc (profile_id) VALUES (pg_temp.u(1, 'a'));
INSERT INTO public.app_config (key, value) VALUES ('kyc_exception_super_admin', 'true'::jsonb)
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- 130 dossiers d'enseignants des deux genres, a toutes les etapes ; les confirmes ont un compte actif, suspendu,
-- supprime ou expire, un profil enseignant, une classe, des disponibilites ; quelques comptes enseignants sans dossier.
SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email) SELECT pg_temp.u(n), 'fed-e-c' || n || '@test.invalid' FROM generate_series(1, 140) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, deleted_at, access_until)
SELECT pg_temp.u(n), 'FED-C' || n, 'teacher', 'Ens', 'N' || n,
       CASE WHEN n % 9 = 0 THEN 'disabled' WHEN n % 4 = 0 THEN 'pending_kyc' ELSE 'active' END::public.account_status,
       CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       CASE WHEN n % 23 = 0 THEN now() END,
       CASE WHEN n % 29 = 0 THEN now() - interval '1 day' END
  FROM generate_series(1, 140) n;
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, etape, issue, etat, en_pause,
                                 pays_residence, recue_le, derniere_activite, reference, nom_latin, nom_latin_confirme_le)
SELECT pg_temp.u(n, 'cand'), 'enseignant', CASE WHEN n > 70 AND n % 11 = 0 AND n % 3 = 2 THEN NULL ELSE pg_temp.u(n) END,
       CASE WHEN n % 3 = 0 THEN 'female' ELSE 'male' END::public.gender,
       'Ens Ba' || n, 'lien_public',
       CASE WHEN n <= 70 THEN 'confirmee' WHEN n % 3 = 0 THEN 'verifications' WHEN n % 3 = 1 THEN 'prequalification' ELSE 'recue' END,
       CASE WHEN n % 17 = 0 THEN 'retiree' WHEN n % 19 = 0 THEN 'refusee' ELSE 'en_cours' END,
       CASE WHEN n <= 70 THEN NULL WHEN n % 3 = 0 THEN 'en_examen' WHEN n % 3 = 1 THEN 'a_completer' END,
       n % 13 = 0,
       (ARRAY['MA', 'DZ', 'FR'])[1 + n % 3],
       now() - pg_catalog.make_interval(days => n % 40, mins => n),
       now() - pg_catalog.make_interval(days => n % 20, mins => n * 3),
       'CAND-' || (60000 + n),
       CASE WHEN n % 5 = 0 THEN 'Latin Ens ' || n END,
       CASE WHEN n % 5 = 0 THEN now() END
  FROM generate_series(1, 130) n;
INSERT INTO public.teacher_profiles (profile_id, country, languages, weekly_hours_cap, kyc_status, timezone_iana, photo_storage_key)
SELECT pg_temp.u(n), 'France', CASE WHEN n % 5 = 0 THEN '{}'::text[] ELSE ARRAY['francais'] END, 10,
       CASE WHEN n % 6 = 0 THEN 'pending' ELSE 'approved' END::public.kyc_doc_status, 'Europe/Paris',
       CASE WHEN n % 7 = 0 THEN NULL ELSE 'photos/h9bis/' || n END
  FROM generate_series(1, 120) n;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, etat)
SELECT pg_temp.u(n, 'g'), pg_temp.u(n), 'enfant', 6, 'FED classe ' || n, 1 + n % 7, 10 + n % 8, 'Europe/Paris', 'femmes', 'active'
  FROM generate_series(1, 120) n WHERE n % 4 = 1;
INSERT INTO public.weekly_availability (profile_id, weekday, hour_local, timezone_iana)
SELECT pg_temp.u(n), 1 + n % 7, 9, 'Europe/Paris' FROM generate_series(1, 120) n WHERE n % 3 <> 0;
INSERT INTO public.candidature_contacts (candidature_id, courriel)
SELECT pg_temp.u(n, 'cand'), 'ens' || n || '@exemple.test' FROM generate_series(1, 20) n;
RESET session_replication_role;


-- Les verifications.
DO $$
DECLARE
  r jsonb;
BEGIN
  -- La direction super-administrateur lit l'enseignant 1 : compte, classe, creneaux, sans contact.
  PERFORM pg_temp.qui(pg_temp.u(1, 'a'), 'admin');
  r := public.fiche_enseignant_direction(pg_temp.u(1, 'cand'));
  ASSERT r ->> 'profilId' = pg_temp.u(1)::text, 'profil : ' || coalesce(r::text, 'nul');
  ASSERT pg_catalog.jsonb_array_length(r -> 'classes') = 1, 'une classe : ' || r::text;
  ASSERT NOT (r::text ~* 'courriel|telephone|@'), 'aucun contact : ' || r::text;
  ASSERT r ->> 'fuseau' = 'Europe/Paris';
  -- Une candidature inconnue.
  ASSERT public.fiche_enseignant_direction(pg_temp.u(999, 'cand')) IS NULL;
  -- La direction d'un autre genre ne lit pas (l'enseignant 1 est un homme).
  PERFORM pg_temp.qui(pg_temp.u(2, 'a'), 'admin');
  ASSERT public.fiche_enseignant_direction(pg_temp.u(1, 'cand')) IS NULL, 'autre genre';
  -- Sans genre, ou sans droit : refus.
  BEGIN
    PERFORM pg_temp.qui(pg_temp.u(4, 'a'), 'admin');
    PERFORM public.fiche_enseignant_direction(pg_temp.u(1, 'cand'));
    ASSERT false, 'sans genre doit etre refuse';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM pg_temp.qui(pg_temp.u(5, 'a'), 'accountant');
    PERFORM public.fiche_enseignant_direction(pg_temp.u(1, 'cand'));
    ASSERT false, 'comptable doit etre refuse';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM pg_temp.qui(pg_temp.u(1), 'teacher');
    PERFORM public.fiche_enseignant_direction(pg_temp.u(1, 'cand'));
    ASSERT false, 'enseignant doit etre refuse';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  ASSERT NOT pg_catalog.has_function_privilege('anon', 'public.fiche_enseignant_direction(uuid)', 'EXECUTE');
  RAISE NOTICE 'fiche_enseignant_direction : OK';
END $$;
ROLLBACK;
