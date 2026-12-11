-- VT-DEMANDE-RANG (03/12/2026) : a pertinence egale, une place qui porte deja des demandes vivantes sur le meme creneau
-- passe devant, et sa carte dit "Ce creneau ouvre plus vite" (jamais un nombre de familles, R11).
-- Demande du directeur (01/12/2026) : "plus un creneau est choisi plus il remonte dans la file des vitrines ? [...] est-ce
-- que le creneau signale que "ce creneau ouvre plus vite" pour inciter a completer ?" (docs/current/RESTE-A-FAIRE-2026-12-01.md,
-- section 1, point 7). But : remplir les classes plus vite au lieu d'eparpiller.
--
-- La regle, une seule, aux deux endroits ou la vitrine range ses places :
--   * l'ordre reste d'abord celui d'aujourd'hui : bande (conseille, possible), puis pertinence (score du moteur, qui porte
--     le voeu de la famille), puis les vraies classes avant les places ;
--   * a pertinence egale, une place (creneau publie, cellule) qui porte des demandes vivantes passe avant celle qui n'en
--     porte pas ; le reglage vitrine.poids_demandes dit combien de demandes comptent au plus (0 : regle eteinte, 1 : une
--     demande suffit, N : de 1 a N demandes, plus il y en a, plus la place monte) ; au-dela de N, egalite ;
--   * les cellules gardent leur ordre de VT-STOCK (jours communs avec le voeu, ecart d'heure au voeu), puis les demandes,
--     puis le nombre d'enseignants ;
--   * la carte porte un booleen ouvre_plus_vite (vrai si au moins une demande vivante et le reglage allume), jamais un nombre.
--
-- Le comptage : private.cy_demandes_par_jeton (CY-S1), reutilise tel quel, UN appel par lecture de la vitrine (CTE
-- materialisee, jointure par jeton) : memes public, langue, cote et tranche que l'eleve, sans sa propre demande. C'est le
-- comptage qui retire deja des places aux cellules (vitrine_cellules). Aucune requete par carte ni par cellule, aucun index
-- nouveau (les demandes vivantes sont lues par l'index partiel demandes_horaires_famille_regroupement, etat = 'envoyee') ;
-- la minute d'un creneau publie se lit par sa cle primaire (offres_horaires_pkey), dans la meme passe.
--
-- Ce que pose ce fichier (additif) :
--   1. Reglage vitrine.poids_demandes (entier de 0 a 100, seme a 1), valide par private.vitrine_reglages_valider.
--   2. Retouches PAR ANCRE (chaque ancre trouvee une seule fois, sinon arret ; empreinte md5 du prosrc avant et apres) :
--        * private.vitrine_reglages_valider : la cle vitrine.poids_demandes ;
--        * private.vitrine_cartes : le comptage par jeton remplace le comptage par offre (mort depuis VT-ADMIN : il ne
--          servait plus qu'a l'ancien badge "ouvre bientot" des creneaux publies) ; l'ordre et le booleen ;
--        * private.vitrine_cellules : l'ordre et le booleen (le comptage dem existe deja) ;
--        * private.vitrine_projeter : la cle publique ouvre_plus_vite (booleen), dans la liste blanche.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * Un creneau publie a la minute (21:30, HORAIRES-MINUTES) ne dit jamais "ouvre plus vite" et ne passe jamais devant,
--     meme quand des familles l'ont deja demande : une classe ne porte pas encore de minute (groupe_creneaux, zone CL),
--     publier_groupe_depuis_offre le refuse (OffreALaMinute) et une demande a la minute n'a pas de cle de regroupement
--     (CY-S2). Dire "ouvre plus vite" serait faux. Ses demandes portent leur minute (CY-S2, choisir_carte_vitrine) et
--     comptent sur son jeton, pas sur la cellule de 21:00. A lever le jour ou une classe porte une minute.
--   * Une classe (vraie classe ouverte, ou classe qui attend son enseignant) ne porte jamais le badge : elle a des eleves,
--     pas des demandes ; les demandes qui visent une classe precise ne sont pas comptees ici.
--   * Aucun ecran de la direction ne regle encore vitrine.poids_demandes : il se change dans public.app_config.
-- FICHIER SANS EFFACEMENT (compte : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code
-- executable.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.vitrine_reglages_valider()',
    'private.vitrine_cartes(uuid,text,jsonb)',
    'private.vitrine_cellules(uuid,text,jsonb)',
    'private.vitrine_projeter(jsonb,text,integer)',
    'private.cy_demandes_par_jeton(text,text,text,text,uuid)',
    'public.app_config_int(text,integer)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'VT-DEMANDE-RANG : % est absente', v_attendu;
    END IF;
  END LOOP;
  -- HORAIRES-MINUTES (20261210209000) d'abord : la minute d'un creneau publie.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                  WHERE a.attrelid = 'public.offres_horaires'::pg_catalog.regclass
                    AND a.attname = 'minute_locale' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'VT-DEMANDE-RANG : offres_horaires.minute_locale est absente (installer d''abord 20261210209000)';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.app_config'::pg_catalog.regclass
                    AND t.tgfoid = 'private.vitrine_reglages_valider()'::pg_catalog.regprocedure) THEN
    RAISE EXCEPTION 'VT-DEMANDE-RANG : le declencheur de private.vitrine_reglages_valider est absent';
  END IF;
  IF EXISTS (SELECT 1 FROM public.app_config c WHERE c.key = 'vitrine.poids_demandes')
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure),
                          'ouvre_plus_vite') > 0 THEN
    RAISE EXCEPTION 'VT-DEMANDE-RANG : deja installe';
  END IF;
