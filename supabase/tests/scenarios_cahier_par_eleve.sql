-- CAHIER-PAR-ELEVE, étape 1 (migrations 20261226399800 à 399860). Les personnes et les séances sont celles de
-- scenarios_point_de_seance.sql (a1 direction ; b1 titulaire ; b2 remplaçant de s4 ; b3 autre enseignant ; t1 tuteur de e1,
-- e2, e3 ; e1 et e3 10-13 ans, e2 6-9 ans ; e3 présent en partie à s2 ; e2 absent à s3), plus s8 : la classe c2, un seul élève.
--   1. droits : tables fermées, gardes par rôle ;
--   2. ce que l'application déjà ouverte envoie, sans passage, marche comme avant, et le cahier vide part aussi ;
--   3. un envoi avec passages, relu par l'enseignant, la famille, la direction, refusé aux autres ; un envoi rejoué ne
--      compte qu'une fois ; un autre appareil ne recouvre rien ;
--   4. mutations rouges : borne inconnue, fin avant le début, une moitié de passage, élève absent, remarque inconnue ;
--      rien n'est écrit à moitié ;
--   5. la proposition : après le dernier arrêt de l'élève, sinon de la classe, sinon la page ; jamais une fin avant ;
--   6. l'absent, le présent en partie, le remplaçant, l'enfant de 6 à 9 ans ;
--   7. chaque support : Coran d'une sourate à l'autre, Juz 'Amma (même arrêt), livre et ses éditions, document, audio ;
--   8. corriger : un passage retiré, un ajouté, la page d'arrêt suit ;
--   9. un seul élève ; 10. rien ne part vers personne ; 11. l'avis de fin de cours ; 12. l'élève présent en partie ;
--  13. les repères des livres, la page de reprise ; 14. « J'ai révisé » ; 15. « la leçon est prête » ; 16. personne : aucun point demandé.
-- Tout est annulé à la fin.
\o /dev/null
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_foyer uuid DEFAULT NULL) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role, 'household_id', p_foyer))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT pg_catalog.md5('cahier-' || p)::uuid $$;

-- 'ok', 'refus' (42501) ou le message de l'erreur.
CREATE FUNCTION pg_temp.essai(p_sql text) RETURNS text
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN 'ok';
EXCEPTION
  WHEN insufficient_privilege THEN RETURN 'refus';
  WHEN OTHERS THEN RETURN SQLERRM;
END $$;

-- Envoi du point de [p_seance] : 'ok', 'refus' ou le code de l'erreur.
CREATE FUNCTION pg_temp.envoi(p_seance text, p_reponses jsonb, p_note text DEFAULT NULL) RETURNS text
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM public.point_seance_envoyer(pg_temp.u(p_seance), p_reponses, p_note);
  RETURN 'ok';
EXCEPTION
  WHEN insufficient_privilege THEN RETURN 'refus';
  WHEN OTHERS THEN RETURN SQLERRM;
END $$;

-- { "<uuid de e1>": "acquis", ... } a partir de { "e1": "acquis", ... }.
CREATE FUNCTION pg_temp.rep(p jsonb) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT coalesce(pg_catalog.jsonb_object_agg(pg_temp.u(k)::text, v), '{}'::jsonb)
       FROM pg_catalog.jsonb_each(p) AS x(k, v) $$;

-- La page de [p_seance], ou {"refus": true}.
CREATE FUNCTION pg_temp.page(p_seance text) RETURNS jsonb
LANGUAGE plpgsql AS $$
BEGIN
  RETURN public.point_seance_lire(pg_temp.u(p_seance));
EXCEPTION
  WHEN insufficient_privilege THEN RETURN '{"refus": true}'::jsonb;
END $$;

-- L'historique de [p_eleve], ou {"refus": true}.
CREATE FUNCTION pg_temp.histo(p_eleve text) RETURNS jsonb
LANGUAGE plpgsql AS $$
BEGIN
  RETURN public.historique_seances_eleve(pg_temp.u(p_eleve));
EXCEPTION
  WHEN insufficient_privilege THEN RETURN '{"refus": true}'::jsonb;
END $$;

-- La reponse lue dans l'historique de [p_eleve] pour [p_seance].
CREATE FUNCTION pg_temp.ligne(p_h jsonb, p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM pg_catalog.jsonb_array_elements(p_h -> 'seances') x
      WHERE x ->> 'session_id' = pg_temp.u(p_seance)::text $$;

GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, uuid), pg_temp.vrai(boolean, text), pg_temp.u(text),
  pg_temp.essai(text), pg_temp.envoi(text, jsonb, text), pg_temp.rep(jsonb), pg_temp.page(text),
  pg_temp.histo(text), pg_temp.ligne(jsonb, text) TO authenticated, anon;

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'cah-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','b3','t1','t2','e1','e2','e3','e9']) AS x;
INSERT INTO public.households(id, timezone) VALUES
  (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.foyer IS NOT NULL THEN pg_temp.u(x.foyer) END,
       x.prenom, 'PS', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','CA-ADM-01','admin',NULL,'Direction'),
   ('b1','CA-ENS-01','teacher',NULL,'Titulaire'),
   ('b2','CA-ENS-02','teacher',NULL,'Remplacante'),
   ('b3','CA-ENS-03','teacher',NULL,'Autre'),
   ('t1','CA-TUT-01','guardian','f1','Tutrice'),
   ('t2','CA-TUT-02','guardian','f2','Autre tutrice'),
   ('e1','CA-ELV-01','student','f1','Aicha'),
   ('e2','CA-ELV-02','student','f1','Bilal'),
   ('e3','CA-ELV-03','student','f1','Chams'),
   ('e9','CA-ELV-09','student','f2','Autre classe')) AS x(id, mat, role, foyer, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode, cohorte)
SELECT pg_temp.u(x.e), 'minor'::public.student_type, x.mode::public.interface_mode, x.coh
  FROM (VALUES ('e1','standard','enfant_10_13'), ('e2','child','enfant_6_9'),
               ('e3','standard','enfant_10_13'), ('e9','standard','enfant_10_13')) AS x(e, mode, coh);
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'An-Nour PS', 1, 18, 'Europe/Paris'),
 (pg_temp.u('c2'), pg_temp.u('b3'), 'enfant', 6, 'Al-Fajr PS', 2, 18, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at)
SELECT pg_temp.u(x.c), pg_temp.u(x.e), pg_catalog.now() - interval '90 days' + x.n * interval '1 minute'
  FROM (VALUES ('c1','e1',1), ('c1','e2',2), ('c1','e3',3), ('c2','e9',1)) AS x(c, e, n);

-- Le programme publie ; e1 et e2 a l'etape 1 ; e3 sans etape (en attente).
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE ps_ids(cle text PRIMARY KEY, id uuid);
INSERT INTO ps_ids VALUES ('v1', public.creer_version_programme(NULL));
SELECT public.preremplir_bases_programme((SELECT id FROM ps_ids WHERE cle = 'v1'));
INSERT INTO ps_ids
SELECT 'n' || c.ordre, c.niveau_id
  FROM public.programme_contenu_admin((SELECT id FROM ps_ids WHERE cle = 'v1')) c;
SELECT public.publier_version_programme((SELECT id FROM ps_ids WHERE cle = 'v1'), 'Version 1 des bases');
RESET ROLE;
GRANT ALL ON ps_ids TO authenticated;
INSERT INTO public.eleve_etape_en_cours(student_id, niveau_id, cohorte, entree_etape_le, entree_niveau_le, origine)
SELECT pg_temp.u(x.e), (SELECT id FROM ps_ids WHERE cle = 'n1'), x.coh,
       current_date - 60, current_date - 60, 'classe'
  FROM (VALUES ('e1','enfant_10_13'), ('e2','enfant_6_9')) AS x(e, coh)
ON CONFLICT (student_id) DO UPDATE SET niveau_id = EXCLUDED.niveau_id;

-- Les seances : lundi 17 h UTC d'il y a deux semaines, et les suivantes.
CREATE FUNCTION pg_temp.lundi() RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT pg_catalog.date_trunc('week', pg_catalog.now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC'
            - interval '14 days' + interval '12 hours' $$;
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.s), pg_temp.u('b1'),
       pg_temp.lundi() + x.j * interval '1 day',
       pg_temp.lundi() + x.j * interval '1 day' + interval '60 minutes',
       x.st::public.session_status, pg_temp.u('c1')
  FROM (VALUES ('s1',0,'ended'), ('s2',2,'ended'), ('s3',4,'ended'), ('s4',7,'ended'),
               ('s5',9,'ended'), ('s7',10,'canceled')) AS x(s, j, st);
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
VALUES (pg_temp.u('s6'), pg_temp.u('b1'), pg_catalog.now() - interval '10 minutes',
        pg_catalog.now() + interval '50 minutes', 'in_progress', pg_temp.u('c1'));
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(s), pg_temp.u(e), 'student'::public.participant_role
  FROM unnest(ARRAY['s1','s2','s3','s4','s5','s6','s7']) AS s,
       unnest(ARRAY['e1','e2','e3']) AS e;
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(s), pg_temp.u('b1'), 'teacher'::public.participant_role
  FROM unnest(ARRAY['s1','s2','s3','s4','s5','s6','s7']) AS s;
