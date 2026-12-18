-- H13 (18/12/2026, migration 20261218600000) : une paie juste, sans litige.
-- docs/current/HARMONISATION-2026-12-17/H13-PAIE-JUSTE.md.
--
-- Seances h1 a h9 : identifiants ...51 a ...59.
-- Cours d'enfants de 60 minutes, politique v2.3.0 (1,90 $ par eleve present et
-- par heure), un eleve present toute la seance (e1) : le cours entier vaut 190.
-- Reglages de depart : 45 minutes (enfants), 70 (adultes), 10 (presence d'un
-- eleve), 15 (classe vide).
--
--  h1  enseignant 52 min                         -> paye en entier, 60 min, 190
--  h2  enseignant 30 min                         -> 30 min, 95
--  h3  enseignant 44 min                         -> 44 min, 139
--  h4  la direction regle 40 min, enseignant 44  -> paye en entier, 190 ; h3 garde 45 (rien de retroactif)
--  h5  reglage illisible a la cloture            -> la direction decide (regle_remuneration_absente)
--  h6  titulaire 20 min, remplacant 40 min       -> cours entier 190 : 63 et 127, 20 et 40 minutes
--  h7  titulaire 10 min, remplacant 30 min       -> 40 minutes payees, 127 : 32 et 95
--  h8  remplacant pris avant le debut, jamais venu ; titulaire 60 min -> tout au titulaire (190)
--  h9  classe vide, remplacant pris avant le debut et present 60 min, titulaire absent
--                                                -> preuve sur l'enseignant attendu (le remplacant) : comptee
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations.
-- Tout est annule a la fin. Un echec leve 'ROUGE : ...'.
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
CREATE FUNCTION pg_temp.mois() RETURNS date LANGUAGE sql AS
  $$ SELECT date_trunc('month', (now() AT TIME ZONE 'Europe/Paris')::date)::date $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b1300000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.motifs(p_seance text) RETURNS public.paie_seances_motifs LANGUAGE sql AS
  $$ SELECT m FROM public.paie_seances_motifs m WHERE m.session_id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.part(p_seance text, p_ens text) RETURNS public.paie_seance_enseignants LANGUAGE sql AS
  $$ SELECT e FROM public.paie_seance_enseignants e
      WHERE e.session_id = pg_temp.u(p_seance) AND e.enseignant_id = pg_temp.u(p_ens) $$;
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
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal2', 'app_metadata',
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
CREATE FUNCTION pg_temp.seance_json(p_j jsonb, p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM jsonb_array_elements(p_j) x WHERE x ->> 'seanceId' = pg_temp.u(p_seance)::text $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.mois(),
  pg_temp.refuse(text, text), pg_temp.u(text), pg_temp.seance_json(jsonb, text) TO authenticated, anon;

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
-- 0. Les reglages : poses, lus, gardes
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(private.h13_reglage('session_paid_minimum_minutes') = 45
                AND private.h13_reglage('paie.duree_due_adulte_minutes') = 70
                AND private.h13_reglage('paie.presence_eleve_minutes') = 10
                AND private.h13_reglage('paie.classe_vide_minutes') = 15,
  'reglages de depart : 45 (enfants, la cle existante), 70 (adultes), 10 (eleve), 15 (classe vide)');
SELECT pg_temp.vrai(pg_temp.refuse($q$UPDATE public.app_config SET value = '0' WHERE key = 'session_paid_minimum_minutes'$q$, '22023')
                AND pg_temp.refuse($q$UPDATE public.app_config SET value = '241' WHERE key = 'paie.duree_due_adulte_minutes'$q$, '22023')
                AND pg_temp.refuse($q$UPDATE public.app_config SET value = '12.5' WHERE key = 'paie.presence_eleve_minutes'$q$, '22023')
                AND pg_temp.refuse($q$UPDATE public.app_config SET value = '"15"' WHERE key = 'paie.classe_vide_minutes'$q$, '22023'),
  'declencheur : hors bornes, decimal ou texte, refuse');

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'h13-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','b3','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN pg_temp.u('f1') END,
       x.prenom, 'H13', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','H13-ADM-01','admin','Direction'),
   ('b1','H13-ENS-01','teacher','Maryam'),
   ('b2','H13-ENS-02','teacher','Khadija'),
   ('b3','H13-ENS-03','teacher','Asma'),
   ('e1','H13-ELV-01','student','Yasmine'),
   ('e2','H13-ELV-02','student','Nour')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'An-Nour H13', 1, 8, 'Europe/Paris');
