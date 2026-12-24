-- PAIEMENT S1a (24/12/2026) : « un mois paye n'est plus payable ».
-- Regles du directeur : « il ne peut payer qu'un seul mois. On ne peut pas accumuler » (18/12/2026) ; la somme annoncee
-- est la somme due et la somme debitee (24/12/2026).
--
--   1. La memoire. Tout mois date et paye s'ecrit dans engagements_prepaiement, prix special et bourse compris, une
--      seule fois (contrainte). Un mois rendu en entier porte annule_le : il redevient payable. Si la banque refuse ce
--      remboursement, ou si une contestation est gagnee, il redevient paye.
--   2. Le verrou. Un foyer n'a qu'un paiement ouvert (index unique), et la commande est relue au moment ou le
--      formulaire de carte s'ouvre. recharge_payer nomme a la fonction Edge les autres paiements du foyer a fermer.
--   3. Les offres. Pas d'accumulation au-dela de paiement.mois_max ; un solde qui couvre deja le mois : rien a payer.
--   4. Le remboursement propose. L'argent encore au solde qui ne paie aucun mois se propose en entier ; la direction
--      decide toujours.
--   5. La facture. Un mois paye garde son prix quand un prix special change ou s'arrete, avec sa ligne.
--
-- Fonctions retouchees par ancre exacte, sur leur derniere definition : une ancre absente ou en double arrete tout.
-- rch_options n'est jamais recopiee en entier (20261226370800 la retouche aussi).
-- Aucune donnee de personne ecrite, aucune facture recalculee. Mots d'effacement : aucun.
-- Rejouable : oui. A installer apres 20261226370800 en entier, et APRES la fonction Edge recharge-payer de ce lot.
-- Must-pass : supabase/tests/scenarios_s1a_mois_paye.sql.

-- ---------------------------------------------------------------------------
-- 0. Controle d'arret
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_n integer;
BEGIN
  -- 20261226370800 reecrit rch_options en entier : installee ensuite, elle effacerait ce lot sans le dire.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = pg_catalog.to_regprocedure('private.rch_options(uuid)')
                    AND pg_catalog.strpos(p.prosrc, 'd.format = ''individuel''') > 0) THEN
    RAISE EXCEPTION 'S1a : installer d''abord 20261226370800 en entier (le choix du cours individuel) ; rien n''est installe';
  END IF;
  SELECT count(*) INTO v_n FROM (
    SELECT c.household_id FROM public.commandes_recharge c
     WHERE c.etat = 'awaiting_confirmation' GROUP BY c.household_id HAVING count(*) > 1) x;
  IF v_n > 0 THEN
    RAISE EXCEPTION 'S1a : % foyer(s) ont deux paiements ouverts en meme temps ; attendre 35 minutes que le menage les close, puis recommencer', v_n;
  END IF;
  SELECT count(*) INTO v_n
    FROM public.engagements_prepaiement a
    JOIN public.engagements_prepaiement b ON b.profile_id = a.profile_id AND b.id > a.id
     AND a.mois_debut < (b.mois_debut + pg_catalog.make_interval(months => b.nb_mois))::date
     AND b.mois_debut < (a.mois_debut + pg_catalog.make_interval(months => a.nb_mois))::date
   WHERE pg_catalog.to_jsonb(a) ->> 'annule_le' IS NULL AND pg_catalog.to_jsonb(b) ->> 'annule_le' IS NULL;
  IF v_n > 0 THEN
    RAISE EXCEPTION 'S1a : % mois note(s) paye(s) deux fois pour le meme eleve ; la direction rend d''abord le double, puis recommencer', v_n;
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
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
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

-- ---------------------------------------------------------------------------
-- 1. La memoire : un mois d'un eleve n'est paye qu'une fois
-- ---------------------------------------------------------------------------
ALTER TABLE public.engagements_prepaiement ADD COLUMN IF NOT EXISTS annule_le timestamptz;
COMMENT ON COLUMN public.engagements_prepaiement.annule_le IS
  'S1a (24/12/2026) : le paiement de ces mois a ete rendu en entier ; ils ne comptent plus comme payes.';
DO $contrainte$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
                  WHERE conrelid = 'public.engagements_prepaiement'::regclass
                    AND conname = 'engagements_prepaiement_un_mois_une_fois') THEN
    ALTER TABLE public.engagements_prepaiement ADD CONSTRAINT engagements_prepaiement_un_mois_une_fois
      EXCLUDE USING gist (profile_id WITH =,
        pg_catalog.daterange(mois_debut, (mois_debut + pg_catalog.make_interval(months => nb_mois))::date) WITH &&)
      WHERE (annule_le IS NULL);
  END IF;