-- Presence mesuree : tous de 0 a 60, sauf e3 dix minutes a s2 et e2 absent a s3.
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT s.id, pg_temp.u(e.e), t.t::public.session_event_type,
       s.started_at + (CASE WHEN t.t = 'joined' THEN 0
                            WHEN e.e = 'e3' AND s.id = pg_temp.u('s2') THEN 10
                            ELSE 60 END) * interval '1 minute',
       'livekit_webhook'
  FROM public.sessions s
  CROSS JOIN (VALUES ('e1'), ('e2'), ('e3')) AS e(e)
  CROSS JOIN (VALUES ('joined'), ('left')) AS t(t)
 WHERE s.id IN (pg_temp.u('s1'), pg_temp.u('s2'), pg_temp.u('s3'), pg_temp.u('s4'), pg_temp.u('s5'))
   AND NOT (e.e = 'e2' AND s.id = pg_temp.u('s3'));
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u('s6'), pg_temp.u(e), 'joined'::public.session_event_type,
       pg_catalog.now() - interval '9 minutes', 'livekit_webhook'
  FROM unnest(ARRAY['e1','e2','e3']) AS e;
-- s4 : la direction designe la remplacante b2 avant la seance.
INSERT INTO public.remplacements_seance(session_id, evenement, enseignant_titulaire_id,
  enseignant_remplacant_id, acteur_id, cle_idempotence, origine, cree_le)
VALUES (pg_temp.u('s4'), 'remplacement_designe_admin', pg_temp.u('b1'), pg_temp.u('b2'),
        pg_temp.u('a1'), pg_temp.u('r4'), 'manuelle', pg_temp.lundi() + interval '6 days');

-- Compteurs d'avant : rien ne doit partir vers personne.
CREATE TEMP TABLE ps_avant AS
SELECT (SELECT pg_catalog.count(*) FROM public.notifications) AS notifications,
       (SELECT pg_catalog.count(*) FROM public.push_sortants) AS push,
       (SELECT pg_catalog.count(*) FROM public.courriels_sortants) AS courriels,
       (SELECT pg_catalog.count(*) FROM public.lesson_reports) AS cahiers;
GRANT ALL ON ps_avant TO authenticated;

-- Le point attend toutes les seances de la fixture.
UPDATE public.app_config SET value = pg_catalog.to_jsonb(pg_catalog.now() - interval '40 days')
 WHERE key = 'point_seance.debut';


-- Une séance de la classe c2, un seul élève ; un document, un audio, un lien ; un livre en deux éditions.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
VALUES (pg_temp.u('s8'), pg_temp.u('b3'), pg_temp.lundi() + interval '1 day', pg_temp.lundi() + interval '25 hours', 'ended', pg_temp.u('c2'));
INSERT INTO public.session_participants(session_id, profile_id, role) VALUES
  (pg_temp.u('s8'), pg_temp.u('e9'), 'student'), (pg_temp.u('s8'), pg_temp.u('b3'), 'teacher');
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u('s8'), pg_temp.u('e9'), x.t::public.session_event_type,
       pg_temp.lundi() + interval '24 hours' + x.m * interval '1 minute', 'livekit_webhook'
  FROM (VALUES ('joined', 0), ('left', 60)) AS x(t, m);
INSERT INTO public.library_resource(id, title, short_title, resource_type, access_policy, offline_policy, description, lien_externe)
SELECT pg_temp.u(x.k), x.k, x.k, x.t::public.library_resource_type, 'admin', 'jamais', 'Pour l''essai',
       CASE WHEN x.k = 'lien' THEN 'https://exemple.invalid/' END
  FROM (VALUES ('doc', 'pdf'), ('son', 'audio'), ('lien', 'external_link')) AS x(k, t);
-- Une édition d'essai prend la place de la vraie, le temps des essais.
DELETE FROM public.passage_reperes WHERE famille = 'lire';
INSERT INTO public.passage_reperes(famille, edition, ordre, ou, rangs) VALUES
  ('lire', 1, 1, 'L1', 8), ('lire', 1, 2, 'L2', 6), ('lire', 1, 3, 'R1', 4),
  ('lire', 2, 1, 'L1', 8), ('lire', 2, 2, 'L2', 7), ('lire', 2, 3, 'R1', 4)
ON CONFLICT DO NOTHING;

-- Un passage : support, début, fin (« 2:6 »), édition.
CREATE FUNCTION pg_temp.pa(p_support text, p_debut text, p_fin text, p_edition integer DEFAULT NULL) RETURNS jsonb
LANGUAGE sql AS $$
  SELECT pg_catalog.jsonb_build_object(
    'support', CASE p_support WHEN 'coran' THEN 'c0a4a000-0000-4000-8000-0000000c0a4a'
                              WHEN 'amma' THEN 'c1a55e00-0000-4000-8000-000000000001'
                              WHEN 'lire' THEN 'c1a55e00-0000-4000-8000-000000000002'
                              ELSE pg_temp.u(p_support)::text END,
    'edition', p_edition,
    'debut', pg_catalog.jsonb_build_object('ou', nullif(pg_catalog.split_part(p_debut, ':', 1), ''),
                                           'rang', pg_catalog.split_part(p_debut, ':', 2)::integer),
    'fin', pg_catalog.jsonb_build_object('ou', nullif(pg_catalog.split_part(p_fin, ':', 1), ''),
                                         'rang', pg_catalog.split_part(p_fin, ':', 2)::integer)) $$;
