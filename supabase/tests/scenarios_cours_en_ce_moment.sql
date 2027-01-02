-- CLASSES « EN CE MOMENT » (02/01/2027), serveur : le signal, le probleme de chaque cours, les lignes de classes.
-- Migrations 20261227100400 a 100440 ; plan : docs/current/CLASSES-EN-CE-MOMENT-2027-01-02.md.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK), psql -v ON_ERROR_STOP=1.
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _cours_en_ce_moment_fixtures.sql
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'EN CE MOMENT ROUGE : %', p_label; END IF;
  RAISE NOTICE 'EN CE MOMENT OK %', p_label;
END $$;
SELECT pg_temp.semer(18, 2);
CREATE FUNCTION pg_temp.c(i integer, m numeric) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(pg_temp.d(), 'admin');
  v := private.cours_en_direct_json(pg_temp.s(i), pg_temp.t(i, m));
  PERFORM pg_temp.qui(NULL, NULL);
  RETURN v;
END $$;
-- Le probleme en un mot : code, rang, geste, pris_en_main, minute depuis laquelle il dure, qui.
CREATE FUNCTION pg_temp.pb(i integer, m numeric) RETURNS text LANGUAGE sql AS $$
  SELECT concat_ws(' ', b ->> 'code', b ->> 'rang', coalesce(b ->> 'geste', '-'), coalesce(b ->> 'pris_en_main', '-'),
           coalesce(round(extract(epoch FROM (b ->> 'depuis')::timestamptz - pg_temp.t(i, 0)) / 60, 1)::text, '-'),
           (SELECT string_agg(coalesce(x ->> 'prenom', '?'), ',' ORDER BY x ->> 'prenom') FROM jsonb_array_elements(b -> 'personnes') x))
    FROM (SELECT nullif(pg_temp.c(i, m) -> 'probleme', 'null'::jsonb) AS b) z WHERE b IS NOT NULL $$;
CREATE FUNCTION pg_temp.suite(i integer, m numeric) RETURNS numeric LANGUAGE sql AS $$
  SELECT round(extract(epoch FROM (pg_temp.c(i, m) ->> 'prochain_changement')::timestamptz - pg_temp.t(i, 0)) / 60, 1) $$;
CREATE FUNCTION pg_temp.fait(p_qui uuid, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  SET LOCAL ROLE authenticated;
  BEGIN EXECUTE 'SELECT to_jsonb(' || p_sql || ')' INTO v;
  EXCEPTION WHEN OTHERS THEN v := jsonb_build_object('refus', SQLERRM); END;
  RESET ROLE; PERFORM pg_temp.qui(NULL, NULL);
  RETURN v;
END $$;

-- ===== 1. Le signal =====
DELETE FROM public.cours_signaux;
SELECT pg_temp.ev(1, 0, 'joined', -2);
SELECT pg_temp.vrai((SELECT rang = 1 FROM public.cours_signaux WHERE session_id = pg_temp.s(1)), 'une entree pose le signal du cours');
SELECT pg_temp.ev(1, 1, 'joined', 1); SELECT pg_temp.ev(1, 2, 'joined', 1);
SELECT pg_temp.vrai((SELECT rang = 3 FROM public.cours_signaux WHERE session_id = pg_temp.s(1))
  AND (SELECT count(*) = 1 FROM public.cours_signaux), 'chaque entree avance le rang de ce cours, et de lui seul');
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.s(1), pg_temp.p(1), e::public.session_event_type, now(), 'livekit_webhook'
  FROM unnest(enum_range(NULL::public.session_event_type)) e WHERE e::text NOT IN ('joined', 'left') LIMIT 1;
SELECT pg_temp.vrai((SELECT rang = 3 FROM public.cours_signaux WHERE session_id = pg_temp.s(1)), 'un autre evenement ne signale rien');
INSERT INTO public.salle_exclusions (session_id, profile_id, exclu_par) VALUES (pg_temp.s(1), pg_temp.p(1, 1), pg_temp.p(1));
UPDATE public.salle_exclusions SET readmis_le = now(), readmis_par = pg_temp.p(1) WHERE session_id = pg_temp.s(1);
SELECT pg_temp.vrai((SELECT rang = 5 FROM public.cours_signaux WHERE session_id = pg_temp.s(1)), 'une exclusion et un retour signalent');
UPDATE public.sessions SET ended_at = ended_at + interval '5 minutes' WHERE id = pg_temp.s(1);
UPDATE public.sessions SET ended_at = ended_at - interval '5 minutes', updated_at = now() WHERE id = pg_temp.s(1);
UPDATE public.sessions SET room = room WHERE id = pg_temp.s(1);
SELECT pg_temp.vrai((SELECT rang = 7 FROM public.cours_signaux WHERE session_id = pg_temp.s(1)), 'un cours deplace signale ; une ecriture qui ne le change pas, non');
SAVEPOINT absence;
INSERT INTO public.absences_eleve (eleve_id, du, au, fuseau, debut_le, fin_le, notee_par)
SELECT pg_temp.p(1, 1), current_date - 1, current_date + 1, 'Europe/Paris', now() - interval '1 day', now() + interval '1 day', pg_temp.d();
SELECT pg_temp.vrai((SELECT rang = 8 FROM public.cours_signaux WHERE session_id = pg_temp.s(1)), 'une absence annoncee signale le cours de cet eleve');
ROLLBACK TO SAVEPOINT absence;
SELECT pg_temp.vrai((SELECT max(place) <= 511 AND min(place) >= 0 FROM (SELECT (hashtextextended(gen_random_uuid()::text, 0) & 511) AS place
  FROM generate_series(1, 5000)) q), 'cinq mille cours, 512 lignes au plus');
-- Le signal en panne, de trois facons : l'entree est toujours ecrite.
SAVEPOINT panne;
ALTER TABLE public.cours_signaux RENAME TO cours_signaux_disparue;
SELECT pg_temp.ev(2, 1, 'joined', 1);
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.session_events WHERE session_id = pg_temp.s(2) AND event_type = 'joined'),
  'PANNE 1, table absente : l''entree en salle est ecrite');
