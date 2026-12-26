-- UNE SEULE PAGE DE FIN DE SÉANCE (migration 20261226400500, 26/12/2026). Une enseignante et une classe par foyer d'essai.
--   A. LA PAIE, CENTIME POUR CENTIME : la même présence corrigée par l'ancien cahier (foyers 1 et 4) et par la page (2 et 5),
--      élève absent puis séance « élève absent » ; le témoin (3) ne corrige rien. Même montant, même ligne de présence.
--   B. personne n'est venu : la page s'envoie sans réponse, couvre la paie, quitte « À terminer », et ne se paie pas deux fois ;
--      « élève absent » et « panne » aussi ; rejouer le même envoi n'écrit rien de plus ;
--   C. une séance close par l'ancien cahier reste close : la page le dit et le rend à relire, l'envoi est refusé ; pareil pour
--      une séance d'avant la règle du point, avec un présent ; après la règle, avec un présent, le point est encore attendu ;
--   D. private.point_seance_attendu n'a pas bougé : une séance sans présent ne retient jamais le mois ;
--   E. un présent en partie, seul, reçoit sa carte ;
--   F. « il était bien là » : motif, élève de la séance, droit (le titulaire remplacé ne l'a plus, son remplaçant l'a),
--      décision de la direction jamais remplacée ;
--   G. la sourate validée, retirée, validée de nouveau ; « prêt pour le bilan » dit puis retiré ;
--   H. rien ne part vers une famille ni un élève ; anon n'exécute rien.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
\ir _paie_fixtures.sql
INSERT INTO public.app_config (key, value) VALUES
  ('point_seance.debut', to_jsonb((now() - interval '40 days')::text)), ('point_seance.tient_lieu_de_cahier', 'true')
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
SELECT essai.creer_foyer(n), essai.creer_eleve(n, 1, 'a_jour', 'ordinaire') FROM generate_series(1, 9) n;

CREATE FUNCTION pg_temp.jour(d int) RETURNS date LANGUAGE sql AS $$ SELECT current_date - d $$;
-- Le même geste que l'application, sous l'identité de l'enseignante du foyer n (ou d'une autre personne) : « ok » ou le refus.
CREATE FUNCTION pg_temp.dire(p_qui uuid, p_role text, p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text := 'ok';
BEGIN
  PERFORM essai.qui(p_qui, p_role);
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated';
    EXECUTE p_sql;
  EXCEPTION WHEN insufficient_privilege THEN v := 'refus'; WHEN OTHERS THEN v := SQLERRM;
  END;
  EXECUTE 'RESET ROLE';
  PERFORM essai.qui(NULL, NULL);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.prof(n int, p_sql text) RETURNS text LANGUAGE sql AS $$ SELECT pg_temp.dire(essai.prof(n), 'teacher', p_sql) $$;
CREATE FUNCTION pg_temp.lire(n int, i int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM essai.qui(essai.prof(n), 'teacher');
  v := public.cahier_lire(essai.seance_id(n, i));
  PERFORM essai.qui(NULL, NULL);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.envoyer(n int, i int, p_envoi uuid DEFAULT gen_random_uuid(), p_note text DEFAULT NULL,
                                p_passages jsonb DEFAULT '{}') RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.prof(n, format('SELECT public.cahier_envoyer(%L, %L, %L, %L, %L, %L, NULL, false)',
                                essai.seance_id(n, i), p_envoi, '{}', p_passages, '{}', p_note)) $$;
CREATE FUNCTION pg_temp.corriger(n int, i int, p_motif text, p_eleve uuid DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.prof(n, format('SELECT public.point_presence_corriger(%L, %L, %L)',
                                essai.seance_id(n, i), coalesce(p_eleve, essai.eleve(n)), p_motif)) $$;
CREATE FUNCTION pg_temp.ancien(n int, i int, p_motif text) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.prof(n, format('INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
    VALUES (%L, %L, %L, %L)', essai.seance_id(n, i), 'essai-' || n || '-' || i,
    jsonb_build_object('version', 1, 'eleves', jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'student_id', essai.eleve(n), 'confirme', p_motif IS NULL, 'motif_exception', p_motif)))), essai.prof(n))) $$;
