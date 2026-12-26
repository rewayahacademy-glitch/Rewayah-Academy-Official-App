-- L'Historique et les Échanges du contrôleur se lisent vingt à la fois (LISTES-SANS-FIN, point 8, 25/12/2026).
--
--   * public.controleur_rapports_page(depuis, classe, statut, seance, curseur, taille) : les rapports, le plus récent d'abord. Les
--     filtres cherchent dans tous les rapports, et c'est le serveur qui compte chaque statut et nomme les classes du menu. Avec une
--     séance, son seul rapport : le compte rendu y lit les faits de la visite.
--   * public.controleur_fils_page(curseur, taille) : les fils, le dernier message d'abord. La liste rendait tous les messages de tous
--     les fils ; elle rend maintenant la date du dernier, et le fil ouvert lit les siens (controleur_fil_de_mission, inchangée).
-- Mêmes personnes, mêmes lignes et même journal d'accès que controleur_lister_rapports et controleur_lister_fils, qui restent pour
-- les applications déjà ouvertes. À égalité de date, l'identifiant départage : aucune ligne ne se perd entre deux pages.
--
-- Aucune donnée écrite, aucun index. Rejouable. Scénario : supabase/tests/scenarios_controleur_par_pages.sql.

DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.ge_curseur_coder(text,uuid)', 'private.ge_curseur_lire(text)',
                             'private.b12_mission_autorisee(uuid,boolean)', 'public.log_sensitive_access(text,text,text,jsonb)',
                             'public.app_aal()'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION '% absente, rien n''est changé', v_f;
    END IF;
  END LOOP;
END
$preflight$;

-- Qui lit : la direction, ou un contrôleur dont la capacité court, connecté en deux étapes. La garde des anciennes lectures.
CREATE OR REPLACE FUNCTION private.b12_exiger_lecture()
RETURNS void
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $function$
BEGIN
  IF NOT coalesce(public.app_account_valid() AND (
    public.app_role() = 'admin' OR EXISTS (
      SELECT 1 FROM private.controle_capacites c JOIN public.profiles p ON p.id = c.profile_id
       WHERE c.profile_id = auth.uid() AND c.revoked_at IS NULL
         AND c.active_from <= pg_catalog.clock_timestamp() AND c.expires_at > pg_catalog.clock_timestamp()
         AND p.role = 'controller' AND p.account_status = 'active' AND p.deleted_at IS NULL
         AND (p.access_until IS NULL OR p.access_until > pg_catalog.clock_timestamp()))), false) THEN
    RAISE EXCEPTION 'B12 non autorise' USING ERRCODE = '42501';
  END IF;
  IF public.app_role() = 'controller' AND coalesce(public.app_aal(), 'aal1') <> 'aal2' THEN
    RAISE EXCEPTION 'seconde étape de connexion requise' USING ERRCODE = 'insufficient_privilege';
  END IF;
END;
$function$;
COMMENT ON FUNCTION private.b12_exiger_lecture() IS
  'Refuse (42501) qui n''est ni la direction, ni un controleur dont la capacite court, connecte en deux etapes.';

