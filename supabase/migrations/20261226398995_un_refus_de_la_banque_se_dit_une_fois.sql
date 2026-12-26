-- PAIEMENT S2i (26/12/2026) : la banque refuse un remboursement. La demande refusee le reste, et la famille l'apprend une fois.
--   1. Un paiement « a verifier » rendu, refuse par la banque, puis rendu de nouveau : l'ancienne demande redevenait « remboursee ».
--      La famille lisait deux remboursements pour un seul, et la part offerte (l'eleve garde sa classe) comptait deux fois. Le refus
--      s'ecrit maintenant sur la demande. Si Stripe rend plus tard cette somme sans nouvelle demande, le refus s'efface.
--   2. Quand un remboursement que la famille connait est refuse, elle recoit un avis, avec la phrase de sa page. Un avis de Stripe
--      rejoue n'en renvoie pas.
-- Aucune somme nouvelle, aucun envoi, aucune donnee de personne ecrite a l'installation ; un paiement ordinaire garde ses calculs.
-- Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226398990.
-- Must-pass : supabase/tests/scenarios_s2i_refus_banque.sql et supabase/tests/concurrence_refus_banque.sh.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.remb_verifiee_refusee()') IS NULL
     OR pg_catalog.to_regprocedure('private.remb_dernier_soir(uuid)') IS NULL THEN
    RAISE EXCEPTION 'S2i : installer d''abord 20261226390300 a 20261226398990';
  END IF;
END
$preflight$;

ALTER TABLE public.demandes_remboursement ADD COLUMN IF NOT EXISTS refus_banque_le timestamptz;
COMMENT ON COLUMN public.demandes_remboursement.refus_banque_le IS
  'Paiement a verifier : la banque a refuse le remboursement que cette demande avait note. Vide : rendu.';

-- Un refus deja recu avant ce fichier ne porte pas sa date : rien ne s'installe, la direction regarde.
DO $deja$
BEGIN
  IF EXISTS (SELECT 1 FROM public.demandes_remboursement d WHERE d.etat = 'acceptee' AND d.refund_entry_id IS NOT NULL
              AND d.refus_banque_le IS NULL AND NOT private.remb_est_rendu(d)) THEN
    RAISE EXCEPTION 'S2i : un remboursement deja refuse par la banque attend, rien n''est installe';
  END IF;
END
$deja$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261226390465.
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

-- 1. Une demande notee est rendue, sauf si la banque a refuse la sienne.
SELECT pg_temp.remplacer('private.remb_est_rendu(public.demandes_remboursement)',
$a$coalesce(private.remb_rendu_stripe(private.remb_commande_verifiee(d.entry_id), d.profile_id)
      - d.rendu_avant_mineur >= d.montant_mineur OR private.remb_commande_verifiee(d.entry_id) IS NULL, true)$a$,
$b$d.refus_banque_le IS NULL$b$);
SELECT pg_temp.remplacer('private.remb_dates(public.demandes_remboursement)',
$a$(SELECT max(x.cree_le)  -- S2d
        FROM public.remboursements_echecs x WHERE x.commande_id = private.remb_commande_verifiee(d.entry_id) AND x.profile_id = d.profile_id)$a$,
$b$d.refus_banque_le$b$);

-- Le refus va a la demande de la meme somme, la plus recente ; a defaut, aux plus recentes, tant que les demandes disent plus que
-- ce que Stripe a rendu. Un remboursement fait chez Stripe sans rien noter n'en touche donc aucune.
CREATE OR REPLACE FUNCTION private.remb_verifiee_refusee() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d record;
  v_dit bigint;
  v_rendu bigint;
  v_exacte boolean := true;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.paiements_a_verifier v WHERE v.commande_id = NEW.commande_id) THEN
    RETURN NULL;
  END IF;
  v_rendu := private.remb_rendu_stripe(NEW.commande_id, NEW.profile_id);
  FOR d IN SELECT x.id, x.montant_mineur, sum(x.montant_mineur) OVER () AS total FROM public.demandes_remboursement x
            WHERE x.profile_id = NEW.profile_id AND x.etat = 'acceptee' AND x.refund_entry_id IS NOT NULL AND x.refus_banque_le IS NULL
              AND private.remb_commande_verifiee(x.entry_id) = NEW.commande_id
            ORDER BY x.montant_mineur = NEW.montant_repris_mineur DESC, x.decide_le DESC, x.id LOOP
    v_dit := coalesce(v_dit, d.total);
    EXIT WHEN NOT (v_exacte AND d.montant_mineur = NEW.montant_repris_mineur) AND v_dit <= v_rendu;
    UPDATE public.demandes_remboursement SET refus_banque_le = pg_catalog.clock_timestamp() WHERE id = d.id;
    v_dit := v_dit - d.montant_mineur;
    v_exacte := false;
  END LOOP;
  PERFORM private.remb_gestes(NEW.profile_id);
  RETURN NULL;
