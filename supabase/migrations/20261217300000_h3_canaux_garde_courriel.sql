-- H3 CANAUX (harmonisation du 17/12/2026, directeur : « il y a trop d'emails », « pas envoyer 800 messages »).
--
-- Une seule porte de garde dans la file des courriels, `public.courriel_enfiler`, qui couvre aussi les appels directs
-- (`remplacement_auto_passer` l'appelle sans passer par le pont des notifications). Corps recopie depuis la production
-- le 17/12/2026 (md5 identique au depot) puis complete :
--   1. `courriels.modeles_jamais` (app_config, tableau JSON) : un modele de cette liste ne cree jamais de courriel.
--      Pour l'incident de seance adresse a la direction, la porte le redirige vers l'application (cloche et push) :
--      `private.courriel_refuse_vers_application`. Les alertes de remplacement des enseignants ont deja leur notification.
--   2. DIR-3 : la direction recoit au plus un courriel automatique par 24 h et par adresse (le reste est en cloche et en push).
--   3. NOT-2 : un modele de `courriels.modeles_une_par_jour` n'ecrit qu'un courriel par adresse et par 24 h.
-- `private.notification_avec_courriel` lit la meme liste : la table de decision dit la verite.
-- `notifications.seuil_diffusion` (50) : au-dela, une diffusion n'est jamais un courriel par personne
-- (voir 20261217300100).
--
-- Mots d'effacement : DROP 0, DELETE 0, TRUNCATE 0. UPDATE d'une table de reglage (private.notification_courriel).
-- Sans BEGIN ni COMMIT de premier niveau. Rejouable.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.notification_avec_courriel(text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.push1_journaliser(text,text,text)') IS NULL THEN
    RAISE EXCEPTION 'H3 : la file des courriels ou des notifications n''est pas installee';
  END IF;
END
$preflight$;

-- Reglages du directeur (jamais en dur dans le code).
INSERT INTO public.app_config (key, value) VALUES
  ('courriels.modeles_jamais', pg_catalog.to_jsonb(ARRAY[
     'remplacement_pre_alerte', 'remplacement_avertissement', 'remplacement_inutile',
     'remplacement_personne_en_salle', 'seance_reportee_direction', 'enseignant_sorti_salle']::text[])),
  ('courriels.modeles_une_par_jour', pg_catalog.to_jsonb(ARRAY[
     'horaire_ouvert', 'places_disponibles', 'remplacement_pris']::text[])),
  ('notifications.seuil_diffusion', pg_catalog.to_jsonb(50))
ON CONFLICT (key) DO NOTHING;

-- Lit un reglage « tableau JSON de textes » ; absent ou mal forme : liste vide.
CREATE OR REPLACE FUNCTION private.app_config_liste(p_cle text)
RETURNS text[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT pg_catalog.array_agg(x)
      FROM public.app_config c,
           pg_catalog.jsonb_array_elements_text(
             CASE WHEN pg_catalog.jsonb_typeof(c.value) = 'array' THEN c.value ELSE '[]'::jsonb END) AS x
     WHERE c.key = p_cle), '{}'::text[]);
$function$;
REVOKE ALL ON FUNCTION private.app_config_liste(text) FROM PUBLIC, anon, authenticated;

-- Un modele interdit de courriel : l'incident de seance de la direction passe dans l'application (cloche, puis push par
-- le declencheur des notifications), une fois par seance et par personne (push1_ajouter ne double pas).
CREATE OR REPLACE FUNCTION private.courriel_refuse_vers_application(p_modele text, p_profil uuid, p_donnees jsonb)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_session text := p_donnees ->> 'session_id';
BEGIN
  IF p_profil IS NULL OR v_session IS NULL OR p_modele NOT IN ('remplacement_personne_en_salle', 'seance_reportee_direction') THEN
    RETURN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles pr
                  WHERE pr.id = p_profil AND pr.role = 'admin' AND pr.account_status = 'active'
                    AND pr.deleted_at IS NULL
                    AND (pr.access_until IS NULL OR pr.access_until > pg_catalog.now())) THEN
    RETURN;
  END IF;
  PERFORM private.push1_ajouter(
    p_profil,
    CASE p_modele WHEN 'seance_reportee_direction' THEN 'seance_reportee' ELSE p_modele END,
    pg_catalog.jsonb_build_object('session_id', v_session::uuid, 'portee', 'direction'),
    '/admin/operations/planning', v_session);
EXCEPTION WHEN OTHERS THEN
  PERFORM private.push1_journaliser('courriel_refuse:' || p_modele, v_session, SQLSTATE);
END;
$function$;
REVOKE ALL ON FUNCTION private.courriel_refuse_vers_application(text, uuid, jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.courriel_enfiler(p_categorie text, p_modele text, p_adresse text, p_profil uuid, p_donnees jsonb, p_cle text, p_origine text DEFAULT 'auto'::text, p_auteur uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_adresse text := pg_catalog.lower(pg_catalog.btrim(p_adresse));
  v_cat public.courriel_categories%ROWTYPE;
  v_donnees jsonb := coalesce(p_donnees, '{}'::jsonb);
  v_jeton text;
  v_prenom text;
  v_id uuid;
  v_role text;
BEGIN
  -- H3 (17/12/2026) : la porte unique. Un modele « jamais de courriel » ne cree aucune ligne, d'ou qu'il vienne.
  IF p_modele = ANY (private.app_config_liste('courriels.modeles_jamais')) THEN
    PERFORM private.courriel_refuse_vers_application(p_modele, p_profil, v_donnees);
    RETURN NULL;
  END IF;

  SELECT * INTO v_cat FROM public.courriel_categories WHERE code = p_categorie;
  IF NOT FOUND OR NOT v_cat.active OR v_adresse IS NULL OR v_adresse = '' THEN
    RETURN NULL;
  END IF;

  IF p_profil IS NOT NULL THEN
    -- Un mineur n'est jamais destinataire d'un courriel, quel que soit le modele
    -- (SUIVI-ATTENTE, 13/11/2026) : son tuteur est prevenu par la portee « foyer ».
    IF private.com_est_mineur(p_profil) THEN
      RETURN NULL;
    END IF;
    -- Un compte enfant a une adresse technique : on ne lui ecrit jamais.
    IF EXISTS (SELECT 1 FROM auth.users u
                WHERE u.id = p_profil AND u.raw_app_meta_data ? 'child_of') THEN
      RETURN NULL;
    END IF;
    SELECT p.first_name, p.role::text INTO v_prenom, v_role FROM public.profiles p WHERE p.id = p_profil;
    IF v_prenom IS NOT NULL AND NOT v_donnees ? 'prenom' THEN
      v_donnees := v_donnees || pg_catalog.jsonb_build_object('prenom', v_prenom);
    END IF;
  END IF;

  -- H3, DIR-3 : la direction recoit au plus un courriel automatique par 24 h et par adresse ; l'urgent est en push.
  -- Les categories compte, facturation et direction (securite, argent, message ecrit par une personne) et les rappels
  -- d'entretien (entretien_*, a l'heure pres) ne sont pas vises.
  IF p_origine = 'auto' AND v_role IN ('admin', 'controller', 'accountant')
     AND p_categorie IN ('classes', 'recrutement', 'inscription', 'nouvelles')
     AND p_modele NOT LIKE 'entretien\_%'
     AND EXISTS (SELECT 1 FROM public.courriels_sortants s
                  WHERE s.destinataire_adresse = v_adresse
                    AND s.cree_le > pg_catalog.now() - interval '24 hours'
                    AND s.origine = 'auto' AND s.statut <> 'echec'
                    AND s.modele NOT LIKE 'entretien\_%'
                    AND s.categorie IN ('classes', 'recrutement', 'inscription', 'nouvelles')) THEN
    RETURN NULL;
  END IF;

  -- H3, NOT-2 : un modele d'information n'ecrit qu'un courriel par adresse et par 24 h.
  IF p_origine = 'auto' AND p_modele = ANY (private.app_config_liste('courriels.modeles_une_par_jour'))
     AND EXISTS (SELECT 1 FROM public.courriels_sortants s
                  WHERE s.destinataire_adresse = v_adresse
                    AND s.cree_le > pg_catalog.now() - interval '24 hours'
                    AND s.statut <> 'echec'
                    AND s.modele = ANY (private.app_config_liste('courriels.modeles_une_par_jour'))) THEN
    RETURN NULL;
  END IF;

  IF NOT v_cat.essentielle THEN
    IF EXISTS (SELECT 1 FROM public.courriel_desinscriptions d
                WHERE d.adresse = v_adresse AND d.categorie = p_categorie) THEN
      RETURN NULL;
    END IF;
    v_jeton := pg_catalog.translate(
                 pg_catalog.encode(extensions.gen_random_bytes(24), 'base64'), '+/=', '-_');
    INSERT INTO public.courriel_jetons_desinscription (empreinte, adresse, categorie)
    VALUES (extensions.digest(v_jeton, 'sha256'), v_adresse, p_categorie);
    v_donnees := v_donnees || pg_catalog.jsonb_build_object('jeton_desinscription', v_jeton);
  END IF;

  INSERT INTO public.courriels_sortants
    (categorie, modele, destinataire_adresse, destinataire_profil, donnees, origine, cree_par, cle_idempotence)
  VALUES (p_categorie, p_modele, v_adresse, p_profil, v_donnees, p_origine, p_auteur, p_cle)
  ON CONFLICT (cle_idempotence) DO NOTHING
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

-- La table de decision dit la verite : un modele de la liste « jamais » n'a pas de courriel.
CREATE OR REPLACE FUNCTION private.notification_avec_courriel(p_evenement text, p_portee text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT NOT (p_evenement = ANY (private.app_config_liste('courriels.modeles_jamais')))
     AND coalesce(
    (SELECT c.courriel FROM private.notification_courriel c
      WHERE c.evenement = p_evenement AND c.portee = p_portee),
    (SELECT c.courriel FROM private.notification_courriel c
      WHERE c.evenement = p_evenement AND c.portee = '*'),
    false);
$function$;

-- Les alertes de remplacement partent en push et en cloche (arbitrage du 17/12/2026, amende la liste du 01/11).
UPDATE private.notification_courriel
   SET courriel = false
 WHERE evenement IN ('remplacement_pre_alerte', 'remplacement_avertissement') AND courriel;

-- L'incident de seance de la direction (seance reportee faute d'enseignant) est une notification « seance_reportee »
-- de portee « direction » : application et push, jamais de courriel (la ligne « * » reste vraie pour les familles).
INSERT INTO private.notification_courriel (evenement, portee, courriel, push)
VALUES ('seance_reportee', 'direction', false, true)
ON CONFLICT (evenement, portee) DO UPDATE SET courriel = false;
