-- PAYER DES LE PLACEMENT (directeur, 01/01/2027 : « lors de la creation de la classe, que le systeme demande le paiement
-- directement » ; « cote admin, on a la possibilite d'affecter directement sans attendre le paiement »).
-- Tout depend de paiement.premier_avant_cours, eteint a l'installation : eteint, rien ne change. Allume :
--   1. Un eleve place dans une classe, avec ou sans enseignant, a sa facture tout de suite. A8 (20261210208100 : aucune
--      facture tant que la classe attend son premier enseignant) est caduque. L'affectation d'un enseignant n'attend
--      jamais un paiement : aucune fonction d'affectation ni de creation n'est touchee.
--   2. Un seul avis au payeur : la classe, ses jours et ses heures chez lui, la somme, la date limite. Les avis
--      « classe confirmee » de la meme operation ne partent pas en plus. L'enfant, lui, ne lit rien de l'argent.
--   3. Plus aucun creneau ce mois-ci : c'est le mois suivant qui est demande.
--   4. Tant que la classe attend son premier enseignant : rien ne se ferme, et un seul mois est demande.
--   5. Les cours non donnes faute d'enseignant ne sont pas a la charge de la famille : a l'affectation, la facture nee
--      pendant l'attente est refaite depuis ce jour. Payee, l'ecart reste au solde de l'eleve (le geste de la pause,
--      private.pause_recaler) ; rien ne repart sur la carte. Forme arretee par le pilote, a confirmer par le directeur.
--   6. Un ancien mois impaye ou aucun cours n'a ete donne n'est pas reclame par l'allumage : compte au journal.
-- Rejouable, 0 effacement. Depend de 20261226401100 et 401200.
SET LOCAL lock_timeout = '5s';

