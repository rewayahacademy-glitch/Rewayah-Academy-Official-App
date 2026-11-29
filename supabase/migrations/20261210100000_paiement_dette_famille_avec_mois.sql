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
--   * `recharge_verifier_montants` ajoute au recapitulatif les dettes ouvertes de la devise du foyer (leurs
--     identifiants et leur somme : `dettes_famille_ids`, `dette_famille_mineur`) des qu'une ligne depasse ce qui est
--     du ; le total les contient. Une ligne `{"detteFamille": true}` seule regle la dette sans mois d'avance ;
--   * le declencheur ne bloque plus un recapitulatif qui solde toute la dette ouverte ;
--   * `recharge_payer` refuse (« le montant a change ») des qu'une ligne depasse le du et que les dettes ouvertes ne
--     sont plus EXACTEMENT celles du recapitulatif (meme si le recapitulatif n'en avait aucune), copie les
--     identifiants sur la commande et fait de la dette une ligne de la page de paiement ;
--   * le webhook signe solde UNIQUEMENT les dettes figees sur la commande (`UPDATE ... RETURNING`), sans les
--     creditor a aucun profil ; si moins que la dette payee est effectivement soldee (deux commandes ouvertes, ou la
--     direction l'a deja reglee), l'ecart est un TROP-PERCU a rendre : `commandes_recharge.dette_famille_trop_percu_mineur`
--     et une ligne du journal d'audit, jamais perdu ni credite en silence ;
--   * un remboursement qui depasse les allocations, ou une contestation, ROUVRE les dettes soldees par la commande ;
--     la contestation gagnee les solde de nouveau.
-- La part « dette » ne vit QUE dans `commandes_recharge.dette_famille_mineur` (rapprochement Stripe : total de la
-- commande = somme des allocations + cette colonne).
-- Rien d'autre ne change : memes offres, memes prix, memes remises et plafonds, paie des enseignants intacte.
-- Ajout (coordinateur, 28/11/2026) : `recharge_beneficiaires` rend aussi `limite` par profil (bourse qui s'arrete,
-- acces offert), pour que l'ecran dise pourquoi les mois d'avance s'arretent ou n'existent pas ; aucun montant ne change.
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
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;  -- deja remplace (meme quand le nouveau texte garde l'ancre) : rejeu sans effet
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

-- Rafraichit l'empreinte F86 d'une fonction recreee en entier.
CREATE OR REPLACE FUNCTION pg_temp.empreinte(p_fonction regprocedure)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_com text := pg_catalog.obj_description(p_fonction, 'pg_proc');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_fonction)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_fonction, v_com);
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 1. Colonnes : les dettes portees par le recapitulatif et par la commande.
-- ---------------------------------------------------------------------------
ALTER TABLE public.recharges_recapitulatifs
  ADD COLUMN IF NOT EXISTS dette_famille_mineur bigint NOT NULL DEFAULT 0 CHECK (dette_famille_mineur >= 0),
  ADD COLUMN IF NOT EXISTS dettes_famille_ids uuid[] NOT NULL DEFAULT '{}';
ALTER TABLE public.commandes_recharge
  ADD COLUMN IF NOT EXISTS dette_famille_mineur bigint NOT NULL DEFAULT 0 CHECK (dette_famille_mineur >= 0),
  ADD COLUMN IF NOT EXISTS dettes_famille_ids uuid[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS dette_famille_trop_percu_mineur bigint NOT NULL DEFAULT 0
    CHECK (dette_famille_trop_percu_mineur >= 0);
ALTER TABLE public.dettes_famille
  ADD COLUMN IF NOT EXISTS reglee_par_commande uuid REFERENCES public.commandes_recharge(id);
COMMENT ON COLUMN public.recharges_recapitulatifs.dette_famille_mineur IS
  'PAIEMENT-CORRECTIF (28/11/2026) : la somme des dettes de famille payees dans ce recapitulatif (0 : non incluses). Comprise dans total_mineur.';
COMMENT ON COLUMN public.recharges_recapitulatifs.dettes_famille_ids IS
  'PAIEMENT-CORRECTIF : les identifiants (tries) des dettes de famille incluses.';
COMMENT ON COLUMN public.commandes_recharge.dette_famille_mineur IS
  'PAIEMENT-CORRECTIF (28/11/2026) : la part du total qui solde des dettes de famille. Elle ne vit QUE ici (rapprochement Stripe : total = allocations + cette part). Jamais creditee a un profil.';
COMMENT ON COLUMN public.commandes_recharge.dettes_famille_ids IS
  'PAIEMENT-CORRECTIF : les dettes figees sur la commande ; le webhook ne solde que celles-la.';
COMMENT ON COLUMN public.commandes_recharge.dette_famille_trop_percu_mineur IS
  'PAIEMENT-CORRECTIF : ce qui a ete paye pour des dettes deja soldees (deux commandes, ou reglement direct par la direction) : un trop-percu A RENDRE, jamais credite.';
COMMENT ON COLUMN public.dettes_famille.reglee_par_commande IS
  'PAIEMENT-CORRECTIF : la commande en ligne qui a solde la dette ; un remboursement ou une contestation de cette commande la rouvre.';

-- ---------------------------------------------------------------------------
-- 2. Le declencheur et les aides : un recapitulatif qui solde toute la dette ouverte n'est plus bloque.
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

-- Les dettes ouvertes de la devise donnee : leurs identifiants tries et leur somme.
CREATE OR REPLACE FUNCTION private.dette_famille_ouvertes(p_household uuid, p_devise text)
RETURNS TABLE (ids uuid[], total bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.array_agg(d.id ORDER BY d.id), '{}'::uuid[]), coalesce(sum(d.montant_mineur), 0)::bigint
    FROM public.dettes_famille d
   WHERE d.household_id = p_household AND d.reglee_le IS NULL AND d.devise = p_devise;
$function$;
ALTER FUNCTION private.dette_famille_ouvertes(uuid, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.dette_famille_ouvertes(uuid, text) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- Rouvre les dettes soldees par une commande (remboursement au-dela des allocations, contestation) ; trace.
CREATE OR REPLACE FUNCTION private.dette_famille_rouvrir(p_commande uuid, p_motif text)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_n integer;
  v_montant bigint;
BEGIN
  SELECT coalesce(sum(d.montant_mineur), 0) INTO v_montant FROM public.dettes_famille d
   WHERE d.reglee_par_commande = p_commande AND d.reglee_le IS NOT NULL;
  UPDATE public.dettes_famille SET reglee_le = NULL, reglee_par = NULL, regle_motif = NULL
   WHERE reglee_par_commande = p_commande AND reglee_le IS NOT NULL;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n > 0 THEN
    PERFORM public.log_sensitive_access('dette_famille_rouverte', 'commandes_recharge', p_commande::text,
      pg_catalog.jsonb_build_object('motif', p_motif, 'lignes', v_n, 'montant_mineur', v_montant));
  END IF;
  RETURN v_n;
END;
$function$;
ALTER FUNCTION private.dette_famille_rouvrir(uuid, text) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.dette_famille_rouvrir(uuid, text) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- La contestation est gagnee : l'argent revient, les dettes que la commande avait soldees le sont de nouveau.
CREATE OR REPLACE FUNCTION private.dette_famille_resolder(p_commande uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.commandes_recharge;
  v_n integer;
BEGIN
  SELECT * INTO v_c FROM public.commandes_recharge WHERE id = p_commande;
  UPDATE public.dettes_famille
     SET reglee_le = pg_catalog.clock_timestamp(), reglee_par = v_c.titulaire,
         regle_motif = 'payee_en_ligne ' || v_c.reference || ' (contestation gagnee)'
   WHERE reglee_par_commande = p_commande AND reglee_le IS NULL;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n > 0 THEN
    PERFORM public.log_sensitive_access('dette_famille_resoldee', 'commandes_recharge', p_commande::text,
      pg_catalog.jsonb_build_object('lignes', v_n));
  END IF;
  RETURN v_n;
END;
$function$;
ALTER FUNCTION private.dette_famille_resolder(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.dette_famille_resolder(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

-- ---------------------------------------------------------------------------
-- 3. Le recapitulatif : les dettes ouvertes de la devise du foyer s'ajoutent des qu'une ligne depasse ce qui est
--    du ; une ligne {"detteFamille": true} seule regle la dette sans mois d'avance.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.recharge_verifier_montants(p_choix jsonb)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_foyer uuid := public.app_household_id();
  v_devise text;
  v_id uuid;
  v_total bigint := 0;
  v_rang integer := 0;
  v_c jsonb;
  v_profil uuid;
  v_montant bigint;
  v_nb integer;
  v_o record;
  v_vus uuid[] := ARRAY[]::uuid[];
  v_ids uuid[];
  v_df bigint;
  v_seul boolean;
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'recharge reservee au titulaire du foyer' USING ERRCODE = '42501';
  END IF;
  IF p_choix IS NULL OR pg_catalog.jsonb_typeof(p_choix) <> 'array'
     OR pg_catalog.jsonb_array_length(p_choix) NOT BETWEEN 1 AND 20 THEN
    RAISE EXCEPTION 'choix invalides' USING ERRCODE = '22023';
  END IF;
  v_devise := private.rch_devise(v_foyer);
  IF v_devise IS NULL THEN
    RAISE EXCEPTION 'aucune politique commerciale en vigueur' USING ERRCODE = 'P0002';
  END IF;
  -- Les dettes de famille ouvertes dans la devise du foyer (PAIEMENT-CORRECTIF).
  SELECT o.ids, o.total INTO v_ids, v_df FROM private.dette_famille_ouvertes(v_foyer, v_devise) o;
  v_seul := EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(p_choix) AS x(j)
                     WHERE pg_catalog.jsonb_typeof(x.j) = 'object' AND x.j ? 'detteFamille');
  IF v_seul THEN
    -- Regler les frais dus sans mois d'avance : une seule ligne, rien d'autre.
    IF pg_catalog.jsonb_array_length(p_choix) <> 1
       OR (p_choix -> 0 ->> 'detteFamille') IS DISTINCT FROM 'true'
       OR (p_choix -> 0 ->> 'devise') IS DISTINCT FROM v_devise THEN
      RAISE EXCEPTION 'choix invalides' USING ERRCODE = '22023';
    END IF;
    IF v_df <= 0 OR EXISTS (SELECT 1 FROM public.dettes_famille d
                             WHERE d.household_id = v_foyer AND d.reglee_le IS NULL AND d.devise <> v_devise) THEN
      RAISE EXCEPTION 'montant non propose' USING ERRCODE = '22023';
    END IF;
    INSERT INTO public.recharges_recapitulatifs (titulaire, household_id, devise, total_mineur, expire_le,
                                                  dette_famille_mineur, dettes_famille_ids)
    VALUES (auth.uid(), v_foyer, v_devise, v_df, pg_catalog.clock_timestamp() + interval '1 hour', v_df, v_ids)
    RETURNING id INTO v_id;
    RETURN pg_catalog.jsonb_build_object('id', v_id, 'total', private.bf1_montant(v_df, v_devise),
      'detteFamille', private.bf1_montant(v_df, v_devise), 'lignes', '[]'::jsonb);
  END IF;
  -- Le recapitulatif nait avec les dettes ouvertes : le declencheur laisse passer les lignes d'avance. Elles sont
  -- retirees plus bas quand aucune ligne ne depasse ce qui est du.
  INSERT INTO public.recharges_recapitulatifs (titulaire, household_id, devise, total_mineur, expire_le,
                                                dette_famille_mineur, dettes_famille_ids)
  VALUES (auth.uid(), v_foyer, v_devise, 1, pg_catalog.clock_timestamp() + interval '1 hour', v_df, v_ids)
  RETURNING id INTO v_id;
  FOR v_c IN
    SELECT x.j
      FROM pg_catalog.jsonb_array_elements(p_choix) AS x(j)
      LEFT JOIN public.profiles pr
        ON pr.id = (CASE WHEN pg_catalog.jsonb_typeof(x.j -> 'profilId') = 'string'
                          AND (x.j ->> 'profilId') ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
                         THEN (x.j ->> 'profilId')::uuid END)
     ORDER BY pr.created_at NULLS LAST, pr.id
  LOOP
    BEGIN
      v_profil := (v_c ->> 'profilId')::uuid;
      v_montant := (v_c ->> 'mineur')::bigint;
      v_nb := CASE WHEN v_c ? 'nbMois' AND pg_catalog.jsonb_typeof(v_c -> 'nbMois') <> 'null'
                   THEN (v_c ->> 'nbMois')::integer END;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'choix invalide' USING ERRCODE = '22023';
    END;
    IF v_profil IS NULL OR NOT private.rch_beneficiaire(v_profil) THEN
      RAISE EXCEPTION 'profil hors du foyer' USING ERRCODE = '42501';
    END IF;
    IF v_profil = ANY (v_vus) THEN
      RAISE EXCEPTION 'profil en double' USING ERRCODE = '22023';
    END IF;
    v_vus := v_vus || v_profil;
    SELECT o.* INTO v_o FROM private.rch_options(v_profil) o
     WHERE o.montant = v_montant AND o.montant > 0 AND (v_nb IS NULL OR o.nb_mois = v_nb);
    IF (v_c ->> 'devise') IS DISTINCT FROM v_devise OR v_o.formule IS NULL THEN
      RAISE EXCEPTION 'montant non propose' USING ERRCODE = '22023';
    END IF;
    v_rang := v_rang + 1;
    INSERT INTO public.recharges_recap_lignes
      (recapitulatif_id, rang, profile_id, montant_mineur, formule, nb_mois, dette_mineur, mois_debut,
       prix_mensuel_mineur)
    VALUES (v_id, v_rang, v_profil, v_montant, v_o.formule,
            CASE WHEN v_o.nb_mois > 0 THEN v_o.nb_mois END, v_o.dette, v_o.mois_debut,
            (v_o.avance_detail ->> 'unitaireMineur')::bigint);
    v_total := v_total + v_montant;
  END LOOP;
  -- PAIEMENT-CORRECTIF : les dettes de famille ouvertes se paient avec les mois d'avance, dans le meme paiement.
  IF EXISTS (SELECT 1 FROM public.recharges_recap_lignes l
              WHERE l.recapitulatif_id = v_id
                AND l.montant_mineur > private.fac_reste_a_payer(l.profile_id)) THEN
    IF EXISTS (SELECT 1 FROM public.dettes_famille d
                WHERE d.household_id = v_foyer AND d.reglee_le IS NULL AND d.devise <> v_devise) THEN
      RAISE EXCEPTION 'dette de famille dans une autre devise' USING ERRCODE = '22023';
    END IF;
  ELSE
    v_df := 0;
    v_ids := '{}';
  END IF;
  UPDATE public.recharges_recapitulatifs
     SET total_mineur = v_total + v_df, dette_famille_mineur = v_df, dettes_famille_ids = v_ids
   WHERE id = v_id;
  RETURN pg_catalog.jsonb_build_object(
    'id', v_id,
    'total', private.bf1_montant(v_total + v_df, v_devise),
    'detteFamille', CASE WHEN v_df > 0 THEN private.bf1_montant(v_df, v_devise) END,
    'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'beneficiaireId', l.profile_id, 'prenom', p.first_name,
                 'cleAvatar', sp.avatar_storage_key, 'formule', l.formule,
                 'nbMois', l.nb_mois,
                 'dette', private.bf1_montant(l.dette_mineur, v_devise),
                 'moisCouverts', CASE WHEN l.mois_debut IS NULL OR l.nb_mois IS NULL THEN NULL
                   ELSE pg_catalog.jsonb_build_object(
                     'debut', pg_catalog.to_char(l.mois_debut, 'YYYY-MM-DD'),
                     'fin', pg_catalog.to_char((l.mois_debut + pg_catalog.make_interval(months => l.nb_mois - 1))::date, 'YYYY-MM-DD'),
                     'nbMois', l.nb_mois) END,
                 'montant', private.bf1_montant(l.montant_mineur, v_devise)) ORDER BY l.rang)
                 FROM public.recharges_recap_lignes l
                 JOIN public.profiles p ON p.id = l.profile_id
                 LEFT JOIN public.student_profiles sp ON sp.profile_id = l.profile_id
                WHERE l.recapitulatif_id = v_id), '[]'::jsonb));
END;
$function$;
SELECT pg_temp.empreinte('public.recharge_verifier_montants(jsonb)'::regprocedure);

-- ---------------------------------------------------------------------------
-- 4. La commande : elle fige les dettes, les verifie, et les montre comme une ligne de la page de paiement.
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.recharge_payer(uuid,uuid)'::regprocedure,
$a$    INSERT INTO public.commandes_recharge
      (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur)
    VALUES (v_id, 'RWY-' || pg_catalog.upper(pg_catalog.substr(pg_catalog.md5(v_id::text), 1, 8)),
            v_r.id, auth.uid(), v_r.household_id, p_cle, v_r.devise, v_r.total_mineur)$a$,
$b$    -- PAIEMENT-CORRECTIF : des qu'une ligne depasse le du (ou que le recapitulatif porte une dette), les dettes de
    -- famille ouvertes doivent etre EXACTEMENT celles du recapitulatif, meme si le recapitulatif n'en avait aucune.
    IF v_r.dette_famille_mineur > 0 OR EXISTS (SELECT 1 FROM public.recharges_recap_lignes l
                                                 WHERE l.recapitulatif_id = v_r.id
                                                   AND l.montant_mineur > private.fac_reste_a_payer(l.profile_id)) THEN
      IF v_r.dettes_famille_ids IS DISTINCT FROM (
           SELECT coalesce(pg_catalog.array_agg(d.id ORDER BY d.id), '{}'::uuid[]) FROM public.dettes_famille d
            WHERE d.household_id = v_r.household_id AND d.reglee_le IS NULL) THEN
        RAISE EXCEPTION 'le montant a changé, vérifiez à nouveau' USING ERRCODE = '22023';
      END IF;
    END IF;
    INSERT INTO public.commandes_recharge
      (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur,
       dette_famille_mineur, dettes_famille_ids)
    VALUES (v_id, 'RWY-' || pg_catalog.upper(pg_catalog.substr(pg_catalog.md5(v_id::text), 1, 8)),
            v_r.id, auth.uid(), v_r.household_id, p_cle, v_r.devise, v_r.total_mineur,
            v_r.dette_famille_mineur, v_r.dettes_famille_ids)$b$);
