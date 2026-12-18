-- ABSENCE-PERIODE (11/12/2026, migration 20261211295000) : ligne A3 du guide de l'enseignant (partie 6).
--   L'enseignant annonce une absence du jour de depart au jour de retour ; chaque seance de ses Classes dans
--   la periode entre dans le circuit de remplacement existant (absence_declaree), 48 heures avant elle ;
--   il peut ecourter, ou annuler avant le depart ; au premier cours d'une Classe apres la date de retour, si
--   le circuit ordinaire constate son absence, la direction est prevenue que la Classe est a confier.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
\o /dev/null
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
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b9500000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.message(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLERRM;
END $$;
-- Le jour J+d a 10:00 a Paris.
CREATE FUNCTION pg_temp.jour(p_d integer) RETURNS date LANGUAGE sql AS
  $$ SELECT (now() AT TIME ZONE 'Europe/Paris')::date + p_d $$;
CREATE FUNCTION pg_temp.a(p_d integer) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT (pg_temp.jour(p_d)::timestamp + interval '10 hours') AT TIME ZONE 'Europe/Paris' $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.u(text),
  pg_temp.message(text), pg_temp.jour(integer), pg_temp.a(integer) TO authenticated, anon;

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'abp-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','b3','e1']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
-- Khadija est active (elle recoit l'alerte) : la garde des signatures n'est pas l'objet de ce scenario.
ALTER TABLE public.profiles DISABLE TRIGGER profiles_guard_teacher_activation_signatures;
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN pg_temp.u('f1') END,
       x.prenom, 'ABP', (CASE WHEN x.role = 'teacher' AND x.id <> 'b2' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       x.genre::public.gender
  FROM (VALUES
   ('a1','ABP-ADM-01','admin','Yusuf','male'),
   ('b1','ABP-ENS-01','teacher','Maryam','female'),
   ('b2','ABP-ENS-02','teacher','Khadija','female'),
   ('b3','ABP-ENS-03','teacher','Bilal','male'),
   ('e1','ABP-ELV-01','student','Nour','female')) AS x(id, mat, role, prenom, genre);
ALTER TABLE public.profiles ENABLE TRIGGER profiles_guard_teacher_activation_signatures;
INSERT INTO public.teacher_profiles (profile_id, kyc_status, timezone_iana) VALUES
  (pg_temp.u('b1'), 'approved', 'Europe/Paris'),
  (pg_temp.u('b2'), 'approved', 'Europe/Paris'),
  (pg_temp.u('b3'), 'approved', 'Europe/Paris');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
VALUES (pg_temp.u('e1'), 'minor'::public.student_type, 'standard'::public.interface_mode);
-- Les seances des Classes sont posees a la main : pas de materialisation automatique ici.
ALTER TABLE public.groupes DISABLE TRIGGER tc_materialiser_apres_creation_groupe;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'An-Nour ABP', 1, 10, 'Europe/Paris'),
 (pg_temp.u('c2'), pg_temp.u('b1'), 'enfant', 6, 'Al-Fajr ABP', 2, 10, 'Europe/Paris'),
 (pg_temp.u('c3'), pg_temp.u('b1'), 'enfant', 6, 'Al-Huda ABP', 3, 10, 'Europe/Paris'),
 (pg_temp.u('c4'), pg_temp.u('b3'), 'enfant', 6, 'Ar-Rahma ABP', 4, 10, 'Europe/Paris');
ALTER TABLE public.groupes ENABLE TRIGGER tc_materialiser_apres_creation_groupe;

-- Maryam, absente de J+3 a J+6 (retour J+6). c1 : J+3, J+4, J+5 dans la periode ; J+6 et J+7 apres.
-- c2 : J+4 dans la periode, J+8 apres. c3 : rien dans la periode, J+9 apres. J+20 : seance hors periode.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id, session_type)
SELECT pg_temp.u(x.id), pg_temp.u(x.ens), pg_temp.a(x.d) + x.h * interval '1 hour',
       pg_temp.a(x.d) + (x.h + 1) * interval '1 hour', 'planned',
       pg_temp.u(x.grp), 'child'
  FROM (VALUES ('11', 'b1', 'c1', 3, 0), ('12', 'b1', 'c1', 4, 0), ('13', 'b1', 'c1', 5, 0),
               ('14', 'b1', 'c1', 6, 0), ('15', 'b1', 'c1', 7, 0),
               ('21', 'b1', 'c2', 4, 4), ('22', 'b1', 'c2', 8, 4),
               ('31', 'b1', 'c3', 9, 0),
               ('16', 'b1', 'c1', 20, 0),
               ('41', 'b3', 'c4', 3, 0), ('42', 'b3', 'c4', 10, 0)) AS x(id, ens, grp, d, h);
