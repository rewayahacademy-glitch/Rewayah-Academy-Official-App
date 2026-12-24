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
-- Réglages de la direction : salle.phrase_classe.max_caracteres (200) et salle.phrase_classe.max_par_seance (30).
-- Rejouée, elle s'arrête sans rien changer.

DO $preflight$
BEGIN
  IF pg_catalog.md5(pg_catalog.pg_get_functiondef('public.historique_seances_eleve(uuid,integer)'::pg_catalog.regprocedure))
     <> '4988a4cbb6c7a622cf7cc6c353756f6f' THEN
    RAISE EXCEPTION 'ecrire a la classe : historique_seances_eleve a change, rien n''est installe';
  END IF;
  IF pg_catalog.to_regclass('public.phrases_classe') IS NOT NULL THEN
    RAISE EXCEPTION 'ecrire a la classe : deja installe, rien n''est refait';
  END IF;
END;
$preflight$;

INSERT INTO public.app_config (key, value) VALUES
  ('salle.phrase_classe.max_caracteres', '200'::jsonb),
  ('salle.phrase_classe.max_par_seance', '30'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE TABLE public.phrases_classe (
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
CREATE UNIQUE INDEX phrases_classe_a_l_ecran_uidx
  ON public.phrases_classe (session_id) WHERE retiree_le IS NULL;
ALTER TABLE public.phrases_classe ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.phrases_classe FROM PUBLIC, anon, authenticated;

COMMENT ON TABLE public.phrases_classe IS
  'Ce que l''enseignant écrit à toute la classe pendant une séance. Table fermée : trois fonctions, et l''historique.';

CREATE FUNCTION private.phrase_classe_enseignant(p_session_id uuid)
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

CREATE FUNCTION public.phrase_classe_etat(p_session_id uuid)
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

CREATE FUNCTION public.phrase_classe_envoyer(p_session_id uuid, p_texte text, p_cle uuid)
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

CREATE FUNCTION public.phrase_classe_retirer(p_session_id uuid, p_phrase_id uuid)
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

-- L'historique des séances : le corps en service (celui du 24/12, qui rend aussi la mesure de la présence) est repris tel
-- quel, avec une rubrique de plus. Rien n'est recopié ici : aucune ligne de ce matin ne peut se perdre.
DO $historique$
DECLARE
  v_f constant pg_catalog.regprocedure := 'public.historique_seances_eleve(uuid,integer)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_ancre constant text := $a$'note', CASE WHEN v_ecole THEN pt.note END$a$;
BEGIN
  IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, v_ancre), 1) <> 2 THEN
    RAISE EXCEPTION 'ecrire a la classe : historique inattendu, rien n''est installe';
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_ancre, v_ancre || E',\n'
    || $a$               -- Ce que l'enseignant a écrit à la classe, retiré de l'écran ou non ; l'élève absent aussi le lit.$a$ || E'\n'
    || $a$               'phrases', (SELECT pg_catalog.jsonb_agg(f.texte ORDER BY f.envoyee_le, f.id)$a$ || E'\n'
    || $a$                             FROM public.phrases_classe f WHERE f.session_id = s.id)$a$);
END
$historique$;
