-- Documents verifiables : le registre, le sceau, la carte de membre et la verification publique.
--
-- * public.documents_emis : un document emis ne se corrige pas. Il s'annule, ou un autre le remplace.
--   Ce qui est imprime (jsonb), son empreinte SHA-256 et son sceau HMAC-SHA-256 y sont figes.
-- * La cle du sceau est tiree au hasard dans le coffre (Vault), sous le nom documents_sceau_v1. Aucune
--   fonction ne la rend. NE JAMAIS LA RETIRER DU COFFRE : tous les documents deja imprimes se liraient
--   "altere". Pour changer de cle, en creer une v2 et la nommer dans private.documents_cle_version() ;
--   chaque ligne garde le numero de la sienne.
-- * Sans coffre (base nue de la CI, poste local), la cle vit dans private.documents_cle_repli. Cette table
--   n'est pas creee quand le coffre existe.
-- * public.verifier_document est la seule porte ouverte au visiteur : contenu minimal, plafond par visiteur
--   et au total.
--
-- A LIRE AVANT D'INSTALLER : aucun mot d'effacement dans ce fichier. Consequence assumee : la garde du
-- registre bloque toute modification, et l'absence de tout droit de table bloque le reste pour chaque role
-- de l'application ; seul le proprietaire de la base pourrait encore retirer une ligne a la main.
-- Aucune donnee de personne lue ni ecrite a l'installation. Trois reglages (plafonds) ajoutes a public.app_config.
-- Sans BEGIN ni COMMIT de premier niveau. ASCII seulement.

-- ---------------------------------------------------------------------------
-- 0. Ce dont ce fichier depend
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_f text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.a_capacite(text)', 'private.com_est_mineur(uuid)', 'private.ge_foyer_accepte(uuid)',
    'private.photo_source(uuid)', 'private.plafond_horaire(text,integer)', 'public.app_account_valid()',
    'public.app_role()', 'public.est_du_foyer(uuid)', 'public.app_config_int(text,integer)',
    'public.log_sensitive_access(text,text,text,jsonb)', 'private.ge_jour()', 'extensions.hmac(bytea,bytea,text)',
    'extensions.digest(bytea,text)', 'extensions.gen_random_bytes(integer)'] LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'documents : % manque, rien n''est installe', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('private.person_registrations') IS NULL
     OR pg_catalog.to_regclass('private.comptes_officiels') IS NULL
     OR pg_catalog.to_regclass('public.eleve_departs') IS NULL THEN
    RAISE EXCEPTION 'documents : une table attendue manque, rien n''est installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Le registre
-- ---------------------------------------------------------------------------
CREATE TABLE public.documents_emis (
  id           uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  code         text        NOT NULL UNIQUE CHECK (code ~ '^[0-9A-HJKMNP-TV-Z]{12}$'),
  -- Les types a venir sont deja admis : un document de plus n'oblige pas a reecrire cette contrainte.
  type         text        NOT NULL CHECK (type IN (
                             'carte_membre', 'certificat_inscription', 'attestation_activite',
                             'attestation_niveau', 'releve_seances', 'engagement_signe',
                             'recu_paiement', 'lettre')),
  espace       text        CHECK (espace IN ('eleve', 'tuteur', 'enseignant', 'equipe', 'direction')),
  titulaire_id uuid        NOT NULL REFERENCES public.profiles (id),
  imprime      jsonb       NOT NULL CHECK (pg_catalog.jsonb_typeof(imprime) = 'object'),
  empreinte    text        NOT NULL CHECK (empreinte ~ '^[0-9a-f]{64}$'),
  sceau        bytea       NOT NULL CHECK (pg_catalog.octet_length(sceau) = 32),
  cle_version  smallint    NOT NULL DEFAULT 1 CHECK (cle_version >= 1),
  emis_par     uuid        REFERENCES public.profiles (id),
  emis_le      timestamptz NOT NULL,
  expire_le    timestamptz CHECK (expire_le > emis_le),
  etat         text        NOT NULL DEFAULT 'valide' CHECK (etat IN ('valide', 'annule', 'remplace')),
  clos_le      timestamptz,
  clos_par     uuid        REFERENCES public.profiles (id),
  clos_motif   text        CHECK (pg_catalog.char_length(clos_motif) BETWEEN 3 AND 300),
  remplace_id  uuid        UNIQUE REFERENCES public.documents_emis (id),
  efface_le    timestamptz,
  CHECK ((etat = 'valide') = (clos_le IS NULL)),
  CHECK (type <> 'carte_membre' OR (espace IS NOT NULL AND expire_le IS NOT NULL))
);
-- Une seule carte valide par personne et par espace.
CREATE UNIQUE INDEX documents_emis_une_carte ON public.documents_emis (titulaire_id, espace)
  WHERE type = 'carte_membre' AND etat = 'valide';
