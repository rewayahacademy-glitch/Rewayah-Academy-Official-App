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
SELECT pg_temp.vrai((SELECT payload = jsonb_build_object('avant', true, 'apres', false,
                             'classe', (SELECT g.libelle FROM public.groupes g WHERE g.id = essai.classe(1)))
                       FROM public.audit_logs WHERE action = 'classe_alertes_reglees'), 'le journal dit quelle classe et l''etat');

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

-- Relecture du 31/12/2026, quatre cas. Classe 1 eteinte, classe 2 allumee ; quatre seances neuves par classe :
-- 2 a venir et designee, 3 a venir et declaree absente, 4 sans enseignant, recherche ouverte avant l'extinction, 5 passee non tenue.
ALTER TABLE public.teacher_profiles DISABLE TRIGGER USER;
INSERT INTO public.teacher_profiles (profile_id, kyc_status) SELECT essai.prof(n), 'approved' FROM generate_series(1, 3) n
ON CONFLICT (profile_id) DO UPDATE SET kyc_status = 'approved';
ALTER TABLE public.teacher_profiles ENABLE TRIGGER USER;
CREATE FUNCTION pg_temp.s(n int, k int) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('ab00000' || n || '-0000-4000-8000-00000000000' || k)::uuid $$;
CREATE FUNCTION pg_temp.salle(n int, k int) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; w jsonb;
BEGIN
  PERFORM essai.qui(essai.titulaire(n), 'guardian', essai.foyer(n));
  v := public.salle_etat_attente(pg_temp.s(n, k));
  PERFORM essai.qui(essai.eleve(n), 'student', essai.foyer(n));
  w := public.salle_etat_attente(pg_temp.s(n, k));
  PERFORM pg_temp.dir();
  PERFORM pg_temp.vrai(v = w, 'la famille et l''eleve lisent la meme chose (' || n || ', ' || k || ')');
  RETURN v;
END $$;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, groupe_id, created_at)
SELECT pg_temp.s(n, k), essai.prof(n), now() + d, now() + d + interval '1 hour', 'planned', essai.classe(n),
       now() - interval '30 days'
  FROM generate_series(1, 2) n,
       (VALUES (2, interval '5 days'), (3, interval '9 hours'), (4, interval '6 hours'), (5, interval '-9 days')) x(k, d);
INSERT INTO public.session_participants (session_id, profile_id, role)
SELECT pg_temp.s(n, k), essai.eleve(n), 'student' FROM generate_series(1, 2) n, generate_series(2, 5) k ON CONFLICT DO NOTHING;
-- Un remplacement deja compte : le prochain vaut un avertissement.
INSERT INTO public.avertissements_assiduite (session_id, enseignant_id, groupe_id, remplacements_fenetre, issue)
SELECT pg_temp.s(n, 5), essai.prof(n), essai.classe(n), 1, 'premier_remplacement' FROM generate_series(1, 2) n;
-- La recherche s'ouvre dans les deux classes, puis la direction eteint la classe 1.
SELECT private.remplacement_auto_passer(now() + interval '6 hours 4 minutes');
SELECT pg_temp.vrai(pg_temp.salle(1, 4) ->> 'etat' = 'remplacant_cherche', 'recherche ouverte : elle se dit');
SELECT public.regler_alertes_classe(essai.classe(1), false);
SELECT pg_temp.vrai(pg_temp.salle(1, 4) ->> 'etat' = 'attente_titulaire' AND NOT pg_temp.salle(1, 4) ? 'enseignant_absent'
   AND pg_temp.salle(2, 4) ->> 'etat' = 'remplacant_cherche', 'cas 3 : eteinte pendant la recherche, plus aucune recherche dite');
SELECT essai.qui(essai.prof(n), 'teacher'), public.declarer_absence_seance(pg_temp.s(n, 3), gen_random_uuid())
  FROM generate_series(1, 2) n;
SELECT pg_temp.vrai(pg_temp.salle(1, 3) ->> 'etat' = 'attente_titulaire' AND (pg_temp.salle(1, 3) ->> 'enseignant_absent')::boolean
   AND pg_temp.salle(2, 3) ->> 'etat' = 'remplacant_cherche', 'cas 3 : absence declaree, enseignant absent et personne ne cherche');
