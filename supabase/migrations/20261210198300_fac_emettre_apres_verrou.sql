-- GE V1-FACTURE-APRES-VERROU (29/11/2026) : private.fac_emettre_facture relit l'admissibilite du profil apres son
-- verrou de facturation. Defaut trouve et reproduit par une relecture independante, avec les vraies fonctions.
--
-- Le defaut. La fonction lit le profil (profil et profil d'eleve non dates), l'adhesion et l'essai, PUIS prend le
-- verrou 'facturation:<foyer>:<mois>'. Apres le verrou, elle ne verifiait plus que l'absence d'une facture non
-- annulee. Reproduction :
--   1. public.retirer_profil_double retire un profil en double, annule sa facture du mois et garde ses verrous ;
--   2. pendant ce temps, private.fac_emettre_facture(double, mois courant) demarre, voit le double encore actif, et
--      attend le verrou de facturation ;
--   3. le geste valide ;
--   4. l'emission repart : la facture du double est annulee, il n'y a donc plus de facture non annulee, et elle
--      rend true.
-- Resultat : le double retire porte une facture annulee ET une nouvelle facture a_financer pour le meme mois.
--
-- La correction (une seule fonction, une seule requete) : juste apres le verrou, le controle "pas de facture non
-- annulee" relit aussi, dans la meme requete, le profil et son profil d'eleve non dates. Si le profil n'est plus
-- admissible, la fonction rend false, la meme valeur que pour "rien a emettre". Rien d'autre ne change : ni les
-- montants, ni le rang, ni l'adhesion, ni l'essai, ni les messages, ni la cle du verrou ni son ordre.
-- Ce que la relecture couvre : tout geste qui date le profil (profiles.deleted_at) ou son profil d'eleve
-- (student_profiles.deleted_at) et valide pendant que l'emission attend le verrou. Le geste "Profil en double"
-- (20261210198200) annule la facture sous ce meme verrou : la course est fermee. K2 (public.retirer_profil_eleve)
-- date le profil d'eleve sans prendre ce verrou : la relecture refuse une emission qui le voit valide apres le
-- verrou, mais K2 qui valide entre cette relecture et l'ecriture de la facture n'est pas couvert ici (il faudrait que
-- K2 prenne le verrou de facturation des mois qu'il annule ; hors de ce lot).
--
-- Preflight : md5(prosrc) de production relu le 29/11 (86c816942fd3f56ccef8cf70326617aa, identique a la derniere
-- definition du depot : 20261017171000 retouchee par 20261203000000) ; arret s'il differe. Apres la retouche :
-- 625bd43b12d1a8d2179a4bdda309c5e4, verifie au postflight. Retouche par ancre
-- comptee (une fois exactement). CREATE OR REPLACE garde le proprietaire, les droits et l'absence de commentaire
-- (aucune empreinte F86 sur cette fonction) ; les droits sont redits et verifies. Memes attributs : plpgsql, VOLATILE,
-- SECURITY DEFINER, proprietaire postgres, search_path vide, aucun droit pour les roles de l'API. Aucune donnee
-- touchee a l'installation. Aucun caractere non ASCII. Mots d'effacement : 0 ; sans BEGIN ni COMMIT de premier
-- niveau. Must-pass : supabase/tests/concurrence_fac_emettre_apres_verrou.sh.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regprocedure('private.fac_emettre_facture(uuid,date,uuid)') IS NULL THEN
    RAISE EXCEPTION 'FACTURE-APRES-VERROU : private.fac_emettre_facture(uuid,date,uuid) manque';
  END IF;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
       WHERE p.oid = 'private.fac_emettre_facture(uuid,date,uuid)'::pg_catalog.regprocedure)
     IS DISTINCT FROM '86c816942fd3f56ccef8cf70326617aa' THEN
    RAISE EXCEPTION 'FACTURE-APRES-VERROU : private.fac_emettre_facture n''est plus celle relue en production, relire';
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
    RAISE EXCEPTION 'FACTURE-APRES-VERROU : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. private.fac_emettre_facture : l'admissibilite relue apres le verrou, dans la requete du controle des factures
-- ---------------------------------------------------------------------------
DO $retouche$
DECLARE
  v_f constant regprocedure := 'private.fac_emettre_facture(uuid,date,uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$    'facturation:' || v_foyer::text || ':' || p_mois::text, 0));
  IF EXISTS (SELECT 1 FROM public.factures_mensuelles f
              WHERE f.profile_id = p_profil AND f.mois = p_mois AND f.statut <> 'annulee') THEN
    RETURN false;
  END IF;$a$,
$b$    'facturation:' || v_foyer::text || ':' || p_mois::text, 0));
  -- V1-FACTURE-APRES-VERROU (20261210198300) : le profil et son profil d'eleve, lus avant le verrou, sont relus
  -- apres lui, dans la meme requete que les factures. Un geste qui les date puis annule la facture sous ce verrou a pu
  -- valider pendant l'attente : le profil n'est plus admissible, rien n'est emis.
  IF EXISTS (SELECT 1 FROM public.factures_mensuelles f
              WHERE f.profile_id = p_profil AND f.mois = p_mois AND f.statut <> 'annulee')
     OR NOT EXISTS (SELECT 1 FROM public.profiles pr JOIN public.student_profiles sp ON sp.profile_id = pr.id
                     WHERE pr.id = p_profil AND pr.deleted_at IS NULL AND sp.deleted_at IS NULL) THEN
    RETURN false;
  END IF;$b$,
    1, 'controle apres verrou');
  EXECUTE v_def;
