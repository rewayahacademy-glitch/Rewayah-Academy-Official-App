-- CY-S1 (2/3, 01/12/2026) : la direction VOIT toutes les demandes ; la vitrine ne vend plus une place deja demandee.
-- Contrat : docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md, sections 1, 2 et 3.
--
-- Ce que pose ce fichier :
--   1. Aides privees (aucun droit client) :
--        * private.cy_etat : l'etat du cycle d'une demande (a_traiter, prise_en_charge, contre_proposee, placee, fermee) ;
--        * private.cy_taille : la taille d'une classe (reglages groupe.capacite_debutant, _enfant, _adulte : 4, 5, 6) ;
--        * private.cy_cle : la cle d'un creneau compatible = type | cote | langue | tranche (cohorte exacte) | signature des
--          minutes de la semaine (private.moteur_signature, celle du jeton des cartes de la vitrine) ;
--        * private.cy_vivantes : les demandes vivantes (etat envoyee) avec leurs minutes a plat, leur jeton de carte et leur
--          cle ; private.cy_demandes_par_jeton : leur nombre par jeton pour un public (la capacite de la vitrine) ;
--        * private.cy_enseignants : les enseignants disponibles MAINTENANT pour le creneau de chaque demande, par
--          private.of_nombres_cartes (candidats prets et recrutes, definition d'OF-S1/OF-S4a), un appel par public
--          (genre et tranche) et non par demande ;
--        * private.cy_creneau_paris : un creneau de la famille, lu a l'heure de Paris (semaine en cours).
--   2. public.demandes_creneaux_direction(p_etat, p_curseur, p_taille) : une ligne par demande, TOUTES sources (place de
--      la vitrine, creneau publie, classe existante) ET les demandes « aucun horaire ne convenait » d'avant la vitrine
--      (public.matching_requests, kind horaire_insatisfait), les plus anciennes d'abord, curseur par (cree_le, id), avec les
--      compteurs par etat. Capacite classes.voir. STABLE, lecture seule.
--   3. public.demandes_par_creneau_direction(p_curseur, p_taille) : les demandes vivantes regroupees par creneau
--      compatible, le seuil d'ouverture, les enseignants possibles, les places restantes, « pret a ouvrir ».
--   4. La capacite de la vitrine (section 3), PAR ANCRAGE (chaque ancre trouvee une seule fois, sinon arret) :
--        * private.vitrine_cellules : places = enseignants libres x taille de classe - demandes vivantes sur ce creneau (meme
--          type, langue, cote, tranche ; la demande de l'eleve qui regarde n'est pas comptee) ; une cellule a 0 place sort
--          de la vitrine ; chaque cellule porte places_restantes, demandes_vivantes et dernieres_places (moins d'une classe) ;
--        * private.vitrine_projeter : la carte publique porte dernieres_places (booleen, faux pour une classe ou un
--          creneau publie).
--      Ces ancres ne sont pas celles de la PR #790 (VT-ADMIN-S, 20261210206000 : sujet, officiel, voeu et nombres de
--      vitrine_cellules ; nombres de vitrine_projeter) : les deux fichiers s'installent dans n'importe quel ordre.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Tranche : une demande n'est regroupee qu'avec la meme cohorte exacte (6-9, 10-13, 14-17, adultes) et le meme cote
--     (genre) : jamais un regroupement faux, mais deux demandes 6-9 et 10-13 que MIX-S1 permettrait d'unir restent separees.
--   * Un enseignant propose pour une classe en formation (sans classe active) n'est pas encore retire du compte (section 3
--     du contrat) : seules les classes actives occupent un enseignant (private.of_nombres_cartes, inchangee).
--   * Deux familles qui choisissent la derniere place a la meme seconde peuvent passer toutes les deux (aucun verrou par
--     cellule) ; la direction voit alors des places restantes negatives sur la page des demandes.
-- FICHIER SANS EFFACEMENT (compte : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code
-- executable (les mots accentues sont ecrits en U&'...').

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.of_nombres_cartes(uuid,jsonb)',
    'private.of_cote(text,text)',
    'private.moteur_lundis()',
    'private.moteur_plat(date[],integer[],integer[],text[])',
    'private.moteur_signature(integer[])',
    'private.moteur_fuseau_valide(text)',
    'private.moteur_garde(text)',
    'private.cl_niveaux_debutants()',
    'private.ge_pl_classe_json(uuid)',
    'private.vitrine_cellules(uuid,text,jsonb)',
    'private.vitrine_projeter(jsonb,text,integer)',
    'app_private.duree_seance_minutes(uuid,text)',
    'public.agent_identite_masquee()'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'CY-S1 lectures : % est absente', v_attendu;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM public.app_config c WHERE c.key = 'demandes_creneaux.seuil_ouverture') THEN
    RAISE EXCEPTION 'CY-S1 lectures : installer d''abord 20261210207000';
  END IF;
  IF pg_catalog.to_regprocedure('public.demandes_creneaux_direction(text,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'CY-S1 lectures : deja installe';
  END IF;
END
$preflight$;

-- Retouche par ancre : une ancre trouvee exactement une fois, sinon la migration s'arrete.
CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
                 / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'CY-S1 : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

CREATE FUNCTION pg_temp.empreinte(p_f pg_catalog.regprocedure)
RETURNS void
LANGUAGE plpgsql
AS $f$
DECLARE
  v_com text := coalesce(pg_catalog.obj_description(p_f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(p_f)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', p_f, v_com);
  END IF;
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. Aides privees
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.cy_etat(p_etat text, p_prise timestamptz, p_cp jsonb, p_cp_reponse text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN p_etat IN ('classe_validee', 'enseignant_affecte') THEN 'placee'
    WHEN p_etat IN ('refusee', 'retiree') THEN 'fermee'
    WHEN p_cp IS NOT NULL AND p_cp_reponse IS NULL THEN 'contre_proposee'
    WHEN p_prise IS NOT NULL THEN 'prise_en_charge'
    ELSE 'a_traiter' END;
$function$;

CREATE FUNCTION private.cy_taille(p_type text, p_niveau text)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN p_niveau IS NOT NULL AND p_niveau = ANY (private.cl_niveaux_debutants())
      THEN public.app_config_int('groupe.capacite_debutant', 4)
    WHEN p_type = 'adulte' THEN public.app_config_int('groupe.capacite_adulte', 6)
    ELSE public.app_config_int('groupe.capacite_enfant', 5) END;
$function$;

CREATE FUNCTION private.cy_cle(p_type text, p_genre text, p_langue text, p_cohorte text, p_m integer[])
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT CASE WHEN p_type IS NULL OR p_genre IS NULL OR p_langue IS NULL OR p_cohorte IS NULL
                   OR coalesce(pg_catalog.cardinality(p_m), 0) = 0 THEN NULL
              ELSE p_type || '|' || coalesce(private.of_cote(p_genre, p_type), '?') || '|' || p_langue || '|' || p_cohorte
                   || '|' || private.moteur_signature(p_m) END;
$function$;

-- Les demandes vivantes (etat envoyee), filtrees d'abord par public (tous les filtres sont facultatifs).
CREATE FUNCTION private.cy_vivantes(p_type text, p_langue text, p_genre text, p_cohorte text)
RETURNS TABLE (id uuid, eleve_id uuid, cree_le timestamptz, type_public text, langue text, genre text, cohorte text,
               niveau text, fuseau text, jours integer[], heures integer[], source text, etat_cy text,
               m integer[], jeton text, cle text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
  WITH l AS MATERIALIZED (SELECT private.moteur_lundis() AS l),
  d AS (
    SELECT d.id, d.eleve_id, d.created_at, d.type_public, d.langue_code, p.gender::text AS genre, sp.cohorte,
           coalesce(d.niveau_declare, sp.niveau_declare) AS niveau, d.fuseau_iana,
           d.jours::integer[] AS jours, d.heures_locales::integer[] AS heures, d.source,
           private.cy_etat(d.etat, d.prise_en_charge_le, d.contre_proposition, d.contre_proposition_reponse) AS etat_cy
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id AND p.deleted_at IS NULL
      LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
     WHERE d.etat = 'envoyee'
       AND (p_type IS NULL OR d.type_public = p_type)
       AND (p_langue IS NULL OR d.langue_code = p_langue)
       AND (p_genre IS NULL OR p.gender::text = p_genre)
       AND (p_cohorte IS NULL OR sp.cohorte = p_cohorte)
  ),
  dm AS (
    SELECT d.*, CASE WHEN private.moteur_fuseau_valide(d.fuseau_iana) IS NOT NULL THEN
             private.moteur_plat(l.l, d.jours, d.heures,
                                 pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])) END AS m
      FROM d CROSS JOIN l
  )
  SELECT dm.id, dm.eleve_id, dm.created_at, dm.type_public, dm.langue_code, dm.genre, dm.cohorte, dm.niveau, dm.fuseau_iana,
         dm.jours, dm.heures, dm.source, dm.etat_cy, dm.m,
         CASE WHEN dm.m IS NOT NULL THEN
           pg_catalog.md5(dm.type_public || '|' || dm.langue_code || '|' || private.moteur_signature(dm.m)) END,
         private.cy_cle(dm.type_public, dm.genre, dm.langue_code, dm.cohorte, dm.m)
    FROM dm;
$function$;

-- Le nombre de demandes vivantes par jeton de carte, pour un public ; p_exclure : l'eleve qui regarde la vitrine.
CREATE FUNCTION private.cy_demandes_par_jeton(p_type text, p_langue text, p_genre text, p_cohorte text, p_exclure uuid)
RETURNS TABLE (jeton text, n integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
  SELECT v.jeton, pg_catalog.count(*)::integer
    FROM private.cy_vivantes(p_type, p_langue, p_genre, p_cohorte) v
   WHERE p_type IS NOT NULL AND p_langue IS NOT NULL AND p_genre IS NOT NULL AND p_cohorte IS NOT NULL
     AND v.jeton IS NOT NULL AND v.eleve_id IS DISTINCT FROM p_exclure
   GROUP BY v.jeton;
$function$;

-- Les enseignants disponibles maintenant pour le creneau de chaque demande : { "<demande>": nombre }.
-- Un appel a private.of_nombres_cartes par public (genre, tranche), avec un eleve de ce public pour le lire.
CREATE FUNCTION private.cy_enseignants(p_demandes uuid[])
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  r record;
  v_nb jsonb;
  v_res jsonb := '{}'::jsonb;
BEGIN
  IF p_demandes IS NULL OR pg_catalog.cardinality(p_demandes) = 0 THEN
    RETURN v_res;
  END IF;
  FOR r IN
    SELECT (pg_catalog.array_agg(d.eleve_id ORDER BY d.eleve_id))[1] AS rep,
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'jeton', d.id::text, 'langue', d.langue_code, 'groupe', NULL,
             'creneaux', (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                   'jour', d.jours[i], 'heure', d.heures_locales[i],
                                   'duree', app_private.duree_seance_minutes(NULL, d.type_public), 'fuseau', d.fuseau_iana))
                            FROM pg_catalog.generate_subscripts(d.jours, 1) i))) AS cartes
      FROM public.demandes_horaires_famille d
      JOIN public.profiles p ON p.id = d.eleve_id
      JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
     WHERE d.id = ANY (p_demandes) AND p.gender IS NOT NULL AND sp.cohorte IS NOT NULL
     GROUP BY p.gender, sp.cohorte
  LOOP
    v_nb := coalesce(private.of_nombres_cartes(r.rep, r.cartes), '{}'::jsonb);
    SELECT v_res || coalesce(pg_catalog.jsonb_object_agg(x.key, (x.value ->> 'nb_enseignants')::integer), '{}'::jsonb)
      INTO v_res
      FROM pg_catalog.jsonb_each(v_nb) x;
  END LOOP;
  RETURN v_res;
