DO $m$ DECLARE t text := $charge$-- PAIEMENT S1a (24/12/2026) : « un mois paye n'est plus payable ».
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

$charge$; BEGIN IF pg_catalog.md5(t) <> '6c7cc63eb271cace3d8241d468e82192' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.rch_commande_payable(uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 1 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
