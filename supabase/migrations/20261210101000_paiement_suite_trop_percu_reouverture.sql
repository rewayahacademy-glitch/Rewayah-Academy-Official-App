-- PAIEMENT-SUITE (seconde relecture Fable de la PR #728, 29/11/2026). Suite de 20261210100000 (dette de famille payee
-- avec les mois d'avance). Trois defauts de remboursement et une ligne pour la direction.
--
-- 1. Rendre un TROP-PERCU ne debite jamais les enfants. Dans `charge.refunded`, ce qui est rembourse s'impute dans
--    cet ordre : le trop-percu de la commande (colonne `dette_famille_trop_percu_rendu_mineur`), puis les allocations
--    des profils, puis la part « dette ». Le cumul deja impute (allocations + trop-percu rendu + dette remboursee) est
--    retire du cumul de Stripe : un evenement rejoue ne rembourse rien de plus.
-- 2. Une dette n'est rouverte qu'a hauteur de la part dette reellement remboursee : ce qui depasse le total des
--    allocations (et le trop-percu), au cent pres. Les dettes soldees restent soldees ; un « reliquat » du montant
--    exact est ajoute en dette ouverte (motif `paiement_rembourse`, lie a la commande). Un remboursement cible sur un
--    profil (`p_profil`) ne rouvre rien. Le CHECK du motif est elargi (reecriture de CHECK seulement).
-- 3. Contestation gagnee : seules les dettes rouvertes par CE litige sont resoldees ; si la famille a deja repaye la
--    dette entre-temps (autre commande), le montant devient un trop-percu de cette autre commande, jamais perdu.
-- 4. La direction voit le trop-percu a rendre : `fiche_eleve_direction` rend `paiement.trop_percu` (somme, pour le foyer,
--    de ce qui reste a rendre, dans la devise qui en porte le plus).
-- 5. (Relecture Fable n° 2, 29/11) Un remboursement CIBLE sur un profil ne consomme jamais le trop-percu. Une contestation
--    s'impute d'abord sur le trop-percu (meme ordre que le remboursement) et memorise cette part sur le litige ; gagnee, la
--    part redevient a rendre. La dette n'est rouverte que si plus rien n'est remboursable sur les allocations (jamais
--    par soustraction : un ecart d'un ou deux cents d'arrondi ne rouvre rien). Contestation gagnee alors que la dette
--    rouverte a ete soldee par la direction (virement) : une entree de journal dediee pour la direction.
--
-- Remplace, sans les supprimer, `dette_famille_rouvrir(uuid,text)` et `dette_famille_resolder(uuid)` de 20261210100000
-- (plus appelees ; aucune suppression de fonction).
-- Aucune suppression de donnee ; colonnes ajoutees avec 0 / faux par defaut.

DO $preflight$
BEGIN
  IF to_regprocedure('private.dette_famille_rouvrir(uuid,text)') IS NULL
     OR to_regprocedure('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)') IS NULL
     OR to_regprocedure('public.fiche_eleve_direction(uuid)') IS NULL THEN
    RAISE EXCEPTION 'PAIEMENT-SUITE : 20261210100000 doit preceder';
  END IF;
END;
$preflight$;

-- Outil de la migration (detruit avec la session) : remplace [p_ancre] par [p_neuf] dans la definition actuelle de
-- [p_fonction], exactement une fois, puis rafraichit l'empreinte F86 de son commentaire. Rejouable : si le nouveau texte
-- est deja la, rien ne change.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT-SUITE : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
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

-- ---------------------------------------------------------------------------
-- 1. Colonnes et motif.
-- ---------------------------------------------------------------------------
ALTER TABLE public.commandes_recharge
  ADD COLUMN IF NOT EXISTS dette_famille_trop_percu_rendu_mineur bigint NOT NULL DEFAULT 0
    CHECK (dette_famille_trop_percu_rendu_mineur >= 0),
  ADD COLUMN IF NOT EXISTS dette_famille_rembourse_mineur bigint NOT NULL DEFAULT 0
    CHECK (dette_famille_rembourse_mineur >= 0);
ALTER TABLE public.litiges_paiement
  ADD COLUMN IF NOT EXISTS trop_percu_mineur bigint NOT NULL DEFAULT 0 CHECK (trop_percu_mineur >= 0);
COMMENT ON COLUMN public.litiges_paiement.trop_percu_mineur IS
  'PAIEMENT-SUITE : la part de la contestation imputee sur le trop-percu de la commande (redevient a rendre si le litige est gagne).';
ALTER TABLE public.dettes_famille
  ADD COLUMN IF NOT EXISTS rouvre_commande uuid REFERENCES public.commandes_recharge(id),
  ADD COLUMN IF NOT EXISTS rouvre_motif text,
  ADD COLUMN IF NOT EXISTS rouvre_litige text,
  ADD COLUMN IF NOT EXISTS rouvre_annulee boolean NOT NULL DEFAULT false;
COMMENT ON COLUMN public.commandes_recharge.dette_famille_trop_percu_rendu_mineur IS
  'PAIEMENT-SUITE : la part du trop-percu deja rendue a la famille (un remboursement s''impute d''abord ici, jamais sur les enfants).';
COMMENT ON COLUMN public.commandes_recharge.dette_famille_rembourse_mineur IS
  'PAIEMENT-SUITE : la part « dette » deja remboursee par un remboursement (a hauteur de ce qui depasse les allocations).';
COMMENT ON COLUMN public.dettes_famille.rouvre_commande IS
  'PAIEMENT-SUITE : la commande dont le remboursement ou la contestation a fait naitre ce reliquat de dette.';

-- Le motif d'une dette nee d'un remboursement (reecriture de CHECK).
DO $check$
DECLARE
  v_nom text;
BEGIN
  SELECT c.conname INTO v_nom FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.dettes_famille'::regclass AND c.contype = 'c'
     AND pg_catalog.pg_get_constraintdef(c.oid) LIKE '%frais_contestation_perdue%'
     AND pg_catalog.pg_get_constraintdef(c.oid) NOT LIKE '%paiement_rembourse%';
  IF v_nom IS NOT NULL THEN
    EXECUTE pg_catalog.format('ALTER TABLE public.dettes_famille DROP CONSTRAINT %I', v_nom);
    ALTER TABLE public.dettes_famille ADD CONSTRAINT dettes_famille_motif_check
      CHECK (motif IN ('frais_contestation_perdue', 'paiement_rembourse'));
  END IF;
END;
$check$;

-- ---------------------------------------------------------------------------
-- 2. Rouvrir a hauteur de la part dette remboursee ; resolder les seules dettes de CE litige.
-- ---------------------------------------------------------------------------
-- Ce qui reste remboursable sur les allocations de la commande (meme calcul que `fac_rendre_commande`).
CREATE OR REPLACE FUNCTION private.fac_reste_remboursable(p_commande uuid)
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(sum(x.reste), 0)::bigint
    FROM (SELECT a.montant_mineur - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                                               WHERE w.refund_of_entry_id = a.entry_id
                                                 AND w.reference_type = 'refund'), 0) AS reste
            FROM public.commandes_recharge_allocations a
           WHERE a.commande_id = p_commande AND a.entry_id IS NOT NULL) x
   WHERE x.reste > 0;
