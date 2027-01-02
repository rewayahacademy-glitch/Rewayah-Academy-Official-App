-- Réunir des élèves (20261226402730).
--   1 trois petites classes sans enseignant, trois soirs différents : l'écran les voit ensemble ; rien ne bouge avant le oui ;
--   2 mêmes heures : réunies tout de suite ; rejouer ne double rien ;
--   3 une famille dit non : chacun reste où il est, et on ne la redemande pas ;
--   4 deux élèves dans la petite classe : il faut les deux oui ;
--   5 les refus : droits, classe pleine, fratrie, enseignant déjà là, proposition en cours, heures changées entre-temps ;
--   6 un élève sans classe : ses heures, tout de suite ; d'autres heures, sa famille répond d'abord par le geste existant ;
--   7 l'avis à la famille : éteint, puis allumé par son réglage ;
--   8 la famille ne lit ni nom ni visage d'un autre élève ;
--   9 une langue commune parmi les deux de chacun (filles, puis garçons) ; aucune : pas ensemble.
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

-- ===== 1
DO $cas$ DECLARE a uuid; x record; y record; z record; r jsonb; l jsonb; c uuid; s uuid[]; v uuid; n integer; BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(6); SELECT * INTO z FROM pg_temp.petite(7);
  l := public.reunions_possibles();
  SELECT o -> 'cible' ->> 'id', ARRAY(SELECT (q -> 'classe' ->> 'id')::uuid FROM jsonb_array_elements(o -> 'ensemble') q) INTO c, s
    FROM jsonb_array_elements(l -> 'possibles') o WHERE o -> 'cible' ->> 'id' IN (x.c::text, y.c::text, z.c::text);
  PERFORM pg_temp.verifier(cardinality(s) = 2 AND s <@ ARRAY[x.c, y.c, z.c] AND NOT c = ANY (s), '1 les trois ensemble : ' || coalesce(l::text, 'rien'));
  PERFORM pg_temp.verifier(l #>> '{possibles,0,ensemble,0,memes_heures}' = 'false' AND l #> '{possibles,0,ensemble,0,classe,academie,0}' IS NOT NULL, '1 les heures de chacun');
  r := public.reunir_eleves(c, s, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r #>> '{donnees,en_attente}')::integer = 2 AND (r #>> '{donnees,faits}')::integer = 0, '1 demander : ' || r::text);
  PERFORM pg_temp.verifier(pg_temp.classe_de(x.e) = x.c AND pg_temp.classe_de(y.e) = y.c AND pg_temp.classe_de(z.e) = z.c, '1 rien n''a bouge');
  l := public.reunions_possibles();
  PERFORM pg_temp.verifier(jsonb_array_length(l -> 'en_cours') = 2 AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(l -> 'possibles') o WHERE (o -> 'cible' ->> 'id')::uuid = ANY (s)), '1 en cours, plus propose');
  FOREACH v IN ARRAY s LOOP
    PERFORM pg_temp.agir(CASE v WHEN x.c THEN x.g WHEN y.c THEN y.g ELSE z.g END, 'guardian');
    l := public.mes_reunions_proposees();
    PERFORM pg_temp.verifier(jsonb_array_length(l) = 1 AND l #> '{0,avant}' <> l #> '{0,apres}', '1 la famille lit avant et apres : ' || l::text);
    r := public.repondre_reunion(pg_temp.reunion(v), (l #>> '{0,eleve}')::uuid, true);
    PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r #>> '{donnees,reunie}')::boolean, '1 oui : ' || r::text);
    PERFORM pg_temp.verifier((public.repondre_reunion(pg_temp.reunion(v), (l #>> '{0,eleve}')::uuid, true) ->> 'code') = 'deja_fait', '1 deux fois oui');
  END LOOP;
  PERFORM pg_temp.verifier(pg_temp.classe_de(x.e) = c AND pg_temp.classe_de(y.e) = c AND pg_temp.classe_de(z.e) = c, '1 tous ensemble');
  PERFORM pg_temp.verifier((SELECT bool_and(ended_at IS NOT NULL AND end_reason = 'fusion') FROM groupes WHERE id = ANY (s)), '1 les deux autres sont fermees');
  SELECT count(*) INTO n FROM groupe_membres WHERE groupe_id = c AND left_at IS NULL;
  PERFORM pg_temp.verifier(n = 3, '1 trois dedans : ' || n);
  PERFORM pg_temp.verifier((SELECT count(*) = 2 FROM notifications WHERE evenement = 'classe_changee' AND destinataire IN (x.g, y.g, z.g)), '1 l''avis existant d''un changement de classe');
  SET CONSTRAINTS ALL IMMEDIATE;
  PERFORM pg_temp.agir(a, 'admin');
  r := public.placer_chez_enseignant(x.e, pg_temp.ens_dispo('female'), NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, '1 la classe reunie recoit son enseignant : ' || r::text);
  PERFORM pg_temp.verifier((SELECT count(DISTINCT p.profile_id) = 3 FROM session_participants p JOIN sessions q ON q.id = p.session_id WHERE q.groupe_id = c AND p.profile_id IN (x.e, y.e, z.e) AND p.deleted_at IS NULL), '1 les trois dans chaque cours');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('1', SQLERRM); END $cas$;

-- ===== 2
DO $cas$ DECLARE a uuid; x record; y record; r jsonb; k uuid := gen_random_uuid(); BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(5);
  r := public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, k);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r #>> '{donnees,faits}')::integer = 1 AND pg_temp.classe_de(y.e) = x.c, '2 tout de suite : ' || r::text);
  PERFORM pg_temp.verifier((public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, k) ->> 'rejoue')::boolean AND (SELECT count(*) = 1 FROM classe_mouvements WHERE source_id = y.c), '2 rejoue');
  PERFORM pg_temp.verifier(public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid()) ->> 'code' = 'classe_fermee', '2 une seule fois');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.reunions_classes), '2 aucune famille sollicitee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('2', SQLERRM); END $cas$;

-- ===== 3
DO $cas$ DECLARE a uuid; x record; y record; r jsonb; v uuid; BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(6);
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid()); v := pg_temp.reunion(y.c);
  BEGIN PERFORM pg_temp.agir(x.g, 'guardian'); PERFORM public.repondre_reunion(v, y.e, true); RAISE EXCEPTION 'une autre famille a repondu'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  PERFORM pg_temp.agir(y.g, 'guardian');
  PERFORM pg_temp.verifier((public.repondre_reunion(v, y.e, false) ->> 'ok')::boolean AND pg_temp.classe_de(y.e) = y.c, '3 non : elle garde sa classe');
  PERFORM pg_temp.verifier(public.repondre_reunion(v, y.e, true) ->> 'code' = 'deja_repondu', '3 un non ne se change pas');
  PERFORM pg_temp.agir(a, 'admin');
  r := public.reunions_possibles();
  PERFORM pg_temp.verifier(jsonb_array_length(r -> 'refusees') = 1, '3 la direction le lit : ' || r::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(r -> 'possibles') o CROSS JOIN jsonb_array_elements(o -> 'ensemble') q WHERE o #>> '{cible,id}' = x.c::text AND q #>> '{classe,id}' = y.c::text), '3 pas redemandee');
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid()); v := pg_temp.reunion(y.c);
  PERFORM pg_temp.verifier((public.annuler_reunion(v, NULL, gen_random_uuid()) ->> 'ok')::boolean AND public.annuler_reunion(v, NULL, gen_random_uuid()) ->> 'code' = 'reunion_fermee', '3 la direction retire sa demande');
  PERFORM pg_temp.agir(y.g, 'guardian');
  PERFORM pg_temp.verifier(public.mes_reunions_proposees() = '[]'::jsonb AND public.repondre_reunion(v, y.e, true) ->> 'code' = 'reunion_fermee', '3 la famille ne la voit plus');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('3', SQLERRM); END $cas$;

-- ===== 4
DO $cas$ DECLARE a uuid; x record; y record; z record; r jsonb; v uuid; BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(6); SELECT * INTO z FROM pg_temp.petite(6);
  PERFORM public.reunir_eleves(y.c, ARRAY[z.c], NULL, NULL, gen_random_uuid());
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid()); v := pg_temp.reunion(y.c);
  PERFORM pg_temp.agir(y.g, 'guardian'); r := public.repondre_reunion(v, y.e, true);
  PERFORM pg_temp.verifier(NOT (r #>> '{donnees,reunie}')::boolean AND pg_temp.classe_de(y.e) = y.c, '4 un seul oui ne suffit pas');
  PERFORM pg_temp.agir(z.g, 'guardian'); r := public.repondre_reunion(v, z.e, true);
  PERFORM pg_temp.verifier((r #>> '{donnees,reunie}')::boolean AND pg_temp.classe_de(y.e) = x.c AND pg_temp.classe_de(z.e) = x.c, '4 les deux : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('4', SQLERRM); END $cas$;

-- ===== 5
DO $cas$ DECLARE a uuid; t uuid; x record; y record; z record; r jsonb; v uuid; BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(6); SELECT * INTO z FROM pg_temp.petite(7); t := pg_temp.ens_dispo('female');
  BEGIN PERFORM pg_temp.agir(x.g, 'guardian'); PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid()); RAISE EXCEPTION 'une famille a reuni'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM pg_temp.agir(x.g, 'guardian'); PERFORM public.reunions_possibles(); RAISE EXCEPTION 'une famille a lu'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  PERFORM pg_temp.agir(a, 'admin');
  UPDATE groupes SET seuil_max = 2 WHERE id = x.c;
  r := public.reunir_eleves(x.c, ARRAY[y.c, z.c], NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'classe_pleine' AND NOT EXISTS (SELECT 1 FROM private.reunions_classes), '5 pleine : rien du tout : ' || r::text);
  UPDATE groupes SET seuil_max = 5 WHERE id = x.c;
  UPDATE profiles SET household_id = x.f WHERE id = y.e;
  PERFORM pg_temp.verifier(public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid()) ->> 'code' = 'fratrie_meme_classe', '5 frere et soeur');
  UPDATE profiles SET household_id = y.f WHERE id = y.e;
  PERFORM pg_temp.verifier((public.proposer_eleve(z.e, t, NULL, NULL, NULL, gen_random_uuid()) ->> 'ok')::boolean, '5 z est proposee');
  PERFORM pg_temp.verifier(public.reunir_eleves(x.c, ARRAY[z.c], NULL, NULL, gen_random_uuid()) ->> 'code' = 'deja_propose', '5 une enseignante l''a sous les yeux');
  PERFORM pg_temp.agir(t, 'teacher'); PERFORM public.repondre_proposition_eleve(pg_temp.attente(z.e), true); PERFORM pg_temp.agir(a, 'admin');
  PERFORM pg_temp.verifier(public.reunir_eleves(x.c, ARRAY[z.c], NULL, NULL, gen_random_uuid()) ->> 'code' = 'classe_a_un_enseignant', '5 aucun enseignant ne perd ses eleves');
  -- Les heures de la classe changent entre la question et le oui : ce oui ne vaut plus.
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid()); v := pg_temp.reunion(y.c);
  UPDATE groupe_creneaux SET hour_local = 20 WHERE groupe_id = x.c;
  PERFORM pg_temp.agir(y.g, 'guardian'); r := public.repondre_reunion(v, y.e, true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'reunion_perimee' AND pg_temp.classe_de(y.e) = y.c AND (SELECT raison = 'heures_changees' FROM private.reunions_classes WHERE id = v), '5 heures changees : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('5', SQLERRM); END $cas$;

-- ===== 6
DO $cas$ DECLARE a uuid; x record; y record; z record; c uuid; r jsonb; l jsonb; BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.famille(18); SELECT * INTO y FROM pg_temp.famille(18); SELECT * INTO z FROM pg_temp.famille(20);
  PERFORM public.placer_sans_enseignant(x.e, NULL, NULL, NULL, gen_random_uuid()); c := pg_temp.classe_de(x.e);
  l := public.reunions_possibles();
  PERFORM pg_temp.verifier((SELECT count(*) = 2 FROM jsonb_array_elements(l -> 'possibles') o CROSS JOIN jsonb_array_elements(o -> 'ensemble') q WHERE o #>> '{cible,id}' = c::text AND q #>> '{eleve,id}' IN (y.e::text, z.e::text)), '6 deux eleves sans classe : ' || l::text);
  r := public.reunir_eleves(c, NULL, ARRAY[y.e, z.e], NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND pg_temp.classe_de(y.e) = c AND pg_temp.classe_de(z.e) IS NULL, '6 y entre, z attend sa famille : ' || r::text);
  PERFORM pg_temp.verifier((SELECT contre_proposition ->> 'classe' = c::text FROM demandes_horaires_famille WHERE id = z.d) AND (SELECT count(*) = 1 FROM notifications WHERE destinataire = z.g AND evenement = 'creneau_contre_propose'), '6 le geste et l''avis existants');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('6', SQLERRM); END $cas$;

-- ===== 7
DO $cas$ DECLARE a uuid; x record; y record; n integer; BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(6);
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM notifications WHERE evenement = 'reunion_proposee'), '7 eteint par defaut');
  PERFORM public.annuler_reunion(pg_temp.reunion(y.c), NULL, gen_random_uuid());
  PERFORM pg_temp.regler('placement.avis_reunion', 'true');
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid());
  SELECT count(*) INTO n FROM notifications WHERE evenement = 'reunion_proposee' AND destinataire = y.g AND ecartee_le IS NULL;
  PERFORM pg_temp.verifier(n = 1, '7 allume : ' || n);
  PERFORM public.annuler_reunion(pg_temp.reunion(y.c), NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((SELECT ecartee_le IS NOT NULL FROM notifications WHERE evenement = 'reunion_proposee' AND destinataire = y.g), '7 retire : l''avis ne dit plus vrai');
  BEGIN PERFORM pg_temp.regler('placement.avis_reunion', '3'); RAISE EXCEPTION 'reglage accepte'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('7', SQLERRM); END $cas$;

-- ===== 8
DO $cas$ DECLARE a uuid; x record; y record; l text; BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite(5); SELECT * INTO y FROM pg_temp.petite(6);
  UPDATE profiles SET first_name = 'Prenomdautrui' WHERE id = x.e;
  PERFORM public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.agir(y.g, 'guardian'); l := public.mes_reunions_proposees()::text;
  PERFORM pg_temp.verifier(l NOT LIKE '%Prenomdautrui%' AND l NOT LIKE '%' || x.e::text || '%' AND l::jsonb #>> '{0,autres}' = '1', '8 le nombre, jamais le nom : ' || l);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('8', SQLERRM); END $cas$;

-- ===== 9
CREATE FUNCTION pg_temp.petite_l(p_g text, p_jour integer, p_l1 text, p_l2 text, OUT c uuid, OUT e uuid, OUT g uuid) LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); r jsonb; BEGIN
  e := pg_temp.mk_eleve('Enfant', p_g, 'minor', 'enfant_6_9', p_l1, 'lecture_lente', f, true); PERFORM pg_temp.photo(e); g := pg_temp.mk_tuteur(f); UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  UPDATE public.student_profiles SET langue_secours = p_l2 WHERE profile_id = e;
  r := public.placer_sans_enseignant(e, jsonb_build_array(jsonb_build_object('jour', p_jour, 'heure', 18, 'minute', 0, 'duree', 45)), 'Europe/Paris', NULL, gen_random_uuid());
  c := pg_temp.classe_de(e); IF c IS NULL THEN RAISE EXCEPTION 'petite classe : %', r; END IF;
END $$;
DO $cas$ DECLARE s text; a uuid; x record; y record; z record; l jsonb; r jsonb; t uuid; BEGIN
 FOREACH s IN ARRAY ARRAY['female', 'male'] LOOP
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite_l(s, 5, 'poular', 'francais'); SELECT * INTO y FROM pg_temp.petite_l(s, 5, 'francais', 'aucune'); SELECT * INTO z FROM pg_temp.petite_l(s, 5, 'english', NULL);
  l := public.reunions_possibles();
  PERFORM pg_temp.verifier(jsonb_array_length(l -> 'possibles') = 1 AND jsonb_array_length(l #> '{possibles,0,ensemble}') = 1 AND l #>> '{possibles,0,langue}' = 'francais' AND (l #>> '{possibles,0,seconde}')::boolean
    AND position(z.c::text in l::text) = 0, s || ' 9 le francais les reunit, l''anglais reste seul : ' || l::text);
  r := public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND pg_temp.classe_de(y.e) = x.c AND (SELECT langue_code = 'francais' FROM groupes WHERE id = x.c), s || ' 9 la classe passe en francais : ' || r::text);
  PERFORM pg_temp.verifier(public.reunir_eleves(x.c, ARRAY[z.c], NULL, NULL, gen_random_uuid()) ->> 'code' = 'sans_langue_commune', s || ' 9 aucune langue commune');
  -- Une classe qui a son enseignant ne change pas de langue pour un arrivant.
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.petite_l(s, 5, 'poular', 'francais'); SELECT * INTO y FROM pg_temp.petite_l(s, 6, 'francais', NULL); t := pg_temp.ens_dispo(s, ARRAY['poular', 'francais']);
  PERFORM public.placer_chez_enseignant(x.e, t, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(public.reunir_eleves(x.c, ARRAY[y.c], NULL, NULL, gen_random_uuid()) ->> 'code' = 'sans_langue_commune', s || ' 9 son enseignant garde sa langue');
 END LOOP;
 RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('9', SQLERRM); END $cas$;

DO $$ DECLARE v text; BEGIN
  SELECT string_agg(cas || ' : ' || coalesce(detail, ''), E'\n') INTO v FROM pg_temp.resultats WHERE NOT ok;
  IF v IS NOT NULL THEN RAISE EXCEPTION 'REUNIR DES ELEVES ROUGE : %', v; END IF;
END $$;
SELECT count(*) AS cas_verts FROM pg_temp.resultats WHERE ok;
