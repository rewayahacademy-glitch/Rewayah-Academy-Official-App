-- C3 PHOTOS DU CHAT (03/12/2026) : le plafond horaire des images lues par le
-- serveur en secours (`message-images-lecture`, `octets: true`).
--
-- Quand le navigateur ne lit pas l'adresse signee d'une photo, la fonction
-- Edge lit l'objet R2 et en rend les octets. Ce chemin coute plus qu'une
-- adresse signee (les octets passent par la fonction) : un compte en lit au
-- plus 300 par heure ; au-dela, la fonction repond 429 (`limite_lecture`).
--
-- Une ligne par compte dans la table existante `public.rate_limits` (la meme
-- regle que `private.plafond_horaire`, 20261109000000) : mise a jour, jamais
-- effacee ; le seau ne porte que l'empreinte md5 de l'identifiant. Une seule
-- ecriture par appel (une ligne, par sa cle primaire).
--
-- Additive : une fonction, ses droits, son commentaire. Sans BEGIN ni COMMIT
-- de premier niveau. Mots d'effacement : aucun.

CREATE FUNCTION public.message_images_octets_debit(p_nombre integer)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_heure timestamptz := pg_catalog.date_trunc('hour', pg_catalog.now());
  v_compte real;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'authentification requise' USING ERRCODE = '42501';
  END IF;
  IF p_nombre IS NULL OR p_nombre < 1 OR p_nombre > 12 THEN
    RAISE EXCEPTION 'de 1 a 12 images par lecture' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.rate_limits AS r (bucket, tokens, updated_at)
  VALUES ('octets-images:' || pg_catalog.md5(v_uid::text), p_nombre, v_heure)
  ON CONFLICT (bucket) DO UPDATE
    SET tokens = CASE WHEN r.updated_at < v_heure THEN p_nombre ELSE r.tokens + p_nombre END,
        updated_at = v_heure
  RETURNING r.tokens INTO v_compte;
  RETURN v_compte <= 300;
END;
$function$;

REVOKE ALL ON FUNCTION public.message_images_octets_debit(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.message_images_octets_debit(integer) TO authenticated;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.message_images_octets_debit(integer) FROM agent_ro';
  END IF;
END;
$agent_ro$;

COMMENT ON FUNCTION public.message_images_octets_debit(integer) IS
  'C3 PHOTOS DU CHAT (03/12/2026) : compte p_nombre images lues par le serveur pour le compte appelant, dans l''heure ; vrai tant que le total de l''heure ne depasse pas 300. Seau md5 dans public.rate_limits, ligne mise a jour, jamais effacee.';
