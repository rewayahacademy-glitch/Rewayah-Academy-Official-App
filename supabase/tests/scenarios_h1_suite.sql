-- H1-SUITE (18/12/2026, migrations 20261218100000 et 20261218110000) : celui
-- qui doit etre paye peut etre paye ; celui qui doit recuperer l'argent voit
-- ou en est son remboursement. Carte des consequences :
-- docs/current/HARMONISATION-2026-12-17/H1-SUITE.md.
--
-- Politiques reelles du depot, sans deplacement : octobre 2026 = v1.0.0 (sans
-- taux par eleve), novembre 2026 = v2.1.0 (199 / 157, ancienne regle).
--
--  s1 24/10 enfant : enseignante et eleve presentes 60 minutes -> file
--     « regle absente » (politique sans taux) ; la direction fixe 250. Puis
--     une ligne restee ouverte sur la seance payee : aucun geste n'y ecrit de
--     decision (« deja payee »).
--  s2 25/10 enfant : comme s1, avec en plus la ligne historique « duree
--     indeterminee » (deux lignes) ; un montant ferme les deux.
--  s8 24/10 enfant, forme reelle d'octobre en production : duree « finance »
--     de 0 minute (cloture a 23 h 30), enseignante mesuree 10 minutes, eleve
--     inscrite jamais mesuree -> reste dans la file (la direction fixe 100).
--  s3 14/11 enfant : personne de mesure (ni l'enseignante ni l'eleve) -> la
--     seance part a la direction (une panne de mesure ne se confond jamais
--     avec « rien n'est du ») ; ni reprendre ni aucune regle ne la ferme.
--  s4 14/11 enfant : comme s3, deja dans la file (etat d'avant ce lot).
--     s3 et s4 : fermees par le bloc d'installation (rejoue ici), le seul
--     geste qui ferme une seance ou personne n'est mesure ; trace et audit.
--  s7 15/11 enfant : enseignante mesuree 60 minutes, eleve absente -> rien
--     n'est du, certain ; la ligne d'avant ce lot se ferme par
--     reprendre_alimentation_tresorerie.
--  s5 16/11 enfant : enseignante non mesuree, eleve presente -> file « duree
--     indeterminee » ; la direction retient la fenetre (60) : 199.
--  s6 17/11 enfant : echec technique, personne -> reste dans la file meme sans
--     eleve ; une duree tranchee donne 0 et ferme la seance.
--  s9, s0a, s0b 18-20/11 : personne de mesure, creees apres l'installation :
--     le bloc d'installation, rejoue, refuserait d'en fermer plus de 2.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations ;
-- rejoue aussi le fichier 20261218100000 (\ir) pour eprouver son bloc 9.
-- Tout est annule a la fin. Un echec leve 'ROUGE : ...'. Contre-epreuve :
-- PGOPTIONS='-c h1s.contre=on' et \set ON_ERROR_ROLLBACK on : chaque echec
-- est dit (NOTICE 'ROUGE : ...') sans arreter le fichier.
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
    IF pg_catalog.current_setting('h1s.contre', true) = 'on' THEN
      RAISE NOTICE 'ROUGE : %', p_label;
      RETURN;
    END IF;
    RAISE EXCEPTION 'ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_aal text DEFAULT 'aal1') RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', p_aal, 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('test.uid', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

-- Personne de connecte : le contexte d'une migration en production.
CREATE FUNCTION pg_temp.personne() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', '', true);
  PERFORM pg_catalog.set_config('test.uid', '', true);
  PERFORM pg_catalog.set_config('request.jwt.claims', '', true);
  PERFORM pg_catalog.set_config('test.jwt', '', true);
END $$;

-- Le code SQLSTATE d'un appel, ou 'ok'.
CREATE FUNCTION pg_temp.code(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN 'ok';
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE;
END $$;

-- Le code et le message d'un appel, ou 'ok'.
CREATE FUNCTION pg_temp.erreur(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN 'ok';
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE || ' ' || SQLERRM;
END $$;

CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b9180000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.ouvertes(p_seance text) RETURNS integer LANGUAGE sql AS
  $$ SELECT count(*)::integer FROM public.tresorerie_a_reprendre q
      WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u(p_seance)::text AND q.traite_le IS NULL $$;
CREATE FUNCTION pg_temp.lignes(p_seance text) RETURNS integer LANGUAGE sql AS
  $$ SELECT count(*)::integer FROM public.tresorerie_a_reprendre q
      WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u(p_seance)::text $$;
-- La seance telle que la lecture de la direction la rend (null si absente).
CREATE FUNCTION pg_temp.ligne(p_lecture jsonb, p_seance text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM pg_catalog.jsonb_array_elements(p_lecture -> 'seances') x
      WHERE x ->> 'seanceId' = pg_temp.u(p_seance)::text $$;
-- La lecture de la direction, prise maintenant (direction, aal2).
CREATE FUNCTION pg_temp.lecture() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
  EXECUTE 'SET LOCAL ROLE authenticated';
  v := public.paie_seances_a_regler();
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
-- Rouvre la ligne « duree indeterminee » d'une seance (une ligne restee
-- ouverte, comme en production).
CREATE FUNCTION pg_temp.rouvrir(p_seance text) RETURNS void LANGUAGE sql AS $$
  UPDATE public.tresorerie_a_reprendre q
     SET traite_le = NULL, traite_par = NULL, traite_systeme = NULL, traite_motif = NULL
   WHERE q.source_type = 'prestation' AND q.source_id = pg_temp.u(p_seance)::text
     AND q.raison = 'duree_indeterminee' $$;
-- Cree et clot des seances de novembre ou personne n'est mesure.
CREATE FUNCTION pg_temp.seances_sans_mesure(p_ids text[], p_jour date) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
  SELECT pg_temp.u(x), pg_temp.u('b1'), (p_jour + (n::integer - 1))::timestamp AT TIME ZONE 'UTC' + interval '8 hours',
         (p_jour + (n::integer - 1))::timestamp AT TIME ZONE 'UTC' + interval '9 hours', 'planned', pg_temp.u('c1')
    FROM unnest(p_ids) WITH ORDINALITY AS t(x, n);
  INSERT INTO public.session_participants(session_id, profile_id, role)
  SELECT pg_temp.u(x), pg_temp.u('e1'), 'student'::public.participant_role FROM unnest(p_ids) AS x;
  ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
  UPDATE public.sessions SET status = 'preflight' WHERE id IN (SELECT pg_temp.u(x) FROM unnest(p_ids) x);
  UPDATE public.sessions SET status = 'in_progress' WHERE id IN (SELECT pg_temp.u(x) FROM unnest(p_ids) x);
  UPDATE public.sessions s SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
   WHERE s.id IN (SELECT pg_temp.u(x) FROM unnest(p_ids) x);
  ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;
END $$;

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT p.version = 'v1.0.0' AND p.taux_eleve_heure_enfant_mineur IS NULL
                       FROM private.pai_politique_au('2026-10-24') p),
  'octobre 2026 : politique v1.0.0, sans taux par eleve');
SELECT pg_temp.vrai((SELECT p.taux_eleve_heure_enfant_mineur = 199
                       AND NOT EXISTS (SELECT 1 FROM public.politique_regles_paie g WHERE g.politique_version = p.version)
                       FROM private.pai_politique_au('2026-11-14') p),
  'novembre 2026 : 199 par eleve present et par heure, ancienne regle (sans poids)');

INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'h1s-' || x || '@test.invalid' FROM unnest(ARRAY['a1','a2','a3','b1','d1','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role IN ('student', 'guardian') THEN pg_temp.u('f1') END,
       x.prenom, 'HS', x.statut::public.account_status, 'female'::public.gender
  FROM (VALUES
   ('a1','H1S-ADM-01','admin','Direction','active'),
   ('a2','H1S-CPT-01','accountant','Compta','active'),
   -- Un compte de la direction desactive : aucun geste.
   ('a3','H1S-ADM-02','admin','Ancienne','disabled'),
   ('b1','H1S-ENS-01','teacher','Maryam','provisional_active'),
   ('d1','H1S-TUT-01','guardian','Amina','active'),
   ('e1','H1S-ELV-01','student','Yasmine','active'),
   ('e2','H1S-ELV-02','student','Nour','active')) AS x(id, mat, role, prenom, statut);
UPDATE public.households SET primary_guardian_id = pg_temp.u('d1') WHERE id = pg_temp.u('f1');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana)
VALUES (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'An-Nour HS', 3, 10, 'Europe/Paris');

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'), x.debut::timestamptz, x.debut::timestamptz + interval '60 minutes',
       'planned', pg_temp.u('c1')
  FROM (VALUES ('01', '2026-10-24 08:00+00'), ('02', '2026-10-25 08:00+00'),
               ('08', '2026-10-24 14:00+00'),
               ('03', '2026-11-14 08:00+00'), ('04', '2026-11-14 10:00+00'),
               ('07', '2026-11-15 08:00+00'),
               ('05', '2026-11-16 08:00+00'), ('06', '2026-11-17 08:00+00')) AS x(id, debut);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x), pg_temp.u('e1'), 'student'::public.participant_role
  FROM unnest(ARRAY['01','02','03','04','05','06','07','08']) AS x;

INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       (SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(x.s)) + x.sec * interval '1 second',
       'livekit_webhook'
  FROM (VALUES
    (1,'01','b1','joined',0), (2,'01','b1','left',3600), (3,'01','e1','joined',0), (4,'01','e1','left',3600),
    (5,'02','b1','joined',0), (6,'02','b1','left',3600), (7,'02','e1','joined',0), (8,'02','e1','left',3600),
    -- s5 : l'eleve presente, l'enseignante jamais mesuree.
    (9,'05','e1','joined',0), (10,'05','e1','left',3600),
    -- s7 : l'enseignante presente toute l'heure, l'eleve absente.
    (11,'07','b1','joined',0), (12,'07','b1','left',3600),
    -- s8 : l'enseignante 10 minutes, l'eleve jamais mesuree.
    (13,'08','b1','joined',0), (14,'08','b1','left',600)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;

-- Cloture : « ended » (ou « tech_failure ») declenche la paie. s8 : la forme
-- reelle d'octobre, une duree « finance » de 0 minute posee a 23 h 30.
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'b9180000-0000-4000-8000-00000000000_';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'b9180000-0000-4000-8000-00000000000_';
UPDATE public.sessions s
   SET finance_started_at = CASE WHEN s.id = pg_temp.u('08') THEN '2026-10-24 23:30:00.104+00'::timestamptz
                                 ELSE s.started_at END,
       finance_ended_at = CASE WHEN s.id = pg_temp.u('08') THEN '2026-10-24 23:30:00.146+00'::timestamptz
                               ELSE s.ended_at END,
       status = 'ended'
 WHERE s.id::text LIKE 'b9180000-0000-4000-8000-00000000000_' AND s.id <> pg_temp.u('06');
UPDATE public.sessions s
   SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'tech_failure'
 WHERE s.id = pg_temp.u('06');
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

-- L'etat d'avant ce lot : s2 a aussi sa ligne « duree indeterminee » ; s4 et
-- s7 etaient dans la file.
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('02')::text, 'duree_indeterminee');
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('04')::text, 'duree_indeterminee');
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('07')::text, 'duree_indeterminee');

-- ------------------------------------------------------------------
-- 1. La file apres cloture
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.ouvertes('01') = 1 AND pg_temp.paie('01') IS NULL
  AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('01')::text
                 AND q.raison = 'regle_remuneration_absente' AND q.traite_le IS NULL),
  's1 octobre : politique sans taux, la seance attend la direction (« regle absente »)');