-- Les factures nees pendant l'attente du premier enseignant : les seules que l'affectation peut refaire.
CREATE TABLE IF NOT EXISTS private.factures_en_attente_enseignant (
  facture_id uuid PRIMARY KEY REFERENCES public.factures_mensuelles(id),
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
ALTER TABLE private.factures_en_attente_enseignant ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.factures_en_attente_enseignant FROM PUBLIC, anon, authenticated;
COMMENT ON TABLE private.factures_en_attente_enseignant IS
  'Factures emises pendant que la classe de l''eleve attendait son premier enseignant. Ecrite par private.fac_emettre_facture, lue par private.fac_refaire_apres_attente.';

-- Toutes les classes actuelles de l'eleve attendent leur premier enseignant.
CREATE OR REPLACE FUNCTION private.cl_eleve_attend(p_eleve uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce((SELECT pg_catalog.bool_and(private.cl_attend_premier_enseignant(g.id))
                     FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
                    WHERE m.student_id = p_eleve AND m.left_at IS NULL AND g.ended_at IS NULL), false);
$$;
REVOKE ALL ON FUNCTION private.cl_eleve_attend(uuid) FROM PUBLIC, anon, authenticated;

-- La meme chose, reglage allume : le paiement est demande, rien ne se ferme encore.
CREATE OR REPLACE FUNCTION private.fac_attend_cours(p_eleve uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT private.fac_premier_exige() AND private.cl_eleve_attend(p_eleve) $$;
REVOKE ALL ON FUNCTION private.fac_attend_cours(uuid) FROM PUBLIC, anon, authenticated;

-- Annuler une facture, payee ou non : payee, la somme revient d'abord au solde de l'eleve (comme private.pause_recaler).
CREATE OR REPLACE FUNCTION private.fac_annuler_attente(p_facture uuid, p_motif text)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  f public.factures_mensuelles;
  v_w public.wallets;
BEGIN
  SELECT * INTO f FROM public.factures_mensuelles x WHERE x.id = p_facture AND x.statut <> 'annulee' FOR UPDATE;
  IF NOT FOUND THEN
    RETURN;
  END IF;
  IF f.statut = 'financee' THEN
    IF f.debit_entry_id IS NOT NULL THEN
      v_w := private.fac_portefeuille(f.household_id, f.devise);
      INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id)
      VALUES (v_w.id, f.total_mineur, f.devise, 'adjustment', f.id, f.profile_id);
    END IF;
    PERFORM pg_catalog.set_config('fac.reouverture', 'on', true);
    UPDATE public.factures_mensuelles SET statut = 'a_financer', financee_le = NULL, debit_entry_id = NULL WHERE id = f.id;
    PERFORM pg_catalog.set_config('fac.reouverture', '', true);
  END IF;
  UPDATE public.factures_mensuelles
     SET statut = 'annulee', annulee_le = pg_catalog.clock_timestamp(), motif_annulation = p_motif
   WHERE id = f.id;
  PERFORM public.log_sensitive_access('facture_attente_enseignant_refaite', 'factures_mensuelles', f.id::text,
    pg_catalog.jsonb_build_object('profile_id', f.profile_id, 'mois', f.mois, 'montant_mineur', f.total_mineur,
      'rendu_au_solde_mineur', CASE WHEN f.debit_entry_id IS NULL THEN 0 ELSE f.total_mineur END));
END;
$$;
REVOKE ALL ON FUNCTION private.fac_annuler_attente(uuid, text) FROM PUBLIC, anon, authenticated;

-- Le mois courant ; plus aucun creneau ce mois-ci, le mois suivant.
CREATE OR REPLACE FUNCTION private.fac_emettre_a_demander(p_eleve uuid)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_suivant date := (private.fac_mois_courant() + interval '1 month')::date;
  v_neuve boolean := private.fac_emettre_facture(p_eleve, private.fac_mois_courant(), NULL);
BEGIN
  IF EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = p_eleve AND f.statut <> 'annulee'
                AND f.mois = private.fac_mois_courant() AND f.total_mineur = 0 AND f.lignes @> '[{"nature":"prorata"}]'::pg_catalog.jsonb)
     AND (private.fac_politique_au(v_suivant)).version IS NOT NULL THEN
    v_neuve := private.fac_emettre_facture(p_eleve, v_suivant, NULL) OR v_neuve;
  END IF;
  RETURN v_neuve;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_emettre_a_demander(uuid) FROM PUBLIC, anon, authenticated;

-- L'eleve n'attend plus (enseignant affecte, ou passage dans une classe qui en a un) : ses factures nees pendant l'attente
-- sont refaites depuis ce jour. Une facture annulee ne l'est qu'une fois et la nouvelle n'est pas notee : rejouer ne
-- credite rien de plus. Jamais plus que ce qui a paye ce mois ; un acces offert (facture a 0) ne rend rien.
CREATE OR REPLACE FUNCTION private.fac_refaire_apres_attente(p_eleve uuid)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_m0 date := private.fac_mois_courant();
  v_p public.politiques_commerciales;
  f public.factures_mensuelles;
  v_cible bigint;
  v_n integer := 0;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
                  WHERE x.profile_id = p_eleve AND x.statut <> 'annulee' AND x.mois <= v_m0)
     OR private.cl_eleve_attend(p_eleve) OR (private.fac_adhesion(p_eleve, v_m0)).id IS NULL THEN
    RETURN 0;
  END IF;
  -- Les memes verrous que l'emission, dans le meme ordre : le foyer, puis l'argent de l'eleve.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('facturation:' || pr.household_id::text || ':' || v_m0::text, 0))
     FROM public.profiles pr WHERE pr.id = p_eleve;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_eleve::text, 0));
  FOR f IN SELECT x.* FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
            WHERE x.profile_id = p_eleve AND x.statut <> 'annulee' AND x.mois <= v_m0 ORDER BY x.mois LOOP
    v_cible := 0;
    IF f.mois = v_m0 THEN
      v_p := private.fac_politique_au(v_m0);
      v_cible := (private.fac_mensualite(p_eleve, v_m0, v_p, f.rang_familial,
        -- Premier mois : aucune autre facture vivante depuis l'entree que celles de l'attente.
        NOT EXISTS (SELECT 1 FROM public.factures_mensuelles y
                     WHERE y.profile_id = p_eleve AND y.statut <> 'annulee' AND y.mois >= private.fac_mois_entree(p_eleve, v_m0)
                       AND NOT EXISTS (SELECT 1 FROM private.factures_en_attente_enseignant b WHERE b.facture_id = y.id)))
        ->> 'total')::bigint;
    END IF;
    IF v_cible >= f.total_mineur AND (f.total_mineur > 0 OR f.mois = v_m0) THEN
      CONTINUE;
    END IF;
    PERFORM private.fac_annuler_attente(f.id, CASE WHEN f.debit_entry_id IS NULL
      THEN 'Les cours commencent plus tard que prévu : ceux d''avant l''arrivée de l''enseignant ne sont pas à payer.'
      ELSE 'Les cours commencent plus tard que prévu : ceux d''avant l''arrivée de l''enseignant ne sont pas à payer. La somme déjà versée reste au solde de l''élève.' END);
    v_n := v_n + 1;
  END LOOP;
  IF v_n > 0 THEN
    PERFORM private.fac_emettre_a_demander(p_eleve);
    PERFORM private.fac_financer_profil(p_eleve);
  END IF;
  RETURN v_n;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_refaire_apres_attente(uuid) FROM PUBLIC, anon, authenticated;

