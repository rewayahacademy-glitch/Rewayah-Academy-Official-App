-- PAIE-SUITE, volet 2 (11/12/2026, migration 20261211261000) : P5 du guide de l'enseignant. Les gains de
-- remplacement sont verses quand ils atteignent le minimum fixe par la direction ; sinon retenus et reportes.
--
--  b1 : enseignante attitree de la Classe c1 ; b2 : remplacante.
--  s1 decembre 2026, b2 remplace dans c1, e1 present -> 190 (gain de remplacement de b2)
--  s2 janvier 2027,  b2 remplace dans c1, e1 present -> 190
--  s3 decembre 2026, b1 dans sa Classe, e1 present   -> 190 (pas un remplacement)
--  Sans minimum : tout est verse. Minimum 3,00 $ des decembre : decembre retenu (1,90 $), janvier verse
--  3,80 $ (report + gains).
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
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
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS
  $$ SELECT ('b9500000-0000-4000-8000-0000000000' || p)::uuid $$;
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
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
-- Le releve mensuel d'un enseignant (lu par la direction).
CREATE FUNCTION pg_temp.ligne(p_mois date, p_ens text) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT e FROM jsonb_array_elements(public.releve_paie_mensuel(p_mois) -> 'enseignants') e
      WHERE e ->> 'enseignantId' = pg_temp.u(p_ens)::text $$;
CREATE FUNCTION pg_temp.mineur(j jsonb, p_cle text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT (j -> p_cle ->> 'mineur')::bigint $$;
GRANT EXECUTE ON FUNCTION pg_temp.ligne(date, text), pg_temp.mineur(jsonb, text) TO authenticated;

-- ------------------------------------------------------------------
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'pm-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','b2','e1']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role = 'student' THEN pg_temp.u('f1') END,
       x.prenom, 'PM', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','PM-ADM-01','admin','Direction'),
   ('b1','PM-ENS-01','teacher','Attitree'),
   ('b2','PM-ENS-02','teacher','Remplacante'),
   ('e1','PM-ELV-01','student','Eleve')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
VALUES (pg_temp.u('e1'), 'minor'::public.student_type, 'standard'::public.interface_mode);
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'Classe PM', 1, 8, 'Europe/Paris');

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u(x.ens), x.debut, x.debut + interval '60 minutes', 'planned', pg_temp.u('c1')
  FROM (VALUES ('01', 'b2', TIMESTAMPTZ '2026-12-02 08:00+01'),
               ('02', 'b2', TIMESTAMPTZ '2027-01-05 08:00+01'),
               ('03', 'b1', TIMESTAMPTZ '2026-12-09 08:00+01')) AS x(id, ens, debut);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x), pg_temp.u('e1'), 'student'::public.participant_role FROM unnest(ARRAY['01','02','03']) x;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    (1,'01','b2','joined',0), (2,'01','b2','left',3600),
    (3,'02','b2','joined',0), (4,'02','b2','left',3600),
    (5,'03','b1','joined',0), (6,'03','b1','left',3600),
    (10,'01','e1','joined',0), (11,'01','e1','left',3600),
    (12,'02','e1','joined',0), (13,'02','e1','left',3600),
    (14,'03','e1','joined',0), (15,'03','e1','left',3600)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
SELECT pg_temp.u(x.s), 'pm-cahier-' || x.s, jsonb_build_object('version', 1, 'session_id', pg_temp.u(x.s)), pg_temp.u(x.e)
  FROM (VALUES ('01','b2'), ('02','b2'), ('03','b1')) AS x(s, e);

ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'b9500000-0000-4000-8000-0000000000__';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'b9500000-0000-4000-8000-0000000000__';
UPDATE public.sessions s
   SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
 WHERE s.id::text LIKE 'b9500000-0000-4000-8000-0000000000__';
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

SELECT pg_temp.vrai((SELECT count(*) = 3 AND bool_and(m.montant_minor = 190) FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'prestation' AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser'
                        AND m.source_id::text LIKE 'b9500000-0000-4000-8000-0000000000__'),
  'fixture : trois seances payees 190');

