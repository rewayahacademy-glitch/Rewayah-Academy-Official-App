-- VT-STOCK-S (1/3, 01/12/2026) : la vitrine vend des places qui existent.
-- Contrat : docs/current/GESTION-CLASSES/VT-STOCK.md, section « Serveur » (branche claude/student-management-redesign-c8uhaq).
-- Directeur, 01/12/2026 : « il faut publier toutes les combinaisons possibles (35) ensuite tu actives le moteur de suggestion
-- qui va toujours afficher les bonnes classes aux familles par ordre de pertinence » ; « Tu vends des places qui existent ».
--
-- Ce que pose ce fichier (rien n'est allume ici : le reglage vitrine.source_cellules nait a faux ; la migration
-- 20261210205200 l'allume, seule) :
--   1. deux reglages valides par private.vitrine_reglages_valider (retouche par ancrage) et semes :
--        vitrine.source_cellules (booleen, faux)  et  vitrine.cellules_min_enseignants (entier de 1 a 100, 1) ;
--   2. private.vitrine_cellules(eleve, fuseau, voeu) : les cellules de l'eleve, en cartes INTERNES de meme forme que celles de
--      private.vitrine_cartes. Une cellule = un triplet de jours (3 parmi 7 : 35 ; groupe.seances_par_semaine jours) x une
--      heure de debut permise par la regle de nuit du moteur (D8 : private.moteur_nuit, reglages moteur.classes.nuit_enfant
--      et nuit_adulte, appliques chez la famille ; aucune heure inventee) x la langue de cours de l'eleve x son public (type,
--      tranche, genre). Duree : app_private.duree_seance_minutes (60 min enfants, 90 min adultes). Les enseignants de TOUTES
--      les cellules sont comptes par UN SEUL appel a private.of_nombres_cartes (OF-S4a : candidats prets a l'etape
--      verifications et recrutes) ; une cellule n'est gardee qu'avec au moins vitrine.cellules_min_enseignants enseignants.
--      Le jeton est celui des autres cartes : md5(type | langue | signature d'horaire du moteur), donc une cellule qui tombe
--      sur une classe ouverte ou un creneau publie porte LE MEME jeton et n'est pas ajoutee (une seule carte).
--      Classement : avec un voeu (celui de la vitrine, sinon la demande vivante du dossier) : jours communs (triplet identique,
--      puis deux, puis un), puis heure identique puis la plus proche, puis le nombre d'enseignants, puis l'ordre des jours,
--      puis l'heure. Sans voeu : le nombre d'enseignants, puis l'ordre des jours, puis l'heure ;
--   3. private.vitrine_completer(interne, eleve, fuseau, voeu) : reglage eteint, rend l'interne TEL QUEL ; allume, ajoute les
--      cellules APRES les cartes existantes (classes avec une place et creneaux publies restent en tete), sans doublon ;
--   4. private.vitrine_pour (retouche par ancrage) : la projection lit l'interne complete ; meme liste blanche de cles, meme
--      curseur, meme vitrine.cartes_max ;
--   5. public.choisir_carte_vitrine (retouche par ancrage) : le recalcul au clic complete aussi l'interne ; une carte de
--      cellule ecrit une demande `personnalisee` (jours et heures de la cellule chez la famille ; la direction place) :
--      c'est la source que lisent deja les regroupements, le suivi de la famille et l'ecran de la direction, donc aucun CHECK
--      a reecrire ; le journal garde la sorte de la carte (`sorte_carte` = cellule). Une cellule qui n'a plus assez
--      d'enseignants n'est plus dans l'interne : refus existant `carte_perimee`. Toutes les autres verifications (prealables,
--      dette, photo, une demande vivante par eleve, idempotence par p_cle, MIX-S1 par la porte du placement) sont inchangees.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--   * La carte publique n'expose pas `sorte` (liste blanche inchangee, pour que « eteint » ne change rien) : une cellule se
--     lit a son etat `place` sans `enseignant`, avec nb_enseignants.
--   * `cote` d'une cellule est nul (comme un creneau publie) : la classe a former n'existe pas encore.
--   * Rien n'est installe en production. Temps mesure sur Postgres 16 nu seulement (voir la PR).
-- FICHIER SANS EFFACEMENT (compte : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'private.of_nombres_cartes(uuid,jsonb)',
    'private.vitrine_pour(uuid,text,jsonb,text,integer)',
    'private.vitrine_cartes(uuid,text,jsonb)',
    'private.vitrine_projeter(jsonb,text,integer)',
    'private.vitrine_voeu_valide(jsonb)',
    'private.vitrine_reglages_valider()',
    'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)',
    'private.moteur_sujets(text,uuid[],uuid[])',
    'private.moteur_lundis()',
    'private.moteur_minutes_ref(date[],integer,integer,text)',
    'private.moteur_offsets(date[],text)',
    'private.moteur_nuit(integer[],integer[],integer[],integer[],integer[])',
    'private.moteur_plat(date[],integer[],integer[],text[])',
    'private.moteur_signature(integer[])',
    'private.moteur_s_plat(integer[],integer[],integer,numeric[])',
    'private.moteur_poids_saisons()',
    'private.moteur_reglage(text,jsonb)',
    'private.moteur_fuseau_valide(text)',
    'private.ge_est_officiel(uuid)',
    'private.mix_tranche_hors_limite(text)',
    'app_private.duree_seance_minutes(uuid,text)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'VT-STOCK : % est absente (installer d''abord VT-S1, OF-S4a et MIX-S1)', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.vitrine_cellules(uuid,text,jsonb)') IS NOT NULL
     OR pg_catalog.to_regprocedure('private.vitrine_completer(jsonb,uuid,text,jsonb)') IS NOT NULL THEN
    RAISE EXCEPTION 'VT-STOCK : deja installe';
  END IF;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure),
                       'MIXITE_ENFANTS_TRANCHE') = 0 THEN
    RAISE EXCEPTION 'VT-STOCK : installer d''abord MIX-S1 (20261210204100)';
  END IF;
  IF EXISTS (SELECT 1 FROM public.app_config c WHERE c.key IN ('vitrine.source_cellules', 'vitrine.cellules_min_enseignants')) THEN
    RAISE EXCEPTION 'VT-STOCK : un reglage de ce lot existe deja';
  END IF;
