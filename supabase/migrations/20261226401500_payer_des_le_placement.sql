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
--      Le meme credit vaut pour un eleve deja a jour qui passe dans une classe sans enseignant.
--   6. Un mois impaye d'avant l'allumage ou aucun cours n'a ete donne est mis de cote : ni avis, ni total, ni porte
--      fermee, et un paiement ne le regle pas a la place du mois en cours. Compte au journal, la direction decide.
--   7. Une classe fermee ou quittee avant son premier cours : ce qui n'etait pas paye n'est plus demande.
-- Une facture notee en attente reste protegee meme si le reglage est eteint ensuite.
-- Rejouable, 0 effacement. Depend de 20261226401100 et 401200.
SET LOCAL lock_timeout = '5s';

-- Les factures nees pendant l'attente du premier enseignant : les seules que l'affectation peut refaire.
CREATE TABLE IF NOT EXISTS private.factures_en_attente_enseignant (
  facture_id uuid PRIMARY KEY REFERENCES public.factures_mensuelles(id),
  -- Depuis quand l'eleve attend, et quand l'attente a fini (facture refaite, ou rien a refaire) : vide, elle dure encore.
  depuis timestamptz NOT NULL,
  fini_le timestamptz
);
ALTER TABLE private.factures_en_attente_enseignant ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.factures_en_attente_enseignant FROM PUBLIC, anon, authenticated;
COMMENT ON TABLE private.factures_en_attente_enseignant IS
  'Factures d''un eleve dont la classe attend, ou attendait, son premier enseignant. Ecrite par private.fac_noter_attente, lue par private.fac_refaire_apres_attente.';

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

-- L'eleve attend et un paiement lui est demande. Une facture deja notee reste protegee quand le reglage s'eteint.
CREATE OR REPLACE FUNCTION private.fac_attend_cours(p_eleve uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT private.cl_eleve_attend(p_eleve) AND (private.fac_premier_exige() OR EXISTS (
    SELECT 1 FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
     WHERE x.profile_id = p_eleve AND x.statut <> 'annulee' AND a.fini_le IS NULL));
$$;
REVOKE ALL ON FUNCTION private.fac_attend_cours(uuid) FROM PUBLIC, anon, authenticated;

-- Noter les factures vivantes, du mois en cours ou a venir, d'un eleve qui attend : celles nees pendant l'attente, et celles
-- d'une ancienne classe quand il passe dans une classe sans enseignant.
CREATE OR REPLACE FUNCTION private.fac_noter_attente(p_eleve uuid)
RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $$
  INSERT INTO private.factures_en_attente_enseignant AS a (facture_id, depuis)
  SELECT f.id, (private.fac_adhesion(p_eleve, f.mois)).joined_at
    FROM public.factures_mensuelles f
   WHERE f.profile_id = p_eleve AND f.statut <> 'annulee' AND f.total_mineur > 0 AND f.mois >= private.fac_mois_courant()
     AND private.fac_attend_cours(p_eleve) AND (private.fac_adhesion(p_eleve, f.mois)).id IS NOT NULL
  ON CONFLICT (facture_id) DO UPDATE SET depuis = EXCLUDED.depuis, fini_le = NULL WHERE a.fini_le IS NOT NULL;
$$;
REVOKE ALL ON FUNCTION private.fac_noter_attente(uuid) FROM PUBLIC, anon, authenticated;

-- Un cours a ete donne a l'eleve ce mois-la.
CREATE OR REPLACE FUNCTION private.fac_mois_avec_cours(p_eleve uuid, p_mois date)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.groupe_membres m
                   JOIN public.sessions s ON s.groupe_id = m.groupe_id AND s.deleted_at IS NULL
                  WHERE m.student_id = p_eleve AND private.fac_seance_tenue(s.status)
                    AND s.started_at >= greatest(p_mois::timestamptz, m.joined_at)
                    AND s.started_at < least((p_mois + interval '1 month')::timestamptz, coalesce(m.left_at, 'infinity')));
