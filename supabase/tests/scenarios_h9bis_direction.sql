-- H9-BIS (18/12/2026) : la migration 20261218900000_h9bis_direction_dossiers ne change aucune reponse de
-- public.indicateurs_admin ni de public.dossiers_en_attente.
-- Methode : l'ancien corps de chacune (production, md5 de prosrc 9cc044ebb22fd42a7169ce6b43a80eb7 et
-- c4ae226435b4a2c971289e63b77939aa), recopie ci-dessous sous un autre nom dans le schema temporaire de la seance,
-- et le nouveau sont appeles sur les memes donnees pour : une direction super-administrateur (homme), une direction
-- non super-administrateur de chaque genre, une direction sans genre, un comptable et un compte desactive (refus) ;
-- dans les deux etats de la file (aucun document en attente, puis des documents en attente). Le meme resultat, ligne
-- pour ligne, dans le meme ordre. Puis les droits. A rejouer sur une base NEUVE apres toutes les migrations ; tout se
-- passe dans une transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.u(p integer, k text DEFAULT 'c') RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e8000000-0000-4000-8000-' || pg_catalog.substr(pg_catalog.md5(k || p::text), 1, 12))::uuid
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
INSERT INTO auth.users (id, email)
SELECT pg_temp.u(n, 'a'), 'h9bis-a' || n || '@test.invalid' FROM generate_series(1, 6) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES
 (pg_temp.u(1, 'a'), 'H9B-A1', 'admin', 'Dir', 'Super', 'active', 'male'),
 (pg_temp.u(2, 'a'), 'H9B-A2', 'admin', 'Dir', 'Femme', 'active', 'female'),
 (pg_temp.u(3, 'a'), 'H9B-A3', 'admin', 'Dir', 'Homme', 'active', 'male'),
 (pg_temp.u(4, 'a'), 'H9B-A4', 'admin', 'Dir', 'SansGenre', 'active', NULL),
 (pg_temp.u(5, 'a'), 'H9B-T5', 'accountant', 'Ens', 'Seignant', 'active', 'female'),
 (pg_temp.u(6, 'a'), 'H9B-A6', 'admin', 'Dir', 'Desactivee', 'disabled', 'female');
INSERT INTO private.super_admin_kyc (profile_id) VALUES (pg_temp.u(1, 'a'));
INSERT INTO public.app_config (key, value) VALUES ('kyc_exception_super_admin', 'true'::jsonb)
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- Les comptes en attente : 60 candidats enseignants, des deux genres, a toutes les etapes ; quelques comptes sans
-- candidature ; des comptes d'un autre statut.
INSERT INTO auth.users (id, email)
SELECT pg_temp.u(n), 'h9bis-c' || n || '@test.invalid' FROM generate_series(1, 80) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, created_at)
SELECT pg_temp.u(n), 'H9B-C' || n, 'teacher'::public.app_role,
       'Cand', 'N' || n,
       CASE WHEN n % 13 = 0 THEN 'disabled' ELSE 'pending_kyc' END::public.account_status,
       CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       now() - pg_catalog.make_interval(mins => n)
  FROM generate_series(1, 80) n;
-- 1..60 : candidats enseignants ; 61..80 : aucune candidature.
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, etape, issue, etat,
                                 pays_residence, recue_le, derniere_activite, reference)
SELECT pg_temp.u(n, 'cand'),
       'enseignant',
       pg_temp.u(n),
       CASE WHEN n % 3 = 0 THEN 'female' ELSE 'male' END::public.gender,   -- pas toujours le genre du profil
       'Cand N' || n, 'lien_public',
       (ARRAY['confirmee', 'verifications', 'prequalification', 'recue', 'invitee'])[1 + n % 5],
       CASE WHEN n % 17 = 0 THEN 'retiree' WHEN n % 19 = 0 THEN 'refusee' ELSE 'en_cours' END,
       CASE (1 + n % 5) WHEN 2 THEN 'en_examen' WHEN 3 THEN 'a_completer' ELSE NULL END,
       'FR', now(), now(), 'CAND-' || (50000 + n)
  FROM generate_series(1, 60) n;


CREATE TEMP TABLE resultats(qui text, etat text, appel text, avant jsonb, apres jsonb, erreur_avant text,
                            erreur_apres text);

