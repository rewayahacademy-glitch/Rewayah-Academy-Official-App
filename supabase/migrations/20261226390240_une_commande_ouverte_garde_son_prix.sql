-- PAIEMENT (25/12/2026) : une commande ouverte garde son prix.
--   1. Cours individuel : une page de paiement ouverte compte comme un paiement recu pour les mois qu'elle porte. Le
--      nouveau prix part du mois d'apres ; facture et paie du mois lisent le meme prix. La page expire sans paiement :
--      poser le prix de nouveau le fait partir du mois en cours. La direction lit ce mois, et pourquoi c'est lui.
--      Premier mois sans date (la classe attend son enseignant), page ouverte ou payee : le nouveau prix part apres la
--      premiere facture, et la direction ne lit aucun mois tant qu'il n'est pas connu.
--   2. Un mois d'avance d'un autre paiement ne redevient paye que si l'argent libre couvre ses mois a venir en entier.
--   3. refund.failed reserve la commande, puis le numero du remboursement.
-- Aucune donnee de personne ecrite. Rejouable. Avant ou apres les remboursements S2.
-- A installer apres 20261226390235. Must-pass : supabase/tests/scenarios_prix_commande_ouverte.sql.

-- Occupee plus de 5 secondes : rien n'est installe, on relance.
SET LOCAL lock_timeout = '5s';
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ind_effet(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.rch_argent_libre(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.pav_echec_devise(uuid,text,text,bigint,text,text,text,text)') IS NULL THEN
    RAISE EXCEPTION 'PRIX OUVERT : installer d''abord 20261226390110, 20261226390200 et 20261226390235';
  END IF;
END
$preflight$;

-- Le meme outil que 20261203000000.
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
    RAISE EXCEPTION 'PRIX OUVERT : ancre trouvee % fois dans % : %', v_n, p_fonction, pg_catalog.left(p_ancre, 120);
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
-- 1. Le nouveau prix d'un cours individuel
-- ---------------------------------------------------------------------------
-- Une page de paiement ouverte : comme dans recharge_payer (en attente, ou perimee sans que Stripe ait dit « expiree »
-- ou « refusee »), et depuis moins de quatre jours. Notre page vit 30 minutes et Stripe renvoie un avis pendant trois
-- jours : au-dela, il s'est perdu. Sans limite si la famille a fini et que sa banque n'a pas encore repondu.
CREATE OR REPLACE FUNCTION private.rch_page_ouverte(c public.commandes_recharge) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT c.session_prestataire IS NOT NULL AND c.etat IN ('awaiting_confirmation', 'stale')
     AND (c.etat = 'awaiting_confirmation' OR NOT EXISTS (
            SELECT 1 FROM public.paiement_webhooks w
             WHERE w.commande_id = c.id
               AND w.type IN ('checkout.session.expired', 'checkout.session.async_payment_failed')
               AND w.recu_le >= coalesce(c.session_ouverte_le, c.cree_le)))
     AND (coalesce(c.session_ouverte_le, c.cree_le) > pg_catalog.now() - interval '4 days' OR EXISTS (
            SELECT 1 FROM public.paiement_webhooks w
             WHERE w.commande_id = c.id AND w.type = 'checkout.session.completed'
               AND w.recu_le >= coalesce(c.session_ouverte_le, c.cree_le)))
$f$;

-- La famille a paye en lisant ce prix, et l'argent de cet eleve n'est pas rendu en entier (net de ce que la banque a
-- renvoye et des contestations gagnees, comme en S1a). Un paiement a verifier compte tant qu'il n'est pas rendu.
CREATE OR REPLACE FUNCTION private.rch_paiement_tient(c public.commandes_recharge, p_profil uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT CASE c.etat WHEN 'allocation_in_progress' THEN true
    WHEN 'completed' THEN
      (SELECT a.montant_mineur FROM public.commandes_recharge_allocations a WHERE a.commande_id = c.id AND a.profile_id = p_profil)
      > coalesce((SELECT sum(r.montant_mineur) FROM public.remboursements_paiement r
                    LEFT JOIN public.litiges_paiement l ON l.id = r.litige_id
                   WHERE r.commande_id = c.id AND r.profile_id = p_profil AND l.statut IS DISTINCT FROM 'gagne'), 0)
        - coalesce((SELECT sum(e.montant_repris_mineur) FROM public.remboursements_echecs e
                     WHERE e.commande_id = c.id AND e.profile_id = p_profil), 0)
    WHEN 'failed' THEN EXISTS (SELECT 1 FROM public.paiements_a_verifier v
                                WHERE v.commande_id = c.id AND coalesce(v.clos_comment, 'compte') = 'compte')
    ELSE false END
$f$;

-- Le mois qui suit le dernier mois qu'une page ouverte (ou un paiement a verifier) porte pour cette classe : le mois ou
-- elle est nee pour ce qui est du, puis ses mois d'avance. « infinity » : un premier mois sans date, page ouverte ou
-- payee ; nul ne sait encore quand la classe commence. NULL : rien. « page » : c'est une page ouverte.
CREATE OR REPLACE FUNCTION private.ind_tenu(p_classe uuid, OUT mois date, OUT page boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  WITH d AS (
    SELECT o.page, CASE WHEN a.nb_mois = 1 AND a.mois_debut IS NULL
             THEN (SELECT 'infinity'::date WHERE NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                     WHERE f.profile_id = a.profile_id AND f.statut <> 'annulee' AND f.emise_le >= c.cree_le))
             WHEN o.page OR c.etat = 'failed'
             THEN greatest(CASE WHEN a.dette_mineur > 0 THEN (x.ne + interval '1 month')::date END,
                           (coalesce(a.mois_debut, x.ne) + pg_catalog.make_interval(months => a.nb_mois))::date) END AS fin
      FROM public.groupe_membres m
      JOIN public.commandes_recharge_allocations a ON a.profile_id = m.student_id
      JOIN public.commandes_recharge c ON c.id = a.commande_id
      CROSS JOIN LATERAL (SELECT private.rch_page_ouverte(c) AS page) o
      CROSS JOIN LATERAL (SELECT pg_catalog.date_trunc('month', c.cree_le AT TIME ZONE private.bf1_fuseau_comptable())::date AS ne) x
     WHERE m.groupe_id = p_classe AND m.left_at IS NULL AND (o.page OR private.rch_paiement_tient(c, a.profile_id)))
  SELECT max(d.fin), coalesce(bool_or(d.page AND d.fin = (SELECT max(y.fin) FROM d y)), false) FROM d
$f$;

CREATE OR REPLACE FUNCTION private.ind_effet(p_classe uuid) RETURNS date
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  -- S1b : le mois qui suit le dernier mois facture, paye d'avance ou porte par une page ouverte ; sinon le mois en cours.
  SELECT greatest(private.fac_mois_courant(),  -- le mois des factures (heure de Paris), jamais celui de l'heure UTC
    (SELECT max((f.mois + interval '1 month')::date) FROM public.factures_mensuelles f
       JOIN public.groupe_membres m ON m.student_id = f.profile_id AND m.groupe_id = p_classe
      WHERE f.annulee_le IS NULL AND (m.left_at IS NULL OR m.left_at >= f.mois)),
    (SELECT max((e.mois_debut + pg_catalog.make_interval(months => e.nb_mois))::date) FROM public.engagements_prepaiement e
       JOIN public.groupe_membres m ON m.student_id = e.profile_id AND m.groupe_id = p_classe AND m.left_at IS NULL
      WHERE e.annule_le IS NULL),
    (SELECT t.mois FROM private.ind_tenu(p_classe) t))
$f$;
SELECT pg_temp.remplacer('public.cours_individuel(uuid,bigint)',
$a$    'effet_le', private.ind_effet(p_classe),
$a$,
$b$    'effet_le', nullif(private.ind_effet(p_classe), 'infinity'),
    'apres_premier_mois', private.ind_effet(p_classe) = 'infinity',
    'page_ouverte', coalesce((SELECT t.page AND t.mois = private.ind_effet(p_classe) FROM private.ind_tenu(p_classe) t), false),
$b$);
SELECT pg_temp.remplacer('public.cours_individuel(uuid,bigint)',
$a$ THEN v_suivant.effet_le END,
$a$,
$b$ THEN nullif(v_suivant.effet_le, 'infinity') END,
$b$);

-- Le nouveau prix pose pendant qu'un premier mois attend sa date s'ecrit a « infinity » : facture, paie et offres lisent
-- l'ancien. La premiere facture le date : le mois d'apres.
CREATE OR REPLACE FUNCTION private.ind_dater_prix() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
DECLARE
  r record;
  v_mois date;
BEGIN
  FOR r IN SELECT x.groupe_id, x.prix_mineur FROM private.prix_cours_individuel x
             JOIN public.groupe_membres m ON m.groupe_id = x.groupe_id AND m.student_id = NEW.profile_id AND m.left_at IS NULL
            WHERE x.effet_le = 'infinity' LOOP
    v_mois := private.ind_effet(r.groupe_id);
    CONTINUE WHEN v_mois = 'infinity';
    UPDATE private.prix_cours_individuel x SET prix_mineur = r.prix_mineur WHERE x.groupe_id = r.groupe_id AND x.effet_le = v_mois;
    IF NOT FOUND THEN
      UPDATE private.prix_cours_individuel x SET effet_le = v_mois WHERE x.groupe_id = r.groupe_id AND x.effet_le = 'infinity';
    END IF;
  END LOOP;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN  -- la facture sort ; la surveillance previent la direction
  PERFORM private.push1_journaliser('prix_a_dater', NEW.id::text, SQLSTATE);
  RETURN NULL;
END;
$f$;
CREATE OR REPLACE TRIGGER ind_dater_prix AFTER INSERT ON public.factures_mensuelles
  FOR EACH ROW EXECUTE FUNCTION private.ind_dater_prix();

-- Ouvrir la page et poser le prix au meme instant : la classe se reserve (cours_individuel_fixer_prix la prend FOR UPDATE).
-- Le prix d'abord : la page lit le nouveau prix et refuse. La page d'abord : le prix la voit et part du mois d'apres.
CREATE OR REPLACE FUNCTION private.rch_reserver_classes(p_commande uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $f$
BEGIN
  PERFORM 1 FROM public.groupes g
   WHERE g.format = 'individuel' AND g.id IN (
     SELECT m.groupe_id FROM public.groupe_membres m
       JOIN public.commandes_recharge_allocations a ON a.profile_id = m.student_id
      WHERE a.commande_id = p_commande AND m.left_at IS NULL)
   ORDER BY g.id FOR KEY SHARE;
END;
$f$;
SELECT pg_temp.remplacer(f::regprocedure,
$a$  -- S1a : relue avant que le formulaire de carte sorte.
$a$,
$b$  PERFORM private.rch_reserver_classes(p_commande);  -- le prix ne change plus pendant la relecture
  -- S1a : relue avant que le formulaire de carte sorte.
$b$) FROM unnest(ARRAY['public.recharge_attacher_session(uuid,uuid,text,text,text)',
                       'public.recharge_remplacer_session(uuid,uuid,text,text,text,text)']) f;

-- ---------------------------------------------------------------------------
-- 2. L'avance d'un autre paiement : seulement les mois que l'argent libre couvre
-- ---------------------------------------------------------------------------
-- Ce que couteraient les mois rendus a cette avance, du p_garde-ieme (non compris) au p_n-ieme : seuls les mois pas encore factures.
CREATE OR REPLACE FUNCTION private.rch_cout_avance(p_engagement uuid, p_total bigint, p_nb integer, p_garde integer, p_n integer)
RETURNS bigint LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $f$
  SELECT coalesce(sum(CASE WHEN p_nb = 1 THEN e.total_mineur
                           ELSE p_total / p_nb + CASE WHEN k = p_nb THEN p_total % p_nb ELSE 0 END END), 0)::bigint
    FROM public.engagements_prepaiement e
    CROSS JOIN LATERAL pg_catalog.generate_series(p_garde + 1, p_n) k
    CROSS JOIN LATERAL (SELECT (e.mois_debut + pg_catalog.make_interval(months => k - 1))::date AS mois) d
   WHERE e.id = p_engagement AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                      WHERE f.profile_id = e.profile_id AND f.mois = d.mois AND f.statut <> 'annulee')
$f$;
SELECT pg_temp.remplacer('private.rch_accorder_mois_rendus(uuid)',
$a$ / greatest(r.total / r.nb, 1)))::integer END;
$a$,
$b$ / greatest(r.total / r.nb, 1)))::integer END;
    -- Un centime libre ne remet pas « paye » un mois entier : l'argent libre couvre chaque mois rendu a cette avance.
    WHILE r.commande_id <> p_commande AND v_n > CASE WHEN r.annule_le IS NULL THEN r.note ELSE 0 END
          AND private.rch_cout_avance(r.id, r.total, r.nb, CASE WHEN r.annule_le IS NULL THEN r.note ELSE 0 END, v_n)
              > private.rch_argent_libre(r.profile_id) LOOP
      v_n := v_n - 1;
    END LOOP;
