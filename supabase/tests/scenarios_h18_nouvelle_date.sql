-- H18 (20261219400000) : un cours manque n'est jamais perdu. La famille prevenue a chaque etape, une nouvelle date
-- toujours fixee par une personne.
-- Prouve :
--   A. les deux reglages de la direction sont poses (48 h, 24 h) et refusent une valeur hors bornes ;
--   B. au report (T+30), l'echeance (delai apres le report) et une date proposee : meme heure de la classe, au moins
--      l'echeance plus le preavis, date libre ;
--   C. l'enseignant titulaire lit ses seances a dater (date proposee) ; un autre
--      enseignant n'en lit aucune ; la famille ne lit pas cette liste ; la direction lit la date proposee et l'echeance ;
--   D. la famille lit l'etat de la seance reportee de son eleve (nouvelle date a venir), jamais celle d'un autre foyer ;
--   E. le titulaire confirme la date proposee : la seance existe (titulaire, meme duree, eleves), le report dit qui et
--      quand, la famille lit « nouvelle date fixee » (plus « seance deplacee »), le titulaire n'est pas prevenu de son
--      propre geste ; une date trop proche et un autre enseignant sont refuses ;
--   F. passe l'echeance sans geste : aucune date fixee, aucun avis a la famille ; l'enseignant et la direction relances une
--      seule fois ; une date sans auteur est refusee partout (directeur, 25/12/2026) ;
--   G. sans titulaire actif, la direction est relancee une seule fois, la seance reste dans sa liste, la direction la fixe ;
--   H. avant T+30 : rien avant l'echeance du titulaire ; a l'echeance sans remplacant pret, l'eleve et son tuteur lisent
--      une seule phrase, une seule fois (meme apres une absence declaree a la main) ; le tuteur en push, pas l'eleve ;
--   I. aucune ecriture d'argent ; les droits des fonctions.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK). Sorties « H18 OK ... ».
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H18 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H18 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('b1800000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.debut(p text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.report(p text) RETURNS public.seances_reportees
LANGUAGE sql AS $$ SELECT * FROM public.seances_reportees WHERE session_id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance uuid) RETURNS integer
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = p_seance::text $$;
CREATE FUNCTION pg_temp.argent() RETURNS bigint
LANGUAGE sql AS $$ SELECT (SELECT count(*) FROM public.tresorerie_mouvements)
                        + (SELECT count(*) FROM public.wallet_entries)
                        + (SELECT count(*) FROM public.payouts) $$;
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
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.u(text), pg_temp.debut(text) TO authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- A. Les reglages.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT value FROM public.app_config WHERE key = 'seances_reportees.delai_heures') = '48'::jsonb
  AND (SELECT value FROM public.app_config WHERE key = 'seances_reportees.preavis_heures') = '24'::jsonb
  AND (SELECT value FROM public.app_config WHERE key = 'remplacement.seance_non_tenue_minutes') = '30'::jsonb,
  'A. reglages poses : delai 48 h, preavis 24 h (seance non tenue 30 min)');
DO $reglages$
BEGIN
  BEGIN
    UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'seances_reportees.delai_heures';
    RAISE EXCEPTION 'H18 ROUGE : A. un delai de 0 heure accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  BEGIN
    UPDATE public.app_config SET value = '"un jour"'::jsonb WHERE key = 'seances_reportees.preavis_heures';
    RAISE EXCEPTION 'H18 ROUGE : A. un preavis en lettres accepte';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;
  RAISE NOTICE 'H18 OK A. le reglage refuse 0 heure et une valeur en lettres';
