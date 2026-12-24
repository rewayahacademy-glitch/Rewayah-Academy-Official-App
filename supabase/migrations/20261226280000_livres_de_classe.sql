-- SUPPORTS-BIBLIOTHEQUE (directeur, 23/12/2026) : les livres de classe dans la
-- Bibliotheque.
--
--   « les supports doivent etre en ligne illico [...] normalement on clique sur
--   une couverture et c'est ouvert » ; un seul livre « Apprendre a lire »
--   (pilote, 23/12/2026, 22 h 21, d'apres la commande du 13/11).
--
-- Ce que fait ce fichier : cinq documents de plus dans le rayon « Documents des
-- cours », un par livre. **Tous fermes** (`admin`) : la direction seule les voit,
-- les ouvre depuis leur fiche (« Ouvrir le livre »), puis choisit qui peut les
-- voir, livre par livre. Un livre retenu reste invisible des autres.
--
-- Ce qu'il ne fait pas : il ne change aucune fonction, aucune politique, aucun
-- droit, aucun document existant. Une table : aucune. Une fonction neuve,
-- interne, qui ne sert qu'a semer (comme `app_private.library_semer_coran`).
-- Aucune donnee de personne.
--
-- Aucun fichier : les pages sont dans l'application (`web/livres/`), comme
-- celles du Coran. Les identifiants sont ceux que l'application connait
-- (`lib/core/livres_classe/livre_classe.dart`) : c'est cette ligne-ci qui dit si
-- une personne a le droit de voir le livre.
--
-- Lecteurs recenses : `bibliotheque_catalogue_lecteur`, `bibliotheque_planche`,
-- la fiche de la direction. Aucun ne suppose un fichier (le Coran n'en a pas non
-- plus).
--
-- A installer APRES le deploiement de l'application qui sait ouvrir ces livres :
-- avant, un compte de la direction verrait cinq fiches sans page a ouvrir.
--
-- Rejouable : la fonction est la meme, et un livre deja la n'est ni repris ni
-- modifie (ni son nom, ni qui peut le voir).

CREATE OR REPLACE FUNCTION app_private.library_semer_livres_classe()
RETURNS integer
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $function$
DECLARE
  v_admin uuid;
  v_version uuid;
  v_livre record;
  v_n integer := 0;
BEGIN
  -- La publication d'une version exige un utilisateur, et la revue de ses droits
  -- un reviseur : le meme compte de direction que pour le Coran.
  SELECT p.id INTO v_admin FROM public.profiles p
   WHERE p.role::text = 'admin' AND p.account_status::text = 'active'
   ORDER BY p.id LIMIT 1;
  IF v_admin IS NULL THEN
    RAISE NOTICE 'SUPPORTS-BIBLIOTHEQUE : livres pas semes (aucun compte direction actif). Rappeler app_private.library_semer_livres_classe() ensuite.';
    RETURN 0;
  END IF;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', v_admin::text, true);

  FOR v_livre IN
    SELECT * FROM (VALUES
      ('c1a55e00-0000-4000-8000-000000000001'::uuid, 1,
       'Juz ''Amma en grands mots', 'Juz ''Amma', 'ar', 'hafs',
       'Al-Fatiha et le dernier juz du Coran, en grands mots, avec peu de lignes par page.',
       'Coran, texte du Mushaf de Médine de l''application, lecture Hafs',
       'Voir « À propos de l''édition » dans le lecteur du Coran',
       'Sources et licences : « À propos de l''édition », dans le lecteur du Coran. Mise en page : Rewayah Academy.'),
      ('c1a55e00-0000-4000-8000-000000000002'::uuid, 2,
       'Apprendre à lire', 'Apprendre à lire', 'fr', 'hafs',
       'Des lettres jusqu''à la lecture dans le Coran, leçon par leçon. Chaque ligne a son numéro.',
       'Livre écrit par Rewayah Academy ; mots et versets du Mushaf de Médine',
       'Rewayah Academy', 'Rewayah Academy'),
      ('c1a55e00-0000-4000-8000-000000000003'::uuid, 3,
       'Les ablutions', 'Les ablutions', 'fr', NULL,
       'Les gestes des ablutions, dans l''ordre : un dessin et une phrase par page.',
       'Livre écrit et dessiné par Rewayah Academy', 'Rewayah Academy', 'Rewayah Academy'),
      ('c1a55e00-0000-4000-8000-000000000004'::uuid, 4,
       'La prière', 'La prière', 'fr', NULL,
       'Les gestes de la prière, dans l''ordre : un dessin, et ce qu''on dit.',
       'Livre écrit et dessiné par Rewayah Academy', 'Rewayah Academy', 'Rewayah Academy'),
      ('c1a55e00-0000-4000-8000-000000000005'::uuid, 5,
       'Les invocations quotidiennes', 'Les invocations', 'fr', NULL,
       'Les paroles de tous les jours, du réveil au coucher : une par page.',
       'Livre écrit et dessiné par Rewayah Academy', 'Rewayah Academy', 'Rewayah Academy')
    ) AS l(id, ordre, titre, titre_court, langue, lecture, description,
           source, titulaire, attribution)
  LOOP
    CONTINUE WHEN EXISTS (
      SELECT 1 FROM public.library_resource r WHERE r.id = v_livre.id);
    INSERT INTO public.library_resource
      (id, title, short_title, resource_type, language, access_policy,
       offline_policy, capabilities, description, rayon, ordre, lecture_coran)
    VALUES
      (v_livre.id, v_livre.titre, v_livre.titre_court,
       'lesson'::public.library_resource_type, v_livre.langue, 'admin',
       'jamais', ARRAY['pageable'], v_livre.description, 'cours', v_livre.ordre,
       v_livre.lecture);
    INSERT INTO public.resource_version (resource_id, numero_version, statut)
    VALUES (v_livre.id, 1, 'brouillon') RETURNING id INTO v_version;
    INSERT INTO public.library_version_rights
      (resource_version_id, source_titre, titulaire, usages, attribution,
       approuve, revu_par, revu_le)
    VALUES
      (v_version, v_livre.source, v_livre.titulaire,
       ARRAY['application', 'classe'], v_livre.attribution,
       true, v_admin, pg_catalog.now());
    UPDATE public.resource_version SET statut = 'publiee' WHERE id = v_version;
    UPDATE public.library_resource SET current_version_id = v_version
     WHERE id = v_livre.id;
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$function$;
REVOKE ALL ON FUNCTION app_private.library_semer_livres_classe()
  FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION app_private.library_semer_livres_classe() IS
  'SUPPORTS-BIBLIOTHEQUE (23/12/2026) : seme les cinq livres de classe, fermes '
  '(access_policy = admin). Idempotent ; rend le nombre de livres ajoutes. '
  'Interne : aucun role de l''application ne l''execute.';

SELECT app_private.library_semer_livres_classe();

DO $postflight$
DECLARE
  v_n integer;
  v_role text;
BEGIN
  SELECT pg_catalog.count(*) INTO v_n FROM public.library_resource r
   WHERE r.id::text LIKE 'c1a55e00-0000-4000-8000-00000000000%';
  IF v_n NOT IN (0, 5) THEN
    RAISE EXCEPTION 'SUPPORTS-BIBLIOTHEQUE : % livres semes, 5 attendus (0 sans compte direction)', v_n;
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.library_resource r
      LEFT JOIN public.resource_version v ON v.id = r.current_version_id
     WHERE r.id::text LIKE 'c1a55e00-0000-4000-8000-00000000000%'
       AND (v.statut IS DISTINCT FROM 'publiee' OR r.rayon <> 'cours')) THEN
    RAISE EXCEPTION 'SUPPORTS-BIBLIOTHEQUE : un livre n''a pas sa version publiee';
  END IF;
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF pg_catalog.has_function_privilege(
         v_role, 'app_private.library_semer_livres_classe()', 'EXECUTE') THEN
      RAISE EXCEPTION 'SUPPORTS-BIBLIOTHEQUE : % peut semer les livres', v_role;
    END IF;
  END LOOP;
END;
$postflight$;
