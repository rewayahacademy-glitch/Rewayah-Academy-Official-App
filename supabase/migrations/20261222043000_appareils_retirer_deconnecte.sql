-- LOT APPAREILS (directeur, 22/12/2026 : « n'oublie pas la connexion d'appareils pour famille [...] j'ai toujours un
-- doute la-dessus »). « Retirer » un appareil d'enfant le deconnecte, et la liste du tuteur dit vrai.
--
-- Avant : `revoquer_appareil` effacait le jeton de l'appareil, mais la session deja ouverte continuait de se
-- renouveler sans fin : une tablette perdue restait dans le compte de l'enfant jusqu'a ce que quelqu'un s'y
-- deconnecte. Et un appareil reconnecte gardait sa premiere date et son ancienne plateforme.
--
--   1. `devices.auth_session_id` : la session que cet appareil a ouverte (nulle tant qu'il ne l'a pas dite).
--   2. `rattacher_session_appareil(p_token)` : l'appareil, une fois connecte, dit quelle session est la sienne. Il
--      prouve qui il est par son jeton ; il ne peut nommer ni une autre session (lue dans son propre jeton d'acces),
--      ni l'appareil d'un autre profil.
--   3. `revoquer_appareil` : la session de cet appareil prend fin (`not_after`) ; le service d'authentification refuse
--      alors de la renouveler, et le jeton d'acces en cours meurt dans l'heure. Session inconnue (appareil connecte
--      avant ce lot, reponse perdue) : toutes les sessions de l'ELEVE prennent fin ; ses autres appareils, toujours
--      autorises, rouvrent avec le code personnel. Jamais la session d'un adulte : un compte tuteur n'a pas d'appareil
--      a code, et la garde le redit.
--   4. `consommer_code_appairage` : un appareil reconnecte prend sa nouvelle date et sa plateforme.
--
-- Additive : une colonne, une fonction neuve, deux fonctions remplacees a signature et droits egaux. Aucun mot de
-- suppression. Aucune donnee de personne n'est modifiee a l'installation.

ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS auth_session_id uuid;
COMMENT ON COLUMN public.devices.auth_session_id IS
  'La session d''authentification ouverte par cet appareil, dite par lui (rattacher_session_appareil). Nulle : inconnue. Lue par revoquer_appareil ; elle n''ouvre aucun droit.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. L'appareil dit sa session.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.rattacher_session_appareil(p_token text)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_session text := auth.jwt() ->> 'session_id';
BEGIN
  IF NOT coalesce(public.app_role() = 'student' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'reserve a l''appareil d''un eleve' USING ERRCODE = '42501';
  END IF;
  -- Un jeton sans session lisible : rien n'est ecrit, le retrait fermera toutes les sessions de l'eleve.
  IF p_token IS NULL OR v_session IS NULL OR v_session !~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN
    RETURN false;
  END IF;
  UPDATE public.devices d
     SET auth_session_id = v_session::uuid
   WHERE d.token_hash = pg_catalog.encode(
           extensions.digest(pg_catalog.convert_to(p_token, 'UTF8'), 'sha256'), 'hex')
     AND d.profile_id = auth.uid()
     AND d.revoked_at IS NULL
     AND d.deleted_at IS NULL;
  RETURN FOUND;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Retirer un appareil le deconnecte.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.revoquer_appareil(p_device_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_profil uuid;
  v_role public.app_role;
  v_session uuid;
BEGIN
  IF NOT coalesce(public.app_role() IN ('guardian', 'admin') AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'seul un tuteur ou un administrateur revoque un appareil';
  END IF;

  SELECT d.profile_id, p.role, d.auth_session_id INTO v_profil, v_role, v_session
  FROM public.devices d
  JOIN public.profiles p ON p.id = d.profile_id
  WHERE d.id = p_device_id
    AND d.deleted_at IS NULL
    AND p.deleted_at IS NULL
    AND (
      public.app_role() = 'admin'
      OR (p.household_id IS NOT NULL AND p.household_id = public.app_household_id())
    );

  IF v_profil IS NULL THEN
    RAISE EXCEPTION 'cet appareil n''appartient pas a votre foyer';
  END IF;

  -- Le jeton est efface en meme temps que la revocation : un appareil revoque dont le jeton survivrait resterait
  -- utilisable jusqu'a la prochaine lecture.
  UPDATE public.devices
     SET revoked_at = pg_catalog.now(), token_hash = NULL, auth_session_id = NULL
   WHERE id = p_device_id AND revoked_at IS NULL;

  -- FOUND : un second appui sur « Retirer » ne ferme pas les sessions ouvertes depuis. `auth.sessions` appartient a
  -- Supabase Auth et manque au stub minimal de la CI, comme dans 20261018150000.
  IF FOUND AND v_role = 'student' AND pg_catalog.to_regclass('auth.sessions') IS NOT NULL THEN
    EXECUTE 'UPDATE auth.sessions SET not_after = pg_catalog.now()'
         || ' WHERE user_id = $1 AND ($2 IS NULL OR id = $2)'
         || ' AND (not_after IS NULL OR not_after > pg_catalog.now())'
      USING v_profil, v_session;
  END IF;

  PERFORM public.log_sensitive_access('appareil_revoque', 'devices',
    p_device_id::text, pg_catalog.jsonb_build_object('profile_id', v_profil));
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Un appareil reconnecte porte sa date et sa plateforme du jour. Le reste de la fonction est celui de 0004.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.consommer_code_appairage(
  p_code text, p_device_fingerprint text, p_platform text)
RETURNS TABLE (profile_id uuid, device_id uuid, device_token text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_hash text := encode(extensions.digest(convert_to(upper(btrim(p_code)), 'UTF8'), 'sha256'), 'hex');
  v_row public.device_pairing_codes;
  v_device uuid;
  v_token text := encode(extensions.gen_random_bytes(32), 'hex');
  v_max int;
  v_actifs int;
BEGIN
  SELECT * INTO v_row
  FROM public.device_pairing_codes c
  WHERE c.code_hash = v_hash AND c.deleted_at IS NULL
  FOR UPDATE;

  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'code inconnu';
  END IF;
  IF v_row.consumed_at IS NOT NULL THEN
    RAISE EXCEPTION 'code deja utilise';
  END IF;
  IF v_row.expires_at <= now() THEN
    RAISE EXCEPTION 'code expire';
  END IF;

  -- I7 : le plafond est verifie au moment ou l'appareil arrive, pas seulement au moment ou le code a ete demande.
  -- L'appareil en cours d'appairage est exclu du compte, pour qu'un reappairage ne se compte pas deux fois.
  SELECT coalesce((public.get_config('max_devices_per_student', '2'::jsonb) #>> '{}')::int, 2)
    INTO v_max;
  SELECT count(*) INTO v_actifs FROM public.devices d
  WHERE d.profile_id = v_row.student_profile_id
    AND d.device_fingerprint <> p_device_fingerprint
    AND d.revoked_at IS NULL AND d.deleted_at IS NULL;
  IF v_actifs >= v_max THEN
    RAISE EXCEPTION 'plafond d''appareils atteint';
  END IF;

  INSERT INTO public.devices (
    profile_id, device_fingerprint, platform, token_hash, last_used_at
  ) VALUES (
    v_row.student_profile_id, p_device_fingerprint, p_platform,
    encode(extensions.digest(convert_to(v_token, 'UTF8'), 'sha256'), 'hex'), now()
  )
  -- Le conflit se designe par le NOM de la contrainte, pas par ses colonnes : `profile_id` est aussi le nom d'un
  -- parametre de sortie de cette fonction, et PL/pgSQL ne sait pas lequel des deux est vise.
  ON CONFLICT ON CONSTRAINT devices_profile_fingerprint_unique DO UPDATE
  SET token_hash = excluded.token_hash,
      platform = excluded.platform,
      paired_at = now(),
      auth_session_id = NULL,
      revoked_at = NULL,
      last_used_at = now()
  RETURNING id INTO v_device;

  UPDATE public.device_pairing_codes
  SET consumed_at = now(), consumed_by_device = v_device
  WHERE id = v_row.id;

  PERFORM public.log_sensitive_access('appairage_consomme', 'devices', v_device::text,
    jsonb_build_object('platform', p_platform));

  RETURN QUERY SELECT v_row.student_profile_id, v_device, v_token;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Droits : les memes qu'avant pour les deux fonctions remplacees ; la neuve, aux comptes connectes seulement.
-- ---------------------------------------------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.rattacher_session_appareil(text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.rattacher_session_appareil(text) TO authenticated;
REVOKE EXECUTE ON FUNCTION public.revoquer_appareil(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.revoquer_appareil(uuid) TO authenticated;
REVOKE EXECUTE ON FUNCTION public.consommer_code_appairage(text, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.consommer_code_appairage(text, text, text) TO service_role;

COMMENT ON FUNCTION public.rattacher_session_appareil(text) IS
  'L''appareil d''un eleve, prouve par son jeton, dit quelle session il vient d''ouvrir. Role student, compte valide, son profil seulement. Ecrit devices.auth_session_id.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Postflight.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.rattacher_session_appareil(text)', 'public.revoquer_appareil(uuid)',
                             'public.consommer_code_appairage(text,text,text)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'APPAREILS : % ouverte au visiteur', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f::pg_catalog.regprocedure
                      AND p.prosecdef
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'APPAREILS : % sans SECURITY DEFINER ou sans search_path vide', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'public.consommer_code_appairage(text,text,text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('service_role', 'public.consommer_code_appairage(text,text,text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.rattacher_session_appareil(text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.revoquer_appareil(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'APPAREILS : droits inattendus';
  END IF;
  -- La session d'un appareil ne sort jamais vers un client.
  IF EXISTS (SELECT 1 FROM information_schema.columns c
              WHERE c.table_schema = 'public' AND c.column_name = 'auth_session_id' AND c.table_name <> 'devices') THEN
    RAISE EXCEPTION 'APPAREILS : auth_session_id exposee par une vue';
  END IF;
END
$postflight$;
