-- LES PRÉNOMS DE LA CLASSE, PARENT QUI OUVRE LA SALLE POUR SON ENFANT (migration 20261226400600, 26/12/2026).
--   1. avant d'ouvrir la salle, le parent est refusé ; après, il lit les prénoms de la classe, les mêmes trois champs et les mêmes
--      lignes que l'élève lui-même ;
--   2. refusés : le parent d'une autre classe (sur son enfant, et sur celui d'un autre), le parent d'un camarade qui n'a pas ouvert la
--      salle, le parent retiré (compte désactivé, ou foyer changé), l'élève, l'enseignant, la direction ;
--   3. refusé pendant une visite, même s'il avait ouvert la salle avant ;
--   4. l'enfant sorti de la classe, ou une autre séance : refusé ; anon n'exécute rien ;
--   5. avoir ouvert la salle une fois ne suffit pas : séance finie, annulée, pas encore ouverte, classe fermée, enfant suspendu,
--      impayé, désactivé, à l'accès échu ou sorti par l'enseignant : refusé, un cas chacun.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
\ir _paiement_fixtures.sql
\ir _paie_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n, 1, 'a_jour', 'ordinaire') FROM generate_series(1, 3) n;
-- L'élève du foyer 2 est dans la classe du foyer 1 ; le foyer 3 est ailleurs.
UPDATE public.groupe_membres SET groupe_id = essai.classe(1) WHERE student_id = essai.eleve(2);
UPDATE public.profiles SET first_name = 'Prénom ' || n FROM generate_series(1, 3) n WHERE id = essai.eleve(n);
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id) VALUES
  (essai.seance_id(1, 1), essai.prof(1), now() - interval '10 minutes', now() + interval '50 minutes', 'in_progress', essai.classe(1)),
  (essai.seance_id(3, 1), essai.prof(3), now() - interval '10 minutes', now() + interval '50 minutes', 'in_progress', essai.classe(3));
INSERT INTO public.session_participants(session_id, profile_id, role) VALUES
  (essai.seance_id(1, 1), essai.eleve(1), 'student'), (essai.seance_id(1, 1), essai.eleve(2), 'student'),
  (essai.seance_id(3, 1), essai.eleve(3), 'student') ON CONFLICT DO NOTHING;

CREATE FUNCTION pg_temp.lire(p_qui uuid, p_role text, p_seance uuid, p_eleve uuid) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM essai.qui(p_qui, p_role);
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated';
    SELECT string_agg(to_jsonb(c)::text, ' ' ORDER BY c.profile_id) INTO v FROM public.camarades_seance_enfant(p_seance, p_eleve) c;
  EXCEPTION WHEN insufficient_privilege THEN v := 'refus';
  END;
  EXECUTE 'RESET ROLE';
  PERFORM essai.qui(NULL, NULL);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.eleve_lit(n int) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM essai.qui(essai.eleve(n), 'student');
  SELECT string_agg(to_jsonb(c)::text, ' ' ORDER BY c.profile_id) INTO v FROM public.camarades_classe_eleve() c;
  PERFORM essai.qui(NULL, NULL);
  RETURN v;
END $$;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA pg_temp TO authenticated;
CREATE FUNCTION pg_temp.parent(n int) RETURNS text LANGUAGE sql AS $$
  SELECT pg_temp.lire(essai.titulaire(n), 'guardian', essai.seance_id(1, 1), essai.eleve(n)) $$;

-- 1. Avant, après
SELECT essai.vrai(pg_temp.parent(1) = 'refus', '1 salle pas encore ouverte par ce parent : refusé');
SELECT public.autoriser_jeton_video_eleve(essai.seance_id(1, 1), essai.titulaire(1), essai.eleve(1), 'wss://a.test', 'wss://b.test');
SELECT essai.vrai(pg_temp.parent(1) LIKE '%Prénom 2%', '1 il lit le camarade de son enfant');
SELECT essai.vrai(pg_temp.parent(1) = pg_temp.eleve_lit(1), '1 les mêmes champs et les mêmes lignes que l''élève');

-- 2. Les autres
SELECT essai.vrai(pg_temp.parent(2) = 'refus', '2 le parent d''un camarade, salle pas ouverte : refusé');
SELECT essai.vrai(pg_temp.lire(essai.titulaire(3), 'guardian', essai.seance_id(1, 1), e) = 'refus', '2 le parent d''une autre classe : refusé')
  FROM unnest(ARRAY[essai.eleve(1), essai.eleve(3)]) e;
SELECT essai.vrai(pg_temp.lire(essai.titulaire(1), 'guardian', essai.seance_id(1, 1), essai.eleve(2)) = 'refus', '2 l''enfant d''un autre foyer : refusé');
SELECT essai.vrai(pg_temp.lire(essai.titulaire(1), 'guardian', essai.seance_id(3, 1), essai.eleve(1)) = 'refus', '2 une autre séance : refusé');
SELECT essai.vrai(pg_temp.lire(q, r, essai.seance_id(1, 1), essai.eleve(1)) = 'refus', '2 ' || r || ' : refusé')
  FROM (VALUES (essai.eleve(1), 'student'), (essai.prof(1), 'teacher'), ('a0000000-0000-4000-8000-000000000001'::uuid, 'admin')) x(q, r);

