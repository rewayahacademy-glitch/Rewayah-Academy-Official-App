-- NOS-ENSEIGNANTS-PHOTOS (directeur, 12/12/2026, vu sur telephone : « aucune photo » ; « le drapeau aussi dans la liste »).
--
-- Deux retouches additives de la page « Nos enseignants » (migration 20261210207500) :
--   1. la photo. `private.photo_visible_par` (porte de `photos_personnes`) laisse deja voir la photo d'une personne de la
--      page, mais la politique du seau `photos_enseignants_lecture` ne laisse une famille lire que la photo des
--      enseignants de ses propres classes : la signature de l'URL echouait, l'avatar restait sur l'initiale. Une
--      politique SELECT de plus, qui n'ouvre que l'objet exactement egal a la photo publiee (`photo_cle`) d'une personne
--      de `private.nos_enseignants_v`, pour qui peut lire la page ; un autre fichier du meme dossier reste ferme, un
--      anonyme ne lit rien. Les politiques existantes ne sont pas touchees (les politiques SELECT s'additionnent).
--   2. le fuseau dans la liste (CREATE OR REPLACE, meme signature, memes droits) : la ligne porte `fuseau`, d'ou
--      l'application tire le pays et son drapeau (decision du 03/12 amendee le 12/12/2026). Le reste est inchange.
--
-- Aucune suppression d'objet ni de ligne, aucune ecriture de donnees, aucune table nouvelle.

DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.nos_enseignants(text,text,text[],text,jsonb,integer)') IS NULL
     OR pg_catalog.to_regprocedure('private.nos_enseignants_lecteur()') IS NULL
     OR pg_catalog.to_regclass('private.nos_enseignants_v') IS NULL
     OR pg_catalog.to_regclass('storage.objects') IS NULL THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS-PHOTOS : schema attendu absent';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_policies p
              WHERE p.schemaname = 'storage' AND p.tablename = 'objects'
                AND p.policyname = 'photos_enseignants_lecture_page') THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS-PHOTOS : deja installe';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La porte de la politique : cette cle est-elle la photo publiee d'une personne de la page, pour ce lecteur ?