END
$reglages$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Fixture. T1 titulaire de la classe 1 ; T2 titulaire de la classe 2 ; T3 autre enseignant ; T4 titulaire de la classe 4
-- (desactive plus bas) ; T5 titulaire de la classe 5 (avant T+30) ; A la direction ; P tuteur de S (classe 1) et V
-- (classe 5), foyer 1 ; Q tuteur de R (classe 2) et W (classe 4), foyer 2. Un eleve, une classe active.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'h18-' || x || '@test.invalid'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5','13','21','22','23','31','32','33']) AS x;
INSERT INTO public.households (id, timezone) VALUES
  (pg_temp.u('901'), 'Europe/Paris'), (pg_temp.u('902'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  (pg_temp.u('1'), 'H18-T1', 'teacher', NULL, 'Titulaire', 'Un', 'provisional_active', 'male'),
  (pg_temp.u('2'), 'H18-T2', 'teacher', NULL, 'Titulaire', 'Deux', 'provisional_active', 'male'),
  (pg_temp.u('3'), 'H18-T3', 'teacher', NULL, 'Autre', 'Trois', 'provisional_active', 'male'),
  (pg_temp.u('4'), 'H18-T4', 'teacher', NULL, 'Titulaire', 'Quatre', 'provisional_active', 'male'),
  (pg_temp.u('5'), 'H18-T5', 'teacher', NULL, 'Titulaire', 'Cinq', 'provisional_active', 'male'),
  (pg_temp.u('13'), 'H18-A', 'admin', NULL, 'Direction', 'A', 'active', 'female'),
  (pg_temp.u('21'), 'H18-P', 'guardian', pg_temp.u('901'), 'Tuteur', 'P', 'active', 'female'),
  (pg_temp.u('22'), 'H18-S', 'student', pg_temp.u('901'), 'Eleve', 'S', 'active', 'male'),
  (pg_temp.u('23'), 'H18-V', 'student', pg_temp.u('901'), 'Eleve', 'V', 'active', 'male'),
  (pg_temp.u('31'), 'H18-Q', 'guardian', pg_temp.u('902'), 'Tuteur', 'Q', 'active', 'female'),
  (pg_temp.u('32'), 'H18-R', 'student', pg_temp.u('902'), 'Eleve', 'R', 'active', 'male'),
  (pg_temp.u('33'), 'H18-W', 'student', pg_temp.u('902'), 'Eleve', 'W', 'active', 'male');
UPDATE public.households SET primary_guardian_id = pg_temp.u('21') WHERE id = pg_temp.u('901');
UPDATE public.households SET primary_guardian_id = pg_temp.u('31') WHERE id = pg_temp.u('902');
INSERT INTO public.teacher_profiles (profile_id, kyc_status)
SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE 'b1800000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND id::text LIKE 'b1800000-%' LOOP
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

-- Le jour des classes est dans trois jours a 18 h (Paris) : les seances que leur creation genere ne chevauchent jamais
-- les seances d'essai, posees autour de maintenant.
INSERT INTO public.groupes
  (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u('10' || x), pg_temp.u(t), 'enfant', 5, 'H18 classe ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'hommes',
       now() - interval '1 day'
  FROM (VALUES ('1', '1'), ('2', '2'), ('4', '4'), ('5', '5')) AS v(x, t);
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES
  (pg_temp.u('101'), pg_temp.u('22'), now() - interval '1 day'),
  (pg_temp.u('105'), pg_temp.u('23'), now() - interval '1 day'),
  (pg_temp.u('102'), pg_temp.u('32'), now() - interval '1 day'),
  (pg_temp.u('104'), pg_temp.u('33'), now() - interval '1 day');
CREATE TEMP TABLE argent_avant AS SELECT pg_temp.argent() AS n;

-- Les seances non tenues : X1 (classe 1) et X2 (classe 2) ont commence il y a 31 et 35 minutes ; personne n'est entre.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at) VALUES
  (pg_temp.u('201'), pg_temp.u('1'), now() - interval '31 minutes', now() + interval '14 minutes', 'planned', 'child',
   pg_temp.u('101'), now() - interval '1 day'),
  (pg_temp.u('202'), pg_temp.u('2'), now() - interval '35 minutes', now() + interval '10 minutes', 'planned', 'child',
   pg_temp.u('102'), now() - interval '1 day');
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES
  (pg_temp.u('201'), pg_temp.u('22'), 'student'), (pg_temp.u('202'), pg_temp.u('32'), 'student');

-- ---------------------------------------------------------------------------------------------------------------------
-- B. Le report porte son echeance et la date proposee.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT private.remplacement_auto_passer(now());
SELECT pg_temp.vrai(
  (pg_temp.report('201')).echeance = now() + interval '48 hours'
  AND (pg_temp.report('202')).echeance = now() + interval '48 hours'
  AND (pg_temp.report('201')).seance_nouvelle_id IS NULL,
  'B. X1 et X2 reportees a T+30 ; echeance = report + 48 h');
SELECT pg_temp.vrai(
  (pg_temp.report('201')).date_proposee >= now() + interval '72 hours'
  AND ((pg_temp.report('201')).date_proposee AT TIME ZONE 'Europe/Paris')::time
      = (pg_temp.debut('201') AT TIME ZONE 'Europe/Paris')::time
  AND private.seance_reportee_libre((pg_temp.report('201')).id, (pg_temp.report('201')).date_proposee)
  AND NOT EXISTS (SELECT 1 FROM public.sessions s
                   WHERE s.groupe_id = pg_temp.u('101') AND s.deleted_at IS NULL AND s.status = 'planned'
                     AND (s.started_at AT TIME ZONE 'Europe/Paris')::date
                         = ((pg_temp.report('201')).date_proposee AT TIME ZONE 'Europe/Paris')::date),
  'B. date proposee : au moins echeance + preavis, meme heure de la classe, libre, aucun autre cours de la classe ce jour-la');
SELECT pg_temp.vrai(
  pg_temp.n('21', 'seance_reportee', pg_temp.u('201')) = 1 AND pg_temp.n('22', 'seance_reportee', pg_temp.u('201')) = 1
  AND pg_temp.n('1', 'seance_reportee', pg_temp.u('201')) = 1,
  'B. le tuteur, l''eleve et le titulaire lisent « seance reportee, nouvelle date a venir » (une fois)');

-- ---------------------------------------------------------------------------------------------------------------------
-- C. Les lectures de l'enseignant et de la direction.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.qui('1', 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  pg_catalog.jsonb_array_length(public.mes_seances_reportees()) = 1
  AND (public.mes_seances_reportees() -> 0 ->> 'session_id')::uuid = pg_temp.u('201')
  AND (public.mes_seances_reportees() -> 0 ->> 'preavis_heures')::integer = 24
  AND (public.mes_seances_reportees() -> 0 ->> 'echeance') IS NOT NULL
  AND (public.mes_seances_reportees() -> 0 ->> 'proposee') IS NOT NULL,
  'C. le titulaire lit sa seance a dater : date proposee, echeance, preavis (authenticated)');
RESET ROLE;
SELECT pg_temp.vrai(
  (SELECT (e ->> 'proposee')::timestamptz FROM pg_catalog.jsonb_array_elements(
     (SELECT public.mes_seances_reportees() FROM (SELECT pg_temp.qui('1', 'teacher')) x)) e)
  = (pg_temp.report('201')).date_proposee,
  'C. la date que lit le titulaire est celle ecrite sur le report ');
SELECT pg_temp.qui('3', 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.mes_seances_reportees() = '[]'::jsonb,
  'C. un autre enseignant ne lit aucune seance a dater');
RESET ROLE;
SELECT pg_temp.qui('21', 'guardian');
SET LOCAL ROLE authenticated;
DO $famille_refus$
BEGIN
  BEGIN
    PERFORM public.mes_seances_reportees();
    RAISE EXCEPTION 'H18 ROUGE : C. un tuteur lit la liste de l''enseignant';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM public.lister_seances_reportees();
    RAISE EXCEPTION 'H18 ROUGE : C. un tuteur lit la liste de la direction';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'H18 OK C. la famille ne lit ni la liste de l''enseignant ni celle de la direction';
END
$famille_refus$;
RESET ROLE;
SELECT pg_temp.qui('13', 'admin');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  (SELECT pg_catalog.count(*) FROM pg_catalog.jsonb_array_elements(public.lister_seances_reportees()) e
    WHERE e ->> 'classe' LIKE 'H18 classe %' AND e ->> 'proposee' IS NOT NULL AND e ->> 'echeance' IS NOT NULL
      AND e ->> 'relance_le' IS NULL) = 2,
  'C. la direction lit les deux seances a dater, avec la date proposee et l''echeance');
RESET ROLE;

-- ---------------------------------------------------------------------------------------------------------------------
-- D. La lecture de la famille.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.qui('21', 'guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  pg_catalog.jsonb_array_length(public.seances_reportees_famille()) = 1
  AND public.seances_reportees_famille() -> 0 ->> 'classe' = 'H18 classe 1'
  AND public.seances_reportees_famille() -> 0 -> 'eleves' = pg_catalog.jsonb_build_array(pg_temp.u('22'))
  AND public.seances_reportees_famille() -> 0 ->> 'fixee_par' IS NULL
  AND public.seances_reportees_famille() -> 0 ->> 'nouvelle_debut' IS NULL
  AND NOT (public.seances_reportees_famille() -> 0) ? 'enseignant',
  'D. le tuteur lit la seance reportee de son eleve : nouvelle date a venir, sans nom d''enseignant');
RESET ROLE;
SELECT pg_temp.qui('22', 'student');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_catalog.jsonb_array_length(public.seances_reportees_famille()) = 1,
  'D. l''eleve lit sa seance reportee');
