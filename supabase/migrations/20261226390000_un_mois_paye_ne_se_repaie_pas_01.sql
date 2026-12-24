DO $m$ DECLARE t text := $charge$-- PAIEMENT S1a (24/12/2026) : « un mois paye n'est plus payable ».
-- Regles du directeur : « il ne peut payer qu'un seul mois. On ne peut pas accumuler » (18/12/2026) ; la somme annoncee
-- est la somme due et la somme debitee (24/12/2026).
--
--   1. La memoire. Tout mois date et paye s'ecrit dans engagements_prepaiement, prix special et bourse compris, une
--      seule fois (contrainte). L'argent rendu sort d'abord des mois d'avance, le plus lointain le premier : un mois rendu
--      en entier redevient payable, les autres restent payes. Si la banque refuse ce remboursement, ou si une
--      contestation est gagnee, il redevient paye.
--   2. Le verrou. Un foyer n'a qu'un paiement ouvert (index unique), et la commande est relue au moment ou le
--      formulaire de carte s'ouvre. recharge_payer nomme a la fonction Edge les autres paiements du foyer a fermer.
--      Un paiement differe refuse par la banque libere le foyer, meme si le menage est deja passe.
--   3. Les offres. Pas d'accumulation au-dela de paiement.mois_max ; un solde qui couvre deja le mois : rien a payer.
--   4. Le remboursement propose. L'argent encore au solde qui ne paie aucun mois se propose en entier ; la direction
--      decide toujours.
--   5. La facture. Un mois paye garde son prix quand un prix special change ou s'arrete, avec sa ligne.
--
-- Fonctions retouchees par ancre exacte, sur leur derniere definition : une ancre absente ou en double arrete tout.
-- rch_options n'est jamais recopiee en entier (20261226370800 la retouche aussi).
-- DONNEES ECRITES : engagements_prepaiement seulement. Les mois payes d'avance deja rendus a la famille avant ce lot
-- recoivent annule_le (la date de leur remboursement) ; un paiement de plusieurs mois rendu en partie garde les mois
-- encore payes. Au plus une ligne par paiement d'avance deja rembourse ; le nombre se lit avant (requete dans la PR).
-- Aucune ligne effacee, aucun solde, aucune facture, aucun paiement touche.
-- Rejouable : oui. A installer apres 20261226370800 en entier, et APRES la fonction Edge recharge-payer de ce lot.
-- Must-pass : supabase/tests/scenarios_s1a_mois_paye.sql.

-- ---------------------------------------------------------------------------
-- 0. Controle d'arret
-- ---------------------------------------------------------------------------
-- Une table occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance le meme morceau.
SET LOCAL lock_timeout = '5s';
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
  'S1a (24/12/2026) : ces mois ont ete rendus a la famille (date du remboursement) ; ils ne comptent plus comme payes.';