-- H23 (18/12/2026) : une seance sans eleve qui peut entrer n'est proposee a personne (H18-BIS, H23). Nour est dans la
-- classe c1, pour que l'alerte de la seance J+3 parte a l'equipe comme avant.
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.u('c1'), pg_temp.u('e1'), now() - interval '1 day');

-- ------------------------------------------------------------------
-- 1. Les reglages bornes
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.message($q$UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'absence_periode.duree_max_jours'$q$) IS NOT NULL
                AND pg_temp.message($q$UPDATE public.app_config SET value = '400'::jsonb WHERE key = 'absence_periode.ouverture_heures'$q$) IS NOT NULL
                AND pg_temp.message($q$UPDATE public.app_config SET value = '"1"'::jsonb WHERE key = 'absence_periode.preavis_jours'$q$) IS NOT NULL,
  'reglages : bornes verifiees (duree 1 a 120, horizon 1 a 336 heures, entier)');
SELECT pg_temp.vrai((SELECT count(*) = 4 FROM public.app_config WHERE key LIKE 'absence_periode.%'),
  'reglages : quatre valeurs posees (preavis, duree, anticipation, horizon)');
-- Horizon d'une heure pendant l'annonce : rien ne s'ouvre a l'annonce, le passage est appele a la main.
UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'absence_periode.ouverture_heures';

-- ------------------------------------------------------------------
-- 2. L'annonce
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('e1'), 'student');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.declarer_absence_periode(pg_temp.jour(3), pg_temp.jour(6), gen_random_uuid())$q$) = 'AbsenceNonAutorisee',
  'annonce : un eleve ne peut pas');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.declarer_absence_periode(pg_temp.jour(3), pg_temp.jour(6), gen_random_uuid())$q$) = 'AbsenceNonAutorisee',
  'annonce : la direction n''annonce pas a la place de l''enseignant');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.declarer_absence_periode(pg_temp.jour(0), pg_temp.jour(2), gen_random_uuid())$q$) = 'AbsencePreavis',
  'annonce : le jour meme est refuse (preavis d''un jour)');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.declarer_absence_periode(pg_temp.jour(3), pg_temp.jour(3), gen_random_uuid())$q$) = 'AbsenceDatesInvalides',
  'annonce : le retour doit suivre le depart');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.declarer_absence_periode(pg_temp.jour(3), pg_temp.jour(34), gen_random_uuid())$q$) = 'AbsenceTropLongue',
  'annonce : plus de 30 jours est refuse');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.declarer_absence_periode(pg_temp.jour(200), pg_temp.jour(202), gen_random_uuid())$q$) = 'AbsenceTropLoin',
  'annonce : plus de 180 jours a l''avance est refuse');

CREATE TEMP TABLE r (k text PRIMARY KEY, j jsonb);
GRANT ALL ON r TO authenticated;
INSERT INTO r VALUES ('decl', public.declarer_absence_periode(pg_temp.jour(3), pg_temp.jour(6), pg_temp.u('99')));
SELECT pg_temp.vrai((SELECT j ->> 'etat' = 'a_venir' AND (j ->> 'seances')::int = 4 AND (j ->> 'ouvertesMaintenant')::int = 0
                       FROM r WHERE k = 'decl'),
  'annonce : periode a venir, quatre seances concernees (c1 x3, c2 x1), rien d''ouvert hors de l''horizon');
