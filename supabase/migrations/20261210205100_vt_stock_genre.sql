-- VT-STOCK-S (2/3, 01/12/2026) : la famille renseigne le genre d'un eleve qui n'en a pas.
-- Contrat : docs/current/GESTION-CLASSES/VT-STOCK.md (« Le genre manquant se demande au debut du parcours, sur place »).
-- La vitrine exige le genre (les enseignants comptes sont du genre de l'eleve ; sans genre, aucune cellule, aucun nombre).
-- Production au 01/12/2026 : 5 eleves sur 22 sans genre.
--
-- public.renseigner_genre_eleve(p_eleve, p_genre, p_cle) :
--   * qui : le tuteur du foyer de l'eleve, ou l'eleve adulte pour lui-meme (meme porte que la vitrine :
--     app_account_valid, role guardian ou student, public.peut_decrire_apprenant) ; tout autre appelant : 42501 ;
--   * quoi : profiles.gender, SEULEMENT s'il est vide. Deja renseigne : refus `genre_deja_renseigne` (une fois pose, seule
--     la direction le change, par ses gestes existants : la garde guard_profile_privileged_columns reste en place) ;
--   * comment : verrous foyer puis eleve, idempotence par p_cle (private.ge_idempotence), reponse uniforme
--     (private.ge_reponse), journal (private.ge_journal, fait ou refuse) et journal des acces sensibles.
-- Parametre invalide (genre hors male/female, cle absente) : 22023, comme la vitrine.
-- FICHIER SANS EFFACEMENT (compte : 0). Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans le code.

DO $preflight$
DECLARE
  v_attendu text;
