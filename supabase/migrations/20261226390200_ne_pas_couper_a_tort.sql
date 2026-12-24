-- PAIEMENT S1c (24/12/2026) : « ne pas couper a tort ».
--
--   1. Un remboursement rouvre d'abord le mois rendu, au prix en vigueur (acces offert, prix special). L'acces ne
--      s'arrete que pour un mois commence et encore du (regle du 01/11/2026 : « l'acces de ce mois ») ; un mois a venir
--      redevient a payer, sans coupure.
--   2. Un reste qu'une carte refuse (moins de 0,50 $) n'est ni relance, ni cause de coupure : il s'ajoute au mois suivant.
--
--   3. Un acces deja coupe pour un mois a venir, ou pour ce petit reste, est rendu a la passe de nuit suivante.
--   4. Un mois d'avance que l'argent rendu ne couvre plus redevient payable, sans attendre sa facture.
--
-- Fonctions retouchees par ancre exacte ; une ancre absente ou en double arrete tout. Aucune donnee ecrite, aucune
-- facture recalculee a l'installation. Mots d'effacement : aucun. Rejouable : oui.
-- A installer apres 20261226390100. Must-pass : supabase/tests/scenarios_s1c_coupure.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.rch_minimum_carte()') IS NULL THEN
    RAISE EXCEPTION 'S1c : installer d''abord 20261226390100 (la bonne somme)';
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


-- Ce qu'il manque a un eleve pour regler ses factures jusqu'a ce mois, solde deduit.
CREATE OR REPLACE FUNCTION private.fac_manque_jusqu_a(p_profil uuid, p_mois date) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest(coalesce((SELECT sum(f.total_mineur) FROM public.factures_mensuelles f
                             WHERE f.profile_id = p_profil AND f.statut = 'a_financer' AND f.mois <= p_mois), 0)
                  - private.fac_solde_profil(p_profil), 0)::bigint
$f$;
REVOKE ALL ON FUNCTION private.fac_manque_jusqu_a(uuid, date) FROM public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 1. Rendre un mois ne rouvre ni ne coupe un autre mois
-- ---------------------------------------------------------------------------
-- Le paiement qui a regle cette facture a-t-il ete rendu en entier ? Paye d'avance : son mois est annule depuis. Paye
-- sur facture : elle a ete reglee pendant le credit de ce paiement.
CREATE OR REPLACE FUNCTION private.fac_mois_rendu(p_facture uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (
    SELECT 1 FROM public.factures_mensuelles f WHERE f.id = p_facture AND f.financee_le IS NOT NULL
       AND (EXISTS (SELECT 1 FROM public.engagements_prepaiement e
                     WHERE e.profile_id = f.profile_id AND e.annule_le > f.financee_le AND f.mois >= e.mois_debut
                       AND f.mois < (e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date)
            OR EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a
                         JOIN public.commandes_recharge c ON c.id = a.commande_id
                        WHERE a.profile_id = f.profile_id AND a.dette_mineur > 0
                          AND f.financee_le BETWEEN c.confirme_le AND c.termine_le
                          -- Net de ce que la banque a renvoye et des contestations gagnees, comme en S1a.
                          AND a.montant_mineur <= (SELECT coalesce(sum(w.amount_minor), 0) FROM public.wallet_entries w
                                                    WHERE w.refund_of_entry_id = a.entry_id AND w.reference_type = 'refund')
                            - (SELECT coalesce(sum(x.montant_repris_mineur), 0) FROM public.remboursements_echecs x
                                WHERE x.commande_id = a.commande_id AND x.profile_id = a.profile_id)
                            - (SELECT coalesce(sum(rp.montant_mineur), 0) FROM public.remboursements_paiement rp
                                 JOIN public.litiges_paiement l ON l.id = rp.litige_id AND l.statut = 'gagne'
                                WHERE rp.commande_id = a.commande_id AND rp.profile_id = a.profile_id))))
$f$;
REVOKE ALL ON FUNCTION private.fac_mois_rendu(uuid) FROM public, anon, authenticated, service_role;

SELECT pg_temp.remplacer('private.fac_rouvrir_si_negatif(uuid,text)',
$a$            ORDER BY mois DESC, emise_le DESC LOOP
    EXIT WHEN private.fac_solde_profil(p_profil) >= 0;$a$,
$b$            -- S1c : d'abord le mois que ce remboursement vient de rendre, puis le plus recent.
            ORDER BY private.fac_mois_rendu(id) DESC, mois DESC, emise_le DESC LOOP
    EXIT WHEN private.fac_solde_profil(p_profil) >= 0;$b$);
SELECT pg_temp.remplacer('private.fac_rouvrir_si_negatif(uuid,text)',
$a$  -- Suspension immediate (on paie avant de commencer : ni rappels ni delai).
  INSERT$a$,
$b$  -- S1c : la facture rouverte prend le prix en vigueur (acces offert, prix special).
  PERFORM private.h22_recalculer_factures_couvertes(b.id, 'remboursement')
     FROM public.bourses_eleves b WHERE b.profile_id = p_profil AND b.retiree_le IS NULL;
  -- S1c : on ne coupe que pour un mois commence, non offert, et dont il manque plus qu'un petit reste.
  SELECT x.id INTO v_plus_ancienne FROM public.factures_mensuelles x
   WHERE x.profile_id = p_profil AND x.statut = 'a_financer' AND x.total_mineur > 0
     AND x.mois <= private.fac_mois_courant() AND NOT private.fac_bourse_couvre(p_profil, x.mois)
     AND private.fac_manque_jusqu_a(p_profil, x.mois) >= private.rch_minimum_carte()
   ORDER BY x.mois LIMIT 1;
  IF NOT FOUND THEN
    RETURN v_n;
  END IF;
  -- Suspension immediate (on paie avant de commencer : ni rappels ni delai).
  INSERT$b$);

-- ---------------------------------------------------------------------------
-- 2. Un petit reste : ni relance, ni coupure
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.fac_traiter_relances(date)',
$a$         OR private.fac_bourse_couvre(f.profile_id, f.mois) THEN
        CONTINUE;$a$,
$b$         OR private.fac_bourse_couvre(f.profile_id, f.mois)
         -- S1c : un reste qu'une carte refuse ne se relance pas.
         OR private.fac_manque_jusqu_a(f.profile_id, f.mois) < private.rch_minimum_carte() THEN
        CONTINUE;$b$);