-- Une révision, dans le Coran.
CREATE FUNCTION pg_temp.rev(p_debut text, p_fin text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.pa('coran', p_debut, p_fin) || '{"revision": true}'::jsonb $$;
-- L'inverse, pour lire : « 2:6-2:16 ».
CREATE FUNCTION pg_temp.dit(p jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(p #>> '{debut,ou}', '') || ':' || coalesce(p #>> '{debut,rang}', '?') || '-'
         || coalesce(p #>> '{fin,ou}', '') || ':' || coalesce(p #>> '{fin,rang}', '?') $$;
CREATE FUNCTION pg_temp.cahier(p_seance text, p_reponses text, p_passages jsonb DEFAULT '{}', p_envoi text DEFAULT NULL,
  p_correction boolean DEFAULT false, p_remarques jsonb DEFAULT '{}', p_note text DEFAULT NULL, p_page integer DEFAULT NULL)
RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM public.cahier_envoyer(pg_temp.u(p_seance), pg_temp.u(coalesce(p_envoi, pg_catalog.gen_random_uuid()::text)),
    pg_temp.rep(p_reponses::jsonb), pg_temp.rep(p_passages), pg_temp.rep(p_remarques), p_note, p_page, p_correction);
  RETURN 'ok';
EXCEPTION
  WHEN insufficient_privilege THEN RETURN 'refus';
  WHEN OTHERS THEN RETURN SQLERRM;
END $$;
-- La ligne d'un élève sur la page du cahier.
CREATE FUNCTION pg_temp.eleve(p_seance text, p_eleve text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(public.cahier_lire(pg_temp.u(p_seance)) -> 'eleves') x
   WHERE x ->> 'student_id' = pg_temp.u(p_eleve)::text $$;
CREATE FUNCTION pg_temp.lecon(p_eleve text) RETURNS jsonb LANGUAGE plpgsql AS $$
BEGIN
  RETURN public.lecon_du_jour(pg_temp.u(p_eleve));
EXCEPTION
  WHEN insufficient_privilege THEN RETURN '{"refus": true}'::jsonb;
END $$;
CREATE FUNCTION pg_temp.moi(p text, p_role text, p_foyer text DEFAULT NULL) RETURNS void LANGUAGE sql AS $$
  SELECT pg_temp.qui(pg_temp.u(p), p_role, CASE WHEN p_foyer IS NOT NULL THEN pg_temp.u(p_foyer) END) $$;
GRANT ALL ON ALL FUNCTIONS IN SCHEMA pg_temp TO authenticated, anon;

-- ------------------------------------------------------------------
-- 1. Droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT pg_catalog.bool_and(c.relrowsecurity) AND pg_catalog.count(*) = 3 FROM pg_catalog.pg_class c
    WHERE c.oid IN ('public.point_seance_passages'::regclass, 'public.passage_familles'::regclass, 'public.passage_reperes'::regclass)),
  '1.1 RLS sur les trois tables');
SELECT pg_temp.vrai(NOT EXISTS (
  SELECT 1 FROM pg_catalog.unnest(ARRAY['anon', 'service_role']) r(r),
    pg_catalog.unnest(ARRAY['public.cahier_lire(uuid)', 'public.lecon_du_jour(uuid)',
      'public.cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)']) f(f)
   WHERE pg_catalog.has_function_privilege(r.r, f.f, 'EXECUTE')), '1.2 rien pour anon ni service_role');
SELECT pg_temp.vrai(
  NOT pg_catalog.has_function_privilege('authenticated', 'private.passage_propose(uuid,uuid)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('authenticated', 'private.passage_dernier(uuid,timestamptz,text)', 'EXECUTE'),
  '1.3 fonctions privées fermées');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.essai('SELECT 1 FROM public.point_seance_passages') = 'refus', '1.4 lecture directe fermée');
SELECT pg_temp.vrai(pg_temp.essai('UPDATE public.point_seance_passages SET actif = false') = 'refus', '1.5 écriture directe fermée');
RESET ROLE;
SELECT pg_temp.moi('b3', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}') = 'refus', '1.6 un autre enseignant n''envoie pas');
SELECT pg_temp.vrai(pg_temp.essai(format('SELECT public.cahier_lire(%L)', pg_temp.u('s1'))) = 'refus', '1.7 un autre enseignant ne lit pas');
SELECT pg_temp.vrai(pg_temp.lecon('e1') ? 'refus', '1.8 un autre enseignant ne lit pas la leçon');
RESET ROLE;
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}') = 'refus', '1.9 le tuteur n''envoie pas');
SELECT pg_temp.vrai(pg_temp.lecon('e1') IS NULL, '1.10 aucune leçon avant le premier cahier');
RESET ROLE;
SELECT pg_temp.moi('a1', 'admin'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}') = 'refus', '1.11 la direction n''envoie pas');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'peut_envoyer') = 'false', '1.12 la direction lit');
RESET ROLE;

-- ------------------------------------------------------------------
-- 2 et 3. Envoyer
-- ------------------------------------------------------------------
INSERT INTO public.classe_position_reprise(groupe_id, support, page, session_id, presentee_par, presentee_le)
VALUES (pg_temp.u('c1'), 'mushaf', 3, pg_temp.u('s1'), pg_temp.u('b1'), pg_temp.lundi());
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((pg_temp.eleve('s1', 'e1') -> 'passages') = '[]'::jsonb
  AND pg_temp.eleve('s1', 'e1') ->> 'dernier' IS NULL
  AND (pg_temp.eleve('s1', 'e1') #>> '{propose,support}') = 'c0a4a000-0000-4000-8000-0000000c0a4a'
  AND NOT (pg_temp.eleve('s1', 'e1') -> 'propose') ? 'debut' AND NOT (pg_temp.eleve('s1', 'e1') -> 'propose') ? 'fin',
  '3.1 première séance : le support montré, ni début ni fin inventés');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{"e3": "a_renforcer"}', pg_catalog.jsonb_build_object(
    'e1', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:16')),
    'e2', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:16')),
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:10'), pg_temp.pa('doc', ':3', ':4'))),
    'envoi-1', false, '{"e3": ["prononciation", "lecture"]}', 'Note pour nous') = 'ok', '3.2 un cahier avec passages part');
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s1', 'e1') #> '{passages,0}') = '2:6-2:16'
  AND pg_catalog.jsonb_array_length(pg_temp.eleve('s1', 'e3') -> 'passages') = 2
  AND pg_temp.dit(pg_temp.eleve('s1', 'e3') #> '{passages,1}') = ':3-:4'
  AND (pg_temp.eleve('s1', 'e3') -> 'remarques') = '["lecture", "prononciation"]'::jsonb
  AND pg_temp.eleve('s1', 'e1') ->> 'propose' IS NULL
  AND (public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '3', '3.3 l''enseignant relit ce qu''il a envoyé');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{"e3": "a_suivi"}', '{}', 'envoi-1') = 'ok', '3.4 le même envoi rejoué : accepté');
SELECT pg_temp.vrai((pg_temp.eleve('s1', 'e3') ->> 'reponse') = 'a_renforcer', '3.5 et sans aucun effet');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', '{}', 'autre-appareil') = 'point_seance_deja_envoye', '3.6 un autre appareil ne recouvre rien');
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', '{}', 'envoi-1') = 'cahier_envoi_inconnu', '3.7 un identifiant déjà pris par une autre séance est refusé');
RESET ROLE;
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.point_seance_journal WHERE session_id = pg_temp.u('s1')) = 1
  AND (SELECT modifie_le FROM public.point_seance WHERE session_id = pg_temp.u('s1')) IS NULL, '3.8 un seul envoi au journal');
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.ligne(pg_temp.histo('e1'), 's1') #> '{passages,0}') = '2:6-2:16'
  AND NOT pg_temp.ligne(pg_temp.histo('e1'), 's1') ? 'note'
  AND (pg_temp.ligne(pg_temp.histo('e3'), 's1') -> 'remarques') = '["lecture", "prononciation"]'::jsonb
  AND (pg_temp.lecon('e3') ->> 'reponse') = 'a_renforcer' AND NOT pg_temp.lecon('e3') ? 'note'
  AND pg_temp.dit(pg_temp.lecon('e1') #> '{passages,0}') = '2:6-2:16' AND (pg_temp.lecon('e1') ->> 'a_rattraper') = 'false',
  '3.9 la famille lit la leçon et la remarque, jamais la note libre');
RESET ROLE;
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT pg_temp.dit(c #> '{point,passages,0}') = '2:6-2:16' AND NOT (c -> 'point') ? 'note'
    FROM pg_catalog.jsonb_array_elements(public.historique_du_mois(pg_temp.u('e1'), pg_temp.lundi() - interval '1 day',
           pg_temp.lundi() + interval '20 days') -> 'cours') c
   WHERE c #>> '{seance,session_id}' = pg_temp.u('s1')::text),
  '3.12 le calendrier du mois montre la même leçon que l''historique, sans la note');
RESET ROLE;
SELECT pg_temp.moi('t2', 'guardian', 'f2'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.lecon('e1') ? 'refus' AND pg_temp.histo('e1') ? 'refus', '3.10 un autre foyer ne lit rien');
RESET ROLE;
SELECT pg_temp.moi('a1', 'admin'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.ligne(pg_temp.histo('e1'), 's1') #> '{passages,0}') = '2:6-2:16'
  AND (pg_temp.ligne(pg_temp.histo('e1'), 's1') ->> 'note') = 'Note pour nous', '3.11 la direction lit tout');
RESET ROLE;

-- ------------------------------------------------------------------
-- 3 bis. La page du Coran que la classe voit (les 6 236 versets : test/tool/pages_medine_test.dart)
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.verset v
    WHERE private.coran_page(v.sourate_numero, v.numero) IS DISTINCT FROM v.page_numero) = 56
  AND (SELECT pg_catalog.count(DISTINCT private.coran_page(v.sourate_numero, v.numero)) FROM public.verset v) = 604
  AND private.coran_page(94, 8) = 597 AND private.coran_page(1, 1) = 1 AND private.coran_page(114, 6) = 604,
  '3.13 94:8 est page 597, comme à l''écran');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM pg_catalog.generate_series(1, 604) p, LATERAL private.coran_premier_verset(p) d,
      LATERAL private.coran_dernier_verset(p) f
    WHERE private.coran_page((d ->> 'ou')::integer, (d ->> 'rang')::integer) <> p
       OR private.coran_page((f ->> 'ou')::integer, (f ->> 'rang')::integer) <> p
       OR (p > 1 AND private.passage_apres('c0a4a000-0000-4000-8000-0000000c0a4a', NULL,
             private.coran_dernier_verset(p - 1) ->> 'ou', (private.coran_dernier_verset(p - 1) ->> 'rang')::integer) <> d))
  AND private.coran_dernier_verset(604) = '{"ou": "114", "rang": 6}'::jsonb
  AND private.coran_premier_verset(0) IS NULL AND private.coran_premier_verset(605) IS NULL
  AND private.coran_dernier_verset(605) IS NULL, '3.14 chaque page commence où la précédente finit');

