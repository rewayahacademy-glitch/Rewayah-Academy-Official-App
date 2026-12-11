-- VT-PAIEMENT (1/2, 11/12/2026) : le premier mois paye des l'envoi d'une demande de creneau, tenu en reserve pour
-- cette demande. Ici : la garantie (table, journal en ajout seul, declencheurs, echeance, lecture de la famille).
--
-- Sources ecrites (les plus recentes d'abord) :
--   * VT-STOCK.md, « Le paiement a l'envoi (garantie) », arbitrage du pilote du 01/12/2026 : « le premier mois se paie
--     [...] par le formulaire de paiement existant ; la somme est un credit garde pour l'eleve, qui ne commence a etre
--     consomme qu'au premier cours ; si la classe ne commence pas ou si la famille annule avant le premier cours,
--     remboursement integral ».
--   * DECISION-TARIFS-2026-10-18.md, 23/11/2026 : « creneau choisi sans classe [...] : un mois seulement » (deja code :
--     private.rch_etat compte une demande vivante, private.rch_options offre un mois) ; remboursement dans les 14 jours
--     suivant le premier paiement confirme (private.fn115c_montant_propose), delai lu dans la politique
--     (remboursement_delai_jours), jamais ecrit en dur.
--
-- CE QUI N'EST PAS ECRIT, ET L'ARBITRAGE DE L'AGENT (le directeur ne repond plus le 11/12) : aucun document ne fixe le
-- delai au-dela duquel « la classe ne commence pas ». L'echeance d'une garantie est donc le delai de remboursement de la
-- politique en vigueur le jour du paiement (14 jours en v2.2.0), compte depuis le paiement confirme : passe ce delai sans
-- placement, la garantie devient « a rembourser » (remboursement integral, VT-STOCK), jamais perdue. Un placement
-- ulterieur, tant qu'aucun remboursement n'est parti, la rend de nouveau utile a la classe (rien n'est rendu deux fois).
--
-- Le chemin de l'argent ne change pas : la famille paie par la recharge existante (recharge_verifier_montants,
-- recharge-payer, webhook signe) ; l'argent va au solde du profil, comme tout paiement. La garantie ne fait que suivre ce
-- paiement pour la demande. Le remboursement passe par le chemin existant (FN-115c : la direction confirme dans Finance,
-- la fonction Edge remboursement-stripe rembourse) ; le fichier 2/2 apprend a fn115c_montant_propose qu'une garantie
-- jamais consommee se rend en entier.
--
-- MOTS D'EFFACEMENT : 0. Aucune donnee de personne existante n'est modifiee. Sans BEGIN
-- ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code executable.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.rch_options(uuid)',
    'private.rch_devise(uuid)',
    'private.bf1_montant(bigint,text)',
    'private.bf1_est_titulaire()',
    'private.fac_politique_au(date)',
    'private.fn115c_montant_propose(uuid,uuid)',
    'public.app_household_id()',
    'public.app_account_valid()',
    'public.app_role()'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'VT-PAIEMENT : % est absente (installer d''abord PAIEMENT-FAMILLE-PRIX et FN-115c)', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('public.garanties_demande') IS NOT NULL THEN
    RAISE EXCEPTION 'VT-PAIEMENT : deja installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La garantie : un paiement confirme, suivi pour une demande de creneau vivante sans classe.
-- ---------------------------------------------------------------------------
CREATE TABLE public.garanties_demande (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  demande_id uuid NOT NULL REFERENCES public.demandes_horaires_famille (id),
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  household_id uuid NOT NULL REFERENCES public.households (id),
  commande_id uuid NOT NULL REFERENCES public.commandes_recharge (id),
  montant_mineur bigint NOT NULL CHECK (montant_mineur > 0),
  devise text NOT NULL CHECK (devise ~ '^[A-Z]{3}$'),
  etat text NOT NULL DEFAULT 'en_reserve'
    CHECK (etat IN ('en_reserve', 'affectee', 'a_rembourser', 'remboursee')),
  motif text CHECK (motif IN ('double_paiement', 'retrait_famille', 'fermee_direction', 'delai_depasse')),
  groupe_id uuid REFERENCES public.groupes (id),
  echeance timestamptz,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  maj_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CONSTRAINT garanties_demande_une_par_paiement UNIQUE (commande_id, profile_id),
  CONSTRAINT garanties_demande_motif CHECK ((etat = 'a_rembourser') = (motif IS NOT NULL) OR etat = 'remboursee'),
  CONSTRAINT garanties_demande_groupe CHECK (etat <> 'affectee' OR groupe_id IS NOT NULL)
);
-- Une seule garantie en reserve par demande : un second paiement est un double paiement, a rendre.
CREATE UNIQUE INDEX garanties_demande_une_en_reserve ON public.garanties_demande (demande_id) WHERE etat = 'en_reserve';
CREATE INDEX garanties_demande_foyer ON public.garanties_demande (household_id, cree_le DESC);
CREATE INDEX garanties_demande_profil ON public.garanties_demande (profile_id);
CREATE INDEX garanties_demande_echeance ON public.garanties_demande (echeance) WHERE etat = 'en_reserve';

ALTER TABLE public.garanties_demande ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.garanties_demande FROM PUBLIC, anon, authenticated;
CREATE POLICY garanties_demande_lecture ON public.garanties_demande
  FOR SELECT TO authenticated
  USING (coalesce((SELECT public.app_account_valid())
                  AND (household_id = (SELECT public.app_household_id())
                       OR (SELECT public.app_role()) IN ('admin', 'accountant')), false));
GRANT SELECT ON public.garanties_demande TO authenticated;
COMMENT ON TABLE public.garanties_demande IS
  'VT-PAIEMENT : le premier mois paye pour une demande de creneau sans classe, tenu en reserve. Ecrite par les '
  'declencheurs VT-PAIEMENT seulement ; l''argent lui-meme est au solde du profil (wallet_entries).';

-- Le journal des mouvements : en ajout seul.
CREATE TABLE public.garanties_demande_journal (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  garantie_id uuid NOT NULL REFERENCES public.garanties_demande (id),
  mouvement text NOT NULL CHECK (mouvement IN ('reserve', 'double_paiement', 'affectee', 'a_rembourser', 'reprise',
                                               'remboursee')),
  etat_avant text,
  etat_apres text NOT NULL,
  demande_id uuid NOT NULL,
  groupe_id uuid,
  montant_mineur bigint NOT NULL,
  detail jsonb NOT NULL DEFAULT '{}'::jsonb,
  le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX garanties_demande_journal_garantie ON public.garanties_demande_journal (garantie_id, id);
ALTER TABLE public.garanties_demande_journal ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.garanties_demande_journal FROM PUBLIC, anon, authenticated;
CREATE POLICY garanties_demande_journal_lecture ON public.garanties_demande_journal
  FOR SELECT TO authenticated
  USING (coalesce((SELECT public.app_account_valid())
                  AND ((SELECT public.app_role()) IN ('admin', 'accountant')
                       OR EXISTS (SELECT 1 FROM public.garanties_demande g
                                   WHERE g.id = garantie_id AND g.household_id = (SELECT public.app_household_id()))),
                  false));
GRANT SELECT ON public.garanties_demande_journal TO authenticated;
COMMENT ON TABLE public.garanties_demande_journal IS
  'VT-PAIEMENT : chaque mouvement d''une garantie (reserve, affectee, a rembourser, reprise, remboursee), en ajout seul.';

CREATE FUNCTION private.vt_journal_immuable()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
BEGIN
  RAISE EXCEPTION 'le journal des garanties est en ajout seul' USING ERRCODE = '42501';
END;
$function$;
-- Aucune ligne ne se corrige ; aucun role applicatif n'a le droit d'en retirer une (REVOKE ALL ci-dessus, aucune
-- politique d'ecriture) : le journal ne fait que grandir.
CREATE TRIGGER garanties_demande_journal_immuable
  BEFORE UPDATE ON public.garanties_demande_journal
  FOR EACH ROW EXECUTE FUNCTION private.vt_journal_immuable();

-- Changer l'etat d'une garantie et l'ecrire au journal, dans le meme geste.
CREATE FUNCTION private.vt_mouvement(p_garantie uuid, p_mouvement text, p_etat text, p_motif text,
                                     p_groupe uuid, p_demande uuid, p_detail jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g public.garanties_demande;
BEGIN
  SELECT * INTO v_g FROM public.garanties_demande WHERE id = p_garantie FOR UPDATE;
  IF v_g.id IS NULL THEN
    RETURN;
  END IF;
  UPDATE public.garanties_demande
     SET etat = p_etat,
         motif = CASE WHEN p_etat = 'a_rembourser' THEN p_motif
                      WHEN p_etat = 'remboursee' THEN motif ELSE NULL END,
         groupe_id = CASE WHEN p_etat = 'affectee' THEN p_groupe ELSE groupe_id END,
         demande_id = coalesce(p_demande, demande_id),
         maj_le = pg_catalog.clock_timestamp()
   WHERE id = p_garantie;
  INSERT INTO public.garanties_demande_journal
    (garantie_id, mouvement, etat_avant, etat_apres, demande_id, groupe_id, montant_mineur, detail)
  VALUES (p_garantie, p_mouvement, v_g.etat, p_etat, coalesce(p_demande, v_g.demande_id),
          CASE WHEN p_etat = 'affectee' THEN p_groupe ELSE v_g.groupe_id END, v_g.montant_mineur,
          coalesce(p_detail, '{}'::jsonb) || pg_catalog.jsonb_build_object('motif', p_motif));
END;
$function$;

-- Vrai quand un remboursement de ce paiement pour ce profil est decide, envoye ou fait : la garantie suit alors le
-- remboursement, plus la demande.
CREATE FUNCTION private.vt_remboursement_parti(p_commande uuid, p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (SELECT 1 FROM public.remboursements_demandes r
                  WHERE r.commande_id = p_commande AND r.profile_id = p_profil
                    AND r.etat IN ('confirmee', 'envoyee', 'remboursee'));
$function$;

-- Vrai quand le profil est dans une classe (membre actif d'un groupe vivant).
CREATE FUNCTION private.vt_en_classe(p_profil uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT m.groupe_id FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
   WHERE m.student_id = p_profil AND m.left_at IS NULL AND g.ended_at IS NULL
   ORDER BY m.joined_at DESC, m.id LIMIT 1;
$function$;

-- ---------------------------------------------------------------------------
-- 2. Le paiement confirme (webhook signe : l'allocation recoit son ecriture de solde).
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.vt_paiement_confirme()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_c public.commandes_recharge;
  v_d public.demandes_horaires_famille;
  v_foyer uuid;
  v_delai integer;
  v_id uuid;
  v_double boolean;
BEGIN
  -- Seulement un profil sans classe dont la demande est vivante et pas encore placee.
  IF private.vt_en_classe(NEW.profile_id) IS NOT NULL THEN
    RETURN NEW;
  END IF;
  SELECT d.* INTO v_d FROM public.demandes_horaires_famille d
   WHERE d.eleve_id = NEW.profile_id AND d.etat = 'envoyee'
   ORDER BY d.created_at DESC LIMIT 1;
  IF v_d.id IS NULL THEN
    RETURN NEW;
  END IF;
  SELECT * INTO v_c FROM public.commandes_recharge WHERE id = NEW.commande_id;
  SELECT p.household_id INTO v_foyer FROM public.profiles p WHERE p.id = NEW.profile_id;
  IF v_c.id IS NULL OR v_foyer IS NULL THEN
    RETURN NEW;
  END IF;
  v_delai := (private.fac_politique_au((coalesce(v_c.confirme_le, pg_catalog.now()))::date)).remboursement_delai_jours;
  v_double := EXISTS (SELECT 1 FROM public.garanties_demande g WHERE g.demande_id = v_d.id AND g.etat = 'en_reserve');
  INSERT INTO public.garanties_demande
    (demande_id, profile_id, household_id, commande_id, montant_mineur, devise, etat, motif, echeance)
  VALUES (v_d.id, NEW.profile_id, v_foyer, NEW.commande_id, NEW.montant_mineur, v_c.devise,
          CASE WHEN v_double THEN 'a_rembourser' ELSE 'en_reserve' END,
          CASE WHEN v_double THEN 'double_paiement' END,
          CASE WHEN v_delai IS NOT NULL
               THEN coalesce(v_c.confirme_le, pg_catalog.now()) + pg_catalog.make_interval(days => v_delai) END)
  ON CONFLICT (commande_id, profile_id) DO NOTHING
  RETURNING id INTO v_id;
  IF v_id IS NOT NULL THEN
    INSERT INTO public.garanties_demande_journal
      (garantie_id, mouvement, etat_avant, etat_apres, demande_id, montant_mineur, detail)
    VALUES (v_id, CASE WHEN v_double THEN 'double_paiement' ELSE 'reserve' END, NULL,
            CASE WHEN v_double THEN 'a_rembourser' ELSE 'en_reserve' END, v_d.id, NEW.montant_mineur,
            pg_catalog.jsonb_build_object('delai_jours', v_delai));
  END IF;
  RETURN NEW;
END;
$function$;
CREATE TRIGGER vt_paiement_confirme
  AFTER INSERT OR UPDATE OF entry_id ON public.commandes_recharge_allocations
  FOR EACH ROW WHEN (NEW.entry_id IS NOT NULL)
  EXECUTE FUNCTION private.vt_paiement_confirme();

-- ---------------------------------------------------------------------------
-- 3. La demande change : placee, retiree, fermee, ou une nouvelle demande du meme eleve.
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.vt_demande_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g public.garanties_demande;
  v_classe uuid;
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- Une nouvelle demande vivante du meme eleve (autre creneau choisi) : la garantie rendue a cause du retrait de
    -- l'ancienne, tant qu'aucun remboursement n'est parti, suit la nouvelle demande.
    IF NEW.etat = 'envoyee' THEN
      FOR v_g IN SELECT * FROM public.garanties_demande g
                  WHERE g.profile_id = NEW.eleve_id AND g.etat = 'a_rembourser' AND g.motif = 'retrait_famille'
                  ORDER BY g.cree_le LOOP
        IF NOT private.vt_remboursement_parti(v_g.commande_id, v_g.profile_id)
           AND NOT EXISTS (SELECT 1 FROM public.garanties_demande x WHERE x.demande_id = NEW.id AND x.etat = 'en_reserve')
        THEN
          PERFORM private.vt_mouvement(v_g.id, 'reprise', 'en_reserve', NULL, NULL, NEW.id,
                                       pg_catalog.jsonb_build_object('ancienne_demande', v_g.demande_id));
        END IF;
      END LOOP;
    END IF;
    RETURN NEW;
  END IF;

  IF NEW.etat IS NOT DISTINCT FROM OLD.etat AND NEW.groupe_id IS NOT DISTINCT FROM OLD.groupe_id THEN
    RETURN NEW;
  END IF;

  IF NEW.etat IN ('classe_validee', 'enseignant_affecte') AND NEW.groupe_id IS NOT NULL THEN
    -- Placee : la garantie sert au premier mois de la classe (elle reste au solde du profil).
    FOR v_g IN SELECT * FROM public.garanties_demande g
                WHERE g.demande_id = NEW.id AND g.etat IN ('en_reserve', 'a_rembourser')
                  AND coalesce(g.motif, '') <> 'double_paiement' LOOP
      IF NOT private.vt_remboursement_parti(v_g.commande_id, v_g.profile_id) THEN
        PERFORM private.vt_mouvement(v_g.id, 'affectee', 'affectee', NULL, NEW.groupe_id, NULL, '{}'::jsonb);
      END IF;
    END LOOP;
  ELSIF NEW.etat IN ('retiree', 'refusee') AND OLD.etat NOT IN ('retiree', 'refusee') THEN
    v_classe := private.vt_en_classe(NEW.eleve_id);
    FOR v_g IN SELECT * FROM public.garanties_demande g
                WHERE g.demande_id = NEW.id AND g.etat = 'en_reserve' LOOP
      IF v_classe IS NOT NULL THEN
        -- L'eleve a deja une classe : l'argent sert a cette classe.
        PERFORM private.vt_mouvement(v_g.id, 'affectee', 'affectee', NULL, v_classe, NULL,
                                     pg_catalog.jsonb_build_object('deja_en_classe', true));
      ELSE
        PERFORM private.vt_mouvement(v_g.id, 'a_rembourser', 'a_rembourser',
                                     CASE WHEN NEW.etat = 'retiree' THEN 'retrait_famille' ELSE 'fermee_direction' END,
                                     NULL, NULL, '{}'::jsonb);
      END IF;
    END LOOP;
  END IF;
  RETURN NEW;
END;
$function$;
CREATE TRIGGER vt_demande_change
  AFTER INSERT OR UPDATE OF etat, groupe_id ON public.demandes_horaires_famille
  FOR EACH ROW EXECUTE FUNCTION private.vt_demande_change();

-- ---------------------------------------------------------------------------
-- 4. Le remboursement confirme par le prestataire (chemin FN-115c existant).
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.vt_remboursement_fait()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g public.garanties_demande;
  v_rendu bigint;
BEGIN
  SELECT * INTO v_g FROM public.garanties_demande g
   WHERE g.commande_id = NEW.commande_id AND g.profile_id = NEW.profile_id AND g.etat <> 'remboursee';
  IF v_g.id IS NULL THEN
    RETURN NEW;
  END IF;
  SELECT coalesce(sum(r.montant_mineur), 0) INTO v_rendu FROM public.remboursements_demandes r
   WHERE r.commande_id = NEW.commande_id AND r.profile_id = NEW.profile_id AND r.etat = 'remboursee';
  IF v_rendu >= v_g.montant_mineur THEN
    PERFORM private.vt_mouvement(v_g.id, 'remboursee', 'remboursee', NULL, NULL, NULL,
                                 pg_catalog.jsonb_build_object('rendu_mineur', v_rendu, 'remboursement', NEW.id));
  END IF;
  RETURN NEW;
END;
$function$;
CREATE TRIGGER vt_remboursement_fait
  AFTER UPDATE OF etat ON public.remboursements_demandes
  FOR EACH ROW WHEN (NEW.etat = 'remboursee' AND OLD.etat IS DISTINCT FROM 'remboursee')
  EXECUTE FUNCTION private.vt_remboursement_fait();

-- ---------------------------------------------------------------------------
-- 5. L'echeance passee sans placement : a rembourser (tache horaire ; la lecture le dit deja avant la tache).
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.vt_garanties_echues()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g public.garanties_demande;
  v_n integer := 0;
BEGIN
  FOR v_g IN SELECT * FROM public.garanties_demande g
              WHERE g.etat = 'en_reserve' AND g.echeance IS NOT NULL AND g.echeance < pg_catalog.now()
              ORDER BY g.echeance LIMIT 500 LOOP
    PERFORM private.vt_mouvement(v_g.id, 'a_rembourser', 'a_rembourser', 'delai_depasse', NULL, NULL,
                                 pg_catalog.jsonb_build_object('echeance', v_g.echeance));
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$function$;

DO $planification$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    EXECUTE $cron$SELECT cron.schedule('vt-garanties-echues', '27 * * * *', 'SELECT private.vt_garanties_echues()')$cron$;
  ELSE
    RAISE NOTICE 'VT-PAIEMENT : pg_cron absente, rien n''est planifie (private.vt_garanties_echues reste appelable par postgres)';
  END IF;
END
$planification$;

-- ---------------------------------------------------------------------------
-- 6. La lecture de la famille : pour chaque demande de ses eleves, payer, ou ou en est le paiement.
-- ---------------------------------------------------------------------------
-- etat : a_payer (demande vivante sans classe, mois offert par le serveur), en_reserve (paye, en attente de classe),
-- affectee (sert a la classe), a_rembourser (rendu en entier par la direction), remboursee.
-- Les montants sont ceux du serveur (private.rch_options, la garantie) ; l'ecran ne calcule rien.
CREATE FUNCTION public.garanties_demande_foyer()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_foyer uuid := public.app_household_id();
  v_devise text;
  v_tz text;
  v_titulaire boolean;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND v_foyer IS NOT NULL
                  AND public.app_role() IN ('guardian', 'student'), false) THEN
    RAISE EXCEPTION 'reserve a la famille' USING ERRCODE = '42501';
  END IF;
  v_devise := private.rch_devise(v_foyer);
  v_titulaire := coalesce(private.bf1_est_titulaire(), false);
  SELECT coalesce(nullif(h.timezone, ''), 'UTC') INTO v_tz FROM public.households h WHERE h.id = v_foyer;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(x.j ORDER BY x.tri, x.le DESC)
      FROM (
        -- Les garanties du foyer (demande vivante ou close).
        SELECT pg_catalog.jsonb_build_object(
                 'demande_id', g.demande_id,
                 'eleve_id', g.profile_id,
                 'etat', CASE WHEN g.etat = 'en_reserve' AND g.echeance < pg_catalog.now() THEN 'a_rembourser'
                              ELSE g.etat END,
                 'motif', CASE WHEN g.etat = 'en_reserve' AND g.echeance < pg_catalog.now() THEN 'delai_depasse'
                               ELSE g.motif END,
                 'montant', private.bf1_montant(g.montant_mineur, g.devise),
                 'echeance', pg_catalog.to_char((g.echeance AT TIME ZONE v_tz)::date, 'YYYY-MM-DD'),
                 'peut_payer', false) AS j,
               CASE WHEN g.motif = 'double_paiement' THEN 2 ELSE 1 END AS tri, g.cree_le AS le
          FROM public.garanties_demande g
          JOIN public.profiles p ON p.id = g.profile_id AND p.deleted_at IS NULL
         WHERE g.household_id = v_foyer
           AND (g.etat <> 'remboursee' OR g.maj_le > pg_catalog.now() - interval '60 days')
        UNION ALL
        -- Les demandes vivantes sans classe ni garantie en reserve : le premier mois que le serveur propose.
        SELECT pg_catalog.jsonb_build_object(
                 'demande_id', d.id,
                 'eleve_id', d.eleve_id,
                 'etat', 'a_payer',
                 'motif', NULL,
                 'montant', private.bf1_montant(o.montant, v_devise),
                 'echeance', NULL,
                 'delai_jours', (private.fac_politique_au(pg_catalog.now()::date)).remboursement_delai_jours,
                 'peut_payer', v_titulaire),
               0, d.created_at
          FROM public.demandes_horaires_famille d
          JOIN public.profiles p ON p.id = d.eleve_id AND p.deleted_at IS NULL AND p.household_id = v_foyer
          CROSS JOIN LATERAL (SELECT r.montant FROM private.rch_options(d.eleve_id) r
                               WHERE r.nb_mois = 1 AND r.dette = 0 LIMIT 1) o
         WHERE d.etat = 'envoyee' AND v_devise IS NOT NULL
           AND private.vt_en_classe(d.eleve_id) IS NULL
           AND NOT EXISTS (SELECT 1 FROM public.garanties_demande g
                            WHERE g.demande_id = d.id AND g.etat IN ('en_reserve', 'affectee'))
      ) x), '[]'::jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. Droits, proprietaire et commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.vt_journal_immuable()',
    'private.vt_mouvement(uuid,text,text,text,uuid,uuid,jsonb)',
    'private.vt_remboursement_parti(uuid,uuid)',
    'private.vt_en_classe(uuid)',
    'private.vt_paiement_confirme()',
    'private.vt_demande_change()',
    'private.vt_remboursement_fait()',
    'private.vt_garanties_echues()'
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
  END LOOP;
  ALTER FUNCTION public.garanties_demande_foyer() OWNER TO postgres;
  REVOKE ALL ON FUNCTION public.garanties_demande_foyer() FROM PUBLIC, anon, service_role;
  GRANT EXECUTE ON FUNCTION public.garanties_demande_foyer() TO authenticated;
END
$droits$;

COMMENT ON FUNCTION public.garanties_demande_foyer() IS
  'VT-PAIEMENT : pour chaque demande de creneau des eleves du foyer, le premier mois a payer ou l''etat de sa garantie '
  '(en reserve, affectee, a rembourser, remboursee), montants et echeance rendus par le serveur.';
COMMENT ON FUNCTION private.vt_garanties_echues() IS
  'VT-PAIEMENT : passe a « a rembourser » les garanties en reserve dont l''echeance (delai de remboursement de la '
  'politique, compte depuis le paiement) est depassee sans placement. Planifiee chaque heure si pg_cron est la.';
