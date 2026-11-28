-- PAIEMENT-CORRECTIF (directeur, 28/11/2026 : « un eleve n'arrive pas a payer plus d'un mois, peut-etre parce qu'il
-- est endette, mais meme avec ca, il faut permettre a quelqu'un de payer plusieurs mois y compris sa dette » ;
-- DECISIONS-ARBITREES-2026-11-28 A11).
--
-- Cause prouvee (lot V0-DIAG-PAIEMENT) : le declencheur `recap_lignes_dette_famille` (migration 20261203100000,
-- `private.dette_famille_bloque`) refuse toute ligne de recapitulatif qui depasse ce qui est du (`fac_reste_a_payer`)
-- des qu'une dette de FAMILLE est ouverte (`dettes_famille` : frais d'une contestation perdue). Or aucun chemin ne
-- permettait a la famille de payer cette dette elle-meme (`regler_dette_famille` est reserve a la direction) : une
-- famille endettee ne pouvait donc payer qu'UN mois (ce qui est facture), jamais d'avance, jusqu'a l'intervention de
-- la direction.
--
-- Correction : la dette de famille se paie DANS le meme paiement que les mois d'avance. Le serveur la calcule :
--   * `recharge_verifier_montants` ajoute au recapitulatif le montant de la dette ouverte (colonne
--     `recharges_recapitulatifs.dette_famille_mineur`) des qu'une ligne depasse ce qui est du ; le total la contient ;
--   * le declencheur ne bloque plus un recapitulatif qui solde toute la dette ouverte ;
--   * `recharge_payer` refuse (« le montant a change ») si la dette n'est plus celle du recapitulatif, copie la dette
--     sur la commande (`commandes_recharge.dette_famille_mineur`) et en fait une ligne de la page de paiement ;
--   * le webhook signe, apres avoir credite les profils, solde les lignes de dette nees AVANT la commande (jamais une
--     dette nee entre-temps), avec le motif et l'auteur ; la dette n'est credite a aucun profil (aucun solde, aucun
--     engagement, jamais rendue).
-- Rien d'autre ne change : memes offres, memes prix, memes remises et plafonds, paie des enseignants intacte.
-- Aucune suppression ; aucune donnee de personne modifiee ; colonnes ajoutees avec 0 par defaut.

DO $preflight$
BEGIN
  IF to_regprocedure('private.dette_famille_bloque()') IS NULL
     OR to_regprocedure('public.recharge_verifier_montants(jsonb)') IS NULL
     OR to_regprocedure('public.recharge_payer(uuid,uuid)') IS NULL
     OR to_regprocedure('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)') IS NULL
     OR to_regclass('public.dettes_famille') IS NULL THEN
    RAISE EXCEPTION 'PAIEMENT-CORRECTIF : les migrations 20261203000000 et 20261203100000 doivent preceder';
  END IF;
END;
$preflight$;

-- Outil de la migration (detruit avec la session) : remplace [p_ancre] par [p_neuf] dans la definition actuelle de
-- [p_fonction], exactement une fois, puis rafraichit l'empreinte F86 de son commentaire.
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
  v_n integer;
  v_com text;
BEGIN
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')))
         / pg_catalog.length(p_ancre);
  IF v_n = 0 AND pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;  -- deja remplace : rejeu sans effet
  END IF;
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'PAIEMENT-CORRECTIF : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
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
-- 1. Colonnes : la dette de famille portee par le recapitulatif et par la commande.
-- ---------------------------------------------------------------------------
ALTER TABLE public.recharges_recapitulatifs
  ADD COLUMN IF NOT EXISTS dette_famille_mineur bigint NOT NULL DEFAULT 0 CHECK (dette_famille_mineur >= 0);
ALTER TABLE public.commandes_recharge
  ADD COLUMN IF NOT EXISTS dette_famille_mineur bigint NOT NULL DEFAULT 0 CHECK (dette_famille_mineur >= 0);
COMMENT ON COLUMN public.recharges_recapitulatifs.dette_famille_mineur IS
  'PAIEMENT-CORRECTIF (28/11/2026) : la dette de famille ouverte, payee dans ce recapitulatif (0 : non incluse). Comprise dans total_mineur.';
COMMENT ON COLUMN public.commandes_recharge.dette_famille_mineur IS
  'PAIEMENT-CORRECTIF (28/11/2026) : la part du total qui solde la dette de famille (jamais creditee a un profil, jamais rendue).';

