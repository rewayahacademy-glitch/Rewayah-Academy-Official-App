-- LECTURE GLOBALE du 22/12/2026, points LG-1 et LG-8 (directeur : « notifications […] tu es l'arbitre »).
--
-- LG-1. Un message ne prevenait que la direction (message d'un candidat). Desormais la famille, l'enseignant et le
--   candidat sont prevenus aussi : une seule alerte ouverte par conversation, sans nom ni extrait, qui ouvre la
--   conversation et se ferme quand elle est lue. Cloche et alerte du telephone par le circuit existant ; aucun
--   courriel. Rien n'est cree pour les messages deja envoyes.
-- LG-8. Les alertes d'une seance (remplacement, personne en salle, enseignant en retard) restaient « a faire » apres
--   la seance. Elles se ferment desormais quand la seance finit, est annulee ou reste sans enseignant ; celles des
--   seances deja passees sont fermees une fois, ici.
--
-- A LIRE AVANT D'INSTALLER : le mot interdit figure deux fois, dans deux reecritures de CHECK (seule exception admise),
--   chacune relisant la contrainte en place et l'elargissant : notifications_evenement_check (+ 'message_recu') et
--   notifications_destination_check (+ les conversations de la famille, de l'enseignant et du candidat).
--   Une seule mise a jour de lignes : les alertes ouvertes de seances passees recoivent leur date de fermeture.
--   Deux lignes de routage ajoutees (private.notification_courriel, private.push_evenements).

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.com_destinataires_signal(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_journaliser(text,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_clore_message_candidat()') IS NULL
     OR pg_catalog.to_regprocedure('private.notification_geste_requis(text,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'MESSAGE-RECU : la messagerie ou la file des alertes est absente';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. L'evenement et ses destinations.
-- ---------------------------------------------------------------------------------------------------------------------
DO $contraintes$
DECLARE
  v_ev text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                 WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                   AND c.conname = 'notifications_evenement_check');
  v_dest text := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
                   WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass
                     AND c.conname = 'notifications_destination_check');
BEGIN
  IF v_ev IS NULL OR v_ev !~ '^CHECK \(.*\)$' OR v_dest IS NULL OR v_dest !~ '^CHECK \(.*\)$' THEN
    RAISE EXCEPTION 'MESSAGE-RECU : forme inattendue des contraintes des notifications';
  END IF;
  IF pg_catalog.strpos(v_ev, '''message_recu''') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_evenement_check, '
      'ADD CONSTRAINT notifications_evenement_check CHECK (%s OR (evenement = %L)) NOT VALID',
      pg_catalog.substr(v_ev, 7), 'message_recu');
  END IF;
  IF pg_catalog.strpos(v_dest, '(tuteur|enseignant|attente)/messages') = 0 THEN
    EXECUTE pg_catalog.format(
      'ALTER TABLE public.notifications DROP CONSTRAINT notifications_destination_check, '
      'ADD CONSTRAINT notifications_destination_check CHECK (%s OR (destination ~ %L)) NOT VALID',
      pg_catalog.substr(v_dest, 7),
      '^/(tuteur|enseignant|attente)/messages/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
  END IF;
END
$contraintes$;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_evenement_check;
ALTER TABLE public.notifications VALIDATE CONSTRAINT notifications_destination_check;

-- Jamais de courriel ; alerte du telephone dans la categorie « suivi », que la personne peut couper.
INSERT INTO private.notification_courriel (evenement, portee, courriel, push) VALUES
  ('message_recu', '*', false, true)
ON CONFLICT (evenement, portee) DO NOTHING;
INSERT INTO private.push_evenements (evenement, categorie, tag, candidat) VALUES
  ('message_recu', 'suivi', 'messages', true)
ON CONFLICT (evenement) DO NOTHING;

-- L'alerte attend un geste : lire. Sans cela, elle ne se fermerait jamais.
DO $geste$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('private.notification_geste_requis(text,jsonb)'::pg_catalog.regprocedure);
  v_ancre constant text := '''message_candidat_recu'')';
BEGIN
  IF pg_catalog.strpos(v_def, '''message_recu''') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) IS DISTINCT FROM 2 THEN
    RAISE EXCEPTION 'MESSAGE-RECU : ancre de notification_geste_requis introuvable ou multiple';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre,
    '''message_candidat_recu'',' || pg_catalog.chr(10)
    || '           -- LG-1 (22/12/2026) : lire la conversation.' || pg_catalog.chr(10)
    || '           ''message_recu'')');
END
$geste$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. A chaque message : prevenir les autres personnes de la conversation. La direction garde son propre circuit.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.message_recu_prevenir()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v record;
BEGIN
  BEGIN
    FOR v IN
      SELECT p.id,
             CASE
               WHEN p.role = 'guardian' AND p.account_status IN ('active', 'provisional_active') THEN '/tuteur'
               WHEN p.role = 'teacher' AND p.account_status IN ('active', 'provisional_active') THEN '/enseignant'
               WHEN p.role = 'teacher' AND p.account_status = 'pending_kyc' THEN '/attente'
             END AS espace
        FROM private.com_destinataires_signal(NEW.fil_id, NEW.auteur_id) AS d(id)
        JOIN public.profiles p ON p.id = d.id
       WHERE p.deleted_at IS NULL
    LOOP
      IF v.espace IS NOT NULL THEN
        PERFORM private.push1_ajouter(
          v.id, 'message_recu', pg_catalog.jsonb_build_object('fil_id', NEW.fil_id),
          v.espace || '/messages/' || NEW.fil_id::text, NEW.fil_id::text);
      END IF;
    END LOOP;
  EXCEPTION WHEN OTHERS THEN
    -- Une alerte manquee ne fait jamais echouer l'envoi du message.
    PERFORM private.push1_journaliser('message_recu', NEW.fil_id::text, SQLSTATE);
  END;
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION private.message_recu_prevenir() FROM PUBLIC, anon, authenticated, service_role;
CREATE OR REPLACE TRIGGER com_messages_z_prevenir
  AFTER INSERT ON public.com_messages
  FOR EACH ROW EXECUTE FUNCTION private.message_recu_prevenir();

-- La lecture d'une conversation ferme l'alerte de la personne qui a lu, quel que soit son cote.
CREATE OR REPLACE FUNCTION private.push1_clore_message_candidat()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  BEGIN
    UPDATE public.notifications n
       SET geste_fait_le = pg_catalog.now()
     WHERE n.destinataire = NEW.profile_id
       AND n.evenement IN ('message_candidat_recu', 'message_recu')
       AND n.params ->> 'source_id' = NEW.fil_id::text
       AND n.geste_requis
       AND n.geste_fait_le IS NULL;
  EXCEPTION WHEN OTHERS THEN
    PERFORM private.push1_journaliser('message_recu:lu', NEW.fil_id::text, SQLSTATE);
  END;
  RETURN NULL;
END;
$function$;

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. Une seance finie, annulee ou restee sans enseignant n'attend plus personne.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.seance_clore_alertes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  BEGIN
    UPDATE public.notifications n
       SET geste_fait_le = pg_catalog.now()
     WHERE n.evenement IN ('remplacement_propose', 'remplacement_pre_alerte', 'remplacement_avertissement',
                           'remplacement_personne_en_salle', 'titulaire_en_retard')
       AND n.params ->> 'session_id' = NEW.id::text
       AND n.geste_requis
       AND n.geste_fait_le IS NULL;
  EXCEPTION WHEN OTHERS THEN
    PERFORM private.push1_journaliser('seance_clore_alertes', NEW.id::text, SQLSTATE);
  END;
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION private.seance_clore_alertes() FROM PUBLIC, anon, authenticated, service_role;
CREATE OR REPLACE TRIGGER z_seance_clore_alertes
  AFTER UPDATE OF status ON public.sessions
  FOR EACH ROW
  WHEN (OLD.status IS DISTINCT FROM NEW.status
        AND NEW.status IN ('ended', 'teacher_absent', 'student_absent', 'tech_failure', 'canceled_late', 'canceled'))
  EXECUTE FUNCTION private.seance_clore_alertes();

-- Une fois : les alertes des seances deja closes et passees. Une seance a venir garde les siennes.
UPDATE public.notifications n
   SET geste_fait_le = pg_catalog.now()
  FROM public.sessions s
 WHERE n.evenement IN ('remplacement_propose', 'remplacement_pre_alerte', 'remplacement_avertissement',
                       'remplacement_personne_en_salle', 'titulaire_en_retard')
   AND n.geste_requis
   AND n.geste_fait_le IS NULL
   AND s.id::text = n.params ->> 'session_id'
   AND s.status IN ('ended', 'teacher_absent', 'student_absent', 'tech_failure', 'canceled_late', 'canceled')
   AND s.ended_at < pg_catalog.now();

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Postflight.
-- ---------------------------------------------------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF NOT private.notification_geste_requis('message_recu', '{}'::jsonb)
     OR NOT private.notification_geste_requis('message_candidat_recu', '{}'::jsonb)
     OR NOT private.notification_geste_requis('cahier_en_retard', '{}'::jsonb) THEN
    RAISE EXCEPTION 'MESSAGE-RECU : les alertes a faire sont incompletes';
  END IF;
  IF private.notification_avec_courriel('message_recu', NULL) THEN
    RAISE EXCEPTION 'MESSAGE-RECU : un courriel partirait';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['private.message_recu_prevenir()', 'private.seance_clore_alertes()',
                             'private.push1_clore_message_candidat()'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                       WHERE p.oid = v_f::pg_catalog.regprocedure AND p.prosecdef
                         AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'MESSAGE-RECU : % ouverte a un client ou mal bornee', v_f;
    END IF;
  END LOOP;
END
$postflight$;
