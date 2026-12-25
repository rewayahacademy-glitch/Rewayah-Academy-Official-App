-- PAIEMENT S2d (25/12/2026) : une somme « a verifier », comptee par la direction, se rend une seule fois.
-- L'argent est chez Stripe : la direction le rend la-bas et le note dans l'application. La note et l'avis de Stripe disent le
-- meme remboursement ; sans ce fichier, chacun le sortait du compte de l'eleve.
--   1. Note, puis l'avis : la note a deja sorti la somme, l'avis ne ressort que ce qui la depasse.
--   2. L'avis, puis la note : refusee (RB013) pendant dix minutes, et ensuite pour la meme somme.
--   3. Ce que la banque renvoie (refus, contestation gagnee) se rend de nouveau, une fois, comme pour une carte ; la demande
--      dit le refus et la part offerte est reprise.
-- Aucune somme nouvelle, aucun remboursement automatique ; un paiement ordinaire, carte ou virement, ne change pas.
-- Aucune donnee de personne ecrite. Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226390460.
-- Must-pass : supabase/tests/scenarios_s2d_somme_verifiee.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.pav_reprendre(uuid,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.vt_remboursement_revenu()') IS NULL THEN
    RAISE EXCEPTION 'S2d : installer d''abord 20261226390215 a 390237, puis 20261226390300 a 390460';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261203000000.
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

-- Le paiement a verifier que cette saisie compte : la meme reconnaissance que private.fac_credits_commande. Vide pour tout autre.
CREATE OR REPLACE FUNCTION private.remb_commande_verifiee(p_entry bigint) RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT c.id FROM public.paiements_saisis s
    JOIN public.commandes_recharge c ON c.reference = pg_catalog.substring(pg_catalog.upper(s.reference), 'RWY-[0-9A-F]{8}')
    JOIN public.paiements_a_verifier v ON v.commande_id = c.id AND s.saisi_le >= v.vu_le
   WHERE s.entry_id = p_entry;
$f$;

-- 1. Ce que la banque a fait revenir (une ecriture de credit au nom de la commande) appartient aux saisies qui l'avaient
-- compte, dans l'ordre, jamais plus que ce qui en etait sorti.
CREATE OR REPLACE FUNCTION private.remb_verifiee_revenu(p_entry bigint) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  WITH ici AS (
    SELECT private.remb_commande_verifiee(p_entry) AS c, s.profile_id AS p FROM public.paiements_saisis s WHERE s.entry_id = p_entry
  ), sorties AS (
    SELECT a.entry_id, a.rang, a.rang > 1000 AND NOT EXISTS (SELECT 1 FROM public.paiements_saisis s WHERE s.entry_id = a.entry_id) AS retour,
           a.montant_mineur, coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                                        WHERE w.refund_of_entry_id = a.entry_id AND w.reference_type = 'refund'), 0) AS sorti
      FROM ici CROSS JOIN LATERAL private.fac_credits_commande(ici.c) a WHERE a.profile_id = ici.p AND a.entry_id IS NOT NULL
  )
  SELECT coalesce((SELECT least(x.sorti, greatest(
             coalesce((SELECT sum(r.montant_mineur - r.sorti) FROM sorties r WHERE r.retour), 0)
             - coalesce((SELECT sum(o.sorti) FROM sorties o WHERE NOT o.retour AND o.entry_id < p_entry), 0), 0))
                     FROM sorties x WHERE x.entry_id = p_entry AND NOT x.retour), 0)::bigint;
$f$;
SELECT pg_temp.remplacer('private.fac_rendu_revenu(bigint)',
$a$                     FROM public.commandes_recharge_allocations a WHERE a.entry_id = p_entry LIMIT 1), 0)::bigint;$a$,
$b$                     FROM public.commandes_recharge_allocations a WHERE a.entry_id = p_entry LIMIT 1),
                  private.remb_verifiee_revenu(p_entry), 0)::bigint;  -- S2d$b$);
