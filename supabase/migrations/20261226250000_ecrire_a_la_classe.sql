-- « Écrire à la classe » (directeur, 23/12/2026 : « le fait que le prof ne peut pas écrire aux élèves pendant la séance »).
-- Une phrase courte, à toute la classe, dans un seul sens. Cahier :
-- docs/current/ENSEIGNANT-ACCUEIL-SEANCE-2026-12-23/05-ECRIRE-A-LA-CLASSE.md.
--   * phrase_classe_envoyer : l'enseignant effectif de la séance (remplaçant compris), séance en cours seulement. Remplace la
--     phrase à l'écran. La même clé envoyée deux fois n'écrit qu'une phrase.
--   * phrase_classe_retirer : la phrase quitte l'écran et reste dans l'historique. Aucune fonction ne modifie un texte.
--   * phrase_classe_etat : la phrase à l'écran, pour toute personne inscrite dans la séance (élève, tuteur qui observe,
--     direction en visite), le tuteur d'un élève de la séance et l'enseignant. Séance finie : plus rien.
--   * historique_seances_eleve rend aussi les phrases de chaque séance : famille, enseignant et direction les relisent là.
-- Aucune fonction n'accepte une réponse d'élève. Lectures et écritures passent par ces fonctions seulement : table fermée.
-- Réglages de la direction : salle.phrase_classe.max_caracteres (200) et salle.phrase_classe.max_par_seance (30). Rejouable.

DO $preflight$
DECLARE v_md5 text;
BEGIN
  SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p
   WHERE p.oid = to_regprocedure('public.historique_seances_eleve(uuid,integer)');
  IF v_md5 IS DISTINCT FROM '4f6e4b8945a48d54e0d75d2775853b03' AND v_md5 IS DISTINCT FROM '6c45818ba4c453dc2d67abf146889212' THEN
    RAISE EXCEPTION 'preflight : historique_seances_eleve a change (%)', v_md5;
  END IF;
END;
$preflight$;

