-- ABSENCE-ELEVE (20261226402200) : l'absence annoncee d'un eleve, notee par la direction.
-- Une classe par cas, les seances d'essai ont commence il y a deux minutes :
--   K1 un seul eleve, absent annonce avant ; la titulaire entre 29 secondes et ressort   -> « Pas de cours », rien d'autre
--   K2 deux eleves, dont un absent annonce                                              -> le cours a lieu, circuit ordinaire
--   K3 un seul eleve, absence notee pendant la recherche d'un remplacant                 -> personne ne prend, « Pas de cours »
--   K4 un seul eleve, rien de note : « enseignant absent » et report, puis la correction -> tout est defait
--   K5 un seul eleve, absence notee puis annulee                                        -> circuit ordinaire
--   K6 un seul eleve, absent annonce, mais il vient                                     -> present, circuit ordinaire
-- Puis : periode sur plusieurs cours, fuseau de la famille, avis a l'enseignante, paie, refus, droits.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ABSENCE-ELEVE ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'ABSENCE-ELEVE OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('ab500000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.debut(p text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.statut(p text) RETURNS text
LANGUAGE sql AS $$ SELECT status::text FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.qui(p text, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_id text := pg_temp.u(p)::text;
  v_foyer text := (SELECT household_id::text FROM public.profiles WHERE id = pg_temp.u(p));
  v_jwt text := pg_catalog.json_build_object('app_metadata',
    pg_catalog.json_strip_nulls(pg_catalog.json_build_object('role', p_role, 'household_id', v_foyer)))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', v_id, true);
  PERFORM set_config('test.uid', v_id, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;

CREATE FUNCTION pg_temp.jour(p integer) RETURNS date
LANGUAGE sql AS $$ SELECT (pg_catalog.now() AT TIME ZONE 'Europe/Paris')::date + p $$;
CREATE FUNCTION pg_temp.noter(p_eleve text, p_du integer, p_au integer, p_motif text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui('13', 'admin');
  v := public.noter_absence_eleve(pg_temp.u(p_eleve), pg_temp.jour(p_du), pg_temp.jour(p_au), p_motif, gen_random_uuid());
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
-- Les avis du lot recus pour une seance, par geste.
CREATE FUNCTION pg_temp.avis(p_qui text, p_geste text, p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = 'eleve_absent_annonce'
     AND n.params ->> 'geste' = p_geste AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;

INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'absence-eleve-' || x || '@test.invalid'
  FROM unnest(ARRAY['1','2','3','4','5','6','9','13','11','12','21','22','23','31','32','41','42','51','52','61','62']) AS x;
INSERT INTO public.households (id, timezone)
SELECT pg_temp.u('90' || x), 'Europe/Paris' FROM unnest(ARRAY['1','2','3','4','5','6']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x), 'ABSE-' || x, 'teacher'::public.app_role, NULL::uuid, 'Enseignante' || x, 'Essai', 'provisional_active'::public.account_status, 'female'::public.gender
  FROM unnest(ARRAY['1','2','3','4','5','6','9']) AS x
UNION ALL SELECT pg_temp.u('13'), 'ABSE-13', 'admin', NULL, 'Direction', 'Essai', 'active', 'female'
UNION ALL SELECT pg_temp.u(x || '1'), 'ABSE-' || x || '1', 'guardian', pg_temp.u('90' || x), 'Tuteur' || x, 'Essai', 'active', 'female'
  FROM unnest(ARRAY['1','2','3','4','5','6']) AS x
UNION ALL SELECT pg_temp.u(x), 'ABSE-' || x, 'student', pg_temp.u('90' || left(x, 1)), 'Eleve' || x, 'Essai', 'active', 'female'
  FROM unnest(ARRAY['12','22','23','32','42','52','62']) AS x;
UPDATE public.households h SET primary_guardian_id = pg_temp.u(x || '1')
  FROM unnest(ARRAY['1','2','3','4','5','6']) AS x WHERE h.id = pg_temp.u('90' || x);
INSERT INTO public.student_profiles (profile_id)
SELECT id FROM public.profiles WHERE id::text LIKE 'ab500000-%' AND role = 'student';
INSERT INTO public.teacher_profiles (profile_id, kyc_status)
SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE 'ab500000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND id::text LIKE 'ab500000-%' LOOP
    PERFORM set_config('request.jwt.claim.sub', v_t.id::text, true); PERFORM set_config('test.uid', v_t.id::text, true);
    PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM public.signer_contrat(v_nda, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'recording_and_control_notice', v_notice) ON CONFLICT DO NOTHING;
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'teacher_conduct_code', public.code_conduite_version_requise()) ON CONFLICT DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v_t.id;
  END LOOP;
END
$contrats$;
SELECT pg_temp.personne();

INSERT INTO public.groupes
  (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u('10' || x), pg_temp.u(x), 'enfant', 5, 'Classe essai ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'femmes',
       now() - interval '1 day'
  FROM unnest(ARRAY['1','2','3','4','5','6']) AS x;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u('10' || left(x, 1)), pg_temp.u(x), now() - interval '1 day'
  FROM unnest(ARRAY['12','22','23','32','42','52','62']) AS x;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
SELECT pg_temp.u('20' || x), pg_temp.u(x), now() - interval '2 minutes', now() + interval '43 minutes', 'planned',
       'child', pg_temp.u('10' || x), now() - interval '1 day'
  FROM unnest(ARRAY['1','2','3','4','5','6']) AS x;
INSERT INTO public.session_participants (session_id, profile_id, role)
SELECT pg_temp.u('20' || left(x, 1)), pg_temp.u(x), 'student'
  FROM unnest(ARRAY['12','22','23','32','42','52','62']) AS x
 WHERE NOT EXISTS (SELECT 1 FROM public.session_participants sp
                    WHERE sp.session_id = pg_temp.u('20' || left(x, 1)) AND sp.profile_id = pg_temp.u(x));
CREATE TEMP TABLE argent_avant AS
  SELECT (SELECT count(*) FROM public.tresorerie_mouvements) + (SELECT count(*) FROM public.wallet_entries)
       + (SELECT count(*) FROM public.factures_mensuelles) AS n;

-- A. Noter : K1 (une periode de huit jours), K2 (un eleve sur deux), K5 (puis annulee), K6 (il viendra).
SELECT pg_temp.vrai((pg_temp.noter('12', -1, 6, '  Voyage  ') ->> 'ok')::boolean, 'A. K1 : absence notee d''hier a dans six jours');
SELECT pg_temp.vrai((SELECT a.motif = 'Voyage' AND a.fuseau = 'Europe/Paris' AND a.au - a.du = 7
                            AND a.fin_le = ((a.au + 1)::timestamp AT TIME ZONE 'Europe/Paris')
                       FROM public.absences_eleve a WHERE a.eleve_id = pg_temp.u('12')),
  'A. la periode va du debut du premier jour a la fin du dernier, a l''heure de la famille');
SELECT pg_temp.vrai((pg_temp.noter('22', -1, 0) ->> 'ok')::boolean AND (pg_temp.noter('52', -1, 0) ->> 'ok')::boolean
                    AND (pg_temp.noter('62', -1, 0) ->> 'ok')::boolean, 'A. K2, K5, K6 : notees jusqu''a aujourd''hui, sans motif');
SELECT pg_temp.vrai(pg_temp.avis('1', 'absent', '201') = 1 AND pg_temp.avis('2', 'absent', '202') = 1
  AND (SELECT (params ->> 'sans_cours')::boolean FROM public.notifications WHERE destinataire = pg_temp.u('1') AND evenement = 'eleve_absent_annonce')
  AND NOT (SELECT (params ->> 'sans_cours')::boolean FROM public.notifications WHERE destinataire = pg_temp.u('2') AND evenement = 'eleve_absent_annonce')
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'eleve_absent_annonce' AND params::text LIKE '%Voyage%'),
  'A. l''enseignante est prevenue (cours dans les 24 heures) ; « pas de cours » seulement si tous sont absents ; jamais le motif');
-- La periode couvre aussi la seance de la semaine (dans trois jours) : aucun avis, elle est a plus de 24 heures.
SELECT pg_temp.vrai((SELECT count(*) >= 1 AND bool_and(private.seance_sans_eleve(s.id) = 'absence_annoncee')
                       FROM public.sessions s WHERE s.groupe_id = pg_temp.u('101') AND s.started_at BETWEEN now() + interval '1 day' AND now() + interval '5 days')
  AND (SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('1') AND evenement = 'eleve_absent_annonce') = 1
  AND (SELECT bool_and(private.seance_sans_eleve(s.id) IS NULL) FROM public.sessions s
        WHERE s.groupe_id = pg_temp.u('101') AND s.started_at > now() + interval '8 days'),
  'A. la periode est a cheval sur plusieurs cours : chacun est couvert, pas ceux d''apres ; l''avis ne part que pour les 24 heures');

-- B. Annuler, modifier, refus.
SELECT pg_temp.qui('13', 'admin');
SELECT pg_temp.vrai((public.annuler_absence_eleve((SELECT id FROM public.absences_eleve WHERE eleve_id = pg_temp.u('52')), 'ab500000-0000-4000-8000-00000000a001') ->> 'code') = 'fait'
  AND (public.annuler_absence_eleve((SELECT id FROM public.absences_eleve WHERE eleve_id = pg_temp.u('52')), 'ab500000-0000-4000-8000-00000000a002') ->> 'code') = 'deja_fait'
  AND pg_temp.avis('5', 'present', '205') = 1, 'B. K5 : annulee une fois ; l''enseignante apprend que l''eleve est attendu');
SELECT pg_temp.vrai((public.noter_absence_eleve(pg_temp.u('12'), pg_temp.jour(6), pg_temp.jour(9), NULL, gen_random_uuid()) ->> 'code') = 'absence_deja_notee'
  AND (public.noter_absence_eleve(pg_temp.u('12'), pg_temp.jour(9), pg_temp.jour(8), NULL, gen_random_uuid()) ->> 'code') = 'periode_invalide'
  AND (public.noter_absence_eleve(pg_temp.u('12'), pg_temp.jour(10), pg_temp.jour(60), NULL, gen_random_uuid()) ->> 'code') = 'periode_trop_longue'
  AND (public.noter_absence_eleve(pg_temp.u('1'), pg_temp.jour(1), pg_temp.jour(1), NULL, gen_random_uuid()) ->> 'code') = 'introuvable',
  'B. refus : chevauchement, dates a l''envers, plus de trente jours, pas un eleve');
SELECT pg_temp.vrai((public.modifier_absence_eleve((SELECT id FROM public.absences_eleve WHERE eleve_id = pg_temp.u('12')), pg_temp.jour(-1), pg_temp.jour(1), 'Malade', 'ab500000-0000-4000-8000-00000000a003') ->> 'code') = 'fait'
  AND (public.modifier_absence_eleve((SELECT id FROM public.absences_eleve WHERE eleve_id = pg_temp.u('12')), pg_temp.jour(-1), pg_temp.jour(1), 'Malade', 'ab500000-0000-4000-8000-00000000a003') ->> 'rejoue')::boolean
  AND pg_temp.avis('1', 'absent', '201') = 1 AND pg_temp.avis('1', 'present', '201') = 0,
  'B. K1 : raccourcie ; le meme geste envoye deux fois ne compte qu''une ; aucun avis si le cours du jour ne change pas');
SELECT pg_temp.vrai((SELECT d ->> 'ok' = 'true' AND d #>> '{donnees,eleves,0,absent}' = 'true' AND jsonb_array_length(d #> '{donnees,eleves,0,absences}') = 1
                            AND d #>> '{donnees,eleves,0,absences,0,motif}' = 'Malade'
                       FROM public.absences_eleves_direction(p_seance := pg_temp.u('201')) d)
  AND (SELECT jsonb_array_length(d #> '{donnees,eleves}') = 2 FROM public.absences_eleves_direction(p_classe := pg_temp.u('102')) d),
  'B. la direction lit les absences par seance et par classe');
SELECT pg_temp.vrai((SELECT x ->> 'etat' = 'eleves_absents' AND (x ->> 'tous')::boolean
                       FROM jsonb_array_elements(public.remplacements_direction(now() - interval '1 day', now() + interval '1 day') -> 'seances') x
                      WHERE x ->> 'seance_id' = pg_temp.u('201')::text)
  AND (SELECT NOT (x ->> 'tous')::boolean AND (x ->> 'absents')::int = 1
                       FROM jsonb_array_elements(public.remplacements_direction(now() - interval '1 day', now() + interval '1 day') -> 'seances') x
                      WHERE x ->> 'seance_id' = pg_temp.u('202')::text),
  'B. le planning de la direction lit l''absence sur la seance, avant meme la fin du cours');

-- La periode raccourcie (ci-dessus) ne couvre plus la seance de dans trois jours : elle etait restee prevue, elle redevient
-- un cours normal ; rien n'est « reste sans cours ».
SELECT pg_temp.vrai((SELECT count(*) >= 1 AND bool_and(s.status = 'planned' AND private.seance_sans_eleve(s.id) IS NULL)
                       FROM public.sessions s WHERE s.groupe_id = pg_temp.u('101') AND s.started_at BETWEEN now() + interval '1 day' AND now() + interval '5 days')
  AND (public.modifier_absence_eleve((SELECT id FROM public.absences_eleve WHERE eleve_id = pg_temp.u('12')), pg_temp.jour(-1), pg_temp.jour(1), 'Malade', gen_random_uuid()) #> '{donnees,sansCours}') = '[]'::jsonb,
  'B. K1 : raccourcie, le cours a venir redevient normal');

-- C. L'enseignante lit avant le cours, sans le motif.
SELECT pg_temp.qui('1', 'teacher');
SELECT pg_temp.vrai((SELECT (d ->> 'pas_de_cours')::boolean AND d #>> '{eleves,0,fait}' = 'absent_prevenu'
                       FROM public.seance_eleves_a_savoir(pg_temp.u('201')) d)
  AND (SELECT jsonb_array_length(d) = 1 AND d::text NOT LIKE '%Malade%' FROM public.absences_eleves_de_ma_classe(pg_temp.u('101')) d),
  'C. K1 : « pas de cours » et « absent, prevenu » sur son accueil et dans sa classe, sans le motif');
SELECT pg_temp.qui('2', 'teacher');
SELECT pg_temp.vrai((SELECT NOT (d ->> 'pas_de_cours')::boolean
                            AND (SELECT count(*) FILTER (WHERE e ->> 'fait' = 'absent_prevenu') = 1 FROM jsonb_array_elements(d -> 'eleves') e)
                       FROM public.seance_eleves_a_savoir(pg_temp.u('202')) d), 'C. K2 : un eleve absent, le cours a lieu');
DO $refus$
BEGIN
  PERFORM public.absences_eleves_de_ma_classe(pg_temp.u('101'));
  RAISE EXCEPTION 'ABSENCE-ELEVE ROUGE : la classe d''une autre est lue';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'ABSENCE-ELEVE OK C. la classe d''une autre ne se lit pas';
END $refus$;
DO $refus$
BEGIN
  PERFORM public.noter_absence_eleve(pg_temp.u('22'), pg_temp.jour(2), pg_temp.jour(2), NULL, gen_random_uuid());
  RAISE EXCEPTION 'ABSENCE-ELEVE ROUGE : une enseignante note une absence';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'ABSENCE-ELEVE OK C. seule la direction note une absence';
END $refus$;
SELECT pg_temp.personne();

-- D. Pendant le cours. K1 et K4 : la titulaire entre 29 secondes puis ressort. K6 : l'eleve vient quand meme.
UPDATE public.sessions SET status = 'preflight' WHERE id IN (pg_temp.u('201'), pg_temp.u('204'), pg_temp.u('206'));
UPDATE public.sessions SET status = 'in_progress' WHERE id IN (pg_temp.u('201'), pg_temp.u('204'), pg_temp.u('206'));
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u('20' || x), pg_temp.u(x), v.t::public.session_event_type, pg_temp.debut('201') + v.d, 'livekit_webhook'
  FROM unnest(ARRAY['1','4']) x, (VALUES ('joined', interval '30 seconds'), ('left', interval '59 seconds')) v(t, d);
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
VALUES (pg_temp.u('206'), pg_temp.u('62'), 'joined', pg_temp.debut('206') + interval '30 seconds', 'livekit_webhook');
SELECT private.as_sorties_enseignant(pg_temp.debut('201') + interval '2 minutes');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.sorties_enseignant_salle WHERE session_id = pg_temp.u('201'))
  AND EXISTS (SELECT 1 FROM public.sorties_enseignant_salle WHERE session_id = pg_temp.u('204')),
  'D. K1 : la sortie de l''enseignante n''est pas signalee ; K4 (rien de note) : comme avant');
SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '3 minutes');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id = pg_temp.u('201'))
  AND pg_temp.n('1', 'remplacement_avertissement', '201') = 0 AND pg_temp.n('13', 'remplacement_personne_en_salle', '201') = 0,
  'D. K1 a T + 3 : ni avertissement, ni pre-alerte, ni alerte a la direction');
SELECT pg_temp.vrai((SELECT count(DISTINCT session_id) = 5 FROM public.remplacements_preparation
                      WHERE session_id IN (pg_temp.u('202'), pg_temp.u('203'), pg_temp.u('204'), pg_temp.u('205'), pg_temp.u('206'))
                        AND evenement = 'pre_alerte'), 'D. K2, K3, K4, K5 (annulee) et K6 (il est venu) : le circuit ordinaire');
-- K3 : une collegue se dit prete, puis la direction note l'absence, avant l'echeance.
INSERT INTO public.remplacements_preparation (session_id, evenement, enseignant_id, cycle) VALUES (pg_temp.u('203'), 'pret', pg_temp.u('9'), 1);
SELECT pg_temp.vrai((pg_temp.noter('32', -1, 0) ->> 'ok')::boolean AND pg_temp.avis('3', 'absent', '203') = 1,
  'D. K3 : absence notee pendant le cours, l''enseignante est prevenue');
SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '9 minutes');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_seance WHERE session_id IN (pg_temp.u('201'), pg_temp.u('203')))
  AND pg_temp.n('31', 'titulaire_en_retard', '203') = 0 AND pg_temp.n('11', 'titulaire_en_retard', '201') = 0
  AND pg_temp.n('41', 'titulaire_en_retard', '204') = 1,
  'D. T + 9 : aucun remplacant retenu, la famille de K1 et de K3 ne lit pas « enseignant en retard » ; celle de K4 oui');
SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '30 minutes');
SELECT pg_temp.vrai((SELECT bool_and(s.status = 'canceled' AND s.motif_annulation = 'Pas de cours : élève absent, prévenu.'
                                     AND z.motif = 'absence_annoncee' AND z.eleves = 1)
                       FROM public.sessions s LEFT JOIN public.seances_sans_eleve z ON z.session_id = s.id
                      WHERE s.id IN (pg_temp.u('201'), pg_temp.u('203')))
  AND NOT EXISTS (SELECT 1 FROM public.seances_reportees WHERE session_id IN (pg_temp.u('201'), pg_temp.u('203')))
  AND NOT EXISTS (SELECT 1 FROM public.avertissements_assiduite WHERE enseignant_id IN (pg_temp.u('1'), pg_temp.u('3'))),
  'D. T + 30 : K1 et K3, « Pas de cours : élève absent, prévenu. » ; ni « enseignant absent », ni report, ni avertissement');
SELECT pg_temp.vrai((SELECT bool_and(s.status = 'teacher_absent') AND count(r.id) = 4
                       FROM public.sessions s LEFT JOIN public.seances_reportees r ON r.session_id = s.id
                      WHERE s.id IN (pg_temp.u('202'), pg_temp.u('204'), pg_temp.u('205'), pg_temp.u('206'))),
  'D. T + 30 : K2, K4, K5, K6 (un eleve etait attendu) : enseignant absent et report, comme avant');

