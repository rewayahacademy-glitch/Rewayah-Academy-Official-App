-- APPAREIL-ELEVE (directeur, 31/12/2026) : on filme le QR avec l'appareil photo, la page s'ouvre, on entre le code.
--
-- Le QR portait le code lui-meme : une photo du QR suffisait a entrer. Il porte desormais une adresse et la reference de
-- la demande (l'identifiant de `device_pairing_codes`, deja rendu au tuteur par `mes_codes_appairage_v`). La reference
-- n'ouvre rien : le code reste sur l'ecran du tuteur.
--
--   1. `device_pairing_codes.essais` et `.bloque_le` : cinq mauvais codes sur une demande la ferment, pour toujours.
--   2. `private.appairage_saisies` : une seule ligne, qui compte les mauvais codes saisis SANS reference (la saisie a la
--      main, qui reste). Aucune adresse, aucun appareil, aucune personne n'y est note.
--   3. `etat_code_appareil(reference)` : la demande attend, est expiree, a servi, est remplacee ou fermee ; le prenom de
--      l'eleve seulement tant qu'elle attend (le tuteur l'a deja sous les yeux, au-dessus du QR).
--   4. `valider_code_appareil(reference, code, empreinte, plateforme)` : la porte de la fonction Edge `session-enfant`.
--      Elle REND les refus au lieu de les lever : une erreur annulerait le compte des essais. Le code juste passe par
--      `consommer_code_appairage`, inchangee : un seul endroit appaire un appareil.
--   5. `mes_codes_appairage_v` : une colonne de plus, `bloque_le`, pour que l'ecran du tuteur dise que le code est ferme.
--
-- Droits : les deux fonctions pour `service_role` seulement (la fonction Edge) ; rien a `anon` ni a `authenticated`.
-- Additive. Aucun mot de suppression, aucune donnee de personne modifiee.

ALTER TABLE public.device_pairing_codes
  ADD COLUMN IF NOT EXISTS essais integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS bloque_le timestamptz;
COMMENT ON COLUMN public.device_pairing_codes.essais IS 'Mauvais codes saisis sur cette demande.';
COMMENT ON COLUMN public.device_pairing_codes.bloque_le IS
  'Trop de mauvais codes : la demande est fermee, meme pour le bon code. Le tuteur en affiche une nouvelle.';

CREATE TABLE IF NOT EXISTS private.appairage_saisies (
  seule boolean PRIMARY KEY DEFAULT true CHECK (seule),
  debut timestamptz NOT NULL DEFAULT pg_catalog.now(),
  essais integer NOT NULL DEFAULT 0
);
ALTER TABLE private.appairage_saisies ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.appairage_saisies FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON TABLE private.appairage_saisies IS
  'Une ligne : les codes inconnus saisis sans QR pendant les dix dernieres minutes, tous appareils confondus. Au-dela de la limite, seule la saisie sans QR attend ; le QR continue.';
INSERT INTO private.appairage_saisies (seule) VALUES (true) ON CONFLICT (seule) DO NOTHING;

-- L'etat d'une demande, sans condition de prenom : une seule regle pour les deux fonctions.
CREATE OR REPLACE FUNCTION private.etat_demande_appareil(p_demande public.device_pairing_codes)
RETURNS text
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN p_demande.id IS NULL THEN 'inconnu'
    WHEN p_demande.consumed_at IS NOT NULL THEN 'utilise'
    WHEN p_demande.bloque_le IS NOT NULL THEN 'bloque'
    WHEN p_demande.deleted_at IS NOT NULL THEN 'remplace'
    WHEN p_demande.expires_at <= pg_catalog.now() THEN 'expire'
    ELSE 'attendu'
  END;
$function$;

CREATE OR REPLACE FUNCTION public.etat_code_appareil(p_reference uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_demande public.device_pairing_codes;
  v_etat text;
BEGIN
  SELECT * INTO v_demande FROM public.device_pairing_codes c WHERE c.id = p_reference;
  v_etat := private.etat_demande_appareil(v_demande);
  RETURN pg_catalog.jsonb_build_object('etat', v_etat)
    || CASE WHEN v_etat = 'attendu' THEN pg_catalog.jsonb_build_object('prenom',
         (SELECT p.first_name FROM public.profiles p
           WHERE p.id = v_demande.student_profile_id AND p.deleted_at IS NULL)) ELSE '{}'::jsonb END;
END;
$function$;

CREATE OR REPLACE FUNCTION public.valider_code_appareil(
  p_reference uuid, p_code text, p_device_fingerprint text, p_platform text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_hash text := pg_catalog.encode(extensions.digest(
    pg_catalog.convert_to(pg_catalog.upper(pg_catalog.btrim(coalesce(p_code, ''))), 'UTF8'), 'sha256'), 'hex');
  v_max integer := greatest(1, coalesce(
    (public.get_config('pairing_code_max_tries', '5'::jsonb) #>> '{}')::integer, 5));
  v_libres integer := greatest(1, coalesce(
    (public.get_config('pairing_free_max_tries', '300'::jsonb) #>> '{}')::integer, 300));
  v_demande public.device_pairing_codes;
  v_etat text;
  v_ok record;
BEGIN
  IF p_reference IS NULL THEN
    -- La saisie a la main : le code seul designe la demande.
    IF EXISTS (SELECT 1 FROM private.appairage_saisies s
                WHERE s.essais >= v_libres AND s.debut > pg_catalog.now() - interval '10 minutes') THEN
      RETURN pg_catalog.jsonb_build_object('refus', 'trop d''essais');
    END IF;
    SELECT * INTO v_demande FROM public.device_pairing_codes c
     WHERE c.code_hash = v_hash AND c.deleted_at IS NULL
     ORDER BY c.consumed_at NULLS FIRST, c.created_at DESC
     LIMIT 1 FOR UPDATE;
  ELSE
    SELECT * INTO v_demande FROM public.device_pairing_codes c WHERE c.id = p_reference FOR UPDATE;
  END IF;

  v_etat := private.etat_demande_appareil(v_demande);
  IF v_etat <> 'attendu' THEN
    IF v_etat = 'inconnu' AND p_reference IS NULL THEN
      UPDATE private.appairage_saisies s
         SET essais = CASE WHEN s.debut > pg_catalog.now() - interval '10 minutes' THEN s.essais + 1 ELSE 1 END,
             debut = CASE WHEN s.debut > pg_catalog.now() - interval '10 minutes' THEN s.debut ELSE pg_catalog.now() END;
    END IF;
    RETURN pg_catalog.jsonb_build_object('refus', CASE v_etat
      WHEN 'utilise' THEN 'code deja utilise'
      WHEN 'bloque' THEN 'code bloque'
      WHEN 'remplace' THEN 'code remplace'
      WHEN 'expire' THEN 'code expire'
      ELSE 'code inconnu' END);
  END IF;

  IF v_demande.code_hash <> v_hash THEN
    UPDATE public.device_pairing_codes c
       SET essais = c.essais + 1,
           bloque_le = CASE WHEN c.essais + 1 >= v_max THEN pg_catalog.now() END
     WHERE c.id = v_demande.id;
    IF v_demande.essais + 1 >= v_max THEN
      PERFORM public.log_sensitive_access('appairage_code_bloque', 'device_pairing_codes',
        v_demande.student_profile_id::text, '{}'::jsonb);
      RETURN pg_catalog.jsonb_build_object('refus', 'code bloque');
    END IF;
    RETURN pg_catalog.jsonb_build_object('refus', 'code faux', 'restants', v_max - v_demande.essais - 1);
  END IF;

  SELECT * INTO v_ok
    FROM public.consommer_code_appairage(p_code, p_device_fingerprint, p_platform);
  RETURN pg_catalog.jsonb_build_object('profile_id', v_ok.profile_id, 'device_token', v_ok.device_token);
END;
$function$;

CREATE OR REPLACE VIEW public.mes_codes_appairage_v
WITH (security_barrier = true)
AS
SELECT
  c.id,
  c.student_profile_id,
  c.expires_at,
  c.consumed_at,
  c.created_at,
  c.bloque_le
FROM public.device_pairing_codes c
JOIN public.profiles p ON p.id = c.student_profile_id
WHERE c.deleted_at IS NULL
  AND p.deleted_at IS NULL
  AND p.household_id IS NOT NULL
  AND p.household_id = public.app_household_id();

REVOKE ALL ON FUNCTION private.etat_demande_appareil(public.device_pairing_codes)
  FROM PUBLIC, anon, authenticated, service_role, agent_ro;
REVOKE ALL ON FUNCTION public.etat_code_appareil(uuid) FROM PUBLIC, anon, authenticated, agent_ro;
REVOKE ALL ON FUNCTION public.valider_code_appareil(uuid, text, text, text) FROM PUBLIC, anon, authenticated, agent_ro;
GRANT EXECUTE ON FUNCTION public.etat_code_appareil(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.valider_code_appareil(uuid, text, text, text) TO service_role;

COMMENT ON FUNCTION public.etat_code_appareil(uuid) IS
  'Ou en est la demande designee par le QR (session-enfant seulement). Le prenom seulement tant qu''elle attend.';
COMMENT ON FUNCTION public.valider_code_appareil(uuid, text, text, text) IS
  'La seule porte de session-enfant pour un code. Rend le refus au lieu de le lever : les essais restent comptes. Le code juste passe par consommer_code_appairage.';

DO $postflight$
DECLARE
  v_f text;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['public.etat_code_appareil(uuid)',
                             'public.valider_code_appareil(uuid,text,text,text)'] LOOP
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'agent_ro'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'APPAREIL-ELEVE : % ouverte a %', v_f, v_role;
      END IF;
    END LOOP;
    IF NOT pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'APPAREIL-ELEVE : % fermee a la fonction Edge', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_table_privilege('authenticated', 'private.appairage_saisies', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'public.mes_codes_appairage_v', 'SELECT') THEN
    RAISE EXCEPTION 'APPAREIL-ELEVE : lecture inattendue';
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.columns
              WHERE table_schema = 'public' AND table_name = 'mes_codes_appairage_v'
                AND column_name IN ('code_hash', 'essais')) THEN
    RAISE EXCEPTION 'APPAREIL-ELEVE : la vue du tuteur en dit trop';
  END IF;
END
$postflight$;