SELECT pg_temp.vrai(pg_temp.ouvertes('02') = 2, 's2 octobre : deux lignes ouvertes');
SELECT pg_temp.vrai(pg_temp.ouvertes('03') = 1 AND pg_temp.paie('03') IS NULL
  AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('03')::text
                 AND q.raison = 'duree_indeterminee' AND q.traite_le IS NULL),
  's3 : personne de mesure, la seance part a la direction (jamais « rien n''est du » sans mesure)');
SELECT pg_temp.vrai(public.remuneration_due_seance(pg_temp.u('03')) IS NULL,
  's3 : le calcul de reference ne rend pas 0 quand personne n''est mesure (la file, pas un zero silencieux)');
SELECT pg_temp.vrai(private.h1s_aucun_eleve_compte(pg_temp.u('03'), 'v2.1.0')
                AND NOT private.h1s_aucun_eleve_compte(pg_temp.u('05'), 'v2.1.0'),
  'aucun eleve compte : vrai sans present, faux avec une presente');
SELECT pg_temp.vrai(pg_temp.ouvertes('05') = 1
  AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('05')::text
                 AND q.raison = 'duree_indeterminee'),
  's5 : une eleve presente, enseignante non mesuree : la duree reste a trancher');
SELECT pg_temp.vrai(pg_temp.ouvertes('06') = 1,
  's6 : echec technique, meme sans eleve : la seance part a la direction (mesure non fiable)');
SELECT pg_temp.vrai(public.remuneration_due_seance(pg_temp.u('07')) = 0 AND pg_temp.paie('07') IS NULL,
  's7 : enseignante mesuree presente, aucune eleve : rien n''est du, certain (0 sans la direction)');
SELECT pg_temp.vrai(pg_temp.paie('08') IS NULL
  AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('08')::text
                 AND q.raison = 'regle_remuneration_absente' AND q.traite_le IS NULL),
  's8 (forme reelle d''octobre, 0 minute « finance », aucune eleve mesuree) : la seance attend la direction');

-- ------------------------------------------------------------------
-- 2. La lecture de la direction
-- ------------------------------------------------------------------
SELECT pg_temp.qui(NULL, 'anon');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.code('SELECT public.paie_seances_a_regler()') = '42501',
  'anon : la lecture est fermee');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.code('SELECT public.paie_seances_a_regler()') = '42501',
  'enseignant : la lecture est refusee');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('a3'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.code('SELECT public.paie_seances_a_regler()') = '42501',
  'compte de la direction desactive : la lecture est refusee');
RESET ROLE;

SELECT pg_temp.qui(pg_temp.u('a2'), 'accountant');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_lecture_cpt AS SELECT public.paie_seances_a_regler() AS l;
RESET ROLE;
SELECT pg_temp.vrai((SELECT (l ->> 'peutDecider')::boolean = false FROM h1s_lecture_cpt),
  'comptable : lit la file, ne peut pas decider (capacite rendue par le serveur)');

CREATE TEMP TABLE h1s_lecture AS SELECT pg_temp.lecture() AS l;
SELECT pg_temp.vrai((SELECT (l ->> 'peutDecider')::boolean FROM h1s_lecture),
  'direction : peut decider');
SELECT pg_temp.vrai((SELECT pg_temp.ligne(l, '01') ->> 'cause' = 'politique_sans_taux'
                        AND pg_temp.ligne(l, '01') ->> 'geste' = 'fixer_montant'
                        AND pg_temp.ligne(l, '01') ->> 'etat' = 'en_file'
                        AND pg_temp.ligne(l, '01') ->> 'politique' = 'v1.0.0'
                        AND (pg_temp.ligne(l, '01') ->> 'elevesPresents')::int = 1
                        AND pg_temp.ligne(l, '01') -> 'enseignant' ->> 'nom' = 'Maryam HS'
                       FROM h1s_lecture),
  's1 : cause « politique sans taux », geste « fixer le montant », une eleve presente, enseignante nommee');