-- ------------------------------------------------------------------
-- 4. Mutations rouges (s2 : e1 tiré, e2 présent, e3 présent en partie)
-- ------------------------------------------------------------------
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', pg_catalog.jsonb_build_object('e1', pg_catalog.jsonb_build_array(x.p)))
                    = 'cahier_passage_invalide', '4.1 ROUGE : ' || x.quoi)
  FROM (VALUES
    ('verset qui n''existe pas', pg_temp.pa('coran', '2:17', '2:287')),
    ('sourate 115', pg_temp.pa('coran', '115:1', '115:2')),
    ('fin avant le début', pg_temp.pa('coran', '2:20', '2:17')),
    ('sourate d''avant', pg_temp.pa('coran', '3:1', '2:200')),
    ('un début sans fin', pg_temp.pa('coran', '2:17', '2:20') - 'fin'),
    ('une fin sans début', pg_temp.pa('coran', '2:17', '2:20') - 'debut'),
    ('une édition pour le Coran', pg_temp.pa('coran', '2:17', '2:20', 1)),
    ('un livre sans édition', pg_temp.pa('lire', 'L1:1', 'L1:4')),
    ('une ligne de trop', pg_temp.pa('lire', 'L1:1', 'L1:9', 1)),
    ('une leçon inconnue', pg_temp.pa('lire', 'L1:1', 'L9:1', 1)),
    ('page zéro', pg_temp.pa('doc', ':0', ':2')),
    ('un lien n''a pas de repère', pg_temp.pa('lien', ':1', ':2')),
    ('support inconnu', pg_temp.pa('rien', ':1', ':2')),
    ('« révision » qui n''est ni oui ni non', pg_temp.pa('coran', '2:17', '2:20') || '{"revision": "114"}'),
    ('pas un objet', '"2:6"'::jsonb)) AS x(quoi, p);
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', pg_catalog.jsonb_build_object('e9',
  pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:11', '2:16')))) = 'point_seance_eleve_absent', '4.2 ROUGE : pas de passage pour l''élève d''une autre classe');
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', '{}', NULL, false, '{"e1": ["tajwid"]}') = 'cahier_remarque_inconnue', '4.3 ROUGE : remarque inconnue');
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{}') = 'point_seance_eleve_tire_sans_reponse', '4.4 ROUGE : l''élève tiré garde sa réponse obligatoire');
SELECT pg_temp.vrai(pg_temp.cahier('s6', '{}') = 'point_seance_seance_non_tenue', '4.5 ROUGE : jamais pendant le cours');
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.point_seance WHERE session_id IN (pg_temp.u('s2'), pg_temp.u('s6'))),
  '4.6 un refus n''écrit rien à moitié');

-- ------------------------------------------------------------------
-- 5. La proposition à s2 : e1 et e2 repartent après 2:16, la page montrée est la 4
-- ------------------------------------------------------------------
UPDATE public.classe_position_reprise SET page = 4, session_id = pg_temp.u('s2') WHERE groupe_id = pg_temp.u('c1');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s2', 'e1') -> 'dernier') = '2:6-2:16'
  AND pg_temp.dit(pg_temp.eleve('s2', 'e1') -> 'propose') = '2:17-2:24',
  '5.1 début après son dernier arrêt, fin au dernier verset de la page montrée');
-- 12. L'élève présent en partie : au premier envoi, puis à la correction.
SELECT pg_temp.vrai((SELECT pg_catalog.jsonb_array_length(c -> 'a_ajouter') = 1 AND (c #>> '{a_ajouter,0,student_id}') = pg_temp.u('e3')::text
    AND pg_temp.dit(c #> '{a_ajouter,0,dernier}') = '2:6-2:10' AND (c #>> '{a_ajouter,0,propose,debut,rang}') = '11'
    AND pg_catalog.jsonb_array_length(c -> 'hors_point') = 1
  FROM public.cahier_lire(pg_temp.u('s2')) c), '12.1 arrivé tard ou parti tôt : proposé, avec son dernier arrêt');
SAVEPOINT premier_envoi;
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis", "e3": "acquis"}') = 'point_seance_reponse_inconnue', '12.2 ROUGE : il n''est jamais l''élève tiré');
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis", "e3": "a_renforcer"}', pg_catalog.jsonb_build_object(
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:11', '2:16'))), 'partiel-1', false, '{"e3": ["lecture"]}') = 'ok', '12.3 sa carte part avec les autres');
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s2', 'e3') #> '{passages,0}') = '2:11-2:16'
  AND pg_temp.eleve('s2', 'e3') ->> 'reponse' = 'a_renforcer' AND (pg_temp.eleve('s2', 'e3') ->> 'tire') = 'false'
  AND pg_catalog.jsonb_array_length(public.cahier_lire(pg_temp.u('s2')) -> 'a_ajouter') = 0
  AND pg_catalog.jsonb_array_length(public.cahier_lire(pg_temp.u('s2')) -> 'hors_point') = 0, '12.4 l''enseignant la relit');
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', '{}', 'partiel-1') = 'ok', '12.5 le même envoi rejoué');
RESET ROLE;
SELECT pg_temp.vrai((SELECT statut FROM private.presence_temps_reel(pg_temp.u('s2'), pg_temp.u('e3'))) = 'partielle'
  AND (SELECT pg_catalog.count(*) FROM public.point_seance_journal WHERE session_id = pg_temp.u('s2')) = 1
  AND (SELECT reponses ->> pg_temp.u('e3')::text FROM public.point_seance_journal WHERE session_id = pg_temp.u('s2')) = 'a_renforcer',
  '12.6 sa présence ne change pas ; le journal le dit');
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.ligne(pg_temp.histo('e3'), 's2') #> '{passages,0}') = '2:11-2:16'
  AND pg_temp.ligne(pg_temp.histo('e3'), 's2') ->> 'presence' = 'partielle'
  AND NOT pg_temp.ligne(pg_temp.histo('e3'), 's2') ? 'a_rattraper', '12.7 sa famille lit sa leçon, « présent en partie » reste écrit');
RESET ROLE;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.prosrc LIKE '%point_seance_eleves%'
  AND p.proname ~ '(^pai_|paie|revenu|versement|remuneration|montant|presence)')
  AND (SELECT pg_catalog.count(*) FROM pg_catalog.pg_proc p WHERE p.proname ~ '^pai_') > 10, '12.8 ni la paie ni la présence ne lisent les cartes');
ROLLBACK TO SAVEPOINT premier_envoi;
RESET ROLE;
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s3', pg_catalog.format('{"%s": "acquis"}',
    (SELECT k FROM pg_catalog.unnest(ARRAY['e1','e3']) k WHERE pg_temp.u(k)::text = public.cahier_lire(pg_temp.u('s3')) ->> 'eleve_tire')),
    pg_catalog.jsonb_build_object('e2', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '3:1', '3:9')))) = 'point_seance_eleve_absent', '12.13 ROUGE : au premier envoi aussi, un absent est refusé');
-- Une carte vide n'est rien.
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', pg_catalog.jsonb_build_object(
    'e1', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:17', '2:24')), 'e3', '[]'::jsonb), 'vide', false, '{"e3": []}') = 'ok', '12.14 envoyé');
