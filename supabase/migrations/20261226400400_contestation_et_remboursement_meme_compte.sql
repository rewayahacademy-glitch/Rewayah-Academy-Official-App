-- PAIEMENT S2k (26/12/2026) : une contestation et un remboursement du meme paiement font le meme compte, quel que soit l'ordre des avis.
-- DECISION-TARIFS (01/11 et 02/11/2026) : « Un mois rembourse n'est plus paye. » ; « Contestation : le prestataire reprend l'argent des
-- l'ouverture, donc l'acces des eleves concernes est suspendu comme pour un impaye. Il revient de lui-meme si l'academie gagne. »
-- La regle, une seule : la somme rendue pour un eleve est portee par lui seul ; la contestation se partage sur ce qui reste ensuite.
--   1. A l'ouverture, une somme deja partie chez Stripe pour un eleve est mise de cote avant le partage.
--   2. Un remboursement lu apres la contestation reprend sa place ; la contestation se repartage sur le reste.
--   3. Un remboursement refuse par la banque revient au compte ; la contestation encore ouverte ou perdue reprend ce que Stripe a repris.
-- Un repartage n'est pas un mouvement d'argent : ses ecritures (« adjustment » en retour, « refund » sans confirmation du prestataire en
-- reprise) comptent dans le solde de l'eleve et jamais dans la caisse. La part d'avant passe sous « <contestation>:rendu:<n> », « gagne ».
-- Aucune donnee de personne ecrite a l'installation. Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226398997,
-- avant ou apres 20261226400200 a 400250. La lecture de la famille suit dans 20261226400420.
-- Must-pass : supabase/tests/scenarios_s2k_contestation.sql, supabase/tests/concurrence_contestation.sh.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.fac_demande_deja_lue(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.remb_refus_avant_avis(uuid,text,bigint,text)') IS NULL THEN
    RAISE EXCEPTION 'S2k : installer d''abord 20261226398997';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261226398997.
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

-- Le partage d'une somme entre les eleves, a la proportion, comme private.fac_rendre_commande : d'abord sur ce qui n'est pas mis de
-- cote, puis, s'il en manque, sur le reste.
CREATE OR REPLACE FUNCTION private.litige_partage(p_restes bigint[], p_cote bigint[], p_montant bigint) RETURNS bigint[]
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $f$
DECLARE
  v_parts bigint[] := pg_catalog.array_fill(0::bigint, ARRAY[coalesce(pg_catalog.cardinality(p_restes), 0)]);
  v_libre bigint;
  v_total bigint;
  v_somme bigint;
  v_pris bigint;
  v_part bigint;
  v_dernier integer;
BEGIN
  FOR v_tour IN 1..2 LOOP
    SELECT coalesce(sum(x.libre), 0), max(x.i) INTO v_total, v_dernier
      FROM (SELECT i, p_restes[i] - v_parts[i] - CASE WHEN v_tour = 1 THEN p_cote[i] ELSE 0 END AS libre
              FROM pg_catalog.generate_subscripts(p_restes, 1) i) x WHERE x.libre > 0;
    v_somme := least(p_montant - (SELECT coalesce(sum(p), 0) FROM pg_catalog.unnest(v_parts) p), v_total);
    CONTINUE WHEN v_somme <= 0;
    v_pris := 0;
    FOR i IN 1..pg_catalog.cardinality(p_restes) LOOP
      v_libre := p_restes[i] - v_parts[i] - CASE WHEN v_tour = 1 THEN p_cote[i] ELSE 0 END;
      CONTINUE WHEN v_libre <= 0;
      v_part := CASE WHEN i = v_dernier THEN least(v_libre, v_somme - v_pris) ELSE least(v_libre, (v_somme * v_libre) / v_total) END;
      v_parts[i] := v_parts[i] + v_part;
      v_pris := v_pris + v_part;
    END LOOP;
  END LOOP;
  RETURN v_parts;
END;
$f$;

-- Pour chaque eleve du paiement : ce qui reste, ce qui est parti chez Stripe sans etre encore ecrit, et ce que tiennent les
-- contestations ouvertes ou perdues.
CREATE OR REPLACE FUNCTION private.litige_restes(p_commande uuid, OUT profils uuid[], OUT restes bigint[], OUT cote bigint[], OUT tenu bigint[])
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT pg_catalog.array_agg(a.profile_id ORDER BY a.rang),
         pg_catalog.array_agg((a.montant_mineur - private.fac_rendu_net(a.entry_id))::bigint ORDER BY a.rang),
         pg_catalog.array_agg(coalesce((SELECT sum(greatest(d.montant_mineur - coalesce((SELECT sum(rp.montant_mineur)
                    FROM public.remboursements_paiement rp WHERE rp.demande_id = d.id), 0), 0))
             FROM public.remboursements_demandes d WHERE d.commande_id = a.commande_id AND d.profile_id = a.profile_id AND d.etat = 'envoyee'
              AND NOT EXISTS (SELECT 1 FROM public.remboursements_echecs x WHERE x.demande_id = d.id)), 0)::bigint ORDER BY a.rang),
         pg_catalog.array_agg(coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
             JOIN public.litiges_paiement l ON l.id = rp.litige_id AND l.statut IN ('ouvert', 'perdu')
            WHERE rp.commande_id = a.commande_id AND rp.profile_id = a.profile_id), 0)::bigint ORDER BY a.rang)
    FROM public.commandes_recharge_allocations a WHERE a.commande_id = p_commande AND a.entry_id IS NOT NULL;
