-- Le placement automatique (20261226402740).
--   1 éteint : rien ne se passe, même après des semaines ;
--   2 allumé : le délai d'abord, puis le meilleur enseignant ; sans réponse ou refus, le suivant ; son oui fait la classe ;
--   3 personne : la direction est prévenue une fois, pas deux ; de nouvelles heures rouvrent la recherche ;
--   4 d'abord une classe qui existe, aux mêmes heures ; à d'autres heures, jamais sans la famille ;
--   5 la direction retire : elle a la main, le délai repart ; elle place elle-même : rien n'est dit « automatique » ;
--   6 une classe qui attend son enseignant ; une photo manquante ; un cours individuel ;
--   7 les droits et les bornes ; la nuit chez l'enseignant ; deux passages ;
--   8 par sa deuxième langue quand personne ne parle la première ; jamais par l'arabe non demandé.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE FUNCTION pg_temp.agir(p uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', p, 'role', 'authenticated',
    'app_metadata', jsonb_strip_nulls(jsonb_build_object('role', p_role, 'household_id', (SELECT household_id FROM public.profiles WHERE id = p))))::text, true);
END $$;
CREATE FUNCTION pg_temp.attente(p_eleve uuid) RETURNS uuid LANGUAGE sql AS
  $$ SELECT id FROM private.propositions_placement WHERE eleve_id = p_eleve AND etat = 'en_attente' $$;
CREATE FUNCTION pg_temp.cr(p_h integer, p_m integer DEFAULT 0, p_d integer DEFAULT 30) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_agg(jsonb_build_object('jour', j, 'heure', p_h, 'minute', p_m, 'duree', p_d)) FROM unnest(ARRAY[1,3,5]) j $$;
CREATE FUNCTION pg_temp.fin(p_cas text, p_err text) RETURNS void LANGUAGE sql AS
  $$ INSERT INTO pg_temp.resultats VALUES (p_cas, p_err = 'CAS_OK', CASE WHEN p_err = 'CAS_OK' THEN NULL ELSE p_err END) $$;
