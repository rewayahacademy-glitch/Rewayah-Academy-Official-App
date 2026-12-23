-- DONNEES-1223, 1 (directeur, 23/12/2026 : « je veux la sécurité, la performance, et la légalité ») : la promesse de la
-- page Confidentialité est tenue. « Pièce d'identité d'un enseignant : 90 jours au plus après la vérification. »
--
-- Ce qui existait : public.kyc_documents.purge_at, posée au dépôt, que rien ne lisait. Aucun fichier n'était effacé.
--
-- LA RÈGLE, écrite une seule fois (private.kyc_piece_echeance) :
--   1. pièce décidée (validée ou refusée) : date de la décision + kyc_retention_days, 90 jours au plus ;
--   2. pièce en attente, la dernière d'une candidature en cours, ou d'un compte sans candidature que la direction doit
--      encore regarder : encore nécessaire, jamais effacée ; la page « Conservation des données » en donne le nombre dès
--      qu'elle attend depuis plus longtemps que la durée réglée ;
--   3. pièce en attente devenue inutile (candidature refusée ou retirée, pièce plus récente, dépôt jamais terminé) :
--      date du dépôt + la même durée ;
--   4. compte effacé (retrait ou demande de suppression traités) : tout de suite ;
--   5. pièce gelée pour un litige (« Une suppression peut être gelée en cas de litige ») : jamais, tant que le gel dure.
-- Un fichier du coffre sans fiche en base (dépôt interrompu) suit la durée depuis son dépôt. La photo et l'avatar d'un
-- compte effacé partent avec lui (règle de 20261018150000, « photo » : seule la clé partait, le fichier restait).
--
-- CE QUI RESTE APRÈS L'EFFACEMENT (CANDIDATURES/SPEC_CONSOLIDEE, 4.1 : « elle efface le fichier et garde la décision ») :
-- le type de pièce, la décision, sa date, et la date de l'effacement (kyc_documents.fichier_efface_le). La clé du
-- fichier est remplacée. Une pièce jamais décidée est aussi retirée du dossier : la personne en redépose une si besoin.
--
-- LE CHEMIN : la tâche de nuit private.effacement_passer() compte et écrit une ligne de private.effacements_passages.
-- Réglage `conservation.effacement_actif` FAUX (valeur de départ) : essai à blanc, elle s'arrête là. VRAI : elle appelle
-- la fonction Edge `effacement-donnees`, qui retire les fichiers par l'API Storage (jamais par SQL : le fichier
-- resterait), puis public.effacement_marquer() note la fiche, seulement si le fichier n'est plus dans le coffre. Un
-- passage interrompu se reprend le lendemain sans dégât.
--
-- CE FICHIER N'EFFACE RIEN À L'INSTALLATION et ne contient aucun mot d'effacement SQL ; aucune ligne existante n'est
-- modifiée. S'installe après 20261226190000 (private.comptes_effaces). Sans pg_cron, pg_net ou coffre (CI, Postgres nu) : rien n'est planifié, aucune erreur.

-- 1. Les colonnes ---------------------------------------------------------------------------------------------------
ALTER TABLE public.kyc_documents
  ADD COLUMN IF NOT EXISTS fichier_efface_le timestamptz,
  ADD COLUMN IF NOT EXISTS effacement_gele_le timestamptz,
  ADD COLUMN IF NOT EXISTS effacement_gele_motif text;
COMMENT ON COLUMN public.kyc_documents.fichier_efface_le IS
  'DONNEES-1223 : le fichier a quitté le coffre à cette date ; la décision reste. Écrite par public.effacement_marquer seulement.';
COMMENT ON COLUMN public.kyc_documents.effacement_gele_le IS
  'DONNEES-1223 : effacement gelé pour un litige (public.geler_effacement_piece).';
COMMENT ON COLUMN public.kyc_documents.purge_at IS
  'Date posée au dépôt. L''échéance réelle est private.kyc_piece_echeance (DONNEES-1223) : la vérification fait courir le délai.';