-- La séance attend-elle encore son enseignante dans « À terminer » ?
CREATE FUNCTION pg_temp.attend(n int, i int) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM private.seances_a_terminer(essai.prof(n)) x WHERE x.seance = essai.seance_id(n, i)) $$;
CREATE FUNCTION pg_temp.releve(n int, i int) RETURNS text LANGUAGE sql AS $$
  SELECT x.presents || ' present(s), ' || x.montant || ' ' || x.devise || ', attente ' || x.en_attente
    FROM private.pai_releve_seances(pg_temp.jour(20)::timestamptz, now()) x WHERE x.seance = essai.seance_id(n, i) $$;
-- Tout ce que la paie sait de cette séance : écrit au grand livre, et relevé du mois.
CREATE FUNCTION pg_temp.paie(n int, i int) RETURNS text LANGUAGE sql AS $$
  SELECT essai.paie(n, i) || ' ; ' || coalesce(pg_temp.releve(n, i), 'aucune ligne') || ' ; '
         || (SELECT count(*) FROM public.tresorerie_mouvements m WHERE m.source_id = essai.seance_id(n, i)::text) || ' mouvement(s)' $$;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA pg_temp TO authenticated, anon;

-- essai.tenir, avec une autre fin que « terminée » : personne n'est venu.
DO $$ BEGIN EXECUTE replace(replace(replace(pg_get_functiondef('essai.tenir(int,int,date,boolean)'::regprocedure),
  'p_present boolean)', 'p_present boolean, p_fin text)'), $x$status = 'ended'$x$, $x$status = p_fin::public.session_status$x$),
  $x$status = 'in_progress' WHERE id = v_s$x$, $x$status = 'in_progress' WHERE id = v_s AND p_fin IN ('ended', 'tech_failure')$x$); END $$;

-- 1 et 2 : personne ; 3 : le témoin ; 4 et 5 : « élève absent » ; 6 : le reste.
SELECT essai.tenir(n, 1, pg_temp.jour(3), false, CASE WHEN n IN (4, 5) THEN 'student_absent' ELSE 'ended' END) FROM generate_series(1, 7) n;
CREATE TEMP TABLE avant AS
  SELECT n, pg_temp.paie(n, 1) AS paie,
         (SELECT count(*) FROM public.notifications) AS avis, (SELECT count(*) FROM public.push_sortants) AS push,
         (SELECT count(*) FROM public.courriels_sortants) AS courriels FROM generate_series(1, 7) n;

-- A. La paie des deux chemins -------------------------------------------------------------------------------------------------
SELECT essai.vrai(pg_temp.attend(n, 1), 'A avant : la séance attend') FROM generate_series(1, 5) n;
SELECT essai.vrai(pg_temp.ancien(1, 1, 'Son coupé, il suivait') = 'ok', 'A l''ancien cahier corrige');
SELECT essai.vrai(pg_temp.ancien(4, 1, 'Son coupé, il suivait') = 'ok', 'A l''ancien cahier corrige, élève absent');
SELECT essai.vrai(pg_temp.corriger(2, 1, 'Son coupé, il suivait') = 'ok', 'A la page corrige');
SELECT essai.vrai(pg_temp.corriger(5, 1, 'Son coupé, il suivait') = 'ok', 'A la page corrige, élève absent');
SELECT essai.vrai(pg_temp.attend(2, 1), 'A corriger n''envoie pas la page');
-- Présent désormais : sa carte est là.
SELECT essai.vrai(jsonb_array_length(pg_temp.lire(n, 1) -> 'eleves') = 1, 'A l''élève corrigé a sa carte') FROM unnest(ARRAY[2, 5]) n;
SELECT essai.vrai(pg_temp.prof(n, format('SELECT public.cahier_envoyer(%L, %L, %L, ''{}'', ''{}'', NULL, NULL, false)',
  essai.seance_id(n, 1), gen_random_uuid(), jsonb_build_object(essai.eleve(n), 'a_renforcer'))) = 'ok', 'A la page part') FROM unnest(ARRAY[2, 5]) n;
