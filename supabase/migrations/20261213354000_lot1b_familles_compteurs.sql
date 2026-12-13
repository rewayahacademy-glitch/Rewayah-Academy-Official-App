-- LOT 1-B (13/12/2026) : les compteurs de la page Familles disent vrai (inventaire ligne 4, #736).
--
-- Constat : la colonne Eleves de la page Familles affichait « {n} eleves, {actifs} en classe » ; or `elevesActifs`
-- (public.lister_familles) compte les eleves officiels NON PARTIS, en classe ou non (un enfant admis qui attend son
-- creneau, un enfant en pause, y etaient comptes « en classe »).
-- Correction cote serveur : chaque ligne porte en plus `elevesEnClasse`, le nombre d'eleves officiels non partis qui
-- sont membres d'une classe ouverte (groupe_membres sans date de sortie, classe non close). `eleves` et `elevesActifs`
-- ne changent pas (ajout seulement). L'ecran lit `elevesEnClasse` et accorde le pluriel (slang, fr, ar, en).
--
-- Retouche PAR ANCRAGE de public.lister_familles (corps relu en production le 13/12/2026, empreinte verifiee).
-- Additive, sans effacement, sans BEGIN ni COMMIT.

DO $preflight$
BEGIN
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = pg_catalog.to_regprocedure('public.lister_familles(text,text,jsonb,text,integer)'))
     IS DISTINCT FROM 'ec7a176b6e3be573b8adf54f1d2ad4f8' THEN
    RAISE EXCEPTION 'LOT1B : public.lister_familles a change depuis la relecture du 13/12, relire';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_n integer, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> p_n THEN
    RAISE EXCEPTION 'LOT1B : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- Le nombre d'eleves officiels non partis d'un foyer qui sont dans une classe ouverte (une seule definition).
CREATE OR REPLACE FUNCTION private.ge_foyer_eleves_en_classe(p_foyer uuid, p_jour date)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.count(*)::integer
    FROM public.profiles m
    JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
   WHERE m.household_id = p_foyer AND m.deleted_at IS NULL
     AND private.ge_est_officiel(m.id)
     AND private.ge_phase(m.id, p_jour) <> 'parti'
     AND EXISTS (SELECT 1 FROM public.groupe_membres gm
                   JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
                  WHERE gm.student_id = m.id AND gm.left_at IS NULL);
$function$;
REVOKE ALL ON FUNCTION private.ge_foyer_eleves_en_classe(uuid, date) FROM PUBLIC, anon, authenticated;

DO $patch$
DECLARE
  v_def text;
BEGIN
  v_def := pg_catalog.pg_get_functiondef('public.lister_familles(text,text,jsonb,text,integer)'::pg_catalog.regprocedure);
  v_def := pg_temp.remplacer(v_def,
    '               ''signaux'', ((SELECT coalesce(pg_catalog.jsonb_agg(DISTINCT s.sig), ''[]''::jsonb)',
    '               ''elevesEnClasse'', private.ge_foyer_eleves_en_classe(x.id, v_jour),
               ''signaux'', ((SELECT coalesce(pg_catalog.jsonb_agg(DISTINCT s.sig), ''[]''::jsonb)', 1, 'en classe');
  EXECUTE v_def;
END
$patch$;
