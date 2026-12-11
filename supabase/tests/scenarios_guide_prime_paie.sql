-- GUIDE-PRIME, paie (11/12/2026, migration 20261211210000) : le guide de l'enseignant prime (directeur,
-- 11/12/2026). La paie du guide (45 % enfant, 47 % adulte, absent a moitie, PAIE-45-47) vaut des le
-- 01/12/2026 ; « a l'heure » pour une classe entierement absente veut dire avant les 8 minutes du guide.
--
-- Les dates sont celles de la production (v2.2.0 au 01/12/2026, v2.3.0 au 01/01/2027) : le scenario ne
-- les change pas.
--
--  s80 novembre 2026, enfant, e1 present               -> 199 (v2.1.0, ancien calcul, aucun motif)
--  s81 decembre 2026, enfant, e1 present               -> 190 (v2.3.0 anticipee : 45 %)
--  s82 decembre, classe vide, e2 absent (mois paye),
--      enseignante entree a 7 minutes                  -> 95 (avant les 8 minutes du guide)
--  s83 decembre, idem, enseignante entree a 9 minutes  -> rien (apres les 8 minutes)
--  s84 decembre, adulte 90, e1 present                 -> 236 (47 %, inchange)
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
  $$ SELECT ('b9300000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
CREATE FUNCTION pg_temp.motif(p_seance text) RETURNS text LANGUAGE sql AS
  $$ SELECT m.motif FROM public.paie_seances_motifs m WHERE m.session_id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text := pg_catalog.json_build_object('aal', 'aal1', 'app_metadata',
                        pg_catalog.json_build_object('role', p_role))::text;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', p_id::text, true);
  PERFORM pg_catalog.set_config('test.uid', p_id::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.u(text) TO authenticated;

-- ------------------------------------------------------------------
-- 0. La politique qui paie, jour par jour
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT p.version = 'v2.1.0' FROM private.pai_politique_au(DATE '2026-11-30') p),
  'le 30/11/2026, la paie suit v2.1.0 (rien d''anticipe)');
SELECT pg_temp.vrai((SELECT p.version = 'v2.3.0' AND p.date_effet = DATE '2026-12-01'
                            AND p.taux_eleve_heure_enfant_mineur = 190 AND p.taux_eleve_heure_adulte_mineur = 157
                       FROM private.pai_politique_au(DATE '2026-12-01') p),
  'le 01/12/2026, la paie suit v2.3.0 (1,90 $ enfant, 1,57 $ adulte), date de paie 01/12/2026');
SELECT pg_temp.vrai((SELECT p.version = 'v2.2.0' FROM private.fac_politique_au(DATE '2026-12-15') p),
  'les familles restent sous v2.2.0 en decembre (prix, remises, factures)');
SELECT pg_temp.vrai((SELECT p.version = 'v2.3.0' AND p.date_effet = DATE '2027-01-01'
                       FROM private.pai_politique_au(DATE '2027-01-15') p),
  'en janvier 2027, v2.3.0 a sa propre date (01/01/2027)');
SELECT pg_temp.vrai((SELECT date_effet = DATE '2027-01-01' FROM public.politiques_commerciales WHERE version = 'v2.3.0'),
  'la ligne publiee de v2.3.0 n''est pas modifiee');
SELECT pg_temp.vrai((SELECT p.version IS NULL FROM private.pai_politique_au(NULL) p),
  'jour inconnu : aucune politique');

-- Une version commerciale publiee apres la date de paie anticipee passe devant elle.
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
INSERT INTO public.politiques_commerciales
SELECT (jsonb_populate_record(NULL::public.politiques_commerciales,
          to_jsonb(p) || jsonb_build_object('version', 'v9.9.9', 'date_effet', DATE '2026-12-10',
                                            'taux_eleve_heure_enfant_mineur', 111, 'plafond_eleve_heure_enfant_mineur', 111))).*
  FROM public.politiques_commerciales p WHERE p.version = 'v2.2.0';
