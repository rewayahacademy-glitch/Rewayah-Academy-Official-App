-- PAIEMENT S2g (25/12/2026) : un depart enregistre pour le jour meme garde les cours du dernier soir.
-- L'eleve sort de sa classe a la date de Riyad ; chez lui, ce peut etre encore la veille de son depart. La tournee et l'arret
-- accepte lui laissaient deja ces cours (private.remb_dernier_soir) ; public.enregistrer_depart le fait aussi.
-- Reponse et avis inchanges. Aucune donnee ecrite. Rejouable : oui. A installer apres 20261226390470.
-- Must-pass : supabase/tests/scenarios_s2e_dernier_jour.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.remb_dernier_soir(uuid)') IS NULL THEN
    RAISE EXCEPTION 'S2g : installer d''abord 20261226390300 a 390470';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261203000000.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT S2 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
END;
$$;

-- Le depart du jour meme.
SELECT pg_temp.remplacer('public.enregistrer_depart(uuid,date,text,text,uuid)',
$a$    PERFORM private.ge_sortir_de_classe(p_eleve, pg_catalog.btrim(p_motif), v_acteur);
$a$,
$b$    PERFORM private.ge_sortir_de_classe(p_eleve, pg_catalog.btrim(p_motif), v_acteur);
    PERFORM private.remb_dernier_soir(p_eleve);
$b$);
