-- CLASSES « EN CE MOMENT », 1 sur 3 (directeur, 02/01/2027 : « que le systeme soit intelligent et sache bien parler et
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
--   * sans cle etrangere : il ne verrouille jamais la seance.
-- Un signal perdu se rattrape : l'ecran relit tout chaque minute.

CREATE TABLE public.cours_signaux (
  session_id uuid PRIMARY KEY,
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
  'lue par la direction seule, publiee dans Realtime.';

CREATE FUNCTION private.cours_signaler() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' SET lock_timeout TO '200ms' AS $f$
BEGIN
  BEGIN
    INSERT INTO public.cours_signaux AS s (session_id) VALUES (NEW.session_id)
    ON CONFLICT (session_id) DO UPDATE SET rang = s.rang + 1, change_le = pg_catalog.clock_timestamp();
  EXCEPTION WHEN OTHERS THEN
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
