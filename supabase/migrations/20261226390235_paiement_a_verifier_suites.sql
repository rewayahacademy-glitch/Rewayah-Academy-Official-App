-- PAIEMENT A VERIFIER 5/6 (25/12/2026) : la banque se manifeste apres coup.
-- Une contestation d'un paiement a verifier suit le chemin de tout paiement conteste (remboursement_evenement_stripe), pas un
-- second. Ouverte : la somme deja comptee sort du solde et l'acces est suspendu comme pour un impaye. Gagnee : tout revient seul,
-- une fois. Perdue : remboursement total, et les frais a la famille. DECISION-TARIFS, 23/11/2026 : « Les frais d'une
-- contestation perdue vont a la famille (le payeur), jamais au solde d'un enfant : une ligne de la table dettes_famille, avec son
-- motif » ; FAMILLE-SCENARIOS paragraphe 6, point 8. Une ligne par contestation : jamais deux fois les frais.
-- Tout paiement : une demande de renseignement qui finit « perdue » sous le meme identifiant, ou une fin arrivee avant
-- l'ouverture, vaut une contestation ouverte puis perdue. Gagnee ou close sans suite : rien ne bouge.
-- Un remboursement refuse par la banque dans la devise recue, quand ce n'est pas celle de la commande, est note et rouvre le cas.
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

-- L'avis de remboursement dit la devise rendue, qui peut etre une autre que celle de la commande.
SELECT pg_temp.remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)',
$a$'devise', v_c.devise, 'portee', 'foyer'),$a$, $b$'devise', coalesce(p_params ->> 'devise', v_c.devise), 'portee', 'foyer'),$b$);
SELECT pg_temp.remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)',
$a$'devise', v_c.devise,
$a$, $b$'devise', coalesce(p_params ->> 'devise', v_c.devise),
$b$);
-- La contestation d'un paiement a verifier mene la direction au dossier de l'eleve, ou il se lit ; l'avis le dit, sans somme.
CREATE OR REPLACE FUNCTION private.pav_page(p_commande uuid, p_evenement text) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT '/admin/eleves/' || a.profile_id::text FROM public.commandes_recharge_allocations a
                    WHERE a.commande_id = c.id ORDER BY a.rang LIMIT 1), '/admin/familles/' || c.household_id::text)
    FROM public.commandes_recharge c JOIN public.paiements_a_verifier v ON v.commande_id = c.id
   WHERE c.id = p_commande AND p_evenement IN ('litige_ouvert', 'litige_clos');
$f$;
SELECT pg_temp.remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)',
$a$  SELECT * INTO v_c FROM public.commandes_recharge WHERE id = p_commande;$a$,
$b$  SELECT * INTO v_c FROM public.commandes_recharge WHERE id = p_commande;
  IF private.pav_page(p_commande, p_evenement) IS NOT NULL THEN  -- PAV
    p_params := (p_params - 'montant_mineur') || pg_catalog.jsonb_build_object('a_verifier', true);
  END IF;$b$);
SELECT pg_temp.remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)',
$a$         '/admin/finance/paiements'$a$, $b$         coalesce(private.pav_page(p_commande, p_evenement), '/admin/finance/paiements')$b$);