SELECT pg_temp.vrai(public.declarer_absence_periode(pg_temp.jour(3), pg_temp.jour(6), pg_temp.u('99')) ->> 'id'
                    = (SELECT j ->> 'id' FROM r WHERE k = 'decl'),
  'annonce : la meme cle rend la meme periode (idempotence)');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.declarer_absence_periode(pg_temp.jour(5), pg_temp.jour(9), gen_random_uuid())$q$) = 'AbsenceChevauchement',
  'annonce : deux periodes qui se chevauchent sont refusees');
SELECT pg_temp.vrai((SELECT jsonb_array_length(j -> 'absences') = 1 AND (j ->> 'preavisJours')::int = 1
                            AND (j ->> 'dureeMaxJours')::int = 30
                       FROM (SELECT public.mes_absences_periode() AS j) q),
  'lecture : l''enseignante lit sa periode et les reglages');
SELECT pg_temp.qui(pg_temp.u('b3'), 'teacher');
SELECT pg_temp.vrai((SELECT jsonb_array_length(j -> 'absences') = 0 FROM (SELECT public.mes_absences_periode() AS j) q),
  'lecture : un autre enseignant ne la voit pas');
SELECT pg_temp.vrai(pg_temp.message(format('SELECT public.annuler_absence_periode(%L)', (SELECT j ->> 'id' FROM r WHERE k = 'decl'))) = 'AbsenceIntrouvable'
                AND pg_temp.message(format('SELECT public.ecourter_absence_periode(%L, pg_temp.jour(4))', (SELECT j ->> 'id' FROM r WHERE k = 'decl'))) = 'AbsenceIntrouvable',
  'gestes : un autre enseignant ne peut ni annuler ni ecourter');
-- Bilal annonce J+3 a J+5, puis l'annule avant le depart.
INSERT INTO r VALUES ('bilal', public.declarer_absence_periode(pg_temp.jour(3), pg_temp.jour(5), gen_random_uuid()));
INSERT INTO r VALUES ('bilal_annule', public.annuler_absence_periode((SELECT (j ->> 'id')::uuid FROM r WHERE k = 'bilal')));
SELECT pg_temp.vrai((SELECT j ->> 'etat' = 'annulee' FROM r WHERE k = 'bilal_annule'),
  'annuler : avant le depart, la periode est annulee');
RESET ROLE;

SELECT pg_temp.vrai((SELECT count(*) = 3 FROM public.notifications
                      WHERE destinataire = pg_temp.u('a1') AND evenement = 'absence_periode'
                        AND destination = '/admin/operations/planning')
                AND EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('a1')
                              AND evenement = 'absence_periode' AND params ->> 'geste' = 'annulee'),
  'direction : prevenue de chaque annonce et de l''annulation');

-- ------------------------------------------------------------------
-- 3. Le passage : chaque seance entre dans le circuit existant a son heure
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((private.absence_periode_passer(pg_temp.a(3) - interval '30 minutes') ->> 'ouvertes')::int = 1,
  'passage : une heure avant J+3, la seance J+3 seule entre dans le circuit');
SELECT pg_temp.vrai((SELECT evenement = 'absence_declaree' AND origine = 'manuelle'
                            AND acteur_id = pg_temp.u('b1') AND enseignant_titulaire_id = pg_temp.u('b1')
                       FROM public.remplacements_seance WHERE session_id = pg_temp.u('11')),
  'passage : l''evenement du circuit existant (absence declaree par la titulaire)');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('b2')
                              AND evenement = 'remplacement_propose' AND params ->> 'session_id' = pg_temp.u('11')::text),
  'passage : l''alerte de remplacement part a l''equipe (circuit existant)');
SELECT pg_temp.vrai((private.absence_periode_passer(pg_temp.a(3) - interval '30 minutes') ->> 'ouvertes')::int = 0,
  'passage : un second passage ne pose rien de plus');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_seance WHERE session_id = pg_temp.u('41')),
  'passage : une periode annulee n''ouvre rien');
