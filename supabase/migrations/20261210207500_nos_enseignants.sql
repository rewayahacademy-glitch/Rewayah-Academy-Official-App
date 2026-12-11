-- NOS-ENSEIGNANTS (lot DRAPEAUX-ENSEIGNANTS, PR 2, 03/12/2026) : la page « Nos enseignants », pour les familles, les
-- eleves et la direction.
--
-- Source : le directeur, 03/12/2026 (docs/current/DECISION-DRAPEAUX-ENSEIGNANTS-2026-12-03.md, PR #796) : « Sur la page
-- qui montre tous les candidats, tous les enseignants, avec des infos qui permettent de les connaitre. On ne demande plus
-- de permission aux professeurs pour afficher ces pages dans l'application. Ils ont signe cela. Ce qui a besoin d'une
-- demande apres, c'est pour les afficher en dehors de l'application, sur le site internet. » Puis, vers 21 h 40 UTC
-- (docs/current/DECISION-DRAPEAUX-2026-12-03.md, PR #795) : aucun drapeau dans une liste ; un seul pays, celui du fuseau
-- horaire, traduit DANS L'APPLICATION (aucune table de pays ici : la fiche rend le fuseau, l'application le lit).
--
-- Regles :
--   1. qui : les enseignants recrutes (compte enseignant actif) et les candidats en cours (candidature d'enseignant ni
--      refusee, ni retiree, pas encore confirmee) qui ont deja pose leur photo ;
--   2. un seul visage : pour les familles et les eleves, toutes ces personnes sont des enseignants de l'academie
--      (directeur, 04/12/2026 : « ces personnes ne sont pas a recruter, elles sont deja recrutees » ; le recrutement
--      est un terme interne a la direction). Aucune ligne ne dit « candidat » ni « en recrutement », et le serveur ne
--      rend aucun statut : seul l'ordre (enseignants actifs d'abord, `rang`) en tient compte ;
--   3. quoi : le prenom et l'initiale du nom, le genre, les langues, la photo ; la fiche ajoute le fuseau (pour le pays),
--      le mot de presentation et le parcours coranique DECLARE a la candidature. Jamais : nom complet, courriel,
--      telephone, piece d'identite, versement, note ou avis interne, etat du dossier ;
--   4. accord : aucun accord demande pour l'application. `accords_publication` (site public) n'est ni lu ni touche ;
--   5. performance : pagination par curseur au serveur (rang, prenom normalise, id), 50 lignes au plus, un index par
--      filtre (genre, langue, fuseau), mesure EXPLAIN (ANALYZE, BUFFERS) dans la PR.
--
-- La photo : `private.photo_visible_par` (seule porte de `photos_personnes` et de la lecture du seau
-- `photos_enseignants`) gagne UNE clause, par retouche ancree : un tuteur ou un eleve voit la photo d'une personne de
-- cette page. Rien d'autre ne change dans la fonction ; md5(prosrc) controle avant et apres.
--
-- Aucune suppression d'objet ni de ligne ; aucune ecriture de donnees ; aucune table nouvelle (une vue privee, sans droit pour
-- les roles de l'API).

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.photo_visible_par(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.normaliser_recherche(text)') IS NULL
     OR pg_catalog.to_regprocedure('public.app_account_valid()') IS NULL
     OR pg_catalog.to_regprocedure('public.app_role()') IS NULL
     OR pg_catalog.to_regclass('public.candidature_reponses') IS NULL THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS : schema attendu absent (photos, candidatures, recherche)';
  END IF;
  IF pg_catalog.to_regclass('private.nos_enseignants_v') IS NOT NULL
     OR pg_catalog.to_regprocedure('public.nos_enseignants(text,text,text[],text,jsonb,integer)') IS NOT NULL THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS : deja installe';
  END IF;
  -- La fonction retouchee est celle de main (20261124300000, camarades_prenoms), relue le 03/12/2026.
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.photo_visible_par(uuid,uuid)'::pg_catalog.regprocedure)
     IS DISTINCT FROM '6589a4d25163cca04fd4cce737c39994' THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS : private.photo_visible_par n''est plus celle relue (md5 6589a4d2...), relire';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Les index des filtres
-- ---------------------------------------------------------------------------
-- Les enseignants et candidats parmi tous les profils, avec le genre (filtre) et l'etat du compte (rang).
CREATE INDEX IF NOT EXISTS profiles_enseignants_nos_idx
  ON public.profiles (gender, account_status)
  WHERE role = 'teacher' AND deleted_at IS NULL;
-- Les langues (filtre « langue ») : `= ANY (languages)` se lit par `languages @> ARRAY[...]`.
CREATE INDEX IF NOT EXISTS teacher_profiles_langues_gin
  ON public.teacher_profiles USING gin (languages);
-- Le fuseau (filtre « pays » : l'application envoie les fuseaux du pays choisi).
CREATE INDEX IF NOT EXISTS teacher_profiles_fuseau_idx
  ON public.teacher_profiles (timezone_iana)
  WHERE timezone_iana IS NOT NULL;

-- ---------------------------------------------------------------------------
-- 2. La population de la page, une seule definition
-- ---------------------------------------------------------------------------
-- Une vue privee (jamais exposee : schema prive, aucun droit pour anon ni authenticated), lue par les fonctions de
-- ce lot et par la porte des photos. Une vue se deplie dans la requete qui la lit : les filtres et le curseur
-- atteignent les index.
CREATE VIEW private.nos_enseignants_v AS
SELECT p.id,
       pg_catalog.btrim(p.first_name) AS prenom,
       nullif(pg_catalog.upper(pg_catalog.left(pg_catalog.btrim(coalesce(p.last_name, '')), 1)), '') AS initiale,
       coalesce(p.gender, c.genre)::text AS genre,
       (CASE WHEN p.account_status IN ('active', 'provisional_active') THEN 0 ELSE 1 END)::smallint AS rang,
       private.normaliser_recherche(p.first_name) AS cle,
       -- Les langues de l'enseignant ; pour un candidat, avant leur recopie a la validation, celles de ses reponses.
       CASE WHEN pg_catalog.cardinality(tp.languages) > 0 THEN tp.languages
            ELSE coalesce(ARRAY(SELECT pg_catalog.jsonb_array_elements_text(
                                  CASE WHEN pg_catalog.jsonb_typeof(r.reponses -> 'languesExplication') = 'array'
                                       THEN r.reponses -> 'languesExplication' ELSE '[]'::jsonb END)),
                          '{}'::text[])
       END AS langues,
       -- Le fuseau : celui de l'enseignant ; pour un candidat, celui de sa candidature (la fiche porte encore le
       -- fuseau par defaut, Europe/Paris, jusqu'a la validation) ; sans fuseau connu, aucun (jamais Paris suppose).
       CASE WHEN p.account_status IN ('active', 'provisional_active') THEN tp.timezone_iana
            ELSE coalesce(c.fuseau_iana, nullif(r.reponses ->> 'fuseauIana', ''))
       END AS fuseau,
       tp.photo_storage_key AS photo_cle,
       tp.mot_presentation AS mot,
       r.reponses
  FROM public.profiles p
  JOIN public.teacher_profiles tp
    ON tp.profile_id = p.id AND tp.deleted_at IS NULL
  LEFT JOIN public.candidatures c
    ON c.profile_id = p.id AND c.type_code = 'enseignant'
  LEFT JOIN LATERAL (
    SELECT cr.reponses
      FROM public.candidature_reponses cr
     WHERE cr.candidature_id = c.id AND NOT cr.brouillon
     ORDER BY cr.soumis_le DESC NULLS LAST, cr.version DESC
     LIMIT 1
  ) r ON true
 WHERE p.role = 'teacher'
   AND p.deleted_at IS NULL
   AND (
     -- Un enseignant de l'academie : compte actif.
     (p.account_status IN ('active', 'provisional_active')
      AND (p.access_until IS NULL OR p.access_until > pg_catalog.now()))
     -- Un candidat en cours, qui a pose sa photo.
     OR (p.account_status = 'pending_kyc'
         AND tp.photo_storage_key IS NOT NULL
         AND c.issue = 'en_cours'
         AND c.etape <> 'confirmee')
   );

REVOKE ALL ON private.nos_enseignants_v FROM PUBLIC, anon, authenticated;

COMMENT ON VIEW private.nos_enseignants_v IS
  'NOS-ENSEIGNANTS (03/12/2026) : les enseignants recrutes et les candidats en cours avec photo, montres aux familles, '
  'aux eleves et a la direction. Lue par public.nos_enseignants*, et par private.photo_visible_par. Jamais exposee.';

-- La personne connectee peut-elle lire la page ? Un tuteur, un eleve ou la direction, compte valide.
CREATE FUNCTION private.nos_enseignants_lecteur()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT auth.uid() IS NOT NULL
     AND coalesce(public.app_account_valid(), false)
     AND coalesce(public.app_role() IN ('guardian', 'student', 'admin'), false);
$function$;

REVOKE ALL ON FUNCTION private.nos_enseignants_lecteur() FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. La liste, par pages
-- ---------------------------------------------------------------------------
-- Rend {"lignes": [...], "suivant": curseur ou null, "total": nombre de personnes qui repondent aux filtres, "taille":
-- la taille de page appliquee}. Ordre : les enseignants de l'academie d'abord, puis les
-- candidats ; dans chaque groupe, le prenom (normalise), puis l'identifiant. Le curseur est la cle de la derniere
-- ligne rendue : {"r": rang, "c": prenom normalise, "i": id}.
--   p_genre    : 'male' | 'female' | null ;
--   p_langue   : un code de langue ou null ;
--   p_fuseaux  : les fuseaux IANA du pays choisi (l'application les tire de sa table) ou null ;
--   p_recherche: un prenom, ou une partie (le nom de famille n'est jamais cherche).
CREATE FUNCTION public.nos_enseignants(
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
      SELECT v.id, v.prenom, v.initiale, v.genre, v.rang, v.cle, v.langues, v.photo_cle,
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
-- 4. Les valeurs des filtres
-- ---------------------------------------------------------------------------
-- Ce que les menus proposent : les genres, les langues et les fuseaux presents dans la page (l'application traduit
-- les fuseaux en pays, avec sa table). Un seul appel a l'ouverture.
CREATE FUNCTION public.nos_enseignants_filtres()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.nos_enseignants_lecteur() THEN
    RAISE EXCEPTION 'nos_enseignants : lecture reservee aux familles, aux eleves et a la direction'
      USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT pg_catalog.jsonb_build_object(
             'total', pg_catalog.count(*),
             'genres', coalesce(pg_catalog.jsonb_agg(DISTINCT v.genre) FILTER (WHERE v.genre IS NOT NULL), '[]'::jsonb),
             'fuseaux', coalesce(pg_catalog.jsonb_agg(DISTINCT v.fuseau) FILTER (WHERE v.fuseau IS NOT NULL), '[]'::jsonb),
             'langues', coalesce((SELECT pg_catalog.jsonb_agg(DISTINCT l)
                                    FROM private.nos_enseignants_v w, pg_catalog.unnest(w.langues) l), '[]'::jsonb))
      FROM private.nos_enseignants_v v
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.nos_enseignants_filtres() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.nos_enseignants_filtres() TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. La fiche d'une personne
-- ---------------------------------------------------------------------------
-- La ligne de la liste, plus le fuseau (le pays, lu par l'application), le mot de presentation et le parcours
-- coranique declare a la candidature (codes du questionnaire, jamais une note ni un avis). NULL si la personne
-- n'est pas (ou plus) sur la page.
CREATE FUNCTION public.nos_enseignants_fiche(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.nos_enseignants_lecteur() THEN
    RAISE EXCEPTION 'nos_enseignants : lecture reservee aux familles, aux eleves et a la direction'
      USING ERRCODE = '42501';
  END IF;
  RETURN (
    SELECT pg_catalog.jsonb_build_object(
             'id', v.id,
             'prenom', v.prenom,
             'initiale', v.initiale,
             'genre', v.genre,
             'langues', pg_catalog.to_jsonb(v.langues),
             'photo', CASE WHEN v.photo_cle IS NULL THEN NULL
                           ELSE pg_catalog.jsonb_build_object('seau', 'photos_enseignants', 'cle', v.photo_cle) END,
             'fuseau', v.fuseau,
             'mot', v.mot,
             'parcours', pg_catalog.jsonb_build_object(
               'memorisation', v.reponses ->> 'niveauMemorisationDeclare',
               'lecture', v.reponses ->> 'niveauLectureTajwid',
               'riwayat', CASE WHEN pg_catalog.jsonb_typeof(v.reponses -> 'riwayat') = 'array'
                               THEN v.reponses -> 'riwayat' ELSE '[]'::jsonb END,
               'ijaza', v.reponses ->> 'ijazaPresentable'))
      FROM private.nos_enseignants_v v
     WHERE v.id = p_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.nos_enseignants_fiche(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.nos_enseignants_fiche(uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 6. La photo : une clause de plus dans private.photo_visible_par, par ancre
-- ---------------------------------------------------------------------------
CREATE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

DO $photo$
DECLARE
  v_f pg_catalog.regprocedure := 'private.photo_visible_par(uuid,uuid)'::pg_catalog.regprocedure;
  v_avant record;
  v_def text := pg_catalog.pg_get_functiondef('private.photo_visible_par(uuid,uuid)'::pg_catalog.regprocedure);
BEGIN
  SELECT p.prosecdef, p.proowner, p.proconfig, p.proacl, p.provolatile INTO v_avant
    FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
  v_def := pg_temp.remplacer(v_def,
$a$      -- Un membre de la direction : tout compte connecte au compte valide.
      OR c.role = 'admin'$a$,
$b$      -- NOS-ENSEIGNANTS (directeur, 03/12/2026) : un tuteur ou un eleve voit la
      -- photo d'un enseignant de l'academie ou d'un candidat en cours, la
      -- personne de la page « Nos enseignants ».
      OR (c.enseignant AND l.role IN ('guardian', 'student')
          AND EXISTS (SELECT 1 FROM private.nos_enseignants_v v WHERE v.id = c.id))
      -- Un membre de la direction : tout compte connecte au compte valide.
      OR c.role = 'admin'$b$, 1, 'direction');
  EXECUTE v_def;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = v_f AND p.prosecdef = v_avant.prosecdef AND p.proowner = v_avant.proowner
                    AND p.proconfig IS NOT DISTINCT FROM v_avant.proconfig
                    AND p.proacl IS NOT DISTINCT FROM v_avant.proacl
                    AND p.provolatile = v_avant.provolatile) THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS : proprietaire, droits ou attributs modifies pour photo_visible_par';
  END IF;
END
$photo$;

-- ---------------------------------------------------------------------------
-- 7. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.photo_visible_par(uuid,uuid)'::pg_catalog.regprocedure)
     IS DISTINCT FROM '8ec856abfe20be94160b30ebcf54e83f' THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS : photo_visible_par n''a pas l''empreinte attendue apres retouche';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['public.nos_enseignants(text,text,text[],text,jsonb,integer)',
                             'public.nos_enseignants_filtres()', 'public.nos_enseignants_fiche(uuid)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'NOS-ENSEIGNANTS : droits inattendus sur %', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_f) AND p.prosecdef
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'NOS-ENSEIGNANTS : % sans SECURITY DEFINER ou sans search_path vide', v_f;
    END IF;
  END LOOP;
  IF pg_catalog.has_function_privilege('authenticated', 'private.nos_enseignants_lecteur()', 'EXECUTE')
     OR pg_catalog.has_table_privilege('authenticated', 'private.nos_enseignants_v', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'private.nos_enseignants_v', 'SELECT') THEN
    RAISE EXCEPTION 'NOS-ENSEIGNANTS : la vue ou la porte privee est exposee';
  END IF;
END
$postflight$;
