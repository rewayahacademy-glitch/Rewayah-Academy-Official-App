-- EXPORTABLES (directeur, 02/01/2027 : « la liste complète des choses qui seront exportables […] un seul corps »).
--
-- `preparer_liste` notait au journal les listes des élèves, des enseignants et de l'équipe. Elle accepte aussi celles des
-- familles, des classes et des paiements, chacune avec le droit que sa page demande déjà. Les candidatures passent par
-- « enseignants » : ce sont les mêmes dossiers. Corps repris de 20261222700000 ; rien d'autre ne change. Aucune donnée
-- n'est écrite hors du journal.

CREATE OR REPLACE FUNCTION public.preparer_liste(p_quoi text, p_ids uuid[], p_donnees text[], p_forme text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_n integer := coalesce(pg_catalog.cardinality(p_ids), 0);
  v_joindre boolean := coalesce(p_donnees && ARRAY['courriel', 'telephone'], false);
  v_lecteur record;
  v_contacts jsonb := '{}'::jsonb;
BEGIN
  IF p_quoi IS NULL OR p_quoi NOT IN ('eleves', 'enseignants', 'equipe', 'familles', 'classes', 'paiements') THEN
    RAISE EXCEPTION 'liste inconnue' USING ERRCODE = '22023';
  END IF;
  IF p_forme IS NULL OR p_forme NOT IN ('pdf', 'impression', 'tableau') OR v_n NOT BETWEEN 1 AND 500
     OR EXISTS (SELECT 1 FROM pg_catalog.unnest(p_donnees) d WHERE d !~ '^[a-z_]{1,30}$')
     OR coalesce(pg_catalog.cardinality(p_donnees), 0) > 20 THEN
    RAISE EXCEPTION 'liste : demande invalide' USING ERRCODE = '22023';
  END IF;
  -- Un agent qui lit sans les noms n'imprime pas de liste.
  IF public.agent_identite_masquee() THEN
    RAISE EXCEPTION 'liste : acces refuse' USING ERRCODE = '42501';
  END IF;

  IF p_quoi = 'eleves' THEN
    PERFORM private.exiger_capacite('eleves.voir');
    IF v_joindre THEN
      PERFORM private.exiger_capacite('eleves.voir_contact');
      -- Les moyens de joindre d'un élève sont ceux du titulaire de sa famille.
      SELECT coalesce(pg_catalog.jsonb_object_agg(e.id, pg_catalog.jsonb_build_object(
               'courriel', public.courriel_adresse_profil(e.titulaire), 'telephone', e.telephone)), '{}'::jsonb)
        INTO v_contacts
        FROM (SELECT p.id, t.titulaire,
                     (SELECT coalesce(k.telephone, k.telephone_brut)
                        FROM public.candidatures c
                        JOIN public.candidature_contacts k ON k.candidature_id = c.id
                       WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = t.titulaire
                         AND coalesce(k.telephone, k.telephone_brut) IS NOT NULL
                       ORDER BY c.recue_le DESC NULLS LAST, c.id LIMIT 1) AS telephone
                FROM public.profiles p
                JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
                LEFT JOIN public.households h ON h.id = p.household_id AND h.deleted_at IS NULL
                CROSS JOIN LATERAL (SELECT coalesce(h.primary_guardian_id, p.id) AS titulaire) t
               WHERE p.id = ANY (p_ids) AND p.deleted_at IS NULL) e;
    END IF;
  ELSIF p_quoi = 'enseignants' THEN
    -- La même règle que la liste des enseignants : la direction, dans son périmètre.
    SELECT l.* INTO v_lecteur FROM private.cand_lecteur() l;
    IF v_lecteur.profile_id IS NULL OR NOT (v_lecteur.super_admin OR v_lecteur.genre IS NOT NULL) THEN
      RAISE EXCEPTION 'liste : acces refuse' USING ERRCODE = '42501';
    END IF;
    IF v_joindre THEN
      IF NOT (v_lecteur.super_admin OR v_lecteur.contact) THEN
        RAISE EXCEPTION 'liste : acces refuse' USING ERRCODE = '42501';
      END IF;
      SELECT coalesce(pg_catalog.jsonb_object_agg(c.id, pg_catalog.jsonb_build_object(
               'courriel', k.courriel, 'telephone', coalesce(k.telephone, k.telephone_brut))), '{}'::jsonb)
        INTO v_contacts
        FROM public.candidatures c
        JOIN public.candidature_contacts k ON k.candidature_id = c.id
       WHERE c.id = ANY (p_ids) AND c.type_code = 'enseignant'
         AND (v_lecteur.super_admin OR c.genre = v_lecteur.genre);
    END IF;
  ELSIF p_quoi = 'familles' THEN
    -- La même règle que `lister_familles`.
    PERFORM private.exiger_capacite('eleves.voir');
    IF v_joindre THEN
      PERFORM private.exiger_capacite('eleves.voir_contact');
      SELECT coalesce(pg_catalog.jsonb_object_agg(h.id, pg_catalog.jsonb_build_object(
               'courriel', public.courriel_adresse_profil(h.primary_guardian_id),
               'telephone', (SELECT coalesce(k.telephone, k.telephone_brut)
                               FROM public.candidatures c
                               JOIN public.candidature_contacts k ON k.candidature_id = c.id
                              WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = h.primary_guardian_id
                                AND coalesce(k.telephone, k.telephone_brut) IS NOT NULL
                              ORDER BY c.recue_le DESC NULLS LAST, c.id LIMIT 1))), '{}'::jsonb)
        INTO v_contacts
        FROM public.households h
       WHERE h.id = ANY (p_ids) AND h.deleted_at IS NULL AND h.primary_guardian_id IS NOT NULL;
    END IF;
  ELSIF p_quoi = 'classes' THEN
    -- La même règle que `lister_classes`. Une classe n'a pas de moyen de joindre.
    PERFORM private.exiger_capacite('classes.voir');
  ELSIF p_quoi = 'paiements' THEN
    -- La même règle que `eleves_pour_paiement`. Jamais de moyen de joindre sur une liste d'argent.
    IF NOT private.fac_saisisseur() THEN
      RAISE EXCEPTION 'liste : acces refuse' USING ERRCODE = '42501';
    END IF;
  ELSE
    PERFORM private.exiger_capacite('equipe.voir');
    IF v_joindre THEN
      PERFORM private.exiger_capacite('equipe.capacites');
      SELECT coalesce(pg_catalog.jsonb_object_agg(p.id, pg_catalog.jsonb_build_object(
               'courriel', public.courriel_adresse_profil(p.id))), '{}'::jsonb)
        INTO v_contacts
        FROM public.profiles p
       WHERE p.id = ANY (p_ids) AND p.deleted_at IS NULL AND p.role IN ('associe', 'teacher', 'accountant');
    END IF;
  END IF;

  PERFORM public.log_sensitive_access('liste_imprimee', p_quoi, NULL,
    pg_catalog.jsonb_build_object('nombre', v_n, 'donnees', pg_catalog.to_jsonb(p_donnees), 'forme', p_forme));
  RETURN v_contacts;
END;
$function$;
REVOKE ALL ON FUNCTION public.preparer_liste(text, uuid[], text[], text) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.preparer_liste(text, uuid[], text[], text) TO authenticated;
COMMENT ON FUNCTION public.preparer_liste(text, uuid[], text[], text) IS
  'EXPORTABLES : note au journal une liste imprimee par la direction et rend, si on les demande et si on y a '
  'droit, les moyens de joindre de ces personnes. 500 personnes au plus.';