END
$preflight$;

-- Outils de retouche par ancrage (modele MIX-S1) : chaque ancre est trouvee exactement une fois, sinon arret.
CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, ''))) / pg_catalog.length(p_avant);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'VT-STOCK : ancre % trouvee % fois (une attendue)', p_nom, v_n;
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
-- 1. Les deux reglages : valides, puis semes (eteint ; au moins un enseignant)
-- ---------------------------------------------------------------------------
DO $reglages$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_reglages_valider()'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  ELSE\n    RAISE EXCEPTION ''reglage vitrine inconnu : %'', NEW.key USING ERRCODE = ''22023'';\n',
    E'  -- VT-STOCK (01/12/2026) : la source des cellules (allumee = moteur de suggestion actif) et leur seuil d''enseignants.\n' ||
    E'  ELSIF NEW.key = ''vitrine.source_cellules'' THEN\n' ||
    E'    IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM ''boolean'' THEN\n' ||
    E'      RAISE EXCEPTION ''reglage % : un booleen est attendu'', NEW.key USING ERRCODE = ''22023'';\n' ||
    E'    END IF;\n' ||
    E'  ELSIF NEW.key = ''vitrine.cellules_min_enseignants'' THEN\n' ||
    E'    -- Jamais zero : une cellule sans enseignant ne se vend pas.\n' ||
    E'    IF pg_catalog.jsonb_typeof(NEW.value) IS DISTINCT FROM ''number''\n' ||
    E'       OR (NEW.value #>> ''{}'') !~ ''^[0-9]{1,3}$''\n' ||
    E'       OR (NEW.value #>> ''{}'')::integer NOT BETWEEN 1 AND 100 THEN\n' ||
    E'      RAISE EXCEPTION ''reglage % : un entier de 1 a 100 est attendu'', NEW.key USING ERRCODE = ''22023'';\n' ||
    E'    END IF;\n' ||
    E'  ELSE\n    RAISE EXCEPTION ''reglage vitrine inconnu : %'', NEW.key USING ERRCODE = ''22023'';\n',
    'reglages:valider');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$reglages$;

