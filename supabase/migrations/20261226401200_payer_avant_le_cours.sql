-- CLASSE-ET-PAIEMENT B (directeur, 31/12/2026 : « j'ai affecte de vrais eleves [...] le systeme devrait leur imposer de payer
-- avant la suite. C'est peut-etre impose, mais l'interface ne le dit pas »). Sources : DECISION-TARIFS (moment du premier
-- paiement, 3 jours), STRATEGIE-PAIEMENT D5 et D6.
--   1. Ce qui reste a payer, en une seule lecture pour l'accueil, la page de la classe et l'entree de la salle
--      (public.paiements_attendus) : combien, quel mois, jusqu'a quand, et si l'entree est fermee.
--   2. La direction lit, dans la classe, qui doit encore payer (public.paiements_classe_direction).
--   3. L'entree refusee par le serveur se dit aussi a l'ecran (private.fac_acces_json ne lisait que la suspension).
--   4. Le jour ou la direction allume `paiement.premier_avant_cours` : personne n'est coupe d'un coup. Le delai se compte
--      depuis la facture OU depuis l'allumage, le plus tard des deux ; chaque eleve deja en classe qui n'a jamais paye est
--      prevenu une fois. Le reglage n'est PAS allume ici.
-- Depend de 20261226401100. Rejouable, 0 effacement.
SET LOCAL lock_timeout = '5s';

CREATE OR REPLACE FUNCTION private.fac_premier_exige()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((SELECT c.value = 'true'::jsonb FROM public.app_config c
                    WHERE c.key = 'paiement.premier_avant_cours'), false);
