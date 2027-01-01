-- PAIEMENT S2j (26/12/2026) : un remboursement refuse par la banque laisse le meme etat, quel que soit le chemin et l'ordre des avis.
--   1. Une demande que le tableau de bord Stripe avait soldee : si la banque refuse cette somme, la demande redevient « echec » et la
--      part offerte est reprise. Un remboursement fait chez Stripe sans rapport avec une demande n'en touche aucune.
--   2. Un depart (DECISION-TARIFS, 02/11/2026 : « Un mois rembourse n'est plus paye ») : le mois reste annule, une avance reste fermee,
--      et la somme attend au compte jusqu'au nouvel envoi, meme si le refus arrive avant l'avis du remboursement.
--   3. Un remboursement que Stripe a fait et que l'application n'a pas pu ecrire en entier : la direction est prevenue.
--   4. Un remboursement decide et un remboursement du tableau de bord, le meme jour : chaque somme va a son enfant.
-- Aucune donnee de personne ecrite a l'installation. Mots d'effacement : aucun. Rejouable : oui. A installer apres 20261226398995.
-- Must-pass : supabase/tests/scenarios_s2j_refus_apres_solde.sql, supabase/tests/concurrence_refus_soldee.sh.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a WHERE a.attrelid = pg_catalog.to_regclass('public.demandes_remboursement')
                    AND a.attname = 'refus_banque_le' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'S2j : installer d''abord 20261226398995';
  END IF;
END
$preflight$;

-- Outil de la migration (ne vit que le temps de la session), le meme que 20261226398995.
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

-- 1. Ce que Stripe a rendu pour CETTE demande : depuis son envoi, jusqu'a celui de la demande suivante du meme paiement.
CREATE OR REPLACE FUNCTION private.remb_rendu_de(d public.demandes_remboursement) RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT greatest(coalesce(
      (SELECT n.rendu_avant_mineur FROM public.demandes_remboursement n
         JOIN public.remboursements_demandes rn ON rn.id = n.remboursement_id
         JOIN public.remboursements_demandes r ON r.id = d.remboursement_id
        WHERE n.commande_id = d.commande_id AND n.profile_id = d.profile_id AND n.etat = 'acceptee' AND rn.demande_le > r.demande_le
        ORDER BY rn.demande_le LIMIT 1),
      private.remb_rendu_stripe(d.commande_id, d.profile_id)) - d.rendu_avant_mineur, 0);
$f$;
SELECT pg_temp.remplacer('private.remb_est_rendu(public.demandes_remboursement)',
  'private.remb_rendu_stripe(d.commande_id, d.profile_id) - d.rendu_avant_mineur >=', 'private.remb_rendu_de(d) >=');

-- Le refus d'un remboursement sans demande liee. L'avis « rembourse » a note quand ce remboursement a ete vu pour la premiere fois ;
-- a defaut, c'est la part ecrite de la meme somme, puis la plus recente.
CREATE OR REPLACE FUNCTION private.remb_soldee_refusee() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  v_vu timestamptz;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || NEW.profile_id::text, 0));
  SELECT w.recu_le INTO v_vu FROM public.paiement_webhooks w
   WHERE w.prestataire = 'stripe' AND w.environnement = NEW.environnement AND w.evenement_id = 'vu:' || NEW.remboursement_stripe;
  IF v_vu IS NULL THEN
    SELECT rp.cree_le INTO v_vu FROM public.remboursements_paiement rp
     WHERE rp.commande_id = NEW.commande_id AND rp.profile_id = NEW.profile_id AND rp.origine = 'remboursement' AND rp.demande_id IS NULL
     ORDER BY rp.montant_mineur = NEW.montant_repris_mineur DESC, rp.id DESC LIMIT 1;
  END IF;
  -- Rendu avant ces demandes, revenu depuis : il ne compte plus dans leur point de depart.
  UPDATE public.demandes_remboursement d SET rendu_avant_mineur = greatest(d.rendu_avant_mineur - NEW.montant_repris_mineur, 0)
    FROM public.remboursements_demandes r
   WHERE r.id = d.remboursement_id AND d.commande_id = NEW.commande_id AND d.profile_id = NEW.profile_id AND r.demande_le > v_vu;
  UPDATE public.remboursements_demandes r
     SET etat = 'echec', erreur = 'stripe:' || NEW.cause, maj_le = pg_catalog.clock_timestamp()
    FROM public.demandes_remboursement d
   WHERE d.remboursement_id = r.id AND d.commande_id = NEW.commande_id AND d.profile_id = NEW.profile_id AND d.etat = 'acceptee'
     AND r.etat = 'remboursee' AND r.stripe_remboursement IS NULL AND private.remb_rendu_de(d) < d.montant_mineur;
  PERFORM private.remb_gestes(NEW.profile_id);
  RETURN NULL;
