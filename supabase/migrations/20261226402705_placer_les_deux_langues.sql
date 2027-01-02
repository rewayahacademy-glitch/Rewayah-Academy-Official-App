-- PLACER UN ELEVE, SES DEUX LANGUES (directeur, 02/01/2027 : « presque tous nos élèves sont avec un prof à travers leur langue de
-- secours, leur deuxième langue, pas leur première langue »). La regle : docs/current/DECISION-LANGUES-PLACEMENT-2027-01-02.md.
--   . la deuxieme langue est une langue de l'eleve comme la premiere : un enseignant qui parle l'une OU l'autre peut lui enseigner,
--     une classe dans l'une OU l'autre peut le recevoir ; la premiere passe devant a disponibilite egale ;
--   . la classe prend la langue qui relie vraiment l'eleve et l'enseignant ;
--   . une seule lecture : student_profiles.langue_cours, puis ce que la famille a repondu (candidature_apprenants.langue_secours)
--     ou ce que la direction a note (student_profiles.langue_secours, nouvelle colonne, qui prime) ;
--   . l'arabe ne sert que si la famille l'a demande ;
--   . le moteur : une classe dans la deuxieme langue est conseillee exactement quand la meme classe dans la premiere le serait ; elle
--     passe apres, a qualite egale ; la famille la voit, apres celles de sa premiere langue et marquee comme telle.
-- Les fonctions existantes sont retouchees PAR ANCRAGE (methode de 20261213352000) : une ancre absente arrete tout, rien n'est ecrit.
-- 0 effacement, rejouable. Entre 20261226402700 et 20261226402710.
SET LOCAL lock_timeout = '5s';

-- 'aucune' : la famille a dit n'en avoir pas. NULL : on ne sait pas, et l'ecran le dit.
ALTER TABLE public.student_profiles ADD COLUMN IF NOT EXISTS langue_secours text;
COMMENT ON COLUMN public.student_profiles.langue_secours IS 'La deuxieme langue notee par la direction (code de langues_cours, ou aucune) ; NULL : celle de candidature_apprenants.';

CREATE OR REPLACE FUNCTION private.eleve_langue_secours(p_eleve uuid)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce(sp.langue_secours, (SELECT a.langue_secours FROM public.candidature_apprenants a
           WHERE a.profil_eleve_id = sp.profile_id AND a.retire_le IS NULL ORDER BY a.cree_le DESC, a.id LIMIT 1))
    FROM public.student_profiles sp WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL $$;

-- L'arabe a-t-il ete demande : par la famille a l'inscription, ou pose par la direction dans une correction.
CREATE OR REPLACE FUNCTION private.pla_arabe_demande(p_eleve uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT coalesce(private.eleve_langue_secours(p_eleve) = 'ar', false)
      OR EXISTS (SELECT 1 FROM public.candidature_apprenants a WHERE a.profil_eleve_id = p_eleve AND a.retire_le IS NULL AND 'ar' IN (a.langue_code, a.langue_demandee))
      OR EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.cible_type = 'eleve' AND j.cible_id = p_eleve AND j.geste = 'corriger_langue_cours' AND j.issue = 'fait' AND (j.details ->> 'apres' = 'ar' OR (j.code = 'deja_fait' AND private.eleve_langue_cours(p_eleve) = 'ar'))) $$;

