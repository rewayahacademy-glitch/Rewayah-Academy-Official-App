-- GE-SOCLE (V1-SOCLE, 29/11/2026) : le socle commun de la gestion des eleves, pose avant tous les lots.
-- Source : docs/current/GESTION-ELEVES/CONTRAT-V1.md, sections 1.2 a 1.10 et 2.2.
--
-- Ce que ce fichier pose :
--   * 7 tables (capacites_catalogue, capacites_accordees, gestes_catalogue, ge_idempotence, ge_journal,
--     eleve_departs, foyer_responsables), toutes en RLS, sans aucun droit pour PUBLIC, anon, authenticated,
--     service_role ni agent_ro : on ne les lit que par des fonctions SECURITY DEFINER ;
--   * 3 colonnes nulles (student_profiles.annee_naissance, candidature_apprenants.retire_le / retire_motif) ;
--   * le catalogue des 42 capacites du 2.2 (une ligne par code) ;
--   * le reglage classes.mixite_enfants (faux) ;
--   * la garde unique de capacite, la reponse uniforme, l'idempotence, le journal, les notifications, les verrous,
--     l'echange de claims « au nom du titulaire » et la sortie de classe ;
--   * deux lectures pour l'application : public.mes_capacites() et public.catalogue_gestes().
-- Aucun droit nouveau n'est donne a qui que ce soit : un collaborateur n'a que les valeurs par defaut du catalogue,
-- le super administrateur (role admin) a tout, et aucun geste n'existe encore. Rien ne change pour les utilisateurs.
-- FICHIER SANS EFFACEMENT (ni DROP, ni DELETE, ni TRUNCATE). Sans BEGIN ni COMMIT de premier niveau.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.capacites_catalogue') IS NOT NULL
     OR pg_catalog.to_regclass('private.ge_journal') IS NOT NULL
     OR pg_catalog.to_regclass('public.eleve_departs') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-SOCLE : deja installe';
  END IF;
  IF pg_catalog.to_regclass('private.comptes_officiels') IS NULL THEN
    RAISE EXCEPTION 'GE-SOCLE : le socle Praxis (private.comptes_officiels, 20261129600000) doit etre installe d''abord';
  END IF;
  IF pg_catalog.to_regprocedure('private.push1_ajouter(uuid,text,jsonb,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.notifier_direction(text,jsonb,text,text,text)') IS NULL THEN
    RAISE EXCEPTION 'GE-SOCLE : les notifications PUSH1 (20261112000200) doivent etre installees d''abord';
  END IF;
  IF pg_catalog.to_regprocedure('public.log_sensitive_access(text,text,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('public.app_account_valid()') IS NULL
     OR pg_catalog.to_regprocedure('public.app_role()') IS NULL THEN
    RAISE EXCEPTION 'GE-SOCLE : les fonctions de base (journal d''acces, role, compte valide) manquent';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_enum e
                   JOIN pg_catalog.pg_type t ON t.oid = e.enumtypid
                  WHERE t.typname = 'app_role' AND e.enumlabel = 'associe') THEN
    RAISE EXCEPTION 'GE-SOCLE : le role associe (20261129770000) doit etre installe d''abord';
  END IF;
  IF pg_catalog.to_regclass('public.candidature_apprenants') IS NULL
     OR pg_catalog.to_regclass('public.student_profiles') IS NULL
     OR pg_catalog.to_regclass('public.households') IS NULL
     OR pg_catalog.to_regclass('public.groupe_membres') IS NULL
     OR pg_catalog.to_regclass('public.app_config') IS NULL THEN
    RAISE EXCEPTION 'GE-SOCLE : une table de domaine attendue manque';
  END IF;
END
$preflight$;

-- 1. Les tables ------------------------------------------------------------

CREATE TABLE private.capacites_catalogue (
  code text PRIMARY KEY CHECK (code ~ '^[a-z]+\.[a-z_]+$'),
  rubrique text NOT NULL CHECK (rubrique IN ('inscriptions','eleves','classes','evaluation','argent',
                                             'messages','equipe','comptes','reglages')),
  ordre smallint NOT NULL,
  defaut_collaborateur boolean NOT NULL DEFAULT false,
  delegable boolean NOT NULL DEFAULT true,
  copie_super_admin boolean NOT NULL DEFAULT false,
  disponible boolean NOT NULL DEFAULT true          -- faux : capacite reservee, aucun geste ne la lit encore
);

CREATE TABLE private.capacites_accordees (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  capacite text NOT NULL REFERENCES private.capacites_catalogue (code),
  effet text NOT NULL CHECK (effet IN ('accordee','retiree')),
  decide_par uuid NOT NULL REFERENCES public.profiles (id),
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 3 AND 500),
  cle uuid NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  close_le timestamptz,                              -- posee quand une ligne plus recente la remplace
  UNIQUE (decide_par, cle, capacite)
);
CREATE UNIQUE INDEX capacites_accordees_active ON private.capacites_accordees (profile_id, capacite)
  WHERE close_le IS NULL;

