-- PAIEMENT S1c (24/12/2026) : « ne pas couper a tort ».
--
--   1. Un remboursement rouvre d'abord le mois rendu, au prix en vigueur (acces offert, prix special). L'acces ne
--      s'arrete que pour un mois commence et encore du (regle du 01/11/2026 : « l'acces de ce mois ») ; un mois a venir
--      redevient a payer, sans coupure.
--   2. Un reste qu'une carte refuse (moins de 0,50 $) n'est ni relance, ni cause de coupure : il s'ajoute au mois suivant.
--
--   3. Un acces deja coupe pour un mois a venir, ou pour ce petit reste, est rendu a la passe de nuit suivante.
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

DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.fac_manque_jusqu_a(uuid,date)', 'private.fac_mois_rendu(uuid)', 'private.fac_rouvrir_si_negatif(uuid,text)',
                             'private.fac_traiter_relances(date)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'S1c : % executable par un client', v_f;
    END IF;
  END LOOP;
END
$postflight$;
