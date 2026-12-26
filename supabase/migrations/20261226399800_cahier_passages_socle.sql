-- CAHIER-PAR-ELEVE, étape 1, fichier 1 sur 5 : le passage (directeur, 25/12/2026, 14 h 16 UTC : « Pour les maquettes, je
-- valide » ; proposition : docs/current/pedagogie/CAHIER-PAR-ELEVE-ETAPE-1.md).
--
-- Un passage = un support, un début, une fin ; les deux ou rien. Une borne = `ou` (la sourate, la leçon, le geste) et
-- `rang` (le verset, la ligne, la page, la seconde). Jamais une page pour le Coran ni pour nos livres.
--
--   * passage_familles : les supports qui partagent les mêmes repères (le Coran et « Juz 'Amma en grands mots » : un seul
--     dernier arrêt) ;
--   * passage_reperes : pour nos livres, la suite des `ou` et le nombre de rangs, par édition ; vide ici, la session des
--     supports la remplit ; une édition ancienne garde ses lignes ;
--   * point_seance_passages : les passages de chaque élève du point, plusieurs par élève (rang) ; un passage retiré à la
--     correction reste, `actif` faux : rien ne s'efface ;
--   * point_seance_eleves.remarques : « Lecture », « Prononciation », « Mémorisation », choisies par l'enseignant et lues
--     par la famille ; la note libre reste privée ;
--   * point_seance_journal.envoi_id : un envoi rejoué par l'application (réseau revenu) ne compte qu'une fois.
--
-- Aucune fonction existante n'est touchée, aucune ligne existante ne change de sens. Rejouable.
-- Le Coran se vérifie sur public.verset (6236 versets, déjà en base). Scénario : scenarios_cahier_par_eleve.sql.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.point_seance_eleves') IS NULL
     OR pg_catalog.to_regclass('public.library_resource') IS NULL
     OR pg_catalog.to_regclass('public.verset') IS NULL THEN
    RAISE EXCEPTION 'CAHIER : point de séance, bibliothèque ou corpus absent';
  END IF;
END;
$preflight$;

CREATE TABLE IF NOT EXISTS public.passage_familles (
  support uuid PRIMARY KEY,
  famille text NOT NULL CHECK (famille ~ '^[a-z]{2,40}$')
);
COMMENT ON TABLE public.passage_familles IS
  'CAHIER : les supports à repères écrits (Coran, livres de l''académie). Sans clé étrangère : les livres se sèment après '
  'l''installation. Aucun accès direct.';

CREATE TABLE IF NOT EXISTS public.passage_reperes (
  famille text NOT NULL CHECK (famille ~ '^[a-z]{2,40}$' AND famille <> 'coran'),
  edition integer NOT NULL CHECK (edition >= 1),
  ordre   integer NOT NULL CHECK (ordre BETWEEN 1 AND 100000),
  ou      text NOT NULL CHECK (pg_catalog.char_length(ou) BETWEEN 1 AND 60),
  rangs   integer NOT NULL CHECK (rangs BETWEEN 1 AND 9999),
  PRIMARY KEY (famille, edition, ordre),
  UNIQUE (famille, edition, ou)
);
COMMENT ON TABLE public.passage_reperes IS
  'CAHIER : la suite des repères d''un livre, par édition, avec le nombre de rangs de chacun. Une édition ancienne reste : '
  'un cahier d''il y a un an se relit. Aucun accès direct.';

INSERT INTO public.passage_familles (support, famille) VALUES
  ('c0a4a000-0000-4000-8000-0000000c0a4a', 'coran'),
  ('c1a55e00-0000-4000-8000-000000000001', 'coran'),
  ('c1a55e00-0000-4000-8000-000000000002', 'lire'),
  ('c1a55e00-0000-4000-8000-000000000003', 'ablutions'),
  ('c1a55e00-0000-4000-8000-000000000004', 'priere'),
  ('c1a55e00-0000-4000-8000-000000000005', 'invocations')
