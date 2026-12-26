-- PAIE-45-47 (11/12/2026, migration 20261211143000) : 45 % enfant, 47 % adulte,
-- eleve absent paye a moitie quand son mois est paye, classe entiere absente
-- due seulement sur preuve de presence de l'enseignant.
-- Decision du directeur du 03/12/2026 (docs/current/DECISION-TARIFS-2026-10-18.md).
--
-- Le scenario fixe lui-meme les dates des politiques (v2.3.0 en vigueur le
-- premier jour du mois courant, les precedentes loin dans le passe) : il ne
-- depend pas de la date du jour. Reglages lus : presence 10 minutes, absent
-- mois paye 500 pour mille, mois non paye 0, preuve de classe vide 15
-- minutes, retard tolere 8 minutes (le guide, lu dans remplacement.perte_acces_minutes depuis
-- GUIDE-PRIME ; la colonne classe_vide_retard_max_minutes garde 5). Taux : enfant 190, adulte 157.
--
-- Eleves : e1, e2, e4 ont leur mois PAYE (facture financee, total positif) ;
-- e3 (facture financee a zero), e5 (facture a financer) et e6 (aucune
-- facture) ne l'ont pas.
--
--  s71 enfant 60 : e1 present                                   -> 190
--  s72 adulte 90 : e1 present                                   -> 236 (157 x 1,5)
--  s73 enfant    : e1 present, e2 absent mois paye               -> 190 + 95 = 285
--  s74 enfant    : e1 present, e3 absent mois non paye           -> 190, e3 : rien
--  s75 enfant    : e1 present, e4 9 min (paye), e5 9 min (non)   -> 285
--  s76 enfant    : e6 exactement 10 min, mois non paye           -> 190 (present)
--  s77 enfant    : e2, e4 absents (payes), enseignant 60 min     -> 190 (classe comptee)
--  s78 enfant    : idem, enseignant 10 min seulement             -> rien (sans preuve)
--  s79 enfant    : idem, enseignant arrive 20 min en retard      -> rien (sans preuve)
--  s7a enfant    : e3, e5 absents (non payes), enseignant la     -> rien (aucun eleve a jour)
--  s7b enfant    : e2 absent (paye), enseignant entre a 5 min    -> 95 (tolerance : pile)
--  s7c adulte 90 : e1 present, e2 absent (paye)                  -> 353 : 236 + 117
--  s70 mois passe, v2.2.0 : e1 present, e2 absent (paye)         -> 199, ancien calcul, aucun motif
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
  $$ SELECT ('b9200000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.motif(p_seance text) RETURNS text LANGUAGE sql AS
  $$ SELECT m.motif FROM public.paie_seances_motifs m WHERE m.session_id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.eleve(p_seance text, p_eleve text) RETURNS public.paie_seance_eleves LANGUAGE sql AS
  $$ SELECT e FROM public.paie_seance_eleves e
      WHERE e.session_id = pg_temp.u(p_seance) AND e.profile_id = pg_temp.u(p_eleve) $$;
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
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.mois(),
  pg_temp.refuse(text, text), pg_temp.u(text) TO authenticated, anon;

-- Les dates des politiques : v2.3.0 en vigueur ce mois-ci, les autres bien avant.
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01'
    WHEN 'v2.1.0' THEN DATE '2000-03-01' WHEN 'v2.2.0' THEN DATE '2000-04-01'
    WHEN 'v2.3.0' THEN pg_temp.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
-- GUIDE-PRIME (20261211210000) : la paie anticipee de v2.3.0 (01/12/2026) suit la date fixee ici, pour
-- que le scenario ne depende pas de la date du jour (le mois passe reste sous v2.2.0).
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = pg_temp.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;

-- ------------------------------------------------------------------
-- 0. La politique et ses reglages
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT p.version = 'v2.3.0' AND p.taux_eleve_heure_enfant_mineur = 190
                       AND p.taux_eleve_heure_adulte_mineur = 157
                       AND p.plafond_eleve_heure_enfant_mineur = 190 AND p.plafond_eleve_heure_adulte_mineur = 157
                       FROM private.fac_politique_au(pg_temp.mois()) p),
  'politique en vigueur : v2.3.0, 1,90 $ par eleve present et par heure (enfant), 1,57 $ (adulte)');