CREATE TABLE private.gestes_catalogue (
  nom text PRIMARY KEY,
  capacite text NOT NULL REFERENCES private.capacites_catalogue (code),
  rubrique text NOT NULL,
  description text NOT NULL,
  parametres jsonb NOT NULL DEFAULT '[]'::jsonb CHECK (pg_catalog.jsonb_typeof(parametres) = 'array'),
  lecture boolean NOT NULL DEFAULT false,
  agent text NOT NULL DEFAULT 'jamais' CHECK (agent IN ('jamais','preparer','agir')),
  lot text NOT NULL
);

CREATE TABLE private.ge_idempotence (
  acteur_id uuid NOT NULL REFERENCES public.profiles (id),
  cle uuid NOT NULL,
  geste text NOT NULL,
  empreinte text NOT NULL,                           -- md5 du jsonb des parametres
  reponse jsonb NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  PRIMARY KEY (acteur_id, cle)
);

CREATE TABLE private.ge_journal (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  geste text NOT NULL,
  acteur_id uuid REFERENCES public.profiles (id),
  par_agent boolean NOT NULL DEFAULT false,
  agent_cle_id uuid,
  cible_type text NOT NULL CHECK (cible_type IN ('eleve','foyer','demande','classe','collaborateur','message','reglage')),
  cible_id uuid,
  foyer_id uuid,
  issue text NOT NULL CHECK (issue IN ('fait','refuse')),
  code text NOT NULL,
  motif text,
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX ge_journal_cible_idx ON private.ge_journal (cible_type, cible_id, cree_le DESC);
CREATE INDEX ge_journal_foyer_idx ON private.ge_journal (foyer_id, cree_le DESC) WHERE foyer_id IS NOT NULL;

-- Tables de domaine lues par plusieurs lots (donc dans le socle).
CREATE TABLE public.eleve_departs (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  eleve_id uuid NOT NULL REFERENCES public.profiles (id),
  foyer_id uuid,
  nature text NOT NULL CHECK (nature IN ('depart_famille','fin_parcours','correction_compte','radiation','majorite','autre')),
  date_effet date NOT NULL,
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 3 AND 500),
  enregistre_par uuid NOT NULL REFERENCES public.profiles (id),
  enregistre_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  annule_le timestamptz,
  annule_par uuid REFERENCES public.profiles (id),
  annule_motif text,
  reinscrit_le timestamptz
);
CREATE UNIQUE INDEX eleve_departs_un_ouvert ON public.eleve_departs (eleve_id)
  WHERE annule_le IS NULL AND reinscrit_le IS NULL;

CREATE TABLE private.foyer_responsables (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  foyer_id uuid NOT NULL REFERENCES public.households (id),
  responsable_id uuid NOT NULL REFERENCES public.profiles (id),
  attribue_par uuid NOT NULL REFERENCES public.profiles (id),
  attribue_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  motif text,
  cle uuid NOT NULL,
  clos_le timestamptz,
  clos_par uuid REFERENCES public.profiles (id)
);
CREATE UNIQUE INDEX foyer_responsables_un_actif ON private.foyer_responsables (foyer_id) WHERE clos_le IS NULL;

DO $droits_tables$
DECLARE
  v_t text;
