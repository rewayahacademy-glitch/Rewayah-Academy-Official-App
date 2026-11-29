-- GESTION-ELEVES V1-E-ELEVES-FAMILLES (29/11/2026), G3 bis : la tuile « Acces echus » du centre de commande
-- doit compter EXACTEMENT ce que montre sa destination (`/admin/familles?signal=acces_echu`).
--
-- Avant : `comptes_echus` comptait tous les profils provisoires a l'acces passe, quel que soit le role. Depuis :
-- le meme univers que `lister_familles('toutes', ..., {"signal":"acces_echu"})` (foyer non supprime, au titulaire
-- non supprime et hors comptes officiels, dont le compte du titulaire a l'acces echu : `private.ge_acces_echu`).
-- Constat en production le 29/11/2026 (lecture seule, comptage) : aucun compte provisoire echu, tous roles.
--
-- Retouche par ANCRAGE de la definition installee de `indicateurs_admin` (une ancre, trouvee une fois, sinon la
-- migration s'arrete). Signature, droits, garde et les cinq autres compteurs inchanges.
-- FICHIER SANS EFFACEMENT : aucune suppression, aucune troncature ; sans BEGIN/COMMIT de premier niveau.

DO $preflight$
DECLARE
  v_src text;
BEGIN
  IF pg_catalog.to_regprocedure('private.ge_acces_echu(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_familles_etats(date)') IS NULL THEN
    RAISE EXCEPTION 'tuile acces_echu preflight : 20261210133000 manque';
  END IF;
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.indicateurs_admin()'::pg_catalog.regprocedure;
  IF v_src LIKE '%ge_acces_echu%' THEN
    RAISE EXCEPTION 'tuile acces_echu preflight : deja installee';
  END IF;
END
$preflight$;

DO $tuile$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.indicateurs_admin()'::pg_catalog.regprocedure);
  v_avant text := $a$    (select count(*)::int from public.profiles p
      where p.deleted_at is null
        and p.account_status = 'provisional_active'
        and p.access_until is not null and p.access_until < now()),$a$;
  v_apres text := $b$    (select count(*)::int
       from public.households hh
       join private.ge_familles_etats(private.ge_jour()) e on e.foyer_id = hh.id
       join public.profiles t on t.id = e.titulaire_id and t.deleted_at is null
      where hh.deleted_at is null
        and not exists (select 1 from private.comptes_officiels o where o.profile_id = t.id)
        and private.ge_acces_echu(t.id)),$b$;
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(v_def) - pg_catalog.length(pg_catalog.replace(v_def, v_avant, '')))
         / pg_catalog.length(v_avant);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'tuile acces_echu : ancre trouvee % fois (1 attendue)', v_n;
  END IF;
  EXECUTE pg_catalog.replace(v_def, v_avant, v_apres);
END
$tuile$;

-- L'empreinte F86 du commentaire (md5_functiondef=...) suit la nouvelle definition (meme geste que
-- 20261125950000) : le scenario CAND-L1B la verifie.
DO $empreinte$
DECLARE
  f pg_catalog.regprocedure := 'public.indicateurs_admin()'::pg_catalog.regprocedure;
  v_com text := coalesce(pg_catalog.obj_description(f, 'pg_proc'), '');
BEGIN
  IF v_com LIKE '%md5_functiondef=%' THEN
    v_com := pg_catalog.regexp_replace(v_com, 'md5_functiondef=[0-9A-Za-z_]+',
      'md5_functiondef=' || pg_catalog.md5(pg_catalog.pg_get_functiondef(f)));
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', f, v_com);
  END IF;
END
$empreinte$;

DO $postflight$
BEGIN
  IF pg_catalog.has_function_privilege('anon', 'public.indicateurs_admin()'::pg_catalog.regprocedure, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', 'public.indicateurs_admin()'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'tuile acces_echu : droits de indicateurs_admin inattendus';
  END IF;
END
$postflight$;
