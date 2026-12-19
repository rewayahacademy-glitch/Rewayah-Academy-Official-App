-- H25 (20261220700000) : les defauts du remplacement laisses par H23.
-- Prouve :
--   A. l'heure de La Mecque : vraie pour l'enseignant sans fuseau ou au fuseau illisible, fausse pour qui a enregistre
--      un fuseau (La Mecque compris) ;
--   B. la proposition porte heure_mecque pour qui n'a pas de fuseau, jamais pour les autres ; son courriel de repli aussi ;
--   C. le remplacant retenu par le serveur (seance a venir) lit le jour et l'heure de la seance chez lui, et La Mecque
--      faute de fuseau ; son courriel de repli aussi ; « maintenant » (seance commencee) reste sans date ; l'equipe lit
--      « le remplacement est attribue » avec l'heure, comme avant ;
--   D. le push rend heure_mecque au travailleur ;
--   E. « J'accepte » refuse une seance ou aucun eleve ne peut entrer (aucun eleve ; seul eleve a l'acces echu) et
--      n'ecrit rien ; une seance avec un eleve se prend comme avant ;
--   F. la journee de l'enseignant relit l'etat de l'absence : rien avant, « enregistree », « sans_eleve »,
--      « remplacant_confirme » ; rien pour le remplacant ; rien pour une seance annulee ;
--   G. avant le geste : ma_seance_sans_eleve dit la verite au titulaire, et a lui seul ;
--   H. les droits.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK). Sorties « H25 OK ... ».
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H25 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H25 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('b2500000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
-- La notification de la personne pour la seance (la plus recente).
CREATE FUNCTION pg_temp.notif(p_qui text, p_evenement text, p_seance text) RETURNS jsonb
LANGUAGE sql AS $$
  SELECT n.params FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text
   ORDER BY n.cree_le DESC LIMIT 1 $$;
CREATE FUNCTION pg_temp.courriel(p_qui text, p_modele text, p_seance text) RETURNS jsonb
LANGUAGE sql AS $$
  SELECT c.donnees FROM public.courriels_sortants c
   WHERE c.destinataire_profil = pg_temp.u(p_qui) AND c.modele = p_modele
     AND c.donnees ->> 'session_id' = pg_temp.u(p_seance)::text
   ORDER BY c.cree_le DESC LIMIT 1 $$;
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
CREATE FUNCTION pg_temp.refus(p_sql text) RETURNS text
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLERRM;
END $$;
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
-- L'etat de l'absence que la journee de l'enseignant lit pour une seance ; « absente » si la ligne n'y est pas.
CREATE FUNCTION pg_temp.journee(p_qui text, p_seance text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v text; v_trouvee boolean;
BEGIN
  PERFORM pg_temp.qui(p_qui);
  SET LOCAL ROLE authenticated;
  SELECT true, coalesce(j.absence_etat, 'rien') INTO v_trouvee, v
    FROM public.mes_seances_enseignant_v j WHERE j.session_id = pg_temp.u(p_seance);
  RESET ROLE;
  RETURN CASE WHEN v_trouvee THEN v ELSE 'absente' END;
END $$;
-- Ce que le titulaire (ou un autre) lit avant le geste.
CREATE FUNCTION pg_temp.avant_geste(p_qui text, p_seance text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE v boolean;
BEGIN
  PERFORM pg_temp.qui(p_qui);
  SET LOCAL ROLE authenticated;
  v := public.ma_seance_sans_eleve(pg_temp.u(p_seance));
  RESET ROLE;
  RETURN coalesce(v::text, 'null');
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.u(text), pg_temp.refus(text) TO authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Fixture. Enseignants (hommes, classes d'hommes) :
--   1 titulaire de K1 (un eleve), Paris ; 2 titulaire de K2 (aucun eleve) ; 3 titulaire de K3 (un eleve, acces echu) ;
--   4 titulaire de K4 (un eleve, seance commencee) ; 5 titulaire de K5 (un eleve, seance annulee) ;
--   6 « L » sans fuseau (vide), sans appareil (courriel de repli) ; 7 « F » Paris, un appareil ;
--   8 « R » La Mecque enregistree, sans appareil ; 9 « X » fuseau illisible, un appareil.
-- Seances S1, S2, S3, S5 dans deux jours a 16:00 UTC (19:00 a La Mecque, 17:00 a Paris), une heure ; S4 commencee il y
-- a dix minutes. Les classes se tiennent dans cinq jours : les seances que leur creation genere ne chevauchent rien.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'h25-' || x || '@test.invalid'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5','6','7','8','9','11','12','31','32','41','42','51','52']) AS x;
INSERT INTO public.households (id, timezone)
SELECT pg_temp.u(x), 'Europe/Paris' FROM pg_catalog.unnest(ARRAY['901','903','904','905']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(v.column1), 'H25-' || v.column1, v.column2::public.app_role,
       CASE WHEN v.column3 IS NULL THEN NULL ELSE pg_temp.u(v.column3) END,
       v.column4, v.column1, v.column5::public.account_status, 'male'::public.gender
  FROM (VALUES
    ('1', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('2', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('3', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('4', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('5', 'teacher', NULL, 'Titulaire', 'provisional_active'),
    ('6', 'teacher', NULL, 'SansFuseau', 'provisional_active'),
    ('7', 'teacher', NULL, 'Paris', 'provisional_active'),
    ('8', 'teacher', NULL, 'Mecque', 'provisional_active'),
    ('9', 'teacher', NULL, 'Illisible', 'provisional_active'),
    ('11', 'guardian', '901', 'Tuteur', 'active'),
    ('12', 'student', '901', 'Eleve', 'active'),
    ('31', 'guardian', '903', 'Tuteur', 'active'),
    ('32', 'student', '903', 'Eleve', 'active'),
    ('41', 'guardian', '904', 'Tuteur', 'active'),
    ('42', 'student', '904', 'Eleve', 'active'),
    ('51', 'guardian', '905', 'Tuteur', 'active'),
    ('52', 'student', '905', 'Eleve', 'active')) AS v;
UPDATE public.households h SET primary_guardian_id = pg_temp.u(v.column2)
  FROM (VALUES ('901', '11'), ('903', '31'), ('904', '41'), ('905', '51')) AS v
 WHERE h.id = pg_temp.u(v.column1);
INSERT INTO public.student_profiles (profile_id)
SELECT id FROM public.profiles WHERE id::text LIKE 'b2500000-%' AND role = 'student';
INSERT INTO public.teacher_profiles (profile_id, kyc_status, timezone_iana)
SELECT id, 'approved',
       CASE id WHEN pg_temp.u('6') THEN '' WHEN pg_temp.u('8') THEN 'Asia/Riyadh' WHEN pg_temp.u('9') THEN 'Pas/UnFuseau'
               ELSE 'Europe/Paris' END
  FROM public.profiles WHERE id::text LIKE 'b2500000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND id::text LIKE 'b2500000-%' LOOP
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
SELECT pg_temp.u('10' || x), pg_temp.u(x), 'enfant', 5, 'H25 classe ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '5 days')::int, 18, 'Europe/Paris', 'hommes',
       now() - interval '1 day'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5']) AS x;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u(v.column1), pg_temp.u(v.column2), now() - interval '1 day'
  FROM (VALUES ('101', '12'), ('103', '32'), ('104', '42'), ('105', '52')) AS v;
UPDATE public.profiles SET access_until = now() - interval '1 day' WHERE id = pg_temp.u('32');
CREATE TEMP TABLE heure AS
  SELECT pg_catalog.date_trunc('day', now()) + interval '2 days 16 hours' AS debut;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
SELECT pg_temp.u('20' || x), pg_temp.u(x), (SELECT debut FROM heure), (SELECT debut FROM heure) + interval '1 hour',
       'planned', 'child', pg_temp.u('10' || x), now() - interval '1 day'
  FROM pg_catalog.unnest(ARRAY['1','2','3','5']) AS x;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
VALUES (pg_temp.u('204'), pg_temp.u('4'), now() - interval '10 minutes', now() + interval '50 minutes',
        'planned', 'child', pg_temp.u('104'), now() - interval '1 day');
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
VALUES (pg_temp.u('7'), 'https://fcm.googleapis.com/fcm/send/h25-f', pg_catalog.repeat('B', 87), 'authentifiantH25F'),
       (pg_temp.u('9'), 'https://fcm.googleapis.com/fcm/send/h25-x', pg_catalog.repeat('B', 87), 'authentifiantH25X');

SELECT pg_temp.vrai(
  private.seance_sans_eleve(pg_temp.u('201')) IS NULL AND private.seance_sans_eleve(pg_temp.u('202')) = 'aucun_eleve'
  AND private.seance_sans_eleve(pg_temp.u('203')) = 'acces_suspendu' AND private.seance_sans_eleve(pg_temp.u('205')) IS NULL,
  'fixture : S1 et S5 ont un eleve qui peut entrer ; S2 aucun eleve ; S3 son seul eleve a l''acces echu');

-- ---------------------------------------------------------------------------------------------------------------------
-- A. L'heure de La Mecque, faute de fuseau.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  private.enseignant_heure_mecque(pg_temp.u('6')) AND private.enseignant_heure_mecque(pg_temp.u('9'))
  AND private.enseignant_heure_mecque(pg_temp.u('11'))
  AND NOT private.enseignant_heure_mecque(pg_temp.u('7')) AND NOT private.enseignant_heure_mecque(pg_temp.u('8')),
  'A. La Mecque faute de fuseau : vrai au fuseau vide (L), illisible (X) ou sans fiche d''enseignant ; faux a Paris (F) '
  'et pour qui a enregistre La Mecque (R)');

-- ---------------------------------------------------------------------------------------------------------------------
-- F (avant). Rien d'ecrit : la journee du titulaire ne dit rien.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.journee('1', '201') = 'rien' AND pg_temp.journee('2', '202') = 'rien',
  'F. avant toute declaration, la journee du titulaire ne porte aucun etat d''absence');
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- G. Avant le geste : ce que le titulaire lit, et lui seul.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  pg_temp.avant_geste('1', '201') = 'false' AND pg_temp.avant_geste('2', '202') = 'true'
  AND pg_temp.avant_geste('3', '203') = 'true',
  'G. le titulaire lit, avant de declarer, si un eleve peut entrer : S1 oui ; S2 (aucun eleve) et S3 (acces echu) non');
SELECT pg_temp.vrai(
  pg_temp.avant_geste('7', '202') = 'null' AND pg_temp.avant_geste('1', '202') = 'null'
  AND pg_temp.avant_geste('2', '999') = 'null',
  'G. un autre enseignant ne lit rien de la seance d''un collegue ; une seance inconnue ne dit rien');
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  (SELECT public.ma_seance_sans_eleve(pg_temp.u('202'))) IS NULL,
  'G. sans personne connectee (le serveur lui-meme), la fonction ne dit rien');

-- ---------------------------------------------------------------------------------------------------------------------
-- B. Le titulaire de K1 declare son absence : la proposition porte heure_mecque pour L et X seulement.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.geste('1', $q$SELECT public.declarer_absence_seance('b2500000-0000-0000-0000-000000000201',
                                                                  'b2500000-0000-0000-0000-000000000301')$q$);
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  pg_temp.notif('6', 'remplacement_propose', '201') @> '{"heure_mecque": true}'
  AND pg_temp.notif('6', 'remplacement_propose', '201') ->> 'debut_local' = pg_temp.debut_chez('201', 'Asia/Riyadh')
  AND pg_temp.notif('9', 'remplacement_propose', '201') @> '{"heure_mecque": true}',
  'B. L (sans fuseau) et X (fuseau illisible) lisent l''heure de La Mecque, et la proposition le dit');
SELECT pg_temp.vrai(
  NOT (pg_temp.notif('7', 'remplacement_propose', '201') ? 'heure_mecque')
  AND pg_temp.notif('7', 'remplacement_propose', '201') ->> 'debut_local' = pg_temp.debut_chez('201', 'Europe/Paris')
  AND NOT (pg_temp.notif('8', 'remplacement_propose', '201') ? 'heure_mecque')
  AND pg_temp.notif('8', 'remplacement_propose', '201') ->> 'debut_local' = pg_temp.debut_chez('201', 'Asia/Riyadh'),
  'B. F (Paris) et R (La Mecque enregistree) lisent leur heure, sans mention de La Mecque faute de fuseau');
SELECT pg_temp.vrai(
  pg_temp.courriel('6', 'remplacement_propose', '201') @> '{"heure_mecque": true}'
  AND pg_temp.courriel('6', 'remplacement_propose', '201') ->> 'debut_local' = pg_temp.debut_chez('201', 'Asia/Riyadh'),
  'B. le courriel de repli de L (sans appareil) porte l''heure et La Mecque');
SELECT pg_temp.vrai(pg_temp.journee('1', '201') = 'enregistree',
  'F. la journee du titulaire relit « absence enregistree » (S1, un eleve)');
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- E. « J'accepte » sur une seance sans eleve.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.geste('2', $q$SELECT public.declarer_absence_seance('b2500000-0000-0000-0000-000000000202',
                                                                  'b2500000-0000-0000-0000-000000000302')$q$);
SELECT pg_temp.geste('3', $q$SELECT public.declarer_absence_seance('b2500000-0000-0000-0000-000000000203',
                                                                  'b2500000-0000-0000-0000-000000000303')$q$);
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  pg_temp.geste_refuse('7', $q$SELECT public.prendre_remplacement('b2500000-0000-0000-0000-000000000202',
                                                                   'b2500000-0000-0000-0000-000000000312')$q$)
    LIKE '%RemplacementSansEleve%'
  AND pg_temp.geste_refuse('7', $q$SELECT public.prendre_remplacement('b2500000-0000-0000-0000-000000000203',
                                                                       'b2500000-0000-0000-0000-000000000313')$q$)
    LIKE '%RemplacementSansEleve%',
  'E. F ne peut pas prendre S2 (aucun eleve) ni S3 (seul eleve a l''acces echu) : refus nomme');
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM private.remplacements_acceptations a
               WHERE a.session_id IN (pg_temp.u('202'), pg_temp.u('203')))
  AND (SELECT pg_catalog.count(*) = 1 FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('202'))
  AND (SELECT pg_catalog.count(*) = 1 FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('203')),
  'E. le refus n''ecrit rien : ni acceptation, ni remplacement');
