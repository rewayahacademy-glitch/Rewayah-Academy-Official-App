-- PAIEMENT S1b (24/12/2026) : le nouveau prix d'un cours individuel part du premier mois sans facture ni paiement.
-- Regle de 20261222500000 : « une facture emise ne change jamais ». La facture d'un mois peut etre emise avant ce mois :
-- le prix pose ensuite vaut pour le mois d'apres, et la reponse lue par la direction porte ce mois-la (effet_le,
-- prix_suivant_le). Un mois deja paye d'avance garde son prix, comme une facture.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun. Rejouable : oui.
-- A installer apres 20261226390000. Must-pass : supabase/tests/scenarios_s1b_prix_individuel.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.rch_solde_libre(uuid)') IS NULL THEN
    RAISE EXCEPTION 'S1b : installer d''abord 20261226390000 (un mois paye ne se repaie pas)';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261203000000.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0
     AND (pg_catalog.strpos(p_neuf, p_ancre) > 0 OR pg_catalog.strpos(v_def, p_ancre) = 0) THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT S1 : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
  v_com := pg_catalog.obj_description(p_fonction, 'pg_proc');
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION private.ind_effet(p_classe uuid) RETURNS date
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  -- S1b : le mois qui suit le dernier mois facture ou paye d'avance des eleves de la classe ; sinon le mois en cours.
  SELECT greatest(pg_catalog.date_trunc('month', pg_catalog.now())::date,
    (SELECT max((f.mois + interval '1 month')::date) FROM public.factures_mensuelles f
       JOIN public.groupe_membres m ON m.student_id = f.profile_id AND m.groupe_id = p_classe
      WHERE f.annulee_le IS NULL AND (m.left_at IS NULL OR m.left_at >= f.mois)),
    (SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) FROM public.engagements_prepaiement e
       JOIN public.groupe_membres m ON m.student_id = e.profile_id AND m.groupe_id = p_classe AND m.left_at IS NULL
      WHERE e.annule_le IS NULL))
$f$;
REVOKE ALL ON FUNCTION private.ind_effet(uuid) FROM public, anon, authenticated, service_role;

-- Le prochain prix lu par la direction est le premier qui change vraiment.
SELECT pg_temp.remplacer('public.cours_individuel(uuid,bigint)',
$a$   WHERE x.groupe_id = p_classe AND x.effet_le > v_mois ORDER BY x.effet_le LIMIT 1;$a$,
$b$   WHERE x.groupe_id = p_classe AND x.effet_le > v_mois AND x.prix_mineur IS DISTINCT FROM v_prix  -- S1b
   ORDER BY x.effet_le LIMIT 1;$b$);
