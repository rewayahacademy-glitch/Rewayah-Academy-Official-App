-- H2 (17/12/2026, 20261217200000) : la presence reelle de l'enseignant.
-- Regle : un enseignant est present quand une connexion a la salle est ouverte, ou fermee depuis moins de
-- salle.sorties.delai_secondes ; des qu'il ne l'est plus pendant son cours, le circuit unique du remplacement repart.
-- Prouve, avec des instants fixes (p_maintenant) et le delai de la production (60 s) :
--   passage de 3 s ; sortie de 61 s ; retour pendant la pre-alerte ; deuxieme sortie (cycle 3) ; remplacant pris ;
--   titulaire qui revient apres ; identite en double ; seance non tenue malgre une entree de 5 s ; aucune pre-alerte
--   hors des heures de cours.
-- H15 (18/12/2026) : personne n'a de push qui marche dans ce scenario ; les alertes et l'incident de la direction partent
-- donc aussi par courriel de repli (scenarios_h15_repli.sql prouve le cas du push qui marche).
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
-- Les seances commencent toutes au meme instant D (il y a dix minutes) ; t('3 minutes') = D + 3 min.
CREATE FUNCTION pg_temp.t(p_decalage text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at + p_decalage::interval FROM public.sessions
                    WHERE id = 'b2b20000-0000-0000-0000-000000000201' $$;
CREATE FUNCTION pg_temp.ev(p_seance text, p_qui text, p_type text, p_decalage text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  VALUES (p_seance::uuid, p_qui::uuid, p_type::public.session_event_type, pg_temp.t(p_decalage), 'livekit_webhook') $$;
CREATE FUNCTION pg_temp.passe(p_decalage text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT private.remplacement_auto_passer(pg_temp.t(p_decalage)) $$;
CREATE FUNCTION pg_temp.prep(p_seance text, p_evenement text, p_cycle integer) RETURNS boolean
LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                  WHERE p.session_id = p_seance::uuid AND p.evenement = p_evenement AND p.cycle = p_cycle) $$;
CREATE FUNCTION pg_temp.cycle(p_seance text) RETURNS integer
LANGUAGE sql AS $$ SELECT private.remplacement_cycle(p_seance::uuid)::integer $$;
CREATE FUNCTION pg_temp.notif(p_qui text, p_evenement text, p_seance text) RETURNS SETOF jsonb
LANGUAGE sql AS $$
  SELECT n.params FROM public.notifications n
   WHERE n.destinataire = p_qui::uuid AND n.evenement = p_evenement AND n.params->>'session_id' = p_seance $$;
CREATE FUNCTION pg_temp.en_tant_que(p_qui text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_qui, true);
  PERFORM set_config('test.uid', p_qui, true);
  PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
  PERFORM set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;

-- Les reglages de la production (17/12/2026). Le delai de sortie est celui de la production (60 s) ; le reste est lu.
UPDATE public.app_config SET value = '60'::jsonb WHERE key = 'salle.sorties.delai_secondes';
SELECT pg_temp.vrai(
  public.app_config_int('salle.sorties.delai_secondes', 30) = 60
  AND private.remplacement_reglage('remplacement.avertissement_minutes') = 3
  AND private.remplacement_reglage('remplacement.perte_acces_minutes') = 8
  AND private.remplacement_reglage('remplacement.alerte_direction_minutes') = 3
  AND private.remplacement_reglage('remplacement.seance_non_tenue_minutes') = 30,
  'reglages : delai 60 s, avertissement 3, perte 8, alerte direction 3, non tenue 30');

-- TA, TB, TC, TE titulaires ; R1, R2 enseignants de l'equipe ; P tuteur, S eleve de la classe C, S2 eleve de la classe A ;
-- ADM la direction.
INSERT INTO auth.users (id, email) VALUES
 ('b2b20000-0000-0000-0000-000000000001','h2-ta@test.invalid'), ('b2b20000-0000-0000-0000-000000000002','h2-tb@test.invalid'),
 ('b2b20000-0000-0000-0000-000000000003','h2-tc@test.invalid'), ('b2b20000-0000-0000-0000-000000000004','h2-te@test.invalid'),
 ('b2b20000-0000-0000-0000-000000000009','h2-r1@test.invalid'), ('b2b20000-0000-0000-0000-000000000008','h2-r2@test.invalid'),
 ('b2b20000-0000-0000-0000-000000000011','h2-p@test.invalid'), ('b2b20000-0000-0000-0000-000000000012','h2-s@test.invalid'),
 ('b2b20000-0000-0000-0000-000000000013','h2-adm@test.invalid'), ('b2b20000-0000-0000-0000-000000000014','h2-s2@test.invalid');
INSERT INTO public.households (id, timezone) VALUES ('b2b20000-0000-0000-0000-000000000301','Europe/Paris');
INSERT INTO public.profiles
 (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
 ('b2b20000-0000-0000-0000-000000000001','H2-TA','teacher',NULL,'Titulaire','A','provisional_active','male'),
 ('b2b20000-0000-0000-0000-000000000002','H2-TB','teacher',NULL,'Titulaire','B','provisional_active','male'),
 ('b2b20000-0000-0000-0000-000000000003','H2-TC','teacher',NULL,'Titulaire','C','provisional_active','male'),
 ('b2b20000-0000-0000-0000-000000000004','H2-TE','teacher',NULL,'Titulaire','E','provisional_active','male'),
 ('b2b20000-0000-0000-0000-000000000009','H2-R1','teacher',NULL,'Equipe','Un','provisional_active','male'),
 ('b2b20000-0000-0000-0000-000000000008','H2-R2','teacher',NULL,'Equipe','Deux','provisional_active','male'),
 ('b2b20000-0000-0000-0000-000000000011','H2-P','guardian','b2b20000-0000-0000-0000-000000000301','Tuteur','P','active','female'),
 ('b2b20000-0000-0000-0000-000000000012','H2-S','student','b2b20000-0000-0000-0000-000000000301','Eleve','S','active','male'),
 ('b2b20000-0000-0000-0000-000000000014','H2-S2','student','b2b20000-0000-0000-0000-000000000301','Eleve','Deux','active','male'),
 ('b2b20000-0000-0000-0000-000000000013','H2-ADM','admin',NULL,'Direction','H2','active','female');
UPDATE public.households SET primary_guardian_id = 'b2b20000-0000-0000-0000-000000000011'
 WHERE id = 'b2b20000-0000-0000-0000-000000000301';
INSERT INTO public.teacher_profiles (profile_id, kyc_status)
SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE 'b2b20000-%' AND role = 'teacher';
DO $fixture_contrats$
DECLARE v_teacher record; v_teacher_version text; v_notice_version text;
BEGIN
 SELECT version INTO v_teacher_version FROM public.contract_texts WHERE contract_kind='teacher_nda' AND locale='fr' AND is_current;
 SELECT version INTO v_notice_version FROM public.contract_required_versions WHERE contract_kind='recording_and_control_notice';
 FOR v_teacher IN SELECT id FROM public.profiles WHERE role='teacher' AND account_status='provisional_active'
                    AND id::text LIKE 'b2b20000-%' LOOP
  PERFORM set_config('request.jwt.claim.sub',v_teacher.id::text,true); PERFORM set_config('test.uid',v_teacher.id::text,true);
  PERFORM set_config('request.jwt.claims','{"app_metadata":{"role":"teacher"}}',true); PERFORM set_config('test.jwt','{"app_metadata":{"role":"teacher"}}',true);
  PERFORM public.signer_contrat(v_teacher_version,'Fixture enseignant');
  INSERT INTO public.contract_acceptances(profile_id,contract_kind,version) VALUES(v_teacher.id,'recording_and_control_notice',v_notice_version) ON CONFLICT DO NOTHING;
  INSERT INTO public.contract_acceptances(profile_id,contract_kind,version)
  VALUES (v_teacher.id,'teacher_conduct_code',public.code_conduite_version_requise())
  ON CONFLICT(profile_id,contract_kind,version) DO NOTHING;
  UPDATE public.profiles SET account_status='active' WHERE id=v_teacher.id;
 END LOOP;
 PERFORM set_config('request.jwt.claim.sub','',true); PERFORM set_config('request.jwt.claims','',true);
 PERFORM set_config('test.uid','',true); PERFORM set_config('test.jwt','',true);
END
$fixture_contrats$;

INSERT INTO public.groupes
 (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
VALUES
 ('b2b20000-0000-0000-0000-000000000101','b2b20000-0000-0000-0000-000000000001','enfant',5,'H2 classe A',extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int,18,'Europe/Paris','hommes', now() - interval '1 day'),
 ('b2b20000-0000-0000-0000-000000000102','b2b20000-0000-0000-0000-000000000002','enfant',5,'H2 classe B',extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int,18,'Europe/Paris','hommes', now() - interval '1 day'),
 ('b2b20000-0000-0000-0000-000000000103','b2b20000-0000-0000-0000-000000000003','enfant',5,'H2 classe C',extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int,18,'Europe/Paris','hommes', now() - interval '1 day'),
 ('b2b20000-0000-0000-0000-000000000104','b2b20000-0000-0000-0000-000000000004','enfant',5,'H2 classe E',extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int,18,'Europe/Paris','hommes', now() - interval '1 day');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES ('b2b20000-0000-0000-0000-000000000103','b2b20000-0000-0000-0000-000000000012', now() - interval '1 day'),
       ('b2b20000-0000-0000-0000-000000000101','b2b20000-0000-0000-0000-000000000014', now() - interval '1 day');
-- A, B, C : 60 minutes ; E : 12 minutes. Toutes commencent a D = maintenant - 10 min, creees la veille, ouvertes.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
 ('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001', date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned','standard','b2b20000-0000-0000-0000-000000000101'),
 ('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002', date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned','standard','b2b20000-0000-0000-0000-000000000102'),
 ('b2b20000-0000-0000-0000-000000000203','b2b20000-0000-0000-0000-000000000003', date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned','standard','b2b20000-0000-0000-0000-000000000103'),
 ('b2b20000-0000-0000-0000-000000000204','b2b20000-0000-0000-0000-000000000004', date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '2 minutes', 'planned','standard','b2b20000-0000-0000-0000-000000000104');
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id::text LIKE 'b2b20000-0000-0000-0000-0000000002%';
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'b2b20000-0000-0000-0000-0000000002%';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'b2b20000-0000-0000-0000-0000000002%';

-- ---------------------------------------------------------------------------------------------------------------------
-- Hors des heures de cours : la tache minute sort aussitot (aucune seance commencee).
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(NOT private.remplacement_auto_a_faire(pg_temp.t('-1 hour'), 3, 3, 30),
  'hors des heures de cours : remplacement_auto_a_faire rend faux (sortie immediate)');

-- Les connexions de la matinee, telles que le webhook de la video les ecrit.
-- C : le titulaire entre 5 secondes, puis plus rien.
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000203','b2b20000-0000-0000-0000-000000000003','joined','1 minute');
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000203','b2b20000-0000-0000-0000-000000000003','left','1 minute 5 seconds');
-- E : le titulaire fait cours de D+1 a D+9 (la seance finit a D+12).
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000204','b2b20000-0000-0000-0000-000000000004','joined','1 minute');
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000204','b2b20000-0000-0000-0000-000000000004','left','9 minutes');
-- B, identite en double : un second appareil entre a D+2 ; la video remplace la premiere connexion de la meme identite
-- et son webhook ecrit "left" une seconde APRES le "joined" du nouvel appareil. Puis, a D+5, une reconnexion dans la
-- meme seconde ("joined" et "left" au meme server_ts, le "left" ecrit en dernier).
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002','joined','1 minute');
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002','joined','2 minutes');
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002','left','2 minutes 1 second');
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002','joined','5 minutes');
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002','left','5 minutes');

-- ---------------------------------------------------------------------------------------------------------------------
-- D+2 : avant T + avertissement, rien.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.passe('2 minutes');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id::text LIKE 'b2b20000-%'),
  'D+2 (avant T + avertissement) : aucune pre-alerte');

-- ---------------------------------------------------------------------------------------------------------------------
-- Identite en double : le dernier evenement est un "left", l'enseignant est pourtant dans la salle.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT e.event_type FROM public.session_events e
    WHERE e.session_id = 'b2b20000-0000-0000-0000-000000000202' AND e.server_ts <= pg_temp.t('2 minutes 30 seconds')
    ORDER BY e.server_ts DESC, e.id DESC LIMIT 1) = 'left'
  AND private.enseignant_present('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002', pg_temp.t('2 minutes 30 seconds'))
  AND (SELECT c.ouvertes FROM private.enseignant_connexion('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002', pg_temp.t('2 minutes 30 seconds')) c) = 1,
  'identite en double (second appareil, "left" de l''ancien apres le "joined" du nouveau) : present, une connexion ouverte');
SELECT pg_temp.vrai(
  private.enseignant_present('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002', pg_temp.t('7 minutes'))
  AND (SELECT c.ouvertes FROM private.enseignant_connexion('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000002', pg_temp.t('7 minutes')) c) = 1
  AND private.salle_enseignant_present('b2b20000-0000-0000-0000-000000000202'),
  'reconnexion dans la meme seconde ("joined" et "left" au meme instant) : toujours present, deux minutes apres aussi');

-- ---------------------------------------------------------------------------------------------------------------------
-- D+3 : T + avertissement. A (titulaire jamais entre) : cycle 1. C (entre 5 s) : cycle 1. B et E (presents) : rien.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.passe('3 minutes');
SELECT pg_temp.vrai(pg_temp.prep('b2b20000-0000-0000-0000-000000000201','pre_alerte',1)
  AND (SELECT p->>'minutes' FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000001','remplacement_avertissement','b2b20000-0000-0000-0000-000000000201') p
        WHERE p->>'cycle' = '1') = '5',
  'A, D+3 : pre-alerte du cycle 1 ; le titulaire est averti (5 minutes pour entrer)');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000009','remplacement_pre_alerte','b2b20000-0000-0000-0000-000000000201') p WHERE p->>'cycle' = '1')
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000008','remplacement_pre_alerte','b2b20000-0000-0000-0000-000000000201') p WHERE p->>'cycle' = '1')
  AND NOT EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000001','remplacement_pre_alerte','b2b20000-0000-0000-0000-000000000201')),
  'A, D+3 : pre-alerte a l''equipe, jamais au titulaire');
SELECT pg_temp.vrai(pg_temp.prep('b2b20000-0000-0000-0000-000000000203','pre_alerte',1),
  'C, D+3 : une entree de 5 secondes ne compte pas, pre-alerte du cycle 1');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_preparation
                                 WHERE session_id IN ('b2b20000-0000-0000-0000-000000000202','b2b20000-0000-0000-0000-000000000204')),
  'B (identite en double) et E (present), D+3 : aucune pre-alerte');