SELECT essai.vrai(pg_temp.envoyer(3, 1) = 'ok', 'A le témoin clôt sans corriger');
\o
SELECT n, a.paie AS avant, pg_temp.paie(n, 1) AS apres, (essai.relancer(n, 1), pg_temp.paie(n, 1)) AS relancee
  FROM avant a WHERE n <= 5 ORDER BY n;
\o /dev/null
SELECT essai.vrai(essai.paie(1, 1) > 0 AND essai.paie(3, 1) < essai.paie(1, 1), 'A la correction se paie, le témoin non');
SELECT essai.vrai(pg_temp.paie(1, 1) = pg_temp.paie(2, 1), 'A même paie, au centime, par les deux chemins : '
  || pg_temp.paie(1, 1) || ' et ' || pg_temp.paie(2, 1));
SELECT essai.vrai(pg_temp.paie(4, 1) = pg_temp.paie(5, 1), 'A même paie pour « élève absent » : '
  || pg_temp.paie(4, 1) || ' et ' || pg_temp.paie(5, 1));
SELECT essai.vrai(pg_temp.releve(2, 1) LIKE '1 present%', 'A la correction se lit au relevé du mois');
SELECT essai.vrai(count(DISTINCT (o.etat, o.motif, o.decide_par = essai.prof(x.n), t.statut)) = 1 AND count(*) = 4, 'A même ligne de présence')
  FROM unnest(ARRAY[1, 2, 4, 5]) x(n)
  JOIN public.session_presence_override o ON o.session_id = essai.seance_id(x.n, 1)
 CROSS JOIN LATERAL private.presence_temps_reel(o.session_id, o.profile_id) t;

-- B. Personne n'est venu ------------------------------------------------------------------------------------------------------
SELECT essai.vrai(NOT pg_temp.attend(3, 1) AND private.cahier_semaine_couvert(essai.seance_id(3, 1))
  AND private.point_seance_couvre(essai.seance_id(3, 1)), 'B la page couvre la paie et quitte « À terminer »');
SELECT essai.vrai((SELECT paie FROM avant WHERE n = 3) = pg_temp.paie(3, 1)
  OR replace((SELECT paie FROM avant WHERE n = 3), 'attente true', 'attente false') = pg_temp.paie(3, 1), 'B clore ne change aucun montant');
SELECT essai.tenir(6, 2, pg_temp.jour(4), false, 'tech_failure'), essai.tenir(6, 3, pg_temp.jour(5), false, 'student_absent'),
       essai.tenir(6, 4, pg_temp.jour(6), false, 'teacher_absent');
SELECT essai.vrai((pg_temp.lire(6, i) ->> 'peut_envoyer')::boolean AND pg_temp.lire(6, i) -> 'eleves' = '[]'
  AND jsonb_array_length(pg_temp.lire(6, i) -> 'hors_point') = 1 AND pg_temp.lire(6, i) ->> 'close_le' IS NULL,
  'B la page se propose, l''élève parmi les absents') FROM unnest(ARRAY[1, 2, 3]) i;
SELECT essai.vrai(pg_temp.envoyer(6, i, essai.seance_id(6, i), 'Personne') = 'ok' AND NOT pg_temp.attend(6, i), 'B close')
  FROM unnest(ARRAY[1, 2, 3]) i;
SELECT essai.vrai(pg_temp.envoyer(6, 1, essai.seance_id(6, 1), 'Personne') = 'ok', 'B rejoué');
SELECT essai.vrai((SELECT count(*) FROM public.point_seance_journal j WHERE j.session_id = essai.seance_id(6, 1)) = 1, 'B le même envoi, une seule écriture');
SELECT essai.vrai(pg_temp.envoyer(6, 4) = 'point_seance_seance_non_tenue', 'B une séance dont l''enseignante était absente n''a pas de page');

