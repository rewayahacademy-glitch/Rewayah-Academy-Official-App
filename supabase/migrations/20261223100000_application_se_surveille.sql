-- L'application se surveille elle-même et le dit à la direction (directeur, 22/12/2026 : « l'application doit être
-- proactive »).
--
-- Jusqu'ici, un travail automatique qui échoue chaque minute (envoi des courriels, alertes de remplacement, annonces)
-- n'écrivait qu'un avertissement dans un journal que personne ne lit. Désormais, une fois par heure, la base se relit et
-- prévient chaque personne de la direction, dans la cloche et sur son téléphone, au plus une fois par jour et par sujet :
--   taches         un travail automatique échoue depuis une heure ;
--   courriels      des courriels attendent depuis plus d'une demi-heure, ou trois au moins ont échoué en un jour ;
--   paiements      Stripe a annoncé un paiement ou un remboursement que la base n'a pas su rattacher ;
--   notifications  des notifications n'ont pas pu être écrites ;
--   visio          les cours du mois approchent des minutes de visio comprises dans le forfait (une fois par mois).
-- Prévenir n'agit pas : rien n'est renvoyé, corrigé ni crédité ici. Ni nom, ni montant, ni texte d'erreur dans l'alerte.
--
-- À LIRE AVANT D'INSTALLER : le mot interdit figure une fois, dans la réécriture du CHECK notifications_evenement_check
-- (seule exception admise), qui relit la contrainte en place et l'élargit d'un événement. Une ligne de réglage, deux
-- lignes de routage, une tâche planifiée nouvelle. Une fonction en place change d'une ligne : private.tache_minute().

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.gp_direction_alertes()') IS NULL
     OR pg_catalog.to_regprocedure('private.tache_minute()') IS NULL
     OR pg_catalog.to_regclass('public.alertes_direction_envoyees') IS NULL
     OR pg_catalog.to_regclass('private.notifications_echecs') IS NULL
     OR pg_catalog.to_regclass('public.courriels_sortants') IS NULL
     OR pg_catalog.to_regclass('public.paiement_webhooks') IS NULL
     OR pg_catalog.to_regclass('public.livekit_webhook_deliveries') IS NULL THEN
    RAISE EXCEPTION 'SURVEILLANCE : une table ou une fonction attendue manque, rien n''est installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. L'événement.