SELECT pg_temp.vrai(pg_temp.journee('2', '202') = 'sans_eleve' AND pg_temp.journee('3', '203') = 'sans_eleve',
  'F. la journee du titulaire relit « aucun eleve ne peut entrer » (S2, S3)');
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- C. Le serveur retient L pour S1 (seance a venir) : L lit le jour et l'heure, a La Mecque.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('201'), 'remplacement_pris', pg_temp.u('1'), pg_temp.u('6'), pg_temp.u('6'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai(
  pg_temp.notif('6', 'remplacement_pris', '201') @> '{"portee": "remplacant", "heure_mecque": true}'
  AND pg_temp.notif('6', 'remplacement_pris', '201') ->> 'debut_local' = pg_temp.debut_chez('201', 'Asia/Riyadh'),
  'C. L, retenu par le serveur, lit que la seance lui est confiee, avec le jour et l''heure a La Mecque');
SELECT pg_temp.vrai(
  pg_temp.courriel('6', 'remplacement_pris', '201') @> '{"portee": "remplacant", "heure_mecque": true}'
  AND pg_temp.courriel('6', 'remplacement_pris', '201') ->> 'debut_local' = pg_temp.debut_chez('201', 'Asia/Riyadh'),
  'C. son courriel de repli (sans appareil) porte le jour, l''heure et La Mecque');
