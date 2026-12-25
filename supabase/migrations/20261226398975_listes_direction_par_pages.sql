-- Quatre listes de la direction se lisent page par page (LISTES-SANS-FIN, point 10, 25/12/2026).
--
--   * public.seances_reportees_page : les séances à reprogrammer. La lecture s'arrêtait à cent sans le dire ; elle cherche maintenant
--     une date à proposer pour les séances montrées seulement.
--   * public.demandes_suppression_page : les demandes de suppression d'un compte. Elle s'arrêtait à deux cents sans le dire.
--   * public.avis_admin_page : les avis des familles et des élèves.
--   * public.evaluations_page : les évaluations, avec le nombre de chaque vue.
-- Pour chacune, la même personne, les mêmes lignes et le même ordre que l'ancienne lecture ; à égalité de date, l'identifiant départage,
-- pour qu'aucune ligne ne se perde entre deux pages. Les anciennes fonctions restent pour les applications déjà ouvertes.
--
-- Aucune donnée écrite, aucun index. Rejouable. Scénario : supabase/tests/scenarios_listes_direction_par_pages.sql.

DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.ge_curseur_coder(text,uuid)', 'private.ge_curseur_lire(text)',
                             'private.seance_reportee_proposition(uuid,timestamptz)', 'private.cpt_situation(uuid)',
                             'private.cpt_demande_json(public.demandes_suppression_compte)', 'public.agent_identite_masquee()'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION '% absente, rien n''est changé', v_f;
    END IF;
  END LOOP;
END
$preflight$;