-- e2 a son mois paye (classe vide comptee a moitie).
INSERT INTO public.wallets(id, household_id, currency) VALUES (pg_temp.u('d9'), pg_temp.u('f1'), 'USD');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id, confirme_par_prestataire_le)
VALUES (pg_temp.u('d9'), 5500, 'USD', 'credit', pg_temp.u('e2'), now());
INSERT INTO public.factures_mensuelles
  (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
VALUES (pg_temp.u('e2'), pg_temp.u('f1'), pg_temp.mois(), 'v2.3.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer');
SELECT private.fac_financer_profil(pg_temp.u('e2'));

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'),
       pg_temp.mois() + x.jour * interval '1 day' + interval '8 hours',
       pg_temp.mois() + x.jour * interval '1 day' + interval '9 hours',
       'planned', pg_temp.u('c1')
  FROM (VALUES ('51', 0), ('52', 1), ('53', 2), ('54', 3), ('55', 4), ('56', 5),
               ('57', 6), ('58', 7), ('59', 8)) AS x(id, jour);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x.s), pg_temp.u(x.e), 'student'::public.participant_role
  FROM (VALUES ('51','e1'), ('52','e1'), ('53','e1'), ('54','e1'), ('55','e1'), ('56','e1'),
               ('57','e1'), ('58','e1'), ('59','e2')) AS x(s, e);
-- Le cahier de chaque seance est depose (le releve de la direction montre
-- alors les montants).
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
SELECT pg_temp.u(x), 'h13-cahier-' || x,
       jsonb_build_object('version', 1, 'eleves', jsonb_build_array()), pg_temp.u('b1')
  FROM unnest(ARRAY['51','52','53','54','55','56','57','58','59']) AS x;

-- Les remplacements : h6 et h7 pris pendant le cours (a 20 et a 10 minutes),
-- h8 et h9 pris la veille.
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le)
VALUES
  (pg_temp.u('56'), 'remplacement_pris', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('b2'),
   pg_temp.u('96'), pg_temp.d('56') + interval '20 minutes'),
  (pg_temp.u('57'), 'remplacement_pris', pg_temp.u('b1'), pg_temp.u('b2'), pg_temp.u('b2'),
   pg_temp.u('97'), pg_temp.d('57') + interval '10 minutes'),
  (pg_temp.u('58'), 'remplacement_pris', pg_temp.u('b1'), pg_temp.u('b3'), pg_temp.u('b3'),
   pg_temp.u('98'), pg_temp.d('58') - interval '1 day'),
  (pg_temp.u('59'), 'remplacement_pris', pg_temp.u('b1'), pg_temp.u('b3'), pg_temp.u('b3'),
   pg_temp.u('99'), pg_temp.d('59') - interval '1 day');

INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    (1,'51','b1','joined',0), (2,'51','b1','left',3120),
    (3,'52','b1','joined',0), (4,'52','b1','left',1800),
    (5,'53','b1','joined',0), (6,'53','b1','left',2640),
    (7,'54','b1','joined',0), (8,'54','b1','left',2640),
    (9,'55','b1','joined',0), (10,'55','b1','left',3600),
    (11,'56','b1','joined',0), (12,'56','b1','left',1200),
    (13,'56','b2','joined',1200), (14,'56','b2','left',3600),
    (15,'57','b1','joined',0), (16,'57','b1','left',600),
    (17,'57','b2','joined',600), (18,'57','b2','left',2400),
    (19,'58','b1','joined',0), (20,'58','b1','left',3600),
    (21,'59','b3','joined',0), (22,'59','b3','left',3600),
    (30,'51','e1','joined',0), (31,'51','e1','left',3600),
    (32,'52','e1','joined',0), (33,'52','e1','left',3600),
    (34,'53','e1','joined',0), (35,'53','e1','left',3600),
    (36,'54','e1','joined',0), (37,'54','e1','left',3600),
    (38,'55','e1','joined',0), (39,'55','e1','left',3600),
    (40,'56','e1','joined',0), (41,'56','e1','left',3600),
    (42,'57','e1','joined',0), (43,'57','e1','left',3600),
    (44,'58','e1','joined',0), (45,'58','e1','left',3600)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;

