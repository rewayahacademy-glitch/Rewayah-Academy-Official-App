-- PAIEMENT A VERIFIER 1/4 (25/12/2026) : ce que Stripe a encaisse, et comment la direction en sort.
-- Stripe a encaisse une autre somme (ou une autre devise) que celle demandee : rien n'est credite. La somme recue etait
-- perdue et rien ne fermait ce cas. La table garde ce qui est recu, rendu et compte. Le cas se ferme quand
-- rendu + compte >= recu, ou quand la direction le clot avec un motif. Aucun argent ne sort ni ne s'ajoute tout seul.
-- Aucune donnee de personne ecrite, sauf une ligne par commande deja dans ce cas. Mots d'effacement : aucun.
-- Rejouable : oui. A installer apres 20261226390205, avant 390225 (blocage), 390230 (avis) et 390235 (suites).
-- Must-pass : supabase/tests/scenarios_paiement_a_verifier.sql.

-- Une ressource occupee plus de 5 secondes : tout s'arrete, rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';

CREATE TABLE IF NOT EXISTS public.paiements_a_verifier (
  commande_id uuid PRIMARY KEY REFERENCES public.commandes_recharge(id),
  recu_mineur bigint CHECK (recu_mineur > 0),  -- vide : Stripe ne l'a pas dit
  recu_devise text CHECK (recu_devise ~ '^[A-Z]{3}$'),
  vu_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  rendu_mineur bigint NOT NULL DEFAULT 0 CHECK (rendu_mineur >= 0),
  compte_mineur bigint NOT NULL DEFAULT 0 CHECK (compte_mineur >= 0),
  exces_regle_mineur bigint NOT NULL DEFAULT 0 CHECK (exces_regle_mineur >= 0),
  rouvert_le timestamptz,
  clos_le timestamptz,
  clos_comment text CHECK (clos_comment IN ('rendu', 'compte', 'motif')),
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

-- 1. La somme recue est gardee, que la commande ait ete ouverte ou deja refusee une fois.
SELECT pg_temp.remplacer('public.recharge_evenement_stripe(text,text,text,uuid,text,text,text,bigint,text)',
$a$             paiement_prestataire = p_paiement WHERE id = v_c.id;
      v_issue := 'montant_incoherent';$a$,
$b$             paiement_prestataire = p_paiement WHERE id = v_c.id;
      INSERT INTO public.paiements_a_verifier (commande_id, recu_mineur, recu_devise)  -- PAV
      VALUES (v_c.id, CASE WHEN p_montant > 0 THEN p_montant END,
              pg_catalog.substring(pg_catalog.upper(p_devise), '^[A-Z]{3}$')) ON CONFLICT DO NOTHING;
      v_issue := 'montant_incoherent';$b$);
INSERT INTO public.paiements_a_verifier (commande_id, vu_le)
SELECT c.id, c.cree_le FROM public.commandes_recharge c WHERE c.etat = 'failed' AND c.motif = 'montant_incoherent'
ON CONFLICT DO NOTHING;

-- Ce qui reste a rendre ou a compter ; negatif : en double ; vide : la somme recue est inconnue. Une part en double deja
-- reglee par la direction ne compte plus.
CREATE OR REPLACE FUNCTION private.pav_reste(v public.paiements_a_verifier) RETURNS bigint
LANGUAGE sql IMMUTABLE SET search_path = '' AS $f$
  SELECT v.recu_mineur - v.rendu_mineur - v.compte_mineur + v.exces_regle_mineur;
$f$;

-- 2. Les gestes. Partout, la commande est reservee avant sa ligne : deux gestes au meme instant passent l'un apres l'autre.
-- Rien a rendre ni a compter de plus : le cas se ferme. Une autre devise, ou une somme inconnue, ne se ferme que par un motif.
CREATE OR REPLACE FUNCTION private.pav_fermer(p_commande uuid, p_comment text, p_par uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $f$
  UPDATE public.paiements_a_verifier v
     SET clos_le = pg_catalog.clock_timestamp(), clos_comment = p_comment, clos_par = p_par, clos_motif = NULL
    FROM public.commandes_recharge c
   WHERE v.commande_id = p_commande AND c.id = v.commande_id AND v.clos_le IS NULL
     AND v.recu_devise = c.devise AND private.pav_reste(v) <= 0;
$f$;

-- Rendu : la direction rembourse dans Stripe, l'avis de Stripe l'ecrit. Rien n'avait ete credite : aucun solde ne bouge.
CREATE OR REPLACE FUNCTION private.pav_noter_rendu(p_commande uuid, p_cumul bigint, p_devise text) RETURNS text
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
  PERFORM private.fac_notifier_remboursement(p_commande, 'remboursement_effectue',
    pg_catalog.jsonb_build_object('montant_mineur', v_cumul - v.rendu_mineur, 'devise', v_devise));
  PERFORM public.log_sensitive_access('paiement_a_verifier_rendu', 'commandes_recharge', p_commande::text,
    pg_catalog.jsonb_build_object('rendu_mineur', v_cumul, 'devise', v_devise));
  PERFORM private.pav_fermer(p_commande, 'rendu', NULL);
  RETURN 'rembourse';
END;
$f$;
SELECT pg_temp.remplacer('public.remboursement_evenement_stripe(text,text,text,text,bigint,text,text,text,bigint,uuid)',
$a$  ELSIF v_c.etat <> 'completed' THEN$a$,
$b$  ELSIF v_c.etat = 'failed' AND p_type = 'charge.refunded' THEN  -- PAV
    v_issue := private.pav_noter_rendu(v_c.id, p_montant, p_devise);
  ELSIF v_c.etat <> 'completed' THEN$b$);

-- La banque refuse ce remboursement : l'argent est revenu a l'academie, le cas se rouvre.
CREATE OR REPLACE FUNCTION private.pav_refus() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v public.paiements_a_verifier;
BEGIN
  SELECT * INTO v FROM public.paiements_a_verifier WHERE commande_id = NEW.commande_id FOR UPDATE;
  v.rendu_mineur := greatest(v.rendu_mineur - NEW.montant_mineur, 0);
  IF v.clos_le IS NOT NULL AND coalesce(private.pav_reste(v) > 0, true) THEN
    UPDATE public.paiements_a_verifier
       SET rendu_mineur = v.rendu_mineur, clos_le = NULL, clos_comment = NULL, clos_par = NULL, clos_motif = NULL,
           rouvert_le = pg_catalog.clock_timestamp()
     WHERE commande_id = v.commande_id;
  ELSE
    UPDATE public.paiements_a_verifier SET rendu_mineur = v.rendu_mineur WHERE commande_id = v.commande_id;
  END IF;
  RETURN NULL;
END;
$f$;
CREATE OR REPLACE TRIGGER pav_refus AFTER INSERT ON public.remboursements_echecs
  FOR EACH ROW EXECUTE FUNCTION private.pav_refus();

-- Compte : « Paiement recu », avec la reference du paiement (RWY-...). Jamais plus que ce qui reste.
CREATE OR REPLACE FUNCTION private.pav_compter(p_reference text, p_profil uuid, p_montant bigint, p_devise text, p_par uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  c public.commandes_recharge;
  v public.paiements_a_verifier;
BEGIN
  SELECT x.* INTO c FROM public.commandes_recharge x
   WHERE x.reference = pg_catalog.substring(pg_catalog.upper(p_reference), 'RWY-[0-9A-F]{8}') FOR UPDATE;
  SELECT * INTO v FROM public.paiements_a_verifier WHERE commande_id = c.id FOR UPDATE;
  IF v.commande_id IS NULL THEN
    RETURN;  -- une saisie ordinaire
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_profil AND p.household_id = c.household_id) THEN
    RAISE EXCEPTION 'cette reference est celle d''une autre famille' USING ERRCODE = '22023';
  ELSIF v.clos_le IS NOT NULL THEN
    RAISE EXCEPTION 'ce paiement est deja verifie' USING ERRCODE = '22023';
  ELSIF v.recu_devise IS DISTINCT FROM p_devise THEN
    RAISE EXCEPTION 'paiement recu dans une autre devise' USING ERRCODE = '22023';
  ELSIF p_montant > private.pav_reste(v) THEN
    RAISE EXCEPTION 'plus que ce qui reste de ce paiement' USING ERRCODE = '22023';
  END IF;
  UPDATE public.paiements_a_verifier SET compte_mineur = compte_mineur + p_montant WHERE commande_id = c.id;
  PERFORM private.pav_fermer(c.id, 'compte', p_par);
END;
$f$;
SELECT pg_temp.remplacer('private.fac_crediter_paiement(uuid,uuid,bigint,text,text,uuid,uuid)',
$a$
  INSERT INTO public.wallet_entries$a$,
$b$  PERFORM private.pav_compter(p_reference, p_profil, p_montant_mineur, p_devise, coalesce(p_valide_par, p_saisi_par));  -- PAV

  INSERT INTO public.wallet_entries$b$);

-- Compte sur un solde, puis rendu quand meme : la part en double, a reprendre par la direction.
CREATE OR REPLACE FUNCTION private.pav_exces(v public.paiements_a_verifier) RETURNS bigint
LANGUAGE sql IMMUTABLE SET search_path = '' AS $f$
  SELECT CASE WHEN v.compte_mineur > 0 THEN greatest(-private.pav_reste(v), 0) ELSE 0 END;
$f$;
-- Rendu en entier, alors qu'une saisie de la meme somme, sans la reference de ce paiement, a ete faite pour la famille
-- depuis : peut-etre le meme argent. La direction regarde et clot avec un motif.
CREATE OR REPLACE FUNCTION private.pav_double_possible(v public.paiements_a_verifier) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce(max(s.montant_mineur), 0) FROM public.paiements_saisis s
    JOIN public.profiles p ON p.id = s.profile_id JOIN public.commandes_recharge c ON c.household_id = p.household_id
   WHERE c.id = v.commande_id AND v.clos_comment = 'rendu' AND s.saisi_le >= v.vu_le AND s.devise = v.recu_devise
     AND s.montant_mineur = v.recu_mineur AND coalesce(s.reference, '') !~* 'RWY-[0-9A-F]{8}';
$f$;

-- Clos avec un motif : la direction seule. Sert aussi a dire regle un paiement a la fois compte et rendu.
CREATE OR REPLACE FUNCTION public.paiement_a_verifier_clore(p_commande uuid, p_motif text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v public.paiements_a_verifier;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_exces bigint;
BEGIN
  IF NOT private.fac_direction() THEN
    RAISE EXCEPTION 'reserve a la direction' USING ERRCODE = '42501';
  ELSIF pg_catalog.length(v_motif) NOT BETWEEN 5 AND 500 THEN
    RAISE EXCEPTION 'motif obligatoire' USING ERRCODE = '22023';
  END IF;
  PERFORM 1 FROM public.commandes_recharge WHERE id = p_commande FOR UPDATE;
  SELECT * INTO v FROM public.paiements_a_verifier WHERE commande_id = p_commande FOR UPDATE;
  IF v.commande_id IS NULL THEN
    RAISE EXCEPTION 'paiement introuvable' USING ERRCODE = 'P0002';
  END IF;
  v_exces := private.pav_exces(v);
  IF v.clos_le IS NOT NULL AND v_exces = 0 AND private.pav_double_possible(v) = 0 THEN
    RETURN pg_catalog.jsonb_build_object('nouveau', false, 'clos_le', v.clos_le);
  END IF;
  UPDATE public.paiements_a_verifier
     SET clos_le = pg_catalog.clock_timestamp(), clos_comment = 'motif', clos_par = auth.uid(), clos_motif = v_motif,
         exces_regle_mineur = exces_regle_mineur + v_exces
   WHERE commande_id = p_commande RETURNING * INTO v;
  PERFORM public.log_sensitive_access('paiement_a_verifier_clos', 'commandes_recharge', p_commande::text,
    pg_catalog.jsonb_build_object('motif', v_motif, 'recu_mineur', v.recu_mineur, 'devise', v.recu_devise,
      'rendu_mineur', v.rendu_mineur, 'compte_mineur', v.compte_mineur));
  RETURN pg_catalog.jsonb_build_object('nouveau', true, 'clos_le', v.clos_le);
END;
$f$;
-- L'avis de remboursement dit la devise rendue, qui peut etre une autre que celle de la commande.
SELECT pg_temp.remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)',
$a$'devise', v_c.devise, 'portee', 'foyer'),$a$, $b$'devise', coalesce(p_params ->> 'devise', v_c.devise), 'portee', 'foyer'),$b$);
SELECT pg_temp.remplacer('private.fac_notifier_remboursement(uuid,text,jsonb)',
$a$'devise', v_c.devise,
$a$, $b$'devise', coalesce(p_params ->> 'devise', v_c.devise),
$b$);
REVOKE ALL ON FUNCTION private.pav_fermer(uuid, text, uuid), private.pav_noter_rendu(uuid, bigint, text), private.pav_refus(),
  private.pav_compter(text, uuid, bigint, text, uuid), private.pav_exces(public.paiements_a_verifier),
  private.pav_reste(public.paiements_a_verifier), private.pav_double_possible(public.paiements_a_verifier),
  public.paiement_a_verifier_clore(uuid, text) FROM public, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.paiement_a_verifier_clore(uuid, text) TO authenticated;