-- ---------------------------------------------------------------------------------------------------------------------
DO $contrainte$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                   AND c.conname = 'notifications_evenement_check');
BEGIN
  IF v_ev IS NULL OR v_ev !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'SURVEILLANCE : forme inattendue de la contrainte des notifications';
  END IF;
  IF pg_catalog.strpos(v_ev, '''application_souci''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'application_souci');
  END IF;
END
$contrainte$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;

INSERT INTO private.notification_courriel (evenement, portee, courriel, push) VALUES
  ('application_souci', '*', false, true)
ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie, tag) VALUES
  ('application_souci', 'suivi', NULL)
ON CONFLICT (evenement) DO NOTHING;

-- Les minutes de visio comprises dans le forfait du mois ; 0 : aucune limite, aucune alerte.
INSERT INTO public.app_config (key, value) VALUES
  ('salle.visio.minutes_forfait', '5000'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Les échecs de la tâche de chaque minute, comptés par heure : le nom du travail, jamais le texte de l'erreur.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TABLE private.taches_echecs (
  nom    text        NOT NULL CHECK (nom ~ '^[a-z_-]{3,60}$'),
  heure  timestamptz NOT NULL,
  nombre integer     NOT NULL DEFAULT 1 CHECK (nombre > 0),
  PRIMARY KEY (nom, heure)
);
ALTER TABLE private.taches_echecs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.taches_echecs FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON TABLE private.taches_echecs IS
  'Les échecs des travaux automatiques de chaque minute, par travail et par heure. Lu par private.sante_constats().';

CREATE FUNCTION private.sante_noter_echecs(p_echecs text)
RETURNS void
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO private.taches_echecs AS t (nom, heure)
  SELECT DISTINCT m.prise[1], pg_catalog.date_trunc('hour', pg_catalog.clock_timestamp())
    FROM pg_catalog.regexp_matches(coalesce(p_echecs, ''), '^([a-z_-]{3,60}) : ', 'gn') AS m(prise)
  ON CONFLICT (nom, heure) DO UPDATE SET nombre = t.nombre + 1;
EXCEPTION WHEN OTHERS THEN
  -- Compter un échec ne doit jamais annuler les travaux qui ont réussi dans la même minute.
  RAISE WARNING 'surveillance : echec non note (%)', SQLSTATE;
END;
$function$;
REVOKE ALL ON FUNCTION private.sante_noter_echecs(text) FROM PUBLIC, anon, authenticated, service_role;

-- La tâche de chaque minute note ses échecs avant d'écrire son avertissement ; le reste ne change pas.
DO $minute$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.tache_minute()'::pg_catalog.regprocedure);
  v_ancre constant text := '    RAISE WARNING ''tache-minute : %'', v_echecs;';
BEGIN
  IF pg_catalog.strpos(v_def, 'private.sante_noter_echecs') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) IS DISTINCT FROM 2 THEN
    RAISE EXCEPTION 'SURVEILLANCE : ancre de tache_minute introuvable ou multiple, rien n''est installe';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre,
    '    PERFORM private.sante_noter_echecs(v_echecs);' || pg_catalog.chr(10) || v_ancre);
END
$minute$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Ce qui ne va pas maintenant. Une ligne par sujet ; aucune ligne : tout va bien. Lire n'écrit rien.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION private.sante_constats(p_maintenant timestamptz DEFAULT pg_catalog.now())
RETURNS TABLE (sujet text, nombre integer)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_n       integer;
  v_m       integer := 0;
  v_forfait integer := public.app_config_int('salle.visio.minutes_forfait', 5000);
  v_part    integer;
BEGIN
  -- Un échec isolé se rattrape à la minute suivante : cinq dans l'heure ne sont plus un hasard.
  SELECT pg_catalog.count(DISTINCT t.nom)::integer INTO v_n FROM private.taches_echecs t
   WHERE t.heure >= pg_catalog.date_trunc('hour', p_maintenant - interval '1 hour') AND t.nombre >= 5;
  -- Les autres travaux planifiés, dans le journal du planificateur (absent d'une base de contrôle).
  IF pg_catalog.to_regclass('cron.job_run_details') IS NOT NULL THEN
    EXECUTE 'SELECT count(*)::integer FROM (
               SELECT d.jobid FROM cron.job_run_details d
                WHERE d.status = ''failed'' AND d.start_time > $1 - interval ''1 hour'' AND d.start_time <= $1
                GROUP BY d.jobid) x'
      INTO v_m USING p_maintenant;
  END IF;
  IF v_n + coalesce(v_m, 0) > 0 THEN
    sujet := 'taches'; nombre := v_n + coalesce(v_m, 0); RETURN NEXT;
  END IF;

  SELECT pg_catalog.count(*) FILTER (WHERE c.statut IN ('en_attente', 'envoi')
             AND coalesce(c.prochaine_tentative, c.cree_le) < p_maintenant - interval '30 minutes')::integer,
         pg_catalog.count(*) FILTER (WHERE c.statut = 'echec')::integer
    INTO v_n, v_m
    FROM public.courriels_sortants c
   WHERE c.cree_le > p_maintenant - interval '1 day' AND c.cree_le <= p_maintenant;
  IF v_n > 0 OR v_m >= 3 THEN
    sujet := 'courriels'; nombre := v_n + v_m; RETURN NEXT;
  END IF;

  SELECT pg_catalog.count(*)::integer INTO v_n FROM public.paiement_webhooks w
   WHERE w.recu_le > p_maintenant - interval '1 day' AND w.recu_le <= p_maintenant AND w.environnement = 'live'
     AND w.type <> 'checkout.session.expired'
     AND w.issue IN ('commande_inconnue', 'montant_incoherent', 'devise_differente', 'litige_inconnu',
                     'litige_sans_identifiant');
  IF v_n > 0 THEN
    sujet := 'paiements'; nombre := v_n; RETURN NEXT;
  END IF;

  SELECT pg_catalog.count(*)::integer INTO v_n FROM private.notifications_echecs e
   WHERE e.cree_le > p_maintenant - interval '1 day' AND e.cree_le <= p_maintenant;
  IF v_n > 0 THEN
    sujet := 'notifications'; nombre := v_n; RETURN NEXT;
  END IF;

  -- La part du forfait de visio déjà utilisée ce mois-ci, d'après les entrées et les sorties annoncées par la visio.
  IF v_forfait > 0 THEN
    SELECT coalesce(pg_catalog.sum(extract(epoch FROM x.recu_le - x.entree)) / 60, 0)::integer * 100 / v_forfait INTO v_part
      FROM (SELECT l.event_type, l.recu_le,
                   pg_catalog.lag(l.event_type) OVER w AS avant, pg_catalog.lag(l.recu_le) OVER w AS entree
              FROM public.livekit_webhook_deliveries l
             WHERE l.event_type IN ('participant_joined', 'participant_left')
               AND l.recu_le >= pg_catalog.date_trunc('month', p_maintenant) AND l.recu_le <= p_maintenant
            WINDOW w AS (PARTITION BY l.room_name, l.detail ->> 'profile_id' ORDER BY l.recu_le, l.event_type)) x
     WHERE x.event_type = 'participant_left' AND x.avant = 'participant_joined';
    IF v_part >= 70 THEN
      sujet := 'visio'; nombre := v_part; RETURN NEXT;
    END IF;
  END IF;
END;
$function$;
REVOKE ALL ON FUNCTION private.sante_constats(timestamptz) FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.sante_constats(timestamptz) IS
  'Ce qui ne va pas dans l''application à cet instant, une ligne par sujet. N''écrit rien.';

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Prévenir, une fois par jour et par sujet (la visio : une fois par mois).
-- ---------------------------------------------------------------------------------------------------------------------
CREATE FUNCTION private.sante_passer(p_maintenant timestamptz DEFAULT pg_catalog.now())
RETURNS integer
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c   record;
  v_cle text;
  v_n   integer := 0;
BEGIN
  FOR v_c IN SELECT s.sujet, s.nombre FROM private.sante_constats(p_maintenant) s LOOP
    v_cle := 'souci:' || v_c.sujet || ':'
      || pg_catalog.to_char(p_maintenant AT TIME ZONE 'UTC', CASE v_c.sujet WHEN 'visio' THEN 'YYYY-MM' ELSE 'YYYY-MM-DD' END);
    INSERT INTO public.alertes_direction_envoyees (cle, evenement) VALUES (v_cle, 'application_souci')
    ON CONFLICT (cle) DO NOTHING;
    CONTINUE WHEN NOT FOUND;
    PERFORM private.push1_ajouter(d, 'application_souci',
      pg_catalog.jsonb_build_object('portee', 'direction', 'sujet', v_c.sujet, 'nombre', v_c.nombre),
      CASE v_c.sujet WHEN 'paiements' THEN '/admin/finance/paiements' ELSE '/admin' END, v_cle)
      FROM private.gp_direction_alertes() d;
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$function$;
REVOKE ALL ON FUNCTION private.sante_passer(timestamptz) FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.sante_passer(timestamptz) IS
  'Passage horaire (tâche application-surveillance) : prévient la direction de chaque sujet de private.sante_constats(), '
  'une fois par jour et par sujet.';

DO $planifier$
BEGIN
  IF pg_catalog.to_regclass('cron.job') IS NOT NULL THEN
    EXECUTE $q$SELECT cron.schedule('application-surveillance', '22 * * * *', 'SELECT private.sante_passer()')$q$;
  END IF;
END
$planifier$;
