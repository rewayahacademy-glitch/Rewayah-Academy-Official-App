-- GESTION-ELEVES CONTACT-FAMILLE (29/11/2026, decision C9 du directeur : le formulaire dit « e-mail ») : la direction
-- ecrit un e-mail a une famille depuis la page Famille, hors demande d'inscription. Un seul geste :
--   public.contacter_famille(p_foyer uuid, p_sujet text, p_message text, p_cle_idempotence text) -> jsonb
-- Memes briques que `contacter_admission` (admission lot C) : `courriel_enfiler` (modele `message_libre`, file
-- `courriels_sortants`) et `log_sensitive_access` ; la garde, l'idempotence et le journal sont ceux du socle GE.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE (a lire d'abord)
--  1. La capacite est `messages.ecrire_familles` (catalogue du socle : defaut collaborateur faux, delegable). Le
--     contrat §2.2 la decrit comme « ecrire dans l'application » ; ce geste l'utilise pour le courriel : a confirmer
--     par le directeur si une capacite distincte est voulue.
--  2. Le contrat donne `p_cle uuid`, la demande donne `p_cle_idempotence text` (comme `contacter_admission`). La cle
--     texte est acceptee ainsi : un UUID valide est pris tel quel ; toute autre cle de 8 a 200 signes est reduite
--     a un UUID par md5 (meme texte, meme UUID).
--  3. Motif implicite = le sujet (journal seulement). Un sujet de 1 ou 2 signes est accepte, mais le journal n'en
--     garde pas de motif (le socle exige 3 signes au moins).
--  4. Destinataire = titulaire du foyer (`private.ge_titulaire_du_foyer` : titulaire declare, sinon premier adulte
--     tuteur). Un compte enfant est refuse par `courriel_enfiler` (adresse technique) : `titulaire_sans_adresse`.
--  5. Categorie de courriel `direction` (essentielle : pas de lien de desinscription, comme un message de la
--     direction). Le courriel est mis en file ; son envoi reel est celui de la file existante, non prouve ici.
--  6. Rien n'est lu cote Flutter : l'adaptateur et l'ecran restent a faire.
--
-- Additif : aucune donnee existante n'est touchee, aucun mot d'effacement, pas de BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_conclure(text,uuid,jsonb,text,jsonb,jsonb,text,uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_refuser(text,jsonb,text,jsonb,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_verrouiller(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_titulaire_du_foyer(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.courriel_adresse_profil(uuid)') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL THEN
    RAISE EXCEPTION 'CONTACT-FAMILLE : installer d''abord le socle et PERSONNES (20261210115000, 20261210130000)';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.capacites_catalogue c WHERE c.code = 'messages.ecrire_familles') THEN
    RAISE EXCEPTION 'CONTACT-FAMILLE : la capacite messages.ecrire_familles manque au catalogue';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.courriel_categories c WHERE c.code = 'direction' AND c.active) THEN
    RAISE EXCEPTION 'CONTACT-FAMILLE : la categorie de courriel direction manque ou est inactive';
  END IF;
END
$preflight$;

-- Le catalogue des gestes d'abord : ge_ouvrir y lit la capacite. Agent : `jamais` (le contrat ne donne aucune valeur
-- aux messages pour l'agent en vague 1).
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot)
VALUES
  ('contacter_famille', 'messages.ecrire_familles', 'messages',
   'Ecrire un e-mail au titulaire d''une famille, hors demande d''inscription',
   '[{"nom":"p_foyer","type":"uuid","requis":true,"sens":"le foyer de la famille"},{"nom":"p_sujet","type":"text","requis":true,"sens":"le sujet, 1 a 120 signes"},{"nom":"p_message","type":"text","requis":true,"sens":"le message, 1 a 4000 signes"},{"nom":"p_cle_idempotence","type":"text","requis":true,"sens":"une cle par intention, gardee pour les nouveaux essais (8 a 200 signes)"}]'::jsonb,
   false, 'jamais', 'CONTACT-FAMILLE')
ON CONFLICT (nom) DO NOTHING;

CREATE FUNCTION public.contacter_famille(
  p_foyer uuid, p_sujet text, p_message text, p_cle_idempotence text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_sujet text := pg_catalog.btrim(p_sujet);
  v_message text := pg_catalog.btrim(p_message);
  v_cle_texte text := pg_catalog.btrim(p_cle_idempotence);
  v_cle uuid;
  v_ouv jsonb;
  v_titulaire uuid;
  v_adresse text;
  v_courriel uuid;
  v_params jsonb;
BEGIN
  IF coalesce(pg_catalog.length(v_cle_texte), 0) NOT BETWEEN 8 AND 200 THEN
    RAISE EXCEPTION 'contact : une cle d''idempotence de 8 a 200 signes est requise' USING ERRCODE = '22023';
  END IF;
  v_cle := CASE WHEN v_cle_texte ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                THEN v_cle_texte::uuid
                ELSE pg_catalog.md5('contacter_famille:' || v_cle_texte)::uuid END;
  v_params := pg_catalog.jsonb_build_object('foyer', p_foyer, 'sujet', v_sujet, 'message', v_message);

  -- Capacite, rejeu, cle reutilisee. Motif implicite : le sujet (3 signes au moins pour le journal).
  v_ouv := private.ge_ouvrir('contacter_famille', v_cle, v_params,
    CASE WHEN pg_catalog.length(v_sujet) BETWEEN 3 AND 120 THEN v_sujet END, false);
  IF v_ouv ? 'rejoue' THEN RETURN v_ouv -> 'rejoue'; END IF;
  IF v_ouv ? 'refus' THEN RETURN v_ouv -> 'refus'; END IF;

  IF p_foyer IS NULL OR NOT EXISTS (SELECT 1 FROM public.households h WHERE h.id = p_foyer AND h.deleted_at IS NULL) THEN
    RETURN private.ge_refuser('contacter_famille', v_ouv, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'foyer'), 'foyer', p_foyer);
  END IF;
  IF coalesce(pg_catalog.length(v_sujet), 0) NOT BETWEEN 1 AND 120 THEN
    RETURN private.ge_refuser('contacter_famille', v_ouv, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'sujet'), 'foyer', p_foyer);
  END IF;
  IF coalesce(pg_catalog.length(v_message), 0) NOT BETWEEN 1 AND 4000 THEN
    RETURN private.ge_refuser('contacter_famille', v_ouv, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'message'), 'foyer', p_foyer);
  END IF;

  PERFORM private.ge_verrouiller('foyer', p_foyer);
  v_titulaire := private.ge_titulaire_du_foyer(p_foyer);
  v_adresse := CASE WHEN v_titulaire IS NULL THEN NULL ELSE public.courriel_adresse_profil(v_titulaire) END;
  IF v_adresse IS NULL OR pg_catalog.btrim(v_adresse) = '' THEN
    RETURN private.ge_refuser('contacter_famille', v_ouv, 'titulaire_sans_adresse',
      '{}'::pg_catalog.jsonb, 'foyer', p_foyer);
  END IF;

  v_courriel := public.courriel_enfiler(
    'direction', 'message_libre', v_adresse, v_titulaire,
    pg_catalog.jsonb_build_object('sujet', v_sujet, 'corps', v_message),
    'famille_contact:' || p_foyer::text || ':' || v_cle::text, 'manuel', (v_ouv ->> 'acteur')::uuid);
  IF v_courriel IS NULL THEN
    -- Compte enfant (adresse technique) ou categorie inactive : rien n'est parti.
    RETURN private.ge_refuser('contacter_famille', v_ouv, 'titulaire_sans_adresse',
      '{}'::pg_catalog.jsonb, 'foyer', p_foyer);
  END IF;

  RETURN private.ge_conclure('contacter_famille', v_cle, v_ouv, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('foyer', p_foyer, 'titulaire', v_titulaire, 'courriel', v_courriel),
    'foyer', p_foyer, p_foyer, v_sujet,
    pg_catalog.jsonb_build_object('sujet', v_sujet, 'courriel', v_courriel));