BEGIN
  FOREACH v_t IN ARRAY ARRAY[
    'private.capacites_catalogue', 'private.capacites_accordees', 'private.gestes_catalogue',
    'private.ge_idempotence', 'private.ge_journal', 'public.eleve_departs', 'private.foyer_responsables'
  ] LOOP
    EXECUTE pg_catalog.format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY', v_t);
    EXECUTE pg_catalog.format('ALTER TABLE %s OWNER TO postgres', v_t);
    EXECUTE pg_catalog.format('REVOKE ALL ON TABLE %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_t);
  END LOOP;
  -- Aucune politique : lecture et ecriture par fonctions SECURITY DEFINER seulement.
END
$droits_tables$;

-- 2. Colonnes ajoutees (nulles pour toutes les lignes existantes ; aucune valeur ecrite) --------

ALTER TABLE public.student_profiles ADD COLUMN IF NOT EXISTS annee_naissance smallint
  CHECK (annee_naissance IS NULL OR annee_naissance BETWEEN 1900 AND 2100);
ALTER TABLE public.candidature_apprenants ADD COLUMN IF NOT EXISTS retire_le timestamptz;
ALTER TABLE public.candidature_apprenants ADD COLUMN IF NOT EXISTS retire_motif text;

-- 3. Le catalogue des capacites (2.2 du contrat, mot pour mot) -------------------------------------
-- (code, rubrique, ordre, defaut collaborateur, delegable, copie super admin, disponible en vague 1)

INSERT INTO private.capacites_catalogue
  (code, rubrique, ordre, defaut_collaborateur, delegable, copie_super_admin, disponible)
VALUES
  ('inscriptions.voir',               'inscriptions', 1,  true,  true,  false, true),
  ('inscriptions.decider',            'inscriptions', 2,  true,  true,  false, true),
  ('inscriptions.contacter',          'inscriptions', 3,  true,  true,  false, true),
  ('inscriptions.inviter',            'inscriptions', 4,  true,  true,  false, false),

  ('eleves.voir',                     'eleves',       1,  true,  true,  false, true),
  ('eleves.voir_contact',             'eleves',       2,  true,  true,  false, true),
  ('eleves.enregistrer_depart',       'eleves',       3,  true,  true,  false, true),
  ('eleves.signalements',             'eleves',       4,  true,  true,  true,  false),
  ('eleves.traiter_signalements',     'eleves',       5,  false, true,  true,  false),
  ('eleves.noter',                    'eleves',       6,  true,  true,  false, false),
  ('eleves.pause',                    'eleves',       7,  false, true,  false, false),
  ('eleves.suspendre',                'eleves',       8,  false, true,  true,  false),
  ('eleves.radier',                   'eleves',       9,  false, true,  true,  false),
  ('eleves.changer_titulaire',        'eleves',       10, false, true,  true,  false),

  ('classes.voir',                    'classes',      1,  true,  true,  false, true),
  ('classes.placer',                  'classes',      2,  true,  true,  false, true),
  ('classes.transferer',              'classes',      3,  true,  true,  false, true),
  ('classes.gerer',                   'classes',      4,  false, true,  false, true),

  ('evaluation.organiser',            'evaluation',   1,  true,  true,  false, false),
  ('evaluation.evaluer',              'evaluation',   2,  false, true,  false, false),
  ('evaluation.publier',              'evaluation',   3,  false, true,  false, false),

  ('argent.voir',                     'argent',       1,  false, true,  false, false),
  ('argent.encaisser',                'argent',       2,  false, true,  true,  false),
  ('argent.rembourser',               'argent',       3,  false, true,  true,  false),
  ('argent.tarifs',                   'argent',       4,  false, true,  true,  false),
  ('argent.annuler_facture',          'argent',       5,  false, true,  true,  false),

  ('messages.ecrire_familles',        'messages',     1,  false, true,  false, false),
  ('messages.annoncer',               'messages',     2,  false, true,  false, false),
  ('messages.signalements_contact',   'messages',     3,  false, true,  true,  true),
  ('messages.lire_litige',            'messages',     4,  false, false, true,  true),

  ('equipe.voir',                     'equipe',       1,  false, true,  false, true),
  ('equipe.inviter',                  'equipe',       2,  false, true,  true,  true),
  ('equipe.capacites',                'equipe',       3,  false, false, false, true),
  ('equipe.attribuer_dossiers',       'equipe',       4,  false, true,  false, true),
  ('equipe.prendre_dossier',          'equipe',       5,  true,  true,  false, true),
  ('equipe.notifications',            'equipe',       6,  false, false, false, true),

  ('comptes.corriger',                'comptes',      1,  false, true,  true,  true),
  ('comptes.fusionner',               'comptes',      2,  false, true,  true,  false),
  ('comptes.supprimer',               'comptes',      3,  false, true,  true,  false),
  ('comptes.importer',                'comptes',      4,  false, true,  false, false),

  ('reglages.mixite_enfants',         'reglages',     1,  false, false, false, true),
  ('reglages.generaux',               'reglages',     2,  false, true,  false, false)
ON CONFLICT (code) DO NOTHING;

-- 4. Reglage (DECISIONS V11), faux par defaut ---------------------------------------------------

INSERT INTO public.app_config (key, value) VALUES ('classes.mixite_enfants', 'false'::pg_catalog.jsonb)
ON CONFLICT (key) DO NOTHING;

-- 5. Fonctions : l'acteur et la garde de capacite (1.3) --------------------------------------------

-- Une ligne au plus : une personne de la direction ou de l'equipe, ou un agent IA (vague 2) qui agit au nom de la
-- personne qui a emis sa cle. Lue UNE FOIS par geste.
CREATE FUNCTION private.ge_acteur()
RETURNS TABLE (profile_id uuid, role text, super_admin boolean, par_agent boolean, agent_cle_id uuid)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_role text;
  v_emetteur uuid;
  v_cle uuid;
BEGIN
  IF v_uid IS NOT NULL THEN
    -- Une personne : compte valide, role de l'equipe, pas un compte officiel.
    v_role := public.app_role()::text;
    IF coalesce(public.app_account_valid(), false)
       AND v_role IN ('admin', 'associe', 'teacher', 'accountant')
       AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = v_uid) THEN
      RETURN QUERY SELECT v_uid, v_role, (v_role = 'admin'), false, NULL::uuid;
    END IF;
    RETURN;
  END IF;

  -- Un agent : pas de personne, role de jeton service_role, et les deux reglages poses par le distributeur.
  IF coalesce(auth.jwt() ->> 'role', '') = 'service_role' THEN
    BEGIN
      v_emetteur := nullif(pg_catalog.current_setting('ge.agent_emetteur', true), '')::uuid;
      v_cle := nullif(pg_catalog.current_setting('ge.agent_cle', true), '')::uuid;
    EXCEPTION WHEN invalid_text_representation THEN
      RETURN;
    END;
    IF v_emetteur IS NULL OR v_cle IS NULL THEN
      RETURN;
    END IF;
    SELECT p.role::text INTO v_role
      FROM public.profiles p
     WHERE p.id = v_emetteur
       AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now());
    IF FOUND AND v_role IN ('admin', 'associe', 'teacher', 'accountant')
       AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = v_emetteur) THEN
      RETURN QUERY SELECT v_emetteur, v_role, (v_role = 'admin'), true, v_cle;
    END IF;
  END IF;
  RETURN;