$$;
REVOKE ALL ON FUNCTION private.fac_premier_exige() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.fac_delai_jours()
RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((SELECT (c.value #>> '{}')::integer FROM public.app_config c WHERE c.key = 'paiement.delai_jours'), 3);
$$;
REVOKE ALL ON FUNCTION private.fac_delai_jours() FROM PUBLIC, anon, authenticated;

-- L'instant ou le delai d'une facture finit : depuis son emission, jamais avant l'allumage du reglage ni avant que le
-- paiement soit redemande (classe rallumee, ou passage dans une classe allumee).
CREATE OR REPLACE FUNCTION private.fac_premier_limite(p_eleve uuid, p_emise_le timestamptz)
RETURNS timestamptz
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT greatest(p_emise_le, (SELECT (c.value #>> '{}')::timestamptz FROM public.app_config c
                                WHERE c.key = 'paiement.premier_avant_cours_depuis'),
                  private.fac_reprise(p_eleve))
         + pg_catalog.make_interval(days => private.fac_delai_jours());
$$;
REVOKE ALL ON FUNCTION private.fac_premier_limite(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.fac_etat_paiement(p_profil uuid)
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT CASE
    WHEN private.sans_paiement(p_profil) THEN 'exonere'  -- R1 : la classe ne demande pas de paiement
    WHEN private.fac_eleve_suspendu(p_profil) THEN 'en_retard'
    WHEN private.fac_premier_exige()
         AND NOT private.fac_deja_paye(p_profil)
         AND NOT private.fac_bourse_couvre(p_profil, private.fac_mois_courant())
         AND EXISTS (SELECT 1 FROM public.factures_mensuelles f
                      WHERE f.profile_id = p_profil AND f.statut = 'a_financer' AND f.total_mineur > 0
                        AND f.mois <= private.fac_mois_courant()  -- S1b : premier paiement
                        AND private.fac_manque_jusqu_a(p_profil, f.mois) >= private.rch_minimum_carte()
                        AND NOT private.pav_ni_coupure(f.id, private.fac_aujourdhui())  -- PAV
                        AND NOT private.pause_ni_retard(f.id)  -- PAUSE
                        AND private.fac_premier_limite(p_profil, f.emise_le) < pg_catalog.clock_timestamp())
      THEN 'en_retard'
    WHEN private.fac_bourse_couvre(p_profil, private.fac_mois_courant()) THEN 'exonere'
    WHEN EXISTS (SELECT 1 FROM public.factures_mensuelles f
                  WHERE f.profile_id = p_profil AND f.statut = 'a_financer' AND f.total_mineur > 0)
         AND private.fac_reste_a_payer(p_profil) >= private.rch_minimum_carte()  -- S1b
      THEN 'a_payer'
    WHEN private.fac_deja_paye(p_profil) THEN 'paye'
    ELSE 'a_payer'
  END;
$$;

-- Demander le premier paiement d'un eleve qui n'a jamais paye : la facture du mois, puis un seul avis. A l'entree en classe
-- (une facture neuve), et a l'allumage du reglage (p_deja_emise : la facture existait deja).
CREATE OR REPLACE FUNCTION private.fac_demander_premier(p_eleve uuid, p_deja_emise boolean DEFAULT false)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_neuve boolean;
BEGIN
  IF private.fac_deja_paye(p_eleve)
     OR private.fac_bourse_couvre(p_eleve, private.fac_mois_courant()) THEN
    RETURN false;
  END IF;
  v_neuve := private.fac_emettre_facture(p_eleve, private.fac_mois_courant(), NULL);
  IF NOT v_neuve AND NOT p_deja_emise THEN
    RETURN false;
  END IF;
  PERFORM private.fac_financer_profil(p_eleve);
  IF private.fac_etat_paiement(p_eleve) <> 'a_payer'
     OR private.fac_paiement_en_attente(p_eleve)
     OR private.pause_mois(p_eleve, private.fac_mois_courant()) <> 'du'
     OR private.fac_reste_a_payer(p_eleve) < private.rch_minimum_carte()  -- S1c
     OR NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f
                     WHERE f.profile_id = p_eleve AND f.statut = 'a_financer' AND f.total_mineur > 0)
     -- Un paiement verifie a deja sa date limite, dite a la famille.
     OR EXISTS (SELECT 1 FROM public.factures_mensuelles f
                 WHERE f.profile_id = p_eleve AND f.statut = 'a_financer' AND private.pav_ni_coupure(f.id, private.fac_aujourdhui()))
     -- A l'allumage, l'avis ne nomme personne : une famille prevenue dans la journee n'en recoit pas un second (freres et
     -- soeurs, reglage rallume).
     OR (p_deja_emise AND EXISTS (SELECT 1 FROM private.fac_destinataires_paiement(p_eleve) d
                  JOIN public.notifications n ON n.destinataire = d.destinataire
                 WHERE n.evenement = 'paiement_relance' AND n.cree_le > pg_catalog.clock_timestamp() - interval '20 hours')) THEN
    RETURN false;
  END IF;
  PERFORM private.fac_notifier_paiement(p_eleve, 'paiement_relance',
    pg_catalog.jsonb_build_object('premier', true,
      'remboursement_jours', (private.fac_politique_au(private.fac_mois_courant())).remboursement_delai_jours,
      'delai_jours', private.fac_delai_jours()));
  -- H1-TER (18/12/2026) : cet avis est l'avis d'echeance (jours_avant 0) : la tache du matin n'en
  -- envoie pas un second et la grace se compte depuis lui.
  INSERT INTO public.relances_paiement (facture_id, profile_id, action, jours_avant, jour)
  SELECT f.id, f.profile_id, 'relance', 0, private.fac_aujourdhui()
    FROM public.factures_mensuelles f
   WHERE f.profile_id = p_eleve AND f.statut = 'a_financer' AND f.total_mineur > 0
     AND f.mois <= private.fac_aujourdhui()
  ON CONFLICT (facture_id, jours_avant) WHERE action = 'relance' DO NOTHING;
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_demander_premier(uuid, boolean) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.fac_premier_paiement_a_l_entree()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NEW.left_at IS NOT NULL OR NOT private.fac_premier_exige() THEN
    RETURN NEW;
  END IF;
  BEGIN
    PERFORM private.fac_demander_premier(NEW.student_id);
  EXCEPTION WHEN OTHERS THEN
    -- L'affectation ne depend jamais de l'argent ; la tache du matin rattrape. L'echec se lit au journal du serveur.
    RAISE WARNING 'premier paiement de % non demande : %', NEW.student_id, SQLERRM;
  END;
  RETURN NEW;
END;
$$;

-- L'allumage du reglage : sa date d'abord (le delai part d'elle), puis un avis a chaque eleve en classe qui n'a jamais paye.
CREATE OR REPLACE FUNCTION private.fac_premier_allumage()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_eleve uuid;
  v_n integer := 0;
  v_echecs integer := 0;
BEGIN
  IF NEW.value IS DISTINCT FROM 'true'::jsonb OR (TG_OP = 'UPDATE' AND OLD.value = 'true'::jsonb) THEN
    RETURN NULL;
  END IF;
  INSERT INTO public.app_config (key, value, updated_by, updated_at)
  VALUES ('paiement.premier_avant_cours_depuis', pg_catalog.to_jsonb(pg_catalog.clock_timestamp()), NEW.updated_by, pg_catalog.now())
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_by = EXCLUDED.updated_by, updated_at = EXCLUDED.updated_at;
  FOR v_eleve IN SELECT DISTINCT m.student_id
                   FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
                  WHERE m.left_at IS NULL AND g.ended_at IS NULL ORDER BY 1 LOOP
    BEGIN
      IF private.fac_demander_premier(v_eleve, true) THEN
        v_n := v_n + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_echecs := v_echecs + 1;
      RAISE WARNING 'premier paiement de % non demande : %', v_eleve, SQLERRM;
    END;
  END LOOP;
  PERFORM public.log_sensitive_access('premier_paiement_allume', 'app_config', NEW.key,
    pg_catalog.jsonb_build_object('prevenus', v_n, 'echecs', v_echecs, 'delai_jours', private.fac_delai_jours()));
  RETURN NULL;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_premier_allumage() FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE TRIGGER fac_premier_allumage AFTER INSERT OR UPDATE OF value ON public.app_config
  FOR EACH ROW WHEN (NEW.key = 'paiement.premier_avant_cours') EXECUTE FUNCTION private.fac_premier_allumage();

-- L'acces que lisent la famille, l'adulte et l'enfant : ferme aussi quand le premier paiement manque passe le delai, comme
-- la porte de la salle (private.acces_paye). L'enfant n'en lit que « ferme », jamais la cause.
CREATE OR REPLACE FUNCTION private.fac_acces_json(p_profil uuid, p_avec_cause boolean, p_gere_son_acces boolean)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object(
    'eleveId', pr.id,
    'prenom', pr.first_name,
    'finAcces', CASE WHEN pr.access_until IS NULL THEN NULL
                     ELSE pg_catalog.to_char(pr.access_until AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') END,
    'seancesPayantesOuvertes', CASE WHEN x.ferme THEN false ELSE NULL END,
    'place', CASE WHEN x.ferme AND p_avec_cause THEN 'suspendu_paiement' ELSE NULL END,
    'datePlace', CASE WHEN x.ferme AND s.id IS NOT NULL AND p_avec_cause
                      THEN pg_catalog.to_char(s.jour, 'YYYY-MM-DD') ELSE NULL END,
    'gereSonAcces', p_gere_son_acces)
    FROM public.profiles pr
    LEFT JOIN public.acces_suspensions_paiement s ON s.profile_id = pr.id AND s.retabli_le IS NULL
    CROSS JOIN LATERAL (SELECT NOT private.acces_paye(pr.id) AS ferme) x
   WHERE pr.id = p_profil AND pr.deleted_at IS NULL;
$$;

-- Ce que le payeur doit encore, par eleve en classe. Vide : rien a demander. Jamais lu par un enfant ni par le second adulte.
CREATE OR REPLACE FUNCTION public.paiements_attendus()
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT private.bf1_est_titulaire() THEN
    RAISE EXCEPTION 'paiements reserves au titulaire du foyer' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'eleveId', e.id, 'prenom', e.first_name,
             'montant', d.dette -> 'total',
             'mois', (SELECT coalesce(pg_catalog.jsonb_agg(m.j -> 'mois' ORDER BY m.j ->> 'mois'), '[]'::jsonb)
                        FROM pg_catalog.jsonb_array_elements(d.dette -> 'mois') AS m(j)),
             'limite', CASE WHEN private.fac_premier_exige() AND NOT private.fac_deja_paye(e.id) THEN
                         -- Une date a venir seulement : ni une date passee, ni celle d'une facture pas encore emise.
                         (SELECT pg_catalog.to_char(l.fin AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
                            FROM (SELECT private.fac_premier_limite(e.id, pg_catalog.min(f.emise_le)) AS fin
                                    FROM public.factures_mensuelles f
                                   WHERE f.profile_id = e.id AND f.statut = 'a_financer' AND f.total_mineur > 0
                                  HAVING pg_catalog.count(*) > 0) l
                           WHERE l.fin > pg_catalog.clock_timestamp()) END,
             'ferme', NOT private.acces_paye(e.id))
           ORDER BY pg_catalog.lower(e.first_name), e.id)
      FROM public.profiles e
      JOIN public.student_profiles sp ON sp.profile_id = e.id AND sp.deleted_at IS NULL
      CROSS JOIN LATERAL (SELECT private.rch_dette(e.id) AS dette) d
     WHERE e.household_id = public.app_household_id() AND e.deleted_at IS NULL
       AND private.rch_etat(e.id) = 'en_classe'
       AND (d.dette ->> 'totalMineur')::bigint >= private.rch_minimum_carte()
       AND NOT private.fac_paiement_en_attente(e.id)
       AND NOT private.fac_bourse_couvre(e.id, private.fac_mois_courant())), '[]'::jsonb);
END;
$$;
REVOKE ALL ON FUNCTION public.paiements_attendus() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.paiements_attendus() TO authenticated, service_role;

-- La direction, dans la classe : ou en est le paiement de chaque eleve.
CREATE OR REPLACE FUNCTION public.paiements_classe_direction(p_classe uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT private.fac_direction() THEN
    RAISE EXCEPTION 'paiements de la classe reserves a la direction' USING ERRCODE = '42501';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'eleveId', m.student_id, 'prenom', p.first_name,
             'etat', CASE WHEN private.fac_paiement_en_attente(m.student_id) THEN 'en_confirmation'
                          -- Rien a payer (premiere facture nulle) : jamais « 0 $ a payer ».
                          -- Aucune facture encore (classe sans enseignant) : ni « a jour », ni « a payer ».
                          WHEN x.etat = 'a_payer' AND (x.dette ->> 'totalMineur')::bigint < private.rch_minimum_carte()
                            THEN CASE WHEN EXISTS (SELECT 1 FROM public.factures_mensuelles f
                                                    WHERE f.profile_id = m.student_id AND f.statut <> 'annulee')
                                      THEN 'paye' ELSE 'pas_encore' END
                          ELSE x.etat END,
             -- Paiement eteint : ce montant est une dette d'avant, gardee au dossier, demandee a personne.
             'eteint', private.sans_paiement(m.student_id),
             'montant', x.dette -> 'total')
           ORDER BY pg_catalog.lower(p.first_name), m.student_id)
      FROM public.groupe_membres m
      JOIN public.profiles p ON p.id = m.student_id AND p.deleted_at IS NULL
      CROSS JOIN LATERAL (SELECT private.fac_etat_paiement(m.student_id) AS etat, private.rch_dette(m.student_id) AS dette) x
     WHERE m.groupe_id = p_classe AND m.left_at IS NULL), '[]'::jsonb);
END;
$$;
REVOKE ALL ON FUNCTION public.paiements_classe_direction(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.paiements_classe_direction(uuid) TO authenticated, service_role;