SELECT pg_temp.vrai((SELECT (pg_temp.ligne(l, '01') -> 'montantMax' ->> 'mineur')::bigint
                              = (SELECT (c.value #>> '{}')::bigint FROM public.app_config c
                                  WHERE c.key = 'paie.seance_montant_max_mineur')
                        AND (pg_temp.ligne(l, '01') -> 'montantMax' ->> 'mineur')::bigint = 10000
                        AND pg_temp.ligne(l, '01') -> 'montantMax' ->> 'devise' = 'USD'
                       FROM h1s_lecture),
  'plafond d''une seance : lu dans le reglage de la direction (10000 au depart), rendu avec la seance');
-- Au tarif d'aujourd'hui : la politique en vigueur ce jour, jamais en dur. Une
-- eleve presente 60 minutes, enseignante 60 minutes : un taux enfant entier.
SELECT pg_temp.vrai((SELECT pg_temp.ligne(l, '01') -> 'tarifAujourdhui' ->> 'politique' = p.version
                        AND (pg_temp.ligne(l, '01') -> 'tarifAujourdhui' -> 'montant' ->> 'mineur')::bigint
                              = p.taux_eleve_heure_enfant_mineur
                        AND (pg_temp.ligne(l, '01') -> 'tarifAujourdhui' -> 'taux' ->> 'mineur')::bigint
                              = p.taux_eleve_heure_enfant_mineur
                        AND (pg_temp.ligne(l, '01') -> 'tarifAujourdhui' ->> 'presents')::int = 1
                        AND (pg_temp.ligne(l, '01') -> 'tarifAujourdhui' ->> 'minutes')::int = 60
                       FROM h1s_lecture,
                            private.pai_politique_au((now() AT TIME ZONE private.bf1_fuseau_comptable())::date) p),
  's1 : « au tarif d''aujourd''hui » = la politique en vigueur ce jour, 1 eleve x 60 minutes x son taux enfant');
SELECT pg_temp.vrai((SELECT pg_temp.ligne(l, '08') ->> 'cause' = 'politique_sans_taux'
                        AND pg_temp.ligne(l, '08') ->> 'geste' = 'fixer_montant'
                        AND (pg_temp.ligne(l, '08') ->> 'elevesPresents')::int = 0
                        AND (pg_temp.ligne(l, '08') ->> 'elevesInscrits')::int = 1
                        AND (pg_temp.ligne(l, '08') ->> 'enseignantMinutes')::int = 10
                        AND (pg_temp.ligne(l, '08') -> 'tarifAujourdhui' ->> 'presents')::int = 0
                        AND (pg_temp.ligne(l, '08') -> 'tarifAujourdhui' -> 'montant' ->> 'mineur')::bigint = 0
                       FROM h1s_lecture),
  's8 : sans taux, enseignante 10 minutes, aucune eleve mesuree : la direction fixe ; au tarif d''aujourd''hui, 0');
SELECT pg_temp.vrai((SELECT pg_temp.ligne(l, '05') ->> 'cause' = 'duree_non_mesuree'
                        AND pg_temp.ligne(l, '05') ->> 'geste' = 'retenir_duree'
                        AND (pg_temp.ligne(l, '05') ->> 'fenetreMinutes')::int = 60
                        AND (pg_temp.ligne(l, '05') -> 'montantDuree' ->> 'mineur')::bigint = 199
                        AND pg_temp.ligne(l, '05') -> 'tarifAujourdhui' = 'null'::jsonb
                       FROM h1s_lecture),
  's5 : duree non mesuree, proposition du serveur : la fenetre de 60 minutes, qui donnerait 199');
SELECT pg_temp.vrai((SELECT pg_temp.ligne(l, '06') ->> 'cause' = 'echec_technique'
                        AND pg_temp.ligne(l, '06') ->> 'geste' = 'retenir_duree'
                       FROM h1s_lecture),
  's6 : echec technique, geste « retenir la duree »');
SELECT pg_temp.vrai((SELECT pg_temp.ligne(l, '03') ->> 'etat' = 'en_file'
                        AND pg_temp.ligne(l, '03') ->> 'cause' = 'duree_non_mesuree'
                        AND (pg_temp.ligne(l, '03') ->> 'enseignantMinutes')::int = 0
                        AND (pg_temp.ligne(l, '03') ->> 'elevesPresents')::int = 0
                       FROM h1s_lecture),
  's3 : dans la file de la direction, ses mesures a zero dites telles quelles');

-- ------------------------------------------------------------------
-- 3. Fermeture sans geste : rien n'est du, certain (reprendre) ; et
--    l'installation (bloc 9), seul geste sur une seance ou personne n'est
--    mesure
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal1');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.code('SELECT public.reprendre_alimentation_tresorerie()') = '42501',
  'reprendre sans double verification : refuse');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SELECT pg_temp.vrai(public.reprendre_alimentation_tresorerie() >= 1,
  'reprendre (direction, aal2) : au moins une ligne fermee');
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.ouvertes('07') = 0
  AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q
               WHERE q.source_id = pg_temp.u('07')::text AND q.traite_par = pg_temp.u('a1')
                 AND q.traite_systeme IS NULL
                 AND q.traite_motif = 'Rien n''est dû : aucun élève compté présent.'),
  's7 : rien n''est du (enseignante mesuree), reprendre ferme la ligne (avant : ouverte a jamais), auteur la direction');
SELECT pg_temp.vrai(pg_temp.ouvertes('03') = 1 AND pg_temp.ouvertes('04') = 1,
  's3, s4 : personne de mesure, reprendre ne les ferme pas (elles restent a la direction)');
SELECT pg_temp.vrai(pg_temp.ouvertes('01') = 1 AND pg_temp.ouvertes('05') = 1 AND pg_temp.ouvertes('06') = 1
                AND pg_temp.ouvertes('08') >= 1,
  'reprendre ne ferme ni s1, ni s8 (sans decision), ni s5 (duree a trancher), ni s6 (echec technique)');

-- Avant toute decision, l'enseignante lit octobre : aucun montant, l'attente
-- de la direction, et une devise partout (sinon l'ecran ne lit pas le mois).
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_rev_avant AS SELECT public.mes_revenus_enseignant('2026-10-01') AS r;
RESET ROLE;
SELECT pg_temp.vrai((SELECT r -> 'regle' <> 'null'::jsonb AND r ->> 'devise' = 'USD'
                            AND r -> 'totalEstime' ->> 'devise' = 'USD'
                            AND pg_catalog.strpos(r::text, '"devise": null') = 0
                       FROM h1s_rev_avant),
  'octobre avant decision : regle non nulle, devise USD partout (aucune devise nulle)');
SELECT pg_temp.vrai((SELECT x ->> 'attente' = 'direction' AND x -> 'montant' = 'null'::jsonb
                       FROM h1s_rev_avant, pg_catalog.jsonb_array_elements(r -> 'seances') x
                      WHERE x ->> 'seanceId' = pg_temp.u('01')::text),
  'octobre avant decision : s1 attend la direction, sans montant');

-- L'installation, rejouee telle quelle, sans personne de connecte (comme en
-- production) : son bloc 9 ferme s3 et s4, et seulement elles.
SELECT pg_temp.personne();
CREATE TEMP TABLE h1s_audit_avant AS SELECT count(*)::integer AS n FROM public.audit_logs;
\ir ../migrations/20261218100000_h1_suite_paie_file.sql
SELECT pg_temp.vrai(pg_temp.ouvertes('03') = 0 AND pg_temp.ouvertes('04') = 0
  AND pg_temp.paie('03') IS NULL AND pg_temp.paie('04') IS NULL
  AND (SELECT count(*) FROM public.tresorerie_a_reprendre q
        WHERE q.source_id IN (pg_temp.u('03')::text, pg_temp.u('04')::text)
          AND q.traite_le IS NOT NULL AND q.traite_par IS NULL
          AND q.traite_systeme = 'migration H1-SUITE'
          AND q.traite_motif LIKE 'Rien n''est dû : personne n''a été mesuré présent (ni l''enseignant ni aucun élève).%'
          AND q.decide_par IS NULL AND q.decision_montant_minor IS NULL) = 2,
  'installation : s3 et s4 fermees par le systeme, sans paie ni decision, trace ecrite (auteur, motif lisible)');
SELECT pg_temp.vrai((SELECT count(*) FROM public.audit_logs a
                      WHERE a.action = 'tresorerie_ligne_fermee_installation' AND a.actor IS NULL
                        AND a.table_name = 'tresorerie_a_reprendre'
                        AND a.payload ->> 'seance' IN (pg_temp.u('03')::text, pg_temp.u('04')::text)
                        AND a.payload ->> 'par' LIKE 'systeme : migration H1-SUITE%'
                        AND a.payload ? 'quoi' AND a.payload ? 'pourquoi') = 2
                AND (SELECT count(*) FROM public.audit_logs) = (SELECT n FROM h1s_audit_avant) + 2,
  'installation : une ligne d''audit_logs par ligne fermee (qui = systeme, quoi, pourquoi), rien d''autre');