-- E. La presence, deduite, jamais copiee.
SELECT pg_temp.qui('13', 'admin');
SELECT pg_temp.vrai(public.etat_presence(pg_temp.u('201'), pg_temp.u('12')) = 'excusee'
  AND (SELECT statut FROM private.presence_temps_reel(pg_temp.u('201'), pg_temp.u('12'))) = 'excusee'
  AND public.etat_presence(pg_temp.u('202'), pg_temp.u('22')) = 'excusee' AND public.etat_presence(pg_temp.u('202'), pg_temp.u('23')) = 'absente'
  AND public.etat_presence(pg_temp.u('206'), pg_temp.u('62')) NOT IN ('excusee', 'absente')
  AND NOT EXISTS (SELECT 1 FROM public.session_presence_override WHERE session_id::text LIKE 'ab500000-%'),
  'E. absent, prevenu ; l''eleve venu quand meme est present ; rien n''est copie');

-- F. La correction d'une seance passee (K4).
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM jsonb_array_elements(public.seances_reportees_page(NULL, 100) -> 'lignes') l WHERE l ->> 'session_id' = pg_temp.u('204')::text),
  'F. avant : K4 attend une nouvelle date chez la direction');
SELECT pg_temp.vrai((public.corriger_seance_eleve_absent(pg_temp.u('206'), NULL, gen_random_uuid()) ->> 'code') = 'eleve_present'
  AND (public.corriger_seance_eleve_absent(pg_temp.u('201'), NULL, gen_random_uuid()) ->> 'code') = 'etat_incompatible',
  'F. refus : un eleve etait venu (K6) ; la seance n''est pas notee « enseignant absent » (K1)');