-- Avant de declarer, l'enseignant lit ce qui suivra ; personne d'autre.
SELECT pg_temp.vrai(public.ma_suite_absence(pg_temp.s(1, 2)) IS NULL, 'la direction ne lit pas la suite d''un enseignant');
SELECT essai.qui(essai.prof(1), 'teacher');
SELECT pg_temp.vrai(public.ma_suite_absence(pg_temp.s(1, 2)) = 'sans_recherche'
   AND public.ma_suite_absence(pg_temp.s(2, 2)) IS NULL, 'alertes eteintes : aucun remplacant annonce a l''enseignant');
SELECT essai.qui(essai.prof(2), 'teacher');
SELECT pg_temp.vrai(public.ma_suite_absence(pg_temp.s(2, 2)) = 'recherche', 'alertes allumees : la recherche est annoncee');
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.ma_suite_absence(uuid)', 'EXECUTE'), 'porte fermee aux inconnus');
SELECT pg_temp.dir();
-- La direction designe : le remplacant le sait dans les deux classes, l'avertissement ne part que pour l'allumee.
SELECT public.designer_remplacant_admin(pg_temp.s(1, 2), essai.prof(3), gen_random_uuid(), true);
UPDATE public.sessions SET started_at = started_at + interval '2 hours', ended_at = ended_at + interval '2 hours'
 WHERE id = pg_temp.s(2, 2);
SELECT public.designer_remplacant_admin(pg_temp.s(2, 2), essai.prof(3), gen_random_uuid(), true);
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.notifications WHERE destinataire = essai.prof(3)
                      AND evenement = 'remplacement_pris' AND params ->> 'portee' = 'remplacant'
                      AND params ->> 'session_id' IN (pg_temp.s(1, 2)::text, pg_temp.s(2, 2)::text)),
                    'cas 2 : le remplacant designe est prevenu, alertes eteintes ou non');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.avertissements_assiduite WHERE issue = 'avertissement'
                      AND session_id IN (pg_temp.s(1, 2), pg_temp.s(2, 2))), 'les deux avertissements sont ecrits');
SELECT pg_temp.vrai((SELECT count(*) = 1 AND bool_and(destinataire = essai.prof(2)) FROM public.notifications
                      WHERE evenement = 'assiduite_avertissement'), 'cas 1 : l''avertissement de la classe eteinte ne part pas');
-- Le courriel du matin : une seance sans date dans chaque classe ; seule l'allumee compte, l'eteinte seule n'ecrit a personne.
UPDATE public.notifications SET cree_le = now() - interval '30 days';
UPDATE public.app_config SET value = to_jsonb(date_part('hour', now() AT TIME ZONE
         private.dir3_resume_fuseau('a0000000-0000-4000-8000-000000000001'))::int) WHERE key = 'courriels.resume_direction.heure';
SELECT pg_temp.vrai((SELECT count(DISTINCT r.groupe_id) = 2 FROM public.seances_reportees r WHERE r.seance_nouvelle_id IS NULL
                      AND r.groupe_id IN (essai.classe(1), essai.classe(2))), 'une seance sans date dans chaque classe');
SAVEPOINT matin;
SELECT public.regler_alertes_classe(essai.classe(2), false);
SELECT pg_temp.vrai(private.dir3_resume_passer(now()) = 0, 'cas 4 : classes eteintes, pas de courriel du matin');
ROLLBACK TO SAVEPOINT matin;
SELECT pg_temp.vrai(private.dir3_resume_passer(now()) = 1, 'cas 4 : une classe allumee, le courriel part');
SELECT pg_temp.vrai((SELECT (donnees ->> 'dates_a_fixer')::int
                      FROM public.courriels_sortants WHERE modele = 'direction_resume_quotidien')
   = (SELECT count(*) FROM public.seances_reportees r WHERE r.seance_nouvelle_id IS NULL AND r.groupe_id = essai.classe(2)),
                    'cas 4 : seule la seance de la classe allumee est comptee');
SELECT pg_temp.vrai(NOT has_table_privilege('authenticated', 'public.classes_reglages', 'SELECT')
  AND NOT has_function_privilege('anon', 'public.regler_alertes_classe(uuid, boolean)', 'EXECUTE'), 'portes fermees');
ROLLBACK;