END
$contrainte$;

-- Un paiement rendu en entier annule ses mois ; un remboursement refuse par la banque ou une contestation gagnee les
-- retablit, sauf si un autre paiement les a pris entre-temps (l'argent reste alors au solde de l'eleve).
CREATE OR REPLACE FUNCTION private.rch_accorder_mois_rendus(p_commande uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT e.id, e.profile_id, e.mois_debut, e.nb_mois, e.annule_le, a.montant_mineur
           - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                        WHERE w.refund_of_entry_id = a.entry_id AND w.reference_type = 'refund'), 0)
           + coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                        WHERE x.commande_id = a.commande_id AND x.profile_id = a.profile_id), 0)
           + coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                         JOIN public.litiges_paiement l ON l.id = rp.litige_id AND l.statut = 'gagne'
                        WHERE rp.commande_id = a.commande_id AND rp.profile_id = a.profile_id), 0) AS garde
      FROM public.engagements_prepaiement e
      JOIN public.commandes_recharge_allocations a ON a.commande_id = e.commande_id AND a.profile_id = e.profile_id
     WHERE e.commande_id = p_commande
  LOOP
    IF r.annule_le IS NULL AND r.garde <= 0 THEN
      UPDATE public.engagements_prepaiement SET annule_le = pg_catalog.clock_timestamp() WHERE id = r.id;
    ELSIF r.annule_le IS NOT NULL AND r.garde > 0 THEN
      BEGIN
        UPDATE public.engagements_prepaiement SET annule_le = NULL WHERE id = r.id;
      EXCEPTION WHEN exclusion_violation THEN
        NULL;
      END;
    END IF;
  END LOOP;
END;
$f$;
REVOKE ALL ON FUNCTION private.rch_accorder_mois_rendus(uuid) FROM public, anon, authenticated, service_role;

SELECT pg_temp.remplacer('private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)',
$a$  END LOOP;
  RETURN v_rendu;$a$,
$b$  END LOOP;
  -- S1a (FN-115, 01/11/2026) : un mois rendu en entier n'est plus paye, il redevient payable.
  PERFORM private.rch_accorder_mois_rendus(p_commande);
  RETURN v_rendu;$b$);
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$      v_issue := CASE WHEN v_repris > 0 THEN 'echec_repris' ELSE 'echec_note' END;$a$,
$b$      -- S1a : l'argent est revenu a l'academie, le mois est de nouveau paye.
      PERFORM private.rch_accorder_mois_rendus(v_c.id);
      v_issue := CASE WHEN v_repris > 0 THEN 'echec_repris' ELSE 'echec_note' END;$b$);
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$      PERFORM private.dette_famille_resolder_litige(v_c.id, v_l.id);$a$,
$b$      -- S1a : contestation gagnee, le mois est de nouveau paye.
      PERFORM private.rch_accorder_mois_rendus(v_c.id);
      PERFORM private.dette_famille_resolder_litige(v_c.id, v_l.id);$b$);

-- Le credit : tout mois date et paye s'ecrit, quel que soit son prix. Un mois deja
-- note ne se note pas deux fois (section 4).
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
$a$        IF a.formule IN ('avance', 'trimestriel', 'annuel') AND a.nb_mois IS NOT NULL$a$,
$b$        -- S1a : prix special et bourse compris.
        IF a.nb_mois IS NOT NULL$b$);
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
$a$                  a.prix_mensuel_mineur);$a$,
$b$                  a.prix_mensuel_mineur)
          ON CONFLICT DO NOTHING;$b$);
