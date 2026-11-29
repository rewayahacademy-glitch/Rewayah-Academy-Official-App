-- GE V2-VITRINE VT-S1 (1/4) : la demande peut viser une classe, et les deux reglages de la vitrine.
-- Specification : docs/current/GESTION-ELEVES/VITRINE.md §3.4, §4, §6 (VT-S1).
--   * demandes_horaires_famille.groupe_souhaite_id : la classe que la carte choisie par la famille vise (source 'classe',
--     migration suivante). NULL pour une demande sur un creneau (offre) ou personnalisee.
--   * vitrine.placement_direct_famille (faux) et vitrine.cartes_max (24) : semes sans ecraser, valides.
-- FICHIER SANS EFFACEMENT : une colonne, un index, une fonction de validation, un declencheur, deux lignes de reglage.
-- Aucune donnee de personne n'est modifiee. Sans BEGIN/COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.demandes_horaires_famille') IS NULL OR pg_catalog.to_regclass('public.app_config') IS NULL THEN
    RAISE EXCEPTION 'VT-S1 reglages : tables absentes';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
              WHERE a.attrelid = 'public.demandes_horaires_famille'::regclass AND a.attname = 'groupe_souhaite_id' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'VT-S1 reglages : deja installe';
  END IF;
END
$preflight$;

ALTER TABLE public.demandes_horaires_famille
  ADD COLUMN groupe_souhaite_id uuid REFERENCES public.groupes (id);

COMMENT ON COLUMN public.demandes_horaires_famille.groupe_souhaite_id IS
  'VT-S1 : la classe visee par la carte choisie (source classe). Distincte de groupe_id, qui est la classe validee par la direction.';

CREATE INDEX demandes_horaires_famille_groupe_souhaite_idx
  ON public.demandes_horaires_famille (groupe_souhaite_id) WHERE groupe_souhaite_id IS NOT NULL;

-- Validation des reglages vitrine.% (modele : private.moteur_reglages_valider). Le nom precede app_config_history
-- (ordre alphabetique) pour que le journal garde la valeur ecrite. Ne reagit qu'a INSERT et UPDATE.
CREATE FUNCTION private.vitrine_reglages_valider()
RETURNS trigger
LANGUAGE plpgsql SET search_path = ''
AS $f$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.key LIKE 'vitrine.%' AND NEW.key IS DISTINCT FROM OLD.key THEN
    RAISE EXCEPTION 'le reglage % ne se renomme pas', OLD.key USING ERRCODE = '42501';
  END IF;
  IF NEW.key NOT LIKE 'vitrine.%' THEN
    RETURN NEW;
  END IF;
  IF NEW.key = 'vitrine.placement_direct_famille' THEN
    IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'boolean' THEN
      RAISE EXCEPTION 'reglage % : un booleen est attendu', NEW.key USING ERRCODE = '22023';
    END IF;
  ELSIF NEW.key = 'vitrine.cartes_max' THEN
    IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number'
       OR (NEW.value #>> '{}') !~ '^[0-9]{1,3}$'
       OR (NEW.value #>> '{}')::integer NOT BETWEEN 1 AND 100 THEN
      RAISE EXCEPTION 'reglage % : un entier de 1 a 100 est attendu', NEW.key USING ERRCODE = '22023';
    END IF;
  ELSE
    RAISE EXCEPTION 'reglage vitrine inconnu : %', NEW.key USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$f$;

CREATE TRIGGER app_config_ge_vitrine
  BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW EXECUTE FUNCTION private.vitrine_reglages_valider();

-- Semis : jamais ecrase (un choix de la direction reste).
INSERT INTO public.app_config (key, value) VALUES
  ('vitrine.placement_direct_famille', 'false'::jsonb),
  ('vitrine.cartes_max', '24'::jsonb)
ON CONFLICT (key) DO NOTHING;

DO $postflight$
DECLARE
  v_f regprocedure := 'private.vitrine_reglages_valider()'::regprocedure;
BEGIN
  ALTER FUNCTION private.vitrine_reglages_valider() OWNER TO postgres;
  REVOKE ALL ON FUNCTION private.vitrine_reglages_valider() FROM PUBLIC, anon, authenticated, service_role;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION private.vitrine_reglages_valider() FROM agent_ro;
  END IF;
  IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'VT-S1 reglages : un role de l''API peut executer la validation';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM public.app_config WHERE key IN ('vitrine.placement_direct_famille', 'vitrine.cartes_max')) <> 2 THEN
    RAISE EXCEPTION 'VT-S1 reglages : les deux reglages ne sont pas semes';
  END IF;
END
$postflight$;

COMMENT ON FUNCTION private.vitrine_reglages_valider() IS
  'VT-S1: guard_type=TRIGGER; valide les reglages vitrine.% ; date=2026-11-30.';