SELECT pg_temp.vrai(
  pg_temp.notif('7', 'remplacement_pris', '201') ->> 'debut_local' = pg_temp.debut_chez('201', 'Europe/Paris')
  AND NOT (pg_temp.notif('7', 'remplacement_pris', '201') ? 'portee')
  AND NOT (pg_temp.notif('7', 'remplacement_pris', '201') ? 'heure_mecque')
  AND pg_temp.notif('9', 'remplacement_pris', '201') @> '{"heure_mecque": true}',
  'C. l''equipe proposee lit « le remplacement est attribue » avec l''heure ; X, sans fuseau lisible, a La Mecque');
SELECT pg_temp.vrai(pg_temp.journee('1', '201') = 'remplacant_confirme' AND pg_temp.journee('6', '201') = 'rien',
  'F. le titulaire relit « remplacant confirme » ; le remplacant voit la seance sans etat d''absence');
SELECT pg_temp.personne();

-- La seance commencee (S4) : « maintenant », sans date.
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine,
   cree_le)
VALUES (pg_temp.u('204'), 'absence_declaree', pg_temp.u('4'), NULL, pg_temp.u('4'), gen_random_uuid(), 'auto',
        now() - interval '1 minute');
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('204'), 'remplacement_pris', pg_temp.u('4'), pg_temp.u('9'), pg_temp.u('9'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai(
  pg_temp.notif('9', 'remplacement_pris', '204') = pg_catalog.jsonb_build_object(
    'session_id', pg_temp.u('204'), 'portee', 'remplacant_maintenant'),
  'C. la seance commencee : X lit « entrez maintenant », sans date ni mention de La Mecque');

-- Le remplacant qui prend lui-meme ne recoit rien (son ecran le lui dit), comme avant.
SELECT pg_temp.geste('5', $q$SELECT public.declarer_absence_seance('b2500000-0000-0000-0000-000000000205',
                                                                  'b2500000-0000-0000-0000-000000000305')$q$);
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- D. Le push rend heure_mecque.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TEMP TABLE lot_push AS SELECT public.push_reserver(100) AS r;
SELECT pg_temp.vrai(
  (SELECT pg_catalog.bool_and(
            (e -> 'heure_mecque') = CASE WHEN s.destinataire = pg_temp.u('9') THEN 'true'::jsonb ELSE 'false'::jsonb END)
          AND pg_catalog.count(*) FILTER (WHERE s.destinataire = pg_temp.u('9')) >= 2
          AND pg_catalog.count(*) FILTER (WHERE s.destinataire = pg_temp.u('7')) >= 2
     FROM lot_push, pg_catalog.jsonb_array_elements(r) e
     JOIN public.push_sortants s ON s.id::text = e ->> 'id'
     JOIN public.notifications n ON n.id = s.notification_id
    WHERE n.params ->> 'session_id' IN (pg_temp.u('201')::text, pg_temp.u('204')::text)
      AND n.evenement IN ('remplacement_propose', 'remplacement_pris')
      AND coalesce(n.params ->> 'portee', '') <> 'remplacant_maintenant'),
  'D. le push de X porte heure_mecque vrai, celui de F faux (proposition et attribution de S1)');
SELECT pg_temp.vrai(
  (SELECT pg_catalog.bool_and((e -> 'heure_mecque') = 'false'::jsonb AND e ->> 'debut_local' IS NULL)
     FROM lot_push, pg_catalog.jsonb_array_elements(r) e
     JOIN public.push_sortants s ON s.id::text = e ->> 'id'
     JOIN public.notifications n ON n.id = s.notification_id
    WHERE n.params ->> 'portee' = 'remplacant_maintenant'),
  'D. le push « maintenant » ne porte ni date ni La Mecque');

-- ---------------------------------------------------------------------------------------------------------------------
-- E (suite). Une seance avec un eleve se prend comme avant : F prend S5.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TEMP TABLE prise_f AS
  SELECT pg_temp.geste('7', $q$SELECT public.prendre_remplacement('b2500000-0000-0000-0000-000000000205',
                                                                  'b2500000-0000-0000-0000-000000000315')$q$) AS r;
SELECT pg_temp.personne();
SELECT pg_temp.vrai((SELECT r ->> 'etat' IN ('acceptee', 'enAttente') FROM prise_f),
  'E. F accepte S5 (un eleve) : le geste passe comme avant');

-- ---------------------------------------------------------------------------------------------------------------------
-- F (fin). Une seance annulee ne porte pas d'etat d'absence (son motif le dit).
-- ---------------------------------------------------------------------------------------------------------------------
UPDATE public.sessions SET status = 'canceled' WHERE id = pg_temp.u('203');
SELECT pg_temp.vrai(pg_temp.journee('3', '203') = 'rien',
  'F. S3 annulee : la journee ne porte plus d''etat d''absence');
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  (SELECT pg_catalog.count(*) = 0 FROM public.mes_seances_enseignant_v),
  'F. sans personne connectee, la vue ne rend rien');

