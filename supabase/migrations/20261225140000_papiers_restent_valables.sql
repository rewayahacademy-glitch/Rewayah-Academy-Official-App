-- PAPIERS-VALABLES (pilote, 22/12/2026) : un certificat remis à une école reste vrai quand la famille en imprime un autre.
--
-- Avant : créer le certificat en arabe après le certificat en français, ou un nouveau le lendemain pour la banque,
-- faisait dire « remplacé » au premier. Qui le vérifiait croyait à un papier périmé. Désormais chacun vaut jusqu'à la
-- date qu'il porte (trois mois) ; deux touchers le même jour dans la même langue rendent toujours le même.
-- Même signature, mêmes droits, mêmes refus, même plafond. Les certificats déjà émis ne changent pas.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.emettre_certificat_inscription(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'papiers : 20261222800000 d''abord, rien n''est installe';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION public.emettre_certificat_inscription(p_eleve uuid, p_langue text DEFAULT 'fr')
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_p       public.profiles;
  v_e       record;
  v_c       record;
  v_fin     date := (private.ge_jour() + interval '3 months')::date;
  v_imprime jsonb;
  d         public.documents_emis;
BEGIN
  IF coalesce(private.documents_droit(p_eleve), '') NOT IN ('soi', 'tuteur', 'direction') THEN
    RAISE EXCEPTION 'certificat : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RAISE EXCEPTION 'langue' USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('certificat:' || p_eleve::text, 0));
  SELECT e.* INTO v_e FROM private.documents_espaces(p_eleve) e WHERE e.espace = 'eleve';
  SELECT c.* INTO v_c FROM private.documents_classe(p_eleve) c;
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_eleve;
  IF v_e.espace IS NULL OR v_c.classe IS NULL OR coalesce(v_c.seances, 0) = 0
     OR coalesce(pg_catalog.btrim(v_p.first_name), '') = '' OR coalesce(pg_catalog.btrim(v_p.last_name), '') = ''
     OR coalesce(v_p.immutable_id, '') = '' THEN
    RAISE EXCEPTION 'certificat : cet eleve n''a pas de classe, ou son nom est incomplet' USING ERRCODE = 'P0002';
  END IF;
  v_imprime := pg_catalog.jsonb_build_object(
    'fait', 'eleve', 'prenom', v_p.first_name, 'nom', v_p.last_name, 'genre', v_p.gender, 'matricule', v_p.immutable_id,
    'langue', p_langue, 'membre_depuis', v_e.membre_depuis, 'classe', v_c.classe, 'classe_depuis', v_c.depuis,
    'seances_semaine', v_c.seances, 'minutes', v_c.minutes, 'individuel', v_c.individuel, 'valable_jusqu_au', v_fin);
  -- Deux touchers le même jour, dans la même langue, rendent le même certificat.
  SELECT x.* INTO d FROM public.documents_emis x
   WHERE x.titulaire_id = p_eleve AND x.type = 'certificat_inscription' AND x.etat = 'valide' AND x.imprime = v_imprime
   ORDER BY x.emis_le DESC LIMIT 1;
  IF d.id IS NOT NULL THEN
    RETURN private.documents_atteste_json(d);
  END IF;
  IF NOT private.plafond_horaire('documents-emission:' || auth.uid()::text,
                                 public.app_config_int('documents.emissions_par_heure', 30)) THEN
    RAISE EXCEPTION 'certificat : trop de documents crees dans l''heure' USING ERRCODE = 'PT429';
  END IF;
  d := private.documents_inscrire('certificat_inscription', 'eleve', p_eleve, auth.uid(),
    ((v_fin + 1)::timestamp AT TIME ZONE private.documents_fuseau()), v_imprime, NULL);
  PERFORM public.log_sensitive_access('certificat_inscription_emis', 'documents_emis', d.id::text,
    pg_catalog.jsonb_build_object('profil_id', p_eleve, 'langue', p_langue));
  RETURN private.documents_atteste_json(d);
END;
$function$;

COMMENT ON FUNCTION public.emettre_certificat_inscription(uuid, text) IS
  'Le certificat d''inscription d''un eleve qui a une classe : lui-meme s''il est adulte, le tuteur de son enfant '
  'mineur, ou la direction ; valable trois mois, meme si un autre est cree ensuite. Journal : certificat_inscription_emis.';

DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.emettre_certificat_inscription(uuid,text)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.emettre_certificat_inscription(uuid,text)', 'EXECUTE')
  THEN
    RAISE EXCEPTION 'papiers : les droits ne sont pas ceux attendus, rien n''est installe';
  END IF;
END
$postflight$;
