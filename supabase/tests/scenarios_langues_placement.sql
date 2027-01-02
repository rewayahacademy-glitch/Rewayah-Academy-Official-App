-- Placer un élève par l'une OU l'autre de ses deux langues (20261226402705). Chaque cas se joue pour une fille et pour un garçon.
--   1 première langue seule ; 2 deuxième seule enseignée ; 3 les deux : l'ordre ; 4 aucune langue connue ; 5 deuxième inconnue, puis
--   notée par la direction ; 6 l'arabe que personne n'a demandé, puis demandé ;
--   7 une classe qui existe dans la deuxième langue est conseillée, même quand l'âge et le niveau ne sont pas connus ;
--   8 une classe créée dans une langue que personne n'enseigne reçoit un enseignant de la deuxième, et change de langue ;
--   9 une classe de deux élèves : seulement une langue que tous les deux comprennent ;
--  10 la famille : la classe de sa deuxième langue se voit, après celles de la première, marquée ; les heures aussi ;
--  11 une autre heure proposée dans une classe de la deuxième langue ; 12 les droits du geste.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE FUNCTION pg_temp.agir(p uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p::text, true);
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', p, 'role', 'authenticated',
    'app_metadata', jsonb_build_object('role', p_role))::text, true);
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

-- Une école vide : ni classe, ni demande, ni enseignant d'avant.
CREATE FUNCTION pg_temp.seul() RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE a uuid := pg_temp.admin();
BEGIN
  UPDATE public.demandes_horaires_famille SET etat = 'retiree' WHERE etat = 'envoyee';
  UPDATE public.groupes SET ended_at = now(), ended_by = a, end_reason = 'erreur' WHERE ended_at IS NULL;
  UPDATE public.profiles SET access_until = now() - interval '1 day' WHERE role = 'teacher';
  RETURN a;
END $$;
CREATE FUNCTION pg_temp.f(p_g text) RETURNS text LANGUAGE sql AS $$ SELECT CASE p_g WHEN 'female' THEN 'feminin' ELSE 'masculin' END $$;
-- Un enfant, ses deux langues dites à l'inscription (p_l2 nul : pas répondu), sa demande lundi, mercredi, vendredi 18 h.
CREATE FUNCTION pg_temp.enfant(p_g text, p_l1 text, p_l2 text DEFAULT NULL, p_h integer DEFAULT 18, OUT f uuid, OUT g uuid, OUT e uuid, OUT d uuid) LANGUAGE plpgsql AS $$
BEGIN
  f := pg_temp.mk_foyer(); e := pg_temp.mk_eleve('Enfant', p_g, 'minor', 'enfant_6_9', p_l1, 'lecture_lente', f, true); PERFORM pg_temp.photo(e); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  IF p_l2 IS NOT NULL THEN UPDATE public.student_profiles SET langue_secours = p_l2 WHERE profile_id = e; END IF;
  IF p_h IS NOT NULL THEN d := pg_temp.mk_demande(e, ARRAY[1,3,5], ARRAY[p_h,p_h,p_h], 'Europe/Paris', 'enfant', coalesce(p_l1, 'francais'), 'lecture_lente'); END IF;
END $$;
CREATE FUNCTION pg_temp.ligne(p_e uuid) RETURNS jsonb LANGUAGE sql AS $$ SELECT x FROM jsonb_array_elements(public.eleves_a_placer(0, 30) -> 'eleves') x WHERE x #>> '{eleve,id}' = p_e::text $$;
CREATE FUNCTION pg_temp.classe_de(p uuid) RETURNS uuid LANGUAGE sql AS $$ SELECT groupe_id FROM public.groupe_membres WHERE student_id = p AND left_at IS NULL $$;

