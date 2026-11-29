-- EV-S1 (V2-S-EVALUATION, 29/11/2026) : l'etancheite. Une seance d'evaluation (session_type = 'evaluation') ne paie
-- personne, ne facture rien, ne compte ni comme cours ni comme essai, ne se rembourse pas.
-- Source : inventaire EV-S0 (docs/current/GESTION-ELEVES/LIGNE/rapports/EV-S0-INVENTAIRE.md), EVALUATION.md 5.3.
--
-- 10 objets de la base retouches PAR ANCRAGE (on relit le corps INSTALLE avec pg_get_functiondef / pg_get_viewdef / pg_get_triggerdef,
-- on y remplace une ligne exacte, on recree). Chaque retouche est une EXCLUSION ou un ajout de 'evaluation' a une liste :
-- aucun montant, taux, regle ou texte de cours ne change. Droits, proprietaire et commentaires sont conserves
-- (CREATE OR REPLACE) et comptes avant / apres par le postflight.
--
--   argent :  private.fac_seances_essai, private.pai_eleves_presents, public.remuneration_due_seance,
--             private.fn115c_montant_propose
--   occupe :  private.entretien_personne_occupee, private.candidat_engagement_en_cours,
--             trigger sessions_candidat_non_affectable
--   listes :  vues public.mes_seances_v et public.mes_seances_enseignant_v, public.seances_passees_eleve_adulte
-- (la onzieme retouche, _shared/fermeture_salle.ts, est un fichier Edge.)
--
-- Sans BEGIN ni COMMIT de premier niveau. Aucun mot d'effacement. Tous les ancrages sont verifies AVANT la moindre
-- ecriture : si l'un manque ou n'est pas unique, rien n'est change.

