-- H21 (directeur, 18/12/2026) : la fiche publique d'un enseignant devient une presentation humaine, a la premiere
-- personne (maquette B, « le mini CV »), et l'enseignant accepte ecrit sa bio depuis son profil.
--
-- Source : le directeur, 18/12/2026 : « tu formes une presentation humaine, normale, comme si c'etait l'enseignant qui
-- se presente [...] tu donnes le tableau des riwayat, pas la technique [...] tu fais attention pour ne pas divulguer
-- toutes les infos, surtout les sensibles » ; puis « version 2 et tu permets a l'enseignant accepte de le modifier
-- dans son profil, "la bio" ». Cahier du lot : docs/current/HARMONISATION-2026-12-17/H21-FICHE-ENSEIGNANT.md.
--
-- Ce que fait ce fichier, et rien d'autre (CREATE OR REPLACE, memes signatures, memes droits) :
--   1. public.nos_enseignants_fiche(uuid) :
--      a. trois reponses du questionnaire de plus dans `parcours`, deja remplies a la candidature, NETTOYEES au
--         serveur pour qu'aucun texte libre ne sorte : `langue_maternelle` (un code de langue en minuscules, jamais
--         « autre »), `publics` (les tranches connues seulement, dans l'ordre 6_9, 10_13, 14_17, adultes), `debutants`
--         (oui ou non) ;
--      b. un booleen `bio_ecrite` : vrai quand l'enseignant a ecrit sa bio (`mot` non vide), rien de plus ;
--      c. l'enseignant accepte (compte valide, role enseignant) lit SA fiche, et seulement la sienne (« Voir ma
--         fiche » depuis son profil). Les lecteurs de la page restent ceux de private.nos_enseignants_lecteur.
--      Le mot (la bio) reste rendu tel quel, comme avant : la fiche ne lit pas `montre_aux_familles`, qui ne regle
--      que la carte du suivi (comportement de 20261210207500, garde tel quel).
--      Jamais : nom de famille, ville, age, telephone, courriel, disponibilites, classes souhaitees, date de debut,
--      paie, versement, etat de la candidature, note de la direction (ni lus ni rendus ici).
--   2. public.regler_presentation_aux_familles(boolean,text,text,text) : la bio est publique (n'importe quel lecteur
--      de la page la lit) ; elle est refusee, avec le code distinct RWBIO, si elle contient :
--      - un numero de telephone : 7 chiffres ou plus, espaces, points, tirets et « + » compris, chiffres arabes
--        compris ; un intervalle d'annees (« 1998-2005 », « de 2015 a 2020 », « 2015/2020 ») n'en est pas un, il
--        est retire avant le compte ; une annee seule reste permise ;
--      - une adresse de courriel ;
--      - un lien : « http:// », « https:// », « ftp:// », « www. », ou un mot suivi d'un point et d'une extension
--        d'une liste fermee (com, org, net, fr, sa, sn, gn, ma, dz, tn, ml, ci, eg, uk, us, io, me, co, info, app,
--        link, ly, gl, be, ch, ca), en minuscules ou en majuscules : « p.ex. » et « fin.et » passent,
--        « wa.me/221... » et « exemple.com » sont refuses.
--      Aucune relecture prealable par la direction : la bio est montree telle qu'elle est ecrite (commentaire de la
--      colonne). Le reste de la fonction ne change pas.
--
-- Aucune suppression d'objet ni de ligne, aucune ecriture de donnees, aucune table, colonne ou fonction nouvelle.
-- Rejouable une seule fois : le preflight controle l'empreinte md5(prosrc) des deux corps remplaces, relus en
-- production le 18/12/2026 (lecture seule) et identiques au rejeu de main sur un Postgres nu.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('public.nos_enseignants_fiche(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.regler_presentation_aux_familles(boolean,text,text,text)') IS NULL
     OR pg_catalog.to_regprocedure('private.nos_enseignants_lecteur()') IS NULL
     OR pg_catalog.to_regclass('private.nos_enseignants_v') IS NULL
     OR pg_catalog.to_regprocedure('public.app_account_valid()') IS NULL
     OR pg_catalog.to_regprocedure('public.app_role()') IS NULL THEN
    RAISE EXCEPTION 'H21 : schema attendu absent (fiche, reglage de la presentation, page Nos enseignants)';
  END IF;
  IF (SELECT pg_catalog.strpos(p.prosrc, 'bio_ecrite') > 0 FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.nos_enseignants_fiche(uuid)'::pg_catalog.regprocedure) THEN
    RAISE EXCEPTION 'H21 : deja installe';
  END IF;
  -- Les corps remplaces sont ceux de main (20261210207500 et 20261123960000), relus en production le 18/12/2026.
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.nos_enseignants_fiche(uuid)'::pg_catalog.regprocedure)
     IS DISTINCT FROM 'a60f0930816da507ca8a7d7abf8af167' THEN
    RAISE EXCEPTION 'H21 : public.nos_enseignants_fiche n''est plus celle relue (md5 a60f0930...), relire';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.regler_presentation_aux_familles(boolean,text,text,text)'::pg_catalog.regprocedure)
     IS DISTINCT FROM 'f84c22697012a84f713060c31a8a930e' THEN
    RAISE EXCEPTION 'H21 : public.regler_presentation_aux_familles n''est plus celle relue (md5 f84c2269...), relire';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. La fiche d'une personne
-- ---------------------------------------------------------------------------
-- La ligne de la liste, plus le fuseau (le pays, lu par l'application), la bio et le parcours coranique declare a la
-- candidature (codes du questionnaire, jamais une note ni un avis, jamais un texte libre). NULL si la personne n'est
-- pas (ou plus) sur la page.
CREATE OR REPLACE FUNCTION public.nos_enseignants_fiche(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  -- Les lecteurs de la page ; et l'enseignant accepte, pour SA fiche seulement (H21 : « Voir ma fiche »).
  IF NOT (private.nos_enseignants_lecteur()
          OR (p_id IS NOT NULL
              AND p_id = auth.uid()
              AND coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false))) THEN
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
             -- H21 : la bio est ecrite par l'enseignant lui-meme (sinon, l'application montre le texte de l'academie).
             'bio_ecrite', nullif(pg_catalog.btrim(coalesce(v.mot, '')), '') IS NOT NULL,
             'parcours', pg_catalog.jsonb_build_object(
               'memorisation', v.reponses ->> 'niveauMemorisationDeclare',
               'lecture', v.reponses ->> 'niveauLectureTajwid',
               'riwayat', CASE WHEN pg_catalog.jsonb_typeof(v.reponses -> 'riwayat') = 'array'
                               THEN v.reponses -> 'riwayat' ELSE '[]'::jsonb END,
               'ijaza', v.reponses ->> 'ijazaPresentable',
               -- H21 : un code de langue seulement (jamais « autre », jamais un texte libre).
               'langue_maternelle', CASE WHEN (v.reponses ->> 'langueMaternelle') ~ '^[a-z]{2,12}$'
                                              AND (v.reponses ->> 'langueMaternelle') <> 'autre'
                                         THEN v.reponses ->> 'langueMaternelle' END,
               -- H21 : les tranches d'age connues, dans leur ordre ; tout autre element est ignore.
               'publics', coalesce((SELECT pg_catalog.jsonb_agg(u.c ORDER BY u.o)
                                      FROM pg_catalog.unnest(ARRAY['6_9', '10_13', '14_17', 'adultes'])
                                             WITH ORDINALITY AS u(c, o)
                                     WHERE pg_catalog.jsonb_typeof(v.reponses -> 'publics') = 'array'
                                       AND (v.reponses -> 'publics') ? u.c), '[]'::jsonb),
               -- H21 : oui ou non, rien d'autre.
               'debutants', CASE WHEN (v.reponses ->> 'experienceDebutants') IN ('oui', 'non')
                                 THEN v.reponses ->> 'experienceDebutants' END))
      FROM private.nos_enseignants_v v
     WHERE v.id = p_id
  );
