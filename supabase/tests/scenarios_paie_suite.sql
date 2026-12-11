-- PAIE-SUITE, volet 1 (11/12/2026, migration 20261211260000) : les seances de decembre 2026 payees sous
-- `v2.2.0` avant GUIDE-PRIME sont corrigees en ajout seul (ecriture d'ecart, motif, lectures).
--
-- Avant GUIDE-PRIME (simule : la date de paie anticipee de v2.3.0 est repoussee le temps de clore) :
--  s90 novembre, enfant, e1 present                       -> 199 (v2.1.0), jamais corrigee
--  s91 decembre, enfant, e1 present                       -> 199 sous v2.2.0 ; nouveau 190 : ecart -9
--  s92 decembre, enfant, e1 present, e2 absent (mois paye)-> 199 sous v2.2.0 ; nouveau 285 : ecart +86
--  s93 decembre, classe vide, e2 absent (mois paye),
--      enseignante entree a 7 minutes                     -> rien d'ecrit (0) ; nouveau 95 : premiere ecriture
--  s94 decembre, adulte 90, e1 present                    -> 236 sous v2.2.0 ; nouveau 236 : rien
-- Apres GUIDE-PRIME :
--  s95 decembre, enfant, e1 present                       -> 190 sous v2.3.0 : rien a corriger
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
CREATE FUNCTION pg_temp.d(p_seance text) RETURNS timestamptz LANGUAGE sql AS
  $$ SELECT s.started_at FROM public.sessions s WHERE s.id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS bigint LANGUAGE sql AS
  $$ SELECT m.montant_minor FROM public.tresorerie_mouvements m
      WHERE m.source_type = 'prestation' AND m.source_id = pg_temp.u(p_seance)::text
        AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree' $$;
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
-- Fixtures
-- ------------------------------------------------------------------
INSERT INTO auth.users(id, email)
SELECT pg_temp.u(x), 'ps-' || x || '@test.invalid'
  FROM unnest(ARRAY['a1','b1','d1','e1','e2']) AS x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x.id), x.mat, x.role::public.app_role,
       CASE WHEN x.role IN ('student', 'guardian') THEN pg_temp.u('f1') END,
       x.prenom, 'PS', (CASE x.role WHEN 'teacher' THEN 'provisional_active' ELSE 'active' END)::public.account_status,
       'female'::public.gender
  FROM (VALUES
   ('a1','PS-ADM-01','admin','Direction'),
   ('b1','PS-ENS-01','teacher','Enseignante'),
   ('d1','PS-TUT-01','guardian','Tutrice'),
   ('e1','PS-ELV-01','student','Eleve A'),
   ('e2','PS-ELV-02','student','Eleve B')) AS x(id, mat, role, prenom);
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), 'minor'::public.student_type, 'standard'::public.interface_mode
  FROM unnest(ARRAY['e1','e2']) AS x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 6, 'Classe PS enfants', 1, 8, 'Europe/Paris'),
 (pg_temp.u('c2'), pg_temp.u('b1'), 'adulte', 6, 'Classe PS adultes', 2, 8, 'Europe/Paris');

