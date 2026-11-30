-- GESTION-ELEVES V1-E-ELEVES-FAMILLES (29/11/2026), G3 bis : le signal « acces echu ».
--
-- Pourquoi : l'ancienne page « Comptes » comptait, et ouvrait, les comptes provisoires dont l'acces est echu
-- (profiles.account_status = 'provisional_active' ET access_until < now(), la regle du compteur
-- `0015_administration_voit_les_personnes`). Les vues Eleves et Familles de Comptes etant retirees, ce cas ne
-- doit pas tomber dans le vide : il devient un SIGNAL des listes Eleves et Familles, filtrable
-- (`p_filtre.signal = 'acces_echu'`).
--
-- Quoi : (1) l'assistant prive `private.ge_acces_echu(uuid)` ; (2) `lister_eleves` : le signal est accepte au
-- filtre et s'ajoute aux `signaux` d'un eleve dont le TITULAIRE a un acces echu ; (3) `lister_familles` : un filtre
-- `signal` (celui d'acces echu sur le titulaire, les autres sur un eleve officiel non parti de la famille) et le
-- signal `acces_echu` dans les `signaux` de la famille.
--
-- Methode : retouche par ANCRAGE de la definition INSTALLEE (modele `pg_temp.remplacer` de PL-0). Chaque ancre doit
-- etre trouvee exactement une fois, sinon la migration s'arrete : la version installee doit etre celle de
-- `20261210130000_ge_personnes`. Signatures, droits, commentaires, volatilite (STABLE) : inchanges.
-- FICHIER SANS EFFACEMENT : aucune suppression, aucune troncature ; sans BEGIN/COMMIT de premier niveau.

DO $preflight$
DECLARE
  v_src text;
BEGIN
  IF pg_catalog.to_regprocedure('public.lister_eleves(text,text,jsonb,text,text,integer)') IS NULL
     OR pg_catalog.to_regprocedure('public.lister_familles(text,text,jsonb,text,integer)') IS NULL THEN
    RAISE EXCEPTION 'acces_echu preflight : lister_eleves ou lister_familles manque (20261210130000)';
  END IF;
  IF pg_catalog.to_regprocedure('private.ge_acces_echu(uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'acces_echu preflight : deja installee';
  END IF;
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.lister_eleves(text,text,jsonb,text,text,integer)'::pg_catalog.regprocedure;
  IF v_src LIKE '%acces_echu%' OR v_src NOT LIKE '%transfert_conseille%' THEN
    RAISE EXCEPTION 'acces_echu preflight : lister_eleves n''est pas la version de 20261210130000';
  END IF;
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.lister_familles(text,text,jsonb,text,integer)'::pg_catalog.regprocedure;
  IF v_src LIKE '%acces_echu%' OR v_src NOT LIKE '%ge_familles_etats%' THEN
    RAISE EXCEPTION 'acces_echu preflight : lister_familles n''est pas la version de 20261210130000';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION pg_temp.remplacer(p_def text, p_avant text, p_apres text, p_nom text)
RETURNS text
LANGUAGE plpgsql
AS $f$
DECLARE
  v_n integer;
BEGIN
  v_n := (pg_catalog.length(p_def) - pg_catalog.length(pg_catalog.replace(p_def, p_avant, '')))
         / pg_catalog.length(p_avant);
  IF v_n <> 1 THEN
    RAISE EXCEPTION 'acces_echu : ancre % trouvee % fois (1 attendue)', p_nom, v_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- 1. Le compte du titulaire est provisoire et son acces est echu.
CREATE FUNCTION private.ge_acces_echu(p_profil uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(EXISTS (SELECT 1 FROM public.profiles p
                           WHERE p.id = p_profil AND p.deleted_at IS NULL
                             AND p.account_status = 'provisional_active'
                             AND p.access_until IS NOT NULL
                             AND p.access_until < pg_catalog.now()), false);
$function$;
REVOKE ALL ON FUNCTION private.ge_acces_echu(uuid) FROM PUBLIC, anon, authenticated, service_role, agent_ro;
COMMENT ON FUNCTION private.ge_acces_echu(uuid) IS
  'V1-S-PERSONNES: guard_type=PRIVATE_HELPER; compte provisoire dont access_until est passe (le compteur « acces echus » de 0015) ; date=2026-11-29.';

-- 2. lister_eleves.
DO $eleves$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.lister_eleves(text,text,jsonb,text,text,integer)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$'etape_a_confirmer', 'seance_a_rattraper', 'transfert_conseille') THEN$a$,
$b$'etape_a_confirmer', 'seance_a_rattraper', 'transfert_conseille', 'acces_echu') THEN$b$,
    'eleves.signal');
  v_def := pg_temp.remplacer(v_def,
$a$AND (v_signal IS NULL OR v_signal = ANY (private.ge_signaux(b.id)))$a$,
$b$AND (v_signal IS NULL OR v_signal = ANY (private.ge_signaux(b.id))
            OR (v_signal = 'acces_echu' AND private.ge_acces_echu(b.titulaire_id)))$b$,
    'eleves.filtre');
  v_def := pg_temp.remplacer(v_def,
$a$'signaux', pg_catalog.to_jsonb(private.ge_signaux(x.id)),$a$,
$b$'signaux', pg_catalog.to_jsonb(private.ge_signaux(x.id)
                                  || CASE WHEN private.ge_acces_echu(x.titulaire_id)
                                          THEN ARRAY['acces_echu'] ELSE '{}'::text[] END),$b$,
    'eleves.sortie');
  EXECUTE v_def;