-- L'ecriture du retour ne se rend pas elle-meme : son argent se rend sur la saisie.
CREATE OR REPLACE FUNCTION private.fac_rendu_net(p_entry bigint) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce((SELECT r.amount_minor FROM public.wallet_entries r JOIN public.paiements_a_verifier v ON v.commande_id = r.reference_id
                    WHERE r.id = p_entry AND r.reference_type = 'credit'),
           greatest(coalesce((SELECT sum(w.amount_minor) FROM public.wallet_entries w
                               WHERE w.refund_of_entry_id = p_entry AND w.reference_type = 'refund'), 0)
                    - private.fac_rendu_revenu(p_entry), 0))::bigint;
$f$;

-- 2. La note de la direction : la somme n'est plus comptee, et l'ecriture se lit comme tout remboursement de ce paiement.
CREATE OR REPLACE FUNCTION private.remb_noter_verifiee(p_demande uuid, p_ecriture bigint) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d public.demandes_remboursement;
  v_c uuid;
BEGIN
  SELECT * INTO d FROM public.demandes_remboursement WHERE id = p_demande;
  v_c := private.remb_commande_verifiee(d.entry_id);
  IF v_c IS NULL THEN
    RETURN;  -- un virement, des especes : rien d'autre a tenir a jour
  END IF;
  UPDATE public.demandes_remboursement SET rendu_avant_mineur = private.remb_rendu_stripe(v_c, d.profile_id) WHERE id = d.id;
  INSERT INTO public.remboursements_paiement (commande_id, origine, litige_id, profile_id, montant_mineur, entry_id, evenement_id)
  VALUES (v_c, 'remboursement', NULL, d.profile_id, d.montant_mineur, p_ecriture, 'demande:' || d.id::text);
  UPDATE public.paiements_a_verifier SET compte_mineur = greatest(compte_mineur - d.montant_mineur, 0) WHERE commande_id = v_c;
END;
$f$;
SELECT pg_temp.remplacer('private.remb_accepter(uuid,bigint,boolean,text,text,uuid)',
$a$    UPDATE public.demandes_remboursement SET refund_entry_id = v_entry WHERE id = d.id;$a$,
$b$    PERFORM private.remb_noter_verifiee(d.id, v_entry);  -- S2d
    UPDATE public.demandes_remboursement SET refund_entry_id = v_entry WHERE id = d.id;$b$);

-- Stripe a deja rendu et ecrit cette somme, ou vient de rendre une part de ce paiement : la noter la sortirait deux fois. Une
-- part que la banque a renvoyee ne compte pas.
CREATE OR REPLACE FUNCTION private.remb_deja_chez_stripe(p_entry bigint, p_montant bigint) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (
    SELECT 1 FROM public.paiements_saisis s CROSS JOIN LATERAL private.remb_commande_verifiee(s.entry_id) c(id)
      JOIN public.remboursements_paiement rp ON rp.commande_id = c.id AND rp.profile_id = s.profile_id
       AND rp.origine = 'remboursement' AND rp.evenement_id NOT LIKE 'demande:%'
       AND (rp.montant_mineur = p_montant OR rp.cree_le > pg_catalog.clock_timestamp() - interval '10 minutes')
     WHERE s.entry_id = p_entry
       AND private.remb_rendu_stripe(c.id, s.profile_id) - coalesce((SELECT sum(d.montant_mineur) FROM public.demandes_remboursement d
             WHERE d.profile_id = s.profile_id AND private.remb_commande_verifiee(d.entry_id) = c.id AND private.remb_est_rendu(d)), 0)
           >= rp.montant_mineur);