END;
$f$;

-- Stripe rend enfin une somme refusee, sans nouvelle demande : la demande de cette somme est rendue.
CREATE OR REPLACE FUNCTION private.remb_verifiee_rendue() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  d record;
  v_reste bigint := NEW.montant_mineur;
BEGIN
  FOR d IN SELECT x.id, x.montant_mineur FROM public.demandes_remboursement x
            WHERE x.profile_id = NEW.profile_id AND x.refus_banque_le IS NOT NULL
              AND private.remb_commande_verifiee(x.entry_id) = NEW.commande_id
            ORDER BY x.montant_mineur = NEW.montant_mineur DESC, x.decide_le DESC, x.id LOOP
    CONTINUE WHEN d.montant_mineur > v_reste;
    UPDATE public.demandes_remboursement SET refus_banque_le = NULL WHERE id = d.id;
    v_reste := v_reste - d.montant_mineur;
  END LOOP;
  RETURN NULL;
END;
$f$;
CREATE OR REPLACE TRIGGER s2i_verifiee_rendue AFTER INSERT ON public.remboursements_paiement
  FOR EACH ROW WHEN (NEW.origine = 'remboursement' AND NEW.evenement_id NOT LIKE 'demande:%') EXECUTE FUNCTION private.remb_verifiee_rendue();

-- 2. L'avis du refus, a la personne qui paie et a ceux qui avaient lu « rembourse » ; jamais a un enfant. Rien si la famille n'en savait rien : un
-- remboursement fait chez Stripe et refuse avant d'etre annonce. Un avis qui ne s'ecrit pas n'arrete pas l'argent.
CREATE OR REPLACE FUNCTION private.remb_prevenir_refus(p_commande uuid, p_remboursement text, p_montant bigint) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_source text;
BEGIN
  SELECT 'refus:' || min(x.id)::text INTO v_source FROM public.remboursements_echecs x
   WHERE x.commande_id = p_commande AND x.remboursement_stripe = p_remboursement
  HAVING bool_or(x.demande_id IS NOT NULL OR x.montant_repris_mineur > 0);
  IF v_source IS NULL THEN
    RETURN;
  END IF;
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  SELECT pr.id, c.household_id, 'remboursement_demande',
         pg_catalog.jsonb_build_object('portee', 'foyer', 'etat', 'echec', 'source_id', v_source,
           'devise', c.devise, 'montant_mineur', p_montant),
         CASE WHEN pr.role::text = 'student' THEN '/eleve/finances/mouvements' ELSE '/tuteur/compte/paiements' END
    FROM public.commandes_recharge c
    JOIN public.profiles pr ON pr.deleted_at IS NULL AND pr.id IN (
         SELECT c.titulaire
         UNION SELECT n.destinataire FROM public.notifications n JOIN public.remboursements_echecs x ON x.commande_id = c.id
                WHERE n.evenement = 'remboursement_effectue' AND n.params ->> 'commande_id' = c.id::text AND n.params ->> 'portee' = 'foyer'
                  AND x.remboursement_stripe = p_remboursement AND x.montant_repris_mineur > 0
         UNION SELECT q.demande_par FROM public.demandes_remboursement q JOIN public.remboursements_echecs x ON x.demande_id = q.remboursement_id
                WHERE x.remboursement_stripe = p_remboursement AND q.origine = 'famille')
   WHERE c.id = p_commande
     AND (pr.role::text = 'guardian' OR EXISTS (SELECT 1 FROM public.student_profiles s
                                                 WHERE s.profile_id = pr.id AND s.student_type = 'autonomous'))
     AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pr.id AND n.evenement = 'remboursement_demande'
                        AND n.params ->> 'source_id' = v_source);
EXCEPTION WHEN OTHERS THEN
  PERFORM private.push1_journaliser('remboursement_refus', p_commande::text, SQLSTATE);
END;
$f$;
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$      v_issue := CASE WHEN v_repris > 0 THEN 'echec_repris' ELSE 'echec_note' END;$a$,
$b$      PERFORM private.remb_prevenir_refus(v_c.id, p_remboursement, v_montant);  -- S2i
      v_issue := CASE WHEN v_repris > 0 THEN 'echec_repris' ELSE 'echec_note' END;$b$);

REVOKE ALL ON FUNCTION private.remb_verifiee_refusee(), private.remb_verifiee_rendue(), private.remb_prevenir_refus(uuid, text, bigint)
  FROM public, anon, authenticated, service_role;