-- La coupure immediate, sortie de fac_rouvrir_si_negatif sans changement : la meme pour une somme jamais comptee.
CREATE OR REPLACE FUNCTION private.fac_couper(p_profil uuid, p_cause text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_facture uuid;
  v_susp uuid;
  v_dest integer;
  v_jour date := private.fac_aujourdhui();
BEGIN
  SELECT x.id INTO v_facture FROM public.factures_mensuelles x
   WHERE x.profile_id = p_profil AND x.statut = 'a_financer' AND x.total_mineur > 0
     AND x.mois <= private.fac_mois_courant() AND NOT private.fac_bourse_couvre(p_profil, x.mois)
     AND private.fac_manque_jusqu_a(p_profil, x.mois) >= private.rch_minimum_carte()
   ORDER BY x.mois LIMIT 1;
  IF NOT FOUND THEN
    RETURN;
  END IF;
  INSERT INTO public.acces_suspensions_paiement (profile_id, facture_id, jour)
  VALUES (p_profil, v_facture, v_jour)
  ON CONFLICT (profile_id) WHERE retabli_le IS NULL DO NOTHING
  RETURNING id INTO v_susp;
  IF v_susp IS NOT NULL THEN
    v_dest := private.fac_notifier_paiement(p_profil, 'acces_suspendu_paiement',
      pg_catalog.jsonb_build_object('cause', p_cause));
    INSERT INTO public.relances_paiement (facture_id, profile_id, action, jour, destinataires)
    VALUES (v_facture, p_profil, 'suspension', v_jour, v_dest);
    PERFORM public.log_sensitive_access('acces_suspendu_paiement', 'acces_suspensions_paiement', v_susp::text,
      pg_catalog.jsonb_build_object('profile_id', p_profil, 'facture_id', v_facture,
        'cause', p_cause, 'destinataires', v_dest));
  END IF;
END;
$f$;
SELECT pg_temp.remplacer(d.f, pg_catalog.substr(d.def, pg_catalog.strpos(d.def, d.debut)),
         E'  PERFORM private.fac_couper(p_profil, p_cause);\n  RETURN v_n;\nEND;\n$function$\n')
  FROM (SELECT f, pg_catalog.pg_get_functiondef(f) AS def, '  SELECT x.id INTO v_plus_ancienne' AS debut
          FROM (VALUES ('private.fac_rouvrir_si_negatif(uuid,text)'::regprocedure)) v(f)) d
 WHERE pg_catalog.strpos(d.def, d.debut) > 0;

-- Ce que ce chemin ne fait pas pour un paiement a verifier, une fois l'avis de la banque traite : la somme jamais comptee.
CREATE OR REPLACE FUNCTION private.pav_litige(p_commande uuid, p_issue text, p_evenement text, p_environnement text, p_paiement text,
  p_montant bigint, p_devise text, p_litige text, p_statut text, p_frais bigint) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF p_issue IN ('enquete', 'litige_ouvert') THEN  -- la devise recue, qui peut etre une autre que celle de la commande
    UPDATE public.litiges_paiement SET devise = pg_catalog.upper(p_devise) WHERE id = p_litige AND p_devise ~* '^[a-z]{3}$';
  END IF;
  IF p_issue = 'litige_ouvert' THEN
    PERFORM private.fac_couper(a.profile_id, 'litige') FROM public.commandes_recharge_allocations a
      WHERE a.commande_id = p_commande AND private.pav_ouvert(a.profile_id) IS NULL;
  ELSIF p_issue = 'litige_gagne' THEN
    PERFORM private.fac_retablir_acces(a.profile_id, private.fac_aujourdhui()) FROM public.commandes_recharge_allocations a
      WHERE a.commande_id = p_commande;
    PERFORM private.pav_reprendre(p_commande, p_evenement);  -- rendu pendant l'examen
  ELSIF p_issue = 'litige_perdu' THEN  -- tout est repris : plus rien a compter ni a rendre
    UPDATE public.paiements_a_verifier SET clos_le = coalesce(clos_le, pg_catalog.clock_timestamp()), clos_comment = 'conteste'
     WHERE commande_id = p_commande AND coalesce(clos_comment, 'compte') = 'compte'
       AND coalesce(p_montant >= recu_mineur - rendu_mineur, true);
  END IF;
  RETURN p_issue;
END;
$f$;
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$  ELSIF pg_catalog.upper(coalesce(p_devise, '')) <> v_c.devise THEN$a$,
$b$  ELSIF pg_catalog.upper(coalesce(p_devise, '')) <> v_c.devise
        AND (v_c.etat = 'completed' OR NOT private.pav_litige_suivi(v_c.id, p_type)) THEN$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$  UPDATE public.paiement_webhooks SET issue = v_issue, commande_id = v_c.id$a$,
$b$  IF v_c.etat = 'failed' AND private.pav_litige_suivi(v_c.id, p_type) THEN  -- PAV
    v_issue := private.pav_litige(v_c.id, v_issue, p_evenement, p_environnement, p_paiement, p_montant, p_devise, p_litige,
                                  p_statut, p_frais);
  END IF;
  UPDATE public.paiement_webhooks SET issue = v_issue, commande_id = v_c.id$b$);