-- La formule porte son vrai nom (« Un mois paye d'avance »).
SELECT pg_temp.remplacer('private.rch_prix_avance(uuid,date,integer)',
$a$    v_formule := 'libre';$a$,
$b$    v_formule := CASE WHEN p_nb >= 12 THEN 'annuel' WHEN p_nb >= 3 THEN 'trimestriel' ELSE 'avance' END;$b$);

-- ---------------------------------------------------------------------------
-- 2. Le verrou : un foyer, un paiement ouvert, relu a l'ouverture
-- ---------------------------------------------------------------------------
ALTER TABLE public.commandes_recharge ADD COLUMN IF NOT EXISTS session_ouverte_le timestamptz;
COMMENT ON COLUMN public.commandes_recharge.session_ouverte_le IS
  'S1a (24/12/2026) : quand le formulaire de carte en cours a ete ouvert (une reprise en ouvre un neuf, 30 minutes).';
CREATE UNIQUE INDEX IF NOT EXISTS commandes_recharge_un_paiement_ouvert
  ON public.commandes_recharge (household_id) WHERE etat = 'awaiting_confirmation';

-- Une commande est encore payable quand chacune de ses parts est encore une offre du serveur, au meme montant.
CREATE OR REPLACE FUNCTION private.rch_commande_payable(p_commande uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT NOT EXISTS (SELECT 1 FROM public.commandes_recharge_allocations a
                      WHERE a.commande_id = p_commande
                        AND NOT private.rch_ligne_valide(a.profile_id, a.montant_mineur, a.nb_mois, a.dette_mineur, a.mois_debut))
     AND NOT EXISTS (SELECT 1 FROM public.commandes_recharge c
                       JOIN public.dettes_famille d ON d.id = ANY (c.dettes_famille_ids)
                      WHERE c.id = p_commande AND d.reglee_le IS NOT NULL);
$f$;
REVOKE ALL ON FUNCTION private.rch_commande_payable(uuid) FROM public, anon, authenticated, service_role;

-- La relecture vient APRES l'UPDATE qui prend l'index : elle lit l'etat le plus recent du foyer.
SELECT pg_temp.remplacer('public.recharge_attacher_session(uuid,uuid,text,text,text)',
$a$         etat = 'awaiting_confirmation'
   WHERE$a$,
$b$         etat = 'awaiting_confirmation', session_ouverte_le = pg_catalog.clock_timestamp()
   WHERE$b$);
SELECT pg_temp.remplacer('public.recharge_attacher_session(uuid,uuid,text,text,text)',
$a$    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;$a$,
$b$    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;
  -- S1a : relue avant que le formulaire de carte sorte.
  IF NOT private.rch_commande_payable(p_commande) THEN
    RAISE EXCEPTION 'le montant a changé, vérifiez à nouveau' USING ERRCODE = '22023';
  END IF;$b$);
SELECT pg_temp.remplacer('public.recharge_remplacer_session(uuid,uuid,text,text,text,text)',
$a$     SET session_prestataire = p_session, url_paiement = p_url, environnement = p_environnement
   WHERE id = p_commande AND titulaire = p_titulaire
     AND etat = 'awaiting_confirmation' AND session_prestataire = p_ancienne;$a$,
$b$     SET session_prestataire = p_session, url_paiement = p_url, environnement = p_environnement,
         -- S1a : l'avis « expiree » de l'ancienne session peut arriver avant ce remplacement.
         etat = 'awaiting_confirmation', motif = NULL, session_ouverte_le = pg_catalog.clock_timestamp()
   WHERE id = p_commande AND titulaire = p_titulaire
     AND etat IN ('awaiting_confirmation', 'stale') AND session_prestataire = p_ancienne;$b$);
SELECT pg_temp.remplacer('public.recharge_remplacer_session(uuid,uuid,text,text,text,text)',
$a$    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;$a$,
$b$    RAISE EXCEPTION 'commande introuvable ou deja partie' USING ERRCODE = 'P0002';
  END IF;
  -- S1a : relue avant que le formulaire de carte sorte.
  IF NOT private.rch_commande_payable(p_commande) THEN
    RAISE EXCEPTION 'le montant a changé, vérifiez à nouveau' USING ERRCODE = '22023';
  END IF;$b$);

-- recharge_payer nomme les autres paiements du foyer dont Stripe n'a pas confirme la fermeture ; la fonction Edge les
-- ferme avant d'en ouvrir un.
SELECT pg_temp.remplacer('public.recharge_payer(uuid,uuid)',
$a$    'urlPaiement', CASE WHEN v_c.etat = 'awaiting_confirmation' THEN v_c.url_paiement END,$a$,
$b$    'urlPaiement', CASE WHEN v_c.etat = 'awaiting_confirmation' THEN v_c.url_paiement END,
    'ouvertes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                             'commandeId', o.id, 'session', o.session_prestataire) ORDER BY o.cree_le DESC)
                   FROM public.commandes_recharge o
                  WHERE o.household_id = v_c.household_id AND o.id <> v_c.id AND o.session_prestataire IS NOT NULL
                    AND (o.etat = 'awaiting_confirmation'
                         OR (o.etat = 'stale' AND NOT EXISTS (
                               SELECT 1 FROM public.paiement_webhooks w
                                WHERE w.commande_id = o.id AND w.type = 'checkout.session.expired'
                                  AND w.recu_le >= coalesce(o.session_ouverte_le, o.cree_le))))), '[]'::jsonb),$b$);