-- La direction ecrit ses reglages comme l'ecran des reglages : en
-- authenticated, par la table (RLS d'app_config), le declencheur garde.
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
UPDATE public.app_config SET value = '50'::jsonb WHERE key = 'session_paid_minimum_minutes';
SELECT pg_temp.vrai(
  (SELECT c.value FROM public.app_config c WHERE c.key = 'session_paid_minimum_minutes') = '50'::jsonb
  AND pg_temp.refuse($q$UPDATE public.app_config SET value = '300' WHERE key = 'session_paid_minimum_minutes'$q$, '22023'),
  'la direction (authenticated) change la duree des enfants ; une valeur hors bornes est refusee');
UPDATE public.app_config SET value = '45'::jsonb WHERE key = 'session_paid_minimum_minutes';
RESET ROLE;

-- ------------------------------------------------------------------
-- 1. La duree reglee : 52, 30, 44 minutes
-- ------------------------------------------------------------------
SELECT pg_temp.fermer(x) FROM unnest(ARRAY['51','52','53']) AS x;
SELECT pg_temp.vrai(pg_temp.paie('51') = 190
                AND (pg_temp.motifs('51')).duree_source = 'mesuree'
                AND (pg_temp.motifs('51')).minutes_mesurees = 52
                AND (pg_temp.motifs('51')).fenetre_minutes = 60
                AND (pg_temp.motifs('51')).duree_due_minutes = 45
                AND (pg_temp.motifs('51')).minutes_payees = 60
                AND (pg_temp.motifs('51')).presence_eleve_minutes = 10
                AND (pg_temp.motifs('51')).classe_vide_minutes = 15,
  'h1 : 52 minutes sur 60, il en faut 45 : paye en entier (190), valeurs employees ecrites sur le cours');
SELECT pg_temp.vrai(pg_temp.paie('52') = 95 AND (pg_temp.motifs('52')).minutes_payees = 30,
  'h2 : 30 minutes : paye 30 minutes (95)');
SELECT pg_temp.vrai(pg_temp.paie('53') = 139 AND (pg_temp.motifs('53')).minutes_payees = 44
                AND (pg_temp.motifs('53')).duree_due_minutes = 45,
  'h3 : 44 minutes, une de moins que 45 : paye 44 minutes (139)');

-- ------------------------------------------------------------------
-- 2. La direction change la duree entre deux cours : rien de retroactif
-- ------------------------------------------------------------------
UPDATE public.app_config SET value = '40' WHERE key = 'session_paid_minimum_minutes';
SELECT pg_temp.fermer('54');
SELECT pg_temp.vrai(pg_temp.paie('54') = 190 AND (pg_temp.motifs('54')).duree_due_minutes = 40
                AND (pg_temp.motifs('54')).minutes_payees = 60,
  'h4 : reglage passe a 40, 44 minutes : paye en entier (190), la duree employee (40) ecrite');
SELECT private.pai_due_seance(pg_temp.u('53'), private.pai_politique_au(pg_temp.mois()));
SELECT pg_temp.vrai(pg_temp.paie('53') = 139 AND (pg_temp.motifs('53')).duree_due_minutes = 45,
  'h3 recompte apres le changement : garde 139 et 45 (rien de retroactif)');

-- ------------------------------------------------------------------
-- 3. Reglage illisible : la direction decide, jamais une valeur par defaut
-- ------------------------------------------------------------------
ALTER TABLE public.app_config DISABLE TRIGGER app_config_paie_reglages_h13;
UPDATE public.app_config SET value = '"quarante"' WHERE key = 'session_paid_minimum_minutes';
ALTER TABLE public.app_config ENABLE TRIGGER app_config_paie_reglages_h13;
SELECT pg_temp.fermer('55');
SELECT pg_temp.vrai(pg_temp.paie('55') IS NULL
                AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
                             WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u('55')::text
                               AND q.raison = 'regle_remuneration_absente' AND q.traite_le IS NULL)
                AND private.h1s_seance_json(pg_temp.u('55')) ->> 'cause' = 'reglage_duree_absent',
  'h5 : reglage illisible a la cloture : rien n''est paye, la seance attend la direction (cause « reglage absent »)');
