-- PAIEMENT A VERIFIER 1/6 (25/12/2026) : la table, et ce qui se passe quand Stripe rend l'argent.
-- La table garde ce qui est recu, rendu et compte. Tant que 390220 n'est pas installee, elle reste vide et rien ne change.
-- Rendu apres avoir ete compte : la regle de tout paiement rembourse (fac_rendre_commande, puis fac_rouvrir_si_negatif ;
-- DECISION-TARIFS, 02/11, point 1). La part jamais comptee est rendue d'abord et ne debite rien, comme le trop-percu ; seul le
-- depassement sort du solde, une fois, jamais plus que ce qui a ete compte. La banque refuse ce remboursement : cette part
-- revient sur le solde, comme pour tout paiement.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226390205.
-- Must-pass : supabase/tests/scenarios_paiement_a_verifier_retours.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';

CREATE TABLE IF NOT EXISTS public.paiements_a_verifier (
  commande_id uuid PRIMARY KEY REFERENCES public.commandes_recharge(id),
  recu_mineur bigint CHECK (recu_mineur > 0),  -- vide : Stripe ne l'a pas dit
  recu_devise text CHECK (recu_devise ~ '^[A-Z]{3}$'),
  vu_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  rendu_mineur bigint NOT NULL DEFAULT 0 CHECK (rendu_mineur >= 0),
  compte_mineur bigint NOT NULL DEFAULT 0 CHECK (compte_mineur >= 0),
  rouvert_le timestamptz,
  clos_le timestamptz,
  clos_comment text CHECK (clos_comment IN ('rendu', 'compte', 'motif', 'conteste')),  -- conteste : repris par la banque
  clos_par uuid REFERENCES public.profiles(id),
  clos_motif text CHECK (pg_catalog.length(clos_motif) BETWEEN 5 AND 500),
  CHECK ((clos_le IS NULL) = (clos_comment IS NULL)),
  CHECK (clos_comment IS DISTINCT FROM 'motif' OR (clos_motif IS NOT NULL AND clos_par IS NOT NULL))
);
ALTER TABLE public.paiements_a_verifier ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.paiements_a_verifier FROM public, anon, authenticated, service_role;
COMMENT ON TABLE public.paiements_a_verifier IS
  'Un paiement encaisse par Stripe pour une autre somme que celle demandee : recu, rendu, compte, et qui l''a clos. Lu et '
  'ecrit par le serveur seulement.';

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

-- Ce qui reste a rendre ou a compter ; vide : la somme recue est inconnue.
CREATE OR REPLACE FUNCTION private.pav_reste(v public.paiements_a_verifier) RETURNS bigint
LANGUAGE sql IMMUTABLE SET search_path = '' AS $f$
  SELECT v.recu_mineur - v.rendu_mineur - v.compte_mineur;
