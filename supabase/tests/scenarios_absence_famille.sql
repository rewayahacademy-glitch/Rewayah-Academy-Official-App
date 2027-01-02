-- ABSENCE-FAMILLE (20261226402500) : ce que la famille et l'eleve lisent d'une absence annoncee.
-- Les memes six classes d'essai que scenarios_absence_annoncee.sql (une classe par famille, K2 a deux eleves) :
--   K1 une absence notee, changee, annulee : un avis chaque fois, et la carte suit ; K5 une absence deja passee : rien
--   K6 l'eleve adulte gere son compte : il recoit l'avis lui-meme ; il vient quand meme : sa carte ne dit plus « absent »
--   K4 et K2 « enseignant absent » note a tort puis corrige : les avis faux sont ecartes, la verite est dite une fois
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
-- Puis : periode sur plusieurs cours, fuseau de la famille, avis a l'enseignante, paie, refus, droits.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ABSENCE-FAMILLE ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'ABSENCE-FAMILLE OK %', p_label;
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


-- Les avis de la famille, par geste.
CREATE FUNCTION pg_temp.famille(p_qui text, p_geste text) RETURNS integer
LANGUAGE sql AS $$
  SELECT count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = 'eleve_absent_annonce' AND n.params ->> 'geste' = p_geste
     AND n.params ->> 'portee' IN ('foyer', 'soi') $$;
-- Ce que la carte de la famille lit pour une seance et un eleve.
CREATE FUNCTION pg_temp.carte(p_qui text, p_role text, p_seance text, p_eleve text) RETURNS boolean
LANGUAGE plpgsql AS $$
DECLARE v boolean;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  SET LOCAL ROLE authenticated;
  SELECT m.absence_annoncee INTO v FROM public.mes_seances_v m
   WHERE m.session_id = ('ab500000-0000-0000-0000-' || lpad(p_seance, 12, '0'))::uuid
     AND m.student_id = ('ab500000-0000-0000-0000-' || lpad(p_eleve, 12, '0'))::uuid;
  RESET ROLE;
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
UPDATE public.student_profiles SET student_type = 'autonomous' WHERE profile_id = pg_temp.u('62');

-- A. Notee, changee, annulee.
SELECT pg_temp.vrai(pg_temp.carte('11', 'guardian', '201', '12') = false, 'A. avant : la carte ne dit aucune absence');
SELECT pg_temp.noter('12', -1, 6, 'Voyage');
SELECT pg_temp.vrai(pg_temp.famille('11', 'notee') = 1
  AND (SELECT params ->> 'eleve' = 'Eleve12' AND params ->> 'portee' = 'foyer' AND destination = '/tuteur'
              AND (params ->> 'au')::date = pg_temp.jour(6) AND params::text NOT LIKE '%Voyage%'
         FROM public.notifications WHERE destinataire = pg_temp.u('11') AND evenement = 'eleve_absent_annonce')
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('12') AND evenement = 'eleve_absent_annonce'),
  'A. K1 : la famille lit qui et quels jours, jamais le motif ; l''enfant ne recoit rien');
SELECT pg_temp.vrai(pg_temp.carte('11', 'guardian', '201', '12'), 'A. K1 : sa carte dit l''absence avant la fin du cours');
SELECT pg_temp.qui('13', 'admin');
SELECT public.modifier_absence_eleve(id, du, au, 'Malade', gen_random_uuid()) FROM public.absences_eleve WHERE eleve_id = pg_temp.u('12');
SELECT pg_temp.vrai(pg_temp.famille('11', 'changee') = 0, 'A. le motif seul change : aucun avis');
SELECT public.modifier_absence_eleve(id, du, pg_temp.jour(2), 'Malade', gen_random_uuid()) FROM public.absences_eleve WHERE eleve_id = pg_temp.u('12');
SELECT pg_temp.vrai(pg_temp.famille('11', 'changee') = 1, 'A. les jours changent : un avis');
SELECT public.annuler_absence_eleve(id, gen_random_uuid()) FROM public.absences_eleve WHERE eleve_id = pg_temp.u('12');
SELECT public.annuler_absence_eleve(id, gen_random_uuid()) FROM public.absences_eleve WHERE eleve_id = pg_temp.u('12');
SELECT pg_temp.vrai(pg_temp.famille('11', 'annulee') = 1, 'A. annulee deux fois : un seul avis');
SELECT pg_temp.vrai(pg_temp.carte('11', 'guardian', '201', '12') = false, 'A. annulee : la carte ne la dit plus');
SELECT pg_temp.vrai((pg_temp.noter('52', -5, -3) ->> 'ok')::boolean AND pg_temp.famille('51', 'notee') = 0,
  'A. K5 : une absence deja passee n''ecrit a personne');
