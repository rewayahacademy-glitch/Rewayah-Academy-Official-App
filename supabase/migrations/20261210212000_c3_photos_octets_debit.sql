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
-- depot (`age_s`, en secondes, calcule par la base depuis son DERNIER lien
-- signe) ; `message_image_annuler` refuse lui-meme (`ImageDepotEnCours`) sous
-- 10 minutes : un appareil dont l'horloge avance ne peut plus interrompre un
-- envoi en cours depuis un autre appareil. Corps repris de la production
-- (porte des candidats de 20261129500000 comprise), memes signatures, droits
-- inchanges. Detail en fin de fichier (revue adverse finale 2).
--
-- Revue adverse finale du 04/12, point 1 : un contenu refuse par le serveur a
-- la confirmation (en-tete different du type annonce) n'est pas un depot en
-- cours, et le delai de 10 minutes ne doit pas l'empecher d'etre abandonne.
-- `message_image_abandonner_contenu_refuse` l'abandonne sans delai ; elle n'est
-- executable que par `service_role` (la fonction Edge, apres avoir lu
-- l'en-tete des objets elle-meme), jamais par un compte.
--
-- Revue adverse finale 2 du 04/12 (fin du fichier) : l'intention d'abandon
-- est posee en base par l'auteur (`message_image_poser_abandon`), l'age d'un
-- depot part de son dernier lien signe, et la purge repasse sur les depots
-- abandonnes une fois leur dernier lien expire.
--
-- Additive : trois colonnes nullables et un index partiel ajoutes ; trois
-- fonctions nouvelles ; quatre fonctions reecrites a l'identique de signature
-- (lire_depot, annuler, purge_lire, purge_marquer), leurs droits gardes ;
-- trois fonctions retouchees par ancre (demander, confirmer, com_fil_json).
-- Sans BEGIN ni COMMIT de premier niveau. Mots d'effacement : aucun.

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

-- ==============================================================================
-- Revue adverse finale 2 du 04/12 (tete 1081b4ab, points 1 a 4) : l'abandon
-- devient une decision du serveur, et aucun objet ne survit a son lien signe.
-- ==============================================================================
--
-- Trois colonnes, ajoutees. Aucune n'est lisible par un compte (les droits de
-- colonne de 20261129100000 ne les ouvrent pas) : seules les fonctions
-- ci-dessous les lisent.
--   * abandon_demande_le : l'auteur a touche « Supprimer » sur un depot en
--     attente (point 1). Des lors, le message n'est plus rendu a l'auteur
--     (com_fil_json), le depot ne peut plus etre confirme ni redemande, et la
--     purge retire ses objets des que son dernier lien signe a expire ;
--   * derniere_demande_le : l'heure du dernier lien PUT signe (point 2). Une
--     redemande (lien expire avant l'envoi) la remet a l'heure de la base ; l'age
--     du depot (age_s, refus d'abandon sous 10 minutes, purge) part d'elle, sinon
--     de cree_le. cree_le ne bouge pas : la limite de 20 images par heure et le
--     delai d'un jour restent comptes depuis la premiere demande ;
--   * objets_retires_le : la purge a retire les objets R2 d'une ligne APRES
--     l'expiration de son dernier lien (point 4). Un lien PUT reste valable 600 s
--     (DUREE_DEPOT_IMAGE_S) meme quand la ligne passe a « supprimee » : un envoi
--     arrive apres le retrait laisserait un objet orphelin. La purge repasse donc
--     UNE FOIS sur toute ligne « supprimee » jamais confirmee dont le dernier lien
--     a expire et dont elle n'a pas encore retire les objets : contenu refuse a
--     la confirmation, abandon apres 10 minutes dont le retrait R2 a echoue
--     (point 3), abandon reussi (retrait refait, sans effet), et, une seule fois,
--     les lignes de ce type deja en base avant cette migration. Retirer un objet
--     absent n'est pas une erreur (R2 rend 204 ou 404, que supprimerObjet lit
--     comme un succes) : repasser deux fois est sans danger.

ALTER TABLE public.com_message_images
  ADD COLUMN IF NOT EXISTS abandon_demande_le timestamptz,
  ADD COLUMN IF NOT EXISTS derniere_demande_le timestamptz,
  ADD COLUMN IF NOT EXISTS objets_retires_le timestamptz;

-- La lecture de la purge sur les lignes deja « supprimee » (point 4).
CREATE INDEX IF NOT EXISTS com_message_images_a_repasser
  ON public.com_message_images (expire_le)
  WHERE etat = 'supprimee' AND confirmee_le IS NULL AND objets_retires_le IS NULL;

-- Retouche par ancre (comme 20261129200000 et 20261129500000) : proprietaire,
-- droits, volatilite et search_path gardes ; rejouable ; une ancre trouvee un
-- autre nombre de fois qu'attendu arrete la migration.
CREATE OR REPLACE FUNCTION pg_temp.c3_retoucher(
  p_f regprocedure, p_ancre text, p_nouveau text, p_fois integer, p_deja text)
RETURNS void LANGUAGE plpgsql AS $r$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_f);
  v_n integer;
  v_avant record;
