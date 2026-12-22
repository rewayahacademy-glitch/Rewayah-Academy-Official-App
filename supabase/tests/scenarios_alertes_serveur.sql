-- ALERTES-SERVEUR (11/12/2026, migration 20261211294700) : trois alertes a la direction posees par le serveur.
--   A6 : l'enseignant dont l'application est tuee, vu dans le journal de presence ; une seule fois par sortie ;
--        jamais quand l'application a deja signale ; jamais pour un entretien.
--   P9 : le 3 du mois, un versement de paie manquant pour un releve positif du mois precedent ; une fois par mois.
--   Remboursement du (VT-PAIEMENT) : sans effet sans la PR #881 ; avec ses tables, une alerte par passage.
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
  $$ SELECT ('b9470000-0000-4000-8000-0000000000' || p)::uuid $$;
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
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.u(text),
  pg_temp.refuse(text, text) TO authenticated, anon;

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'als-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','a2','a3','b1','b2','b3','b4','b5']) AS x;
INSERT INTO public.profiles(id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role, x.prenom, 'ALS', x.statut::public.account_status,
       x.genre::public.gender
  FROM (VALUES
   ('a1','ALS-ADM-01','admin','Yusuf','active','male'),
   ('a2','ALS-ADM-02','admin','Aicha','active','female'),
   ('a3','ALS-ADM-03','admin','Ancien','disabled','male'),
   ('b1','ALS-ENS-01','teacher','Maryam','provisional_active','female'),
   ('b2','ALS-ENS-02','teacher','Khadija','provisional_active','female'),
   ('b3','ALS-ENS-03','teacher','Bilal','provisional_active','male'),
   ('b4','ALS-ENS-04','teacher','Hamza','provisional_active','male'),
   ('b5','ALS-ENS-05','teacher','Zayd','provisional_active','male')) AS x(id, mat, role, prenom, statut, genre);
-- Le jour de chaque classe est a trois jours d'aujourd'hui : ses seances creees
-- d'avance ne tombent jamais sur les cours en cours ci-dessous (22/12/2026 : un
-- mardi entre 6 h et 8 h, heure universelle, la classe du mardi les croisait).
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
SELECT pg_temp.u(x.id), pg_temp.u(x.enseignant), 'enfant', 6, x.libelle,
       1 + (extract(isodow FROM now())::integer + 2) % 7, 8, 'Europe/Paris'
  FROM (VALUES ('c1', 'b1', 'An-Nour ALS'), ('c2', 'b2', 'Al-Fajr ALS'), ('c3', 'b3', 'Al-Huda ALS'))
       AS x(id, enseignant, libelle);

-- Trois cours en cours (b1, b2, b3), un cours termine (b1), un entretien en cours (b4).
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id) VALUES
 (pg_temp.u('91'), pg_temp.u('b1'), now() - interval '10 minutes', now() + interval '50 minutes', 'planned', pg_temp.u('c1')),
 (pg_temp.u('92'), pg_temp.u('b2'), now() - interval '10 minutes', now() + interval '50 minutes', 'planned', pg_temp.u('c2')),
 (pg_temp.u('93'), pg_temp.u('b3'), now() - interval '10 minutes', now() + interval '50 minutes', 'planned', pg_temp.u('c3')),
 (pg_temp.u('94'), pg_temp.u('b1'), now() - interval '3 hours', now() - interval '2 hours', 'planned', pg_temp.u('c1'));
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, session_type) VALUES
 (pg_temp.u('95'), pg_temp.u('b4'), now() - interval '10 minutes', now() + interval '20 minutes', 'planned', 'entretien');
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id IN (pg_temp.u('91'), pg_temp.u('92'), pg_temp.u('93'), pg_temp.u('95'));
UPDATE public.sessions SET status = 'in_progress' WHERE id IN (pg_temp.u('91'), pg_temp.u('92'), pg_temp.u('93'), pg_temp.u('95'));
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