CREATE INDEX documents_emis_titulaire ON public.documents_emis (titulaire_id, emis_le DESC);
CREATE INDEX documents_emis_emis_par ON public.documents_emis (emis_par) WHERE emis_par IS NOT NULL;
CREATE INDEX documents_emis_clos_par ON public.documents_emis (clos_par) WHERE clos_par IS NOT NULL;

ALTER TABLE public.documents_emis ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.documents_emis OWNER TO postgres;
REVOKE ALL ON TABLE public.documents_emis FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON TABLE public.documents_emis IS
  'Registre des documents emis par l''academie : contenu imprime fige, empreinte SHA-256, sceau HMAC. RLS sans '
  'politique et aucun droit de table : fonctions SECURITY DEFINER seulement. Une ligne s''annule ou se remplace, '
  'elle ne se corrige pas.';

-- ---------------------------------------------------------------------------
-- 2. La cle du sceau
-- ---------------------------------------------------------------------------
DO $cle$
BEGIN
  IF pg_catalog.to_regclass('vault.decrypted_secrets') IS NOT NULL THEN
    EXECUTE $q$
      SELECT vault.create_secret(
               pg_catalog.encode(extensions.gen_random_bytes(32), 'hex'),
               'documents_sceau_v1',
               'Cle du sceau des documents emis. La retirer rendrait illisibles tous les documents deja imprimes.')
       WHERE NOT EXISTS (SELECT 1 FROM vault.decrypted_secrets WHERE name = 'documents_sceau_v1')
    $q$;
  ELSE
    EXECUTE $q$
      CREATE TABLE private.documents_cle_repli (
        nom text  PRIMARY KEY,
        cle bytea NOT NULL CHECK (pg_catalog.octet_length(cle) = 32)
      )
    $q$;
    EXECUTE 'ALTER TABLE private.documents_cle_repli ENABLE ROW LEVEL SECURITY';
    EXECUTE 'ALTER TABLE private.documents_cle_repli OWNER TO postgres';
    EXECUTE 'REVOKE ALL ON TABLE private.documents_cle_repli FROM PUBLIC, anon, authenticated, service_role, agent_ro';
    EXECUTE $q$
      INSERT INTO private.documents_cle_repli (nom, cle)
      VALUES ('documents_sceau_v1', extensions.gen_random_bytes(32))
    $q$;
  END IF;
END
$cle$;

CREATE FUNCTION private.documents_cle_version()
RETURNS smallint
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$ SELECT 1::smallint $function$;

CREATE FUNCTION private.documents_cle(p_version smallint)
RETURNS bytea
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $function$
DECLARE
  v_nom text := 'documents_sceau_v' || p_version::text;
  v_cle bytea;
BEGIN
  -- Le coffre d'abord, et lui seul s'il existe : une cle absente est une panne a voir, pas un repli muet.
  IF pg_catalog.to_regclass('vault.decrypted_secrets') IS NOT NULL THEN
    EXECUTE 'SELECT pg_catalog.decode(s.decrypted_secret, ''hex'') FROM vault.decrypted_secrets s WHERE s.name = $1'
      INTO v_cle USING v_nom;
  ELSE
    EXECUTE 'SELECT r.cle FROM private.documents_cle_repli r WHERE r.nom = $1' INTO v_cle USING v_nom;
  END IF;
  IF v_cle IS NULL OR pg_catalog.octet_length(v_cle) <> 32 THEN
    RAISE EXCEPTION 'documents : la cle du sceau est absente' USING ERRCODE = '55000';
  END IF;
  RETURN v_cle;
END;
$function$;

