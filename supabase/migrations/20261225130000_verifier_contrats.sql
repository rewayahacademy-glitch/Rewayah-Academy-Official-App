-- VERIFIER-CONTRATS (directeur, 22/12/2026 : « il doit y avoir un QR code pour vérifier sur le site […] savoir que le
-- contrat il a bien été délivré par l'académie et aussi daté » ; « qu'il donne assez d'infos nécessaires »).
--
-- La page publique dit, en plus, ce qu'une administration compare sur un contrat et sur un papier de démarche :
--   * un contrat : qui l'a signé pour l'académie, quand, et s'il court encore aujourd'hui ;
--   * une attestation de collaboration : depuis quand, le jour du contrat, les classes, les séances et les heures ;
--   * un relevé d'activité : la période, les séances et les heures ;
--   * un relevé des versements : la période, le nombre de versements et le total par monnaie, comme un reçu.
-- Toujours tu : le nom de famille entier, la naissance, la nationalité, l'adresse, le passeport, le pays, les élèves
-- d'une famille, les taux et les prix d'un contrat, le détail de chaque versement.
-- Même fonction, mêmes droits, mêmes plafonds. Aucune table ne change.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.documents_faits_publics(public.documents_emis)') IS NULL
     OR pg_catalog.to_regprocedure('private.contrat_etat(uuid)') IS NULL THEN
    RAISE EXCEPTION 'verification des contrats : 20261223300000 et 20261225100000 d''abord, rien n''est installe';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.documents_faits_publics(d public.documents_emis)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_strip_nulls(CASE d.type
    WHEN 'engagement_signe' THEN pg_catalog.jsonb_build_object(
      'sorte', d.imprime ->> 'sorte', 'version', d.imprime ->> 'version', 'langue', d.imprime ->> 'langue',
      'signe_le', pg_catalog.left(d.imprime ->> 'signe_le', 10), 'empreinte_texte', d.imprime ->> 'empreinte_texte',
      'academie_signataire', d.imprime ->> 'academie_signataire',
      'academie_signe_le', pg_catalog.left(d.imprime ->> 'academie_signe_le', 10),
      -- L'état d'aujourd'hui, pas celui du jour où le papier a été créé.
      'etat_contrat', CASE WHEN d.imprime ->> 'contrat_id' IS NOT NULL
                           THEN private.contrat_etat((d.imprime ->> 'contrat_id')::uuid) END)
    WHEN 'attestation_activite' THEN pg_catalog.jsonb_build_object(
      'sorte', d.imprime ->> 'sorte', 'depuis', d.imprime ->> 'depuis',
      'contrat_signe_le', d.imprime ->> 'contrat_signe_le', 'classes', d.imprime -> 'classes',
      'nombre_seances', d.imprime -> 'seances', 'duree_minutes', d.imprime -> 'minutes',
      'du', d.imprime ->> 'du', 'au', d.imprime ->> 'au')
    WHEN 'releve_seances' THEN pg_catalog.jsonb_build_object(
      'sorte', d.imprime ->> 'sorte', 'du', d.imprime ->> 'du', 'au', d.imprime ->> 'au',
      'nombre_seances', d.imprime -> 'seances', 'duree_minutes', d.imprime -> 'minutes')
    WHEN 'releve_versements' THEN pg_catalog.jsonb_build_object(
      'sorte', d.imprime ->> 'sorte', 'du', d.imprime ->> 'du', 'au', d.imprime ->> 'au',
      'nombre_versements', CASE WHEN pg_catalog.jsonb_typeof(d.imprime -> 'lignes') = 'array'
                                THEN pg_catalog.jsonb_array_length(d.imprime -> 'lignes') END,
      'totaux', d.imprime -> 'totaux')
    WHEN 'certificat_inscription' THEN pg_catalog.jsonb_build_object(
      'membre_depuis', d.imprime ->> 'membre_depuis', 'seances', d.imprime -> 'seances_semaine',
      'minutes', d.imprime -> 'minutes')
    WHEN 'recu_paiement' THEN pg_catalog.jsonb_build_object(
      'total_mineur', d.imprime -> 'total_mineur', 'devise', d.imprime ->> 'devise',
      'paye_le', d.imprime ->> 'paye_le', 'reference', d.imprime ->> 'reference')
    ELSE '{}'::pg_catalog.jsonb END);
$function$;

ALTER FUNCTION private.documents_faits_publics(public.documents_emis) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.documents_faits_publics(public.documents_emis)
  FROM PUBLIC, anon, authenticated, service_role, agent_ro;

DO $postflight$
BEGIN
  IF NOT pg_catalog.has_function_privilege('anon', 'public.verifier_document(text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.documents_faits_publics(public.documents_emis)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.documents_faits_publics(public.documents_emis)', 'EXECUTE')
  THEN
    RAISE EXCEPTION 'verification des contrats : les droits ne sont pas ceux attendus, rien n''est installe';
  END IF;
END
$postflight$;