-- La direction : A, personne n'est jamais entre, l'alerte d (cloche et push). H15 (18/12/2026, 20261218500000) : la
-- direction de ce scenario n'a pas de push qui marche, l'alerte lui part donc aussi par courriel de repli, un seul
-- (la notification puis l'appel direct qui porte la classe completent la meme ligne).
SELECT pg_temp.vrai(
  (SELECT count(*) FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000013','remplacement_personne_en_salle','b2b20000-0000-0000-0000-000000000201')) = 1
  AND NOT EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000013','remplacement_personne_en_salle','b2b20000-0000-0000-0000-000000000203'))
  AND (SELECT count(*) FROM public.courriels_sortants c WHERE c.modele = 'remplacement_personne_en_salle'
        AND c.donnees->>'session_id' LIKE 'b2b20000-%') = 1
  AND EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'remplacement_personne_en_salle'
               AND c.destinataire_profil = 'b2b20000-0000-0000-0000-000000000013'
               AND c.donnees->>'session_id' = 'b2b20000-0000-0000-0000-000000000201'
               AND (c.donnees->>'repli')::boolean AND c.donnees->>'classe' = 'H2 classe A'),
  'D+3 : direction alertee pour A (une fois ; sans push, un seul courriel de repli avec la classe) ; C, sortie de l''enseignant, est signalee par la sortie');
-- H15 : les enseignants de l'equipe (R1, R2) et les titulaires (A, C), sans push dans ce scenario, recoivent la
-- pre-alerte et l'avertissement par courriel de repli, une ligne par personne et par seance.
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.courriels_sortants c WHERE c.modele = 'remplacement_pre_alerte'
    AND c.donnees->>'session_id' = 'b2b20000-0000-0000-0000-000000000201' AND (c.donnees->>'repli')::boolean
    AND c.destinataire_profil IN ('b2b20000-0000-0000-0000-000000000009','b2b20000-0000-0000-0000-000000000008')) = 2
  AND EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'remplacement_avertissement'
               AND c.destinataire_profil = 'b2b20000-0000-0000-0000-000000000001' AND (c.donnees->>'repli')::boolean
               AND c.donnees->>'session_id' = 'b2b20000-0000-0000-0000-000000000201'),
  'D+3, sans push : R1 et R2 ont la pre-alerte de A par courriel, TA son avertissement');
