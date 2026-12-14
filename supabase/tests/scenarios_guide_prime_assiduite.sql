-- GUIDE-PRIME, assiduite et controle (11/12/2026, migration 20261211212000) : le guide de l'enseignant prime.
--   A2 : remplace sans prevenir -> 1re fois rien, puis avertissements, puis la direction est prevenue que la
--        classe est a confier a un autre ; une absence prevenue ne compte pas.
--   A6 : l'enseignant sorti de la salle apres 30 secondes hors de l'application : ligne ecrite, direction
--        prevenue ; seul l'enseignant effectif d'un cours en cours peut le signaler.
--   A7 : le cours d'une enseignante n'est visite que par une femme.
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
  $$ SELECT ('b9400000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.refuse(p_sql text, p_code text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN false;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE = p_code;
END $$;
CREATE FUNCTION pg_temp.message(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLERRM;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.u(text),
  pg_temp.refuse(text, text), pg_temp.message(text) TO authenticated, anon;

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'gpa-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','a2','b1','b2','b3','e1']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN pg_temp.u('f1') END,
       x.prenom, 'GPA', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       x.genre::public.gender
  FROM (VALUES
   ('a1','GPA-ADM-01','admin','Yusuf','male'),
   ('a2','GPA-ADM-02','admin','Aicha','female'),
   ('b1','GPA-ENS-01','teacher','Maryam','female'),
   ('b2','GPA-ENS-02','teacher','Khadija','female'),
   ('b3','GPA-ENS-03','teacher','Bilal','male'),
   ('e1','GPA-ELV-01','student','Nour','female')) AS x(id, mat, role, prenom, genre);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
VALUES (pg_temp.u('e1'), 'minor'::public.student_type, 'standard'::public.interface_mode);
-- Jour des classes : trois et quatre jours apres aujourd'hui (heure de Paris), jamais le jour meme : avec un jour
-- fixe (lundi, mardi 8 h), la classe materialisee le jour meme chevauchait la seance « en cours » (96, 97) de
-- 6 h 20 a 8 h 20 UTC et le scenario devenait rouge pour toutes les PR (14/12/2026).
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
SELECT pg_temp.u(x.id), pg_temp.u(x.ens), 'enfant', 6, x.libelle,
       ((extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris'))::int - 1 + x.decalage) % 7) + 1,
       8, 'Europe/Paris'
  FROM (VALUES ('c1', 'b1', 'An-Nour GPA', 3), ('c3', 'b3', 'Al-Fajr GPA', 4)) AS x(id, ens, libelle, decalage);

-- Cinq seances passees de Maryam (une par jour), une seance en cours de Maryam, une de Bilal.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'),
       date_trunc('day', now()) - x.jours * interval '1 day' + interval '8 hours',
       date_trunc('day', now()) - x.jours * interval '1 day' + interval '9 hours',
       'planned', pg_temp.u('c1')
  FROM (VALUES ('91', 6), ('92', 5), ('93', 4), ('94', 3), ('95', 2)) AS x(id, jours);
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id) VALUES
 (pg_temp.u('96'), pg_temp.u('b1'), now() - interval '10 minutes', now() + interval '50 minutes', 'planned', pg_temp.u('c1')),
 (pg_temp.u('97'), pg_temp.u('b3'), now() - interval '10 minutes', now() + interval '50 minutes', 'planned', pg_temp.u('c3'));
INSERT INTO public.session_participants(session_id, profile_id, role)
VALUES (pg_temp.u('96'), pg_temp.u('e1'), 'student'::public.participant_role);
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id IN (pg_temp.u('96'), pg_temp.u('97'));
UPDATE public.sessions SET status = 'in_progress' WHERE id IN (pg_temp.u('96'), pg_temp.u('97'));
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

-- ------------------------------------------------------------------
-- 1. A2 : remplacements non prevenus, avertissements, classe a confier
-- ------------------------------------------------------------------
-- s92 : Maryam a prevenu avant (absence declaree) : ne compte pas.
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence)
VALUES (pg_temp.u('92'), 'absence_declaree', pg_temp.u('b1'), pg_temp.u('b1'), gen_random_uuid());
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence)
SELECT pg_temp.u(x), 'remplacement_designe_admin', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('a2'), gen_random_uuid()
  FROM unnest(ARRAY['91', '92', '93', '94', '95']) WITH ORDINALITY AS t(x, o)
 ORDER BY o;