-- ------------------------------------------------------------------
-- 1. A6 : la sortie vue par le serveur
-- ------------------------------------------------------------------
-- b1 : entree, puis sortie du webhook il y a 2 minutes (application tuee : rien n'est signale).
-- b3 : entree, puis sortie il y a 20 secondes (sous le delai).
-- b4 : entretien, sortie il y a 5 minutes.
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
 (pg_temp.u('91'), pg_temp.u('b1'), 'joined', now() - interval '9 minutes', 'livekit_webhook'),
 (pg_temp.u('91'), pg_temp.u('b1'), 'left', now() - interval '2 minutes', 'livekit_webhook'),
 (pg_temp.u('93'), pg_temp.u('b3'), 'joined', now() - interval '9 minutes', 'livekit_webhook'),
 (pg_temp.u('93'), pg_temp.u('b3'), 'left', now() - interval '20 seconds', 'livekit_webhook'),
 (pg_temp.u('95'), pg_temp.u('b4'), 'joined', now() - interval '9 minutes', 'livekit_webhook'),
 (pg_temp.u('95'), pg_temp.u('b4'), 'left', now() - interval '5 minutes', 'livekit_webhook');

-- b2 : l'application a signale (45 s hors de l'application), puis l'a sortie de la salle.
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SELECT pg_temp.vrai((public.signaler_sortie_enseignant(pg_temp.u('92'), 45) ->> 'note')::boolean,
  'A6 : l''application signale la sortie (GUIDE-PRIME)');
RESET ROLE;
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
 (pg_temp.u('92'), pg_temp.u('b2'), 'joined', now() - interval '9 minutes', 'livekit_webhook'),
 (pg_temp.u('92'), pg_temp.u('b2'), 'left', now() + interval '3 seconds', 'user_action');

SELECT pg_temp.vrai(private.as_sorties_enseignant(now()) = 1,
  'A6 : une seule sortie notee maintenant (b1) : b3 sous le delai, b2 deja signalee, b4 en entretien');
SELECT pg_temp.vrai((SELECT count(*) = 1 AND bool_and(detectee_par = 'serveur' AND depart_evenement_id IS NOT NULL
                                                      AND secondes BETWEEN 119 AND 121)
                       FROM public.sorties_enseignant_salle WHERE session_id = pg_temp.u('91')),
  'A6 : la ligne de b1 : detectee par le serveur, l''evenement de sortie, 2 minutes');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.notifications
                      WHERE evenement = 'enseignant_sorti_salle' AND params ->> 'portee' = 'direction'
                        AND params ->> 'session_id' = pg_temp.u('91')::text
                        AND params ->> 'detectee_par' = 'serveur'
                        AND params ->> 'enseignant' = 'Maryam ALS' AND params ->> 'classe' = 'An-Nour ALS'
                        AND destination = '/admin/operations/planning'
                        AND destinataire IN (pg_temp.u('a1'), pg_temp.u('a2'))),
  'A6 : les deux administrateurs actifs sont prevenus, comme pour un signalement de l''application');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = pg_temp.u('a3')),
  'A6 : un administrateur desactive n''est pas prevenu');
SELECT pg_temp.vrai(private.as_sorties_enseignant(now() + interval '1 minute') = 1,
  'A6 : une minute plus tard, b3 depasse le delai et est notee ; b1 n''est pas notee deux fois');
SELECT pg_temp.vrai(private.as_sorties_enseignant(now() + interval '2 minutes') = 0,
  'A6 : deux minutes plus tard, rien de neuf');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.sorties_enseignant_salle WHERE session_id = pg_temp.u('91'))
                AND (SELECT count(*) = 1 FROM public.sorties_enseignant_salle WHERE session_id = pg_temp.u('92'))
                AND (SELECT count(*) = 2 FROM public.notifications
                      WHERE evenement = 'enseignant_sorti_salle' AND params ->> 'session_id' = pg_temp.u('91')::text),
  'A6 : jamais en double, ni pour la sortie deja vue ni pour celle signalee par l''application');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.sorties_enseignant_salle WHERE session_id IN (pg_temp.u('94'), pg_temp.u('95'))),
  'A6 : jamais pour un entretien ni pour un cours termine');

-- b1 revient, puis repart (seconde sortie) : une seconde ligne.
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
 (pg_temp.u('91'), pg_temp.u('b1'), 'joined', now() + interval '3 minutes', 'livekit_webhook'),
 (pg_temp.u('91'), pg_temp.u('b1'), 'left', now() + interval '5 minutes', 'livekit_webhook');