-- ---------------------------------------------------------------------------
-- 2. Le declencheur : un recapitulatif qui solde toute la dette ouverte n'est plus bloque.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION private.dette_famille_bloque()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_foyer uuid;
  v_paye bigint;
BEGIN
  IF TG_TABLE_NAME = 'profiles' THEN
    IF NEW.role = 'student' THEN
      v_foyer := NEW.household_id;
    END IF;
  ELSIF TG_TABLE_NAME = 'demandes_horaires_famille' THEN
    SELECT p.household_id INTO v_foyer FROM public.profiles p WHERE p.id = NEW.eleve_id;
  ELSIF TG_TABLE_NAME = 'recharges_recap_lignes' THEN
    -- Prepaiement : une ligne au-dela de ce qui est du. Payer ce qui est du reste permis, et payer d'avance en
    -- soldant la dette dans le meme paiement l'est aussi (PAIEMENT-CORRECTIF).
    IF NEW.montant_mineur > private.fac_reste_a_payer(NEW.profile_id) THEN
      SELECT r.household_id, r.dette_famille_mineur INTO v_foyer, v_paye
        FROM public.recharges_recapitulatifs r WHERE r.id = NEW.recapitulatif_id;
      IF v_foyer IS NOT NULL AND coalesce(v_paye, 0) >= private.dette_famille_ouverte(v_foyer) THEN
        v_foyer := NULL;
      END IF;
    END IF;
  END IF;
  IF v_foyer IS NOT NULL AND private.dette_famille_ouverte(v_foyer) > 0 THEN
    RAISE EXCEPTION 'DETTE_FAMILLE : une dette de la famille bloque ce nouvel achat tant qu''elle n''est pas reglee'
      USING ERRCODE = 'P0001';
  END IF;
  RETURN NEW;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Le recapitulatif : la dette ouverte s'ajoute des qu'une ligne depasse ce qui est du.
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.recharge_verifier_montants(jsonb)'::regprocedure,
$a$  v_vus uuid[] := ARRAY[]::uuid[];
BEGIN$a$,
$b$  v_vus uuid[] := ARRAY[]::uuid[];
  v_df bigint := 0;
BEGIN$b$);
-- Le recapitulatif nait avec la dette ouverte : le declencheur laisse passer les lignes d'avance. Elle est retiree
-- plus bas quand aucune ligne ne depasse ce qui est du.
SELECT pg_temp.remplacer('public.recharge_verifier_montants(jsonb)'::regprocedure,
$a$  INSERT INTO public.recharges_recapitulatifs (titulaire, household_id, devise, total_mineur, expire_le)
  VALUES (auth.uid(), v_foyer, v_devise, 1, pg_catalog.clock_timestamp() + interval '1 hour')
  RETURNING id INTO v_id;$a$,
$b$  INSERT INTO public.recharges_recapitulatifs (titulaire, household_id, devise, total_mineur, expire_le,
                                                dette_famille_mineur)
  VALUES (auth.uid(), v_foyer, v_devise, 1, pg_catalog.clock_timestamp() + interval '1 hour',
          private.dette_famille_ouverte(v_foyer))
  RETURNING id INTO v_id;$b$);
SELECT pg_temp.remplacer('public.recharge_verifier_montants(jsonb)'::regprocedure,
$a$  UPDATE public.recharges_recapitulatifs SET total_mineur = v_total WHERE id = v_id;$a$,
$b$  -- PAIEMENT-CORRECTIF : la dette de famille ouverte se paie avec les mois d'avance, dans le meme paiement.
  IF EXISTS (SELECT 1 FROM public.recharges_recap_lignes l
              WHERE l.recapitulatif_id = v_id
                AND l.montant_mineur > private.fac_reste_a_payer(l.profile_id)) THEN
    v_df := private.dette_famille_ouverte(v_foyer);
  END IF;
  UPDATE public.recharges_recapitulatifs
     SET total_mineur = v_total + v_df, dette_famille_mineur = v_df
   WHERE id = v_id;$b$);
SELECT pg_temp.remplacer('public.recharge_verifier_montants(jsonb)'::regprocedure,
$a$    'total', private.bf1_montant(v_total, v_devise),$a$,
$b$    'total', private.bf1_montant(v_total + v_df, v_devise),
    'detteFamille', CASE WHEN v_df > 0 THEN private.bf1_montant(v_df, v_devise) END,$b$);