$$;
REVOKE ALL ON FUNCTION private.fac_mois_avec_cours(uuid, date) FROM PUBLIC, anon, authenticated;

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

-- Retirer d'une facture les creneaux passes sans enseignant, de p_depuis a la fin de l'attente : elle est annulee et refaite
-- moins chere. Payee, l'ecart reste au solde, jamais plus que ce qui l'avait payee. Un mois entier sans cours s'annule.
CREATE OR REPLACE FUNCTION private.fac_retirer_cours_manques(p_facture uuid, p_depuis timestamptz)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  f public.factures_mensuelles;
  v_adh public.groupe_membres;
  v_fin timestamptz;
  v_total integer;
  v_manques integer;
  v_restants integer;
  v_prorata bigint;
  v_retire bigint;
  v_neuf bigint;
  v_id uuid;
BEGIN
  SELECT * INTO f FROM public.factures_mensuelles x WHERE x.id = p_facture AND x.statut <> 'annulee';
  IF NOT FOUND OR f.total_mineur = 0 THEN
    RETURN false;
  END IF;
  v_adh := private.fac_adhesion(f.profile_id, f.mois);
  v_fin := private.cl_debut_prorata(v_adh.groupe_id, v_adh.joined_at);
  SELECT count(*), count(*) FILTER (WHERE s.debut >= p_depuis AND s.debut < v_fin), count(*) FILTER (WHERE s.debut >= v_fin)
    INTO v_total, v_manques, v_restants FROM private.rch_seances_mois(v_adh.groupe_id, f.mois) s;
  IF v_manques = 0 THEN
    RETURN false;
  END IF;
  -- La part d'un creneau se compte sur le prix du mois entier.
  SELECT coalesce(sum((l -> 'montant' ->> 'mineur')::bigint), 0) INTO v_prorata
    FROM pg_catalog.jsonb_array_elements(f.lignes) l WHERE l ->> 'nature' = 'prorata';
  v_retire := least(pg_catalog.ceil((f.total_mineur - v_prorata)::numeric * v_manques / v_total)::bigint, f.total_mineur);
  v_neuf := f.total_mineur - v_retire;
  PERFORM private.fac_annuler_attente(f.id, CASE WHEN f.debit_entry_id IS NULL
    THEN 'Les cours commencent plus tard que prévu : ceux d''avant l''arrivée de l''enseignant ne sont pas à payer.'
    ELSE 'Les cours commencent plus tard que prévu : ceux d''avant l''arrivée de l''enseignant ne sont pas à payer. La somme déjà versée reste au solde de l''élève.' END);
  IF v_neuf > 0 OR f.mois >= private.fac_mois_courant() THEN
    INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur)
    VALUES (f.profile_id, f.household_id, f.mois, f.politique_version, f.devise, f.rang_familial,
      (SELECT coalesce(pg_catalog.jsonb_agg(l.x ORDER BY l.n), '[]'::jsonb)
         FROM pg_catalog.jsonb_array_elements(f.lignes) WITH ORDINALITY AS l(x, n) WHERE l.x ->> 'nature' <> 'prorata')
      || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('nature', 'prorata',
           'montant', private.bf1_montant(v_prorata - v_retire, f.devise), 'rang', NULL,
           'entree_le', pg_catalog.to_char((v_fin AT TIME ZONE private.bf1_fuseau_comptable())::date, 'YYYY-MM-DD'),
           'seances_restantes', v_restants, 'seances_du_mois', v_total)), v_neuf)
    RETURNING id INTO v_id;
    INSERT INTO private.factures_en_attente_enseignant (facture_id, depuis, fini_le) VALUES (v_id, p_depuis, pg_catalog.clock_timestamp());
  END IF;
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_retirer_cours_manques(uuid, timestamptz) FROM PUBLIC, anon, authenticated;