UPDATE public.app_config SET value = '336'::jsonb WHERE key = 'absence_periode.ouverture_heures';
SELECT pg_temp.vrai((private.absence_periode_passer(now()) ->> 'ouvertes')::int = 3,
  'passage : horizon de 14 jours, les trois autres seances de la periode entrent dans le circuit');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_seance
                                 WHERE session_id IN (pg_temp.u('14'), pg_temp.u('15'), pg_temp.u('22'), pg_temp.u('16'))),
  'passage : rien apres la date de retour');

-- Une seance remplacee pendant la periode ne compte pas dans les avertissements (A2).
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence)
VALUES (pg_temp.u('11'), 'remplacement_pris', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('b2'), gen_random_uuid());
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('11')),
  'A2 : un remplacement pendant l''absence annoncee ne donne aucun avertissement');

-- ------------------------------------------------------------------
-- 4. Ecourter
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.message(format('SELECT public.ecourter_absence_periode(%L, pg_temp.jour(8))', (SELECT j ->> 'id' FROM r WHERE k = 'decl'))) = 'AbsenceDatesInvalides'
                AND pg_temp.message(format('SELECT public.ecourter_absence_periode(%L, pg_temp.jour(3))', (SELECT j ->> 'id' FROM r WHERE k = 'decl'))) = 'AbsenceDatesInvalides',
  'ecourter : ni plus tard que le retour annonce, ni le jour du depart');
INSERT INTO r VALUES ('court', public.ecourter_absence_periode((SELECT (j ->> 'id')::uuid FROM r WHERE k = 'decl'), pg_temp.jour(5)));
SELECT pg_temp.vrai((SELECT j ->> 'retour' = pg_temp.jour(5)::text AND j ->> 'retourInitial' = pg_temp.jour(6)::text
                            AND (j ->> 'ecourtee')::boolean AND (j ->> 'dejaDeclarees')::int = 1
                       FROM r WHERE k = 'court'),
  'ecourter : retour avance a J+5 ; la seance J+5 deja declaree le reste (dite)');
RESET ROLE;

-- Une periode commencee ne s'annule pas ; un retour dans le passe est refuse.
INSERT INTO public.absences_enseignant (id, enseignant_id, depart, retour, retour_initial, fuseau, depart_le, retour_le, cle_idempotence)
VALUES (pg_temp.u('77'), pg_temp.u('b3'), pg_temp.jour(-2), pg_temp.jour(2), pg_temp.jour(2), 'Europe/Paris',
        pg_temp.jour(-2)::timestamp AT TIME ZONE 'Europe/Paris', pg_temp.jour(2)::timestamp AT TIME ZONE 'Europe/Paris', gen_random_uuid());
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b3'), 'teacher');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.annuler_absence_periode('b9500000-0000-4000-8000-000000000077')$q$) = 'AbsenceCommencee',
  'annuler : une periode commencee ne s''annule pas');
SELECT pg_temp.vrai(pg_temp.message($q$SELECT public.ecourter_absence_periode('b9500000-0000-4000-8000-000000000077', pg_temp.jour(-1))$q$) = 'AbsenceDatesInvalides',
  'ecourter : pas de retour dans le passe');
SELECT pg_temp.vrai((public.ecourter_absence_periode(pg_temp.u('77'), pg_temp.jour(0)) ->> 'etat') = 'terminee',
  'ecourter : retour aujourd''hui, la periode est finie');
RESET ROLE;

-- ------------------------------------------------------------------
-- 5. Le non-retour (retour ecourte a J+5)
-- ------------------------------------------------------------------
-- c1 : J+5 avait deja ete confiee au circuit par la periode (avant l'ecourtement) : une designation de la
-- direction n'y est pas un non-retour.
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence)
VALUES (pg_temp.u('13'), 'remplacement_designe_admin', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('a1'), gen_random_uuid());
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.absences_enseignant_non_retour WHERE groupe_id = pg_temp.u('c1')),
  'non-retour : une seance deja confiee par la periode n''en est pas un');