-- Les langues d'un eleve, dans l'ordre : sa premiere, sa deuxieme ; celle du creneau que sa famille a choisi passe devant.
CREATE OR REPLACE FUNCTION private.pla_langues(p_eleve uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH lu AS (
    SELECT nullif(private.eleve_langue_cours(p_eleve), r.sans) AS l1, private.eleve_langue_secours(p_eleve) AS l2,
           nullif((SELECT d.langue_code FROM public.demandes_horaires_famille d WHERE d.eleve_id = p_eleve AND d.etat = 'envoyee' ORDER BY d.created_at DESC LIMIT 1), r.sans) AS dem
      -- L'arabe que personne n'a demande ne compte pas : la langue du creneau choisi dit alors la premiere.
      FROM (SELECT CASE WHEN NOT private.pla_arabe_demande(p_eleve) THEN 'ar' END AS sans) r
  ), sur AS (
    SELECT (SELECT c.code FROM public.langues_cours c WHERE c.actif AND c.code = coalesce(lu.l1, lu.dem)) AS un,
           (SELECT c.code FROM public.langues_cours c WHERE c.actif AND c.code = lu.l2 AND c.code IS DISTINCT FROM coalesce(lu.l1, lu.dem)) AS deux, lu.l2, lu.dem FROM lu
  )
  SELECT pg_catalog.jsonb_build_object('premiere', s.un, 'deuxieme', s.deux, 'deuxieme_connue', s.l2 IS NOT NULL,
           -- Ce que la famille a ecrit a cote de la liste, mot pour mot : la direction seule le lit.
           'langue_autre', (SELECT a.langue_autre FROM public.candidature_apprenants a WHERE a.profil_eleve_id = p_eleve AND a.retire_le IS NULL ORDER BY a.cree_le DESC, a.id LIMIT 1),
           -- A qui la demander : l'ecran porte le geste.
           'a_demander', CASE WHEN s.l2 IS NULL THEN pg_catalog.jsonb_build_array(p_eleve) ELSE '[]'::jsonb END,
           'langues', coalesce((SELECT pg_catalog.jsonb_agg(q.l ORDER BY (q.l = s.dem) DESC NULLS LAST, q.n) FROM (VALUES (s.un, 1), (s.deux, 2)) q(l, n) WHERE q.l IS NOT NULL), '[]'::jsonb))
    FROM sur s $$;

-- Les langues d'une classe qui attend son enseignant : la sienne, puis celles que TOUS ses eleves comprennent.
CREATE OR REPLACE FUNCTION private.pla_langues_classe(p_classe uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH m AS (
    SELECT private.pla_langues(x.student_id) AS l FROM public.groupe_membres x WHERE x.groupe_id = p_classe AND x.left_at IS NULL
  ), communes AS (
    SELECT c.code, (SELECT pg_catalog.count(*) FROM m WHERE m.l ->> 'premiere' = c.code) AS n FROM public.langues_cours c
     WHERE c.actif AND EXISTS (SELECT 1 FROM m) AND NOT EXISTS (SELECT 1 FROM m WHERE NOT (m.l -> 'langues') ? c.code)
  )
  SELECT pg_catalog.jsonb_build_object('premiere', g.langue_code, 'deuxieme', NULL,
           'deuxieme_connue', NOT EXISTS (SELECT 1 FROM m WHERE NOT (m.l ->> 'deuxieme_connue')::boolean),
           'a_demander', (SELECT coalesce(pg_catalog.jsonb_agg(z.e), '[]'::jsonb) FROM m CROSS JOIN LATERAL pg_catalog.jsonb_array_elements(m.l -> 'a_demander') z(e)),
           'langues', (SELECT coalesce(pg_catalog.jsonb_agg(q.code ORDER BY q.rang, q.n DESC, q.code), '[]'::jsonb) FROM (
               SELECT g.langue_code AS code, 0 AS rang, 0::bigint AS n WHERE g.langue_code IS NOT NULL
               UNION ALL SELECT k.code, 1, k.n FROM communes k WHERE k.code IS DISTINCT FROM g.langue_code) q))
    FROM public.groupes g WHERE g.id = p_classe $$;

-- Ce cours serait-il dans la deuxieme langue de l'eleve (ou de l'un des eleves de la classe) ? Dit partout en clair.
CREATE OR REPLACE FUNCTION private.pla_est_seconde(p_eleve uuid, p_classe uuid, p_langue text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT EXISTS (SELECT 1 FROM (SELECT p_eleve AS e UNION SELECT m.student_id FROM public.groupe_membres m WHERE m.groupe_id = p_classe AND m.left_at IS NULL) q
        CROSS JOIN LATERAL private.pla_langues(q.e) l WHERE l ->> 'deuxieme' = p_langue AND l ->> 'premiere' IS DISTINCT FROM p_langue) $$;

-- Le voeu, dans la langue qui relie l'eleve et cet enseignant ; code langue_non_enseignee s'il n'en parle aucune.
CREATE OR REPLACE FUNCTION private.pla_avec_langue(p_eleve uuid, p_v jsonb, p_enseignant uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_l text;
BEGIN
  IF pg_catalog.jsonb_array_length(p_v -> 'langues') = 0 THEN RETURN p_v; END IF;
  SELECT x.l INTO v_l FROM pg_catalog.jsonb_array_elements_text(p_v -> 'langues') WITH ORDINALITY x(l, n)
    JOIN public.teacher_profiles t ON t.profile_id = p_enseignant AND x.l = ANY (t.languages) ORDER BY x.n LIMIT 1;
  IF v_l IS NULL THEN RETURN p_v || '{"code":"langue_non_enseignee"}'::jsonb; END IF;
  RETURN p_v || pg_catalog.jsonb_build_object('langue', v_l, 'seconde', private.pla_est_seconde(p_eleve, (p_v ->> 'classe')::uuid, v_l));
END $$;
REVOKE ALL ON FUNCTION private.eleve_langue_secours(uuid), private.pla_arabe_demande(uuid), private.pla_langues(uuid), private.pla_langues_classe(uuid), private.pla_est_seconde(uuid, uuid, text),
  private.pla_avec_langue(uuid, jsonb, uuid) FROM PUBLIC, anon, authenticated;

-- La direction note la deuxieme langue d'un eleve, quand la famille l'a dite de vive voix.
INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('noter_langue_secours', 'comptes.corriger', 'comptes', 'Noter la deuxieme langue d''un eleve, ou qu''il n''en a pas',
   '[{"nom":"p_eleve","type":"uuid"},{"nom":"p_langue","type":"text","sens":"code de langues_cours, ou aucune"},{"nom":"p_motif","type":"text"},{"nom":"p_cle","type":"uuid"}]', false, 'jamais', 'PLACER-UN-ELEVE')
ON CONFLICT (nom) DO NOTHING;
CREATE OR REPLACE FUNCTION public.noter_langue_secours(p_eleve uuid, p_langue text, p_motif text, p_cle uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_g constant text := 'noter_langue_secours'; v_o jsonb; v_avant text; v_foyer uuid;
BEGIN
  v_o := private.ge_ouvrir(v_g, p_cle, pg_catalog.jsonb_build_object('eleve', p_eleve, 'langue', p_langue), p_motif, false);
  IF v_o ? 'rejoue' OR v_o ? 'refus' THEN RETURN coalesce(v_o -> 'rejoue', v_o -> 'refus'); END IF;
  v_foyer := private.ge_foyer_de(p_eleve);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve));
  PERFORM private.ge_verrouiller('eleve', p_eleve);
  SELECT private.eleve_langue_secours(s.profile_id) INTO v_avant FROM public.student_profiles s WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN RETURN private.ge_refuser(v_g, v_o, 'introuvable', '{}'::jsonb, 'eleve', p_eleve); END IF;
  IF p_langue IS NULL OR NOT (p_langue = 'aucune' OR EXISTS (SELECT 1 FROM public.langues_cours l WHERE l.code = p_langue AND l.actif)) THEN
    RETURN private.ge_refuser(v_g, v_o, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'p_langue'), 'eleve', p_eleve);
  ELSIF p_langue = private.eleve_langue_cours(p_eleve) THEN
    RETURN private.ge_refuser(v_g, v_o, 'meme_langue', '{}'::jsonb, 'eleve', p_eleve);
  END IF;
  UPDATE public.student_profiles s SET langue_secours = p_langue WHERE s.profile_id = p_eleve AND s.deleted_at IS NULL;
  RETURN private.ge_conclure(v_g, p_cle, v_o, 'fait', '{}'::jsonb, pg_catalog.jsonb_build_object('eleve', p_eleve, 'langue', p_langue), 'eleve', p_eleve, v_foyer,
    v_o ->> 'motif', pg_catalog.jsonb_build_object('avant', v_avant, 'apres', p_langue));
END $$;
REVOKE ALL ON FUNCTION public.noter_langue_secours(uuid, text, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.noter_langue_secours(uuid, text, text, uuid) TO authenticated;

CREATE OR REPLACE FUNCTION pg_temp.ancrer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text LANGUAGE plpgsql AS $f$
DECLARE v_n integer := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, ''))) / pg_catalog.length(p_avant);
BEGIN
  IF v_n <> 1 THEN RAISE EXCEPTION 'LANGUES : ancre % trouvee % fois', p_nom, v_n; END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END $f$;