-- L'eleve n'attend plus (enseignant affecte, ou passage dans une classe qui en a un) : ses factures notees sont refaites une
-- fois, puis l'attente est finie pour toutes, celles qui n'avaient rien a refaire comprises. Rejouer ne fait rien de plus.
CREATE OR REPLACE FUNCTION private.fac_refaire_apres_attente(p_eleve uuid)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_m0 date := private.fac_mois_courant();
  v_depuis timestamptz;
  v_neuve uuid;
  f record;
  v_n integer := 0;
BEGIN
  SELECT min(a.depuis) INTO v_depuis
    FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
   WHERE x.profile_id = p_eleve AND x.statut <> 'annulee' AND a.fini_le IS NULL;
  IF v_depuis IS NULL OR private.cl_eleve_attend(p_eleve) OR (private.fac_adhesion(p_eleve, v_m0)).id IS NULL THEN
    RETURN 0;
  END IF;
  -- Les memes verrous que l'emission, dans le meme ordre : le foyer, puis l'argent de l'eleve.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('facturation:' || pr.household_id::text || ':' || v_m0::text, 0))
     FROM public.profiles pr WHERE pr.id = p_eleve;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_eleve::text, 0));
  FOR f IN SELECT x.id, a.depuis FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
            WHERE x.profile_id = p_eleve AND x.statut <> 'annulee' AND a.fini_le IS NULL AND x.mois <= v_m0 ORDER BY x.mois LOOP
    IF private.fac_retirer_cours_manques(f.id, f.depuis) THEN
      v_n := v_n + 1;
    END IF;
  END LOOP;
  UPDATE private.factures_en_attente_enseignant a SET fini_le = pg_catalog.clock_timestamp()
    FROM public.factures_mensuelles x WHERE x.id = a.facture_id AND x.profile_id = p_eleve AND a.fini_le IS NULL;
  -- Le mois en cours, s'il n'avait pas ete demande pendant l'attente : ses creneaux deja passes sans enseignant en sortent
  -- aussi. Un premier mois au prorata les a deja retires.
  IF private.fac_emettre_facture(p_eleve, v_m0, NULL) THEN
    SELECT x.id INTO v_neuve FROM public.factures_mensuelles x
     WHERE x.profile_id = p_eleve AND x.mois = v_m0 AND x.statut <> 'annulee' AND NOT x.lignes @> '[{"nature":"prorata"}]'::pg_catalog.jsonb;
    IF v_neuve IS NOT NULL THEN
      PERFORM private.fac_retirer_cours_manques(v_neuve, v_depuis);
    END IF;
    v_n := v_n + 1;
  END IF;
  IF v_n > 0 THEN
    PERFORM private.fac_emettre_a_demander(p_eleve);
    PERFORM private.fac_financer_profil(p_eleve);
  END IF;
  RETURN v_n;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_refaire_apres_attente(uuid) FROM PUBLIC, anon, authenticated;

-- L'eleve n'a plus aucune classe (fermee, ou quittee) : une facture notee, impayee, d'un mois ou aucun cours ne lui a ete donne
-- n'est plus due. Ce qui est paye suit le remboursement existant.
CREATE OR REPLACE FUNCTION private.fac_clore_attente(p_eleve uuid)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_id uuid;
  v_n integer := 0;