SELECT pg_temp.vrai(current_setting('rewayah.cours_signal_arrete', true) = '1', 'apres un echec, plus aucun essai dans cette transaction');
ROLLBACK TO SAVEPOINT panne;
ALTER TABLE public.cours_signaux ADD CONSTRAINT casse CHECK (rang < 0) NOT VALID;
SELECT pg_temp.ev(2, 1, 'joined', 1);
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.session_events WHERE session_id = pg_temp.s(2) AND event_type = 'joined')
  AND NOT EXISTS (SELECT 1 FROM public.cours_signaux WHERE session_id = pg_temp.s(2)), 'PANNE 2, ecriture refusee : l''entree est ecrite');
ROLLBACK TO SAVEPOINT panne;
-- PANNE 3, un verrou tenu par quelqu'un d'autre : supabase/tests/concurrence_cours_signaux.sh.

-- ===== 2. Les portes =====
SELECT pg_temp.vrai(
  (SELECT bool_and(coalesce(pg_temp.fait(q, r, '(SELECT count(*) FROM public.cours_signaux)'), '0'::jsonb) = '0'::jsonb
                   AND pg_temp.fait(q, r, 'public.cours_en_direct()') ? 'refus'
                   AND pg_temp.fait(q, r, format('public.cours_en_direct(NULL, %L)', pg_temp.s(1))) ? 'refus')
     FROM (VALUES (pg_temp.p(1), 'teacher'), (pg_temp.p(1, 1), 'student'), (pg_temp.p(1, 1), 'guardian'), (pg_temp.p(1), 'controller')) v(q, r))
  AND pg_temp.fait(pg_temp.d(), 'admin', '(SELECT count(*) FROM public.cours_signaux)') = '1'::jsonb,
  'enseignant, eleve, famille et controleur ne lisent ni le signal ni les cours ; la direction lit le signal');
SELECT pg_temp.vrai(NOT has_table_privilege('anon', 'public.cours_signaux', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.cours_signaux', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.cours_signaux', 'UPDATE')
  AND NOT has_function_privilege('authenticated', 'private.cours_en_direct_json(uuid,timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.cours_coupures(timestamptz)', 'EXECUTE'),
  'personne n''ecrit le signal ; les fonctions internes sont fermees');