-- C. Close par l'ancien cahier ------------------------------------------------------------------------------------------------
SELECT essai.vrai(pg_temp.ancien(7, 1, NULL) = 'ok' AND NOT pg_temp.attend(7, 1), 'C l''ancien cahier clôt encore (gardé hors ligne)');
SELECT essai.vrai(pg_temp.lire(7, 1) ->> 'close_le' IS NOT NULL AND NOT (pg_temp.lire(7, 1) ->> 'peut_envoyer')::boolean, 'C la page dit close');
SELECT essai.vrai(pg_temp.envoyer(7, 1) = 'point_seance_deja_close', 'C l''envoi est refusé');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.point_seance WHERE session_id = essai.seance_id(7, 1)), 'C rien n''est écrit');
-- Avant la règle du point (il y a 50 jours), l'élève était là et l'ancien cahier est parti.
SELECT essai.tenir(7, 2, pg_temp.jour(50), true), essai.tenir(7, 3, pg_temp.jour(50), true), essai.tenir(7, 4, pg_temp.jour(5), true);
SELECT essai.vrai(pg_temp.ancien(7, i, NULL) = 'ok', 'C l''ancien cahier part') FROM unnest(ARRAY[2, 4]) i;
CREATE TEMP TABLE paie_c AS SELECT pg_temp.paie(7, 2) AS paie;
SELECT essai.vrai(jsonb_array_length(pg_temp.lire(7, 2) -> 'eleves') = 1 AND pg_temp.lire(7, 2) ->> 'close_le' IS NOT NULL
  AND NOT (pg_temp.lire(7, 2) ->> 'peut_envoyer')::boolean, 'C avant la règle, avec un présent : close');
SELECT essai.vrai(pg_temp.lire(7, 2) #>> '{ancien,eleves,0,student_id}' = essai.eleve(7)::text, 'C l''ancien cahier se relit');
SELECT essai.vrai(pg_temp.envoyer(7, 2) = 'point_seance_deja_close', 'C avant la règle : l''envoi est refusé');
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.point_seance WHERE session_id = essai.seance_id(7, 2)), 'C avant la règle : rien n''est écrit');
SELECT essai.vrai((SELECT paie FROM paie_c) = pg_temp.paie(7, 2), 'C avant la règle : la paie ne bouge pas');
SELECT essai.vrai(pg_temp.lire(7, 3) ->> 'close_le' IS NULL AND pg_temp.lire(7, 3) -> 'ancien' = 'null'
  AND (pg_temp.lire(7, 3) ->> 'peut_envoyer')::boolean, 'C avant la règle, sans ancien cahier : la page s''écrit');
SELECT essai.vrai(pg_temp.lire(7, 4) ->> 'close_le' IS NULL AND (pg_temp.lire(7, 4) ->> 'peut_envoyer')::boolean
  AND private.point_seance_attendu(essai.seance_id(7, 4)), 'C après la règle, avec un présent : le point est attendu, l''ancien cahier n''y suffit pas');

-- D. Le mois ne se bloque pas -------------------------------------------------------------------------------------------------
SELECT essai.tenir(8, 1, pg_temp.jour(3), false), essai.tenir(8, 2, pg_temp.jour(4), true);
SELECT essai.vrai(NOT private.point_seance_attendu(essai.seance_id(8, 1)) AND private.point_seance_attendu(essai.seance_id(8, 2)),
  'D sans présent : jamais attendu par le versement ; avec un présent : comme avant');

-- E. Un présent en partie, seul -----------------------------------------------------------------------------------------------
SELECT essai.tenir(9, 1, pg_temp.jour(3), false);
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT essai.seance_id(9, 1), essai.eleve(9), t::public.session_event_type,
       pg_temp.jour(3) + interval '18 hours' + m * interval '1 minute', 'livekit_webhook' FROM (VALUES ('joined', 0), ('left', 10)) x(t, m);