END
$preflight$;

-- Les empreintes md5 du prosrc des fonctions retouchees : avant (main au 03/12/2026, CY-S2 comprise, plus HORAIRES-MINUTES)
-- et apres. Si l'avant differe (HORAIRES-MINUTES pas encore installee, ou une autre retouche), les ancres decident seules
-- et l'apres n'est pas exige.
CREATE TEMP TABLE vdr_empreintes (
  f pg_catalog.regprocedure PRIMARY KEY,
  avant text NOT NULL,
  apres text NOT NULL,
  vu text
);
INSERT INTO vdr_empreintes (f, avant, apres) VALUES
  ('private.vitrine_reglages_valider()', 'a5fffb6fe82e65c84fce5b916e52f01e', 'b5299afcbe90657617aab0ba45a95f46'),
  ('private.vitrine_cartes(uuid,text,jsonb)', 'b1250c1bbdbed75b1d8535f53c2af835', '2946f4b8db07e213b9acc37b049a333b'),
  ('private.vitrine_cellules(uuid,text,jsonb)', '8b878e5ed0a93795b61bfbf175f5a092', '1abadd9ca8a057fbe6e498b692f04c39'),
  ('private.vitrine_projeter(jsonb,text,integer)', '5bb28a674049f85d536dd48a7396d3d7', 'e13353e1b61dae51d7e0214ad80dd26c');
UPDATE vdr_empreintes e SET vu = pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = e.f;

DO $avant$
DECLARE
  r record;
BEGIN
  FOR r IN SELECT e.f, e.avant, e.vu FROM vdr_empreintes e WHERE e.vu IS DISTINCT FROM e.avant LOOP
    RAISE NOTICE 'VT-DEMANDE-RANG : % a deja ete retouchee (md5 prosrc % au lieu de %) ; les ancres decident',
      r.f, r.vu, r.avant;
  END LOOP;
END
$avant$;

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
    RAISE EXCEPTION 'VT-DEMANDE-RANG : ancre % trouvee % fois (une attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- Le commentaire md5_functiondef d'une fonction qui en porte un suit son nouveau corps.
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
-- 1. Le reglage : valide, puis seme (une demande suffit)
-- ---------------------------------------------------------------------------
DO $reglages$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_reglages_valider()'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  ELSE\n    RAISE EXCEPTION ''reglage vitrine inconnu : %'', NEW.key USING ERRCODE = ''22023'';\n',
    E'  -- VT-DEMANDE-RANG (03/12/2026) : combien de demandes vivantes comptent au plus pour ranger deux places de meme\n' ||
    E'  -- pertinence (0 : eteint, la carte ne dit plus "ouvre plus vite").\n' ||
    E'  ELSIF NEW.key = ''vitrine.poids_demandes'' THEN\n' ||
    E'    IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM ''number''\n' ||
    E'       OR (NEW.value #>> ''{}'') !~ ''^[0-9]{1,3}$''\n' ||
    E'       OR (NEW.value #>> ''{}'')::integer NOT BETWEEN 0 AND 100 THEN\n' ||
    E'      RAISE EXCEPTION ''reglage % : un entier de 0 a 100 est attendu'', NEW.key USING ERRCODE = ''22023'';\n' ||
    E'    END IF;\n' ||
    E'  ELSE\n    RAISE EXCEPTION ''reglage vitrine inconnu : %'', NEW.key USING ERRCODE = ''22023'';\n',
    'reglages:valider');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$reglages$;

