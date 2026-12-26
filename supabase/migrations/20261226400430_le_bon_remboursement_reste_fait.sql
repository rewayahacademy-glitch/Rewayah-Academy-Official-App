-- PAIEMENT S2l (26/12/2026) : une demande dont le propre remboursement a reussi n'est jamais remise en « echec » par le refus d'un autre.
-- Quand la reponse de Stripe se perd et qu'un remboursement du tableau de bord couvre la demande, la base la dit « remboursee » sans
-- savoir quel remboursement est le sien.
--   1. Des qu'un avis nomme cette demande, son remboursement lui est rattache : la somme s'ecrit a son eleve, une seule fois.
--   2. Un autre remboursement refuse avant cet avis : la base ne sait pas si le sien est parti. La demande redevient « a verifier »
--      (confirmee, reponse attendue), jamais « echec » : le renvoi relit d'abord Stripe et n'en cree un que si le sien n'y est pas.
--   3. Le sien vraiment refuse : la demande repasse en « echec », sauf si un autre remboursement, toujours fait, la couvre deja.
-- Aucune donnee ecrite a l'installation. Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226400420.
-- Must-pass : supabase/tests/scenarios_s2l_propre_remboursement.sql.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.remb_soldee_refusee()') IS NULL OR pg_catalog.to_regprocedure('private.litige_lu(public.wallet_entries)') IS NULL THEN
    RAISE EXCEPTION 'S2l : installer d''abord 20261226398997 puis 20261226400420';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261226398997.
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

-- Une demande couverte par un autre remboursement, et dont le sien vient d'etre nomme par Stripe. Deja compte (« vu ») : elle reste
-- « remboursee », rien ne s'ecrit une seconde fois. Sinon « envoyee » : l'avis ecrit sa somme, ou le refus la rend sans rien reprendre.
CREATE OR REPLACE FUNCTION private.remb_lier_soldee(p_remboursement text, p_demande uuid, p_paiement text, p_montant bigint,
  p_environnement text) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_profil uuid;
  v_commande uuid;
BEGIN
  SELECT d.profile_id, d.commande_id INTO v_profil, v_commande
    FROM public.remboursements_demandes d JOIN public.commandes_recharge c ON c.id = d.commande_id
   WHERE d.id = p_demande AND d.etat = 'remboursee' AND d.stripe_remboursement IS NULL AND d.montant_mineur = p_montant
     AND c.paiement_prestataire = p_paiement AND c.environnement = p_environnement
     AND NOT EXISTS (SELECT 1 FROM public.remboursements_echecs x WHERE x.remboursement_stripe = p_remboursement)
     -- Une autre demande du meme eleve est en cours : on attend qu'elle finisse.
     AND NOT EXISTS (SELECT 1 FROM public.remboursements_demandes o WHERE o.commande_id = d.commande_id AND o.profile_id = d.profile_id
                       AND o.id <> d.id AND o.etat IN ('confirmee', 'envoyee'))
     FOR UPDATE OF d;
  IF v_profil IS NULL THEN
    RETURN NULL;
  END IF;
  INSERT INTO public.paiement_webhooks (prestataire, environnement, evenement_id, type, commande_id, issue)
  VALUES ('stripe', p_environnement, 'couverte:' || p_demande::text, 'refund.couverte', v_commande, 'vu') ON CONFLICT DO NOTHING;
  UPDATE public.remboursements_demandes d
     SET stripe_remboursement = p_remboursement, maj_le = pg_catalog.clock_timestamp(),
         etat = CASE WHEN EXISTS (SELECT 1 FROM public.paiement_webhooks w WHERE w.prestataire = 'stripe'
                                     AND w.environnement = p_environnement AND w.evenement_id = 'vu:' || p_remboursement)
                     THEN d.etat ELSE 'envoyee' END
   WHERE d.id = p_demande;
  RETURN v_profil;
END;
$f$;
SELECT pg_temp.remplacer('public.remboursement_reconnaitre_stripe(text,uuid,text,bigint,text)',
$a$  RETURNING d.profile_id INTO v_profil;
  RETURN v_profil;$a$,
$b$  RETURNING d.profile_id INTO v_profil;
  RETURN coalesce(v_profil, private.remb_lier_soldee(p_remboursement, p_demande, p_paiement, p_montant, p_environnement));$b$);

-- Le sien refuse, un autre la couvre toujours : elle reste rendue, sans lien, et suivra le sort de cet autre.
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$         WHERE id = d.id AND etat IN ('confirmee', 'envoyee', 'remboursee');$a$,
$b$         WHERE id = d.id AND etat IN ('confirmee', 'envoyee', 'remboursee')
           AND NOT private.remb_couverte(d.id, p_environnement);
        IF NOT FOUND THEN
          UPDATE public.remboursements_demandes
             SET etat = 'remboursee', stripe_remboursement = NULL, incertain_le = NULL, maj_le = pg_catalog.clock_timestamp()
           WHERE id = d.id AND etat IN ('envoyee', 'remboursee') AND private.remb_couverte(d.id, p_environnement);
        END IF;$b$);
CREATE OR REPLACE FUNCTION private.remb_couverte(p_demande uuid, p_environnement text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT EXISTS (SELECT 1 FROM public.paiement_webhooks w WHERE w.prestataire = 'stripe' AND w.environnement = p_environnement
                    AND w.evenement_id = 'couverte:' || p_demande::text)
     AND EXISTS (SELECT 1 FROM public.demandes_remboursement d
                  WHERE d.remboursement_id = p_demande AND d.etat = 'acceptee' AND private.remb_rendu_de(d) >= d.montant_mineur);
$f$;

-- Un envoi commence sans reponse notee (l'application s'est arretee) est aussi un envoi dont on ne sait rien.
SELECT pg_temp.remplacer('private.remb_solder(uuid)', $a$SET etat = 'remboursee', erreur = NULL,$a$,
  $b$SET etat = 'remboursee', erreur = NULL,
         incertain_le = coalesce(r.incertain_le, CASE WHEN r.etat = 'confirmee' THEN r.envoi_le END),$b$);
SELECT pg_temp.remplacer('private.remb_soldee_refusee()',
$a$     SET etat = 'echec', erreur = 'stripe:' || NEW.cause, maj_le = pg_catalog.clock_timestamp()$a$,
$b$     SET etat = CASE WHEN r.incertain_le IS NULL THEN 'echec' ELSE 'confirmee' END,
         erreur = 'stripe:' || NEW.cause, maj_le = pg_catalog.clock_timestamp()$b$);
SELECT pg_temp.remplacer('private.remb_soldee_refusee()',
$a$AND private.remb_rendu_de(d) < d.montant_mineur;$a$,
$b$AND private.remb_rendu_de(d) < d.montant_mineur
     AND (r.incertain_le IS NULL OR NOT EXISTS (SELECT 1 FROM public.remboursements_demandes o WHERE o.commande_id = r.commande_id
            AND o.profile_id = r.profile_id AND o.id <> r.id AND o.etat IN ('confirmee', 'envoyee')));$b$);

REVOKE ALL ON FUNCTION private.remb_lier_soldee(text, uuid, text, bigint, text), private.remb_couverte(uuid, text)
  FROM public, anon, authenticated, service_role;