SELECT pg_temp.vrai(public.cahier_lire(pg_temp.u('s2')) #>> '{a_ajouter,0,student_id}' = pg_temp.u('e3')::text, '12.14 une carte vide ne l''ajoute pas');
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis", "e3": "a_renforcer"}', '{}', NULL, true) = 'ok', '12.15 envoyé');
SELECT pg_temp.vrai(pg_temp.eleve('s2', 'e3') ->> 'reponse' = 'a_renforcer', '12.15 une réponse seule l''ajoute');
RESET ROLE;
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.ligne(pg_temp.histo('e3'), 's2') -> 'a_rattraper') = '2:17-2:24'
  AND pg_temp.ligne(pg_temp.histo('e3'), 's2') ->> 'reponse' = 'a_renforcer'
  AND pg_temp.lecon('e3') ->> 'session_id' = pg_temp.u('s2')::text AND pg_temp.lecon('e3') ->> 'a_rattraper' = 'true'
  AND pg_temp.dit(pg_temp.lecon('e3') #> '{passages,0}') = '2:17-2:24', '12.16 sans passage, sa famille lit toujours la leçon de la classe');
RESET ROLE;
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
-- Un seul présent avec une leçon, et lui plus loin : la classe s'est arrêtée avec le présent.
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', pg_catalog.jsonb_build_object(
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:11', '2:61'))), NULL, true) = 'ok', '12.17 envoyé');
SELECT pg_temp.vrai(public.cahier_lire(pg_temp.u('s2')) ->> 'page_arret' = '4'
  AND pg_temp.dit(public.cahier_lire(pg_temp.u('s2')) -> 'passage_classe') = '2:17-2:24', '12.17 dix minutes de cours ne déplacent ni la page, ni la leçon des absents');
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', '{"e1": []}', NULL, true) = 'ok', '12.18 envoyé');
SELECT pg_temp.vrai(public.cahier_lire(pg_temp.u('s2')) ->> 'page_arret' = '9'
  AND pg_temp.dit(public.cahier_lire(pg_temp.u('s2')) -> 'passage_classe') = '2:11-2:61', '12.18 aucun présent n''a de leçon : la sienne compte');
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', '{"e3": []}', NULL, true) = 'ok', '12.19 envoyé');
SELECT pg_temp.vrai((pg_temp.eleve('s2', 'e3') -> 'passages') = '[]'::jsonb, '12.19 son passage vidé');
RESET ROLE;
ROLLBACK TO SAVEPOINT premier_envoi;
RESET ROLE;
-- Les deux au premier envoi.
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', pg_catalog.jsonb_build_object(
    'e1', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:16')),
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:11', '2:61')))) = 'ok', '12.20 envoyé');
SELECT pg_temp.vrai(public.cahier_lire(pg_temp.u('s2')) ->> 'page_arret' = '3', '12.20 au premier envoi aussi : page 3, pas 9');
RESET ROLE;
ROLLBACK TO SAVEPOINT premier_envoi;
RESET ROLE;
-- Corrigé en « présent » après l'envoi.
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}') = 'ok', '12.21 envoyé sans lui');
RESET ROLE;
INSERT INTO public.session_presence_override(session_id, profile_id, etat, motif, decide_par)
VALUES (pg_temp.u('s2'), pg_temp.u('e3'), 'corrigee_manuel', 'Corrigé pour l''essai', pg_temp.u('a1'));
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.cahier_lire(pg_temp.u('s2')) #>> '{a_ajouter,0,student_id}' = pg_temp.u('e3')::text
  AND pg_temp.cahier('s2', '{"e1": "acquis"}', pg_catalog.jsonb_build_object(
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:11', '2:61'))), NULL, true) = 'ok', '12.22 envoyé');
SELECT pg_temp.vrai(public.cahier_lire(pg_temp.u('s2')) ->> 'page_arret' = '9', '12.22 présent depuis : sa carte s''ajoute, et il a une voix');
RESET ROLE;
ROLLBACK TO SAVEPOINT premier_envoi;
RESET ROLE;
-- Personne de « présent », un seul en partie : sa carte est proposée et part seule (26/12, une seule page de fin de séance).
INSERT INTO public.session_presence_override(session_id, profile_id, etat, motif, decide_par)
SELECT pg_temp.u('s2'), pg_temp.u(k), 'excusee', 'Excusé pour l''essai', pg_temp.u('a1') FROM pg_catalog.unnest(ARRAY['e1', 'e2']) k;
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.cahier_lire(pg_temp.u('s2')) #>> '{a_ajouter,0,student_id}' = pg_temp.u('e3')::text
  AND pg_temp.cahier('s2', '{}', pg_catalog.jsonb_build_object(
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:11', '2:16')))) = 'ok', '12.23 aucun présent : la carte du présent en partie part seule');
RESET ROLE;
ROLLBACK TO SAVEPOINT premier_envoi;
RESET ROLE;
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', pg_catalog.jsonb_build_object(
    'e1', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:17', '2:286')))) = 'ok', '5.2 un passage de plusieurs pages ; e2 sans passage : le cahier part');
RESET ROLE;
UPDATE public.classe_position_reprise SET page = 5, session_id = pg_temp.u('s3') WHERE groupe_id = pg_temp.u('c1');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s3', 'e1') -> 'propose') = '3:1-:?', '5.3 après 2:286 : 3:1 ; la page montrée est avant, aucune fin inventée');
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s3', 'e3') -> 'dernier') = '2:6-2:10'
  AND (pg_temp.dit(pg_temp.eleve('s3', 'e3') -> 'propose') LIKE '2:11-2:%'), '5.4 chacun son arrêt : e3 repart après 2:10');
SELECT pg_temp.vrai(pg_temp.cahier('s3', '{"e3": "acquis"}', pg_catalog.jsonb_build_object(
    'e1', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '3:1', '3:9')),
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '3:1', '3:9')))) = 'ok', '5.5 s3 envoyée');
RESET ROLE;

-- ------------------------------------------------------------------
-- 6. Absent, présent en partie, remplaçant, enfant de 6 à 9 ans
-- ------------------------------------------------------------------
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.ligne(pg_temp.histo('e2'), 's3') -> 'a_rattraper') = '3:1-3:9'
  AND NOT pg_temp.ligne(pg_temp.histo('e2'), 's3') ? 'passages'
  AND (pg_temp.lecon('e2') ->> 'a_rattraper') = 'true' AND NOT pg_temp.lecon('e2') ? 'reponse'
  AND pg_temp.dit(pg_temp.lecon('e2') #> '{passages,0}') = '3:1-3:9', '6.1 l''absent reçoit la leçon de la classe, jamais comme s''il l''avait suivie');
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.ligne(pg_temp.histo('e3'), 's2') -> 'a_rattraper') = '2:17-2:286', '6.2 le présent en partie aussi');
RESET ROLE;
SELECT pg_temp.moi('e2', 'student', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.lecon('e2') #> '{passages,0}') = '3:1-3:9' AND pg_temp.histo('e2') ? 'refus',
  '6.3 l''enfant de 6 à 9 ans lit sa leçon, pas son historique');
