-- VT-ADMIN-S (01/12/2026) : la direction voit la vitrine d'un PROFIL (tranche, cote, langue, fuseau), telle qu'une famille
-- de ce profil la voit : les memes cartes, dans le meme ordre, par le MEME chemin (private.vitrine_pour).
-- Directeur, 01/12/2026 : « Les vitrines doivent etre visibles sinon on navigue a l'aveugle et il ne doit pas y avoir une
-- difference entre vitrine de la main et d'autres vitrines. S'il doit y en avoir c'est entre les vraies salles avec
-- enseignant et les echantillons. » Contrat : docs/current/GESTION-CLASSES/VT-STOCK.md, derniere section.
--
-- Ce que pose ce fichier :
--   1. private.of_nombres_profil(genre, tranche, cartes) : le calcul des enseignants d'OF-S4a, DEPLACE MOT POUR MOT depuis
--      private.of_nombres_cartes (le bloc est lu dans le corps installe, puis retire de of_nombres_cartes, qui n'en garde
--      que la lecture du genre et de la tranche de l'eleve et appelle of_nombres_profil). Un seul calcul : l'eleve et le
--      profil ne peuvent pas diverger. La sortie de of_nombres_cartes pour un eleve est inchangee.
--   2. private.vitrine_sujet(eleve, voeu) : le sujet de la vitrine. Eleve connu : private.moteur_sujets (inchange). Eleve NUL :
--      le sujet synthetique de la direction, passe dans p_voeu -> 'profil' (le voeu simule passe alors dans p_voeu -> 'voeu').
--      Seule public.vitrine_profil_direction passe un eleve nul : les portes de la famille (vitrine_pour_eleve,
--      choisir_carte_vitrine) et l'apercu par eleve refusent deja un eleve nul (42501 ou 22023).
--   3. Retouches PAR ANCRAGE (chaque ancre trouvee une seule fois, sinon arret) :
--      * private.moteur_classer : options 'profil' (sujet synthetique) acceptees SEULEMENT si les deux identifiants sont
--        nuls (public.classes_conseillees exige un identifiant, donc jamais un profil venu d'un client) ;
--      * private.vitrine_cartes : sujet par vitrine_sujet, officiel d'office pour un profil, sujet interne avec sa tranche,
--        et un creneau publie a la main porte l'etat `place`, comme une cellule (« pas de difference entre vitrine de la
--        main et d'autres vitrines ») : la seule difference entre ces cartes est leur `sorte` (et `offre` pour la direction) ;
--      * private.vitrine_cellules : sujet par vitrine_sujet, nombres par of_nombres_profil (genre et tranche du sujet) ;
--      * private.vitrine_projeter : nombres par of_nombres_profil (genre et tranche du sujet interne) ;
--      * private.vitrine_pour : eleve nul (profil), chaque carte porte en plus `sorte`, `offre`, `groupe`.
--   4. public.vitrine_profil_direction(...) : la porte de la direction, capacite classes.voir (celle de apercu_vitrine_eleve),
--      STABLE, lecture seule.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * L'etat d'un creneau publie passe de `en_formation` / `ouvre_bientot` (selon le nombre de demandes) a `place`, pour la
--     famille aussi : l'ecran de la famille disait deja « Place disponible » pour toute carte (VT-STOCK-E) ; l'apercu de la
--     direction par eleve lira `place`. Trois anciens scenarios (regles, choix, cloisonnement) sont mis a jour.
--   * Un profil n'a ni niveau, ni etape, ni foyer, ni demande : les criteres correspondants sont « inconnus » (neutres).
--   * Rien n'est installe en production. Temps mesure sur Postgres 16 nu seulement (voir la PR).
-- FICHIER SANS EFFACEMENT (compte : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.of_nombres_cartes(uuid,jsonb)',
    'private.moteur_classer(uuid,uuid,text,jsonb)',
    'private.moteur_sujets(text,uuid[],uuid[])',
    'private.moteur_garde(text)',
    'private.moteur_fuseau_valide(text)',
    'private.vitrine_cartes(uuid,text,jsonb)',
    'private.vitrine_cellules(uuid,text,jsonb)',
    'private.vitrine_completer(jsonb,uuid,text,jsonb)',
    'private.vitrine_projeter(jsonb,text,integer)',
    'private.vitrine_pour(uuid,text,jsonb,text,integer)',
    'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)',
    'public.apercu_vitrine_eleve(uuid,text,jsonb,text,integer)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'VT-ADMIN : % est absente (installer d''abord VT-S1, VT-D, OF-S4a, MIX-S1 et VT-STOCK)', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.of_nombres_profil(text,text,jsonb)') IS NOT NULL
     OR pg_catalog.to_regprocedure('private.vitrine_sujet(uuid,jsonb)') IS NOT NULL
     OR pg_catalog.to_regprocedure('public.vitrine_profil_direction(text,text,text,text,jsonb,text,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'VT-ADMIN : deja installe';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_pour(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure),
                       'vitrine_completer') = 0 THEN
    RAISE EXCEPTION 'VT-ADMIN : installer d''abord VT-STOCK (20261210205000)';
  END IF;
END
$preflight$;

-- Outils de retouche par ancrage (modele MIX-S1 et VT-STOCK) : chaque ancre est trouvee exactement une fois, sinon arret.
CREATE FUNCTION pg_temp.compter(p_def text, p_ancre text)
RETURNS integer
LANGUAGE sql
AS $f$
  SELECT (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_ancre, ''))) / pg_catalog.length(p_ancre);