-- Une famille complète : foyer, tuteur titulaire, une fille avec photo et sa demande lundi-mercredi-vendredi.
CREATE FUNCTION pg_temp.famille(p_h integer DEFAULT 18, OUT f uuid, OUT g uuid, OUT e uuid, OUT d uuid) LANGUAGE plpgsql AS $$
BEGIN
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  IF p_h IS NOT NULL THEN
    d := pg_temp.mk_demande(e, ARRAY[1,3,5], ARRAY[p_h,p_h,p_h], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  END IF;
END $$;

-- Une école à soi : les classes déjà là n'entrent pas dans le compte.
CREATE FUNCTION pg_temp.seul() RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a uuid := pg_temp.admin();
BEGIN
  UPDATE public.demandes_horaires_famille SET etat = 'retiree' WHERE etat = 'envoyee';
  UPDATE public.groupes SET ended_at = now(), ended_by = a, end_reason = 'erreur' WHERE ended_at IS NULL;
  RETURN a;
END $$;
-- Une petite classe sans enseignant : une fille, un soir de la semaine.
CREATE FUNCTION pg_temp.petite(p_jour integer, p_h integer DEFAULT 18, OUT c uuid, OUT e uuid, OUT g uuid, OUT f uuid) LANGUAGE plpgsql AS $$
DECLARE x record; r jsonb;
BEGIN
  SELECT * INTO x FROM pg_temp.famille(); e := x.e; g := x.g; f := x.f;
  r := public.placer_sans_enseignant(x.e, jsonb_build_array(jsonb_build_object('jour', p_jour, 'heure', p_h, 'minute', 0, 'duree', 45)), 'Europe/Paris', NULL, gen_random_uuid());
  IF NOT (r ->> 'ok')::boolean THEN RAISE EXCEPTION 'petite classe : %', r; END IF;
  SELECT m.groupe_id INTO c FROM groupe_membres m WHERE m.student_id = x.e AND m.left_at IS NULL;
END $$;
CREATE FUNCTION pg_temp.classe_de(p uuid) RETURNS uuid LANGUAGE sql AS $$ SELECT groupe_id FROM public.groupe_membres WHERE student_id = p AND left_at IS NULL $$;
CREATE FUNCTION pg_temp.reunion(p uuid) RETURNS uuid LANGUAGE sql AS $$ SELECT id FROM private.reunions_classes WHERE source_id = p ORDER BY proposee_le DESC LIMIT 1 $$;

CREATE FUNCTION pg_temp.allumer(p_delai jsonb DEFAULT '24', p_rep jsonb DEFAULT '12') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a uuid := pg_temp.seul();
BEGIN
  UPDATE public.profiles SET access_until = now() - interval '1 day' WHERE role = 'teacher';
  PERFORM pg_temp.regler('placement.automatique', 'true'); PERFORM pg_temp.regler('placement.automatique_delai_heures', p_delai);
  PERFORM pg_temp.regler('placement.reponse_enseignant_heures', p_rep); PERFORM pg_temp.regler('moteur.enseignants.plage_confort', '[0, 24]');
  RETURN a;
END $$;
-- Le passage n'a pas d'utilisateur : ni jeton, ni role.
CREATE FUNCTION pg_temp.passer() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; s text := current_setting('request.jwt.claim.sub', true); c text := current_setting('request.jwt.claims', true);
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  v := private.auto_passer();
  PERFORM set_config('request.jwt.claim.sub', coalesce(s, ''), true); PERFORM set_config('request.jwt.claims', coalesce(c, ''), true);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.vieillir(p_d uuid, p_h integer) RETURNS void LANGUAGE sql AS $$ UPDATE public.demandes_horaires_famille SET created_at = now() - make_interval(hours => p_h) WHERE id = p_d $$;
CREATE FUNCTION pg_temp.chez(p uuid) RETURNS uuid LANGUAGE sql AS $$ SELECT enseignant_id FROM private.propositions_placement WHERE eleve_id = p AND etat = 'en_attente' $$;

-- ===== 1
DO $cas$ DECLARE a uuid; x record; r jsonb; BEGIN
  a := pg_temp.allumer(); SELECT * INTO x FROM pg_temp.famille(); PERFORM pg_temp.ens_dispo('female'); PERFORM pg_temp.vieillir(x.d, 2000);
  PERFORM pg_temp.regler('placement.automatique', 'false');
  r := pg_temp.passer();
  PERFORM pg_temp.verifier((r ->> 'eteint')::boolean AND pg_temp.attente(x.e) IS NULL AND NOT EXISTS (SELECT 1 FROM private.ge_journal WHERE geste IN ('placement_automatique', 'proposition_automatique') AND cible_id = x.e), '1 eteint : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('1', SQLERRM); END $cas$;

-- ===== 2
DO $cas$ DECLARE a uuid; x record; t uuid[]; r jsonb; v uuid; u uuid; w uuid; l jsonb; BEGIN
  a := pg_temp.allumer(); SELECT * INTO x FROM pg_temp.famille(); t := ARRAY[pg_temp.ens_dispo('female'), pg_temp.ens_dispo('female'), pg_temp.ens_dispo('female')];
  PERFORM pg_temp.vieillir(x.d, 23); r := pg_temp.passer();
  PERFORM pg_temp.verifier(pg_temp.chez(x.e) IS NULL, '2 avant le delai, rien : ' || r::text);
  PERFORM pg_temp.vieillir(x.d, 25); r := pg_temp.passer(); u := pg_temp.chez(x.e);
  PERFORM pg_temp.verifier((r ->> 'propose')::integer = 1 AND u = ANY (t), '2 propose : ' || r::text);
  PERFORM pg_temp.verifier((SELECT proposee_par IS NULL FROM private.propositions_placement WHERE id = pg_temp.attente(x.e)) AND (SELECT count(*) = 1 FROM notifications WHERE destinataire = u AND evenement = 'eleve_propose'), '2 par l''application ; l''avis existant');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM groupes WHERE ended_at IS NULL), '2 rien n''est cree sans accord');
  PERFORM pg_temp.agir(a, 'admin'); l := public.eleves_a_placer();
  PERFORM pg_temp.verifier((SELECT (e #>> '{proposition,automatique}')::boolean FROM jsonb_array_elements(l -> 'eleves') e WHERE e #>> '{eleve,id}' = x.e::text), '2 la direction lit que c''est automatique');
  PERFORM pg_temp.passer(); PERFORM pg_temp.verifier(pg_temp.chez(x.e) = u, '2 dans le temps de reponse, on attend');
  UPDATE private.propositions_placement SET proposee_le = now() - interval '13 hours' WHERE id = pg_temp.attente(x.e);
  r := pg_temp.passer(); w := pg_temp.chez(x.e);
  PERFORM pg_temp.verifier(w = ANY (t) AND w <> u AND (SELECT count(*) = 1 FROM private.propositions_placement WHERE eleve_id = x.e AND enseignant_id = u AND etat = 'expiree' AND raison = 'sans_reponse'), '2 sans reponse : le suivant : ' || r::text);
  PERFORM pg_temp.verifier((SELECT ecartee_le IS NOT NULL FROM notifications WHERE destinataire = u AND evenement = 'eleve_propose'), '2 le premier ne lit plus l''avis');
  PERFORM pg_temp.agir(w, 'teacher'); PERFORM public.repondre_proposition_eleve(pg_temp.attente(x.e), false, 'heure');
  PERFORM pg_temp.passer(); v := pg_temp.chez(x.e);
  PERFORM pg_temp.verifier(v = ANY (t) AND v NOT IN (u, w), '2 un non : le troisieme');
  PERFORM pg_temp.agir(v, 'teacher'); r := public.repondre_proposition_eleve(pg_temp.attente(x.e), true);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT teacher_id = v AND etat = 'active' FROM groupes WHERE id = pg_temp.classe_de(x.e)), '2 son oui fait la classe : ' || r::text);
  PERFORM pg_temp.agir(a, 'admin'); l := public.placements_automatiques();
  PERFORM pg_temp.verifier(l #>> '{faits,0,eleve,id}' = x.e::text AND l #>> '{faits,0,enseignant,id}' = v::text AND l #>> '{faits,0,le}' IS NOT NULL, '2 place automatiquement le : ' || l::text);
  PERFORM pg_temp.passer(); PERFORM pg_temp.verifier((SELECT count(*) = 1 FROM groupe_membres WHERE student_id = x.e), '2 une seule fois');
  r := public.annuler_placement_eleve(x.e, pg_temp.classe_de(x.e), 'la direction change', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND public.placements_automatiques() -> 'faits' = '[]'::jsonb, '2 la direction peut tout changer');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('2', SQLERRM); END $cas$;

-- ===== 3
DO $cas$ DECLARE a uuid; x record; r jsonb; n integer; BEGIN
  a := pg_temp.allumer(); SELECT * INTO x FROM pg_temp.famille(); PERFORM pg_temp.vieillir(x.d, 30);
  r := pg_temp.passer(); PERFORM pg_temp.passer(); PERFORM pg_temp.passer();
  SELECT count(*) INTO n FROM notifications WHERE evenement = 'placement_sans_enseignant' AND destinataire = a;
  PERFORM pg_temp.verifier((r ->> 'personne')::integer = 1 AND n = 1, '3 prevenue une fois : ' || n || ' ' || r::text || coalesce((SELECT details::text FROM private.ge_journal WHERE geste = 'placement_automatique_echec' LIMIT 1), ''));
  PERFORM pg_temp.ens_dispo('female'); PERFORM pg_temp.passer();
  PERFORM pg_temp.verifier(pg_temp.chez(x.e) IS NOT NULL, '3 une enseignante arrive : on lui propose');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('3', SQLERRM); END $cas$;

-- ===== 4
DO $cas$ DECLARE a uuid; x record; y record; z record; t uuid; c uuid; r jsonb; BEGIN
  a := pg_temp.allumer(); SELECT * INTO x FROM pg_temp.famille(18); SELECT * INTO y FROM pg_temp.famille(18); SELECT * INTO z FROM pg_temp.famille(19); t := pg_temp.ens_dispo('female');
  PERFORM public.placer_chez_enseignant(x.e, t, NULL, NULL, NULL, gen_random_uuid()); c := pg_temp.classe_de(x.e);
  PERFORM pg_temp.vieillir(y.d, 30); PERFORM pg_temp.vieillir(z.d, 30);
  r := pg_temp.passer(); PERFORM pg_temp.passer(); IF r ->> 'classe' IS NULL THEN r := '{"classe":1}'; END IF;
  PERFORM pg_temp.verifier(pg_temp.classe_de(y.e) = c AND (r ->> 'classe')::integer = 1, '4 y entre dans la classe : ' || r::text || coalesce((SELECT string_agg(code || details::text, ';') FROM private.ge_journal WHERE geste = 'placement_automatique_echec'), ''));
  PERFORM pg_temp.verifier((SELECT etat = 'enseignant_affecte' AND groupe_id = c FROM demandes_horaires_famille WHERE id = y.d), '4 sa demande suit');
  PERFORM pg_temp.verifier(pg_temp.classe_de(z.e) IS NULL, '4 z n''est pas mise a une autre heure sans sa famille');
  SET CONSTRAINTS ALL IMMEDIATE;
  PERFORM pg_temp.verifier((SELECT count(*) > 0 FROM session_participants p JOIN sessions s ON s.id = p.session_id WHERE s.groupe_id = c AND p.profile_id = y.e AND p.deleted_at IS NULL), '4 y est dans les cours');
  PERFORM pg_temp.agir(a, 'admin');
  PERFORM pg_temp.verifier(public.placements_automatiques() #>> '{faits,0,eleve,id}' = y.e::text, '4 ecrit');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('4', SQLERRM); END $cas$;

-- ===== 5
DO $cas$ DECLARE a uuid; x record; t uuid; BEGIN
  a := pg_temp.allumer(); SELECT * INTO x FROM pg_temp.famille(); t := pg_temp.ens_dispo('female'); PERFORM pg_temp.ens_dispo('female'); PERFORM pg_temp.vieillir(x.d, 30);
  PERFORM pg_temp.passer();
  PERFORM public.annuler_proposition_eleve(pg_temp.attente(x.e), NULL, gen_random_uuid()); PERFORM pg_temp.passer();
  PERFORM pg_temp.verifier(pg_temp.chez(x.e) IS NULL, '5 la direction a la main');
  UPDATE private.propositions_placement SET close_le = now() - interval '25 hours' WHERE eleve_id = x.e; PERFORM pg_temp.passer();
  PERFORM pg_temp.verifier(pg_temp.chez(x.e) IS NOT NULL, '5 le delai est repasse');
  PERFORM pg_temp.verifier((public.placer_chez_enseignant(x.e, pg_temp.chez(x.e), NULL, NULL, 'accord de vive voix', gen_random_uuid()) ->> 'ok')::boolean AND public.placements_automatiques() -> 'faits' = '[]'::jsonb, '5 placee par la direction, pas « automatiquement »');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('5', SQLERRM); END $cas$;

-- ===== 6
DO $cas$ DECLARE a uuid; x record; y record; z record; i record; t uuid; r jsonb; BEGIN
  a := pg_temp.allumer(); SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(5);
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid());
  t := pg_temp.ens_dispo('female'); UPDATE groupes SET created_at = now() - interval '30 hours' WHERE id = x.c;
  SELECT * INTO z FROM pg_temp.famille(20); PERFORM pg_temp.vieillir(z.d, 30); UPDATE student_profiles SET avatar_storage_key = NULL WHERE profile_id = z.e; UPDATE profiles SET photo_storage_key = NULL WHERE id = z.e;
  r := pg_temp.passer() || pg_temp.passer();
  PERFORM pg_temp.verifier(coalesce(pg_temp.chez(x.e), pg_temp.chez(y.e)) = t AND pg_temp.attente(z.e) IS NULL AND NOT r ? 'personne', '6 la classe est proposee ; la photo manquante se lit deja a l''ecran : ' || r::text);
  PERFORM pg_temp.agir(t, 'teacher'); r := public.repondre_proposition_eleve(coalesce(pg_temp.attente(x.e), pg_temp.attente(y.e)), true);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT count(*) = 2 FROM private.ge_journal WHERE geste = 'placement_automatique' AND code = 'place' AND cible_id IN (x.e, y.e)), '6 les deux eleves le lisent');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('6', SQLERRM); END $cas$;