-- ===== 3. Un probleme par cours =====
SELECT pg_temp.vrai(pg_temp.pb(1, 10) IS NULL AND pg_temp.suite(1, 10) = 60
  AND pg_temp.c(1, 10) #>> '{tenu_par,id}' = pg_temp.p(1)::text AND pg_temp.c(1, 10) #>> '{titulaire,id}' = pg_temp.p(1)::text
  AND (pg_temp.c(1, 10) #>> '{tenu_par,present}')::boolean AND pg_temp.c(1, 10) ->> 'fuseau' = 'Europe/Paris',
  'un cours qui va bien : aucun probleme, rien a relire avant la fin ; qui le tient et le titulaire sont nommes');
SELECT pg_temp.ev(2, 1, 'joined', 1);
SELECT pg_temp.vrai(pg_temp.pb(2, 2) IS NULL AND pg_temp.suite(2, 2) = 3, 'eleve seul : calme pendant le delai, a relire a 3 min');
SELECT pg_temp.vrai(pg_temp.pb(2, 3) = 'eleves_seuls 6 remplacer - 0.0 Eleve1', 'eleve seul, delai passe : ' || coalesce(pg_temp.pb(2, 3), 'rien'));
SELECT pg_temp.vrai(pg_temp.pb(3, 4) = 'enseignant_absent 5 remplacer - 0.0 Enseignant3', 'personne : ' || coalesce(pg_temp.pb(3, 4), 'rien'));
-- Sorti pendant le cours.
SELECT pg_temp.ev(4, 0, 'joined', 0); SELECT pg_temp.ev(4, 1, 'joined', 0); SELECT pg_temp.ev(4, 2, 'joined', 0); SELECT pg_temp.ev(4, 0, 'left', 10);
SELECT pg_temp.vrai(pg_temp.pb(4, 10.3) IS NULL AND pg_temp.suite(4, 10.3) = 10.5, 'sorti depuis vingt secondes : rien encore');
SELECT pg_temp.vrai(pg_temp.pb(4, 10.6) = 'eleves_seuls 6 remplacer - 10.0 Eleve1,Eleve2'
  AND pg_temp.c(4, 10.6) #>> '{tenu_par,sorti_le}' IS NOT NULL, 'sorti depuis plus de trente secondes : ' || coalesce(pg_temp.pb(4, 10.6), 'rien'));
SAVEPOINT retour;
SELECT pg_temp.ev(4, 0, 'joined', 12);
SELECT pg_temp.vrai(pg_temp.pb(4, 12) IS NULL, 'il revient : le probleme disparait');
ROLLBACK TO SAVEPOINT retour;
-- La direction a nomme quelqu'un.
INSERT INTO public.remplacements_seance (session_id, enseignant_titulaire_id, enseignant_remplacant_id, evenement, decision_direction, motif, acteur_id, cle_idempotence, cree_le)
SELECT pg_temp.s(4), pg_temp.p(4), pg_temp.p(18), 'remplacement_designe_admin', true, 'connexion', pg_temp.d(), gen_random_uuid(), pg_temp.t(4, 11);
SELECT pg_temp.vrai(pg_temp.pb(4, 12) = 'eleves_seuls 6 - enseignant_designe 10.0 Eleve1,Eleve2' AND pg_temp.suite(4, 12) = 13
  AND pg_temp.c(4, 12) #>> '{tenu_par,id}' = pg_temp.p(18)::text AND pg_temp.c(4, 12) #>> '{titulaire,id}' = pg_temp.p(4)::text
  AND pg_temp.c(4, 12) #>> '{tenu_par,role}' = 'remplacant',
  'un enseignant est nomme : la carte le dit et ne repropose rien ; ' || coalesce(pg_temp.pb(4, 12), 'rien'));
SELECT pg_temp.vrai(pg_temp.pb(4, 13.5) = 'eleves_seuls 6 remplacer - 10.0 Eleve1,Eleve2', 'il n''entre pas en deux minutes : un autre est propose');
-- L'enseignant qu'on remplace est encore dans la salle : les eleves ne sont pas seuls.
SAVEPOINT remplace;
SELECT pg_temp.ev(4, 0, 'joined', 11.5);
SELECT pg_temp.vrai(pg_temp.pb(4, 12) = 'remplacant_attendu 5 - enseignant_designe 11.0 Enseignant18', 'le remplacant n''est pas entre : ' || coalesce(pg_temp.pb(4, 12), 'rien'));
ROLLBACK TO SAVEPOINT remplace;
-- Le cours s'est fini plus tot : l'enseignant a quitte en le voulant, les eleves aussi.
SAVEPOINT tot;
SELECT pg_temp.ev(10, k, 'joined', 0) FROM generate_series(0, 2) k; SELECT pg_temp.ev(10, k, 'left', 20) FROM generate_series(0, 2) k;
SELECT pg_temp.vrai(pg_temp.pb(10, 21) LIKE 'enseignant_absent 5%', 'tous coupes a la vingtieme minute : ce n''est pas une fin de cours');
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES (pg_temp.s(10), pg_temp.p(10), 'left', pg_temp.t(10, 20.05), 'user_action');
SELECT pg_temp.vrai(pg_temp.pb(10, 21) IS NULL AND (pg_temp.c(10, 21) ->> 'termine_tot_le')::timestamptz = pg_temp.t(10, 20), 'il a touche « Quitter » : le cours est fini, personne n''est absent');
ROLLBACK TO SAVEPOINT tot;
SELECT pg_temp.ev(10, k, 'joined', 0) FROM generate_series(0, 2) k; SELECT pg_temp.ev(10, k, 'left', 45) FROM generate_series(0, 2) k;
SELECT pg_temp.vrai(pg_temp.pb(10, 50) IS NULL AND pg_temp.c(10, 50) ->> 'termine_tot_le' IS NOT NULL, 'tous partis apres les trois quarts du cours : fini plus tot');
ROLLBACK TO SAVEPOINT tot;
-- Un eleve bloque : compte, exclu, paiement ; le plus lourd donne le geste.
SELECT pg_temp.ev(5, 0, 'joined', 0); SELECT pg_temp.ev(5, 2, 'joined', 0);
INSERT INTO public.salle_exclusions (session_id, profile_id, exclu_par, exclu_le) VALUES (pg_temp.s(5), pg_temp.p(5, 1), pg_temp.p(5), pg_temp.t(5, 4));
SELECT pg_temp.vrai(pg_temp.pb(5, 5) = 'eleve_bloque 4 readmettre - 4.0 Eleve1', 'exclu : ' || coalesce(pg_temp.pb(5, 5), 'rien'));
SELECT pg_temp.ev(6, 0, 'joined', 0); SELECT pg_temp.ev(6, 2, 'joined', 0);
UPDATE public.profiles SET access_until = now() - interval '1 day' WHERE id = pg_temp.p(6, 1);
SELECT pg_temp.vrai(pg_temp.pb(6, 5) = 'eleve_bloque 4 regler_compte - - Eleve1', 'compte : ' || coalesce(pg_temp.pb(6, 5), 'rien'));
SAVEPOINT argent;
CREATE OR REPLACE FUNCTION private.fac_eleve_suspendu(p_profil uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
  AS $$ SELECT p_profil::text LIKE 'ec100000-0000-4000-8000-000006000001' $$;
SELECT pg_temp.vrai(pg_temp.pb(6, 5) = 'eleve_bloque 4 regler_paiement - - Eleve1', 'paiement : ' || coalesce(pg_temp.pb(6, 5), 'rien'));
ROLLBACK TO SAVEPOINT argent;
-- Il entre et sort : quatre absences de trente secondes en dix minutes.
SELECT pg_temp.ev(7, 0, 'joined', 0); SELECT pg_temp.ev(7, 2, 'joined', 0); SELECT pg_temp.ev(7, 1, 'joined', 4);
SELECT pg_temp.ev(7, 1, 'left', m), pg_temp.ev(7, 1, 'joined', m + 0.5) FROM unnest(ARRAY[5, 6, 7]) m;
SELECT pg_temp.vrai(pg_temp.pb(7, 7.6) IS NULL, 'trois absences : rien');
SELECT pg_temp.ev(7, 1, 'left', 8);
SELECT pg_temp.vrai(pg_temp.pb(7, 8.1) IS NULL AND pg_temp.suite(7, 8.1) = 8.3, 'la quatrieme ne compte qu''apres vingt secondes, et l''ecran relit a cet instant');
SELECT pg_temp.ev(7, 1, 'joined', 8.5);
SELECT pg_temp.vrai(pg_temp.pb(7, 9) = 'va_et_vient 3 ecrire - 5.0 Eleve1' AND pg_temp.c(7, 9) #>> '{probleme,personnes,0,fois}' = '4'
  AND pg_temp.suite(7, 9) = 15 AND pg_temp.pb(7, 15) IS NULL, 'quatre absences : ' || coalesce(pg_temp.pb(7, 9), 'rien') || ', fini dix minutes apres');
UPDATE public.app_config SET value = '5'::jsonb WHERE key = 'cours.va_et_vient_fois';
SELECT pg_temp.vrai(pg_temp.pb(7, 9) IS NULL, 'le nombre d''absences se lit dans le reglage');
UPDATE public.app_config SET value = '4'::jsonb WHERE key = 'cours.va_et_vient_fois';
SAVEPOINT departs;
SELECT pg_temp.ev(10, k, 'joined', 0) FROM generate_series(0, 2) k;
-- Changer d'appareil six fois (le neuf entre, l'ancien sort), couper dix secondes six fois, quitter six fois en le voulant.
SELECT pg_temp.ev(10, 1, 'joined', m), pg_temp.ev(10, 1, 'left', m + 0.05) FROM generate_series(1, 6) m;
SELECT pg_temp.vrai(pg_temp.pb(10, 7) IS NULL AND NOT EXISTS (SELECT 1 FROM private.cours_departs(pg_temp.s(10), pg_temp.t(10, 7)) WHERE profile_id = pg_temp.p(10, 1)),
  'changer d''appareil n''est pas sortir');
SELECT pg_temp.ev(10, 2, 'left', m), pg_temp.ev(10, 2, 'joined', m + 0.17) FROM generate_series(1, 6) m;
SELECT pg_temp.vrai(pg_temp.pb(10, 7) IS NULL, 'des coupures de dix secondes : rien');
SELECT pg_temp.ev(10, 0, 'left', m), pg_temp.ev(10, 0, 'joined', m + 0.5) FROM generate_series(1, 6) m;
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.s(10), pg_temp.p(10), 'left', pg_temp.t(10, m + 0.03), 'user_action' FROM generate_series(1, 6) m;
SELECT pg_temp.vrai(pg_temp.pb(10, 7) IS NULL AND (SELECT count(*) = 6 AND bool_and(volontaire) FROM private.cours_departs(pg_temp.s(10), pg_temp.t(10, 7)) WHERE profile_id = pg_temp.p(10)),
  'six sorties voulues, chacune notee deux fois : six departs, aucun probleme');
ROLLBACK TO SAVEPOINT departs;
SELECT pg_temp.vrai(pg_temp.c(7, 9)::text !~ '(qualite|quality|debit|reseau)', 'la qualite du lien n''est lue pour personne');
-- L'enseignant attend seul ; un eleve a prevenu.
SELECT pg_temp.ev(8, 0, 'joined', 0);
SELECT pg_temp.vrai(pg_temp.pb(8, 2) IS NULL AND pg_temp.pb(8, 3) = 'eleves_absents 2 ecrire_famille - 0.0 Eleve1,Eleve2', 'aucun eleve : ' || coalesce(pg_temp.pb(8, 3), 'rien'));
INSERT INTO public.absences_eleve (eleve_id, du, au, fuseau, debut_le, fin_le, notee_par)
SELECT pg_temp.p(c, k), current_date - 1, current_date + 1, 'Europe/Paris', now() - interval '1 day', now() + interval '1 day', pg_temp.d()
  FROM (VALUES (8, 1), (9, 1), (9, 2)) v(c, k);
SELECT pg_temp.vrai(pg_temp.pb(8, 3) = 'eleves_absents 2 ecrire_famille - 0.0 Eleve2'
  AND (SELECT (e ->> 'prevenu')::boolean FROM jsonb_array_elements(pg_temp.c(8, 3) -> 'eleves') e WHERE e ->> 'prenom' = 'Eleve1'),
  'celui qui a prevenu n''est jamais dans le probleme');
SELECT pg_temp.vrai(pg_temp.pb(9, 10) IS NULL, 'tous ont prevenu : ni eleves absents, ni enseignant absent');
SELECT pg_temp.ev(9, 0, 'joined', 0);
SELECT pg_temp.vrai(pg_temp.pb(9, 10) IS NULL, 'tous ont prevenu et l''enseignant est venu : rien');
-- La fin est passee.
SELECT pg_temp.vrai(pg_temp.pb(1, 60.2) IS NULL AND pg_temp.pb(1, 61) = 'depassement 1 - - 60.0', 'apres la fin, salle occupee : ' || coalesce(pg_temp.pb(1, 61), 'rien'));
SELECT pg_temp.vrai(pg_temp.pb(3, 61) IS NULL AND NOT (pg_temp.c(3, 61) ->> 'peut_reporter')::boolean, 'apres la fin, salle vide : rien');

-- ===== 4. Une cause commune =====
SELECT pg_temp.ev(c, k, 'joined', 0) FROM generate_series(11, 15) c, generate_series(0, 2) k;
SELECT pg_temp.ev(c, k, 'left', m) FROM (VALUES (11, 12), (12, 12.5)) v(c, m), generate_series(0, 2) k;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.cours_coupures(pg_temp.t(1, 14))), 'deux salles videes ensemble : sous le seuil');
UPDATE public.app_config SET value = '20'::jsonb WHERE key = 'cours.coupure_commune_part';
SELECT pg_temp.ev(13, k, 'left', 13.9) FROM generate_series(0, 2) k; SELECT pg_temp.ev(14, k, 'left', 18) FROM generate_series(0, 2) k;
SELECT pg_temp.vrai((SELECT array_agg(session_id ORDER BY session_id) = ARRAY[pg_temp.s(11), pg_temp.s(12), pg_temp.s(13)]
    AND bool_and(salles = 3 AND depuis = pg_temp.t(1, 12)) FROM private.cours_coupures(pg_temp.t(1, 19))),
  'trois salles videes en deux minutes : ces trois-la, ni la quatrieme six minutes apres, ni celle qui continue');