BEGIN
  IF pg_catalog.strpos(v_def, p_deja) > 0 THEN
    RAISE NOTICE 'c3 abandon : % porte deja la retouche', p_f;
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> p_fois THEN
    RAISE EXCEPTION 'c3 abandon : ancre trouvee % fois (attendu %) dans % : %', v_n, p_fois, p_f, p_ancre;
  END IF;
  SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl, p.provolatile INTO v_avant
    FROM pg_catalog.pg_proc p WHERE p.oid = p_f;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_nouveau);
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = p_f AND p.prosecdef = v_avant.prosecdef
                    AND p.proowner = v_avant.proowner
                    AND p.proconfig IS NOT DISTINCT FROM v_avant.proconfig
                    AND p.proacl IS NOT DISTINCT FROM v_avant.proacl
                    AND p.provolatile = v_avant.provolatile) THEN
    RAISE EXCEPTION 'c3 abandon : proprietaire, droits ou attributs modifies pour %', p_f;
  END IF;
END
$r$;

-- Point 1 : un depot dont l'abandon est demande ne recoit plus de lien
-- (ImageDejaPourMessage, comme un depot qui n'est plus en attente).
SELECT pg_temp.c3_retoucher(
  'public.message_image_demander(uuid,text,bigint,text,bigint,integer,integer,text)'::regprocedure,
  'IF v_ligne.etat <> ''en_attente'' OR v_ligne.mime <> v_mime',
  'IF v_ligne.etat <> ''en_attente'' OR v_ligne.abandon_demande_le IS NOT NULL OR v_ligne.mime <> v_mime',
  1, 'abandon_demande_le');
-- Point 2 : une redemande remet l'heure du dernier lien signe.
SELECT pg_temp.c3_retoucher(
  'public.message_image_demander(uuid,text,bigint,text,bigint,integer,integer,text)'::regprocedure,
  'SET octets = p_octets, octets_miniature = p_octets_miniature,',
  'SET derniere_demande_le = pg_catalog.clock_timestamp(), octets = p_octets, octets_miniature = p_octets_miniature,',
  1, 'derniere_demande_le');

-- Point 1 : la confirmation d'un depot dont l'abandon est demande est refusee
-- (ImageIntentionIndisponible), sous le verrou de la ligne.
SELECT pg_temp.c3_retoucher(
  'public.message_image_confirmer(uuid,text,text,text,text)'::regprocedure,
  'IF NOT FOUND OR v_ligne.etat <> ''en_attente''',
  'IF NOT FOUND OR v_ligne.etat <> ''en_attente'' OR v_ligne.abandon_demande_le IS NOT NULL',
  1, 'abandon_demande_le');

-- Point 1 : le message d'un depot dont l'abandon est demande n'est plus rendu a
-- son auteur, a aucune lecture, sur aucun appareil, fil ferme ou non (il ne
-- l'etait deja pas aux autres parties tant que le depot est en attente). Les
-- deux occurrences : la liste des messages, et le compte des non-lus (qui ne
-- compte jamais les messages de soi : sans effet, garde pour la symetrie).
SELECT pg_temp.c3_retoucher(
  'private.com_fil_json(uuid,uuid,text,uuid)'::regprocedure,
  '(ix.etat = ''en_attente'' AND ix.auteur <> p_moi)',
  '(ix.etat = ''en_attente'' AND (ix.auteur <> p_moi OR ix.abandon_demande_le IS NOT NULL))',
  2, 'abandon_demande_le');

-- Lecture du depot : l'age part du dernier lien signe (point 2), et la lecture
-- dit si l'abandon est deja demande (point 1).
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
    'age_s', floor(EXTRACT(EPOCH FROM (pg_catalog.clock_timestamp()
               - coalesce(v_ligne.derniere_demande_le, v_ligne.cree_le))))::bigint,
    'abandon_demande', v_ligne.abandon_demande_le IS NOT NULL);
END;
$function$;

-- Abandon apres 10 minutes : la ligne est verrouillee AVANT de lire son age
-- (une redemande ou une confirmation concurrente attend, puis trouve la ligne
-- « supprimee ») ; l'age part du dernier lien (point 2). La fonction Edge
-- appelle cette fonction AVANT de retirer les objets, et ne les retire que si
-- elle rend vrai (point 3).
CREATE OR REPLACE FUNCTION public.message_image_annuler(p_image_id uuid)
RETURNS boolean
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_ligne public.com_message_images%ROWTYPE;
BEGIN
  IF (coalesce(public.app_account_valid(), false) IS NOT TRUE
      AND NOT EXISTS (SELECT 1 FROM private.com_appelant_candidat()))
     OR auth.uid() IS NULL THEN
    RAISE EXCEPTION 'ImageNonAutorise' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_ligne FROM public.com_message_images i
   WHERE i.id = p_image_id AND i.auteur = auth.uid() AND i.etat = 'en_attente'
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  IF coalesce(v_ligne.derniere_demande_le, v_ligne.cree_le)
       > pg_catalog.clock_timestamp() - interval '10 minutes' THEN
    RAISE EXCEPTION 'ImageDepotEnCours' USING ERRCODE = '55000';
  END IF;
  UPDATE public.com_message_images i
     SET etat = 'supprimee', supprimee_le = pg_catalog.clock_timestamp()
   WHERE i.id = v_ligne.id;
  RETURN true;
END;
$function$;

COMMENT ON FUNCTION public.message_image_annuler(uuid) IS
  'Abandonne le depot en attente de l''auteur (etat supprimee), ligne verrouillee ; refuse ImageDepotEnCours tant que son dernier lien signe (derniere_demande_le, sinon cree_le) a moins de 10 minutes a l''horloge de la base (C3, revue adverse finale 2 du 04/12/2026, points 2 et 3).';

-- Point 1 : l'intention d'abandon, posee par l'auteur, a tout age -------------
-- « Supprimer » sur un depot en attente l'appelle d'abord. Elle ne retire rien
-- (un envoi peut encore etre en cours) : elle enregistre l'intention et rend
-- l'etat de la ligne, lu sous son verrou. Le client n'a rien a deviner :
--   « en_attente » et abandon_demande : le depot est abandonne (masque) ;
--   « confirmee » : l'image est arrivee avant, elle s'affiche ;
--   « supprimee » : deja retiree.
CREATE OR REPLACE FUNCTION public.message_image_poser_abandon(p_image_id uuid)
RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_ligne public.com_message_images%ROWTYPE;
BEGIN
  IF (coalesce(public.app_account_valid(), false) IS NOT TRUE
      AND NOT EXISTS (SELECT 1 FROM private.com_appelant_candidat()))
     OR auth.uid() IS NULL THEN
    RAISE EXCEPTION 'ImageNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_image_id IS NULL THEN
    RAISE EXCEPTION 'ImageParametresInvalides' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_ligne FROM public.com_message_images i
   WHERE i.id = p_image_id AND i.auteur = auth.uid()
   FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'ImageIntentionIndisponible' USING ERRCODE = '42501';
  END IF;
  IF v_ligne.etat = 'en_attente' AND v_ligne.abandon_demande_le IS NULL THEN
    UPDATE public.com_message_images i
       SET abandon_demande_le = pg_catalog.clock_timestamp()
     WHERE i.id = v_ligne.id
     RETURNING * INTO v_ligne;
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'image_id', v_ligne.id,
    'etat', v_ligne.etat,
    'abandon_demande', v_ligne.abandon_demande_le IS NOT NULL);
