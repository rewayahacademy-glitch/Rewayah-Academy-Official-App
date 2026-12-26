\set ON_ERROR_STOP 1
SET session_replication_role = replica;
-- 60 jours suffisent : la comparaison lit tout, compte par compte.
DELETE FROM public.sessions WHERE started_at < now() - interval '60 days';
DELETE FROM public.session_participants sp WHERE NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.id = sp.session_id);
DELETE FROM public.session_events e WHERE NOT EXISTS (SELECT 1 FROM public.sessions s WHERE s.id = e.session_id);
CREATE TABLE private.c AS SELECT g.id AS groupe, g.teacher_id AS ens, split_part(g.libelle, ' ', 2)::int AS n FROM public.groupes g;
CREATE TABLE private.el AS SELECT p.id, p.household_id AS foyer, split_part(p.immutable_id, '-', 3)::int AS n, split_part(p.immutable_id, '-', 4)::int AS k FROM public.profiles p WHERE p.immutable_id LIKE 'ES-ELV-%';
CREATE TABLE private.se AS SELECT s.id, c.n, row_number() OVER (PARTITION BY c.n ORDER BY s.started_at DESC) AS r, s.started_at FROM public.sessions s JOIN private.c ON c.groupe = s.groupe_id;
INSERT INTO auth.users(id, email) SELECT ('5e500000-0000-4000-8000-0000000000' || x)::uuid, x || '@test.invalid' FROM unnest(ARRAY['a1','a2','a3','a4','b1','b2','b3','b4']) x ON CONFLICT DO NOTHING;
INSERT INTO public.households(id, timezone) VALUES ('5e500000-0000-4000-8000-0000000000f7', 'Africa/Dakar');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, access_until, gender) VALUES
 ('5e500000-0000-4000-8000-0000000000a1', 'ES-DIR-1', 'admin', NULL, 'Dir', 'Essai', 'active', NULL, 'male'),
 ('5e500000-0000-4000-8000-0000000000a2', 'ES-CTR-1', 'controller', NULL, 'Ctr', 'Essai', 'active', NULL, 'male'),
 ('5e500000-0000-4000-8000-0000000000a3', 'ES-CTR-2', 'controller', NULL, 'Ctr2', 'Essai', 'active', NULL, 'male'),
 ('5e500000-0000-4000-8000-0000000000a4', 'ES-CPT-1', 'accountant', NULL, 'Cpt', 'Essai', 'active', NULL, 'male'),
 ('5e500000-0000-4000-8000-0000000000b1', 'ES-ADU-1', 'guardian', '5e500000-0000-4000-8000-0000000000f7', 'Adulte', 'Essai', 'active', NULL, 'female'),
 ('5e500000-0000-4000-8000-0000000000b2', 'ES-DES-1', 'guardian', (SELECT foyer FROM private.el WHERE n = 2 AND k = 2), 'Desactive', 'Essai', 'disabled', NULL, 'female'),
 ('5e500000-0000-4000-8000-0000000000b3', 'ES-ECH-1', 'guardian', (SELECT foyer FROM private.el WHERE n = 2 AND k = 3), 'Echu', 'Essai', 'active', now() - interval '1 day', 'female'),
 ('5e500000-0000-4000-8000-0000000000b4', 'ES-TUT-9', 'guardian', (SELECT foyer FROM private.el WHERE n = 4 AND k = 1), 'TuteurQuatre', 'Essai', 'active', NULL, 'female') ON CONFLICT DO NOTHING;