END;
$function$;

-- ---------------------------------------------------------------------------
-- 2. L'enseignant regle SA presentation, et ecrit sa bio
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.regler_presentation_aux_familles(
  p_montre boolean,
  p_pays_origine text DEFAULT NULL,
  p_pays_residence text DEFAULT NULL,
  p_mot text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_origine text := nullif(pg_catalog.btrim(p_pays_origine), '');
  v_residence text := nullif(pg_catalog.btrim(p_pays_residence), '');
  v_mot text := nullif(pg_catalog.btrim(p_mot), '');
  v_sans_annees text;
BEGIN
  IF NOT coalesce(public.app_account_valid() AND public.app_role() = 'teacher', false) THEN
    RAISE EXCEPTION 'reglage reserve a un enseignant actif' USING ERRCODE = '42501';
  END IF;
  IF p_montre IS NULL
     OR (v_origine IS NOT NULL AND v_origine !~ '^[A-Z]{2}$')
     OR (v_residence IS NOT NULL AND v_residence !~ '^[A-Z]{2}$')
     OR (v_mot IS NOT NULL AND pg_catalog.length(v_mot) > 500) THEN
    RAISE EXCEPTION 'presentation invalide' USING ERRCODE = '22023';
  END IF;
  -- H21 (18/12/2026) : la bio est publique ; elle ne porte ni numero de telephone (7 chiffres ou plus, separes ou
  -- non par des espaces, des points ou des tirets, « + » compris, chiffres arabes compris), ni adresse de courriel,
  -- ni lien. Les familles ecrivent a l'enseignant dans l'application.
  -- Un intervalle d'annees (19xx ou 20xx, un tiret, une barre, « a », « au » ou un espace, puis 19xx ou 20xx) n'est
  -- pas un numero : il est retire avant le compte des chiffres. Une annee seule n'atteint jamais 7 chiffres.
  v_sans_annees := pg_catalog.regexp_replace(coalesce(v_mot, ''),
    '(^|[^0-9٠-٩۰-۹])(19|20)[0-9]{2}([[:space:]]*[-–—/][[:space:]]*|[[:space:]]+(à|a|au)[[:space:]]+|[[:space:]]+)'
    '(19|20)[0-9]{2}(?![0-9٠-٩۰-۹])',
    '\1 ', 'g');
  -- Un lien : http, https, ftp, www, ou un mot suivi d'un point et d'une extension de la liste fermee, toute en
  -- minuscules ou toute en majuscules (« p.ex. », « fin.et », « Coran.Me » ne sont pas des liens).
  IF v_mot IS NOT NULL AND (
       v_sans_annees ~ '\+?[0-9٠-٩۰-۹]([[:space:].\-]{0,2}[0-9٠-٩۰-۹]){6,}'
       OR v_mot ~ '[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+'
       OR v_mot ~* '(https?|ftp)://|www\.'
       OR v_mot ~ ('(^|[^A-Za-z0-9@._-])[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9-]+)*\.'
                   '(com|org|net|fr|sa|sn|gn|ma|dz|tn|ml|ci|eg|uk|us|io|me|co|info|app|link|ly|gl|be|ch|ca'
                   '|COM|ORG|NET|FR|SA|SN|GN|MA|DZ|TN|ML|CI|EG|UK|US|IO|ME|CO|INFO|APP|LINK|LY|GL|BE|CH|CA)'
                   '($|[^A-Za-z0-9])')
     ) THEN
    RAISE EXCEPTION 'bio : ni telephone, ni courriel, ni lien' USING ERRCODE = 'RWBIO';
  END IF;

  UPDATE public.teacher_profiles tp
     SET montre_aux_familles = p_montre,
         montre_aux_familles_confirme_le = pg_catalog.now(),
         pays_origine = v_origine,
         pays_residence = v_residence,
         mot_presentation = v_mot
   WHERE tp.profile_id = auth.uid()
     AND tp.deleted_at IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'profil enseignant introuvable' USING ERRCODE = '42501';
  END IF;
END;
$function$;

COMMENT ON FUNCTION public.nos_enseignants_fiche(uuid) IS
  'NOS-ENSEIGNANTS, H21 (18/12/2026) : la fiche d''une personne de la page (prenom, initiale, genre, langues, photo, '
  'fuseau, bio, bio_ecrite, parcours declare nettoye : memorisation, lecture, riwayat, ijaza, langue maternelle, '
  'publics, debutants). Lue par les familles, les eleves et la direction ; l''enseignant accepte lit la sienne.';

-- ---------------------------------------------------------------------------
-- 3. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.nos_enseignants_fiche(uuid)'::pg_catalog.regprocedure)
     IS DISTINCT FROM '5d05532277a6be03f609531d7a2ae0fa' THEN
    RAISE EXCEPTION 'H21 : nos_enseignants_fiche n''a pas l''empreinte attendue apres remplacement';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.regler_presentation_aux_familles(boolean,text,text,text)'::pg_catalog.regprocedure)
     IS DISTINCT FROM 'f81982dcdf56b020bf52875b585d7185' THEN
    RAISE EXCEPTION 'H21 : regler_presentation_aux_familles n''a pas l''empreinte attendue apres remplacement';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['public.nos_enseignants_fiche(uuid)',
                             'public.regler_presentation_aux_familles(boolean,text,text,text)'] LOOP
    IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
       OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H21 : droits inattendus sur %', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = pg_catalog.to_regprocedure(v_f) AND p.prosecdef
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'H21 : % sans SECURITY DEFINER ou sans search_path vide', v_f;
    END IF;
  END LOOP;
  IF (SELECT p.provolatile FROM pg_catalog.pg_proc p
       WHERE p.oid = 'public.nos_enseignants_fiche(uuid)'::pg_catalog.regprocedure) <> 's'
     OR (SELECT p.provolatile FROM pg_catalog.pg_proc p
          WHERE p.oid = 'public.regler_presentation_aux_familles(boolean,text,text,text)'::pg_catalog.regprocedure)
        <> 'v' THEN
    RAISE EXCEPTION 'H21 : volatilite modifiee';
  END IF;
END
$postflight$;