SELECT private.as_sorties_enseignant(pg_temp.t('3 minutes'));
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.sorties_enseignant_salle x WHERE x.session_id = 'b2b20000-0000-0000-0000-000000000203')
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000013','enseignant_sorti_salle','b2b20000-0000-0000-0000-000000000203')),
  'C, D+3 : la sortie de l''enseignant est signalee a la direction (circuit existant)');

-- ---------------------------------------------------------------------------------------------------------------------
-- A : le titulaire entre a D+4. Entrer quelques secondes ne ferme pas le cycle ; rester le delai le ferme.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001','joined','4 minutes');
SELECT pg_temp.passe('4 minutes 30 seconds');
SELECT pg_temp.vrai(NOT pg_temp.prep('b2b20000-0000-0000-0000-000000000201','remplacement_inutile',1),
  'A, D+4:30 : entre depuis 30 s, le cycle 1 reste ouvert (une entree breve ne ferme rien)');
SELECT pg_temp.passe('5 minutes 1 second');
SELECT pg_temp.vrai(pg_temp.prep('b2b20000-0000-0000-0000-000000000201','remplacement_inutile',1)
  AND pg_temp.cycle('b2b20000-0000-0000-0000-000000000201') = 1,
  'A, D+5:01 : present depuis 61 s, remplacement inutile du cycle 1');