UPDATE public.app_config SET value = '45' WHERE key = 'session_paid_minimum_minutes';
SELECT private.h1s_traiter_seance(pg_temp.u('55'), NULL, 'scenario H13');
SELECT pg_temp.vrai(pg_temp.paie('55') = 190 AND (pg_temp.motifs('55')).duree_due_minutes = 45,
  'h5 : le reglage remis, la seance reprise est payee (190)');

-- ------------------------------------------------------------------
-- 4. Remplacement pendant le cours : chacun ses minutes (point 8)
-- ------------------------------------------------------------------
SELECT pg_temp.fermer(x) FROM unnest(ARRAY['56','57','58','59']) AS x;
SELECT pg_temp.vrai(pg_temp.paie('56') = 190 AND (pg_temp.motifs('56')).duree_source = 'partagee'
                AND (pg_temp.motifs('56')).minutes_mesurees = 60 AND (pg_temp.motifs('56')).minutes_payees = 60
                AND (pg_temp.part('56', 'b1')).role = 'titulaire'
                AND (pg_temp.part('56', 'b1')).minutes_mesurees = 20 AND (pg_temp.part('56', 'b1')).minutes_payees = 20
                AND (pg_temp.part('56', 'b1')).part_mineur = 63
                AND (pg_temp.part('56', 'b2')).role = 'remplacant'
                AND (pg_temp.part('56', 'b2')).minutes_mesurees = 40 AND (pg_temp.part('56', 'b2')).minutes_payees = 40
                AND (pg_temp.part('56', 'b2')).part_mineur = 127,
  'h6 : titulaire 20 min, remplacante 40 min : cours entier (190), 63 et 127, 20 et 40 minutes');
SELECT pg_temp.vrai(pg_temp.paie('57') = 127 AND (pg_temp.motifs('57')).minutes_payees = 40
                AND (pg_temp.part('57', 'b1')).part_mineur = 32 AND (pg_temp.part('57', 'b1')).minutes_payees = 10
                AND (pg_temp.part('57', 'b2')).part_mineur = 95 AND (pg_temp.part('57', 'b2')).minutes_payees = 30,
  'h7 : 10 + 30 = 40 minutes, sous les 45 : 40 minutes payees (127), 32 et 95');
SELECT pg_temp.vrai(pg_temp.paie('58') = 190
                AND (pg_temp.part('58', 'b1')).part_mineur = 190 AND (pg_temp.part('58', 'b1')).minutes_mesurees = 60
                AND (pg_temp.part('58', 'b3')).part_mineur = 0 AND (pg_temp.part('58', 'b3')).minutes_mesurees = 0,
  'h8 : remplacante prise la veille, jamais venue ; la titulaire a fait le cours : tout lui revient (190)');
SELECT pg_temp.vrai(pg_temp.paie('59') = 95 AND (pg_temp.motifs('59')).motif = 'classe_absente_comptee'
                AND (pg_temp.motifs('59')).enseignant_minutes = 60
                AND (pg_temp.part('59', 'b3')).part_mineur = 95,
  'h9 : classe vide, la remplacante prise la veille (attendue au debut) est la 60 minutes : comptee (95, eleve a moitie)');
SELECT pg_temp.vrai((SELECT bool_and(t.somme = pg_temp.paie(t.s))
                       FROM (SELECT right(e.session_id::text, 2) AS s, sum(e.part_mineur) AS somme
                               FROM public.paie_seance_enseignants e
                              WHERE e.session_id IN (pg_temp.u('56'), pg_temp.u('57'), pg_temp.u('58'), pg_temp.u('59'))
                              GROUP BY e.session_id) t),
  'pour chaque cours partage, la somme des parts est le montant ecrit (aucun centime perdu)');
