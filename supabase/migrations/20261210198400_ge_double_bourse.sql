-- GE V1-GESTES-SUITE (29/11/2026) : le geste "Profil en double" (20261210198100, decision K11) et la bourse du double.
--
-- Constat en production (lecture seule, 29/11) : une famille ou le double porte une bourse active (acces offert, 100 %,
-- trois mois) et le profil garde porte exactement la meme, accordee la meme minute. Le geste refusait
-- (historique_a_fusionner, bourses = 1) : private.ge_double_historique comptait toute ligne de public.bourses_eleves,
-- retiree comprise, comme un historique a fusionner.
--
-- K11 precise par le pilote (29/11) :
--   - une bourse RETIREE du double ne compte pas ;
--   - une bourse ACTIVE du double (retiree_le vide, comme la lit public.retirer_bourse) ne bloque pas si le profil garde
--     porte une bourse active de meme nature, couvrant au moins les memes mois (mois_debut au plus tot, mois_fin au plus
--     tard), avec un pour_mille au moins egal, ou, pour un prix special en montant, le meme montant dans la meme
--     devise. Le geste ferme alors la bourse du double comme public.retirer_bourse la ferme (retiree_le, retiree_par ;
--     rien n'est supprime) et l'inverse (public.retablir_profil_double) la rouvre ;
--   - sinon, refus bourse_a_reporter ("Reportez d'abord la bourse sur le profil garde"). Si le double porte en plus un
--     autre historique, le refus reste historique_a_fusionner (la fusion est le cas le plus fort), avec dans ses
--     parametres le nombre de bourses sans equivalent ("bourses"), que l'ecran montre.
--
-- Ce que le fichier pose :
--   1. private.ge_double_bourse_equivalente(p_bourse, p_garde) : la regle, en un seul endroit, pour la verification,
--      l'apercu et le geste (aide privee STABLE, aucun droit pour les roles de l'API) ;
--   2. private.ge_double_historique : "bourses" ne compte que les bourses actives ;
--   3. private.ge_double_verif : la bourse sans equivalent refuse (bourse_a_reporter), la bourse equivalente ne compte
--      pas dans historique_a_fusionner ;
--   4. private.ge_double_effets : "boursesFermees" (0 ou 1 : une seule bourse active par profil, index
--      bourses_eleves_une_active), lu par l'apercu ("Bourse du profil retire fermee (le profil garde a la meme)") ;
--   5. public.retirer_profil_double (version de 20261210198200, son ordre des verrous garde) : les bourses actives du
--      double et du garde sont verrouillees en dernier (apres les profils : aucun autre ecrivain ne verrouille ces
--      lignes ; public.retirer_bourse ne peut plus retirer la bourse du garde entre la verification et la fermeture) ;
--      la bourse equivalente du double est fermee ; son identifiant est garde dans private.corrections_comptes
--      (avant.annule.bourses) ; la reponse dit boursesFermees ;
--   6. public.retablir_profil_double : rouvre la bourse fermee par le retrait (et elle seule), si le profil n'en porte
--      pas d'autre active entre-temps (une seule bourse active par profil) ; la reponse dit boursesRouvertes.
--
-- Releve fait avant d'ecrire (production, 29/11) : le seul declencheur de public.bourses_eleves est
-- bourses_eleves_leve_suspension, AFTER INSERT (lever une suspension d'acces) : fermer ou rouvrir une bourse ne
-- declenche rien. Seul public.retirer_bourse ecrit dans cette table par UPDATE ; aucune fonction n'en verrouille les
-- lignes (FOR UPDATE ou FOR SHARE).
--
-- Preflight : md5(prosrc) de production des cinq fonctions retouchees (lus le 29/11, apres 20261210198200), la forme
-- de public.bourses_eleves et ses declencheurs ; arret si l'un differe. Memes attributs (SECURITY DEFINER, proprietaire
-- postgres, search_path vide, VOLATILE pour les gestes, STABLE pour les aides) et memes droits. Aucune donnee touchee a
-- l'installation. Aucun caractere non ASCII. Mots d'effacement : 0 ; sans BEGIN ni COMMIT de premier niveau.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
DECLARE
  v_attendu constant jsonb := pg_catalog.jsonb_build_object(
    'private.ge_double_historique(uuid)', 'a48fa36546e1470ceff3df41608fd4a8',
    'private.ge_double_verif(uuid,uuid,uuid)', 'c4b7a51407ff2fb478861827f80cb67a',
    'private.ge_double_effets(uuid,uuid)', '1f7125814343c225e62284b8bd7c1c04',
    'public.retirer_profil_double(uuid,uuid,text,uuid)', '629eadad6e096c05e72cdaf7bda825f6',
    'public.retablir_profil_double(uuid,text,uuid)', 'a966c279abe9ae044b74b5ea849d7e84');
  v_f text;
  v_md5 text;