END;
$function$;

-- Exigence positive : NULL (acteur absent, capacite inconnue) vaut faux.
CREATE FUNCTION private.a_capacite(p_capacite text)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_a record;
  v_c private.capacites_catalogue;
  v_effet text;
BEGIN
  SELECT a.* INTO v_a FROM private.ge_acteur() a;
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  SELECT c.* INTO v_c FROM private.capacites_catalogue c WHERE c.code = p_capacite;
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  IF v_a.super_admin THEN
    RETURN true;
  END IF;
  IF NOT v_c.delegable THEN
    RETURN false;
  END IF;
  SELECT g.effet INTO v_effet
    FROM private.capacites_accordees g
   WHERE g.profile_id = v_a.profile_id AND g.capacite = p_capacite AND g.close_le IS NULL;
  IF FOUND THEN
    RETURN v_effet = 'accordee';
  END IF;
  IF v_a.role = 'associe' THEN
    RETURN v_c.defaut_collaborateur;
  END IF;
  RETURN false;
END;
$function$;

CREATE FUNCTION private.exiger_capacite(p_capacite text)
RETURNS uuid
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid;
BEGIN
  IF NOT coalesce(private.a_capacite(p_capacite), false) THEN
    RAISE EXCEPTION 'capacite requise : %', p_capacite USING ERRCODE = '42501';
  END IF;
  SELECT a.profile_id INTO v_acteur FROM private.ge_acteur() a;
  IF v_acteur IS NULL THEN
    RAISE EXCEPTION 'capacite requise : %', p_capacite USING ERRCODE = '42501';
  END IF;
  RETURN v_acteur;
END;
$function$;

-- 6. Fonctions : la reponse, l'idempotence, le journal (1.2, 1.5, 1.7) -----------------------------

CREATE FUNCTION private.ge_reponse(p_ok boolean, p_code text, p_params jsonb, p_donnees jsonb)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'ok', coalesce(p_ok, false),
    'code', p_code,
    'message', 'ge.codes.' || p_code,
    'params', coalesce(p_params, '{}'::pg_catalog.jsonb),
    'donnees', coalesce(p_donnees, '{}'::pg_catalog.jsonb),
    'rejoue', false);
$function$;

-- Ouvre un geste : capacite, agent, cle, motif, verrou de cle. Rend l'un de :
--   {"rejoue": <reponse enregistree>}   la meme cle, le meme geste, les memes parametres
--   {"refus": <reponse ok:false>}       cle_deja_utilisee ou motif_requis (non enregistre, non journalise)
--   {"acteur", "par_agent", "agent_cle", "empreinte", "motif"}   le geste peut continuer
CREATE FUNCTION private.ge_ouvrir(
  p_geste text, p_cle uuid, p_parametres jsonb, p_motif text, p_motif_requis boolean DEFAULT true)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_g private.gestes_catalogue;
  v_acteur uuid;
  v_agent boolean;
  v_agent_cle uuid;
  v_motif text := nullif(pg_catalog.btrim(p_motif), '');
  v_emp text;
  v_i private.ge_idempotence;