SELECT private.pai_due_seance(pg_temp.u('56'), private.pai_politique_au(pg_temp.mois()));
SELECT pg_temp.vrai((SELECT count(*) = 2 FROM public.tresorerie_mouvements
                      WHERE source_type = 'prestation' AND source_id = pg_temp.u('56')::text)
                AND (pg_temp.part('56', 'b1')).part_mineur = 63,
  'h6 recompte : ni l''argent ni les parts ne changent');

-- ------------------------------------------------------------------
-- 5. Le releve de la direction : une ligne par enseignant compte
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT count(*) = 2 AND sum(r.montant) = 190
          AND bool_and(CASE r.enseignant WHEN pg_temp.u('b1') THEN r.montant = 63 AND r.minutes = 20
                                         WHEN pg_temp.u('b2') THEN r.montant = 127 AND r.minutes = 40 END)
     FROM private.pai_releve_seances(pg_temp.mois()::timestamptz - interval '1 day', pg_temp.mois() + interval '1 month') r
    WHERE r.seance = pg_temp.u('56')),
  'releve h6 : deux lignes, 63 (20 min) a la titulaire, 127 (40 min) a la remplacante');
SELECT pg_temp.vrai(
  (SELECT count(*) = 1 FROM private.pai_releve_seances(pg_temp.mois()::timestamptz - interval '1 day', pg_temp.mois() + interval '1 month') r
    WHERE r.seance = pg_temp.u('58'))
  AND (SELECT r.enseignant = pg_temp.u('b1') FROM private.pai_releve_seances(pg_temp.mois()::timestamptz - interval '1 day', pg_temp.mois() + interval '1 month') r
        WHERE r.seance = pg_temp.u('58')),
  'releve h8 : une ligne, la titulaire (la remplacante absente n''y figure pas)');
SELECT pg_temp.vrai(
  (SELECT sum(p.montant) FROM private.bf1_prestations(pg_temp.u('b2'), pg_temp.mois()::timestamptz - interval '1 day', pg_temp.mois() + interval '1 month') p) = 127 + 95
  AND (SELECT count(*) FROM private.bf1_prestations(pg_temp.u('b1'), pg_temp.mois()::timestamptz - interval '1 day', pg_temp.mois() + interval '1 month') p
        WHERE p.seance IN (pg_temp.u('56'), pg_temp.u('57'), pg_temp.u('58'))) = 3,
  'prestations : la remplacante a ses deux parts (222) ; la titulaire a ses trois cours');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM private.pai_points_manquants(pg_temp.u('b1'), pg_temp.mois()) x
               WHERE x.seance IN (pg_temp.u('56'), pg_temp.u('57'))),
  'point de fin de seance : jamais attendu de la titulaire remplacee (h6, h7)');

-- ------------------------------------------------------------------
-- 6. Ce que lit l'enseignant : sa part, ses minutes, la phrase du cours
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai(
  (SELECT d -> 'duree' = jsonb_build_object('cas', 'entier', 'mesurees', 52, 'fenetre', 60, 'due', 45, 'payees', 60)
     FROM (SELECT pg_temp.seance_json(public.mes_durees_payees_enseignant(pg_temp.mois()), '51') AS d) q),
  'phrase h1 : « Paye en entier : vous etiez la 52 minutes sur 60, il en faut 45 »');
SELECT pg_temp.vrai(
  (SELECT d -> 'duree' = jsonb_build_object('cas', 'partiel', 'mesurees', 30, 'fenetre', 60, 'due', 45, 'payees', 30)
     FROM (SELECT pg_temp.seance_json(public.mes_durees_payees_enseignant(pg_temp.mois()), '52') AS d) q),
  'phrase h2 : « Paye 30 minutes : vous etiez la 30 minutes sur 60 »');
SELECT pg_temp.vrai(
  (SELECT d -> 'duree' = jsonb_build_object('cas', 'partage', 'role', 'titulaire', 'mesurees', 20, 'autres', 40,
                                            'payees', 20, 'fenetre', 60, 'due', 45)
          AND (d ->> 'minutesPayees')::int = 20 AND (d ->> 'minutesConnectees')::int = 20
     FROM (SELECT pg_temp.seance_json(public.mes_durees_payees_enseignant(pg_temp.mois()), '56') AS d) q),
  'phrase h6 titulaire : « Vous avez fait 20 minutes de ce cours, un remplacant a fait 40 minutes : paye 20 minutes »');