RESET ROLE;
SELECT pg_temp.qui('31', 'guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  pg_catalog.jsonb_array_length(public.seances_reportees_famille()) = 1
  AND public.seances_reportees_famille() -> 0 ->> 'classe' = 'H18 classe 2',
  'D. le tuteur d''un autre foyer ne lit que la seance de son eleve');
RESET ROLE;
SELECT pg_temp.qui('1', 'teacher');
SET LOCAL ROLE authenticated;
DO $ens_famille$
BEGIN
  PERFORM public.seances_reportees_famille();
  RAISE EXCEPTION 'H18 ROUGE : D. un enseignant lit la lecture de la famille';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'H18 OK D. un enseignant ne lit pas la lecture de la famille';
END
$ens_famille$;
RESET ROLE;

-- ---------------------------------------------------------------------------------------------------------------------
-- D bis. Un report d'avant H18 (sans echeance) reste a la direction seule (pilote, 18/12/2026) : ni le titulaire ni la
--        famille ne le lisent, la direction le lit dans le planning. Le report de X1 est mis sans echeance le temps de
--        la lecture, puis rendu tel quel.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT set_config('h18.ech1', (pg_temp.report('201')).echeance::text, true);
UPDATE public.seances_reportees SET echeance = NULL WHERE session_id = pg_temp.u('201');
SELECT pg_temp.qui('1', 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.mes_seances_reportees() = '[]'::jsonb,
  'D bis. le titulaire ne lit pas un report d''avant H18 (aucune date promise)');