SELECT pg_temp.vrai(private.as_sorties_enseignant(now() + interval '4 minutes') = 0,
  'A6 : l''enseignant revenu est present : rien');
SELECT pg_temp.vrai(private.as_sorties_enseignant(now() + interval '6 minutes') = 1,
  'A6 : une seconde sortie est notee');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.sorties_enseignant_salle WHERE session_id = pg_temp.u('91')),
  'A6 : une seconde sortie est une seconde ligne');
SELECT pg_temp.vrai(pg_temp.refuse($q$UPDATE public.sorties_enseignant_salle SET secondes = 1$q$, '55000'),
  'A6 : les lignes restent en ajout seul');

SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT private.as_sorties_enseignant(now())$q$, '42501')
                AND pg_temp.refuse($q$SELECT private.as_paie_versements_manquants(now())$q$, '42501')
                AND pg_temp.refuse($q$SELECT private.as_remboursements_dus()$q$, '42501')
                AND pg_temp.refuse($q$SELECT * FROM public.alertes_direction_envoyees$q$, '42501'),
  'Droits : ni les fonctions ni le registre ne sont ouverts au client');
RESET ROLE;

-- ------------------------------------------------------------------
-- 2. P9 : le versement manquant le 3 du mois
-- ------------------------------------------------------------------
-- Decembre 2026 : b1 et b2 ont une prime (releve positif) ; b2 a un versement note ; b5 a un versement annule
-- et rien au releve.
INSERT INTO public.revenus_enseignant_autres (enseignant_id, mois, nature, libelle, montant_minor, devise,
                                              cle_idempotence, attribue_par) VALUES
 (pg_temp.u('b1'), '2026-12-01', 'prime', 'Prime ALS', 2000, 'USD', 'als-prime-b1', pg_temp.u('a1')),
 (pg_temp.u('b2'), '2026-12-01', 'prime', 'Prime ALS', 3000, 'USD', 'als-prime-b2', pg_temp.u('a1'));
INSERT INTO public.versements_paie (enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
VALUES (pg_temp.u('b2'), 3000, 'USD', '2027-01-02', '2026-12-01', 'autre', gen_random_uuid(), pg_temp.u('a1'));

SELECT pg_temp.vrai(private.as_paie_versements_manquants('2027-01-02 12:00+00') = 0,
  'P9 : le 2 du mois, rien');
SELECT pg_temp.vrai(private.as_paie_versements_manquants('2027-01-03 12:00+00') = 2,
  'P9 : le 3, chaque administrateur actif recoit une notification');
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.notifications
                      WHERE evenement = 'paie_versement_manquant' AND params ->> 'portee' = 'direction'
                        AND params ->> 'mois' = '2026-12' AND (params ->> 'nombre')::int = 1
                        AND params ->> 'enseignant' = 'Maryam ALS'
                        AND destination = '/admin/finance/paiements'
                        AND destinataire IN (pg_temp.u('a1'), pg_temp.u('a2'))),
  'P9 : seule b1 manque (b2 a son versement) ; le mois, le nombre, le nom, l''ecran ou noter le versement');
SELECT pg_temp.vrai(private.as_paie_versements_manquants('2027-01-04 07:41+00') = 0
                AND private.as_paie_versements_manquants('2027-01-05 07:41+00') = 0,
  'P9 : les 4 et 5, jamais en double');
UPDATE public.notifications SET ecartee_le = now() WHERE evenement = 'paie_versement_manquant';
SELECT pg_temp.vrai(private.as_paie_versements_manquants('2027-01-05 07:41+00') = 0,
  'P9 : meme une notification ecartee ne revient pas');
SELECT pg_temp.qui(pg_temp.u('b5'), 'teacher');
SELECT private.as_paie_versements_manquants('2027-02-03 12:00+00');
SELECT pg_temp.vrai(current_setting('request.jwt.claim.sub', true) = pg_temp.u('b5')::text
                AND current_setting('request.jwt.claims', true) LIKE '%teacher%',
  'P9 : les droits de lecture empruntes sont rendus tels qu''ils etaient');