SELECT pg_temp.vrai(pg_temp.ouvertes('01') = 1 AND pg_temp.ouvertes('02') = 2 AND pg_temp.ouvertes('05') = 1
                AND pg_temp.ouvertes('06') = 1 AND pg_temp.ouvertes('08') >= 1,
  'installation : octobre (s1, s2, s8), s5 (eleve presente) et s6 (echec technique) restent dans la file');
SELECT pg_temp.vrai(pg_temp.h1s_rattrapage() = 0
                AND (SELECT count(*) FROM public.audit_logs) = (SELECT n FROM h1s_audit_avant) + 2,
  'installation rejouable : une seconde passe ne ferme rien et n''ecrit rien');
-- Trois seances sans mesure de plus : le bloc refuse (plafond de 2), sans rien ecrire.
SELECT pg_temp.seances_sans_mesure(ARRAY['09', '0a', '0b'], '2026-11-18');
SELECT pg_temp.vrai(pg_temp.ouvertes('09') = 1 AND pg_temp.ouvertes('0a') = 1 AND pg_temp.ouvertes('0b') = 1,
  'apres l''installation, une seance ou personne n''est mesure entre dans la file (la regle ne les ferme pas)');
SELECT pg_temp.vrai(pg_temp.erreur('SELECT pg_temp.h1s_rattrapage()') LIKE 'P0001 H1-SUITE : 3 lignes seraient fermees, 2 au plus attendues%'
                AND pg_temp.ouvertes('09') = 1 AND pg_temp.ouvertes('0a') = 1 AND pg_temp.ouvertes('0b') = 1
                AND (SELECT count(*) FROM public.audit_logs) = (SELECT n FROM h1s_audit_avant) + 2,
  'installation : plus de 2 lignes a fermer -> exception, aucune ligne fermee, aucun audit');

-- ------------------------------------------------------------------
-- 4. Fixer le montant d'une seance d'octobre
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal1');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 250, 'Ancienne politique')$$) = '42501',
  'fixer le montant sans double verification : refuse');
SELECT pg_temp.qui(pg_temp.u('a2'), 'accountant', 'aal2');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 250, 'Ancienne politique')$$) = '42501',
  'comptable : ne fixe pas un montant');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher', 'aal2');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 250, 'Ancienne politique')$$) = '42501',
  'enseignant : ne fixe pas un montant');
SELECT pg_temp.qui(pg_temp.u('a3'), 'admin', 'aal2');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 250, 'Ancienne politique')$$) = '42501',
  'compte de la direction desactive : ne fixe pas un montant');
RESET ROLE;
SELECT pg_temp.qui(NULL, 'anon');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant('b9180000-0000-4000-8000-000000000001', 250, 'Ancienne politique')$$) = '42501',
  'anon : ne fixe pas un montant');
RESET ROLE;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 0, 'Ancienne politique')$$) = '22023',
  'montant nul : refuse');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), -250, 'Ancienne politique')$$) = '22023',
  'montant negatif : refuse');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), NULL, 'Ancienne politique')$$) = '22023',
  'montant absent (null) : refuse');
SELECT pg_temp.vrai(pg_temp.erreur($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 10001, 'Ancienne politique')$$)
                      LIKE '22023 montant_au_dessus_du_plafond : 10001 depasse le plafond d''une seance, 10000 %',
  'au-dessus du plafond (10001 > 10000) : refuse, la phrase dit le montant et le plafond');
SELECT pg_temp.vrai(pg_temp.erreur($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 9000000000000000000, 'Ancienne politique')$$)
                      LIKE '22023 montant_au_dessus_du_plafond%',
  '9 x 10^18 : refuse (avant : accepte, deux mouvements de 9 x 10^18 et la ligne fermee)');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 250, 'ok')$$) = '22023',
  'motif trop court : refuse');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('03'), 250, 'Ancienne politique')$$) = '22023',
  'seance hors de la file : refuse');
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.paie('01') IS NULL AND pg_temp.ouvertes('01') = 1
  AND NOT EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('01')::text
                     AND (q.decide_par IS NOT NULL OR q.decision_montant_minor IS NOT NULL)),
  's1 : apres ces refus, rien n''est ecrit (ni decision, ni mouvement)');

-- Le reglage absent : le geste refuse, jamais de valeur par defaut.
UPDATE public.app_config SET key = 'h1s.plafond_mis_de_cote' WHERE key = 'paie.seance_montant_max_mineur';
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.erreur($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 250, 'Ancienne politique')$$)
                      LIKE '22023 plafond_absent%'
                AND pg_temp.ligne(public.paie_seances_a_regler(), '01') -> 'montantMax' = 'null'::jsonb,
  'plafond absent : le geste est refuse (aucune valeur en dur), la lecture ne rend pas de plafond');
RESET ROLE;
UPDATE public.app_config SET key = 'paie.seance_montant_max_mineur' WHERE key = 'h1s.plafond_mis_de_cote';
-- Le declencheur garde la valeur.
SELECT pg_temp.vrai(pg_temp.code($$UPDATE public.app_config SET value = '"cent"' WHERE key = 'paie.seance_montant_max_mineur'$$) = '22023'
                AND pg_temp.code($$UPDATE public.app_config SET value = '50' WHERE key = 'paie.seance_montant_max_mineur'$$) = '22023'
                AND pg_temp.code($$UPDATE public.app_config SET value = '100001' WHERE key = 'paie.seance_montant_max_mineur'$$) = '22023'
                AND pg_temp.code($$UPDATE public.app_config SET value = '150.5' WHERE key = 'paie.seance_montant_max_mineur'$$) = '22023'
                AND (SELECT c.value FROM public.app_config c WHERE c.key = 'paie.seance_montant_max_mineur') = '10000'::jsonb,
  'le reglage du plafond refuse un texte, moins de 100, plus de 100000, une fraction ; la valeur reste 10000');

SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_s1 AS
  SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 250, '  Ancienne politique, seance tenue  ') AS o;
RESET ROLE;
SELECT pg_temp.vrai((SELECT o ->> 'etat' = 'payee' AND (o -> 'montant' ->> 'mineur')::bigint = 250
                        AND o -> 'decision' ->> 'par' = 'Direction HS'
                        AND o -> 'decision' ->> 'motif' = 'Ancienne politique, seance tenue'
                        AND (o -> 'decision' -> 'montant' ->> 'mineur')::bigint = 250
                        AND o ->> 'traitePar' = 'Direction HS' AND o ->> 'traiteLe' IS NOT NULL
                        AND o ->> 'payeeLe' IS NOT NULL AND NOT o ? 'dejaPayee'
                       FROM h1s_s1),
  's1 : la seance rendue telle qu''ecrite : payee 250, qui, motif, depuis quand');
SELECT pg_temp.vrai(pg_temp.paie('01') = 250 AND pg_temp.ouvertes('01') = 0
  AND EXISTS (SELECT 1 FROM public.tresorerie_mouvements m WHERE m.source_id = pg_temp.u('01')::text
                 AND m.regle = 'session_debit' AND m.coffre = 'fonds_clients_engages' AND m.sens = 'sortie'
                 AND m.montant_minor = 250),
  's1 : paie ecrite (250 a decaisser, 250 sortis des fonds clients), ligne fermee');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.paie_seances_motifs x WHERE x.session_id = pg_temp.u('01')
                               AND x.motif = 'decidee_direction' AND x.politique_version = 'v1.0.0'),
  's1 : motif « montant fixe par la direction » ecrit, meme pour v1.0.0');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.audit_logs a WHERE a.action = 'tresorerie_montant_decide'
                               AND a.actor = pg_temp.u('a1')),
  's1 : la decision est journalisee');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 900, 'Second montant')$$) = '22023',
  'un second montant sur une seance reglee : refuse');
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.paie('01') = 250
  AND (SELECT count(*) FROM public.tresorerie_mouvements m WHERE m.source_id = pg_temp.u('01')::text
          AND m.regle = 'remuneration_due') = 1,
  's1 : la paie reste 250, un seul mouvement');

-- Le geste existant corrige : une ligne « regle absente » accepte un montant.
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
SELECT public.decider_tresorerie_montant(
  (SELECT q.id FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('02')::text
      AND q.raison = 'regle_remuneration_absente'), 300, 'USD');