$f$;

CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer := pg_temp.compter(p_def, p_avant);
BEGIN
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'VT-ADMIN : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- Le texte de p_debut a p_fin inclus (chaque ancre trouvee une fois, dans cet ordre).
CREATE FUNCTION pg_temp.entre(p_def text, p_debut text, p_fin text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_a integer := pg_catalog.strpos(p_def, p_debut);
  v_b integer := pg_catalog.strpos(p_def, p_fin);
BEGIN
  IF pg_temp.compter(p_def, p_debut) <> 1 OR pg_temp.compter(p_def, p_fin) <> 1 OR v_b < v_a THEN
    RAISE EXCEPTION 'VT-ADMIN : bornes % introuvables, en double ou dans le desordre', p_nom;
  END IF;
  RETURN pg_catalog.substr(p_def, v_a, v_b + pg_catalog.length(p_fin) - v_a);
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

-- Les bornes du calcul d'OF-S4a dans private.of_nombres_cartes (de la premiere CTE a l'agregat final).
CREATE FUNCTION pg_temp.bloc_nombres(p_def text)
RETURNS text
LANGUAGE sql
AS $f$
  SELECT pg_temp.entre(p_def, E'  WITH\n  lc AS (\n', E'    INTO v_res\n    FROM cartes c;\n', 'nombres:bloc');
$f$;

-- ---------------------------------------------------------------------------
-- 1. Le calcul des enseignants pour un genre et une tranche : deplace mot pour mot depuis of_nombres_cartes
-- ---------------------------------------------------------------------------
DO $profil$
DECLARE
  v_f pg_catalog.regprocedure := 'private.of_nombres_cartes(uuid,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_bloc text := pg_temp.bloc_nombres(v_def);
BEGIN
  -- p_genre : male ou female ; p_cohorte : enfant_6_9, enfant_10_13, ado_14_17, adulte_18_plus. Sinon, aucun nombre.
  EXECUTE pg_catalog.format($c$
CREATE FUNCTION private.of_nombres_profil(p_genre text, p_cohorte text, p_cartes jsonb)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_lundis date[] := private.moteur_lundis();
  v_max integer := app_private.classes_max_par_enseignant();
  v_genre text := CASE WHEN p_genre IN ('male', 'female') THEN p_genre END;
  v_public text := CASE p_cohorte WHEN 'enfant_6_9' THEN '6_9' WHEN 'enfant_10_13' THEN '10_13'
                                  WHEN 'ado_14_17' THEN '14_17' WHEN 'adulte_18_plus' THEN 'adultes' END;
  v_res jsonb;
BEGIN
  IF p_cartes IS NULL OR pg_catalog.jsonb_typeof(p_cartes) <> 'array' OR pg_catalog.jsonb_array_length(p_cartes) = 0
     OR v_genre IS NULL OR v_public IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

%s  RETURN v_res;
END;
$function$
$c$, v_bloc);

  -- of_nombres_cartes garde la lecture du genre et de la tranche de l'eleve, puis appelle le calcul deplace.
  v_def := pg_temp.remplacer(v_def,
    pg_temp.entre(v_def, E'  v_public := CASE v_cohorte', E'    INTO v_res\n    FROM cartes c;\n', 'nombres:retrait'),
    E'  -- VT-ADMIN (01/12/2026) : le calcul vit, mot pour mot, dans private.of_nombres_profil (genre et tranche), que lit\n' ||
    E'  -- aussi la vitrine d''un profil de la direction : l''eleve et le profil ne peuvent pas diverger.\n' ||
    E'  v_res := private.of_nombres_profil(v_genre, v_cohorte, p_cartes);\n',
    'nombres:appel');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);

  IF pg_catalog.md5(pg_temp.bloc_nombres(pg_catalog.pg_get_functiondef('private.of_nombres_profil(text,text,jsonb)'::pg_catalog.regprocedure)))
     IS DISTINCT FROM pg_catalog.md5(v_bloc)
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef(v_f), 'cand_slots') > 0 THEN
    RAISE EXCEPTION 'VT-ADMIN : le calcul n''a pas ete deplace mot pour mot';
  END IF;