-- ===== 1 a 6, fille puis garcon
DO $cas$ DECLARE s text; a uuid; t uuid; u uuid; x record; r jsonb; l jsonb; v uuid; BEGIN
 FOREACH s IN ARRAY ARRAY['female', 'male'] LOOP
  a := pg_temp.seul();
  -- 1 : sa premiere langue, rien a signaler.
  SELECT * INTO x FROM pg_temp.enfant(s, 'poular'); t := pg_temp.ens_dispo(s, ARRAY['poular']);
  r := public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid()); PERFORM pg_temp.agir(t, 'teacher');
  l := public.mes_eleves_proposes(); PERFORM pg_temp.verifier(l #>> '{0,langue}' = 'poular' AND NOT (l #>> '{0,seconde}')::boolean, s || ' 1 enseignant : ' || coalesce(l::text, r::text));
  r := public.repondre_proposition_eleve(pg_temp.attente(x.e), true);
  PERFORM pg_temp.verifier((SELECT langue_code = 'poular' AND teacher_id = t FROM groupes WHERE id = pg_temp.classe_de(x.e)), s || ' 1 classe en poular : ' || r::text);
  -- 2 : personne en poular, une personne en francais, sa deuxieme langue.
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'poular', 'francais'); t := pg_temp.ens_dispo(s, ARRAY['ar', 'francais']);
  l := pg_temp.ligne(x.e);
  PERFORM pg_temp.verifier(l #>> '{enseignant,id}' = t::text AND l #>> '{enseignant,langue}' = 'francais' AND (l #>> '{enseignant,seconde}')::boolean AND NOT (l ->> 'sans_langue')::boolean, s || ' 2 propose par la deuxieme : ' || l::text);
  PERFORM public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid()); PERFORM pg_temp.agir(t, 'teacher');
  l := public.mes_eleves_proposes(); PERFORM pg_temp.verifier(l #>> '{0,langue}' = 'francais' AND (l #>> '{0,seconde}')::boolean, s || ' 2 il accepte en le sachant : ' || l::text);
  r := public.repondre_proposition_eleve(pg_temp.attente(x.e), true); v := pg_temp.classe_de(x.e);
  PERFORM pg_temp.verifier((SELECT langue_code = 'francais' FROM groupes WHERE id = v), s || ' 2 la classe est en francais : ' || r::text);
  PERFORM pg_temp.agir(x.g, 'guardian'); l := public.enseignant_de_mon_eleve(x.e);
  PERFORM pg_temp.verifier(l ->> 'langue' = 'francais' AND (l ->> 'seconde')::boolean, s || ' 2 la famille le lit : ' || l::text);
  PERFORM pg_temp.verifier((SELECT langue_cours = 'poular' FROM student_profiles WHERE profile_id = x.e), s || ' 2 sa premiere langue reste la sienne');
  -- 3 : l'ordre. Libre en 1re, libre en 2e, non declare en 1re, non declare en 2e.
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'poular', 'francais');
  t := pg_temp.ens_dispo(s, ARRAY['francais']); u := pg_temp.ens_dispo(s, ARRAY['francais', 'poular']);
  DECLARE nd1 uuid := pg_temp.ens_dispo(s, ARRAY['poular']); nd2 uuid := pg_temp.ens_dispo(s, ARRAY['francais']); ordre text[]; BEGIN
    DELETE FROM weekly_availability WHERE profile_id IN (nd1, nd2);
    PERFORM pg_temp.agir(a, 'admin'); l := public.enseignants_pour_eleve(x.e);
    SELECT array_agg((q.z ->> 'id') ORDER BY q.n) INTO ordre FROM jsonb_array_elements(l -> 'enseignants') WITH ORDINALITY q(z, n);
    PERFORM pg_temp.verifier(ordre = ARRAY[u, t, nd1, nd2]::text[], s || ' 3 l''ordre : ' || (SELECT string_agg(concat(q.z ->> 'etat', ' ', q.z ->> 'langue'), ', ' ORDER BY q.n) FROM jsonb_array_elements(l -> 'enseignants') WITH ORDINALITY q(z, n)));
    UPDATE weekly_availability SET hour_local = 3 WHERE profile_id = u; l := pg_temp.ligne(x.e);
    PERFORM pg_temp.verifier(l #>> '{enseignant,id}' = t::text, s || ' 3 la deuxieme n''est jamais ecartee parce que la premiere n''a personne de libre');
  END;
  -- 4 : aucune langue connue.
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, NULL, NULL, NULL); t := pg_temp.ens_dispo(s, ARRAY['francais', 'poular']);
  UPDATE student_profiles SET langue_cours = NULL WHERE profile_id = x.e;
  r := public.proposer_eleve(x.e, t, pg_temp.cr(18), 'Europe/Paris', NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'langue_inconnue', s || ' 4 aucune langue : ' || r::text);
  -- 5 : deuxieme inconnue, personne dans la premiere : l'ecran le dit, la direction la note, l'enseignant apparait.
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'poular'); t := pg_temp.ens_dispo(s, ARRAY['francais']);
  l := pg_temp.ligne(x.e);
  PERFORM pg_temp.verifier((l ->> 'sans_langue')::boolean AND l #>> '{voeu,premiere}' = 'poular' AND NOT (l #>> '{voeu,deuxieme_connue}')::boolean, s || ' 5 rien n''est muet : ' || l::text);
  PERFORM pg_temp.verifier(public.noter_langue_secours(x.e, 'poular', NULL, gen_random_uuid()) ->> 'code' = 'meme_langue' AND public.noter_langue_secours(x.e, 'klingon', NULL, gen_random_uuid()) ->> 'code' = 'parametre_invalide', s || ' 5 refus');
  r := public.noter_langue_secours(x.e, 'francais', NULL, gen_random_uuid()); l := pg_temp.ligne(x.e);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND l #>> '{enseignant,id}' = t::text, s || ' 5 notee : ' || l::text);
  PERFORM public.noter_langue_secours(x.e, 'aucune', NULL, gen_random_uuid()); l := pg_temp.ligne(x.e);
  PERFORM pg_temp.verifier((l ->> 'sans_langue')::boolean AND (l #>> '{voeu,deuxieme_connue}')::boolean AND l #> '{voeu,langues}' = '["poular"]', s || ' 5 « aucune » est une reponse');
  -- 6 : « ar » dans un vieux dossier, jamais demande ; puis demande.
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'ar'); t := pg_temp.ens_dispo(s, ARRAY['ar', 'francais']);
  l := pg_temp.ligne(x.e); r := public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(l #>> '{voeu,code}' = 'langue_inconnue' AND l -> 'enseignant' = 'null'::jsonb AND r ->> 'code' = 'langue_inconnue', s || ' 6 arabe non demande : ' || r::text);
  PERFORM public.noter_langue_secours(x.e, 'francais', NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(pg_temp.ligne(x.e) #>> '{enseignant,langue}' = 'francais', s || ' 6 par le francais, pas par l''arabe');
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'poular', 'ar'); t := pg_temp.ens_dispo(s, ARRAY['ar', 'francais']);
  PERFORM pg_temp.verifier(pg_temp.ligne(x.e) #>> '{enseignant,langue}' = 'ar', s || ' 6 arabe demande : il sert');
 END LOOP;
 RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('1-6', SQLERRM); END $cas$;

-- ===== 7 : la note 0,5 et le seuil 0,7 n'ecartent pas la deuxieme langue.
DO $cas$ DECLARE s text; a uuid; t uuid; x record; y record; l jsonb; c uuid; m jsonb; BEGIN
 FOREACH s IN ARRAY ARRAY['female', 'male'] LOOP
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'francais'); t := pg_temp.ens_dispo(s, ARRAY['francais']);
  PERFORM public.placer_chez_enseignant(x.e, t, NULL, NULL, NULL, gen_random_uuid()); c := pg_temp.classe_de(x.e);
  SELECT * INTO y FROM pg_temp.enfant(s, 'poular', 'francais'); l := pg_temp.ligne(y.e);
  PERFORM pg_temp.verifier(l #>> '{classe_proposee,id}' = c::text AND (l #>> '{classe_proposee,conseillee}')::boolean AND (l #>> '{classe_proposee,seconde}')::boolean AND l #> '{classe_proposee,reserves}' = '[]', s || ' 7 conseillee : ' || l::text);
  -- Le cas le plus pauvre : ni age, ni niveau connus, classe sans enseignant, un seul eleve. Comme en production.
  UPDATE groupes SET teacher_id = NULL, etat = 'en_attente_enseignant', niveau = NULL WHERE id = c; UPDATE student_profiles SET cohorte = NULL, niveau_declare = NULL WHERE profile_id IN (x.e, y.e);
  PERFORM set_config('session_replication_role', 'replica', true); UPDATE demandes_horaires_famille SET niveau_declare = NULL WHERE id IN (x.d, y.d); PERFORM set_config('session_replication_role', 'origin', true);
  SELECT q INTO m FROM jsonb_array_elements(private.moteur_classer(y.e, NULL, 'placement', '{}') -> 'ordre') q WHERE q ->> 'classe_id' = c::text;
  PERFORM pg_temp.verifier((m ->> '_eligible')::boolean, s || ' 7 cas pauvre, note ' || (m ->> 'score') || ' : ' || (m ->> 'reserves'));
  PERFORM public.noter_langue_secours(y.e, 'english', NULL, gen_random_uuid());
  PERFORM pg_temp.verifier((SELECT (q ->> 'hors_langue')::boolean AND NOT (q ->> 'conseillee')::boolean FROM jsonb_array_elements(public.enseignants_pour_eleve(y.e) -> 'classes') q WHERE q ->> 'id' = c::text), s || ' 7 jamais conseillee dans une langue qu''il n''a pas, et l''ecran le dit');
 END LOOP;
 RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('7', SQLERRM); END $cas$;

-- ===== 8 et 9
DO $cas$ DECLARE s text; a uuid; t uuid; x record; y record; l jsonb; r jsonb; c uuid; BEGIN
 FOREACH s IN ARRAY ARRAY['female', 'male'] LOOP
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'poular', 'francais'); t := pg_temp.ens_dispo(s, ARRAY['francais']);
  PERFORM public.placer_sans_enseignant(x.e, NULL, NULL, NULL, gen_random_uuid()); c := pg_temp.classe_de(x.e);
  PERFORM pg_temp.verifier((SELECT langue_code = 'poular' FROM groupes WHERE id = c), s || ' 8 la classe attend en poular');
  SELECT * INTO y FROM pg_temp.enfant(s, 'poular');
  r := public.placer_eleve(y.e, c, 'essai', gen_random_uuid()); l := pg_temp.ligne(x.e);
  IF l IS NULL THEN l := pg_temp.ligne(y.e); END IF;
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (l ->> 'sans_langue')::boolean, s || ' 9 un eleve ne comprend pas le francais : personne : ' || coalesce(l::text, 'rien'));
  PERFORM pg_temp.verifier(public.placer_chez_enseignant(x.e, t, NULL, NULL, NULL, gen_random_uuid()) ->> 'code' = 'langue_non_enseignee', s || ' 9 et le geste le refuse');
  PERFORM public.noter_langue_secours(y.e, 'francais', NULL, gen_random_uuid());
  PERFORM public.proposer_eleve(x.e, t, NULL, NULL, NULL, gen_random_uuid());
  -- Entre-temps la deuxieme langue de l'un disparait : l'accord ne vaut plus.
  PERFORM public.noter_langue_secours(y.e, 'aucune', NULL, gen_random_uuid()); PERFORM pg_temp.agir(t, 'teacher');
  r := public.repondre_proposition_eleve(pg_temp.attente(x.e), true);
  PERFORM pg_temp.verifier(r ->> 'code' = 'langue_changee' AND (SELECT langue_code = 'poular' AND teacher_id IS NULL FROM groupes WHERE id = c), s || ' 9 revalide a l''accord : ' || r::text);
  PERFORM pg_temp.agir(a, 'admin'); PERFORM public.noter_langue_secours(y.e, 'francais', NULL, gen_random_uuid()); PERFORM pg_temp.agir(t, 'teacher');
  r := public.repondre_proposition_eleve(pg_temp.attente(x.e), true);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT langue_code = 'francais' AND teacher_id = t AND etat = 'active' FROM groupes WHERE id = c), s || ' 8 la langue change avec le geste : ' || r::text);
  PERFORM pg_temp.verifier((SELECT count(DISTINCT p.profile_id) = 2 FROM session_participants p JOIN sessions z ON z.id = p.session_id WHERE z.groupe_id = c AND p.profile_id IN (x.e, y.e)), s || ' 8 les deux ont leurs cours');
 END LOOP;
 RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('8-9', SQLERRM); END $cas$;

-- ===== 10 et 11
DO $cas$ DECLARE s text; a uuid; x record; y record; z record; v jsonb; c1 uuid; c2 uuid; r jsonb; n integer; BEGIN
 FOREACH s IN ARRAY ARRAY['female', 'male'] LOOP
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'francais'); SELECT * INTO y FROM pg_temp.enfant(s, 'poular', NULL, 20);
  PERFORM public.placer_chez_enseignant(x.e, pg_temp.ens_dispo(s, ARRAY['francais']), NULL, NULL, NULL, gen_random_uuid()); c1 := pg_temp.classe_de(x.e);
  PERFORM public.placer_sans_enseignant(y.e, NULL, NULL, NULL, gen_random_uuid()); c2 := pg_temp.classe_de(y.e);
  SELECT * INTO z FROM pg_temp.enfant(s, 'poular', 'francais');
  v := private.vitrine_cartes(z.e, 'Europe/Paris', NULL) -> 'cartes';
  SELECT min(q.n) INTO n FROM jsonb_array_elements(v) WITH ORDINALITY q(k, n) WHERE (q.k ->> 'langue_secours')::boolean;
  PERFORM pg_temp.verifier(v @> jsonb_build_array(jsonb_build_object('groupe', c1, 'langue_secours', true)) AND v @> jsonb_build_array(jsonb_build_object('groupe', c2, 'langue_secours', false))
    AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) WITH ORDINALITY q(k, m) WHERE NOT (q.k ->> 'langue_secours')::boolean AND q.m > n), s || ' 10 la deuxieme langue apres, et marquee : ' || v::text);
  PERFORM pg_temp.verifier((SELECT count(*) = count(DISTINCT q.k ->> 'jeton') FROM jsonb_array_elements(v) q(k)), s || ' 10 sans doublon');
  v := private.vitrine_projeter(private.vitrine_cartes(z.e, 'Europe/Paris', NULL), NULL, 10) -> 'cartes';
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM jsonb_array_elements(v) q(k) WHERE (q.k ->> 'langue_secours')::boolean AND q.k ->> 'langue' = 'francais'), s || ' 10 l''ecran de la famille le recoit');
  PERFORM pg_temp.ens_dispo(s, ARRAY['francais']);
  v := private.vitrine_cellules(z.e, 'Europe/Paris', NULL);
  PERFORM pg_temp.verifier(jsonb_array_length(v) > 0 AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) q(k) WHERE q.k ->> 'langue' = 'francais' AND NOT coalesce((q.k ->> 'langue_secours')::boolean, false)), s || ' 10 les heures aussi : ' || jsonb_array_length(v));
  PERFORM pg_temp.regler('moteur.classes.langue_secours_famille', 'false');
  PERFORM pg_temp.verifier(jsonb_array_length(private.vitrine_cellules(z.e, 'Europe/Paris', NULL)) = 0, s || ' 10 le reglage eteint les heures');
  PERFORM pg_temp.regler('moteur.classes.langue_secours_famille', 'true');
  PERFORM pg_temp.agir(a, 'admin'); UPDATE demandes_horaires_famille SET heures_locales = ARRAY[17,17,17]::smallint[] WHERE id = z.d;
  r := public.contre_proposer(z.d, jsonb_build_object('classe', c1), 'une classe a une autre heure', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, s || ' 11 une autre heure dans sa deuxieme langue : ' || r::text);
 END LOOP;
 RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('10-11', SQLERRM); END $cas$;