SELECT pg_temp.vrai(pg_temp.lecon('e1') ? 'refus', '6.4 ni la leçon d''un autre');
RESET ROLE;
SELECT pg_temp.moi('b2', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((SELECT pg_temp.dit(x -> 'arret') FROM pg_catalog.jsonb_array_elements(
    public.seance_eleves_a_savoir(pg_temp.u('s4')) -> 'eleves') x WHERE x ->> 'eleve_id' = pg_temp.u('e1')::text) = '3:1-3:9',
  '6.5 le remplaçant sait où chacun s''est arrêté');
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s4', 'e2') -> 'dernier') = '2:6-2:16'
  AND (pg_temp.eleve('s4', 'e2') #>> '{propose,debut,rang}') = '17', '6.6 l''absent d''hier repart de son arrêt à lui');
SELECT pg_temp.vrai(pg_temp.cahier('s4', pg_catalog.format('{"%s": "acquis"}',
    (SELECT k FROM pg_catalog.unnest(ARRAY['e1','e2','e3']) k
      WHERE pg_temp.u(k)::text = public.cahier_lire(pg_temp.u('s4')) ->> 'eleve_tire')),
    pg_catalog.jsonb_build_object(
      'e1', pg_catalog.jsonb_build_array(pg_temp.pa('amma', '78:1', '78:16')),
      'e2', pg_catalog.jsonb_build_array(pg_temp.pa('lire', 'L1:3', 'L2:6', 1)),
      'e3', pg_catalog.jsonb_build_array(pg_temp.pa('son', ':0', ':95')))) = 'ok', '6.7 le remplaçant envoie le cahier de sa séance');
RESET ROLE;

-- ------------------------------------------------------------------
-- 7. Chaque support, à la séance d'après (rien de montré en classe : le dernier support de chacun)
-- ------------------------------------------------------------------
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s5', 'e1') -> 'propose') = '78:17-:?', '7.1 Juz ''Amma : le verset d''après');
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s5', 'e3') -> 'propose') = ':95-:?', '7.2 un audio reprend à la seconde de l''arrêt');
SELECT pg_temp.vrai(NOT (pg_temp.eleve('s5', 'e2') -> 'propose') ? 'debut', '7.3 le livre a changé d''édition : rien n''est inventé');
RESET ROLE;
UPDATE public.passage_reperes SET edition = 3 WHERE famille = 'lire' AND edition = 2;
UPDATE public.passage_reperes SET edition = edition + 10 WHERE famille = 'lire' AND edition = 3;
SELECT pg_temp.vrai(private.passage_apres('c1a55e00-0000-4000-8000-000000000002', 13, 'L1', 8) = '{"ou": "L2", "rang": 1}'::jsonb
  AND private.passage_apres('c1a55e00-0000-4000-8000-000000000002', 13, 'L2', 3) = '{"ou": "L2", "rang": 4}'::jsonb
  AND private.passage_apres('c1a55e00-0000-4000-8000-000000000002', 13, 'R1', 4) IS NULL,
  '7.4 livre : la ligne d''après, la leçon d''après, rien après la dernière');
SELECT pg_temp.vrai(private.passage_apres('c0a4a000-0000-4000-8000-0000000c0a4a', NULL, '114', 6) IS NULL
  AND private.passage_apres(pg_temp.u('doc'), NULL, NULL, 4) = '{"rang": 5}'::jsonb, '7.5 rien après la dernière sourate ; document : la page d''après');
-- Le Coran et « Juz 'Amma en grands mots » : un seul dernier arrêt.
UPDATE public.classe_position_reprise SET page = 582, session_id = pg_temp.u('s5') WHERE groupe_id = pg_temp.u('c1');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((pg_temp.eleve('s5', 'e1') #>> '{propose,support}') = 'c0a4a000-0000-4000-8000-0000000c0a4a'
  AND (pg_temp.eleve('s5', 'e1') #>> '{propose,debut,rang}') = '17', '7.6 arrêté dans l''un, il repart dans l''autre');

-- ------------------------------------------------------------------
-- 8. Corriger
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{"e3": "a_renforcer"}', pg_catalog.jsonb_build_object(
    'e1', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:24')),
    'e2', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:24')),
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:12'))), 'correction-1', true, '{"e3": []}') = 'ok', '8.1 corriger pendant le délai');
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.eleve('s1', 'e1') #> '{passages,0}') = '2:6-2:24'
  AND pg_catalog.jsonb_array_length(pg_temp.eleve('s1', 'e3') -> 'passages') = 1
  AND (pg_temp.eleve('s1', 'e3') -> 'remarques') = '[]'::jsonb
  AND (public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '4', '8.2 le passage retiré ne se lit plus, la page d''arrêt suit');
SELECT pg_temp.vrai(pg_temp.envoi('s1', pg_temp.rep('{"e3": "a_suivi"}')) = 'ok'
  AND pg_temp.dit(pg_temp.eleve('s1', 'e1') #> '{passages,0}') = '2:6-2:24', '8.3 l''application déjà ouverte corrige sans perdre les passages');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', '{"e2": []}', NULL, true) = 'ok'
  AND (pg_temp.eleve('s1', 'e2') -> 'passages') = '[]'::jsonb
  AND pg_temp.dit(pg_temp.eleve('s1', 'e1') #> '{passages,0}') = '2:6-2:24', '8.4 vider un élève ne touche pas les autres');
RESET ROLE;
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.point_seance_passages
  WHERE session_id = pg_temp.u('s1') AND NOT actif) = 2, '8.5 rien n''est effacé en base');
-- Une voix par élève : son passage principal, tel qu'il est gardé après la correction.
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', pg_catalog.jsonb_build_object(
    'e1', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:16'), pg_temp.rev('114:1', '114:6')),
    'e2', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:16'), pg_temp.rev('114:1', '114:6')),
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:16'), pg_temp.rev('114:1', '114:6'))), NULL, true) = 'ok', '8.8 envoyé');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '3', '8.8 la révision ne déplace pas la classe : page 3, jamais 604');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', pg_catalog.jsonb_build_object(
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:61'))), NULL, true) = 'ok', '8.9 envoyé');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '3', '8.9 corriger un seul élève ne déplace pas la classe');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', pg_catalog.jsonb_build_object(
    'e2', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:61'))), NULL, true) = 'ok', '8.10 envoyé');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '9', '8.10 quand la plupart ont changé, elle suit');
-- L'enfant de 6 à 9 ans et son tuteur, sur la même leçon « À renforcer ».
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{"e2": "a_renforcer"}', '{}', NULL, true, '{"e2": ["lecture"]}') = 'ok', '8.14 e2 « À renforcer » à s1');
RESET ROLE;
UPDATE public.session_participants SET deleted_at = pg_catalog.now()
 WHERE profile_id = pg_temp.u('e2') AND session_id <> pg_temp.u('s1');
SELECT pg_temp.moi('e2', 'student', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.dit(pg_temp.lecon('e2') #> '{passages,0}') = '2:6-2:61'
  AND NOT pg_temp.lecon('e2') ? 'reponse' AND NOT pg_temp.lecon('e2') ? 'remarques',
  '8.15 l''enfant lit sa leçon, jamais « À renforcer » ni la remarque');
RESET ROLE;
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.lecon('e2') ->> 'reponse' = 'a_renforcer' AND pg_temp.lecon('e2') -> 'remarques' = '["lecture"]'::jsonb,
  '8.16 son tuteur les lit');
RESET ROLE;
UPDATE public.session_participants SET deleted_at = NULL WHERE profile_id = pg_temp.u('e2');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
-- La page de la classe : la leçon en deux morceaux, le Coran après un document, plus aucun passage.
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', (SELECT pg_catalog.jsonb_object_agg(k, pg_catalog.jsonb_build_array(
    pg_temp.pa('coran', '2:6', '2:16'), pg_temp.pa('coran', '2:17', '2:60'), pg_temp.rev('114:1', '114:6')))
  FROM pg_catalog.unnest(ARRAY['e1','e2','e3']) k), NULL, true) = 'ok', '8.17 une leçon en deux morceaux');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '9', '8.18 la page est celle du dernier morceau');
SELECT pg_temp.vrai(pg_temp.dit(public.cahier_lire(pg_temp.u('s1')) -> 'passage_classe') = '2:6-2:60', '8.18b l''absent reçoit la leçon entière');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', (SELECT pg_catalog.jsonb_object_agg(k, pg_catalog.jsonb_build_array(
    pg_temp.pa('doc', ':3', ':4'), pg_temp.pa('coran', '2:6', '2:16')))
  FROM pg_catalog.unnest(ARRAY['e1','e2','e3']) k), NULL, true) = 'ok', '8.19 un document, puis le Coran');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '3', '8.20 la page du Coran se lit quand même');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', (SELECT pg_catalog.jsonb_object_agg(k, pg_catalog.jsonb_build_array(
    pg_temp.pa('doc', ':3', ':4'), pg_temp.rev('114:1', '114:6')))
  FROM pg_catalog.unnest(ARRAY['e1','e2','e3']) k), NULL, true) = 'ok', '8.20a la leçon dans un document, puis une révision');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') IS NULL
  AND pg_temp.dit(public.cahier_lire(pg_temp.u('s1')) -> 'passage_classe') = ':3-:4'
  AND (pg_temp.eleve('s1', 'e1') #>> '{passages,1,revision}') = 'true'
  AND NOT (pg_temp.eleve('s1', 'e1') #> '{passages,0}') ? 'revision', '8.20b jamais 604 : la révision ne donne pas la page, et se lit comme telle');
RESET ROLE;
SELECT pg_temp.vrai((SELECT page FROM public.classe_position_reprise WHERE groupe_id = pg_temp.u('c1')) <> 604
  AND (private.passage_dernier(pg_temp.u('e1'), pg_temp.lundi() + interval '1 hour')).support = pg_temp.u('doc'),
  '8.20c ni la reprise en salle, ni le dernier arrêt de l''élève');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', (SELECT pg_catalog.jsonb_object_agg(k, pg_catalog.jsonb_build_array(
    pg_temp.rev('114:1', '114:6'), pg_temp.pa('doc', ':3', ':4'), pg_temp.pa('coran', '2:6', '2:16')))
  FROM pg_catalog.unnest(ARRAY['e1','e2','e3']) k), NULL, true) = 'ok', '8.20d la révision en premier, un document, la leçon');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '3', '8.20e l''ordre ne trompe pas');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', (SELECT pg_catalog.jsonb_object_agg(k, pg_catalog.jsonb_build_array(
    pg_temp.pa('coran', '94:1', '94:8'))) FROM pg_catalog.unnest(ARRAY['e1','e2','e3']) k), NULL, true) = 'ok', '8.20f envoyé');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '597', '8.20f 94:8 : la classe reprend page 597, où il se lit');
RESET ROLE;
UPDATE public.classe_position_reprise SET page = 597, session_id = pg_temp.u('s2') WHERE groupe_id = pg_temp.u('c1');
SELECT pg_temp.vrai(pg_temp.dit(private.passage_propose(pg_temp.u('s2'), pg_temp.u('e1'))) = '95:1-96:12',
  '8.20g la fin proposée est le dernier verset de la page montrée');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
RESET ROLE;
UPDATE public.classe_position_reprise SET page = 3, session_id = pg_temp.u('s1') WHERE groupe_id = pg_temp.u('c1');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', '{"e1": [], "e2": [], "e3": []}', NULL, true) = 'ok', '8.21 tout est retiré');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') IS NULL, '8.22 l''ancienne page ne reste pas');
RESET ROLE;
SELECT pg_temp.vrai((SELECT page FROM public.classe_position_reprise WHERE groupe_id = pg_temp.u('c1')) = 1,
  '8.22b la reprise en salle non plus : aucun arrêt avant, le début');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', '{}', NULL, true, '{}', NULL, 7) = 'ok', '8.23 la page écrite à la main, sans passage');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{"e3": "a_suivi"}', '{}', NULL, true) = 'ok', '8.24 une correction qui n''en parle pas');
SELECT pg_temp.vrai((public.cahier_lire(pg_temp.u('s1')) ->> 'page_arret') = '7', '8.25 cette page-là reste');
-- Deux passages qui se suivent ne font qu'un arrêt.
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', pg_catalog.jsonb_build_object(
    'e1', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:10'), pg_temp.rev('114:1', '114:6'),
                                       pg_temp.pa('coran', '2:11', '2:20')),
    'e2', pg_catalog.jsonb_build_array(pg_temp.pa('son', ':0', ':0'), pg_temp.pa('son', ':0', ':30')),
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:6', '2:16'), pg_temp.rev('114:1', '114:6'))), NULL, true) = 'ok',
  '8.11 deux passages qui se suivent partent');