SELECT pg_temp.vrai((SELECT p.version = 'v9.9.9' FROM private.pai_politique_au(DATE '2026-12-15') p)
                AND (SELECT p.version = 'v2.3.0' FROM private.pai_politique_au(DATE '2026-12-05') p),
  'une version publiee au 10/12 passe devant la paie anticipee du 01/12 ; avant le 10/12, v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;

-- ------------------------------------------------------------------
-- Fixtures (la version v9.9.9 de test est ecartee par sa date : plus tard que toutes les seances)
-- ------------------------------------------------------------------
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = DATE '2099-01-01' WHERE version = 'v9.9.9';
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;

INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'gp-' || x || '@test.invalid'
  FROM unnest(ARRAY['b1','d1','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role IN ('student', 'guardian') THEN pg_temp.u('f1') END,
       x.prenom, 'GP', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('b1','GP-ENS-01','teacher','Maryam'),
   ('d1','GP-TUT-01','guardian','Amina'),
   ('e1','GP-ELV-01','student','Yasmine'),
   ('e2','GP-ELV-02','student','Nour')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'An-Nour GP', 1, 8, 'Europe/Paris'),
 (pg_temp.u('c2'), pg_temp.u('b1'), 'adulte', 6, 'Al-Fajr GP', 2, 8, 'Europe/Paris');

-- Decembre 2026 : le mois d'e2 est paye (facture financee, total positif).
INSERT INTO public.wallets(id, household_id, currency) VALUES (pg_temp.u('d9'), pg_temp.u('f1'), 'USD');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id, confirme_par_prestataire_le)
VALUES (pg_temp.u('d9'), 5500, 'USD', 'credit', pg_temp.u('e2'), now());
INSERT INTO public.factures_mensuelles
  (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
VALUES (pg_temp.u('e2'), pg_temp.u('f1'), DATE '2026-12-01', 'v2.2.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer');
SELECT private.fac_financer_profil(pg_temp.u('e2'));
SELECT pg_temp.vrai((SELECT statut = 'financee' FROM public.factures_mensuelles WHERE profile_id = pg_temp.u('e2')),
  'fixture : le mois de decembre d''e2 est paye');

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'), x.debut, x.debut + x.duree * interval '1 minute', 'planned', pg_temp.u(x.classe)
  FROM (VALUES ('80', TIMESTAMPTZ '2026-11-16 08:00+01', 60, 'c1'),
               ('81', TIMESTAMPTZ '2026-12-07 08:00+01', 60, 'c1'),
               ('82', TIMESTAMPTZ '2026-12-08 08:00+01', 60, 'c1'),
               ('83', TIMESTAMPTZ '2026-12-09 08:00+01', 60, 'c1'),
               ('84', TIMESTAMPTZ '2026-12-10 08:00+01', 90, 'c2')) AS x(id, debut, duree, classe);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x.s), pg_temp.u(x.e), 'student'::public.participant_role
  FROM (VALUES ('80','e1'), ('81','e1'), ('82','e2'), ('83','e2'), ('84','e1')) AS x(s, e);
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    (1,'80','b1','joined',0), (2,'80','b1','left',3600),
    (3,'81','b1','joined',0), (4,'81','b1','left',3600),
    (5,'82','b1','joined',420), (6,'82','b1','left',3600),
    (7,'83','b1','joined',540), (8,'83','b1','left',3600),
    (9,'84','b1','joined',0), (10,'84','b1','left',5400),
    (20,'80','e1','joined',0), (21,'80','e1','left',3600),
    (22,'81','e1','joined',0), (23,'81','e1','left',3600),
    (24,'84','e1','joined',0), (25,'84','e1','left',5400)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;

ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'b9300000-0000-4000-8000-0000000000__';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'b9300000-0000-4000-8000-0000000000__';
UPDATE public.sessions s
   SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
 WHERE s.id::text LIKE 'b9300000-0000-4000-8000-0000000000__';
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

-- ------------------------------------------------------------------
-- 1. Novembre garde l'ancien calcul, decembre paie selon le guide
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('80') = 199 AND pg_temp.motif('80') IS NULL,
  's80 novembre : 199, ancien calcul, aucun motif');
SELECT pg_temp.vrai(pg_temp.paie('81') = 190 AND pg_temp.motif('81') = 'normale',
  's81 decembre, enfant present : 190 (45 % du prix), motif « normale »');
SELECT pg_temp.vrai(pg_temp.paie('84') = 236 AND pg_temp.motif('84') = 'normale',
  's84 decembre, adulte present 90 minutes : 236 (47 %, inchange)');

-- ------------------------------------------------------------------
-- 2. Classe entierement absente : « a l'heure » = avant les 8 minutes du guide
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('82') = 95 AND pg_temp.motif('82') = 'classe_absente_comptee',
  's82 enseignante entree a 7 minutes, e2 absent (mois paye) : seance comptee, moitie = 95');
SELECT pg_temp.vrai(pg_temp.paie('83') IS NULL AND pg_temp.motif('83') = 'classe_absente_sans_preuve',
  's83 enseignante entree a 9 minutes : trop tard (guide, 8 minutes), rien');

-- ------------------------------------------------------------------
-- 3. Ce que l'enseignante lit : decembre sous la regle du guide, et ses pourcentages
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((SELECT j -> 'regle' ->> 'absentMoisPayePourMille' = '500'
                       FROM (SELECT public.mes_motifs_paie_enseignant(DATE '2026-12-01') AS j) q),
  'lecture : la regle de decembre 2026 est celle du guide (absent mois paye : 500 pour mille)');
SELECT pg_temp.vrai((SELECT j -> 'regle' IS NULL OR jsonb_typeof(j -> 'regle') = 'null'
                       FROM (SELECT public.mes_motifs_paie_enseignant(DATE '2026-11-01') AS j) q),
  'lecture : novembre 2026 n''a pas de regle nouvelle');
RESET ROLE;
SELECT pg_temp.vrai((SELECT c ->> 'version' = 'v2.3.0'
                            AND (SELECT (x ->> 'partPourMille')::int FROM jsonb_array_elements(c -> 'publics') x
                                  WHERE x ->> 'public' = 'enfant') = 450
                            AND (SELECT (x ->> 'partPourMille')::int FROM jsonb_array_elements(c -> 'publics') x
                                  WHERE x ->> 'public' = 'adulte') = 470
                            AND (c ->> 'enVigueur')::boolean
                       FROM (SELECT private.conditions_remuneration_applicables() AS c) q),
  'pourcentages montres a l''enseignant et au candidat : 45 % enfant, 47 % adulte, en vigueur');

-- ------------------------------------------------------------------
-- 4. Droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT bool_and(NOT has_function_privilege(r, 'private.pai_politique_au(date)', 'EXECUTE')
                                     AND NOT has_table_privilege(r, 'public.politique_paie_effet', 'SELECT'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'public']) AS r)
                AND (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.politique_paie_effet'::regclass),
  'droits : pai_politique_au et politique_paie_effet fermes ; RLS active');
SELECT pg_temp.vrai((SELECT NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.oid = 'private.pai_politique_au(date)'::regprocedure
                                         AND NOT (p.prosecdef AND p.proconfig @> ARRAY['search_path=""']))),
  'pai_politique_au : SECURITY DEFINER, search_path vide');

\o
ROLLBACK;