INSERT INTO public.app_config (key, value) VALUES
  ('vitrine.source_cellules', 'false'::jsonb),
  ('vitrine.cellules_min_enseignants', '1'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Les cellules d'un eleve : cartes internes, classees, comptees en un seul appel
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.vitrine_cellules(p_eleve uuid, p_fuseau text, p_voeu jsonb)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_s private.moteur_sujet_t;
  v_fz text;
  v_k integer := public.app_config_int('groupe.seances_par_semaine', 3);
  v_min integer := greatest(coalesce(public.app_config_int('vitrine.cellules_min_enseignants', 1), 1), 1);
  v_l date[] := private.moteur_lundis();
  v_duree integer;
  v_off integer[];
  v_nuit integer[];
  v_voeu jsonb;
  v_vfz text;
  v_vj integer[];
  v_vh integer[];
  v_voeu_m integer[];
  v_tol integer := (private.moteur_reglage('moteur.horaire.tolerance_minutes') #>> '{}')::integer;
  v_wsais numeric[] := private.moteur_poids_saisons();
  v_wh numeric := (private.moteur_reglage('moteur.classes.poids') ->> 'horaire')::numeric;
  v_res jsonb;
BEGIN
  SELECT s.* INTO v_s FROM private.moteur_sujets('ids', ARRAY[p_eleve], '{}'::uuid[]) s;
  IF NOT FOUND THEN
    RETURN '[]'::jsonb;
  END IF;
  v_fz := coalesce(private.moteur_fuseau_valide(p_fuseau), v_s.fuseau);
  -- Les memes portes que private.vitrine_cartes (eleve officiel, sans classe, fuseau connu), plus ce qu'il faut pour compter :
  -- langue, genre et tranche connus, dossier coherent. Sinon, aucune cellule (jamais un nombre faux).
  IF v_fz IS NULL OR v_s.classe_actuelle IS NOT NULL OR v_s.langue IS NULL OR v_s.genre IS NULL OR v_s.cohorte IS NULL
     OR coalesce(v_s.incoherent, true) OR v_s.type_public IS NULL OR v_s.type_public NOT IN ('enfant', 'adulte')
     OR v_k IS NULL OR v_k NOT BETWEEN 1 AND 7
     OR NOT coalesce(private.ge_est_officiel(p_eleve), false) THEN
    RETURN '[]'::jsonb;
  END IF;
  v_duree := app_private.duree_seance_minutes(NULL, v_s.type_public);
  v_off := private.moteur_offsets(v_l, v_fz);
  v_nuit := ARRAY(SELECT x::integer FROM pg_catalog.jsonb_array_elements_text(private.moteur_reglage(
              CASE v_s.type_public WHEN 'enfant' THEN 'moteur.classes.nuit_enfant' ELSE 'moteur.classes.nuit_adulte' END)) x);

  -- Le voeu : celui de la vitrine (simule), sinon la demande vivante du dossier (meme choix que le coeur du classement).
  v_voeu := private.vitrine_voeu_valide(p_voeu);
  IF v_voeu IS NOT NULL THEN
    v_vfz := coalesce(v_voeu ->> 'fuseau', v_fz);
  ELSIF v_s.voeu_mode = 'demande' AND pg_catalog.jsonb_typeof(v_s.voeu_creneaux) = 'array'
        AND pg_catalog.jsonb_array_length(v_s.voeu_creneaux) > 0 THEN
    v_voeu := pg_catalog.jsonb_build_object('creneaux', v_s.voeu_creneaux);
    v_vfz := coalesce(v_s.fuseau, v_fz);
  END IF;
  IF v_voeu IS NOT NULL THEN
    -- Jours et heures du voeu, chez la famille (premiere semaine de reference) : pour les jours communs et l'ecart d'heure.
    SELECT pg_catalog.array_agg(DISTINCT extract(isodow FROM z.l)::integer), pg_catalog.array_agg(DISTINCT extract(hour FROM z.l)::integer)
      INTO v_vj, v_vh
      FROM (SELECT ((v_l[1] + ((c.x ->> 'jour')::integer - 1)) + pg_catalog.make_interval(hours => (c.x ->> 'heure')::integer))
                   AT TIME ZONE v_vfz AT TIME ZONE v_fz AS l
              FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') c(x)) z;
    -- Le voeu a plat (minutes UTC aux quatre semaines), comme private.moteur_classer : pour la raison horaire de la carte.
    SELECT private.moteur_plat(v_l, pg_catalog.array_agg((c.x ->> 'jour')::integer ORDER BY c.o),
                               pg_catalog.array_agg((c.x ->> 'heure')::integer ORDER BY c.o),
                               pg_catalog.array_agg(v_vfz ORDER BY c.o))
      INTO v_voeu_m
      FROM pg_catalog.jsonb_array_elements(v_voeu -> 'creneaux') WITH ORDINALITY c(x, o);
  END IF;

  WITH
  -- Chaque (jour, heure) chez la famille, aux quatre semaines de reference ; la regle de nuit du moteur, seance par seance.
  dh AS MATERIALIZED (
    SELECT d.d, h.h, private.moteur_minutes_ref(v_l, d.d, h.h, v_fz) AS m
      FROM pg_catalog.generate_series(1, 7) d(d) CROSS JOIN pg_catalog.generate_series(0, 23) h(h)
  ),
  jour_ok AS MATERIALIZED (
    SELECT dh.d, dh.h, dh.m FROM dh
     WHERE private.moteur_nuit(ARRAY[dh.d], ARRAY[dh.h], dh.m, v_off, v_nuit) IS NULL
  ),
  -- Les combinaisons de v_k jours parmi 7 (35 pour trois jours), par masque de bits.
  tr AS (
    SELECT ARRAY(SELECT b + 1 FROM pg_catalog.generate_series(0, 6) b WHERE (t.n >> b) & 1 = 1 ORDER BY b) AS jours
      FROM pg_catalog.generate_series(1, 127) t(n)
  ),
  -- Les minutes a plat d'une cellule (seance par seance, puis semaine par semaine), en une jointure.
  brut AS (
    SELECT tr.jours, jour_ok.h, pg_catalog.array_agg(w.v ORDER BY u.o, w.o) AS m
      FROM tr
      CROSS JOIN LATERAL pg_catalog.unnest(tr.jours) WITH ORDINALITY u(j, o)
      JOIN jour_ok ON jour_ok.d = u.j
      CROSS JOIN LATERAL pg_catalog.unnest(jour_ok.m) WITH ORDINALITY w(v, o)
     WHERE pg_catalog.cardinality(tr.jours) = v_k
     GROUP BY tr.jours, jour_ok.h
  ),
  -- Une cellule n'existe que si ses v_k seances passent la regle de nuit. Jeton : celui des autres cartes (type|langue|signature).
  cel AS MATERIALIZED (
    SELECT DISTINCT ON (q.jeton) q.*
      FROM (SELECT b.jours, b.h, b.m,
                   pg_catalog.md5(v_s.type_public || '|' || v_s.langue || '|' || private.moteur_signature(b.m)) AS jeton,
                   (SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j.j, 'heure', b.h, 'duree', v_duree, 'fuseau', v_fz)
                                                ORDER BY j.j)
                      FROM pg_catalog.unnest(b.jours) j(j)) AS cren
              FROM brut b
             WHERE pg_catalog.cardinality(b.m) = 4 * v_k) q
     ORDER BY q.jeton, q.jours, q.h
  ),
  -- UN SEUL appel, en ensembles, pour toutes les cellules (OF-S4a) ; sa reponse est depliee une fois en lignes.
  nb AS MATERIALIZED (
    SELECT x.key AS jeton, (x.value ->> 'nb_enseignants')::integer AS n, (x.value ->> 'nb_langues')::integer AS nl,
           x.value -> 'langues' AS ls
      FROM pg_catalog.jsonb_each(private.of_nombres_cartes(p_eleve,
             (SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
                       'jeton', c.jeton, 'langue', v_s.langue, 'groupe', NULL, 'creneaux', c.cren)), '[]'::jsonb)
                FROM cel c))) x
  ),
  garde AS (
    SELECT c.*, nb.n, nb.nl, nb.ls,
           coalesce((SELECT pg_catalog.count(*)::integer FROM pg_catalog.unnest(c.jours) j WHERE j = ANY (v_vj)), 0) AS communs,
           coalesce((SELECT pg_catalog.min(pg_catalog.abs(c.h - x)) FROM pg_catalog.unnest(v_vh) x), 0) AS ecart
      FROM cel c JOIN nb ON nb.jeton = c.jeton
     WHERE nb.n >= v_min
  )
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'jeton', g.jeton,
           'rang', NULL,
           'bande', CASE WHEN g.jours = v_vj AND g.ecart = 0 THEN 'conseille' ELSE 'possible' END,
           'sorte', 'cellule',
           'groupe', NULL,
           'offre', NULL,
           'etat', 'place',
           'conseillee', coalesce(g.jours = v_vj AND g.ecart = 0, false),
           'langue', v_s.langue,
           'type_public', v_s.type_public,
           'cote', NULL,
           'titre_public', NULL,
           'source_creneaux', g.cren,
           'crit', coalesce((
             SELECT pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
                      'critere', 'horaire', 'etat', 'connu', 'note', s.s[1], 'poids', v_wh,
                      'code', CASE WHEN pg_catalog.round(s.s[1], 4) >= 1 THEN 'HORAIRE_IDENTIQUE'
                                   WHEN s.s[1] >= 0.5 THEN 'HORAIRE_PROCHE' ELSE 'HORAIRE_ELOIGNE' END,
                      'valeurs', '{}'::jsonb))
               FROM (SELECT private.moteur_s_plat(v_voeu_m, g.m, v_tol, v_wsais) AS s) s
              WHERE pg_catalog.cardinality(v_voeu_m) > 0 AND s.s IS NOT NULL), '[]'::jsonb),
           'nb_enseignants', g.n,
           'nb_langues', g.nl,
           'langues', g.ls)
         ORDER BY g.communs DESC, g.ecart, g.n DESC, g.jours, g.h), '[]'::jsonb)
    INTO v_res
    FROM garde g;
  RETURN v_res;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Completer l'interne de la vitrine (reglage eteint : rien ne change)
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.vitrine_completer(p_interne jsonb, p_eleve uuid, p_fuseau text, p_voeu jsonb)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_on boolean := coalesce((SELECT (c.value #>> '{}')::boolean FROM public.app_config c WHERE c.key = 'vitrine.source_cellules'), false);
  v_cartes jsonb;
  v_rang integer;
  v_cel jsonb;
BEGIN
  IF NOT v_on OR p_interne IS NULL OR pg_catalog.jsonb_typeof(p_interne -> 'cartes') IS DISTINCT FROM 'array' THEN
    RETURN p_interne;
  END IF;
  v_cartes := p_interne -> 'cartes';
  SELECT coalesce(pg_catalog.max((e.x ->> 'rang')::integer), 0) INTO v_rang FROM pg_catalog.jsonb_array_elements(v_cartes) e(x);
  -- Les cellules viennent APRES les cartes existantes ; une cellule qui porte le jeton d'une carte existante (meme type,
  -- meme langue, meme horaire) n'est pas ajoutee : la classe ou le creneau publie reste la seule carte.
  SELECT coalesce(pg_catalog.jsonb_agg(c.x || pg_catalog.jsonb_build_object('rang', v_rang + c.r) ORDER BY c.r), '[]'::jsonb)
    INTO v_cel
    FROM (SELECT e.x, pg_catalog.row_number() OVER (ORDER BY e.o) AS r
            FROM pg_catalog.jsonb_array_elements(private.vitrine_cellules(p_eleve, p_fuseau, p_voeu)) WITH ORDINALITY e(x, o)
           WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_cartes) k(x) WHERE k.x ->> 'jeton' = e.x ->> 'jeton')) c;
  IF pg_catalog.jsonb_array_length(v_cel) = 0 THEN
    RETURN p_interne;
  END IF;
  RETURN pg_catalog.jsonb_set(p_interne, '{cartes}', v_cartes || v_cel);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. private.vitrine_pour : la projection lit l'interne complete
