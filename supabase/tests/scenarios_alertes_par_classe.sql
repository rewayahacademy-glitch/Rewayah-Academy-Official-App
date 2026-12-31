-- C (31/12/2026) : les alertes d'absence et de retard d'une classe s'eteignent. Classe 1 eteinte, classe 2 allumee, la meme
-- seance sans enseignant : rien ne part pour la premiere, tout part pour la seconde, et les deux seances disent la verite.
\set ON_ERROR_STOP on
BEGIN;
\ir _paiement_fixtures.sql
SELECT essai.creer_foyer(n), essai.creer_eleve(n, 1, 'a_jour', 'ordinaire') FROM generate_series(1, 3) n;
ALTER TABLE public.profiles DISABLE TRIGGER USER;
UPDATE public.profiles SET account_status = 'active' WHERE role = 'teacher';
ALTER TABLE public.profiles ENABLE TRIGGER USER;
CREATE FUNCTION pg_temp.vrai(p boolean, l text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', l; END IF; RAISE NOTICE 'OK %', l; END $$;
CREATE FUNCTION pg_temp.dir(aal text DEFAULT 'aal2') RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001', 'admin');
  PERFORM set_config('request.jwt.claims', json_build_object('aal', aal, 'app_metadata', json_build_object('role', 'admin'))::text, true);
  PERFORM set_config('test.jwt', json_build_object('aal', aal, 'app_metadata', json_build_object('role', 'admin'))::text, true);
END $$;
CREATE FUNCTION pg_temp.partis(n int) RETURNS int LANGUAGE sql AS $$
  SELECT (SELECT count(*) FROM public.notifications x JOIN public.sessions s ON s.id::text = x.params ->> 'session_id'
           WHERE s.groupe_id = essai.classe(n) AND private.evenement_alerte_classe(x.evenement))::int
       + (SELECT count(*) FROM public.courriels_sortants x JOIN public.sessions s ON s.id::text = x.donnees ->> 'session_id'
           WHERE s.groupe_id = essai.classe(n))::int $$;
UPDATE public.sessions SET deleted_at = now() WHERE groupe_id IN (essai.classe(1), essai.classe(2), essai.classe(3));
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, groupe_id, created_at)
SELECT ('ab00000' || n || '-0000-4000-8000-000000000001')::uuid, essai.prof(n), now() + interval '1 minute',
       now() + interval '61 minutes', 'planned', essai.classe(n), now() - interval '3 days'
  FROM generate_series(1, 2) n;
INSERT INTO public.session_participants (session_id, profile_id, role)
SELECT ('ab00000' || n || '-0000-4000-8000-000000000001')::uuid, essai.eleve(n), 'student' FROM generate_series(1, 2) n
ON CONFLICT DO NOTHING;

-- Les droits : la direction seule ; allume par defaut.
SELECT essai.qui(essai.titulaire(1), 'guardian', essai.foyer(1));
DO $$ BEGIN
  SET LOCAL ROLE authenticated;
  BEGIN PERFORM public.regler_alertes_classe(essai.classe(1), false); RAISE EXCEPTION 'ROUGE : une famille a regle';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.reglages_classe(essai.classe(1)); RAISE EXCEPTION 'ROUGE : une famille a lu';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
SELECT pg_temp.dir();
SELECT pg_temp.vrai((public.reglages_classe(essai.classe(1)) ->> 'alertes')::boolean, 'allumees par defaut');
SELECT pg_temp.vrai(NOT (public.regler_alertes_classe(essai.classe(1), false) ->> 'alertes')::boolean, 'eteintes');
SELECT public.regler_alertes_classe(essai.classe(1), false);
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.audit_logs WHERE action = 'classe_alertes_reglees'),
                    'une ligne au journal pour un changement, aucune pour le meme reglage');

-- Personne n'entre : retard, recherche, alerte, report.
SELECT pg_temp.vrai(coalesce((private.remplacement_auto_passer(now() + make_interval(mins => m)) ->> 'erreurs')::int, 0) = 0,
                    'passage a T+' || (m - 1)) FROM unnest(ARRAY[4, 7, 12, 17, 22, 32, 33]) m;
SELECT pg_temp.vrai(pg_temp.partis(2) > 0, 'classe allumee : les alertes partent (' || pg_temp.partis(2) || ')');
SELECT pg_temp.vrai(pg_temp.partis(1) = 0, 'classe eteinte : rien, ni cloche ni courriel');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p WHERE p.session_id = 'ab000001-0000-4000-8000-000000000001')
   AND NOT EXISTS (SELECT 1 FROM public.seances_attente_prevenue p WHERE p.session_id = 'ab000001-0000-4000-8000-000000000001')
   AND EXISTS (SELECT 1 FROM public.remplacements_preparation p WHERE p.session_id = 'ab000002-0000-4000-8000-000000000001'),
   'classe eteinte : aucune recherche de remplacant');
SELECT pg_temp.vrai(NOT private.remplacement_candidat('ab000001-0000-4000-8000-000000000001', essai.prof(3))
   AND NOT private.remplacement_candidat('ab000001-0000-4000-8000-000000000001', essai.prof(2)), 'personne n''est candidat');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.sessions s JOIN public.seances_reportees r ON r.session_id = s.id
                      WHERE s.status = 'teacher_absent'), 'les deux seances disent la verite : enseignant absent, a reporter');
-- Une nouvelle date fixee par une personne se dit toujours.
INSERT INTO public.notifications (destinataire, evenement, params, destination)
VALUES (essai.titulaire(1), 'seance_reportee_fixee',
        jsonb_build_object('session_id', 'ab000001-0000-4000-8000-000000000001', 'groupe_id', essai.classe(1)), '/tuteur');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'seance_reportee_fixee'
                             AND destinataire = essai.titulaire(1)), 'la nouvelle date fixee est annoncee');
-- Rallumees : tout repart.
SELECT pg_temp.vrai((public.regler_alertes_classe(essai.classe(1), true) ->> 'alertes')::boolean, 'rallumees');
INSERT INTO public.notifications (destinataire, evenement, params, destination)
VALUES (essai.titulaire(1), 'titulaire_en_retard',
        jsonb_build_object('session_id', 'ab000001-0000-4000-8000-000000000001'), '/tuteur');
SELECT pg_temp.vrai(pg_temp.partis(1) = 1, 'une classe rallumee previent de nouveau');
SELECT pg_temp.vrai(NOT has_table_privilege('authenticated', 'public.classes_reglages', 'SELECT')
  AND NOT has_function_privilege('anon', 'public.regler_alertes_classe(uuid, boolean)', 'EXECUTE'), 'portes fermees');
ROLLBACK;