-- ---------------------------------------------------------------------------------------------------------------------
-- Passage de 3 s : le titulaire sort a D+6 et revient a D+6:03. Rien ne change.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001','left','6 minutes');
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001','joined','6 minutes 3 seconds');
SELECT pg_temp.passe('6 minutes 2 seconds');
SELECT pg_temp.vrai(private.enseignant_present('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001', pg_temp.t('6 minutes 2 seconds'))
  AND pg_temp.cycle('b2b20000-0000-0000-0000-000000000201') = 1,
  'passage de 3 s, pendant la sortie : present (delai de grace), aucun cycle nouveau');
SELECT pg_temp.passe('7 minutes');
SELECT private.as_sorties_enseignant(pg_temp.t('7 minutes'));
SELECT pg_temp.vrai(pg_temp.cycle('b2b20000-0000-0000-0000-000000000201') = 1
  AND NOT EXISTS (SELECT 1 FROM public.sorties_enseignant_salle x WHERE x.session_id = 'b2b20000-0000-0000-0000-000000000201'),
  'passage de 3 s, apres : aucun cycle nouveau, aucune sortie signalee');

-- ---------------------------------------------------------------------------------------------------------------------
-- Sortie de 61 s : le titulaire sort a D+8.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001','left','8 minutes');
SELECT pg_temp.passe('8 minutes 59 seconds');
SELECT pg_temp.vrai(pg_temp.cycle('b2b20000-0000-0000-0000-000000000201') = 1,
  'sortie, 59 s apres : encore dans le delai, aucun cycle nouveau');