SELECT pg_temp.vrai((SELECT p.taux_eleve_heure_enfant_mineur = 199 AND p.taux_eleve_heure_adulte_mineur = 157
                       FROM public.politiques_commerciales p WHERE p.version = 'v2.2.0'),
  'v2.2.0 inchangee : 1,99 $ et 1,57 $, un mois deja ecrit garde son taux');
SELECT pg_temp.vrai((SELECT p.duree_due_enfant_minutes = 45 AND p.duree_due_adulte_minutes = 70
                            AND p.tarif_enfant_mineur = 5500 AND p.tarif_adulte_mineur = 6500
                       FROM public.politiques_commerciales p WHERE p.version = 'v2.3.0'),
  'v2.3.0 : prix 55 $ et 65 $ et durees dues 45 et 70 minutes comme v2.2.0');
SELECT pg_temp.vrai((SELECT x.part_enfant_pour_mille = 450 AND x.part_adulte_pour_mille = 470
                       FROM public.politique_part_enseignant x WHERE x.politique_version = 'v2.3.0')
                AND (SELECT x.part_enfant_pour_mille = 470 FROM public.politique_part_enseignant x
                      WHERE x.politique_version = 'v2.2.0'),
  'part de l''enseignant : 45 % enfant, 47 % adulte pour v2.3.0 ; v2.2.0 garde 47 %');
SELECT pg_temp.vrai((SELECT g.presence_minutes_min = 10 AND g.absent_mois_paye_pour_mille = 500
                            AND g.absent_mois_non_paye_pour_mille = 0 AND g.classe_vide_preuve_minutes = 15
                            AND g.classe_vide_retard_max_minutes = 5
                       FROM public.politique_regles_paie g WHERE g.politique_version = 'v2.3.0')
                AND NOT EXISTS (SELECT 1 FROM public.politique_regles_paie g WHERE g.politique_version <> 'v2.3.0'),
  'reglages : 10 minutes, moitie si le mois est paye, rien sinon, preuve de 15 minutes ; aucune version passee n''en a');
SELECT pg_temp.vrai((SELECT (SELECT sum((e ->> 'pour_mille')::int) FROM jsonb_array_elements(r.postes) e) = 1000
                            AND (SELECT (e ->> 'pour_mille')::int FROM jsonb_array_elements(r.postes) e WHERE e ->> 'poste' = 'enseignant') = 460
                       FROM public.repartitions_paiement r WHERE r.politique_version = 'v2.3.0'),
  'repartition montree aux familles : somme 1000, enseignant 460 pour mille');
SELECT pg_temp.vrai(pg_temp.refuse($q$UPDATE public.politique_regles_paie SET presence_minutes_min = 1$q$, '42501'),
  'une ligne de reglages ne se modifie pas');

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'p45-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','d1','e1','e2','e3','e4','e5','e6']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role IN ('student', 'guardian') THEN pg_temp.u('f1') END,
       x.prenom, 'P45', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','P45-ADM-01','admin','Direction'),
   ('b1','P45-ENS-01','teacher','Maryam'),
   ('b2','P45-ENS-02','teacher','Khadija'),
   ('d1','P45-TUT-01','guardian','Amina'),
   ('e1','P45-ELV-01','student','Yasmine'),
   ('e2','P45-ELV-02','student','Nour'),
   ('e3','P45-ELV-03','student','Hana'),
   ('e4','P45-ELV-04','student','Salma'),
   ('e5','P45-ELV-05','student','Lina'),
   ('e6','P45-ELV-06','student','Zaynab')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2','e3','e4','e5','e6']) AS x;
-- Les classes a 3 h, jamais a 8 h : au debut d'un mois, les seances posees plus bas (les douze premiers jours, 8 h) sont
-- encore a venir, et tombaient sur la classe materialisee le meme jour (25/12/2026).
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'An-Nour P45', 1, 3, 'Europe/Paris'),
 (pg_temp.u('c2'), pg_temp.u('b1'), 'adulte', 6, 'Al-Fajr P45', 2, 3, 'Europe/Paris');