END;
$f$;
CREATE OR REPLACE TRIGGER s2j_soldee_refusee AFTER INSERT ON public.remboursements_echecs
  FOR EACH ROW WHEN (NEW.montant_repris_mineur > 0 AND NEW.demande_id IS NULL) EXECUTE FUNCTION private.remb_soldee_refusee();

-- 2. Un depart dont le refus arrive avant l'avis du remboursement : le remboursement s'ecrit d'abord (le mois se ferme), puis le refus
-- suit son chemin habituel (la somme revient au compte). Rien si une contestation a deja pris cet argent.
CREATE OR REPLACE FUNCTION private.remb_refus_avant_avis(p_commande uuid, p_remboursement text, p_montant bigint, p_evenement text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
BEGIN
  FOR r IN WITH q AS (
      -- Celle de ce remboursement ; ou, refusees a l'envoi puis rendues depuis Stripe, celle de la meme somme, ou toutes ensemble. Jamais
      -- un remboursement deja vu.
      SELECT x.id, x.profile_id, x.montant_mineur, x.stripe_remboursement IS NOT NULL AS lie, x.demande_le,
             d.sorti_le IS NOT NULL AND d.cloture_le IS NULL AS part, sum(x.montant_mineur) OVER () AS total
        FROM public.remboursements_demandes x JOIN public.demandes_remboursement d ON d.remboursement_id = x.id AND d.etat = 'acceptee'
       WHERE x.commande_id = p_commande
         AND CASE WHEN EXISTS (SELECT 1 FROM public.remboursements_demandes o WHERE o.stripe_remboursement = p_remboursement)
                  THEN x.stripe_remboursement = p_remboursement AND x.etat = 'envoyee'
                  ELSE x.stripe_remboursement IS NULL AND x.etat = 'echec' AND x.incertain_le IS NULL
                       AND NOT EXISTS (SELECT 1 FROM public.paiement_webhooks w
                                        WHERE w.prestataire = 'stripe' AND w.evenement_id = 'vu:' || p_remboursement) END
    ), une AS (SELECT q.id FROM q WHERE q.lie OR q.montant_mineur = p_montant ORDER BY q.part DESC, q.demande_le DESC LIMIT 1)
    SELECT q.* FROM q JOIN public.commandes_recharge_allocations a ON a.commande_id = p_commande AND a.profile_id = q.profile_id
     WHERE q.part AND a.montant_mineur - private.fac_rendu_net(a.entry_id) >= q.montant_mineur
       AND (q.id = (SELECT une.id FROM une) OR (NOT EXISTS (SELECT 1 FROM une) AND q.total = p_montant))
     ORDER BY q.profile_id LOOP
    PERFORM private.fac_rendre_commande(p_commande, r.montant_mineur, 'remboursement', NULL, p_evenement, r.profile_id);
    IF r.lie THEN
      UPDATE public.remboursements_paiement SET demande_id = r.id
       WHERE commande_id = p_commande AND profile_id = r.profile_id AND evenement_id = p_evenement AND demande_id IS NULL;
      UPDATE public.remboursements_demandes SET etat = 'remboursee', maj_le = pg_catalog.clock_timestamp() WHERE id = r.id;
    END IF;
    PERFORM private.fac_rouvrir_si_negatif(r.profile_id, 'remboursement');
  END LOOP;
END;
$f$;
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$      SELECT * INTO d FROM public.remboursements_demandes
       WHERE stripe_remboursement = p_remboursement AND commande_id = v_c.id FOR UPDATE;$a$,
$b$      PERFORM private.remb_refus_avant_avis(v_c.id, p_remboursement, p_montant, p_evenement);  -- S2j
      SELECT * INTO d FROM public.remboursements_demandes
       WHERE stripe_remboursement = p_remboursement AND commande_id = v_c.id FOR UPDATE;$b$);

-- L'avance d'un eleve parti reste fermee quand la somme revient : elle attend au compte.
SELECT pg_temp.remplacer('private.remb_avance_close(uuid)',
  'd.cloture_le IS NOT NULL AND private.remb_est_rendu(d)',
  '(d.cloture_le IS NOT NULL OR (d.fin_le < e.mois_debut AND private.remb_etape(d) IN (''remboursee'', ''echec'')))');

-- Une demande qui vient de repasser en echec previent deja la direction : pas de second avis pour la meme somme.
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
  $a$'echec:' || v_premier::text);$a$,
$b$'echec:' || v_premier::text)
          WHERE v_montant IS DISTINCT FROM (SELECT sum(o.montant_mineur) FROM public.remboursements_demandes o
             WHERE o.commande_id = v_c.id AND o.etat = 'echec' AND o.erreur LIKE 'stripe:%' AND o.maj_le >= pg_catalog.now());$b$);

