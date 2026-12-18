-- H13 PR 2 (18/12/2026, migration 20261218600100) : la contestation d'un cours
-- par l'enseignant et la paie d'un cours signale.
-- docs/current/HARMONISATION-2026-12-17/H13-PAIE-JUSTE.md, section 12.
--
-- Cours d'enfants de 60 minutes, politique v2.3.0 (1,90 $ par eleve present et
-- par heure), un eleve present toute la seance : le cours entier vaut 190.
--
--  k1  52 min, 190 ; contestation de b1, la direction maintient
--  k2  30 min, 95  ; contestation de b1, la direction fixe 190 (ecart +95)
--  k3  60 min, 190 ; signale par une famille : la paie attend, le reste du mois
--                    est du ; la direction verse (maintient)
--  k4  60 min, 190 ; signale ; la direction fixe 100 (ecart -90)
--  k5  60 min, il y a trois mois : la contestation est close
--  k6  remplacement 20 + 40 : b2 (remplacant, 127) conteste, la direction fixe
--      150 pour b2 seul ; b1 garde 63
--  k7  aucune paie ecrite, une ligne de la file ouverte : on ne conteste pas
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations.
-- Tout est annule a la fin. Un echec leve 'ROUGE : ...'.
\o /dev/null
BEGIN;
-- H16-CAISSE (20261219100000) : les fonds clients engages ne passent jamais sous zero ;
-- la base neuve n'a rien encaisse : une entree de fixture couvre les paies du scenario.
INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                         survenu_le, source_type, regle, source_id)
VALUES ('fonds_clients_engages', 'entree', 100000000, 'USD', 100000000, 'USD',
        '2026-01-01', 'encaissement', 'fixture_h16', 'fixture-h16');
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.mois() RETURNS date LANGUAGE sql AS
  $$ SELECT date_trunc('month', (now() AT TIME ZONE 'Europe/Paris')::date)::date $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b1310000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.fermer(p_seance text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
  UPDATE public.sessions SET status = 'preflight' WHERE id = pg_temp.u(p_seance);
  UPDATE public.sessions SET status = 'in_progress' WHERE id = pg_temp.u(p_seance);
  UPDATE public.sessions s
     SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
   WHERE s.id = pg_temp.u(p_seance);
  ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;
END $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_aal text DEFAULT 'aal2') RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', p_aal, 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.refuse(p_sql text, p_code text, p_mot text DEFAULT NULL) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN false;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE = p_code AND (p_mot IS NULL OR strpos(SQLERRM, p_mot) > 0);
END $$;
CREATE FUNCTION pg_temp.seance_json(p_j jsonb, p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM jsonb_array_elements(p_j) x WHERE x ->> 'seanceId' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.examen(p_seance text, p_ens text, p_nature text) RETURNS public.paie_examens
LANGUAGE sql SECURITY DEFINER AS
  $$ SELECT e FROM public.paie_examens e
      WHERE e.session_id = pg_temp.u(p_seance) AND e.enseignant_id = pg_temp.u(p_ens) AND e.nature = p_nature $$;
CREATE FUNCTION pg_temp.releve(p_seance text, p_ens text, OUT montant bigint, OUT en_attente boolean) LANGUAGE sql AS
  $$ SELECT r.montant, r.en_attente FROM private.pai_releve_seances(
        pg_temp.mois()::timestamp AT TIME ZONE 'Europe/Paris',
        (pg_temp.mois() + interval '1 month')::timestamp AT TIME ZONE 'Europe/Paris') r
      WHERE r.seance = pg_temp.u(p_seance) AND r.enseignant = pg_temp.u(p_ens) $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.vrai(boolean, text), pg_temp.mois(),
  pg_temp.refuse(text, text, text), pg_temp.u(text), pg_temp.seance_json(jsonb, text),
  pg_temp.examen(text, text, text) TO authenticated, anon;

-- Les dates des politiques : v2.3.0 en vigueur ce mois-ci (paie comprise).
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01'
    WHEN 'v2.1.0' THEN DATE '2000-03-01' WHEN 'v2.2.0' THEN DATE '2000-04-01'
    WHEN 'v2.3.0' THEN pg_temp.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = pg_temp.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;

-- ------------------------------------------------------------------
-- 0. Le reglage
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(private.h13_reglage('paie.contestation_jours') = 30
                AND pg_temp.refuse($q$UPDATE public.app_config SET value = '0' WHERE key = 'paie.contestation_jours'$q$, '22023')
                AND pg_temp.refuse($q$UPDATE public.app_config SET value = '366' WHERE key = 'paie.contestation_jours'$q$, '22023'),
  'reglage paie.contestation_jours : 30 (decision du 03/12), garde (1 a 365)');

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'h13c-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','e1']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN pg_temp.u('f1') END,
       x.prenom, 'H13C', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','H13C-ADM-01','admin','Direction'),
   ('b1','H13C-ENS-01','teacher','Maryam'),
   ('b2','H13C-ENS-02','teacher','Khadija'),
   ('e1','H13C-ELV-01','student','Yasmine')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