-- Le mois : e1, e2, e4 payes (financee, total positif) ; e3 financee a zero ;
-- e5 a financer ; e6 aucune facture. Le mois passe : aucune facture (l'ancien
-- calcul n'en lit pas).
INSERT INTO public.wallets(id, household_id, currency) VALUES (pg_temp.u('d9'), pg_temp.u('f1'), 'USD');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id, confirme_par_prestataire_le)
SELECT pg_temp.u('d9'), 5500, 'USD', 'credit', pg_temp.u(x), now() FROM unnest(ARRAY['e1','e2','e4']) AS x;
INSERT INTO public.factures_mensuelles
  (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
SELECT pg_temp.u(x.id), pg_temp.u('f1'), pg_temp.mois(), 'v2.3.0', 'USD', 1, '[]'::jsonb, x.total, 'a_financer'
  FROM (VALUES ('e1', 5500), ('e2', 5500), ('e4', 5500), ('e3', 0), ('e5', 5500)) AS x(id, total);
SELECT private.fac_financer_profil(pg_temp.u(x)) FROM unnest(ARRAY['e1','e2','e3','e4','e5']) AS x;
SELECT pg_temp.vrai((SELECT count(*) = 4 FROM public.factures_mensuelles WHERE statut = 'financee')
                AND (SELECT statut = 'a_financer' FROM public.factures_mensuelles WHERE profile_id = pg_temp.u('e5')),
  'fixture : quatre factures financees (e1, e2, e4 et e3 a zero), celle d''e5 reste a financer');

-- Les seances : une par jour, passees, dans le mois ; s70 le mois precedent.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'),
       pg_temp.mois() + x.jour * interval '1 day' + interval '8 hours',
       pg_temp.mois() + x.jour * interval '1 day' + interval '8 hours' + x.duree * interval '1 minute',
       'planned', pg_temp.u(x.classe)
  FROM (VALUES ('71', 0, 60, 'c1'), ('72', 1, 90, 'c2'), ('73', 2, 60, 'c1'), ('74', 3, 60, 'c1'),
               ('75', 4, 60, 'c1'), ('76', 5, 60, 'c1'), ('77', 6, 60, 'c1'), ('78', 7, 60, 'c1'),
               ('79', 8, 60, 'c1'), ('7a', 9, 60, 'c1'), ('7b', 10, 60, 'c1'), ('7c', 11, 90, 'c2')) AS x(id, jour, duree, classe);
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
VALUES (pg_temp.u('70'), pg_temp.u('b1'),
        pg_temp.mois() - interval '20 days' + interval '8 hours',
        pg_temp.mois() - interval '20 days' + interval '9 hours', 'planned', pg_temp.u('c1'));
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x.s), pg_temp.u(x.e), 'student'::public.participant_role
  FROM (VALUES ('71','e1'), ('72','e1'), ('73','e1'), ('73','e2'), ('74','e1'), ('74','e3'),
               ('75','e1'), ('75','e4'), ('75','e5'), ('76','e6'), ('76','e3'),
               ('77','e2'), ('77','e4'), ('78','e2'), ('78','e4'), ('79','e2'), ('79','e4'),
               ('7a','e3'), ('7a','e5'), ('7b','e2'), ('7c','e1'), ('7c','e2'),
               ('70','e1'), ('70','e2')) AS x(s, e);

INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    -- Enseignante : presente toute la seance, sauf s78 (10 min), s79 (arrive
    -- a 20 min), s7b (arrive a 5 min pile).
    (1,'71','b1','joined',0), (2,'71','b1','left',3600),
    (3,'72','b1','joined',0), (4,'72','b1','left',5400),
    (5,'73','b1','joined',0), (6,'73','b1','left',3600),
    (7,'74','b1','joined',0), (8,'74','b1','left',3600),
    (9,'75','b1','joined',0), (10,'75','b1','left',3600),
    (11,'76','b1','joined',0), (12,'76','b1','left',3600),
    (13,'77','b1','joined',0), (14,'77','b1','left',3600),
    (15,'78','b1','joined',0), (16,'78','b1','left',600),
    (17,'79','b1','joined',1200), (18,'79','b1','left',3600),
    (19,'7a','b1','joined',0), (20,'7a','b1','left',3600),
    (21,'7b','b1','joined',300), (22,'7b','b1','left',3600),
    (23,'7c','b1','joined',0), (24,'7c','b1','left',5400),
    (25,'70','b1','joined',0), (26,'70','b1','left',3600),
    -- Eleves connectes : e1 toute la seance, e6 pile 10 minutes, e4 et e5
    -- 9 minutes (s75). Les autres ne se connectent jamais.
    (30,'71','e1','joined',0), (31,'71','e1','left',3600),
    (32,'72','e1','joined',0), (33,'72','e1','left',5400),
    (34,'73','e1','joined',0), (35,'73','e1','left',3600),
    (36,'74','e1','joined',0), (37,'74','e1','left',3600),
    (38,'75','e1','joined',0), (39,'75','e1','left',3600),
    (40,'75','e4','joined',0), (41,'75','e4','left',540),
    (42,'75','e5','joined',0), (43,'75','e5','left',540),
    (44,'76','e6','joined',0), (45,'76','e6','left',600),
    (46,'7c','e1','joined',0), (47,'7c','e1','left',5400),
    (48,'70','e1','joined',0), (49,'70','e1','left',3600)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;