RESET ROLE;
SELECT pg_temp.qui('21', 'guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.seances_reportees_famille() = '[]'::jsonb,
  'D bis. la famille ne lit pas un report d''avant H18 sans nouvelle date');
RESET ROLE;
SELECT pg_temp.qui('13', 'admin');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(public.lister_seances_reportees()) e
           WHERE (e ->> 'session_id')::uuid = pg_temp.u('201') AND e ->> 'echeance' IS NULL),
  'D bis. la direction lit le report d''avant H18 dans le planning');
RESET ROLE;
UPDATE public.seances_reportees SET echeance = current_setting('h18.ech1')::timestamptz
 WHERE session_id = pg_temp.u('201');
SELECT pg_temp.vrai((pg_temp.report('201')).echeance = current_setting('h18.ech1')::timestamptz,
  'D bis. le report de X1 retrouve son echeance');

-- ---------------------------------------------------------------------------------------------------------------------
-- E. Le titulaire confirme la date proposee.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT set_config('h18.r1', (pg_temp.report('201')).id::text, true);
SELECT set_config('h18.d1', (pg_temp.report('201')).date_proposee::text, true);
SELECT pg_temp.qui('3', 'teacher');
SET LOCAL ROLE authenticated;
DO $autre$
BEGIN
  PERFORM public.fixer_nouvelle_date_seance(current_setting('h18.r1')::uuid, current_setting('h18.d1')::timestamptz);
  RAISE EXCEPTION 'H18 ROUGE : E. un autre enseignant fixe la date';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'H18 OK E. un autre enseignant ne fixe pas la date';
END
$autre$;
RESET ROLE;
SELECT pg_temp.qui('1', 'teacher');
SET LOCAL ROLE authenticated;
DO $trop_proche$
DECLARE v_detail text;
BEGIN
  PERFORM public.fixer_nouvelle_date_seance(current_setting('h18.r1')::uuid, now() + interval '3 hours');
  RAISE EXCEPTION 'H18 ROUGE : E. une date a moins du preavis acceptee';
EXCEPTION WHEN invalid_parameter_value THEN
  GET STACKED DIAGNOSTICS v_detail = PG_EXCEPTION_DETAIL;
  IF SQLERRM <> 'NouvelleDateTropProche' OR v_detail NOT LIKE '%"heures" : 24%' THEN
    RAISE EXCEPTION 'H18 ROUGE : E. refus inattendu : % / %', SQLERRM, v_detail;
  END IF;
  RAISE NOTICE 'H18 OK E. une date a moins du preavis est refusee (NouvelleDateTropProche, 24 h)';