-- Decembre 2026 : le mois d'e2 est paye.
INSERT INTO public.wallets(id, household_id, currency) VALUES (pg_temp.u('d9'), pg_temp.u('f1'), 'USD');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id, confirme_par_prestataire_le)
VALUES (pg_temp.u('d9'), 5500, 'USD', 'credit', pg_temp.u('e2'), now());
INSERT INTO public.factures_mensuelles
  (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
VALUES (pg_temp.u('e2'), pg_temp.u('f1'), DATE '2026-12-01', 'v2.2.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer');
SELECT private.fac_financer_profil(pg_temp.u('e2'));

INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.u(x.id), pg_temp.u('b1'), x.debut, x.debut + x.duree * interval '1 minute', 'planned', pg_temp.u(x.classe)
  FROM (VALUES ('90', TIMESTAMPTZ '2026-11-16 08:00+01', 60, 'c1'),
               ('91', TIMESTAMPTZ '2026-12-01 08:00+01', 60, 'c1'),
               ('92', TIMESTAMPTZ '2026-12-02 08:00+01', 60, 'c1'),
               ('93', TIMESTAMPTZ '2026-12-03 08:00+01', 60, 'c1'),
               ('94', TIMESTAMPTZ '2026-12-04 08:00+01', 90, 'c2'),
               ('95', TIMESTAMPTZ '2026-12-07 08:00+01', 60, 'c1')) AS x(id, debut, duree, classe);
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.u(x.s), pg_temp.u(x.e), 'student'::public.participant_role
  FROM (VALUES ('90','e1'), ('91','e1'), ('92','e1'), ('92','e2'), ('93','e2'), ('94','e1'), ('95','e1')) AS x(s, e);
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.u(x.s), pg_temp.u(x.p), x.t::public.session_event_type,
       pg_temp.d(x.s) + x.sec * interval '1 second', 'livekit_webhook'
  FROM (VALUES
    (1,'90','b1','joined',0), (2,'90','b1','left',3600),
    (3,'91','b1','joined',0), (4,'91','b1','left',3600),
    (5,'92','b1','joined',0), (6,'92','b1','left',3600),
    (7,'93','b1','joined',420), (8,'93','b1','left',3600),
    (9,'94','b1','joined',0), (10,'94','b1','left',5400),
    (11,'95','b1','joined',0), (12,'95','b1','left',3600),
    (20,'90','e1','joined',0), (21,'90','e1','left',3600),
    (22,'91','e1','joined',0), (23,'91','e1','left',3600),
    (24,'92','e1','joined',0), (25,'92','e1','left',3600),
    (26,'94','e1','joined',0), (27,'94','e1','left',5400),
    (28,'95','e1','joined',0), (29,'95','e1','left',3600)
  ) AS x(ordre, s, p, t, sec)
 ORDER BY x.ordre;
-- Le cahier de chaque seance (sinon le releve met la seance en attente).
INSERT INTO public.lesson_reports(session_id, idempotency_key, content, author_profile_id)
SELECT pg_temp.u(x), 'ps-cahier-' || x, jsonb_build_object('version', 1, 'session_id', pg_temp.u(x)), pg_temp.u('b1')
  FROM unnest(ARRAY['90','91','92','93','94','95']) AS x;

-- Avant GUIDE-PRIME : la paie anticipee de v2.3.0 n'existe pas encore (simulation dans la transaction).
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = DATE '2027-01-01' WHERE politique_version = 'v2.3.0';
SELECT pg_temp.vrai((SELECT p.version = 'v2.2.0' FROM private.pai_politique_au(DATE '2026-12-02') p),
  'simulation : avant GUIDE-PRIME, decembre est paye sous v2.2.0');

CREATE FUNCTION pg_temp.clore(p_ids text[]) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
  UPDATE public.sessions SET status = 'preflight' WHERE id = ANY (SELECT pg_temp.u(x) FROM unnest(p_ids) x);
  UPDATE public.sessions SET status = 'in_progress' WHERE id = ANY (SELECT pg_temp.u(x) FROM unnest(p_ids) x);
  UPDATE public.sessions s
     SET finance_started_at = s.started_at, finance_ended_at = s.ended_at, status = 'ended'
   WHERE s.id = ANY (SELECT pg_temp.u(x) FROM unnest(p_ids) x);
  ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;
END $$;
SELECT pg_temp.clore(ARRAY['90','91','92','93','94']);

SELECT pg_temp.vrai(pg_temp.paie('90') = 199 AND pg_temp.paie('91') = 199 AND pg_temp.paie('92') = 199
                    AND pg_temp.paie('93') IS NULL AND pg_temp.paie('94') = 236,
  'avant GUIDE-PRIME : 199, 199, 199 (absent non paye), rien (classe vide), 236');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.paie_seances_motifs WHERE session_id IN
                     (SELECT pg_temp.u(x) FROM unnest(ARRAY['90','91','92','93','94']) x)),
  'avant GUIDE-PRIME : v2.2.0 n''ecrit aucun motif');