INSERT INTO public.app_config (key, value) VALUES
  ('salle.phrase_classe.max_caracteres', '200'::jsonb),
  ('salle.phrase_classe.max_par_seance', '30'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.phrases_classe (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id uuid NOT NULL REFERENCES public.sessions (id),
  auteur_id uuid NOT NULL REFERENCES public.profiles (id),
  texte text NOT NULL CHECK (pg_catalog.btrim(texte) <> ''),
  cle uuid NOT NULL,
  envoyee_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  retiree_le timestamptz,
  retiree_par uuid REFERENCES public.profiles (id),
  UNIQUE (session_id, cle)
);
-- Une seule phrase à l'écran par séance.
CREATE UNIQUE INDEX IF NOT EXISTS phrases_classe_a_l_ecran_uidx
  ON public.phrases_classe (session_id) WHERE retiree_le IS NULL;
ALTER TABLE public.phrases_classe ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.phrases_classe FROM PUBLIC, anon, authenticated;

COMMENT ON TABLE public.phrases_classe IS
  'Ce que l''enseignant écrit à toute la classe pendant une séance. Table fermée : trois fonctions, et l''historique.';

CREATE OR REPLACE FUNCTION private.phrase_classe_enseignant(p_session_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND public.app_role() = 'teacher'
                  AND private.c29_enseignant_effectif_session(p_session_id) = auth.uid(), false);
$function$;
REVOKE ALL ON FUNCTION private.phrase_classe_enseignant(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.phrase_classe_etat(p_session_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_enseignant boolean := private.phrase_classe_enseignant(p_session_id);
  v_ouverte boolean;
BEGIN
  -- Le tuteur d'un élève de la séance aussi : l'enfant suit souvent le cours sur le compte de son parent.
  IF NOT coalesce(auth.uid() IS NOT NULL AND public.app_account_valid() AND (v_enseignant OR EXISTS (
       SELECT 1 FROM public.session_participants sp
        WHERE sp.session_id = p_session_id AND sp.deleted_at IS NULL
          AND (sp.profile_id = auth.uid()
               OR (sp.role = 'student' AND public.app_role() = 'guardian' AND EXISTS (
                     SELECT 1 FROM public.profiles p
                      WHERE p.id = sp.profile_id AND p.deleted_at IS NULL AND p.household_id IS NOT NULL
                        AND p.household_id = public.app_household_id()))))), false) THEN
    RAISE EXCEPTION 'phrase de la classe refusee' USING errcode = '42501';
  END IF;
  SELECT s.status = 'in_progress' INTO v_ouverte
    FROM public.sessions s WHERE s.id = p_session_id AND s.deleted_at IS NULL AND s.groupe_id IS NOT NULL;
  RETURN pg_catalog.jsonb_build_object(
    'peut_ecrire', v_enseignant AND coalesce(v_ouverte, false),
    'max_caracteres', least(greatest(public.app_config_int('salle.phrase_classe.max_caracteres', 200), 20), 1000),
    'phrase', CASE WHEN v_ouverte THEN (
      SELECT pg_catalog.jsonb_build_object('id', f.id, 'texte', f.texte, 'envoyee_le', f.envoyee_le)
        FROM public.phrases_classe f WHERE f.session_id = p_session_id AND f.retiree_le IS NULL) END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.phrase_classe_envoyer(p_session_id uuid, p_texte text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_texte text := pg_catalog.btrim(p_texte);
  v_max integer := least(greatest(public.app_config_int('salle.phrase_classe.max_caracteres', 200), 20), 1000);
  v_max_seance integer := greatest(public.app_config_int('salle.phrase_classe.max_par_seance', 30), 1);
BEGIN
  IF NOT private.phrase_classe_enseignant(p_session_id) THEN
    RAISE EXCEPTION 'phrase de la classe refusee' USING errcode = '42501';
  END IF;
  -- Le verrou de la séance : deux envois à la suite, une seule phrase à l'écran.
  PERFORM 1 FROM public.sessions s
    WHERE s.id = p_session_id AND s.deleted_at IS NULL AND s.groupe_id IS NOT NULL AND s.status = 'in_progress'
    FOR NO KEY UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'seance non ouverte' USING errcode = '42501';
  END IF;
  IF p_cle IS NULL OR coalesce(v_texte, '') = '' OR pg_catalog.char_length(v_texte) > v_max THEN
    RAISE EXCEPTION 'phrase vide ou trop longue' USING errcode = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.phrases_classe f WHERE f.session_id = p_session_id AND f.cle = p_cle) THEN
    RETURN public.phrase_classe_etat(p_session_id);
  END IF;
  IF (SELECT pg_catalog.count(*) FROM public.phrases_classe f WHERE f.session_id = p_session_id) >= v_max_seance THEN
    RAISE EXCEPTION 'trop de phrases' USING errcode = 'P0001';
  END IF;
  UPDATE public.phrases_classe f SET retiree_le = pg_catalog.clock_timestamp(), retiree_par = auth.uid()
   WHERE f.session_id = p_session_id AND f.retiree_le IS NULL;
  INSERT INTO public.phrases_classe (session_id, auteur_id, texte, cle)
  VALUES (p_session_id, auth.uid(), v_texte, p_cle);
  RETURN public.phrase_classe_etat(p_session_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.phrase_classe_retirer(p_session_id uuid, p_phrase_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.phrase_classe_enseignant(p_session_id) THEN
    RAISE EXCEPTION 'phrase de la classe refusee' USING errcode = '42501';
  END IF;
  -- La phrase nommée seulement : retirer une phrase déjà remplacée ne touche pas la nouvelle.
  UPDATE public.phrases_classe f SET retiree_le = pg_catalog.clock_timestamp(), retiree_par = auth.uid()
   WHERE f.session_id = p_session_id AND f.id = p_phrase_id AND f.retiree_le IS NULL;
  RETURN public.phrase_classe_etat(p_session_id);
END;
$function$;

REVOKE ALL ON FUNCTION public.phrase_classe_etat(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.phrase_classe_envoyer(uuid, text, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.phrase_classe_retirer(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.phrase_classe_etat(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.phrase_classe_envoyer(uuid, text, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.phrase_classe_retirer(uuid, uuid) TO authenticated;

-- L'historique des séances : le corps installé (empreinte vérifiée au-dessus), plus la ligne « phrases ».
CREATE OR REPLACE FUNCTION public.historique_seances_eleve(p_eleve_id uuid, p_limite integer DEFAULT 30)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_groupe uuid;
  v_famille boolean;
  v_ecole boolean;
  v_limite int := least(greatest(coalesce(p_limite, 30), 1), 100);
  v_par_semaine int := private.point_seance_reglage_int('point_seance.a_suivi_par_semaine', 1);
  v_etape uuid;
  v_seances jsonb;
  v_synthese jsonb;
BEGIN
  SELECT m.groupe_id INTO v_groupe
    FROM public.groupe_membres m
    JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
   WHERE m.student_id = p_eleve_id AND m.left_at IS NULL
   ORDER BY m.joined_at DESC, m.groupe_id
   LIMIT 1;

  v_famille := coalesce(
       (public.app_role() = 'student' AND p_eleve_id = v_user)
    OR (public.app_role() = 'guardian' AND p_eleve_id = v_user
        AND EXISTS (SELECT 1 FROM public.student_profiles sp
                     WHERE sp.profile_id = v_user AND sp.titulaire_profile_id = v_user
                       AND sp.deleted_at IS NULL))
    OR (public.app_role() = 'guardian'
        AND EXISTS (SELECT 1 FROM public.profiles p
                     WHERE p.id = p_eleve_id AND p.role = 'student' AND p.deleted_at IS NULL
                       AND p.household_id IS NOT NULL
                       AND p.household_id = public.app_household_id())), false);
  v_ecole := coalesce(
       public.app_role() = 'admin'
    OR (v_groupe IS NOT NULL AND private.cahier_c1_peut_lire_classe(v_groupe)), false);

  -- L'enfant de 6 a 9 ans ne lit pas l'historique avec son compte : son tuteur le lit (charte,
  -- partie 10). Meme regle que les dates du lot 1.
  IF NOT coalesce(v_user IS NOT NULL AND p_eleve_id IS NOT NULL AND public.app_account_valid()
                  AND (v_famille OR v_ecole)
                  AND NOT (NOT v_ecole AND private.dates_retenues(p_eleve_id, v_groupe)), false) THEN
    RAISE EXCEPTION 'historique des seances refuse' USING errcode = '42501';
  END IF;

  SELECT f.niveau_id INTO v_etape FROM public.eleve_etape_en_cours f WHERE f.student_id = p_eleve_id;

  SELECT coalesce(pg_catalog.jsonb_agg(l.ligne ORDER BY l.debut DESC), '[]'::jsonb)
    INTO v_seances
    FROM (
      SELECT s.started_at AS debut,
             pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
               'session_id', s.id,
               'debut', s.started_at,
               'classe', g.libelle,
               'presence', (SELECT t.statut FROM private.presence_temps_reel(s.id, p_eleve_id) t),
               'point', pt.session_id IS NOT NULL,
               -- La famille lit « A suivi » ou « A renforcer », et rien d'autre.
               'reponse', CASE
                 WHEN e.reponse IS NULL THEN NULL
                 WHEN v_ecole THEN e.reponse
                 WHEN e.reponse = 'a_renforcer' THEN 'a_renforcer'
                 WHEN e.reponse = 'pas_ecoute' THEN NULL
                 ELSE 'a_suivi' END,
               'etape', n.nom_humain,
               'page_arret', pt.page_arret,
               'travail', CASE WHEN e.reponse IS NULL THEN NULL
                               WHEN e.reponse = 'a_renforcer' THEN 'cible' ELSE 'relire' END,
               'tire', CASE WHEN v_ecole THEN e.tire END,
               'note', CASE WHEN v_ecole THEN pt.note END,
               -- Ce que l'enseignant a ecrit a la classe, retire de l'ecran ou non ; l'eleve absent aussi le lit.
               'phrases', (SELECT pg_catalog.jsonb_agg(f.texte ORDER BY f.envoyee_le, f.id)
                             FROM public.phrases_classe f WHERE f.session_id = s.id))) AS ligne
        FROM public.session_participants sp
        JOIN public.sessions s ON s.id = sp.session_id AND s.deleted_at IS NULL
        JOIN public.groupes g ON g.id = s.groupe_id
        LEFT JOIN public.point_seance pt ON pt.session_id = s.id
        LEFT JOIN public.point_seance_eleves e ON e.session_id = s.id AND e.student_id = p_eleve_id
        LEFT JOIN public.programme_niveaux n ON n.id = e.niveau_id
       WHERE sp.profile_id = p_eleve_id AND sp.role = 'student' AND sp.deleted_at IS NULL
         AND private.point_seance_tenue(s.id)
       ORDER BY s.started_at DESC
       LIMIT v_limite
    ) l;

  WITH obs AS (
    SELECT e.reponse, e.niveau_id, s.started_at,
           pg_catalog.date_trunc('week', s.started_at AT TIME ZONE coalesce(g.timezone_iana, 'UTC')) AS semaine,
           pg_catalog.row_number() OVER (PARTITION BY e.niveau_id ORDER BY s.started_at DESC) AS recul
      FROM public.point_seance_eleves e
      JOIN public.sessions s ON s.id = e.session_id AND s.deleted_at IS NULL
      JOIN public.groupes g ON g.id = s.groupe_id
     WHERE e.student_id = p_eleve_id AND e.reponse <> 'pas_ecoute'
       AND e.niveau_id IS NOT DISTINCT FROM v_etape
  ),
  defauts AS (
    SELECT least(pg_catalog.count(*), v_par_semaine)::int AS n
      FROM obs WHERE reponse = 'a_suivi' GROUP BY semaine
  )
  SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
           'etape', (SELECT n.nom_humain FROM public.programme_niveaux n WHERE n.id = v_etape),
           'points', (SELECT pg_catalog.count(*)::int FROM obs),
           'acquis', (SELECT pg_catalog.count(*)::int FROM obs WHERE reponse = 'acquis')
                     + coalesce((SELECT pg_catalog.sum(d.n)::int FROM defauts d), 0),
           'a_renforcer', coalesce((SELECT o.reponse = 'a_renforcer' FROM obs o WHERE o.recul = 1), false),
           'a_renforcer_depuis', (SELECT o.started_at FROM obs o
                                   WHERE o.recul = 1 AND o.reponse = 'a_renforcer'),
           'travail', (SELECT CASE WHEN o.reponse = 'a_renforcer' THEN 'cible' ELSE 'relire' END
                         FROM obs o WHERE o.recul = 1),
           'deux_de_suite', CASE WHEN v_ecole THEN
             coalesce((SELECT pg_catalog.count(*) = 2 FROM obs o
                        WHERE o.recul <= 2 AND o.reponse = 'a_renforcer'), false) END))
    INTO v_synthese;

  RETURN pg_catalog.jsonb_build_object(
    'eleve_id', p_eleve_id,
    'lecteur', CASE WHEN v_ecole THEN 'academie' ELSE 'famille' END,
    'synthese', v_synthese,
    'seances', v_seances);
END;
$function$;