-- Une seconde designation pour la meme seance ne compte pas deux fois.
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence)
VALUES (pg_temp.u('93'), 'remplacement_designe_admin', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('a2'), gen_random_uuid());

SELECT pg_temp.vrai((SELECT issue = 'premier_remplacement' FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('91')),
  'A2 : le 1er remplacement non prevenu ne donne rien (« une fois »)');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('92')),
  'A2 : une absence prevenue a l''avance ne compte pas');
SELECT pg_temp.vrai((SELECT issue = 'avertissement' AND rang_avertissement = 1 FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('93'))
                AND (SELECT issue = 'avertissement' AND rang_avertissement = 2 FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('94')),
  'A2 : 2e et 3e remplacements : avertissements 1 et 2');
SELECT pg_temp.vrai((SELECT issue = 'classe_a_retirer' AND remplacements_fenetre = 4 FROM public.avertissements_assiduite WHERE session_id = pg_temp.u('95')),
  'A2 : 4e remplacement : la classe est a confier a quelqu''un d''autre');
SELECT pg_temp.vrai((SELECT count(*) = 4 FROM public.avertissements_assiduite WHERE enseignant_id = pg_temp.u('b1')),
  'A2 : une ligne par seance, une seconde designation ne compte pas deux fois');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.notifications
                      WHERE destinataire = pg_temp.u('b1') AND evenement = 'assiduite_avertissement'
                        AND params ->> 'portee' = 'soi' AND destination = '/enseignant/classes'),
  'A2 : l''enseignante recoit deux avertissements');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.notifications
                      WHERE destinataire = pg_temp.u('a1') AND evenement = 'assiduite_classe_a_retirer'
                        AND params ->> 'portee' = 'direction')
                AND (SELECT count(*) = 1 FROM public.notifications
                      WHERE destinataire = pg_temp.u('a2') AND evenement = 'assiduite_classe_a_retirer'),
  'A2 : chaque administrateur actif est prevenu une fois');
SELECT pg_temp.vrai((SELECT teacher_id = pg_temp.u('b1') FROM public.groupes WHERE id = pg_temp.u('c1')),
  'A2 : la classe n''est pas retiree toute seule (geste de la direction)');
SELECT pg_temp.vrai(pg_temp.refuse($q$UPDATE public.avertissements_assiduite SET issue = 'avertissement' WHERE session_id = 'b9400000-0000-4000-8000-000000000091'$q$, '55000'),
  'A2 : les lignes ne se modifient pas');
SELECT pg_temp.vrai(pg_temp.refuse($q$UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'assiduite.avertissements_avant_perte'$q$, '22023')
                AND pg_temp.refuse($q$UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'assiduite.fenetre_jours'$q$, '22023'),
  'A2 : les reglages sont bornes (1 a 10 avertissements, 7 a 365 jours)');

SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((SELECT jsonb_array_length(j -> 'lignes') = 4 AND (j ->> 'avertissementsAvantPerte')::int = 2
                       FROM (SELECT public.mes_avertissements_assiduite() AS j) q),
  'A2 : l''enseignante lit ses quatre lignes et le nombre d''avertissements avant la perte');
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SELECT pg_temp.vrai((SELECT jsonb_array_length(public.mes_avertissements_assiduite() -> 'lignes') = 0),
  'A2 : une autre enseignante ne voit rien');
SELECT pg_temp.qui(pg_temp.u('e1'), 'student');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.mes_avertissements_assiduite()$q$, '42501'),
  'A2 : un eleve est refuse');
RESET ROLE;

-- ------------------------------------------------------------------
-- 2. A6 : sortie de la salle plus de 30 secondes, direction prevenue
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((public.signaler_sortie_enseignant(pg_temp.u('96'), 10) ->> 'note')::boolean = false,
  'A6 : 10 secondes : sous le delai, rien n''est ecrit');
SELECT pg_temp.vrai((public.signaler_sortie_enseignant(pg_temp.u('96'), 45) ->> 'note')::boolean,
  'A6 : 45 secondes : la sortie est notee');