-- GUIDE-PRIME installe : la paie anticipee revient au 01/12/2026, puis s95 se clot sous v2.3.0.
UPDATE public.politique_paie_effet SET date_effet_paie = DATE '2026-12-01' WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;
SELECT pg_temp.clore(ARRAY['95']);
SELECT pg_temp.vrai(pg_temp.paie('95') = 190, 's95 close apres GUIDE-PRIME : 190 sous v2.3.0');

-- Photographie des ecritures d'avant la correction.
CREATE TEMP TABLE avant AS SELECT * FROM public.tresorerie_mouvements;
CREATE TEMP TABLE motifs_avant AS SELECT * FROM public.paie_seances_motifs;

-- ------------------------------------------------------------------
-- 1. La correction
-- ------------------------------------------------------------------
SELECT pg_temp.vrai(private.pai_corriger_politique_paie(DATE '2026-12-01') = 3,
  'correction : 3 seances corrigees (s91, s92, s93)');
SELECT pg_temp.vrai((SELECT count(*) = 3 FROM public.paie_corrections_seance k
                      WHERE k.session_id IN (SELECT pg_temp.u(x) FROM unnest(ARRAY['91','92','93']) x)),
  'une ligne de correction pour s91, s92, s93');

SELECT pg_temp.vrai((SELECT k.nature = 'ecart' AND k.politique_ancienne = 'v2.2.0' AND k.politique_nouvelle = 'v2.3.0'
                            AND k.montant_ancien_minor = 199 AND k.montant_nouveau_minor = 190 AND k.ecart_minor = -9
                            AND k.enseignant_id = pg_temp.u('b1')
                            AND k.motif = 'correction : guide en vigueur au 01/12/2026'
                       FROM public.paie_corrections_seance k WHERE k.session_id = pg_temp.u('91')),
  's91 : 199 -> 190, ecart -9, enseignante, motif du guide');
SELECT pg_temp.vrai((SELECT count(*) = 2
                            AND bool_and(m.montant_minor = 9 AND m.source_type = 'correction'
                                         AND m.regle = 'remuneration_correction'
                                         AND m.motif = 'correction : guide en vigueur au 01/12/2026')
                            AND bool_or(m.coffre = 'paie_a_decaisser' AND m.sens = 'sortie')
                            AND bool_or(m.coffre = 'fonds_clients_engages' AND m.sens = 'entree')
                            AND count(DISTINCT m.transfert_id) = 1
                            AND bool_and(m.survenu_le = (SELECT a.survenu_le FROM avant a WHERE a.source_type = 'prestation'
                                                           AND a.source_id = pg_temp.u('91')::text
                                                           AND a.regle = 'remuneration_due'))
                       FROM public.tresorerie_mouvements m
                      WHERE m.source_type = 'correction' AND m.source_id = pg_temp.u('91')::text),
  's91 : ecriture d''ecart negative (paie a decaisser -9, fonds clients +9), meme date que la paie');
SELECT pg_temp.vrai((SELECT k.ecart_minor = 86 AND k.montant_nouveau_minor = 285
                       FROM public.paie_corrections_seance k WHERE k.session_id = pg_temp.u('92'))
                AND private.pai_correction_ecart(pg_temp.u('92')) = 86
                AND private.pai_correction_ecart(pg_temp.u('91')) = -9
                AND private.pai_correction_ecart(pg_temp.u('94')) = 0,
  's92 : 199 -> 285 (absent paye a moitie), ecart +86 ; s91 -9 ; s94 0');
SELECT pg_temp.vrai((SELECT m.motif = 'normale' AND m.politique_version = 'v2.3.0'
                       FROM public.paie_seances_motifs m WHERE m.session_id = pg_temp.u('92'))
                AND (SELECT sum(e.part_mineur) = 285
                            AND bool_or(e.profile_id = pg_temp.u('e2') AND e.motif = 'absent_moitie' AND e.poids_pour_mille = 500)
                       FROM public.paie_seance_eleves e WHERE e.session_id = pg_temp.u('92')),
  's92 : motifs de la nouvelle regle ecrits, parts = 285, e2 absent a moitie');