SELECT pg_temp.passe('9 minutes 1 second');
SELECT pg_temp.vrai(pg_temp.prep('b2b20000-0000-0000-0000-000000000201','pre_alerte',2)
  AND pg_temp.cycle('b2b20000-0000-0000-0000-000000000201') = 2,
  'sortie de 61 s : pre-alerte du cycle 2');
SELECT pg_temp.vrai(
  (SELECT p->>'minutes' FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000001','remplacement_avertissement','b2b20000-0000-0000-0000-000000000201') p
    WHERE p->>'cycle' = '2') = (private.remplacement_reglage('remplacement.perte_acces_minutes')
                                - private.remplacement_reglage('remplacement.avertissement_minutes'))::text
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000009','remplacement_pre_alerte','b2b20000-0000-0000-0000-000000000201') p WHERE p->>'cycle' = '2')
  AND NOT EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000001','remplacement_pre_alerte','b2b20000-0000-0000-0000-000000000201')),
  'sortie de 61 s : le titulaire est averti (perte - avertissement = 5 minutes pour revenir), l''equipe pre-alertee');
SELECT private.as_sorties_enseignant(pg_temp.t('9 minutes 1 second'));
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000013','enseignant_sorti_salle','b2b20000-0000-0000-0000-000000000201'))
  AND (SELECT count(*) FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000013','remplacement_personne_en_salle','b2b20000-0000-0000-0000-000000000201')) = 1,
  'sortie de 61 s : la direction recoit la sortie (existant), pas une seconde alerte "personne en salle"');