CREATE OR REPLACE FUNCTION public.seances_reportees_page(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 3)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 3), 1), 100);
  v_debut timestamptz;
  v_id uuid;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'admin', false) THEN
    RAISE EXCEPTION 'SeancesReporteesNonAutorisees' USING ERRCODE = '42501';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_debut, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    WITH ouvertes AS MATERIALIZED (
      SELECT r.id, r.session_id, r.groupe_id, r.enseignant_titulaire_id, r.cree_le, r.echeance, r.relance_le,
             g.libelle, g.timezone_iana, s.started_at, s.ended_at
        FROM public.seances_reportees r
        JOIN public.sessions s ON s.id = r.session_id
        JOIN public.groupes g ON g.id = r.groupe_id
       WHERE r.seance_nouvelle_id IS NULL AND g.ended_at IS NULL
    ), page AS MATERIALIZED (
      SELECT o.*, pg_catalog.row_number() OVER (ORDER BY o.started_at, o.id) AS n
        FROM ouvertes o
       WHERE p_curseur IS NULL OR (o.started_at, o.id) > (v_debut, v_id)
       ORDER BY o.started_at, o.id
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'id', p.id, 'session_id', p.session_id, 'groupe_id', p.groupe_id, 'classe', p.libelle,
                                   'debut', p.started_at, 'fin', p.ended_at, 'fuseau', p.timezone_iana,
                                   'enseignant', pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')),
                                   'cree_le', p.cree_le,
                                   'proposee', private.seance_reportee_proposition(p.id, pg_catalog.now()),
                                   'echeance', p.echeance, 'relance_le', p.relance_le) ORDER BY p.n)
                            FROM page p LEFT JOIN public.profiles t ON t.id = p.enseignant_titulaire_id
                           WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM ouvertes),
      'suivant', (SELECT private.ge_curseur_coder(pg_catalog.to_char(p.started_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille));
END;
$function$;
COMMENT ON FUNCTION public.seances_reportees_page(text, integer) IS
  'Les seances reportees sans nouvelle date, pour la direction, la plus ancienne d''abord, trois a la fois : les memes que lister_seances_reportees. Rend lignes, total, curseur de la suite et taille.';

CREATE OR REPLACE FUNCTION public.demandes_suppression_page(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_rang integer;
  v_le timestamptz;
  v_id uuid;
BEGIN
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'demandes de suppression reservees a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT pg_catalog.split_part(c.cle, '|', 1)::integer, pg_catalog.split_part(c.cle, '|', 2)::timestamptz, c.id
        INTO v_rang, v_le, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    -- Celles qui attendent d'abord ; dans chaque groupe, la plus récente d'abord.
    WITH toutes AS MATERIALIZED (
      SELECT d AS demande, d.id, d.demandee_le AS le, CASE d.statut WHEN 'en_attente' THEN 0 ELSE 1 END AS rang,
             pr.immutable_id, pr.first_name, pr.last_name, pr.household_id
        FROM public.demandes_suppression_compte d
        JOIN public.profiles pr ON pr.id = d.profile_id
    ), page AS MATERIALIZED (
      SELECT t.*, pg_catalog.row_number() OVER (ORDER BY t.rang, t.le DESC, t.id DESC) AS n
        FROM toutes t
       WHERE p_curseur IS NULL OR t.rang > v_rang OR (t.rang = v_rang AND (t.le, t.id) < (v_le, v_id))
       ORDER BY t.rang, t.le DESC, t.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(private.cpt_demande_json(p.demande) || pg_catalog.jsonb_build_object(
                                   'profil_id', (p.demande).profile_id,
                                   'matricule', p.immutable_id,
                                   'role', (p.demande).role_au_depot,
                                   'prenom', p.first_name,
                                   'nom', p.last_name,
                                   'delai_ecoule', p.rang = 0 AND (p.demande).echeance_le <= pg_catalog.clock_timestamp(),
                                   'eleves_du_foyer', (SELECT pg_catalog.count(*) FROM public.profiles e
                                                        WHERE (p.demande).role_au_depot = 'guardian' AND p.household_id IS NOT NULL
                                                          AND e.household_id = p.household_id AND e.role = 'student'),
                                   'situation', CASE WHEN p.rang = 0 THEN private.cpt_situation((p.demande).profile_id) END) ORDER BY p.n)
                            FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM toutes),
      'suivant', (SELECT private.ge_curseur_coder(
                           p.rang || '|' || pg_catalog.to_char(p.le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille,
      'attendent', (SELECT pg_catalog.count(*) FROM toutes t WHERE t.rang = 0)));
END;
$function$;
COMMENT ON FUNCTION public.demandes_suppression_page(text, integer) IS
  'Les demandes de suppression d''un compte, pour la direction, celles qui attendent d''abord, vingt a la fois : les memes que demandes_suppression_lister. Rend lignes, total, curseur de la suite, taille et le nombre de celles qui attendent.';

CREATE OR REPLACE FUNCTION public.avis_admin_page(p_statut text DEFAULT NULL, p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_le timestamptz;
  v_id uuid;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'acces refuse' USING ERRCODE = '42501';
  END IF;
  IF p_statut IS NOT NULL AND p_statut NOT IN ('en_attente', 'publie', 'refuse', 'retire') THEN
    RAISE EXCEPTION 'statut' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_le, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    WITH page AS MATERIALIZED (
      SELECT a.*, pg_catalog.row_number() OVER (ORDER BY a.depose_le DESC, a.id DESC) AS n
        FROM public.avis a
       WHERE (p_statut IS NULL OR a.statut = p_statut)
         AND (p_curseur IS NULL OR (a.depose_le, a.id) < (v_le, v_id))
       ORDER BY a.depose_le DESC, a.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'id', p.id,
                                   'lien_id', p.lien_id,
                                   'lien_libelle', l.libelle,
                                   'nom_affiche', p.nom_affiche,
                                   'qualite', p.qualite,
                                   'pays', p.pays,
                                   'depuis', p.depuis,
                                   'note', p.note,
                                   'titre', p.titre,
                                   'texte', p.texte,
                                   'accord_public_le', p.accord_public_le,
                                   'statut', p.statut,
                                   'motif', p.motif,
                                   'depose_le', p.depose_le,
                                   'modere_le', p.modere_le,
                                   'modere_par', p.modere_par,
                                   'publie_le', p.publie_le) ORDER BY p.n)
                            FROM page p JOIN public.avis_liens l ON l.id = p.lien_id
                           WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM public.avis a WHERE p_statut IS NULL OR a.statut = p_statut),
      'suivant', (SELECT private.ge_curseur_coder(pg_catalog.to_char(p.depose_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille,
      -- Dans la liste demandée : celles qui attendent une décision.
      'attendent', (SELECT pg_catalog.count(*) FROM public.avis a
                     WHERE a.statut = 'en_attente' AND (p_statut IS NULL OR a.statut = p_statut))));
END;
$function$;
COMMENT ON FUNCTION public.avis_admin_page(text, text, integer) IS
  'Les avis des familles et des eleves, pour la direction, le plus recent d''abord, vingt a la fois : les memes que avis_lister_admin. Rend lignes, total, curseur de la suite, taille et le nombre de ceux qui attendent une decision.';

CREATE OR REPLACE FUNCTION public.evaluations_page(p_vue text DEFAULT 'toutes', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_masquee boolean := public.agent_identite_masquee();
  v_rang integer;
  v_le date;
  v_id uuid;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'evaluations reservees a la direction' USING ERRCODE = '42501';
  END IF;
  IF p_vue IS NULL OR p_vue NOT IN ('toutes', 'planifiees', 'realisees', 'annulees', 'certifications') THEN
    RAISE EXCEPTION 'vue inconnue' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT pg_catalog.split_part(c.cle, '|', 1)::integer, pg_catalog.split_part(c.cle, '|', 2)::date, c.id
        INTO v_rang, v_le, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  RETURN (
    -- Les évaluations à venir d'abord ; dans chaque groupe, la date la plus lointaine d'abord, comme avant.
    WITH toutes AS MATERIALIZED (
      SELECT e.id, e.student_id, e.niveau_id, e.type, e.statut, e.date_prevue, e.date_realisee, e.resultat, e.notes,
             CASE e.statut WHEN 'planifiee' THEN 0 ELSE 1 END AS rang
        FROM public.evaluations e
    ), vue AS MATERIALIZED (
      SELECT t.* FROM toutes t
       WHERE CASE p_vue WHEN 'planifiees' THEN t.statut = 'planifiee' WHEN 'realisees' THEN t.statut = 'realisee'
                        WHEN 'annulees' THEN t.statut = 'annulee' WHEN 'certifications' THEN t.type = 'certification' ELSE true END
    ), page AS MATERIALIZED (
      SELECT v.*, pg_catalog.row_number() OVER (ORDER BY v.rang, v.date_prevue DESC, v.id DESC) AS n
        FROM vue v
       WHERE p_curseur IS NULL OR v.rang > v_rang OR (v.rang = v_rang AND (v.date_prevue, v.id) < (v_le, v_id))
       ORDER BY v.rang, v.date_prevue DESC, v.id DESC
       LIMIT v_taille + 1
    )
    SELECT pg_catalog.jsonb_build_object(
      'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'evaluation_id', p.id, 'student_id', p.student_id, 'student_immutable_id', pr.immutable_id,
                                   'student_prenom', CASE WHEN NOT v_masquee THEN pr.first_name END,
                                   'student_nom', CASE WHEN NOT v_masquee THEN pr.last_name END,
                                   'niveau_id', p.niveau_id, 'niveau_nom_humain', n.nom_humain, 'type', p.type, 'statut', p.statut,
                                   'date_prevue', p.date_prevue, 'date_realisee', p.date_realisee, 'resultat', p.resultat,
                                   'notes', p.notes) ORDER BY p.n)
                            FROM page p JOIN public.profiles pr ON pr.id = p.student_id JOIN public.programme_niveaux n ON n.id = p.niveau_id
                           WHERE p.n <= v_taille), '[]'::jsonb),
      'total', (SELECT pg_catalog.count(*) FROM vue),
      'suivant', (SELECT private.ge_curseur_coder(p.rang || '|' || p.date_prevue::text, p.id)
                    FROM page p
                   WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
      'taille', v_taille,
      'comptes', (SELECT pg_catalog.jsonb_build_object(
                           'toutes', pg_catalog.count(*),
                           'planifiees', pg_catalog.count(*) FILTER (WHERE t.statut = 'planifiee'),
                           'realisees', pg_catalog.count(*) FILTER (WHERE t.statut = 'realisee'),
                           'annulees', pg_catalog.count(*) FILTER (WHERE t.statut = 'annulee'),
                           'certifications', pg_catalog.count(*) FILTER (WHERE t.type = 'certification')) FROM toutes t)));
END;
$function$;
COMMENT ON FUNCTION public.evaluations_page(text, text, integer) IS
  'Les evaluations des eleves, pour la direction, celles a venir d''abord, vingt a la fois : les memes que evaluations_admin, le nom masque pour un agent qui n''y a pas droit. Rend lignes, total, curseur de la suite, taille et le nombre de chaque vue.';

REVOKE ALL ON FUNCTION public.seances_reportees_page(text, integer), public.demandes_suppression_page(text, integer),
  public.avis_admin_page(text, text, integer), public.evaluations_page(text, text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.seances_reportees_page(text, integer), public.demandes_suppression_page(text, integer),
  public.avis_admin_page(text, text, integer), public.evaluations_page(text, text, integer) TO authenticated;