END
$trop_proche$;
CREATE TEMP TABLE nouvelle1 AS
SELECT public.fixer_nouvelle_date_seance(current_setting('h18.r1')::uuid, current_setting('h18.d1')::timestamptz) AS id;
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  (SELECT s.teacher_id = pg_temp.u('1') AND s.groupe_id = pg_temp.u('101') AND s.status = 'planned'
          AND s.started_at = current_setting('h18.d1')::timestamptz AND s.ended_at - s.started_at = interval '45 minutes'
     FROM public.sessions s WHERE s.id = (SELECT id FROM nouvelle1))
  AND EXISTS (SELECT 1 FROM public.session_participants p
               WHERE p.session_id = (SELECT id FROM nouvelle1) AND p.profile_id = pg_temp.u('22')),
  'E. la nouvelle seance : meme classe, le titulaire, la meme duree, l''eleve inscrit');
SELECT pg_temp.vrai(
  (pg_temp.report('201')).seance_nouvelle_id = (SELECT id FROM nouvelle1)
  AND (pg_temp.report('201')).fixee_par = pg_temp.u('1')
  AND (pg_temp.report('201')).fixee_par_role = 'enseignant'
  AND (pg_temp.report('201')).fixee_le IS NOT NULL,
  'E. la verite du geste est sur le report : fixee par l''enseignant, quand, quelle seance');
SELECT pg_temp.vrai(
  pg_temp.n('21', 'seance_reportee_fixee', (SELECT id FROM nouvelle1)) = 1
  AND pg_temp.n('22', 'seance_reportee_fixee', (SELECT id FROM nouvelle1)) = 1
  AND pg_temp.n('1', 'seance_reportee_fixee', (SELECT id FROM nouvelle1)) = 0
  AND pg_temp.n('21', 'seance_deplacee', (SELECT id FROM nouvelle1)) = 0
  AND (SELECT n.params ? 'debut_local' AND n.params ->> 'portee' = 'foyer' FROM public.notifications n
        WHERE n.destinataire = pg_temp.u('21') AND n.evenement = 'seance_reportee_fixee'),
  'E. le tuteur et l''eleve lisent « nouvelle date fixee » (avec la date) ; le titulaire n''est pas prevenu de son geste');
SELECT pg_temp.vrai(
  private.notification_avec_courriel('seance_reportee_fixee', 'foyer')
  AND private.notification_avec_courriel('seance_reportee_fixee', 'soi')
  AND NOT private.notification_avec_courriel('seance_reportee_fixee', 'classe')
  AND private.notification_avec_push('seance_reportee_fixee', 'foyer'),
  'E. canaux : courriel au tuteur et a l''eleve (comme « seance reportee »), jamais a l''enseignant ; push');
SELECT pg_temp.qui('21', 'guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  (SELECT (e ->> 'nouvelle_debut')::timestamptz = current_setting('h18.d1')::timestamptz
          AND e ->> 'fixee_par' = 'enseignant' AND e ->> 'fixee_le' IS NOT NULL
     FROM pg_catalog.jsonb_array_elements(public.seances_reportees_famille()) e
    WHERE e ->> 'classe' = 'H18 classe 1'),
  'E. la famille lit la nouvelle date, fixee par l''enseignant, et quand');
RESET ROLE;
SELECT pg_temp.qui('1', 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.mes_seances_reportees() = '[]'::jsonb,
  'E. la seance datee sort de la liste du titulaire');
DO $second$
BEGIN
  PERFORM public.fixer_nouvelle_date_seance(current_setting('h18.r1')::uuid,
    current_setting('h18.d1')::timestamptz + interval '1 day');
  RAISE EXCEPTION 'H18 ROUGE : E. second geste accepte';
EXCEPTION WHEN unique_violation THEN
  RAISE NOTICE 'H18 OK E. la nouvelle date ne se fixe qu''une fois';
END
$second$;
RESET ROLE;
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- F. L'echeance passee sans geste (directeur, 25/12/2026) : aucune date fixee, aucun avis a la famille ; un rappel a
--    l'enseignant de la classe et a la direction, une seule fois ; puis l'enseignant confirme, et la famille l'apprend.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT set_config('h18.d2', (pg_temp.report('202')).date_proposee::text, true);
CREATE FUNCTION pg_temp.famille_avertie() RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications n WHERE n.destinataire IN (pg_temp.u('31'), pg_temp.u('32'))
     AND n.evenement IN ('seance_reportee_fixee', 'seance_reportee_sans_date', 'seance_deplacee') $$;