BEGIN
  IF p_cle IS NULL THEN
    RAISE EXCEPTION 'cle d''idempotence requise' USING ERRCODE = '22023';
  END IF;
  SELECT g.* INTO v_g FROM private.gestes_catalogue g WHERE g.nom = p_geste;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'geste inconnu : %', p_geste USING ERRCODE = '22023';
  END IF;
  v_acteur := private.exiger_capacite(v_g.capacite);
  SELECT a.par_agent, a.agent_cle_id INTO v_agent, v_agent_cle FROM private.ge_acteur() a;
  IF coalesce(v_agent, false) AND v_g.agent <> 'agir' THEN
    RAISE EXCEPTION 'geste interdit a un agent : %', p_geste USING ERRCODE = '42501';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object(
    'p', coalesce(p_parametres, '{}'::pg_catalog.jsonb), 'm', v_motif)::text);

  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = p_geste AND v_i.empreinte = v_emp THEN
      RETURN pg_catalog.jsonb_build_object(
        'rejoue', v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true));
    END IF;
    RETURN pg_catalog.jsonb_build_object(
      'refus', private.ge_reponse(false, 'cle_deja_utilisee', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb));
  END IF;

  IF (p_motif_requis AND v_motif IS NULL)
     OR (v_motif IS NOT NULL AND pg_catalog.length(v_motif) NOT BETWEEN 3 AND 500) THEN
    RETURN pg_catalog.jsonb_build_object(
      'refus', private.ge_reponse(false, 'motif_requis', '{}'::pg_catalog.jsonb, '{}'::pg_catalog.jsonb));
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'acteur', v_acteur, 'par_agent', coalesce(v_agent, false), 'agent_cle', v_agent_cle,
    'empreinte', v_emp, 'motif', v_motif);
END;
$function$;

-- Un refus metier : journalise (issue = refuse), jamais enregistre pour l'idempotence.
CREATE FUNCTION private.ge_refuser(
  p_geste text, p_ouverture jsonb, p_code text, p_params jsonb, p_cible_type text, p_cible_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO private.ge_journal
    (geste, acteur_id, par_agent, agent_cle_id, cible_type, cible_id, issue, code, motif, details)
  VALUES
    (p_geste, (p_ouverture ->> 'acteur')::uuid, coalesce((p_ouverture ->> 'par_agent')::boolean, false),
     nullif(p_ouverture ->> 'agent_cle', '')::uuid, p_cible_type, p_cible_id, 'refuse', p_code,
     p_ouverture ->> 'motif', coalesce(p_params, '{}'::pg_catalog.jsonb));
  RETURN private.ge_reponse(false, p_code, p_params, '{}'::pg_catalog.jsonb);
END;
$function$;

-- Un geste abouti : idempotence, journal, audit_logs. Rend la reponse ok:true.
CREATE FUNCTION private.ge_conclure(
  p_geste text, p_cle uuid, p_ouverture jsonb, p_code text, p_params jsonb, p_donnees jsonb,
  p_cible_type text, p_cible_id uuid, p_foyer uuid, p_motif text, p_details jsonb DEFAULT '{}'::pg_catalog.jsonb)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_reponse jsonb := private.ge_reponse(true, p_code, p_params, p_donnees);
  v_acteur uuid := (p_ouverture ->> 'acteur')::uuid;
  v_agent boolean := coalesce((p_ouverture ->> 'par_agent')::boolean, false);
  v_table text;
BEGIN
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, p_geste, p_ouverture ->> 'empreinte', v_reponse);

  INSERT INTO private.ge_journal
    (geste, acteur_id, par_agent, agent_cle_id, cible_type, cible_id, foyer_id, issue, code, motif, details)
  VALUES
    (p_geste, v_acteur, v_agent, nullif(p_ouverture ->> 'agent_cle', '')::uuid, p_cible_type, p_cible_id,
     p_foyer, 'fait', p_code, nullif(pg_catalog.btrim(p_motif), ''), coalesce(p_details, '{}'::pg_catalog.jsonb));

  v_table := CASE p_cible_type
    WHEN 'eleve' THEN 'profiles' WHEN 'collaborateur' THEN 'profiles' WHEN 'foyer' THEN 'households'
    WHEN 'demande' THEN 'candidatures' WHEN 'classe' THEN 'groupes' WHEN 'message' THEN 'messages'
    ELSE 'app_config' END;
  PERFORM public.log_sensitive_access(p_geste, v_table, coalesce(p_cible_id::text, ''),
    coalesce(p_details, '{}'::pg_catalog.jsonb)
      || pg_catalog.jsonb_build_object('code', p_code, 'par_agent', v_agent, 'foyer', p_foyer));
  RETURN v_reponse;
END;
$function$;

-- Pour deja_decide : la derniere personne qui a decide, « Prenom N. » et l'instant en UTC.
CREATE FUNCTION private.ge_dernier_decideur(p_cible_type text, p_cible_id uuid, p_gestes text[])
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT pg_catalog.jsonb_build_object(
        'par', pg_catalog.btrim(coalesce(p.first_name, '') || ' '
                || coalesce(pg_catalog.left(pg_catalog.btrim(p.last_name), 1) || '.', '')),
        'le', pg_catalog.to_char(j.cree_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))
       FROM private.ge_journal j
       LEFT JOIN public.profiles p ON p.id = j.acteur_id
      WHERE j.cible_type = p_cible_type AND j.cible_id = p_cible_id
        AND j.issue = 'fait' AND j.geste = ANY (p_gestes)
      ORDER BY j.id DESC
      LIMIT 1),
    pg_catalog.jsonb_build_object('par', NULL, 'le', NULL));