SELECT essai.vrai(pg_temp.lire(9, 1) #>> '{a_ajouter,0,student_id}' = essai.eleve(9)::text, 'E sa carte est proposée');
SELECT essai.vrai(pg_temp.envoyer(9, 1, gen_random_uuid(), NULL, jsonb_build_object(essai.eleve(9), jsonb_build_array(jsonb_build_object(
  'support', 'c0a4a000-0000-4000-8000-0000000c0a4a', 'debut', '{"ou":"2","rang":6}'::jsonb, 'fin', '{"ou":"2","rang":16}'::jsonb)))) = 'ok', 'E envoyée');
SELECT essai.vrai(EXISTS (SELECT 1 FROM public.point_seance_passages p WHERE p.session_id = essai.seance_id(9, 1) AND p.student_id = essai.eleve(9)),
  'E sa carte part seule');

-- F. « Il était bien là » -----------------------------------------------------------------------------------------------------
SELECT essai.vrai(pg_temp.corriger(8, 1, m) = 'presence_motif', 'F un motif, 500 signes au plus') FROM unnest(ARRAY[NULL, '  ', repeat('a', 501)]) m;
SELECT essai.vrai(pg_temp.corriger(8, 1, 'Là', essai.eleve(1)) = 'point_seance_eleve_absent', 'F un élève d''une autre classe : refusé');
SELECT essai.vrai(pg_temp.prof(1, format('SELECT public.point_presence_corriger(%L, %L, ''Là'')', essai.seance_id(8, 1), essai.eleve(8))) = 'refus',
  'F une autre enseignante : refusée');
SELECT essai.vrai(pg_temp.dire(q, r, format('SELECT public.point_presence_corriger(%L, %L, ''Là'')', essai.seance_id(8, 1), essai.eleve(8))) = 'refus',
  'F ' || r || ' : refusé') FROM (VALUES (essai.titulaire(8), 'guardian'), (essai.eleve(8), 'student'),
                                         ('a0000000-0000-4000-8000-000000000001'::uuid, 'admin')) x(q, r);
SELECT essai.vrai(pg_temp.corriger(6, 4, 'Là') = 'point_seance_seance_non_tenue', 'F une séance non tenue : refusée');
INSERT INTO public.session_presence_override(session_id, profile_id, etat, motif, decide_par)
VALUES (essai.seance_id(8, 1), essai.eleve(8), 'excusee', 'Prévenue', 'a0000000-0000-4000-8000-000000000001');
SELECT essai.vrai(pg_temp.corriger(8, 1, 'Là') = 'presence_deja_decidee', 'F refusé, déjà décidé');
SELECT essai.vrai((SELECT etat = 'excusee' AND motif = 'Prévenue' FROM public.session_presence_override WHERE session_id = essai.seance_id(8, 1)),
  'F la décision de la direction reste');
-- Remplacé : c'est le remplaçant qui a tenu la séance, lui seul corrige.
SELECT essai.tenir(9, 2, pg_temp.jour(4), false);
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence)
VALUES (essai.seance_id(9, 2), 'remplacement_pris', essai.prof(9), essai.prof(1), essai.prof(1), gen_random_uuid());
SELECT essai.vrai(pg_temp.corriger(9, 2, 'Là') = 'refus', 'F le titulaire remplacé : refusé');
SELECT essai.vrai(pg_temp.prof(1, format('SELECT public.point_presence_corriger(%L, %L, ''Là'')', essai.seance_id(9, 2), essai.eleve(9))) = 'ok',
  'F son remplaçant : accepté');
SELECT essai.vrai(pg_temp.corriger(2, 1, 'Autre motif') = 'ok', 'F redire');
SELECT essai.vrai((SELECT count(*) = 1 AND min(motif) = 'Autre motif' FROM public.session_presence_override WHERE session_id = essai.seance_id(2, 1)),
  'F redire change le motif, sans doublon');

