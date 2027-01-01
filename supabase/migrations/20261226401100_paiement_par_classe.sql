-- CLASSE-ET-PAIEMENT C (directeur, 31/12/2026) : l'interrupteur « Paiement demande » de CHAQUE classe, allume par defaut,
-- direction seulement, ecrit au journal. Trois regles (relecture du 01/01/2027) :
--   R1. L'eleve est aujourd'hui dans une classe eteinte : il entre, toujours. Ni facture, ni relance, ni coupure ; une
--       coupure ouverte est levee a l'extinction et au transfert. Une dette d'avant reste au dossier : la direction la lit,
--       elle n'est ni effacee ni demandee.
--   R2. Un mois passe dans une classe eteinte n'est jamais facture, meme si l'eleve en sort ou si la classe se ferme : la
--       regle suit la classe du mois. Une adhesion en classe allumee dans ce mois suffit a le rendre facturable.
--   R3. Rallumer, ou passer dans une classe allumee : trois jours pleins (paiement.delai_jours) avant toute coupure.
-- Une facture deja emise pour un mois sans classe allumee (le mois en cours ou a venir) est annulee avec sa phrase, jamais
-- effacee. Ce qui est deja paye ne bouge pas. Aucun prix ne change : le rang de famille se calcule comme avant.
--
-- LUES PAR : private.cl_adhesion_facturable (R2, la seule porte de l'emission) ; private.fac_bourse_couvre,
-- private.fac_eleve_suspendu, private.fac_retablir_acces et private.fac_traiter_relances (R1 et R3) ; private.rch_dette,
-- private.rch_options, private.rch_explication, public.recharge_beneficiaires et private.bf1_finance_profil (ce que la
-- famille lit et peut payer) ; public.fiche_eleve_direction (ce que la direction lit).
-- Sans classe eteinte, tout est comme avant. Depend de 20261226401000 (public.classes_reglages) et du lot paiement
-- (20261226400200 a 400430). Rejouable, 0 effacement.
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

-- Depuis quand, et jusqu'a quand, le paiement d'une classe a ete eteint : la facture d'un mois suit la classe de ce mois.
CREATE TABLE IF NOT EXISTS private.classes_paiement_eteint (
  groupe_id uuid NOT NULL REFERENCES public.groupes(id),
  de timestamptz NOT NULL,
  a timestamptz,
  PRIMARY KEY (groupe_id, de)
);
ALTER TABLE private.classes_paiement_eteint ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.classes_paiement_eteint FROM PUBLIC, anon, authenticated;
COMMENT ON TABLE private.classes_paiement_eteint IS
  'Les periodes ou une classe n''a demande aucun paiement. a nul : encore eteinte. Ecrite par public.regler_paiement_classe.';

CREATE OR REPLACE FUNCTION private.classe_paiement_au(p_groupe uuid, p_instant timestamptz)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT NOT EXISTS (SELECT 1 FROM private.classes_paiement_eteint e
                      WHERE e.groupe_id = p_groupe AND e.de <= p_instant AND (e.a IS NULL OR e.a > p_instant));
$$;
REVOKE ALL ON FUNCTION private.classe_paiement_au(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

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

-- R3 : l'instant ou le paiement est redemande a un eleve : sa classe a ete rallumee pendant qu'il y etait, ou il est passe
-- d'une classe eteinte a une classe allumee (sorti sans nouvelle classe : sa sortie). NULL : jamais.
CREATE OR REPLACE FUNCTION private.fac_reprise(p_profil uuid)
RETURNS timestamptz
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH adhesions AS (
    SELECT m.groupe_id, m.joined_at, least(m.left_at, g.ended_at) AS sortie
      FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id WHERE m.student_id = p_profil
  ), rallumee AS (
    SELECT pg_catalog.max(e.a) AS le
      FROM adhesions m JOIN private.classes_paiement_eteint e ON e.groupe_id = m.groupe_id
     WHERE e.a > m.joined_at AND (m.sortie IS NULL OR m.sortie >= e.a)
  ), sortie AS (
    SELECT pg_catalog.max(m.sortie) AS le FROM adhesions m
     WHERE m.sortie IS NOT NULL AND NOT private.classe_paiement_au(m.groupe_id, m.sortie)
  )
  SELECT greatest((SELECT le FROM rallumee),
    (SELECT coalesce((SELECT pg_catalog.min(n.joined_at) FROM adhesions n
                       WHERE n.joined_at >= s.le AND private.classe_paiement_au(n.groupe_id, n.joined_at)), s.le) FROM sortie s));
$$;
REVOKE ALL ON FUNCTION private.fac_reprise(uuid) FROM PUBLIC, anon, authenticated;

-- Les trois jours pleins qui suivent cette reprise courent encore le jour dit.
CREATE OR REPLACE FUNCTION private.fac_reprise_recente(p_profil uuid, p_jour date)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((private.fac_reprise(p_profil) AT TIME ZONE private.bf1_fuseau_comptable())::date
    + coalesce((SELECT (c.value #>> '{}')::integer FROM public.app_config c WHERE c.key = 'paiement.delai_jours'), 3)
    >= p_jour, false);
$$;
REVOKE ALL ON FUNCTION private.fac_reprise_recente(uuid, date) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.cl_adhesion_facturable(p_profil uuid, p_mois date)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.groupe_membres m
      JOIN public.groupes g ON g.id = m.groupe_id
     WHERE m.student_id = p_profil
       AND m.joined_at < (p_mois + interval '1 month')
       AND (m.left_at IS NULL OR m.left_at >= p_mois)
       AND (g.ended_at IS NULL OR g.ended_at >= p_mois)
       AND NOT private.cl_attend_premier_enseignant(g.id)
       -- R2 : la classe demandait un paiement au dernier instant de cette adhesion dans le mois.
       AND private.classe_paiement_au(g.id, least(m.left_at, g.ended_at, pg_catalog.now(),
                                                  (p_mois + interval '1 month') - interval '1 microsecond')));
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

-- R1 : une coupure restee ouverte ne ferme rien tant que la classe ne demande pas de paiement.
CREATE OR REPLACE FUNCTION private.fac_eleve_suspendu(p_profil uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.acces_suspensions_paiement s
                  WHERE s.profile_id = p_profil AND s.retabli_le IS NULL)
     AND NOT private.sans_paiement(p_profil);
$$;

-- Une condition de plus dans des fonctions installees, relues telles qu'elles sont : le texte attendu absent ou en double,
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
  'IF private.pav_ouvert(p_profil) IS NOT NULL THEN  -- PAV',
  'IF private.pav_ouvert(p_profil) IS NOT NULL OR private.sans_paiement(p_profil) THEN  -- PAV ; R1');
SELECT private.lot1_inserer('private.rch_explication(uuid,text)'::regprocedure,
  '''dette'', private.rch_dette(p_profil) - ''totalMineur'',',
  '''dette'', CASE WHEN private.sans_paiement(p_profil)  -- R1 : la famille ne lit rien a payer
      THEN pg_catalog.jsonb_build_object(''total'', private.bf1_montant(0, p_devise),
             ''solde'', private.bf1_montant(private.fac_solde_profil(p_profil), p_devise), ''mois'', ''[]''::jsonb)
      ELSE private.rch_dette(p_profil) - ''totalMineur'' END,');
SELECT private.lot1_inserer('public.recharge_beneficiaires()'::regprocedure,
  '''montantSuggere'', CASE WHEN (private.rch_dette',
  '''montantSuggere'', CASE WHEN NOT private.sans_paiement(x.id) AND (private.rch_dette');
SELECT private.lot1_inserer('private.bf1_finance_profil(uuid)'::regprocedure,
  'IF v_next.id IS NULL AND v_pol.version IS NOT NULL THEN',
  'IF v_next.id IS NULL AND v_pol.version IS NOT NULL AND NOT private.sans_paiement(p_profil) THEN');
SELECT private.lot1_inserer('private.bf1_finance_profil(uuid)'::regprocedure,
  '  IF v_attente > 0 OR private.pav_ouvert(p_profil) IS NOT NULL THEN  -- PAV',
  '  -- R1 : la classe ne demande pas de paiement, la famille ne lit ni manque, ni echeance, ni acces perdu.
  IF v_etat IN (''manque'', ''a_regulariser'', ''expire'', ''finance'') AND private.sans_paiement(p_profil) THEN
    v_etat := ''finance''; v_manque := NULL; v_debit := NULL; v_conservation := NULL;
    IF v_cur.statut IS DISTINCT FROM ''financee'' THEN
      v_lignes := ''[]''::jsonb; v_mensualite := 0;
    END IF;
  END IF;
  IF v_attente > 0 OR private.pav_ouvert(p_profil) IS NOT NULL THEN  -- PAV');
-- La coupure se leve, sans dire « le paiement est recu » : il ne l'est pas.
SELECT private.lot1_inserer('private.fac_retablir_acces(uuid,date)'::regprocedure,
  'SELECT CASE WHEN f.statut <> ''a_financer'' THEN f.statut',
  'SELECT CASE WHEN private.sans_paiement(p_profil) THEN ''eteint''  -- R1
              WHEN f.statut <> ''a_financer'' THEN f.statut');
SELECT private.lot1_inserer('private.fac_retablir_acces(uuid,date)'::regprocedure,
  'CASE WHEN v_statut = ''a_verifier'' THEN 0  -- PAV',
  'CASE WHEN v_statut IN (''a_verifier'', ''eteint'') THEN 0  -- PAV ; R1');
SELECT private.lot1_inserer('private.fac_traiter_relances(date)'::regprocedure,
  'OR private.pav_ni_coupure(f.id, p_jour)  -- PAV',
  'OR private.pav_ni_coupure(f.id, p_jour)  -- PAV
         OR private.fac_reprise_recente(f.profile_id, p_jour)  -- R3');
-- La direction lit la verite : la dette d'avant reste au dossier.
SELECT private.lot1_inserer('public.fiche_eleve_direction(uuid)'::regprocedure,
  '''deja_paye'', private.fac_deja_paye(p_eleve_id),',
  '''deja_paye'', private.fac_deja_paye(p_eleve_id),
      ''paiement_eteint'', CASE WHEN private.sans_paiement(p_eleve_id)
        THEN pg_catalog.jsonb_build_object(''reste'', private.rch_dette(p_eleve_id) -> ''total'') END,');

-- R1, pour un eleve dont la classe ne demande pas de paiement : les factures a payer d'un mois sans classe allumee (en cours
-- ou a venir) sont annulees avec leur phrase, la coupure est levee. Rend le nombre de factures annulees.
CREATE OR REPLACE FUNCTION private.fac_eteindre_eleve(p_eleve uuid, p_par uuid)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_n integer;
BEGIN
  IF NOT private.sans_paiement(p_eleve) THEN
    RETURN 0;
  END IF;
  -- Le verrou du financement : aucun paiement ne finance ces factures pendant le geste.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_eleve::text, 0));
  UPDATE public.factures_mensuelles f
     SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), annulee_par = p_par,
         motif_annulation = 'Le paiement n''est pas demandé pour cette classe.'
   WHERE f.profile_id = p_eleve AND f.statut = 'a_financer' AND f.mois >= private.fac_mois_courant()
     AND NOT private.cl_adhesion_facturable(p_eleve, f.mois);
  GET DIAGNOSTICS v_n = ROW_COUNT;
  PERFORM private.fac_retablir_acces(p_eleve, private.fac_aujourdhui());
  RETURN v_n;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_eteindre_eleve(uuid, uuid) FROM PUBLIC, anon, authenticated;

-- R3, le paiement est redemande a l'instant : une dette deja ecrite se dit une fois a la famille (les trois jours partent de
-- la) ; le reste suit l'emission du matin. Rien quand une famille a ete prevenue dans la journee.
CREATE OR REPLACE FUNCTION private.fac_reprendre_eleve(p_eleve uuid)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF coalesce(private.fac_reprise(p_eleve) < pg_catalog.now(), true)
     OR private.sans_paiement(p_eleve) OR private.rch_etat(p_eleve) <> 'en_classe'
     OR private.fac_etat_paiement(p_eleve) <> 'a_payer' OR private.fac_paiement_en_attente(p_eleve)
     OR private.pav_ouvert(p_eleve) IS NOT NULL
     OR NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                     WHERE f.profile_id = p_eleve AND f.statut = 'a_financer' AND f.mois <= private.fac_mois_courant()
                       AND NOT (private.pause_dette(f.id, private.fac_aujourdhui())).en_pause
                       AND private.fac_manque_jusqu_a(p_eleve, f.mois) >= private.rch_minimum_carte())
     OR EXISTS (SELECT 1 FROM private.fac_destinataires_paiement(p_eleve) d
                  JOIN public.notifications n ON n.destinataire = d.destinataire
                 WHERE n.evenement = 'paiement_relance' AND n.cree_le > pg_catalog.clock_timestamp() - interval '20 hours') THEN
    RETURN;
  END IF;
  PERFORM private.fac_notifier_paiement(p_eleve, 'paiement_relance', pg_catalog.jsonb_build_object('jours_avant', 0));
END;
$$;
REVOKE ALL ON FUNCTION private.fac_reprendre_eleve(uuid) FROM PUBLIC, anon, authenticated;

-- Un eleve entre dans une classe ou en sort : les memes regles. Rien a faire tant qu'aucune classe n'a ete eteinte.
-- L'affectation ne depend jamais de l'argent : un echec se lit au journal du serveur.
CREATE OR REPLACE FUNCTION private.fac_suivre_classe()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.classes_paiement_eteint) THEN
    RETURN NULL;
  END IF;
  BEGIN
    IF private.sans_paiement(NEW.student_id) THEN
      PERFORM private.fac_eteindre_eleve(NEW.student_id, auth.uid());
    ELSE
      PERFORM private.fac_reprendre_eleve(NEW.student_id);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'paiement de % non suivi apres un changement de classe : %', NEW.student_id, SQLERRM;
  END;
  RETURN NULL;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_suivre_classe() FROM PUBLIC, anon, authenticated;
-- « z_ » : apres la demande du premier paiement.
CREATE OR REPLACE TRIGGER z_fac_suivre_classe AFTER INSERT OR UPDATE OF left_at ON public.groupe_membres
  FOR EACH ROW EXECUTE FUNCTION private.fac_suivre_classe();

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
  IF p_demande THEN
    UPDATE private.classes_paiement_eteint SET a = pg_catalog.now() WHERE groupe_id = p_classe AND a IS NULL;
  ELSE
    INSERT INTO private.classes_paiement_eteint (groupe_id, de) VALUES (p_classe, pg_catalog.now())
    ON CONFLICT (groupe_id, de) DO UPDATE SET a = NULL;
  END IF;
  FOR v_eleve IN SELECT m.student_id FROM public.groupe_membres m
                  WHERE m.groupe_id = p_classe AND m.left_at IS NULL ORDER BY m.student_id LOOP
    IF p_demande THEN
      PERFORM private.fac_reprendre_eleve(v_eleve);
    ELSE
      v_annulees := v_annulees + private.fac_eteindre_eleve(v_eleve, auth.uid());
    END IF;
  END LOOP;
  PERFORM public.log_sensitive_access('classe_paiement_regle', 'groupes', p_classe::text,
    pg_catalog.jsonb_build_object('avant', v_avant, 'apres', p_demande, 'factures_annulees', v_annulees,
      'classe', (SELECT nullif(pg_catalog.btrim(g.libelle), '') FROM public.groupes g WHERE g.id = p_classe)));
  RETURN public.reglages_classe(p_classe);
END;
$$;
REVOKE ALL ON FUNCTION public.regler_paiement_classe(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.regler_paiement_classe(uuid, boolean) TO authenticated, service_role;