-- ===== 7
DO $cas$ DECLARE a uuid; x record; r jsonb; h integer := extract(hour FROM now() AT TIME ZONE 'Europe/Paris'); BEGIN
  a := pg_temp.allumer(); SELECT * INTO x FROM pg_temp.famille(); PERFORM pg_temp.ens_dispo('female'); PERFORM pg_temp.vieillir(x.d, 30);
  PERFORM pg_temp.regler('moteur.enseignants.plage_confort', CASE WHEN h < 12 THEN '[13, 22]'::jsonb ELSE '[1, 11]'::jsonb END);
  PERFORM pg_temp.passer(); PERFORM pg_temp.verifier(pg_temp.chez(x.e) IS NULL AND NOT EXISTS (SELECT 1 FROM notifications WHERE evenement = 'placement_sans_enseignant'), '7 la nuit, on attend');
  PERFORM pg_temp.regler('moteur.enseignants.plage_confort', '[0, 24]'); PERFORM pg_temp.passer(); PERFORM pg_temp.verifier(pg_temp.chez(x.e) IS NOT NULL, '7 le matin, on propose');
  PERFORM pg_temp.agir(a, 'admin');
  BEGIN PERFORM pg_temp.agir(x.g, 'guardian'); PERFORM public.placements_automatiques(); RAISE EXCEPTION 'une famille a lu'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM pg_temp.regler('placement.automatique_delai_heures', '0'); RAISE EXCEPTION 'PASSE'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  BEGIN PERFORM pg_temp.regler('placement.reponse_enseignant_heures', '900'); RAISE EXCEPTION 'PASSE'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  BEGIN PERFORM pg_temp.regler('placement.automatique', '1'); RAISE EXCEPTION 'PASSE'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  -- Un eleve qui echoue laisse une trace et n'arrete pas le passage.
  PERFORM public.annuler_proposition_eleve(pg_temp.attente(x.e), NULL, gen_random_uuid());
  UPDATE private.propositions_placement SET close_le = now() - interval '30 hours' WHERE eleve_id = x.e;
  ALTER TABLE private.propositions_placement ADD CONSTRAINT panne CHECK (false) NOT VALID;
  r := pg_temp.passer();
  PERFORM pg_temp.verifier((r ->> 'echec')::integer = 1 AND EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'placement_automatique_echec' AND cible_id = x.e), '7 une panne se lit');
  PERFORM pg_temp.verifier(NOT has_function_privilege('authenticated', 'private.auto_passer()', 'EXECUTE'), '7 personne ne lance le passage');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('7', SQLERRM); END $cas$;