SAVEPOINT reprise;
UPDATE public.app_config SET value = '50'::jsonb WHERE key = 'cours.coupure_commune_part';
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.cours_coupures(pg_temp.t(1, 19))), 'trois salles sur treize : moins de la moitie, ce n''est pas le service de visio');
ROLLBACK TO SAVEPOINT reprise;
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES (pg_temp.s(13), pg_temp.p(13), 'left', pg_temp.t(13, 13.95), 'user_action');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.cours_coupures(pg_temp.t(1, 19))), 'une des trois a ete quittee en le voulant : ce n''est plus une panne');
ROLLBACK TO SAVEPOINT reprise;
SELECT pg_temp.ev(13, 1, 'joined', 19);
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.cours_coupures(pg_temp.t(1, 19.5))), 'une salle reprend : la cause commune s''efface');
ROLLBACK TO SAVEPOINT reprise;
SAVEPOINT finale;
SELECT pg_temp.ev(c, k, 'joined', 20), pg_temp.ev(c, k, 'left', 53) FROM generate_series(11, 14) c, generate_series(0, 2) k;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.cours_coupures(pg_temp.t(1, 55))), 'dans les dix dernieres minutes, les salles se vident : ce n''est pas une panne');
ROLLBACK TO SAVEPOINT finale;