-- ---------------------------------------------------------------------------
DO $pour$
DECLARE
  v_f pg_catalog.regprocedure := 'private.vitrine_pour(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    'RETURN private.vitrine_projeter(private.vitrine_cartes(p_eleve, p_fuseau, p_voeu), p_curseur, least(p_taille, v_max));',
    E'-- VT-STOCK (01/12/2026) : reglage vitrine.source_cellules allume, les cellules completent les cartes (eteint : identique).\n' ||
    E'  RETURN private.vitrine_projeter(\n' ||
    E'           private.vitrine_completer(private.vitrine_cartes(p_eleve, p_fuseau, p_voeu), p_eleve, p_fuseau, p_voeu),\n' ||
    E'           p_curseur, least(p_taille, v_max));',
    'pour:projeter');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$pour$;

-- ---------------------------------------------------------------------------
-- 5. public.choisir_carte_vitrine : le recalcul au clic connait les cellules
-- ---------------------------------------------------------------------------
DO $choisir$
DECLARE
  v_f pg_catalog.regprocedure := 'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::pg_catalog.regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
    E'  v_int := private.vitrine_cartes(p_eleve_id, p_fuseau, CASE WHEN v_perso THEN NULL ELSE v_voeu END);\n',
    E'  v_int := private.vitrine_cartes(p_eleve_id, p_fuseau, CASE WHEN v_perso THEN NULL ELSE v_voeu END);\n' ||
    E'  -- VT-STOCK (01/12/2026) : les cellules sont recalculees au clic comme les autres cartes (reglage eteint : rien ne change).\n' ||
    E'  IF NOT v_perso THEN\n' ||
    E'    v_int := private.vitrine_completer(v_int, p_eleve_id, p_fuseau, v_voeu);\n' ||
    E'  END IF;\n',
    'choisir:recalcul');
  v_def := pg_temp.remplacer(v_def,
    E'    ELSE\n      v_offre := (v_carte ->> ''offre'')::uuid;\n      v_source := ''offre'';\n    END IF;\n',
    E'    ELSIF v_carte ->> ''sorte'' = ''cellule'' THEN\n' ||
    E'      -- VT-STOCK : une cellule (au moins vitrine.cellules_min_enseignants enseignants a cet instant) devient une demande\n' ||
    E'      -- personnalisee, jours et heures de la cellule chez la famille ; la direction place (placement direct eteint).\n' ||
    E'      v_source := ''personnalisee'';\n' ||
    E'    ELSE\n      v_offre := (v_carte ->> ''offre'')::uuid;\n      v_source := ''offre'';\n    END IF;\n',
    'choisir:cellule');
  v_def := pg_temp.remplacer(v_def,
    E'''etat_carte'', v_carte ->> ''etat'', ',
    E'''etat_carte'', v_carte ->> ''etat'', ''sorte_carte'', v_carte ->> ''sorte'', ',
    'choisir:journal');
  EXECUTE v_def;
  PERFORM pg_temp.empreinte(v_f);