SELECT pg_temp.remplacer('public.recharge_payer(uuid,uuid)'::regprocedure,
$a$    'lignesPaiement', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                         'prenom', p.first_name, 'mineur', a.montant_mineur,
                         'formule', a.formule, 'nbMois', a.nb_mois, 'mois', private.fac_mois_courant()) ORDER BY a.rang)
                         FROM public.commandes_recharge_allocations a
                         JOIN public.profiles p ON p.id = a.profile_id
                        WHERE a.commande_id = v_c.id));$a$,
$b$    'lignesPaiement', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                         'prenom', p.first_name, 'mineur', a.montant_mineur,
                         'formule', a.formule, 'nbMois', a.nb_mois, 'mois', private.fac_mois_courant()) ORDER BY a.rang)
                         FROM public.commandes_recharge_allocations a
                         JOIN public.profiles p ON p.id = a.profile_id
                        WHERE a.commande_id = v_c.id), '[]'::jsonb)
                      || CASE WHEN v_c.dette_famille_mineur > 0
                              THEN pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                                     'prenom', '', 'mineur', v_c.dette_famille_mineur,
                                     'formule', 'dette_famille', 'mois', private.fac_mois_courant()))
                              ELSE '[]'::jsonb END);$b$);

-- ---------------------------------------------------------------------------
-- 5. Le webhook signe : il solde les dettes figees sur la commande, et note tout ecart comme trop-percu.
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)'::regprocedure,
$a$  v_suivant date := (private.fac_mois_courant() + interval '1 month')::date;
BEGIN$a$,
$b$  v_suivant date := (private.fac_mois_courant() + interval '1 month')::date;
  v_dette_soldee bigint := 0;