-- Les mois d'avance qu'un paiement paie encore. L'argent rendu (net de ce que la banque a renvoye et des contestations
-- gagnees) sort d'abord de l'avance, le mois le plus lointain le premier ; le mois du ne redevient a payer que par sa
-- facture (fac_rouvrir_si_negatif). Un mois rendu en partie reste paye : sa facture demandera la difference. Un mois
-- revenu mais repris entre-temps par un autre paiement ne se note pas deux fois : l'argent reste au solde de l'eleve.
CREATE OR REPLACE FUNCTION private.rch_accorder_mois_rendus(p_commande uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  v_n integer;
BEGIN
  FOR r IN
    SELECT e.id, e.annule_le, e.nb_mois AS note, coalesce(a.nb_mois, e.nb_mois)::integer AS nb,
           a.montant_mineur - a.dette_mineur AS total,
           a.montant_mineur - a.dette_mineur
           - coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                        WHERE w.refund_of_entry_id = a.entry_id AND w.reference_type = 'refund'), 0)
           + coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                        WHERE x.commande_id = a.commande_id AND x.profile_id = a.profile_id), 0)
           + coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                         JOIN public.litiges_paiement l ON l.id = rp.litige_id AND l.statut = 'gagne'
                        WHERE rp.commande_id = a.commande_id AND rp.profile_id = a.profile_id), 0) AS garde,
           (SELECT max(rp.cree_le) FROM public.remboursements_paiement rp
             WHERE rp.commande_id = a.commande_id AND rp.profile_id = a.profile_id) AS rendu_le
      FROM public.engagements_prepaiement e
      JOIN public.commandes_recharge_allocations a ON a.commande_id = e.commande_id AND a.profile_id = e.profile_id
     WHERE e.commande_id = p_commande AND a.montant_mineur > a.dette_mineur
  LOOP
    v_n := CASE WHEN r.garde <= 0 THEN 0
                ELSE least(r.nb, pg_catalog.ceil(r.garde::numeric / greatest(r.total / r.nb, 1)))::integer END;
    IF v_n = 0 AND r.annule_le IS NULL THEN
      UPDATE public.engagements_prepaiement
         SET annule_le = coalesce(r.rendu_le, pg_catalog.clock_timestamp()) WHERE id = r.id;
    ELSIF v_n > 0 AND (r.annule_le IS NOT NULL OR v_n <> r.note) THEN
      BEGIN
        UPDATE public.engagements_prepaiement
           SET annule_le = NULL, nb_mois = v_n,
               total_mineur = CASE WHEN v_n = r.nb THEN r.total ELSE (r.total / r.nb) * v_n END,
               formule = CASE WHEN v_n >= 12 THEN 'annuel' WHEN v_n >= 3 THEN 'trimestriel' ELSE 'avance' END
         WHERE id = r.id;
      EXCEPTION WHEN exclusion_violation THEN
        NULL;
      END;
    END IF;
  END LOOP;
END;
$f$;
REVOKE ALL ON FUNCTION private.rch_accorder_mois_rendus(uuid) FROM public, anon, authenticated, service_role;

-- Les remboursements d'avant ce lot, puis le controle : un mois encore paye deux fois arrete tout.
DO $avant$
DECLARE
  v_n integer;
BEGIN
  PERFORM private.rch_accorder_mois_rendus(x.id)
     FROM (SELECT DISTINCT rp.commande_id AS id FROM public.remboursements_paiement rp) x;
  SELECT count(*) INTO v_n
    FROM public.engagements_prepaiement a
    JOIN public.engagements_prepaiement b ON b.profile_id = a.profile_id AND b.id > a.id
     AND a.mois_debut < (b.mois_debut + pg_catalog.make_interval(months => b.nb_mois))::date
     AND b.mois_debut < (a.mois_debut + pg_catalog.make_interval(months => a.nb_mois))::date
   WHERE a.annule_le IS NULL AND b.annule_le IS NULL;
  IF v_n > 0 THEN
    RAISE EXCEPTION 'S1a : % mois paye(s) deux fois pour le meme eleve et pas encore rendu(s) ; la direction rend le double en entier, puis recommencer', v_n;
  END IF;
END
$avant$;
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

SELECT pg_temp.remplacer('private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)',
$a$  END LOOP;
  RETURN v_rendu;$a$,
$b$  END LOOP;
  -- S1a (FN-115, 01/11/2026) : un mois rendu n'est plus paye, il redevient payable.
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
-- Le remboursement propose part de la somme payee, meme quand des mois ont deja ete rendus.
SELECT pg_temp.remplacer('private.fn115c_montant_propose(uuid,uuid)',
$a$      v_montant := GREATEST(v_e.total_mineur - v_mois$a$,
$b$      v_montant := GREATEST(v_a.montant_mineur - v_a.dette_mineur - v_mois$b$);
-- La formule porte son vrai nom (« Un mois paye d'avance »).
SELECT pg_temp.remplacer('private.rch_prix_avance(uuid,date,integer)',
$a$    v_formule := 'libre';$a$,
$b$    v_formule := CASE WHEN p_nb >= 12 THEN 'annuel' WHEN p_nb >= 3 THEN 'trimestriel' ELSE 'avance' END;$b$);

$charge$; BEGIN IF pg_catalog.md5(t) <> '26e8c71a84b61c5d5e0640b3443c4793' THEN RAISE EXCEPTION 'morceau 1 : texte abime, rien n''est installe'; END IF;
IF pg_catalog.to_regprocedure('private.rch_accorder_mois_rendus(uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'morceau 1 : deja installe, rien n''est refait'; END IF;
EXECUTE t; END $m$;