END;
$function$;

REVOKE ALL ON FUNCTION public.message_image_poser_abandon(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.message_image_poser_abandon(uuid) TO authenticated;
DO $agent_ro_intention$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.message_image_poser_abandon(uuid) FROM agent_ro';
  END IF;
END;
$agent_ro_intention$;

COMMENT ON FUNCTION public.message_image_poser_abandon(uuid) IS
  'Pose l''intention d''abandon (abandon_demande_le) sur le depot en attente de l''auteur, a tout age, et rend l''etat de la ligne lu sous son verrou. Le message n''est plus rendu a son auteur, le depot ne peut plus etre confirme ni redemande, et la purge retire ses objets une fois son dernier lien expire (C3, revue adverse finale 2 du 04/12/2026, point 1).';

-- Points 1 et 4 : la purge ---------------------------------------------------
-- Lit, par lot de 200 au plus :
--   a. toute image non supprimee expiree (90 jours), comme avant ;
--   b. tout depot en attente dont le dernier lien a expire (10 minutes) ET dont
--      l'abandon est demande ou qui a plus d'un jour ;
--   c. toute ligne « supprimee » jamais confirmee dont le dernier lien a expire
--      et dont la purge n'a pas encore retire les objets (objets_retires_le).
-- Aucune ligne dont un lien signe est encore valable n'est lue (sauf a., une
-- image confirmee, qui n'a plus de lien de depot).
CREATE OR REPLACE FUNCTION public.message_images_purge_lire(p_lot integer DEFAULT 200)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $function$
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', x.id, 'cle_r2', x.cle_r2, 'cle_miniature', x.cle_miniature)
           ORDER BY x.expire_le, x.id), '[]'::jsonb)
  FROM (
    SELECT i.id, i.cle_r2, i.cle_miniature, i.expire_le
      FROM public.com_message_images i
     WHERE (i.etat <> 'supprimee'
            AND (i.expire_le <= pg_catalog.clock_timestamp()
                 OR (i.etat = 'en_attente'
                     AND coalesce(i.derniere_demande_le, i.cree_le)
                           <= pg_catalog.clock_timestamp() - interval '10 minutes'
                     AND (i.abandon_demande_le IS NOT NULL
                          OR i.cree_le < pg_catalog.clock_timestamp() - interval '1 day'))))
        OR (i.etat = 'supprimee' AND i.confirmee_le IS NULL AND i.objets_retires_le IS NULL
            AND coalesce(i.derniere_demande_le, i.cree_le)
                  <= pg_catalog.clock_timestamp() - interval '10 minutes')
     ORDER BY i.expire_le, i.id
     LIMIT greatest(1, least(coalesce(p_lot, 200), 200))
  ) x;