-- Tant que l'eleve attend, un seul mois est demande. Le mois change : un mois d'attente paye sert a la suite, rien de
-- plus n'est demande ; un mois d'attente impaye s'efface devant le nouveau.
CREATE OR REPLACE FUNCTION private.fac_attente_deja_demandee(p_eleve uuid, p_mois date)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_id uuid;
  v_payee boolean;
BEGIN
  IF NOT private.fac_attend_cours(p_eleve) THEN
    RETURN false;
  END IF;
  SELECT pg_catalog.bool_or(x.statut = 'financee') INTO v_payee
    FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
   WHERE x.profile_id = p_eleve AND x.statut <> 'annulee' AND x.total_mineur > 0 AND x.mois < p_mois;
  IF v_payee IS NULL THEN
    RETURN false;
  ELSIF v_payee OR p_mois > private.fac_mois_courant() THEN
    RETURN true;
  END IF;
  FOR v_id IN SELECT x.id FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
               WHERE x.profile_id = p_eleve AND x.statut = 'a_financer' AND x.mois < p_mois LOOP
    PERFORM private.fac_annuler_attente(v_id, 'Aucun cours n''a été donné ce mois-ci : il n''est pas à payer.');
  END LOOP;
  RETURN false;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_attente_deja_demandee(uuid, date) FROM PUBLIC, anon, authenticated;

-- Les anciennes factures impayees d'un mois fini ou aucun cours n'a ete donne a l'eleve. Lecture seule.
CREATE OR REPLACE FUNCTION private.fac_impayes_sans_cours(p_eleve uuid DEFAULT NULL)
RETURNS TABLE (eleve_id uuid, facture_id uuid, mois date, total_mineur bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT f.profile_id, f.id, f.mois, f.total_mineur
    FROM public.factures_mensuelles f
   WHERE (p_eleve IS NULL OR f.profile_id = p_eleve) AND f.statut = 'a_financer' AND f.total_mineur > 0
     AND f.mois < private.fac_mois_courant()
     AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m
                       JOIN public.sessions s ON s.groupe_id = m.groupe_id AND s.deleted_at IS NULL
                      WHERE m.student_id = f.profile_id AND private.fac_seance_tenue(s.status)
                        AND s.started_at >= greatest(f.mois::timestamptz, m.joined_at)
                        AND s.started_at < least((f.mois + interval '1 month')::timestamptz, coalesce(m.left_at, 'infinity')));