$function$;

-- 7. Fonctions : les verrous (1.6) -----------------------------------------------------------------
-- Ordre toujours le meme : foyer, puis eleve, puis classe.

CREATE FUNCTION private.ge_verrouiller(p_type text, p_id uuid)
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF p_type NOT IN ('foyer', 'eleve', 'classe') OR p_id IS NULL THEN
    RAISE EXCEPTION 'verrou inconnu : %', p_type USING ERRCODE = '22023';
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('ge:' || p_type || ':' || p_id::text, 0));
  IF p_type = 'foyer' THEN
    PERFORM 1 FROM public.households h WHERE h.id = p_id FOR UPDATE;
  ELSIF p_type = 'eleve' THEN
    PERFORM 1 FROM public.profiles p WHERE p.id = p_id FOR UPDATE;
  ELSE
    PERFORM 1 FROM public.groupes g WHERE g.id = p_id FOR UPDATE;
  END IF;
END;
$function$;

-- 8. Fonctions : les notifications (1.8) -----------------------------------------------------------

-- Les tuteurs actifs du foyer de l'eleve ; a defaut l'eleve adulte lui-meme ; jamais un mineur.
CREATE FUNCTION private.ge_notifier_famille(
  p_eleve uuid, p_evenement text, p_params jsonb, p_destination text, p_source_id text)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_foyer uuid;
  v_t record;
  v_n integer := 0;
BEGIN
  SELECT p.household_id INTO v_foyer FROM public.profiles p WHERE p.id = p_eleve;
  IF v_foyer IS NULL THEN
    RETURN 0;
  END IF;
  FOR v_t IN
    SELECT p.id
      FROM public.profiles p
     WHERE p.household_id = v_foyer
       AND p.role = 'guardian'
       AND p.deleted_at IS NULL
       AND p.account_status IN ('active', 'provisional_active')
       AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
     ORDER BY p.id
  LOOP
    v_n := v_n + private.push1_ajouter(v_t.id, p_evenement, p_params, p_destination, p_source_id);
  END LOOP;
  IF v_n = 0 AND EXISTS (
       SELECT 1 FROM public.student_profiles s
         JOIN public.profiles p ON p.id = s.profile_id
        WHERE s.profile_id = p_eleve AND s.student_type = 'autonomous' AND s.deleted_at IS NULL
          AND p.deleted_at IS NULL AND p.account_status IN ('active', 'provisional_active')) THEN
    v_n := private.push1_ajouter(p_eleve, p_evenement, p_params, p_destination, p_source_id);
  END IF;
  RETURN v_n;
END;
$function$;

-- Une personne adulte nommee (jamais un mineur, jamais un compte desactive).
CREATE FUNCTION private.ge_notifier_personne(
  p_profil uuid, p_evenement text, p_params jsonb, p_destination text, p_source_id text)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles p
                  WHERE p.id = p_profil AND p.deleted_at IS NULL
                    AND p.account_status IN ('active', 'provisional_active')
                    AND (p.access_until IS NULL OR p.access_until > pg_catalog.now()))
     OR EXISTS (SELECT 1 FROM public.student_profiles s
                 WHERE s.profile_id = p_profil AND s.student_type = 'minor') THEN
    RETURN 0;
  END IF;
  RETURN private.push1_ajouter(p_profil, p_evenement, p_params, p_destination, p_source_id);
END;
$function$;

-- Dans le socle : tous les admin (comme private.notifier_direction). Le lot EQUIPE remplace ce corps par le routage.
CREATE FUNCTION private.ge_notifier_responsables(
  p_evenement text, p_foyer uuid, p_params jsonb, p_destination text, p_source_id text)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  RETURN private.notifier_direction(p_evenement, coalesce(p_params, '{}'::pg_catalog.jsonb), p_destination,
                                    NULL::text, p_source_id);
END;
$function$;

-- 9. Fonctions : agir « au nom du titulaire » (extrait de private.admission_fiches_auto) ----------------