ON CONFLICT (support) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.point_seance_passages (
  session_id uuid NOT NULL,
  student_id uuid NOT NULL,
  rang       smallint NOT NULL CHECK (rang BETWEEN 1 AND 6),
  support    uuid NOT NULL,
  famille    text NOT NULL,
  edition    integer CHECK (edition >= 1),
  debut_ou   text,
  debut_rang integer NOT NULL CHECK (debut_rang >= 0),
  fin_ou     text,
  fin_rang   integer NOT NULL CHECK (fin_rang >= 0),
  revision   boolean NOT NULL DEFAULT false,
  actif      boolean NOT NULL DEFAULT true,
  maj_le     timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (session_id, student_id, rang),
  FOREIGN KEY (session_id, student_id) REFERENCES public.point_seance_eleves (session_id, student_id),
  CHECK ((debut_ou IS NULL) = (fin_ou IS NULL))
);
CREATE INDEX IF NOT EXISTS point_seance_passages_eleve_idx
  ON public.point_seance_passages (student_id, famille) WHERE actif;
COMMENT ON TABLE public.point_seance_passages IS
  'CAHIER : ce que chaque élève a fait à la séance, du début à la fin. rang : l''ordre. revision : une révision, sinon la leçon ; seule la leçon dit où l''élève et la classe se sont arrêtés. actif faux : retiré '
  'à la correction. famille : celle du support au moment de l''envoi (son identifiant pour un document). Aucun accès direct.';

ALTER TABLE public.point_seance_eleves
  ADD COLUMN IF NOT EXISTS remarques text[] NOT NULL DEFAULT '{}'
    CONSTRAINT point_seance_eleves_remarques_connues
    CHECK (remarques <@ ARRAY['lecture', 'prononciation', 'memorisation']);
COMMENT ON COLUMN public.point_seance_eleves.remarques IS
  'CAHIER : les remarques choisies pour « À renforcer ». Lues par l''élève et sa famille ; sans objet pour les autres réponses.';

ALTER TABLE public.point_seance_journal
  ADD COLUMN IF NOT EXISTS envoi_id uuid,
  ADD COLUMN IF NOT EXISTS passages jsonb,
  ADD COLUMN IF NOT EXISTS remarques jsonb;
CREATE UNIQUE INDEX IF NOT EXISTS point_seance_journal_envoi_unique
  ON public.point_seance_journal (envoi_id) WHERE envoi_id IS NOT NULL;

ALTER TABLE public.passage_familles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.passage_reperes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.point_seance_passages ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.passage_familles, public.passage_reperes, public.point_seance_passages
  FROM PUBLIC, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Les repères : la famille d'un support, la place d'une borne, la borne d'après
-- ---------------------------------------------------------------------------
-- La famille d'un support : celle de la table ; sinon l'identifiant du document (un document ne partage ses repères avec
-- aucun autre). NULL : ce support n'existe pas, ou n'a pas de repère (un lien).
CREATE OR REPLACE FUNCTION private.passage_famille(p_support uuid)
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT coalesce(
    (SELECT f.famille FROM public.passage_familles f WHERE f.support = p_support),
    (SELECT CASE WHEN r.resource_type::text = 'external_link' THEN NULL ELSE r.id::text END
       FROM public.library_resource r WHERE r.id = p_support));
$function$;

-- La place d'une borne dans son support, pour comparer deux bornes ; NULL : elle n'existe pas.
CREATE OR REPLACE FUNCTION private.passage_place(p_support uuid, p_edition integer, p_ou text, p_rang integer)
RETURNS bigint
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_famille text := private.passage_famille(p_support);
  v_type text;
BEGIN
  IF v_famille IS NULL OR p_rang IS NULL OR p_rang < 0 THEN
    RETURN NULL;
  END IF;
  IF v_famille = 'coran' THEN
    IF p_edition IS NOT NULL OR p_ou IS NULL OR p_ou !~ '^[1-9][0-9]{0,2}$' THEN
      RETURN NULL;
    END IF;
    RETURN (SELECT v.sourate_numero::bigint * 1000 + v.numero
              FROM public.verset v JOIN public.mushaf m ON m.id = v.mushaf_id
             WHERE m.code = 'madina-hafs-604' AND v.sourate_numero = p_ou::integer AND v.numero = p_rang);
  END IF;
  IF EXISTS (SELECT 1 FROM public.passage_familles f WHERE f.support = p_support) THEN
    RETURN (SELECT r.ordre::bigint * 10000 + p_rang
              FROM public.passage_reperes r
             WHERE r.famille = v_famille AND r.edition = p_edition AND r.ou = p_ou AND p_rang BETWEEN 1 AND r.rangs);
  END IF;
  -- Un document : la page, à partir de 1. Un audio, une vidéo : la seconde, à partir de 0.
  SELECT r.resource_type::text INTO v_type FROM public.library_resource r WHERE r.id = p_support;
  IF p_edition IS NOT NULL OR p_ou IS NOT NULL
     OR (v_type IN ('audio', 'video') AND p_rang > 86400)
     OR (v_type NOT IN ('audio', 'video') AND p_rang NOT BETWEEN 1 AND 5000) THEN
    RETURN NULL;
  END IF;
  RETURN p_rang;
