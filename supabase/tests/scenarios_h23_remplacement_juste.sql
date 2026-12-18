-- H23 (20261220300000) : l'alerte de remplacement ne va qu'a qui peut remplacer, et le remplacant voit sa classe.
-- Prouve :
--   A. la proposition (cloche, push) d'une absence declaree par le titulaire va a l'enseignant libre a l'heure de la
--      seance, jamais au titulaire, jamais a un enseignant qui donne son propre cours a cette heure, jamais a un
--      enseignant deja remplacant d'une autre seance a cette heure ; elle porte l'heure de la seance chez lui ;
--   B. la liste « Remplacements » dit la meme chose (une seule verite) ;
--   C. le geste refuse l'enseignant occupe et le titulaire, comme avant ;
--   D. le choix ne retient jamais un enseignant qui a accepte puis est devenu occupe (pas de double seance) ; l'enseignant
--      libre prend la seance ; « le remplacement est attribue » ne va qu'a qui avait recu la proposition, avec l'heure ;
--      toutes les propositions de la seance sont closes, celle du remplacant comprise ;
--   E. la pre-alerte : le choix du pret ne retient pas un enseignant occupe ;
--   F. une absence declaree pour une seance sans eleve qui peut entrer (classe vide, F ; seul eleve a l'acces echu, F2)
--      est ecrite, n'est proposee a personne (aucune
--      notification, rien dans la liste), et le titulaire le lit dans la reponse ;
--   G. le remplacant lit les eleves de la classe tant que sa seance n'est pas finie ; un autre enseignant, non ; le
--      titulaire, toujours ;
--   H. le push porte l'heure de la seance chez la personne ;
--   I. les droits : les fonctions nouvelles fermees aux clients.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK). Sorties « H23 OK ... ».
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H23 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H23 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('b2300000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.messages(p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT (SELECT pg_catalog.count(*)::integer FROM public.notifications n
           WHERE n.params ->> 'session_id' = pg_temp.u(p_seance)::text)
       + (SELECT pg_catalog.count(*)::integer FROM public.courriels_sortants c
           WHERE c.donnees ->> 'session_id' = pg_temp.u(p_seance)::text) $$;