-- Echange les claims le temps d'appeler une fonction existante ; rend les claims de l'appelant a sauvegarder.
-- JAMAIS pour endosser un admin.
CREATE FUNCTION private.ge_endosser(p_profil uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_t public.profiles;
  v_sub text := pg_catalog.current_setting('request.jwt.claim.sub', true);
  v_claims text := pg_catalog.current_setting('request.jwt.claims', true);
  v_claim text := pg_catalog.current_setting('request.jwt.claim', true);
  v_nom text;
BEGIN
  SELECT p.* INTO v_t FROM public.profiles p WHERE p.id = p_profil;
  IF NOT FOUND OR v_t.role::text = 'admin' THEN
    RAISE EXCEPTION 'endossement refuse' USING ERRCODE = '42501';
  END IF;
  -- Les fonctions existantes s'appellent au nom du titulaire.
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', v_t.id::text, true);
  v_nom := pg_catalog.jsonb_build_object(
    'sub', v_t.id::text, 'role', 'authenticated',
    'app_metadata', pg_catalog.jsonb_build_object('role', v_t.role::text,
                                                  'household_id', coalesce(v_t.household_id::text, '')))::text;
  PERFORM pg_catalog.set_config('request.jwt.claims', v_nom, true);
  -- auth.jwt() lit request.jwt.claim avant request.jwt.claims.
  PERFORM pg_catalog.set_config('request.jwt.claim', v_nom, true);
  RETURN pg_catalog.jsonb_build_object('sub', v_sub, 'claims', v_claims, 'claim', v_claim);
END;
$function$;

CREATE FUNCTION private.ge_rendre(p_sauvegarde jsonb)
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  -- Les claims de l'appelant sont rendus.
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_sauvegarde ->> 'sub', ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', coalesce(p_sauvegarde ->> 'claims', ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claim', coalesce(p_sauvegarde ->> 'claim', ''), true);
END;
$function$;

-- 10. Fonctions : petits accesseurs et sortie de classe ----------------------------------------------

CREATE FUNCTION private.ge_foyer_de(p_profil uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p.household_id FROM public.profiles p WHERE p.id = p_profil;
$function$;

CREATE FUNCTION private.ge_titulaire_de(p_foyer uuid)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT h.primary_guardian_id FROM public.households h WHERE h.id = p_foyer;
$function$;

-- Memes instructions que public.retirer_eleve_groupe (corps relu en production le 29/11/2026), sans garde, pour
-- TOUTES les appartenances actives de l'eleve ; le journal est celui du geste appelant.
CREATE FUNCTION private.ge_sortir_de_classe(p_eleve uuid, p_motif text, p_acteur uuid)
RETURNS integer
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_groupes uuid[];
BEGIN
  WITH sorties AS (
    UPDATE public.groupe_membres
       SET left_at = pg_catalog.now(), left_by = p_acteur, left_reason = p_motif
     WHERE student_id = p_eleve AND left_at IS NULL
    RETURNING groupe_id)
  SELECT coalesce(pg_catalog.array_agg(s.groupe_id), ARRAY[]::uuid[]) INTO v_groupes FROM sorties s;

  -- L'eleve retire n'entre plus dans les seances a venir de la classe.
  UPDATE public.session_participants
     SET deleted_at = pg_catalog.now()
   WHERE profile_id = p_eleve
     AND deleted_at IS NULL
     AND session_id IN (
       SELECT s.id FROM public.sessions s
        WHERE s.groupe_id = ANY (v_groupes)
          AND s.started_at > pg_catalog.now()
          AND s.deleted_at IS NULL);
  RETURN pg_catalog.cardinality(v_groupes);
END;
$function$;

-- 11. Les deux lectures publiques ------------------------------------------------------------------

-- Ce que l'application montre : jamais d'exception ; un tuteur ou un eleve recoit capacites: [].
CREATE FUNCTION public.mes_capacites()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_a record;
  v_codes text[];
BEGIN
  SELECT a.* INTO v_a FROM private.ge_acteur() a;
  IF NOT FOUND THEN
    RETURN pg_catalog.jsonb_build_object('superAdministrateur', false, 'role', NULL, 'capacites', '[]'::pg_catalog.jsonb);
  END IF;
  SELECT coalesce(pg_catalog.array_agg(c.code ORDER BY c.rubrique, c.ordre), ARRAY[]::text[]) INTO v_codes
    FROM private.capacites_catalogue c
   WHERE private.a_capacite(c.code);
  RETURN pg_catalog.jsonb_build_object(
    'superAdministrateur', v_a.super_admin, 'role', v_a.role, 'capacites', pg_catalog.to_jsonb(v_codes));
EXCEPTION WHEN OTHERS THEN
  RETURN pg_catalog.jsonb_build_object('superAdministrateur', false, 'role', NULL, 'capacites', '[]'::pg_catalog.jsonb);
END;
$function$;

-- Le catalogue des gestes que la personne peut faire (tous pour le super administrateur).
CREATE FUNCTION public.catalogue_gestes()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_res jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.ge_acteur() a) THEN
    RETURN '[]'::pg_catalog.jsonb;
  END IF;
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'nom', g.nom, 'capacite', g.capacite, 'rubrique', g.rubrique, 'description', g.description,
           'parametres', g.parametres, 'lecture', g.lecture, 'agent', g.agent, 'lot', g.lot)
           ORDER BY g.rubrique, g.nom), '[]'::pg_catalog.jsonb) INTO v_res
    FROM private.gestes_catalogue g
   WHERE private.a_capacite(g.capacite);
  RETURN v_res;
