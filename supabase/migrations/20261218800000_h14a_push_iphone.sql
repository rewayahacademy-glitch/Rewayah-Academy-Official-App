-- H14-A (18/12/2026) : LES NOTIFICATIONS ATTEIGNENT LES IPHONE.
--
-- Constat de production (lecture seule, 18/12) : depuis le 02/12, tous les envois vers un iPhone
-- (web.push.apple.com) sont refuses « http 403 », tous les envois vers Android (fcm.googleapis.com) passent.
-- Apple ne refuse en 403 que l'authentification de l'expediteur (« There's an error with your authentication ») ;
-- un abonnement Apple mort repond 410, deja retire par `push_consigner`. La faute est donc de notre cote (le sujet du
-- jeton VAPID, corrige dans `_shared/push/web_push.ts`), jamais de la personne.
--
-- 1. `public.push_consigner_refus` (H3, 20261217300100) : un refus 401 ou 403 d'Apple ne retire plus jamais
--    l'abonnement. Les autres services (FCM, Mozilla, Windows) gardent la regle de H3. Corps de production recopie
--    (md5 de prosrc lu le 18/12 : 2df759ed22b94a67c0f2a7ca66fcfa9a), une seule condition ajoutee.
-- 2. La notification d'essai (`push_essai`) : la personne la demande elle-meme depuis ses reglages des notifications
--    (« Recevoir une notification d'essai ») et voit si son appareil la recoit. Evenement ajoute au CHECK
--    (reecriture du CHECK, seule exception admise), sans courriel, poussee toujours (meme si une categorie est coupee :
--    c'est un essai demande), une par minute au plus.
--
-- Mots d'effacement : DROP 1 (« DROP CONSTRAINT » de la reecriture du CHECK des evenements, seule exception admise),
-- DELETE 0, TRUNCATE 0. Sans BEGIN ni COMMIT de premier niveau. Rejouable. Aucune donnee de personne modifiee.

DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  IF pg_catalog.to_regprocedure('public.push_consigner_refus(uuid,uuid[],boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.push_compte_autorise(uuid)') IS NULL
     OR pg_catalog.to_regclass('private.push_evenements') IS NULL
     OR pg_catalog.to_regclass('private.notification_courriel') IS NULL
     OR pg_catalog.to_regclass('public.push_sortants') IS NULL THEN
    RAISE EXCEPTION 'H14-A : file push (PUSH-1, H3) non installee';
  END IF;
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.push_consigner_refus(uuid,uuid[],boolean)'::pg_catalog.regprocedure;
  -- Le corps de H3 (production du 18/12), ou celui-ci (rejeu).
  IF v_md5 NOT IN ('2df759ed22b94a67c0f2a7ca66fcfa9a', 'd357a3d27f1d51f95269256a10a885f2') THEN
    RAISE EXCEPTION 'H14-A : push_consigner_refus differe du corps de production attendu (md5 %)', v_md5;
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Un refus d'Apple ne retire jamais l'abonnement
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.push_consigner_refus(p_id uuid, p_abonnements_refuses uuid[], p_ok boolean)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_destinataire uuid;
  v_statut text;
  v_n integer := 0;
BEGIN
  IF p_id IS NULL OR coalesce(pg_catalog.cardinality(p_abonnements_refuses), 0) = 0 THEN
    RETURN 0;
  END IF;
  SELECT s.destinataire, s.statut INTO v_destinataire, v_statut
    FROM public.push_sortants s WHERE s.id = p_id;
  IF v_destinataire IS NULL THEN
    RETURN 0;
  END IF;
  -- L'envoi a reussi ailleurs pour cette personne (le refus vise cet abonnement seul), ou c'est le dernier essai et le
  -- service accepte d'autres personnes (nos cles VAPID ne sont donc pas en cause).
  IF p_ok
     OR (v_statut = 'echec'
         AND EXISTS (SELECT 1 FROM public.push_sortants x
                      WHERE x.statut = 'envoye' AND x.destinataire <> v_destinataire
                        AND x.envoye_le > pg_catalog.now() - interval '30 days')) THEN
    UPDATE public.abonnements_push a
       SET retire_le = pg_catalog.now(), motif_retrait = 'expire'
     WHERE a.profile_id = v_destinataire AND a.id = ANY (p_abonnements_refuses) AND a.retire_le IS NULL
       -- H14-A (18/12/2026) : Apple ne refuse (401, 403) que notre authentification, jamais l'abonnement (un
       -- abonnement Apple mort repond 410). Un succes ailleurs (Android, FCM) ne prouve rien pour Apple.
       AND pg_catalog.lower(a.endpoint) NOT LIKE 'https://web.push.apple.com/%';
    GET DIAGNOSTICS v_n = ROW_COUNT;
  END IF;
  RETURN v_n;
END;
$function$;
REVOKE ALL ON FUNCTION public.push_consigner_refus(uuid, uuid[], boolean) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.push_consigner_refus(uuid, uuid[], boolean) TO service_role;
COMMENT ON FUNCTION public.push_consigner_refus(uuid, uuid[], boolean) IS
  'H3 (17/12/2026), H14-A (18/12/2026) : retire un abonnement refuse (401, 403) par son service quand c''est sans danger ; jamais un abonnement Apple (un refus d''Apple vise notre authentification). Appelee par push-envoi (service_role). DEFINER, search_path vide.';

-- ---------------------------------------------------------------------------
-- 2. La notification d'essai
-- ---------------------------------------------------------------------------
DO $contrainte$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                   AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'H14-A : forme inattendue du CHECK des evenements de notification';
  END IF;
  IF pg_catalog.strpos(v_ev, '''push_essai''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'push_essai');
  END IF;
END
$contrainte$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

-- Jamais de courriel ; le push toujours.
INSERT INTO private.notification_courriel (evenement, portee, courriel, push) VALUES
  ('push_essai', '*', false, true)
ON CONFLICT DO NOTHING;

INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('push_essai', 'suivi', 'push_essai')
ON CONFLICT (evenement) DO UPDATE SET categorie = EXCLUDED.categorie, tag = EXCLUDED.tag;

CREATE OR REPLACE FUNCTION public.push_essai()
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_foyer uuid;
  v_destination text;
  v_appareils integer;
  v_id uuid;
BEGIN
  IF NOT coalesce(v_uid IS NOT NULL AND private.push_compte_autorise(v_uid), false) THEN
    RAISE EXCEPTION 'notifications sur l''appareil reservees aux comptes adultes actifs'
      USING ERRCODE = '42501';
  END IF;
  SELECT pg_catalog.count(*)::integer INTO v_appareils
    FROM public.abonnements_push a WHERE a.profile_id = v_uid AND a.retire_le IS NULL;
  -- Aucun appareil abonne : rien a essayer, l'ecran propose d'activer.
  IF v_appareils = 0 THEN
    RETURN pg_catalog.jsonb_build_object('envoye', false, 'appareils', 0);
  END IF;
  -- Une par minute : un second appui ne double pas l'essai.
  IF EXISTS (SELECT 1 FROM public.notifications n
              WHERE n.destinataire = v_uid AND n.evenement = 'push_essai'
                AND n.cree_le > pg_catalog.now() - interval '1 minute') THEN
    RETURN pg_catalog.jsonb_build_object('envoye', true, 'appareils', v_appareils, 'deja', true);
  END IF;
  SELECT p.role::text, p.household_id INTO v_role, v_foyer FROM public.profiles p WHERE p.id = v_uid;
  -- L'accueil de chaque role (destinations deja admises par le CHECK).
  v_destination := CASE v_role
    WHEN 'admin' THEN '/admin'
    WHEN 'guardian' THEN '/tuteur'
    WHEN 'student' THEN '/eleve'
    WHEN 'teacher' THEN '/enseignant/journee'
    WHEN 'controller' THEN '/controleur'
    ELSE '/comptable/tresorerie/paiements-familles' END;
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  VALUES (v_uid, CASE WHEN v_role IN ('guardian', 'student') THEN v_foyer END, 'push_essai', '{}'::jsonb,
          v_destination)
  RETURNING id INTO v_id;
  -- Poussee meme si la personne a coupe une categorie : c'est l'essai qu'elle demande.
  INSERT INTO public.push_sortants (notification_id, destinataire, evenement, portee, destination, tag)
  VALUES (v_id, v_uid, 'push_essai', NULL, v_destination, 'push_essai')
  ON CONFLICT (notification_id) DO NOTHING;
  RETURN pg_catalog.jsonb_build_object('envoye', true, 'appareils', v_appareils);
END;
$function$;
REVOKE ALL ON FUNCTION public.push_essai() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.push_essai() TO authenticated;
COMMENT ON FUNCTION public.push_essai() IS
  'H14-A (18/12/2026) : la notification d''essai, demandee par la personne pour ses propres appareils abonnes (une par minute au plus). Garde positive private.push_compte_autorise(auth.uid()). DEFINER, search_path vide.';

-- ---------------------------------------------------------------------------
-- 3. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.push_essai()', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.push_essai()', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.push_consigner_refus(uuid,uuid[],boolean)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'public.push_consigner_refus(uuid,uuid[],boolean)', 'EXECUTE')
  THEN
    RAISE EXCEPTION 'H14-A : droits inattendus';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint c
                  WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                    AND c.conname = 'notifications_evenement_check' AND c.convalidated
                    AND pg_catalog.strpos(pg_catalog.pg_get_constraintdef(c.oid), '''push_essai''') > 0) THEN
    RAISE EXCEPTION 'H14-A : push_essai absent du CHECK des evenements';
  END IF;
END
$postflight$;