BEGIN$b$);
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)'::regprocedure,
$a$      UPDATE public.commandes_recharge SET etat = 'completed', termine_le = pg_catalog.clock_timestamp()
       WHERE id = v_c.id;$a$,
$b$      -- PAIEMENT-CORRECTIF : seules les dettes figees sur la commande sont soldees (UPDATE ... RETURNING). Si moins que
      -- la dette payee l'est effectivement (deux commandes ouvertes, ou la direction l'a deja reglee), l'ecart est un
      -- TROP-PERCU a rendre : colonne de la commande et journal, jamais perdu ni credite en silence.
      IF v_c.dette_famille_mineur > 0 THEN
        WITH s AS (
          UPDATE public.dettes_famille
             SET reglee_le = pg_catalog.clock_timestamp(), reglee_par = v_c.titulaire,
                 regle_motif = 'payee_en_ligne ' || v_c.reference, reglee_par_commande = v_c.id
           WHERE id = ANY (v_c.dettes_famille_ids) AND reglee_le IS NULL
          RETURNING montant_mineur)
        SELECT coalesce(sum(s.montant_mineur), 0) INTO v_dette_soldee FROM s;
        IF v_dette_soldee < v_c.dette_famille_mineur THEN
          UPDATE public.commandes_recharge
             SET dette_famille_trop_percu_mineur = v_c.dette_famille_mineur - v_dette_soldee
           WHERE id = v_c.id;
          PERFORM public.log_sensitive_access('dette_famille_trop_percu', 'commandes_recharge', v_c.id::text,
            pg_catalog.jsonb_build_object('household_id', v_c.household_id, 'paye_mineur', v_c.dette_famille_mineur,
                                          'solde_mineur', v_dette_soldee,
                                          'trop_percu_mineur', v_c.dette_famille_mineur - v_dette_soldee,
                                          'commande', v_c.reference));
        END IF;
        PERFORM public.log_sensitive_access('dette_famille_reglee', 'commandes_recharge', v_c.id::text,
          pg_catalog.jsonb_build_object('household_id', v_c.household_id, 'montant_mineur', v_dette_soldee,
                                        'commande', v_c.reference));
      END IF;
      UPDATE public.commandes_recharge SET etat = 'completed', termine_le = pg_catalog.clock_timestamp()
       WHERE id = v_c.id;$b$);