END;
$function$;

-- Un creneau de la famille (jours ISO, heures locales, fuseau), lu a l'heure de Paris, semaine en cours.
CREATE FUNCTION private.cy_creneau_paris(p_jours integer[], p_heures integer[], p_fuseau text)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN private.moteur_fuseau_valide(p_fuseau) IS NULL THEN NULL ELSE coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'jour', extract(isodow FROM z.t)::integer, 'heure', extract(hour FROM z.t)::integer,
             'minute', extract(minute FROM z.t)::integer)
           ORDER BY extract(isodow FROM z.t), extract(hour FROM z.t), extract(minute FROM z.t))
      FROM (SELECT ((((pg_catalog.date_trunc('week', pg_catalog.now() AT TIME ZONE p_fuseau))::date + (p_jours[i] - 1))
                      + pg_catalog.make_interval(hours => p_heures[i])) AT TIME ZONE p_fuseau) AT TIME ZONE 'Europe/Paris' AS t
              FROM pg_catalog.generate_subscripts(p_jours, 1) i) z), '[]'::jsonb) END;
$function$;

-- Une personne, en « Prenom N. » (jamais masquee : ce sont des membres de la direction).
CREATE FUNCTION private.cy_personne(p_profil uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE WHEN p_profil IS NULL THEN NULL ELSE (
    SELECT pg_catalog.jsonb_build_object('id', p.id,
             'nom', pg_catalog.btrim(coalesce(p.first_name, '') || ' '
                    || coalesce(pg_catalog.left(pg_catalog.btrim(p.last_name), 1) || '.', '')))
      FROM public.profiles p WHERE p.id = p_profil) END;
$function$;

CREATE FUNCTION private.cy_iso(p_t timestamptz)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
  SELECT pg_catalog.to_char(p_t AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"');
$function$;

-- Toutes les demandes, des deux sources, en colonnes legeres : la base de la file, des compteurs et du resume.
CREATE FUNCTION private.cy_base()
RETURNS TABLE (id uuid, origine text, cree_le timestamptz, etat_cy text, prise_le timestamptz)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT d.id, 'demande'::text, d.created_at,
         private.cy_etat(d.etat, d.prise_en_charge_le, d.contre_proposition, d.contre_proposition_reponse),
         d.prise_en_charge_le
    FROM public.demandes_horaires_famille d
  UNION ALL
  SELECT m.id, 'avant_vitrine'::text, m.created_at, CASE m.status WHEN 'pending' THEN 'a_traiter' ELSE 'fermee' END, NULL
    FROM public.matching_requests m
   WHERE m.kind = 'horaire_insatisfait';
$function$;

-- ---------------------------------------------------------------------------
-- 2. La file, une demande par ligne
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.demandes_creneaux_direction(
  p_etat text DEFAULT 'a_traiter', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_etat text := coalesce(nullif(pg_catalog.btrim(p_etat), ''), 'a_traiter');
  v_alerte integer := public.app_config_int('demandes_creneaux.alerte_heures', 48);
  v_c_le timestamptz;
  v_c_id uuid;
  v_page record;
  v_ids uuid[];
  v_origines text[];
  v_n integer;
  v_fin boolean;
  v_ens jsonb;
  v_cles jsonb;
  v_lignes jsonb;
  v_compteurs jsonb;
  v_suivant text;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF v_etat NOT IN ('a_traiter', 'prise_en_charge', 'contre_proposee', 'vivantes', 'placee', 'fermee', 'toutes')
     OR p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'DemandesParametresInvalides' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    IF p_curseur !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z\|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      RAISE EXCEPTION 'DemandesCurseurInvalide' USING ERRCODE = '22023';
    END IF;
    v_c_le := pg_catalog.split_part(p_curseur, '|', 1)::timestamptz;
    v_c_id := pg_catalog.split_part(p_curseur, '|', 2)::uuid;
  END IF;

  SELECT pg_catalog.jsonb_build_object(
           'a_traiter', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'a_traiter'),
           'prise_en_charge', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'prise_en_charge'),
           'contre_proposee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'contre_proposee'),
           'vivantes', pg_catalog.count(*) FILTER (WHERE b.etat_cy IN ('a_traiter', 'prise_en_charge', 'contre_proposee')),
           'placee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'placee'),
           'fermee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'fermee'),
           'toutes', pg_catalog.count(*),
           'avant_vitrine', pg_catalog.count(*) FILTER (WHERE b.origine = 'avant_vitrine' AND b.etat_cy = 'a_traiter'),
           'attente_depassee', pg_catalog.count(*) FILTER (WHERE b.etat_cy = 'a_traiter'
                                 AND b.cree_le < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte)))
    INTO v_compteurs
    FROM private.cy_base() b;

  SELECT pg_catalog.array_agg(q.id ORDER BY q.cree_le, q.id), pg_catalog.array_agg(q.origine ORDER BY q.cree_le, q.id),
         pg_catalog.count(*)::integer
    INTO v_ids, v_origines, v_n
    FROM (SELECT b.id, b.origine, b.cree_le
            FROM private.cy_base() b
           WHERE (v_etat = 'toutes' OR b.etat_cy = v_etat
                  OR (v_etat = 'vivantes' AND b.etat_cy IN ('a_traiter', 'prise_en_charge', 'contre_proposee')))
             AND (v_c_le IS NULL OR (b.cree_le, b.id) > (v_c_le, v_c_id))
           ORDER BY b.cree_le, b.id
           LIMIT p_taille + 1) q;
  v_n := coalesce(v_n, 0);
  v_fin := v_n <= p_taille;
  IF NOT v_fin THEN
    v_ids := v_ids[1:p_taille];
    v_origines := v_origines[1:p_taille];
  END IF;
  v_ids := coalesce(v_ids, ARRAY[]::uuid[]);

  -- Les enseignants disponibles (demandes vivantes de la page seulement) et les demandes vivantes par creneau compatible.
  v_ens := private.cy_enseignants(ARRAY(
             SELECT d.id FROM public.demandes_horaires_famille d WHERE d.id = ANY (v_ids) AND d.etat = 'envoyee'));
  SELECT coalesce(pg_catalog.jsonb_object_agg(x.cle, x.n), '{}'::jsonb) INTO v_cles
    FROM (SELECT v.cle, pg_catalog.count(*)::integer AS n FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v
           WHERE v.cle IS NOT NULL GROUP BY v.cle) x;

  SELECT coalesce(pg_catalog.jsonb_agg(l.x ORDER BY l.o), '[]'::jsonb) INTO v_lignes
    FROM (
      -- Les demandes de creneau (place de la vitrine, creneau publie, classe existante).
      SELECT u.o, pg_catalog.jsonb_build_object(
               'id', d.id,
               'origine', 'demande',
               'source', d.source,
               'source_mots', CASE d.source
                  WHEN 'personnalisee' THEN U&'Une place de la vitrine'
                  WHEN 'offre' THEN U&'Un cr\00E9neau publi\00E9'
                  WHEN 'classe' THEN U&'Une classe existante' END,
               'etat', k.etat_cy,
               'etat_base', d.etat,
               'cree_le', private.cy_iso(d.created_at),
               'attente_minutes', (extract(epoch FROM (pg_catalog.now() - d.created_at)) / 60)::bigint,
               'attente_depassee', k.etat_cy = 'a_traiter'
                                   AND d.created_at < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte),
               'eleve', pg_catalog.jsonb_build_object('id', d.eleve_id,
                  'prenom', CASE WHEN v_masque THEN NULL ELSE p.first_name END,
                  'nom', CASE WHEN v_masque THEN NULL ELSE p.last_name END,
                  'matricule', p.immutable_id, 'genre', p.gender::text,
                  'cohorte', sp.cohorte, 'niveau', coalesce(d.niveau_declare, sp.niveau_declare)),
               'famille', pg_catalog.jsonb_build_object('id', p.household_id,
                  'titulaire', CASE WHEN t.id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object('id', t.id,
                     'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
                     'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END) END),
               'public', pg_catalog.jsonb_build_object('type_public', d.type_public,
                  'cote', private.of_cote(p.gender::text, d.type_public), 'tranche', sp.cohorte),
               'langue', d.langue_code,
               'creneau_famille', pg_catalog.jsonb_build_object('fuseau', d.fuseau_iana,
                  'duree', app_private.duree_seance_minutes(NULL, d.type_public),
                  'creneaux', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                                 'jour', d.jours[i], 'heure', d.heures_locales[i]) ORDER BY d.jours[i], d.heures_locales[i]), '[]'::jsonb)
                                 FROM pg_catalog.generate_subscripts(d.jours, 1) i)),
               'creneau_paris', private.cy_creneau_paris(d.jours::integer[], d.heures_locales::integer[], d.fuseau_iana),
               'pris_en_charge', CASE WHEN d.prise_en_charge_le IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object(
                  'par', private.cy_personne(d.prise_en_charge_par), 'le', private.cy_iso(d.prise_en_charge_le)) END,
               'contre_proposition', CASE WHEN d.contre_proposition IS NULL THEN NULL ELSE d.contre_proposition
                  || pg_catalog.jsonb_build_object(
                       'propose_le', private.cy_iso(d.contre_proposee_le),
                       'echeance', private.cy_iso(d.contre_proposition_echeance),
                       'echeance_depassee', d.contre_proposition_reponse IS NULL AND d.contre_proposition_echeance < pg_catalog.now(),
                       'reponse', d.contre_proposition_reponse,
                       'repondue_le', private.cy_iso(d.contre_proposition_repondue_le)) END,
               'fermeture', CASE WHEN d.etat NOT IN ('refusee', 'retiree') THEN NULL ELSE pg_catalog.jsonb_build_object(
                  'qui', CASE WHEN d.etat = 'retiree' THEN 'famille' ELSE 'direction' END,
                  'motif', d.motif, 'raison', d.fermeture_raison,
                  'par', private.cy_personne(d.fermee_par),
                  'le', private.cy_iso(coalesce(d.fermee_le, d.updated_at))) END,
               'classe', CASE WHEN coalesce(d.groupe_id, d.groupe_souhaite_id) IS NULL THEN NULL
                              ELSE private.ge_pl_classe_json(coalesce(d.groupe_id, d.groupe_souhaite_id)) END,
               'enseignants_disponibles', CASE WHEN d.etat = 'envoyee' THEN coalesce((v_ens ->> d.id::text)::integer, 0) END,
               'taille_classe', private.cy_taille(d.type_public, coalesce(d.niveau_declare, sp.niveau_declare)),
               'demandes_meme_creneau', CASE WHEN d.etat = 'envoyee' THEN (v_cles ->> c.cle)::integer END,
               'places_restantes', CASE WHEN d.etat = 'envoyee' AND c.cle IS NOT NULL THEN
                  coalesce((v_ens ->> d.id::text)::integer, 0)
                    * private.cy_taille(d.type_public, coalesce(d.niveau_declare, sp.niveau_declare))
                  - coalesce((v_cles ->> c.cle)::integer, 0) END,
               'raison', NULL,
               'gestes', CASE WHEN d.etat <> 'envoyee' THEN '[]'::jsonb
                  ELSE pg_catalog.jsonb_build_array('prendre_en_charge', 'contre_proposer', 'fermer_demande',
                         'creer_classe_depuis_demandes')
                       || CASE WHEN d.source = 'classe' THEN '["placer_choix_classe"]'::jsonb ELSE '[]'::jsonb END END) AS x
        FROM ROWS FROM (pg_catalog.unnest(v_ids), pg_catalog.unnest(v_origines)) WITH ORDINALITY u(id, origine, o)
        JOIN public.demandes_horaires_famille d ON d.id = u.id AND u.origine = 'demande'
        JOIN public.profiles p ON p.id = d.eleve_id
        LEFT JOIN public.student_profiles sp ON sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL
        LEFT JOIN public.households h ON h.id = p.household_id
        LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id
        CROSS JOIN LATERAL (SELECT private.cy_etat(d.etat, d.prise_en_charge_le, d.contre_proposition,
                                                   d.contre_proposition_reponse) AS etat_cy) k
        CROSS JOIN LATERAL (SELECT CASE WHEN d.etat = 'envoyee' AND private.moteur_fuseau_valide(d.fuseau_iana) IS NOT NULL
                                        THEN private.cy_cle(d.type_public, p.gender::text, d.langue_code, sp.cohorte,
                                               private.moteur_plat(private.moteur_lundis(), d.jours::integer[],
                                                 d.heures_locales::integer[],
                                                 pg_catalog.array_fill(d.fuseau_iana, ARRAY[pg_catalog.cardinality(d.jours)])))
                                   END AS cle) c
      UNION ALL
      -- Les demandes « aucun horaire ne convenait », d'avant la vitrine (public.matching_requests).
      SELECT u.o, pg_catalog.jsonb_build_object(
               'id', m.id,
               'origine', 'avant_vitrine',
               'source', 'avant_vitrine',
               'source_mots', U&'Aucun horaire ne convenait, avant la vitrine',
               'etat', CASE m.status WHEN 'pending' THEN 'a_traiter' ELSE 'fermee' END,
               'etat_base', m.status,
               'cree_le', private.cy_iso(m.created_at),
               'attente_minutes', (extract(epoch FROM (pg_catalog.now() - m.created_at)) / 60)::bigint,
               'attente_depassee', m.status = 'pending'
                                   AND m.created_at < pg_catalog.now() - pg_catalog.make_interval(hours => v_alerte),
               'eleve', pg_catalog.jsonb_build_object('id', m.subject_profile_id,
                  'prenom', CASE WHEN v_masque THEN NULL ELSE p.first_name END,
                  'nom', CASE WHEN v_masque THEN NULL ELSE p.last_name END,
                  'matricule', p.immutable_id, 'genre', p.gender::text,
                  'cohorte', coalesce(sp.cohorte, m.rule_value ->> 'cohorte'), 'niveau', sp.niveau_declare),
               'famille', pg_catalog.jsonb_build_object('id', p.household_id,
                  'titulaire', CASE WHEN t.id IS NULL THEN NULL ELSE pg_catalog.jsonb_build_object('id', t.id,
                     'prenom', CASE WHEN v_masque THEN NULL ELSE t.first_name END,
                     'nom', CASE WHEN v_masque THEN NULL ELSE t.last_name END) END),
               'public', pg_catalog.jsonb_build_object('type_public', ca.type_public,
                  'cote', private.of_cote(p.gender::text, ca.type_public), 'tranche', coalesce(sp.cohorte, m.rule_value ->> 'cohorte')),
               'langue', coalesce(m.rule_value ->> 'langue', sp.langue_cours),
               'creneau_famille', NULL,
               'creneau_paris', NULL,
               'pris_en_charge', NULL,
               'contre_proposition', NULL,
               'fermeture', CASE WHEN m.status = 'pending' THEN NULL ELSE pg_catalog.jsonb_build_object(
                  'qui', 'direction',
                  'motif', CASE m.status WHEN 'approved' THEN 'invitee_vitrine' ELSE 'refus_direction' END,
                  'raison', m.decision_reason,
                  'par', private.cy_personne(m.decided_by), 'le', private.cy_iso(m.decided_at)) END,
               'classe', NULL,
               'enseignants_disponibles', NULL,
               'taille_classe', NULL,
               'demandes_meme_creneau', NULL,
               'places_restantes', NULL,
               'raison', m.reason,
               'detail', m.rule_value,
               'gestes', CASE WHEN m.status = 'pending' THEN '["inviter_vitrine", "fermer_demande"]'::jsonb
                              ELSE '[]'::jsonb END) AS x
        FROM ROWS FROM (pg_catalog.unnest(v_ids), pg_catalog.unnest(v_origines)) WITH ORDINALITY u(id, origine, o)
        JOIN public.matching_requests m ON m.id = u.id AND u.origine = 'avant_vitrine'
        JOIN public.profiles p ON p.id = m.subject_profile_id
        LEFT JOIN public.student_profiles sp ON sp.profile_id = m.subject_profile_id AND sp.deleted_at IS NULL
        LEFT JOIN public.cohortes_age ca ON ca.code = coalesce(sp.cohorte, m.rule_value ->> 'cohorte')
        LEFT JOIN public.households h ON h.id = p.household_id
        LEFT JOIN public.profiles t ON t.id = h.primary_guardian_id
    ) l;

  IF NOT v_fin AND pg_catalog.cardinality(v_ids) > 0 THEN
    SELECT private.cy_iso(b.cree_le) || '|' || b.id::text INTO v_suivant
      FROM private.cy_base() b WHERE b.id = v_ids[pg_catalog.cardinality(v_ids)]
     ORDER BY b.cree_le LIMIT 1;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'version', 1,
    'etat', v_etat,
    'compteurs', v_compteurs,
    'reglages', pg_catalog.jsonb_build_object(
      'seuil_ouverture', public.app_config_int('demandes_creneaux.seuil_ouverture', 2),
      'alerte_heures', v_alerte),
    'lignes', v_lignes,
    'page', pg_catalog.jsonb_build_object('taille', p_taille, 'fin', v_fin, 'curseur_suivant', v_suivant));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Les demandes vivantes, par creneau compatible
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.demandes_par_creneau_direction(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_masque boolean := coalesce(public.agent_identite_masquee(), false);
  v_seuil integer := public.app_config_int('demandes_creneaux.seuil_ouverture', 2);
  v_debut integer := 0;
  v_reps uuid[];
  v_ens jsonb;
  v_total integer;
  v_groupes jsonb;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  IF p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'DemandesParametresInvalides' USING ERRCODE = '22023';
  END IF;
  IF p_curseur IS NOT NULL THEN
    IF p_curseur !~ '^o:[0-9]{1,6}$' THEN
      RAISE EXCEPTION 'DemandesCurseurInvalide' USING ERRCODE = '22023';
    END IF;
    v_debut := pg_catalog.substr(p_curseur, 3)::integer;
  END IF;

  -- Un representant par creneau (la demande la plus ancienne) : les enseignants se comptent sur son creneau.
  SELECT pg_catalog.array_agg(r.id) INTO v_reps
    FROM (SELECT DISTINCT ON (v.cle) v.id FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v
           WHERE v.cle IS NOT NULL ORDER BY v.cle, v.cree_le, v.id) r;
  v_ens := private.cy_enseignants(coalesce(v_reps, ARRAY[]::uuid[]));

  WITH v AS MATERIALIZED (
    SELECT * FROM private.cy_vivantes(NULL, NULL, NULL, NULL) x WHERE x.cle IS NOT NULL
  ),
  g AS (
    SELECT v.cle,
           pg_catalog.count(*)::integer AS nb,
           pg_catalog.min(v.cree_le) AS plus_ancienne,
           pg_catalog.min(private.cy_taille(v.type_public, v.niveau)) AS taille,
           (pg_catalog.array_agg(v.id ORDER BY v.cree_le, v.id))[1] AS rep,
           pg_catalog.jsonb_agg(DISTINCT v.niveau) FILTER (WHERE v.niveau IS NOT NULL) AS niveaux,
           pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'id', v.id, 'etat', v.etat_cy, 'source', v.source, 'cree_le', private.cy_iso(v.cree_le),
             'eleve', pg_catalog.jsonb_build_object('id', v.eleve_id,
               'prenom', CASE WHEN v_masque THEN NULL ELSE p.first_name END, 'niveau', v.niveau))
             ORDER BY v.cree_le, v.id) AS demandes
      FROM v JOIN public.profiles p ON p.id = v.eleve_id
     GROUP BY v.cle
  ),
  gx AS (
    SELECT g.*, r.type_public, r.langue, r.genre, r.cohorte, r.jours, r.heures, r.fuseau,
           coalesce((v_ens ->> g.rep::text)::integer, 0) AS ens
      FROM g JOIN v r ON r.id = g.rep
  ),
  o AS (
    SELECT gx.*, pg_catalog.row_number() OVER (
             ORDER BY (gx.nb >= v_seuil AND gx.ens >= 1) DESC, gx.nb DESC, gx.plus_ancienne, gx.cle) AS rang,
           pg_catalog.count(*) OVER () AS total
      FROM gx
  )
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'cle', pg_catalog.md5(o.cle),
           'type_public', o.type_public,
           'cote', private.of_cote(o.genre, o.type_public),
           'tranche', o.cohorte,
           'langue', o.langue,
           'niveaux', coalesce(o.niveaux, '[]'::jsonb),
           'creneau_famille', pg_catalog.jsonb_build_object('fuseau', o.fuseau,
              'duree', app_private.duree_seance_minutes(NULL, o.type_public),
              'creneaux', (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                             'jour', o.jours[i], 'heure', o.heures[i]) ORDER BY o.jours[i], o.heures[i]), '[]'::jsonb)
                             FROM pg_catalog.generate_subscripts(o.jours, 1) i)),
           'creneau_paris', private.cy_creneau_paris(o.jours, o.heures, o.fuseau),
           'nb_demandes', o.nb,
           'seuil', v_seuil,
           'taille_classe', o.taille,
           'enseignants_possibles', o.ens,
           'places_restantes', o.ens * o.taille - o.nb,
           'pret_a_ouvrir', o.nb >= v_seuil AND o.ens >= 1,
           'seuil_atteint', o.nb >= v_seuil,
           'plus_ancienne_le', private.cy_iso(o.plus_ancienne),
           'demandes', o.demandes) ORDER BY o.rang), '[]'::jsonb),
         coalesce(pg_catalog.max(o.total), 0)::integer
    INTO v_groupes, v_total
    FROM o
   WHERE o.rang > v_debut AND o.rang <= v_debut + p_taille;

  IF v_total = 0 THEN
    SELECT pg_catalog.count(DISTINCT v.cle)::integer INTO v_total FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v
     WHERE v.cle IS NOT NULL;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'version', 1,
    'seuil', v_seuil,
    'total_groupes', v_total,
    'groupes', v_groupes,
    'page', pg_catalog.jsonb_build_object('taille', p_taille, 'fin', v_debut + p_taille >= v_total,
      'curseur_suivant', CASE WHEN v_debut + p_taille < v_total THEN 'o:' || (v_debut + p_taille)::text END));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. La capacite de la vitrine, par ancrage
