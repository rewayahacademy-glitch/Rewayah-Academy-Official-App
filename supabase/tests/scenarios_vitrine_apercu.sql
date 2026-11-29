-- GE V2-VITRINE VT-D : l'apercu de la direction, la file des choix de classe, le placement en un clic.
--   1 apercu : refus sans capacite (famille, anonyme) ; avec la capacite, MEMES cartes que vitrine_pour_eleve pour le meme eleve
--     (meme projection private.vitrine_pour) ; parametres invalides refuses ;
--   2 file : la demande « classe » ouverte y figure avec sa classe ; refusee sans capacite ;
--   3 placement en un clic : la porte place, la demande passe a classe_validee (groupe_id), la file la perd ;
--     rejouer la meme cle : un seul effet ; une demande deja traitee : refus nomme ;
--   4 refus de la porte : classe pleine -> refus nomme classe_pleine, la demande reste ouverte, personne n'est place ;
--   5 droits : aucun EXECUTE pour anon ni service_role, SECURITY DEFINER, search_path vide, catalogue des gestes.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Rien ne survit.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Les cartes sans l'enveloppe : l'apercu et la porte famille doivent etre identiques mot pour mot.
CREATE FUNCTION pg_temp.apercu(p_eleve uuid) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.apercu_vitrine_eleve(p_eleve, NULL, NULL, NULL, 12);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;

CREATE FUNCTION pg_temp.apercu_erreur(p_eleve uuid, p_taille integer DEFAULT 12) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_code text;
BEGIN
  BEGIN
    SET LOCAL ROLE authenticated;
    PERFORM public.apercu_vitrine_eleve(p_eleve, NULL, NULL, NULL, p_taille);
    RESET ROLE;
    RETURN 'aucune erreur';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_code = RETURNED_SQLSTATE;
    RESET ROLE;
    RETURN v_code;
  END;
END $$;

CREATE FUNCTION pg_temp.file_dir() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.choix_classe_vitrine(0, 50);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;

CREATE FUNCTION pg_temp.placer_choix(p_demande uuid, p_cle uuid DEFAULT gen_random_uuid()) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.placer_choix_classe(p_demande, 'choix de la famille', p_cle);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;

-- ===== 1 : l'apercu est la meme projection
DO $cas$ DECLARE adm uuid; ens uuid; c uuid; f uuid; e uuid; g uuid; a jsonb; v jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Apercu', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3], ARRAY[18, 18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 2, 'female');
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2, 4], 17);
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  -- la famille
  PERFORM pg_temp.etre_tuteur(g, f);
  v := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(jsonb_array_length(v -> 'cartes') >= 1, 'la famille voit au moins une carte');
  -- la famille n'a pas la capacite de la direction
  PERFORM pg_temp.verifier(pg_temp.apercu_erreur(e) = '42501', 'la famille ne peut pas ouvrir l''apercu : 42501');
  -- la direction
  PERFORM pg_temp.admin();
  a := pg_temp.apercu(e);
  PERFORM pg_temp.verifier(a -> 'cartes' = v -> 'cartes', 'memes cartes que la porte de la famille : ' || (a -> 'cartes')::text || ' / ' || (v -> 'cartes')::text);
  PERFORM pg_temp.verifier((SELECT array_agg(k ORDER BY k) FROM jsonb_object_keys(a) k) = (SELECT array_agg(k ORDER BY k) FROM jsonb_object_keys(v) k),
                           'memes cles de reponse (liste blanche)');
  PERFORM pg_temp.verifier(pg_temp.apercu_erreur(e, 99) = '22023', 'taille hors bornes : 22023');
  PERFORM pg_temp.verifier(pg_temp.apercu_erreur(gen_random_uuid()) = '22023', 'eleve inconnu : 22023');
  PERFORM pg_temp.verifier(pg_temp.apercu_erreur(NULL) = '22023', 'eleve nul : 22023');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 2 et 3 : la file et le placement en un clic