CREATE TEMP TABLE ev_ancres (
  ordre integer PRIMARY KEY,
  genre text NOT NULL CHECK (genre IN ('fonction', 'vue', 'declencheur')),
  nom text NOT NULL,
  ancre text NOT NULL,
  nouveau text NOT NULL
);
INSERT INTO ev_ancres (ordre, genre, nom, ancre, nouveau) VALUES
  (1, 'fonction', 'private.fac_seances_essai(uuid,integer)',
   'AND s.deleted_at IS NULL AND private.fac_seance_tenue(s.status)',
   'AND s.deleted_at IS NULL AND private.fac_seance_tenue(s.status) AND s.session_type <> ''evaluation'''),
  (2, 'fonction', 'private.pai_eleves_presents(uuid)',
   'WHERE sp.session_id = p_seance AND sp.role = ''student'' AND sp.deleted_at IS NULL',
   'WHERE sp.session_id = p_seance AND sp.role = ''student'' AND sp.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM public.sessions xs WHERE xs.id = sp.session_id AND xs.session_type = ''evaluation'')'),
  (3, 'fonction', 'public.remuneration_due_seance(uuid)',
   'p := private.fac_politique_au((coalesce(v_s.finance_started_at, v_s.started_at) AT TIME ZONE v_zone)::date);',
   'IF v_s.session_type = ''evaluation'' THEN
    RETURN NULL;
  END IF;
  p := private.fac_politique_au((coalesce(v_s.finance_started_at, v_s.started_at) AT TIME ZONE v_zone)::date);'),
  (4, 'fonction', 'private.fn115c_montant_propose(uuid,uuid)',
   'AND x.deleted_at IS NULL) s;',
   'AND x.deleted_at IS NULL AND x.session_type <> ''evaluation'') s;'),
  (5, 'fonction', 'private.entretien_personne_occupee(uuid[],timestamptz,timestamptz,uuid)',
   '(s.session_type IN (''standard'', ''child'')',
   '(s.session_type IN (''standard'', ''child'', ''evaluation'')'),
  (6, 'fonction', 'private.candidat_engagement_en_cours(uuid)',
   'AND s.session_type IN (''standard'', ''child'')',
   'AND s.session_type IN (''standard'', ''child'', ''evaluation'')'),
  (7, 'declencheur', 'public.sessions:sessions_candidat_non_affectable',
   'ARRAY[''standard''::text, ''child''::text]',
   'ARRAY[''standard''::text, ''child''::text, ''evaluation''::text]'),
  (8, 'vue', 'public.mes_seances_v',
   'WHERE ((s.deleted_at IS NULL) AND app_account_valid()',
   'WHERE ((s.deleted_at IS NULL) AND (s.session_type <> ''evaluation''::text) AND app_account_valid()'),
  (9, 'vue', 'public.mes_seances_enseignant_v',
   'WHERE ((s.deleted_at IS NULL) AND ((s.teacher_id = auth.uid())',
   'WHERE ((s.deleted_at IS NULL) AND (s.session_type <> ''evaluation''::text) AND ((s.teacher_id = auth.uid())'),
  (10, 'fonction', 'public.seances_passees_eleve_adulte(integer,timestamptz)',
   'and s.status in (''ended'', ''student_absent'')',
   'and s.status in (''ended'', ''student_absent'') and s.session_type <> ''evaluation''');

-- Le texte installe d'un objet, tel qu'il se relit (les noms sont ceux de la recherche par defaut).
CREATE FUNCTION pg_temp.ev_texte(p_genre text, p_nom text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
  v_t text;
  v_oid oid;
BEGIN
  PERFORM pg_catalog.set_config('search_path', 'public, pg_catalog', true);
  IF p_genre = 'fonction' THEN
    v_oid := pg_catalog.to_regprocedure(p_nom)::oid;
    IF v_oid IS NULL THEN RETURN NULL; END IF;
    RETURN pg_catalog.pg_get_functiondef(v_oid);
  ELSIF p_genre = 'vue' THEN
    v_oid := pg_catalog.to_regclass(p_nom)::oid;
    IF v_oid IS NULL THEN RETURN NULL; END IF;
    RETURN pg_catalog.pg_get_viewdef(v_oid, false);
  ELSE
    SELECT pg_catalog.pg_get_triggerdef(t.oid) INTO v_t
      FROM pg_catalog.pg_trigger t
     WHERE t.tgrelid = pg_catalog.to_regclass(pg_catalog.split_part(p_nom, ':', 1))
       AND t.tgname = pg_catalog.split_part(p_nom, ':', 2) AND NOT t.tgisinternal;
    RETURN v_t;
  END IF;
END $$;

-- Photographie des droits, du proprietaire et de la nature avant : le postflight la compare.
CREATE TEMP TABLE ev_avant AS
SELECT p.oid AS oid, p.oid::pg_catalog.regprocedure::text AS nom, p.proacl::text AS acl, p.proowner AS proprietaire,
       p.prosecdef AS definer, p.proconfig::text AS config, pg_catalog.obj_description(p.oid, 'pg_proc') AS commentaire,
       p.provolatile AS volatilite
  FROM pg_catalog.pg_proc p
 WHERE p.oid IN (SELECT pg_catalog.to_regprocedure(a.nom)::oid FROM ev_ancres a WHERE a.genre = 'fonction');
CREATE TEMP TABLE ev_avant_vues AS
SELECT c.oid AS oid, c.oid::pg_catalog.regclass::text AS nom, c.relacl::text AS acl, c.relowner AS proprietaire,
       c.reloptions::text AS options
  FROM pg_catalog.pg_class c
 WHERE c.oid IN (SELECT pg_catalog.to_regclass(a.nom)::oid FROM ev_ancres a WHERE a.genre = 'vue');

-- 1. Preflight : chaque objet existe, chaque ancre est trouvee une fois et une seule, rien n'est deja retouche.
DO $preflight$
DECLARE
  r record;
  v_texte text;
  v_n integer;
BEGIN
  IF pg_catalog.to_regclass('public.classes_evaluation') IS NULL THEN
    RAISE EXCEPTION 'EV-S1 exclusions : 20261210170000_ev_socle.sql doit etre installe d''abord';
  END IF;
  FOR r IN SELECT * FROM ev_ancres ORDER BY ordre LOOP
    v_texte := pg_temp.ev_texte(r.genre, r.nom);
    IF v_texte IS NULL THEN
      RAISE EXCEPTION 'EV-S1 exclusions : objet introuvable : %', r.nom;
    END IF;
    v_n := (pg_catalog.length(v_texte) - pg_catalog.length(pg_catalog.replace(v_texte, r.ancre, '')))
           / pg_catalog.length(r.ancre);
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'EV-S1 exclusions : ancre trouvee % fois (une seule attendue) dans % : %', v_n, r.nom, r.ancre;
    END IF;
  END LOOP;
  -- Les retouches ne s'installent qu'une fois : la valeur 'evaluation' ne doit pas deja y figurer.
  IF pg_catalog.pg_get_functiondef('private.fac_seances_essai(uuid,integer)'::pg_catalog.regprocedure) LIKE '%evaluation%' THEN
    RAISE EXCEPTION 'EV-S1 exclusions : deja installe';
  END IF;
END
$preflight$;

-- 2. Les retouches.
DO $retouches$
DECLARE
  r record;
  v_texte text;
  v_nouveau text;
  v_old_path text := pg_catalog.current_setting('search_path');
  v_opt text;
  v_opts text[];
BEGIN
  FOR r IN SELECT * FROM ev_ancres ORDER BY ordre LOOP
    v_texte := pg_temp.ev_texte(r.genre, r.nom);
    v_nouveau := pg_catalog.replace(v_texte, r.ancre, r.nouveau);
    IF v_nouveau = v_texte THEN
      RAISE EXCEPTION 'EV-S1 exclusions : rien ne change pour %', r.nom;
    END IF;
    PERFORM pg_catalog.set_config('search_path', 'public, pg_catalog', true);
    IF r.genre = 'fonction' THEN
      EXECUTE v_nouveau;
    ELSIF r.genre = 'declencheur' THEN
      EXECUTE pg_catalog.replace(v_nouveau, 'CREATE TRIGGER', 'CREATE OR REPLACE TRIGGER');
    ELSE
      SELECT c.reloptions INTO v_opts FROM pg_catalog.pg_class c WHERE c.oid = pg_catalog.to_regclass(r.nom);
      EXECUTE pg_catalog.format('CREATE OR REPLACE VIEW %s AS %s', r.nom, pg_catalog.rtrim(v_nouveau, ';'));
      IF v_opts IS NOT NULL THEN
        FOREACH v_opt IN ARRAY v_opts LOOP
          EXECUTE pg_catalog.format('ALTER VIEW %s SET (%s)', r.nom, v_opt);
        END LOOP;
      END IF;
    END IF;
  END LOOP;
  PERFORM pg_catalog.set_config('search_path', v_old_path, true);
END
$retouches$;

-- 3. Postflight : chaque objet retouche porte 'evaluation', rien d'autre n'a bouge (droits, proprietaire, nature,
--    configuration, commentaire, options de vue).
DO $postflight$
DECLARE
  r record;
  v_n integer;
BEGIN
  FOR r IN SELECT a.* FROM ev_avant a LOOP
    SELECT pg_catalog.count(*) INTO v_n FROM pg_catalog.pg_proc p
     WHERE p.oid = r.oid AND p.proacl::text IS NOT DISTINCT FROM r.acl AND p.proowner = r.proprietaire
       AND p.prosecdef = r.definer AND p.proconfig::text IS NOT DISTINCT FROM r.config
       AND pg_catalog.obj_description(p.oid, 'pg_proc') IS NOT DISTINCT FROM r.commentaire
       AND p.provolatile = r.volatilite AND p.prosrc LIKE '%evaluation%';
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'EV-S1 exclusions : % a change de droits, de proprietaire, de nature ou n''exclut pas l''evaluation', r.nom;
    END IF;
  END LOOP;
  FOR r IN SELECT a.* FROM ev_avant_vues a LOOP
    SELECT pg_catalog.count(*) INTO v_n FROM pg_catalog.pg_class c
     WHERE c.oid = r.oid AND c.relacl::text IS NOT DISTINCT FROM r.acl AND c.relowner = r.proprietaire
       AND c.reloptions::text IS NOT DISTINCT FROM r.options
       AND pg_catalog.pg_get_viewdef(c.oid, false) LIKE '%evaluation%';
    IF v_n <> 1 THEN
      RAISE EXCEPTION 'EV-S1 exclusions : la vue % a change de droits ou d''options, ou n''exclut pas l''evaluation', r.nom;
    END IF;
  END LOOP;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
                  WHERE t.tgrelid = 'public.sessions'::pg_catalog.regclass AND t.tgname = 'sessions_candidat_non_affectable'
                    AND NOT t.tgisinternal AND t.tgenabled = 'O'
                    AND pg_catalog.pg_get_triggerdef(t.oid) LIKE '%evaluation%'
                    AND pg_catalog.pg_get_triggerdef(t.oid) LIKE '%candidat_non_affectable_trg%') THEN
    RAISE EXCEPTION 'EV-S1 exclusions : le declencheur sessions_candidat_non_affectable est invalide';
  END IF;
END
$postflight$;