-- Le déposant n'écrit aucune des trois colonnes : il pourrait sinon soustraire sa pièce à l'effacement.
CREATE OR REPLACE FUNCTION private.kyc_effacement_depot_trg()
RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $function$
BEGIN
  NEW.fichier_efface_le := NULL;
  NEW.effacement_gele_le := NULL;
  NEW.effacement_gele_motif := NULL;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE TRIGGER kyc_documents_effacement_depot
  BEFORE INSERT ON public.kyc_documents
  FOR EACH ROW EXECUTE FUNCTION private.kyc_effacement_depot_trg();

-- 2. Les réglages ---------------------------------------------------------------------------------------------------
INSERT INTO public.app_config (key, value)
VALUES ('conservation.effacement_actif', 'false'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE OR REPLACE FUNCTION private.conservation_reglages_valider()
RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $function$
BEGIN
  IF NEW.key = 'conservation.effacement_actif'
     AND pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'boolean' THEN
    RAISE EXCEPTION 'conservation : vrai ou faux attendu';
  END IF;
  IF NEW.key = 'kyc_retention_days'
     AND NOT coalesce((NEW.value #>> '{}') ~ '^[0-9]{1,2}$' AND (NEW.value #>> '{}')::integer BETWEEN 1 AND 90, false) THEN
    RAISE EXCEPTION 'entre 1 et 90 jours : la page Confidentialité promet 90 jours au plus';
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE TRIGGER app_config_conservation_valide
  BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW WHEN (NEW.key IN ('conservation.effacement_actif', 'kyc_retention_days'))
  EXECUTE FUNCTION private.conservation_reglages_valider();

-- 3. La trace : des nombres, une date, un mode ; aucune donnée personnelle --------------------------------------------
CREATE TABLE IF NOT EXISTS private.effacements_passages (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  passe_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  mode text NOT NULL CHECK (mode IN ('a_blanc', 'reel')),
  pieces_dues integer NOT NULL DEFAULT 0,
  sans_fiche_dus integer NOT NULL DEFAULT 0,
  comptes_effaces_dus integer NOT NULL DEFAULT 0,
  pieces_effacees integer NOT NULL DEFAULT 0,
  autres_effaces integer NOT NULL DEFAULT 0,
  comptes_completes integer NOT NULL DEFAULT 0,
  echecs integer NOT NULL DEFAULT 0,
  fini_le timestamptz,
  note text
);
COMMENT ON TABLE private.effacements_passages IS
  'DONNEES-1223 : un passage de la tâche d''effacement par ligne, en nombres. Aucune personne, aucun nom de fichier.';
ALTER TABLE private.effacements_passages ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.effacements_passages FROM PUBLIC, anon, authenticated, service_role;

-- 4. La règle -------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.kyc_conservation_jours()
RETURNS integer
LANGUAGE sql STABLE SET search_path = '' AS $function$
  SELECT greatest(1, least(coalesce((public.get_config('kyc_retention_days', '90'::jsonb) #>> '{}')::integer, 90), 90));
$function$;

-- NULL : rien à effacer (déjà fait, gelée, ou encore nécessaire).
CREATE OR REPLACE FUNCTION private.kyc_piece_echeance(k public.kyc_documents)
RETURNS timestamptz
LANGUAGE sql STABLE SET search_path = '' AS $function$
  SELECT CASE
    WHEN k.fichier_efface_le IS NOT NULL OR k.effacement_gele_le IS NOT NULL THEN NULL
    WHEN EXISTS (SELECT 1 FROM private.comptes_effaces() e WHERE e.profil = k.profile_id)
      THEN least(coalesce(k.purge_at, pg_catalog.now()), pg_catalog.now())
    WHEN k.status <> 'pending'::public.kyc_doc_status
      THEN coalesce(k.verified_at, k.created_at) + pg_catalog.make_interval(days => private.kyc_conservation_jours())
    WHEN k.deleted_at IS NOT NULL
      OR EXISTS (SELECT 1 FROM public.kyc_documents p
                  WHERE p.profile_id = k.profile_id AND p.id <> k.id AND p.deleted_at IS NULL
                    AND (p.created_at, p.id) > (k.created_at, k.id))
      OR (EXISTS (SELECT 1 FROM public.candidatures c WHERE c.profile_id = k.profile_id)
          AND NOT EXISTS (SELECT 1 FROM public.candidatures c
                           WHERE c.profile_id = k.profile_id AND c.issue = 'en_cours'))
      THEN k.created_at + pg_catalog.make_interval(days => private.kyc_conservation_jours())
    ELSE NULL
  END;
$function$;

-- Tout ce qui est dû maintenant. `seau` : le coffre Supabase, ou `r2` pour l'autre coffre.
CREATE OR REPLACE FUNCTION private.effacement_objets_dus()
RETURNS TABLE (nature text, piece uuid, seau text, cle text, echeance timestamptz)
LANGUAGE plpgsql STABLE SET search_path = '' AS $function$
DECLARE
  v_limite timestamptz := pg_catalog.now() - pg_catalog.make_interval(days => private.kyc_conservation_jours());
BEGIN
  RETURN QUERY
    SELECT 'piece'::text, k.id, CASE k.storage_backend WHEN 'r2' THEN 'r2' ELSE 'kyc' END, k.object_key,
           private.kyc_piece_echeance(k)
      FROM public.kyc_documents k
     WHERE private.kyc_piece_echeance(k) <= pg_catalog.now();

  RETURN QUERY
    SELECT CASE WHEN e.profil IS NULL THEN 'sans_fiche' ELSE 'compte_efface' END, NULL::uuid,
           o.bucket_id::text, o.name::text, o.created_at
      FROM storage.objects o
      LEFT JOIN private.comptes_effaces() e ON e.profil::text = pg_catalog.split_part(o.name, '/', 1)
     WHERE (o.bucket_id = 'kyc' AND (e.profil IS NOT NULL OR o.created_at <= v_limite)
            AND NOT EXISTS (SELECT 1 FROM public.kyc_documents k WHERE k.object_key = o.name))
        OR (o.bucket_id IN ('avatars', 'photos_enseignants') AND e.profil IS NOT NULL);
END;
$function$;

-- 5. Les deux portes de la fonction Edge ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.effacement_actif()
RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $function$
  SELECT coalesce(public.get_config('conservation.effacement_actif', 'false'::jsonb) = 'true'::jsonb, false);
$function$;

CREATE OR REPLACE FUNCTION public.effacement_lire(p_lot integer DEFAULT 200)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
BEGIN
  IF NOT private.effacement_actif() THEN
    RETURN '[]'::jsonb;
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'nature', x.nature, 'piece', x.piece, 'seau', x.seau, 'cle', x.cle) ORDER BY x.echeance, x.cle)
      FROM (SELECT d.nature, d.piece, d.seau, d.cle, d.echeance FROM private.effacement_objets_dus() d
             ORDER BY d.echeance, d.cle
             LIMIT greatest(1, least(coalesce(p_lot, 200), 200))) x), '[]'::jsonb);
END;
$function$;

-- Note les fiches dont le fichier est vraiment parti, et le bilan du passage. Rend le nombre de fiches notées.
CREATE OR REPLACE FUNCTION public.effacement_marquer(p_passage bigint, p_pieces uuid[], p_autres integer, p_echecs integer)
RETURNS integer
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_maintenant timestamptz := pg_catalog.clock_timestamp();
  v_n integer;
BEGIN
  PERFORM 1 FROM private.effacements_passages p WHERE p.id = p_passage AND p.mode = 'reel' FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'effacement_passage_inconnu' USING ERRCODE = '22023';
  END IF;

  UPDATE public.kyc_documents k
     SET fichier_efface_le = v_maintenant,
         object_key = 'efface/' || k.id::text,
         deleted_at = CASE WHEN k.status = 'pending'::public.kyc_doc_status THEN coalesce(k.deleted_at, v_maintenant)
                           ELSE k.deleted_at END,
         rejection_reason = CASE WHEN EXISTS (SELECT 1 FROM private.comptes_effaces() e WHERE e.profil = k.profile_id)
                                 THEN NULL ELSE k.rejection_reason END
   WHERE k.id = ANY (coalesce(p_pieces, ARRAY[]::uuid[]))
     AND k.fichier_efface_le IS NULL
     AND (k.storage_backend = 'r2'
          OR NOT EXISTS (SELECT 1 FROM storage.objects o WHERE o.bucket_id = 'kyc' AND o.name = k.object_key));
  GET DIAGNOSTICS v_n = ROW_COUNT;

  -- La confirmation du contenu d'un fichier parti ne permet plus d'inscrire une fiche sur cette clé.
  UPDATE private.kyc_contenus_confirmes c
     SET object_key = c.depose_par::text || '/efface-' || pg_catalog.gen_random_uuid()::text
   WHERE NOT pg_catalog.starts_with(c.object_key, c.depose_par::text || '/efface-')
     AND c.confirme_le < v_maintenant - interval '1 day'
     AND NOT EXISTS (SELECT 1 FROM public.kyc_documents k WHERE k.object_key = c.object_key)
     AND NOT EXISTS (SELECT 1 FROM storage.objects o WHERE o.bucket_id = 'kyc' AND o.name = c.object_key);

  UPDATE private.effacements_passages p
     SET pieces_effacees = p.pieces_effacees + v_n,
         autres_effaces = p.autres_effaces + greatest(coalesce(p_autres, 0), 0),
         -- Une fiche demandée et non notée : son fichier est encore dans le coffre.
         echecs = p.echecs + greatest(coalesce(p_echecs, 0), 0)
                  + greatest(coalesce(pg_catalog.cardinality(p_pieces), 0) - v_n, 0),
         fini_le = v_maintenant
   WHERE p.id = p_passage;
  RETURN v_n;
END;
$function$;

-- 6. La tâche de nuit -------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.effacement_passer()
RETURNS bigint
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $function$
DECLARE
  v_actif boolean := private.effacement_actif();
  v_id bigint;
  v_total integer;
BEGIN
  INSERT INTO private.effacements_passages (mode, pieces_dues, sans_fiche_dus, comptes_effaces_dus)
  SELECT CASE WHEN v_actif THEN 'reel' ELSE 'a_blanc' END,
         pg_catalog.count(*) FILTER (WHERE d.nature = 'piece'),
         pg_catalog.count(*) FILTER (WHERE d.nature = 'sans_fiche'),
         pg_catalog.count(*) FILTER (WHERE d.nature = 'compte_efface')
    FROM private.effacement_objets_dus() d
  RETURNING id, pieces_dues + sans_fiche_dus + comptes_effaces_dus INTO v_id, v_total;

  -- Les comptes effacés avant 20261226190000 : leurs restes en base. Zéro dès le deuxième passage.
  IF v_actif THEN
    UPDATE private.effacements_passages SET comptes_completes = (
      SELECT pg_catalog.count(*) FROM private.comptes_effaces() e WHERE private.cpt_anonymiser_suite(e.profil) > 0)
     WHERE id = v_id;
  END IF;

  IF NOT v_actif OR v_total = 0 THEN
    UPDATE private.effacements_passages SET fini_le = pg_catalog.clock_timestamp() WHERE id = v_id;
    RETURN v_id;
  END IF;

  BEGIN
    EXECUTE $http$
      SELECT net.http_post(
        url := pg_catalog.replace(
          (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'courriels_envoi_url'),
          '/courriels-envoi', '/effacement-donnees'),
        headers := pg_catalog.jsonb_build_object(
          'Content-Type', 'application/json',
          'x-courriels-secret', (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'courriels_envoi_secret')),
        body := pg_catalog.jsonb_build_object('passage', $1),
        timeout_milliseconds := 60000)
    $http$ USING v_id;
  EXCEPTION WHEN OTHERS THEN
    UPDATE private.effacements_passages SET note = 'appel_impossible', echecs = 1 WHERE id = v_id;
  END;
  RETURN v_id;
END;
$function$;

-- 7. Ce que la direction lit, et le gel pour un litige ----------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.effacement_etat()
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
BEGIN
  IF NOT coalesce(public.app_role() = 'admin'::public.app_role AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'conservation des donnees reservee a la direction active' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'actif', private.effacement_actif(),
    'aEffacer', (SELECT pg_catalog.count(*) FROM private.effacement_objets_dus()),
    'gelees', (SELECT pg_catalog.count(*) FROM public.kyc_documents k
                WHERE k.effacement_gele_le IS NOT NULL AND k.fichier_efface_le IS NULL),
    'enAttenteTropLongue', (SELECT pg_catalog.count(*) FROM public.kyc_documents k
                WHERE k.status = 'pending'::public.kyc_doc_status AND k.deleted_at IS NULL
                  AND k.effacement_gele_le IS NULL AND k.fichier_efface_le IS NULL
                  AND private.kyc_piece_echeance(k) IS NULL
                  AND k.created_at <= pg_catalog.now() - pg_catalog.make_interval(days => private.kyc_conservation_jours())),
    'dernierPassage', (SELECT pg_catalog.jsonb_build_object('le', p.passe_le, 'mode', p.mode,
                'effaces', p.pieces_effacees + p.autres_effaces, 'echecs', p.echecs)
                FROM private.effacements_passages p ORDER BY p.id DESC LIMIT 1));
END;
$function$;

CREATE OR REPLACE FUNCTION public.geler_effacement_piece(p_document_id uuid, p_geler boolean, p_motif text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
BEGIN
  IF NOT coalesce(public.app_role() = 'admin'::public.app_role AND public.app_account_valid()
                  AND public.app_aal() = 'aal2', false) THEN
    RAISE EXCEPTION 'gel reserve a la direction en double verification' USING ERRCODE = '42501';
  END IF;
  IF p_geler IS NULL OR (p_geler AND pg_catalog.char_length(pg_catalog.btrim(coalesce(p_motif, ''))) NOT BETWEEN 1 AND 500) THEN
    RAISE EXCEPTION 'un gel exige un motif de 500 caracteres au plus' USING ERRCODE = '22023';
  END IF;
  -- Le périmètre de lecture (genre du lecteur, exception du super-administrateur) est celui des pièces.
  IF NOT EXISTS (SELECT 1 FROM public.read_kyc_documents() k WHERE k.id = p_document_id AND k.fichier_efface_le IS NULL) THEN
    RAISE EXCEPTION 'piece introuvable, deja effacee ou hors de votre perimetre' USING ERRCODE = '42501';
  END IF;
  UPDATE public.kyc_documents k
     SET effacement_gele_le = CASE WHEN p_geler THEN coalesce(k.effacement_gele_le, pg_catalog.clock_timestamp()) END,
         effacement_gele_motif = CASE WHEN p_geler THEN pg_catalog.btrim(p_motif) END
   WHERE k.id = p_document_id;
  PERFORM public.log_sensitive_access(CASE WHEN p_geler THEN 'kyc_effacement_gele' ELSE 'kyc_effacement_degele' END,
    'kyc_documents', p_document_id::text, '{}'::jsonb);
END;
$function$;

-- 8. Les droits -------------------------------------------------------------------------------------------------------
DO $acl$
DECLARE
  f text;
BEGIN
  FOREACH f IN ARRAY ARRAY[
    'private.kyc_effacement_depot_trg()', 'private.conservation_reglages_valider()', 'private.kyc_conservation_jours()',
    'private.kyc_piece_echeance(public.kyc_documents)', 'private.effacement_objets_dus()',
    'private.effacement_actif()', 'private.effacement_passer()', 'public.effacement_lire(integer)',
    'public.effacement_marquer(bigint, uuid[], integer, integer)', 'public.effacement_etat()',
    'public.geler_effacement_piece(uuid, boolean, text)'
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', f);
    END IF;
  END LOOP;
  GRANT EXECUTE ON FUNCTION public.effacement_lire(integer) TO service_role;
  GRANT EXECUTE ON FUNCTION public.effacement_marquer(bigint, uuid[], integer, integer) TO service_role;
  GRANT EXECUTE ON FUNCTION public.effacement_etat() TO authenticated;
  GRANT EXECUTE ON FUNCTION public.geler_effacement_piece(uuid, boolean, text) TO authenticated;
END
$acl$;

-- 9. Trois lectures disent la vérité ------------------------------------------------------------------------------------
-- Le corps lu en base est repris, une seule phrase change ; une définition différente arrête le fichier.
CREATE OR REPLACE FUNCTION pg_temp.donnees_remplacer(p_f pg_catalog.regprocedure, p_md5 text, p_avant text, p_apres text)
RETURNS void
LANGUAGE plpgsql AS $function$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_note text := pg_catalog.obj_description(p_f, 'pg_proc');
BEGIN
  IF pg_catalog.strpos(v_def, p_apres) > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> p_md5 THEN
    RAISE EXCEPTION '% a changé (md5 %), rien n''est changé', p_f, pg_catalog.md5(v_def);
  END IF;
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_avant, '')) <> pg_catalog.length(p_avant) THEN
    RAISE EXCEPTION '% : phrase à changer introuvable ou répétée', p_f;
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_avant, p_apres);
  -- L'empreinte F86, quand la fonction en porte une.
  IF v_note ~ 'md5_functiondef=[0-9a-f]{32}' THEN
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, pg_catalog.regexp_replace(v_note,
      'md5_functiondef=[0-9a-f]{32}', 'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f))));
  END IF;
END;
$function$;

DO $lectures$
BEGIN
  -- Ouvrir une pièce effacée : un refus nommé, jamais un lien vers rien.
  PERFORM pg_temp.donnees_remplacer('public.autoriser_lecture_piece_identite(uuid)'::pg_catalog.regprocedure,
    'f9a8e46dc4227c5dc707303d56774fd6',
    E'  SELECT p.gender INTO v_gender FROM public.profiles p\n',
    E'  IF v_piece.fichier_efface_le IS NOT NULL THEN\n    RAISE EXCEPTION ''piece_effacee'' USING errcode = ''P0002'';\n  END IF;\n'
    || E'  SELECT p.gender INTO v_gender FROM public.profiles p\n');
  -- La fiche du candidat : la date de l'effacement, seulement quand il a eu lieu.
  PERFORM pg_temp.donnees_remplacer('public.piece_dossier_candidat(uuid)'::pg_catalog.regprocedure,
    '80fbac4962560897fb8aa84df89d869a',
    'WHERE c.object_key = v_doc.object_key));',
    E'WHERE c.object_key = v_doc.object_key))\n    || CASE WHEN v_doc.fichier_efface_le IS NULL THEN ''{}''::jsonb\n'
    || E'            ELSE pg_catalog.jsonb_build_object(''fichierEffaceLe'', v_doc.fichier_efface_le) END;');
  -- « Mes données » : la vraie date prévue, et la date de l'effacement.
  PERFORM pg_temp.donnees_remplacer('public.mes_donnees_export()'::pg_catalog.regprocedure,
    '4c086d19b9d367e080f15d6207f939f3',
    '''purge_prevue_le'', k.purge_at)',
    '''purge_prevue_le'', private.kyc_piece_echeance(k), ''fichier_efface_le'', k.fichier_efface_le)');
END
$lectures$;

-- 10. La planification : une fois par jour, 03 h 11 UTC -----------------------------------------------------------------
DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule('effacement-donnees', '11 3 * * *', 'SELECT private.effacement_passer()');
  ELSE
    RAISE NOTICE 'DONNEES-1223 : pg_cron absent, rien n''est planifié';
  END IF;
END
$planification$;

-- 11. Contrôle ----------------------------------------------------------------------------------------------------------
DO $controle$
DECLARE
  f text;
BEGIN
  IF private.effacement_actif() THEN
    RAISE NOTICE 'DONNEES-1223 : l''effacement était déjà activé par la direction';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.effacements_passages'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'DONNEES-1223 : RLS absente sur effacements_passages';
  END IF;
  FOREACH f IN ARRAY ARRAY['public.effacement_lire(integer)', 'public.effacement_marquer(bigint, uuid[], integer, integer)',
                           'public.effacement_etat()', 'public.geler_effacement_piece(uuid, boolean, text)'] LOOP
    IF pg_catalog.has_function_privilege('anon', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'DONNEES-1223 : % ouverte à anon', f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'public.effacement_lire(integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'public.effacement_marquer(bigint, uuid[], integer, integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'DONNEES-1223 : une porte du service est ouverte aux comptes connectés';
  END IF;
END
$controle$;