-- Deux enseignants manquent en novembre : le nombre, sans nom.
INSERT INTO public.revenus_enseignant_autres (enseignant_id, mois, nature, libelle, montant_minor, devise,
                                              cle_idempotence, attribue_par) VALUES
 (pg_temp.u('b1'), '2026-11-01', 'prime', 'Prime ALS', 2000, 'USD', 'als-prime-b1-11', pg_temp.u('a1')),
 (pg_temp.u('b3'), '2026-11-01', 'prime', 'Prime ALS', 2000, 'USD', 'als-prime-b3-11', pg_temp.u('a1'));
SELECT pg_temp.vrai(private.as_paie_versements_manquants('2026-12-03 12:00+00') = 2,
  'P9 : novembre, deux notifications');
SELECT pg_temp.vrai((SELECT bool_and((params ->> 'nombre')::int = 2 AND NOT params ? 'enseignant')
                       FROM public.notifications WHERE evenement = 'paie_versement_manquant' AND params ->> 'mois' = '2026-11'),
  'P9 : deux enseignants manquent : le nombre, sans nom');
-- Octobre : rien au releve, rien a dire.
SELECT pg_temp.vrai(private.as_paie_versements_manquants('2026-11-03 12:00+00') = 0,
  'P9 : octobre, rien');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.alertes_direction_envoyees WHERE cle = 'paie_versement_manquant:2026-10'),
  'P9 : aucun releve positif : aucune alerte');

-- ------------------------------------------------------------------
-- 3. Remboursement du (VT-PAIEMENT)
-- ------------------------------------------------------------------
DO $remb$
BEGIN
  IF pg_catalog.to_regclass('public.garanties_demande_journal') IS NOT NULL THEN
    RAISE NOTICE 'OK remboursement du : tables de la PR #881 presentes, scenario de VT-PAIEMENT seul juge';
    RETURN;
  END IF;
  PERFORM pg_temp.vrai(private.as_remboursements_dus() = 0, 'Remboursement du : sans la PR #881, rien');
  -- Les tables de la PR #881, reduites aux colonnes lues (annulees a la fin du scenario).
  CREATE TABLE public.garanties_demande (id uuid PRIMARY KEY, etat text NOT NULL, motif text);
  CREATE TABLE public.garanties_demande_journal (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, garantie_id uuid NOT NULL, etat_apres text NOT NULL,
    le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp());
  INSERT INTO public.garanties_demande VALUES
    ('b9470000-0000-4000-8000-0000000000d1', 'a_rembourser', 'delai_depasse'),
    ('b9470000-0000-4000-8000-0000000000d2', 'affectee', NULL);
  INSERT INTO public.garanties_demande_journal (garantie_id, etat_apres) VALUES
    ('b9470000-0000-4000-8000-0000000000d1', 'en_reserve'),
    ('b9470000-0000-4000-8000-0000000000d1', 'a_rembourser'),
    ('b9470000-0000-4000-8000-0000000000d2', 'en_reserve'),
    ('b9470000-0000-4000-8000-0000000000d2', 'affectee');
  PERFORM pg_temp.vrai(private.as_remboursements_dus() = 1, 'Remboursement du : un passage a rembourser, une alerte');
  PERFORM pg_temp.vrai(private.as_remboursements_dus() = 0, 'Remboursement du : jamais en double');
  PERFORM pg_temp.vrai((SELECT count(*) = 2 FROM public.notifications
                         WHERE evenement = 'remboursement_du' AND params ->> 'portee' = 'direction'
                           AND params ->> 'motif' = 'delai_depasse' AND destination = '/admin/finance/paiements'
                           AND destinataire IN (pg_temp.u('a1'), pg_temp.u('a2'))),
    'Remboursement du : chaque administrateur actif, le motif, l''ecran du remboursement');
END
$remb$;

-- ------------------------------------------------------------------
-- 4. La tache de chaque minute passe les alertes
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(strpos(pg_get_functiondef('private.tache_minute()'::regprocedure), 'private.as_sorties_enseignant(NULL)') > 0
                AND strpos(pg_get_functiondef('private.tache_minute()'::regprocedure), 'private.as_remboursements_dus()') > 0,
  'Tache-minute : les sorties et les remboursements dus passent chaque minute');

\o
SELECT 'scenarios_alertes_serveur : tout est vert' AS resultat;
ROLLBACK;