$f$;

-- 1. L'argent que la contestation reprend, ecrit eleve par eleve.
CREATE OR REPLACE FUNCTION private.litige_prendre(p_commande uuid, p_montant bigint, p_litige text, p_evenement text) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  v_parts bigint[];
  v_ecrit bigint := 0;
BEGIN
  SELECT * INTO r FROM private.litige_restes(p_commande);
  IF coalesce((SELECT max(c) FROM pg_catalog.unnest(r.cote) c), 0) = 0
     OR NOT EXISTS (SELECT 1 FROM public.commandes_recharge WHERE id = p_commande AND etat = 'completed') THEN
    RETURN private.fac_rendre_commande(p_commande, p_montant, 'litige', p_litige, p_evenement, NULL);
  END IF;
  v_parts := private.litige_partage(r.restes, r.cote, p_montant);
  FOR i IN 1..pg_catalog.cardinality(v_parts) LOOP
    IF v_parts[i] > 0 THEN
      v_ecrit := v_ecrit + private.fac_rendre_commande(p_commande, v_parts[i], 'litige', p_litige, p_evenement, r.profils[i]);
    END IF;
  END LOOP;
  RETURN v_ecrit;
END;
$f$;

-- L'argent deja parti de la caisse pour ce paiement, et qui n'est plus attribue a personne le temps d'un repartage.
CREATE OR REPLACE FUNCTION private.litige_sorti(p_commande uuid) RETURNS bigint
LANGUAGE sql STABLE SET search_path = '' AS $f$
  SELECT coalesce((SELECT pg_catalog.split_part(v, ':', 2)::bigint FROM pg_catalog.current_setting('litige.sorti', true) v
                    WHERE pg_catalog.starts_with(v, p_commande || ':')), 0);
$f$;

-- La contestation rend ce qu'elle tenait, le temps d'un repartage dans la meme transaction.
CREATE OR REPLACE FUNCTION private.litige_lacher(l public.litiges_paiement) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_c public.commandes_recharge;
  v_w public.wallets;
  v_id text;
  v_somme bigint;