END;
$function$;

-- La borne juste après une fin, dans l'édition en cours ; NULL : rien après, ou l'édition a changé.
CREATE OR REPLACE FUNCTION private.passage_apres(p_support uuid, p_edition integer, p_ou text, p_rang integer)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_famille text := private.passage_famille(p_support);
  v_place bigint := private.passage_place(p_support, p_edition, p_ou, p_rang);
  v_suite jsonb;
BEGIN
  IF v_place IS NULL THEN
    RETURN NULL;
  END IF;
  IF v_famille = 'coran' THEN
    SELECT pg_catalog.jsonb_build_object('ou', v.sourate_numero::text, 'rang', v.numero) INTO v_suite
      FROM public.verset v JOIN public.mushaf m ON m.id = v.mushaf_id
     WHERE m.code = 'madina-hafs-604'
       AND (v.sourate_numero, v.numero) > (p_ou::integer, p_rang)
     ORDER BY v.sourate_numero, v.numero LIMIT 1;
    RETURN v_suite;
  END IF;
  IF EXISTS (SELECT 1 FROM public.passage_familles f WHERE f.support = p_support) THEN
    IF p_edition IS DISTINCT FROM (SELECT pg_catalog.max(r.edition) FROM public.passage_reperes r
                                    WHERE r.famille = v_famille) THEN
      RETURN NULL;
    END IF;
    SELECT pg_catalog.jsonb_build_object('ou', r.ou,
             'rang', CASE WHEN r.ou = p_ou THEN p_rang + 1 ELSE 1 END) INTO v_suite
      FROM public.passage_reperes r
     WHERE r.famille = v_famille AND r.edition = p_edition
       AND r.ordre * 10000::bigint + r.rangs > v_place
     ORDER BY r.ordre LIMIT 1;
    RETURN v_suite;
  END IF;
  RETURN pg_catalog.jsonb_build_object('rang',
    p_rang + CASE WHEN (SELECT r.resource_type::text FROM public.library_resource r WHERE r.id = p_support)
                       IN ('audio', 'video') THEN 0 ELSE 1 END);
END;
$function$;

-- Un passage tel que l'application l'échange ; un champ vide n'y est pas.
CREATE OR REPLACE FUNCTION private.passage_json(p public.point_seance_passages)
RETURNS jsonb
LANGUAGE sql IMMUTABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
    'support', p.support, 'famille', p.famille, 'edition', p.edition,
    'debut', pg_catalog.jsonb_build_object('ou', p.debut_ou, 'rang', p.debut_rang),
    'fin', pg_catalog.jsonb_build_object('ou', p.fin_ou, 'rang', p.fin_rang),
    'revision', CASE WHEN p.revision THEN true END));
$function$;

DO $droits$
DECLARE
  v_f regprocedure;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.passage_famille(uuid)', 'private.passage_place(uuid,integer,text,integer)',
    'private.passage_apres(uuid,integer,text,integer)',
    'private.passage_json(public.point_seance_passages)']::regprocedure[] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', v_f);
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    EXECUTE 'REVOKE ALL ON public.passage_familles, public.passage_reperes, public.point_seance_passages FROM agent_ro';
  END IF;
  IF pg_catalog.has_table_privilege('authenticated', 'public.point_seance_passages', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'public.point_seance_passages', 'SELECT') THEN
    RAISE EXCEPTION 'CAHIER : accès direct ouvert sur les passages';
  END IF;
END;
$droits$;