END
$profil$;

-- ---------------------------------------------------------------------------
-- 2. Le sujet de la vitrine : un eleve, ou le profil synthetique de la direction (eleve nul)
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.vitrine_sujet(p_eleve uuid, p_voeu jsonb)
RETURNS SETOF private.moteur_sujet_t
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
BEGIN
  IF p_eleve IS NOT NULL THEN
    RETURN QUERY SELECT s.* FROM private.moteur_sujets('ids', ARRAY[p_eleve], '{}'::uuid[]) s;
  ELSIF pg_catalog.jsonb_typeof(p_voeu -> 'profil') = 'object' THEN
    RETURN QUERY SELECT s.* FROM pg_catalog.jsonb_populate_record(NULL::private.moteur_sujet_t, p_voeu -> 'profil') s;
  END IF;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Retouches par ancrage
-- ---------------------------------------------------------------------------
DO $classer$
DECLARE
  v_f pg_catalog.regprocedure := 'private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  SELECT * INTO v_s FROM private.moteur_sujets(''ids'', ARRAY[p_eleve_id], ARRAY[p_apprenant_id]);\n',
    E'  -- VT-ADMIN (01/12/2026) : le profil synthetique de la direction (private.vitrine_cartes, eleve nul), jamais avec un\n' ||
    E'  -- identifiant : public.classes_conseillees, qui transmet les options d''un client, exige un eleve ou un apprenant.\n' ||
    E'  IF p_eleve_id IS NULL AND p_apprenant_id IS NULL AND pg_catalog.jsonb_typeof(p_options -> ''profil'') = ''object'' THEN\n' ||
    E'    SELECT s.* INTO v_s FROM pg_catalog.jsonb_populate_record(NULL::private.moteur_sujet_t, p_options -> ''profil'') s;\n' ||
    E'  ELSE\n' ||
    E'  SELECT * INTO v_s FROM private.moteur_sujets(''ids'', ARRAY[p_eleve_id], ARRAY[p_apprenant_id]);\n' ||
    E'  END IF;\n',
    'classer:sujet');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$classer$;