CREATE FUNCTION pg_temp.famille_courriels() RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants c WHERE c.destinataire_profil IN (pg_temp.u('31'), pg_temp.u('32'))
     AND c.modele IN ('seance_reportee_fixee', 'seance_reportee_sans_date', 'seance_deplacee') $$;
SELECT pg_temp.vrai(NOT private.remplacement_auto_a_faire(now() + interval '47 hours 59 minutes', 3, 3, 30)
  OR EXISTS (SELECT 1 FROM public.sessions s WHERE s.deleted_at IS NULL
              AND s.status IN ('planned', 'preflight', 'in_progress')
              AND s.started_at <= now() + interval '47 hours 59 minutes'),
  'F. avant l''echeance, la seance reportee ne reveille pas le passage');
SELECT private.remplacement_auto_passer(now() + interval '47 hours 59 minutes');
SELECT pg_temp.vrai((pg_temp.report('202')).seance_nouvelle_id IS NULL
  AND pg_temp.n('2', 'seance_reportee_sans_date', pg_temp.u('202')) = 0,
  'F. une minute avant l''echeance, rien n''est fixe et personne n''est relance');
SELECT pg_temp.vrai(private.remplacement_auto_a_faire(now() + interval '48 hours', 3, 3, 30),
  'F. a l''echeance, la sortie rapide laisse passer l''etape f');
SELECT set_config('h18.avis', pg_temp.famille_avertie()::text, true), set_config('h18.courriels', pg_temp.famille_courriels()::text, true),
       set_config('h18.seances', (SELECT count(*) FROM public.sessions WHERE groupe_id = pg_temp.u('102'))::text, true),
       set_config('h18.argent', pg_temp.argent()::text, true);
SELECT private.remplacement_auto_passer(now() + interval '48 hours');
SELECT private.remplacement_auto_passer(now() + interval '48 hours 1 minute');
SELECT private.remplacement_auto_passer(now() + interval '20 days');
SELECT pg_temp.vrai(
  (pg_temp.report('202')).seance_nouvelle_id IS NULL AND (pg_temp.report('202')).fixee_le IS NULL
  AND (pg_temp.report('202')).fixee_par_role IS NULL AND (pg_temp.report('202')).relance_le IS NOT NULL
  AND (SELECT count(*) FROM public.sessions WHERE groupe_id = pg_temp.u('102'))::text = current_setting('h18.seances'),
  'F. echeance passee : aucune date fixee, aucune seance creee, meme vingt jours plus tard');
SELECT pg_temp.vrai(pg_temp.famille_avertie()::text = current_setting('h18.avis')
  AND pg_temp.famille_courriels()::text = current_setting('h18.courriels')
  AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement IN ('seance_reportee_fixee', 'seance_reportee_sans_date')
                   AND n.destinataire IN (pg_temp.u('31'), pg_temp.u('32')) AND n.params ->> 'session_id' = pg_temp.u('202')::text),
  'F. echeance passee : aucun avis a la famille, ni cloche ni courriel');
SELECT pg_temp.vrai(
  pg_temp.n('2', 'seance_reportee_sans_date', pg_temp.u('202')) = 1
  AND pg_temp.n('13', 'seance_reportee_sans_date', pg_temp.u('202')) = 1
  AND (SELECT n.params ->> 'portee' = 'classe' AND n.destination = '/enseignant/journee' FROM public.notifications n
        WHERE n.destinataire = pg_temp.u('2') AND n.evenement = 'seance_reportee_sans_date')
  AND private.notification_avec_push('seance_reportee_sans_date', 'classe')
  AND NOT private.notification_avec_courriel('seance_reportee_sans_date', 'classe'),
  'F. l''enseignant de la classe et la direction relances une seule fois chacun (cloche et push, sans courriel)');
SELECT pg_temp.vrai(pg_temp.argent()::text = current_setting('h18.argent'), 'F. rien ne touche l''argent');
-- Aucun autre chemin : la fonction qui ecrit la date refuse un geste sans personne.
DO $seule$
DECLARE r record;
BEGIN
  FOR r IN SELECT * FROM (VALUES ('application', NULL::uuid), ('application', pg_temp.u('2')), ('enseignant', NULL::uuid),
                                 ('direction', NULL::uuid)) x(role, par) LOOP
    BEGIN
      PERFORM private.seance_reportee_fixer((pg_temp.report('202')).id, current_setting('h18.d2')::timestamptz, r.par, r.role);
      RAISE EXCEPTION 'H18 ROUGE : F. une date sans auteur (%) est passee', r.role;
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
  END LOOP;
  RAISE NOTICE 'H18 OK F. la date sans auteur est refusee partout';
