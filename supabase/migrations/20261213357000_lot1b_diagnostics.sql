-- Lot 1-B (13/12/2026), lignes 7, 8, 64, 65 et 73 de l'inventaire : lectures de diagnostic
-- pour la direction, sans écran. Aucune donnée n'est corrigée ici : la fonction ne fait que
-- compter, et rendre les identifiants de profils (jamais un nom, un courriel ou un numéro).
--
--   comptesSansProfil (8, 64) : comptes d'authentification sans profil, par étape atteinte
--     (courriel non confirmé, confirmé jamais connecté, déjà connecté), tous âges confondus
--     (aucun découpage par date). Ces comptes n'ont pas d'identifiant de profil : seuls les
--     nombres sont rendus.
--   enfants (7) : enfants sans foyer, foyers sans titulaire, enfants sans ligne d'inscription
--     liée (candidature_apprenants.profil_eleve_id).
--   admisSansClasse (65) : élèves officiels sans classe, dont ceux sans aucune demande d'horaire.
--     La base ne garde aucune trace de « l'ouverture des horaires » : la seule cause mesurable
--     est l'absence de demande.
--   fuseau (73) : foyers à « Europe/Paris » (valeur par défaut de la colonne) qu'aucune demande
--     ni aucune candidature ne confirme ; candidatures en cours sans fuseau.
--
-- Garde : capacité eleves.voir (private.exiger_capacite). Migration purement additive.

CREATE OR REPLACE FUNCTION public.diagnostics_eleves_direction()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_jour date := (pg_catalog.now() AT TIME ZONE 'UTC')::date;
  v_comptes jsonb;
  v_enfants jsonb;
  v_admis jsonb;
  v_fuseau jsonb;
BEGIN
  PERFORM private.exiger_capacite('eleves.voir');

  SELECT pg_catalog.jsonb_build_object(
           'total', pg_catalog.count(*),
           'courrielNonConfirme', pg_catalog.count(*) FILTER (WHERE u.email_confirmed_at IS NULL),
           'confirmeJamaisConnecte', pg_catalog.count(*) FILTER (
              WHERE u.email_confirmed_at IS NOT NULL AND u.last_sign_in_at IS NULL),
           'dejaConnecte', pg_catalog.count(*) FILTER (WHERE u.last_sign_in_at IS NOT NULL))
    INTO v_comptes
    FROM auth.users u
   WHERE NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = u.id);

  WITH enfants AS (
    SELECT p.id, p.household_id
      FROM public.profiles p
      JOIN public.student_profiles sp ON sp.profile_id = p.id AND sp.deleted_at IS NULL
     WHERE p.deleted_at IS NULL AND p.role::text = 'student'
       AND p.id <> coalesce((SELECT h.primary_guardian_id FROM public.households h
                              WHERE h.id = p.household_id), '00000000-0000-0000-0000-000000000000'::uuid)
  )
  SELECT pg_catalog.jsonb_build_object(
           'total', (SELECT pg_catalog.count(*) FROM enfants),
           'sansFoyer', coalesce((SELECT pg_catalog.jsonb_agg(e.id ORDER BY e.id) FROM enfants e
                                   WHERE e.household_id IS NULL), '[]'::jsonb),
           'foyerSansTitulaire', coalesce((SELECT pg_catalog.jsonb_agg(h.id ORDER BY h.id)
                                     FROM public.households h
                                    WHERE h.deleted_at IS NULL AND h.primary_guardian_id IS NULL
                                      AND EXISTS (SELECT 1 FROM enfants e WHERE e.household_id = h.id)),
                                   '[]'::jsonb),
           'sansLigneInscription', coalesce((SELECT pg_catalog.jsonb_agg(e.id ORDER BY e.id) FROM enfants e
                                   WHERE NOT EXISTS (SELECT 1 FROM public.candidature_apprenants ca
                                                      WHERE ca.profil_eleve_id = e.id)), '[]'::jsonb))
    INTO v_enfants;

  WITH officiels AS (
    SELECT sp.profile_id AS id
      FROM public.student_profiles sp
     WHERE sp.deleted_at IS NULL AND private.ge_est_officiel(sp.profile_id)
       AND private.ge_phase(sp.profile_id, v_jour) <> 'parti'
  ), sans_classe AS (
    SELECT o.id FROM officiels o
     WHERE NOT EXISTS (SELECT 1 FROM public.groupe_membres gm
                         JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
                        WHERE gm.student_id = o.id AND gm.left_at IS NULL)
  )
  SELECT pg_catalog.jsonb_build_object(
           'officiels', (SELECT pg_catalog.count(*) FROM officiels),
           'sansClasse', (SELECT pg_catalog.count(*) FROM sans_classe),
           'sansClasseNiDemande', coalesce((SELECT pg_catalog.jsonb_agg(s.id ORDER BY s.id) FROM sans_classe s
                                   WHERE NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                                                      WHERE d.eleve_id = s.id)), '[]'::jsonb))
    INTO v_admis;

  SELECT pg_catalog.jsonb_build_object(
           'foyersParisNonConfirme', coalesce((SELECT pg_catalog.jsonb_agg(h.id ORDER BY h.id)
              FROM public.households h
             WHERE h.deleted_at IS NULL AND h.timezone = 'Europe/Paris'
               AND NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille d
                                 JOIN public.profiles m ON m.id = d.eleve_id
                                WHERE m.household_id = h.id)
               AND NOT EXISTS (SELECT 1 FROM public.candidatures c
                                WHERE c.profile_id = h.primary_guardian_id AND c.fuseau_iana IS NOT NULL)),
              '[]'::jsonb),
           'candidaturesEnCoursSansFuseau', (SELECT pg_catalog.jsonb_build_object(
               'famille', pg_catalog.count(*) FILTER (WHERE c.type_code <> 'enseignant'),
               'enseignant', pg_catalog.count(*) FILTER (WHERE c.type_code = 'enseignant'))
              FROM public.candidatures c
             WHERE c.issue = 'en_cours' AND c.fuseau_iana IS NULL))
    INTO v_fuseau;

  RETURN pg_catalog.jsonb_build_object(
    'jour', v_jour,
    'comptesSansProfil', v_comptes,
    'enfants', v_enfants,
    'admisSansClasse', v_admis,
    'fuseau', v_fuseau);
END;
$fn$;

REVOKE ALL ON FUNCTION public.diagnostics_eleves_direction() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.diagnostics_eleves_direction() FROM anon;
GRANT EXECUTE ON FUNCTION public.diagnostics_eleves_direction() TO authenticated;