INSERT INTO public.avertissements_assiduite (session_id, enseignant_id, groupe_id, remplacements_fenetre, issue, rang_avertissement)
SELECT pg_temp.u('204'), pg_temp.u('4'), pg_temp.u('104'), 2, 'avertissement', 1
 WHERE NOT EXISTS (SELECT 1 FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('204'));
SELECT pg_temp.vrai((public.corriger_seance_eleve_absent(pg_temp.u('204'), 'La famille avait prévenu', 'ab500000-0000-4000-8000-00000000a004') ->> 'code') = 'fait'
  AND (public.corriger_seance_eleve_absent(pg_temp.u('204'), 'La famille avait prévenu', 'ab500000-0000-4000-8000-00000000a004') ->> 'rejoue')::boolean,
  'F. K4 : corrigee, une seule fois');
SELECT pg_temp.vrai((SELECT s.status = 'canceled' AND s.motif_annulation = 'Pas de cours : élève absent, prévenu.' FROM public.sessions s WHERE s.id = pg_temp.u('204'))
  AND (SELECT annule_le IS NOT NULL AND annule_par = pg_temp.u('13') AND seance_nouvelle_id IS NULL FROM public.seances_reportees WHERE session_id = pg_temp.u('204'))
  AND (SELECT origine = 'correction' AND du = au FROM public.absences_eleve WHERE eleve_id = pg_temp.u('42'))
  AND public.etat_presence(pg_temp.u('204'), pg_temp.u('42')) = 'excusee'
  AND pg_temp.avis('4', 'corrigee', '204') = 1
  AND (SELECT count(*) = 1 FROM private.ge_journal WHERE geste = 'corriger_seance_eleve_absent' AND issue = 'fait' AND acteur_id = pg_temp.u('13')),
  'F. la seance, le report, l''absence de l''eleve, l''avis a l''enseignante et la trace');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.seances_reportees_page(NULL, 100) -> 'lignes') l WHERE l ->> 'session_id' = pg_temp.u('204')::text)
  AND (public.fixer_date_seance((SELECT id FROM public.seances_reportees WHERE session_id = pg_temp.u('204')), now() + interval '9 days', NULL, gen_random_uuid()) ->> 'code') = 'etat_incompatible',
  'F. la direction n''a plus de date a fixer pour K4, et ne peut plus en fixer');
