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
--   (aucune correction automatique, regle N2 : le prenom reste tel que la famille l'a confirme ; le cas est
--     signale par nom_dans_prenom et se regle par la question a la saisie ou par corriger_nom) ;
--   * une ligne au catalogue des gestes.
--
-- Ajout du 29/11/2026 (directeur : « assumer automatiquement que les enfants sont les fils du tuteur est une
-- erreur ») : le nom de famille et le lien de chaque enfant sont DEMANDES a la famille, jamais supposes.
--   * candidature_apprenants.nom, lien_titulaire, lien_titulaire_precision : colonnes nullables, sans valeur par
--     defaut (le lien titulaire-enfant n'existait nulle part) ; CHECK sur les valeurs fermees et sur « autre » ;
--   * inscrire_titulaire (+ private.apprenants_nom_lien), mes_apprenants_demande (rend nom, lien, precision ;
--     nom_famille = nom de l'enfant, sinon celui du titulaire), admission_fiches_auto (le nom de l'enfant quand il
--     est donne), lire_famille et dossier_eleve (le lien est rendu) : retouchees PAR ANCRE sur la definition
--     INSTALLEE (une ancre trouvee exactement une fois, verifiee par un preflight avant toute ecriture, sinon rien
--     n'est installe) ; l'empreinte F86 de inscrire_titulaire et mes_apprenants_demande est recalculee ;
--   * ajouter_enfant_famille : le nom de l'enfant est obligatoire (nom_enfant_requis), jamais celui du titulaire ;
--   * motif nom_suppose : un eleve lie a une ligne de demande sans nom (demande ancienne), signale seulement ;
--   * corriger_nom : confirme (rien ne change) ou corrige par corriger_identite, sans copie de sa logique.
-- Pour une demande ancienne, le profil est cree comme avant (aucune autre information) et signale nom_suppose.
--
-- Une detection n'est JAMAIS une correction : « Mohamed Mohamed » ou « Salah Salah » existent. La liste signale,
-- la personne ou la direction decide. La correction est celle de `corriger_identite` (K3, GE-COMPTES) : motif
-- obligatoire, journal avec l'ancien et le nouveau nom, notification ; `corriger_nom` s'y appuie.
-- Les enseignants ne sont pas listes tant qu'aucun geste ne les couvre : aucune ligne sans action.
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

-- Aides de la migration (modele 20261210140100_ge_placement_pl0.sql).
CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'GE-NOMS-DOUBLES : ancre % trouvee % fois (% attendue) : la fonction installee differe de main', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

CREATE OR REPLACE FUNCTION pg_temp.empreinte(p_f regprocedure, p_garde text)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    IF p_garde IS NOT NULL THEN
      v_com := pg_catalog.regexp_replace(v_com, 'guard_type=[A-Za-z0-9_:.]+', 'guard_type=' || p_garde);
    END IF;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- Preflight des ancres : chaque fonction retouchee plus bas porte ses ancres EXACTEMENT UNE FOIS, sinon rien n'est
-- installe (la production ne doit rien perdre de ce qui differe de main).
DO $ancres$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef(
    'public.inscrire_titulaire(text,text,text,public.gender,text,boolean,jsonb,text,text,text)'::pg_catalog.regprocedure);
  PERFORM pg_temp.remplacer(v_def, $a$  IF v_numero IS NOT NULL THEN
$a$, 'x', 1, 'inscrire_titulaire');
  v_def := pg_catalog.pg_get_functiondef('public.mes_apprenants_demande()'::pg_catalog.regprocedure);
  PERFORM pg_temp.remplacer(v_def,
    $a$           'nom_famille', (SELECT p.last_name FROM public.profiles p WHERE p.id = c.profile_id),$a$, 'x', 1,
    'mes_apprenants_demande');
  v_def := pg_catalog.pg_get_functiondef('private.admission_fiches_auto(uuid)'::pg_catalog.regprocedure);
  PERFORM pg_temp.remplacer(v_def, $a$v_a.prenom, v_t.last_name,$a$, 'x', 1, 'admission_fiches_auto');
  v_def := pg_catalog.pg_get_functiondef('public.lire_famille(uuid)'::pg_catalog.regprocedure);
  PERFORM pg_temp.remplacer(v_def, $a$'depart', private.ge_depart_json(m.id)) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_enfants$a$, 'x', 1, 'lire_famille');
  v_def := pg_catalog.pg_get_functiondef('public.dossier_eleve(uuid)'::pg_catalog.regprocedure);
  PERFORM pg_temp.remplacer(v_def, $a$    'anneeNaissance', v_annee,$a$, 'x', 1, 'dossier_eleve');
  v_def := pg_catalog.pg_get_functiondef(
    'public.ajouter_enfant_famille(uuid,text,text,text,integer,text,text,uuid)'::pg_catalog.regprocedure);
  PERFORM pg_temp.remplacer(v_def, $a$  v_v := private.ge_comptes_verif_ajout($a$, 'x', 1, 'ajouter_enfant_famille (nom requis)');
  PERFORM pg_temp.remplacer(v_def, $a$coalesce(v_nom, v_t.last_name)$a$, 'x', 1, 'ajouter_enfant_famille (nom du titulaire)');
END
$ancres$;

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
-- Les personnes actives que la direction peut corriger (eleves et tuteurs : corriger_identite ne couvre pas les
-- enseignants, aucune ligne sans action) dont le nom a au moins un motif. Reponse de lecture du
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
       AND p.role IN ('student', 'guardian')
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
               'lien', private.ge_lien_json(x.id))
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
-- 4. Le nom et le lien de chaque enfant, demandes a la famille (directeur, 29/11/2026)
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

-- Retouches par ANCRE (modele 20261210140100) : la definition INSTALLEE de chaque fonction est lue, une ligne est
-- ajoutee ou remplacee, rien d'autre n'est recopie. Une ancre qui ne se trouve pas exactement une fois (la production a
-- diverge de main) arrete la migration : le preflight le verifie AVANT toute ecriture, avec les memes ancres.
DO $retouches$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef(
    'public.inscrire_titulaire(text,text,text,public.gender,text,boolean,jsonb,text,text,text)'::pg_catalog.regprocedure);
  EXECUTE pg_temp.remplacer(v_def, $a$  IF v_numero IS NOT NULL THEN
$a$, $b$  -- V1-NOMS-DOUBLES : le nom et le lien de chaque enfant, tels que la famille les a donnes.
  PERFORM private.apprenants_nom_lien(v_profile.id, p_apprenants);
  IF v_numero IS NOT NULL THEN
$b$, 1, 'inscrire_titulaire');

  v_def := pg_catalog.pg_get_functiondef('public.mes_apprenants_demande()'::pg_catalog.regprocedure);
  EXECUTE pg_temp.remplacer(v_def,
    $a$           'nom_famille', (SELECT p.last_name FROM public.profiles p WHERE p.id = c.profile_id),$a$,
    $b$           'nom', a.nom,
           'lien_titulaire', a.lien_titulaire,
           'lien_precision', a.lien_titulaire_precision,
           'nom_famille', coalesce(a.nom, (SELECT p.last_name FROM public.profiles p WHERE p.id = c.profile_id)),$b$,
    1, 'mes_apprenants_demande');

  v_def := pg_catalog.pg_get_functiondef('private.admission_fiches_auto(uuid)'::pg_catalog.regprocedure);
  EXECUTE pg_temp.remplacer(v_def, $a$v_a.prenom, v_t.last_name,$a$,
    $b$v_a.prenom, coalesce(v_a.nom, v_t.last_name),$b$, 1, 'admission_fiches_auto');

  v_def := pg_catalog.pg_get_functiondef('public.lire_famille(uuid)'::pg_catalog.regprocedure);
  EXECUTE pg_temp.remplacer(v_def, $a$'depart', private.ge_depart_json(m.id)) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_enfants$a$, $b$'depart', private.ge_depart_json(m.id),
           'lien', private.ge_lien_json(m.id)) ORDER BY m.created_at, m.id), '[]'::jsonb)
    INTO v_enfants$b$, 1, 'lire_famille');

  v_def := pg_catalog.pg_get_functiondef('public.dossier_eleve(uuid)'::pg_catalog.regprocedure);
  EXECUTE pg_temp.remplacer(v_def, $a$    'anneeNaissance', v_annee,$a$,
    $b$    'anneeNaissance', v_annee,
    'lien', private.ge_lien_json(p_eleve),$b$, 1, 'dossier_eleve');

  -- N1 (pilote, 29/11/2026) : le nom de famille d'un enfant ajoute par la direction n'est jamais suppose.
  v_def := pg_catalog.pg_get_functiondef(
    'public.ajouter_enfant_famille(uuid,text,text,text,integer,text,text,uuid)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def, $a$  v_v := private.ge_comptes_verif_ajout($a$, $b$  -- N1 : un nom vide (ou seulement des espaces) est refuse avant toute autre verification.
  IF v_nom IS NULL THEN
    RETURN private.ge_refuser('ajouter_enfant_famille', v_o, 'nom_enfant_requis', '{}'::jsonb, 'foyer', p_foyer);
  END IF;
  v_v := private.ge_comptes_verif_ajout($b$, 1, 'ajouter_enfant_famille (nom requis)');
  EXECUTE pg_temp.remplacer(v_def, $a$coalesce(v_nom, v_t.last_name)$a$, $b$v_nom$b$, 1,
    'ajouter_enfant_famille (nom du titulaire)');

  PERFORM pg_temp.empreinte('public.inscrire_titulaire(text,text,text,public.gender,text,boolean,jsonb,text,text,text)'::pg_catalog.regprocedure, NULL);
  PERFORM pg_temp.empreinte('public.mes_apprenants_demande()'::pg_catalog.regprocedure, NULL);
END
$retouches$;

-- Le catalogue des gestes dit que le nom de l'enfant est obligatoire (metadonnee du catalogue, aucune donnee de personne).
UPDATE private.gestes_catalogue g
   SET parametres = (SELECT pg_catalog.jsonb_agg(
                       CASE WHEN e ->> 'nom' = 'p_nom'
                            THEN pg_catalog.jsonb_build_object('nom', 'p_nom', 'type', 'text', 'requis', true,
                                   'sens', 'nom de famille de l''enfant, demande a la famille (jamais suppose)')
                            ELSE e END ORDER BY o)
                       FROM pg_catalog.jsonb_array_elements(g.parametres) WITH ORDINALITY AS t(e, o))
 WHERE g.nom = 'ajouter_enfant_famille';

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
    'private.nom_mots(text)', 'private.nom_a_verifier(text,text,boolean)',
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