-- Le geste existant ne pose plus de decision sans montant, ni au-dessus du plafond.
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.decider_tresorerie_montant(
  (SELECT q.id FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('02')::text
      AND q.raison = 'duree_indeterminee'), NULL, 'USD')$$) = '42501'
                AND pg_temp.code($$SELECT public.decider_tresorerie_montant(
  (SELECT q.id FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('02')::text
      AND q.raison = 'duree_indeterminee'), 9000000000000000000, 'USD')$$) = '22023',
  'decider_tresorerie_montant : montant absent refuse (42501), au-dessus du plafond refuse (22023)');
RESET ROLE;
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('02')::text
                               AND q.raison = 'regle_remuneration_absente' AND q.decision_montant_minor = 300
                               AND q.decide_par = pg_temp.u('a1'))
                AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('02')::text
                               AND q.raison = 'duree_indeterminee' AND q.decide_par IS NULL
                               AND q.decision_montant_minor IS NULL),
  'decider_tresorerie_montant accepte la ligne « regle absente » ; la ligne refusee reste sans decision');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_s2 AS
  SELECT public.paie_seance_fixer_montant(pg_temp.u('02'), 320, 'Ancienne politique, seance tenue') AS o;
CREATE TEMP TABLE h1s_s8 AS
  SELECT public.paie_seance_fixer_montant(pg_temp.u('08'), 100, 'Seance d''octobre, dix minutes') AS o;
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.paie('02') = 320 AND pg_temp.ouvertes('02') = 0 AND pg_temp.lignes('02') = 2,
  's2 : un montant ferme ses deux lignes ; la derniere decision (320) est celle payee');
SELECT pg_temp.vrai((SELECT o ->> 'etat' = 'payee' AND (o -> 'montant' ->> 'mineur')::bigint = 100 FROM h1s_s8)
                AND pg_temp.paie('08') = 100 AND pg_temp.ouvertes('08') = 0,
  's8 (0 minute « finance », cloture a 23 h 30) : le montant fixe se paie, la seance se ferme');

-- ------------------------------------------------------------------
-- 4 bis. Une seance deja payee dont une ligne est restee ouverte : aucun
--        geste n'y ecrit de decision (avant : etat « payee 250 », decision
--        900, audit « montant decide 900 », ligne « Paie de la seance ecrite »)
-- ------------------------------------------------------------------
SELECT public.x217_mettre_en_file('prestation', pg_temp.u('01')::text, 'duree_indeterminee');
CREATE TEMP TABLE h1s_lecture_payee AS SELECT pg_temp.lecture() AS l;
SELECT pg_temp.vrai((SELECT pg_temp.ligne(l, '01') ->> 'etat' = 'payee'
                        AND pg_temp.ligne(l, '01') ->> 'cause' = 'deja_payee'
                        AND pg_temp.ligne(l, '01') ->> 'geste' = 'reprendre'
                        AND (pg_temp.ligne(l, '01') -> 'montant' ->> 'mineur')::bigint = 250
                        AND pg_temp.ligne(l, '01') ->> 'payeeLe' IS NOT NULL
                       FROM h1s_lecture_payee),
  's1 payee avec une ligne ouverte : la lecture dit « payee 250 », jamais « en file » ; geste : relire');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_s1_bis AS
  SELECT public.paie_seance_fixer_montant(pg_temp.u('01'), 900, 'Nouveau montant demande') AS o;
RESET ROLE;
SELECT pg_temp.vrai((SELECT o ->> 'etat' = 'payee' AND (o -> 'montant' ->> 'mineur')::bigint = 250
                        AND (o ->> 'dejaPayee')::boolean
                        AND (o -> 'decision' -> 'montant' ->> 'mineur')::bigint = 250
                        AND o ->> 'traiteMotif' LIKE 'Déjà payée le __/__/____ : aucune décision écrite%'
                       FROM h1s_s1_bis),
  'fixer 900 sur s1 deja payee : l''objet dit la verite (payee 250, decision 250, « deja payee le ... »)');
SELECT pg_temp.vrai(pg_temp.paie('01') = 250 AND pg_temp.ouvertes('01') = 0
  AND EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('01')::text
                 AND q.raison = 'duree_indeterminee' AND q.traite_le IS NOT NULL
                 AND q.decide_par IS NULL AND q.decision_montant_minor IS NULL AND q.decision_motif IS NULL
                 AND q.traite_par = pg_temp.u('a1') AND q.traite_motif LIKE 'Déjà payée le %'),
  'fixer 900 sur s1 deja payee : aucune decision ecrite, la ligne se ferme avec « deja payee »');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.audit_logs a WHERE a.action = 'tresorerie_montant_decide'
                                   AND a.payload ->> 'montant_minor' = '900')
                AND EXISTS (SELECT 1 FROM public.audit_logs a WHERE a.action = 'tresorerie_seance_deja_payee'
                               AND a.actor = pg_temp.u('a1') AND a.row_id = pg_temp.u('01')::text
                               AND a.payload ->> 'geste' = 'fixer_montant'
                               AND a.payload -> 'saisie' ->> 'montant_minor' = '900'),
  'fixer 900 sur s1 deja payee : aucun audit « montant decide 900 », le geste refuse est journalise');
-- La meme ligne encore ouverte : decider_tresorerie_montant la refuse ;
-- retenir la duree et relire n'ecrivent aucune decision.
SELECT pg_temp.rouvrir('01');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.erreur($$SELECT public.decider_tresorerie_montant(
  (SELECT q.id FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('01')::text
      AND q.raison = 'duree_indeterminee'), 900, 'USD')$$) LIKE '22023 seance_deja_payee%',
  'decider_tresorerie_montant sur une seance deja payee : refuse');
CREATE TEMP TABLE h1s_s1_ter AS SELECT public.paie_seance_retenir_duree(pg_temp.u('01')) AS o;
RESET ROLE;
SELECT pg_temp.vrai((SELECT (o ->> 'dejaPayee')::boolean AND o ->> 'etat' = 'payee' FROM h1s_s1_ter)
  AND pg_temp.ouvertes('01') = 0 AND pg_temp.paie('01') = 250
  AND NOT EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.u('01')::text
                     AND q.raison = 'duree_indeterminee'
                     AND (q.decision_debut IS NOT NULL OR q.decide_par IS NOT NULL)),
  'retenir la duree sur s1 deja payee : aucune duree ecrite, la ligne se ferme, « deja payee »');
SELECT pg_temp.rouvrir('01');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_s1_q AS SELECT public.paie_seance_reprendre(pg_temp.u('01')) AS o;
RESET ROLE;
SELECT pg_temp.vrai((SELECT (o ->> 'dejaPayee')::boolean AND o ->> 'traiteMotif' LIKE 'Déjà payée le %' FROM h1s_s1_q)
                AND pg_temp.ouvertes('01') = 0 AND pg_temp.paie('01') = 250,
  'relire s1 deja payee : la ligne se ferme avec « deja payee », la paie reste 250');

-- ------------------------------------------------------------------
-- 5. Retenir la duree proposee par le serveur
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal1');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_retenir_duree(pg_temp.u('05'))$$) = '42501'
                AND pg_temp.code($$SELECT public.paie_seance_reprendre(pg_temp.u('05'))$$) = '42501',
  'retenir, relire sans double verification : refuse');
SELECT pg_temp.qui(pg_temp.u('a2'), 'accountant', 'aal2');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_retenir_duree(pg_temp.u('05'))$$) = '42501'
                AND pg_temp.code($$SELECT public.paie_seance_reprendre(pg_temp.u('05'))$$) = '42501',
  'comptable : ni retenir ni relire');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher', 'aal2');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_retenir_duree(pg_temp.u('05'))$$) = '42501'
                AND pg_temp.code($$SELECT public.paie_seance_reprendre(pg_temp.u('05'))$$) = '42501',
  'enseignant : ni retenir ni relire');
SELECT pg_temp.qui(pg_temp.u('a3'), 'admin', 'aal2');
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_retenir_duree(pg_temp.u('05'))$$) = '42501'
                AND pg_temp.code($$SELECT public.paie_seance_reprendre(pg_temp.u('05'))$$) = '42501',
  'compte de la direction desactive : ni retenir ni relire');
RESET ROLE;
SELECT pg_temp.qui(NULL, 'anon');
SET LOCAL ROLE anon;
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_retenir_duree('b9180000-0000-4000-8000-000000000005')$$) = '42501'
                AND pg_temp.code($$SELECT public.paie_seance_reprendre('b9180000-0000-4000-8000-000000000005')$$) = '42501',
  'anon : ni retenir ni relire');