CREATE OR REPLACE FUNCTION public.controleur_rapports_page(
  p_depuis timestamptz DEFAULT NULL, p_classe text DEFAULT NULL, p_statut text DEFAULT NULL, p_seance uuid DEFAULT NULL,
  p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_debut timestamptz;
  v_id uuid;
  v_page jsonb;
BEGIN
  PERFORM private.b12_exiger_lecture();
  IF p_statut IS NOT NULL AND p_statut NOT IN ('envoye', 'complement_ajoute', 'a_terminer') THEN
    RAISE EXCEPTION 'statut inconnu' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_debut, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  WITH siens AS MATERIALIZED (
    SELECT r.*,
           CASE WHEN EXISTS (SELECT 1 FROM public.rapport_complements c WHERE c.rapport_id = r.id) THEN 'complement_ajoute'
                WHEN m.rapport_envoye THEN 'envoye' ELSE 'a_terminer' END AS statut
      FROM public.rapports_mission r
      JOIN private.controle_missions m ON m.id = r.mission_id
     WHERE (r.controleur_id = auth.uid() OR public.app_role() = 'admin')
       AND private.b12_mission_autorisee(r.mission_id, true)
  ), retenus AS MATERIALIZED (
    SELECT s.* FROM siens s
     WHERE (p_depuis IS NULL OR s.debut >= p_depuis) AND (p_classe IS NULL OR s.classe = p_classe)
       AND (p_statut IS NULL OR s.statut = p_statut) AND (p_seance IS NULL OR s.session_id = p_seance)
  ), page AS MATERIALIZED (
    SELECT r.*, pg_catalog.row_number() OVER (ORDER BY r.debut DESC, r.id DESC) AS n
      FROM retenus r
     WHERE p_curseur IS NULL OR (r.debut, r.id) < (v_debut, v_id)
     ORDER BY r.debut DESC, r.id DESC
     LIMIT v_taille + 1
  )
  SELECT pg_catalog.jsonb_build_object(
    'lignes', coalesce((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
               'id', p.id, 'mission_id', p.mission_id, 'seance_id', p.session_id, 'classe', p.classe,
               'enseignant', p.enseignant, 'debut', p.debut, 'duree_observee_secondes', p.duree_observee_secondes,
               'statut', p.statut, 'faits', p.faits, 'choix', cr.choix, 'observation', cr.observation,
               -- Le prénom et l'initiale du nom, rien de plus.
               'eleve', CASE WHEN ev.id IS NOT NULL THEN pg_catalog.concat_ws(' ', ev.first_name,
                          CASE WHEN pg_catalog.btrim(coalesce(ev.last_name, '')) <> ''
                               THEN pg_catalog.upper(pg_catalog.left(pg_catalog.btrim(ev.last_name), 1)) || '.' END) END,
               'presents', pg_catalog.to_jsonb(p.presents),
               'complements', coalesce((
                 SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                          'date', c.cree_le, 'texte', c.texte, 'motif', c.motif,
                          'auteur', CASE WHEN c.auteur_id = auth.uid() THEN NULL ELSE 'Administration' END) ORDER BY c.cree_le, c.id)
                   FROM public.rapport_complements c WHERE c.rapport_id = p.id), '[]'::jsonb)) ORDER BY p.n)
        FROM page p
        LEFT JOIN private.controle_comptes_rendus cr ON cr.mission_id = p.mission_id
        LEFT JOIN public.profiles ev ON ev.id = (cr.observation ->> 'eleve_id')::uuid
       WHERE p.n <= v_taille), '[]'::jsonb),
    'total', (SELECT pg_catalog.count(*) FROM retenus),
    'suivant', (SELECT private.ge_curseur_coder(pg_catalog.to_char(p.debut AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                  FROM page p
                 WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
    'taille', v_taille,
    'classes', (SELECT coalesce(pg_catalog.jsonb_agg(x.classe ORDER BY x.classe), '[]'::jsonb)
                  FROM (SELECT DISTINCT s.classe FROM siens s) x),
    'comptes', (SELECT pg_catalog.jsonb_build_object(
                         'envoye', pg_catalog.count(*) FILTER (WHERE s.statut = 'envoye'),
                         'complement_ajoute', pg_catalog.count(*) FILTER (WHERE s.statut = 'complement_ajoute'),
                         'a_terminer', pg_catalog.count(*) FILTER (WHERE s.statut = 'a_terminer')) FROM siens s))
    INTO v_page;
  PERFORM public.log_sensitive_access('b12_lire_rapports', 'rapports_mission', auth.uid()::text, '{}'::jsonb);
  RETURN v_page;
END;
$function$;
COMMENT ON FUNCTION public.controleur_rapports_page(timestamptz, text, text, uuid, text, integer) IS
  'Les rapports du controleur connecte (tous pour la direction), le plus recent d''abord, vingt a la fois : ceux de controleur_lister_rapports. Rend lignes, total, curseur de la suite, taille, les classes et le nombre de chaque statut sur tous ses rapports. Chaque lecture s''inscrit au journal d''acces.';

CREATE OR REPLACE FUNCTION public.controleur_fils_page(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_taille integer := least(greatest(coalesce(p_taille, 20), 1), 100);
  v_le timestamptz;
  v_id uuid;
  v_page jsonb;
BEGIN
  PERFORM private.b12_exiger_lecture();
  IF p_curseur IS NOT NULL THEN
    BEGIN
      SELECT c.cle::timestamptz, c.id INTO v_le, v_id FROM private.ge_curseur_lire(p_curseur) c;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'curseur illisible' USING ERRCODE = '22023';
    END;
  END IF;

  WITH siens AS MATERIALIZED (
    SELECT f.id, m.id AS mission_id, g.libelle, s.started_at, d.auteur_id, d.cree_le AS dernier_le,
           coalesce(d.cree_le, f.cree_le) AS activite
      FROM public.mission_fils f
      JOIN private.controle_missions m ON m.id = f.mission_id
      JOIN public.groupes g ON g.id = m.groupe_id
      JOIN public.sessions s ON s.id = m.session_id
      LEFT JOIN LATERAL (SELECT mm.auteur_id, mm.cree_le FROM public.mission_messages mm
                          WHERE mm.fil_id = f.id ORDER BY mm.cree_le DESC, mm.id DESC LIMIT 1) d ON true
     WHERE private.b12_mission_autorisee(m.id, true)
  ), page AS MATERIALIZED (
    SELECT s.*, pg_catalog.row_number() OVER (ORDER BY s.activite DESC, s.id DESC) AS n
      FROM siens s
     WHERE p_curseur IS NULL OR (s.activite, s.id) < (v_le, v_id)
     ORDER BY s.activite DESC, s.id DESC
     LIMIT v_taille + 1
  )
  SELECT pg_catalog.jsonb_build_object(
    'lignes', coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                 'id', p.id, 'mission_id', p.mission_id, 'classe', p.libelle, 'debut_mission', p.started_at,
                                 'etat', CASE WHEN p.auteur_id IS NOT NULL AND p.auteur_id IS DISTINCT FROM auth.uid()
                                              THEN 'reponse_recue' ELSE 'en_attente' END,
                                 'dernier_message_le', p.dernier_le) ORDER BY p.n)
                          FROM page p WHERE p.n <= v_taille), '[]'::jsonb),
    'total', (SELECT pg_catalog.count(*) FROM siens),
    'suivant', (SELECT private.ge_curseur_coder(pg_catalog.to_char(p.activite AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), p.id)
                  FROM page p
                 WHERE p.n = v_taille AND EXISTS (SELECT 1 FROM page q WHERE q.n > v_taille)),
    'taille', v_taille)
    INTO v_page;
  PERFORM public.log_sensitive_access('b12_lire_fils', 'mission_fils', auth.uid()::text, '{}'::jsonb);
  RETURN v_page;
END;
$function$;
COMMENT ON FUNCTION public.controleur_fils_page(text, integer) IS
  'Les fils du controleur connecte (tous pour la direction), le dernier message d''abord, vingt a la fois : ceux de controleur_lister_fils, avec la date de leur dernier message et sans leurs messages. Rend lignes, total, curseur de la suite et taille. Chaque lecture s''inscrit au journal d''acces.';

REVOKE ALL ON FUNCTION private.b12_exiger_lecture() FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.controleur_rapports_page(timestamptz, text, text, uuid, text, integer),
  public.controleur_fils_page(text, integer) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.controleur_rapports_page(timestamptz, text, text, uuid, text, integer),
  public.controleur_fils_page(text, integer) TO authenticated;
