-- PAIEMENT S2f (25/12/2026) : un mois qui commence le jour d'un depart enregistre, ou apres, n'est ni du ni propose.
-- Les factures ne l'emettent deja plus (private.remb_parti) ; la page de paiement le montrait encore jusqu'a la sortie.
-- Un mois d'avant le depart reste du et payable. Depart annule ou eleve reinscrit : tout redevient comme avant.
-- Une page de paiement deja ouverte n'est pas fermee : l'argent recu va au compte de l'eleve.
-- L'inscription (le premier mois paye avec une demande) ne change pas. Aucune donnee ecrite, aucun mot d'effacement.
-- Rejouable : oui. A installer apres 20261226390465. Must-pass : supabase/tests/scenarios_s2f_apres_depart.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.remb_parti(uuid,date)') IS NULL
     OR pg_catalog.to_regprocedure('private.rch_solde_libre(uuid)') IS NULL THEN
    RAISE EXCEPTION 'S2f : installer d''abord 20261226390000 a 390250, puis 20261226390300 a 390465';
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

-- Le mois courant pas encore facture : comme la facture, il ne se compte pas pour un eleve parti.
SELECT pg_temp.remplacer('private.rch_dette(uuid)',
$a$     AND NOT private.fac_en_essai(p_profil, v_pol) THEN$a$,
$b$     AND NOT private.remb_parti(p_profil, v_m0)
     AND NOT private.fac_en_essai(p_profil, v_pol) THEN$b$);

-- Les mois d'avance s'arretent au dernier qui commence avant le depart.
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$      EXIT WHEN v_a IS NULL;$a$,
$b$      EXIT WHEN v_a IS NULL OR private.remb_parti(p_profil, (v_debut + pg_catalog.make_interval(months => n - 1))::date);$b$);