SELECT pg_temp.vrai((pg_temp.noter('22', 0, 0) ->> 'ok')::boolean AND pg_temp.carte('21', 'guardian', '202', '22')
  AND pg_temp.carte('21', 'guardian', '202', '23') = false, 'A. K2 : chaque enfant a sa propre ligne');

-- B. L'eleve adulte, et sa responsable.
SELECT pg_temp.noter('62', -1, 0);
SELECT pg_temp.vrai(pg_temp.famille('61', 'notee') = 1 AND pg_temp.famille('62', 'notee') = 1
  AND (SELECT params ->> 'portee' = 'soi' AND destination = '/eleve' FROM public.notifications
        WHERE destinataire = pg_temp.u('62') AND evenement = 'eleve_absent_annonce')
  AND pg_temp.carte('62', 'student', '206', '62'), 'B. K6 : l''eleve adulte lit son avis et sa carte');
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
VALUES (pg_temp.u('206'), pg_temp.u('62'), 'joined', pg_temp.debut('206') + interval '30 seconds', 'livekit_webhook');
SELECT pg_temp.vrai(pg_temp.carte('62', 'student', '206', '62') = false, 'B. il vient quand meme : sa carte ne dit plus « absent »');

-- C. La correction.
SELECT private.remplacement_auto_passer(pg_temp.debut('204') + interval '3 minutes');
SELECT private.remplacement_auto_passer(pg_temp.debut('204') + interval '9 minutes');
SELECT private.remplacement_auto_passer(pg_temp.debut('204') + interval '30 minutes');
SELECT pg_temp.vrai(pg_temp.statut('204') = 'teacher_absent' AND pg_temp.n('41', 'titulaire_en_retard', '204') = 1
  AND pg_temp.n('41', 'seance_reportee', '204') = 1, 'C. K4, avant : la famille a lu « en retard » puis « reportee »');
SELECT pg_temp.qui('13', 'admin');
SELECT pg_temp.vrai((public.corriger_seance_eleve_absent(pg_temp.u('204'), NULL, gen_random_uuid()) ->> 'code') = 'fait', 'C. K4 : corrigee');
SELECT pg_temp.vrai((SELECT count(*) = 0 FROM public.notifications WHERE params ->> 'session_id' = pg_temp.u('204')::text AND ecartee_le IS NULL
                        AND evenement IN ('titulaire_en_retard', 'seance_reportee', 'seance_reportee_direction', 'remplacement_avertissement'))
  AND (SELECT count(*) >= 2 FROM public.notifications WHERE params ->> 'session_id' = pg_temp.u('204')::text AND ecartee_le IS NOT NULL)
  AND pg_temp.famille('41', 'corrigee') = 1 AND pg_temp.famille('41', 'notee') = 0,
  'C. K4 : les avis faux sont ecartes ; la famille lit la verite, une fois');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE params ->> 'session_id' = pg_temp.u('205')::text
                        AND ecartee_le IS NULL AND evenement = 'seance_reportee') > 0, 'C. les avis des autres seances restent');
SELECT public.noter_absence_eleve(pg_temp.u('23'), pg_temp.jour(0), pg_temp.jour(0), NULL, gen_random_uuid());
SELECT pg_temp.vrai((public.corriger_seance_eleve_absent(pg_temp.u('202'), NULL, gen_random_uuid()) ->> 'code') = 'fait', 'C. K2 : corrigee');
SELECT pg_temp.vrai(pg_temp.famille('21', 'corrigee') = 1
  AND (SELECT NOT params ? 'eleve' FROM public.notifications WHERE destinataire = pg_temp.u('21') AND params ->> 'geste' = 'corrigee'),
  'C. K2 : deux enfants du meme foyer, un seul avis, sans prenom');
SELECT pg_temp.personne();

-- D. Les droits.
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'private.absence_eleve_sur_seance(uuid,uuid,timestamptz)', 'EXECUTE')
  AND NOT has_schema_privilege('authenticated', 'private', 'USAGE')
  AND NOT has_function_privilege('authenticated', 'private.absence_eleve_corriger_avis(uuid,uuid[])', 'EXECUTE'),
  'D. les regles sont fermees aux clients');
ROLLBACK;