-- G. La sourate et le bilan ---------------------------------------------------------------------------------------------------
CREATE FUNCTION pg_temp.valider(n int, p_sourate int, p_par int DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.prof(coalesce(p_par, n), format('SELECT public.valider_sourate(%L, %L, %s)', essai.classe(n), essai.eleve(n), p_sourate)) $$;
CREATE FUNCTION pg_temp.bilan(n int, p_pret text, p_par int DEFAULT NULL) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.prof(coalesce(p_par, n), format('SELECT public.dire_pret_bilan(%L, %L, %s)', essai.classe(n), essai.eleve(n), p_pret)) $$;
CREATE FUNCTION pg_temp.active(n int, p_sourate int) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM public.sourates_validees WHERE student_id = essai.eleve(n) AND sourate_numero = p_sourate AND retiree_le IS NULL) $$;
CREATE FUNCTION pg_temp.prets(n int) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v bigint;
BEGIN
  PERFORM essai.qui(essai.prof(n), 'teacher');
  SELECT count(*) INTO v FROM public.observations_classe(essai.classe(n)) WHERE nature = 'pret_bilan' AND student_id = essai.eleve(n);
  PERFORM essai.qui(NULL, NULL);
  RETURN v;
END $$;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA pg_temp TO authenticated, anon;
SELECT essai.vrai(pg_temp.valider(8, 112) = 'ok' AND pg_temp.active(8, 112), 'G validée');
CREATE TEMP TABLE v1 AS SELECT * FROM public.sourates_validees WHERE student_id = essai.eleve(8);
SELECT essai.vrai(pg_temp.valider(8, 112) = 'ok', 'G redite');
SELECT essai.vrai((SELECT v = v1 FROM public.sourates_validees v, v1 WHERE v.student_id = essai.eleve(8)),
  'G déjà validée : rien ne bouge');
SELECT essai.vrai(pg_temp.prof(8, format('SELECT public.retirer_sourate_validee(%L, 112, NULL)', essai.eleve(8))) = 'ok' AND NOT pg_temp.active(8, 112), 'G retirée');
SELECT essai.vrai(pg_temp.valider(8, 112) = 'ok' AND pg_temp.active(8, 112), 'G validée de nouveau');
SELECT essai.vrai(pg_temp.valider(8, 2) = 'sourate_hors_des_bases', 'G hors des 17 sourates : refusée');
SELECT essai.vrai(pg_temp.valider(8, 113, 1) = 'refus' AND pg_temp.bilan(8, 'true', 1) = 'refus', 'G une autre enseignante : refusée');
SELECT essai.vrai(pg_temp.bilan(8, 'true') = 'ok' AND pg_temp.bilan(8, 'true') = 'ok' AND pg_temp.prets(8) = 1, 'G prêt : dit une fois');
SELECT essai.vrai(pg_temp.bilan(8, 'false') = 'ok' AND pg_temp.prets(8) = 0, 'G prêt : retiré');
SELECT essai.vrai(pg_temp.bilan(8, 'true') = 'ok' AND pg_temp.prets(8) = 1, 'G prêt : redit');
SELECT essai.vrai(pg_temp.bilan(8, 'NULL') = 'refus', 'G ni oui ni non : refusé');

-- H. Rien ne part vers les familles -------------------------------------------------------------------------------------------
-- L'ancien cahier (1, 4, 7) envoyait l'avis « séance terminée » ; la page, elle, n'en envoie aucun de nouveau.
SELECT essai.vrai(NOT EXISTS (SELECT 1 FROM public.notifications x, generate_series(1, 9) n
  WHERE n NOT IN (1, 4, 7) AND x.destinataire IN (essai.titulaire(n), essai.second(n), essai.eleve(n))
    AND x.evenement = 'seance_terminee'), 'H aucun avis aux familles');
SELECT essai.vrai((SELECT count(*) FROM public.courriels_sortants) = (SELECT max(courriels) FROM avant)
  AND (SELECT count(*) FROM public.push_sortants) = (SELECT max(push) FROM avant), 'H aucun courriel, aucun push');
SELECT essai.vrai(NOT has_function_privilege('anon', f, 'EXECUTE') AND NOT has_function_privilege('service_role', f, 'EXECUTE'), 'H ' || f)
  FROM unnest(ARRAY['public.point_presence_corriger(uuid,uuid,text)', 'public.valider_sourate(uuid,uuid,integer)',
                    'public.dire_pret_bilan(uuid,uuid,boolean)']) f;
\o
SELECT 'UNE SEULE PAGE DE FIN : scenarios verts' AS resultat;
ROLLBACK;