-- 4 : parti il y a 30 jours ; 5 : parti puis revenu ; 6 : classe fermee il y a 25 jours, cours restants annules.
UPDATE public.groupe_membres SET left_at = now() - interval '30 days', left_by = '5e500000-0000-4000-8000-0000000000a1', left_reason = 'essai' WHERE student_id = (SELECT id FROM private.el WHERE n = 4 AND k = 1);
UPDATE public.groupe_membres SET left_at = now() - interval '40 days', left_by = '5e500000-0000-4000-8000-0000000000a1', left_reason = 'essai' WHERE student_id = (SELECT id FROM private.el WHERE n = 5 AND k = 1);
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at) SELECT c.groupe, e.id, now() - interval '20 days' FROM private.el e JOIN private.c USING (n) WHERE n = 5 AND k = 1;
UPDATE public.groupes SET ended_at = now() - interval '25 days', nature_fermeture = 'fin', ended_by = '5e500000-0000-4000-8000-0000000000a1', end_reason = 'essai' WHERE id = (SELECT groupe FROM private.c WHERE n = 6);
UPDATE public.sessions s SET status = 'canceled', motif_annulation = 'fermeture de la classe (definitive) : effectif trop petit' FROM private.se WHERE se.id = s.id AND se.n = 6 AND s.started_at > now() - interval '25 days';
-- 7 : toutes les fins possibles, une seance vide d'eleves.
UPDATE public.sessions s SET status = (ARRAY['canceled','canceled_late','teacher_absent','tech_failure','student_absent'])[se.r]::public.session_status, motif_annulation = CASE WHEN se.r <= 2 THEN 'Fete' END FROM private.se WHERE se.id = s.id AND se.n = 7 AND se.r <= 5;
INSERT INTO public.seances_sans_eleve(session_id, motif, eleves) SELECT id, 'aucun_eleve', 0 FROM private.se WHERE n = 7 AND r = 1;
-- 8 : remplacee par l'enseignant de la classe 9 ; la suivante : absence declaree seulement.
INSERT INTO public.remplacements_seance(session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le)
 SELECT se.id, 'remplacement_pris', c.ens, (SELECT ens FROM private.c WHERE n = 9), c.ens, gen_random_uuid(), se.started_at - interval '1 hour' FROM private.se JOIN private.c USING (n) WHERE n = 8 AND r = 1
 UNION ALL SELECT se.id, 'absence_declaree', c.ens, NULL, c.ens, gen_random_uuid(), se.started_at - interval '1 hour' FROM private.se JOIN private.c USING (n) WHERE n = 8 AND r = 2;
-- 9 : roles masques et visibles dans la seance.
INSERT INTO public.session_participants(session_id, profile_id, role)
 SELECT id, '5e500000-0000-4000-8000-0000000000a2'::uuid, 'masked_controller'::public.participant_role FROM private.se WHERE n = 9 AND r = 1
 UNION ALL SELECT id, '5e500000-0000-4000-8000-0000000000a1', 'admin_masked' FROM private.se WHERE n = 9 AND r = 1
 UNION ALL SELECT id, '5e500000-0000-4000-8000-0000000000a1', 'admin_visible' FROM private.se WHERE n = 9 AND r = 2
 UNION ALL SELECT id, '5e500000-0000-4000-8000-0000000000d1', 'guardian_observer' FROM private.se WHERE n = 1 AND r = 1;
-- 10 : presences decidees a la main ; 11 : un eleve efface ; 12 : un enseignant efface.
INSERT INTO public.session_presence_override(session_id, profile_id, etat, motif, decide_par, decide_le)
 SELECT se.id, e.id, (CASE WHEN se.r = 1 THEN 'excusee' ELSE 'corrigee_manuel' END)::public.presence_state, 'essai', CASE WHEN se.r = 1 THEN '5e500000-0000-4000-8000-0000000000a1'::uuid ELSE c.ens END, now() FROM private.se JOIN private.el e USING (n) JOIN private.c USING (n) WHERE n = 10 AND r <= 2 AND e.k <= 2;
