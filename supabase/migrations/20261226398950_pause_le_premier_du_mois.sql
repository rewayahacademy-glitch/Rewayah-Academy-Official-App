-- Une demande de pause dont le mois a commencé ne s'accepte plus, le 1er compris (pilote, 25/12/2026).
--
-- La règle est écrite (LOT-2-CALENDRIER-ET-PAUSES) : « Une demande dont le mois a commencé sans réponse ne s'accepte plus ».
-- Annuler compte le 1er comme commencé (public.pause_annuler, « debut <= aujourd'hui ») ; décider, non (« debut < aujourd'hui ») :
-- ce jour-là, la direction pouvait encore accepter une pause que la famille ne pouvait déjà plus annuler.
-- Un seul signe change dans public.pause_decider, à partir de la fonction en place.
--
-- Aucune donnée écrite. Rejouable. Scénario : supabase/tests/scenarios_calendrier_pauses.sql (« une demande dont le mois a
-- commencé sans réponse ne s'accepte plus »), vert le 1er du mois avec cette migration, rouge sans elle.

DO $migration$
DECLARE
  v_fonction pg_catalog.regprocedure := 'public.pause_decider(uuid,boolean,text)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_fonction);
  v_avant constant text := 'IF p_accepter AND p.debut < private.jour_academie() THEN';
  v_apres constant text := 'IF p_accepter AND p.debut <= private.jour_academie() THEN';
BEGIN
  IF pg_catalog.strpos(v_def, v_apres) > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.md5(v_def) <> 'c9e73a130b674916a696f44c8383447b' THEN
    RAISE EXCEPTION 'pause_decider a changé (md5 %), rien n''est changé', pg_catalog.md5(v_def);
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_avant, v_apres);
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_fonction), v_apres) = 0 THEN
    RAISE EXCEPTION 'le signe n''a pas changé, rien n''est changé';
  END IF;
END
$migration$;
