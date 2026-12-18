-- H10-BIS (18/12/2026) : la case « Dossiers a valider » du tableau de bord ne compte que ce que le parcours des
-- candidats ne compte pas deja (migration 20261218300000_h10bis_tableau).
-- Ce qui est prouve, sur des donnees fabriquees, pour une direction super-administrateur, une direction de chaque
-- genre, une direction sans genre, un comptable et un compte desactive :
--   1. public.dossiers_a_valider() rend exactement les pieces attendues (enseignants sans candidature, pieces en
--      attente vivantes, visibles du lecteur), une ligne par piece, de la plus ancienne a la plus recente ;
--   2. aucun candidat n'y est : ni ceux sans piece (« Entretien a planifier »), ni leurs pieces (« Piece d'identite a
--      valider », attentes_recrutement), ni les candidatures closes ;
--   3. public.indicateurs_direction() compte les memes personnes (meme nombre que la page, une personne une fois), et
--      ses trois autres compteurs sont ceux de public.indicateurs_admin() ;
--   4. public.dossiers_en_attente() garde les candidats (la revue d'une piece sur le dossier du candidat la lit) ;
--   5. les refus (comptable, compte desactive, lecteur sans genre) ; aucune ligne de journal quand rien n'attend ;
--   6. les droits et attributs des trois fonctions creees.
-- A rejouer sur une base NEUVE apres toutes les migrations ; tout se passe dans une transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.u(p integer, k text DEFAULT 'c') RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e9000000-0000-4000-8000-' || pg_catalog.substr(pg_catalog.md5(k || p::text), 1, 12))::uuid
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
SELECT pg_temp.u(n, 'a'), 'h10bis-a' || n || '@test.invalid' FROM generate_series(1, 6) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES
 (pg_temp.u(1, 'a'), 'H10B-A1', 'admin', 'Dir', 'Super', 'active', 'male'),
 (pg_temp.u(2, 'a'), 'H10B-A2', 'admin', 'Dir', 'Femme', 'active', 'female'),
 (pg_temp.u(3, 'a'), 'H10B-A3', 'admin', 'Dir', 'Homme', 'active', 'male'),
 (pg_temp.u(4, 'a'), 'H10B-A4', 'admin', 'Dir', 'SansGenre', 'active', NULL),
 (pg_temp.u(5, 'a'), 'H10B-T5', 'accountant', 'Comp', 'Table', 'active', 'female'),
 (pg_temp.u(6, 'a'), 'H10B-A6', 'admin', 'Dir', 'Desactivee', 'disabled', 'female');
INSERT INTO private.super_admin_kyc (profile_id) VALUES (pg_temp.u(1, 'a'));
INSERT INTO public.app_config (key, value) VALUES ('kyc_exception_super_admin', 'true'::jsonb)
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- Les comptes :
--   1..10  candidats en cours, sans piece (« Entretien a planifier ») ;
--  11..16  candidats en cours, piece en attente (« Piece d'identite a valider ») ;
--  17..20  candidatures closes (refusees, retirees), piece en attente ;
--  21..28  enseignants sans candidature, piece en attente : LA FILE (21 a deux pieces) ;
--      29  enseignant sans candidature, piece approuvee ;
--      30  enseignant sans candidature, piece en attente supprimee ;
--      31  enseignant supprime, piece en attente ;
--      32  controleur sans candidature, piece en attente (hors de la file des enseignants, comme l'ecran).
INSERT INTO auth.users (id, email)
SELECT pg_temp.u(n), 'h10bis-c' || n || '@test.invalid' FROM generate_series(1, 32) n;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender, created_at,
                             deleted_at)
SELECT pg_temp.u(n), 'H10B-C' || n,
       CASE WHEN n = 32 THEN 'controller' ELSE 'teacher' END::public.app_role,
       'Ens', 'N' || n,
       'pending_kyc'::public.account_status,
       CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       now() - pg_catalog.make_interval(mins => n),
       CASE WHEN n = 31 THEN now() END
  FROM generate_series(1, 32) n;
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, etape, issue, etat,
                                 pays_residence, recue_le, derniere_activite, reference)
SELECT pg_temp.u(n, 'cand'), 'enseignant', pg_temp.u(n),
       CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       'Ens N' || n, 'lien_public',
       CASE WHEN n <= 10 THEN 'verifications' ELSE 'prequalification' END,
       CASE WHEN n IN (17, 18) THEN 'refusee' WHEN n IN (19, 20) THEN 'retiree' ELSE 'en_cours' END,
       CASE WHEN n <= 10 THEN 'entretien_a_planifier' WHEN n % 3 = 0 THEN 'a_completer' ELSE 'en_examen' END,
       'FR', now(), now(), 'CAND-' || (61000 + n)
  FROM generate_series(1, 20) n;

-- Les pieces (declencheurs de depot coupes le temps de les poser), avec des dates toutes distinctes : la file est
-- triee par date, et deux dates egales n'ont pas d'ordre garanti. Deux comptes deja actifs (une piece peut attendre
-- sur un compte actif), sans les contrats qu'une activation demande (declencheurs coupes aussi).
SET LOCAL session_replication_role = replica;
UPDATE public.profiles SET account_status = 'active' WHERE id IN (pg_temp.u(25), pg_temp.u(29));
INSERT INTO public.kyc_documents (profile_id, doc_type, gender, object_key, status, deleted_at, created_at)
SELECT pg_temp.u(n), 'passport',
       CASE WHEN n % 2 = 0 THEN 'female' ELSE 'male' END::public.gender,
       'kyc/h10bis/' || n || '.jpg',
       CASE WHEN n = 29 THEN 'approved' ELSE 'pending' END::public.kyc_doc_status,
       CASE WHEN n = 30 THEN now() END,
       now() - pg_catalog.make_interval(hours => 100 - n)
  FROM generate_series(11, 32) n;
INSERT INTO public.kyc_documents (profile_id, doc_type, gender, object_key, status, created_at)
VALUES (pg_temp.u(21), 'id_card', 'male', 'kyc/h10bis/21-bis.jpg', 'pending', now() - interval '1 hour');
RESET session_replication_role;

CREATE TEMP TABLE resultats(qui text, etat text, appel text, valeur jsonb, erreur text, journal integer);

CREATE TEMP TABLE appelants(qui text, id uuid, role text, super boolean, genre public.gender);
INSERT INTO appelants VALUES
 ('a1 super homme', pg_temp.u(1, 'a'), 'admin', true, 'male'),
 ('a2 direction femme', pg_temp.u(2, 'a'), 'admin', false, 'female'),
 ('a3 direction homme', pg_temp.u(3, 'a'), 'admin', false, 'male'),
 ('a4 direction sans genre', pg_temp.u(4, 'a'), 'admin', false, NULL),
 ('t5 comptable', pg_temp.u(5, 'a'), 'accountant', false, 'female'),
 ('a6 desactivee', pg_temp.u(6, 'a'), 'admin', false, 'female');

CREATE FUNCTION pg_temp.essai(p_qui text, p_etat text, p_appel text, p_source text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v jsonb; e text; avant integer;
BEGIN
  SELECT pg_catalog.count(*) INTO avant FROM public.audit_logs;
  BEGIN EXECUTE 'SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x)), ''[]'') FROM ' || p_source || ' x' INTO v;
  EXCEPTION WHEN OTHERS THEN e := SQLSTATE || ' ' || SQLERRM; END;
  INSERT INTO resultats VALUES (p_qui, p_etat, p_appel, v, e,
    (SELECT pg_catalog.count(*) FROM public.audit_logs) - avant);
END $$;

CREATE FUNCTION pg_temp.tous(p_etat text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE c record;
BEGIN
  FOR c IN SELECT * FROM appelants ORDER BY qui LOOP
    -- L'attendu, lu directement dans les tables : les pieces en attente vivantes des enseignants 21..28, visibles du
    -- lecteur, de la plus ancienne a la plus recente.
    INSERT INTO resultats (qui, etat, appel, valeur)
    SELECT c.qui, p_etat, 'attendu', coalesce(pg_catalog.jsonb_agg(k.id ORDER BY k.created_at, k.id), '[]')
      FROM public.kyc_documents k
     WHERE k.profile_id IN (SELECT pg_temp.u(n) FROM generate_series(21, 28) n)
       AND k.status = 'pending' AND k.deleted_at IS NULL
       AND (c.super OR k.gender = c.genre);
    PERFORM pg_temp.qui(c.id, c.role);
    PERFORM pg_temp.essai(c.qui, p_etat, 'file', 'public.dossiers_a_valider()');
    PERFORM pg_temp.essai(c.qui, p_etat, 'compteurs', 'public.indicateurs_direction()');
    PERFORM pg_temp.essai(c.qui, p_etat, 'anciens', 'public.indicateurs_admin()');
    PERFORM pg_temp.essai(c.qui, p_etat, 'revue', 'public.dossiers_en_attente()');
    IF c.role = 'admin' AND (c.super OR c.genre IS NOT NULL) THEN
      PERFORM pg_temp.essai(c.qui, p_etat, 'parcours', '(SELECT public.attentes_recrutement() AS a) s');
    END IF;
  END LOOP;
END $$;

SELECT pg_temp.tous('file pleine');

-- Les pieces de femmes de la file decidees : il ne reste que des pieces d'hommes hors du parcours.
SET LOCAL session_replication_role = replica;
UPDATE public.kyc_documents SET status = 'approved'
 WHERE profile_id IN (SELECT pg_temp.u(n) FROM generate_series(21, 28) n) AND gender = 'female';
RESET session_replication_role;
SELECT pg_temp.tous('hommes seulement');

-- Toutes les pieces de la file decidees : plus rien hors du parcours.
SET LOCAL session_replication_role = replica;
UPDATE public.kyc_documents SET status = 'approved'
 WHERE profile_id IN (SELECT pg_temp.u(n) FROM generate_series(21, 28) n);
RESET session_replication_role;
SELECT pg_temp.tous('file vide');

\o
DO $verdict$
DECLARE
  c record;
  v_attendu jsonb;
  v_file jsonb;
  v_compteurs jsonb;
  v_anciens jsonb;
  v_revue jsonb;
  v_parcours jsonb;
  v_erreur text;
BEGIN
  FOR c IN SELECT * FROM appelants WHERE qui IN ('a1 super homme', 'a2 direction femme', 'a3 direction homme') LOOP
    -- 1. La file : les pieces attendues, dans l'ordre, une ligne par piece.
    SELECT r.valeur INTO v_attendu FROM resultats r
     WHERE r.qui = c.qui AND r.etat = 'file pleine' AND r.appel = 'attendu';
    IF pg_catalog.jsonb_array_length(v_attendu) = 0 THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : jeu trop maigre (aucune piece attendue)', c.qui;
    END IF;
    SELECT r.valeur INTO v_file FROM resultats r WHERE r.qui = c.qui AND r.etat = 'file pleine' AND r.appel = 'file';
    IF v_file IS NULL THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : la file ne se lit pas (%)', c.qui,
        (SELECT r.erreur FROM resultats r WHERE r.qui = c.qui AND r.etat = 'file pleine' AND r.appel = 'file');
    END IF;
    IF (SELECT coalesce(pg_catalog.jsonb_agg(x ->> 'document_id'), '[]') FROM pg_catalog.jsonb_array_elements(v_file) x)::text
       IS DISTINCT FROM (SELECT coalesce(pg_catalog.jsonb_agg(y #>> '{}'), '[]') FROM pg_catalog.jsonb_array_elements(v_attendu) y)::text THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : la file % differe de l''attendu %', c.qui, v_file, v_attendu;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_file) x
                WHERE x ->> 'etat_piece' <> 'a_verifier' OR x ->> 'role' <> 'teacher') THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : une ligne n''est pas une piece d''enseignant a verifier', c.qui;
    END IF;
    -- 2. Aucun candidat dans la file.
    IF EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_file) x
                JOIN public.candidatures ca ON ca.profile_id = (x ->> 'profile_id')::uuid) THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : un candidat est encore compte dans la file', c.qui;
    END IF;
    -- 3. Le compteur : les personnes de la file ; les trois autres, ceux d'indicateurs_admin().
    SELECT r.valeur -> 0 INTO v_compteurs FROM resultats r
     WHERE r.qui = c.qui AND r.etat = 'file pleine' AND r.appel = 'compteurs';
    SELECT r.valeur -> 0 INTO v_anciens FROM resultats r
     WHERE r.qui = c.qui AND r.etat = 'file pleine' AND r.appel = 'anciens';
    IF (v_compteurs ->> 'dossiers_a_valider')::integer IS DISTINCT FROM
       (SELECT pg_catalog.count(DISTINCT x ->> 'profile_id')::integer FROM pg_catalog.jsonb_array_elements(v_file) x) THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : le compteur % n''est pas le nombre de personnes de la file', c.qui, v_compteurs;
    END IF;
    IF (v_compteurs - 'dossiers_a_valider')::text IS DISTINCT FROM
       (v_anciens - 'dossiers_en_attente' - 'foyers_sans_enseignant' - 'demandes_en_attente')::text THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : compteurs recopies differents : % / %', c.qui, v_compteurs, v_anciens;
    END IF;
    -- 4. La revue d'une piece sur le dossier d'un candidat lit toujours sa piece dans dossiers_en_attente().
    SELECT r.valeur INTO v_revue FROM resultats r WHERE r.qui = c.qui AND r.etat = 'file pleine' AND r.appel = 'revue';
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_revue) x
                    WHERE (x ->> 'profile_id')::uuid IN (SELECT pg_temp.u(n) FROM generate_series(11, 16) n)
                      AND x ->> 'etat_piece' = 'a_verifier') THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : la piece d''un candidat n''est plus dans dossiers_en_attente()', c.qui;
    END IF;
  END LOOP;

  -- Les nombres du super-administrateur : 9 pieces, 8 personnes ; la piece du controleur, celles des candidats, la
  -- supprimee, l'approuvee et celle du compte supprime n'y sont pas.
  SELECT r.valeur INTO v_file FROM resultats r WHERE r.qui = 'a1 super homme' AND r.etat = 'file pleine' AND r.appel = 'file';
  SELECT r.valeur -> 0 INTO v_compteurs FROM resultats r
   WHERE r.qui = 'a1 super homme' AND r.etat = 'file pleine' AND r.appel = 'compteurs';
  IF pg_catalog.jsonb_array_length(v_file) <> 9 OR (v_compteurs ->> 'dossiers_a_valider')::integer <> 8 THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : super : % pieces, % personnes (attendu 9 et 8)',
      pg_catalog.jsonb_array_length(v_file), v_compteurs ->> 'dossiers_a_valider';
  END IF;
  -- Le parcours compte les pieces des candidatures en cours (11..16), l'ancienne file comptait tout (et plus).
  SELECT r.valeur -> 0 -> 'a' INTO v_parcours FROM resultats r
   WHERE r.qui = 'a1 super homme' AND r.etat = 'file pleine' AND r.appel = 'parcours';
  IF (v_parcours #>> '{pieceAValider,nombre}')::integer <> 6 THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : le parcours compte % pieces (attendu 6)', v_parcours #>> '{pieceAValider,nombre}';
  END IF;
  SELECT r.valeur -> 0 INTO v_anciens FROM resultats r
   WHERE r.qui = 'a1 super homme' AND r.etat = 'file pleine' AND r.appel = 'anciens';
  IF (v_anciens ->> 'dossiers_en_attente')::integer <= 8 THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : jeu trop maigre : l''ancien compteur (%) ne recoupait pas le parcours',
      v_anciens ->> 'dossiers_en_attente';
  END IF;
  -- La portee de genre change la file.
  IF (SELECT pg_catalog.count(DISTINCT r.valeur::text) FROM resultats r
       WHERE r.etat = 'file pleine' AND r.appel = 'file'
         AND r.qui IN ('a1 super homme', 'a2 direction femme', 'a3 direction homme')) < 3 THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : la portee par genre ne change rien a la file';
  END IF;

  -- 5. Refus. Le comptable et le compte desactive : les deux fonctions refusent.
  IF (SELECT pg_catalog.count(*) FROM resultats r
       WHERE r.qui IN ('t5 comptable', 'a6 desactivee') AND r.appel IN ('file', 'compteurs') AND r.erreur IS NULL) > 0 THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : un compte sans droit lit la file ou les compteurs';
  END IF;
  -- Le lecteur sans genre : la file refuse (comme dossiers_en_attente), le compteur ne voit rien.
  SELECT r.erreur INTO v_erreur FROM resultats r
   WHERE r.qui = 'a4 direction sans genre' AND r.etat = 'file pleine' AND r.appel = 'file';
  IF v_erreur IS NULL OR pg_catalog.strpos(v_erreur, 'genre du lecteur inconnu') = 0 THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : lecteur sans genre : la file ne dit pas « genre du lecteur inconnu » (%)', v_erreur;
  END IF;
  IF (SELECT (r.valeur -> 0 ->> 'dossiers_a_valider')::integer FROM resultats r
       WHERE r.qui = 'a4 direction sans genre' AND r.etat = 'file pleine' AND r.appel = 'compteurs') <> 0 THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : lecteur sans genre : le compteur voit des pieces';
  END IF;

  -- File vide : rien pour personne, zero partout, et aucune ligne de journal ; pleine, la lecture est journalisee.
  IF EXISTS (SELECT 1 FROM resultats r WHERE r.etat = 'file vide' AND r.appel = 'file'
              AND r.qui NOT IN ('t5 comptable', 'a6 desactivee')
              AND (r.erreur IS NOT NULL OR r.valeur <> '[]'::jsonb OR r.journal <> 0)) THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : file vide : une ligne, une erreur ou un journal';
  END IF;
  IF EXISTS (SELECT 1 FROM resultats r WHERE r.etat = 'file vide' AND r.appel = 'compteurs'
              AND r.qui NOT IN ('t5 comptable', 'a6 desactivee')
              AND (r.valeur -> 0 ->> 'dossiers_a_valider')::integer <> 0) THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : file vide : un compteur non nul';
  END IF;
  -- Rien de visible pour ce lecteur (une direction femme, des pieces d'hommes seulement) : rien, et rien n'est lu.
  IF NOT EXISTS (SELECT 1 FROM resultats r WHERE r.qui = 'a2 direction femme' AND r.etat = 'hommes seulement'
                  AND r.appel = 'file' AND r.erreur IS NULL AND r.valeur = '[]'::jsonb AND r.journal = 0)
     OR NOT EXISTS (SELECT 1 FROM resultats r WHERE r.qui = 'a3 direction homme' AND r.etat = 'hommes seulement'
                  AND r.appel = 'file' AND pg_catalog.jsonb_array_length(r.valeur) = 5 AND r.journal >= 1) THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : pieces d''hommes seulement : la file d''une direction femme ou homme est fausse';
  END IF;
  IF (SELECT r.journal FROM resultats r WHERE r.qui = 'a1 super homme' AND r.etat = 'file pleine' AND r.appel = 'file') < 1 THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : la lecture des pieces n''est pas journalisee';
  END IF;
  IF EXISTS (SELECT 1 FROM resultats r WHERE r.appel = 'compteurs' AND r.journal <> 0) THEN
    RAISE EXCEPTION 'H10-BIS ROUGE : le compteur ecrit au journal';
  END IF;
  RAISE NOTICE 'H10-BIS OK : % appels verifies', (SELECT pg_catalog.count(*) FROM resultats);
END $verdict$;

DO $droits$
DECLARE
  v record;
  p pg_catalog.pg_proc%ROWTYPE;
BEGIN
  FOR v IN SELECT * FROM (VALUES
      ('public.dossiers_a_valider()', true, 'v'),
      ('public.indicateurs_direction()', true, 's'),
      ('private.h10bis_pieces_hors_parcours(boolean,public.gender)', false, 's')
    ) AS t(sig, ouverte, volatilite) LOOP
    SELECT * INTO p FROM pg_catalog.pg_proc x WHERE x.oid = pg_catalog.to_regprocedure(v.sig);
    IF p.oid IS NULL THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % absente', v.sig;
    END IF;
    IF pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE') IS DISTINCT FROM v.ouverte
       OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('public', p.oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', p.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : droits EXECUTE de %', v.sig;
    END IF;
    IF NOT p.prosecdef OR p.provolatile::text <> v.volatilite OR p.proconfig IS DISTINCT FROM ARRAY['search_path=""']
       OR p.proowner <> 'postgres'::regrole THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : SECURITY DEFINER, volatilite, search_path ou proprietaire', v.sig;
    END IF;
    IF v.ouverte AND pg_catalog.strpos(pg_catalog.obj_description(p.oid, 'pg_proc'),
         'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p.oid))) = 0 THEN
      RAISE EXCEPTION 'H10-BIS ROUGE : % : empreinte F86 absente ou perimee', v.sig;
    END IF;
  END LOOP;
  RAISE NOTICE 'H10-BIS OK : droits des trois fonctions';
END $droits$;

ROLLBACK;