$b$);

-- ---------------------------------------------------------------------------
-- 3. Un seul ordre : la commande, puis le numero du remboursement
-- ---------------------------------------------------------------------------
-- Entre deux paiements d'un foyer, rien a ajouter : tout mouvement d'argent prend la caisse, puis l'eleve.
SELECT pg_temp.remplacer('public.remboursement_echec_stripe(text,text,text,text,text,bigint,text,text,text)',
$a$    PERFORM pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('remboursement_echec:' || p_remboursement, 0));
    SELECT * INTO v_c FROM public.commandes_recharge
     WHERE paiement_prestataire = p_paiement AND p_paiement IS NOT NULL FOR UPDATE;
$a$,
$b$    SELECT * INTO v_c FROM public.commandes_recharge
     WHERE paiement_prestataire = p_paiement AND p_paiement IS NOT NULL FOR UPDATE;
    PERFORM pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('remboursement_echec:' || p_remboursement, 0));
$b$);

REVOKE ALL ON FUNCTION private.rch_page_ouverte(public.commandes_recharge),
  private.rch_paiement_tient(public.commandes_recharge, uuid),
  private.ind_tenu(uuid),
  private.ind_effet(uuid),
  private.ind_dater_prix(),
  private.rch_reserver_classes(uuid),
  private.rch_cout_avance(uuid, bigint, integer, integer, integer)
  FROM public, anon, authenticated, service_role;

DO $postflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.rch_page_ouverte(public.commandes_recharge)',
    'private.rch_paiement_tient(public.commandes_recharge,uuid)',
    'private.ind_tenu(uuid)',
    'private.ind_effet(uuid)',
    'private.ind_dater_prix()',
    'private.rch_reserver_classes(uuid)',
    'private.rch_cout_avance(uuid,bigint,integer,integer,integer)',
    'private.rch_accorder_mois_rendus(uuid)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'PRIX OUVERT : % executable par un client', v_f;
    END IF;
  END LOOP;
END
$postflight$;