$function$;
ALTER FUNCTION private.fac_reste_remboursable(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.fac_reste_remboursable(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

CREATE OR REPLACE FUNCTION private.dette_famille_rouvrir_part(
  p_commande uuid, p_montant bigint, p_motif text, p_litige text)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.commandes_recharge;
  v_regle bigint;
  v_rouvert bigint;
  v_part bigint;
BEGIN
  IF p_montant IS NULL OR p_montant <= 0 THEN
    RETURN 0;
  END IF;
  SELECT * INTO v_c FROM public.commandes_recharge WHERE id = p_commande;
  SELECT coalesce(sum(d.montant_mineur), 0) INTO v_regle FROM public.dettes_famille d
   WHERE d.reglee_par_commande = p_commande;
  SELECT coalesce(sum(d.montant_mineur), 0) INTO v_rouvert FROM public.dettes_famille d
   WHERE d.rouvre_commande = p_commande AND NOT d.rouvre_annulee;
  v_part := LEAST(p_montant, GREATEST(v_regle - v_rouvert, 0));
  IF v_part <= 0 THEN
    RETURN 0;
  END IF;
  INSERT INTO public.dettes_famille
    (household_id, commande_id, montant_mineur, devise, motif, rouvre_commande, rouvre_motif, rouvre_litige)
  VALUES (v_c.household_id, p_commande, v_part, v_c.devise, 'paiement_rembourse', p_commande, p_motif, p_litige);
  PERFORM public.log_sensitive_access('dette_famille_rouverte', 'commandes_recharge', p_commande::text,
    pg_catalog.jsonb_build_object('motif', p_motif, 'litige', p_litige, 'montant_mineur', v_part,
                                  'demande_mineur', p_montant));
  RETURN v_part;
END;
$function$;
ALTER FUNCTION private.dette_famille_rouvrir_part(uuid, bigint, text, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.dette_famille_rouvrir_part(uuid, bigint, text, text)
  FROM PUBLIC, anon, authenticated, service_role, agent_ro;

CREATE OR REPLACE FUNCTION private.dette_famille_resolder_litige(p_commande uuid, p_litige text)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.commandes_recharge;
  r public.dettes_famille;
  v_n integer := 0;
BEGIN
  SELECT * INTO v_c FROM public.commandes_recharge WHERE id = p_commande;
  FOR r IN SELECT * FROM public.dettes_famille d
            WHERE d.rouvre_commande = p_commande AND d.rouvre_litige = p_litige AND NOT d.rouvre_annulee
            ORDER BY d.id FOR UPDATE LOOP
    IF r.reglee_le IS NULL THEN
      UPDATE public.dettes_famille
         SET reglee_le = pg_catalog.clock_timestamp(), reglee_par = v_c.titulaire,
             regle_motif = 'contestation_gagnee ' || v_c.reference, rouvre_annulee = true
       WHERE id = r.id;
    ELSE
      -- La famille a deja repaye entre-temps : ce qu'elle a paye en double est un trop-percu de l'autre commande.
      UPDATE public.dettes_famille SET rouvre_annulee = true WHERE id = r.id;
      IF r.reglee_par_commande IS NULL THEN
        -- Soldee par la direction (virement, `regler_dette_famille`) : la famille a paye pour rien, la direction le lit.
        PERFORM public.log_sensitive_access('dette_famille_virement_a_rembourser', 'commandes_recharge', p_commande::text,
          pg_catalog.jsonb_build_object('household_id', r.household_id, 'dette_id', r.id,
                                        'a_rembourser_mineur', r.montant_mineur, 'devise', r.devise,
                                        'cause', 'contestation_gagnee', 'litige', p_litige,
                                        'reglee_par', r.reglee_par, 'regle_motif', r.regle_motif));
      ELSIF r.reglee_par_commande <> p_commande THEN
        UPDATE public.commandes_recharge
           SET dette_famille_trop_percu_mineur = dette_famille_trop_percu_mineur + r.montant_mineur
         WHERE id = r.reglee_par_commande;
        PERFORM public.log_sensitive_access('dette_famille_trop_percu', 'commandes_recharge',
          r.reglee_par_commande::text,
          pg_catalog.jsonb_build_object('household_id', r.household_id, 'trop_percu_mineur', r.montant_mineur,
                                        'cause', 'contestation_gagnee', 'litige', p_litige));
      END IF;
    END IF;
    v_n := v_n + 1;
  END LOOP;
  IF v_n > 0 THEN
    PERFORM public.log_sensitive_access('dette_famille_resoldee', 'commandes_recharge', p_commande::text,
      pg_catalog.jsonb_build_object('lignes', v_n, 'litige', p_litige));
  END IF;
  RETURN v_n;
END;
$function$;
ALTER FUNCTION private.dette_famille_resolder_litige(uuid, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.dette_famille_resolder_litige(uuid, text)
  FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- ---------------------------------------------------------------------------
-- 3. Le webhook de remboursement : trop-percu d'abord, puis allocations, puis dette.
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$  v_frais bigint;
BEGIN$a$,
$b$  v_frais bigint;
  v_delta bigint;
  v_tp bigint := 0;
  v_dr bigint := 0;
  v_exces bigint;
BEGIN$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$    IF coalesce(p_montant, 0) <= v_deja THEN
      v_issue := 'deja_rembourse';
    ELSE
      v_rendu := private.fac_rendre_commande(v_c.id, p_montant - v_deja, 'remboursement', NULL,
                                             p_evenement, p_profil);$a$,
$b$    -- PAIEMENT-SUITE : le cumul deja impute compte aussi le trop-percu rendu et la dette remboursee.
    v_deja := v_deja + v_c.dette_famille_trop_percu_rendu_mineur + v_c.dette_famille_rembourse_mineur;
    IF coalesce(p_montant, 0) <= v_deja THEN
      v_issue := 'deja_rembourse';
    ELSE
      v_delta := p_montant - v_deja;
      -- 1. le trop-percu d'abord (il ne debite jamais les enfants) ; 2. les allocations ; 3. la dette.
      -- Un remboursement cible sur un profil ne consomme jamais le trop-percu (il rend ce qui a ete verse a cet enfant).
      IF p_profil IS NULL THEN
        v_tp := LEAST(v_delta, GREATEST(v_c.dette_famille_trop_percu_mineur - v_c.dette_famille_trop_percu_rendu_mineur, 0));
      END IF;
      IF v_tp > 0 THEN
        UPDATE public.commandes_recharge
           SET dette_famille_trop_percu_rendu_mineur = dette_famille_trop_percu_rendu_mineur + v_tp
         WHERE id = v_c.id;
        PERFORM public.log_sensitive_access('dette_famille_trop_percu_rendu', 'commandes_recharge', v_c.id::text,
          pg_catalog.jsonb_build_object('montant_mineur', v_tp, 'cumul_stripe', p_montant));
      END IF;
      v_rendu := private.fac_rendre_commande(v_c.id, v_delta - v_tp, 'remboursement', NULL,
                                             p_evenement, p_profil);
      v_exces := v_delta - v_tp - v_rendu;
      -- Seul ce qui depasse les allocations touche la dette : elle n'est rouverte que si plus rien n'est remboursable
      -- sur les allocations (jamais pour un ecart d'arrondi) ; un remboursement cible sur un profil n'y touche pas.
      IF v_exces > 0 AND p_profil IS NULL AND private.fac_reste_remboursable(v_c.id) = 0 THEN
        v_dr := private.dette_famille_rouvrir_part(v_c.id, v_exces, 'remboursement', NULL);
        IF v_dr > 0 THEN
          UPDATE public.commandes_recharge
             SET dette_famille_rembourse_mineur = dette_famille_rembourse_mineur + v_dr
           WHERE id = v_c.id;
        END IF;
      END IF;$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$      IF p_montant - v_deja > v_rendu THEN
        PERFORM private.dette_famille_rouvrir(v_c.id, 'remboursement');
      END IF;
$a$,
$b$      -- (la dette est traitee plus haut, a hauteur de ce qui depasse les allocations)
$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$v_issue := CASE WHEN v_rendu < p_montant - v_deja THEN 'rembourse_plafonne' ELSE 'rembourse' END;$a$,
$b$v_issue := CASE WHEN v_rendu + v_tp + v_dr < v_delta THEN 'rembourse_plafonne' ELSE 'rembourse' END;$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$      v_rendu := private.fac_rendre_commande(v_c.id, coalesce(p_montant, 0), 'litige', p_litige,
                                             p_evenement, NULL);
$a$,
$b$      -- PAIEMENT-SUITE : la contestation s'impute d'abord sur le trop-percu (comme un remboursement), puis sur les
      -- allocations ; la part de trop-percu est memorisee sur le litige (gagne : elle redevient a rendre).
      v_tp := LEAST(coalesce(p_montant, 0),
                    GREATEST(v_c.dette_famille_trop_percu_mineur - v_c.dette_famille_trop_percu_rendu_mineur, 0));
      IF v_tp > 0 THEN
        UPDATE public.commandes_recharge
           SET dette_famille_trop_percu_rendu_mineur = dette_famille_trop_percu_rendu_mineur + v_tp
         WHERE id = v_c.id;
        UPDATE public.litiges_paiement SET trop_percu_mineur = v_tp WHERE id = p_litige;
        PERFORM public.log_sensitive_access('dette_famille_trop_percu_rendu', 'commandes_recharge', v_c.id::text,
          pg_catalog.jsonb_build_object('montant_mineur', v_tp, 'litige', p_litige));
      END IF;
      v_rendu := private.fac_rendre_commande(v_c.id, coalesce(p_montant, 0) - v_tp, 'litige', p_litige,
                                             p_evenement, NULL);
$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$      IF coalesce(p_montant, 0) > v_rendu THEN
        PERFORM private.dette_famille_rouvrir(v_c.id, 'litige');
      END IF;
$a$,
$b$      -- PAIEMENT-SUITE : seule la part qui depasse les allocations et le trop-percu est une dette perdue ; elle est
      -- rouverte avec le litige en memoire.
      v_exces := coalesce(p_montant, 0) - v_tp - v_rendu;
      IF v_exces > 0 AND private.fac_reste_remboursable(v_c.id) = 0 THEN
        PERFORM private.dette_famille_rouvrir_part(v_c.id, v_exces, 'litige', p_litige);
      END IF;
$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$      PERFORM private.dette_famille_resolder(v_c.id);
$a$,
$b$      PERFORM private.dette_famille_resolder_litige(v_c.id, v_l.id);
      -- La part de la contestation imputee sur le trop-percu redevient a rendre.
      IF v_l.trop_percu_mineur > 0 THEN
        UPDATE public.commandes_recharge
           SET dette_famille_trop_percu_rendu_mineur = GREATEST(dette_famille_trop_percu_rendu_mineur - v_l.trop_percu_mineur, 0)
         WHERE id = v_c.id;
        PERFORM public.log_sensitive_access('dette_famille_trop_percu_rouvert', 'commandes_recharge', v_c.id::text,
          pg_catalog.jsonb_build_object('montant_mineur', v_l.trop_percu_mineur, 'litige', v_l.id));
      END IF;
$b$);

-- ---------------------------------------------------------------------------
-- 4. La direction voit le trop-percu a rendre (fiche d'un eleve, bloc `paiement`).
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.fiche_eleve_direction(uuid)'::regprocedure,
$a$      'remise', (SELECT pg_catalog.jsonb_build_object($a$,
$b$      'trop_percu', (SELECT pg_catalog.jsonb_build_object('mineur', t.mineur, 'devise', t.devise)
                       FROM (SELECT c.devise,
                                    sum(c.dette_famille_trop_percu_mineur - c.dette_famille_trop_percu_rendu_mineur) AS mineur
                               FROM public.commandes_recharge c
                              WHERE c.household_id = v_p.household_id AND c.etat = 'completed'
                                AND c.dette_famille_trop_percu_mineur > c.dette_famille_trop_percu_rendu_mineur
                              GROUP BY c.devise
                             HAVING sum(c.dette_famille_trop_percu_mineur - c.dette_famille_trop_percu_rendu_mineur) > 0
                              ORDER BY 2 DESC, c.devise LIMIT 1) t),
      'remise', (SELECT pg_catalog.jsonb_build_object($b$);

-- ---------------------------------------------------------------------------
-- 5. Postflight.
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure),
       'dette_famille_rouvrir_part(v_c.id, v_exces, ''remboursement''') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure),
       'dette_famille_resolder_litige') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure),
       'dette_famille_rouvrir(') > 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure),
       'fac_reste_remboursable') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure),
       'dette_famille_trop_percu_rouvert') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.fiche_eleve_direction(uuid)'::regprocedure),
       'trop_percu') = 0 THEN
    RAISE EXCEPTION 'PAIEMENT-SUITE : un remplacement de texte manque';
  END IF;
  IF pg_catalog.has_function_privilege('authenticated', 'private.dette_famille_rouvrir_part(uuid,bigint,text,text)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.dette_famille_resolder_litige(uuid,text)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.fac_reste_remboursable(uuid)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.dette_famille_rouvrir_part(uuid,bigint,text,text)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.fiche_eleve_direction(uuid)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'PAIEMENT-SUITE : droits d''execution inattendus';
  END IF;
END;
$postflight$;