$$;
REVOKE ALL ON FUNCTION private.fac_impayes_sans_cours(uuid) FROM PUBLIC, anon, authenticated;

-- 1. A8 caduque des que le reglage est allume.
SELECT private.lot1_inserer('private.cl_adhesion_facturable(uuid,date)'::regprocedure,
  'AND NOT private.cl_attend_premier_enseignant(g.id)',
  'AND (private.fac_premier_exige() OR NOT private.cl_attend_premier_enseignant(g.id))');

-- L'emission : un seul mois pendant l'attente, note ; une facture d'attente a refaire l'est d'abord (rattrapage du matin).
SELECT private.lot1_inserer('private.fac_emettre_facture(uuid,date,uuid)'::regprocedure,
  '     OR NOT private.cl_adhesion_facturable(p_profil, p_mois) THEN
    RETURN false;
  END IF;
',
  '     OR NOT private.cl_adhesion_facturable(p_profil, p_mois) THEN
    RETURN false;
  END IF;
  PERFORM private.fac_refaire_apres_attente(p_profil);  -- 01/01/2027
');
SELECT private.lot1_inserer('private.fac_emettre_facture(uuid,date,uuid)'::regprocedure,
  '  PERFORM private.fac_portefeuille(v_foyer, v_p.devise);
',
  '  IF private.fac_attente_deja_demandee(p_profil, p_mois) THEN  -- 01/01/2027
    RETURN false;
  END IF;
  PERFORM private.fac_portefeuille(v_foyer, v_p.devise);
');
SELECT private.lot1_inserer('private.fac_emettre_facture(uuid,date,uuid)'::regprocedure,
  '          v_calcul -> ''lignes'', (v_calcul ->> ''total'')::bigint, p_par);
',
  '          v_calcul -> ''lignes'', (v_calcul ->> ''total'')::bigint, p_par);
  IF private.fac_attend_cours(p_profil) THEN  -- 01/01/2027
    INSERT INTO private.factures_en_attente_enseignant (facture_id)
    SELECT f.id FROM public.factures_mensuelles f
     WHERE f.profile_id = p_profil AND f.mois = p_mois AND f.statut <> ''annulee'' ON CONFLICT DO NOTHING;
  END IF;
');

-- 4. Pendant l'attente, rien ne se ferme et rien ne le dit.
SELECT private.lot1_inserer('private.fac_etat_paiement(uuid)'::regprocedure,
  '    WHEN private.fac_premier_exige()
         AND NOT private.fac_deja_paye(p_profil)
',
  '    WHEN private.fac_premier_exige()
         AND NOT private.cl_eleve_attend(p_profil)  -- 01/01/2027
         AND NOT private.fac_deja_paye(p_profil)
');
-- La facture refaite a l'arrivee de l'enseignant garde la date limite deja dite a la famille.
SELECT private.lot1_inserer('private.fac_premier_limite(uuid,timestamptz)'::regprocedure,
  'SELECT greatest(p_emise_le, (',
  'SELECT greatest(least(p_emise_le, (SELECT min(x.emise_le)  -- 01/01/2027
                                       FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
                                      WHERE x.profile_id = p_eleve AND x.mois >= private.fac_mois_courant())), (');
SELECT private.lot1_inserer('private.fac_traiter_relances(date)'::regprocedure,
  'OR private.fac_reprise_recente(f.profile_id, p_jour)  -- R3',
  'OR private.fac_reprise_recente(f.profile_id, p_jour)  -- R3
         OR private.fac_attend_cours(f.profile_id)  -- 01/01/2027');
SELECT private.lot1_inserer('public.paiements_attendus()'::regprocedure,
  'AND private.rch_etat(e.id) = ''en_classe''',
  'AND (private.rch_etat(e.id) = ''en_classe'' OR private.fac_attend_cours(e.id))');
-- Le mois d'attente paye n'est pas propose une seconde fois.
SELECT private.lot1_inserer('private.rch_options(uuid)'::regprocedure,
  '    -- Un cours individuel se paie quand l''enseignant est trouve, jamais avec la demande.
',
  '    IF private.fac_attend_cours(p_profil) AND EXISTS (  -- 01/01/2027
         SELECT 1 FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
          WHERE x.profile_id = p_profil AND x.statut = ''financee'' AND x.total_mineur > 0) THEN
      RETURN;
    END IF;
    -- Un cours individuel se paie quand l''enseignant est trouve, jamais avec la demande.
');

-- 2. Ce que dit l'avis unique : la classe, ses jours et ses heures chez la famille, la somme, la date limite.
CREATE OR REPLACE FUNCTION private.fac_premier_params(p_eleve uuid)
RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
    'premier', true, 'portee', 'premier',
    'eleve_id', p.id,
    'eleve_prenom', CASE WHEN sp.student_type = 'minor' THEN nullif(pg_catalog.btrim(p.first_name), '') END,
    'groupe_id', g.id, 'classe', nullif(pg_catalog.btrim(g.libelle), ''),
    'format', CASE WHEN g.format = 'individuel' THEN g.format END,
    'fuseau', h.timezone, 'creneau', c.creneau,
    'montant_mineur', private.fac_reste_a_payer(p.id), 'devise', d.devise,
    'limite_local', CASE WHEN d.emise_le IS NOT NULL THEN pg_catalog.to_char(
      private.fac_premier_limite(p.id, d.emise_le) AT TIME ZONE coalesce(h.timezone, g.timezone_iana, 'UTC'),
      'YYYY-MM-DD"T"HH24:MI:SS') END,
    'attend_enseignant', CASE WHEN g.id IS NOT NULL THEN private.cl_attend_premier_enseignant(g.id) END,
    'remboursement_jours', (private.fac_politique_au(private.fac_mois_courant())).remboursement_delai_jours,
    'delai_jours', private.fac_delai_jours()))
    FROM public.profiles p
    JOIN public.student_profiles sp ON sp.profile_id = p.id
    LEFT JOIN public.households h ON h.id = p.household_id
    LEFT JOIN LATERAL (SELECT x.* FROM public.groupe_membres m JOIN public.groupes x ON x.id = m.groupe_id
                        WHERE m.student_id = p.id AND m.left_at IS NULL AND x.ended_at IS NULL
                        ORDER BY m.joined_at DESC, m.id LIMIT 1) g ON true
    LEFT JOIN LATERAL (
      SELECT pg_catalog.jsonb_build_object(
               'jours', pg_catalog.jsonb_agg(extract(isodow FROM i.local)::int ORDER BY extract(isodow FROM i.local), i.local::time),
               'heures_locales', pg_catalog.jsonb_agg(extract(hour FROM i.local)::int ORDER BY extract(isodow FROM i.local), i.local::time),
               'minutes_locales', pg_catalog.jsonb_agg(extract(minute FROM i.local)::int ORDER BY extract(isodow FROM i.local), i.local::time)) AS creneau
        FROM (SELECT (public.instant_creneau(k.weekday, k.hour_local, g.timezone_iana, 0)
                      + pg_catalog.make_interval(mins => k.minute_local::integer))
                     AT TIME ZONE coalesce(h.timezone, g.timezone_iana) AS local
                FROM public.groupe_creneaux k WHERE k.groupe_id = g.id) i
      HAVING count(*) > 0) c ON true
    LEFT JOIN LATERAL (SELECT min(f.emise_le) AS emise_le, min(f.devise) AS devise FROM public.factures_mensuelles f
                        WHERE f.profile_id = p.id AND f.statut = 'a_financer' AND f.total_mineur > 0) d ON true
   WHERE p.id = p_eleve;
$$;
REVOKE ALL ON FUNCTION private.fac_premier_params(uuid) FROM PUBLIC, anon, authenticated;

-- 3 et l'avis : les deux seules lignes qui changent dans la demande du premier paiement (20261226401200).
SELECT private.lot1_inserer('private.fac_demander_premier(uuid,boolean)'::regprocedure,
  '  v_neuve := private.fac_emettre_facture(p_eleve, private.fac_mois_courant(), NULL);',
  '  v_neuve := private.fac_emettre_a_demander(p_eleve);  -- 01/01/2027');
SELECT private.lot1_inserer('private.fac_demander_premier(uuid,boolean)'::regprocedure,
  '    pg_catalog.jsonb_build_object(''premier'', true,
      ''remboursement_jours'', (private.fac_politique_au(private.fac_mois_courant())).remboursement_delai_jours,
      ''delai_jours'', private.fac_delai_jours()));',
  '    private.fac_premier_params(p_eleve));');

-- L'avis nomme un eleve et sa somme : un frere prevenu dans la journee ne prive plus sa soeur du sien.
SELECT private.lot1_inserer('private.fac_demander_premier(uuid,boolean)'::regprocedure,
  'WHERE n.evenement = ''paiement_relance'' AND n.cree_le >',
  'WHERE n.evenement = ''paiement_relance'' AND coalesce(n.params ->> ''eleve_id'', p_eleve::text) = p_eleve::text AND n.cree_le >');
-- Le rang de famille compte aussi un aine place dans une classe qui attend son enseignant, maintenant qu'elle est facturee.
SELECT private.lot1_inserer('private.fac_rang_inscription(uuid,date)'::regprocedure,
  'AND g.ended_at IS NULL AND g.etat = ''active'')',
  'AND g.ended_at IS NULL AND (g.etat = ''active'' OR private.fac_premier_exige()))');

-- Un seul avis au payeur dans la meme operation : celui du paiement dit deja la classe, les jours et les heures.
CREATE OR REPLACE FUNCTION private.notif_un_seul_avis_classe()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF NOT private.fac_premier_exige() THEN
    RETURN NEW;
  END IF;
  IF EXISTS (SELECT 1 FROM public.notifications n
              WHERE n.destinataire = NEW.destinataire AND n.evenement = 'paiement_relance' AND n.cree_le = pg_catalog.now()
                AND n.params ->> 'portee' = 'premier' AND n.params ? 'groupe_id'
                AND (NOT NEW.params ? 'groupe_id' OR n.params ->> 'groupe_id' = NEW.params ->> 'groupe_id')) THEN
    RETURN NULL;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION private.notif_un_seul_avis_classe() FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE TRIGGER a0_un_seul_avis_classe BEFORE INSERT ON public.notifications
  FOR EACH ROW WHEN (NEW.evenement IN ('classe_validee', 'classe_creee', 'eleve_inscrit', 'classe_changee', 'tout_est_pret',
                                       'enseignant_affecte'))
  EXECUTE FUNCTION private.notif_un_seul_avis_classe();

-- 5. Les deux moments ou l'attente finit : l'enseignant arrive, ou l'eleve passe dans une classe qui en a un.
CREATE OR REPLACE FUNCTION private.cl_noter_affectation_enseignant()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_eleve uuid;
BEGIN
  INSERT INTO private.cl_affectations_enseignant (groupe_id, affecte_le)
  VALUES (NEW.id, pg_catalog.now())
  ON CONFLICT (groupe_id) DO UPDATE SET affecte_le = EXCLUDED.affecte_le;
  FOR v_eleve IN SELECT m.student_id FROM public.groupe_membres m WHERE m.groupe_id = NEW.id AND m.left_at IS NULL ORDER BY 1 LOOP
    BEGIN
      PERFORM private.fac_refaire_apres_attente(v_eleve);
    EXCEPTION WHEN OTHERS THEN
      -- L'affectation ne depend jamais de l'argent ; l'emission du matin refait ce calcul.
      RAISE WARNING 'facture d''attente de % non refaite : %', v_eleve, SQLERRM;
    END;
  END LOOP;
  RETURN NULL;
END;
$$;
SELECT private.lot1_inserer('private.fac_premier_paiement_a_l_entree()'::regprocedure,
  '    PERFORM private.fac_demander_premier(NEW.student_id);',
  '    PERFORM private.fac_refaire_apres_attente(NEW.student_id);  -- 01/01/2027
    PERFORM private.fac_demander_premier(NEW.student_id);');

-- 6. L'allumage ne reclame pas un mois sans cours : l'eleve est laisse a la direction, compte au journal.
SELECT private.lot1_inserer('private.fac_premier_allumage()'::regprocedure,
  '  v_echecs integer := 0;',
  '  v_echecs integer := 0;
  v_sans_cours integer := 0;');
SELECT private.lot1_inserer('private.fac_premier_allumage()'::regprocedure,
  '''echecs'', v_echecs,', '''echecs'', v_echecs, ''sans_cours'', v_sans_cours,');
SELECT private.lot1_inserer('private.fac_premier_allumage()'::regprocedure,
  '    BEGIN
      IF private.fac_demander_premier(v_eleve, true) THEN',
  '    IF EXISTS (SELECT 1 FROM private.fac_impayes_sans_cours(v_eleve)) THEN  -- 01/01/2027
      v_sans_cours := v_sans_cours + 1;
      CONTINUE;
    END IF;
    BEGIN
      IF private.fac_demander_premier(v_eleve, true) THEN');

-- 7. Avant l'allumage : qui sera prevenu, et pour combien. Lecture seule, reglage eteint ; le meme calcul que
-- private.fac_demander_premier, compare a l'allumage reel par scenarios_payer_des_le_placement.sql.
CREATE OR REPLACE FUNCTION private.fac_allumage_apercu()
RETURNS TABLE (eleve_id uuid, montant_mineur bigint, devise text, mois date[], prevenu boolean, cause text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH t AS (
    SELECT private.fac_mois_courant() AS m0, (private.fac_mois_courant() + interval '1 month')::date AS m1
  ), eleves AS (
    SELECT DISTINCT m.student_id AS id FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
     WHERE m.left_at IS NULL AND g.ended_at IS NULL
  ), jamais AS (
    SELECT e.id, t.m0, t.m1, p0 AS pol0, p1 AS pol1,
           -- Le rang qu'aura la facture : les aines deja factures ce mois-ci ou en classe, avec ou sans enseignant.
           CASE WHEN (private.fac_bourse(e.id, t.m0)).id IS NULL THEN 1 + (
             SELECT count(*)::integer FROM public.profiles pr JOIN public.profiles q ON q.household_id = pr.household_id AND q.id <> pr.id
               JOIN public.student_profiles sq ON sq.profile_id = q.id AND sq.deleted_at IS NULL
              WHERE pr.id = e.id AND q.deleted_at IS NULL AND (private.fac_bourse(q.id, t.m0)).id IS NULL
                AND NOT private.fac_en_essai(q.id, p0) AND (q.created_at, q.id) < (pr.created_at, pr.id)
                AND (q.id IN (SELECT x.id FROM eleves x)
                     OR EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = q.id AND f.mois = t.m0
                                   AND f.statut <> 'annulee' AND f.rang_familial IS NOT NULL))) END AS rang,
           (SELECT f FROM public.factures_mensuelles f WHERE f.profile_id = e.id AND f.mois = t.m0 AND f.statut <> 'annulee') AS f0,
           NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = e.id AND f.statut <> 'annulee'
                          AND f.mois >= private.fac_mois_entree(e.id, t.m0)) AS premier,
           private.pause_mois(e.id, t.m0) = 'du' AS du,
           (private.fac_adhesion(e.id, t.m0)).id IS NOT NULL AND NOT private.remb_parti(e.id, t.m0)
             AND NOT private.fac_en_essai(e.id, p0) AS emissible
      FROM eleves e CROSS JOIN t
     CROSS JOIN LATERAL private.fac_politique_au(t.m0) p0 CROSS JOIN LATERAL private.fac_politique_au(t.m1) p1
     WHERE NOT private.fac_deja_paye(e.id) AND NOT private.fac_bourse_couvre(e.id, t.m0)
  ), calcul AS (
    SELECT j.*, CASE WHEN (j.f0).id IS NULL AND j.du AND j.emissible THEN private.fac_mensualite(j.id, j.m0, j.pol0, j.rang, j.premier) END AS neuf
      FROM jamais j
  ), suite AS (
    SELECT c.*, CASE WHEN coalesce((c.f0).total_mineur, (c.neuf ->> 'total')::bigint) = 0
                      AND coalesce((c.f0).lignes, c.neuf -> 'lignes') @> '[{"nature":"prorata"}]'::pg_catalog.jsonb
                      AND (c.pol1).version IS NOT NULL AND private.pause_mois(c.id, c.m1) = 'du' AND NOT private.remb_parti(c.id, c.m1)
                      AND NOT EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = c.id AND f.mois = c.m1 AND f.statut <> 'annulee')
                     THEN (private.fac_mensualite(c.id, c.m1, c.pol1, c.rang, false) ->> 'total')::bigint ELSE 0 END AS suivant
      FROM calcul c
  ), somme AS (
    SELECT s.id, s.du, coalesce(d.devise, (s.pol0).devise) AS devise,
           greatest(coalesce(d.total, 0) + coalesce((s.neuf ->> 'total')::bigint, 0) + s.suivant - private.fac_solde_profil(s.id), 0)::bigint AS montant,
           coalesce(d.mois, '{}'::date[]) || CASE WHEN coalesce((s.neuf ->> 'total')::bigint, 0) > 0 THEN ARRAY[s.m0] ELSE '{}'::date[] END
             || CASE WHEN s.suivant > 0 THEN ARRAY[s.m1] ELSE '{}'::date[] END AS mois
      FROM suite s
      LEFT JOIN LATERAL (SELECT sum(f.total_mineur) AS total, min(f.devise) AS devise, pg_catalog.array_agg(f.mois ORDER BY f.mois) AS mois
                           FROM public.factures_mensuelles f WHERE f.profile_id = s.id AND f.statut = 'a_financer' AND f.total_mineur > 0) d ON true
  ), dit AS (
    SELECT s.*, CASE
        WHEN EXISTS (SELECT 1 FROM private.fac_impayes_sans_cours(s.id)) THEN 'ancien mois sans cours, a regler par la direction'
        WHEN NOT s.du THEN 'en pause'
        WHEN private.fac_eleve_suspendu(s.id) THEN 'acces deja suspendu'
        WHEN private.fac_paiement_en_attente(s.id) THEN 'paiement en cours'
        WHEN s.montant < private.rch_minimum_carte() THEN 'rien a payer'
        WHEN EXISTS (SELECT 1 FROM public.factures_mensuelles f WHERE f.profile_id = s.id AND f.statut = 'a_financer'
                        AND private.pav_ni_coupure(f.id, private.fac_aujourdhui())) THEN 'paiement verifie, date deja dite'
        WHEN NOT EXISTS (SELECT 1 FROM private.fac_destinataires_paiement(s.id)) THEN 'aucun payeur'
        WHEN EXISTS (SELECT 1 FROM private.fac_destinataires_paiement(s.id) x JOIN public.notifications n ON n.destinataire = x.destinataire
                      WHERE n.evenement = 'paiement_relance' AND coalesce(n.params ->> 'eleve_id', s.id::text) = s.id::text
                        AND n.cree_le > pg_catalog.clock_timestamp() - interval '20 hours') THEN 'deja prevenu dans la journee' END AS pourquoi
      FROM somme s)
  SELECT d.id, d.montant, d.devise, d.mois, d.pourquoi IS NULL, d.pourquoi FROM dit d ORDER BY d.pourquoi IS NOT NULL, d.id;
$$;
REVOKE ALL ON FUNCTION private.fac_allumage_apercu() FROM PUBLIC, anon, authenticated;