VALUES (pg_temp.u('e1'), 'minor'::public.student_type, 'standard'::public.interface_mode);
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'Al-Fajr H13', 1, 8, 'Europe/Paris');

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'),
       x.mois + x.jour * interval '1 day' + interval '8 hours',
       x.mois + x.jour * interval '1 day' + interval '9 hours',
       'planned', pg_temp.u('c1')
  FROM (VALUES ('51', 0, pg_temp.mois()), ('52', 1, pg_temp.mois()), ('53', 2, pg_temp.mois()),
               ('54', 3, pg_temp.mois()), ('55', 4, (pg_temp.mois() - interval '3 months')::date),
               ('56', 5, pg_temp.mois()), ('57', 6, pg_temp.mois())) AS x(id, jour, mois);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x), pg_temp.u('e1'), 'student'::public.participant_role
  FROM unnest(ARRAY['51','52','53','54','55','56','57']) AS x;
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
SELECT pg_temp.u(x), 'h13c-cahier-' || x,
       jsonb_build_object('version', 1, 'eleves', jsonb_build_array()), pg_temp.u('b1')
  FROM unnest(ARRAY['51','52','53','54','55','56','57']) AS x;
-- k6 : remplace a 20 minutes par b2.
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le)
VALUES (pg_temp.u('56'), 'remplacement_pris', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('b2'),
        pg_temp.u('96'), pg_temp.d('56') + interval '20 minutes');

INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    (1,'51','b1','joined',0), (2,'51','b1','left',3120),
    (3,'52','b1','joined',0), (4,'52','b1','left',1800),
    (5,'53','b1','joined',0), (6,'53','b1','left',3600),
    (7,'54','b1','joined',0), (8,'54','b1','left',3600),
    (9,'55','b1','joined',0), (10,'55','b1','left',3600),
    (11,'56','b1','joined',0), (12,'56','b1','left',1200),
    (13,'56','b2','joined',1200), (14,'56','b2','left',3600),
    (20,'51','e1','joined',0), (21,'51','e1','left',3600),
    (22,'52','e1','joined',0), (23,'52','e1','left',3600),
    (24,'53','e1','joined',0), (25,'53','e1','left',3600),
    (26,'54','e1','joined',0), (27,'54','e1','left',3600),
    (28,'55','e1','joined',0), (29,'55','e1','left',3600),
    (30,'56','e1','joined',0), (31,'56','e1','left',3600)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;

SELECT pg_temp.fermer(x) FROM unnest(ARRAY['51','52','53','54','55','56']) AS x;
-- k7 : terminee sans paie ecrite, une ligne de la file ouverte.
ALTER TABLE public.sessions DISABLE TRIGGER USER;
UPDATE public.sessions s SET status = 'ended', finance_started_at = s.started_at, finance_ended_at = s.ended_at
 WHERE s.id = pg_temp.u('57');
ALTER TABLE public.sessions ENABLE TRIGGER USER;
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('57')::text, 'duree_indeterminee');