-- ===== 5. La lecture publique =====
CREATE TEMP TABLE lu AS SELECT pg_temp.fait(pg_temp.d(), 'admin', 'public.cours_en_ce_moment()') AS j;
SELECT pg_temp.vrai((SELECT array_agg(r ORDER BY o) = array_agg(r ORDER BY r DESC, o)
    FROM (SELECT coalesce((e #>> '{probleme,rang}')::int, 0) AS r, o FROM lu, jsonb_array_elements(j) WITH ORDINALITY x(e, o)) q),
  'les cours viennent du plus grave au plus calme');
SELECT pg_temp.vrai((SELECT count(*) = 3 AND bool_and(e #>> '{cause_commune,salles}' = '3') FROM lu, jsonb_array_elements(j) e WHERE e -> 'cause_commune' <> 'null'::jsonb),
  'les trois cours coupes portent la cause commune');
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.fait(pg_temp.d(), 'admin', format('public.cours_en_ce_moment(NULL, %L)', pg_temp.s(11)))) = 1
  AND pg_temp.fait(pg_temp.d(), 'admin', format('public.cours_en_ce_moment(NULL, %L)', pg_temp.s(11))) #>> '{0,cause_commune,salles}' = '3',
  'relire un seul cours rend ce cours, avec sa cause commune');
UPDATE public.sessions SET started_at = now() - interval '65 minutes', ended_at = now() - interval '5 minutes' WHERE id IN (pg_temp.s(1), pg_temp.s(3));
SELECT pg_temp.vrai((SELECT count(*) FILTER (WHERE e ->> 'session_id' = pg_temp.s(1)::text AND e #>> '{probleme,code}' = 'depassement') = 1
    AND count(*) FILTER (WHERE e ->> 'session_id' = pg_temp.s(3)::text) = 0 FROM jsonb_array_elements(pg_temp.fait(pg_temp.d(), 'admin', 'public.cours_en_ce_moment()')) e),
  'apres la fin : la salle occupee reste lue, la salle vide sort de la liste');

SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(pg_temp.fait(pg_temp.d(), 'admin', 'public.cours_en_direct()')) e
    WHERE (e ->> 'fin')::timestamptz <= now()), 'une application deja installee ne recoit aucun cours fini');

-- ===== 5 bis. L'apercu (20261227100440) =====
CREATE TEMP TABLE un AS SELECT pg_temp.fait(pg_temp.d(), 'admin', format('public.cours_en_ce_moment(NULL, %L)', pg_temp.s(4))) -> 0 AS j;
SELECT pg_temp.vrai((SELECT jsonb_array_length(j -> 'faits') = 5 AND (j #>> '{faits,0,nature}') = 'nomme' AND (j #>> '{faits,0,nom}') = 'Enseignant18'
    AND (j #>> '{faits,1,nature}') = 'sortie' FROM un), 'un seul cours demande : ce qui s''est passe, le plus recent d''abord');
SELECT pg_temp.vrai((SELECT j #>> '{eleves,0,foyer,id}' = pg_temp.x('f', 4, 1)::text AND j #>> '{eleves,0,fuseau}' = 'Europe/Paris'
    AND j -> 'eleves' -> 0 ? 'age' AND j -> 'tenu_par' ? 'dossier' AND j -> 'titulaire' ? 'dossier' FROM un),
  'chaque eleve porte sa famille, son age et sa ville ; chaque enseignant, son dossier');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(pg_temp.fait(pg_temp.d(), 'admin', 'public.cours_en_ce_moment()')) e WHERE e ? 'faits'),
  'la lecture de tous les cours ne porte pas ce qui s''est passe');

-- ===== 6. Les lignes de classes =====
SELECT pg_temp.vrai((SELECT l -> 'eleves' -> 0 ->> 'prenom' = 'Eleve1' AND jsonb_array_length(l -> 'eleves') = 2
    AND l #>> '{prochainCours,id}' = pg_temp.s(5)::text AND l ? 'prochainCours' AND l ? 'creeLe'
    FROM jsonb_array_elements(pg_temp.fait(pg_temp.d(), 'admin', 'public.lister_classes(''toutes'', NULL, ''{}'', ''nom'', NULL, 100)') -> 'lignes') l
   WHERE l ->> 'id' = pg_temp.x('c', 5)::text), 'une classe porte ses eleves et son cours en cours');
SELECT pg_temp.vrai((SELECT (l #>> '{prochainCours,debut}')::timestamptz > now() FROM private.cl_lignes_json(ARRAY[pg_temp.x('c', 3)], current_date, true) x(i, l)),
  'son cours fini, la classe porte le suivant');
SELECT pg_temp.qui(pg_temp.d(), 'admin');
SELECT pg_temp.vrai((SELECT l #> '{eleves,0,prenom}' = 'null'::jsonb FROM private.cl_lignes_json(ARRAY[pg_temp.x('c', 5)], current_date, true) x(i, l)),
  'les prenoms se masquent comme les autres noms');
CREATE OR REPLACE FUNCTION private.a_capacite(p_capacite text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
  AS $$ SELECT p_capacite <> 'eleves.voir' $$;
SELECT pg_temp.vrai((SELECT bool_and(e -> 'prenom' = 'null'::jsonb) AND count(*) > 0 FROM
    jsonb_array_elements(pg_temp.fait(pg_temp.d(), 'admin', 'public.lister_classes(''toutes'', NULL, ''{}'', ''nom'', NULL, 100)') -> 'lignes') l, jsonb_array_elements(l -> 'eleves') e)
  AND (SELECT bool_and(e -> 'prenom' = 'null'::jsonb) AND count(*) > 0 FROM
    jsonb_array_elements(pg_temp.fait(pg_temp.d(), 'admin', format('public.dossier_classe(%L)', pg_temp.x('c', 5))) #> '{classe,eleves}') e),
  'sans « eleves.voir », la liste et le dossier d''une classe ne rendent aucun prenom d''eleve');
ROLLBACK;
