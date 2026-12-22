-- VERIFIER-FAITS (directeur, 22/12/2026 : « il faut aussi que tu sois sûr qu'il donne assez d'infos nécessaires pour
-- s'assurer que le document est authentique »).
--
-- `verifier_document` rend, en plus, les faits du papier qu'un faussaire changerait d'abord :
--   * un engagement signé : lequel, sa version, le jour de la signature, sa langue, et l'empreinte du texte, entière,
--     telle que le papier la porte (la page montrait jusqu'ici le début d'une autre empreinte, absente du papier : qui
--     comparait avec soin refusait un vrai contrat) ;
--   * un certificat d'inscription : membre depuis quand, et le rythme ;
--   * un reçu : le montant payé, sa devise, le jour et la référence, jamais le détail par enfant.
-- Toujours tu : le nom de famille entier, la photo, l'âge, la classe, les enfants d'un foyer, le motif d'une annulation.
-- Même signature, mêmes droits, mêmes plafonds, mêmes états. Aucune table ne change.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.verifier_document(text)') IS NULL
     OR pg_catalog.to_regprocedure('public.emettre_recu(bigint,text)') IS NULL THEN
    RAISE EXCEPTION 'verification : le registre et les documents attestes d''abord, rien n''est installe';
  END IF;
END
$preflight$;

-- Ce que le papier montre de propre à sa sorte ; objet vide pour un papier qui n'a rien de plus à comparer.
CREATE FUNCTION private.documents_faits_publics(d public.documents_emis)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_strip_nulls(CASE d.type
    WHEN 'engagement_signe' THEN pg_catalog.jsonb_build_object(
      'sorte', d.imprime ->> 'sorte', 'version', d.imprime ->> 'version', 'langue', d.imprime ->> 'langue',
      'signe_le', pg_catalog.left(d.imprime ->> 'signe_le', 10), 'empreinte_texte', d.imprime ->> 'empreinte_texte')
    WHEN 'certificat_inscription' THEN pg_catalog.jsonb_build_object(
      'membre_depuis', d.imprime ->> 'membre_depuis', 'seances', d.imprime -> 'seances_semaine',
      'minutes', d.imprime -> 'minutes')
    WHEN 'recu_paiement' THEN pg_catalog.jsonb_build_object(
      'total_mineur', d.imprime -> 'total_mineur', 'devise', d.imprime ->> 'devise',
      'paye_le', d.imprime ->> 'paye_le', 'reference', d.imprime ->> 'reference')
    ELSE '{}'::pg_catalog.jsonb END);
$function$;

CREATE OR REPLACE FUNCTION public.verifier_document(p_code text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_code text := private.documents_code_lire(p_code);
  v_etat text;
  v_base jsonb;
  d      public.documents_emis;
BEGIN
  -- Compte avant de regarder le code : une saisie fausse coute autant qu'une bonne.
  IF NOT private.plafond_horaire(private.documents_seau_visiteur(),
           public.app_config_int('documents.verifications_par_heure_par_visiteur', 60))
     OR NOT private.plafond_horaire('documents-total',
           public.app_config_int('documents.verifications_par_heure', 3000)) THEN
    RAISE EXCEPTION 'trop de verifications' USING ERRCODE = 'PT429';
  END IF;

  IF v_code IS NOT NULL THEN
    SELECT x.* INTO d FROM public.documents_emis x WHERE x.code = v_code;
  END IF;
  IF d.id IS NULL THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'inconnu');
  END IF;

  IF d.efface_le IS NULL AND (d.empreinte IS DISTINCT FROM private.documents_empreinte(d)
                              OR d.sceau IS DISTINCT FROM private.documents_sceau(d)) THEN
    RETURN pg_catalog.jsonb_build_object('etat', 'altere');
  END IF;

  v_etat := CASE
    WHEN d.etat <> 'valide' THEN d.etat
    WHEN d.type = 'carte_membre' AND NOT private.documents_toujours_membre(d.titulaire_id, d.espace) THEN 'annule'
    WHEN d.expire_le <= pg_catalog.clock_timestamp() THEN 'expire'
    ELSE 'authentique' END;
  v_base := pg_catalog.jsonb_build_object(
    'etat', v_etat, 'type', d.type,
    'emis_le', pg_catalog.to_char(d.emis_le AT TIME ZONE private.documents_fuseau(), 'YYYY-MM-DD'),
    'clos_le', pg_catalog.to_char(d.clos_le AT TIME ZONE private.documents_fuseau(), 'YYYY-MM-DD'));
  IF v_etat IN ('annule', 'remplace') THEN
    RETURN v_base;
  END IF;
  RETURN v_base || pg_catalog.jsonb_build_object(
    'prenom', d.imprime ->> 'prenom',
    'initiale', nullif(pg_catalog.upper(pg_catalog.left(pg_catalog.btrim(d.imprime ->> 'nom'), 1)), ''),
    'matricule', d.imprime ->> 'matricule',
    'fait', d.imprime ->> 'fait',
    'fonction', d.imprime ->> 'fonction',
    'genre', d.imprime ->> 'genre',
    'valable_jusqu_au', d.imprime ->> 'valable_jusqu_au',
    'faits', private.documents_faits_publics(d));
END;
$function$;

ALTER FUNCTION private.documents_faits_publics(public.documents_emis) OWNER TO postgres;
REVOKE ALL ON FUNCTION private.documents_faits_publics(public.documents_emis)
  FROM PUBLIC, anon, authenticated, service_role, agent_ro;

COMMENT ON FUNCTION public.verifier_document(text) IS
  'Verification publique d''un document par son code. Plafonnee par visiteur et au total (HTTP 429). Contenu '
  'minimal : etat, type, prenom et initiale, matricule, fait, dates, et les faits propres a la sorte de papier '
  '(private.documents_faits_publics).';

DO $postflight$
BEGIN
  IF NOT pg_catalog.has_function_privilege('anon', 'public.verifier_document(text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.documents_faits_publics(public.documents_emis)', 'EXECUTE')
  THEN
    RAISE EXCEPTION 'verification : les droits ne sont pas ceux attendus, rien n''est installe';
  END IF;
END
$postflight$;
