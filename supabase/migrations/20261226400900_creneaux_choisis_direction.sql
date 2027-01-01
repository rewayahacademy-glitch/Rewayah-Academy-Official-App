-- CLASSE-ET-PAIEMENT D (directeur, 31/12/2026 : « les eleves choisissent un creneau [...] impossible pour la direction de
-- savoir l'heure et le creneau choisis »). Le choix vit sur la demande vivante (public.demandes_horaires_famille) ; les
-- listes, le dossier et le placement n'en disaient que « A choisi : en classe ». Une seule lecture, pour tous ces ecrans.
-- Rien n'est modifie ; une application plus ancienne ne l'appelle pas. Rejouable.

CREATE OR REPLACE FUNCTION public.creneaux_choisis_direction(p_eleves uuid[])
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT coalesce(private.a_capacite('eleves.voir') OR private.a_capacite('classes.voir')
                  OR private.a_capacite('inscriptions.voir'), false) THEN
    RAISE EXCEPTION 'CreneauxNonAutorises' USING ERRCODE = '42501';
  END IF;
  IF p_eleves IS NULL OR pg_catalog.cardinality(p_eleves) > 200 THEN
    RAISE EXCEPTION 'CreneauxParametresInvalides' USING ERRCODE = '22023';
  END IF;
  RETURN coalesce((
    SELECT pg_catalog.jsonb_object_agg(d.eleve_id::text, pg_catalog.jsonb_build_object(
             'demande', d.id,
             'etat', d.etat,
             'format', d.format,
             'fuseau', d.fuseau_iana,
             'creneaux', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                            'jour', d.jours[i], 'heure', d.heures_locales[i], 'minute', coalesce(d.minutes_locales[i], 0))
                            ORDER BY d.jours[i], d.heures_locales[i]), '[]'::jsonb)
                            FROM pg_catalog.generate_subscripts(d.jours, 1) i)))
      FROM public.demandes_horaires_famille d
     -- Une seule demande vivante par eleve (index demandes_horaires_famille_eleve_active).
     WHERE d.eleve_id = ANY (p_eleves)
       AND d.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte')), '{}'::jsonb);
END;
$$;

REVOKE ALL ON FUNCTION public.creneaux_choisis_direction(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.creneaux_choisis_direction(uuid[]) TO authenticated, service_role;
COMMENT ON FUNCTION public.creneaux_choisis_direction(uuid[]) IS
  'Direction : le jour et l''heure choisis par la famille de chaque eleve, dans son fuseau (demande vivante).';