-- L'ancien corps de public.indicateurs_admin (production, 18/12/2026).
CREATE FUNCTION pg_temp.indicateurs_avant()
RETURNS TABLE(dossiers_en_attente integer, foyers_sans_enseignant integer, rapports_manquants integer, incidents_24h integer, comptes_echus integer, demandes_en_attente integer)
LANGUAGE plpgsql SET search_path TO '' AS $function$
begin
  if NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) then
    raise exception 'centre de commande reserve a l''administration';
  end if;
  return query
  select
    (select count(*)::int from public.profiles p
      where p.deleted_at is null
        and p.account_status = 'pending_kyc'
        and (p.id NOT IN (SELECT c0.profile_id FROM public.candidatures c0
                               WHERE c0.etape <> 'confirmee' AND c0.profile_id IS NOT NULL)
                   OR NOT app_private.compte_candidat_hors_portee(p.id))
        and (private.candidature_permet_depot_piece(p.id)
             or exists (
               select 1 from public.kyc_documents k
                where k.profile_id = p.id
                  and k.status = 'pending'
                  and k.deleted_at is null
                  and ((select public.kyc_super_admin_exception_active())
                       or k.gender = (select r.gender from public.profiles r
                                       where r.id = auth.uid() and r.deleted_at is null))))),
    (select count(distinct p.household_id)::int
       from public.profiles p
      where p.role = 'student' and p.deleted_at is null
        and p.account_status in ('active', 'provisional_active')
        and not exists (
          select 1 from public.teacher_student_assignments a
          where a.student_id = p.id and a.ended_at is null)),
    (select count(*)::int from public.sessions s
      where s.status = 'ended' and s.deleted_at is null
        and not exists (
          select 1 from public.lesson_reports r
          where r.session_id = s.id and r.deleted_at is null)),
    (select count(*)::int from public.sessions s
      where s.deleted_at is null
        and s.status in ('tech_failure', 'teacher_absent', 'student_absent')
        and s.updated_at > now() - interval '24 hours'),
    (select count(*)::int
       from public.households hh
       join private.ge_familles_etats(private.ge_jour()) e on e.foyer_id = hh.id
       join public.profiles t on t.id = e.titulaire_id and t.deleted_at is null
      where hh.deleted_at is null
        and not exists (select 1 from private.comptes_officiels o where o.profile_id = t.id)
        and private.ge_acces_echu(t.id)),
    (select count(*)::int from public.matching_requests m
      where m.status = 'pending');
end;
$function$;

-- L'ancien corps de public.dossiers_en_attente (production, 18/12/2026).
CREATE FUNCTION pg_temp.dossiers_avant()
RETURNS TABLE(profile_id uuid, immutable_id text, first_name text, last_name text, role public.app_role, account_status public.account_status, inscrit_le timestamp with time zone, document_id uuid, doc_type text, document_gender public.gender, object_key text, depose_le timestamp with time zone, etat_piece text)
LANGUAGE plpgsql SET search_path TO '' AS $function$
DECLARE
  v_en_attente integer;
BEGIN
  IF NOT coalesce(
    public.app_role() = 'admin' AND public.app_account_valid(),
    false
  ) THEN
    RAISE EXCEPTION 'validation des dossiers reservee a l''administration';
  END IF;

  SELECT count(*) INTO v_en_attente
  FROM public.kyc_documents k
  WHERE k.status = 'pending' AND k.deleted_at IS NULL;

  IF v_en_attente = 0 THEN
    RETURN QUERY
      SELECT
        p.id, p.immutable_id, p.first_name, p.last_name, p.role,
        p.account_status, p.created_at,
        NULL::uuid, NULL::text, NULL::public.gender, NULL::text,
        NULL::timestamptz,
        'aucune'::text
      FROM public.profiles p
      WHERE p.deleted_at IS NULL
        AND p.account_status = 'pending_kyc'
        AND (p.id NOT IN (SELECT c0.profile_id FROM public.candidatures c0
                               WHERE c0.etape <> 'confirmee' AND c0.profile_id IS NOT NULL)
                   OR NOT app_private.compte_candidat_hors_portee(p.id))
        AND private.candidature_permet_depot_piece(p.id)
      ORDER BY p.created_at ASC;
    RETURN;
  END IF;

  RETURN QUERY
    WITH visibles AS (
      SELECT k.*
      FROM public.read_kyc_documents() k
      WHERE k.status = 'pending'
    )
    SELECT
      p.id, p.immutable_id, p.first_name, p.last_name, p.role,
      p.account_status, p.created_at,
      v.id, v.doc_type, v.gender, v.object_key, v.created_at,
      CASE
        WHEN v.id IS NOT NULL THEN 'a_verifier'
        WHEN EXISTS (
          SELECT 1 FROM public.kyc_documents k2
          WHERE k2.profile_id = p.id
            AND k2.status = 'pending'
            AND k2.deleted_at IS NULL
        ) THEN 'non_visible'
        ELSE 'aucune'
      END::text
    FROM public.profiles p
    LEFT JOIN visibles v ON v.profile_id = p.id
    WHERE p.deleted_at IS NULL
      AND (p.account_status = 'pending_kyc' OR v.id IS NOT NULL)
      AND (p.id NOT IN (SELECT c0.profile_id FROM public.candidatures c0
                             WHERE c0.etape <> 'confirmee' AND c0.profile_id IS NOT NULL)
                 OR NOT app_private.compte_candidat_hors_portee(p.id))
      AND (v.id IS NOT NULL OR private.candidature_permet_depot_piece(p.id))
    ORDER BY coalesce(v.created_at, p.created_at) ASC;