-- Le menage compte depuis l'ouverture du formulaire, plus depuis la creation de la commande.
SELECT pg_temp.remplacer('private.recharge_clore_abandonnees()',
$a$     AND c.cree_le < CASE WHEN$a$,
$b$     AND coalesce(c.session_ouverte_le, c.cree_le) < CASE WHEN$b$);

-- ---------------------------------------------------------------------------
-- 3. Les offres : ni accumulation, ni mois deja couvert par le solde
-- ---------------------------------------------------------------------------
-- Les mois a venir deja payes ou deja factures, hors ceux que la dette compte deja.
CREATE OR REPLACE FUNCTION private.rch_mois_avance_pris(p_debut date, p_dette jsonb) RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest((pg_catalog.date_part('year', pg_catalog.age(p_debut, private.fac_mois_courant())) * 12
                 + pg_catalog.date_part('month', pg_catalog.age(p_debut, private.fac_mois_courant())) - 1)::integer
         - CASE WHEN (p_dette ->> 'totalMineur')::bigint > 0
                THEN (SELECT count(*)::integer FROM pg_catalog.jsonb_array_elements(p_dette -> 'mois') x
                       WHERE (x ->> 'mois')::date > private.fac_mois_courant()) ELSE 0 END, 0);
$f$;
REVOKE ALL ON FUNCTION private.rch_mois_avance_pris(date, jsonb) FROM public, anon, authenticated, service_role;

-- Le solde d'un eleve qui n'est promis ni a un mois du, ni a un mois a venir deja paye.
CREATE OR REPLACE FUNCTION private.rch_solde_libre(p_profil uuid) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest(private.fac_solde_profil(p_profil)
    - coalesce((SELECT sum((x -> 'montant' ->> 'mineur')::bigint)
                  FROM pg_catalog.jsonb_array_elements(private.rch_dette(p_profil) -> 'mois') x), 0)
    - coalesce((SELECT sum(private.fac_part_engagement(e, m::date))
                  FROM public.engagements_prepaiement e
                 CROSS JOIN LATERAL pg_catalog.generate_series(e.mois_debut::timestamp,
                   e.mois_debut + pg_catalog.make_interval(months => e.nb_mois - 1), interval '1 month') m
                 WHERE e.profile_id = p_profil AND e.annule_le IS NULL AND m::date > private.fac_mois_courant()
                   AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                                    WHERE f.profile_id = p_profil AND f.mois = m::date AND f.statut <> 'annulee')), 0),
    0)::bigint;
$f$;
REVOKE ALL ON FUNCTION private.rch_solde_libre(uuid) FROM public, anon, authenticated, service_role;

SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$      FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;$a$,
$b$      FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil AND e.annule_le IS NULL;$b$);
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));$a$,
$b$    v_debut := greatest((v_m0 + interval '1 month')::date, coalesce(v_fin_eng, v_m0), coalesce(v_fin_fac, v_m0));
    -- S1a (directeur, 18/12/2026 : « On ne peut pas accumuler ») : le reglage borne le total paye d'avance.
    v_avance_max := v_avance_max - private.rch_mois_avance_pris(v_debut, v_dette);
    -- S1a : le solde couvre deja ce mois, il n'y a rien a payer.
    IF v_avance_max <= 0 OR private.rch_solde_libre(p_profil)
         >= (private.rch_prix_avance(p_profil, v_debut, 1) ->> 'totalMineur')::bigint THEN
      RETURN;
    END IF;$b$);
SELECT pg_temp.remplacer('private.rch_options(uuid)',
$a$    v_a := private.rch_prix_avance(p_profil, v_m0, 1);
    IF v_a IS NOT NULL THEN$a$,
$b$    v_a := private.rch_prix_avance(p_profil, v_m0, 1);
    -- S1a : deja paye (l'argent attend au solde), le premier mois n'est pas propose une seconde fois.
    IF v_a IS NOT NULL AND private.rch_solde_libre(p_profil) < (v_a ->> 'totalMineur')::bigint THEN$b$);
-- La phrase de limite compte comme les offres.
SELECT pg_temp.remplacer('private.rch_limite(uuid)',
$a$    FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil;$a$,
$b$    FROM public.engagements_prepaiement e WHERE e.profile_id = p_profil AND e.annule_le IS NULL;$b$);
SELECT pg_temp.remplacer('private.rch_limite(uuid)',
$a$                               THEN pg_catalog.jsonb_array_length(v_dette -> 'mois') ELSE 0 END, 0);$a$,
$b$                               THEN pg_catalog.jsonb_array_length(v_dette -> 'mois') ELSE 0 END
                        - private.rch_mois_avance_pris(v_debut, v_dette), 0);$b$);