SELECT pg_temp.vrai(
  (SELECT d -> 'duree' ->> 'cas' = 'entier' FROM (SELECT pg_temp.seance_json(public.mes_durees_payees_enseignant(pg_temp.mois()), '58') AS d) q),
  'phrase h8 : la remplacante n''est pas venue : un cours entier, pas un partage');
SELECT pg_temp.vrai(
  (SELECT (s #>> '{montant,mineur}')::int = 63 AND (s ->> 'enRemplacement')::boolean = false
          AND (SELECT (e #>> '{montant,mineur}')::int FROM jsonb_array_elements(s -> 'eleves') e) = 63
     FROM (SELECT pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '56') AS s) q),
  'revenus de la titulaire : h6 vaut 63, et la part de l''eleve est 63');
SELECT pg_temp.vrai(
  (SELECT (SELECT (e #>> '{part,mineur}')::int FROM jsonb_array_elements(s -> 'eleves') e) = 63
          AND (s ->> 'classeVideMinutes')::int = 15 AND (s ->> 'presenceMinutes')::int = 10
     FROM (SELECT pg_temp.seance_json(public.mes_motifs_paie_enseignant(pg_temp.mois()) -> 'seances', '56') AS s) q),
  'motifs de la titulaire : la part de l''eleve dans son montant (63), les reglages employes (10, 15)');
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SELECT pg_temp.vrai(
  (SELECT d -> 'duree' = jsonb_build_object('cas', 'partage', 'role', 'remplacant', 'mesurees', 40, 'autres', 20,
                                            'payees', 40, 'fenetre', 60, 'due', 45)
     FROM (SELECT pg_temp.seance_json(public.mes_durees_payees_enseignant(pg_temp.mois()), '56') AS d) q),
  'phrase h6 remplacante : 40 minutes faites, 20 par la titulaire, payee 40 minutes');
SELECT pg_temp.vrai(
  (SELECT (s #>> '{montant,mineur}')::int = 127 AND (s ->> 'enRemplacement')::boolean
     FROM (SELECT pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '56') AS s) q)
  AND (SELECT (SELECT (e #>> '{part,mineur}')::int FROM jsonb_array_elements(s -> 'eleves') e) = 127
         FROM (SELECT pg_temp.seance_json(public.mes_motifs_paie_enseignant(pg_temp.mois()) -> 'seances', '56') AS s) q)
  AND jsonb_array_length(public.mes_revenus_mois_disponibles()) >= 1,
  'revenus de la remplacante : h6 vaut 127, en remplacement, et son mois est disponible');
SELECT pg_temp.vrai(
  (SELECT pg_temp.seance_json(public.mes_revenus_enseignant(pg_temp.mois()) -> 'seances', '51') IS NULL),
  'la remplacante ne voit pas les cours ou elle n''a rien fait');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.mes_durees_payees_enseignant(NULL)$q$, '42501'),
  'anonyme refuse');
RESET ROLE;

-- ------------------------------------------------------------------
-- 7. Le calcul reste au serveur
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT bool_and(NOT has_function_privilege(r, f, 'EXECUTE'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'public']) AS r,
                            unnest(ARRAY['private.h13_reglage(text)', 'private.h13_mesures(uuid)',
                                         'private.h13_montant_enseignant(uuid,uuid)',
                                         'private.h13_parts_eleves(uuid,uuid)',
                                         'private.h13_duree_json(uuid,uuid,integer)']) AS f),
  'droits : les fonctions H13 du calcul sont fermees aux comptes');
SELECT pg_temp.vrai((SELECT bool_and(NOT has_table_privilege(r, 'public.paie_seance_enseignants', 'SELECT'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'service_role', 'agent_ro']) AS r)
                AND (SELECT c.relrowsecurity FROM pg_class c WHERE c.oid = 'public.paie_seance_enseignants'::regclass),
  'table nouvelle : RLS active, aucun droit pour les roles de l''application');

\o
ROLLBACK;