RESET ROLE;
SELECT pg_temp.vrai(pg_temp.ouvertes('05') = 1 AND pg_temp.paie('05') IS NULL,
  's5 : apres ces refus, rien n''est ecrit');

SELECT pg_temp.qui(pg_temp.u('a1'), 'admin', 'aal2');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_s5 AS SELECT public.paie_seance_retenir_duree(pg_temp.u('05')) AS o;
CREATE TEMP TABLE h1s_s6 AS SELECT public.paie_seance_retenir_duree(pg_temp.u('06')) AS o;
SELECT pg_temp.vrai(pg_temp.code($$SELECT public.paie_seance_retenir_duree(pg_temp.u('01'))$$) = '22023',
  'retenir une duree sur une seance deja reglee : refuse');
RESET ROLE;
SELECT pg_temp.vrai((SELECT o ->> 'etat' = 'payee' AND (o -> 'montant' ->> 'mineur')::bigint = 199
                        AND (o -> 'decision' ->> 'minutes')::int = 60 FROM h1s_s5)
                    AND pg_temp.paie('05') = 199 AND pg_temp.ouvertes('05') = 0,
  's5 : 60 minutes retenues, une eleve presente : 199, seance fermee');
SELECT pg_temp.vrai((SELECT o ->> 'etat' = 'rien_du' AND o -> 'montant' = 'null'::jsonb
                        AND o ->> 'traiteMotif' = 'Rien n''est dû : aucun élève compté présent.' FROM h1s_s6)
                    AND pg_temp.paie('06') IS NULL AND pg_temp.ouvertes('06') = 0,
  's6 : duree tranchee par la direction, personne : rien n''est du et la seance se ferme (avant : ouverte a jamais)');

-- ------------------------------------------------------------------
-- 6. L'enseignante voit octobre dans ses revenus
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_rev AS SELECT public.mes_revenus_enseignant('2026-10-01') AS r;
CREATE TEMP TABLE h1s_mot AS SELECT public.mes_motifs_paie_enseignant('2026-10-01', NULL) AS m;
CREATE TEMP TABLE h1s_rev_nov AS SELECT public.mes_revenus_enseignant('2026-11-01') AS r;
RESET ROLE;
SELECT pg_temp.vrai((SELECT r -> 'regle' <> 'null'::jsonb FROM h1s_rev),
  'octobre (politique sans taux) : la regle n''est plus nulle, l''ecran ne dit plus « indisponible »');
SELECT pg_temp.vrai((SELECT (x -> 'montant' ->> 'mineur')::bigint = 250
                       FROM h1s_rev, pg_catalog.jsonb_array_elements(r -> 'seances') x
                      WHERE x ->> 'seanceId' = pg_temp.u('01')::text)
                AND (SELECT (x -> 'montant' ->> 'mineur')::bigint = 100
                       FROM h1s_rev, pg_catalog.jsonb_array_elements(r -> 'seances') x
                      WHERE x ->> 'seanceId' = pg_temp.u('08')::text),
  'octobre : s1 porte 250, s8 porte 100');
SELECT pg_temp.vrai((SELECT x ->> 'motif' = 'decidee_direction'
                       FROM h1s_mot, pg_catalog.jsonb_array_elements(m -> 'seances') x
                      WHERE x ->> 'seanceId' = pg_temp.u('01')::text),
  'octobre : le motif dit « montant fixe par la direction »');
SELECT pg_temp.vrai((SELECT x ->> 'attente' IS NULL AND (x -> 'montant' ->> 'mineur')::bigint = 0
                            AND x -> 'eleves' -> 0 ->> 'presence' = 'absente'
                       FROM h1s_rev_nov, pg_catalog.jsonb_array_elements(r -> 'seances') x
                      WHERE x ->> 'seanceId' = pg_temp.u('04')::text),
  'novembre : s4 (fermee a l''installation) n''attend plus la direction, 0, son eleve absente');
SELECT pg_temp.vrai((SELECT x ->> 'attente' = 'direction'
                       FROM h1s_rev_nov, pg_catalog.jsonb_array_elements(r -> 'seances') x
                      WHERE x ->> 'seanceId' = pg_temp.u('09')::text),
  'novembre : une seance ou personne n''est mesure attend la direction (jamais 0 en silence)');

-- ------------------------------------------------------------------
-- 7. Droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.paie_seance_fixer_montant(uuid,bigint,text)', 'EXECUTE')
                AND NOT has_function_privilege('anon', 'public.paie_seances_a_regler()', 'EXECUTE')
                AND NOT has_function_privilege('anon', 'public.paie_seance_retenir_duree(uuid)', 'EXECUTE')
                AND NOT has_function_privilege('anon', 'public.paie_seance_reprendre(uuid)', 'EXECUTE')
                AND has_function_privilege('authenticated', 'public.paie_seance_reprendre(uuid)', 'EXECUTE')
                AND NOT has_function_privilege('authenticated', 'private.h1s_traiter_seance(uuid,uuid,text)', 'EXECUTE')
                AND NOT has_function_privilege('authenticated', 'private.h1s_seance_json(uuid)', 'EXECUTE')
                AND NOT has_function_privilege('authenticated', 'private.h1s_plafond_seance()', 'EXECUTE')
                AND NOT has_function_privilege('authenticated', 'private.h1s_verifier_plafond(bigint)', 'EXECUTE')
                AND NOT has_function_privilege('authenticated', 'private.h1s_deja_payee(text)', 'EXECUTE')
                AND NOT has_function_privilege('authenticated', 'private.h1s_geste_sur_seance_payee(uuid,text,jsonb)', 'EXECUTE')
                AND NOT has_function_privilege('anon', 'private.h1s_geste_sur_seance_payee(uuid,text,jsonb)', 'EXECUTE')
                AND NOT has_function_privilege('authenticated', 'public.remuneration_due_seance(uuid)', 'EXECUTE'),
  'droits : gestes ouverts aux comptes connectes seulement, fonctions privees fermees');
SELECT pg_temp.vrai(pg_catalog.strpos(pg_catalog.pg_get_functiondef(
                      'private.pai_due_seance(uuid,public.politiques_commerciales)'::regprocedure), 'v_rien_du') = 0,
  'pai_due_seance : aucune regle « rien n''est du » quand personne n''est mesure');

