-- CLASSE-ET-PAIEMENT C (directeur, 31/12/2026) : l'interrupteur « Paiement demande » de CHAQUE classe, allume par defaut,
-- direction seulement, ecrit au journal. Eteint : aucune facture, aucune relance, aucune coupure a venir pour les eleves de
-- cette classe. Ce qui est deja paye ne bouge pas ; la facture encore a payer du mois en cours (ou d'un mois a venir) est
-- annulee avec sa phrase, jamais effacee ; une dette d'un mois passe reste ecrite. Rallume : l'emission du matin reprend.
--
-- UNE SEULE REGLE : private.sans_paiement(eleve), lue par
--   private.cl_adhesion_facturable (la seule porte de l'emission d'une facture),
--   private.fac_bourse_couvre     (la seule porte des relances, des rappels, des coupures et de l'entree en salle),
--   private.rch_dette, private.rch_options, private.bf1_finance_profil (ce que la famille lit et peut payer).
-- Aucun prix ne change : le rang de famille d'un frere ou d'une soeur se calcule comme avant.
-- Depend de 20261226401000 (public.classes_reglages) et du lot paiement (20261226400200 a 400430). Rejouable, 0 effacement.
SET LOCAL lock_timeout = '5s';

ALTER TABLE public.classes_reglages ADD COLUMN IF NOT EXISTS paiement boolean NOT NULL DEFAULT true;
ALTER TABLE public.classes_reglages ADD COLUMN IF NOT EXISTS paiement_par uuid REFERENCES public.profiles(id);
ALTER TABLE public.classes_reglages ADD COLUMN IF NOT EXISTS paiement_le timestamptz;

CREATE OR REPLACE FUNCTION private.classe_paiement(p_groupe uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((SELECT r.paiement FROM public.classes_reglages r WHERE r.groupe_id = p_groupe), true);
$$;
REVOKE ALL ON FUNCTION private.classe_paiement(uuid) FROM PUBLIC, anon, authenticated;

-- La classe d'aujourd'hui de l'eleve ne demande pas de paiement. Dans deux classes, une seule qui le demande suffit.
CREATE OR REPLACE FUNCTION private.sans_paiement(p_profil uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((SELECT pg_catalog.bool_and(NOT private.classe_paiement(g.id))
                     FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
                    WHERE m.student_id = p_profil AND m.left_at IS NULL AND g.ended_at IS NULL), false);
$$;
REVOKE ALL ON FUNCTION private.sans_paiement(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.cl_adhesion_facturable(p_profil uuid, p_mois date)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT NOT private.sans_paiement(p_profil) AND EXISTS (
    SELECT 1 FROM public.groupe_membres m
      JOIN public.groupes g ON g.id = m.groupe_id
     WHERE m.student_id = p_profil
       AND m.joined_at < (p_mois + interval '1 month')
       AND (m.left_at IS NULL OR m.left_at >= p_mois)
       AND (g.ended_at IS NULL OR g.ended_at >= p_mois)
       AND NOT private.cl_attend_premier_enseignant(g.id));
$$;

CREATE OR REPLACE FUNCTION private.fac_bourse_couvre(p_profil uuid, p_mois date)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.bourses_eleves b
                  WHERE b.profile_id = p_profil AND b.retiree_le IS NULL
                    AND b.pour_mille >= 1000
                    AND b.mois_debut <= p_mois AND b.mois_fin >= p_mois)
      OR private.sans_paiement(p_profil);
$$;

-- Une condition de plus dans trois lectures installees, relues telles qu'elles sont : le texte attendu absent ou en double,
-- la migration s'arrete et rien n'est ecrit a moitie.
CREATE OR REPLACE FUNCTION private.lot1_inserer(p_fonction regprocedure, p_ancre text, p_neuf text)
RETURNS void
LANGUAGE plpgsql SET search_path = ''
AS $$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef(p_fonction);
BEGIN
  IF pg_catalog.strpos(v_def, p_neuf) > 0 THEN
    RETURN;
  END IF;
  IF pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, p_ancre, '')) <> pg_catalog.length(p_ancre) THEN
    RAISE EXCEPTION '% : ancre introuvable ou multiple', p_fonction;
  END IF;
  EXECUTE pg_catalog.replace(v_def, p_ancre, p_neuf);
END;
$$;
REVOKE ALL ON FUNCTION private.lot1_inserer(regprocedure, text, text) FROM PUBLIC, anon, authenticated;

SELECT private.lot1_inserer('private.rch_dette(uuid)'::regprocedure,
  'AND private.pause_mois(p_profil, v_m0) = ''du''  -- PAUSE',
  'AND NOT private.sans_paiement(p_profil)  -- 31/12/2026
     AND private.pause_mois(p_profil, v_m0) = ''du''  -- PAUSE');
SELECT private.lot1_inserer('private.rch_options(uuid)'::regprocedure,
  'IF v_avance_max = 0 THEN',
  'IF v_avance_max = 0 OR private.sans_paiement(p_profil) THEN');
SELECT private.lot1_inserer('private.bf1_finance_profil(uuid)'::regprocedure,
  'IF v_next.id IS NULL AND v_pol.version IS NOT NULL THEN',
  'IF v_next.id IS NULL AND v_pol.version IS NOT NULL AND NOT private.sans_paiement(p_profil) THEN');

CREATE OR REPLACE FUNCTION public.reglages_classe(p_classe uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT coalesce(private.a_capacite('classes.voir'), false) THEN
    RAISE EXCEPTION 'ReglagesClasseNonAutorises' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.groupes g WHERE g.id = p_classe) THEN
    RAISE EXCEPTION 'classe introuvable' USING ERRCODE = 'P0002';
  END IF;
  RETURN (SELECT pg_catalog.jsonb_build_object(
            'alertes', coalesce(r.alertes, true),
            'alertes_par', nullif(pg_catalog.btrim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')), ''),
            'alertes_le', r.alertes_le,
            'paiement', coalesce(r.paiement, true),
            'paiement_par', nullif(pg_catalog.btrim(coalesce(q.first_name, '') || ' ' || coalesce(q.last_name, '')), ''),
            'paiement_le', r.paiement_le)
            FROM (SELECT p_classe AS id) c
            LEFT JOIN public.classes_reglages r ON r.groupe_id = c.id
            LEFT JOIN public.profiles p ON p.id = r.alertes_par
            LEFT JOIN public.profiles q ON q.id = r.paiement_par);
END;
$$;

CREATE OR REPLACE FUNCTION public.regler_paiement_classe(p_classe uuid, p_demande boolean)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_avant boolean;
  v_eleve uuid;
  v_n integer;
  v_annulees integer := 0;
BEGIN
  IF NOT coalesce(private.fac_direction() AND private.a_capacite('classes.gerer'), false) THEN
    RAISE EXCEPTION 'ReglagesClasseNonAutorises' USING ERRCODE = '42501';
  END IF;
  IF p_demande IS NULL THEN
    RAISE EXCEPTION 'valeur absente' USING ERRCODE = '22023';
  END IF;
  PERFORM 1 FROM public.groupes g WHERE g.id = p_classe FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'classe introuvable' USING ERRCODE = 'P0002';
  END IF;
  v_avant := private.classe_paiement(p_classe);
  IF v_avant = p_demande THEN
    RETURN public.reglages_classe(p_classe);
  END IF;
  INSERT INTO public.classes_reglages (groupe_id, paiement, paiement_par, paiement_le)
  VALUES (p_classe, p_demande, auth.uid(), pg_catalog.clock_timestamp())
  ON CONFLICT (groupe_id) DO UPDATE
     SET paiement = EXCLUDED.paiement, paiement_par = EXCLUDED.paiement_par, paiement_le = EXCLUDED.paiement_le;
  IF NOT p_demande THEN
    FOR v_eleve IN SELECT m.student_id FROM public.groupe_membres m
                    WHERE m.groupe_id = p_classe AND m.left_at IS NULL ORDER BY m.student_id LOOP
      CONTINUE WHEN NOT private.sans_paiement(v_eleve);
      -- Le verrou du financement : aucun paiement ne finance ces factures pendant le geste.
      PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || v_eleve::text, 0));
      UPDATE public.factures_mensuelles f
         SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), annulee_par = auth.uid(),
             motif_annulation = 'Le paiement n''est pas demandé pour cette classe.'
       WHERE f.profile_id = v_eleve AND f.statut = 'a_financer' AND f.mois >= private.fac_mois_courant();
      GET DIAGNOSTICS v_n = ROW_COUNT;
      v_annulees := v_annulees + v_n;
      -- Une entree fermee pour une facture qui n'est plus demandee se rouvre tout de suite, par la porte habituelle.
      PERFORM private.fac_retablir_acces(v_eleve, private.fac_aujourdhui());
    END LOOP;
  END IF;
  PERFORM public.log_sensitive_access('classe_paiement_regle', 'groupes', p_classe::text,
    pg_catalog.jsonb_build_object('avant', v_avant, 'apres', p_demande, 'factures_annulees', v_annulees,
      'classe', (SELECT nullif(pg_catalog.btrim(g.libelle), '') FROM public.groupes g WHERE g.id = p_classe)));
  RETURN public.reglages_classe(p_classe);
END;
$$;
REVOKE ALL ON FUNCTION public.regler_paiement_classe(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.regler_paiement_classe(uuid, boolean) TO authenticated, service_role;