END;
$function$;

DO $droits$
DECLARE
  v_oid pg_catalog.regprocedure := 'public.contacter_famille(uuid,text,text,text)'::pg_catalog.regprocedure;
BEGIN
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, service_role, agent_ro', v_oid);
  EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_oid);
  EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
    'CONTACT-FAMILLE: guard_type=CAPACITE:messages.ecrire_familles; owner=postgres; search_path=""; reviewer=Claude a relire; date=2026-11-29. E-mail de la direction au titulaire du foyer.');
END
$droits$;

DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure := 'public.contacter_famille(uuid,text,text,text)'::pg_catalog.regprocedure;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                   AND p.proowner = 'postgres'::pg_catalog.regrole
                   AND p.proconfig @> ARRAY['search_path=""']) THEN
    RAISE EXCEPTION 'CONTACT-FAMILLE : contacter_famille n''est pas SECURITY DEFINER, postgres, search_path vide';
  END IF;
  IF pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
     OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'CONTACT-FAMILLE : droits d''execution faux';
  END IF;
  IF (SELECT g.agent FROM private.gestes_catalogue g WHERE g.nom = 'contacter_famille') <> 'jamais' THEN
    RAISE EXCEPTION 'CONTACT-FAMILLE : le catalogue des gestes est faux';
  END IF;
END
$postflight$;