DO $cartes$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  v_voeu jsonb := private.vitrine_voeu_valide(p_voeu);\n',
    E'  -- VT-ADMIN (01/12/2026) : eleve nul = le profil de la direction ; son voeu simule est dans p_voeu -> ''voeu''.\n' ||
    E'  v_voeu jsonb := private.vitrine_voeu_valide(CASE WHEN p_eleve IS NULL THEN p_voeu -> ''voeu'' ELSE p_voeu END);\n',
    'cartes:voeu');
  v_def := pg_temp.remplacer(v_def,
    E'  SELECT s.* INTO v_s FROM private.moteur_sujets(''ids'', ARRAY[p_eleve], ''{}''::uuid[]) s;\n',
    E'  SELECT s.* INTO v_s FROM private.vitrine_sujet(p_eleve, p_voeu) s;\n',
    'cartes:sujet');
  v_def := pg_temp.remplacer(v_def,
    E'  v_officiel := coalesce(private.ge_est_officiel(p_eleve), false);\n',
    E'  v_officiel := p_eleve IS NULL OR coalesce(private.ge_est_officiel(p_eleve), false);\n',
    'cartes:officiel');
  v_def := pg_temp.remplacer(v_def,
    E'    v_core := private.moteur_classer(p_eleve, NULL, ''placement'', v_opts);\n',
    E'    v_core := private.moteur_classer(p_eleve, NULL, ''placement'',\n' ||
    E'                v_opts || CASE WHEN p_eleve IS NULL THEN pg_catalog.jsonb_build_object(''profil'', pg_catalog.to_jsonb(v_s))\n' ||
    E'                               ELSE ''{}''::jsonb END);\n',
    'cartes:classer');
  v_def := pg_temp.remplacer(v_def,
    E'                       WHEN r.demandes >= v_minimum THEN ''ouvre_bientot''\n                       ELSE ''en_formation'' END,\n',
    E'                       -- VT-ADMIN (directeur, 01/12/2026 : pas de difference entre vitrine de la main et d''autres\n' ||
    E'                       -- vitrines) : un creneau publie a la main est une place, comme une cellule.\n' ||
    E'                       ELSE ''place'' END,\n',
    'cartes:etat');
  v_def := pg_temp.remplacer(v_def,
    E'''type_public'', v_s.type_public, ''langue'', v_s.langue, ''genre'', v_s.genre, ''photo'', v_photo,',
    E'''type_public'', v_s.type_public, ''langue'', v_s.langue, ''genre'', v_s.genre, ''cohorte'', v_s.cohorte, ''photo'', v_photo,',
    'cartes:tranche');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$cartes$;