END
$choisir$;

-- ---------------------------------------------------------------------------
-- 6. Droits, attributs, commentaires, et la preuve que tout est en place
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.vitrine_cellules(uuid,text,jsonb)', 'private.vitrine_completer(jsonb,uuid,text,jsonb)']::pg_catalog.regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM agent_ro', v_f);
    END IF;
  END LOOP;
END
$droits$;

COMMENT ON FUNCTION private.vitrine_cellules(uuid, text, jsonb) IS
  'VT-STOCK: guard_type=PRIVATE_HELPER; les cellules de la vitrine (triplet de jours x heure permise x langue x public) comptees par un seul appel a of_nombres_cartes, classees par pertinence ; lecture seule ; date=2026-12-01.';
COMMENT ON FUNCTION private.vitrine_completer(jsonb, uuid, text, jsonb) IS
  'VT-STOCK: guard_type=PRIVATE_HELPER; ajoute les cellules apres les cartes existantes, sans doublon, si vitrine.source_cellules est allume ; sinon rend l''interne tel quel ; lecture seule ; date=2026-12-01.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY['private.vitrine_cellules(uuid,text,jsonb)', 'private.vitrine_completer(jsonb,uuid,text,jsonb)']::pg_catalog.regprocedure[] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.prosecdef AND p.provolatile = 's'
                     AND p.proowner = 'postgres'::pg_catalog.regrole AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'VT-STOCK : % mal formee', v_f;
    END IF;
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role'] LOOP
      IF pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'VT-STOCK : % peut executer %', v_role, v_f;
      END IF;
    END LOOP;
  END LOOP;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_pour(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure), 'vitrine_completer') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::pg_catalog.regprocedure), 'vitrine_completer') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::pg_catalog.regprocedure), '''cellule''') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.vitrine_reglages_valider()'::pg_catalog.regprocedure), 'vitrine.source_cellules') = 0 THEN
    RAISE EXCEPTION 'VT-STOCK : une retouche par ancrage manque';
  END IF;
  v_f := 'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::pg_catalog.regprocedure;
  IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.vitrine_pour(uuid,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'VT-STOCK : les droits des portes de la vitrine ont change';
  END IF;
  IF (SELECT c.value FROM public.app_config c WHERE c.key = 'vitrine.source_cellules') IS DISTINCT FROM 'false'::jsonb
     OR (SELECT c.value FROM public.app_config c WHERE c.key = 'vitrine.cellules_min_enseignants') IS DISTINCT FROM '1'::jsonb THEN
    RAISE EXCEPTION 'VT-STOCK : les reglages ne sont pas semes comme attendu (eteint, 1)';
  END IF;
END
$postflight$;