-- ---------------------------------------------------------------------------
-- 4. La commande : elle reprend la dette, la verifie, et la montre comme une ligne de la page de paiement.
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.recharge_payer(uuid,uuid)'::regprocedure,
$a$    INSERT INTO public.commandes_recharge
      (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur)
    VALUES (v_id, 'RWY-' || pg_catalog.upper(pg_catalog.substr(pg_catalog.md5(v_id::text), 1, 8)),
            v_r.id, auth.uid(), v_r.household_id, p_cle, v_r.devise, v_r.total_mineur)$a$,
$b$    -- PAIEMENT-CORRECTIF : la dette de famille du recapitulatif doit etre exactement celle d'aujourd'hui.
    IF v_r.dette_famille_mineur > 0
       AND v_r.dette_famille_mineur IS DISTINCT FROM private.dette_famille_ouverte(v_r.household_id) THEN
      RAISE EXCEPTION 'le montant a changé, vérifiez à nouveau' USING ERRCODE = '22023';
    END IF;
    INSERT INTO public.commandes_recharge
      (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur, dette_famille_mineur)
    VALUES (v_id, 'RWY-' || pg_catalog.upper(pg_catalog.substr(pg_catalog.md5(v_id::text), 1, 8)),
            v_r.id, auth.uid(), v_r.household_id, p_cle, v_r.devise, v_r.total_mineur, v_r.dette_famille_mineur)$b$);
SELECT pg_temp.remplacer('public.recharge_payer(uuid,uuid)'::regprocedure,
$a$                         JOIN public.profiles p ON p.id = a.profile_id
                        WHERE a.commande_id = v_c.id));$a$,
$b$                         JOIN public.profiles p ON p.id = a.profile_id
                        WHERE a.commande_id = v_c.id)
                      || CASE WHEN v_c.dette_famille_mineur > 0
                              THEN pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                                     'prenom', '', 'mineur', v_c.dette_famille_mineur,
                                     'formule', 'dette_famille', 'mois', private.fac_mois_courant()))
                              ELSE '[]'::jsonb END);$b$);

-- ---------------------------------------------------------------------------
-- 5. Le webhook signe : apres avoir credite les profils, il solde la dette de famille payee.
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)'::regprocedure,
$a$      UPDATE public.commandes_recharge SET etat = 'completed', termine_le = pg_catalog.clock_timestamp()
       WHERE id = v_c.id;$a$,
$b$      -- PAIEMENT-CORRECTIF : la dette de famille payee avec cette commande est soldee (seulement les lignes nees
      -- avant la commande : jamais une dette nee pendant le paiement). Elle n'est creditee a aucun profil.
      IF v_c.dette_famille_mineur > 0 THEN
        UPDATE public.dettes_famille
           SET reglee_le = pg_catalog.clock_timestamp(), reglee_par = v_c.titulaire,
               regle_motif = 'payee_en_ligne ' || v_c.reference
         WHERE household_id = v_c.household_id AND reglee_le IS NULL AND cree_le <= v_c.cree_le;
        PERFORM public.log_sensitive_access('dette_famille_reglee', 'dettes_famille', v_c.id::text,
          pg_catalog.jsonb_build_object('household_id', v_c.household_id,
                                        'montant_mineur', v_c.dette_famille_mineur, 'commande', v_c.reference));
      END IF;
      UPDATE public.commandes_recharge SET etat = 'completed', termine_le = pg_catalog.clock_timestamp()
       WHERE id = v_c.id;$b$);

-- ---------------------------------------------------------------------------
-- 6. Postflight : les remplacements sont en place, les droits n'ont pas bouge.
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.recharge_verifier_montants(jsonb)'::regprocedure),
                       'dette_famille_mineur = v_df') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.recharge_payer(uuid,uuid)'::regprocedure),
                          'dette_famille') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
          'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)'::regprocedure),
          'payee_en_ligne') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.dette_famille_bloque()'::regprocedure),
                          'v_paye') = 0 THEN
    RAISE EXCEPTION 'PAIEMENT-CORRECTIF : un remplacement de texte manque';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.recharge_verifier_montants(jsonb)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.recharge_payer(uuid,uuid)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated',
          'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.dette_famille_bloque()'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'PAIEMENT-CORRECTIF : droits d''execution inattendus';
  END IF;
END;
$postflight$;