UPDATE public.profiles SET deleted_at = now() WHERE id = (SELECT id FROM private.el WHERE n = 11 AND k = 1) OR id = (SELECT ens FROM private.c WHERE n = 12);
-- L'adulte qui apprend, titulaire de son foyer, dans la classe 13 ; un cours individuel ; lignes effacees.
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode, titulaire_profile_id) VALUES ('5e500000-0000-4000-8000-0000000000b1', 'autonomous', 'standard', '5e500000-0000-4000-8000-0000000000b1');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at) SELECT groupe, '5e500000-0000-4000-8000-0000000000b1', now() - interval '50 days' FROM private.c WHERE n = 13;
INSERT INTO public.session_participants(session_id, profile_id, role) SELECT id, '5e500000-0000-4000-8000-0000000000b1', 'student' FROM private.se WHERE n = 13;
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status) SELECT '5e500000-0000-4000-8000-000000000c01'::uuid, ens, now() - interval '3 days', now() - interval '3 days' + interval '1 hour', 'ended'::public.session_status FROM private.c WHERE n = 1
 UNION ALL SELECT '5e500000-0000-4000-8000-000000000c02', ens, now() - interval '10 minutes', now() + interval '50 minutes', 'in_progress' FROM private.c WHERE n = 2
 UNION ALL SELECT '5e500000-0000-4000-8000-000000000c03', ens, now() + interval '2 days', now() + interval '2 days 1 hour', 'planned' FROM private.c WHERE n = 3
 UNION ALL SELECT '5e500000-0000-4000-8000-000000000c04', ens, now() - interval '4 days', now() - interval '4 days' + interval '1 hour', 'ended' FROM private.c WHERE n = 1;
UPDATE public.sessions SET deleted_at = now() WHERE id = '5e500000-0000-4000-8000-000000000c04';
INSERT INTO public.session_participants(session_id, profile_id, role) SELECT s, ('5e500000-0000-4000-8000-0000000000' || e)::uuid, 'student'::public.participant_role FROM unnest(ARRAY['5e500000-0000-4000-8000-000000000c01','5e500000-0000-4000-8000-000000000c02','5e500000-0000-4000-8000-000000000c03','5e500000-0000-4000-8000-000000000c04']::uuid[]) s, unnest(ARRAY['e1','e2']) e;
UPDATE public.session_participants SET deleted_at = now() WHERE session_id = '5e500000-0000-4000-8000-000000000c01' AND profile_id = '5e500000-0000-4000-8000-0000000000e2';
-- Deux controleurs : l'un a une mission en cours, l'autre une capacite echue.
INSERT INTO private.controle_capacites(profile_id, approved_by, active_from, expires_at, scope_all_groups, scope_group_ids, scope_teacher_ids, grant_idempotency_key) VALUES
 ('5e500000-0000-4000-8000-0000000000a2', '5e500000-0000-4000-8000-0000000000a1', now() - interval '1 day', now() + interval '1 day', true, '{}', '{}', gen_random_uuid()),
 ('5e500000-0000-4000-8000-0000000000a3', '5e500000-0000-4000-8000-0000000000a1', now() - interval '9 days', now() - interval '1 day', true, '{}', '{}', gen_random_uuid());
INSERT INTO private.controle_missions(session_id, groupe_id, enseignant_effectif_id, controleur_id, version_regles, cycle_debut, critere, echeance, statut)
 SELECT se.id, c.groupe, c.ens, x.ctr, 1, current_date, 'cible', now() + interval '1 day', 'attribuee' FROM private.se JOIN private.c USING (n) JOIN (VALUES (1, '5e500000-0000-4000-8000-0000000000a2'::uuid), (2, '5e500000-0000-4000-8000-0000000000a3'::uuid)) x(n, ctr) USING (n) WHERE se.r = 1;
INSERT INTO public.jetons_agent(id, libelle, prefixe, empreinte, profil_observe, parcours, identite_masquee, expire_le, cree_par) VALUES
 ('5e500000-0000-4000-8000-000000000a99', 'essai', 'es', 'es', '5e500000-0000-4000-8000-0000000000d1', 'guardian', true, now() + interval '1 day', '5e500000-0000-4000-8000-0000000000a1');
SET session_replication_role = origin;
ANALYZE;
