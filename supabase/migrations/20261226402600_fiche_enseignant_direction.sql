-- La fiche imprimable d'un enseignant, lue par la direction (lot PAPIERS, 02/01/2027).
--
-- La liste des enseignants designe une personne par sa candidature ; aucune fonction ne
-- rendait a la direction le compte, les classes et leurs horaires de cette personne.
-- Lecture seule, aucun courriel, aucun telephone. Meme portee que `lister_enseignants` :
-- direction active, meme genre (ou exception du super administrateur). NULL si la
-- candidature n'est pas celle d'un enseignant lisible.

CREATE FUNCTION public.fiche_enseignant_direction(p_candidature uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_lecteur uuid;
  v_genre public.gender;
  v_super boolean;
  v_c public.candidatures%ROWTYPE;
BEGIN
  IF NOT coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false) THEN
    RAISE EXCEPTION 'fiche enseignant reservee a la direction active' USING ERRCODE = '42501';
  END IF;
  SELECT l.profile_id, l.genre, l.super_admin INTO v_lecteur, v_genre, v_super
    FROM private.cand_lecteur() l;
  IF v_lecteur IS NULL OR NOT (v_super OR v_genre IS NOT NULL) THEN
    RAISE EXCEPTION 'genre du lecteur inconnu : aucun enseignant lisible' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_c FROM public.candidatures c
   WHERE c.id = p_candidature AND c.type_code = 'enseignant' AND (v_super OR c.genre = v_genre);
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN (
    SELECT pg_catalog.jsonb_build_object(
      'profilId', p.id,
      'reference', v_c.reference,
      'prenom', CASE WHEN public.agent_identite_masquee() THEN NULL
                     ELSE coalesce(nullif(pg_catalog.btrim(p.first_name), ''), v_c.nom_latin, v_c.nom_complet) END,
      'nom', CASE WHEN public.agent_identite_masquee() THEN NULL
                  ELSE nullif(pg_catalog.btrim(p.last_name), '') END,
      'genre', coalesce(p.gender, v_c.genre)::text,
      'fuseau', tp.timezone_iana,
      'mot', nullif(pg_catalog.btrim(coalesce(tp.mot_presentation, '')), ''),
      'paysOrigine', tp.pays_origine,
      'paysResidence', coalesce(tp.pays_residence, v_c.pays_residence),
      'langues', pg_catalog.to_jsonb(coalesce(tp.languages, '{}'::text[])),
      'memorisation', r.reponses ->> 'niveauMemorisationDeclare',
      'riwayat', CASE WHEN pg_catalog.jsonb_typeof(r.reponses -> 'riwayat') = 'array'
                      THEN r.reponses -> 'riwayat' ELSE '[]'::jsonb END,
      'classes', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'id', g.id,
                 'libelle', g.libelle,
                 'fuseau', g.timezone_iana,
                 'eleves', (SELECT pg_catalog.count(*)::int FROM public.groupe_membres m
                             WHERE m.groupe_id = g.id AND m.left_at IS NULL),
                 'creneaux', coalesce(
                   (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                             'jour', k.weekday, 'heure', k.hour_local, 'minute', k.minute_local,
                             'duree', k.duree_minutes) ORDER BY k.weekday, k.hour_local, k.minute_local)
                      FROM public.groupe_creneaux k WHERE k.groupe_id = g.id), '[]'::jsonb)
               ) ORDER BY g.libelle, g.id)
          FROM public.groupes g
         WHERE g.teacher_id = p.id AND g.ended_at IS NULL), '[]'::jsonb))
      FROM public.profiles p
      LEFT JOIN public.teacher_profiles tp ON tp.profile_id = p.id AND tp.deleted_at IS NULL
      LEFT JOIN LATERAL (
        SELECT cr.reponses FROM public.candidature_reponses cr
         WHERE cr.candidature_id = v_c.id AND NOT cr.brouillon
         ORDER BY cr.soumis_le DESC NULLS LAST, cr.version DESC
         LIMIT 1
      ) r ON true
     WHERE p.id = v_c.profile_id AND p.deleted_at IS NULL
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.fiche_enseignant_direction(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fiche_enseignant_direction(uuid) TO authenticated;

COMMENT ON FUNCTION public.fiche_enseignant_direction(uuid) IS
  'PAPIERS (02/01/2027) : la fiche imprimable d''un enseignant, lue par la direction a partir de sa candidature '
  '(compte, pays, langues, memorisation, lectures, classes et horaires). Lecture seule, aucun contact.';