SELECT pg_temp.remplacer('private.fac_traiter_relances(date)',
$a$         OR private.fac_eleve_suspendu(f.profile_id) THEN
        CONTINUE;$a$,
$b$         OR private.fac_eleve_suspendu(f.profile_id)
         OR private.fac_manque_jusqu_a(f.profile_id, f.mois) < private.rch_minimum_carte() THEN  -- S1c
        CONTINUE;$b$);
SELECT pg_temp.remplacer('private.fac_traiter_relances(date)',
$a$         OR private.fac_eleve_suspendu(f.profile_id)
         OR (NOT private.fac_deja_paye$a$,
$b$         OR private.fac_eleve_suspendu(f.profile_id)
         OR private.fac_manque_jusqu_a(f.profile_id, f.mois) < private.rch_minimum_carte()  -- S1c : ni coupure
         OR (NOT private.fac_deja_paye$b$);
SELECT pg_temp.remplacer('public.demander_paiement_maintenant(uuid)',
$a$  IF v_etat IN ('a_payer', 'en_retard')
$a$,
$b$  IF v_etat IN ('a_payer', 'en_retard')
     AND private.fac_reste_a_payer(p_profil) >= private.rch_minimum_carte()  -- S1c : rien a payer par carte, aucun avis
$b$);
SELECT pg_temp.remplacer('private.fac_premier_paiement_a_l_entree()',
$a$      IF private.fac_etat_paiement(NEW.student_id) = 'a_payer'
$a$,
$b$      IF private.fac_etat_paiement(NEW.student_id) = 'a_payer'
         AND private.fac_reste_a_payer(NEW.student_id) >= private.rch_minimum_carte()  -- S1c
$b$);

-- ---------------------------------------------------------------------------
-- 3. Un acces coupe avant ces regles n'est pas une impasse
-- ---------------------------------------------------------------------------
-- La passe de nuit rend l'acces coupe pour un mois a venir, ou pour un reste qu'aucune carte ne peut regler.
SELECT pg_temp.remplacer('private.fac_retablir_acces(uuid,date)',
$a$  SELECT f.statut INTO v_statut FROM public.factures_mensuelles f WHERE f.id = s.facture_id;$a$,
$b$  SELECT CASE WHEN f.statut <> 'a_financer' THEN f.statut
              -- S1c : rien a payer par carte, ou un mois pas encore commence.
              WHEN private.fac_manque_jusqu_a(p_profil, f.mois) < private.rch_minimum_carte() THEN 'financee'
              WHEN f.mois > p_jour THEN 'a_venir' ELSE f.statut END
    INTO v_statut FROM public.factures_mensuelles f WHERE f.id = s.facture_id;$b$);

-- ---------------------------------------------------------------------------
-- 4. Les mois payes d'avance suivent l'argent qui reste
-- ---------------------------------------------------------------------------
-- a. Les centimes d'arrondi d'un paiement de plusieurs mois ne comptent pas pour un mois de plus.
-- b. Le mois du et l'avance payes separement : si l'argent rendu laisse un mois d'avance sans rien pour le couvrir, ce
--    mois redevient payable, le plus lointain d'abord. Si l'argent revient, il est de nouveau paye.
CREATE OR REPLACE FUNCTION private.rch_argent_libre(p_profil uuid) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT (private.fac_solde_profil(p_profil)
    - coalesce((SELECT sum(f.total_mineur) FROM public.factures_mensuelles f
                 WHERE f.profile_id = p_profil AND f.statut = 'a_financer'), 0)
    - coalesce((SELECT sum(private.fac_part_engagement(e, m::date)) FROM public.engagements_prepaiement e
                 CROSS JOIN LATERAL pg_catalog.generate_series(e.mois_debut::timestamp,
                   e.mois_debut + pg_catalog.make_interval(months => e.nb_mois - 1), interval '1 month') m
                 WHERE e.profile_id = p_profil AND e.annule_le IS NULL AND m::date > private.fac_mois_courant()
                   AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                                    WHERE f.profile_id = p_profil AND f.mois = m::date AND f.statut <> 'annulee')), 0))::bigint;
$$;
REVOKE ALL ON FUNCTION private.rch_argent_libre(uuid) FROM PUBLIC, anon, authenticated;
COMMENT ON FUNCTION private.rch_argent_libre(uuid) IS
  'S1c : le solde moins ce qui est du et les mois d''avance pas encore factures ; negatif, il manque de l''argent.';

SELECT pg_temp.remplacer('private.rch_accorder_mois_rendus(uuid)',
$a$SELECT e.id, e.annule_le, e.nb_mois AS note,$a$,
$b$SELECT e.id, e.annule_le, e.commande_id, e.profile_id, e.nb_mois AS note,$b$);
SELECT pg_temp.remplacer('private.rch_accorder_mois_rendus(uuid)',
$a$     WHERE e.commande_id = p_commande AND a.montant_mineur > a.dette_mineur
  LOOP
    v_n := CASE WHEN r.garde <= 0 THEN 0
                ELSE least(r.nb, pg_catalog.ceil(r.garde::numeric / greatest(r.total / r.nb, 1)))::integer END;
$a$,
$b$     WHERE (e.commande_id = p_commande  -- S1c : et les avances des autres paiements de ces eleves
            OR e.profile_id IN (SELECT x.profile_id FROM public.commandes_recharge_allocations x
                                 WHERE x.commande_id = p_commande))
       AND a.montant_mineur > a.dette_mineur
     ORDER BY (e.commande_id = p_commande) DESC, e.mois_debut
  LOOP
    -- S1c : une avance d'un autre paiement ne revient que si de l'argent libre la couvre.
    CONTINUE WHEN r.commande_id <> p_commande AND private.rch_argent_libre(r.profile_id) <= 0;
    v_n := CASE WHEN r.garde <= 0 THEN 0
                WHEN r.garde <= r.total % r.nb THEN 0  -- S1c : les centimes d'arrondi ne sont pas un mois
                ELSE least(r.nb, pg_catalog.ceil((r.garde - r.total % r.nb)::numeric / greatest(r.total / r.nb, 1)))::integer END;
$b$);
SELECT pg_temp.remplacer('private.rch_accorder_mois_rendus(uuid)',
$a$        NULL;
      END;
    END IF;
  END LOOP;
$a$,
$b$        NULL;
      END;
    END IF;
  END LOOP;
  -- S1c : un mois d'avance pas encore facture que plus aucun argent ne couvre redevient payable.
  LOOP
    SELECT e.id, e.nb_mois AS nb, e.total_mineur AS total INTO r FROM public.engagements_prepaiement e
     CROSS JOIN LATERAL (SELECT (e.mois_debut + pg_catalog.make_interval(months => e.nb_mois - 1))::date AS mois) d
     WHERE e.annule_le IS NULL AND d.mois > private.fac_mois_courant()
       AND e.profile_id IN (SELECT x.profile_id FROM public.commandes_recharge_allocations x WHERE x.commande_id = p_commande)
       AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                        WHERE f.profile_id = e.profile_id AND f.mois = d.mois AND f.statut <> 'annulee')
       AND private.fac_part_engagement(e, d.mois) > 0
       AND -private.rch_argent_libre(e.profile_id) >= private.fac_part_engagement(e, d.mois)
     ORDER BY d.mois DESC LIMIT 1;
    EXIT WHEN NOT FOUND;
    IF r.nb = 1 THEN
      UPDATE public.engagements_prepaiement SET annule_le = pg_catalog.clock_timestamp() WHERE id = r.id;
    ELSE
      UPDATE public.engagements_prepaiement
         SET nb_mois = r.nb - 1, total_mineur = (r.total / r.nb) * (r.nb - 1),
             formule = CASE WHEN r.nb > 12 THEN 'annuel' WHEN r.nb > 3 THEN 'trimestriel' ELSE 'avance' END
       WHERE id = r.id;
    END IF;
  END LOOP;
$b$);

DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.fac_manque_jusqu_a(uuid,date)', 'private.fac_mois_rendu(uuid)', 'private.rch_argent_libre(uuid)', 'private.fac_rouvrir_si_negatif(uuid,text)',
                             'private.fac_traiter_relances(date)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'S1c : % executable par un client', v_f;
    END IF;
  END LOOP;
END
$postflight$;
