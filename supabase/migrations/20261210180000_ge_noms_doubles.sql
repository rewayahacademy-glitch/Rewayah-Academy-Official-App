-- GE NOMS DOUBLES (V1-NOMS-DOUBLES, 29/11/2026) : detecter les noms en double (« X X », « Amina X » + X).
--
-- Directeur, 29/11/2026 : « doter le systeme des filtres qui detectent les noms de famille en double
-- comme actuellement "bah bah" : sur l'inscription le parent avait deja choisi le nom de famille de l'enfant
-- quelque part, et le systeme a aussi ajoute apres le nom de famille du tuteur, et on se retrouve avec un
-- enfant avec deux noms. »
--
-- Cause prouvee dans le code (fichier:ligne, voir RETOURS-TERRAIN-INSCRIPTIONS.md) :
--   * aucune fonction serveur ne recolle un nom : `private.creer_profil_inscription_interne` range
--     `btrim(p_last_name)` tel que recu (20261029120000, ~ligne 69) et la demande reprend
--     `prenom || ' ' || nom` (~ligne 84) ; le nom « X X » du tuteur vient donc de la saisie
--     (ou du remplissage automatique du navigateur), et aucune verification ne l'interrogeait ;
--   * les enfants heritent ensuite ce nom : `admission_fiches_auto` passe `v_t.last_name` a
--     `creer_profil_enfant` (20261130989000, ~ligne 183), `ajouter_enfant_famille` passe
--     `coalesce(v_nom, v_t.last_name)` (20261210120000, ~ligne 1070), `mes_apprenants_demande` rend
--     `nom_famille` = nom du titulaire (20261030140000, ~ligne 506).
--
-- Ce que le fichier pose (aucune donnee existante n'est touchee a l'installation : les profils deja concernes
-- se corrigent par le geste existant `corriger_identite`, par la direction, avec un motif) :
--   * private.nom_mots(texte)               : les mots d'un nom, sans casse ni accents ni voyelles breves arabes ;
--   * private.nom_a_verifier(prenom, nom)   : les motifs, fonction pure (IMMUTABLE) :
--       mot_repete_dans_nom      « X X » dans le nom ;
--       nom_dans_prenom          le prenom (deux mots au moins) finit par le dernier mot du nom ;
--       mot_repete_dans_prenom   « Amina Amina » dans le prenom ;
--   * public.noms_a_verifier(curseur, taille) : la liste, pour la direction (capacite eleves.voir), a curseur ;
--   * un declencheur a la creation d'un profil d'enfant : si le prenom finit deja par le nom entier du tuteur
--     (herite), le nom n'est pas ajoute une seconde fois ; la trace va a audit_logs ;
--   * une ligne au catalogue des gestes.
--
-- Ajout du 29/11/2026 (directeur : « assumer automatiquement que les enfants sont les fils du tuteur est une
-- erreur ») : le nom de famille et le lien de chaque enfant sont DEMANDES a la famille, jamais supposes.
--   * candidature_apprenants.nom, lien_titulaire, lien_titulaire_precision : colonnes nullables, sans valeur par
--     defaut (le lien titulaire-enfant n'existait nulle part) ; CHECK sur les valeurs fermees et sur « autre » ;
--   * inscrire_titulaire (meme corps + private.apprenants_nom_lien), mes_apprenants_demande (rend nom, lien,
--     precision ; nom_famille = nom de l'enfant, sinon celui du titulaire), admission_fiches_auto (le nom de
--     l'enfant quand il est donne), lire_famille et dossier_eleve (le lien est rendu) : reecrites par
--     CREATE OR REPLACE a partir du corps installe, une ligne retouchee chacune ; l'empreinte F86 de
--     inscrire_titulaire et mes_apprenants_demande est recalculee dans leur commentaire ;
--   * motif nom_suppose : un eleve lie a une ligne de demande sans nom (demande ancienne), signale seulement ;
--   * corriger_nom : confirme (rien ne change) ou corrige par corriger_identite, sans copie de sa logique.
-- Pour une demande ancienne, le profil est cree comme avant (aucune autre information).
--
-- Une detection n'est JAMAIS une correction : « Mohamed Mohamed » ou « Salah Salah » existent. La liste signale,
-- la personne ou la direction decide. La correction est celle de `corriger_identite` (K3, GE-COMPTES) : motif
-- obligatoire, journal avec l'ancien et le nouveau nom, notification ; `corriger_nom` s'y appuie. Il ne couvre pas les enseignants (role teacher) : la liste les signale (`corrigeable` faux).
--
-- Fichier sans aucun mot d'effacement, sans transaction de premier niveau.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.exiger_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_curseur_coder(text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_curseur_lire(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.cand_normaliser(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_foyer_de(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.agent_identite_masquee()') IS NULL
     OR pg_catalog.to_regprocedure('public.corriger_identite(uuid,text,text,text,integer,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.nom_propre_valide(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.admission_fiches_auto(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.inscrire_titulaire(text,text,text,public.gender,text,boolean,jsonb,text,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('public.lire_famille(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.dossier_eleve(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.mes_apprenants_demande()') IS NULL
     OR pg_catalog.to_regclass('private.gestes_catalogue') IS NULL THEN
    RAISE EXCEPTION 'GE-NOMS-DOUBLES : installer d''abord le socle (20261210115000), les personnes (20261210130000) et les comptes (20261210120000)';
  END IF;
  IF pg_catalog.to_regprocedure('private.nom_a_verifier(text,text,boolean)') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-NOMS-DOUBLES : le lot est deja installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Les mots d'un nom
-- ---------------------------------------------------------------------------
-- Sans casse, sans accents latins courants (meme alphabet que private.ge_comptes_nom_cle, sans dependre de
-- l'extension unaccent), sans voyelles breves ni tatwil arabes, espaces multiples reduits. Un trait d'union
-- reste dans le mot : « Jean-Jean » est un seul mot.
CREATE FUNCTION private.nom_mots(p_texte text)
RETURNS text[]
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT coalesce(
    pg_catalog.regexp_split_to_array(
      nullif(pg_catalog.btrim(pg_catalog.regexp_replace(
        pg_catalog.lower(pg_catalog.translate(
          coalesce(p_texte, ''),
          'ÀÁÂÃÄÅàáâãäåÇçÈÉÊËèéêëÌÍÎÏìíîïÑñÒÓÔÕÖòóôõöÙÚÛÜùúûüÝýÿ',
          'AAAAAAaaaaaaCcEEEEeeeeIIIIiiiiNnOOOOOoooooUUUUuuuuYyy')),
        '[ً-ٰٟـ]', '', 'g')), ''),
      '\s+'),
    ARRAY[]::text[]);
$function$;

-- ---------------------------------------------------------------------------
-- 2. Les motifs : fonction pure
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.nom_a_verifier(p_prenom text, p_nom text, p_nom_suppose boolean DEFAULT false)
RETURNS text[]
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $function$
DECLARE
  v_p text[] := private.nom_mots(p_prenom);
  v_n text[] := private.nom_mots(p_nom);
  v_lp integer := coalesce(pg_catalog.array_length(v_p, 1), 0);
  v_ln integer := coalesce(pg_catalog.array_length(v_n, 1), 0);
  v_r text[] := ARRAY[]::text[];
  i integer;
BEGIN
  FOR i IN 2..v_ln LOOP
    IF v_n[i] = v_n[i - 1] THEN
      v_r := pg_catalog.array_append(v_r, 'mot_repete_dans_nom');
      EXIT;
    END IF;
  END LOOP;
  IF v_ln >= 1 AND v_lp >= 2 AND v_p[v_lp] = v_n[v_ln] THEN
    v_r := pg_catalog.array_append(v_r, 'nom_dans_prenom');
  END IF;
  FOR i IN 2..v_lp LOOP
    IF v_p[i] = v_p[i - 1] THEN
      v_r := pg_catalog.array_append(v_r, 'mot_repete_dans_prenom');
      EXIT;
    END IF;
  END LOOP;
  -- Le nom du titulaire a ete donne a l'enfant sans que la famille le confirme (demande ancienne).
  IF coalesce(p_nom_suppose, false) THEN
    v_r := pg_catalog.array_append(v_r, 'nom_suppose');
  END IF;
  RETURN v_r;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. La lecture de la direction
-- ---------------------------------------------------------------------------
-- Les personnes actives (eleves, tuteurs, enseignants) dont le nom a au moins un motif. Reponse de lecture du
-- socle (comme lister_eleves) : {lignes, total, suivant, taille}. Tri par nom puis identifiant, curseur opaque.
CREATE FUNCTION public.noms_a_verifier(
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('eleves.voir');
  v_masque boolean := public.agent_identite_masquee();
  v_taille integer := least(greatest(coalesce(p_taille, 50), 1), 100);
  v_cle text;
  v_cid uuid;
  v_res jsonb;
BEGIN
  SELECT c.cle, c.id INTO v_cle, v_cid FROM private.ge_curseur_lire(p_curseur) c;

  WITH b AS (
    SELECT p.id, p.immutable_id, p.first_name, p.last_name, p.role,
           private.nom_a_verifier(p.first_name, p.last_name,
             p.role = 'student' AND EXISTS (SELECT 1 FROM public.candidature_apprenants a
                                             WHERE a.profil_eleve_id = p.id AND NOT a.est_titulaire
                                               AND a.nom IS NULL)) AS motifs,
           private.cand_normaliser(coalesce(p.last_name, '') || ' ' || coalesce(p.first_name, '')) AS k
      FROM public.profiles p
     WHERE p.deleted_at IS NULL
       AND p.role IN ('student', 'guardian', 'teacher')
       AND p.account_status IN ('active', 'provisional_active')
  ), f AS (
    SELECT b.*, pg_catalog.count(*) OVER () AS tot
      FROM b
     WHERE pg_catalog.cardinality(b.motifs) > 0
  ), pg AS (
    SELECT f.*, pg_catalog.row_number() OVER (ORDER BY f.k, f.id) AS rn
      FROM f
     WHERE v_cle IS NULL OR (f.k, f.id) > (v_cle, v_cid)
     ORDER BY f.k, f.id
     LIMIT v_taille + 1
  )
  SELECT pg_catalog.jsonb_build_object(
           'lignes', coalesce(pg_catalog.jsonb_agg(
             pg_catalog.jsonb_build_object(
               'id', x.id,
               'matricule', x.immutable_id,
               'prenom', CASE WHEN v_masque THEN NULL ELSE x.first_name END,
               'nom', CASE WHEN v_masque THEN NULL ELSE x.last_name END,
               'role', x.role::text,
               'motifs', pg_catalog.to_jsonb(x.motifs),
               'foyer', private.ge_foyer_de(x.id),
               'lien', private.ge_lien_json(x.id),
               -- corriger_identite ne couvre que les tuteurs et les eleves.
               'corrigeable', x.role IN ('student', 'guardian'))
             ORDER BY x.rn) FILTER (WHERE x.rn <= v_taille), '[]'::jsonb),
           'total', (SELECT pg_catalog.count(*)::integer FROM f),
           'suivant', CASE WHEN pg_catalog.bool_or(x.rn > v_taille)
                           THEN (pg_catalog.array_agg(private.ge_curseur_coder(x.k, x.id) ORDER BY x.rn)
                                   FILTER (WHERE x.rn = v_taille))[1] END,
           'taille', v_taille)
    INTO v_res
    FROM pg x;
  RETURN v_res;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. A la creation d'un enfant : le nom du tuteur n'est pas ajoute deux fois
-- ---------------------------------------------------------------------------
-- Cas sur, et seulement celui-la : le profil est un eleve rattache a un foyer, son nom est celui du tuteur
-- titulaire (nom herite), et son prenom (au moins deux mots) finit deja par ce nom ENTIER. On retire alors
-- ce nom du prenom (« Amina X » + X devient « Amina » + X). Le reste d'un prenom doit garder au moins deux
-- lettres. Tout autre cas est laisse tel quel : la direction le voit dans noms_a_verifier. Un echec de la trace
-- ne bloque jamais la creation.
CREATE FUNCTION private.profil_enfant_nom_double_trg()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_tuteur text;
  v_nom text[];
  v_prenom text[];
  v_brut text[];
  v_lp integer;
  v_ln integer;
  v_reste text;
BEGIN
  IF NEW.role IS DISTINCT FROM 'student' OR NEW.household_id IS NULL THEN
    RETURN NEW;
  END IF;
  SELECT g.last_name INTO v_tuteur
    FROM public.households h
    JOIN public.profiles g ON g.id = h.primary_guardian_id
   WHERE h.id = NEW.household_id;
  IF v_tuteur IS NULL THEN
    RETURN NEW;
  END IF;
  v_nom := private.nom_mots(NEW.last_name);
  IF v_nom <> private.nom_mots(v_tuteur) OR pg_catalog.cardinality(v_nom) = 0 THEN
    RETURN NEW;
  END IF;
  v_prenom := private.nom_mots(NEW.first_name);
  v_brut := pg_catalog.regexp_split_to_array(pg_catalog.btrim(NEW.first_name), '\s+');
  v_lp := pg_catalog.cardinality(v_prenom);
  v_ln := pg_catalog.cardinality(v_nom);
  IF v_lp <= v_ln OR pg_catalog.cardinality(v_brut) <> v_lp
     OR v_prenom[(v_lp - v_ln + 1):v_lp] <> v_nom THEN
    RETURN NEW;
  END IF;
  v_reste := pg_catalog.btrim(pg_catalog.array_to_string(v_brut[1:(v_lp - v_ln)], ' '));
  IF pg_catalog.length(v_reste) < 2 THEN
    RETURN NEW;
  END IF;
  BEGIN
    PERFORM public.log_sensitive_access('nom_enfant_double_evite', 'profiles', NEW.id::text,
      pg_catalog.jsonb_build_object('prenom_recu', NEW.first_name, 'prenom_garde', v_reste,
                                    'household_id', NEW.household_id));
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;
  NEW.first_name := v_reste;
  RETURN NEW;
END;
$function$;

CREATE TRIGGER profiles_enfant_nom_double
  BEFORE INSERT ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION private.profil_enfant_nom_double_trg();

-- ---------------------------------------------------------------------------
-- 4 bis. Le nom et le lien de chaque enfant, demandes a la famille (directeur, 29/11/2026)
-- ---------------------------------------------------------------------------
-- « Assumer automatiquement que les enfants sont les fils du tuteur est une erreur : un tuteur peut inscrire
-- des proches, des nieces, des cousins qui sont sous sa responsabilite mais pas forcement le meme nom de
-- famille. » Le lien entre le titulaire et un enfant n'existait nulle part (profiles, households, liens du foyer :
-- aucune colonne ; `lien_titulaire` de la table des versements est le lien avec le titulaire d'un compte bancaire,
-- sans rapport). Trois colonnes nullables, sans valeur par defaut : une demande ancienne n'a ni nom ni lien, et
-- rien n'est suppose.
ALTER TABLE public.candidature_apprenants
  ADD COLUMN nom text,
  ADD COLUMN lien_titulaire text,
  ADD COLUMN lien_titulaire_precision text,
  ADD CONSTRAINT candidature_apprenants_nom_check
    CHECK (nom IS NULL OR pg_catalog.length(pg_catalog.btrim(nom)) BETWEEN 1 AND 80),
  ADD CONSTRAINT candidature_apprenants_lien_check
    CHECK (lien_titulaire IS NULL
           OR lien_titulaire IN ('parent', 'grand_parent', 'oncle_tante', 'frere_soeur', 'autre')),
  ADD CONSTRAINT candidature_apprenants_lien_precision_check
    CHECK (lien_titulaire_precision IS NULL
           OR (lien_titulaire = 'autre'
               AND pg_catalog.length(pg_catalog.btrim(lien_titulaire_precision)) BETWEEN 1 AND 60)),
  ADD CONSTRAINT candidature_apprenants_lien_autre_precise
    CHECK (lien_titulaire IS DISTINCT FROM 'autre' OR lien_titulaire_precision IS NOT NULL),
  ADD CONSTRAINT candidature_apprenants_titulaire_sans_lien
    CHECK (NOT est_titulaire OR (nom IS NULL AND lien_titulaire IS NULL));
COMMENT ON COLUMN public.candidature_apprenants.nom IS
  'V1-NOMS-DOUBLES (29/11/2026) : le nom de famille de l''enfant, tel que la famille l''a donne ; NULL pour une demande ancienne (le nom du titulaire lui a ete donne sans confirmation).';
COMMENT ON COLUMN public.candidature_apprenants.lien_titulaire IS
  'V1-NOMS-DOUBLES (29/11/2026) : le lien du titulaire avec l''enfant : parent, grand_parent, oncle_tante, frere_soeur ou autre (alors precise).';

-- La famille donne le nom et le lien de chaque enfant avec sa demande. Le rang est celui de la liste envoyee.
-- Un client plus ancien n'envoie ni l'un ni l'autre : rien n'est ecrit, rien n'est suppose.
CREATE FUNCTION private.apprenants_nom_lien(p_titulaire uuid, p_apprenants jsonb)
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_candidature uuid;
  v_a jsonb;
  v_rang integer := 0;
  v_nom text;
  v_lien text;
  v_precision text;
BEGIN
  IF p_apprenants IS NULL OR pg_catalog.jsonb_typeof(p_apprenants) <> 'array' THEN
    RETURN;
  END IF;
  SELECT c.id INTO v_candidature
    FROM public.candidatures c
   WHERE c.profile_id = p_titulaire AND c.type_code IN ('famille', 'eleve_adulte');
  IF v_candidature IS NULL THEN
    RETURN;
  END IF;
  FOR v_a IN SELECT e FROM pg_catalog.jsonb_array_elements(p_apprenants) AS e LOOP
    v_rang := v_rang + 1;
    IF pg_catalog.jsonb_typeof(v_a) <> 'object' OR coalesce((v_a ->> 'est_titulaire')::boolean, false) THEN
      CONTINUE;
    END IF;
    v_nom := nullif(pg_catalog.btrim(coalesce(v_a ->> 'nom', '')), '');
    v_lien := nullif(pg_catalog.btrim(coalesce(v_a ->> 'lien_titulaire', '')), '');
    v_precision := nullif(pg_catalog.btrim(coalesce(v_a ->> 'lien_precision', '')), '');
    IF v_nom IS NOT NULL AND (pg_catalog.length(v_nom) > 80 OR NOT private.nom_propre_valide(v_nom)) THEN
      RAISE EXCEPTION 'nom_non_conforme' USING ERRCODE = '22023';
    END IF;
    IF v_lien IS NOT NULL AND v_lien NOT IN ('parent', 'grand_parent', 'oncle_tante', 'frere_soeur', 'autre') THEN
      RAISE EXCEPTION 'lien_inconnu' USING ERRCODE = '22023';
    END IF;
    IF v_lien = 'autre' AND (v_precision IS NULL OR pg_catalog.length(v_precision) > 60) THEN
      RAISE EXCEPTION 'lien_autre_a_preciser' USING ERRCODE = '22023';
    END IF;
    IF v_lien IS DISTINCT FROM 'autre' THEN
      v_precision := NULL;
    END IF;
    UPDATE public.candidature_apprenants a
       SET nom = v_nom, lien_titulaire = v_lien, lien_titulaire_precision = v_precision
     WHERE a.candidature_id = v_candidature AND a.rang = v_rang AND NOT a.est_titulaire;
  END LOOP;
END;
$function$;

-- inscrire_titulaire : meme corps, une ligne de plus.
CREATE OR REPLACE FUNCTION public.inscrire_titulaire(p_usage text, p_first_name text, p_last_name text, p_gender public.gender DEFAULT NULL::public.gender, p_timezone text DEFAULT 'Europe/Paris'::text, p_suit_des_cours boolean DEFAULT false, p_apprenants jsonb DEFAULT NULL::jsonb, p_source text DEFAULT NULL::text, p_langue text DEFAULT NULL::text, p_whatsapp text DEFAULT NULL::text)
 RETURNS public.profiles
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_profile public.profiles;
  v_numero text;
  v_candidature uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'aucune session'; END IF;
  -- Refuse avant toute ecriture : un numero mal forme ne cree rien.
  v_numero := private.whatsapp_normaliser(p_whatsapp);
  v_profile := private.inscrire_titulaire_avant_whatsapp(
    p_usage, p_first_name, p_last_name, p_gender, p_timezone, p_suit_des_cours,
    p_apprenants, p_source, p_langue);
  -- V1-NOMS-DOUBLES : le nom et le lien de chaque enfant, tels que la famille les a donnes.
  PERFORM private.apprenants_nom_lien(v_profile.id, p_apprenants);
  IF v_numero IS NOT NULL THEN
    SELECT c.id INTO v_candidature
      FROM public.candidatures c
     WHERE c.profile_id = v_profile.id AND c.type_code IN ('famille', 'eleve_adulte');
    IF v_candidature IS NOT NULL THEN
      INSERT INTO public.candidature_contacts (candidature_id, telephone)
      VALUES (v_candidature, v_numero)
      ON CONFLICT (candidature_id) DO UPDATE
        SET telephone = EXCLUDED.telephone, telephone_brut = NULL;
    END IF;
  END IF;
  RETURN v_profile;
END;
$function$;

-- mes_apprenants_demande : le nom de l'enfant (celui du titulaire seulement s'il n'a pas ete donne) et le lien.
CREATE OR REPLACE FUNCTION public.mes_apprenants_demande()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', a.id,
           'prenom', a.prenom,
           'age', a.age,
           'genre', a.genre,
           'est_titulaire', a.est_titulaire,
           'niveau', a.niveau_declare,
           'objectif', a.objectif,
           'moments', a.moments,
           'langue', a.langue_code,
           'profil_eleve_id', a.profil_eleve_id,
           'nom', a.nom,
           'lien_titulaire', a.lien_titulaire,
           'lien_precision', a.lien_titulaire_precision,
           'nom_famille', coalesce(a.nom, (SELECT p.last_name FROM public.profiles p WHERE p.id = c.profile_id)),
           'profil_probable', CASE WHEN a.profil_eleve_id IS NULL AND NOT a.est_titulaire THEN (
             SELECT e.id
               FROM public.profiles e
               JOIN public.profiles t ON t.id = c.profile_id
              WHERE e.household_id = t.household_id AND e.role = 'student'
                AND e.deleted_at IS NULL
                AND pg_catalog.lower(e.first_name) = pg_catalog.lower(a.prenom)
                AND NOT EXISTS (SELECT 1 FROM public.candidature_apprenants l
                                 WHERE l.profil_eleve_id = e.id)
              ORDER BY e.created_at, e.id
              LIMIT 1) END) ORDER BY a.rang), '[]'::jsonb)
    FROM public.candidature_apprenants a
    JOIN public.candidatures c ON c.id = a.candidature_id
   WHERE c.profile_id = auth.uid()
     AND c.type_code IN ('famille', 'eleve_adulte');
$function$;

-- admission_fiches_auto : le nom de l'enfant quand la famille l'a donne, sinon (demande ancienne) celui du titulaire.
CREATE OR REPLACE FUNCTION private.admission_fiches_auto(p_candidature_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_c public.candidatures;
  v_t public.profiles;
  v_sub text := current_setting('request.jwt.claim.sub', true);
  v_claims text := current_setting('request.jwt.claims', true);
  v_claim text := current_setting('request.jwt.claim', true);
  v_nom text;
  v_a public.candidature_apprenants;
  v_probable uuid;
  v_eleve uuid;
  v_lies integer := 0;
  v_echecs jsonb := '[]'::jsonb;
BEGIN
  SELECT c.* INTO v_c FROM public.candidatures c WHERE c.id = p_candidature_id;
  IF NOT FOUND OR v_c.type_code NOT IN ('famille', 'eleve_adulte')
     OR v_c.etape <> 'confirmee' OR v_c.issue <> 'en_cours' THEN
    RETURN 0;
  END IF;
  SELECT p.* INTO v_t FROM public.profiles p WHERE p.id = v_c.profile_id;
  IF NOT FOUND OR v_t.role <> 'guardian' OR v_t.deleted_at IS NOT NULL
     OR v_t.household_id IS NULL
     OR v_t.account_status NOT IN ('active', 'provisional_active') THEN
    RETURN 0;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.candidature_apprenants a
                  WHERE a.candidature_id = v_c.id AND a.profil_eleve_id IS NULL) THEN
    RETURN 0;
  END IF;

  -- Les fonctions existantes s'appellent au nom du titulaire.
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', v_t.id::text, true);
  v_nom := pg_catalog.jsonb_build_object(
    'sub', v_t.id::text, 'role', 'authenticated',
    'app_metadata', pg_catalog.jsonb_build_object('role', 'guardian',
                                                  'household_id', v_t.household_id::text))::text;
  PERFORM pg_catalog.set_config('request.jwt.claims', v_nom, true);
  -- auth.jwt() lit request.jwt.claim avant request.jwt.claims.
  PERFORM pg_catalog.set_config('request.jwt.claim', v_nom, true);

  FOR v_a IN
    SELECT a.* FROM public.candidature_apprenants a
     WHERE a.candidature_id = v_c.id AND a.profil_eleve_id IS NULL
     ORDER BY a.rang
  LOOP
    BEGIN
      IF v_a.est_titulaire THEN
        IF NOT EXISTS (SELECT 1 FROM public.student_profiles s
                        WHERE s.profile_id = v_t.id AND s.deleted_at IS NULL) THEN
          PERFORM public.creer_profil_eleve_titulaire();
        END IF;
        -- Les reponses du titulaire, sans ecraser une valeur deja posee
        -- (meme regle que private.niv1_reponses_titulaire_vers_profil).
        UPDATE public.student_profiles s
           SET niveau_declare = coalesce(s.niveau_declare, v_a.niveau_declare),
               objectif = coalesce(s.objectif, v_a.objectif),
               langue_cours = coalesce(s.langue_cours, v_a.langue_code)
         WHERE s.profile_id = v_t.id AND s.deleted_at IS NULL;
        UPDATE public.student_profiles s
           SET onboarding_fait_le = pg_catalog.now()
         WHERE s.profile_id = v_t.id AND s.deleted_at IS NULL
           AND s.onboarding_fait_le IS NULL AND s.cohorte IS NOT NULL
           AND s.langue_cours IS NOT NULL AND s.niveau_declare IS NOT NULL
           AND s.objectif IS NOT NULL;
        UPDATE public.candidature_apprenants SET profil_eleve_id = v_t.id WHERE id = v_a.id;
      ELSE
        -- Une fiche deja creee a la main au meme prenom : liee, jamais doublee.
        SELECT (e ->> 'profil_probable')::uuid INTO v_probable
          FROM pg_catalog.jsonb_array_elements(public.mes_apprenants_demande()) e
         WHERE (e ->> 'id')::uuid = v_a.id;
        v_eleve := v_probable;
        IF v_eleve IS NULL THEN
          v_eleve := private.admission_compte_enfant(v_t.id, v_a.genre::text);
          PERFORM public.creer_profil_enfant(v_eleve, v_t.id, v_a.prenom, coalesce(v_a.nom, v_t.last_name),
                                             v_a.age::integer, NULL::text, NULL::text);
        END IF;
        PERFORM public.lier_apprenant_profil(v_a.id, v_eleve);
      END IF;
      v_lies := v_lies + 1;
    EXCEPTION WHEN OTHERS THEN
      v_echecs := v_echecs || pg_catalog.jsonb_build_object(
        'apprenant_id', v_a.id, 'sqlstate', SQLSTATE, 'message', SQLERRM);
    END;
  END LOOP;

  -- Les claims de l'appelant sont rendus.
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(v_sub, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', coalesce(v_claims, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claim', coalesce(v_claim, ''), true);

  PERFORM public.log_sensitive_access('admission_fiches_auto', 'candidatures', v_c.id::text,
    pg_catalog.jsonb_build_object('reference', v_c.reference, 'lies', v_lies));
  IF pg_catalog.jsonb_array_length(v_echecs) > 0 THEN
    PERFORM public.log_sensitive_access('admission_fiche_auto_echec', 'candidatures', v_c.id::text,
      pg_catalog.jsonb_build_object('reference', v_c.reference, 'echecs', v_echecs));
  END IF;
  RETURN v_lies;
EXCEPTION WHEN OTHERS THEN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(v_sub, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', coalesce(v_claims, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claim', coalesce(v_claim, ''), true);
  RAISE;
END;
$function$;

-- Le lien et la confirmation du nom d'un enfant, pour les lectures.
CREATE FUNCTION private.ge_lien_json(p_eleve uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_build_object(
           'lien', a.lien_titulaire, 'precision', a.lien_titulaire_precision, 'nomConfirme', a.nom IS NOT NULL)
    FROM public.candidature_apprenants a
   WHERE a.profil_eleve_id = p_eleve AND NOT a.est_titulaire
   ORDER BY a.cree_le DESC
   LIMIT 1;
$function$;

-- lire_famille : le lien de chaque enfant. dossier_eleve : le lien de l'eleve.
CREATE OR REPLACE FUNCTION public.lire_famille(p_foyer uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_acteur uuid := private.exiger_capacite('eleves.voir');
  v_contact boolean := coalesce(private.a_capacite('eleves.voir_contact'), false);
  v_masque boolean := public.agent_identite_masquee();
  v_jour date := private.ge_jour();
  v_h public.households%ROWTYPE;
  v_tit uuid;
  t public.profiles%ROWTYPE;
  v_second public.profiles%ROWTYPE;
  v_demande public.candidatures%ROWTYPE;
  v_inv public.invitations_foyer%ROWTYPE;
  v_courriel text;
  v_whatsapp text;
  v_tit_json jsonb;
  v_second_json jsonb := NULL;
  v_enfants jsonb;
  v_autres jsonb;
  v_demande_json jsonb := NULL;
  v_echanges jsonb;
  v_journal jsonb;
  v_resp jsonb := NULL;
  v_tit_eleve jsonb := NULL;
BEGIN
  IF p_foyer IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT * INTO v_h FROM public.households x WHERE x.id = p_foyer AND x.deleted_at IS NULL;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  v_tit := private.ge_titulaire_du_foyer(p_foyer);
  IF v_tit IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT * INTO t FROM public.profiles x WHERE x.id = v_tit;

  SELECT * INTO v_demande FROM public.candidatures c
   WHERE c.type_code IN ('famille', 'eleve_adulte') AND c.profile_id = v_tit
   ORDER BY c.recue_le DESC, c.id DESC LIMIT 1;
  IF v_demande.id IS NOT NULL THEN
    v_demande_json := pg_catalog.jsonb_build_object('id', v_demande.id, 'reference', v_demande.reference,
      'etape', v_demande.etape, 'issue', v_demande.issue, 'version', v_demande.version);
  END IF;

  -- Les coordonnees : seulement avec la capacite, jamais sous masquage ; la lecture est tracee.
  IF v_contact AND NOT v_masque THEN
    v_courriel := public.courriel_adresse_profil(v_tit);
    IF v_demande.id IS NOT NULL THEN
      SELECT k.telephone INTO v_whatsapp FROM public.candidature_contacts k WHERE k.candidature_id = v_demande.id;
    END IF;
    IF v_courriel IS NOT NULL OR v_whatsapp IS NOT NULL THEN
      PERFORM public.log_sensitive_access('famille_contact_lu', 'households', p_foyer::text,
        pg_catalog.jsonb_build_object('champs', pg_catalog.jsonb_build_array('courriel', 'whatsapp')));
    END IF;
  END IF;

  -- Le titulaire (et son profil d'eleve s'il apprend : dans son noeud, jamais recopie parmi les enfants).
  IF EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = v_tit AND sp.deleted_at IS NULL) THEN
    v_tit_eleve := pg_catalog.jsonb_build_object(
      'id', v_tit,
      'phase', CASE WHEN private.ge_est_officiel(v_tit) THEN private.ge_phase(v_tit, v_jour) END,
      'signaux', pg_catalog.to_jsonb(private.ge_signaux(v_tit)),
      'classe', (SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle)
                   FROM public.groupe_membres m
                   JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
                  WHERE m.student_id = v_tit AND m.left_at IS NULL LIMIT 1));
  END IF;
  v_tit_json := pg_catalog.jsonb_build_object(
    'id', t.id, 'matricule', t.immutable_id,
    'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
    'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END,
    'genre', t.gender::text,
    'courriel', v_courriel, 'whatsapp', v_whatsapp,
    'compte', t.account_status::text,
    'apprend', v_tit_eleve IS NOT NULL,
    'eleve', v_tit_eleve);

  -- Le second adulte (ou l'invitation en cours, sans courriel).
  SELECT * INTO v_second FROM public.profiles s
   WHERE s.household_id = p_foyer AND s.role = 'guardian' AND s.deleted_at IS NULL AND s.id <> v_tit
   ORDER BY s.created_at, s.id LIMIT 1;
  SELECT * INTO v_inv FROM public.invitations_foyer i
   WHERE i.foyer_id = p_foyer AND i.statut = 'en_attente' AND i.expire_le > pg_catalog.now()
   ORDER BY i.created_at DESC LIMIT 1;
  IF v_second.id IS NOT NULL OR v_inv.id IS NOT NULL THEN
    v_second_json := pg_catalog.jsonb_build_object(
      'id', v_second.id,
      'prenom', CASE WHEN v_masque THEN NULL ELSE v_second.first_name END,
      'nom', CASE WHEN v_masque THEN NULL ELSE v_second.last_name END,
      'compte', v_second.account_status::text,
      'invitation', CASE WHEN v_second.id IS NULL AND v_inv.id IS NOT NULL
                         THEN pg_catalog.jsonb_build_object('statut', v_inv.statut, 'expireLe', v_inv.expire_le)
                         ELSE NULL END);
  END IF;

  -- Les enfants (eleves mineurs) et les autres adultes qui apprennent.
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', m.id, 'matricule', m.immutable_id,
           'prenom', CASE WHEN v_masque THEN NULL ELSE m.first_name END,
           'nom', CASE WHEN v_masque THEN NULL ELSE m.last_name END,
           'genre', m.gender::text, 'anneeNaissance', sp.annee_naissance,
           'photo', m.photo_storage_key IS NOT NULL,
           'officiel', private.ge_est_officiel(m.id),
           'phase', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_phase(m.id, v_jour) END,
           'signaux', pg_catalog.to_jsonb(private.ge_signaux(m.id)),
           'classe', (SELECT pg_catalog.jsonb_build_object('id', g.id, 'libelle', g.libelle)
                        FROM public.groupe_membres gm
                        JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
                       WHERE gm.student_id = m.id AND gm.left_at IS NULL LIMIT 1),
           'depart', private.ge_depart_json(m.id),
           'lien', private.ge_lien_json(m.id)) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_enfants
    FROM public.profiles m
    JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
   WHERE m.household_id = p_foyer AND m.deleted_at IS NULL AND m.id <> v_tit
     AND sp.student_type = 'minor'
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = m.id);

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', m.id, 'matricule', m.immutable_id,
           'prenom', CASE WHEN v_masque THEN NULL ELSE m.first_name END,
           'nom', CASE WHEN v_masque THEN NULL ELSE m.last_name END,
           'genre', m.gender::text,
           'phase', CASE WHEN private.ge_est_officiel(m.id) THEN private.ge_phase(m.id, v_jour) END,
           'signaux', pg_catalog.to_jsonb(private.ge_signaux(m.id))) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_autres
    FROM public.profiles m
    JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
   WHERE m.household_id = p_foyer AND m.deleted_at IS NULL AND m.id <> v_tit
     AND m.id IS DISTINCT FROM v_second.id AND sp.student_type = 'autonomous'
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = m.id);

  SELECT pg_catalog.jsonb_build_object('id', r.responsable_id,
           'nom', CASE WHEN v_masque THEN NULL ELSE private.ge_par(r.responsable_id) END)
    INTO v_resp
    FROM private.foyer_responsables r WHERE r.foyer_id = p_foyer AND r.clos_le IS NULL;

  -- Les echanges enseignant-famille (C1) : le nombre et la date, JAMAIS le texte.
  SELECT pg_catalog.jsonb_build_object('nombre', pg_catalog.count(m.id)::integer,
                                       'dernierLe', pg_catalog.max(m.envoye_le))
    INTO v_echanges
    FROM public.com_fils f
    JOIN public.com_messages m ON m.fil_id = f.id
   WHERE f.type_objet = 'classe'
     AND ((((f.partie_a_nature = 'foyer' AND f.partie_a_id = p_foyer)
            OR (f.partie_a_nature = 'profil' AND f.partie_a_id IN
                (SELECT x.id FROM public.profiles x WHERE x.household_id = p_foyer)))
           AND f.partie_b_nature = 'profil'
           AND f.partie_b_id NOT IN (SELECT x.id FROM public.profiles x WHERE x.household_id = p_foyer))
          OR (f.partie_b_nature = 'profil'
              AND f.partie_b_id IN (SELECT x.id FROM public.profiles x WHERE x.household_id = p_foyer)
              AND f.partie_a_nature = 'profil'
              AND f.partie_a_id NOT IN (SELECT x.id FROM public.profiles x WHERE x.household_id = p_foyer)));

  SELECT coalesce(pg_catalog.jsonb_agg(private.ge_journal_json(j.id, v_masque) ORDER BY j.cree_le DESC, j.id DESC),
                  '[]'::jsonb)
    INTO v_journal
    FROM (SELECT x.id, x.cree_le FROM private.ge_journal x WHERE x.foyer_id = p_foyer
           ORDER BY x.cree_le DESC, x.id DESC LIMIT 20) j;

  RETURN pg_catalog.jsonb_build_object(
    'id', p_foyer,
    'nom', CASE WHEN v_masque THEN NULL
                ELSE pg_catalog.btrim(coalesce(t.first_name, '') || ' ' || coalesce(t.last_name, '')) END,
    'etat', private.ge_etat_famille(p_foyer, v_jour),
    'langue', t.langue_communication,
    'fuseau', v_h.timezone,
    'couleur', private.ge_couleur(p_foyer),
    'responsable', v_resp,
    'titulaire', v_tit_json,
    'secondAdulte', v_second_json,
    'enfants', v_enfants,
    'autresAdultes', v_autres,
    'demande', v_demande_json,
    'argent', NULL,
    'echangesEnseignant', v_echanges,
    'journal', v_journal);