SELECT pg_temp.qui('4', 'teacher');
SELECT pg_temp.vrai(jsonb_array_length(public.mes_avertissements_assiduite() -> 'lignes') = 0
  AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.mes_seances_reportees()) l WHERE l::text LIKE '%' || pg_temp.u('204')::text || '%'),
  'F. le compte de l''enseignante est remis a zero, plus rien a reprogrammer');
SELECT pg_temp.qui('41', 'guardian');
SELECT pg_temp.vrai(jsonb_array_length(public.seances_reportees_famille()) = 0, 'F. la famille ne lit plus « seance reportee »');
SELECT pg_temp.personne();
-- L'echeance du report passe : aucune relance pour K4, une pour K2.
SELECT private.remplacement_auto_passer(now() + interval '4 days');
SELECT pg_temp.vrai((SELECT relance_le IS NULL FROM public.seances_reportees WHERE session_id = pg_temp.u('204'))
  AND (SELECT relance_le IS NOT NULL FROM public.seances_reportees WHERE session_id = pg_temp.u('202')),
  'F. aucun rappel « fixez une date » pour la seance corrigee');

-- F bis. Plusieurs eleves (K2, un seul avait prevenu) : rien n'est suppose.
SELECT pg_temp.qui('13', 'admin');
SELECT pg_temp.vrai((SELECT d ->> 'code' = 'absences_manquantes' AND d #>> '{params,eleves}' = 'Eleve23 Essai'
                       FROM public.corriger_seance_eleve_absent(pg_temp.u('202'), NULL, gen_random_uuid()) d)
  AND NOT EXISTS (SELECT 1 FROM public.absences_eleve WHERE eleve_id = pg_temp.u('23'))
  AND (SELECT status = 'teacher_absent' FROM public.sessions WHERE id = pg_temp.u('202'))
  AND (SELECT annule_le IS NULL FROM public.seances_reportees WHERE session_id = pg_temp.u('202'))
  AND NOT EXISTS (SELECT 1 FROM private.ge_journal WHERE details::text LIKE '%Eleve23%'),
  'F bis. K2 : refuse en nommant qui manque ; ni fausse absence, ni report annule, ni nom au journal');
