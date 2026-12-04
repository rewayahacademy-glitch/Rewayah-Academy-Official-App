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
-- Additive : une fonction, ses droits, son commentaire. Sans BEGIN ni COMMIT
-- de premier niveau. Mots d'effacement : aucun.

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