-- R1 se declare pret pour le cycle 2.
SELECT pg_temp.en_tant_que('b2b20000-0000-0000-0000-000000000009');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.se_declarer_pret_remplacement('b2b20000-0000-0000-0000-000000000201')->>'etat' = 'retenu',
  'cycle 2 : R1 pret, retenu');
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.remplacements_preparation p
                             WHERE p.session_id = 'b2b20000-0000-0000-0000-000000000201' AND p.evenement = 'pret'
                               AND p.cycle = 2 AND p.enseignant_id = 'b2b20000-0000-0000-0000-000000000009'),
  'cycle 2 : le pret de R1 est ecrit au cycle 2');

-- ---------------------------------------------------------------------------------------------------------------------
-- Retour pendant la pre-alerte : le titulaire revient a D+10.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001','joined','10 minutes');
SELECT pg_temp.passe('10 minutes 30 seconds');
SELECT pg_temp.vrai(NOT pg_temp.prep('b2b20000-0000-0000-0000-000000000201','remplacement_inutile',2),
  'retour, 30 s apres : le cycle 2 reste ouvert');
SELECT pg_temp.passe('11 minutes 1 second');
SELECT pg_temp.vrai(pg_temp.prep('b2b20000-0000-0000-0000-000000000201','remplacement_inutile',2)
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000009','remplacement_inutile','b2b20000-0000-0000-0000-000000000201') p WHERE p->>'cycle' = '2')
  AND NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = 'b2b20000-0000-0000-0000-000000000201')
  AND private.c29_enseignant_effectif_session('b2b20000-0000-0000-0000-000000000201') = 'b2b20000-0000-0000-0000-000000000001',
  'retour pendant la pre-alerte : remplacement inutile du cycle 2, R1 prevenu, le titulaire enseigne');
SELECT pg_temp.en_tant_que('b2b20000-0000-0000-0000-000000000009');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.offres_remplacement()) e
                                 WHERE e->>'seance_id' = 'b2b20000-0000-0000-0000-000000000201'),
  'retour pendant la pre-alerte : l''offre disparait pour R1');
RESET ROLE;
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- E : la fin prevue (D+12) tombe avant toute echeance possible ; et apres la fin, plus rien.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(NOT private.enseignant_present('b2b20000-0000-0000-0000-000000000204','b2b20000-0000-0000-0000-000000000004', pg_temp.t('11 minutes 1 second'))
  AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id = 'b2b20000-0000-0000-0000-000000000204'),
  'E, D+11 : titulaire sorti depuis 2 minutes, mais l''echeance tomberait apres la fin prevue : aucune pre-alerte');

-- ---------------------------------------------------------------------------------------------------------------------
-- Deuxieme sortie : le titulaire sort a D+12. Cycle 3.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001','left','12 minutes');
SELECT pg_temp.passe('12 minutes 30 seconds');
SELECT pg_temp.vrai(pg_temp.cycle('b2b20000-0000-0000-0000-000000000201') = 2
  AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id = 'b2b20000-0000-0000-0000-000000000204'),
  'D+12:30 : deuxieme sortie encore dans le delai ; E finie, toujours aucune pre-alerte');