SELECT pg_temp.vrai(pg_temp.paie('51') = 190 AND pg_temp.paie('52') = 95 AND pg_temp.paie('53') = 190
                AND pg_temp.paie('54') = 190 AND pg_temp.paie('57') IS NULL
                AND private.h13_montant_enseignant(pg_temp.u('56'), pg_temp.u('b1')) = 63
                AND private.h13_montant_enseignant(pg_temp.u('56'), pg_temp.u('b2')) = 127,
  'depart : k1 190, k2 95, k3 190, k4 190, k6 partage 63 et 127, k7 sans paie');

-- ------------------------------------------------------------------
-- 1. La contestation (point 7)
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(
  (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '51') #>> '{examen,peutContester}')::boolean
  AND (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '51') #>> '{examen,contesterJusquAu}')
      = to_char((pg_temp.mois() + interval '1 month' + interval '29 days')::date, 'YYYY-MM-DD'),
  'k1 : l''enseignant peut contester, jusqu''au 30e jour apres la fin du mois de paie');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_contester(pg_temp.u('51'), 'Trop bref')$q$, '22023', 'phrase_requise'),
  'une phrase de moins de 10 caracteres est refusee');
SELECT public.paie_contester(pg_temp.u('51'), 'J''ai fait tout le cours, la connexion a coupe vers la fin.');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_contester(pg_temp.u('51'), 'Une deuxieme fois pour le meme cours.')$q$, '22023', 'deja_contestee')
                AND pg_temp.refuse($q$SELECT public.paie_contester(pg_temp.u('55'), 'Ce cours d''il y a trois mois etait mal paye.')$q$, '22023', 'contestation_close')
                AND pg_temp.refuse($q$SELECT public.paie_contester(pg_temp.u('57'), 'La direction n''a pas encore decide ce cours.')$q$, '22023', 'cours_en_file'),
  'une fois par cours ; close 30 jours apres la fin du mois de paie (k5) ; pas pendant que la direction decide deja (k7)');
SELECT pg_temp.vrai(
  (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '51') #>> '{examen,contestation,statut}') = 'ouvert'
  AND NOT (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '51') #>> '{examen,peutContester}')::boolean
  AND (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '51') ->> 'attente') IS NULL,
  'k1 : la contestation se lit sur le cours ; la paie n''attend pas');
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_contester(pg_temp.u('51'), 'Je conteste le cours d''une autre.')$q$, '22023', 'cours_introuvable'),
  'un autre enseignant ne conteste pas ce cours');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT public.paie_contester(pg_temp.u('52'), 'J''etais la 60 minutes, pas 30 : j''ai change d''appareil.');
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SELECT public.paie_contester(pg_temp.u('56'), 'J''ai tenu les 40 dernieres minutes et prepare le cours.');
RESET ROLE;
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.notifications n
    WHERE n.destinataire = pg_temp.u('a1') AND n.evenement = 'paie_contestation_deposee'
      AND n.destination = '/admin/finance/paie') = 3,
  'la direction est prevenue de chaque contestation (cloche, vers la paie des enseignants)');