DO $cas$ DECLARE adm uuid; ens uuid; c uuid; f uuid; e uuid; g uuid; t text; r jsonb; d uuid; q jsonb; k uuid := gen_random_uuid(); BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Un clic', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3], ARRAY[18, 18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 2, 'female');
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  t := pg_temp.carte_de(pg_temp.vitrine(e), 'place');
  PERFORM pg_temp.verifier(t IS NOT NULL, 'une carte « place » pour la famille');
  r := pg_temp.choisir(e, t);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'demande_envoyee', 'la famille choisit : ' || r::text);
  -- la famille ne lit pas la file
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SET LOCAL ROLE authenticated; SELECT public.choix_classe_vitrine(0, 10)') = '42501', 'la famille ne lit pas la file : 42501');
  RESET ROLE;
  PERFORM pg_temp.admin();
  q := pg_temp.file_dir();
  PERFORM pg_temp.verifier((q ->> 'total')::integer = 1 AND jsonb_array_length(q -> 'lignes') = 1, 'la file a une ligne : ' || q::text);
  d := (q -> 'lignes' -> 0 ->> 'demande_id')::uuid;
  PERFORM pg_temp.verifier((q -> 'lignes' -> 0 -> 'classe' ->> 'id')::uuid = c AND (q -> 'lignes' -> 0 ->> 'peut_placer')::boolean
                           AND (q -> 'lignes' -> 0 -> 'eleve' ->> 'id')::uuid = e, 'la ligne porte la classe visee et la capacite de placer');
  -- un clic
  r := pg_temp.placer_choix(d, k);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'placer : fait : ' || r::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM public.groupe_membres WHERE groupe_id = c AND student_id = e AND left_at IS NULL), 'l''eleve est membre de la classe');
  PERFORM pg_temp.verifier((SELECT etat = 'classe_validee' AND groupe_id = c FROM public.demandes_horaires_famille WHERE id = d), 'la demande est classe_validee, groupe_id pose');
  PERFORM pg_temp.verifier((pg_temp.file_dir() ->> 'total')::integer = 0, 'la file ne la montre plus');
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.ge_journal WHERE geste = 'placer_choix_classe' AND issue = 'fait' AND cible_id = d) = 1, 'une ligne de journal');
  -- meme cle : rejoue, un seul effet
  r := pg_temp.placer_choix(d, k);
  PERFORM pg_temp.verifier((r ->> 'rejoue')::boolean, 'meme cle : rejoue : ' || r::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.groupe_membres WHERE groupe_id = c AND student_id = e) = 1, 'un seul membre');
  -- autre cle, demande deja traitee : refus nomme
  r := pg_temp.placer_choix(d);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'demande_deja_traitee', 'deja traitee : refus nomme : ' || r::text);
  -- une demande inconnue
  r := pg_temp.placer_choix(gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'introuvable', 'inconnue : introuvable : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('2-3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 4 : la porte refuse (classe remplie entre-temps) : refus nomme, la demande reste ouverte
DO $cas$ DECLARE adm uuid; ens uuid; c uuid; fa uuid; fb uuid; ea uuid; eb uuid; ga uuid; gb uuid; ta text; tb text; r jsonb; q jsonb; da uuid; db uuid; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Derniere', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 4, 'female');
  fa := pg_temp.mk_foyer(); fb := pg_temp.mk_foyer();
  ea := pg_temp.fillette(fa); eb := pg_temp.fillette(fb); ga := pg_temp.mk_tuteur(fa); gb := pg_temp.mk_tuteur(fb);
  PERFORM pg_temp.etre_tuteur(ga, fa); ta := pg_temp.carte_de(pg_temp.vitrine(ea), 'place'); PERFORM pg_temp.choisir(ea, ta);
  PERFORM pg_temp.etre_tuteur(gb, fb); tb := pg_temp.carte_de(pg_temp.vitrine(eb), 'place'); PERFORM pg_temp.choisir(eb, tb);
  PERFORM pg_temp.admin();
  q := pg_temp.file_dir();
  PERFORM pg_temp.verifier((q ->> 'total')::integer = 2, 'deux choix dans la file');
  SELECT id INTO da FROM public.demandes_horaires_famille WHERE eleve_id = ea AND source = 'classe';
  SELECT id INTO db FROM public.demandes_horaires_famille WHERE eleve_id = eb AND source = 'classe';
  r := pg_temp.placer_choix(da);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'A est placee : ' || r::text);
  r := pg_temp.placer_choix(db);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'classe_pleine', 'B : refus nomme classe_pleine : ' || r::text);
  PERFORM pg_temp.verifier(r -> 'params' -> 'raisons' ? 'classe_pleine', 'les raisons sont rendues : ' || r::text);
  PERFORM pg_temp.verifier((SELECT etat = 'envoyee' AND groupe_id IS NULL FROM public.demandes_horaires_famille WHERE id = db), 'la demande de B reste ouverte');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.groupe_membres WHERE groupe_id = c AND student_id = eb), 'B n''est pas placee');
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.groupe_membres WHERE groupe_id = c AND left_at IS NULL) = 5, 'une seule place prise');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 5 : droits et catalogue
DO $cas$ DECLARE f regprocedure; BEGIN
  FOREACH f IN ARRAY ARRAY['public.apercu_vitrine_eleve(uuid,text,jsonb,text,integer)'::regprocedure,
                           'public.choix_classe_vitrine(integer,integer)'::regprocedure,
                           'public.placer_choix_classe(uuid,text,uuid)'::regprocedure] LOOP
    PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('anon', f, 'EXECUTE'), f::text || ' : anon ne doit pas');
    PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('service_role', f, 'EXECUTE'), f::text || ' : service_role ne doit pas');
    PERFORM pg_temp.verifier(pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE'), f::text || ' : authenticated doit');
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('agent_ro', f, 'EXECUTE'), f::text || ' : agent_ro ne doit pas');
    END IF;
    PERFORM pg_temp.verifier((SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""'] AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres'
                                FROM pg_catalog.pg_proc p WHERE p.oid = f), f::text || ' : SECURITY DEFINER, search_path vide, postgres');
  END LOOP;
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.gestes_catalogue WHERE nom IN ('apercu_vitrine_eleve', 'choix_classe_vitrine', 'placer_choix_classe')) = 3, 'catalogue des gestes');
  PERFORM pg_temp.verifier((SELECT p.provolatile = 's' FROM pg_catalog.pg_proc p WHERE p.oid = 'public.apercu_vitrine_eleve(uuid,text,jsonb,text,integer)'::regprocedure), 'l''apercu est STABLE');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'apercu : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_vitrine_apercu : un cas est rouge'; END IF;
END $fin$;