$f$;
-- Rien a rendre ni a compter de plus : le cas se ferme. Une autre devise, ou une somme inconnue, ne se ferme que par un motif.
CREATE OR REPLACE FUNCTION private.pav_fermer(p_commande uuid, p_comment text, p_par uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $f$
  UPDATE public.paiements_a_verifier v
     SET clos_le = pg_catalog.clock_timestamp(), clos_comment = p_comment, clos_par = p_par, clos_motif = NULL
    FROM public.commandes_recharge c
   WHERE v.commande_id = p_commande AND c.id = v.commande_id AND v.clos_le IS NULL
     AND v.recu_devise = c.devise AND private.pav_reste(v) <= 0;
$f$;


-- 1. Ce qu'un remboursement ou une contestation peut reprendre : les credits de la commande ; pour un paiement a verifier, ceux
-- que la direction a comptes avec sa reference, et ce que la banque a fait revenir depuis (contestation gagnee, refus).
CREATE OR REPLACE FUNCTION private.fac_credits_commande(p_commande uuid)
RETURNS TABLE (commande_id uuid, rang integer, profile_id uuid, entry_id bigint, montant_mineur bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT a.commande_id, a.rang::integer, a.profile_id, a.entry_id, a.montant_mineur
    FROM public.commandes_recharge_allocations a WHERE a.commande_id = p_commande
  UNION ALL
  SELECT p_commande, 1000 + (pg_catalog.row_number() OVER (ORDER BY x.entree))::integer, x.profil, x.entree, x.montant
    FROM (SELECT s.profile_id AS profil, s.entry_id AS entree, s.montant_mineur AS montant
            FROM public.commandes_recharge c JOIN public.paiements_a_verifier v ON v.commande_id = c.id
            JOIN public.paiements_saisis s ON s.saisi_le >= v.vu_le
             AND pg_catalog.substring(pg_catalog.upper(s.reference), 'RWY-[0-9A-F]{8}') = c.reference
           WHERE c.id = p_commande
          UNION ALL
          SELECT w.beneficiaire_id, w.id, w.amount_minor
            FROM public.wallet_entries w JOIN public.paiements_a_verifier v ON v.commande_id = w.reference_id
           WHERE w.reference_id = p_commande AND w.reference_type = 'credit') x;
$f$;
SELECT pg_temp.remplacer('private.fac_rendre_commande(uuid,bigint,text,text,text,uuid)', x.a,
         pg_catalog.replace(x.a, 'public.commandes_recharge_allocations a', 'private.fac_credits_commande(p_commande) a'))
  FROM (VALUES ($a$            FROM public.commandes_recharge_allocations a
           WHERE a.commande_id$a$), ($a$               FROM public.commandes_recharge_allocations a
              WHERE a.commande_id$a$)) x(a);

-- 2. Compte et rendu a la fois : le depassement sort du solde, une fois. Un second passage ne trouve plus rien. Qui a
-- compte, et quand, reste ecrit ; la date de cloture ne bouge pas : ni rappel ni delai n'en repart.
CREATE OR REPLACE FUNCTION private.pav_reprendre(p_commande uuid, p_evenement text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v public.paiements_a_verifier;
  v_sorti bigint;
BEGIN
  SELECT * INTO v FROM public.paiements_a_verifier WHERE commande_id = p_commande FOR UPDATE;
  IF v.compte_mineur = 0 OR coalesce(private.pav_reste(v) >= 0, true) THEN
    RETURN;
  END IF;
  v_sorti := private.fac_rendre_commande(p_commande, -private.pav_reste(v), 'remboursement', NULL, p_evenement, NULL);
  UPDATE public.paiements_a_verifier
     SET compte_mineur = compte_mineur - v_sorti WHERE commande_id = p_commande;
  PERFORM private.fac_rouvrir_si_negatif(x.profile_id, 'remboursement')
     FROM (SELECT DISTINCT rp.profile_id FROM public.remboursements_paiement rp
            WHERE rp.commande_id = p_commande AND rp.origine = 'remboursement' AND rp.evenement_id = p_evenement) x;
END;
$f$;

-- 3. Rendu : la direction rembourse dans Stripe, l'avis de Stripe l'ecrit.
CREATE OR REPLACE FUNCTION private.pav_noter_rendu(p_commande uuid, p_cumul bigint, p_devise text, p_evenement text) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v public.paiements_a_verifier;
  v_cumul bigint := greatest(coalesce(p_cumul, 0), 0);
  v_devise text := pg_catalog.upper(p_devise);
BEGIN
  SELECT * INTO v FROM public.paiements_a_verifier WHERE commande_id = p_commande FOR UPDATE;
  IF v.commande_id IS NULL THEN
    RETURN 'etat_failed';
  ELSIF v_devise IS NULL OR v_devise <> coalesce(v.recu_devise, v_devise) THEN
    RETURN 'devise_differente';
  END IF;
  -- Le cumul de Stripe compte aussi ce que la banque a refuse : on le retire, quel que soit l'ordre d'arrivee. Le lot des
  -- remboursements l'a deja retire (remb.avis_lu).
  IF nullif(pg_catalog.current_setting('remb.avis_lu', true), '') IS NULL THEN
    v_cumul := greatest(v_cumul - (SELECT coalesce(sum(e.montant_mineur), 0) FROM public.remboursements_echecs e
                                    WHERE e.commande_id = p_commande), 0);
  END IF;
  v_cumul := least(v_cumul, coalesce(v.recu_mineur, v_cumul));
  UPDATE public.paiements_a_verifier
     SET rendu_mineur = greatest(rendu_mineur, v_cumul)
   WHERE commande_id = p_commande;
  IF v_cumul <= v.rendu_mineur THEN
    RETURN 'deja_rembourse';
  END IF;
  PERFORM private.fac_notifier_remboursement(c.id, 'remboursement_effectue',
    pg_catalog.jsonb_build_object('montant_mineur', v_cumul - v.rendu_mineur, 'devise', v_devise))
    FROM public.commandes_recharge c WHERE c.id = p_commande AND c.environnement = 'live';
  PERFORM public.log_sensitive_access('paiement_a_verifier_rendu', 'commandes_recharge', p_commande::text,
    pg_catalog.jsonb_build_object('rendu_mineur', v_cumul, 'devise', v_devise));
  PERFORM private.pav_fermer(p_commande, 'rendu', NULL);
  PERFORM private.pav_reprendre(p_commande, p_evenement);  -- apres la cloture : une coupure qui suit n'est pas levee
  RETURN 'rembourse';
END;
$f$;
-- La banque refuse ce remboursement : l'argent est revenu a l'academie, le cas se rouvre.
CREATE OR REPLACE FUNCTION private.pav_refus() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v public.paiements_a_verifier;
BEGIN
  SELECT * INTO v FROM public.paiements_a_verifier WHERE commande_id = NEW.commande_id FOR UPDATE;
  v.rendu_mineur := greatest(v.rendu_mineur - NEW.montant_mineur, 0);
  v.compte_mineur := v.compte_mineur + NEW.montant_repris_mineur;  -- revenu sur le solde
  IF v.clos_le IS NOT NULL AND coalesce(private.pav_reste(v) > 0, true) THEN
    UPDATE public.paiements_a_verifier
       SET rendu_mineur = v.rendu_mineur, compte_mineur = v.compte_mineur, clos_le = NULL, clos_comment = NULL, clos_par = NULL, clos_motif = NULL,
           rouvert_le = pg_catalog.clock_timestamp()
     WHERE commande_id = v.commande_id;
  ELSE
    UPDATE public.paiements_a_verifier
       SET rendu_mineur = v.rendu_mineur, compte_mineur = v.compte_mineur WHERE commande_id = v.commande_id;
  END IF;
  RETURN NULL;
END;
$f$;
CREATE OR REPLACE TRIGGER pav_refus AFTER INSERT ON public.remboursements_echecs
  FOR EACH ROW EXECUTE FUNCTION private.pav_refus();

-- Un remboursement refuse dont une part seulement etait sortie d'un solde : le reste est note aussi, sinon il passerait pour rendu.
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)', x.a, x.b)
  FROM (VALUES ($a$        IF v_repris = 0 THEN$a$,
$b$        IF v_repris = 0 OR (v_c.etat = 'failed' AND v_repris < v_montant) THEN  -- PAV$b$),
($a$v_c.id, v_montant, v_c.devise, p_statut, v_cause,$a$, $b$v_c.id, v_montant - v_repris, v_c.devise, p_statut, v_cause,$b$),
($a$                    pg_catalog.to_char(v_montant / 100.0, 'FM999999990.00'), v_c.devise, v_jour, v_cause),$a$,
$b$                    pg_catalog.to_char((v_montant - v_repris) / 100.0, 'FM999999990.00'), v_c.devise, v_jour, v_cause),$b$)) x(a, b);
REVOKE ALL ON FUNCTION private.pav_reste(public.paiements_a_verifier), private.pav_fermer(uuid, text, uuid),
  private.fac_credits_commande(uuid), private.pav_reprendre(uuid, text), private.pav_noter_rendu(uuid, bigint, text, text),
  private.pav_refus() FROM public, anon, authenticated, service_role;
