-- CHANGER-DE-CLASSE (20261226402600) : un eleve passe dans une classe d'un autre horaire, en un geste.
-- A rejouer sur une base NEUVE (donnees inventees, annulees a la fin).
\o /dev/null
BEGIN;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('cd000000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.vrai(p_ok boolean, p_l text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_ok IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_l; END IF;
  RAISE NOTICE 'OK %', p_l;
END $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v text := json_build_object('app_metadata', json_build_object('role', p_role))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', p_id::text, true); PERFORM set_config('test.uid', p_id::text, true);
  PERFORM set_config('request.jwt.claims', v, true); PERFORM set_config('test.jwt', v, true);
END $$;
CREATE FUNCTION pg_temp.passer(p_e text, p_s text, p_c text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT public.transferer_eleve(pg_temp.u(p_e), pg_temp.u(p_s), pg_temp.u(p_c), 'cd-' || p_e || p_s || p_c) $$;

INSERT INTO auth.users(id, email) SELECT pg_temp.u(x), 'cd-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','d1','e1','e2','e3']) x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'America/New_York'), (pg_temp.u('f3'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'),'CD-ADM-1','admin',NULL,'Direction','Essai','active','female'),
 (pg_temp.u('b1'),'CD-ENS-1','teacher',NULL,'Ibrahim','Exemple','provisional_active','male'),
 (pg_temp.u('b2'),'CD-ENS-2','teacher',NULL,'Yusuf','Fictif','provisional_active','male'),
 (pg_temp.u('d1'),'CD-TUT-1','guardian',pg_temp.u('f1'),'Amina','Foyer','active','female'),
 (pg_temp.u('e1'),'CD-ELV-1','student',pg_temp.u('f1'),'Adam','Foyer','active','male'),
 (pg_temp.u('e2'),'CD-ELV-2','student',pg_temp.u('f1'),'Bilel','Foyer','active','male'),
 (pg_temp.u('e3'),'CD-ELV-3','student',pg_temp.u('f3'),'Karim','Adulte','active','male');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) VALUES
 (pg_temp.u('e1'),'minor','child'), (pg_temp.u('e2'),'minor','child'), (pg_temp.u('e3'),'autonomous','standard');
UPDATE public.profiles SET photo_storage_key = 'photos/fixture.jpg' WHERE role = 'student';
INSERT INTO public.teacher_profiles(profile_id, kyc_status, languages, timezone_iana) VALUES
 (pg_temp.u('b1'),'approved','{francais}','Europe/Paris'), (pg_temp.u('b2'),'approved','{francais}','Europe/Paris');
-- C1 lundi 18 h ; C2 jeudi 19 h, autre niveau ; C3 jeudi sans enseignant ; C4 adultes ; C5 adultes, autre jour ; C6 pleine ;
-- C7 cours individuel ; C8 la classe du frere.
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, etat, genre_public, niveau, format) VALUES
 (pg_temp.u('c1'),pg_temp.u('b1'),'enfant',5,'Al-Fajr',1,18,'Europe/Paris','active','hommes','debut_lettres','groupe'),
 (pg_temp.u('c2'),pg_temp.u('b2'),'enfant',5,'Ad-Duha',4,19,'Europe/Paris','active','hommes','lecture_lente','groupe'),
 (pg_temp.u('c3'),NULL,'enfant',5,'Al-Asr',5,17,'Europe/Paris','en_attente_enseignant','hommes',NULL,'groupe'),
 (pg_temp.u('c4'),pg_temp.u('b1'),'adulte',6,'Al-Qalam',2,20,'Europe/Paris','active','hommes',NULL,'groupe'),
 (pg_temp.u('c5'),pg_temp.u('b2'),'adulte',6,'Ar-Rahman',3,20,'Europe/Paris','active','hommes',NULL,'groupe'),
 (pg_temp.u('c6'),pg_temp.u('b2'),'enfant',1,'An-Nur',6,10,'Europe/Paris','active','hommes',NULL,'groupe'),
 (pg_temp.u('c8'),pg_temp.u('b1'),'enfant',5,'Al-Mulk',6,15,'Europe/Paris','active','hommes',NULL,'groupe');
INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES
 (pg_temp.u('c1'),pg_temp.u('e1')), (pg_temp.u('c8'),pg_temp.u('e2')), (pg_temp.u('c4'),pg_temp.u('e3'));
SET CONSTRAINTS ALL IMMEDIATE;
SET CONSTRAINTS ALL DEFERRED;
CREATE TEMP TABLE avant AS SELECT (SELECT count(*) FROM public.factures_mensuelles) AS factures,
  (SELECT coalesce(sum(total_mineur), 0) FROM public.factures_mensuelles WHERE statut <> 'annulee') AS total;
SELECT set_config('test.depart', now()::text, true);

SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.passer('e1','c1','c4') ->> 'motif' = 'type_incompatible', 'un enfant ne passe pas dans une classe d''adultes');
SELECT pg_temp.vrai(pg_temp.passer('e1','c1','c8') ->> 'motif' = 'fratrie_meme_classe', 'ni dans la classe de son frere');
UPDATE public.groupes SET seuil_max = 1 WHERE id = pg_temp.u('c6');
SELECT pg_temp.vrai(pg_temp.passer('e1','c1','c2') ->> 'statut' = 'fait', 'un autre jour, une autre heure, un autre niveau : fait, en un geste');
SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.vrai((SELECT array_agg(groupe_id) = ARRAY[pg_temp.u('c2')] FROM public.groupe_membres
                      WHERE student_id = pg_temp.u('e1') AND left_at IS NULL), 'une seule classe, la nouvelle');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.session_participants p JOIN public.sessions s ON s.id = p.session_id
               WHERE p.profile_id = pg_temp.u('e1') AND p.deleted_at IS NULL AND s.groupe_id = pg_temp.u('c1') AND s.started_at > now())
  AND EXISTS (SELECT 1 FROM public.session_participants p JOIN public.sessions s ON s.id = p.session_id
               WHERE p.profile_id = pg_temp.u('e1') AND p.deleted_at IS NULL AND s.groupe_id = pg_temp.u('c2') AND s.started_at > now()),
  'les cours a venir suivent : plus aucun dans l''ancienne classe, ceux de la nouvelle');
SELECT pg_temp.vrai((SELECT count(*) = 1 AND bool_and((params ->> 'horaire_change')::boolean AND params ->> 'portee' = 'foyer'
    AND params ->> 'classe' = 'Ad-Duha' AND params -> 'eleves' = '["Adam"]'::jsonb AND params ->> 'fuseau' = 'America/New_York'
    AND params ->> 'prochaine_local' = (SELECT to_char(min(started_at) AT TIME ZONE 'America/New_York', 'YYYY-MM-DD"T"HH24:MI:SS')
          FROM public.sessions WHERE groupe_id = pg_temp.u('c2') AND status = 'planned' AND started_at > now())
    AND destination = '/tuteur/classes/' || pg_temp.u('c2'))
  FROM public.notifications WHERE destinataire = pg_temp.u('d1') AND evenement = 'classe_changee'),
  'la famille lit la nouvelle classe et le prochain cours, a son heure ; l''avis ouvre la classe');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('d1') AND params ->> 'groupe_id' = pg_temp.u('c1')::text
    AND evenement = 'eleve_retire'), 'un seul avis a la famille, jamais « retire » puis « inscrit »');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('b1') AND evenement = 'eleve_retire' AND params ->> 'groupe_id' = pg_temp.u('c1')::text)
  AND (EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('b2') AND evenement = 'eleve_inscrit' AND params ->> 'groupe_id' = pg_temp.u('c2')::text)
       OR NOT private.classe_ouverte_et_ancienne(pg_temp.u('c2'))),
  'les deux enseignants le savent');
SELECT pg_temp.vrai(pg_temp.passer('e1','c2','c3') ->> 'statut' = 'fait', 'vers une classe sans enseignant : fait');
SELECT pg_temp.vrai((SELECT destination = '/tuteur' AND NOT params ? 'prochaine_local' FROM public.notifications
        WHERE destinataire = pg_temp.u('d1') AND evenement = 'classe_changee' AND params ->> 'classe' = 'Al-Asr'),
  'vers une classe sans enseignant : aucun prochain cours promis, l''accueil s''ouvre');
SELECT pg_temp.vrai(pg_temp.passer('e3','c4','c5') ->> 'statut' = 'fait', 'un eleve adulte change de jour : fait');
SELECT pg_temp.vrai((SELECT destination = '/eleve' AND params ->> 'portee' = 'soi' AND NOT params ? 'eleves' FROM public.notifications
        WHERE destinataire = pg_temp.u('e3') AND evenement = 'classe_changee'),
  'l''eleve adulte recoit son avis a lui');
SELECT pg_temp.vrai((SELECT a.factures = (SELECT count(*) FROM public.factures_mensuelles)
    AND a.total = (SELECT coalesce(sum(total_mineur), 0) FROM public.factures_mensuelles WHERE statut <> 'annulee') FROM avant a),
  'aucune facture creee ni changee');
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, etat, genre_public, format)
VALUES (pg_temp.u('c7'),pg_temp.u('b1'),'adulte',1,'Cours individuel',7,9,'Europe/Paris','active','hommes','individuel');
SELECT pg_temp.vrai(pg_temp.passer('e3','c5','c7') ->> 'motif' = 'format_different', 'un cours individuel n''a pas le meme prix : refuse');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
DO $$ BEGIN
  PERFORM pg_temp.passer('e3','c5','c4');
  RAISE EXCEPTION 'ROUGE : un enseignant a pu deplacer un eleve';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'OK un enseignant ne deplace personne'; END $$;
ROLLBACK;