-- Un remboursement qui depasse les allocations, ou une contestation : les dettes que la commande avait soldees
-- sont rouvertes ; une contestation gagnee les solde de nouveau.
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$      PERFORM private.fac_notifier_remboursement(v_c.id, 'remboursement_effectue',$a$,
$b$      IF p_montant - v_deja > v_rendu THEN
        PERFORM private.dette_famille_rouvrir(v_c.id, 'remboursement');
      END IF;
      PERFORM private.fac_notifier_remboursement(v_c.id, 'remboursement_effectue',$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$      PERFORM private.fac_notifier_remboursement(v_c.id, 'litige_ouvert',$a$,
$b$      IF coalesce(p_montant, 0) > v_rendu THEN
        PERFORM private.dette_famille_rouvrir(v_c.id, 'litige');
      END IF;
      PERFORM private.fac_notifier_remboursement(v_c.id, 'litige_ouvert',$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure,
$a$      PERFORM private.fac_notifier_remboursement(v_c.id, 'litige_clos',
        pg_catalog.jsonb_build_object('issue', 'gagne', 'montant_mineur', v_l.montant_mineur));$a$,
$b$      PERFORM private.dette_famille_resolder(v_c.id);
      PERFORM private.fac_notifier_remboursement(v_c.id, 'litige_clos',
        pg_catalog.jsonb_build_object('issue', 'gagne', 'montant_mineur', v_l.montant_mineur));$b$);

-- ---------------------------------------------------------------------------
-- 6. Dire pourquoi les mois d'avance s'arretent (bourse) ou n'existent pas (acces offert) : aucun montant ne change.
-- ---------------------------------------------------------------------------
-- `limite` : null, ou {code: 'bourse_fin' | 'acces_offert', jusquA: dernier mois de la bourse (AAAA-MM-01),
-- maxMois: nombre de mois d'avance proposes}. Lu de `rch_options` : ce que l'ecran dit est ce que le serveur propose.
CREATE OR REPLACE FUNCTION private.rch_limite(p_profil uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_m0 date := private.fac_mois_courant();
  v_debut date;
  v_fin_eng date;
  v_fin_fac date;
  b public.bourses_eleves;
  v_max integer;
BEGIN
  IF private.rch_etat(p_profil) <> 'en_classe' THEN
    RETURN NULL;
  END IF;
  -- Le premier mois d'avance : le meme calcul que `rch_options`.
  SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) INTO v_fin_eng
    FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;
  SELECT max((x.mois + interval '1 month')::date) INTO v_fin_fac
    FROM public.factures_mensuelles x WHERE x.profile_id = p_profil AND x.statut <> 'annulee';
  v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
  b := private.fac_bourse(p_profil, v_debut);
  IF b.id IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT coalesce(max(o.nb_mois), 0) INTO v_max FROM private.rch_options(p_profil) o;
  IF v_max = 0 THEN
    IF private.rch_prix_avance(p_profil, v_debut, 1) IS NULL THEN
      RETURN pg_catalog.jsonb_build_object('code', 'acces_offert',
        'jusquA', pg_catalog.to_char(b.mois_fin, 'YYYY-MM-DD'), 'maxMois', 0);
    END IF;
    RETURN NULL;
  END IF;
  IF v_max < 12 AND b.mois_fin < (v_debut + pg_catalog.make_interval(months => 11))::date THEN
    RETURN pg_catalog.jsonb_build_object('code', 'bourse_fin',
      'jusquA', pg_catalog.to_char(b.mois_fin, 'YYYY-MM-DD'), 'maxMois', v_max);
  END IF;
  RETURN NULL;
END;
$function$;
ALTER FUNCTION private.rch_limite(uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.rch_limite(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;

SELECT pg_temp.remplacer('private.rch_explication(uuid,text)'::regprocedure,
$a$    'dette', private.rch_dette(p_profil) - 'totalMineur',$a$,
$b$    'dette', private.rch_dette(p_profil) - 'totalMineur',
    'limite', private.rch_limite(p_profil),$b$);

-- ---------------------------------------------------------------------------
-- 7. Postflight : les remplacements sont en place, les droits n'ont pas bouge.
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.recharge_verifier_montants(jsonb)'::regprocedure),
                       'dettes_famille_ids = v_ids') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.recharge_payer(uuid,uuid)'::regprocedure),
                          'dette_famille') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
          'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)'::regprocedure),
          'payee_en_ligne') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.dette_famille_bloque()'::regprocedure),
                          'v_paye') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.rch_explication(uuid,text)'::regprocedure),
                          'rch_limite') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(
          'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)'::regprocedure),
          'dette_famille_rouvrir') = 0 THEN
    RAISE EXCEPTION 'PAIEMENT-CORRECTIF : un remplacement de texte manque';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.recharge_verifier_montants(jsonb)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.recharge_payer(uuid,uuid)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated',
          'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.dette_famille_bloque()'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.dette_famille_rouvrir(uuid,text)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.dette_famille_resolder(uuid)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.dette_famille_ouvertes(uuid,text)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.rch_limite(uuid)'::regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.rch_limite(uuid)'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'PAIEMENT-CORRECTIF : droits d''execution inattendus';
  END IF;
END;
$postflight$;