-- Le texte scelle : tout ce qui ne doit jamais changer, dans un ordre fixe, dates en UTC (jamais dans le
-- fuseau ni le format de la session qui relit). L'etat n'y est pas : lui seul evolue.
CREATE FUNCTION private.documents_canonique(d public.documents_emis)
RETURNS text
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT pg_catalog.concat_ws(E'\n', 'RA-DOC-1', d.code, d.type, coalesce(d.espace, ''), d.titulaire_id::text,
    coalesce(d.emis_par::text, ''),
    pg_catalog.to_char(d.emis_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US'),
    coalesce(pg_catalog.to_char(d.expire_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US'), ''),
    d.imprime::text);
$function$;

CREATE FUNCTION private.documents_empreinte(d public.documents_emis)
RETURNS text
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT pg_catalog.encode(extensions.digest(
    pg_catalog.convert_to(private.documents_canonique(d), 'UTF8'), 'sha256'), 'hex');
$function$;

CREATE FUNCTION private.documents_sceau(d public.documents_emis)
RETURNS bytea
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT extensions.hmac(pg_catalog.convert_to(private.documents_canonique(d), 'UTF8'),
                         private.documents_cle(d.cle_version), 'sha256');
$function$;

-- ---------------------------------------------------------------------------
-- 3. La garde : un document emis ne se corrige pas
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.documents_garde()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  v_efface boolean := OLD.efface_le IS NULL AND NEW.efface_le IS NOT NULL;
BEGIN
  IF (NEW.id, NEW.code, NEW.type, NEW.espace, NEW.titulaire_id, NEW.empreinte, NEW.sceau, NEW.cle_version,
      NEW.emis_par, NEW.emis_le, NEW.expire_le, NEW.remplace_id)
     IS DISTINCT FROM
     (OLD.id, OLD.code, OLD.type, OLD.espace, OLD.titulaire_id, OLD.empreinte, OLD.sceau, OLD.cle_version,
      OLD.emis_par, OLD.emis_le, OLD.expire_le, OLD.remplace_id) THEN
    RAISE EXCEPTION 'un document emis ne se modifie pas' USING ERRCODE = '42501';
  END IF;
  IF OLD.efface_le IS NOT NULL AND NEW.efface_le IS DISTINCT FROM OLD.efface_le THEN
    RAISE EXCEPTION 'un document emis ne se modifie pas' USING ERRCODE = '42501';
  END IF;
  -- Le contenu ne change qu'une fois, pour etre vide, quand la personne est effacee de l'application.
  IF NEW.imprime IS DISTINCT FROM OLD.imprime
     AND NOT (v_efface AND NEW.imprime = '{}'::pg_catalog.jsonb AND NEW.etat <> 'valide') THEN
    RAISE EXCEPTION 'un document emis ne se modifie pas' USING ERRCODE = '42501';
  END IF;
  -- Un document clos le reste.
  IF OLD.etat <> 'valide'
     AND (NEW.etat, NEW.clos_le, NEW.clos_par, NEW.clos_motif)
         IS DISTINCT FROM (OLD.etat, OLD.clos_le, OLD.clos_par, OLD.clos_motif) THEN
    RAISE EXCEPTION 'un document annule ou remplace le reste' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$function$;
CREATE TRIGGER documents_emis_garde
BEFORE UPDATE ON public.documents_emis
FOR EACH ROW EXECUTE FUNCTION private.documents_garde();

-- L'effacement d'un compte emporte le nom imprime : il ne reste qu'une empreinte et un document annule.
CREATE FUNCTION private.documents_effacer_si_anonymise()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.account_status = 'disabled'
     AND (NEW.first_name, NEW.last_name) IS DISTINCT FROM (OLD.first_name, OLD.last_name)
     AND NEW.first_name = 'Compte' AND NEW.last_name = U&'supprim\00E9' THEN
    UPDATE public.documents_emis d
       SET imprime = '{}'::pg_catalog.jsonb,
           efface_le = pg_catalog.now(),
           etat = CASE WHEN d.etat = 'valide' THEN 'annule' ELSE d.etat END,
           clos_le = coalesce(d.clos_le, pg_catalog.now())
     WHERE d.titulaire_id = NEW.id AND d.efface_le IS NULL;
  END IF;
  RETURN NULL;
END;
$function$;
CREATE TRIGGER profiles_documents_anonymisation
AFTER UPDATE OF first_name, last_name, account_status ON public.profiles
FOR EACH ROW EXECUTE FUNCTION private.documents_effacer_si_anonymise();

-- Le jour ecrit sur un document est celui de l'horloge de l'academie, un reglage de la direction.
CREATE FUNCTION private.documents_fuseau()
RETURNS text
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
  SELECT coalesce((SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'), 'UTC');
$function$;

-- ---------------------------------------------------------------------------
-- 4. Le code
-- ---------------------------------------------------------------------------
-- 12 signes parmi 32 : 60 bits. I, L, O et U sont absents ; a la saisie, O se lit 0, I et L se lisent 1.
CREATE FUNCTION private.documents_code_tirer()
RETURNS text
LANGUAGE sql
VOLATILE
SET search_path = ''
AS $function$
  SELECT pg_catalog.string_agg(pg_catalog.substr('0123456789ABCDEFGHJKMNPQRSTVWXYZ',
           (pg_catalog.get_byte(t.octets, i) & 31) + 1, 1), '' ORDER BY i)
    FROM (SELECT extensions.gen_random_bytes(12) AS octets) t, pg_catalog.generate_series(0, 11) i;
$function$;

CREATE FUNCTION private.documents_code_lire(p_saisie text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT CASE WHEN c.code ~ '^[0-9A-HJKMNP-TV-Z]{12}$' THEN c.code END
    FROM (SELECT pg_catalog.translate(
                   pg_catalog.regexp_replace(pg_catalog.upper(pg_catalog.left(coalesce(p_saisie, ''), 60)),
                                             '[^0-9A-Z]', '', 'g'),
                   'OIL', '011') AS code) c;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Emettre : la seule porte d'ecriture du registre, commune a tous les types
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.documents_inscrire(
  p_type text, p_espace text, p_titulaire uuid, p_emis_par uuid, p_expire_le timestamptz, p_imprime jsonb,
  p_remplace uuid)
RETURNS public.documents_emis
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  d public.documents_emis;
BEGIN
  d.id := pg_catalog.gen_random_uuid();
  d.type := p_type;
  d.espace := p_espace;
  d.titulaire_id := p_titulaire;
  d.imprime := p_imprime;
  d.cle_version := private.documents_cle_version();
  d.emis_par := p_emis_par;
  d.emis_le := pg_catalog.clock_timestamp();
  d.expire_le := p_expire_le;
  d.etat := 'valide';
  d.remplace_id := p_remplace;
  FOR i IN 1..5 LOOP
    d.code := private.documents_code_tirer();
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.documents_emis x WHERE x.code = d.code);
  END LOOP;
  d.empreinte := private.documents_empreinte(d);
  d.sceau := private.documents_sceau(d);
  INSERT INTO public.documents_emis VALUES (d.*);
  RETURN d;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. La carte de membre : qui y a droit, dans quel espace
-- ---------------------------------------------------------------------------
-- Une ligne par espace ou la personne est membre aujourd'hui. Aucune ligne : pas de carte (candidat, famille
-- pas encore acceptee, eleve parti, compte ferme).
CREATE FUNCTION private.documents_espaces(p_personne uuid)
RETURNS TABLE (espace text, fonction text, membre_depuis date)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  WITH p AS (
    SELECT pr.id, pr.role::text AS role, pr.household_id,
           coalesce(h.primary_guardian_id, pr.id) AS titulaire,
           coalesce(r.issued_at, pr.created_at) AS inscrit_le,
           (pr.access_until IS NULL OR pr.access_until > pg_catalog.now()) AS acces
      FROM public.profiles pr
      LEFT JOIN public.households h ON h.id = pr.household_id AND h.deleted_at IS NULL
      LEFT JOIN private.person_registrations r ON r.profile_id = pr.id
     WHERE pr.id = p_personne AND pr.deleted_at IS NULL
       AND pr.account_status IN ('active', 'provisional_active')
       AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = pr.id)
  ),
  -- Membre depuis le jour ou l'academie a dit oui, pas depuis la demande.
  oui AS (
    SELECT p.id, pg_catalog.min(e.cree_le) AS le
      FROM p
      JOIN public.candidatures c
        ON c.profile_id = CASE WHEN p.role = 'teacher' THEN p.id ELSE p.titulaire END
       AND (c.type_code = 'enseignant') = (p.role = 'teacher')
      JOIN public.candidature_evenements e ON e.candidature_id = c.id AND e.etape_apres = 'confirmee'
     GROUP BY p.id
  ),
  d AS (
    SELECT p.*, (greatest(p.inscrit_le, oui.le) AT TIME ZONE private.documents_fuseau())::date AS depuis
      FROM p LEFT JOIN oui ON oui.id = p.id
  ),
  actifs AS (
    -- Les eleves du foyer (la personne comprise) qui ne sont pas partis.
    SELECT e.id
      FROM d
      JOIN public.profiles e ON (e.id = d.id OR e.household_id = d.household_id)
       AND e.deleted_at IS NULL AND e.account_status IN ('active', 'provisional_active')
      JOIN public.student_profiles sp ON sp.profile_id = e.id AND sp.deleted_at IS NULL
     WHERE NOT EXISTS (SELECT 1 FROM public.eleve_departs x
                        WHERE x.eleve_id = e.id AND x.annule_le IS NULL AND x.reinscrit_le IS NULL
                          AND x.date_effet <= private.ge_jour())
  )
  SELECT 'eleve'::text, NULL::text, d.depuis FROM d
   WHERE EXISTS (SELECT 1 FROM actifs a WHERE a.id = d.id) AND private.ge_foyer_accepte(d.titulaire)
  UNION ALL
  -- Un adulte qui suit seul ses cours n'est le tuteur de personne.
  SELECT 'tuteur', NULL::text, d.depuis FROM d
   WHERE d.role = 'guardian' AND EXISTS (SELECT 1 FROM actifs a WHERE a.id <> d.id)
     AND private.ge_foyer_accepte(d.titulaire)
  UNION ALL
  SELECT 'enseignant', NULL::text, d.depuis FROM d
   WHERE d.role = 'teacher' AND d.acces
     AND EXISTS (SELECT 1 FROM public.teacher_profiles tp WHERE tp.profile_id = d.id AND tp.deleted_at IS NULL)
  UNION ALL
  SELECT 'equipe', CASE d.role WHEN 'accountant' THEN 'comptable' WHEN 'controller' THEN 'controleur'
                               ELSE 'collaborateur' END, d.depuis FROM d
   WHERE d.role IN ('associe', 'accountant', 'controller') AND d.acces
  UNION ALL
  SELECT 'direction', NULL::text, d.depuis FROM d WHERE d.role = 'admin';
$function$;

-- La carte tient-elle encore ? Moins strict que l'emission : un retard de paiement ou une nouvelle demande de
-- la famille ne se lit jamais sur une verification publique.
CREATE FUNCTION private.documents_toujours_membre(p_personne uuid, p_espace text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce((
    SELECT CASE p_espace
        WHEN 'eleve' THEN EXISTS (SELECT 1 FROM public.student_profiles sp
                                   WHERE sp.profile_id = p.id AND sp.deleted_at IS NULL)
                          AND NOT EXISTS (SELECT 1 FROM public.eleve_departs x
                                   WHERE x.eleve_id = p.id AND x.annule_le IS NULL AND x.reinscrit_le IS NULL
                                     AND x.date_effet <= private.ge_jour())
        WHEN 'tuteur' THEN p.role = 'guardian'
        WHEN 'enseignant' THEN p.role = 'teacher' AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
        WHEN 'equipe' THEN p.role IN ('associe', 'accountant', 'controller')
                           AND (p.access_until IS NULL OR p.access_until > pg_catalog.now())
        WHEN 'direction' THEN p.role = 'admin'
        ELSE false END
      FROM public.profiles p
     WHERE p.id = p_personne AND p.deleted_at IS NULL AND p.account_status IN ('active', 'provisional_active')),
    false);
$function$;

-- Ce que l'appelant peut faire de la carte d'une personne : 'lecture' (un mineur, la sienne), 'soi', 'tuteur',
-- 'direction' ; nul sinon.
CREATE FUNCTION private.documents_droit(p_personne uuid)
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi  uuid := auth.uid();
  v_role text;
BEGIN
  IF v_moi IS NULL OR p_personne IS NULL OR NOT coalesce(public.app_account_valid(), false) THEN
    RETURN NULL;
  END IF;
  IF p_personne = v_moi THEN
    RETURN CASE WHEN private.com_est_mineur(v_moi) THEN 'lecture' ELSE 'soi' END;
  END IF;
  IF coalesce(public.app_role() = 'guardian', false) AND coalesce(public.est_du_foyer(p_personne), false)
     AND private.com_est_mineur(p_personne) THEN
    RETURN 'tuteur';
  END IF;
  SELECT p.role::text INTO v_role FROM public.profiles p WHERE p.id = p_personne AND p.deleted_at IS NULL;
  IF v_role IN ('student', 'guardian') AND coalesce(private.a_capacite('comptes.corriger'), false) THEN
    RETURN 'direction';
  END IF;
  -- La carte d'un enseignant ou d'un membre de l'equipe : la direction seule (capacite non delegable).
  IF v_role IS NOT NULL AND v_role NOT IN ('student', 'guardian')
     AND coalesce(private.a_capacite('equipe.capacites'), false) THEN
    RETURN 'direction';
  END IF;
  RETURN NULL;
END;
$function$;

-- Une carte telle que l'application la dessine : ce qui est imprime, le code, et si un fait a change depuis.
CREATE FUNCTION private.documents_carte_json(d public.documents_emis)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
    'code', d.code, 'espace', d.espace, 'etat', d.etat, 'emis_le', d.emis_le, 'expire_le', d.expire_le,
    'imprime', d.imprime,
    'a_refaire', (d.imprime ->> 'prenom', d.imprime ->> 'nom', d.imprime ->> 'genre', d.imprime ->> 'fonction')
      IS DISTINCT FROM (p.first_name, p.last_name, p.gender::text,
        (SELECT e.fonction FROM private.documents_espaces(p.id) e WHERE e.espace = d.espace)))
    FROM public.profiles p WHERE p.id = d.titulaire_id;
$function$;

-- Lire n'ecrit rien : la page montre les faits et la carte en cours, elle n'en cree pas.
CREATE FUNCTION public.carte_membre_lire(p_personne uuid DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_personne uuid := coalesce(p_personne, auth.uid());
  v_droit    text := private.documents_droit(v_personne);
BEGIN
  IF v_droit IS NULL THEN
    RAISE EXCEPTION 'carte de membre : acces refuse' USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT pg_catalog.jsonb_build_object(
      'personne', pg_catalog.jsonb_build_object(
        'id', p.id, 'prenom', p.first_name, 'nom', p.last_name, 'genre', p.gender,
        'matricule', p.immutable_id, 'mineur', private.com_est_mineur(p.id),
        'photo', EXISTS (SELECT 1 FROM private.photo_source(p.id) s WHERE s.cle IS NOT NULL)),
      'droit', v_droit,
      'cartes', coalesce((
        SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                 'espace', e.espace, 'fonction', e.fonction,
                 'membre_depuis', pg_catalog.to_char(e.membre_depuis, 'YYYY-MM'),
                 'carte', (SELECT private.documents_carte_json(d) FROM public.documents_emis d
                            WHERE d.titulaire_id = p.id AND d.espace = e.espace AND d.type = 'carte_membre'
                              AND d.etat = 'valide' AND d.expire_le > pg_catalog.now())))
          FROM private.documents_espaces(p.id) e), '[]'::pg_catalog.jsonb))
      FROM public.profiles p WHERE p.id = v_personne);
END;
$function$;

-- Creer la carte, ou la refaire. L'appelant ne dit que des choix (espace, langue, photo) : tous les faits sont
-- lus ici. Sans p_refaire, une carte identique encore valide est rendue telle quelle (double toucher).
CREATE FUNCTION public.emettre_carte_membre(
  p_personne uuid, p_espace text, p_langue text DEFAULT 'fr', p_photo boolean DEFAULT false,
  p_refaire boolean DEFAULT false)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_moi     uuid := auth.uid();
  v_droit   text := private.documents_droit(p_personne);
  v_p       public.profiles;
  v_e       record;
  v_annee   integer := extract(year FROM private.ge_jour())::integer + 1;
  v_imprime jsonb;
  v_avant   public.documents_emis;
  d         public.documents_emis;
BEGIN
  IF v_droit IS NULL OR v_droit = 'lecture' THEN
    RAISE EXCEPTION 'carte de membre : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RAISE EXCEPTION 'langue' USING ERRCODE = '22023';
  END IF;
  -- Une carte a la fois par personne et par espace, meme sous deux appareils.
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(
    'carte_membre:' || p_personne::text || ':' || coalesce(p_espace, ''), 0));

  SELECT e.* INTO v_e FROM private.documents_espaces(p_personne) e WHERE e.espace = p_espace;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'carte de membre : cette personne n''est pas membre dans cet espace' USING ERRCODE = 'P0002';
  END IF;
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_personne;
  IF coalesce(pg_catalog.btrim(v_p.first_name), '') = '' OR coalesce(v_p.immutable_id, '') = '' THEN
    RAISE EXCEPTION 'carte de membre : le nom ou le matricule manque' USING ERRCODE = 'P0002';
  END IF;

  v_imprime := pg_catalog.jsonb_build_object(
    'fait', p_espace, 'fonction', v_e.fonction, 'prenom', v_p.first_name, 'nom', v_p.last_name,
    'genre', v_p.gender, 'matricule', v_p.immutable_id, 'mineur', private.com_est_mineur(p_personne),
    'membre_depuis', pg_catalog.to_char(v_e.membre_depuis, 'YYYY-MM'),
    'valable_jusqu_au', v_annee::text || '-12-31', 'langue', p_langue,
    'photo', coalesce(p_photo, false)
             AND EXISTS (SELECT 1 FROM private.photo_source(p_personne) s WHERE s.cle IS NOT NULL));

  SELECT x.* INTO v_avant FROM public.documents_emis x
   WHERE x.titulaire_id = p_personne AND x.espace = p_espace AND x.type = 'carte_membre' AND x.etat = 'valide'
     FOR UPDATE;
  IF v_avant.id IS NOT NULL AND NOT coalesce(p_refaire, false) AND v_avant.imprime = v_imprime
     AND v_avant.expire_le > pg_catalog.now() THEN
    RETURN private.documents_carte_json(v_avant);
  END IF;

  IF NOT private.plafond_horaire('documents-emission:' || v_moi::text,
                                 public.app_config_int('documents.emissions_par_heure', 30)) THEN
    RAISE EXCEPTION 'carte de membre : trop de cartes creees dans l''heure' USING ERRCODE = 'PT429';
  END IF;
  IF v_avant.id IS NOT NULL THEN
    UPDATE public.documents_emis
       SET etat = 'remplace', clos_le = pg_catalog.now(), clos_par = v_moi
     WHERE id = v_avant.id;
  END IF;
  d := private.documents_inscrire('carte_membre', p_espace, p_personne, v_moi,
    pg_catalog.make_timestamptz(v_annee + 1, 1, 1, 0, 0, 0, private.documents_fuseau()), v_imprime, v_avant.id);
  PERFORM public.log_sensitive_access('carte_membre_emise', 'documents_emis', d.id::text,
    pg_catalog.jsonb_build_object('profil_id', p_personne, 'espace', p_espace, 'par', v_droit,
                                  'remplace', v_avant.id));
  RETURN private.documents_carte_json(d);
