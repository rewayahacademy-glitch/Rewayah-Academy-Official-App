-- C3 PHOTOS DU CHAT (03/12/2026, revu le 04/12) : le plafond des images lues
-- par le serveur en secours (`message-images-lecture`, `octets: true`).
--
-- Quand le navigateur ne lit pas l'adresse signee d'une photo, la fonction
-- Edge lit l'objet R2 et en rend les octets. Ce chemin coute plus qu'une
-- adresse signee (les octets passent par la fonction). Le plafond ne doit
-- gener qu'un abus, jamais un usage normal :
--
-- - le debit est PONDERE par la taille : une miniature (100 Ko au plus) vaut 1
--   point, une image complete (2 Mo au plus) vaut 20 points ;
-- - le plafond est de 6 000 points, en SEAU A FUITE : le niveau du compte
--   baisse en continu de 6 000 points par heure (1 point toutes les 0,6 s).
--   Aucune fenetre a l'heure pleine, donc aucun double debit a sa frontiere ;
-- - au-dela, la fonction repond 429 (`limite_lecture`), et une demande refusee
--   ne fait pas monter le niveau.
--
-- Calcul (detaille dans la PR #814) : usage intense = 3 fils de 200 photos
-- parcourus deux fois sans memoire du client (1 200 points) et 60 apercus en
-- grand (1 200 points), soit 2 400 points dans l'heure ; 6 000 en laisse 2,5
-- fois plus.
--
-- Une ligne par compte dans la table existante `public.rate_limits` (meme
-- schema que `private.plafond_horaire`, 20261109000000) : mise a jour, jamais
-- effacee ; le seau ne porte que l'empreinte md5 de l'identifiant. Une ligne
-- par appel, lue et ecrite par sa cle primaire.
--
-- Verification du 04/12 (point 2) : l'abandon d'un depot en attente se juge
-- a l'horloge du SERVEUR. `message_image_lire_depot` rend en plus l'age du
-- depot (`age_s`, en secondes, calcule par la base) ; la fonction Edge
-- `message-image-depot` (action `annuler`) refuse avant de toucher aux objets
-- R2 quand il est sous 10 minutes, et `message_image_annuler` refuse lui-meme
-- (`ImageDepotEnCours`) : un appareil dont l'horloge avance ne peut plus
-- interrompre un envoi en cours depuis un autre appareil. Corps repris de la
-- production (porte des candidats de 20261129500000 comprise), memes
-- signatures, droits inchanges.
--
-- Revue adverse finale du 04/12, point 1 : un contenu refuse par le serveur a
-- la confirmation (en-tete different du type annonce) n'est pas un depot en
-- cours, et le delai de 10 minutes ne doit pas l'empecher d'etre abandonne.
-- `message_image_abandonner_contenu_refuse` l'abandonne sans delai ; elle n'est
-- executable que par `service_role` (la fonction Edge, apres avoir lu
-- l'en-tete des objets elle-meme), jamais par un compte.
--
-- Additive : deux fonctions nouvelles et deux fonctions reecrites a l'identique
-- de signature, leurs droits, leurs commentaires. Sans BEGIN ni COMMIT de
-- premier niveau. Mots d'effacement : aucun.

CREATE OR REPLACE FUNCTION public.message_images_octets_debit(
  p_miniatures integer,
  p_completes integer
)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_seau text;
  v_maintenant timestamptz;
  v_plafond constant real := 6000;
  v_fuite_par_seconde constant real := 6000.0 / 3600.0;
  v_poids real;
  v_niveau real;
  v_quand timestamptz;
  v_permis boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'authentification requise' USING ERRCODE = '42501';
  END IF;
  IF p_miniatures IS NULL OR p_completes IS NULL
     OR p_miniatures < 0 OR p_miniatures > 12
     OR p_completes < 0 OR p_completes > 1
     OR p_miniatures + p_completes < 1 THEN
    RAISE EXCEPTION 'de 1 a 12 miniatures, ou une image complete'
      USING ERRCODE = '22023';
  END IF;
  v_poids := p_miniatures + 20 * p_completes;
  v_seau := 'octets-images:' || pg_catalog.md5(v_uid::text);

  INSERT INTO public.rate_limits (bucket, tokens, updated_at)
  VALUES (v_seau, 0, pg_catalog.clock_timestamp())
  ON CONFLICT (bucket) DO NOTHING;

  SELECT r.tokens, r.updated_at INTO v_niveau, v_quand
    FROM public.rate_limits r
   WHERE r.bucket = v_seau
     FOR UPDATE;

  -- L'heure est lue APRES le verrou : un appel qui a attendu la ligne ne
  -- reecrit jamais une heure plus ancienne que celle de l'appel qui la
  -- tenait ; updated_at ne recule jamais (revue adverse du 04/12, point 9).
  v_maintenant := GREATEST(pg_catalog.clock_timestamp(), v_quand);

  v_niveau := GREATEST(
    0,
    v_niveau - GREATEST(0, EXTRACT(EPOCH FROM (v_maintenant - v_quand)))::real
      * v_fuite_par_seconde
  );
  v_permis := v_niveau + v_poids <= v_plafond;
  IF v_permis THEN
    v_niveau := v_niveau + v_poids;
  END IF;

  UPDATE public.rate_limits
     SET tokens = v_niveau, updated_at = v_maintenant
   WHERE bucket = v_seau;
  RETURN v_permis;
END;
$function$;

REVOKE ALL ON FUNCTION public.message_images_octets_debit(integer, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.message_images_octets_debit(integer, integer) TO authenticated;
DO $agent_ro$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.message_images_octets_debit(integer, integer) FROM agent_ro';
  END IF;
END;
$agent_ro$;

COMMENT ON FUNCTION public.message_images_octets_debit(integer, integer) IS
  'C3 PHOTOS DU CHAT (03/12/2026, revu le 04/12) : debite les images lues par le serveur en secours pour le compte appelant (miniature 1 point, image complete 20), seau a fuite de 6 000 points par heure ; vrai si permis, faux au-dela (le niveau ne monte pas). Seau md5 dans public.rate_limits, ligne mise a jour, jamais effacee.';

-- Verification du 04/12, point 2 : l'age du depot, calcule par la base ---------
CREATE OR REPLACE FUNCTION public.message_image_lire_depot(p_image_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_ligne public.com_message_images%ROWTYPE;
BEGIN
  IF (coalesce(public.app_account_valid(), false) IS NOT TRUE
      AND NOT EXISTS (SELECT 1 FROM private.com_appelant_candidat()))
     OR auth.uid() IS NULL THEN
    RAISE EXCEPTION 'ImageNonAutorise' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_ligne FROM public.com_message_images i
   WHERE i.id = p_image_id AND i.auteur = auth.uid() AND i.etat = 'en_attente';
  IF NOT FOUND OR v_ligne.cree_le < pg_catalog.clock_timestamp() - interval '1 day' THEN
    RAISE EXCEPTION 'ImageIntentionIndisponible' USING ERRCODE = '42501';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'image_id', v_ligne.id, 'fil_id', v_ligne.fil_id,
    'cle_r2', v_ligne.cle_r2, 'cle_miniature', v_ligne.cle_miniature,
    'mime', v_ligne.mime, 'mime_miniature', v_ligne.mime_miniature,
    'octets', v_ligne.octets, 'octets_miniature', v_ligne.octets_miniature,
    'age_s', floor(EXTRACT(EPOCH FROM (pg_catalog.clock_timestamp() - v_ligne.cree_le)))::bigint);
END;
$function$;

-- Verification du 04/12, point 2 : pas d'abandon d'un depot de moins de 10 min -
CREATE OR REPLACE FUNCTION public.message_image_annuler(p_image_id uuid)
RETURNS boolean
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_n integer;
BEGIN
  IF (coalesce(public.app_account_valid(), false) IS NOT TRUE
      AND NOT EXISTS (SELECT 1 FROM private.com_appelant_candidat()))
     OR auth.uid() IS NULL THEN
    RAISE EXCEPTION 'ImageNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.com_message_images i
     WHERE i.id = p_image_id AND i.auteur = auth.uid() AND i.etat = 'en_attente'
       AND i.cree_le > pg_catalog.clock_timestamp() - interval '10 minutes'
  ) THEN
    RAISE EXCEPTION 'ImageDepotEnCours' USING ERRCODE = '55000';
  END IF;
  UPDATE public.com_message_images i
     SET etat = 'supprimee', supprimee_le = pg_catalog.clock_timestamp()
   WHERE i.id = p_image_id AND i.auteur = auth.uid() AND i.etat = 'en_attente';
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n > 0;
END;
$function$;

COMMENT ON FUNCTION public.message_image_annuler(uuid) IS
  'Abandonne le depot en attente de l''auteur (etat supprimee) ; refuse ImageDepotEnCours tant que le depot a moins de 10 minutes a l''horloge de la base (C3, verification du 04/12/2026, point 2).';

-- Revue adverse finale du 04/12, point 1 : abandon d'un contenu refuse ---------
-- Appelee par la fonction Edge `message-image-depot` (cle de service) SEULEMENT
-- quand elle a lu elle-meme l'en-tete des objets R2 et constate qu'il ne
-- correspond pas au type annonce. L'auteur vient du jeton verifie par la
-- fonction Edge, jamais du corps de la requete. Pas de delai : le serveur a
-- prouve que ce depot ne sera jamais une image valable.
CREATE OR REPLACE FUNCTION public.message_image_abandonner_contenu_refuse(
  p_image_id uuid,
  p_auteur uuid
)
RETURNS boolean
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_n integer;
BEGIN
  IF p_image_id IS NULL OR p_auteur IS NULL THEN
    RAISE EXCEPTION 'ImageParametresInvalides' USING ERRCODE = '22023';
  END IF;
  UPDATE public.com_message_images i
     SET etat = 'supprimee', supprimee_le = pg_catalog.clock_timestamp()
   WHERE i.id = p_image_id AND i.auteur = p_auteur AND i.etat = 'en_attente';
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n > 0;
END;
$function$;

REVOKE ALL ON FUNCTION public.message_image_abandonner_contenu_refuse(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.message_image_abandonner_contenu_refuse(uuid, uuid) TO service_role;
DO $agent_ro_abandon$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.message_image_abandonner_contenu_refuse(uuid, uuid) FROM agent_ro';
  END IF;
END;
$agent_ro_abandon$;

COMMENT ON FUNCTION public.message_image_abandonner_contenu_refuse(uuid, uuid) IS
  'Abandonne sans delai le depot en attente de l''auteur (etat supprimee) quand la fonction Edge a prouve que son contenu n''est pas l''image annoncee (C3, revue adverse finale du 04/12/2026, point 1). Executable par service_role seulement.';