-- ---------------------------------------------------------------------------
DO $cellules$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  v_res jsonb;\nBEGIN\n',
    E'  v_res jsonb;\n  v_taille integer;\nBEGIN\n',
    'cellules:declarer');
  v_def := pg_temp.remplacer(v_def,
    E'  v_duree := app_private.duree_seance_minutes(NULL, v_s.type_public);\n',
    E'  v_duree := app_private.duree_seance_minutes(NULL, v_s.type_public);\n' ||
    E'  -- CY-S1 (01/12/2026) : la taille d''une classe de ce public (4 debutants, 5 enfants, 6 adultes).\n' ||
    E'  v_taille := private.cy_taille(v_s.type_public, v_s.niveau_declare);\n',
    'cellules:taille');
  v_def := pg_temp.remplacer(v_def,
    E'  garde AS (\n    SELECT c.*, nb.n, nb.nl, nb.ls,\n',
    E'  -- CY-S1 (01/12/2026) : les demandes vivantes sur chaque creneau (meme type, langue, cote, tranche), hors l''eleve.\n' ||
    E'  dem AS MATERIALIZED (\n' ||
    E'    SELECT x.jeton, x.n FROM private.cy_demandes_par_jeton(v_s.type_public, v_s.langue, v_s.genre, v_s.cohorte, p_eleve) x\n' ||
    E'  ),\n' ||
    E'  garde AS (\n    SELECT c.*, nb.n, nb.nl, nb.ls,\n' ||
    E'           nb.n * v_taille - coalesce(dem.n, 0) AS places, coalesce(dem.n, 0) AS dn,\n',
    'cellules:garde');
  v_def := pg_temp.remplacer(v_def,
    E'      FROM cel c JOIN nb ON nb.jeton = c.jeton\n     WHERE nb.n >= v_min\n',
    E'      FROM cel c JOIN nb ON nb.jeton = c.jeton\n' ||
    E'      LEFT JOIN dem ON dem.jeton = c.jeton\n' ||
    E'     WHERE nb.n >= v_min\n' ||
    E'       AND nb.n * v_taille - coalesce(dem.n, 0) > 0\n',
    'cellules:filtre');
  v_def := pg_temp.remplacer(v_def,
    E'           ''nb_enseignants'', g.n,\n',
    E'           ''nb_enseignants'', g.n,\n' ||
    E'           ''places_restantes'', g.places,\n' ||
    E'           ''demandes_vivantes'', g.dn,\n' ||
    E'           ''dernieres_places'', g.places < v_taille,\n',
    'cellules:carte');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$cellules$;