END
$seule$;
-- L'enseignant confirme apres le rappel : la date est a lui, et la famille l'apprend alors.
SELECT pg_temp.qui('2', 'teacher');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE nouvelle2 AS
SELECT public.fixer_nouvelle_date_seance((e ->> 'id')::uuid, (e ->> 'proposee')::timestamptz) AS id
  FROM pg_catalog.jsonb_array_elements(public.mes_seances_reportees()) e WHERE (e ->> 'session_id')::uuid = pg_temp.u('202');
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  (pg_temp.report('202')).fixee_par = pg_temp.u('2') AND (pg_temp.report('202')).fixee_par_role = 'enseignant'
  AND pg_temp.n('31', 'seance_reportee_fixee', (SELECT id FROM nouvelle2)) = 1
  AND pg_temp.n('32', 'seance_reportee_fixee', (SELECT id FROM nouvelle2)) = 1,
  'F. l''enseignant confirme la date proposee : la famille est prevenue a ce moment-la');

-- ---------------------------------------------------------------------------------------------------------------------
-- G. Sans titulaire actif : la direction relancee une fois, puis elle fixe.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at) VALUES
  (pg_temp.u('204'), pg_temp.u('4'), now() - interval '33 minutes', now() + interval '12 minutes', 'planned', 'child',
   pg_temp.u('104'), now() - interval '1 day');
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES (pg_temp.u('204'), pg_temp.u('33'), 'student');
SELECT private.remplacement_auto_passer(now());
SELECT pg_temp.vrai((pg_temp.report('204')).echeance = now() + interval '48 hours', 'G. X4 reportee');
UPDATE public.profiles SET account_status = 'disabled' WHERE id = pg_temp.u('4');
SELECT private.remplacement_auto_passer(now() + interval '48 hours');
SELECT private.remplacement_auto_passer(now() + interval '48 hours 5 minutes');
SELECT pg_temp.vrai(
  (pg_temp.report('204')).seance_nouvelle_id IS NULL AND (pg_temp.report('204')).relance_le IS NOT NULL
  AND (SELECT pg_catalog.count(*) FROM public.notifications n
        WHERE n.destinataire = pg_temp.u('13') AND n.evenement = 'seance_reportee_sans_date'
          AND n.params ->> 'session_id' = pg_temp.u('204')::text
          AND n.destination = '/admin/operations/planning' AND n.params ->> 'portee' = 'direction') = 1
  AND private.notification_avec_push('seance_reportee_sans_date', 'direction')
  AND NOT private.notification_avec_courriel('seance_reportee_sans_date', 'direction'),
  'G. titulaire inactif : rien n''est fixe ; la direction est relancee une seule fois (cloche et push, sans courriel)');
SELECT pg_temp.vrai(NOT private.remplacement_auto_a_faire(now() + interval '48 hours 10 minutes', 3, 3, 30)
  OR EXISTS (SELECT 1 FROM public.sessions s WHERE s.deleted_at IS NULL
              AND s.status IN ('planned', 'preflight', 'in_progress')
              AND s.started_at <= now() + interval '48 hours 10 minutes'),
  'G. une seance relancee ne reveille plus le passage chaque minute');
SELECT pg_temp.qui('13', 'admin');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  (SELECT e ->> 'relance_le' IS NOT NULL FROM pg_catalog.jsonb_array_elements(public.lister_seances_reportees()) e
    WHERE (e ->> 'session_id')::uuid = pg_temp.u('204')),
  'G. la seance reste dans la liste de la direction, relance dite');
SELECT set_config('h18.d4', ((date_trunc('day', now() AT TIME ZONE 'Europe/Paris') + interval '5 days 12 hours')
  AT TIME ZONE 'Europe/Paris')::text, true);
CREATE TEMP TABLE nouvelle4 AS
SELECT public.fixer_nouvelle_date_seance((SELECT (e ->> 'id')::uuid
  FROM pg_catalog.jsonb_array_elements(public.lister_seances_reportees()) e
 WHERE (e ->> 'session_id')::uuid = pg_temp.u('204')), current_setting('h18.d4')::timestamptz) AS id;
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  (pg_temp.report('204')).fixee_par = pg_temp.u('13') AND (pg_temp.report('204')).fixee_par_role = 'direction'
  AND pg_temp.n('31', 'seance_reportee_fixee', (SELECT id FROM nouvelle4)) = 1,
  'G. la direction fixe la date : fixee par la direction, la famille prevenue');

