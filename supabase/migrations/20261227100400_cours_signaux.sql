-- CLASSES « EN CE MOMENT », 1 sur 4 (directeur, 02/01/2027 : « que le systeme soit intelligent et sache bien parler et
-- econome »). Plan : docs/current/CLASSES-EN-CE-MOMENT-2027-01-02.md, partie 2.
--
-- Aujourd'hui chaque ecran ouvert relit tous les cours toutes les dix secondes. Une ligne par seance dit seulement
-- « ce cours a change » ; l'ecran relit alors ce seul cours. La ligne ne porte aucune personne et ne decide d'aucun
-- droit : tout se relit par public.cours_en_direct, sous sa porte.
--
-- LE SIGNAL N'EMPECHE JAMAIS UNE ENTREE EN SALLE :
--   * toute erreur est avalee (avertissement, sans detail) ;
--   * il est pose a la fin de la transaction (declencheur differe) : il ne tient son verrou que le temps de la valider,
--     et il part quand ce qu'il annonce est deja ecrit ;
--   * il n'attend jamais un verrou plus de 200 ms, sous le delai ou Postgres declare un blocage croise (1 s) ;
--   * apres un premier echec, il ne reessaie plus dans la meme transaction : 200 ms en tout, pas 200 ms par ligne ;
--   * sans cle etrangere : il ne verrouille jamais la seance.
-- Un signal perdu se rattrape : l'ecran relit tout chaque minute.

SET LOCAL lock_timeout = '3s';