$function$;

-- Marque les lignes dont les deux objets sont partis : « supprimee » (l'heure
-- d'une ligne deja supprimee ne change pas) et objets_retires_le. Une ligne
-- deja repassee n'est plus touchee ni relue : sans quoi la boucle de la purge
-- relirait le meme lot jusqu'a 25 fois.
CREATE OR REPLACE FUNCTION public.message_images_purge_marquer(p_ids uuid[])
RETURNS integer
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
  v_n integer;
BEGIN
  UPDATE public.com_message_images i
     SET etat = 'supprimee',
         supprimee_le = CASE WHEN i.etat = 'supprimee'
                             THEN coalesce(i.supprimee_le, pg_catalog.clock_timestamp())
                             ELSE pg_catalog.clock_timestamp() END,
         objets_retires_le = pg_catalog.clock_timestamp()
   WHERE i.id = ANY (coalesce(p_ids, ARRAY[]::uuid[]))
     AND (i.etat <> 'supprimee' OR i.objets_retires_le IS NULL);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  RETURN v_n;
END;
$function$;

DO $postflight_abandon$
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.message_image_demander(uuid,text,bigint,text,bigint,integer,integer,text)'::regprocedure),
       'derniere_demande_le') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.message_image_demander(uuid,text,bigint,text,bigint,integer,integer,text)'::regprocedure),
       'abandon_demande_le') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.message_image_confirmer(uuid,text,text,text,text)'::regprocedure),
       'abandon_demande_le') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'private.com_fil_json(uuid,uuid,text,uuid)'::regprocedure),
       'abandon_demande_le') = 0 THEN
    RAISE EXCEPTION 'c3 abandon : retouche absente apres installation';
  END IF;
END
$postflight_abandon$;