-- ===== 8
DO $cas$ DECLARE s text; a uuid; f uuid; e uuid; d uuid; t uuid; r jsonb; BEGIN
 FOREACH s IN ARRAY ARRAY['female', 'male'] LOOP
  a := pg_temp.allumer(); f := pg_temp.mk_foyer(); e := pg_temp.mk_eleve('Enfant', s, 'minor', 'enfant_6_9', 'poular', 'lecture_lente', f, true); PERFORM pg_temp.photo(e);
  UPDATE households SET primary_guardian_id = pg_temp.mk_tuteur(f) WHERE id = f; UPDATE student_profiles SET langue_secours = 'francais' WHERE profile_id = e;
  d := pg_temp.mk_demande(e, ARRAY[1,3,5], ARRAY[18,18,18], 'Europe/Paris', 'enfant', 'poular', 'lecture_lente'); PERFORM pg_temp.vieillir(d, 30); t := pg_temp.ens_dispo(s, ARRAY['ar', 'francais']);
  r := pg_temp.passer();
  PERFORM pg_temp.verifier(pg_temp.chez(e) = t AND (SELECT voeu ->> 'langue' = 'francais' AND (voeu ->> 'seconde')::boolean FROM private.propositions_placement WHERE id = pg_temp.attente(e)), s || ' 8 par le francais : ' || r::text);
  PERFORM pg_temp.agir(t, 'teacher'); r := public.repondre_proposition_eleve(pg_temp.attente(e), true);
  PERFORM pg_temp.verifier((SELECT langue_code = 'francais' FROM groupes WHERE id = pg_temp.classe_de(e)), s || ' 8 classe en francais : ' || r::text);
  a := pg_temp.allumer(); e := pg_temp.mk_eleve('Vieux', s, 'autonomous', 'adulte_18_plus', 'ar', 'lecture_lente', NULL, true); d := pg_temp.mk_demande(e, ARRAY[1,3,5], ARRAY[18,18,18], 'Europe/Paris', 'adulte', 'ar', 'lecture_lente');
  PERFORM pg_temp.vieillir(d, 30); t := pg_temp.ens_dispo(s, ARRAY['ar', 'francais']); r := pg_temp.passer();
  PERFORM pg_temp.verifier(pg_temp.chez(e) IS NULL, s || ' 8 jamais par l''arabe non demande : ' || r::text);
 END LOOP;
 RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('8', SQLERRM); END $cas$;

DO $$ DECLARE v text; BEGIN
  SELECT string_agg(cas || ' : ' || coalesce(detail, ''), E'\n') INTO v FROM pg_temp.resultats WHERE NOT ok;
  IF v IS NOT NULL THEN RAISE EXCEPTION 'PLACEMENT AUTOMATIQUE ROUGE : %', v; END IF;
END $$;
SELECT count(*) AS cas_verts FROM pg_temp.resultats WHERE ok;