END
$retouche$;

-- ---------------------------------------------------------------------------
-- 2. Proprietaire et droits (les memes qu'avant : postgres seul)
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f constant regprocedure := 'private.fac_emettre_facture(uuid,date,uuid)'::regprocedure;
  v_role text;
BEGIN
  EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
  EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
    END IF;
  END LOOP;
END
$droits$;

-- ---------------------------------------------------------------------------
-- 3. Postflight : attributs, droits, ASCII, la retouche et elle seule
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f constant pg_catalog.regprocedure := 'private.fac_emettre_facture(uuid,date,uuid)'::pg_catalog.regprocedure;
  v_role text;
  v_src text;
  v_verrou integer;
  v_relu integer;
  v_insert integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = v_f AND p.prosecdef AND p.provolatile = 'v'
                    AND p.prolang = (SELECT l.oid FROM pg_catalog.pg_language l WHERE l.lanname = 'plpgsql')
                    AND p.prorettype = 'boolean'::pg_catalog.regtype
                    AND p.proowner = 'postgres'::pg_catalog.regrole
                    AND p.proconfig = ARRAY['search_path=""']) THEN
    RAISE EXCEPTION 'FACTURE-APRES-VERROU : % n''a plus ses attributs (plpgsql, VOLATILE, DEFINER, postgres, search_path vide)', v_f;
  END IF;
  IF (SELECT p.proacl::text FROM pg_catalog.pg_proc p WHERE p.oid = v_f) IS DISTINCT FROM '{postgres=X/postgres}' THEN
    RAISE EXCEPTION 'FACTURE-APRES-VERROU : droits inattendus sur %', v_f;
  END IF;
  FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
       AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'FACTURE-APRES-VERROU : % peut executer %', v_role, v_f;
    END IF;
  END LOOP;
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p WHERE p.oid = v_f;
  IF v_src ~ '[^[:ascii:]]' THEN
    RAISE EXCEPTION 'FACTURE-APRES-VERROU : % porte un caractere non ASCII dans son code', v_f;
  END IF;
  -- Le corps attendu, au caractere pres (calcule sur un Postgres nu apres toutes les migrations).
  IF pg_catalog.md5(v_src) IS DISTINCT FROM '625bd43b12d1a8d2179a4bdda309c5e4' THEN
    RAISE EXCEPTION 'FACTURE-APRES-VERROU : corps de % inattendu apres la retouche (md5 %)', v_f, pg_catalog.md5(v_src);
  END IF;
  -- L'ordre : le verrou, puis la relecture du profil, puis l'ecriture de la facture.
  v_verrou := pg_catalog.strpos(v_src, '''facturation:'' || v_foyer::text || '':'' || p_mois::text');
  v_relu := pg_catalog.strpos(v_src, 'OR NOT EXISTS (SELECT 1 FROM public.profiles pr JOIN public.student_profiles sp');
  v_insert := pg_catalog.strpos(v_src, 'INSERT INTO public.factures_mensuelles');
  IF NOT (0 < v_verrou AND v_verrou < v_relu AND v_relu < v_insert) THEN
    RAISE EXCEPTION 'FACTURE-APRES-VERROU : ordre inattendu (verrou %, relecture %, ecriture %)', v_verrou, v_relu, v_insert;
  END IF;
END
$postflight$;