BEGIN
  FOREACH v_attendu IN ARRAY ARRAY[
    'public.peut_decrire_apprenant(uuid)',
    'public.app_account_valid()',
    'public.app_role()',
    'public.log_sensitive_access(text,text,text,jsonb)',
    'private.ge_reponse(boolean,text,jsonb,jsonb)',
    'private.ge_foyer_de(uuid)',
    'private.ge_verrouiller(text,uuid)',
    'private.vitrine_cellules(uuid,text,jsonb)'
  ] LOOP
    IF pg_catalog.to_regprocedure(v_attendu) IS NULL THEN
      RAISE EXCEPTION 'VT-STOCK genre : % est absente', v_attendu;
    END IF;
  END LOOP;
  IF pg_catalog.to_regclass('private.ge_idempotence') IS NULL OR pg_catalog.to_regclass('private.ge_journal') IS NULL THEN
    RAISE EXCEPTION 'VT-STOCK genre : le socle des gestes manque';
  END IF;
  IF pg_catalog.to_regprocedure('public.renseigner_genre_eleve(uuid,text,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'VT-STOCK genre : deja installe';
  END IF;
  IF (SELECT pg_catalog.array_agg(e.enumlabel::text ORDER BY e.enumsortorder) FROM pg_catalog.pg_enum e
       WHERE e.enumtypid = 'public.gender'::pg_catalog.regtype) IS DISTINCT FROM ARRAY['male', 'female'] THEN
    RAISE EXCEPTION 'VT-STOCK genre : le type public.gender a change, relire le geste';
  END IF;
END
$preflight$;

CREATE FUNCTION public.renseigner_genre_eleve(p_eleve uuid, p_genre text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
SET jit = 'off'
AS $function$
DECLARE
  v_acteur uuid := auth.uid();
  v_emp text;
  v_i private.ge_idempotence;
  v_foyer uuid;
  v_avant text;
  v_trouve boolean;
  v_reponse jsonb;
BEGIN
  -- La porte : le tuteur du foyer, ou l'eleve adulte pour lui-meme (exigence positive).
  IF NOT coalesce(public.app_account_valid() AND public.app_role() IN ('guardian', 'student'), false)
     OR v_acteur IS NULL OR p_eleve IS NULL
     OR NOT coalesce(public.peut_decrire_apprenant(p_eleve), false) THEN
    RAISE EXCEPTION 'GenreNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF p_cle IS NULL OR p_genre IS NULL OR p_genre NOT IN ('male', 'female') THEN
    RAISE EXCEPTION 'GenreParametresInvalides' USING ERRCODE = '22023';
  END IF;

  -- Idempotence : la meme cle et les memes parametres rendent la reponse enregistree.
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('ge:cle:' || v_acteur::text || ':' || p_cle::text, 0));
  v_emp := pg_catalog.md5(pg_catalog.jsonb_build_object('e', p_eleve, 'g', p_genre)::text);
  SELECT i.* INTO v_i FROM private.ge_idempotence i WHERE i.acteur_id = v_acteur AND i.cle = p_cle;
  IF FOUND THEN
    IF v_i.geste = 'renseigner_genre_eleve' AND v_i.empreinte = v_emp THEN
      RETURN v_i.reponse || pg_catalog.jsonb_build_object('rejoue', true);
    END IF;
    RETURN private.ge_reponse(false, 'cle_deja_utilisee', '{}'::jsonb, '{}'::jsonb);
  END IF;

  v_foyer := private.ge_foyer_de(p_eleve);
  PERFORM private.ge_verrouiller('foyer', coalesce(v_foyer, p_eleve));
  PERFORM private.ge_verrouiller('eleve', p_eleve);

  SELECT p.gender::text, true INTO v_avant, v_trouve
    FROM public.profiles p WHERE p.id = p_eleve AND p.deleted_at IS NULL FOR UPDATE;
  IF NOT coalesce(v_trouve, false) THEN
    RAISE EXCEPTION 'GenreNonAutorise' USING ERRCODE = '42501';
  END IF;
  IF v_avant IS NOT NULL THEN
    -- Une fois pose, seule la direction change le genre.
    INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
    VALUES ('renseigner_genre_eleve', v_acteur, 'eleve', p_eleve, v_foyer, 'refuse', 'genre_deja_renseigne', '{}'::jsonb);
    RETURN private.ge_reponse(false, 'genre_deja_renseigne', '{}'::jsonb, '{}'::jsonb);
  END IF;

  UPDATE public.profiles SET gender = p_genre::public.gender WHERE id = p_eleve AND gender IS NULL;

  INSERT INTO private.ge_journal (geste, acteur_id, cible_type, cible_id, foyer_id, issue, code, details)
  VALUES ('renseigner_genre_eleve', v_acteur, 'eleve', p_eleve, v_foyer, 'fait', 'genre_renseigne',
          pg_catalog.jsonb_build_object('genre', p_genre));
  PERFORM public.log_sensitive_access('renseigner_genre_eleve', 'profiles', p_eleve::text,
            pg_catalog.jsonb_build_object('eleve_id', p_eleve));

  v_reponse := private.ge_reponse(true, 'genre_renseigne', '{}'::jsonb,
                 pg_catalog.jsonb_build_object('eleve', p_eleve, 'genre', p_genre));
  INSERT INTO private.ge_idempotence (acteur_id, cle, geste, empreinte, reponse)
  VALUES (v_acteur, p_cle, 'renseigner_genre_eleve', v_emp, v_reponse);
  RETURN v_reponse;
END;
$function$;

ALTER FUNCTION public.renseigner_genre_eleve(uuid, text, uuid) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.renseigner_genre_eleve(uuid, text, uuid) FROM PUBLIC, anon, service_role;
DO $agent$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
    REVOKE ALL ON FUNCTION public.renseigner_genre_eleve(uuid, text, uuid) FROM agent_ro;
  END IF;
END
$agent$;
GRANT EXECUTE ON FUNCTION public.renseigner_genre_eleve(uuid, text, uuid) TO authenticated;

COMMENT ON FUNCTION public.renseigner_genre_eleve(uuid, text, uuid) IS
  'VT-STOCK: guard_type=ROLE_POSITIVE_TEMPLATE; tuteur du foyer ou eleve adulte pour lui-meme (app_account_valid, peut_decrire_apprenant) ; pose profiles.gender seulement s''il est vide ; idempotente par p_cle ; journal ; date=2026-12-01.';

DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure := 'public.renseigner_genre_eleve(uuid,text,uuid)'::pg_catalog.regprocedure;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.prosecdef AND p.provolatile = 'v'
                   AND p.proowner = 'postgres'::pg_catalog.regrole AND p.proconfig @> ARRAY['search_path=""']) THEN
    RAISE EXCEPTION 'VT-STOCK genre : fonction mal formee';
  END IF;
  IF pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', v_f, 'EXECUTE')
     OR NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'VT-STOCK genre : droits inattendus';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro')
     AND pg_catalog.has_function_privilege('agent_ro', v_f, 'EXECUTE') THEN
    RAISE EXCEPTION 'VT-STOCK genre : agent_ro peut ecrire un genre';
  END IF;
END
$postflight$;