SELECT pg_temp.vrai((SELECT k.nature = 'premiere_ecriture' AND k.montant_ancien_minor = 0 AND k.ecart_minor = 95
                            AND k.transfert_id IS NULL
                       FROM public.paie_corrections_seance k WHERE k.session_id = pg_temp.u('93'))
                AND pg_temp.paie('93') = 95
                AND private.pai_correction_ecart(pg_temp.u('93')) = 0
                AND (SELECT m.motif = 'classe_absente_comptee' FROM public.paie_seances_motifs m
                      WHERE m.session_id = pg_temp.u('93')),
  's93 : rien d''ecrit avant, paie ecrite par le chemin ordinaire (95, classe absente comptee), aucun ecart ajoute');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.paie_corrections_seance k
                                 WHERE k.session_id IN (pg_temp.u('90'), pg_temp.u('94'), pg_temp.u('95'))),
  's90 (novembre), s94 (ecart nul) et s95 (deja sous v2.3.0) : aucune correction');

-- Aucune ecriture existante n'a change ni disparu.
SELECT pg_temp.vrai(NOT EXISTS (SELECT a.* FROM avant a EXCEPT SELECT m.* FROM public.tresorerie_mouvements m),
  'aucune ecriture de tresorerie existante modifiee ni retiree');
SELECT pg_temp.vrai(NOT EXISTS (SELECT a.* FROM motifs_avant a EXCEPT SELECT m.* FROM public.paie_seances_motifs m),
  'aucun motif existant modifie ni retire');
SELECT pg_temp.vrai((SELECT count(*) FROM public.tresorerie_mouvements m
                      WHERE NOT EXISTS (SELECT 1 FROM avant a WHERE a.id = m.id)) = 6,
  'ajouts seuls : 2 ecritures d''ecart (s91), 2 (s92), 2 de paie ordinaire (s93)');

-- ------------------------------------------------------------------
-- 2. Rejouable, une seule fois
-- ------------------------------------------------------------------
CREATE TEMP TABLE apres AS SELECT * FROM public.tresorerie_mouvements;
SELECT pg_temp.vrai(private.pai_corriger_politique_paie(DATE '2026-12-01') = 0,
  'rejeu : aucune nouvelle correction');
SELECT pg_temp.vrai((SELECT count(*) FROM public.tresorerie_mouvements) = (SELECT count(*) FROM apres)
                AND (SELECT count(*) = 3 FROM public.paie_corrections_seance k
                      WHERE k.session_id::text LIKE 'b9400000-0000-4000-8000-0000000000__'),
  'rejeu : aucune ecriture de plus');
SELECT pg_temp.vrai(private.pai_corriger_politique_paie(DATE '2026-11-01') = 0,
  'depuis le 01/11 : novembre (v2.1.0, deja la bonne version) n''est jamais corrige');
DO $$
BEGIN
  BEGIN
    UPDATE public.paie_corrections_seance SET ecart_minor = 1 WHERE session_id = pg_temp.u('91');
    RAISE EXCEPTION 'ROUGE : une correction a pu etre modifiee';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'OK une correction ne se modifie pas';
  END;
END $$;

-- ------------------------------------------------------------------
-- 3. Ce que voient l'enseignante et la direction
-- ------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT pg_temp.qui(pg_temp.u('b1'), 'teacher');
SELECT pg_temp.vrai((SELECT (s -> 'montant' ->> 'mineur')::bigint = 285
                            AND (s -> 'correction' -> 'ecart' ->> 'mineur')::bigint = 86
                            AND s -> 'correction' ->> 'motif' = 'correction : guide en vigueur au 01/12/2026'
                       FROM jsonb_array_elements(public.mes_revenus_enseignant(DATE '2026-12-01') -> 'seances') s
                      WHERE s ->> 'seanceId' = pg_temp.u('92')::text),
  'enseignante, revenus : s92 a 285, correction +86 et son motif');