BEGIN
  IF EXISTS (SELECT 1 FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
              WHERE m.student_id = p_eleve AND m.left_at IS NULL AND g.ended_at IS NULL) THEN
    RETURN 0;
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('financement:' || p_eleve::text, 0));
  FOR v_id IN SELECT x.id FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
               WHERE x.profile_id = p_eleve AND x.statut = 'a_financer' AND NOT private.fac_mois_avec_cours(p_eleve, x.mois) LOOP
    PERFORM private.fac_annuler_attente(v_id, 'Aucun cours n''a été donné dans cette classe : rien n''est à payer.');
    -- Un acces coupe pour elle se rouvre, sans avis : « le paiement est recu » serait faux.
    UPDATE public.acces_suspensions_paiement SET retabli_le = pg_catalog.clock_timestamp(), retabli_motif = 'facture_close'
     WHERE facture_id = v_id AND retabli_le IS NULL;
    v_n := v_n + 1;
  END LOOP;
  RETURN v_n;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_clore_attente(uuid) FROM PUBLIC, anon, authenticated;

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
    -- Sorti d'une classe sans y avoir eu un seul cours : la facture annulee ne renait pas le lendemain.
    RETURN EXISTS (SELECT 1 FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
                    WHERE x.profile_id = p_eleve AND x.mois = p_mois AND x.statut = 'annulee')
       AND NOT EXISTS (SELECT 1 FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id
                        WHERE m.student_id = p_eleve AND m.left_at IS NULL AND g.ended_at IS NULL)
       AND NOT private.fac_mois_avec_cours(p_eleve, p_mois);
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
               WHERE x.profile_id = p_eleve AND x.statut = 'a_financer' AND x.mois < p_mois
                 AND NOT private.fac_mois_avec_cours(p_eleve, x.mois) LOOP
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
     AND NOT private.fac_mois_avec_cours(f.profile_id, f.mois);
$$;
REVOKE ALL ON FUNCTION private.fac_impayes_sans_cours(uuid) FROM PUBLIC, anon, authenticated;