-- ------------------------------------------------------------------
-- 1. Sans minimum fixe : tout est verse
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(private.pai_minimum_remplacement_au(DATE '2026-12-01') = 0, 'aucun reglage : minimum 0');
SELECT pg_temp.vrai((SELECT x.gains_mois = 190 AND x.verse = 190 AND x.retenu = 0 AND x.report_entrant = 0
                       FROM private.pai_remplacements_retenus(DATE '2026-12-01') x WHERE x.enseignant = pg_temp.u('b2'))
                AND NOT EXISTS (SELECT 1 FROM private.pai_remplacements_retenus(DATE '2026-12-01') x
                                 WHERE x.enseignant = pg_temp.u('b1')),
  'sans minimum : les 190 de remplacement de b2 sont verses ; b1 n''a aucun remplacement');

SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai(pg_temp.mineur(pg_temp.ligne(DATE '2026-12-01', 'b2'), 'montant') = 190,
  'direction, sans minimum : b2 a verser 190 en decembre');

-- ------------------------------------------------------------------
-- 2. La direction fixe le minimum (garde, mois passe refuse)
-- ------------------------------------------------------------------
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
DO $$
BEGIN
  BEGIN
    PERFORM public.fixer_minimum_remplacement(300, NULL);
    RAISE EXCEPTION 'ROUGE : un enseignant a fixe le minimum';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'OK un enseignant ne fixe pas le minimum';
  END;
END $$;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
DO $$
BEGIN
  BEGIN
    PERFORM public.fixer_minimum_remplacement(300,
      (date_trunc('month', now() AT TIME ZONE 'Europe/Paris') - interval '1 month')::date);
    RAISE EXCEPTION 'ROUGE : un mois passe a ete change';
  EXCEPTION WHEN invalid_parameter_value THEN
    RAISE NOTICE 'OK un mois passe ne se change pas';
  END;
  BEGIN
    PERFORM public.fixer_minimum_remplacement(-1, NULL);
    RAISE EXCEPTION 'ROUGE : un minimum negatif a ete accepte';
  EXCEPTION WHEN invalid_parameter_value THEN
    RAISE NOTICE 'OK un minimum negatif est refuse';
  END;
END $$;
SELECT pg_temp.vrai((SELECT (j -> 'minimum' ->> 'mineur')::bigint = 300
                       FROM (SELECT public.fixer_minimum_remplacement(300, NULL) AS j) q),
  'la direction fixe 3,00 $ pour le mois en cours');
RESET ROLE;
SELECT pg_temp.vrai((SELECT count(*) = 1 AND bool_and(x.decide_par = pg_temp.u('a1') AND x.montant_minor = 300)
                       FROM public.paie_minimum_remplacement x),
  'le reglage est ecrit, avec qui l''a fixe');

-- Pour la suite, le minimum vaut des decembre 2026 (le mois en cours au moment du scenario peut etre plus
-- tard : sa ligne porte le meme montant, le resultat ne change pas).
INSERT INTO public.paie_minimum_remplacement (mois_effet, montant_minor, devise, decide_par)
VALUES (DATE '2026-12-01', 300, 'USD', pg_temp.u('a1'))
ON CONFLICT (mois_effet) DO NOTHING;

-- ------------------------------------------------------------------
-- 3. Decembre retenu, janvier verse avec le report
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT x.gains_mois = 190 AND x.report_entrant = 0 AND x.minimum = 300
                            AND x.verse = 0 AND x.retenu = 190
                       FROM private.pai_remplacements_retenus(DATE '2026-12-01') x WHERE x.enseignant = pg_temp.u('b2')),
  'decembre : 1,90 $ de remplacement sous le minimum de 3,00 $ : retenus');
SELECT pg_temp.vrai((SELECT x.gains_mois = 190 AND x.report_entrant = 190 AND x.verse = 380 AND x.retenu = 0
                       FROM private.pai_remplacements_retenus(DATE '2027-01-01') x WHERE x.enseignant = pg_temp.u('b2')),
  'janvier : report 1,90 $ + 1,90 $ = 3,80 $ : tout est verse');
SELECT pg_temp.vrai((SELECT sum(x.verse) = 380 FROM (
                       SELECT * FROM private.pai_remplacements_retenus(DATE '2026-12-01')
                       UNION ALL SELECT * FROM private.pai_remplacements_retenus(DATE '2027-01-01')) x
                      WHERE x.enseignant = pg_temp.u('b2')),
  'aucun gain perdu : verse sur les deux mois = gains des deux mois');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.pai_remplacements_retenus(DATE '2027-02-01') x
                                 WHERE x.enseignant = pg_temp.u('b2')),
  'fevrier : plus rien a reporter');

SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai((SELECT pg_temp.mineur(l, 'montant') = 0 AND pg_temp.mineur(l, 'montantSeances') = 190
                            AND pg_temp.mineur(l -> 'remplacement', 'retenu') = 190
                            AND pg_temp.mineur(l -> 'remplacement', 'minimum') = 300
                       FROM (SELECT pg_temp.ligne(DATE '2026-12-01', 'b2') AS l) q),
  'direction, decembre : b2 a verser 0 (1,90 $ retenus sous 3,00 $), seances 1,90 $ inchangees');
SELECT pg_temp.vrai((SELECT pg_temp.mineur(l, 'montant') = 190 AND jsonb_typeof(l -> 'remplacement') = 'null'
                       FROM (SELECT pg_temp.ligne(DATE '2026-12-01', 'b1') AS l) q),
  'direction, decembre : b1 (sa propre Classe) a verser 190, aucun remplacement');
SELECT pg_temp.vrai((SELECT pg_temp.mineur(j, 'minimumRemplacement') = 300
                            AND pg_temp.mineur(j, 'total') = (SELECT sum((e -> 'montant' ->> 'mineur')::bigint)
                                                                 FROM jsonb_array_elements(j -> 'enseignants') e)
                       FROM (SELECT public.releve_paie_mensuel(DATE '2026-12-01') AS j) q),
  'direction, decembre : minimum en tete, total = somme des montants a verser');
SELECT pg_temp.vrai((SELECT pg_temp.mineur(l, 'montant') = 380
                       FROM (SELECT pg_temp.ligne(DATE '2027-01-01', 'b2') AS l) q),
  'direction, janvier : b2 a verser 3,80 $');
SELECT pg_temp.vrai((SELECT pg_temp.mineur(j, 'total') = 0 AND pg_temp.mineur(j, 'totalSeances') = 190
                            AND pg_temp.mineur(j -> 'remplacement', 'retenu') = 190
                       FROM (SELECT public.releve_paie_seances(DATE '2026-12-01', pg_temp.u('b2')) AS j) q),
  'direction, releve de b2 en decembre : total a verser 0, retenu 190');
SELECT pg_temp.qui(pg_temp.u('b2'), 'teacher');
SELECT pg_temp.vrai((SELECT pg_temp.mineur(j, 'totalARecevoir') = 0
                            AND pg_temp.mineur(j -> 'remplacement', 'retenu') = 190
                            AND pg_temp.mineur(j -> 'remplacement', 'minimum') = 300
                       FROM (SELECT public.mes_revenus_enseignant(DATE '2026-12-01') AS j) q),
  'b2, decembre : a recevoir 0, 1,90 $ retenus jusqu''a 3,00 $ (motif)');
SELECT pg_temp.vrai((SELECT pg_temp.mineur(j, 'totalARecevoir') = 380
                            AND pg_temp.mineur(j -> 'remplacement', 'reportEntrant') = 190
                       FROM (SELECT public.mes_revenus_enseignant(DATE '2027-01-01') AS j) q),
  'b2, janvier : a recevoir 3,80 $ dont 1,90 $ reportes');
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((SELECT pg_temp.mineur(j, 'totalARecevoir') = 190 AND jsonb_typeof(j -> 'remplacement') = 'null'
                       FROM (SELECT public.mes_revenus_enseignant(DATE '2026-12-01') AS j) q),
  'b1, decembre : a recevoir 190, aucun remplacement');
RESET ROLE;

-- ------------------------------------------------------------------
-- 4. Droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT bool_and(NOT has_table_privilege(r, 'public.paie_minimum_remplacement', 'SELECT')
                                     AND NOT has_function_privilege(r, 'private.pai_remplacements_retenus(date)', 'EXECUTE'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'public']) AS r)
                AND NOT has_function_privilege('anon', 'public.fixer_minimum_remplacement(bigint,date)', 'EXECUTE')
                AND has_function_privilege('authenticated', 'public.fixer_minimum_remplacement(bigint,date)', 'EXECUTE')
                AND (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.paie_minimum_remplacement'::regclass),
  'droits : reglage et calcul fermes, geste ouvert aux comptes connectes (garde admin) ; RLS active');

\o
ROLLBACK;
