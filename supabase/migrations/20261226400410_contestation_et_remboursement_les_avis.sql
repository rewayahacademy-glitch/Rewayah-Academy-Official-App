-- PAIEMENT S2k (26/12/2026), suite de 20261226400400 : les avis de Stripe se servent du partage.
--   1. Contestation ouverte : private.litige_prendre met de cote ce qui est deja parti pour un eleve.
--   2. Avis « rembourse » : la contestation laisse la place, puis tient sa part (litige_degager, litige_ajuster, litige_suites).
--   3. Refus de la banque : la part vraiment ecrite revient, meme si la demande n'etait pas soldee ; puis la contestation tient sa part.
--   4. Une demande ecrite en partie se complete : elle ne reste plus « envoyee » sans fin.
--   5. Une somme deja partie de la caisse n'en part pas deux fois : sa reprise s'ecrit sans confirmation du prestataire.
-- Aucune suspension supprimee, aucun avis nouveau aux familles, aucun fichier de l'application change, formule de paie intouchee.
-- Aucune donnee ecrite a l'installation. Mots d'effacement : aucun. Rejouable : oui. A installer juste apres 20261226400400.
-- Must-pass : supabase/tests/scenarios_s2k_contestation.sql, supabase/tests/concurrence_contestation.sh.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.litige_ajuster(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'S2k : installer d''abord 20261226400400';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261226400400.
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

-- Ce qui en decoule, une fois l'argent en place : les mois se rouvrent ou se paient, l'acces suit.
CREATE OR REPLACE FUNCTION private.litige_suites(p_commande uuid, p_evenement text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_profil uuid;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.remboursements_paiement rp WHERE rp.commande_id = p_commande AND rp.evenement_id = p_evenement || ':litige')
     AND NOT EXISTS (SELECT 1 FROM public.litiges_paiement x WHERE x.commande_id = p_commande AND x.statut = 'gagne'
                        AND x.clos_le >= pg_catalog.now() AND x.id LIKE '%:rendu:%') THEN
    RETURN;
  END IF;
  FOR v_profil IN SELECT a.profile_id FROM public.commandes_recharge_allocations a WHERE a.commande_id = p_commande ORDER BY a.profile_id LOOP
    PERFORM private.fac_rouvrir_si_negatif(v_profil, 'litige');
    PERFORM private.fac_financer_profil(v_profil);
  END LOOP;
  PERFORM public.log_sensitive_access('litige_repartage', 'commandes_recharge', p_commande::text, pg_catalog.jsonb_build_object('evenement', p_evenement));
END;
$f$;
-- Une somme a ecrire, en une ou deux lignes : ce qui etait deja parti de la caisse (sans confirmation), puis ce qui en part. Un
-- remboursement ne se sert que de ce que les contestations ne reprendront pas.
CREATE OR REPLACE FUNCTION private.litige_tranches(p_commande uuid, p_part bigint, p_a_ecrire bigint, p_origine text)
RETURNS TABLE(montant bigint, le timestamptz) LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_sorti bigint := private.litige_sorti(p_commande);
  v_ici bigint := 0;
BEGIN
  IF v_sorti > 0 THEN
    v_ici := v_sorti;
    IF p_origine = 'remboursement' THEN
      SELECT v_sorti - least((SELECT coalesce(sum(l.montant_mineur - l.trop_percu_mineur), 0) FROM public.litiges_paiement l
                               WHERE l.commande_id = p_commande AND l.statut IN ('ouvert', 'perdu')) - (SELECT sum(x) FROM pg_catalog.unnest(r.tenu) x),
                             (SELECT sum(x) FROM pg_catalog.unnest(r.restes) x) - p_a_ecrire)
        INTO v_ici FROM private.litige_restes(p_commande) r;
    END IF;
    v_ici := least(p_part, greatest(v_ici, 0));
    PERFORM pg_catalog.set_config('litige.sorti', p_commande || ':' || v_sorti - v_ici, true);
  END IF;
  RETURN QUERY SELECT x.m, x.l FROM (VALUES (v_ici, NULL::timestamptz), (p_part - v_ici, pg_catalog.clock_timestamp())) x(m, l) WHERE x.m > 0;
END;
$f$;
REVOKE ALL ON FUNCTION private.litige_tranches(uuid, bigint, bigint, text), private.litige_suites(uuid, text) FROM PUBLIC, anon, authenticated, service_role;

DO $corps$
DECLARE
  v_evt regprocedure := 'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)';
  v_echec regprocedure := 'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)';
  v_dem regprocedure := 'private.fac_ecrire_demande(uuid,text)';
BEGIN
  -- 1.
  PERFORM pg_temp.remplacer(v_evt, $a$v_rendu := private.fac_rendre_commande(v_c.id, coalesce(p_montant, 0) - v_tp, 'litige', p_litige,
                                             p_evenement, NULL);$a$,
    $n$v_rendu := private.litige_prendre(v_c.id, coalesce(p_montant, 0) - v_tp, p_litige, p_evenement);  -- S2k$n$);
  -- 2.
  PERFORM pg_temp.remplacer(v_evt, 'SELECT x.p_profil, x.p_ecrit, x.p_en_route INTO p_profil, v_vise, v_en_route',
    $n$PERFORM private.litige_degager(v_c.id, p_montant);  -- S2k
    SELECT * INTO v_c FROM public.commandes_recharge WHERE id = v_c.id;
    SELECT x.p_profil, x.p_ecrit, x.p_en_route INTO p_profil, v_vise, v_en_route$n$);
  PERFORM pg_temp.remplacer(v_evt, $a$v_issue := CASE WHEN v_rendu + v_tp + v_dr < v_delta THEN 'rembourse_plafonne' ELSE 'rembourse' END;
    END IF;$a$, $n$v_issue := CASE WHEN v_rendu + v_tp + v_dr < v_delta THEN 'rembourse_plafonne' ELSE 'rembourse' END;
    END IF;
    PERFORM private.litige_ajuster(v_c.id, p_evenement);  -- S2k : meme quand il n'y avait rien a ecrire
    PERFORM private.litige_suites(v_c.id, p_evenement);$n$);
  PERFORM pg_temp.remplacer(v_evt, $a$FOR v_profil IN SELECT DISTINCT profile_id FROM public.remboursements_paiement
                       WHERE commande_id = v_c.id AND evenement_id = p_evenement LOOP$a$,
    $n$PERFORM private.litige_ajuster(v_c.id, p_evenement);  -- S2k
      FOR v_profil IN SELECT DISTINCT profile_id FROM public.remboursements_paiement
                       WHERE commande_id = v_c.id AND evenement_id = p_evenement LOOP$n$);
  -- 3.
  PERFORM pg_temp.remplacer(v_echec, 'PERFORM private.remb_refus_avant_avis(v_c.id, p_remboursement, p_montant, p_evenement);',
    $n$PERFORM private.litige_degager(v_c.id, NULL);  -- S2k
      PERFORM private.remb_refus_avant_avis(v_c.id, p_remboursement, p_montant, p_evenement);$n$);
  PERFORM pg_temp.remplacer(v_echec, $a$v_part := CASE WHEN d.etat = 'remboursee' THEN GREATEST(LEAST(v_montant, v_net), 0) ELSE 0 END;$a$,
    $n$v_part := GREATEST(LEAST(v_montant, v_net, CASE WHEN d.etat = 'envoyee' THEN coalesce((SELECT sum(rp.montant_mineur)  -- S2k
            FROM public.remboursements_paiement rp WHERE rp.demande_id = d.id), 0) WHEN d.etat <> 'remboursee' THEN 0 END), 0);$n$);
  PERFORM pg_temp.remplacer(v_echec, 'PERFORM private.fac_financer_profil(d.profile_id);',
    $n$PERFORM private.litige_ajuster(v_c.id, p_evenement);  -- S2k
          PERFORM private.fac_financer_profil(d.profile_id);$n$);
  PERFORM pg_temp.remplacer(v_echec, 'PERFORM private.fac_financer_profil(r.profile_id);',
    $n$PERFORM private.litige_ajuster(v_c.id, p_evenement);  -- S2k
          PERFORM private.fac_financer_profil(r.profile_id);$n$);
  PERFORM pg_temp.remplacer(v_echec, $a$PERFORM public.log_sensitive_access('remboursement_echoue', 'commandes_recharge', v_c.id::text,$a$,
    $n$PERFORM private.litige_ajuster(v_c.id, p_evenement);
      PERFORM private.litige_suites(v_c.id, p_evenement);
      PERFORM public.log_sensitive_access('remboursement_echoue', 'commandes_recharge', v_c.id::text,$n$);
  -- 4.
  PERFORM pg_temp.remplacer(v_dem, 'OR EXISTS (SELECT 1 FROM public.remboursements_paiement rp WHERE rp.demande_id = d.id) THEN',
    $n$OR (SELECT sum(rp.montant_mineur) >= d.montant_mineur OR d.etat <> 'envoyee' FROM public.remboursements_paiement rp
          WHERE rp.demande_id = d.id HAVING count(*) > 0) THEN  -- S2k$n$);
  PERFORM pg_temp.remplacer(v_dem, 'v_ecrit := private.fac_rendre_commande(d.commande_id, d.montant_mineur,',
    $n$v_ecrit := private.fac_rendre_commande(d.commande_id, d.montant_mineur
        - coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp WHERE rp.demande_id = d.id), 0)::bigint,$n$);
  -- 5.
  PERFORM pg_temp.remplacer('private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)', $a$  r record;
  v_total_reste bigint;$a$, $n$  r record;
  t record;
  v_total_reste bigint;$n$);
  PERFORM pg_temp.remplacer('private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)', $a$    CONTINUE WHEN v_part <= 0;
    INSERT INTO public.wallet_entries
      (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id,
       refund_of_entry_id, confirme_par_prestataire_le)
    VALUES (v_w.id, v_part, v_c.devise, 'refund', v_c.id, r.profile_id, r.entry_id,
            pg_catalog.clock_timestamp())
    RETURNING id INTO v_entry;
    INSERT INTO public.remboursements_paiement
      (commande_id, origine, litige_id, profile_id, montant_mineur, entry_id, evenement_id)
    VALUES (v_c.id, p_origine, p_litige, r.profile_id, v_part, v_entry, p_evenement);
$a$, $n$    CONTINUE WHEN v_part <= 0;
    FOR t IN SELECT * FROM private.litige_tranches(p_commande, v_part, v_reste_a_rendre - v_rendu, p_origine) LOOP  -- S2k
      INSERT INTO public.wallet_entries
        (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id,
         refund_of_entry_id, confirme_par_prestataire_le)
      VALUES (v_w.id, t.montant, v_c.devise, 'refund', v_c.id, r.profile_id, r.entry_id, t.le)
      RETURNING id INTO v_entry;
      INSERT INTO public.remboursements_paiement
        (commande_id, origine, litige_id, profile_id, montant_mineur, entry_id, evenement_id)
      VALUES (v_c.id, p_origine, p_litige, r.profile_id, t.montant, v_entry, p_evenement);
    END LOOP;
$n$);
END
$corps$;