-- La file de la direction
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM jsonb_array_elements(public.paie_seances_a_regler() -> 'seances') x
    WHERE x ->> 'seanceId' IN (pg_temp.u('51')::text, pg_temp.u('52')::text, pg_temp.u('56')::text)) = 3
  AND (pg_temp.seance_json(public.paie_seances_a_regler() -> 'seances', '51') #>> '{examens,0,nature}') = 'contestation'
  AND (pg_temp.seance_json(public.paie_seances_a_regler() -> 'seances', '51') #>> '{examens,0,minutesMesurees}')::int = 52
  AND jsonb_array_length(pg_temp.seance_json(public.paie_seances_a_regler() -> 'seances', '51') #> '{examens,0,presences}') = 2
  AND (pg_temp.seance_json(public.paie_seances_a_regler() -> 'seances', '51') #>> '{examens,0,presences,1,type}') = 'left'
  AND (pg_temp.seance_json(public.paie_seances_a_regler() -> 'seances', '51') #>> '{examens,0,montantActuel,mineur}')::bigint = 190,
  'la file montre les cours contestes, la phrase, les minutes, les entrees et sorties mesurees, le montant');

-- Maintenir (k1)
SELECT pg_temp.vrai(pg_temp.refuse(format($q$SELECT public.paie_examen_decider(%L, NULL, 'ok')$q$,
                                          (pg_temp.examen('51','b1','contestation')).id), '22023', 'phrase_requise'),
  'une decision sans phrase est refusee');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal1');
SELECT pg_temp.vrai(pg_temp.refuse(format($q$SELECT public.paie_examen_decider(%L, NULL, 'Montant maintenu.')$q$,
                                          (pg_temp.examen('51','b1','contestation')).id), '42501'),
  'sans double verification, la decision est refusee');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT public.paie_examen_decider((pg_temp.examen('51','b1','contestation')).id, NULL,
  'Vous etes reste 52 minutes, il en faut 45 : le cours est paye en entier.');
SELECT pg_temp.vrai(
  (pg_temp.examen('51','b1','contestation')).statut = 'maintenu'
  AND (pg_temp.examen('51','b1','contestation')).decide_par = pg_temp.u('a1')
  AND (pg_temp.examen('51','b1','contestation')).montant_avant_minor = 190
  AND pg_temp.refuse(format($q$SELECT public.paie_examen_decider(%L, 100, 'Une autre decision.')$q$,
                            (pg_temp.examen('51','b1','contestation')).id), '22023', 'examen_deja_decide'),
  'k1 maintenu : qui, quoi, quand ecrits sur le cours ; la decision ne se reprend pas');

-- Fixer le montant (k2) : 95 -> 190
SELECT public.paie_examen_decider((pg_temp.examen('52','b1','contestation')).id, 190,
  'Votre second appareil est entre a l''heure : le cours est paye en entier.');
RESET ROLE;
SELECT pg_temp.vrai(
  (pg_temp.examen('52','b1','contestation')).statut = 'montant_fixe'
  AND (pg_temp.examen('52','b1','contestation')).ecart_minor = 95
  AND private.h13_montant_enseignant(pg_temp.u('52'), pg_temp.u('b1')) = 190
  AND (SELECT count(*) FROM public.tresorerie_mouvements m
        WHERE m.source_type = 'correction' AND m.regle = 'remuneration_examen'
          AND m.source_id = (pg_temp.examen('52','b1','contestation')).id::text) = 2
  AND (pg_temp.releve('52','b1')).montant = 190,
  'k2 fixe a 190 : une paire de corrections (+95), le releve de la direction dit 190');
SELECT pg_temp.vrai(pg_temp.refuse($q$UPDATE public.paie_examens SET decision_phrase = 'reecrite' WHERE statut <> 'ouvert'$q$, '22023'),
  'une decision ecrite ne se modifie pas');

-- k6 : remplacant seul, 127 -> 150 ; b1 garde 63
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT public.paie_examen_decider((pg_temp.examen('56','b2','contestation')).id, 150,
  'Vous avez prepare le cours : la direction fixe votre part a 1,50 $.');
RESET ROLE;
SELECT pg_temp.vrai(private.h13_montant_enseignant(pg_temp.u('56'), pg_temp.u('b2')) = 150
                AND private.h13_montant_enseignant(pg_temp.u('56'), pg_temp.u('b1')) = 63
                AND (pg_temp.releve('56','b2')).montant = 150
                AND (pg_temp.releve('56','b1')).montant = 63,
  'k6 : la decision vaut pour le remplacant seul (150) ; le titulaire garde 63');

-- L'enseignant lit la decision et en est prevenu
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(
  (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '52') #>> '{examen,contestation,decision,statut}') = 'montant_fixe'
  AND (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '52') #>> '{examen,contestation,decision,montant,mineur}')::bigint = 190
  AND (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '52') #>> '{montant,mineur}')::bigint = 190
  AND (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '51') #>> '{examen,contestation,decision,phrase}') LIKE 'Vous etes reste 52 minutes%',
  'l''enseignant lit la decision et le nouveau montant sur son cours');
RESET ROLE;
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.notifications n
    WHERE n.destinataire = pg_temp.u('b1') AND n.evenement = 'paie_examen_decide'
      AND n.destination = '/enseignant/revenus') = 2
  AND (SELECT count(*) FROM public.notifications n
        WHERE n.destinataire = pg_temp.u('b2') AND n.evenement = 'paie_examen_decide') = 1
  AND NOT EXISTS (SELECT 1 FROM private.notification_courriel c
                   WHERE c.evenement IN ('paie_contestation_deposee', 'paie_cours_retenu', 'paie_examen_decide')
                     AND c.courriel),
  'l''enseignant est prevenu de chaque decision (cloche et push), jamais par courriel');

-- ------------------------------------------------------------------
-- 2. Le cours signale : sa paie seule attend
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_retenir_cours(pg_temp.u('53'), pg_temp.u('b1'), 'famille', 'Une famille se plaint du cours.')$q$, '42501'),
  'un enseignant ne retient pas une paie');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(
  (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b1')) -> 'seances', '53') #>> '{examen,peutRetenir}')::boolean
  AND pg_temp.refuse($q$SELECT public.paie_retenir_cours(pg_temp.u('53'), pg_temp.u('b2'), 'famille', 'Une famille se plaint du cours.')$q$, '22023', 'cours_introuvable')
  AND pg_temp.refuse($q$SELECT public.paie_retenir_cours(pg_temp.u('53'), pg_temp.u('b1'), 'voisin', 'Une famille se plaint du cours.')$q$, '22023', 'origine_invalide'),
  'le releve dit que la direction peut retenir ; enseignant ou origine faux : refuse');
SELECT (public.releve_paie_mensuel(pg_temp.mois()) -> 'enseignants') AS avant \gset
SELECT public.paie_retenir_cours(pg_temp.u('53'), pg_temp.u('b1'), 'famille',
  'La maman dit que l''enseignante a coupe la camera tout le cours.');
SELECT public.paie_retenir_cours(pg_temp.u('54'), pg_temp.u('b1'), 'eleve',
  'L''eleve dit que le cours a fini 20 minutes plus tot.');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.paie_retenir_cours(pg_temp.u('53'), pg_temp.u('b1'), 'direction', 'Deuxieme retenue du meme cours.')$q$, '22023', 'deja_signale'),
  'une retenue par cours et par enseignant');