-- Cloture : « ended » declenche la paie.
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'b9200000-0000-4000-8000-0000000000__';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'b9200000-0000-4000-8000-0000000000__';
UPDATE public.sessions s
   SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
 WHERE s.id::text LIKE 'b9200000-0000-4000-8000-0000000000__';
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

-- ------------------------------------------------------------------
-- 1. Un eleve present, enfant et adulte
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('71') = 190 AND pg_temp.motif('71') = 'normale'
                AND (pg_temp.eleve('71', 'e1')).motif = 'present' AND (pg_temp.eleve('71', 'e1')).part_mineur = 190,
  's71 enfant present : 190 x 60 / 60 = 190 (45 % du prix), motif « present »');
SELECT pg_temp.vrai(pg_temp.paie('72') = 236 AND (pg_temp.eleve('72', 'e1')).part_mineur = 236,
  's72 adulte present, 90 minutes : round(157 x 90 / 60) = 236 (47 % du prix)');

-- ------------------------------------------------------------------
-- 2. Un absent : moitie si le mois est paye, rien sinon
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('73') = 285
                AND (pg_temp.eleve('73', 'e1')).part_mineur = 190
                AND (pg_temp.eleve('73', 'e2')).motif = 'absent_moitie'
                AND (pg_temp.eleve('73', 'e2')).part_mineur = 95
                AND (pg_temp.eleve('73', 'e2')).mois_paye,
  's73 absent mois paye : moitie (95) en plus du present (190) = 285');
SELECT pg_temp.vrai(pg_temp.paie('74') = 190
                AND (pg_temp.eleve('74', 'e3')).motif = 'absent_rien'
                AND (pg_temp.eleve('74', 'e3')).part_mineur = 0
                AND NOT (pg_temp.eleve('74', 'e3')).mois_paye,
  's74 absent mois non paye (facture financee a zero) : rien, la seance reste a 190');

-- ------------------------------------------------------------------
-- 3. Presence partielle et seuil de 10 minutes
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('75') = 285
                AND (pg_temp.eleve('75', 'e4')).motif = 'partielle_moitie' AND (pg_temp.eleve('75', 'e4')).minutes = 9
                AND (pg_temp.eleve('75', 'e4')).part_mineur = 95
                AND (pg_temp.eleve('75', 'e5')).motif = 'partielle_rien' AND (pg_temp.eleve('75', 'e5')).part_mineur = 0
                AND (pg_temp.eleve('75', 'e5')).minutes = 9,
  's75 neuf minutes : presence partielle, compte absent (moitie si le mois est paye, rien sinon)');
SELECT pg_temp.vrai(pg_temp.paie('76') = 190
                AND (pg_temp.eleve('76', 'e6')).motif = 'present' AND (pg_temp.eleve('76', 'e6')).minutes = 10
                AND NOT (pg_temp.eleve('76', 'e6')).mois_paye
                AND (pg_temp.eleve('76', 'e3')).motif = 'absent_rien',
  's76 exactement 10 minutes : present, paye en entier meme sans mois paye');

-- ------------------------------------------------------------------
-- 4. Classe entiere absente
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('77') = 190 AND pg_temp.motif('77') = 'classe_absente_comptee'
                AND (SELECT enseignant_minutes = 60 FROM public.paie_seances_motifs WHERE session_id = pg_temp.u('77'))
                AND (pg_temp.eleve('77', 'e2')).part_mineur = 95 AND (pg_temp.eleve('77', 'e4')).part_mineur = 95,
  's77 classe vide, enseignant present 60 minutes : seance comptee, 190 (deux absents a moitie)');