BEGIN
  SELECT * INTO v_c FROM public.commandes_recharge WHERE id = l.commande_id;
  SELECT sum(montant_mineur) INTO v_somme FROM public.remboursements_paiement WHERE litige_id = l.id;
  IF v_somme > 0 THEN
    v_w := private.fac_portefeuille(v_c.household_id, v_c.devise);
    v_id := l.id || ':rendu:' || (SELECT count(*) + 1 FROM public.litiges_paiement x
                                   WHERE x.commande_id = l.commande_id AND pg_catalog.starts_with(x.id, l.id || ':rendu:'));
    INSERT INTO public.litiges_paiement (id, commande_id, environnement, montant_mineur, devise, statut, ouvert_le, clos_le)
    VALUES (v_id, l.commande_id, l.environnement, v_somme, v_c.devise, 'gagne', l.ouvert_le, pg_catalog.clock_timestamp());
    INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id)
    SELECT v_w.id, sum(rp.montant_mineur), v_c.devise, 'adjustment', v_c.id, rp.profile_id
      FROM public.remboursements_paiement rp WHERE rp.litige_id = l.id GROUP BY rp.profile_id ORDER BY rp.profile_id;
    PERFORM pg_catalog.set_config('litige.sorti', v_c.id || ':' || private.litige_sorti(v_c.id) + v_somme, true);
    UPDATE public.remboursements_paiement SET litige_id = v_id WHERE litige_id = l.id;
  END IF;
  IF l.trop_percu_mineur > 0 THEN
    UPDATE public.commandes_recharge
       SET dette_famille_trop_percu_rendu_mineur = greatest(dette_famille_trop_percu_rendu_mineur - l.trop_percu_mineur, 0) WHERE id = v_c.id;
    UPDATE public.litiges_paiement SET trop_percu_mineur = 0 WHERE id = l.id;
  END IF;
END;
$f$;

-- 2. Avant d'ecrire un remboursement : la contestation se retire s'il ne tient pas a sa place, ou s'il n'a pas de demande connue.
CREATE OR REPLACE FUNCTION private.litige_degager(p_commande uuid, p_cumul bigint) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  v_neuf bigint;
  l public.litiges_paiement;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.litiges_paiement x JOIN public.commandes_recharge c ON c.id = x.commande_id AND c.etat = 'completed'
                  WHERE x.commande_id = p_commande AND x.statut IN ('ouvert', 'perdu')) THEN
    RETURN;
  END IF;
  SELECT * INTO r FROM private.litige_restes(p_commande);
  IF p_cumul IS NOT NULL THEN
    SELECT p_cumul - c.dette_famille_trop_percu_rendu_mineur - c.dette_famille_rembourse_mineur
           + coalesce((SELECT sum(x.trop_percu_mineur) FROM public.litiges_paiement x WHERE x.commande_id = c.id AND x.statut <> 'gagne'), 0)
           - coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                        WHERE rp.commande_id = c.id AND rp.origine = 'remboursement'), 0)
           + coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x WHERE x.commande_id = c.id), 0)
      INTO v_neuf FROM public.commandes_recharge c WHERE c.id = p_commande;
    IF v_neuf <= 0 THEN
      RETURN;
    END IF;
  END IF;
  IF (v_neuf IS NULL OR v_neuf = (SELECT sum(c) FROM pg_catalog.unnest(r.cote) c))
     AND NOT EXISTS (SELECT 1 FROM unnest(r.restes, r.cote) x(reste, cote) WHERE x.cote > 0 AND x.reste < x.cote) THEN
    RETURN;
  END IF;
  FOR l IN SELECT * FROM public.litiges_paiement WHERE commande_id = p_commande AND statut IN ('ouvert', 'perdu') ORDER BY ouvert_le, id LOOP
    PERFORM private.litige_lacher(l);
  END LOOP;
END;
$f$;