-- Une fonction deja retouchee (marque LANGUES-2027) ne l'est pas deux fois.
DO $ancres$
DECLARE d text;
BEGIN
  d := pg_catalog.pg_get_functiondef('private.moteur_sujets(text,uuid[],uuid[])'::pg_catalog.regprocedure);
  IF pg_catalog.strpos(d, 'LANGUES-2027') = 0 THEN
    d := pg_temp.ancrer(d, 'sec.s AS lang_sec,', 'nullif(coalesce(sp.langue_secours, sec.s), ''aucune'') AS lang_sec, -- LANGUES-2027 : notee par la direction, sinon dite a l''inscription'||E'\n', 'sujets');
    EXECUTE d;
  END IF;

  -- Le moteur : la deuxieme langue garde sa note (elle passe apres), mais n'empeche plus de conseiller.
  d := pg_catalog.pg_get_functiondef('private.moteur_classer(uuid,uuid,text,jsonb)'::pg_catalog.regprocedure);
  IF pg_catalog.strpos(d, 'LANGUES-2027') = 0 THEN
    d := pg_temp.ancrer(d, '  v_form record;', '  v_form record; v_elig jsonb;', 'moteur declare');
    d := pg_temp.ancrer(d, '    v_res := private.moteur_score(v_crit, v_neutre);', '    v_res := private.moteur_score(v_crit, v_neutre);
    -- LANGUES-2027 : conseillee quand la meme classe dans la premiere langue le serait.
    v_elig := CASE WHEN v_resv @> ''[{"code":"LANGUE_DE_SECOURS"}]''::jsonb THEN private.moteur_score((SELECT pg_catalog.jsonb_agg(CASE WHEN k.c ->> ''critere'' = ''langue'' THEN k.c || ''{"note":1}''::jsonb ELSE k.c END)
                FROM pg_catalog.jsonb_array_elements(v_crit) k(c)), v_neutre) ELSE v_res END;', 'moteur score');
    d := pg_temp.ancrer(d, '(v_res ->> ''score'')::numeric >= v_seuil', '(v_elig ->> ''score'')::numeric >= v_seuil', 'moteur seuil');
    d := pg_temp.ancrer(d, 'AND (v_res ->> ''completude'')::numeric >= v_cmin AND pg_catalog.jsonb_array_length(v_resv) = 0,',
      'AND (v_res ->> ''completude'')::numeric >= v_cmin AND NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_resv) z(r) WHERE z.r ->> ''code'' <> ''LANGUE_DE_SECOURS''),', 'moteur reserve');
    EXECUTE d;
  END IF;

  -- Ce que la famille voit : sa premiere langue, puis sa deuxieme, marquee.
  d := pg_catalog.pg_get_functiondef('private.vitrine_cartes(uuid,text,jsonb)'::pg_catalog.regprocedure);
  IF pg_catalog.strpos(d, 'LANGUES-2027') = 0 THEN
    d := pg_temp.ancrer(d, '      SELECT a.langue_secours INTO v_secours
        FROM public.candidature_apprenants a
        JOIN public.langues_cours lc ON lc.code = a.langue_secours AND lc.actif
       WHERE a.profil_eleve_id = p_eleve AND a.retire_le IS NULL AND a.langue_secours <> v_s.langue
       ORDER BY a.cree_le DESC, a.id
       LIMIT 1;', '      -- LANGUES-2027 : la lecture unique de la deuxieme langue.
      SELECT lc.code INTO v_secours FROM public.langues_cours lc WHERE lc.actif AND lc.code = private.eleve_langue_secours(p_eleve) AND lc.code <> v_s.langue;', 'vitrine lecture');
    d := pg_temp.ancrer(d, 'SELECT e.x AS x, false AS secours FROM', 'SELECT e.x AS x, coalesce(e.x -> ''classe'' ->> ''langue_code'' = v_secours, false) AS secours FROM', 'vitrine marque');
    d := pg_temp.ancrer(d, 'ORDER BY CASE r.x ->> ''bande'' WHEN', 'ORDER BY r.secours, CASE r.x ->> ''bande'' WHEN', 'vitrine ordre');
    EXECUTE d;
  END IF;
  d := pg_catalog.pg_get_functiondef('private.vitrine_projeter(jsonb,text,integer)'::pg_catalog.regprocedure);
  IF pg_catalog.strpos(d, '''langue_secours''') = 0 THEN
    d := pg_temp.ancrer(d, '           ''langue'', c.x ->> ''langue'',', '           ''langue'', c.x ->> ''langue'', ''langue_secours'', coalesce((c.x ->> ''langue_secours'')::boolean, false),', 'vitrine projection');
    EXECUTE d;
  END IF;

  -- Les heures ou un enseignant est libre : comptees aussi dans la deuxieme langue, apres celles de la premiere.
  IF pg_catalog.to_regprocedure('private.vitrine_cellules_langue(uuid,text,jsonb,text)') IS NULL THEN
    d := pg_catalog.pg_get_functiondef('private.vitrine_cellules(uuid,text,jsonb)'::pg_catalog.regprocedure);
    d := pg_temp.ancrer(d, 'FUNCTION private.vitrine_cellules(p_eleve uuid, p_fuseau text, p_voeu jsonb)', 'FUNCTION private.vitrine_cellules_langue(p_eleve uuid, p_fuseau text, p_voeu jsonb, p_langue text)', 'cellules nom');
    d := pg_temp.ancrer(d, '  v_fz := coalesce(private.moteur_fuseau_valide(p_fuseau), v_s.fuseau);', '  v_s.langue := coalesce(p_langue, v_s.langue);
  v_fz := coalesce(private.moteur_fuseau_valide(p_fuseau), v_s.fuseau);', 'cellules langue');
    EXECUTE d;
    REVOKE ALL ON FUNCTION private.vitrine_cellules_langue(uuid, text, jsonb, text) FROM PUBLIC, anon, authenticated;
  END IF;

  -- La valeur de depart du reglage suit la decision.
  d := pg_catalog.pg_get_functiondef('private.moteur_defauts()'::pg_catalog.regprocedure);
  IF pg_catalog.strpos(d, '"moteur.classes.langue_secours_famille": true') = 0 THEN
    d := pg_temp.ancrer(d, '"moteur.classes.langue_secours_famille": false', '"moteur.classes.langue_secours_famille": true', 'defauts');
    EXECUTE d;
    -- Une seule fois, avec la valeur de depart : rejouer ce fichier ne rallume pas ce que la direction aurait eteint.
    INSERT INTO public.app_config (key, value) VALUES ('moteur.classes.langue_secours_famille', 'true'::jsonb) ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
  END IF;

  -- Une autre heure proposee dans une classe de la deuxieme langue.
  d := pg_catalog.pg_get_functiondef('public.contre_proposer(uuid,jsonb,text,uuid,integer)'::pg_catalog.regprocedure);
  IF pg_catalog.strpos(d, 'pla_langues') = 0 THEN
    d := pg_temp.ancrer(d, 'OR coalesce(v_g.langue_code, v_d.langue_code) <> v_d.langue_code THEN', 'OR NOT (coalesce(v_g.langue_code, v_d.langue_code) = v_d.langue_code OR (private.pla_langues(v_d.eleve_id) -> ''langues'') ? v_g.langue_code) THEN', 'autre heure');
    EXECUTE d;
  END IF;
END
$ancres$;
CREATE OR REPLACE FUNCTION private.vitrine_cellules(p_eleve uuid, p_fuseau text, p_voeu jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' SET jit = 'off'
AS $$
DECLARE v_un jsonb := private.vitrine_cellules_langue(p_eleve, p_fuseau, p_voeu, NULL); v_l text; v_deux jsonb;
BEGIN
  IF p_eleve IS NULL OR NOT coalesce((private.moteur_reglage('moteur.classes.langue_secours_famille') #>> '{}')::boolean, false) THEN RETURN v_un; END IF;
  SELECT lc.code INTO v_l FROM public.langues_cours lc WHERE lc.actif AND lc.code = private.eleve_langue_secours(p_eleve) AND lc.code <> private.eleve_langue_cours(p_eleve);
  IF v_l IS NULL THEN RETURN v_un; END IF;
  v_deux := private.vitrine_cellules_langue(p_eleve, p_fuseau, p_voeu, v_l);
  -- Une heure deja possible dans la premiere langue ne se repete pas.
  RETURN v_un || coalesce((SELECT pg_catalog.jsonb_agg(d.x || '{"langue_secours":true}'::jsonb ORDER BY d.n) FROM pg_catalog.jsonb_array_elements(v_deux) WITH ORDINALITY d(x, n)
    WHERE NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(v_un) u(x) WHERE u.x -> 'source_creneaux' = d.x -> 'source_creneaux')), '[]'::jsonb);
END $$;