SELECT pg_temp.passe('13 minutes 1 second');
SELECT pg_temp.vrai(pg_temp.prep('b2b20000-0000-0000-0000-000000000201','pre_alerte',3)
  AND pg_temp.cycle('b2b20000-0000-0000-0000-000000000201') = 3
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000001','remplacement_avertissement','b2b20000-0000-0000-0000-000000000201') p WHERE p->>'cycle' = '3')
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000008','remplacement_pre_alerte','b2b20000-0000-0000-0000-000000000201') p WHERE p->>'cycle' = '3'),
  'deuxieme sortie : cycle 3, titulaire averti, equipe pre-alertee');
SELECT pg_temp.en_tant_que('b2b20000-0000-0000-0000-000000000009');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(public.offres_remplacement()) e
                             WHERE e->>'seance_id' = 'b2b20000-0000-0000-0000-000000000201' AND e->>'etat' = 'preparation'),
  'cycle 3 : le pret de R1 au cycle 2 ne se reporte pas, l''offre est neuve (preparation)');
-- Le meme collegue se redit pret au cycle suivant (cle des candidats avec le cycle).
SELECT pg_temp.vrai(public.se_declarer_pret_remplacement('b2b20000-0000-0000-0000-000000000201')->>'etat' = 'retenu',
  'cycle 3 : R1, deja pret au cycle 2, se redit pret : retenu');
RESET ROLE;
SELECT pg_temp.en_tant_que('b2b20000-0000-0000-0000-000000000008');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.se_declarer_pret_remplacement('b2b20000-0000-0000-0000-000000000201')->>'etat' = 'dejaRetenu',
  'cycle 3 : R2 arrive apres R1 : dejaRetenu');
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai((SELECT count(*) FROM private.remplacements_prets_candidats c
                      WHERE c.session_id = 'b2b20000-0000-0000-0000-000000000201'
                        AND c.enseignant_id = 'b2b20000-0000-0000-0000-000000000009') = 2,
  'cycle 3 : R1 a une candidature par cycle (2 et 3), aucune ecrasee');

-- ---------------------------------------------------------------------------------------------------------------------
-- Remplacant pris a l'echeance du cycle 3 : pre-alerte (D+13:01) + (perte - avertissement) = D+18:01.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.passe('18 minutes');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = 'b2b20000-0000-0000-0000-000000000201'),
  'cycle 3, D+18:00 : avant l''echeance, rien');
SELECT pg_temp.passe('18 minutes 1 second');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_seance r
           WHERE r.session_id = 'b2b20000-0000-0000-0000-000000000201' AND r.evenement = 'absence_declaree'
             AND r.origine = 'auto' AND r.acteur_id = 'b2b20000-0000-0000-0000-000000000001')
  AND EXISTS (SELECT 1 FROM public.remplacements_seance r
               WHERE r.session_id = 'b2b20000-0000-0000-0000-000000000201' AND r.evenement = 'remplacement_pris'
                 AND r.enseignant_remplacant_id = 'b2b20000-0000-0000-0000-000000000009')
  AND private.c29_enseignant_effectif_session('b2b20000-0000-0000-0000-000000000201') = 'b2b20000-0000-0000-0000-000000000009',
  'cycle 3, D+18:01 : absence automatique, R1 prend le cours et devient l''enseignant de la seance (paie comprise)');