INSERT INTO public.app_config (key, value) VALUES
  ('vitrine.poids_demandes', '1'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Les cartes (classes et creneaux publies)
-- ---------------------------------------------------------------------------
DO $cartes$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  v_photo boolean;\nBEGIN\n',
    E'  v_photo boolean;\n' ||
    E'  -- VT-DEMANDE-RANG (03/12/2026) : combien de demandes vivantes comptent au plus (0 : regle eteinte).\n' ||
    E'  v_poids integer := greatest(coalesce(public.app_config_int(''vitrine.poids_demandes'', 1), 1), 0);\n' ||
    E'BEGIN\n',
    'cartes:poids');
  -- Le comptage par offre (mort depuis VT-ADMIN) devient le comptage par jeton de CY-S1, un seul appel.
  v_def := pg_temp.remplacer(v_def,
    $a$    ), dm AS (
      -- Les demandes vivantes par creneau publie, comptees UNE fois (jamais une requete par carte).
      SELECT d.offre_id, pg_catalog.count(*) AS n FROM public.demandes_horaires_famille d
       WHERE d.etat = 'envoyee' AND d.offre_id IS NOT NULL GROUP BY d.offre_id
    ), r AS (
      -- Le representant d'une carte : la meilleure classe du creneau (R2 : le moteur la range deja) ; sinon le creneau publie.
      SELECT DISTINCT ON (l.cle) l.*, coalesce(dm.n, 0) AS demandes
        FROM l LEFT JOIN dm ON l.sorte = 'creneau' AND dm.offre_id = (l.x ->> '_offre')::uuid
       ORDER BY l.cle, (l.sorte = 'classe') DESC, l.rang
    )$a$,
    $a$    ), dem AS MATERIALIZED (
      -- VT-DEMANDE-RANG (03/12/2026) : les demandes vivantes par creneau (meme public, langue, cote et tranche, sans
      -- l'eleve), le comptage de CY-S1 (private.cy_demandes_par_jeton), UNE fois (jamais une requete par carte).
      SELECT x.jeton, x.n FROM private.cy_demandes_par_jeton(v_s.type_public, v_s.langue, v_s.genre, v_s.cohorte, p_eleve) x
       WHERE v_poids > 0
    ), r AS (
      -- Le representant d'une carte : la meilleure classe du creneau (R2 : le moteur la range deja) ; sinon le creneau publie.
      -- Une classe ne porte pas de demandes (elle a des eleves) : 0. Un creneau publie a la minute (21:30) non plus, tant
      -- qu'une classe ne porte pas de minute : il ne peut pas encore ouvrir, il ne dit donc pas "ouvre plus vite" et ne
      -- passe pas devant (une lecture par cle primaire, sur les seuls creneaux publies).
      SELECT DISTINCT ON (l.cle) l.*,
             CASE WHEN l.sorte = 'classe' OR o.minute_locale <> 0 THEN 0 ELSE coalesce(dem.n, 0) END AS demandes,
             (l.x ->> 'score')::numeric AS score
        FROM l LEFT JOIN dem ON dem.jeton = pg_catalog.md5(l.cle)
               LEFT JOIN public.offres_horaires o ON l.sorte = 'creneau' AND o.id = (l.x ->> '_offre')::uuid
       ORDER BY l.cle, (l.sorte = 'classe') DESC, l.rang
    )$a$,
    'cartes:comptage');
  -- Le booleen de la carte, puis l'ordre : bande, pertinence, vraies classes d'abord, puis les demandes (au plus v_poids),
  -- puis le rang du moteur (inchange quand aucune place ne porte de demande).
  v_def := pg_temp.remplacer(v_def,
    $a$             'crit', r.x -> '_crit') ORDER BY r.rang), '[]'::jsonb)$a$,
    $a$             'crit', r.x -> '_crit',
             'ouvre_plus_vite', v_poids > 0 AND r.demandes > 0)
           ORDER BY CASE r.x ->> 'bande' WHEN 'conseille' THEN 1 ELSE 2 END, r.score DESC, (r.sorte = 'classe') DESC,
                    least(r.demandes, v_poids) DESC, r.rang), '[]'::jsonb)$a$,
    'cartes:ordre');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$cartes$;