CREATE FUNCTION pg_temp.debut_chez(p_seance text, p_fuseau text) RETURNS text
LANGUAGE sql AS $$
  SELECT pg_catalog.to_char(s.started_at AT TIME ZONE p_fuseau, 'YYYY-MM-DD"T"HH24:MI:SS')
    FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.qui(p text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_id text := pg_temp.u(p)::text;
  v_jwt text := '{"app_metadata":{"role":"teacher"}}';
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
-- Le message d'erreur d'un appel, ou NULL s'il passe.
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLERRM;
END $$;
-- Les offres que l'enseignant lit, par seance.
CREATE FUNCTION pg_temp.offre(p_qui text, p_seance text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui);
  SET LOCAL ROLE authenticated;
  v := public.offres_remplacement();
  RESET ROLE;
  RETURN (SELECT e ->> 'etat' FROM pg_catalog.jsonb_array_elements(v) e
           WHERE e ->> 'seance_id' = pg_temp.u(p_seance)::text);
END $$;
-- Les eleves que l'enseignant lit dans la classe.
CREATE FUNCTION pg_temp.eleves(p_qui text, p_classe text) RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE v integer;
BEGIN
  PERFORM pg_temp.qui(p_qui);
  SET LOCAL ROLE authenticated;
  SELECT pg_catalog.count(*)::integer INTO v FROM public.mon_groupe_detail(pg_temp.u(p_classe));
  RESET ROLE;
  RETURN v;
END $$;
-- Un geste d'enseignant, sous son role de client.
CREATE FUNCTION pg_temp.geste(p_qui text, p_sql text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui);
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO v;
  RESET ROLE;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.geste_refuse(p_qui text, p_sql text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui(p_qui);
  SET LOCAL ROLE authenticated;
  v := pg_temp.refus(p_sql);
  RESET ROLE;
  RETURN v;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.u(text), pg_temp.refus(text) TO authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Fixture. Enseignants (tous des hommes, classes d'hommes : le rang ne joue pas) :
--   1 titulaire de K1 (un eleve qui peut entrer), 2 titulaire de K2 (aucun eleve), 3 titulaire de K3 (un eleve),
--   4 titulaire de K4 (un eleve, pre-alerte), 5 « O » titulaire de K5 (sa propre seance a l'heure de S1),
--   6 « L » libre (La Mecque), 7 « F » libre (Paris), 8 « P » remplacant de S3 a l'heure de S1.
-- Seances, toutes dans deux jours a 16:00 UTC, une heure, sauf S6 (passee) :
--   S1 (K1), S2 (K2, sans eleve), S3 (K3, prise par P), S4 (K4, pre-alerte), S5 (K5, le cours de O),
--   S6 (K3, il y a deux jours, prise par F).
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'h23-' || x || '@test.invalid'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5','6','7','8','21','22','31','32','41','42','71','72']) AS x;
INSERT INTO public.households (id, timezone)
SELECT pg_temp.u(x), 'Europe/Paris' FROM pg_catalog.unnest(ARRAY['901','903','904','907']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(v.column1), 'H23-' || v.column1, v.column2::public.app_role,
       CASE WHEN v.column3 IS NULL THEN NULL ELSE pg_temp.u(v.column3) END,
       v.column4, v.column1, v.column5::public.account_status, 'male'::public.gender
  FROM (VALUES
    ('1', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('2', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('3', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('4', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('5', 'teacher', NULL, 'Occupe', 'provisional_active'),
    ('6', 'teacher', NULL, 'Libre', 'provisional_active'),
    ('7', 'teacher', NULL, 'Libre', 'provisional_active'),
    ('8', 'teacher', NULL, 'Pris', 'provisional_active'),
    ('21', 'guardian', '901', 'Tuteur', 'active'),
    ('22', 'student', '901', 'Eleve', 'active'),
    ('31', 'guardian', '903', 'Tuteur', 'active'),
    ('32', 'student', '903', 'Eleve', 'active'),
    ('41', 'guardian', '904', 'Tuteur', 'active'),
    ('42', 'student', '904', 'Eleve', 'active'),
    ('71', 'guardian', '907', 'Tuteur', 'active'),
    ('72', 'student', '907', 'Eleve', 'active')) AS v;
UPDATE public.households h SET primary_guardian_id = pg_temp.u(v.column2)
  FROM (VALUES ('901', '21'), ('903', '31'), ('904', '41'), ('907', '71')) AS v
 WHERE h.id = pg_temp.u(v.column1);
INSERT INTO public.student_profiles (profile_id)
SELECT id FROM public.profiles WHERE id::text LIKE 'b2300000-%' AND role = 'student';
INSERT INTO public.teacher_profiles (profile_id, kyc_status, timezone_iana)
SELECT id, 'approved', CASE WHEN id = pg_temp.u('7') THEN 'Europe/Paris' ELSE 'Asia/Riyadh' END
  FROM public.profiles WHERE id::text LIKE 'b2300000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND id::text LIKE 'b2300000-%' LOOP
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

-- Le jour des classes est dans cinq jours a 18 h (Paris) : les seances que leur creation genere ne chevauchent jamais
-- les seances du scenario, posees dans deux jours.
INSERT INTO public.groupes
  (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u('10' || x), pg_temp.u(x), 'enfant', 5, 'H23 classe ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '5 days')::int, 18, 'Europe/Paris', 'hommes',
       now() - interval '1 day'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5']) AS x;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u(v.column1), pg_temp.u(v.column2), now() - interval '1 day'
  FROM (VALUES ('101', '22'), ('103', '32'), ('104', '42')) AS v;
CREATE TEMP TABLE heure AS
  SELECT pg_catalog.date_trunc('day', now()) + interval '2 days 16 hours' AS debut;
GRANT SELECT ON heure TO authenticated;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
SELECT pg_temp.u('20' || x), pg_temp.u(x), (SELECT debut FROM heure), (SELECT debut FROM heure) + interval '1 hour',
       'planned', 'child', pg_temp.u('10' || x), now() - interval '1 day'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5']) AS x;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
VALUES (pg_temp.u('206'), pg_temp.u('3'), now() - interval '2 days', now() - interval '2 days' + interval '1 hour',
        'planned', 'child', pg_temp.u('103'), now() - interval '3 days');
-- K7 (titulaire 4) : son seul eleve a un acces echu ; S7, dans deux jours a 19:00 UTC, ne chevauche pas S4.
INSERT INTO public.groupes
  (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
VALUES (pg_temp.u('107'), pg_temp.u('4'), 'enfant', 5, 'H23 classe 7',
        extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '5 days')::int, 20, 'Europe/Paris', 'hommes',
        now() - interval '1 day');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.u('107'), pg_temp.u('72'), now() - interval '1 day');
UPDATE public.profiles SET access_until = now() - interval '1 day' WHERE id = pg_temp.u('72');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
VALUES (pg_temp.u('207'), pg_temp.u('4'), (SELECT debut FROM heure) + interval '3 hours',
        (SELECT debut FROM heure) + interval '4 hours', 'planned', 'child', pg_temp.u('107'), now() - interval '1 day');
-- S3 : son titulaire est absent, P l'a prise (P est donc occupe a l'heure de S1). S6 (passee) : F l'avait prise.
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine, cree_le)
VALUES (pg_temp.u('203'), 'absence_declaree', pg_temp.u('3'), NULL, pg_temp.u('3'), gen_random_uuid(), 'auto',
        now() - interval '2 minutes'),
       (pg_temp.u('203'), 'remplacement_pris', pg_temp.u('3'), pg_temp.u('8'), pg_temp.u('8'), gen_random_uuid(), 'auto',
        now() - interval '1 minute'),
       (pg_temp.u('206'), 'absence_declaree', pg_temp.u('3'), NULL, pg_temp.u('3'), gen_random_uuid(), 'auto',
        now() - interval '3 days'),
       (pg_temp.u('206'), 'remplacement_pris', pg_temp.u('3'), pg_temp.u('7'), pg_temp.u('7'), gen_random_uuid(), 'auto',
        now() - interval '3 days' + interval '1 minute');
-- L et F recoivent les push (un appareil chacun).
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
VALUES (pg_temp.u('6'), 'https://fcm.googleapis.com/fcm/send/h23-l', pg_catalog.repeat('B', 87), 'authentifiantH23L'),
       (pg_temp.u('7'), 'https://fcm.googleapis.com/fcm/send/h23-f', pg_catalog.repeat('B', 87), 'authentifiantH23F');

SELECT pg_temp.vrai(
  private.remplacant_libre_a_l_heure(pg_temp.u('201'), pg_temp.u('6'))
  AND private.remplacant_libre_a_l_heure(pg_temp.u('201'), pg_temp.u('7'))
  AND NOT private.remplacant_libre_a_l_heure(pg_temp.u('201'), pg_temp.u('5'))
  AND NOT private.remplacant_libre_a_l_heure(pg_temp.u('201'), pg_temp.u('8'))
  AND private.remplacant_eligible_sans_genre(pg_temp.u('201'), pg_temp.u('5'))
  AND private.remplacant_eligible_sans_genre(pg_temp.u('201'), pg_temp.u('8')),
  'fixture : L et F libres a l''heure de S1 ; O (son propre cours) et P (remplacant de S3) occupes, tous eligibles');
SELECT pg_temp.vrai(
  private.seance_sans_eleve(pg_temp.u('201')) IS NULL AND private.seance_sans_eleve(pg_temp.u('202')) = 'aucun_eleve',
  'fixture : S1 a un eleve qui peut entrer, S2 aucun eleve');
SELECT pg_temp.vrai(private.seance_sans_eleve(pg_temp.u('207')) = 'acces_suspendu',
  'fixture : S7, son seul eleve ne peut pas entrer (acces echu)');

-- ---------------------------------------------------------------------------------------------------------------------
-- A. Le titulaire de K1 declare son absence : la proposition va a L et F, jamais a O, P ni au titulaire.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TEMP TABLE declaration_1 AS
  SELECT pg_temp.geste('1', $q$SELECT public.declarer_absence_seance('b2300000-0000-0000-0000-000000000201',
                                                                    'b2300000-0000-0000-0000-000000000301')$q$) AS r;
SELECT pg_temp.personne();
SELECT pg_temp.vrai((SELECT r ->> 'etat' = 'absence_declaree' AND (r ->> 'sansEleve')::boolean IS FALSE
                       FROM declaration_1),
  'A. la reponse au titulaire : absence declaree, la seance a un eleve (sansEleve faux)');
SELECT pg_temp.vrai(
  pg_temp.n('6', 'remplacement_propose', '201') = 1 AND pg_temp.n('7', 'remplacement_propose', '201') = 1,
  'A. L et F, libres a l''heure de la seance, recoivent la proposition, une fois');
SELECT pg_temp.vrai(pg_temp.n('5', 'remplacement_propose', '201') = 0,
  'A. O, qui donne son propre cours a cette heure, ne la recoit pas');
SELECT pg_temp.vrai(pg_temp.n('8', 'remplacement_propose', '201') = 0,
  'A. P, deja remplacant d''une autre seance a cette heure, ne la recoit pas');
SELECT pg_temp.vrai(pg_temp.n('1', 'remplacement_propose', '201') = 0,
  'A. le titulaire ne recoit jamais la proposition de sa propre absence');
SELECT pg_temp.vrai(
  (SELECT n.params ->> 'debut_local' = pg_temp.debut_chez('201', 'Asia/Riyadh')
          AND pg_catalog.substr(n.params ->> 'debut_local', 12, 5) = '19:00'
     FROM public.notifications n
    WHERE n.destinataire = pg_temp.u('6') AND n.evenement = 'remplacement_propose')
  AND (SELECT n.params ->> 'debut_local' = pg_temp.debut_chez('201', 'Europe/Paris')
         FROM public.notifications n
        WHERE n.destinataire = pg_temp.u('7') AND n.evenement = 'remplacement_propose'),
  'A. la proposition porte le jour et l''heure de la seance chez chacun (L : 19:00 a La Mecque ; F : Paris)');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.courriels_sortants c
               WHERE c.donnees ->> 'session_id' = pg_temp.u('201')::text
                 AND c.destinataire_profil IN (pg_temp.u('5'), pg_temp.u('6'), pg_temp.u('7'), pg_temp.u('8'))),
  'A. aucun courriel a L ni a F (leur push marche : arbitrage du 17/12), ni a O ni a P');
-- Le titulaire de K3 est libre a l'heure de S1 (P donne S3 a sa place) : la proposition lui va, et, sans push, son
-- repli par courriel (H15) la porte avec l'heure de la seance chez lui.
SELECT pg_temp.vrai(
  pg_temp.n('3', 'remplacement_propose', '201') = 1
  AND (SELECT c.donnees ->> 'debut_local' = pg_temp.debut_chez('201', 'Asia/Riyadh')
         FROM public.courriels_sortants c
        WHERE c.modele = 'remplacement_propose' AND c.destinataire_profil = pg_temp.u('3')
          AND c.donnees ->> 'session_id' = pg_temp.u('201')::text),
  'A. le titulaire de K3, remplace a cette heure et donc libre, la recoit ; son courriel de repli porte l''heure');

-- ---------------------------------------------------------------------------------------------------------------------
-- B. La liste « Remplacements » : la meme verite.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  pg_temp.offre('6', '201') = 'ouverte' AND pg_temp.offre('7', '201') = 'ouverte'
  AND pg_temp.offre('5', '201') IS NULL AND pg_temp.offre('8', '201') IS NULL AND pg_temp.offre('1', '201') IS NULL,
  'B. S1 ouverte pour L et F ; absente pour O, P et le titulaire');
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- C. Le geste refuse l'occupe et le titulaire (inchange).
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  pg_temp.geste_refuse('5', $q$SELECT public.prendre_remplacement('b2300000-0000-0000-0000-000000000201',
                                                                   'b2300000-0000-0000-0000-000000000305')$q$)
    LIKE '%RemplacantOccupe%',
  'C. O ne peut pas prendre S1 : occupe a cette heure');
SELECT pg_temp.vrai(
  pg_temp.geste_refuse('1', $q$SELECT public.prendre_remplacement('b2300000-0000-0000-0000-000000000201',
                                                                   'b2300000-0000-0000-0000-000000000306')$q$)
    LIKE '%RemplacantIncompatible%',
  'C. le titulaire ne peut pas prendre sa propre absence');
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- D. P avait accepte S1 avant de prendre S3 (acceptation ancienne, meilleur rang) : le choix ne le retient pas.
--    L accepte et prend la seance.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO private.remplacements_acceptations (absence_id, session_id, enseignant_id, rang, cle_idempotence, recu_le)
SELECT r.id, r.session_id, pg_temp.u('8'), 1, gen_random_uuid(), now() - interval '1 minute'
  FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('201') AND r.evenement = 'absence_declaree';
SELECT pg_temp.vrai(
  (SELECT o.meilleur IS NULL FROM public.remplacements_seance r
     CROSS JOIN LATERAL private.remplacement_ordre_absence(r.id) o
    WHERE r.session_id = pg_temp.u('201') AND r.evenement = 'absence_declaree'),
  'D. l''acceptation de P, devenu occupe, ne compte pas dans l''ordre');
CREATE TEMP TABLE prise_l AS
  SELECT pg_temp.geste('6', $q$SELECT public.prendre_remplacement('b2300000-0000-0000-0000-000000000201',
                                                                  'b2300000-0000-0000-0000-000000000307')$q$) AS r;
SELECT pg_temp.personne();
SELECT pg_temp.vrai((SELECT r ->> 'etat' = 'acceptee' FROM prise_l),
  'D. L prend S1 (avant ce lot, P l''aurait eue a la meme heure que S3)');
SELECT pg_temp.vrai(
  private.c29_enseignant_effectif_session(pg_temp.u('201')) = pg_temp.u('6')
  AND private.c29_enseignant_effectif_session(pg_temp.u('203')) = pg_temp.u('8'),
  'D. L enseigne S1, P enseigne S3 : personne n''a deux seances a la meme heure');
SELECT pg_temp.vrai(
  pg_temp.n('7', 'remplacement_pris', '201') = 1
  AND (SELECT n.params ->> 'debut_local' = pg_temp.debut_chez('201', 'Europe/Paris')
         FROM public.notifications n
        WHERE n.destinataire = pg_temp.u('7') AND n.evenement = 'remplacement_pris'
          AND n.params ->> 'session_id' = pg_temp.u('201')::text),
  'D. F, qui avait recu la proposition, lit que le remplacement est attribue, avec l''heure chez lui');
SELECT pg_temp.vrai(
  pg_temp.n('5', 'remplacement_pris', '201') = 0 AND pg_temp.n('8', 'remplacement_pris', '201') = 0
  AND pg_temp.n('1', 'remplacement_pris', '201') = 0 AND pg_temp.n('6', 'remplacement_pris', '201') = 0,
  'D. O et P (jamais proposes), le titulaire et L (qui l''a prise lui-meme) ne recoivent pas la phrase de l''equipe');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.notifications n
               WHERE n.evenement = 'remplacement_propose' AND n.params ->> 'session_id' = pg_temp.u('201')::text
                 AND n.geste_requis AND n.geste_fait_le IS NULL),
  'D. toutes les propositions de S1 sont closes, celle de L comprise');
SELECT pg_temp.vrai(pg_temp.offre('6', '201') = 'prise_par_moi' AND pg_temp.offre('7', '201') = 'prise_par_un_collegue',
  'D. la liste : prise par L, prise par un collegue pour F');
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- E. La pre-alerte de S4 (meme heure) : P s'etait dit pret le premier, au meilleur rang ; il est occupe. Le choix du
--    pret retient F.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.remplacements_preparation (session_id, evenement, enseignant_id, cycle)
VALUES (pg_temp.u('204'), 'pre_alerte', NULL, 1);
INSERT INTO private.remplacements_prets_candidats (session_id, enseignant_id, rang, recu_le, cycle)
VALUES (pg_temp.u('204'), pg_temp.u('8'), 1, now() - interval '2 minutes', 1),
       (pg_temp.u('204'), pg_temp.u('7'), 2, now() - interval '1 minute', 1);
SELECT pg_temp.vrai(private.remplacement_choisir_pret(pg_temp.u('204')) = pg_temp.u('7'),
  'E. le pret retenu pour S4 est F, libre ; jamais P, occupe a cette heure');

-- ---------------------------------------------------------------------------------------------------------------------
-- F. Le titulaire de K2 (aucun eleve) declare son absence : elle est ecrite, proposee a personne.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TEMP TABLE declaration_2 AS
  SELECT pg_temp.geste('2', $q$SELECT public.declarer_absence_seance('b2300000-0000-0000-0000-000000000202',
                                                                    'b2300000-0000-0000-0000-000000000302')$q$) AS r;
SELECT pg_temp.personne();
SELECT pg_temp.vrai((SELECT r ->> 'etat' = 'absence_declaree' AND (r ->> 'sansEleve')::boolean FROM declaration_2),
  'F. la reponse au titulaire : absence declaree, aucun eleve ne peut entrer (sansEleve vrai)');
SELECT pg_temp.vrai(
  (SELECT pg_catalog.count(*) = 1 FROM public.remplacements_seance r
    WHERE r.session_id = pg_temp.u('202') AND r.evenement = 'absence_declaree'
      AND r.enseignant_titulaire_id = pg_temp.u('2') AND r.acteur_id = pg_temp.u('2') AND r.cree_le IS NOT NULL),
  'F. l''absence est ecrite sur la seance : qui, quoi, depuis quand');
SELECT pg_temp.vrai(pg_temp.messages('202') = 0,
  'F. personne n''est prevenu : aucune notification, aucun courriel');
SELECT pg_temp.vrai(pg_temp.offre('6', '202') IS NULL AND pg_temp.offre('7', '202') IS NULL
                    AND pg_temp.offre('5', '202') IS NULL,
  'F. la seance n''apparait dans la liste de personne');
SELECT pg_temp.personne();
SELECT pg_temp.vrai(NOT private.remplacement_proposable(pg_temp.u('202'), pg_temp.u('7'))
                    AND private.remplacement_candidat(pg_temp.u('202'), pg_temp.u('7')),
  'F. F est candidat (libre, eligible), mais rien n''est proposable : la seance n''a aucun eleve');

-- F2. K7 : son seul eleve ne peut pas entrer. L'absence du titulaire n'est annoncee a personne : ni a l'equipe, ni a la
--     famille de l'eleve (« l'enseignant est absent »), ni a la direction.
CREATE TEMP TABLE declaration_7 AS
  SELECT pg_temp.geste('4', $q$SELECT public.declarer_absence_seance('b2300000-0000-0000-0000-000000000207',
                                                                    'b2300000-0000-0000-0000-000000000307')$q$) AS r;
