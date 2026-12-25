-- PAIEMENT A VERIFIER 4/4 (25/12/2026) : la banque se manifeste apres coup.
-- Une contestation sur un paiement a verifier, ouvert ou clos, n'etait dite a personne : la direction est prevenue, et le
-- dossier le montre. Un remboursement refuse par la banque dans la devise recue, quand ce n'est pas celle de la commande,
-- etait ignore : il est note, le cas se rouvre, la direction est prevenue. Aucun argent ne bouge tout seul.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226390230.
-- Must-pass : supabase/tests/scenarios_paiement_a_verifier_suites.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.pav_dire(uuid,text,jsonb,text,boolean)') IS NULL THEN
    RAISE EXCEPTION 'PAV : installer d''abord 20261226390230 (les avis)';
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

-- 1. La contestation : ouverte, puis close, dans l'ordre ou le desordre. Une demande de renseignement de la banque est notee
-- sans alerte, comme pour un paiement ordinaire.
CREATE OR REPLACE FUNCTION private.pav_litige(p_commande uuid, p_type text, p_environnement text, p_montant bigint, p_devise text,
  p_litige text, p_statut text, p_frais bigint) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_clos boolean := p_type = 'charge.dispute.closed';
  l public.litiges_paiement;
  v_statut text := CASE WHEN coalesce(p_statut, '') LIKE 'warning%' THEN CASE WHEN v_clos THEN 'enquete_close' ELSE 'enquete' END
                        WHEN NOT v_clos THEN 'ouvert' WHEN p_statut = 'won' THEN 'gagne' ELSE 'perdu' END;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.paiements_a_verifier v WHERE v.commande_id = p_commande) THEN
    RETURN 'etat_failed';
  ELSIF p_litige IS NULL THEN
    RETURN 'litige_sans_identifiant';
  END IF;
  SELECT * INTO l FROM public.litiges_paiement x WHERE x.id = p_litige FOR UPDATE;
  IF l.clos_le IS NOT NULL THEN
    RETURN 'litige_deja_clos';
  ELSIF l.id IS NOT NULL AND NOT v_clos THEN
    RETURN 'litige_deja_ouvert';
  END IF;
  INSERT INTO public.litiges_paiement (id, commande_id, environnement, montant_mineur, devise, statut, frais_mineur, clos_le)
  SELECT p_litige, c.id, p_environnement, greatest(coalesce(p_montant, 0), 0),
         coalesce(pg_catalog.substring(pg_catalog.upper(p_devise), '^[A-Z]{3}$'), c.devise), v_statut,
         CASE WHEN v_statut = 'perdu' THEN greatest(coalesce(p_frais, 0), 0) END,
         CASE WHEN v_clos THEN pg_catalog.clock_timestamp() END
    FROM public.commandes_recharge c WHERE c.id = p_commande
  ON CONFLICT (id) DO UPDATE SET statut = EXCLUDED.statut, frais_mineur = EXCLUDED.frais_mineur, clos_le = EXCLUDED.clos_le;
  PERFORM public.log_sensitive_access('paiement_a_verifier_litige', 'litiges_paiement', p_litige,
    pg_catalog.jsonb_build_object('commande_id', p_commande, 'statut', v_statut));
  IF v_statut IN ('ouvert', 'gagne', 'perdu') AND p_environnement = 'live' THEN
    -- La comptabilite recoit la copie de l'avis de la direction, comme pour tout litige.
    PERFORM private.pav_dire(p_commande, CASE WHEN v_clos THEN 'litige_clos' ELSE 'litige_ouvert' END,
      CASE WHEN v_clos THEN pg_catalog.jsonb_build_object('issue', v_statut) ELSE '{}'::jsonb END,
      'pav_litige:' || p_litige || ':' || v_statut, false);
  END IF;
  RETURN CASE v_statut WHEN 'ouvert' THEN 'litige_ouvert' WHEN 'gagne' THEN 'litige_gagne' WHEN 'perdu' THEN 'litige_perdu'
              ELSE v_statut END;
END;
$f$;
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$  ELSIF v_c.etat = 'failed' AND p_type = 'charge.refunded' THEN  -- PAV$a$,
$b$  ELSIF v_c.etat = 'failed' AND p_type IN ('charge.dispute.created', 'charge.dispute.closed') THEN  -- PAV
    v_issue := private.pav_litige(v_c.id, p_type, p_environnement, p_montant, p_devise, p_litige, p_statut, p_frais);
  ELSIF v_c.etat = 'failed' AND p_type = 'charge.refunded' THEN  -- PAV$b$);

-- 2. Le remboursement refuse dans la devise recue. La ligne ecrite rouvre le cas (declencheur pav_refus).
CREATE OR REPLACE FUNCTION private.pav_echec_devise(p_commande uuid, p_environnement text, p_remboursement text, p_montant bigint,
  p_devise text, p_statut text, p_cause text, p_evenement text) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_devise text := pg_catalog.upper(p_devise);
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.paiements_a_verifier v WHERE v.commande_id = p_commande AND v.recu_devise = v_devise) THEN
    RETURN 'devise_differente';
  END IF;
  INSERT INTO public.remboursements_echecs (remboursement_stripe, environnement, commande_id, montant_mineur, devise,
    statut_stripe, cause, phrase, evenement_id)
  VALUES (p_remboursement, p_environnement, p_commande, greatest(coalesce(p_montant, 0), 0), v_devise, p_statut, p_cause,
    pg_catalog.format('Remboursement de %s %s refusé par Stripe le %s (cause : %s). Aucune somme n''avait été retirée d''un solde ; la direction la rend autrement.',
      pg_catalog.to_char(coalesce(p_montant, 0) / 100.0, 'FM999999990.00'), v_devise,
      pg_catalog.to_char(private.fac_aujourdhui(), 'DD/MM/YYYY'), p_cause), p_evenement);
  PERFORM private.notifier_direction('remboursement_echec', pg_catalog.jsonb_build_object('commande_id', p_commande,
      'cause', p_cause, 'montant_mineur', p_montant, 'devise', v_devise),
    '/admin/finance/paiements', '/comptable/tresorerie/paiements-familles', 'echec:' || p_remboursement);
  RETURN 'echec_note';
END;
$f$;
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$      v_issue := 'devise_differente';$a$,
$b$      v_issue := private.pav_echec_devise(v_c.id, p_environnement, p_remboursement, p_montant, p_devise, p_statut, v_cause,  -- PAV
        p_evenement);$b$);
REVOKE ALL ON FUNCTION private.pav_litige(uuid, text, text, bigint, text, text, text, bigint),
  private.pav_echec_devise(uuid, text, text, bigint, text, text, text, text) FROM public, anon, authenticated, service_role;