-- ---------------------------------------------------------------------------
-- 4. Le remboursement propose : l'argent qui ne paie aucun mois se rend en entier (la direction confirme toujours)
-- ---------------------------------------------------------------------------
-- Seulement si l'argent est encore au solde : un paiement qui a servi a un mois suit les regles ordinaires.
SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$  IF EXISTS (SELECT 1 FROM public.garanties_demande g$a$,
$b$  -- S1a : un paiement date qui ne porte aucun mois, et dont l'argent est encore au solde, se rend en entier.
  IF (v_a.mois_debut IS NOT NULL AND v_reste > 0
      AND NOT EXISTS (SELECT 1 FROM public.engagements_prepaiement e
                       WHERE e.commande_id = p_commande AND e.profile_id = p_profil)
      AND private.rch_solde_libre(p_profil)
          - coalesce((SELECT sum(d.montant_mineur) FROM public.remboursements_demandes d
                       WHERE d.profile_id = p_profil AND d.commande_id <> p_commande
                         AND d.etat IN ('confirmee', 'envoyee')), 0) >= v_reste)
     OR EXISTS (SELECT 1 FROM public.garanties_demande g$b$);

-- ---------------------------------------------------------------------------
-- 5. La facture : un mois paye garde son prix (contrat, article 16)
-- ---------------------------------------------------------------------------
SELECT pg_temp.remplacer('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)',
$a$              ELSE pg_catalog.jsonb_build_object('remise', v_bourse.nature) END);
  ELSE$a$,
$b$              ELSE pg_catalog.jsonb_build_object('remise', v_bourse.nature) END);
    -- S1a : deja paye, ce mois ne coute jamais plus que ce qui a ete paye pour lui ; la ligne dit l'ecart.
    SELECT e.* INTO v_eng FROM public.engagements_prepaiement e
     WHERE e.profile_id = p_profil AND e.devise = p.devise AND e.annule_le IS NULL
       AND p_mois >= e.mois_debut
       AND p_mois < (e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date
     ORDER BY e.cree_le LIMIT 1;
    IF v_eng.id IS NOT NULL THEN
      v_part := least(private.fac_part_engagement(v_eng, p_mois), v_base);
      IF v_part <> v_base THEN
        v_lignes := v_lignes || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
          'nature', 'remise_prepaiement', 'montant', private.bf1_montant(v_part - v_base, p.devise), 'rang', NULL));
      END IF;
      v_base := v_part;
    END IF;
  ELSE$b$);
SELECT pg_temp.remplacer('private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)',
$a$     WHERE e.profile_id = p_profil AND e.devise = p.devise
       AND p_mois >= e.mois_debut$a$,
$b$     WHERE e.profile_id = p_profil AND e.devise = p.devise AND e.annule_le IS NULL
       AND p_mois >= e.mois_debut -- S1a$b$);

-- ---------------------------------------------------------------------------
-- 6. Controle de fin
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.rch_accorder_mois_rendus(uuid)', 'private.rch_commande_payable(uuid)',
                             'private.rch_mois_avance_pris(date,jsonb)', 'private.rch_solde_libre(uuid)',
                             'private.rch_options(uuid)', 'private.rch_limite(uuid)',
                             'private.rch_prix_avance(uuid,date,integer)',
                             'private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'S1a : % executable par un client', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY['private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)',
                             'public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
                             'public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
                             'public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
                             'public.recharge_attacher_session(uuid,uuid,text,text,text)',
                             'public.recharge_remplacer_session(uuid,uuid,text,text,text,text)',
                             'private.fn115c_montant_propose(uuid,uuid)', 'private.rch_options(uuid)',
                             'private.fac_mensualite(uuid,date,public.politiques_commerciales,integer,boolean)'] LOOP
    IF pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f::regprocedure), 'S1a') = 0 THEN
      RAISE EXCEPTION 'S1a : % non retouchee', v_f;
    END IF;
  END LOOP;
END
$postflight$;