-- ---------------------------------------------------------------------------------------------------------------------
-- H. Avant T+30 : la famille prevenue une seule fois, a l'echeance du titulaire, quand personne n'est pret.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at) VALUES
  (pg_temp.u('205'), pg_temp.u('5'), now() - interval '1 minute', now() + interval '44 minutes', 'planned', 'child',
   pg_temp.u('105'), now() - interval '1 day');
INSERT INTO public.session_participants (session_id, profile_id, role) VALUES (pg_temp.u('205'), pg_temp.u('23'), 'student');
SELECT private.remplacement_auto_passer(pg_temp.debut('205') + interval '3 minutes');
SELECT private.remplacement_auto_passer(pg_temp.debut('205') + interval '7 minutes');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id = pg_temp.u('205') AND evenement = 'pre_alerte')
  AND pg_temp.n('21', 'titulaire_en_retard', pg_temp.u('205')) = 0
  AND pg_temp.n('23', 'titulaire_en_retard', pg_temp.u('205')) = 0,
  'H. minutes 3 et 7 : remplacement cherche, la famille ne lit rien (le titulaire peut encore entrer)');
SELECT private.remplacement_auto_passer(pg_temp.debut('205') + interval '8 minutes');
SELECT private.remplacement_auto_passer(pg_temp.debut('205') + interval '9 minutes');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.remplacements_seance WHERE session_id = pg_temp.u('205'))
  AND pg_temp.n('21', 'titulaire_en_retard', pg_temp.u('205')) = 1
  AND pg_temp.n('23', 'titulaire_en_retard', pg_temp.u('205')) = 1
  AND pg_temp.n('5', 'titulaire_en_retard', pg_temp.u('205')) = 0
  AND (SELECT n.params ->> 'portee' FROM public.notifications n
        WHERE n.destinataire = pg_temp.u('21') AND n.evenement = 'titulaire_en_retard'
          AND n.params ->> 'session_id' = pg_temp.u('205')::text) = 'foyer',
  'H. minute 8, personne n''est pret : l''eleve et son tuteur lisent une phrase, une seule fois ; pas le titulaire');
SELECT pg_temp.vrai(
  private.notification_avec_push('titulaire_en_retard', 'foyer')
  AND NOT private.notification_avec_push('titulaire_en_retard', 'soi')
  AND private.notification_avec_push('remplacant_arrive', 'foyer')
  AND NOT private.notification_avec_push('remplacant_arrive', 'soi')
  AND NOT private.notification_avec_courriel('titulaire_en_retard', 'foyer'),
  'H. le tuteur, hors de la salle, recoit ces phrases en push ; l''eleve, dans la salle, a la cloche ; aucun courriel');
-- L'absence declaree a la main apres le debut ne redit pas la meme chose.
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('205'), 'absence_declaree', pg_temp.u('5'), pg_temp.u('5'),
        pg_catalog.md5('h18-absence-205')::uuid, 'manuelle');
SELECT pg_temp.vrai(
  pg_temp.n('21', 'titulaire_en_retard', pg_temp.u('205')) = 1
  AND pg_temp.n('23', 'titulaire_en_retard', pg_temp.u('205')) = 1
  AND pg_temp.n('13', 'titulaire_en_retard', pg_temp.u('205')) = 1,
  'H. une absence declaree ensuite ne previent pas la famille deux fois ; la direction lit le retard');

-- ---------------------------------------------------------------------------------------------------------------------
-- I. Argent et droits.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.argent() = (SELECT n FROM argent_avant),
  'I. aucune ecriture d''argent (tresorerie, portefeuilles, paiements) : la facture d''une seance reportee ne change pas');
SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'public.mes_seances_reportees()', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.seances_reportees_famille()', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.fixer_nouvelle_date_seance(uuid,timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.seance_reportee_fixer(uuid,timestamptz,uuid,text)', 'EXECUTE')
  AND NOT has_table_privilege('authenticated', 'public.seances_attente_prevenue', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.seances_reportees', 'SELECT'),
  'I. droits : rien pour anon ; les fonctions privees et les tables fermees aux clients');

ROLLBACK;