SELECT pg_temp.vrai(pg_temp.paie('78') IS NULL AND pg_temp.motif('78') = 'classe_absente_sans_preuve'
                AND (SELECT enseignant_minutes = 10 FROM public.paie_seances_motifs WHERE session_id = pg_temp.u('78'))
                AND (pg_temp.eleve('78', 'e2')).part_mineur = 0 AND (pg_temp.eleve('78', 'e2')).poids_pour_mille = 0,
  's78 classe vide, enseignant 10 minutes seulement : rien n''est du, motif « sans preuve »');
SELECT pg_temp.vrai(pg_temp.paie('79') IS NULL AND pg_temp.motif('79') = 'classe_absente_sans_preuve'
                AND (SELECT enseignant_minutes = 40 FROM public.paie_seances_motifs WHERE session_id = pg_temp.u('79')),
  's79 classe vide, enseignant arrive 20 minutes en retard (40 minutes dans la salle) : pas a l''heure, rien');
SELECT pg_temp.vrai(pg_temp.paie('7a') IS NULL AND pg_temp.motif('7a') = 'classe_absente_aucun_eleve_a_jour',
  's7a classe vide, aucun eleve a jour de son mois : rien, motif « aucun eleve a jour »');
SELECT pg_temp.vrai(pg_temp.paie('7b') = 95 AND pg_temp.motif('7b') = 'classe_absente_comptee',
  's7b enseignant entre a 5 minutes (avant les 8 minutes du guide) et reste 55 minutes : comptee, moitie pour e2 = 95');

-- ------------------------------------------------------------------
-- 5. Le partage d'un montant entre les eleves ne perd pas un centime
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('7c') = 353
                AND (pg_temp.eleve('7c', 'e1')).part_mineur = 236 AND (pg_temp.eleve('7c', 'e2')).part_mineur = 117,
  's7c adulte, un present et un absent paye : round(157 x 1500 x 90 / 60000) = 353, parts 236 + 117');
SELECT pg_temp.vrai(
  (SELECT bool_and(t.somme = t.montant) AND count(*) = 12
     FROM (SELECT m.session_id, (SELECT sum(e.part_mineur) FROM public.paie_seance_eleves e WHERE e.session_id = m.session_id) AS somme,
                  coalesce(pg_temp.paie(right(m.session_id::text, 2)), 0) AS montant
             FROM public.paie_seances_motifs m) t),
  'pour chaque seance (12), la somme des parts des eleves est egale au montant ecrit');
SELECT pg_temp.vrai(
  (SELECT bool_and(private.pai_minutes_payees(s.id, private.fac_politique_au(pg_temp.mois())) = CASE WHEN s.id = pg_temp.u('72') OR s.id = pg_temp.u('7c') THEN 90 ELSE 60 END)
     FROM public.sessions s WHERE s.id IN (pg_temp.u('71'), pg_temp.u('72'), pg_temp.u('73'), pg_temp.u('77'), pg_temp.u('7c'))),
  'la duree payee reste affirmable avec des absents a moitie (garde de coherence lue sur les poids ecrits)');

-- ------------------------------------------------------------------
-- 6. Un mois deja ecrit sous v2.2.0 : ancien calcul, aucun motif
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('70') = 199 AND pg_temp.motif('70') IS NULL
                AND NOT EXISTS (SELECT 1 FROM public.paie_seance_eleves WHERE session_id = pg_temp.u('70')),
  's70 mois passe sous v2.2.0 : 199 comme avant, l''absente ne compte pas, aucun motif ecrit');

-- ------------------------------------------------------------------
-- 7. Une seconde cloture n'ecrit rien de plus
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT count(*) FROM public.tresorerie_mouvements WHERE source_type = 'prestation'
                       AND regle = 'remuneration_due' AND source_id LIKE 'b9200000-%') = 10,
  'dix seances payees, s70 compris (s78, s79, s7a ne paient rien)');
SELECT private.pai_due_seance(pg_temp.u('73'), private.fac_politique_au(pg_temp.mois()));
SELECT pg_temp.vrai((SELECT count(*) FROM public.tresorerie_mouvements WHERE source_type = 'prestation'
                       AND regle = 'remuneration_due' AND source_id LIKE 'b9200000-%') = 10
                AND pg_temp.paie('73') = 285 AND (pg_temp.eleve('73', 'e2')).part_mineur = 95,
  'rejouer le calcul d''une seance close ne duplique ni l''argent ni les motifs');