END;
$function$;

CREATE OR REPLACE FUNCTION public.dossier_eleve(p_eleve uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_fiche jsonb;
  v_masque boolean := public.agent_identite_masquee();
  v_jour date := private.ge_jour();
  v_foyer uuid;
  v_officiel boolean;
  v_annee smallint;
  v_journal jsonb;
BEGIN
  v_fiche := public.fiche_eleve_direction(p_eleve);
  IF v_fiche IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT p.household_id, sp.annee_naissance INTO v_foyer, v_annee
    FROM public.profiles p JOIN public.student_profiles sp ON sp.profile_id = p.id
   WHERE p.id = p_eleve;
  v_officiel := private.ge_est_officiel(p_eleve);
  SELECT coalesce(pg_catalog.jsonb_agg(private.ge_journal_json(j.id, v_masque) ORDER BY j.cree_le DESC, j.id DESC),
                  '[]'::jsonb)
    INTO v_journal
    FROM (SELECT x.id, x.cree_le FROM private.ge_journal x
           WHERE x.cible_type = 'eleve' AND x.cible_id = p_eleve
           ORDER BY x.cree_le DESC, x.id DESC LIMIT 20) j;
  RETURN v_fiche || pg_catalog.jsonb_build_object(
    'phase', CASE WHEN v_officiel THEN private.ge_phase(p_eleve, v_jour) END,
    'sousPhase', NULL,
    'signaux', pg_catalog.to_jsonb(private.ge_signaux(p_eleve)),
    'famille', CASE WHEN v_foyer IS NULL THEN NULL ELSE
                 private.ge_marque_famille(v_foyer, v_masque)
                 || pg_catalog.jsonb_build_object('etat', private.ge_etat_famille(v_foyer, v_jour)) END,
    'depart', private.ge_depart_json(p_eleve),
    'anneeNaissance', v_annee,
    'lien', private.ge_lien_json(p_eleve),
    'journal', v_journal);
END;
$function$;

-- Une correction du nom d'un eleve vaut confirmation : la ligne de la demande garde le nom donne.
CREATE FUNCTION private.apprenant_nom_confirme_trg()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.role = 'student' AND NEW.last_name IS DISTINCT FROM OLD.last_name THEN
    UPDATE public.candidature_apprenants a
       SET nom = pg_catalog.btrim(NEW.last_name)
     WHERE a.profil_eleve_id = NEW.id AND NOT a.est_titulaire AND a.nom IS NULL
       AND pg_catalog.btrim(NEW.last_name) <> '';
  END IF;
  RETURN NEW;
END;
$function$;

CREATE TRIGGER profiles_nom_confirme
  AFTER UPDATE OF last_name ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION private.apprenant_nom_confirme_trg();

-- ---------------------------------------------------------------------------
-- 4 ter. Le geste : confirmer ou corriger le nom
-- ---------------------------------------------------------------------------
-- corriger_nom(profil, prenom, nom, motif, cle), capacite comptes.corriger (celle de GE-COMPTES).
--   * si le prenom ou le nom change : c'est corriger_identite (K3) qui agit, sans copie de sa logique (verifications,
--     ligne de la demande, avant / apres, notification, journal) ; la correction vaut confirmation ;
--   * si rien ne change : la direction CONFIRME le nom (nom_suppose levee) ; la ligne de la demande garde le nom.
-- Motif obligatoire (3 a 500 signes), cle d'idempotence, journal du socle avec l'ancien et le nouveau nom.
CREATE FUNCTION public.corriger_nom(p_profil uuid, p_prenom text, p_nom text, p_motif text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_o jsonb;
  v_motif text := pg_catalog.btrim(coalesce(p_motif, ''));
  v_prenom text := nullif(pg_catalog.btrim(coalesce(p_prenom, '')), '');
  v_nom text := nullif(pg_catalog.btrim(coalesce(p_nom, '')), '');
  v_p public.profiles;
  v_r jsonb;
  v_foyer uuid;
  v_n integer;
BEGIN
  v_o := private.ge_ouvrir('corriger_nom', p_cle,
    pg_catalog.jsonb_build_object('profil', p_profil, 'prenom', v_prenom, 'nom', v_nom), p_motif);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
  IF v_prenom IS NULL OR v_nom IS NULL THEN
    RETURN private.ge_refuser('corriger_nom', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', CASE WHEN v_prenom IS NULL THEN 'prenom' ELSE 'nom' END), 'eleve', p_profil);
  END IF;
  PERFORM private.ge_verrouiller('eleve', p_profil);
  SELECT p.* INTO v_p FROM public.profiles p WHERE p.id = p_profil FOR UPDATE;
  IF NOT FOUND OR v_p.deleted_at IS NOT NULL THEN
    RETURN private.ge_refuser('corriger_nom', v_o, 'introuvable', pg_catalog.jsonb_build_object('cible', 'profil'), 'eleve', p_profil);
  END IF;
  IF v_p.role NOT IN ('student', 'guardian') OR v_p.account_status = 'disabled' THEN
    RETURN private.ge_refuser('corriger_nom', v_o, 'etat_incompatible', pg_catalog.jsonb_build_object('etat', 'role'), 'eleve', p_profil);
  END IF;
  v_foyer := private.ge_foyer_de(p_profil);

  IF v_prenom IS DISTINCT FROM v_p.first_name OR v_nom IS DISTINCT FROM v_p.last_name THEN
    -- Une correction : corriger_identite, sous sa propre cle (la cle de ce geste enregistre la reponse finale).
    v_r := public.corriger_identite(p_profil, v_prenom, v_nom, NULL::text, NULL::integer, v_motif, pg_catalog.gen_random_uuid());
    IF NOT coalesce((v_r ->> 'ok')::boolean, false) THEN
      RETURN v_r;
    END IF;
    RETURN private.ge_conclure('corriger_nom', p_cle, v_o, 'fait', '{}'::jsonb,
      pg_catalog.jsonb_build_object('profil', p_profil, 'confirme', false), 'eleve', p_profil, v_foyer, v_motif,
      pg_catalog.jsonb_build_object('avant', pg_catalog.jsonb_build_object('prenom', v_p.first_name, 'nom', v_p.last_name),
                                    'apres', pg_catalog.jsonb_build_object('prenom', v_prenom, 'nom', v_nom)));
  END IF;

  -- Rien ne change : la direction confirme le nom de la demande.
  UPDATE public.candidature_apprenants a
     SET nom = pg_catalog.btrim(v_p.last_name)
   WHERE a.profil_eleve_id = p_profil AND NOT a.est_titulaire AND a.nom IS NULL;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n = 0 THEN
    RETURN private.ge_refuser('corriger_nom', v_o, 'rien_a_changer', '{}'::jsonb, 'eleve', p_profil);
  END IF;
  RETURN private.ge_conclure('corriger_nom', p_cle, v_o, 'fait', '{}'::jsonb,
    pg_catalog.jsonb_build_object('profil', p_profil, 'confirme', true), 'eleve', p_profil, v_foyer, v_motif,
    pg_catalog.jsonb_build_object('avant', pg_catalog.jsonb_build_object('prenom', v_p.first_name, 'nom', v_p.last_name),
                                  'apres', pg_catalog.jsonb_build_object('prenom', v_prenom, 'nom', v_nom)));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Droits, commentaires, catalogue
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_priv text[] := ARRAY[
    'private.nom_mots(text)', 'private.nom_a_verifier(text,text,boolean)', 'private.profil_enfant_nom_double_trg()',
    'private.apprenants_nom_lien(uuid,jsonb)', 'private.ge_lien_json(uuid)', 'private.apprenant_nom_confirme_trg()'];
  s text;
BEGIN
  FOREACH s IN ARRAY v_priv LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', s);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role, agent_ro', s);
  END LOOP;
  ALTER FUNCTION public.noms_a_verifier(text, integer) OWNER TO postgres;
  REVOKE ALL ON FUNCTION public.noms_a_verifier(text, integer) FROM PUBLIC, anon, service_role, agent_ro;
  GRANT EXECUTE ON FUNCTION public.noms_a_verifier(text, integer) TO authenticated;
  ALTER FUNCTION public.corriger_nom(uuid, text, text, text, uuid) OWNER TO postgres;
  REVOKE ALL ON FUNCTION public.corriger_nom(uuid, text, text, text, uuid) FROM PUBLIC, anon, service_role, agent_ro;
  GRANT EXECUTE ON FUNCTION public.corriger_nom(uuid, text, text, text, uuid) TO authenticated;
END
$droits$;

-- Les deux fonctions de l'inscription reecrites ci-dessus gardent leur place sur la liste F86 : l'empreinte de
-- leur definition est recalculee dans leur commentaire (meme forme que 20261201018500).
DO $f86$
DECLARE
  v_sig text;
  v_oid pg_catalog.regprocedure;
  v_ancien text;
BEGIN
  FOREACH v_sig IN ARRAY ARRAY[
    'public.inscrire_titulaire(text,text,text,public.gender,text,boolean,jsonb,text,text,text)',
    'public.mes_apprenants_demande()']
  LOOP
    v_oid := v_sig::pg_catalog.regprocedure;
    v_ancien := pg_catalog.obj_description(v_oid, 'pg_proc');
    IF v_ancien IS NULL OR pg_catalog.strpos(v_ancien, 'md5_functiondef=') = 0 THEN
      RAISE EXCEPTION 'GE-NOMS-DOUBLES : % n''a pas de commentaire F86 a rafraichir', v_sig;
    END IF;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_oid,
      pg_catalog.regexp_replace(v_ancien, 'md5_functiondef=[0-9a-f]+',
        'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(v_oid))));
  END LOOP;
END
$f86$;

COMMENT ON FUNCTION public.noms_a_verifier(text, integer) IS
  'V1-NOMS-DOUBLES: guard_type=CAPACITE:eleves.voir; owner=postgres; search_path=""; STABLE; date=2026-11-29. Les personnes actives dont le nom a un motif (mot repete, nom dans le prenom), a curseur ; une detection, jamais une correction.';
COMMENT ON FUNCTION public.corriger_nom(uuid, text, text, text, uuid) IS
  'V1-NOMS-DOUBLES: guard_type=CAPACITE:comptes.corriger (private.ge_ouvrir) ; owner=postgres; search_path=""; VOLATILE; date=2026-11-29. Confirme le nom d''un eleve ou le corrige par corriger_identite ; motif obligatoire, cle d''idempotence.';
COMMENT ON FUNCTION private.nom_a_verifier(text, text, boolean) IS
  'V1-NOMS-DOUBLES (29/11/2026) : les motifs d''un couple prenom / nom ; pure, sans casse ni accents ; signale, ne corrige jamais.';

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot)
VALUES
  ('noms_a_verifier', 'eleves.voir', 'eleves',
   'Lister les personnes dont le nom a un mot repete ou le nom de famille dans le prenom, avec curseur',
   '[{"nom":"p_curseur","type":"text","requis":false,"sens":"curseur de la page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 100, 50 par defaut"}]'::jsonb,
   true, 'agir', 'V1-NOMS-DOUBLES'),
  ('corriger_nom', 'comptes.corriger', 'comptes',
   'Confirmer ou corriger le nom d''un eleve ou d''un tuteur signale par noms_a_verifier',
   '[{"nom":"p_profil","type":"uuid","requis":true,"sens":"le compte"},{"nom":"p_prenom","type":"text","requis":true,"sens":"le prenom a garder (le meme pour confirmer)"},{"nom":"p_nom","type":"text","requis":true,"sens":"le nom a garder (le meme pour confirmer)"},{"nom":"p_motif","type":"text","requis":true,"sens":"pourquoi, de 3 a 500 signes"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'V1-NOMS-DOUBLES')
ON CONFLICT (nom) DO NOTHING;