END;
$function$;

CREATE TEMP TABLE appelants(qui text, id uuid, role text);
INSERT INTO appelants VALUES
 ('a1 super homme', pg_temp.u(1, 'a'), 'admin'),
 ('a2 direction femme', pg_temp.u(2, 'a'), 'admin'),
 ('a3 direction homme', pg_temp.u(3, 'a'), 'admin'),
 ('a4 direction sans genre', pg_temp.u(4, 'a'), 'admin'),
 ('t5 comptable', pg_temp.u(5, 'a'), 'accountant'),
 ('a6 desactivee', pg_temp.u(6, 'a'), 'admin');

CREATE FUNCTION pg_temp.essai(p_qui text, p_etat text, p_appel text, p_avant text, p_apres text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_avant jsonb; v_apres jsonb; e_avant text; e_apres text;
BEGIN
  BEGIN EXECUTE 'SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x)), ''[]'') FROM ' || p_avant || ' x' INTO v_avant;
  EXCEPTION WHEN OTHERS THEN e_avant := SQLSTATE || ' ' || SQLERRM; END;
  BEGIN EXECUTE 'SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x)), ''[]'') FROM ' || p_apres || ' x' INTO v_apres;
  EXCEPTION WHEN OTHERS THEN e_apres := SQLSTATE || ' ' || SQLERRM; END;
  INSERT INTO resultats VALUES (p_qui, p_etat, p_appel, v_avant, v_apres, e_avant, e_apres);
END $$;

CREATE FUNCTION pg_temp.tous(p_etat text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE c record;
BEGIN
  FOR c IN SELECT * FROM appelants ORDER BY qui LOOP
    PERFORM pg_temp.qui(c.id, c.role);
    PERFORM pg_temp.essai(c.qui, p_etat, 'indicateurs', 'pg_temp.indicateurs_avant()', 'public.indicateurs_admin()');
    PERFORM pg_temp.essai(c.qui, p_etat, 'dossiers', 'pg_temp.dossiers_avant()', 'public.dossiers_en_attente()');
  END LOOP;
END $$;

-- Etat 1 : aucun document en attente (documents approuves seulement). Les declencheurs de depot sont coupes le temps
-- de poser les pieces (la regle de salle ne regarde pas ces lectures).
SET LOCAL session_replication_role = replica;
INSERT INTO public.kyc_documents (profile_id, doc_type, gender, object_key, status)
SELECT pg_temp.u(n), 'passport', CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       'kyc/h9bis/' || n || '.jpg', 'approved'
  FROM generate_series(1, 20) n;
RESET session_replication_role;
SELECT pg_temp.tous('file vide');

SET LOCAL session_replication_role = replica;
-- Etat 2 : des documents en attente, des deux genres, certains supprimes, certains sur des comptes deja actifs.
UPDATE public.kyc_documents SET status = 'pending' WHERE profile_id IN (SELECT pg_temp.u(n) FROM generate_series(1, 20) n WHERE n % 2 = 1);
INSERT INTO public.kyc_documents (profile_id, doc_type, gender, object_key, status, deleted_at)
SELECT pg_temp.u(n), 'passport', 'male', 'kyc/h9bis/del' || n || '.jpg', 'pending', now()
  FROM generate_series(30, 33) n;
INSERT INTO public.kyc_documents (profile_id, doc_type, gender, object_key, status)
SELECT pg_temp.u(n), 'passport', CASE WHEN n % 2 = 0 THEN 'male' ELSE 'female' END::public.gender,
       'kyc/h9bis/p' || n || '.jpg', 'pending'
  FROM generate_series(34, 56) n;
-- Des dates toutes distinctes : la file est triee par date, et deux dates egales n'ont pas d'ordre garanti.
UPDATE public.kyc_documents k SET created_at = now() - pg_catalog.make_interval(secs => r.rn)
  FROM (SELECT id, pg_catalog.row_number() OVER (ORDER BY object_key) AS rn FROM public.kyc_documents) r
 WHERE r.id = k.id;
RESET session_replication_role;
SELECT pg_temp.tous('file pleine');

\o
DO $verdict$
DECLARE
  v record;
BEGIN
  FOR v IN SELECT * FROM resultats LOOP
    IF v.avant::text IS DISTINCT FROM v.apres::text OR v.erreur_avant IS DISTINCT FROM v.erreur_apres THEN
      RAISE EXCEPTION 'H9-BIS ROUGE : % / % / % : avant % (%), apres % (%)',
        v.qui, v.etat, v.appel, pg_catalog.left(v.avant::text, 300), v.erreur_avant, pg_catalog.left(v.apres::text, 300), v.erreur_apres;
    END IF;
  END LOOP;
  -- Le jeu n'est pas vide : la file rend des comptes, differents d'un lecteur a l'autre, et l'etat plein les montre.
  IF (SELECT pg_catalog.jsonb_array_length(r.apres) FROM resultats r
       WHERE r.qui = 'a1 super homme' AND r.etat = 'file vide' AND r.appel = 'dossiers') < 10 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : jeu trop maigre (file vide, super)';
  END IF;
  IF (SELECT pg_catalog.count(DISTINCT r.apres::text) FROM resultats r WHERE r.appel = 'dossiers'
       AND r.etat = 'file vide' AND r.qui IN ('a1 super homme', 'a2 direction femme', 'a3 direction homme')) < 3 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : la portee par genre ne change rien aux files (jeu trop pauvre)';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM resultats r WHERE r.etat = 'file pleine' AND r.appel = 'dossiers'
                  AND r.apres::text LIKE '%"a_verifier"%' AND r.apres::text LIKE '%"non_visible"%') THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : la file pleine ne montre pas les deux etats de piece';
  END IF;
  IF (SELECT pg_catalog.count(DISTINCT (r.apres -> 0 ->> 'dossiers_en_attente')) FROM resultats r
       WHERE r.appel = 'indicateurs' AND r.etat = 'file pleine' AND r.erreur_apres IS NULL) < 2 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : les compteurs ne different pas d''un lecteur a l''autre';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM resultats WHERE erreur_apres IS NOT NULL) < 6 THEN
    RAISE EXCEPTION 'H9-BIS ROUGE : les refus (enseignant, compte desactive) n''ont pas ete essayes';
  END IF;
  RAISE NOTICE 'H9-BIS OK : % appels identiques avant et apres', (SELECT pg_catalog.count(*) FROM resultats);
END $verdict$;

DO $droits$
DECLARE
  f regprocedure;
BEGIN
  FOREACH f IN ARRAY ARRAY['public.indicateurs_admin()'::regprocedure, 'public.dossiers_en_attente()'::regprocedure] LOOP
    IF NOT pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('public', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H9-BIS ROUGE : droits EXECUTE de %', f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = f AND p.prosecdef AND p.provolatile = 'v'
                     AND p.proconfig = ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'H9-BIS ROUGE : % : SECURITY DEFINER, VOLATILE ou search_path modifies', f;
    END IF;
    IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p WHERE p.oid = f), 'H9-BIS') = 0 THEN
      RAISE EXCEPTION 'H9-BIS ROUGE : % porte encore l''ancien corps', f;
    END IF;
  END LOOP;
  RAISE NOTICE 'H9-BIS OK : droits des deux fonctions';
END $droits$;

ROLLBACK;