SELECT pg_temp.vrai((SELECT (d #>> '{donnees,seance,reportAnnonce}')::boolean AND (d #>> '{donnees,seance,corrigeable}')::boolean
                            AND jsonb_array_length(d #> '{donnees,eleves}') = 2 AND (d #>> '{donnees,anticipationMaxJours}')::int = 180
                       FROM public.absences_eleves_direction(p_seance := pg_temp.u('202')) d),
  'F bis. avant de confirmer, la direction lit les eleves et que la famille avait recu l''avis de report');
SELECT public.noter_absence_eleve(pg_temp.u('23'), pg_temp.jour(-1), pg_temp.jour(0), NULL, gen_random_uuid());
SELECT pg_temp.vrai((public.corriger_seance_eleve_absent(pg_temp.u('202'), NULL, gen_random_uuid()) ->> 'code') = 'fait', 'F bis. K2 : les deux absences notees, la correction passe');
SELECT pg_temp.vrai((SELECT motif_annulation = 'Pas de cours : élèves absents, prévenus.' FROM public.sessions WHERE id = pg_temp.u('202'))
  AND (SELECT count(*) = 1 FROM public.absences_eleve WHERE eleve_id = pg_temp.u('23')),
  'F bis. K2 : « élèves absents, prévenus », aucune absence de plus');
-- F ter. Une absence retiree apres coup (K1) : le cours passe reste « Pas de cours », la reponse le dit.
SELECT pg_temp.vrai((SELECT jsonb_array_length(d #> '{donnees,sansCours}') = 1 AND d #>> '{donnees,sansCours,0,id}' = pg_temp.u('201')::text
                       FROM public.annuler_absence_eleve((SELECT id FROM public.absences_eleve WHERE eleve_id = pg_temp.u('12')), gen_random_uuid()) d)
  AND (SELECT status = 'canceled' FROM public.sessions WHERE id = pg_temp.u('201')),
  'F ter. K1 : absence retiree, la seance passee ne change pas et la direction le lit');
SELECT pg_temp.personne();

-- G. Le fuseau de la famille : vendredi 20 h a Toronto est deja samedi a l''heure universelle.
UPDATE public.households SET timezone = 'America/Toronto' WHERE id = pg_temp.u('905');
SELECT pg_temp.qui('13', 'admin');
SELECT pg_temp.vrai((public.noter_absence_eleve(pg_temp.u('52'), d, d, NULL, gen_random_uuid()) ->> 'ok')::boolean, 'G. un seul jour, chez la famille')
  FROM (SELECT (now() AT TIME ZONE 'America/Toronto')::date + 10 AS d) x;
SELECT pg_temp.vrai(private.absence_eleve_couvre(pg_temp.u('52'), (d + time '20:00') AT TIME ZONE 'America/Toronto')
  AND private.absence_eleve_couvre(pg_temp.u('52'), (d + time '00:00') AT TIME ZONE 'America/Toronto')
  AND NOT private.absence_eleve_couvre(pg_temp.u('52'), (d + 1 + time '00:00') AT TIME ZONE 'America/Toronto')
  AND NOT private.absence_eleve_couvre(pg_temp.u('52'), (d + time '00:00') AT TIME ZONE 'Europe/Paris'),
  'G. le jour est celui de la famille, a la minute pres')
  FROM (SELECT (now() AT TIME ZONE 'America/Toronto')::date + 10 AS d) x;
SELECT pg_temp.personne();

-- H. L'argent : rien n'a bouge ; un absent qui avait prevenu pese comme un absent.
SELECT pg_temp.vrai((SELECT n FROM argent_avant) = (SELECT count(*) FROM public.tresorerie_mouvements) + (SELECT count(*) FROM public.wallet_entries)
       + (SELECT count(*) FROM public.factures_mensuelles)
  AND NOT EXISTS (SELECT 1 FROM public.paie_seance_enseignants WHERE session_id IN (pg_temp.u('201'), pg_temp.u('203'), pg_temp.u('204'))),
  'H. aucune ecriture d''argent, aucune paie pour une seance sans eleve');
CREATE TEMP TABLE poids AS
  SELECT p.profile_id, p.motif, p.poids_pour_mille FROM private.pai_poids_eleves(pg_temp.u('202'),
    (SELECT r FROM public.politique_regles_paie r ORDER BY r.ctid DESC LIMIT 1)) p;
SELECT pg_temp.vrai((SELECT count(DISTINCT (motif, poids_pour_mille)) = 1 AND count(*) = 2 FROM poids),
  'H. K2 : l''absent qui avait prevenu et l''absent sans nouvelles pesent pareil dans la paie');

-- I. Les droits.
SELECT pg_temp.vrai(NOT has_table_privilege('authenticated', 'public.absences_eleve', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.absences_eleve', 'SELECT')
  AND NOT has_function_privilege('anon', 'public.noter_absence_eleve(uuid,date,date,text,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.seance_sans_eleve(uuid)', 'EXECUTE'),
  'I. la table et les regles sont fermees aux clients');
ROLLBACK;