SELECT pg_temp.vrai(
  (SELECT (x ->> 'seancesEnAttente')::int FROM jsonb_array_elements(public.releve_paie_mensuel(pg_temp.mois()) -> 'enseignants') x
    WHERE x ->> 'enseignantId' = pg_temp.u('b1')::text) = 3
  AND (SELECT (x #>> '{montant,mineur}')::bigint FROM jsonb_array_elements(public.releve_paie_mensuel(pg_temp.mois()) -> 'enseignants') x
        WHERE x ->> 'enseignantId' = pg_temp.u('b1')::text)
      = (SELECT (x #>> '{montant,mineur}')::bigint FROM jsonb_array_elements(:'avant'::jsonb) x
          WHERE x ->> 'enseignantId' = pg_temp.u('b1')::text) - 380
  AND (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b1')) -> 'seances', '53') ->> 'enAttente')::boolean
  AND (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b1')) -> 'seances', '53') ->> 'montant') IS NULL
  AND NOT (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b1')) -> 'seances', '51') ->> 'enAttente')::boolean
  AND (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b1')) -> 'seances', '53') #>> '{examen,signalement,origine}') = 'famille',
  'k3 et k4 signales : leur paie attend (380 de moins au releve du mois ; k7 attend la file), le reste du mois est du');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM jsonb_array_elements(public.paie_seances_a_regler() -> 'seances') x
    WHERE x ->> 'seanceId' IN (pg_temp.u('53')::text, pg_temp.u('54')::text)) = 2
  AND (pg_temp.seance_json(public.paie_seances_a_regler() -> 'seances', '53') #>> '{examens,0,phrase}') LIKE 'La maman%',
  'les cours signales entrent dans la file de la direction, avec sa note');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(
  (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '53') ->> 'attente') = 'signalee'
  AND (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '53') #>> '{examen,signalement,origine}') = 'famille'
  AND (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '53') #> '{examen,signalement}' ? 'phrase') IS FALSE
  AND (pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '51') ->> 'attente') IS NULL,
  'l''enseignant voit pourquoi ce cours attend (une famille l''a signale), jamais la note interne');
RESET ROLE;
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.notifications n
    WHERE n.destinataire = pg_temp.u('b1') AND n.evenement = 'paie_cours_retenu'
      AND n.destination = '/enseignant/revenus') = 2,
  'l''enseignant est prevenu que la paie de ces cours attend');

-- La direction verse k3, fixe k4 a 100
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT public.paie_examen_decider((pg_temp.examen('53','b1','signalement')).id, NULL,
  'Nous avons parle avec la famille : la camera etait en panne, le cours est verse.');
SELECT public.paie_examen_decider((pg_temp.examen('54','b1','signalement')).id, 100,
  'Le cours a fini 20 minutes plus tot : la direction fixe ce cours a 1,00 $.');
SELECT pg_temp.vrai(
  NOT (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b1')) -> 'seances', '53') ->> 'enAttente')::boolean
  AND (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b1')) -> 'seances', '53') #>> '{montant,mineur}')::bigint = 190
  AND (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b1')) -> 'seances', '54') #>> '{montant,mineur}')::bigint = 100
  AND (SELECT (x ->> 'seancesEnAttente')::int FROM jsonb_array_elements(public.releve_paie_mensuel(pg_temp.mois()) -> 'enseignants') x
        WHERE x ->> 'enseignantId' = pg_temp.u('b1')::text) = 1
  AND (pg_temp.examen('54','b1','signalement')).ecart_minor = -90,
  'k3 verse (190), k4 fixe a 100 (ecart -90) : plus rien n''attend que k7, dans la file');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.paie_seances_a_regler() -> 'seances') x
               WHERE x ->> 'seanceId' IN (pg_temp.u('51')::text, pg_temp.u('52')::text, pg_temp.u('53')::text,
                                         pg_temp.u('54')::text, pg_temp.u('56')::text)),
  'les cours decides sortent de la file');

-- Un mois deja verse : la retenue est refusee
RESET ROLE;
INSERT INTO public.versements_paie (enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
VALUES (pg_temp.u('b2'), 1000, 'USD', CURRENT_DATE, pg_temp.mois(), 'autre', pg_temp.u('90'), pg_temp.u('a1'));
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(
  pg_temp.refuse($q$SELECT public.paie_retenir_cours(pg_temp.u('56'), pg_temp.u('b2'), 'famille', 'Une famille se plaint du remplacement.')$q$, '22023', 'mois_deja_verse')
  AND NOT (pg_temp.seance_json(public.releve_paie_seances(pg_temp.mois(), pg_temp.u('b2')) -> 'seances', '56') #>> '{examen,peutRetenir}')::boolean,
  'la paie du mois deja versee a cet enseignant : on ne retient plus un de ses cours');

-- ------------------------------------------------------------------
-- 3. Droits et table fermee
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(
  pg_temp.refuse(format($q$SELECT public.paie_examen_decider(%L, NULL, 'Je decide seul.')$q$,
                        (pg_temp.examen('53','b1','signalement')).id), '42501', 'decision_tresorerie_refusee')
  AND pg_temp.refuse($q$SELECT count(*) FROM public.paie_examens$q$, '42501'),
  'un enseignant ne decide pas et ne lit pas la table');
RESET ROLE;
SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'public.paie_contester(uuid,text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.paie_retenir_cours(uuid,uuid,text,text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.paie_examen_decider(uuid,bigint,text)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.paie_contester(uuid,text)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.h13_examens_json(uuid)', 'EXECUTE')
  AND NOT has_table_privilege('authenticated', 'public.paie_examens', 'SELECT')
  AND (SELECT c.relrowsecurity FROM pg_class c WHERE c.oid = 'public.paie_examens'::regclass),
  'droits : anon n''a rien, la table est fermee, les lectures privees aussi');

ROLLBACK;
