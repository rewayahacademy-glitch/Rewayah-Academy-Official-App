-- PAUSE ET PAIEMENT (25/12/2026), 2 sur 6 : ce qui etait deja facture ou paye pour un mois en pause.
-- A1 : « mois paye d'avance = engagement decale d'un mois ». L'argent ne sort pas et ne se perd pas :
--   1. la facture d'un mois en pause est annulee, avec sa phrase ; si elle etait payee, la somme revient d'abord au compte de
--      l'eleve par l'ecriture inverse de la sortie (la meme que lors d'une reouverture) ;
--   2. un mois paye d'avance passe au premier mois libre qui n'est pas en pause, au meme prix ; si la pause est annulee ou
--      ecourtee avant de commencer, il revient a son mois d'origine.
-- Une avance de plusieurs mois ne glisse que tout entiere (rien perdu, meme prix) ; sinon elle ne bouge pas et la direction est
-- prevenue : la partie 6 refuse la pause avant d'en arriver la.
-- Refait apres chaque paiement et chaque jour : private.fac_financer_profil l'appelle (partie 3). Un eleve sans pause : rien.
-- Aucune donnee ecrite a l'installation. Rejouable : oui. Must-pass : supabase/tests/scenarios_pause_paiement.sql.
SET LOCAL lock_timeout = '5s';

CREATE OR REPLACE FUNCTION private.pause_recaler(p_eleve uuid) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_m0 date := private.fac_mois_courant();
  f public.factures_mensuelles;
  e record;
  v_w public.wallets;
  v_cible date;
  v_n integer := 0;
BEGIN
  -- Le verrou de l'argent de l'eleve, avant toute lecture : une pause et un paiement simultanes passent l'un apres l'autre.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_eleve::text, 0));
  IF NOT EXISTS (SELECT 1 FROM public.pauses_eleve p WHERE p.student_id = p_eleve AND p.statut IN ('acceptee', 'annulee')
                    AND coalesce(p.fin_initiale, p.fin) >= v_m0) THEN
    RETURN 0;
  END IF;

  FOR f IN SELECT * FROM public.factures_mensuelles x
            WHERE x.profile_id = p_eleve AND x.mois >= v_m0 AND x.statut <> 'annulee'
              AND private.pause_mois(p_eleve, x.mois) = 'pause'
            ORDER BY x.mois FOR UPDATE LOOP
    IF f.statut = 'financee' THEN
      IF f.debit_entry_id IS NOT NULL THEN
        v_w := private.fac_portefeuille(f.household_id, f.devise);
        INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id)
        VALUES (v_w.id, f.total_mineur, f.devise, 'adjustment', f.id, p_eleve);
      END IF;
      PERFORM pg_catalog.set_config('fac.reouverture', 'on', true);
      UPDATE public.factures_mensuelles SET statut = 'a_financer', financee_le = NULL, debit_entry_id = NULL WHERE id = f.id;
      PERFORM pg_catalog.set_config('fac.reouverture', '', true);
    END IF;
    UPDATE public.factures_mensuelles
       SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(),
           motif_annulation = private.pause_motif(f.debit_entry_id IS NOT NULL)
     WHERE id = f.id;
    PERFORM public.log_sensitive_access('facture_mois_en_pause', 'factures_mensuelles', f.id::text,
      pg_catalog.jsonb_build_object('profile_id', p_eleve, 'mois', f.mois, 'montant_mineur', f.total_mineur,
        'deja_payee', f.debit_entry_id IS NOT NULL));
    v_n := v_n + 1;
  END LOOP;

  FOR e IN SELECT x.id, x.mois_debut, x.nb_mois,
                  least(coalesce(a.mois_debut, x.mois_debut), x.mois_debut) AS origine
             FROM public.engagements_prepaiement x
             LEFT JOIN public.commandes_recharge_allocations a ON a.commande_id = x.commande_id AND a.profile_id = x.profile_id
            WHERE x.profile_id = p_eleve AND x.annule_le IS NULL
              AND (x.mois_debut + pg_catalog.make_interval(months => x.nb_mois))::date > v_m0
            ORDER BY 4, x.cree_le, x.id LOOP
    -- Ni en pause, ni deja decale : rien a faire.
    CONTINUE WHEN e.mois_debut <= e.origine AND NOT EXISTS (
      SELECT 1 FROM pg_catalog.generate_series(0, e.nb_mois - 1) k
       WHERE (e.mois_debut + pg_catalog.make_interval(months => k))::date >= v_m0
         AND private.pause_mois(p_eleve, (e.mois_debut + pg_catalog.make_interval(months => k))::date) = 'pause');
    v_cible := NULL;
    -- Un mois deja facture sur cette avance : elle a commence, elle ne bouge plus.
    IF NOT EXISTS (SELECT 1 FROM public.factures_mensuelles y
                    WHERE y.profile_id = p_eleve AND y.statut <> 'annulee' AND y.mois >= e.mois_debut
                      AND y.mois < (e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) THEN
      SELECT c.mois INTO v_cible
        FROM (SELECT (greatest(e.origine, v_m0) + pg_catalog.make_interval(months => k))::date AS mois
                FROM pg_catalog.generate_series(0, 36) k) c
       WHERE NOT EXISTS (
         SELECT 1 FROM pg_catalog.generate_series(0, e.nb_mois - 1) j
          CROSS JOIN LATERAL (SELECT (c.mois + pg_catalog.make_interval(months => j))::date AS m) d
          WHERE private.pause_mois(p_eleve, d.m) <> 'du'
             OR EXISTS (SELECT 1 FROM public.factures_mensuelles y
                         WHERE y.profile_id = p_eleve AND y.mois = d.m AND y.statut <> 'annulee')
             OR EXISTS (SELECT 1 FROM public.engagements_prepaiement y
                         WHERE y.profile_id = p_eleve AND y.id <> e.id AND y.annule_le IS NULL AND d.m >= y.mois_debut
                           AND d.m < (y.mois_debut + pg_catalog.make_interval(months => y.nb_mois))::date))
       ORDER BY c.mois LIMIT 1;
      -- Plusieurs mois : jamais un mois paye qui redevient du parce que la suite a glisse.
      IF e.nb_mois > 1 AND EXISTS (
           SELECT 1 FROM pg_catalog.generate_series(e.origine::timestamp, v_cible - interval '1 month', interval '1 month') m
            WHERE m::date >= v_m0 AND private.pause_mois(p_eleve, m::date) <> 'pause') THEN
        v_cible := NULL;
      END IF;
    END IF;
    IF v_cible IS NULL THEN
      IF private.pause_avance_bloquee(p_eleve) THEN
        PERFORM private.pause_signaler('pause_avance_plusieurs_mois', e.id::text);
      END IF;
    ELSIF v_cible <> e.mois_debut THEN
      UPDATE public.engagements_prepaiement SET mois_debut = v_cible WHERE id = e.id;
      PERFORM public.log_sensitive_access('avance_decalee_par_pause', 'engagements_prepaiement', e.id::text,
        pg_catalog.jsonb_build_object('profile_id', p_eleve, 'de', e.mois_debut, 'a', v_cible, 'nb_mois', e.nb_mois));
      v_n := v_n + 1;
    END IF;
  END LOOP;
  RETURN v_n;
END;
$f$;

-- Un mois deja paye d'avance reste pose sur un mois en pause : l'avance ne peut pas glisser sans perte.
CREATE OR REPLACE FUNCTION private.pause_avance_bloquee(p_eleve uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (
    SELECT 1 FROM public.engagements_prepaiement e
     CROSS JOIN LATERAL pg_catalog.generate_series(e.mois_debut::timestamp,
       e.mois_debut + pg_catalog.make_interval(months => e.nb_mois - 1), interval '1 month') m
     WHERE e.profile_id = p_eleve AND e.annule_le IS NULL AND m::date >= private.fac_mois_courant()
       AND private.pause_mois(p_eleve, m::date) = 'pause');
$f$;

REVOKE ALL ON FUNCTION private.pause_recaler(uuid), private.pause_avance_bloquee(uuid)
  FROM public, anon, authenticated, service_role;