EXCEPTION WHEN OTHERS THEN
  RETURN '[]'::pg_catalog.jsonb;
END;
$function$;

-- 12. Droits, proprietaire et commentaires ----------------------------------------------------------

DO $droits$
DECLARE
  v_oid pg_catalog.regprocedure;
  v_garde text;
BEGIN
  FOR v_oid, v_garde IN
    SELECT p.oid::pg_catalog.regprocedure,
           CASE WHEN n.nspname = 'public' THEN 'SESSION_POSITIVE' ELSE 'SERVER_INTERNAL' END
      FROM pg_catalog.pg_proc p
      JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE (n.nspname = 'private' AND p.proname IN (
              'ge_acteur', 'a_capacite', 'exiger_capacite', 'ge_reponse', 'ge_ouvrir', 'ge_refuser', 'ge_conclure',
              'ge_dernier_decideur', 'ge_verrouiller', 'ge_notifier_famille', 'ge_notifier_personne',
              'ge_notifier_responsables', 'ge_endosser', 'ge_rendre', 'ge_foyer_de', 'ge_titulaire_de',
              'ge_sortir_de_classe'))
        OR (n.nspname = 'public' AND p.proname IN ('mes_capacites', 'catalogue_gestes'))
  LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_oid);
    EXECUTE pg_catalog.format(
      'REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_oid);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid, pg_catalog.format(
      'GE-SOCLE: guard_type=%s; signature=%s; owner=postgres; search_path=""; date=2026-11-29. Socle de la gestion des eleves (CONTRAT-V1 1.3 a 1.10). Must-pass: supabase/tests/scenarios_ge_socle.sql.',
      v_garde, v_oid::text));
  END LOOP;
  -- Les deux seules fonctions executables par l'application : elles ne lisent que ce que la personne a le droit
  -- de savoir (ses propres capacites ; les gestes de ses capacites).
  GRANT EXECUTE ON FUNCTION public.mes_capacites() TO authenticated;
  GRANT EXECUTE ON FUNCTION public.catalogue_gestes() TO authenticated;
END
$droits$;

-- 13. Postflight --------------------------------------------------------------------------------------

DO $postflight$
DECLARE
  v_t text;
  v_r text;
  v_oid pg_catalog.regprocedure;
  v_n integer;
BEGIN
  FOREACH v_t IN ARRAY ARRAY[
    'private.capacites_catalogue', 'private.capacites_accordees', 'private.gestes_catalogue',
    'private.ge_idempotence', 'private.ge_journal', 'public.eleve_departs', 'private.foyer_responsables'
  ] LOOP
    IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = v_t::pg_catalog.regclass) THEN
      RAISE EXCEPTION 'GE-SOCLE : RLS inactive sur %', v_t;
    END IF;
    FOREACH v_r IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF pg_catalog.has_table_privilege(v_r, v_t,
           'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER') THEN
        RAISE EXCEPTION 'GE-SOCLE : % a un droit sur %', v_r, v_t;
      END IF;
    END LOOP;
  END LOOP;

  SELECT pg_catalog.count(*) INTO v_n FROM private.capacites_catalogue;
  IF v_n <> 42 THEN
    RAISE EXCEPTION 'GE-SOCLE : % capacites au catalogue (42 attendues)', v_n;
  END IF;
  IF (SELECT pg_catalog.count(*) FROM private.capacites_catalogue WHERE NOT delegable) <> 4 THEN
    RAISE EXCEPTION 'GE-SOCLE : il faut exactement 4 capacites non delegables';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'classes.mixite_enfants' AND value = 'false'::pg_catalog.jsonb) THEN
    RAISE EXCEPTION 'GE-SOCLE : reglage classes.mixite_enfants absent ou different de faux';
  END IF;

  FOR v_oid IN
    SELECT p.oid::pg_catalog.regprocedure
      FROM pg_catalog.pg_proc p
      JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE (n.nspname = 'private' AND p.proname LIKE ANY (ARRAY['ge\_%', 'a\_capacite', 'exiger\_capacite']))
        OR (n.nspname = 'public' AND p.proname IN ('mes_capacites', 'catalogue_gestes'))
  LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""'])
       OR pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('authenticated', v_oid, 'EXECUTE')
          <> (v_oid IN ('public.mes_capacites()'::pg_catalog.regprocedure, 'public.catalogue_gestes()'::pg_catalog.regprocedure))
       OR pg_catalog.obj_description(v_oid, 'pg_proc') NOT LIKE '%guard_type=%' THEN
      RAISE EXCEPTION 'GE-SOCLE : DEFINER, ACL ou commentaire invalide pour %', v_oid;
    END IF;
  END LOOP;
END
$postflight$;
