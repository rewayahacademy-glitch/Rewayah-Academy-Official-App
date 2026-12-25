-- CAHIER-PAR-ELEVE, étape 1, fichier 5 : l'avis de fin de cours à l'enseignant dit vrai (pilote, 25/12/2026 : il réclamait
-- un cahier « même quand il a déjà envoyé son point », deux cas lus en production).
--
--   * l'avis ne part plus quand le point de la séance est déjà envoyé ;
--   * le point envoyé ensuite s'écrit sur l'avis déjà parti (`cahier_depose` passe à vrai) : la cloche ne réclame plus rien.
-- L'avis de la famille ne change pas. Aucun nouvel avis. Les phrases sont dans l'application.
-- Prérequis : 20261211294000. Rejouable. Scénario : scenarios_cahier_par_eleve.sql (11).

DO $avis$
DECLARE
  v_f constant regprocedure := 'private.avis_seance_terminee_enseignant(uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre constant text := $a$  IF v_ens IS NULL THEN
    RETURN 0;
  END IF;$a$;
BEGIN
  IF pg_catalog.strpos(v_def, 'public.point_seance ') > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_ancre, '')) <> pg_catalog.length(v_ancre) THEN
    RAISE EXCEPTION 'CAHIER : ancre absente ou répétée dans %', v_f;
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre, $n$  IF v_ens IS NULL
     OR EXISTS (SELECT 1 FROM public.point_seance pt WHERE pt.session_id = p_session) THEN
    RETURN 0;
  END IF;$n$);
END;
$avis$;

CREATE OR REPLACE FUNCTION private.avis_seance_terminee_point_envoye()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  UPDATE public.notifications n
     SET params = n.params || '{"cahier_depose": true}'::jsonb
   WHERE n.evenement = 'seance_terminee' AND n.params ->> 'session_id' = NEW.session_id::text
     AND n.params ->> 'portee' = 'classe';
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.avis_seance_terminee_point_envoye() OWNER TO postgres;
REVOKE ALL ON FUNCTION private.avis_seance_terminee_point_envoye() FROM PUBLIC, anon, authenticated, service_role;

DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.point_seance'::regclass AND t.tgname = 'avis_seance_terminee_point_envoye') THEN
    CREATE TRIGGER avis_seance_terminee_point_envoye AFTER INSERT ON public.point_seance
      FOR EACH ROW EXECUTE FUNCTION private.avis_seance_terminee_point_envoye();
  END IF;
END;
$declencheur$;

-- Les avis déjà partis pour une séance dont le point est envoyé disent vrai, eux aussi.
UPDATE public.notifications n SET params = n.params || '{"cahier_depose": true}'::jsonb
 WHERE n.evenement = 'seance_terminee' AND n.params ->> 'portee' = 'classe'
   AND n.params ->> 'cahier_depose' IS DISTINCT FROM 'true'
   AND EXISTS (SELECT 1 FROM public.point_seance pt WHERE pt.session_id::text = n.params ->> 'session_id');