-- 1 et 3. L'avis « rembourse » note chaque remboursement sans demande a sa premiere lecture, et dit a la direction celui d'une demande
-- qu'il n'a pas pu ecrire en entier (une contestation a pris l'argent avant lui).
SELECT pg_temp.remplacer('public.remboursement_charge_stripe(text,text,text,text,jsonb)',
  '  v_total bigint;', E'  v_total bigint;\n  v_hors bigint := 0;');
SELECT pg_temp.remplacer('public.remboursement_charge_stripe(text,text,text,text,jsonb)',
$a$        v_ids := v_ids || pg_catalog.to_jsonb(v_d);
      END IF;$a$,
$b$        v_ids := v_ids || pg_catalog.to_jsonb(v_d);
      ELSE  -- S2j
        INSERT INTO public.paiement_webhooks (prestataire, environnement, evenement_id, type, commande_id, issue)
        SELECT 'stripe', p_environnement, 'vu:' || x.id, 'refund.vu', c.id, 'vu' FROM public.commandes_recharge c
         WHERE c.paiement_prestataire = p_paiement AND c.environnement = p_environnement
        ON CONFLICT DO NOTHING;
        v_hors := v_hors + x.montant;
      END IF;$b$);
SELECT pg_temp.remplacer('public.remboursement_charge_stripe(text,text,text,text,jsonb)',
  $a$'demandes', v_ids)$a$, $b$'demandes', v_ids, 'hors', v_hors)$b$);
SELECT pg_temp.remplacer('public.remboursement_charge_stripe(text,text,text,text,jsonb)',
$a$  PERFORM pg_catalog.set_config('remb.avis_lu', '', true);$a$,
$b$  PERFORM pg_catalog.set_config('remb.avis_lu', '', true);
  PERFORM private.notifier_direction('remboursement_echec', pg_catalog.jsonb_build_object('remboursement_id', d.id,
            'commande_id', d.commande_id, 'montant_mineur', d.montant_mineur, 'devise', d.devise, 'cause', 'charge_for_pending_refund_disputed'),
            '/admin/finance/paiements', '/comptable/tresorerie/paiements-familles', 'bloque:' || d.id::text)
     FROM public.remboursements_demandes d
    WHERE d.id IN (SELECT i::uuid FROM pg_catalog.jsonb_array_elements_text(v_ids) i) AND d.etat = 'envoyee'
      AND EXISTS (SELECT 1 FROM public.litiges_paiement l WHERE l.commande_id = d.commande_id);$b$);

-- 4. « Deja ecrite » : la somme d'une demande l'est seulement si l'application a ecrit, sans demande, plus que ce que Stripe dit rendu
-- sans demande. Avant, la part d'un autre remboursement du meme eleve suffisait, et la somme allait aux autres enfants.
CREATE OR REPLACE FUNCTION private.fac_demande_deja_lue(p_demande uuid, p_evenement text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE WHEN lu.v ->> 'evenement' IS DISTINCT FROM p_evenement OR lu.v ->> 'hors' IS NULL THEN private.fac_demande_ecrite(p_demande)
    ELSE coalesce((SELECT c.dette_famille_trop_percu_rendu_mineur + c.dette_famille_rembourse_mineur
        + coalesce((SELECT sum(rp.montant_mineur) FROM public.remboursements_paiement rp
                     WHERE rp.commande_id = c.id AND rp.origine = 'remboursement' AND rp.demande_id IS NULL), 0)
        - coalesce((SELECT sum(x.montant_repris_mineur) FROM public.remboursements_echecs x
                     WHERE x.commande_id = c.id AND NOT private.fac_echec_lie(x.demande_id)), 0)
        - coalesce((SELECT sum(l.trop_percu_mineur) FROM public.litiges_paiement l WHERE l.commande_id = c.id AND l.statut <> 'gagne'), 0)
        - coalesce((SELECT sum(o.montant_mineur) FROM public.remboursements_demandes o
                     WHERE o.commande_id = c.id AND o.etat = 'remboursee' AND o.stripe_remboursement IS NOT NULL
                       AND NOT private.fac_echec_lie(o.id)), 0)
        - (lu.v ->> 'hors')::bigint >= d.montant_mineur
      FROM public.remboursements_demandes d JOIN public.commandes_recharge c ON c.id = d.commande_id WHERE d.id = p_demande), false) END
    FROM (SELECT nullif(pg_catalog.current_setting('remb.avis_lu', true), '')::jsonb AS v) lu;
$f$;
SELECT pg_temp.remplacer('private.fac_ecrire_demande(uuid,text)',
  'IF NOT private.fac_demande_ecrite(d.id) THEN', 'IF NOT private.fac_demande_deja_lue(d.id, p_evenement) THEN');
SELECT pg_temp.remplacer('private.fac_ecrire_demande(uuid,text)', 'IF private.fac_demande_ecrite(d.id) THEN',
  'IF private.fac_demande_ecrite(d.id) OR private.fac_demande_deja_lue(d.id, p_evenement) THEN');

REVOKE ALL ON FUNCTION private.remb_rendu_de(public.demandes_remboursement), private.remb_soldee_refusee(),
  private.remb_refus_avant_avis(uuid, text, bigint, text), private.fac_demande_deja_lue(uuid, text) FROM public, anon, authenticated, service_role;