-- 3. Apres un remboursement ecrit ou refuse : chaque contestation ouverte ou perdue tient exactement sa part.
CREATE OR REPLACE FUNCTION private.litige_ajuster(p_commande uuid, p_evenement text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  l public.litiges_paiement;
  v_refaire text[] := '{}';
  v_parts bigint[];
  v_tenu bigint[];
  v_tp bigint;
  v_du bigint;
  v_dette bigint;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.litiges_paiement x JOIN public.commandes_recharge c ON c.id = x.commande_id AND c.etat = 'completed'
                  WHERE x.commande_id = p_commande AND x.statut IN ('ouvert', 'perdu')) THEN
    RETURN;
  END IF;
  SELECT * INTO r FROM private.litige_restes(p_commande);
  r.restes := ARRAY(SELECT x.a + x.b FROM unnest(r.restes, r.tenu) WITH ORDINALITY x(a, b, i) ORDER BY x.i);
  FOR l IN SELECT * FROM public.litiges_paiement WHERE commande_id = p_commande AND statut IN ('ouvert', 'perdu') ORDER BY ouvert_le, id LOOP
    v_parts := private.litige_partage(r.restes, r.cote, l.montant_mineur - l.trop_percu_mineur);
    v_tenu := ARRAY(SELECT coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                                      WHERE rp.litige_id = l.id AND rp.profile_id = x.p), 0)::bigint
                      FROM pg_catalog.unnest(r.profils) WITH ORDINALITY x(p, i) ORDER BY x.i);
    SELECT greatest(dette_famille_trop_percu_mineur - dette_famille_trop_percu_rendu_mineur, 0) INTO v_tp
      FROM public.commandes_recharge WHERE id = p_commande;
    IF v_parts <> v_tenu OR (v_tp > 0 AND l.trop_percu_mineur < l.montant_mineur) THEN
      PERFORM private.litige_lacher(l);
      v_refaire := v_refaire || l.id;
    END IF;
    r.restes := ARRAY(SELECT x.a - x.b FROM unnest(r.restes, v_parts) WITH ORDINALITY x(a, b, i) ORDER BY x.i);
  END LOOP;
  FOR l IN SELECT * FROM public.litiges_paiement WHERE id = ANY (v_refaire) ORDER BY ouvert_le, id LOOP
    SELECT least(l.montant_mineur, greatest(dette_famille_trop_percu_mineur - dette_famille_trop_percu_rendu_mineur, 0)) INTO v_tp
      FROM public.commandes_recharge WHERE id = p_commande;
    IF v_tp > 0 THEN
      UPDATE public.commandes_recharge SET dette_famille_trop_percu_rendu_mineur = dette_famille_trop_percu_rendu_mineur + v_tp
       WHERE id = p_commande;
      UPDATE public.litiges_paiement SET trop_percu_mineur = v_tp WHERE id = l.id;
    END IF;
    v_du := l.montant_mineur - v_tp - private.litige_prendre(p_commande, l.montant_mineur - v_tp, l.id, p_evenement || ':litige');
    -- Ce qui depasse les eleves est une dette d'avant que ce paiement avait reglee, comme a l'ouverture.
    v_du := CASE WHEN private.fac_reste_remboursable(p_commande) = 0 THEN v_du ELSE 0 END;
    SELECT coalesce(sum(d.montant_mineur), 0) INTO v_dette FROM public.dettes_famille d
     WHERE d.rouvre_commande = p_commande AND d.rouvre_litige = l.id AND NOT d.rouvre_annulee;
    IF v_dette > v_du THEN
      PERFORM private.dette_famille_resolder_litige(p_commande, l.id);
      v_dette := 0;
    END IF;
    PERFORM private.dette_famille_rouvrir_part(p_commande, v_du - v_dette, 'litige', l.id);
  END LOOP;
END;
$f$;

REVOKE ALL ON FUNCTION private.litige_partage(bigint[], bigint[], bigint), private.litige_restes(uuid),
  private.litige_prendre(uuid, bigint, text, text), private.litige_sorti(uuid), private.litige_lacher(public.litiges_paiement),
  private.litige_degager(uuid, bigint), private.litige_ajuster(uuid, text) FROM PUBLIC, anon, authenticated, service_role;