END;
$function$;

-- Annuler : sa propre carte ou celle de son enfant (perdue), ou n'importe quel document pour la direction.
CREATE FUNCTION public.annuler_document(p_code text, p_motif text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_code  text := private.documents_code_lire(p_code);
  v_motif text := nullif(pg_catalog.btrim(p_motif), '');
  v_droit text;
  d       public.documents_emis;
BEGIN
  SELECT x.* INTO d FROM public.documents_emis x WHERE x.code = v_code FOR UPDATE;
  v_droit := private.documents_droit(d.titulaire_id);
  -- Code inconnu et document d'un autre : la meme reponse, pour ne rien apprendre a qui essaie des codes.
  IF v_droit IS NULL OR v_droit = 'lecture' OR (d.type <> 'carte_membre' AND v_droit <> 'direction') THEN
    RAISE EXCEPTION 'document : acces refuse' USING ERRCODE = '42501';
  END IF;
  IF v_droit = 'direction' AND v_motif IS NULL
     OR pg_catalog.char_length(v_motif) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'motif' USING ERRCODE = '22023';
  END IF;
  IF d.etat <> 'valide' THEN
    RETURN;
  END IF;
  UPDATE public.documents_emis
     SET etat = 'annule', clos_le = pg_catalog.now(), clos_par = auth.uid(), clos_motif = v_motif
   WHERE id = d.id;
  PERFORM public.log_sensitive_access('document_annule', 'documents_emis', d.id::text,
    pg_catalog.jsonb_build_object('profil_id', d.titulaire_id, 'type', d.type, 'par', v_droit));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. La verification publique
-- ---------------------------------------------------------------------------
INSERT INTO public.app_config (key, value) VALUES
  ('documents.emissions_par_heure', '30'::jsonb),
  ('documents.verifications_par_heure_par_visiteur', '60'::jsonb),
  ('documents.verifications_par_heure', '3000'::jsonb)
ON CONFLICT (key) DO NOTHING;

CREATE FUNCTION private.documents_reglages_valider()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
BEGIN
  IF NEW.key IN ('documents.emissions_par_heure', 'documents.verifications_par_heure_par_visiteur',
                 'documents.verifications_par_heure')
     AND (pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM 'number'
          OR (NEW.value #>> '{}') !~ '^[1-9][0-9]{0,4}$') THEN
    RAISE EXCEPTION 'reglage des documents : un entier de 1 a 99999 est attendu' USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$function$;
CREATE TRIGGER app_config_documents_valider
BEFORE INSERT OR UPDATE ON public.app_config
FOR EACH ROW EXECUTE FUNCTION private.documents_reglages_valider();

-- Le visiteur, sans garder son adresse : une empreinte ramenee a 65 536 seaux, pour que le compte des visites
-- n'enfle jamais la base. L'adresse posee par le reseau d'entree d'abord ; a defaut, la derniere de la chaine,
-- la seule que le visiteur ne peut pas ecrire lui-meme.
CREATE FUNCTION private.documents_seau_visiteur()
RETURNS text
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $function$
DECLARE
  v_entetes jsonb;
  v_adresse text;
BEGIN
  BEGIN
    v_entetes := nullif(pg_catalog.current_setting('request.headers', true), '')::pg_catalog.jsonb;
  EXCEPTION WHEN OTHERS THEN
    v_entetes := NULL;
  END;
  v_adresse := coalesce(nullif(pg_catalog.btrim(v_entetes ->> 'cf-connecting-ip'), ''),
    nullif(pg_catalog.btrim(pg_catalog.split_part(v_entetes ->> 'x-forwarded-for', ',', -1)), ''), 'inconnu');
  RETURN 'documents-visiteur:' || pg_catalog.left(pg_catalog.encode(extensions.digest(
    pg_catalog.convert_to(v_adresse, 'UTF8'), 'sha256'), 'hex'), 4);
END;
$function$;

-- Ouverte au visiteur. Six etats : authentique, expire, annule, remplace, altere, inconnu. L'identite (prenom,
-- initiale, matricule, fait) n'est rendue que pour un document authentique ou expire ; jamais la photo, l'age,
-- la classe, le motif d'une annulation ni un moyen de joindre la personne.
CREATE FUNCTION public.verifier_document(p_code text)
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
    'empreinte', pg_catalog.left(d.empreinte, 12));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 8. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.documents_cle_version()', 'private.documents_cle(smallint)',
    'private.documents_canonique(public.documents_emis)', 'private.documents_empreinte(public.documents_emis)',
    'private.documents_sceau(public.documents_emis)', 'private.documents_garde()',
    'private.documents_effacer_si_anonymise()', 'private.documents_fuseau()', 'private.documents_code_tirer()',
    'private.documents_code_lire(text)',
    'private.documents_inscrire(text,text,uuid,uuid,timestamptz,jsonb,uuid)',
    'private.documents_espaces(uuid)', 'private.documents_toujours_membre(uuid,text)',
    'private.documents_droit(uuid)', 'private.documents_carte_json(public.documents_emis)',
    'private.documents_reglages_valider()', 'private.documents_seau_visiteur()',
    'public.carte_membre_lire(uuid)', 'public.emettre_carte_membre(uuid,text,text,boolean,boolean)',
    'public.annuler_document(text,text)', 'public.verifier_document(text)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', v_f);
  END LOOP;