BEGIN
  FOR v_f IN SELECT pg_catalog.jsonb_object_keys(v_attendu) LOOP
    IF pg_catalog.to_regprocedure(v_f) IS NULL THEN
      RAISE EXCEPTION 'GE-DOUBLE-BOURSE : % manque, installer d''abord 20261210198100 et 20261210198200', v_f;
    END IF;
    SELECT pg_catalog.md5(p.prosrc) INTO v_md5 FROM pg_catalog.pg_proc p WHERE p.oid = pg_catalog.to_regprocedure(v_f);
    IF v_md5 IS DISTINCT FROM v_attendu ->> v_f THEN
      RAISE EXCEPTION 'GE-DOUBLE-BOURSE : % n''est plus celle relue en production (md5 %), relire', v_f, v_md5;
    END IF;
  END LOOP;
  IF pg_catalog.to_regprocedure('private.ge_double_bourse_equivalente(uuid,uuid)') IS NOT NULL THEN
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : private.ge_double_bourse_equivalente existe deja';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM information_schema.columns c
       WHERE c.table_schema = 'public' AND c.table_name = 'bourses_eleves'
         AND c.column_name IN ('id', 'profile_id', 'nature', 'pour_mille', 'montant_mineur', 'devise', 'mois_debut',
                               'mois_fin', 'retiree_le', 'retiree_par')) <> 10 THEN
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : la forme de public.bourses_eleves a change, relire';
  END IF;
  -- Une seule bourse active par profil : l'inverse ne rouvre qu'une bourse, si aucune autre n'est active.
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_indexes i
                  WHERE i.schemaname = 'public' AND i.tablename = 'bourses_eleves'
                    AND i.indexname = 'bourses_eleves_une_active'
                    AND i.indexdef LIKE '%UNIQUE%(profile_id)%WHERE (retiree_le IS NULL)%') THEN
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : l''index bourses_eleves_une_active a change, relire';
  END IF;
  -- Fermer ou rouvrir une bourse (UPDATE) ne doit rien declencher : aucun declencheur UPDATE sur la table.
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_trigger t
              WHERE t.tgrelid = 'public.bourses_eleves'::pg_catalog.regclass AND NOT t.tgisinternal
                AND (t.tgtype & 16) <> 0) THEN
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : un declencheur UPDATE existe sur public.bourses_eleves, relire';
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
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : ancre % trouvee % fois (% attendue)', p_nom, v_n, p_n;
  END IF;
  RETURN pg_catalog.replace(p_def, p_avant, p_apres);
END;
$f$;

-- ---------------------------------------------------------------------------
-- 1. La regle, en un seul endroit
-- ---------------------------------------------------------------------------
-- Vrai si la bourse [p_bourse] est active et que le profil [p_garde] porte une bourse active equivalente : meme nature,
-- couvrant au moins les memes mois, avec un pour_mille au moins egal (ou, pour un prix special en montant, le meme
-- montant dans la meme devise). Une bourse retiree du garde ne compte pas.
CREATE FUNCTION private.ge_double_bourse_equivalente(p_bourse uuid, p_garde uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1
      FROM public.bourses_eleves d
      JOIN public.bourses_eleves g
        ON g.profile_id = p_garde AND g.id <> d.id AND g.retiree_le IS NULL
       AND g.nature = d.nature
       AND g.mois_debut <= d.mois_debut AND g.mois_fin >= d.mois_fin
       AND ((d.pour_mille IS NOT NULL AND g.pour_mille IS NOT NULL AND g.pour_mille >= d.pour_mille)
            OR (d.montant_mineur IS NOT NULL AND g.montant_mineur = d.montant_mineur AND g.devise = d.devise))
     WHERE d.id = p_bourse AND d.retiree_le IS NULL);