-- 1. La fin d'une contestation jamais ouverte ici. Perdue : l'ouverture, puis la fin, par le meme chemin que toute autre.
CREATE OR REPLACE FUNCTION private.litige_finir(p_commande uuid, l public.litiges_paiement, p_evenement text, p_environnement text,
  p_paiement text, p_montant bigint, p_devise text, p_litige text, p_statut text, p_frais bigint) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_montant bigint := coalesce(p_montant, l.montant_mineur);
  v_le timestamptz := pg_catalog.clock_timestamp();
BEGIN
  IF p_litige IS NULL THEN
    RETURN 'litige_inconnu';
  ELSIF p_statut = 'lost' THEN
    PERFORM public.remboursement_evenement_stripe(p_evenement || ':ouverture', 'charge.dispute.created', p_environnement,
      p_paiement, v_montant, p_devise, p_litige, p_statut);
    RETURN public.remboursement_evenement_stripe(p_evenement || ':fin', 'charge.dispute.closed', p_environnement,
      p_paiement, v_montant, p_devise, p_litige, p_statut, p_frais);
  ELSIF l.statut = 'enquete_close' THEN
    RETURN 'litige_deja_clos';
  ELSIF l.id IS NOT NULL THEN
    UPDATE public.litiges_paiement SET statut = 'enquete_close', clos_le = v_le WHERE id = l.id;
    RETURN 'enquete_close';
  ELSIF p_statut = 'won' OR p_statut LIKE 'warning%' THEN  -- notee, pour que l'ouverture en retard ne reprenne rien
    INSERT INTO public.litiges_paiement (id, commande_id, environnement, montant_mineur, devise, statut, ouvert_le, clos_le)
    VALUES (p_litige, p_commande, p_environnement, coalesce(p_montant, 0), pg_catalog.upper(p_devise),
            CASE WHEN p_statut = 'won' THEN 'gagne' ELSE 'enquete_close' END, v_le, v_le);
    RETURN CASE WHEN p_statut = 'won' THEN 'litige_gagne' ELSE 'enquete_close' END;
  END IF;
  RETURN 'litige_inconnu';
END;
$f$;
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)', x.a, x.b)
  FROM (VALUES
($a$    ELSIF EXISTS (SELECT 1 FROM public.litiges_paiement WHERE id = p_litige) THEN$a$,
$b$    ELSIF EXISTS (SELECT 1 FROM public.litiges_paiement WHERE id = p_litige
                     AND NOT (statut = 'enquete' AND coalesce(p_statut, '') NOT LIKE 'warning%'  -- PAV : l'enquete devient contestation
                              OR statut = 'enquete_close' AND coalesce(p_statut, '') = 'lost')) THEN$b$),
($a$coalesce(p_montant, 0), v_c.devise, 'ouvert');$a$,
$b$coalesce(p_montant, 0), v_c.devise, 'ouvert')
      ON CONFLICT (id) DO UPDATE SET statut = 'ouvert', montant_mineur = excluded.montant_mineur, clos_le = NULL,
        ouvert_le = pg_catalog.clock_timestamp();$b$),
($a$    IF v_l.id IS NULL THEN
      v_issue := 'litige_inconnu';
    ELSIF v_l.statut = 'enquete' THEN
      UPDATE public.litiges_paiement SET statut = 'enquete_close', clos_le = pg_catalog.clock_timestamp()
       WHERE id = v_l.id;
      v_issue := 'enquete_close';
$a$, $b$    IF v_l.id IS NULL OR v_l.statut IN ('enquete', 'enquete_close') THEN  -- PAV
      v_issue := private.litige_finir(v_c.id, v_l, p_evenement, p_environnement, p_paiement, p_montant, p_devise, p_litige,
                                      p_statut, p_frais);
$b$)) x(a, b);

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
REVOKE ALL ON FUNCTION private.pav_litige(uuid, text, text, text, text, bigint, text, text, text, bigint),
  private.pav_page(uuid, text), private.fac_couper(uuid, text),
  private.litige_finir(uuid, public.litiges_paiement, text, text, text, bigint, text, text, text, bigint),
  private.pav_echec_devise(uuid, text, text, bigint, text, text, text, text) FROM public, anon, authenticated, service_role;