SELECT pg_temp.vrai((SELECT (j -> 'totalARecevoir' ->> 'mineur')::bigint = 190 + 285 + 95 + 236 + 190
                       FROM (SELECT public.mes_revenus_enseignant(DATE '2026-12-01') AS j) q),
  'enseignante, revenus : a recevoir en decembre = 190 + 285 + 95 + 236 + 190');
SELECT pg_temp.vrai((SELECT (s -> 'correction' -> 'ancien' ->> 'mineur')::bigint = 199
                            AND (s -> 'correction' -> 'nouveau' ->> 'mineur')::bigint = 190
                            AND s ->> 'motif' = 'normale'
                       FROM jsonb_array_elements(public.mes_motifs_paie_enseignant(DATE '2026-12-01') -> 'seances') s
                      WHERE s ->> 'seanceId' = pg_temp.u('91')::text),
  'enseignante, motifs : s91 199 -> 190, motif « normale »');
SELECT pg_temp.vrai((SELECT jsonb_typeof(s -> 'correction') = 'null'
                       FROM jsonb_array_elements(public.mes_motifs_paie_enseignant(DATE '2026-12-01') -> 'seances') s
                      WHERE s ->> 'seanceId' = pg_temp.u('95')::text),
  'enseignante, motifs : s95 sans correction');
SELECT pg_temp.vrai((SELECT (d ->> 'minutesPayees')::int = 60
                       FROM jsonb_array_elements(public.mes_durees_payees_enseignant(DATE '2026-12-01')) d
                      WHERE d ->> 'seanceId' = pg_temp.u('92')::text)
                AND (SELECT (d ->> 'minutesPayees')::int = 60
                       FROM jsonb_array_elements(public.mes_durees_payees_enseignant(DATE '2026-12-01')) d
                      WHERE d ->> 'seanceId' = pg_temp.u('95')::text),
  'enseignante, durees payees : s92 (corrigee) et s95 (v2.3.0) affirmees, 60 minutes');
SELECT pg_temp.qui(pg_temp.u('a1'), 'admin');
SELECT pg_temp.vrai((SELECT (s -> 'montant' ->> 'mineur')::bigint = 190
                            AND (s -> 'correction' -> 'ecart' ->> 'mineur')::bigint = -9
                       FROM jsonb_array_elements(public.releve_paie_seances(DATE '2026-12-01', pg_temp.u('b1')) -> 'seances') s
                      WHERE s ->> 'seanceId' = pg_temp.u('91')::text),
  'direction, releve de l''enseignante : s91 a 190, correction -9');
SELECT pg_temp.vrai((SELECT (e -> 'montantSeances' ->> 'mineur')::bigint = 190 + 285 + 95 + 236 + 190
                       FROM jsonb_array_elements(public.releve_paie_mensuel(DATE '2026-12-01') -> 'enseignants') e
                      WHERE e ->> 'enseignantId' = pg_temp.u('b1')::text),
  'direction, releve mensuel : les seances de l''enseignante comptent les corrections');
SELECT pg_temp.vrai((SELECT (e -> 'montantSeances' ->> 'mineur')::bigint = 199
                       FROM jsonb_array_elements(public.releve_paie_mensuel(DATE '2026-11-01') -> 'enseignants') e
                      WHERE e ->> 'enseignantId' = pg_temp.u('b1')::text),
  'direction, novembre : 199, inchange');
RESET ROLE;

-- ------------------------------------------------------------------
-- 4. Droits
-- ------------------------------------------------------------------
SELECT pg_temp.vrai((SELECT bool_and(NOT has_table_privilege(r, 'public.paie_corrections_seance', 'SELECT')
                                     AND NOT has_function_privilege(r, 'private.pai_corriger_politique_paie(date)', 'EXECUTE')
                                     AND NOT has_function_privilege(r, 'private.pai_correction_json(uuid,text)', 'EXECUTE'))
                       FROM unnest(ARRAY['authenticated', 'anon', 'public']) AS r)
                AND (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.paie_corrections_seance'::regclass),
  'droits : table et fonctions de correction fermees ; RLS active');

\o
ROLLBACK;