DO $cellules$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  SELECT s.* INTO v_s FROM private.moteur_sujets(''ids'', ARRAY[p_eleve], ''{}''::uuid[]) s;\n',
    E'  -- VT-ADMIN (01/12/2026) : eleve nul = le profil de la direction (sujet et voeu dans p_voeu).\n' ||
    E'  SELECT s.* INTO v_s FROM private.vitrine_sujet(p_eleve, p_voeu) s;\n',
    'cellules:sujet');
  v_def := pg_temp.remplacer(v_def,
    E'     OR NOT coalesce(private.ge_est_officiel(p_eleve), false) THEN\n',
    E'     OR NOT (p_eleve IS NULL OR coalesce(private.ge_est_officiel(p_eleve), false)) THEN\n',
    'cellules:officiel');
  v_def := pg_temp.remplacer(v_def,
    E'  v_voeu := private.vitrine_voeu_valide(p_voeu);\n',
    E'  v_voeu := private.vitrine_voeu_valide(CASE WHEN p_eleve IS NULL THEN p_voeu -> ''voeu'' ELSE p_voeu END);\n',
    'cellules:voeu');
  v_def := pg_temp.remplacer(v_def,
    E'      FROM pg_catalog.jsonb_each(private.of_nombres_cartes(p_eleve,\n',
    E'      FROM pg_catalog.jsonb_each(private.of_nombres_profil(v_s.genre, v_s.cohorte,\n',
    'cellules:nombres');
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
    E'  v_nb := private.of_nombres_cartes(\n            NULLIF(p_interne -> ''sujet'' ->> ''id'', '''')::uuid,\n',
    E'  -- VT-ADMIN (01/12/2026) : genre et tranche du sujet interne (eleve ou profil), le calcul de private.of_nombres_cartes.\n' ||
    E'  v_nb := private.of_nombres_profil(\n            p_interne -> ''sujet'' ->> ''genre'', p_interne -> ''sujet'' ->> ''cohorte'',\n',
    'projeter:nombres');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$projeter$;

DO $pour$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_pour(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  v_max integer := coalesce(public.app_config_int(''vitrine.cartes_max'', 24), 24);\n',
    E'  v_max integer := coalesce(public.app_config_int(''vitrine.cartes_max'', 24), 24);\n' ||
    E'  v_int jsonb;\n' ||
    E'  v_page jsonb;\n',
    'pour:declarer');
  v_def := pg_temp.remplacer(v_def,
    E'  RETURN private.vitrine_projeter(\n' ||
    E'           private.vitrine_completer(private.vitrine_cartes(p_eleve, p_fuseau, p_voeu), p_eleve, p_fuseau, p_voeu),\n' ||
    E'           p_curseur, least(p_taille, v_max));\n',
    E'  v_int := private.vitrine_completer(private.vitrine_cartes(p_eleve, p_fuseau, p_voeu), p_eleve, p_fuseau, p_voeu);\n' ||
    E'  v_page := private.vitrine_projeter(v_int, p_curseur, least(p_taille, v_max));\n' ||
    E'  -- VT-ADMIN (01/12/2026) : eleve nul = le profil de la direction (public.vitrine_profil_direction, seule a le passer) :\n' ||
    E'  -- chaque carte porte en plus sa sorte (classe, creneau, cellule), son creneau publie et sa classe.\n' ||
    E'  IF p_eleve IS NULL THEN\n' ||
    E'    v_page := pg_catalog.jsonb_set(v_page, ''{cartes}'', coalesce((\n' ||
    E'      SELECT pg_catalog.jsonb_agg(c.x || pg_catalog.jsonb_build_object(\n' ||
    E'               ''sorte'', i.x ->> ''sorte'', ''offre'', i.x -> ''offre'', ''groupe'', i.x -> ''groupe'') ORDER BY c.o)\n' ||
    E'        FROM pg_catalog.jsonb_array_elements(v_page -> ''cartes'') WITH ORDINALITY c(x, o)\n' ||
    E'        LEFT JOIN LATERAL (SELECT k.x FROM pg_catalog.jsonb_array_elements(v_int -> ''cartes'') k(x)\n' ||
    E'                            WHERE k.x ->> ''jeton'' = c.x ->> ''carte'' LIMIT 1) i ON true), ''[]''::jsonb));\n' ||
    E'  END IF;\n' ||
    E'  RETURN v_page;\n',
    'pour:profil');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$pour$;

-- ---------------------------------------------------------------------------
-- 4. La porte de la direction
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.vitrine_profil_direction(
  p_cohorte text,
  p_genre text,
  p_langue text,
  p_fuseau text,
  p_voeu jsonb DEFAULT NULL,
  p_curseur text DEFAULT NULL,
  p_taille integer DEFAULT 24
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = off
AS $f$
DECLARE
  v_fz text := private.moteur_fuseau_valide(p_fuseau);
  v_coh record;
  v_s private.moteur_sujet_t;
  v_page jsonb;
BEGIN
  PERFORM private.moteur_garde('classes.voir');
  SELECT c.code, c.ordre::integer AS ordre, c.type_public INTO v_coh
    FROM public.cohortes_age c WHERE c.code = p_cohorte AND c.actif;
  IF NOT FOUND OR v_coh.type_public IS NULL OR v_coh.type_public NOT IN ('enfant', 'adulte')
     OR p_genre IS NULL OR p_genre NOT IN ('male', 'female')
     OR v_fz IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = p_langue AND l.actif)
     OR p_taille IS NULL OR p_taille NOT BETWEEN 1 AND 24 THEN
    RAISE EXCEPTION 'VitrineParametresInvalides' USING ERRCODE = '22023';
  END IF;
  -- Le sujet synthetique : la forme de private.moteur_sujets, sans identifiant, sans foyer, sans classe, sans demande.
  v_s.sorte := 'eleve';
  v_s.type_public := v_coh.type_public;
  v_s.genre := p_genre;
  v_s.cohorte := v_coh.code;
  v_s.cohorte_ordre := v_coh.ordre;
  v_s.langue := p_langue;
  v_s.fuseau := v_fz;
  v_s.voeu_mode := 'inconnu';
  v_s.voeu_m := '{}'::integer[];
  v_s.voeu_creneaux := '[]'::jsonb;
  v_s.voeu_moments := '{}'::text[];
  v_s.photo := true;
  v_s.compte_valide := true;
  v_s.incoherent := false;
  -- Le MEME chemin que la famille (private.vitrine_pour) ; le voeu simule est valide plus loin (22023 s'il est mal forme).
  v_page := private.vitrine_pour(NULL, v_fz,
              pg_catalog.jsonb_build_object('profil', pg_catalog.to_jsonb(v_s), 'voeu', p_voeu), p_curseur, p_taille);
  RETURN pg_catalog.jsonb_set(v_page, '{sujet}', pg_catalog.jsonb_build_object(
    'cohorte', v_coh.code, 'type_public', v_coh.type_public, 'genre', p_genre, 'langue', p_langue, 'fuseau', v_fz,
    'voeu', v_page -> 'sujet' -> 'voeu'));
END;
$f$;

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('vitrine_profil_direction', 'classes.voir', 'classes',
   'Voir la vitrine d''un profil (tranche, cote, langue, fuseau) comme une famille de ce profil la voit, avec la sorte de chaque carte',
   '[{"nom":"p_cohorte","type":"text","requis":true,"sens":"tranche : enfant_6_9, enfant_10_13, ado_14_17, adulte_18_plus"},{"nom":"p_genre","type":"text","requis":true,"sens":"male ou female"},{"nom":"p_langue","type":"text","requis":true,"sens":"langue de cours"},{"nom":"p_fuseau","type":"text","requis":true,"sens":"fuseau de la famille"},{"nom":"p_voeu","type":"jsonb","requis":false,"sens":"voeu simule"},{"nom":"p_curseur","type":"text","requis":false,"sens":"page suivante"},{"nom":"p_taille","type":"integer","requis":false,"sens":"1 a 24"}]'::jsonb,
   true, 'agir', 'VT-ADMIN')
ON CONFLICT (nom) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 5. Droits, commentaires, et la preuve que tout est en place
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.of_nombres_profil(text,text,jsonb)', 'private.vitrine_sujet(uuid,jsonb)',
                             'public.vitrine_profil_direction(text,text,text,text,jsonb,text,integer)']::pg_catalog.regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
  GRANT EXECUTE ON FUNCTION public.vitrine_profil_direction(text, text, text, text, jsonb, text, integer) TO authenticated;
END
$droits$;

COMMENT ON FUNCTION private.of_nombres_profil(text, text, jsonb) IS
  'VT-ADMIN: guard_type=PRIVATE_HELPER; le calcul des enseignants d''OF-S4a pour un genre et une tranche, partage par of_nombres_cartes (eleve) et la vitrine d''un profil ; lecture seule ; date=2026-12-01.';
COMMENT ON FUNCTION private.vitrine_sujet(uuid, jsonb) IS
  'VT-ADMIN: guard_type=PRIVATE_HELPER; le sujet de la vitrine : moteur_sujets pour un eleve, le profil synthetique de la direction pour un eleve nul ; lecture seule ; date=2026-12-01.';
COMMENT ON FUNCTION public.vitrine_profil_direction(text, text, text, text, jsonb, text, integer) IS
  'VT-ADMIN: guard_type=CAPACITE:classes.voir; la vitrine d''un profil par le meme chemin que la famille (private.vitrine_pour), chaque carte avec sorte, offre, groupe ; lecture seule STABLE ; date=2026-12-01.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.of_nombres_profil(text,text,jsonb)', 'private.vitrine_sujet(uuid,jsonb)',
                             'public.vitrine_profil_direction(text,text,text,text,jsonb,text,integer)']::pg_catalog.regprocedure[] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.prosecdef AND p.provolatile = 's'
                     AND p.proowner = 'postgres'::pg_catalog.regrole AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'VT-ADMIN : % mal formee', v_f;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'VT-ADMIN : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'private.of_nombres_profil(text,text,jsonb)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.vitrine_sujet(uuid,jsonb)'::pg_catalog.regprocedure, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.vitrine_profil_direction(text,text,text,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.vitrine_pour(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'VT-ADMIN : droits inattendus';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.of_nombres_cartes(uuid,jsonb)'::pg_catalog.regprocedure), 'of_nombres_profil') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure), '''profil''') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure), 'vitrine_sujet') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure), '''en_formation''') > 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure), 'of_nombres_profil') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure), 'of_nombres_profil') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_pour(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure), '''sorte''') = 0 THEN
    RAISE EXCEPTION 'VT-ADMIN : une retouche par ancrage manque';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.gestes_catalogue g WHERE g.nom = 'vitrine_profil_direction' AND g.capacite = 'classes.voir') THEN
    RAISE EXCEPTION 'VT-ADMIN : le geste n''est pas au catalogue';
  END IF;
END
$postflight$;