-- ---------------------------------------------------------------------------
-- Une politique de seau s'evalue au nom de la session : seul EXECUTE est verifie sur la fonction (pas USAGE sur le
-- schema private), comme `private.photo_affichage_courante`.
CREATE FUNCTION private.photo_page_nos_enseignants(p_cle text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT p_cle IS NOT NULL
     AND private.nos_enseignants_lecteur()
     AND EXISTS (SELECT 1 FROM private.nos_enseignants_v v WHERE v.photo_cle = p_cle);
$function$;

REVOKE ALL ON FUNCTION private.photo_page_nos_enseignants(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.photo_page_nos_enseignants(text) TO authenticated;

CREATE POLICY photos_enseignants_lecture_page ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'photos_enseignants'
    AND private.photo_page_nos_enseignants(name)
  );

-- ---------------------------------------------------------------------------
-- 2. La liste porte le fuseau
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.nos_enseignants(
  p_genre text DEFAULT NULL,
  p_langue text DEFAULT NULL,
  p_fuseaux text[] DEFAULT NULL,
  p_recherche text DEFAULT NULL,
  p_apres jsonb DEFAULT NULL,
  p_limite integer DEFAULT 20
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_limite integer := LEAST(GREATEST(coalesce(p_limite, 20), 1), 50);
  v_q text := nullif(private.normaliser_recherche(pg_catalog.left(coalesce(p_recherche, ''), 60)), '');
  v_langue text := nullif(pg_catalog.btrim(coalesce(p_langue, '')), '');
  v_r smallint;
  v_c text;
  v_i uuid;
  v_lignes jsonb;
  v_suivant jsonb;
  v_total integer;
BEGIN
  IF NOT private.nos_enseignants_lecteur() THEN
    RAISE EXCEPTION 'nos_enseignants : lecture reservee aux familles, aux eleves et a la direction'
      USING ERRCODE = '42501';
  END IF;
  IF p_genre IS NOT NULL AND p_genre NOT IN ('male', 'female') THEN
    RAISE EXCEPTION 'nos_enseignants : genre inconnu' USING ERRCODE = '22023';
  END IF;
  IF v_langue IS NOT NULL AND pg_catalog.length(v_langue) > 12 THEN
    RAISE EXCEPTION 'nos_enseignants : langue inconnue' USING ERRCODE = '22023';
  END IF;
  IF p_fuseaux IS NOT NULL AND (pg_catalog.cardinality(p_fuseaux) = 0 OR pg_catalog.cardinality(p_fuseaux) > 100) THEN
    RAISE EXCEPTION 'nos_enseignants : fuseaux du pays mal formes' USING ERRCODE = '22023';
  END IF;
  IF p_apres IS NOT NULL THEN
    BEGIN
      v_r := (p_apres ->> 'r')::smallint;
      v_c := p_apres ->> 'c';
      v_i := (p_apres ->> 'i')::uuid;
    EXCEPTION WHEN others THEN
      RAISE EXCEPTION 'nos_enseignants : curseur invalide' USING ERRCODE = '22023';
    END;
    IF v_r IS NULL OR v_c IS NULL OR v_i IS NULL THEN
      RAISE EXCEPTION 'nos_enseignants : curseur invalide' USING ERRCODE = '22023';
    END IF;
  END IF;

  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
           'id', x.id,
           'prenom', x.prenom,
           'initiale', x.initiale,
           'genre', x.genre,
           'fuseau', x.fuseau,
           'langues', pg_catalog.to_jsonb(x.langues),
           'photo', CASE WHEN x.photo_cle IS NULL THEN NULL
                         ELSE pg_catalog.jsonb_build_object('seau', 'photos_enseignants', 'cle', x.photo_cle) END)
           ORDER BY x.n) FILTER (WHERE x.n <= v_limite), '[]'::jsonb),
         CASE WHEN pg_catalog.max(x.n) > v_limite THEN
           (pg_catalog.array_agg(pg_catalog.jsonb_build_object('r', x.rang, 'c', x.cle, 'i', x.id))
              FILTER (WHERE x.n = v_limite))[1]
         END
    INTO v_lignes, v_suivant
    FROM (
      SELECT v.id, v.prenom, v.initiale, v.genre, v.rang, v.cle, v.langues, v.photo_cle, v.fuseau,
             pg_catalog.row_number() OVER (ORDER BY v.rang, v.cle, v.id) AS n
        FROM private.nos_enseignants_v v
       WHERE (p_genre IS NULL OR v.genre = p_genre)
         AND (v_langue IS NULL OR v.langues @> ARRAY[v_langue])
         AND (p_fuseaux IS NULL OR v.fuseau = ANY (p_fuseaux))
         AND (v_q IS NULL OR pg_catalog.strpos(v.cle, v_q) > 0)
         AND (v_r IS NULL OR (v.rang, v.cle, v.id) > (v_r, v_c, v_i))
       ORDER BY v.rang, v.cle, v.id
       LIMIT v_limite + 1
    ) x;

  -- Le total des personnes qui repondent aux filtres (sans le curseur) : le pied de la liste dit « 1-20 sur 57 ».
  SELECT pg_catalog.count(*)::integer
    INTO v_total
    FROM private.nos_enseignants_v v
   WHERE (p_genre IS NULL OR v.genre = p_genre)
     AND (v_langue IS NULL OR v.langues @> ARRAY[v_langue])
     AND (p_fuseaux IS NULL OR v.fuseau = ANY (p_fuseaux))
     AND (v_q IS NULL OR pg_catalog.strpos(v.cle, v_q) > 0);

  RETURN pg_catalog.jsonb_build_object('lignes', v_lignes, 'suivant', v_suivant, 'total', v_total,
                                       'taille', v_limite);
END;
$function$;

REVOKE ALL ON FUNCTION public.nos_enseignants(text, text, text[], text, jsonb, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.nos_enseignants(text, text, text[], text, jsonb, integer) TO authenticated;

-- ---------------------------------------------------------------------------
-- 3. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_policies p
                  WHERE p.schemaname = 'storage' AND p.tablename = 'objects'
                    AND p.policyname = 'photos_enseignants_lecture_page'
                    AND p.cmd = 'SELECT' AND p.roles = ARRAY['authenticated']::name[]) THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS-PHOTOS : politique non posee comme prevu';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.nos_enseignants(text,text,text[],text,jsonb,integer)', 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated',
          'public.nos_enseignants(text,text,text[],text,jsonb,integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS-PHOTOS : droits de nos_enseignants changes';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = 'public.nos_enseignants(text,text,text[],text,jsonb,integer)'::pg_catalog.regprocedure
                    AND p.prosecdef AND p.proconfig @> ARRAY['search_path=""']
                    AND pg_catalog.pg_get_functiondef(p.oid) LIKE '%''fuseau'', x.fuseau%') THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS-PHOTOS : nos_enseignants ne porte pas le fuseau';
  END IF;
END
$postflight$;