-- H18 (18/12/2026) : un fait, une phrase. L'absence automatique (prise dans le meme instant) ne dit plus « l'enseignant
-- manque » ; « personne n'est pret » ne l'a dit qu'une fois par seance, a l'echeance d'un cycle precedent.
SELECT pg_temp.vrai(
  (SELECT count(*) FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000014','titulaire_en_retard','b2b20000-0000-0000-0000-000000000201')) <= 1
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000014','remplacant_arrive','b2b20000-0000-0000-0000-000000000201'))
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000011','remplacant_arrive','b2b20000-0000-0000-0000-000000000201')),
  'cycle 3, D+18:01 : l''eleve de la classe et son tuteur lisent qu''un remplacant arrive ; « l''enseignant manque » au plus une fois (H18)');

-- R1 entre ; le titulaire qui revient apres est refuse, avec la phrase vraie.
DO $jeton$
BEGIN
  IF public.autoriser_jeton_video('b2b20000-0000-0000-0000-000000000201', 'b2b20000-0000-0000-0000-000000000009', 'wss://a', 'wss://b')->>'role' <> 'teacher' THEN
    RAISE EXCEPTION 'ROUGE : R1 (pris) n''a pas son jeton enseignant';
  END IF;
  BEGIN
    PERFORM public.autoriser_jeton_video('b2b20000-0000-0000-0000-000000000201', 'b2b20000-0000-0000-0000-000000000001', 'wss://a', 'wss://b');
    RAISE EXCEPTION 'ROUGE : le titulaire a recu un jeton apres l''entree du remplacant';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'OK titulaire qui revient apres : pas de jeton';
END;
$jeton$;
SELECT pg_temp.ev('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000009','joined','18 minutes 30 seconds');
SELECT pg_temp.vrai(public.motif_refus_salle('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000001')->>'motif' = 'remplacant_entre',
  'titulaire qui revient apres : le motif lu est "remplacant_entre" (un remplacant a pris votre cours)');
SELECT pg_temp.passe('20 minutes');
SELECT pg_temp.vrai(pg_temp.cycle('b2b20000-0000-0000-0000-000000000201') = 3,
  'remplacant en classe : aucun cycle nouveau');

-- ---------------------------------------------------------------------------------------------------------------------
-- T + 30 : seance non tenue. C (entree de 5 s) est reportee ; A (R2 en classe), B et E (tenues) ne le sont pas.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.passe('30 minutes');
SELECT pg_temp.vrai(
  (SELECT status FROM public.sessions WHERE id = 'b2b20000-0000-0000-0000-000000000203') = 'teacher_absent'
  AND EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = 'b2b20000-0000-0000-0000-000000000203'),
  'C, T+30 : seance non tenue malgre une entree de 5 s, reportee (teacher_absent)');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000012','seance_reportee','b2b20000-0000-0000-0000-000000000203'))
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000011','seance_reportee','b2b20000-0000-0000-0000-000000000203'))
  AND EXISTS (SELECT 1 FROM pg_temp.notif('b2b20000-0000-0000-0000-000000000013','seance_reportee','b2b20000-0000-0000-0000-000000000203') p
               WHERE p->>'portee' = 'direction')
  AND (SELECT count(*) FROM public.courriels_sortants c WHERE c.modele = 'seance_reportee_direction'
        AND c.donnees->>'session_id' LIKE 'b2b20000-%') = 1
  AND EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'seance_reportee_direction'
               AND c.destinataire_profil = 'b2b20000-0000-0000-0000-000000000013' AND (c.donnees->>'repli')::boolean
               AND c.donnees->>'session_id' = 'b2b20000-0000-0000-0000-000000000203'),
  'C, T+30 : eleve et tuteur prevenus ; la direction dans l''application (cloche et push) et, sans push, un courriel de repli (H15)');
SELECT pg_temp.vrai(public.motif_refus_salle('b2b20000-0000-0000-0000-000000000203','b2b20000-0000-0000-0000-000000000003')->>'motif' = 'seance_reportee',
  'C : le titulaire lit "seance reportee"');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.seances_reportees r
               WHERE r.session_id IN ('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000202',
                                      'b2b20000-0000-0000-0000-000000000204'))
  AND (SELECT bool_and(status = 'in_progress') FROM public.sessions
        WHERE id IN ('b2b20000-0000-0000-0000-000000000201','b2b20000-0000-0000-0000-000000000202',
                     'b2b20000-0000-0000-0000-000000000204')),
  'T+30 : A (remplacant en classe), B (identite en double) et E (8 minutes sur 12) sont tenues');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id = 'b2b20000-0000-0000-0000-000000000202')
  AND NOT EXISTS (SELECT 1 FROM public.sorties_enseignant_salle x WHERE x.session_id = 'b2b20000-0000-0000-0000-000000000202'),
  'B, identite en double : ni pre-alerte ni sortie signalee de toute la seance');

-- Droits : les lectures nouvelles ne s'appellent que depuis le serveur.
SELECT pg_temp.vrai(
  NOT has_function_privilege('authenticated', 'private.enseignant_present(uuid, uuid, timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.enseignant_present(uuid, uuid, timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.enseignant_connexion(uuid, uuid, timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.snt_seance_tenue(uuid, timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.remplacement_auto_passer(timestamptz)', 'EXECUTE'),
  'droits : presence et passage prives');

ROLLBACK;
