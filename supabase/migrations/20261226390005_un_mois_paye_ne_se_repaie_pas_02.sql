DO $m$ DECLARE t text := $charge$-- ---------------------------------------------------------------------------
-- 2. Le verrou : un foyer, un paiement ouvert, relu a l'ouverture
-- ---------------------------------------------------------------------------
SET LOCAL lock_timeout = '5s';
DO $ouverts$
DECLARE
  v_n integer;
BEGIN
  SELECT count(*) INTO v_n FROM (
    SELECT c.household_id FROM public.commandes_recharge c
     WHERE c.etat = 'awaiting_confirmation' GROUP BY c.household_id HAVING count(*) > 1) x;
  IF v_n > 0 THEN
    RAISE EXCEPTION 'S1a : % foyer(s) ont deux paiements ouverts en meme temps ; attendre 35 minutes que le menage les close, puis recommencer', v_n;
  END IF;
END
$ouverts$;
ALTER TABLE public.commandes_recharge ADD COLUMN IF NOT EXISTS session_ouverte_le timestamptz;
COMMENT ON COLUMN public.commandes_recharge.session_ouverte_le IS
  'S1a (24/12/2026) : quand le formulaire de carte en cours a ete ouvert (une reprise en ouvre un neuf, 30 minutes).';
CREATE UNIQUE INDEX IF NOT EXISTS commandes_recharge_un_paiement_ouvert
  ON public.commandes_recharge (household_id) WHERE etat = 'awaiting_confirmation';

-- Une commande est encore payable quand chacune de ses parts est encore une offre du serveur, au meme montant.
CREATE OR REPLACE FUNCTION private.rch_commande_payable(p_commande uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT NOT EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a
                      WHERE a.commande_id = p_commande
                        AND NOT private.rch_ligne_valide(a.profile_id, a.montant_mineur, a.nb_mois, a.dette_mineur, a.mois_debut))
     AND NOT EXISTS (SELECT 1 FROM public.commandes_recharge c
                       JOIN public.dettes_famille d ON d.id = ANY (c.dettes_famille_ids)
                      WHERE c.id = p_commande AND d.reglee_le IS NOT NULL);
$f$;
REVOKE ALL ON FUNCTION private.rch_commande_payable(uuid) FROM public, anon, authenticated, service_role;

-- La relecture vient APRES l'UPDATE qui prend l'index : elle lit l'etat le plus recent du foyer.
SELECT pg_temp.remplacer('public.recharge_attacher_session(uuid,uuid,text,text,text)',
$a$         etat = 'awaiting_confirmation'
   WHERE$a$,
$b$         etat = 'awaiting_confirmation', session_ouverte_le = pg_catalog.clock_timestamp()
   WHERE$b$);
SELECT pg_temp.remplacer('public.recharge_attacher_session(uuid,uuid,text,text,text)',
$a$    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;$a$,
$b$    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;
  -- S1a : relue avant que le formulaire de carte sorte.
  IF NOT private.rch_commande_payable(p_commande) THEN
    RAISE EXCEPTION 'le montant a changé, vérifiez à nouveau' USING ERRCODE = '22023';
  END IF;$b$);
SELECT pg_temp.remplacer('public.recharge_remplacer_session(uuid,uuid,text,text,text,text)',
$a$     SET session_prestataire = p_session, url_paiement = p_url, environnement = p_environnement
   WHERE id = p_commande AND titulaire = p_titulaire
     AND etat = 'awaiting_confirmation' AND session_prestataire = p_ancienne;$a$,
$b$     SET session_prestataire = p_session, url_paiement = p_url, environnement = p_environnement,
         -- S1a : l'avis « expiree » de l'ancienne session peut arriver avant ce remplacement.
         etat = 'awaiting_confirmation', motif = NULL, session_ouverte_le = pg_catalog.clock_timestamp()
   WHERE id = p_commande AND titulaire = p_titulaire
     AND etat IN ('awaiting_confirmation', 'stale') AND session_prestataire = p_ancienne;$b$);
SELECT pg_temp.remplacer('public.recharge_remplacer_session(uuid,uuid,text,text,text,text)',
$a$    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;$a$,
$b$    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;
  -- S1a : relue avant que le formulaire de carte sorte.
  IF NOT private.rch_commande_payable(p_commande) THEN
    RAISE EXCEPTION 'le montant a changé, vérifiez à nouveau' USING ERRCODE = '22023';
  END IF;$b$);

-- recharge_payer nomme les autres paiements du foyer dont Stripe n'a pas confirme la fermeture ; la fonction Edge les
-- ferme avant d'en ouvrir un.
SELECT pg_temp.remplacer('public.recharge_payer(uuid,uuid)',
$a$    'urlPaiement', CASE WHEN v_c.etat = 'awaiting_confirmation' THEN v_c.url_paiement END,$a$,
$b$    'urlPaiement', CASE WHEN v_c.etat = 'awaiting_confirmation' THEN v_c.url_paiement END,
    'ouvertes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                             'commandeId', o.id, 'session', o.session_prestataire) ORDER BY o.cree_le DESC)
                   FROM public.commandes_recharge o
                  WHERE o.household_id = v_c.household_id AND o.id <> v_c.id AND o.session_prestataire IS NOT NULL
                    AND (o.etat = 'awaiting_confirmation'
                         OR (o.etat = 'stale' AND NOT EXISTS (
                               SELECT 1 FROM public.paiement_webhooks w
                                WHERE w.commande_id = o.id
                                  AND w.type IN ('checkout.session.expired', 'checkout.session.async_payment_failed')
                                  AND w.recu_le >= coalesce(o.session_ouverte_le, o.cree_le))))), '[]'::jsonb),$b$);

-- Un paiement differe refuse par la banque se lit « refuse », meme apres le menage. Si Stripe dit ensuite qu'il est
-- paye, l'argent se credite : jamais pris sans credit.
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
$a$motif = 'paiement_refuse'
     WHERE id = v_c.id AND etat IN ('awaiting_confirmation', 'preparing');$a$,
$b$motif = 'paiement_refuse'
     WHERE id = v_c.id AND etat IN ('awaiting_confirmation', 'preparing', 'stale');  -- S1a$b$);
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
$a$    ELSIF v_c.etat NOT IN ('awaiting_confirmation', 'preparing', 'stale') THEN$a$,
$b$    ELSIF v_c.etat NOT IN ('awaiting_confirmation', 'preparing', 'stale')
          AND NOT (v_c.etat = 'failed' AND v_c.motif = 'paiement_refuse') THEN  -- S1a$b$);

-- Le menage compte depuis l'ouverture du formulaire, plus depuis la creation de la commande.
SELECT pg_temp.remplacer('private.recharge_clore_abandonnees()',
$a$     AND c.cree_le < CASE WHEN$a$,
$b$     AND coalesce(c.session_ouverte_le, c.cree_le) < CASE WHEN$b$);

$charge$; BEGIN IF pg_catalog.md5(t) <> 'af3a56c85f7782793971685d20615957' THEN RAISE EXCEPTION 'morceau 2 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.rch_accorder_mois_rendus(uuid)') IS NULL THEN
  RAISE EXCEPTION 'morceau 2 : le morceau 1 n''est pas installe, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.rch_commande_payable(uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 2 : deja installe, rien n''est refait'; END IF;
DECLARE o text := $outil$CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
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
$outil$; BEGIN
  IF pg_catalog.md5(o) <> '886ece17e562f5db402d3568bbbdbda1' THEN RAISE EXCEPTION 'morceau 2 : outil abime, rien n''est installe'; END IF;
  EXECUTE o; END;
EXECUTE t; END $m$;