-- ------------------------------------------------------------------
-- 8. Ce que lit l'ecran de paie, et qui peut le lire
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((SELECT j -> 'regle' ->> 'presenceMinutes' = '10' AND j -> 'regle' ->> 'classeVideMinutes' = '15'
                            AND j -> 'regle' ->> 'absentMoisPayePourMille' = '500'
                            AND jsonb_array_length(j -> 'seances') = 12
                       FROM (SELECT public.mes_motifs_paie_enseignant(pg_temp.mois()) AS j) q),
  'lecture : la regle du mois (10, 15 minutes, 500 pour mille) et 12 seances avec motif (s70 : mois passe, sans motif, hors mois)') ;
SELECT pg_temp.vrai((SELECT (s ->> 'motif') = 'classe_absente_comptee'
                            AND (SELECT (e -> 'part' ->> 'mineur')::int FROM jsonb_array_elements(s -> 'eleves') e
                                  WHERE e ->> 'eleveId' = pg_temp.u('e2')::text) = 95
                            AND (SELECT e ->> 'motif' FROM jsonb_array_elements(s -> 'eleves') e
                                  WHERE e ->> 'eleveId' = pg_temp.u('e2')::text) = 'absent_moitie'
                       FROM (SELECT x AS s FROM jsonb_array_elements(public.mes_motifs_paie_enseignant(pg_temp.mois()) -> 'seances') x
                              WHERE x ->> 'seanceId' = pg_temp.u('7b')::text) q),
  'lecture : s7b, motif de la seance, motif et part (95) de l''eleve, devise comprise');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.mes_motifs_paie_enseignant(NULL, 'b9200000-0000-4000-8000-0000000000b2')$q$, '42501'),
  'lecture : un enseignant ne lit pas les motifs d''un autre');
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SELECT pg_temp.vrai((SELECT jsonb_array_length(public.mes_motifs_paie_enseignant(pg_temp.mois()) -> 'seances') = 0),
  'lecture : un autre enseignant ne voit rien des seances de Maryam');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.mes_motifs_paie_enseignant(NULL, NULL)$q$, '22023'),
  'lecture : la direction doit designer l''enseignant');
SELECT pg_temp.vrai((SELECT jsonb_array_length(public.mes_motifs_paie_enseignant(pg_temp.mois(), pg_temp.u('b1')) -> 'seances') = 12),
  'lecture : la direction lit l''enseignant designe');
SELECT pg_temp.qui(pg_temp.u('e1'), 'student');
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.mes_motifs_paie_enseignant(NULL)$q$, '42501'),
  'lecture : un eleve est refuse');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.refuse($q$SELECT public.mes_motifs_paie_enseignant(NULL)$q$, '42501'),
  'lecture : anonyme refuse (pas de droit EXECUTE)');
RESET ROLE;

-- ------------------------------------------------------------------
-- 9. Le calcul reste au serveur
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT bool_and(NOT has_function_privilege(r, f, 'EXECUTE'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'public', 'agent_ro']) AS r,
                            unnest(ARRAY['private.pai_poids_eleves(uuid,public.politique_regles_paie)',
                                         'private.pai_preuve_classe_vide(uuid,public.politique_regles_paie,numeric)',
                                         'private.pai_minutes_payees(uuid,public.politiques_commerciales)',
                                         'private.pai_due_seance(uuid,public.politiques_commerciales)']) AS f),
  'droits : les quatre fonctions du calcul sont fermees a authenticated, anon, public et agent_ro');
SELECT pg_temp.vrai((SELECT bool_and(NOT has_table_privilege(r, t, 'SELECT') AND NOT has_table_privilege(r, t, 'INSERT')
                                     AND NOT has_table_privilege(r, t, 'UPDATE'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'service_role', 'agent_ro']) AS r,
                            unnest(ARRAY['public.politique_regles_paie', 'public.paie_seances_motifs',
                                         'public.paie_seance_eleves']) AS t)
                AND (SELECT bool_and(c.relrowsecurity) FROM pg_class c
                      WHERE c.oid IN ('public.politique_regles_paie'::regclass, 'public.paie_seances_motifs'::regclass,
                                      'public.paie_seance_eleves'::regclass)),
  'tables nouvelles : RLS active, aucun droit pour les roles de l''application');

\o
ROLLBACK;