-- J+6 : premiere seance de c1 que la periode n'a pas confiee ; le circuit constate l'absence (automatique).
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('14'), 'absence_declaree', pg_temp.u('b1'), pg_temp.u('b1'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.absences_enseignant_non_retour
                      WHERE groupe_id = pg_temp.u('c1') AND session_id = pg_temp.u('14')),
  'non-retour : premiere seance de c1 apres le retour, absence constatee : ligne ecrite');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.notifications
                      WHERE destinataire = pg_temp.u('a1') AND evenement = 'assiduite_classe_a_retirer'
                        AND params ->> 'motif' = 'non_retour' AND params ->> 'classe' = 'An-Nour ABP'),
  'non-retour : la direction est prevenue que la Classe est a confier (alerte de A2, motif non_retour)');
-- J+7 : seconde seance, nouvelle absence : pas de seconde ligne.
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('15'), 'absence_declaree', pg_temp.u('b1'), pg_temp.u('b1'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.absences_enseignant_non_retour WHERE groupe_id = pg_temp.u('c1')),
  'non-retour : une ligne par Classe et par periode');
-- c2 : premiere seance apres le retour J+8, reportee faute d'enseignant (SNT).
INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id)
VALUES (pg_temp.u('22'), pg_temp.u('c2'), pg_temp.u('b1'));
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.absences_enseignant_non_retour
                             WHERE groupe_id = pg_temp.u('c2') AND session_id = pg_temp.u('22')),
  'non-retour : seance reportee faute d''enseignant, constat pour c2');
-- c3 : aucune seance dans la periode (Classe non laissee) : rien.
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('31'), 'absence_declaree', pg_temp.u('b1'), pg_temp.u('b1'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.absences_enseignant_non_retour WHERE groupe_id = pg_temp.u('c3')),
  'non-retour : une Classe qu''il n''a pas laissee pendant la periode ne compte pas');
-- Bilal (periode annulee) : rien.
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('42'), 'absence_declaree', pg_temp.u('b3'), pg_temp.u('b3'), gen_random_uuid(), 'auto');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.absences_enseignant_non_retour n
                                  JOIN public.absences_enseignant a ON a.id = n.absence_id
                                 WHERE a.enseignant_id = pg_temp.u('b3')),
  'non-retour : une periode annulee ne compte pas');
SELECT pg_temp.vrai((SELECT teacher_id = pg_temp.u('b1') FROM public.groupes WHERE id = pg_temp.u('c1'))
                AND (SELECT account_status = 'provisional_active' FROM public.profiles WHERE id = pg_temp.u('b1')),
  'A4 : ni la Classe ni l''acces ne sont retires (geste de la direction)');

-- ------------------------------------------------------------------
-- 6. La lecture de la direction
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.message('SELECT public.absences_enseignants_direction()') = 'AbsenceNonAutorisee',
  'direction : un enseignant ne lit pas la liste');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai((SELECT jsonb_array_length(j -> 'absences') = 1 FROM (SELECT public.absences_enseignants_direction() AS j) q),
  'direction : la periode de Maryam (non revenue) ; celle de Bilal (annulee, puis finie sans constat) n''y est pas');
SELECT pg_temp.vrai((SELECT x ->> 'enseignant' = 'Maryam ABP' AND jsonb_array_length(x -> 'nonRetour') = 2
                       FROM (SELECT jsonb_array_elements(public.absences_enseignants_direction() -> 'absences') AS x) q),
  'direction : le nom et les deux Classes a confier');
RESET ROLE;

-- Droits
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.declarer_absence_periode(date,date,uuid)', 'EXECUTE')
                AND NOT has_function_privilege('anon', 'public.absences_enseignants_direction()', 'EXECUTE')
                AND NOT has_table_privilege('authenticated', 'public.absences_enseignant', 'SELECT')
                AND NOT has_function_privilege('authenticated', 'private.absence_periode_passer(timestamptz)', 'EXECUTE'),
  'droits : rien pour anon, aucune lecture directe des tables, passage prive');

ROLLBACK;
\o
\echo 'scenarios_absence_periode : OK'