RESET ROLE;
SELECT pg_temp.vrai((private.passage_dernier(pg_temp.u('e1'), pg_temp.lundi() + interval '1 hour')).fin_rang = 20
  AND (private.passage_dernier(pg_temp.u('e2'), pg_temp.lundi() + interval '1 hour')).fin_rang = 30
  AND (private.passage_dernier(pg_temp.u('e3'), pg_temp.lundi() + interval '1 hour')).fin_ou = '2',
  '8.12 le dernier arrêt suit les passages qui se suivent, et eux seuls');
UPDATE public.point_seance_passages SET actif = false
 WHERE student_id = pg_temp.u('e2') AND session_id IN (pg_temp.u('s1'), pg_temp.u('s2'));
UPDATE public.point_seance_passages SET actif = false
 WHERE student_id = pg_temp.u('e1') AND session_id = pg_temp.u('s1');
UPDATE public.classe_position_reprise SET page = 4, session_id = pg_temp.u('s2') WHERE groupe_id = pg_temp.u('c1');
SELECT pg_temp.vrai(pg_temp.dit(private.passage_propose(pg_temp.u('s2'), pg_temp.u('e2'))) LIKE '2:17-%',
  '8.13 sans arrêt à lui, il repart après la leçon de la classe, jamais après sa révision');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s2', '{"e1": "acquis"}', pg_catalog.jsonb_build_object(
    'e3', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '2:11', '2:16'))), NULL, true) = 'ok', '12.9 ajouté après coup, pendant le délai');
SELECT pg_temp.vrai(pg_temp.eleve('s2', 'e3') ->> 'reponse' = 'a_suivi', '12.10 « A suivi » par défaut');
SELECT pg_temp.vrai(pg_temp.envoi('s2', pg_temp.rep('{"e1": "acquis"}')) = 'ok'
  AND pg_temp.dit(pg_temp.eleve('s2', 'e3') #> '{passages,0}') = '2:11-2:16', '12.11 l''application déjà ouverte corrige sans perdre sa carte');
SELECT pg_temp.vrai(pg_temp.cahier('s3', '{"e3": "acquis"}', pg_catalog.jsonb_build_object(
    'e2', pg_catalog.jsonb_build_array(pg_temp.pa('coran', '3:1', '3:9'))), NULL, true) = 'point_seance_eleve_absent', '12.12 ROUGE : un absent reste refusé');
RESET ROLE;
UPDATE public.point_seance SET envoye_le = pg_catalog.now() - interval '25 hours' WHERE session_id = pg_temp.u('s1');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', '{}', 'tard', true) = 'point_seance_delai_depasse', '8.6 après le délai : refusé');
SELECT pg_temp.vrai(pg_temp.cahier('s1', '{}', '{}', 'envoi-1') = 'ok', '8.7 un envoi déjà reçu, rejoué après le délai : reconnu');
RESET ROLE;

-- ------------------------------------------------------------------
-- 9 et 10. Un seul élève ; rien ne part
-- ------------------------------------------------------------------
SELECT pg_temp.moi('b3', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_catalog.jsonb_array_length(public.cahier_lire(pg_temp.u('s8')) -> 'eleves') = 1
  AND pg_temp.cahier('s8', '{}', pg_catalog.jsonb_build_object('e9',
        pg_catalog.jsonb_build_array(pg_temp.pa('coran', '114:1', '114:6')))) = 'ok', '9.1 un seul élève');
SELECT pg_temp.vrai(pg_temp.dit(public.cahier_lire(pg_temp.u('s8')) -> 'passage_classe') = '114:1-114:6', '9.2 sa leçon est celle de la classe');
RESET ROLE;
SELECT pg_temp.vrai((SELECT (SELECT pg_catalog.count(*) FROM public.notifications) = a.notifications
  AND (SELECT pg_catalog.count(*) FROM public.push_sortants) = a.push
  AND (SELECT pg_catalog.count(*) FROM public.courriels_sortants) = a.courriels
  AND (SELECT pg_catalog.count(*) FROM public.lesson_reports) = a.cahiers FROM ps_avant a), '10.1 aucun avis, aucun courriel, aucun ancien cahier');

-- ------------------------------------------------------------------
-- 11. L'avis de fin de cours à l'enseignant
-- ------------------------------------------------------------------
SELECT private.avis_seance_terminee_enseignant(pg_temp.u('s1')), private.avis_seance_terminee_enseignant(pg_temp.u('s5'));
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE params ->> 'session_id' = pg_temp.u('s1')::text),
  '11.1 cahier déjà envoyé : aucun avis ne le réclame');
SELECT pg_temp.vrai((SELECT params ->> 'cahier_depose' FROM public.notifications
  WHERE evenement = 'seance_terminee' AND params ->> 'session_id' = pg_temp.u('s5')::text) = 'false', '11.2 rien d''envoyé : l''avis part');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s5', pg_catalog.format('{"%s": "acquis"}',
  (SELECT k FROM pg_catalog.unnest(ARRAY['e1','e2','e3']) k
    WHERE pg_temp.u(k)::text = public.cahier_lire(pg_temp.u('s5')) ->> 'eleve_tire'))) = 'ok', '11.3 le cahier part ensuite');
RESET ROLE;
SELECT pg_temp.vrai((SELECT params ->> 'cahier_depose' FROM public.notifications
  WHERE evenement = 'seance_terminee' AND params ->> 'session_id' = pg_temp.u('s5')::text) = 'true', '11.4 l''avis le dit, il ne réclame plus');

-- ------------------------------------------------------------------
-- 13. Les repères des livres (399845) ; la page de reprise du remplaçant (399860)
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.passage_reperes WHERE edition = 1 AND famille <> 'lire') = 60
  AND private.passage_place('c1a55e00-0000-4000-8000-000000000003', 1, (SELECT r.ou FROM public.passage_reperes r
    WHERE r.famille = 'ablutions' AND r.edition = 1 ORDER BY r.ordre LIMIT 1), 1) IS NOT NULL
  AND private.passage_place('c1a55e00-0000-4000-8000-000000000003', 1, 'inconnu', 1) IS NULL, '13.1 nos livres ont leurs repères');