-- BORNEE A 512 LIGNES, pour toujours : la place vient de la seance (une empreinte), pas de son numero. Deux cours qui
-- tombent sur la meme place s'y ecrivent l'un apres l'autre ; l'ecran recoit les deux, il lit session_id. Rien a nettoyer.
CREATE TABLE public.cours_signaux (
  place smallint PRIMARY KEY CHECK (place BETWEEN 0 AND 511),
  session_id uuid NOT NULL,
  rang bigint NOT NULL DEFAULT 1,
  change_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
ALTER TABLE public.cours_signaux ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cours_signaux FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT ON public.cours_signaux TO authenticated;
-- La meme porte que public.cours_en_direct.
CREATE POLICY cours_signaux_direction_lecture ON public.cours_signaux
  FOR SELECT TO authenticated
  USING (coalesce(public.app_account_valid() AND public.app_role() = 'admin', false));
COMMENT ON TABLE public.cours_signaux IS
  'Un cours a change : une ligne par seance, sans aucune personne. Ecrite par les declencheurs cours_signal seulement, '
  'lue par la direction seule, publiee dans Realtime. 512 lignes au plus. '
  'JAMAIS DE CONTRAINTE DIFFEREE ICI : le signal s''ecrit a la validation, ou seul son propre bloc avale les erreurs ; une '
  'contrainte differee serait verifiee apres lui, et son echec annulerait l''entree en salle qu''il annonce.';

CREATE FUNCTION private.cours_signaler() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' SET lock_timeout TO '200ms' AS $f$
DECLARE
  v_cours uuid[];
BEGIN
  IF pg_catalog.current_setting('rewayah.cours_signal_arrete', true) = '1' THEN RETURN NULL; END IF;
  BEGIN
    IF TG_TABLE_NAME = 'sessions' THEN
      v_cours := ARRAY[NEW.id];
    ELSIF TG_TABLE_NAME = 'absences_eleve' THEN
      -- Une absence annoncee ou retiree : les cours de cet eleve autour de maintenant.
      v_cours := ARRAY(SELECT s.id FROM public.groupe_membres m JOIN public.sessions s ON s.groupe_id = m.groupe_id
                        WHERE m.student_id = NEW.eleve_id AND m.left_at IS NULL AND s.deleted_at IS NULL
                          AND s.started_at > pg_catalog.now() - interval '1 day'
                          AND s.started_at < pg_catalog.now() + interval '1 day');
    ELSE
      v_cours := ARRAY[NEW.session_id];
    END IF;
    -- Dans l'ordre des places : deux transactions ne se bloquent pas l'une l'autre ici.
    INSERT INTO public.cours_signaux AS s (place, session_id)
    SELECT DISTINCT ON (p) p, c FROM (
      SELECT (pg_catalog.hashtextextended(c::text, 0) & 511)::smallint AS p, c FROM pg_catalog.unnest(v_cours) c) q ORDER BY p, c
    ON CONFLICT (place) DO UPDATE
      SET session_id = excluded.session_id, rang = s.rang + 1, change_le = pg_catalog.clock_timestamp();
  EXCEPTION WHEN OTHERS THEN
    PERFORM pg_catalog.set_config('rewayah.cours_signal_arrete', '1', true);
    RAISE WARNING 'cours : signal non pose (%)', SQLSTATE;
  END;
  RETURN NULL;
END $f$;
REVOKE ALL ON FUNCTION private.cours_signaler() FROM PUBLIC, anon, authenticated, service_role;
COMMENT ON FUNCTION private.cours_signaler() IS
  'Avance le rang du cours dans cours_signaux. Ne fait jamais echouer ni attendre l''ecriture qui le declenche.';

CREATE CONSTRAINT TRIGGER cours_signal AFTER INSERT ON public.session_events
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (NEW.event_type IN ('joined', 'left'))
  EXECUTE FUNCTION private.cours_signaler();
CREATE CONSTRAINT TRIGGER cours_signal AFTER INSERT ON public.remplacements_seance
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION private.cours_signaler();
CREATE CONSTRAINT TRIGGER cours_signal AFTER INSERT OR UPDATE ON public.salle_exclusions
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION private.cours_signaler();
CREATE CONSTRAINT TRIGGER cours_signal AFTER INSERT OR UPDATE ON public.seances_reportees
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION private.cours_signaler();
CREATE CONSTRAINT TRIGGER cours_signal AFTER INSERT OR UPDATE ON public.absences_eleve
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION private.cours_signaler();
-- Un cours deplace, annule, termine ou change de main ; seulement autour de maintenant : poser les cours d'un mois ne dit
-- rien a personne. Un paiement regle attend la relecture de la minute.
CREATE CONSTRAINT TRIGGER cours_signal AFTER UPDATE OF started_at, ended_at, status, deleted_at, teacher_id ON public.sessions
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (
    (OLD.started_at, OLD.ended_at, OLD.status, OLD.deleted_at, OLD.teacher_id)
      IS DISTINCT FROM (NEW.started_at, NEW.ended_at, NEW.status, NEW.deleted_at, NEW.teacher_id)
    AND LEAST(OLD.started_at, NEW.started_at) < pg_catalog.now() + interval '1 day'
    AND GREATEST(OLD.ended_at, NEW.ended_at) > pg_catalog.now() - interval '1 day')
  EXECUTE FUNCTION private.cours_signaler();

-- Rien sur un Postgres sans publication (CI, rejeu local).
DO $realtime$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_publication p WHERE p.pubname = 'supabase_realtime')
     AND NOT EXISTS (SELECT 1 FROM pg_catalog.pg_publication_tables p WHERE p.pubname = 'supabase_realtime'
                        AND p.schemaname = 'public' AND p.tablename = 'cours_signaux') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.cours_signaux;
  END IF;
END $realtime$;

DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON public.cours_signaux FROM agent_ro;
    REVOKE ALL ON FUNCTION private.cours_signaler() FROM agent_ro;
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'public.cours_signaux'::regclass)
     OR pg_catalog.has_table_privilege('anon', 'public.cours_signaux', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.cours_signaux', 'INSERT, UPDATE') THEN
    RAISE EXCEPTION 'cours_signaux : droits inattendus';
  END IF;
END $postflight$;