-- Celles d'avant l'allumage, mises de cote : ni demandees, ni payees a la place du mois en cours, ni cause d'une porte fermee.
CREATE OR REPLACE FUNCTION private.fac_mises_de_cote(p_eleve uuid)
RETURNS SETOF uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT z.facture_id FROM private.fac_impayes_sans_cours(p_eleve) z JOIN public.factures_mensuelles f ON f.id = z.facture_id
   WHERE private.fac_premier_exige()
     AND f.emise_le < (SELECT (c.value #>> '{}')::timestamptz FROM public.app_config c WHERE c.key = 'paiement.premier_avant_cours_depuis');
$$;
REVOKE ALL ON FUNCTION private.fac_mises_de_cote(uuid) FROM PUBLIC, anon, authenticated;
SELECT private.lot1_inserer('private.fac_reste_a_payer(uuid)'::regprocedure, 'AND f.statut = ''a_financer''',
  'AND f.statut = ''a_financer'' AND f.id NOT IN (SELECT private.fac_mises_de_cote(p_profil))');
SELECT private.lot1_inserer('private.fac_manque_jusqu_a(uuid,date)'::regprocedure, 'AND f.statut = ''a_financer''',
  'AND f.statut = ''a_financer'' AND f.id NOT IN (SELECT private.fac_mises_de_cote(p_profil))');
SELECT private.lot1_inserer('private.fac_financer_profil(uuid)'::regprocedure, 'WHERE profile_id = p_profil AND statut = ''a_financer''',
  'WHERE profile_id = p_profil AND statut = ''a_financer'' AND id NOT IN (SELECT private.fac_mises_de_cote(p_profil))');
SELECT private.lot1_inserer('private.rch_dette(uuid)'::regprocedure, 'WHERE x.profile_id = p_profil AND x.statut = ''a_financer''',
  'WHERE x.profile_id = p_profil AND x.statut = ''a_financer'' AND x.id NOT IN (SELECT private.fac_mises_de_cote(p_profil))');
SELECT private.lot1_inserer('public.paiements_attendus()'::regprocedure, 'WHERE f.profile_id = e.id AND f.statut = ''a_financer'' AND f.total_mineur > 0',
  'WHERE f.profile_id = e.id AND f.statut = ''a_financer'' AND f.total_mineur > 0
                                     AND f.id NOT IN (SELECT private.fac_mises_de_cote(e.id))');
SELECT private.lot1_inserer('private.fac_emettre_facture(uuid,date,uuid)'::regprocedure, 'AND f.mois >= private.fac_mois_entree(p_profil, p_mois));',
  'AND f.mois >= private.fac_mois_entree(p_profil, p_mois)
                              AND f.id NOT IN (SELECT private.fac_mises_de_cote(p_profil)));');

-- 1. A8 caduque des que le reglage est allume.
SELECT private.lot1_inserer('private.cl_adhesion_facturable(uuid,date)'::regprocedure,
  'AND NOT private.cl_attend_premier_enseignant(g.id)',
  'AND (NOT private.cl_attend_premier_enseignant(g.id)
            OR (private.fac_premier_exige() AND m.left_at IS NULL AND g.ended_at IS NULL))');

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
  PERFORM private.fac_noter_attente(p_profil);  -- 01/01/2027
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
-- A la fin de l'attente, trois jours pleins : l'arrivee de l'enseignant ne ferme pas la porte le jour meme.
SELECT private.lot1_inserer('private.fac_premier_limite(uuid,timestamptz)'::regprocedure,
  'SELECT greatest(p_emise_le, (',
  'SELECT greatest(p_emise_le, (SELECT max(a.fini_le) FROM private.factures_en_attente_enseignant a  -- 01/01/2027
                                  JOIN public.factures_mensuelles x ON x.id = a.facture_id WHERE x.profile_id = p_eleve), (');
SELECT private.lot1_inserer('private.fac_traiter_relances(date)'::regprocedure,
  'OR private.fac_reprise_recente(f.profile_id, p_jour)  -- R3',
  'OR private.fac_reprise_recente(f.profile_id, p_jour)  -- R3
         OR private.fac_attend_cours(f.profile_id)  -- 01/01/2027
         OR EXISTS (SELECT 1 FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
                     WHERE x.profile_id = f.profile_id
                       AND a.fini_le > pg_catalog.clock_timestamp() - pg_catalog.make_interval(days => private.fac_delai_jours()))');
SELECT private.lot1_inserer('public.paiements_attendus()'::regprocedure,
  'AND private.rch_etat(e.id) = ''en_classe''',
  'AND (private.rch_etat(e.id) = ''en_classe'' OR private.fac_attend_cours(e.id))');
-- Le mois d'attente, paye ou deja demande, n'est pas propose une seconde fois, quel que soit paiement.mois_max.
SELECT private.lot1_inserer('private.rch_options(uuid)'::regprocedure,
  '    -- Un cours individuel se paie quand l''enseignant est trouve, jamais avec la demande.
',
  '    IF private.fac_attend_cours(p_profil) AND EXISTS (  -- 01/01/2027
         SELECT 1 FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
          WHERE x.profile_id = p_profil AND x.statut <> ''annulee'' AND x.total_mineur > 0) THEN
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
                        WHERE f.profile_id = p.id AND f.statut = 'a_financer' AND f.total_mineur > 0
                          AND f.id NOT IN (SELECT private.fac_mises_de_cote(p.id))) d ON true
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
-- La somme va a qui peut payer : le titulaire du foyer ; le second adulte garde l'avis de la classe.
CREATE OR REPLACE FUNCTION private.fac_notifier_premier(p_profil uuid, p_params jsonb)
RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $$
  INSERT INTO public.notifications (destinataire, foyer_id, evenement, params, destination)
  SELECT d.destinataire, d.foyer, 'paiement_relance', p_params, '/tuteur/foyer/recharge'
    FROM private.fac_destinataires_paiement(p_profil) d LEFT JOIN public.households h ON h.id = d.foyer
   WHERE d.destinataire = h.primary_guardian_id
      OR NOT EXISTS (SELECT 1 FROM private.fac_destinataires_paiement(p_profil) x WHERE x.destinataire = h.primary_guardian_id);
$$;
REVOKE ALL ON FUNCTION private.fac_notifier_premier(uuid, jsonb) FROM PUBLIC, anon, authenticated;
SELECT private.lot1_inserer('private.fac_demander_premier(uuid,boolean)'::regprocedure,
  'private.fac_notifier_paiement(p_eleve, ''paiement_relance'',', 'private.fac_notifier_premier(p_eleve,');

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
  -- Les eleves du foyer que dit cet avis : celui qu'il nomme, ou ceux qui entrent a l'instant dans cette classe. Il ne
  -- disparait que si chacun a son propre avis de paiement : un enfant a l'acces offert garde l'annonce de sa classe.
  IF EXISTS (SELECT 1 FROM public.notifications n
              WHERE n.destinataire = NEW.destinataire AND n.evenement = 'paiement_relance' AND n.cree_le = pg_catalog.now()
                AND n.params ->> 'portee' = 'premier' AND n.params ? 'groupe_id'
                AND (NOT NEW.params ? 'groupe_id' OR n.params ->> 'groupe_id' = NEW.params ->> 'groupe_id'))
     AND NOT EXISTS (
       SELECT 1 FROM public.groupe_membres m JOIN public.profiles e ON e.id = m.student_id
         JOIN public.profiles d ON d.id = NEW.destinataire AND d.household_id = e.household_id
        WHERE m.left_at IS NULL
          AND (NOT NEW.params ? 'groupe_id' OR m.groupe_id::text = NEW.params ->> 'groupe_id')
          AND CASE WHEN NEW.params ? 'eleve_id' THEN m.student_id::text = NEW.params ->> 'eleve_id' ELSE m.joined_at >= pg_catalog.now() END
          AND NOT EXISTS (SELECT 1 FROM public.notifications n
                           WHERE n.destinataire = NEW.destinataire AND n.evenement = 'paiement_relance' AND n.cree_le = pg_catalog.now()
                             AND n.params ->> 'portee' = 'premier' AND n.params ->> 'eleve_id' = m.student_id::text)) THEN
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
-- Une entree dans une classe : elle a son enseignant, l'attente finit ; elle l'attend, les factures vivantes sont notees. Avant
-- la demande du premier paiement (ordre alphabetique des declencheurs). Une sortie se juge a la fin de l'operation : un
-- transfert n'en est pas une.
CREATE OR REPLACE FUNCTION private.fac_suivre_attente()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  BEGIN
    IF NEW.left_at IS NOT NULL THEN
      PERFORM private.fac_clore_attente(NEW.student_id);
    ELSIF private.cl_eleve_attend(NEW.student_id) THEN
      PERFORM private.fac_noter_attente(NEW.student_id);
    ELSE
      PERFORM private.fac_refaire_apres_attente(NEW.student_id);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    -- La classe ne depend jamais de l'argent.
    RAISE WARNING 'facture d''attente de % non suivie : %', NEW.student_id, SQLERRM;
  END;
  RETURN NULL;
END;
$$;
REVOKE ALL ON FUNCTION private.fac_suivre_attente() FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE TRIGGER fac_suivre_attente_entree AFTER INSERT ON public.groupe_membres
  FOR EACH ROW WHEN (NEW.left_at IS NULL) EXECUTE FUNCTION private.fac_suivre_attente();
DO $declencheur$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t WHERE t.tgrelid = 'public.groupe_membres'::pg_catalog.regclass AND t.tgname = 'fac_suivre_attente_sortie') THEN
    CREATE CONSTRAINT TRIGGER fac_suivre_attente_sortie AFTER UPDATE OF left_at ON public.groupe_membres
      DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (OLD.left_at IS NULL AND NEW.left_at IS NOT NULL)
      EXECUTE FUNCTION private.fac_suivre_attente();
  END IF;
END
$declencheur$;

-- 6. L'allumage note l'attente en cours, et compte au journal les eleves dont un ancien mois sans cours est mis de cote.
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
    END IF;
    BEGIN
      PERFORM private.fac_noter_attente(v_eleve);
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
                          AND f.mois >= private.fac_mois_entree(e.id, t.m0)
                          AND f.id NOT IN (SELECT z.facture_id FROM private.fac_impayes_sans_cours(e.id) z)) AS premier,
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
                           FROM public.factures_mensuelles f WHERE f.profile_id = s.id AND f.statut = 'a_financer' AND f.total_mineur > 0
                            -- Un ancien mois sans cours est mis de cote par l'allumage.
                            AND f.id NOT IN (SELECT z.facture_id FROM private.fac_impayes_sans_cours(s.id) z)) d ON true
  ), dit AS (
    SELECT s.*, CASE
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