UPDATE public.classe_position_reprise SET page = 597, session_id = pg_temp.u('s5') WHERE groupe_id = pg_temp.u('c1');
SELECT pg_temp.moi('b2', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai((public.seance_eleves_a_savoir(pg_temp.u('s4')) #>> '{reprise,page}') = '597'
  AND (public.seance_eleves_a_savoir(pg_temp.u('s4')) #>> '{reprise,sourate_ar}') = (SELECT nom_arabe FROM public.sourate WHERE numero = 94),
  '13.2 page 597 : la sourate qu''on y voit en haut');
RESET ROLE;
-- L'édition 2 (26402700) s'ajoute : un passage de l'édition 1 se lit toujours, un repère n'existe que dans la sienne.
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.passage_reperes WHERE edition = 2 AND famille = 'priere') = 55
  AND (SELECT pg_catalog.count(*) FROM public.passage_reperes WHERE edition = 2 AND famille = 'invocations') = 36
  AND NOT EXISTS (SELECT 1 FROM public.passage_reperes WHERE edition = 2 AND famille = 'ablutions')
  AND EXISTS (SELECT 1 FROM public.passage_reperes WHERE edition = 2 AND famille = 'priere' AND ou = 'adhan')
  AND NOT EXISTS (SELECT 1 FROM public.passage_reperes WHERE edition = 1 AND famille = 'priere' AND ou = 'adhan'),
  '13.3 l''édition 2 est là, l''édition 1 n''a pas bougé');

-- ------------------------------------------------------------------
-- 14. « J'ai révisé », « J'ai rattrapé ce cours »
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(NOT pg_catalog.has_table_privilege('authenticated', 'public.lecon_revisions', 'SELECT')
  AND NOT pg_catalog.has_function_privilege('anon', 'public.lecon_revisee(uuid,uuid,boolean)', 'EXECUTE'), '14.1 table fermée, jamais sans compte');
UPDATE public.session_participants SET deleted_at = pg_catalog.now()
 WHERE profile_id IN (pg_temp.u('e1'), pg_temp.u('e2')) AND session_id NOT IN (pg_temp.u('s3'));
SELECT pg_temp.moi('e1', 'student', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(NOT pg_temp.lecon('e1') ? 'revisee_le' AND pg_temp.lecon('e1') ->> 'session_id' = pg_temp.u('s3')::text, '14.2 pas encore révisée');
SELECT pg_temp.vrai(public.lecon_revisee(pg_temp.u('s1'), pg_temp.u('e1')) ->> 'session_id' = pg_temp.u('s3')::text
  AND NOT pg_temp.lecon('e1') ? 'revisee_le', '14.3 une leçon qui n''est plus la dernière : rien ne s''écrit, la nouvelle se lit');
SELECT pg_temp.vrai(public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e1')) ? 'revisee_le', '14.4 il le dit');
SELECT pg_temp.vrai(public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e1')) ? 'revisee_le', '14.5 deux touchers, une ligne');
SELECT pg_temp.vrai(pg_temp.essai(pg_catalog.format('SELECT public.lecon_revisee(%L, %L)', pg_temp.u('s3'), pg_temp.u('e3'))) = 'refus', '14.6 ROUGE : jamais pour un autre élève');
RESET ROLE;
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.lecon_revisions) = 1, '14.5 une seule ligne');
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.lecon('e1') ? 'revisee_le', '14.7 sa famille le lit');
SELECT pg_temp.vrai(pg_temp.essai(pg_catalog.format('SELECT public.lecon_revisee(%L, %L)', pg_temp.u('s3'), pg_temp.u('e1'))) = 'refus', '14.8 ROUGE : elle ne révise pas à sa place');
SELECT pg_temp.vrai(public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e2')) ? 'revisee_le', '14.9 un cours manqué, elle peut le dire rattrapé');
RESET ROLE;
SELECT pg_temp.moi('t2', 'guardian', 'f2'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.essai(pg_catalog.format('SELECT public.lecon_revisee(%L, %L)', pg_temp.u('s3'), pg_temp.u('e2'))) = 'refus', '14.10 ROUGE : une autre famille');
RESET ROLE;
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.essai(pg_catalog.format('SELECT public.lecon_revisee(%L, %L)', pg_temp.u('s3'), pg_temp.u('e2'))) = 'refus'
  AND pg_temp.lecon('e2') ? 'revisee_le', '14.11 l''enseignant le lit, il ne le dit pas');
RESET ROLE;
-- Il revient sur son geste ; la révision d'un autre jour reste vraie.
UPDATE public.lecon_revisions SET jour = jour - 1, le = le - interval '1 day' WHERE student_id = pg_temp.u('e1');
SELECT pg_temp.moi('e1', 'student', 'f1'); SET LOCAL ROLE authenticated;
CREATE TEMP TABLE hier ON COMMIT PRESERVE ROWS AS SELECT pg_temp.lecon('e1') ->> 'revisee_le' AS le;
SELECT pg_temp.vrai(public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e1')) ->> 'revisee_le' > (SELECT le FROM hier), '14.12 il a révisé hier, il le redit aujourd''hui');
SELECT pg_temp.vrai(public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e1'), false) ->> 'revisee_le' = (SELECT le FROM hier), '14.13 annulé : hier reste vrai');
SELECT pg_temp.vrai(NOT public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e1'), false) ? 'revisee_le', '14.14 annulé encore : plus rien');
SELECT pg_temp.vrai(NOT public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e1'), false) ? 'revisee_le', '14.15 rien à annuler : rien ne casse');
SELECT pg_temp.vrai(public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e1')) ? 'revisee_le', '14.16 il le redit');
RESET ROLE;
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.lecon_revisions WHERE student_id = pg_temp.u('e1')) = 2, '14.17 aucune ligne supprimée');
SELECT pg_temp.moi('t1', 'guardian', 'f1'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.essai(pg_catalog.format('SELECT public.lecon_revisee(%L, %L, false)', pg_temp.u('s3'), pg_temp.u('e1'))) = 'refus', '14.18 ROUGE : sa famille n''annule pas sa révision');
SELECT pg_temp.vrai(NOT public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e2'), false) ? 'revisee_le'
  AND public.lecon_revisee(pg_temp.u('s3'), pg_temp.u('e2')) ? 'revisee_le', '14.19 un cours rattrapé dit par erreur s''annule');
RESET ROLE;
-- La leçon change après coup : la date d'avant parlait d'autre chose.
SELECT pg_temp.vrai(private.lecon_revisee_le(pg_temp.u('s3'), pg_temp.u('e2'), true, pg_catalog.jsonb_build_array(private.passage_classe(pg_temp.u('s3')))) IS NOT NULL
  AND private.lecon_revisee_le(pg_temp.u('s3'), pg_temp.u('e2'), false, pg_catalog.jsonb_build_array(private.passage_classe(pg_temp.u('s3')))) IS NULL,
  '14.20 rattrapé, puis sa carte ajoutée : à revoir');
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
CREATE TEMP TABLE avant ON COMMIT PRESERVE ROWS AS SELECT pg_temp.lecon('e1') -> 'passages' AS p;
SELECT pg_temp.vrai(pg_temp.cahier('s3', '{"e3": "acquis"}', pg_catalog.jsonb_build_object('e1',
  pg_catalog.jsonb_build_array(pg_temp.pa('coran', '112:1', '112:4'))), NULL, true) = 'ok'
  AND NOT pg_temp.lecon('e1') ? 'revisee_le', '14.21 la leçon corrigée est à revoir');
SELECT pg_temp.vrai(pg_temp.cahier('s3', '{"e3": "acquis"}', pg_catalog.jsonb_build_object('e1', (SELECT p FROM avant)), NULL, true) = 'ok'
  AND pg_temp.lecon('e1') ? 'revisee_le', '14.22 la correction reprise : ce qu''il a révisé est de nouveau vrai');
RESET ROLE;
UPDATE public.session_participants SET deleted_at = NULL WHERE profile_id IN (pg_temp.u('e1'), pg_temp.u('e2'));

-- ------------------------------------------------------------------
-- 15. L'avis « la leçon est prête » : coupé, puis ouvert
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(private.avis_lecon_prete(pg_temp.u('s3')) = 0
  AND (SELECT value FROM public.app_config WHERE key = 'cahier.avis_famille') = 'false'::jsonb, '15.1 coupé : rien ne part');
UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'cahier.avis_famille';
SELECT pg_temp.moi('b1', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s3', '{"e3": "acquis"}', '{}', NULL, true) = 'ok', '15.2 envoyé');
RESET ROLE;
SELECT pg_temp.vrai((SELECT pg_catalog.jsonb_object_agg(x.qui, n.params ->> 'lecon' || ' ' || n.destination)
    FROM public.notifications n JOIN (VALUES ('e1'), ('e2'), ('e3'), ('t1')) x(qui) ON pg_temp.u(x.qui) = n.destinataire
   WHERE n.evenement = 'seance_terminee' AND n.params ->> 'session_id' = pg_temp.u('s3')::text)
  = '{"e1": "prete /eleve", "e2": "a_rattraper /eleve", "e3": "prete /eleve", "t1": "prete /tuteur"}'::jsonb,
  '15.2 chaque élève, la famille une seule fois, l''absent autrement');
SELECT pg_temp.vrai(private.avis_lecon_prete(pg_temp.u('s3')) = 0
  AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire IN (pg_temp.u('t2'), pg_temp.u('e9'))
                    AND n.params ->> 'session_id' = pg_temp.u('s3')::text), '15.3 jamais deux fois, jamais une autre famille');
ALTER TABLE public.notifications ADD CONSTRAINT panne CHECK (params ->> 'lecon' IS NULL) NOT VALID;
SELECT pg_temp.moi('b3', 'teacher'); SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.cahier('s8', '{}', '{}', NULL, true) = 'ok', '15.4 l''avis en panne ne retient pas le point');
RESET ROLE;

-- ------------------------------------------------------------------
-- 16. L'avis de fin de séance ne réclame pas un point que le serveur refuserait
-- ------------------------------------------------------------------
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, groupe_id)
VALUES (pg_temp.u('s9'), pg_temp.u('b1'), pg_temp.lundi() + interval '4 days', pg_temp.lundi() + interval '4 days 1 hour', 'ended', pg_temp.u('c1'));
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
  (pg_temp.u('s9'), pg_temp.u('e1'), 'student'), (pg_temp.u('s9'), pg_temp.u('b1'), 'teacher');
SELECT private.avis_seance_terminee_enseignant(pg_temp.u('s9'));
SELECT pg_temp.vrai((SELECT pg_catalog.jsonb_object_agg(CASE WHEN n.params ->> 'session_id' = pg_temp.u('s9')::text THEN 's9' ELSE 's5' END,
                                                        coalesce(n.params ->> 'sans_point', 'demandé'))
    FROM public.notifications n
   WHERE n.evenement = 'seance_terminee' AND n.params ->> 'portee' = 'classe'
     AND n.params ->> 'session_id' IN (pg_temp.u('s5')::text, pg_temp.u('s9')::text)) = '{"s5": "demandé", "s9": "true"}'::jsonb,
  '16.1 personne n''était là : l''avis le sait, le point n''est pas demandé');
ROLLBACK;
