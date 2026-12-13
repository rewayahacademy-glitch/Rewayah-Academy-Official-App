-- REGLAGES-CLASSES (13/12/2026) : le directeur regle lui-meme le minimum et les maximums d'une classe.
-- Demande du directeur (13/12/2026) : le minimum d'eleves pour ouvrir une classe et le maximum par classe se reglent dans
-- la page Regles de la direction. Ces quatre reglages EXISTENT deja ; aucun nouveau reglage, aucune nouvelle constante :
--   groupe.minimum_lancement   (0043, 4 depuis 20261017110800 ; 4 en production)
--   groupe.capacite_enfant     (0043 ; 5 en production)
--   groupe.capacite_adulte     (0043 ; 6 en production)
--   groupe.capacite_debutant   (20261017110800 ; 4 en production)
-- L'ecriture passe par le meme chemin que toutes les lignes de la page : UPDATE de public.app_config sous la policy
-- app_config_admin_update (direction active, 20261017100800), journal app_config_history (0001).
--
-- Ce fichier ajoute une garde serveur, et rien d'autre : le declencheur app_config_classes_bornes refuse
--   * une valeur qui n'est pas un nombre entier de 1 a 1000 (SQLSTATE 22023). 1000 : plafond de garde, bien au-dela de
--     toute classe (6 en production), pour qu'une valeur geante soit refusee par une phrase et non par un debordement ;
--   * une ecriture qui rendrait le minimum plus grand qu'un des trois maximums (SQLSTATE 23514).
-- Le message commence par "bornes des classes : ", que l'ecran reconnait pour dire une phrase vraie.
-- Un entier ecrit 4.0 est ecrit 4. La cle ne se renomme pas (42501). Les valeurs de production (4 <= 5, 6, 4) passent.
-- Le nom du declencheur precede app_config_history (ordre alphabetique) : le journal garde la valeur ecrite.
--
-- MOTS D'EFFACEMENT : zero (le declencheur est pose par CREATE OR REPLACE TRIGGER, rejouable). Aucun effacement de
-- donnees, aucune ecriture de donnees. Sans BEGIN ni COMMIT de premier niveau. Code executable en ASCII.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.app_config') IS NULL THEN
    RAISE EXCEPTION 'REGLAGES-CLASSES : table public.app_config absente';
  END IF;
  -- Les valeurs en place doivent deja respecter la regle : sinon la prochaine ecriture serait refusee sans raison lisible.
  IF EXISTS (
    SELECT 1
      FROM public.app_config m, public.app_config c
     WHERE m.key = 'groupe.minimum_lancement'
       AND c.key IN ('groupe.capacite_enfant', 'groupe.capacite_adulte', 'groupe.capacite_debutant')
       AND pg_catalog.jsonb_typeof(m.value) = 'number' AND pg_catalog.jsonb_typeof(c.value) = 'number'
       AND (m.value #>> '{}')::numeric > (c.value #>> '{}')::numeric
  ) THEN
    RAISE EXCEPTION 'REGLAGES-CLASSES : le minimum en place depasse deja un maximum ; le directeur tranche avant d''installer';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.classes_bornes_valider()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $f$
DECLARE
  c_cles constant text[] := ARRAY['groupe.minimum_lancement', 'groupe.capacite_enfant',
                                   'groupe.capacite_adulte', 'groupe.capacite_debutant'];
  v_n numeric;
  v_minimum numeric;
  v_capacite numeric;
  v_cle_capacite text;
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.key = ANY (c_cles) AND NEW.key IS DISTINCT FROM OLD.key THEN
    RAISE EXCEPTION 'le reglage % garde son nom : seule sa valeur se change', OLD.key
      USING ERRCODE = '42501';
  END IF;
  IF NOT (NEW.key = ANY (c_cles)) THEN
    RETURN NEW;
  END IF;

  IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number' THEN
    RAISE EXCEPTION 'bornes des classes : % attend un nombre entier de 1 a 1000', NEW.key
      USING ERRCODE = '22023';
  END IF;
  v_n := (NEW.value #>> '{}')::numeric;
  IF NOT coalesce(v_n = pg_catalog.trunc(v_n) AND v_n BETWEEN 1 AND 1000, false) THEN
    RAISE EXCEPTION 'bornes des classes : % attend un nombre entier de 1 a 1000', NEW.key
      USING ERRCODE = '22023';
  END IF;
  NEW.value := pg_catalog.to_jsonb(v_n::integer);

  -- Le minimum, tel qu'il sera apres l'ecriture.
  IF NEW.key = 'groupe.minimum_lancement' THEN
    v_minimum := v_n;
  ELSE
    SELECT (c.value #>> '{}')::numeric INTO v_minimum
      FROM public.app_config c
     WHERE c.key = 'groupe.minimum_lancement' AND pg_catalog.jsonb_typeof(c.value) = 'number';
  END IF;
  IF v_minimum IS NULL THEN
    RETURN NEW;
  END IF;

  -- Chaque maximum, tel qu'il sera apres l'ecriture, doit valoir au moins le minimum.
  FOREACH v_cle_capacite IN ARRAY c_cles[2:4] LOOP
    IF NEW.key = v_cle_capacite THEN
      v_capacite := v_n;
    ELSE
      v_capacite := NULL;
      SELECT (c.value #>> '{}')::numeric INTO v_capacite
        FROM public.app_config c
       WHERE c.key = v_cle_capacite AND pg_catalog.jsonb_typeof(c.value) = 'number';
    END IF;
    IF v_capacite IS NOT NULL AND v_minimum > v_capacite THEN
      RAISE EXCEPTION 'bornes des classes : le minimum pour ouvrir une classe (%) depasse le maximum % (%)',
        v_minimum::integer, v_cle_capacite, v_capacite::integer
        USING ERRCODE = '23514';
    END IF;
  END LOOP;
  RETURN NEW;
END;
$f$;

CREATE OR REPLACE TRIGGER app_config_classes_bornes
  BEFORE INSERT OR UPDATE ON public.app_config
  FOR EACH ROW EXECUTE FUNCTION private.classes_bornes_valider();

DO $postflight$
DECLARE
  v_f regprocedure := 'private.classes_bornes_valider()'::regprocedure;
BEGIN
  ALTER FUNCTION private.classes_bornes_valider() OWNER TO postgres;
  REVOKE ALL ON FUNCTION private.classes_bornes_valider() FROM PUBLIC, anon, authenticated, service_role;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION private.classes_bornes_valider() FROM agent_ro;
  END IF;
  IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'REGLAGES-CLASSES : un role de l''API peut executer la validation';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_trigger t
       WHERE t.tgrelid = 'public.app_config'::regclass AND NOT t.tgisinternal
         AND t.tgname = 'app_config_classes_bornes' AND t.tgenabled = 'O') <> 1
     OR 'app_config_classes_bornes' COLLATE "C" >= 'app_config_history' COLLATE "C" THEN
    RAISE EXCEPTION 'REGLAGES-CLASSES : declencheur absent ou apres le journal';
  END IF;
END
$postflight$;

COMMENT ON FUNCTION private.classes_bornes_valider() IS
  'REGLAGES-CLASSES: guard_type=TRIGGER; groupe.minimum_lancement et les trois capacites : entiers >= 1, minimum <= chaque capacite ; date=2026-12-13.';