-- ---------------------------------------------------------------------------------------------------------------------
-- H. Les droits : la vue se lit par l'equipe (agent_ro) sans erreur ; les fonctions closes aux clients.
-- ---------------------------------------------------------------------------------------------------------------------
SET LOCAL ROLE agent_ro;
-- La colonne nommee, sinon le planificateur ne calcule pas absence_etat et ne verifie pas le droit sur sa fonction.
SELECT pg_temp.vrai((SELECT pg_catalog.count(j.absence_etat) >= 0 FROM public.mes_seances_enseignant_v j),
  'H. agent_ro lit la vue, absence_etat compris, sans erreur de droit');
RESET ROLE;
SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'public.ma_seance_sans_eleve(uuid)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.ma_seance_sans_eleve(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.enseignant_heure_mecque(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.enseignant_heure_mecque(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('agent_ro', 'private.enseignant_heure_mecque(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.seance_sans_eleve(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.prendre_remplacement(uuid,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.push_reserver(integer)', 'EXECUTE')
  AND NOT has_table_privilege('anon', 'public.mes_seances_enseignant_v', 'SELECT'),
  'H. ma_seance_sans_eleve ouverte aux connectes seulement ; l''heure de La Mecque et la regle closes aux clients ; '
  'la file des push au serveur seul ; la vue fermee a anon');

ROLLBACK;
