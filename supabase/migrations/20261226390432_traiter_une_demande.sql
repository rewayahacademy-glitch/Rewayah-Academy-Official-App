-- PAIEMENT S2b (25/12/2026) : « Traiter la demande » se montre dans la cloche de la direction tant qu'une demande de
-- remboursement attend, et disparait des qu'elle est acceptee, refusee ou retiree, quel que soit l'ecran employe.
-- La famille est seulement informee : son avis ne demande aucun geste.
-- Ne touche pas private.notifications_clore_gestes() (reecrite par 20261226390230) : la fin se lit sur la demande elle-meme.
-- Aucune donnee de personne ecrite a l'installation. Mots d'effacement : aucun. Rejouable : oui.
-- A installer apres 20261226390430 et avant 20261226390435, qui ouvre les demandes.
-- Must-pass : supabase/tests/scenarios_s2b_demande.sql (section 19).

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.demandes_remboursement') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_clore(text[],text)') IS NULL THEN
    RAISE EXCEPTION 'S2b : installer d''abord 20261226390400 (les demandes de remboursement)';
  END IF;
END
$preflight$;

-- 1. Un avis de demande, cote direction, attend un geste. Une seule ligne ajoutee, le reste mot pour mot.
DO $geste$
DECLARE
  v_f regprocedure := 'private.notification_geste_requis(text,jsonb)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre text := 'OR (p_evenement = ''litige_ouvert''';
  v_neuf text := 'OR (p_evenement = ''remboursement_demande'' AND p_params ? ''demande_id''  -- S2b
          AND coalesce(p_params ->> ''portee'', '''') = ''direction'')
      ';
BEGIN
  IF pg_catalog.strpos(v_def, '''remboursement_demande''') > 0 THEN
    RETURN;  -- deja installe
  END IF;
  IF (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, ''))) <> pg_catalog.length(v_ancre) THEN
    RAISE EXCEPTION 'S2b : private.notification_geste_requis a un texte inattendu, rien n''est installe';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre, v_neuf || v_ancre);
END
$geste$;

-- 2. La demande n'attend plus : le geste est fait, pour toute la direction.
CREATE OR REPLACE FUNCTION private.remb_clore_avis() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_source text := CASE WHEN NEW.origine = 'depart' THEN 'depart:' || NEW.profile_id::text ELSE NEW.id::text END;
  v_suivante uuid;
BEGIN
  IF NEW.origine = 'depart' THEN
    -- Un depart, plusieurs paiements, un seul avis : il mene a la prochaine demande qui attend encore.
    SELECT d.id INTO v_suivante FROM public.demandes_remboursement d
     WHERE d.profile_id = NEW.profile_id AND d.origine = 'depart' AND d.etat = 'ouverte' ORDER BY d.demande_le, d.id LIMIT 1;
  END IF;
  IF v_suivante IS NULL THEN
    PERFORM private.push1_clore(ARRAY['remboursement_demande'], v_source);
  ELSE
    UPDATE public.notifications n
       SET params = n.params || pg_catalog.jsonb_build_object('demande_id', v_suivante)
     WHERE n.evenement = 'remboursement_demande' AND n.params ->> 'source_id' = v_source
       AND n.params ->> 'demande_id' = NEW.id::text AND n.geste_requis AND n.geste_fait_le IS NULL;
  END IF;
  RETURN NULL;
END;
$f$;
REVOKE ALL ON FUNCTION private.remb_clore_avis() FROM public, anon, authenticated, service_role;
CREATE OR REPLACE TRIGGER s2b_remb_clore_avis AFTER UPDATE OF etat ON public.demandes_remboursement
  FOR EACH ROW WHEN (OLD.etat = 'ouverte' AND NEW.etat <> 'ouverte') EXECUTE FUNCTION private.remb_clore_avis();