-- ---------------------------------------------------------------------------
-- 3. Les cellules (VT-STOCK) : le comptage dem existe deja
-- ---------------------------------------------------------------------------
DO $cellules$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  v_taille integer;\nBEGIN\n',
    E'  v_taille integer;\n' ||
    E'  -- VT-DEMANDE-RANG (03/12/2026) : combien de demandes vivantes comptent au plus (0 : regle eteinte).\n' ||
    E'  v_poids integer := greatest(coalesce(public.app_config_int(''vitrine.poids_demandes'', 1), 1), 0);\n' ||
    E'BEGIN\n',
    'cellules:poids');
  v_def := pg_temp.remplacer(v_def,
    $a$           'demandes_vivantes', g.dn,$a$,
    $a$           'demandes_vivantes', g.dn,
           'ouvre_plus_vite', v_poids > 0 AND g.dn > 0,$a$,
    'cellules:booleen');
  v_def := pg_temp.remplacer(v_def,
    $a$ORDER BY g.communs DESC, g.ecart, g.n DESC, g.jours, g.h$a$,
    $a$ORDER BY g.communs DESC, g.ecart, least(g.dn, v_poids) DESC, g.n DESC, g.jours, g.h$a$,
    'cellules:ordre');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$cellules$;

-- ---------------------------------------------------------------------------
-- 4. La carte publique : un booleen de plus dans la liste blanche, jamais un nombre
-- ---------------------------------------------------------------------------
DO $projeter$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    $a$           'dernieres_places', coalesce((c.x ->> 'dernieres_places')::boolean, false),$a$,
    $a$           'dernieres_places', coalesce((c.x ->> 'dernieres_places')::boolean, false),
           -- VT-DEMANDE-RANG (03/12/2026) : "Ce creneau ouvre plus vite" ; un booleen, jamais un nombre de familles (R11).
           'ouvre_plus_vite', coalesce((c.x ->> 'ouvre_plus_vite')::boolean, false),$a$,
    'projeter:cle');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$projeter$;

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
  r record;
BEGIN
  -- Le reglage, seme (sa validation est rejouee par supabase/tests/scenarios_vt_demande_rang.sql).
  IF (SELECT c.value FROM public.app_config c WHERE c.key = 'vitrine.poids_demandes') IS DISTINCT FROM '1'::jsonb THEN
    RAISE EXCEPTION 'VT-DEMANDE-RANG : le reglage vitrine.poids_demandes n''est pas seme a 1';
  END IF;
  -- Les fonctions retouchees restent privees : aucun role de l'API ne les execute.
  FOREACH v_f IN ARRAY ARRAY[
    'private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure,
    'private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure,
    'private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure,
    'private.vitrine_reglages_valider()'::pg_catalog.regprocedure
  ] LOOP
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles x WHERE x.rolname = v_role)
         AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'VT-DEMANDE-RANG : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
    IF v_f <> 'private.vitrine_reglages_valider()'::pg_catalog.regprocedure
       AND NOT coalesce((SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""'] FROM pg_catalog.pg_proc p WHERE p.oid = v_f), false) THEN
      RAISE EXCEPTION 'VT-DEMANDE-RANG : % a perdu SECURITY DEFINER ou search_path', v_f;
    END IF;
  END LOOP;
  -- Les ancres ont pris.
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure),
                       'private.cy_demandes_par_jeton') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure),
                          'demandes_horaires_famille') > 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure),
                          'least(g.dn, v_poids) DESC') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure),
                          '''ouvre_plus_vite''') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_reglages_valider()'::pg_catalog.regprocedure),
                          'vitrine.poids_demandes') = 0 THEN
    RAISE EXCEPTION 'VT-DEMANDE-RANG : une retouche par ancre n''a pas pris';
  END IF;
  -- Les empreintes apres : exigees quand l'avant etait celui attendu.
  FOR r IN SELECT e.f, e.avant, e.apres, e.vu, pg_catalog.md5(p.prosrc) AS maintenant
             FROM vdr_empreintes e JOIN pg_catalog.pg_proc p ON p.oid = e.f LOOP
    IF r.vu = r.avant AND r.maintenant <> r.apres THEN
      RAISE EXCEPTION 'VT-DEMANDE-RANG : % md5 prosrc % au lieu de %', r.f, r.maintenant, r.apres;
    END IF;
    RAISE NOTICE 'VT-DEMANDE-RANG : % md5 prosrc apres = %', r.f, r.maintenant;
  END LOOP;
END
$postflight$;