SELECT pg_temp.vrai((public.signaler_sortie_enseignant(pg_temp.u('96'), 60) ->> 'deja')::boolean,
  'A6 : un second signalement dans les 2 minutes ne fait pas de doublon');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.signaler_sortie_enseignant('b9400000-0000-4000-8000-000000000097', 45)$q$, '42501'),
  'A6 : l''enseignante ne signale pas pour le cours d''un autre');
SELECT pg_temp.vrai((public.signaler_sortie_enseignant(pg_temp.u('91'), 45) ->> 'note')::boolean = false,
  'A6 : une seance terminee ne se signale pas');
SELECT pg_temp.qui(pg_temp.u('e1'), 'student');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.signaler_sortie_enseignant('b9400000-0000-4000-8000-000000000096', 45)$q$, '42501'),
  'A6 : un eleve est refuse');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.signaler_sortie_enseignant('b9400000-0000-4000-8000-000000000096', 45)$q$, '42501'),
  'A6 : anonyme refuse (pas de droit EXECUTE)');
RESET ROLE;
SELECT pg_temp.vrai((SELECT count(*) = 1 AND min(secondes) = 45 FROM public.sorties_enseignant_salle WHERE session_id = pg_temp.u('96')),
  'A6 : une seule ligne, 45 secondes');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.notifications
                      WHERE evenement = 'enseignant_sorti_salle' AND params ->> 'portee' = 'direction'
                        AND params ->> 'session_id' = pg_temp.u('96')::text
                        AND destinataire IN (pg_temp.u('a1'), pg_temp.u('a2'))),
  'A6 : les deux administrateurs sont prevenus');

-- ------------------------------------------------------------------
-- 3. A7 : la classe d'une enseignante n'est visitee que par une femme
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(NOT private.visite_genre_permis(pg_temp.u('96'), pg_temp.u('a1'))
                AND private.visite_genre_permis(pg_temp.u('96'), pg_temp.u('a2'))
                AND private.visite_genre_permis(pg_temp.u('97'), pg_temp.u('a1'))
                AND private.visite_genre_permis(pg_temp.u('97'), pg_temp.u('a2')),
  'A7 : un homme ne visite pas le cours d''une enseignante ; le cours d''un enseignant reste ouvert aux deux');
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.entrer_observation('b9400000-0000-4000-8000-000000000096', 'admin_masked')$q$, '42501'),
  'A7 : un administrateur homme est refuse a l''entree du cours d''une enseignante');
SELECT pg_temp.vrai(coalesce(pg_temp.message($q$SELECT public.entrer_observation('b9400000-0000-4000-8000-000000000097', 'admin_masked')$q$), '')
                      NOT LIKE '%reservee a une femme%',
  'A7 : il peut entrer dans le cours d''un enseignant (la regle du genre ne l''arrete pas)');
SELECT pg_temp.qui(pg_temp.u('a2'), 'admin');
SELECT pg_temp.vrai(coalesce(pg_temp.message($q$SELECT public.entrer_observation('b9400000-0000-4000-8000-000000000096', 'admin_masked')$q$), '')
                      NOT LIKE '%reservee a une femme%',
  'A7 : une administratrice entre dans le cours de l''enseignante');
RESET ROLE;

-- ------------------------------------------------------------------
-- 4. Droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT bool_and(NOT has_table_privilege(r, t, 'SELECT') AND NOT has_table_privilege(r, t, 'INSERT'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'service_role']) AS r,
                            unnest(ARRAY['public.avertissements_assiduite', 'public.sorties_enseignant_salle']) AS t)
                AND (SELECT bool_and(c.relrowsecurity) FROM pg_class c
                      WHERE c.oid IN ('public.avertissements_assiduite'::regclass, 'public.sorties_enseignant_salle'::regclass)),
  'tables nouvelles : RLS active, aucun droit direct');
SELECT pg_temp.vrai((SELECT bool_and(NOT has_function_privilege(r, f, 'EXECUTE'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'public']) AS r,
                            unnest(ARRAY['private.visite_genre_permis(uuid,uuid)', 'private.assiduite_apres_remplacement()',
                                         'private.gp_direction_alertes()']) AS f),
  'aides privees fermees');

\o
ROLLBACK;