-- ------------------------------------------------------------------
-- 8. R2 : la famille voit ou en est son remboursement, sur la ligne de
--    son paiement (migration 20261218110000)
--   commande 61, e1 : payee, aucun remboursement -> la ligne sort a l'identique ;
--   commande 62, e1 : la direction a lance le remboursement -> « demande » ;
--   commande 62, e2 : Stripe l'a accepte -> « envoye », sans date tant que
--                     charge.refunded n'est pas arrive (aucune date stable du
--                     passage a « envoyee ») ; puis la date de charge.refunded ;
--   commande 63, e1 : Stripe l'a refuse -> « echec » ; puis une nouvelle
--                     demande -> « demande » (une demande en cours d'abord) ;
--   commande 63, e2 : remboursee hors de l'application (charge.refunded seul)
--                     -> « envoye » ;
--   commande 64, e1 : 20 $ rembourses, puis une seconde demande en echec ->
--                     « envoye » 20 $ (l'argent parti n'est jamais cache) ;
--   commande 64, e2 : une demande en echec, puis rembourse depuis le tableau
--                     de bord Stripe -> « envoye » 30 $ ;
--   commande 65, e1 : une demande soldee (« remboursee ») puis une en echec ->
--                     « envoye ».
-- ------------------------------------------------------------------
CREATE FUNCTION pg_temp.qui_foyer(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role, 'household_id', pg_temp.u('f1')))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
-- L'entree « credit » d'une commande pour un eleve.
CREATE FUNCTION pg_temp.entree(p_commande text, p_eleve text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT e.id FROM public.wallet_entries e
      WHERE e.reference_type = 'credit' AND e.reference_id = pg_temp.u(p_commande)
        AND e.beneficiaire_id = pg_temp.u(p_eleve) $$;
-- La ligne d'une entree dans une lecture (tableau jsonb).
CREATE FUNCTION pg_temp.de(p_lecture jsonb, p_entree bigint) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT x FROM pg_catalog.jsonb_array_elements(p_lecture) x WHERE x ->> 'id' = p_entree::text $$;
CREATE FUNCTION pg_temp.cles(p jsonb) RETURNS text LANGUAGE sql AS
  $$ SELECT string_agg(k, ',' ORDER BY k) FROM pg_catalog.jsonb_object_keys(p) k $$;
-- Ce qu'ecrit charge.refunded : l'entree de remboursement et sa trace.
CREATE FUNCTION pg_temp.rembourse_stripe(p_commande text, p_eleve text, p_montant bigint, p_le timestamptz, p_evt text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_entree bigint;
BEGIN
  INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, refund_of_entry_id,
                                    confirme_par_prestataire_le)
  SELECT w.id, p_montant, 'USD', 'refund', pg_temp.entree(p_commande, p_eleve), p_le
    FROM public.wallets w WHERE w.household_id = pg_temp.u('f1')
  RETURNING id INTO v_entree;
  INSERT INTO public.remboursements_paiement(commande_id, origine, profile_id, montant_mineur, entry_id, evenement_id, cree_le)
  VALUES (pg_temp.u(p_commande), 'remboursement', pg_temp.u(p_eleve), p_montant, v_entree, p_evt, p_le);
END $$;
-- La cle « remboursement » d'une entree de paiement, lue par le titulaire.
CREATE FUNCTION pg_temp.remb(p_commande text, p_eleve text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui_foyer(pg_temp.u('d1'), 'guardian');
  EXECUTE 'SET LOCAL ROLE authenticated';
  v := pg_temp.de(public.paiements_foyer(), pg_temp.entree(p_commande, p_eleve)) -> 'remboursement';
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;

INSERT INTO public.wallets(household_id, currency) VALUES (pg_temp.u('f1'), 'USD');
INSERT INTO public.recharges_recapitulatifs(id, titulaire, household_id, devise, total_mineur, expire_le)
SELECT pg_temp.u('7' || x), pg_temp.u('d1'), pg_temp.u('f1'), 'USD', 11000, now() + interval '1 hour'
  FROM unnest(ARRAY['1','2','3','4','5']) AS x;
INSERT INTO public.commandes_recharge(id, reference, recapitulatif_id, titulaire, household_id, cle, devise,
                                      total_mineur, etat, confirme_le, termine_le)
SELECT pg_temp.u('6' || x), 'H1S-CMD-' || x, pg_temp.u('7' || x), pg_temp.u('d1'), pg_temp.u('f1'),
       pg_temp.u('9' || x), 'USD', 11000, 'completed', now() - interval '2 days', now() - interval '2 days'
  FROM unnest(ARRAY['1','2','3','4','5']) AS x;
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, reference_id, beneficiaire_id,
                                  confirme_par_prestataire_le, created_at)
SELECT w.id, 5500, 'USD', 'credit', pg_temp.u(x.k), pg_temp.u(x.e), now() - interval '2 days',
       now() - interval '2 days' + x.n * interval '1 minute'
  FROM public.wallets w,
       (VALUES ('61', 'e1', 1), ('62', 'e1', 2), ('62', 'e2', 3), ('63', 'e1', 4), ('63', 'e2', 5),
               ('64', 'e1', 6), ('64', 'e2', 7), ('65', 'e1', 8)) AS x(k, e, n)
 WHERE w.household_id = pg_temp.u('f1');
INSERT INTO public.remboursements_demandes(id, commande_id, profile_id, montant_propose_mineur, montant_mineur, devise,
                                           detail, cle, etat, stripe_remboursement, erreur, demande_par, demande_le, maj_le)
VALUES
 (pg_temp.u('51'), pg_temp.u('62'), pg_temp.u('e1'), 5500, 5500, 'USD', '{}'::jsonb, pg_temp.u('81'), 'confirmee',
  NULL, NULL, pg_temp.u('a1'), now() - interval '1 hour', now() - interval '1 hour'),
 (pg_temp.u('52'), pg_temp.u('62'), pg_temp.u('e2'), 5500, 4000, 'USD', '{}'::jsonb, pg_temp.u('82'), 'envoyee',
  're_h1s_2', NULL, pg_temp.u('a1'), now() - interval '50 minutes', now() - interval '49 minutes'),
 (pg_temp.u('53'), pg_temp.u('63'), pg_temp.u('e1'), 5500, 5500, 'USD', '{}'::jsonb, pg_temp.u('83'), 'echec',
  NULL, 'carte expiree', pg_temp.u('a1'), now() - interval '40 minutes', now() - interval '39 minutes'),
 -- 64, e1 : 20 $ rembourses (soldee), puis une seconde demande en echec.
 (pg_temp.u('55'), pg_temp.u('64'), pg_temp.u('e1'), 5500, 2000, 'USD', '{}'::jsonb, pg_temp.u('85'), 'remboursee',
  're_h1s_5', NULL, pg_temp.u('a1'), now() - interval '3 hours', now() - interval '170 minutes'),
 (pg_temp.u('56'), pg_temp.u('64'), pg_temp.u('e1'), 3500, 3500, 'USD', '{}'::jsonb, pg_temp.u('86'), 'echec',
  NULL, 'carte expiree', pg_temp.u('a1'), now() - interval '1 hour', now() - interval '59 minutes'),
 -- 64, e2 : une demande en echec (puis rembourse depuis le tableau de bord).
 (pg_temp.u('57'), pg_temp.u('64'), pg_temp.u('e2'), 5500, 5500, 'USD', '{}'::jsonb, pg_temp.u('87'), 'echec',
  NULL, 'carte expiree', pg_temp.u('a1'), now() - interval '2 hours', now() - interval '119 minutes'),
 -- 65, e1 : une demande soldee sans trace lisible de charge.refunded, puis un echec.
 (pg_temp.u('58'), pg_temp.u('65'), pg_temp.u('e1'), 5500, 1500, 'USD', '{}'::jsonb, pg_temp.u('88'), 'remboursee',
  're_h1s_8', NULL, pg_temp.u('a1'), now() - interval '3 hours', now() - interval '170 minutes'),
 (pg_temp.u('59'), pg_temp.u('65'), pg_temp.u('e1'), 4000, 4000, 'USD', '{}'::jsonb, pg_temp.u('89'), 'echec',
  NULL, 'carte expiree', pg_temp.u('a1'), now() - interval '1 hour', now() - interval '59 minutes');
-- Rembourse depuis le tableau de bord Stripe : charge.refunded ecrit l'entree de remboursement et sa trace.
SELECT pg_temp.rembourse_stripe('63', 'e2', 2000, now() - interval '30 minutes', 'evt_h1s_r');
SELECT pg_temp.rembourse_stripe('64', 'e1', 2000, now() - interval '172 minutes', 'evt_h1s_r5');
SELECT pg_temp.rembourse_stripe('64', 'e2', 3000, now() - interval '30 minutes', 'evt_h1s_r7');

SELECT pg_temp.qui_foyer(pg_temp.u('d1'), 'guardian');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE h1s_pai AS SELECT public.paiements_foyer() AS p;
CREATE TEMP TABLE h1s_mvt AS SELECT public.mouvements_profil_foyer(pg_temp.u('e1')) AS m1,
                                    public.mouvements_profil_foyer(pg_temp.u('e2')) AS m2,
                                    public.derniers_mouvements_foyer(50) AS d;
RESET ROLE;
SELECT pg_temp.vrai(
  pg_temp.cles(pg_temp.de((SELECT p FROM h1s_pai), pg_temp.entree('61', 'e1')))
    = 'date,devise,id,justificatifDisponible,montantMineur,statut'
  AND pg_temp.cles(pg_temp.de((SELECT m1 FROM h1s_mvt), pg_temp.entree('61', 'e1')))
    = 'date,id,montant,nature,periode,recu,statut',
  'R2 : un paiement sans remboursement sort a l''identique (aucune cle ajoutee), paiements et mouvements');
SELECT pg_temp.vrai((SELECT x -> 'remboursement' ->> 'etat' = 'demande'
                        AND (x -> 'remboursement' -> 'montant' ->> 'mineur')::bigint = 5500
                        AND x -> 'remboursement' ->> 'demandeLe' IS NOT NULL
                        AND x -> 'remboursement' -> 'envoyeLe' = 'null'::jsonb
                       FROM (SELECT pg_temp.de(p, pg_temp.entree('62', 'e1')) AS x FROM h1s_pai) t),
  'R2 : la direction a lance le remboursement -> « demande », 55 $, sa date');
SELECT pg_temp.vrai((SELECT x -> 'remboursement' ->> 'etat' = 'envoye'
                        AND (x -> 'remboursement' -> 'montant' ->> 'mineur')::bigint = 4000
                        AND x -> 'remboursement' -> 'envoyeLe' = 'null'::jsonb
                       FROM (SELECT pg_temp.de(p, pg_temp.entree('62', 'e2')) AS x FROM h1s_pai) t),
  'R2 : Stripe l''a accepte -> « envoye », 40 $, sans date (maj_le n''est pas une date d''envoi)');
SELECT pg_temp.vrai((SELECT x -> 'remboursement' ->> 'etat' = 'echec'
                        AND x -> 'remboursement' ->> 'echecLe' IS NOT NULL
                        AND NOT (x -> 'remboursement') ? 'erreur'
                       FROM (SELECT pg_temp.de(p, pg_temp.entree('63', 'e1')) AS x FROM h1s_pai) t),
  'R2 : Stripe l''a refuse -> « echec », sa date ; le texte technique du refus ne sort pas vers la famille');
SELECT pg_temp.vrai((SELECT x -> 'remboursement' ->> 'etat' = 'envoye'
                        AND (x -> 'remboursement' -> 'montant' ->> 'mineur')::bigint = 2000
                        AND x -> 'remboursement' -> 'demandeLe' = 'null'::jsonb
                       FROM (SELECT pg_temp.de(p, pg_temp.entree('63', 'e2')) AS x FROM h1s_pai) t),
  'R2 : rembourse hors de l''application (charge.refunded seul) -> « envoye », 20 $');
SELECT pg_temp.vrai((SELECT x -> 'remboursement' ->> 'etat' = 'envoye'
                        AND (x -> 'remboursement' -> 'montant' ->> 'mineur')::bigint = 2000
                        AND (x -> 'remboursement' ->> 'envoyeLe')::timestamptz
                              = (SELECT rp.cree_le FROM public.remboursements_paiement rp
                                  WHERE rp.commande_id = pg_temp.u('64') AND rp.profile_id = pg_temp.u('e1'))
                       FROM (SELECT pg_temp.de(p, pg_temp.entree('64', 'e1')) AS x FROM h1s_pai) t),
  'R2 (3A) : 20 $ rembourses puis une seconde demande en echec -> « envoye » 20 $, jamais « echec »');
SELECT pg_temp.vrai((SELECT x -> 'remboursement' ->> 'etat' = 'envoye'
                        AND (x -> 'remboursement' -> 'montant' ->> 'mineur')::bigint = 3000
                        AND x -> 'remboursement' -> 'demandeLe' = 'null'::jsonb
                        AND (x -> 'remboursement' ->> 'envoyeLe')::timestamptz
                              = (SELECT rp.cree_le FROM public.remboursements_paiement rp
                                  WHERE rp.commande_id = pg_temp.u('64') AND rp.profile_id = pg_temp.u('e2'))
                       FROM (SELECT pg_temp.de(p, pg_temp.entree('64', 'e2')) AS x FROM h1s_pai) t),
  'R2 (3B) : une demande en echec puis rembourse depuis le tableau de bord Stripe -> « envoye » 30 $');
SELECT pg_temp.vrai((SELECT x -> 'remboursement' ->> 'etat' = 'envoye'
                        AND (x -> 'remboursement' -> 'montant' ->> 'mineur')::bigint = 1500
                        AND x -> 'remboursement' -> 'envoyeLe' = 'null'::jsonb
                       FROM (SELECT pg_temp.de(p, pg_temp.entree('65', 'e1')) AS x FROM h1s_pai) t),
  'R2 : une demande soldee puis un echec -> « envoye » 15 $, sans date inventee');
SELECT pg_temp.vrai(
  pg_temp.de((SELECT m1 FROM h1s_mvt), pg_temp.entree('62', 'e1')) -> 'remboursement'
    = pg_temp.de((SELECT p FROM h1s_pai), pg_temp.entree('62', 'e1')) -> 'remboursement'
  AND pg_temp.de((SELECT m2 FROM h1s_mvt), pg_temp.entree('62', 'e2')) -> 'remboursement' ->> 'etat' = 'envoye'
  AND (SELECT x -> 'mouvement' -> 'remboursement' ->> 'etat'
         FROM h1s_mvt, pg_catalog.jsonb_array_elements(d) x
        WHERE x -> 'mouvement' ->> 'id' = pg_temp.entree('63', 'e1')::text) = 'echec',
  'R2 : la meme phrase dans les mouvements de l''eleve et les derniers mouvements du foyer');
SELECT pg_temp.vrai(
  pg_temp.cles(pg_temp.de((SELECT m2 FROM h1s_mvt),
    (SELECT e.id FROM public.wallet_entries e WHERE e.refund_of_entry_id = pg_temp.entree('63', 'e2'))))
    = 'date,id,montant,nature,periode,recu,statut',
  'R2 : la ligne « remboursement » elle-meme sort a l''identique');

-- 62, e2 : charge.refunded arrive (et maj_le bouge a chaque reponse de Stripe) :
-- la date d'envoi est celle de charge.refunded, et elle ne bouge plus.
SELECT pg_temp.rembourse_stripe('62', 'e2', 4000, now() - interval '20 minutes', 'evt_h1s_r2');
UPDATE public.remboursements_demandes SET maj_le = now() WHERE id = pg_temp.u('52');
CREATE TEMP TABLE h1s_r62 AS SELECT pg_temp.remb('62', 'e2') AS r;
UPDATE public.remboursements_demandes SET etat = 'remboursee', maj_le = now() + interval '1 minute'
 WHERE id = pg_temp.u('52');
SELECT pg_temp.vrai((SELECT r ->> 'etat' = 'envoye'
                        AND (r ->> 'envoyeLe')::timestamptz = now() - interval '20 minutes' FROM h1s_r62)
                AND pg_temp.remb('62', 'e2') ->> 'etat' = 'envoye'
                AND (pg_temp.remb('62', 'e2') ->> 'envoyeLe')::timestamptz = now() - interval '20 minutes',
  'R2 : « envoye » porte la date de charge.refunded, stable quand maj_le change (puis une fois soldee)');

-- Une nouvelle demande apres l'echec : une demande en cours passe d'abord.
INSERT INTO public.remboursements_demandes(id, commande_id, profile_id, montant_propose_mineur, montant_mineur, devise,
                                           detail, cle, etat, demande_par, demande_le, maj_le)
VALUES (pg_temp.u('54'), pg_temp.u('63'), pg_temp.u('e1'), 5500, 5500, 'USD', '{}'::jsonb, pg_temp.u('84'),
        'confirmee', pg_temp.u('a1'), now() - interval '10 minutes', now() - interval '10 minutes');
SELECT pg_temp.vrai(pg_temp.remb('63', 'e1') ->> 'etat' = 'demande',
  'R2 : une nouvelle demande apres un echec -> « demande »');

-- L'eleve adulte lit ses mouvements par le meme chemin (mes_mouvements_eleve ->
-- private.bf1_mouvements_profil -> private.bf1_mouvement_json) : meme cle.
SELECT pg_temp.vrai(pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.mes_mouvements_eleve(integer)'::regprocedure),
                      'private.bf1_mouvements_profil(') > 0
                AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.bf1_mouvements_profil(uuid,integer)'::regprocedure),
                      'private.bf1_mouvement_json(') > 0,
  'R2 : l''eleve adulte lit ses mouvements par le meme chemin (meme cle « remboursement »)');
SELECT pg_temp.vrai(NOT has_function_privilege('authenticated', 'private.h1s_remboursement_json(bigint)', 'EXECUTE')
                AND NOT has_function_privilege('anon', 'private.h1s_remboursement_json(bigint)', 'EXECUTE')
                AND NOT has_function_privilege('anon', 'public.paiements_foyer(bigint)', 'EXECUTE'),
  'R2 : droits : la fonction privee est fermee, paiements_foyer reste ferme a anon');

ROLLBACK;
\o
\echo 'scenarios_h1_suite : OK'
