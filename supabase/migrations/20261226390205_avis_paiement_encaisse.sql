-- PAIEMENT S1c (25/12/2026) : un paiement encaisse dont la somme ne correspond pas n'est pas un paiement qui n'a pas abouti.
-- La famille ne recoit plus « Votre paiement n'a pas abouti » dans ce cas : l'avis est faux et l'invite a payer une seconde
-- fois. La notification n'etant pas ecrite, ni push ni courriel ne partent. La direction reste prevenue, comme avant.
-- Un paiement refuse par la banque previent toujours la famille.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun. Rejouable : oui. Ne depend d'aucun autre lot du paiement.
-- Must-pass : supabase/tests/scenarios_s1c_avis_paiement.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';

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

-- Une seule condition, a l'envoi a la famille ; l'envoi a la direction, plus bas dans la fonction, ne change pas.
SELECT pg_temp.remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)',
$a$   WHERE d.destinataire IS NOT NULL;$a$,
$b$   WHERE d.destinataire IS NOT NULL
     -- S1c : l'argent est chez Stripe, la direction verifie ; « n'a pas abouti » serait faux.
     AND NOT (p_evenement = 'paiement_echoue' AND v_c.motif IS NOT DISTINCT FROM 'montant_incoherent');$b$);

DO $postflight$
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.fac_notifier_remboursement(uuid,text,jsonb)'::regprocedure),
                       'S1c : l''argent est chez Stripe') = 0 THEN
    RAISE EXCEPTION 'S1c : fac_notifier_remboursement non retouchee';
  END IF;
END
$postflight$;