SELECT pg_temp.personne();
SELECT pg_temp.vrai((SELECT r ->> 'etat' = 'absence_declaree' AND (r ->> 'sansEleve')::boolean FROM declaration_7),
  'F2. la reponse au titulaire : aucun eleve ne peut entrer (sansEleve vrai)');
SELECT pg_temp.vrai(pg_temp.messages('207') = 0
                    AND NOT EXISTS (SELECT 1 FROM public.notifications n
                                     WHERE n.destinataire IN (pg_temp.u('71'), pg_temp.u('72'))
                                       AND n.evenement <> 'eleve_inscrit'),
  'F2. ni l''equipe, ni la famille, ni la direction ne sont prevenues');
SELECT pg_temp.vrai(pg_temp.offre('6', '207') IS NULL AND pg_temp.offre('7', '207') IS NULL,
  'F2. la seance n''apparait dans la liste de personne');
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- G. La classe du remplacant.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.eleves('6', '101') = 1,
  'G. L, remplacant de S1 (a venir), lit l''eleve de K1');
SELECT pg_temp.vrai(pg_temp.eleves('7', '101') = 0 AND pg_temp.eleves('5', '101') = 0,
  'G. F (prise par un collegue) et O (un autre enseignant) ne lisent rien de K1');
SELECT pg_temp.vrai(pg_temp.eleves('1', '101') = 1,
  'G. le titulaire lit toujours sa classe');