SAVEPOINT retire;
UPDATE public.profiles SET account_status = 'disabled' WHERE id = essai.titulaire(1);
SELECT essai.vrai(pg_temp.parent(1) = 'refus', '2 parent retiré, compte désactivé : refusé');
ROLLBACK TO retire;
UPDATE public.profiles SET household_id = (SELECT household_id FROM public.profiles WHERE id = essai.titulaire(3)) WHERE id = essai.eleve(1);
SELECT essai.vrai(pg_temp.parent(1) = 'refus', '2 l''enfant n''est plus de son foyer : refusé');
ROLLBACK TO retire;

-- 3. Pendant sa visite
INSERT INTO public.guardian_session_visit(session_id, groupe_id, observateur_profile_id, role, enfant_profile_id, entered_at, visit_number, policy_version)
VALUES (essai.seance_id(1, 1), essai.classe(1), essai.titulaire(1), 'guardian_observer', essai.eleve(1), now(), 1, 'essai');
SELECT essai.vrai(pg_temp.parent(1) = 'refus', '3 pendant une visite : refusé');
ROLLBACK TO retire;
SELECT essai.vrai(pg_temp.parent(1) <> 'refus', '3 sans visite : rendu');

-- 4. Sorti de la classe
UPDATE public.groupe_membres SET left_at = now(), left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id = essai.eleve(1);
SELECT essai.vrai(pg_temp.parent(1) = 'refus', '4 l''enfant n''est plus dans la classe : refusé');
SELECT essai.vrai(NOT has_function_privilege('anon', 'public.camarades_seance_enfant(uuid,uuid)', 'EXECUTE'), '4 anon');
ROLLBACK TO retire;

-- 5. Les portes de la salle, relues à chaque lecture
CREATE FUNCTION pg_temp.ferme(p_quoi text, p_geste text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  IF pg_temp.parent(1) = 'refus' THEN RAISE EXCEPTION '5 % : déjà refusé avant le geste', p_quoi; END IF;
  BEGIN
    EXECUTE p_geste;
    v := pg_temp.parent(1);
    RAISE EXCEPTION USING ERRCODE = 'ZZ001', MESSAGE = v;
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN v := SQLERRM;
  END;
  PERFORM essai.vrai(v = 'refus', '5 ' || p_quoi || ' : refusé');
END $$;
SELECT pg_temp.ferme('séance finie, passé la grâce',
  format('UPDATE public.sessions SET started_at = now() - interval ''3 hours'', ended_at = now() - interval ''2 hours'' WHERE id = %L', essai.seance_id(1, 1)));
SELECT pg_temp.ferme('séance ' || s, format('SET LOCAL session_replication_role = replica; UPDATE public.sessions SET status = %L WHERE id = %L; SET LOCAL session_replication_role = origin', s, essai.seance_id(1, 1)))
  FROM unnest(ARRAY['ended', 'canceled', 'canceled_late', 'teacher_absent', 'student_absent', 'tech_failure']) s;
SELECT pg_temp.ferme('salle pas encore ouverte',
  format('SET LOCAL session_replication_role = replica; UPDATE public.sessions SET status = ''planned'', started_at = now() + interval ''2 hours'', ended_at = now() + interval ''3 hours'' WHERE id = %L; SET LOCAL session_replication_role = origin', essai.seance_id(1, 1)));
SELECT pg_temp.ferme('classe fermée',
  format('SET LOCAL session_replication_role = replica; UPDATE public.groupes SET ended_at = now(), ended_by = ''a0000000-0000-4000-8000-000000000001'', end_reason = ''essai'' WHERE id = %L; SET LOCAL session_replication_role = origin', essai.classe(1)));
SELECT pg_temp.ferme('enfant sorti par l''enseignant',
  format('INSERT INTO public.salle_exclusions(session_id, profile_id, exclu_par) VALUES (%L, %L, %L)', essai.seance_id(1, 1), essai.eleve(1), essai.prof(1)));
SELECT pg_temp.ferme('compte de l''enfant désactivé', format('UPDATE public.profiles SET account_status = ''disabled'' WHERE id = %L', essai.eleve(1)));
SELECT pg_temp.ferme('accès de l''enfant échu', format('UPDATE public.profiles SET access_until = now() - interval ''1 day'' WHERE id = %L', essai.eleve(1)));
SELECT pg_temp.ferme('enfant suspendu pour paiement',
  format('INSERT INTO public.acces_suspensions_paiement(profile_id, facture_id, jour) SELECT profile_id, id, current_date FROM public.factures_mensuelles WHERE profile_id = %L', essai.eleve(1)));
-- Première facture jamais payée, délai passé, sans suspension écrite.
SELECT pg_temp.ferme('premier mois impayé, délai passé',
  format('INSERT INTO public.app_config(key, value) VALUES (''paiement.premier_avant_cours'', ''true'') ON CONFLICT (key) DO UPDATE SET value = excluded.value;
          SET LOCAL session_replication_role = replica;
          UPDATE public.factures_mensuelles SET statut = ''a_financer'', financee_le = NULL, motif_cloture = NULL, total_mineur = 5500,
                 emise_le = now() - interval ''30 days'' WHERE profile_id = %L;
          SET LOCAL session_replication_role = origin', essai.eleve(1)));
SELECT essai.vrai(pg_temp.parent(1) LIKE '%Prénom 2%', '5 rien de tout cela : la liste se lit encore');
\o
SELECT 'CAMARADES PAR LE PARENT : scenarios verts' AS resultat;
ROLLBACK;