-- ===== 12
DO $cas$ DECLARE a uuid; x record; BEGIN
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant('female', 'poular'); PERFORM pg_temp.agir(x.g, 'guardian');
  BEGIN PERFORM public.noter_langue_secours(x.e, 'francais', NULL, gen_random_uuid()); RAISE EXCEPTION 'une famille a note'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  PERFORM pg_temp.verifier(NOT has_column_privilege('authenticated', 'public.student_profiles', 'langue_secours', 'UPDATE'), '12 pas d''ecriture directe');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('12', SQLERRM); END $cas$;

-- ===== 13 : l'arabe que personne n'a demande, et un creneau choisi en francais ; 14 : une classe dans une langue qu'il n'a pas se dit
DO $cas$ DECLARE s text; a uuid; x record; l jsonb; c uuid; BEGIN
 FOREACH s IN ARRAY ARRAY['female', 'male'] LOOP
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'ar'); UPDATE demandes_horaires_famille SET langue_code = 'francais' WHERE id = x.d;
  l := public.enseignants_pour_eleve(x.e); PERFORM pg_temp.verifier(l ->> 'code' IS NULL AND l #> '{voeu,langues}' = '["francais"]'::jsonb, s || ' 13 la langue du creneau choisi : ' || (l -> 'voeu')::text);
  a := pg_temp.seul(); SELECT * INTO x FROM pg_temp.enfant(s, 'poular', 'aucune');
  c := pg_temp.mk_classe('Classe', 'enfant', CASE s WHEN 'female' THEN 'femmes' ELSE 'hommes' END, 'english', 'lecture_lente', ARRAY[1,3,5], ARRAY[18,18,18], 'Europe/Paris', 6, NULL);
  l := public.enseignants_pour_eleve(x.e) -> 'classes';
  PERFORM pg_temp.verifier(l #>> '{0,id}' = c::text AND (l #>> '{0,hors_langue}')::boolean AND NOT (l #>> '{0,conseillee}')::boolean AND pg_temp.ligne(x.e) -> 'classe_proposee' = 'null'::jsonb, s || ' 14 possible, jamais conseillee, et dit : ' || l::text);
 END LOOP;
 RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.fin('13-14', SQLERRM); END $cas$;

DO $$ DECLARE v text; BEGIN
  SELECT string_agg(cas || ' : ' || coalesce(detail, ''), E'\n') INTO v FROM pg_temp.resultats WHERE NOT ok;
  IF v IS NOT NULL THEN RAISE EXCEPTION 'LANGUES DU PLACEMENT ROUGE : %', v; END IF;
END $$;
SELECT count(*) AS cas_verts FROM pg_temp.resultats WHERE ok;