$function$;

-- ---------------------------------------------------------------------------
-- 2. private.ge_double_historique : seules les bourses actives
-- ---------------------------------------------------------------------------
DO $historique$
DECLARE
  v_f constant regprocedure := 'private.ge_double_historique(uuid)'::regprocedure;
BEGIN
  EXECUTE pg_temp.remplacer(pg_catalog.pg_get_functiondef(v_f),
$a$    'bourses', (SELECT pg_catalog.count(*) FROM public.bourses_eleves x WHERE x.profile_id = p_double),$a$,
$b$    'bourses', (SELECT pg_catalog.count(*) FROM public.bourses_eleves x
                 WHERE x.profile_id = p_double AND x.retiree_le IS NULL),$b$,
    1, 'historique');
END
$historique$;

-- ---------------------------------------------------------------------------
-- 3. private.ge_double_verif : bourse equivalente (fermee par le geste) ou bourse a reporter
-- ---------------------------------------------------------------------------
DO $verif$
DECLARE
  v_f constant regprocedure := 'private.ge_double_verif(uuid,uuid,uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  v_mois jsonb;
BEGIN$a$,
$b$  v_mois jsonb;
  v_reporter bigint;
BEGIN$b$,
    1, 'declarations');

  v_def := pg_temp.remplacer(v_def,
$a$  v_h := private.ge_double_historique(p_double);
  SELECT pg_catalog.count(*) INTO v_n
    FROM pg_catalog.jsonb_each(v_h) e
   WHERE (e.key = 'progression' AND (e.value #>> '{}')::bigint > 1)
      OR (e.key <> 'progression' AND (e.value #>> '{}')::bigint > 0);
  IF v_n > 0 THEN
    RETURN pg_catalog.jsonb_build_object('code', 'historique_a_fusionner', 'params', v_h);
  END IF;$a$,
$b$  -- V1-GESTES-SUITE (20261210198400, K11 precise par le pilote) : une bourse active du double que le profil garde
  -- porte a l'identique ou mieux (private.ge_double_bourse_equivalente) ne bloque pas, le geste la ferme ; une bourse
  -- active sans equivalent est comptee dans "bourses" (ce que l'ecran montre) et refuse le geste (bourse_a_reporter),
  -- sauf si un autre historique impose deja la fusion ; une bourse retiree ne compte pas.
  v_h := private.ge_double_historique(p_double);
  SELECT pg_catalog.count(*) INTO v_reporter
    FROM public.bourses_eleves b
   WHERE b.profile_id = p_double AND b.retiree_le IS NULL
     AND NOT private.ge_double_bourse_equivalente(b.id, p_garde);
  v_h := v_h || pg_catalog.jsonb_build_object('bourses', v_reporter);
  SELECT pg_catalog.count(*) INTO v_n
    FROM pg_catalog.jsonb_each(v_h) e
   WHERE (e.key = 'progression' AND (e.value #>> '{}')::bigint > 1)
      OR (e.key NOT IN ('progression', 'bourses') AND (e.value #>> '{}')::bigint > 0);
  IF v_n > 0 THEN
    RETURN pg_catalog.jsonb_build_object('code', 'historique_a_fusionner', 'params', v_h);
  END IF;
  IF v_reporter > 0 THEN
    RETURN pg_catalog.jsonb_build_object('code', 'bourse_a_reporter',
      'params', pg_catalog.jsonb_build_object('bourses', v_reporter));
  END IF;$b$,
    1, 'bourses');

  EXECUTE v_def;
END
$verif$;

-- ---------------------------------------------------------------------------
-- 4. private.ge_double_effets : la bourse que le geste ferme
-- ---------------------------------------------------------------------------
DO $effets$
DECLARE
  v_f constant regprocedure := 'private.ge_double_effets(uuid,uuid)'::regprocedure;
BEGIN
  EXECUTE pg_temp.remplacer(pg_catalog.pg_get_functiondef(v_f),
$a$    'seancesConservees', (SELECT pg_catalog.count(DISTINCT sp.session_id) FROM public.session_participants sp$a$,
$b$    -- V1-GESTES-SUITE (20261210198400) : la bourse active du double que le geste ferme, parce que le profil garde porte
    -- la meme (0 ou 1 : une seule bourse active par profil).
    'boursesFermees', (SELECT pg_catalog.count(*) FROM public.bourses_eleves b
                        WHERE b.profile_id = p_double AND b.retiree_le IS NULL
                          AND private.ge_double_bourse_equivalente(b.id, p_garde)),
    'seancesConservees', (SELECT pg_catalog.count(DISTINCT sp.session_id) FROM public.session_participants sp$b$,
    1, 'effets');
END
$effets$;

-- ---------------------------------------------------------------------------
-- 5. public.retirer_profil_double : verrou des bourses, fermeture de la bourse equivalente
-- ---------------------------------------------------------------------------
DO $retirer$
DECLARE
  v_f constant regprocedure := 'public.retirer_profil_double(uuid,uuid,text,uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  v_commandes uuid[];
  v_mois_verrous date[];
BEGIN$a$,
$b$  v_commandes uuid[];
  v_mois_verrous date[];
  v_bourses jsonb;
BEGIN$b$,
    1, 'declarations');

  v_def := pg_temp.remplacer(v_def,
$a$  -- L'etat relu apres tous les verrous : un foyer, un mois facture au double ou une commande en cours apparu$a$,
$b$  --   4. (V1-GESTES-SUITE, 20261210198400) les bourses actives du double et du garde, en dernier : la bourse du
  --      garde ne peut plus etre retiree (public.retirer_bourse) entre la verification et la fermeture de celle du
  --      double. Aucun autre ecrivain ne verrouille ces lignes.
  PERFORM 1 FROM public.bourses_eleves b
   WHERE b.profile_id IN (p_double, p_garde) AND b.retiree_le IS NULL
   ORDER BY b.id
     FOR UPDATE;
  -- L'etat relu apres tous les verrous : un foyer, un mois facture au double ou une commande en cours apparu$b$,
    1, 'verrou des bourses');

  v_def := pg_temp.remplacer(v_def,
$a$  -- 2. Classes, places des seances a venir, pauses, depart, ligne de la demande : l'aide des corrections de comptes.$a$,
$b$  -- 1 bis. (V1-GESTES-SUITE, 20261210198400) Sa bourse active, quand le profil garde porte la meme (meme nature, au
  --    moins les memes mois, au moins la meme remise) : fermee comme public.retirer_bourse la ferme (retiree_le,
  --    retiree_par), jamais supprimee ; l'inverse la rouvre. Une bourse sans equivalent a deja refuse le geste.
  WITH b AS (
    UPDATE public.bourses_eleves b
       SET retiree_le = v_maintenant, retiree_par = v_acteur
     WHERE b.profile_id = p_double AND b.retiree_le IS NULL
       AND private.ge_double_bourse_equivalente(b.id, p_garde)
    RETURNING b.id)
  SELECT coalesce(pg_catalog.jsonb_agg(b.id ORDER BY b.id), '[]'::jsonb) INTO v_bourses FROM b;

  -- 2. Classes, places des seances a venir, pauses, depart, ligne de la demande : l'aide des corrections de comptes.$b$,
    1, 'fermeture de la bourse');

  v_def := pg_temp.remplacer(v_def,
$a$(v_sortie -> 'defaire') || pg_catalog.jsonb_build_object('factures', v_factures)),$a$,
$b$(v_sortie -> 'defaire') || pg_catalog.jsonb_build_object('factures', v_factures, 'bourses', v_bourses)),$b$,
    1, 'avant');

  v_def := pg_temp.remplacer(v_def,
$a$    'rangARevoirProfils', v_effets -> 'rangARevoirProfils',$a$,
$b$    'rangARevoirProfils', v_effets -> 'rangARevoirProfils',
    'boursesFermees', pg_catalog.jsonb_array_length(v_bourses),$b$,
    1, 'reponse');

  EXECUTE v_def;
END
$retirer$;

-- ---------------------------------------------------------------------------
-- 6. public.retablir_profil_double : la bourse fermee par le retrait est rouverte
-- ---------------------------------------------------------------------------
DO $retablir$
DECLARE
  v_f constant regprocedure := 'public.retablir_profil_double(uuid,text,uuid)'::regprocedure;
  v_def text := pg_catalog.pg_get_functiondef(v_f);
BEGIN
  v_def := pg_temp.remplacer(v_def,
$a$  v_id uuid := pg_catalog.gen_random_uuid();
  v_titulaire uuid;
BEGIN$a$,
$b$  v_id uuid := pg_catalog.gen_random_uuid();
  v_titulaire uuid;
  v_bourses integer := 0;
BEGIN$b$,
    1, 'declarations');

  v_def := pg_temp.remplacer(v_def,
$a$  IF p_double IS NOT NULL THEN PERFORM private.ge_verrouiller('eleve', p_double); END IF;

  v_v := private.ge_double_verif_retablir(p_double);$a$,
$b$  IF p_double IS NOT NULL THEN PERFORM private.ge_verrouiller('eleve', p_double); END IF;
  -- V1-GESTES-SUITE (20261210198400) : les bourses du profil, apres le profil (le meme ordre que le retrait).
  PERFORM 1 FROM public.bourses_eleves b WHERE b.profile_id = p_double ORDER BY b.id FOR UPDATE;

  v_v := private.ge_double_verif_retablir(p_double);$b$,
    1, 'verrou des bourses');

  v_def := pg_temp.remplacer(v_def,
$a$  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'retablir_profil_double',$a$,
$b$  -- V1-GESTES-SUITE (20261210198400) : la bourse que le retrait avait fermee (le profil garde portait la meme), et
  -- seulement celle-la, si le profil n'en porte pas d'autre active entre-temps (une seule bourse active par profil).
  UPDATE public.bourses_eleves b SET retiree_le = NULL, retiree_par = NULL
   WHERE b.profile_id = p_double AND b.retiree_le IS NOT NULL
     AND b.id IN (SELECT pg_catalog.jsonb_array_elements_text(coalesce(v_annule -> 'bourses', '[]'::jsonb))::uuid)
     AND NOT EXISTS (SELECT 1 FROM public.bourses_eleves o WHERE o.profile_id = p_double AND o.retiree_le IS NULL);
  GET DIAGNOSTICS v_bourses = ROW_COUNT;

  INSERT INTO private.corrections_comptes (id, geste, profile_id, foyer_id, acteur_id, cle, avant, apres)
  VALUES (v_id, 'retablir_profil_double',$b$,
    1, 'reouverture de la bourse');

  v_def := pg_temp.remplacer(v_def,
$a$pg_catalog.jsonb_build_object('double', p_double, 'foyer', v_foyer) || v_effets);$a$,
$b$pg_catalog.jsonb_build_object('double', p_double, 'foyer', v_foyer, 'boursesRouvertes', v_bourses) || v_effets);$b$,
    1, 'reponse');

  EXECUTE v_def;
END
$retablir$;

-- ---------------------------------------------------------------------------
-- 7. Proprietaire, droits, commentaires
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_double_bourse_equivalente(uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_historique(uuid)'::pg_catalog.regprocedure,
    'private.ge_double_verif(uuid,uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f,
      'V1-FAMILLE-GESTES (profil en double), retouchee ou posee par V1-GESTES-SUITE (20261210198400 : une bourse active du double ne bloque pas si le profil garde porte la meme ; sinon bourse_a_reporter ; une bourse retiree ne compte pas): guard_type=PRIVATE_HELPER; owner=postgres; search_path=""; STABLE; aucun droit pour les roles de l''API; date=2026-11-29.');
  END LOOP;

  FOREACH v_f IN ARRAY ARRAY[
    'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.retablir_profil_double(uuid,text,uuid)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
    EXECUTE pg_catalog.format('COMMENT ON FUNCTION %s IS %L', v_f, pg_catalog.format(
      'V1-FAMILLE-GESTES (K11, profil en double), retouchee par V1-DOUBLE-VERROUS (20261210198200 : ordre des verrous) et V1-GESTES-SUITE (20261210198400 : la bourse du double, fermee si le profil garde porte la meme, rouverte par l''inverse ; sinon refus bourse_a_reporter): signature=%s; guard_type=CAPACITE:comptes.corriger; owner=postgres; search_path=""; VOLATILE; date=2026-11-29. Transaction unique, motif, cle d''idempotence, reponse uniforme CONTRAT-V1 1.2, rien n''est supprime, aucune anonymisation. Must-pass: supabase/tests/scenarios_ge_famille_gestes.sql, supabase/tests/concurrence_ge_double_verrous.sh.',
      v_f::text));
  END LOOP;
END
$droits$;

-- ---------------------------------------------------------------------------
-- 8. Postflight : attributs, droits, ASCII, ancres, ordre des verrous
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
  v_src text;
  v_avant constant jsonb := pg_catalog.jsonb_build_object(
    'private.ge_double_historique(uuid)', 'a48fa36546e1470ceff3df41608fd4a8',
    'private.ge_double_verif(uuid,uuid,uuid)', 'c4b7a51407ff2fb478861827f80cb67a',
    'private.ge_double_effets(uuid,uuid)', '1f7125814343c225e62284b8bd7c1c04',
    'public.retirer_profil_double(uuid,uuid,text,uuid)', '629eadad6e096c05e72cdaf7bda825f6',
    'public.retablir_profil_double(uuid,text,uuid)', 'a966c279abe9ae044b74b5ea849d7e84');
  v_k text;
  v_adv integer;
  v_cmd integer;
  v_fac integer;
  v_gev integer;
  v_bou integer;
  v_relu integer;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.ge_double_bourse_equivalente(uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_historique(uuid)'::pg_catalog.regprocedure,
    'private.ge_double_verif(uuid,uuid,uuid)'::pg_catalog.regprocedure,
    'private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure,
    'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure,
    'public.retablir_profil_double(uuid,text,uuid)'::pg_catalog.regprocedure
  ] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                    WHERE p.oid = v_f AND p.prosecdef
                      AND p.proowner = 'postgres'::pg_catalog.regrole
                      AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'GE-DOUBLE-BOURSE : % n''est pas SECURITY DEFINER, a postgres, search_path vide', v_f;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f AND p.prosrc ~ '[^[:ascii:]]') THEN
      RAISE EXCEPTION 'GE-DOUBLE-BOURSE : % porte un caractere non ASCII dans son code', v_f;
    END IF;
    IF v_f::text LIKE 'private.%' THEN
      IF (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = v_f) <> 's' THEN
        RAISE EXCEPTION 'GE-DOUBLE-BOURSE : l''aide % doit rester STABLE', v_f;
      END IF;
      FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
        IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
           AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
          RAISE EXCEPTION 'GE-DOUBLE-BOURSE : % peut executer l''aide privee %', v_role, v_f;
        END IF;
      END LOOP;
      -- Une aide n'ecrit rien (elles sont lues par apercu_correction, lecture STABLE).
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
                  WHERE p.oid = v_f
                    AND p.prosrc ~* '\m(insert\s+into|update\s+[a-z_.]+\s+set|log_sensitive_access|ge_journal)\M') THEN
        RAISE EXCEPTION 'GE-DOUBLE-BOURSE : l''aide % ne doit rien ecrire', v_f;
      END IF;
    ELSE
      IF (SELECT p.provolatile FROM pg_catalog.pg_proc p WHERE p.oid = v_f) <> 'v' THEN
        RAISE EXCEPTION 'GE-DOUBLE-BOURSE : le geste % doit rester VOLATILE', v_f;
      END IF;
      FOREACH v_role IN ARRAY ARRAY['public', 'anon', 'service_role', 'agent_ro'] LOOP
        IF (v_role = 'public' OR EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role))
           AND pg_catalog.has_function_privilege(v_role, v_f, 'EXECUTE') THEN
          RAISE EXCEPTION 'GE-DOUBLE-BOURSE : % peut executer %', v_role, v_f;
        END IF;
      END LOOP;
      IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE') THEN
        RAISE EXCEPTION 'GE-DOUBLE-BOURSE : authenticated ne peut pas executer %', v_f;
      END IF;
    END IF;
  END LOOP;
  -- Chaque fonction retouchee l'a bien ete.
  FOR v_k IN SELECT pg_catalog.jsonb_object_keys(v_avant) LOOP
    IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p
         WHERE p.oid = pg_catalog.to_regprocedure(v_k)) = v_avant ->> v_k THEN
      RAISE EXCEPTION 'GE-DOUBLE-BOURSE : % n''a pas ete retouchee', v_k;
    END IF;
  END LOOP;
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.ge_double_verif(uuid,uuid,uuid)'::pg_catalog.regprocedure),
                       '''code'', ''bourse_a_reporter''') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.ge_double_effets(uuid,uuid)'::pg_catalog.regprocedure),
                          '''boursesFermees''') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.ge_double_historique(uuid)'::pg_catalog.regprocedure),
                          'x.profile_id = p_double AND x.retiree_le IS NULL') = 0
     OR pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.retablir_profil_double(uuid,text,uuid)'::pg_catalog.regprocedure),
                          '''boursesRouvertes'', v_bourses') = 0 THEN
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : une retouche par ancre n''a pas pris';
  END IF;
  -- L'ordre des verrous du retrait (20261210198200) est garde, et les bourses viennent apres les profils, avant la
  -- relecture de l'etat.
  SELECT p.prosrc INTO v_src FROM pg_catalog.pg_proc p
   WHERE p.oid = 'public.retirer_profil_double(uuid,uuid,text,uuid)'::pg_catalog.regprocedure;
  v_adv := pg_catalog.strpos(v_src, 'hashtextextended(''ge:foyer:'' || v_foyer::text, 0)');
  v_cmd := pg_catalog.strpos(v_src, 'FROM public.commandes_recharge c');
  v_fac := pg_catalog.strpos(v_src, '''facturation:'' || v_foyer::text');
  v_gev := pg_catalog.strpos(v_src, 'private.ge_verrouiller(''eleve'', p_garde); END IF;');
  v_bou := pg_catalog.strpos(v_src, 'WHERE b.profile_id IN (p_double, p_garde) AND b.retiree_le IS NULL');
  v_relu := pg_catalog.strpos(v_src, '-- L''etat relu apres tous les verrous');
  IF NOT (0 < v_adv AND v_adv < v_cmd AND v_cmd < v_fac AND v_fac < v_gev AND v_gev < v_bou AND v_bou < v_relu) THEN
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : ordre des verrous inattendu (% % % % % %)', v_adv, v_cmd, v_fac, v_gev, v_bou, v_relu;
  END IF;
  IF pg_catalog.strpos(v_src, '''bourses'', v_bourses') = 0
     OR pg_catalog.strpos(v_src, '''boursesFermees'', pg_catalog.jsonb_array_length(v_bourses)') = 0
     OR pg_catalog.strpos(v_src, 'SET retiree_le = v_maintenant, retiree_par = v_acteur') = 0 THEN
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : la fermeture de la bourse n''a pas pris dans le retrait';
  END IF;
  -- apercu_correction reste une lecture STABLE qui lit la verification et les effets.
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p
              WHERE p.oid = 'public.apercu_correction(text,uuid,jsonb)'::pg_catalog.regprocedure
                AND (p.provolatile <> 's' OR pg_catalog.strpos(p.prosrc, 'private.ge_double_effets(') = 0
                     OR pg_catalog.strpos(p.prosrc, 'private.ge_double_verif(') = 0)) THEN
    RAISE EXCEPTION 'GE-DOUBLE-BOURSE : apercu_correction doit rester STABLE et lire la verification et les effets';
  END IF;
END
$postflight$;