$f$;
SELECT pg_temp.remplacer('private.remb_accepter(uuid,bigint,boolean,text,text,uuid)',
$a$  v_a_saisir := d.detail ->> 'regle' = 'a_saisir';$a$,
$b$  v_a_saisir := d.detail ->> 'regle' = 'a_saisir';
  IF v_montant BETWEEN 1 AND v_reste AND private.remb_deja_chez_stripe(d.entry_id, v_montant) THEN  -- S2d
    RAISE EXCEPTION 'deja_rendu_a_l_instant' USING ERRCODE = 'RB013';
  END IF;$b$);

-- La note et l'avis passent l'un apres l'autre : la commande est reservee avant le compte de l'eleve, comme pour une carte.
SELECT pg_temp.remplacer('private.remb_verrouiller(uuid,bigint,uuid)',
$a$ WHERE id = p_commande FOR UPDATE;$a$,
$b$ WHERE id = coalesce(p_commande, private.remb_commande_verifiee(p_entry)) FOR UPDATE;$b$);

-- 3. La banque a refuse ce remboursement : il n'est plus rendu, la demande le dit et la part offerte est reprise.
SELECT pg_temp.remplacer('private.remb_est_rendu(public.demandes_remboursement)',
$a$(d.refund_entry_id IS NOT NULL OR coalesce(($a$,
$b$((d.refund_entry_id IS NOT NULL AND coalesce(private.remb_rendu_stripe(private.remb_commande_verifiee(d.entry_id), d.profile_id)
      - d.rendu_avant_mineur >= d.montant_mineur OR private.remb_commande_verifiee(d.entry_id) IS NULL, true)) OR coalesce(($b$);
SELECT pg_temp.remplacer('private.remb_etape(public.demandes_remboursement)',
$a$WHEN d.refund_entry_id IS NOT NULL THEN 'remboursee'$a$,
$b$WHEN d.refund_entry_id IS NOT NULL THEN CASE WHEN private.remb_est_rendu(d) THEN 'remboursee' ELSE 'echec' END$b$);
SELECT pg_temp.remplacer('private.remb_dates(public.demandes_remboursement)',
$a$CASE WHEN d.refund_entry_id IS NOT NULL THEN (SELECT$a$, $b$CASE WHEN d.refund_entry_id IS NOT NULL AND private.remb_est_rendu(d) THEN (SELECT$b$);
SELECT pg_temp.remplacer('private.remb_dates(public.demandes_remboursement)',
$a$    'echecLe', CASE $a$,
$b$    'echecLe', CASE WHEN d.refund_entry_id IS NOT NULL AND NOT private.remb_est_rendu(d) THEN (SELECT max(x.cree_le)  -- S2d
        FROM public.remboursements_echecs x WHERE x.commande_id = private.remb_commande_verifiee(d.entry_id) AND x.profile_id = d.profile_id) $b$);
CREATE OR REPLACE FUNCTION private.remb_verifiee_refusee() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  IF EXISTS (SELECT 1 FROM public.paiements_a_verifier v WHERE v.commande_id = NEW.commande_id) THEN
    PERFORM private.remb_gestes(NEW.profile_id);
  END IF;
  RETURN NULL;
END;
$f$;
CREATE OR REPLACE TRIGGER s2d_verifiee_refusee AFTER INSERT ON public.remboursements_echecs
  FOR EACH ROW WHEN (NEW.montant_repris_mineur > 0) EXECUTE FUNCTION private.remb_verifiee_refusee();

-- Pendant une contestation, la famille lit pourquoi rien ne se rend.
SELECT pg_temp.remplacer('private.remb_cas(bigint,text,timestamp with time zone)',
$a$private.remb_conteste(p.commande_id, p.profile_id)$a$,
$b$private.remb_conteste(coalesce(p.commande_id, private.remb_commande_verifiee(p_entry)), p.profile_id)$b$);

REVOKE ALL ON FUNCTION private.remb_commande_verifiee(bigint), private.remb_verifiee_revenu(bigint),
  private.remb_noter_verifiee(uuid, bigint), private.remb_deja_chez_stripe(bigint, bigint), private.remb_verifiee_refusee()
  FROM public, anon, authenticated, service_role;