DO $projeter$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'           ''cote'', c.x ->> ''cote'',\n',
    E'           ''cote'', c.x ->> ''cote'',\n' ||
    E'           ''dernieres_places'', coalesce((c.x ->> ''dernieres_places'')::boolean, false),\n',
    'projeter:dernieres_places');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$projeter$;

-- ---------------------------------------------------------------------------
-- 5. Droits, proprietaire et commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.cy_etat(text,timestamptz,jsonb,text)'::pg_catalog.regprocedure,
    'private.cy_taille(text,text)'::pg_catalog.regprocedure,
    'private.cy_cle(text,text,text,text,integer[])'::pg_catalog.regprocedure,
    'private.cy_vivantes(text,text,text,text)'::pg_catalog.regprocedure,
    'private.cy_demandes_par_jeton(text,text,text,text,uuid)'::pg_catalog.regprocedure,
    'private.cy_enseignants(uuid[])'::pg_catalog.regprocedure,
    'private.cy_creneau_paris(integer[],integer[],text)'::pg_catalog.regprocedure,
    'private.cy_personne(uuid)'::pg_catalog.regprocedure,
    'private.cy_iso(timestamptz)'::pg_catalog.regprocedure,
    'private.cy_base()'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'CY-S1: guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; aucun droit pour les roles de l''API; date=2026-12-01.');
  END LOOP;

  FOREACH v_f IN ARRAY ARRAY[
    'public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure,
    'public.demandes_par_creneau_direction(text,integer)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION public.demandes_creneaux_direction(text,text,integer) IS
  'CY-S1: guard_type=CAPACITE:classes.voir; owner=postgres; search_path=""; STABLE, lecture seule; date=2026-12-01. Une ligne par demande de creneau, toutes sources et les demandes « aucun horaire ne convenait » d''avant la vitrine, les plus anciennes d''abord ; compteurs par etat du cycle.';
COMMENT ON FUNCTION public.demandes_par_creneau_direction(text,integer) IS
  'CY-S1: guard_type=CAPACITE:classes.voir; owner=postgres; search_path=""; STABLE, lecture seule; date=2026-12-01. Les demandes vivantes par creneau compatible : nombre, seuil d''ouverture, enseignants possibles, places restantes, pret a ouvrir.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'public.demandes_creneaux_direction(text,text,integer)'::pg_catalog.regprocedure,
    'public.demandes_par_creneau_direction(text,integer)'::pg_catalog.regprocedure,
    'private.cy_vivantes(text,text,text,text)'::pg_catalog.regprocedure,
    'private.cy_enseignants(uuid[])'::pg_catalog.regprocedure
  ] LOOP
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role)
         AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'CY-S1 : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
    IF (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = v_f) <> 's'
       OR NOT coalesce((SELECT p.proconfig @> ARRAY['search_path=""'] FROM pg_catalog.pg_proc p WHERE p.oid = v_f), false) THEN
      RAISE EXCEPTION 'CY-S1 : % doit etre STABLE avec search_path vide', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'private.cy_vivantes(text,text,text,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'CY-S1 : une aide privee est executable par authenticated';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure),
                       'cy_demandes_par_jeton') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure),
                          'dernieres_places') = 0 THEN
    RAISE EXCEPTION 'CY-S1 : une retouche par ancre n''a pas pris';
  END IF;
END
$postflight$;