END
$droits$;
GRANT EXECUTE ON FUNCTION public.carte_membre_lire(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.emettre_carte_membre(uuid, text, text, boolean, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.annuler_document(text, text) TO authenticated;
-- Ouverte au visiteur par choix : on verifie un papier sans avoir de compte.
GRANT EXECUTE ON FUNCTION public.verifier_document(text) TO anon, authenticated;

COMMENT ON FUNCTION public.carte_membre_lire(uuid) IS
  'La carte de membre d''une personne : ses faits et la carte valide de chaque espace. Soi-meme, le tuteur pour '
  'son enfant mineur, la direction selon ses capacites. N''ecrit rien.';
COMMENT ON FUNCTION public.emettre_carte_membre(uuid, text, text, boolean, boolean) IS
  'Cree la carte de membre d''une personne dans un espace ; la precedente devient remplacee. Les faits sont lus '
  'par le serveur. Un mineur ne cree pas la sienne. Journal : carte_membre_emise.';
COMMENT ON FUNCTION public.annuler_document(text, text) IS
  'Annule un document emis. Une carte : son titulaire, le tuteur d''un mineur, la direction (motif obligatoire). '
  'Les autres types : la direction seule. Journal : document_annule.';
COMMENT ON FUNCTION public.verifier_document(text) IS
  'Verification publique d''un document par son code. Plafonnee par visiteur et au total (HTTP 429). Contenu '
  'minimal : etat, type, prenom et initiale, matricule, fait, dates, debut de l''empreinte.';

-- ---------------------------------------------------------------------------
-- 9. Controle final
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF pg_catalog.has_table_privilege('anon', 'public.documents_emis', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.documents_emis', 'SELECT')
     OR pg_catalog.has_table_privilege('service_role', 'public.documents_emis', 'INSERT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.documents_emis', 'UPDATE')
     OR NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'public.documents_emis'::regclass) THEN
    RAISE EXCEPTION 'documents : droits inattendus sur le registre';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['public.carte_membre_lire(uuid)',
                             'public.emettre_carte_membre(uuid,text,text,boolean,boolean)',
                             'public.annuler_document(text,text)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'documents : droits inattendus sur %', v_f;
    END IF;
  END LOOP;
  IF NOT pg_catalog.has_function_privilege('anon', 'public.verifier_document(text)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.documents_cle(smallint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.documents_cle(smallint)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated',
          'private.documents_inscrire(text,text,uuid,uuid,timestamptz,jsonb,uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'documents : droits inattendus sur une fonction du sceau';
  END IF;
  -- La cle existe et se lit, sans jamais etre montree.
  PERFORM private.documents_cle(private.documents_cle_version());
END
$postflight$;