END
$eleves$;

-- 3. lister_familles.
DO $familles$
DECLARE
  v_def text := pg_catalog.pg_get_functiondef('public.lister_familles(text,text,jsonb,text,integer)'::pg_catalog.regprocedure);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  v_mes boolean := false;$a$,
$b$  v_mes boolean := false;
  v_signal text;$b$,
    'familles.declaration');
  v_def := pg_temp.remplacer(v_def,
$a$    RAISE EXCEPTION 'filtre mesDossiers : un booleen est attendu' USING ERRCODE = '22023';
  END;$a$,
$b$    RAISE EXCEPTION 'filtre mesDossiers : un booleen est attendu' USING ERRCODE = '22023';
  END;
  v_signal := v_filtre ->> 'signal';
  IF v_signal IS NOT NULL AND v_signal NOT IN ('paiement_retard', 'photo_manquante', 'dossier_incomplet',
       'signalement_ouvert', 'demande_famille', 'depart_prevu', 'absences_repetees', 'evaluation_a_faire',
       'etape_a_confirmer', 'seance_a_rattraper', 'transfert_conseille', 'acces_echu') THEN
    RAISE EXCEPTION 'filtre signal inconnu : %', v_signal USING ERRCODE = '22023';
  END IF;$b$,
    'familles.validation');
  v_def := pg_temp.remplacer(v_def,
$a$                                  WHERE r.foyer_id = g.id AND r.clos_le IS NULL AND r.responsable_id = v_acteur))$a$,
$b$                                  WHERE r.foyer_id = g.id AND r.clos_le IS NULL AND r.responsable_id = v_acteur))
       AND (v_signal IS NULL
            OR (v_signal = 'acces_echu' AND private.ge_acces_echu(g.tit_id))
            OR (v_signal <> 'acces_echu' AND EXISTS (
                  SELECT 1 FROM public.profiles m
                    JOIN public.student_profiles sp ON sp.profile_id = m.id AND sp.deleted_at IS NULL
                   WHERE m.household_id = g.id AND m.deleted_at IS NULL
                     AND private.ge_est_officiel(m.id)
                     AND private.ge_phase(m.id, v_jour) <> 'parti'
                     AND v_signal = ANY (private.ge_signaux(m.id)))))$b$,
    'familles.filtre');
  v_def := pg_temp.remplacer(v_def,
$a$'signaux', (SELECT coalesce(pg_catalog.jsonb_agg(DISTINCT s.sig), '[]'::jsonb)$a$,
$b$'signaux', ((SELECT coalesce(pg_catalog.jsonb_agg(DISTINCT s.sig), '[]'::jsonb)$b$,
    'familles.sortie_debut');
  v_def := pg_temp.remplacer(v_def,
$a$<> 'parti'),
               'dette'$a$,
$b$<> 'parti')
                         || CASE WHEN private.ge_acces_echu(x.tit_id)
                                 THEN '["acces_echu"]'::jsonb ELSE '[]'::jsonb END),
               'dette'$b$,
    'familles.sortie_fin');
  EXECUTE v_def;
END
$familles$;

-- Postflight : signatures, volatilite, droits inchanges ; l'assistant ferme.
DO $postflight$
DECLARE
  v_oid pg_catalog.regprocedure;
  s text;
BEGIN
  FOREACH s IN ARRAY ARRAY['public.lister_eleves(text,text,jsonb,text,text,integer)',
                           'public.lister_familles(text,text,jsonb,text,integer)',
                           'private.ge_acces_echu(uuid)'] LOOP
    v_oid := s::pg_catalog.regprocedure;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_oid AND p.prosecdef AND p.provolatile = 's'
                     AND p.proowner = 'postgres'::pg_catalog.regrole
                     AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'acces_echu : % n''est pas SECURITY DEFINER STABLE, proprietaire postgres, search_path vide', s;
    END IF;
    IF pg_catalog.has_function_privilege('anon', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('service_role', v_oid, 'EXECUTE')
       OR pg_catalog.has_function_privilege('agent_ro', v_oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'acces_echu : % est ouverte a anon, service_role ou agent_ro', s;
    END IF;
  END LOOP;
  IF NOT pg_catalog.has_function_privilege('authenticated',
       'public.lister_eleves(text,text,jsonb,text,text,integer)'::pg_catalog.regprocedure, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated',
       'public.lister_familles(text,text,jsonb,text,integer)'::pg_catalog.regprocedure, 'EXECUTE')
     OR pg_catalog.has_function_privilege('authenticated', 'private.ge_acces_echu(uuid)'::pg_catalog.regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'acces_echu : droits de authenticated inattendus';
  END IF;
END
$postflight$;
