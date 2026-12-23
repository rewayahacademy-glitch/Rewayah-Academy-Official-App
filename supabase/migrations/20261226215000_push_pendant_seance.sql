-- Pendant une seance, aucune notification du telephone qui ne concerne pas la seance (directeur, 23/12/2026 : « les
-- annonces de l'academie qui se retrouvent dans la salle »). Elle attend la sortie : la ligne reste dans la file, et part
-- au passage suivant quand l'appareil de la personne ne bat plus dans aucune salle.
-- Passent toujours : les classes et les remplacements (une seance a prendre, annulee, deplacee), l'essai demande par la
-- personne, et trois alertes qui n'attendent jamais : le signalement d'un eleve (securite), une panne de l'application, un
-- litige de paiement. Attendent : annonces, messages, paiements, admissions, suivi.
-- Repart de la fonction de 20261221000000_h27_remplacement_bout.sql ; seule la condition de choix change. Rejouable.

DO $preflight$
DECLARE
  v_md5 text;
BEGIN
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = pg_catalog.to_regprocedure('public.push_reserver(integer)');
  -- Le corps d'avant, ou celui que cette migration pose.
  IF v_md5 IS NULL OR v_md5 NOT IN ('509daebbda82b1f607a467a676ec5b49', '294897bbb2932e27b5cae76ee5347235') THEN
    RAISE EXCEPTION 'push_pendant_seance : corps inattendu pour push_reserver (md5 %), relire la production', v_md5;
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.push_attend_la_sortie(p_evenement text)
RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  -- « annonce_direction » n'a pas de ligne dans push_evenements.
  SELECT p_evenement = 'annonce_direction'
      OR p_evenement NOT IN ('push_essai', 'signalement_eleve_recu', 'application_souci', 'litige_ouvert')
         AND coalesce((SELECT e.categorie NOT IN ('classes', 'remplacements')
                     FROM private.push_evenements e WHERE e.evenement = p_evenement), false);
$function$;

CREATE OR REPLACE FUNCTION private.est_en_salle(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.salle_appareils a
                  WHERE a.profile_id = p_profil AND private.salle_appareil_vivant(a));
$function$;

REVOKE ALL ON FUNCTION private.push_attend_la_sortie(text), private.est_en_salle(uuid) FROM PUBLIC, anon, authenticated;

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
     WHERE ((s.statut = 'en_attente' AND s.prochaine_tentative <= pg_catalog.now())
        OR (s.statut = 'envoi' AND s.reserve_le < pg_catalog.now() - interval '10 minutes'))
     -- 23/12/2026 : pendant une seance, rien qui ne la concerne pas ; la ligne reste en attente jusqu'a la sortie.
       AND NOT (private.push_attend_la_sortie(s.evenement) AND private.est_en_salle(s.destinataire))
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
             -- H23 : l'heure de la seance chez la personne, quand la notification la porte.
             'debut_local', n0.params ->> 'debut_local',
             -- H25 : cette heure est celle de La Mecque, faute de fuseau enregistre.
             'heure_mecque', coalesce(n0.params -> 'heure_mecque' = 'true'::jsonb, false),
             -- H27 (19/12/2026) : pourquoi la seance est annulee ; le code (dit dans la langue de la personne), ou
             -- "libre" quand la direction a ecrit son texte (lu dans l'application, jamais sur un ecran verrouille).
             'motif_code', CASE WHEN s.evenement = 'seance_annulee' THEN
               coalesce(n0.params ->> 'motif_annulation_code',
                        CASE WHEN n0.params ? 'motif_annulation' THEN 'libre' END) END,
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
      LEFT JOIN public.notifications n0 ON n0.id = s.notification_id
     WHERE s.id = ANY (v_ids)), '[]'::jsonb);
END;
$function$;