SELECT pg_temp.vrai(pg_temp.eleves('8', '103') = 1 AND pg_temp.eleves('7', '103') = 0,
  'G. K3 : P (remplacant de S3, a venir) la lit ; F, remplacant de S6 deja finie, plus');
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- H. Le push porte l'heure chez la personne.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TEMP TABLE lot_push AS SELECT public.push_reserver(100) AS r;
SELECT pg_temp.vrai(
  (SELECT pg_catalog.bool_and(e ->> 'debut_local' = pg_temp.debut_chez('201',
           CASE WHEN e ->> 'id' IN (SELECT s.id::text FROM public.push_sortants s WHERE s.destinataire = pg_temp.u('7'))
                THEN 'Europe/Paris' ELSE 'Asia/Riyadh' END))
          AND pg_catalog.count(*) = 3
     FROM lot_push, pg_catalog.jsonb_array_elements(r) e
    WHERE e ->> 'evenement' IN ('remplacement_propose', 'remplacement_pris')
      AND e ->> 'id' IN (SELECT s.id::text FROM public.push_sortants s
                          JOIN public.notifications n ON n.id = s.notification_id
                         WHERE n.params ->> 'session_id' = pg_temp.u('201')::text)),
  'H. les trois push de S1 (deux propositions, l''attribution a F) portent l''heure de la seance chez la personne');

-- ---------------------------------------------------------------------------------------------------------------------
-- I. Les droits.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  NOT has_function_privilege('authenticated', 'private.remplacement_proposable(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.remplacement_proposable(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.remplacant_de_la_classe(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.remplacement_ordre_absence(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.remplacement_clore_propositions(text)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.seance_debut_local(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.mon_groupe_detail(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.push_reserver(integer)', 'EXECUTE'),
  'I. les fonctions nouvelles sont fermees aux clients ; la liste des eleves fermee a anon ; la file des push au '
  'serveur seul');

ROLLBACK;
