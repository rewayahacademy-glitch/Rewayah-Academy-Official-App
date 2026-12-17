-- H3 CANAUX, suite : diffusion a beaucoup de personnes et push fiable (17/12/2026).
--
-- 1. `private.com_annonce_distribuer` : corps recopie de la production (md5 identique au depot, 17/12/2026). Une annonce
--    reste UNE ligne dans `com_annonces`, lue par chacun ; la notification par personne est ce qui porte la cloche, la
--    fermeture et le push. Le courriel n'existe que si la direction a coche « courriel » (annonce importante) ; au-dela de
--    `notifications.seuil_diffusion` personnes, les lignes portent `diffusion` et partent par l'envoi groupe de
--    `courriels-envoi` (100 par appel de l'API du fournisseur), jamais une par une.
-- 2. `public.push_reserver` : les annonces passent apres tout le reste (une alerte de remplacement n'attend jamais derriere
--    une diffusion de 2 000 push).
-- 3. `public.push_consigner_refus` : un abonnement refuse par le service push (401, 403) est retire quand l'envoi
--    est passe sur un autre abonnement de la meme personne, ou au dernier essai si le service accepte d'autres personnes.
--    Constat de production du 17/12 : 11 envois sur 22 en echec « http 403 ». (404 et 410 sont deja retires par
--    `push_consigner`, inchangee, donc aucune fonction supprimee.)
--
-- Mots d'effacement : DROP 0, DELETE 0, TRUNCATE 0. Sans BEGIN ni COMMIT de premier niveau. Rejouable.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.com_annonce_distribuer(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.push_reserver(integer)') IS NULL
     OR pg_catalog.to_regprocedure('public.app_config_int(text,integer)') IS NULL THEN
    RAISE EXCEPTION 'H3 : annonces ou file push non installees';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.com_annonce_distribuer(p_annonce uuid DEFAULT NULL::uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_e record;
  v_notifiees integer;
  v_courriels integer;
  v_n integer := 0;
  v_role text;
  v_destination text;
  v_pose integer;
  v_seuil integer := GREATEST(coalesce(public.app_config_int('notifications.seuil_diffusion', 50), 50), 1);
BEGIN
  FOR v_e IN
    SELECT e.annonce_id, e.courriel, e.destinataires, a.titre, a.texte, a.auteur_id
      FROM public.com_annonce_envois e
      JOIN public.com_annonces a ON a.id = e.annonce_id
     WHERE e.distribuee_le IS NULL
       AND a.diffusee_le <= pg_catalog.clock_timestamp()
       AND (p_annonce IS NULL OR e.annonce_id = p_annonce)
     ORDER BY a.diffusee_le
     FOR UPDATE OF e SKIP LOCKED
  LOOP
    v_notifiees := 0;
    -- Une notification par role adulte : une destination refusee par la
    -- contrainte n'emporte pas les autres roles.
    FOREACH v_role IN ARRAY ARRAY['guardian', 'student', 'teacher', 'admin', 'controller'] LOOP
      v_destination := CASE v_role
        WHEN 'guardian' THEN '/tuteur'
        WHEN 'student' THEN '/eleve'
        WHEN 'teacher' THEN '/enseignant/journee'
        WHEN 'admin' THEN '/admin/alertes'
        ELSE '/controleur' END;
      BEGIN
        INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
        SELECT p.id,
               CASE WHEN p.role::text IN ('guardian', 'student') THEN p.household_id END,
               'annonce_direction',
               pg_catalog.jsonb_build_object(
                 'titre', v_e.titre,
                 'extrait', pg_catalog.left(v_e.texte, 400)),
               v_destination
          FROM public.com_annonce_destinataires d
          JOIN public.profiles p ON p.id = d.profile_id
         WHERE d.annonce_id = v_e.annonce_id
           AND p.role::text = v_role
           AND p.deleted_at IS NULL
           AND p.account_status::text IN ('active', 'provisional_active')
           AND NOT private.com_est_mineur(p.id);
        GET DIAGNOSTICS v_pose = ROW_COUNT;
        v_notifiees := v_notifiees + v_pose;
      EXCEPTION WHEN check_violation THEN
        -- L'evenement « annonce_direction » attend son fichier de contrainte :
        -- l'annonce reste dans le fil, rien d'autre n'est bloque.
        NULL;
      END;
    END LOOP;

    v_courriels := 0;
    IF v_e.courriel THEN
      SELECT pg_catalog.count(public.courriel_enfiler(
               'nouvelles', 'message_libre', public.courriel_adresse_profil(d.profile_id),
               d.profile_id,
               pg_catalog.jsonb_build_object('sujet', v_e.titre, 'corps', v_e.texte)
                 -- H3 : au-dela du seuil, la ligne dit qu'elle fait partie d'une diffusion (envoi groupe).
                 || CASE WHEN coalesce(v_e.destinataires, 0) > v_seuil
                         THEN pg_catalog.jsonb_build_object('diffusion', v_e.annonce_id) ELSE '{}'::jsonb END,
               'annonce:' || v_e.annonce_id::text || ':' || d.profile_id::text,
               'manuel', v_e.auteur_id))::integer
        INTO v_courriels
        FROM public.com_annonce_destinataires d
        JOIN public.profiles p ON p.id = d.profile_id
       WHERE d.annonce_id = v_e.annonce_id
         AND p.deleted_at IS NULL
         AND NOT private.com_est_mineur(p.id)
         AND public.courriel_adresse_profil(d.profile_id) IS NOT NULL;
    END IF;

    UPDATE public.com_annonce_envois
       SET distribuee_le = pg_catalog.clock_timestamp(),
           notifiees = v_notifiees,
           courriels = v_courriels
     WHERE annonce_id = v_e.annonce_id;
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$function$;

CREATE OR REPLACE FUNCTION public.push_reserver(p_lot integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_ids uuid[];
BEGIN
  -- Plus d'appareil actif : la ligne sort de la file, sans envoi.
  UPDATE public.push_sortants s
     SET statut = 'sans_appareil'
   WHERE s.statut = 'en_attente'
     AND NOT EXISTS (SELECT 1 FROM public.abonnements_push a
                      WHERE a.profile_id = s.destinataire AND a.retire_le IS NULL);

  WITH choisis AS (
    SELECT s.id FROM public.push_sortants s
     WHERE (s.statut = 'en_attente' AND s.prochaine_tentative <= pg_catalog.now())
        OR (s.statut = 'envoi' AND s.reserve_le < pg_catalog.now() - interval '10 minutes')
     -- H3 : une diffusion (annonce) passe apres toute alerte.
     ORDER BY (s.evenement = 'annonce_direction'), s.prochaine_tentative
     LIMIT LEAST(GREATEST(coalesce(p_lot, 20), 1), 100)
     FOR UPDATE SKIP LOCKED
  ), pris AS (
    UPDATE public.push_sortants s
       SET statut = 'envoi', reserve_le = pg_catalog.now(), tentatives = s.tentatives + 1
      FROM choisis WHERE s.id = choisis.id
    RETURNING s.id
  )
  SELECT pg_catalog.array_agg(pris.id) INTO v_ids FROM pris;

  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', s.id,
             'evenement', s.evenement,
             'portee', s.portee,
             'destination', s.destination,
             'tag', s.tag,
             'langue', coalesce(pr.langue_communication, 'fr'),
             -- Le nombre d'alertes ouvertes sous la meme etiquette.
             'nombre', CASE WHEN s.tag IS NULL THEN 1 ELSE GREATEST(1, (
               SELECT pg_catalog.count(*)::integer FROM public.notifications n
                 JOIN private.push_evenements e ON e.evenement = n.evenement
                WHERE n.destinataire = s.destinataire AND e.tag = s.tag
                  AND n.geste_requis AND n.geste_fait_le IS NULL AND n.ecartee_le IS NULL)) END,
             'abonnements', (
               SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                        'id', a.id, 'endpoint', a.endpoint, 'p256dh', a.p256dh, 'auth', a.auth)),
                      '[]'::jsonb)
                 FROM public.abonnements_push a
                WHERE a.profile_id = s.destinataire AND a.retire_le IS NULL
                  AND private.push_hote_autorise(a.endpoint)))
             ORDER BY (s.evenement = 'annonce_direction'), s.prochaine_tentative)
      FROM public.push_sortants s
      JOIN public.profiles pr ON pr.id = s.destinataire
     WHERE s.id = ANY (v_ids)), '[]'::jsonb);
END;
$function$;

CREATE INDEX IF NOT EXISTS push_sortants_envoyes_recents
  ON public.push_sortants (envoye_le DESC) WHERE statut = 'envoye';

-- Appelee par push-envoi apres push_consigner, seulement quand un abonnement a repondu 401 ou 403.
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
     WHERE a.profile_id = v_destinataire AND a.id = ANY (p_abonnements_refuses) AND a.retire_le IS NULL;
    GET DIAGNOSTICS v_n = ROW_COUNT;
  END IF;
  RETURN v_n;
END;
$function$;
REVOKE ALL ON FUNCTION public.push_consigner_refus(uuid, uuid[], boolean) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.push_consigner_refus(uuid, uuid[], boolean) TO service_role;
