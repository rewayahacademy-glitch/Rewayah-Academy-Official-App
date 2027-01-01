-- UN COURS DONNE SE PAIE PLEIN (directeur, 01/01/2027, migration 20261226402400). Politique v2.3.0 : 1,90 $ par enfant et par heure,
-- 1,57 $ par adulte ; formule de 60 minutes (enfants) et 90 (adultes). Un cours court d'enfant vaut 1,90 $ ; un cours court d'adulte
-- aussi, jusqu'a ce que le taux adulte a sa duree depasse (des 73 minutes) ; 2,36 $ a 90 minutes.
-- Chaque ligne : le cours planifie, ce que l'enseignante a tenu, et la paie attendue en cents. Avant la migration, un cours de
-- 30 ou 45 minutes valait 95 et 143 (enfant), 79 et 118 (adulte). Rejoue apres toutes les migrations. Tout est annule.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'ROUGE : %', p_label; END IF;
END $$;
-- Le mois passe : toutes les seances sont finies, quel que soit le jour ou l'essai est joue.
CREATE FUNCTION pg_temp.mois() RETURNS date LANGUAGE sql AS
  $$ SELECT (date_trunc('month', (now() AT TIME ZONE 'Europe/Paris')::date) - interval '1 month')::date $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT ('b1400000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;

INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref, survenu_le, source_type, regle, source_id)
VALUES ('fonds_clients_engages', 'entree', 100000000, 'USD', 100000000, 'USD', '2026-01-01', 'encaissement', 'fixture_h16', 'fixture-plein');
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01' WHEN 'v2.1.0' THEN DATE '2000-03-01'
    WHEN 'v2.2.0' THEN DATE '2000-04-01' WHEN 'v2.3.0' THEN pg_temp.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = pg_temp.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;
-- La regle vaut depuis le 2 du mois de l'essai : les seances du 1er sont d'avant. (Absente avant la migration.)
DO $$ BEGIN
  IF to_regclass('private.paie_cours_entier') IS NOT NULL THEN
    EXECUTE 'UPDATE private.paie_cours_entier SET depuis = pg_temp.mois() + interval ''1 day''';
  END IF;
END $$;

INSERT INTO auth.users(id, email) SELECT pg_temp.u(x), 'plein-' || x || '@test.invalid'
  FROM unnest(ARRAY['1','2','3','11','12','13','14','15','21','22','23']) x;
INSERT INTO public.households(id, timezone) VALUES (pg_temp.u('9'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(x), 'PLEIN-' || x, (CASE WHEN x = '3' THEN 'admin' WHEN length(x) = 1 THEN 'teacher' ELSE 'student' END)::public.app_role,
       CASE WHEN length(x) = 2 THEN pg_temp.u('9') END, 'Essai' || x, 'PLEIN',
       (CASE WHEN x IN ('1','2') THEN 'provisional_active' ELSE 'active' END)::public.account_status, 'female'::public.gender
  FROM unnest(ARRAY['1','2','3','11','12','13','14','15','21','22','23']) x;
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode)
SELECT pg_temp.u(x), (CASE WHEN x LIKE '1%' THEN 'minor' ELSE 'autonomous' END)::public.student_type, 'standard'
  FROM unnest(ARRAY['11','12','13','14','15','21','22','23']) x;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, format) VALUES
 (pg_temp.u('31'), pg_temp.u('1'), 'enfant', 5, 'Enfants plein', 1, 3, 'Europe/Paris', 'groupe'),
 (pg_temp.u('32'), pg_temp.u('1'), 'adulte', 6, 'Adultes plein', 2, 3, 'Europe/Paris', 'groupe'),
 (pg_temp.u('33'), pg_temp.u('1'), 'enfant', 1, 'Individuel plein', 3, 3, 'Europe/Paris', 'individuel');
-- L'eleve 14 a paye son mois ; l'eleve 15 non.
INSERT INTO public.wallets(id, household_id, currency) VALUES (pg_temp.u('8'), pg_temp.u('9'), 'USD');
INSERT INTO public.wallet_entries(wallet_id, amount_minor, currency, reference_type, beneficiaire_id, confirme_par_prestataire_le)
VALUES (pg_temp.u('8'), 5500, 'USD', 'credit', pg_temp.u('14'), now());
INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur, statut)
VALUES (pg_temp.u('14'), pg_temp.u('9'), pg_temp.mois(), 'v2.3.0', 'USD', 1, '[]'::jsonb, 5500, 'a_financer');
SELECT private.fac_financer_profil(pg_temp.u('14'));

CREATE TEMP TABLE cas (n int PRIMARY KEY, dit text, classe text, prevu int, tenu int, remplacante int, presents text[], absents text[], jour int, attendu bigint, phase int NOT NULL DEFAULT 0);
INSERT INTO cas(n, dit, classe, prevu, tenu, remplacante, presents, absents, jour, attendu) VALUES
 (1,  'enfant 30 min, 1 eleve',                         '31', 30, 30, 0, '{11}',       '{}',   3, 190),
 (2,  'enfant 45 min, 1 eleve',                         '31', 45, 45, 0, '{11}',       '{}',   3, 190),
 (3,  'enfant 60 min, 1 eleve',                         '31', 60, 60, 0, '{11}',       '{}',   3, 190),
 (4,  'enfant 30 min, 3 eleves',                        '31', 30, 30, 0, '{11,12,13}', '{}',   3, 570),
 (5,  'enfant 45 min, 3 eleves',                        '31', 45, 45, 0, '{11,12,13}', '{}',   4, 570),
 (6,  'enfant 60 min, 3 eleves',                        '31', 60, 60, 0, '{11,12,13}', '{}',   4, 570),
 (7,  'adulte 30 min, 1 eleve',                         '32', 30, 30, 0, '{21}',       '{}',   4, 190),
 (8,  'adulte 90 min, 1 eleve',                         '32', 90, 90, 0, '{21}',       '{}',   4, 236),
 (9,  'adulte 30 min, 3 eleves',                        '32', 30, 30, 0, '{21,22,23}', '{}',   5, 570),
 (10, 'adulte 90 min, 3 eleves',                        '32', 90, 90, 0, '{21,22,23}', '{}',   5, 707),
 (11, 'enfant 30 min, tenu a moitie (15)',              '31', 30, 15, 0, '{11}',       '{}',   5, 95),
 (12, 'enfant 60 min, tenu a moitie (30)',              '31', 60, 30, 0, '{11}',       '{}',   5, 95),
 (13, 'enfant 30 min, 23 tenues : les trois quarts',    '31', 30, 23, 0, '{11}',       '{}',   6, 190),
 (14, 'enfant 30 min, 22 tenues : 22/30 du cours',      '31', 30, 22, 0, '{11}',       '{}',   6, 139),
 (15, 'adulte 90 min, 69 tenues : sous 70, inchange',   '32', 90, 69, 0, '{21}',       '{}',   6, 181),
 (16, 'enfant 45 min, partage 15 + 30',                 '31', 45, 15, 30, '{11}',      '{}',   6, 190),
 (17, 'enfant 45 min, 1 present, 1 absent mois paye',   '31', 45, 45, 0, '{11}',       '{14}', 7, 285),
 (18, 'enfant 45 min, 1 present, 1 absent non paye',    '31', 45, 45, 0, '{11}',       '{15}', 7, 190),
 (19, 'enfant 45 min, classe vide, mois paye',          '31', 45, 45, 0, '{}',         '{14}', 7, 95),
 (20, 'enfant 90 min : plus long, jamais plus',         '31', 90, 90, 0, '{11}',       '{}',   7, 190),
 (21, 'individuel 45 min (inchange)',                   '33', 45, 45, 0, '{11}',       '{}',   8, NULL),
 (22, 'individuel 45 min, 20 tenues (inchange)',        '33', 45, 20, 0, '{11}',       '{}',   8, NULL),
 (24, 'adulte 45 min, 1 eleve',                         '32', 45, 45, 0, '{21}',       '{}',   8, 190),
 (25, 'adulte 60 min, 1 eleve',                         '32', 60, 60, 0, '{21}',       '{}',   9, 190),
 (26, 'adulte 75 min : son taux depasse l''enfant',       '32', 75, 75, 0, '{21}',       '{}',   9, 196),
 (27, 'adulte 60 min, tenu a moitie (30)',              '32', 60, 30, 0, '{21}',       '{}',   9, 95),
 (28, 'adulte 30 min, commence avant la regle',         '32', 30, 30, 0, '{21}',       '{}',   1, 79),
 (29, 'enfant 15 min : sous 30, la moitie',            '31', 15, 15, 0, '{11}',       '{}',   2, 95),
 (30, 'enfant 20 min : 20/30',                         '31', 20, 20, 0, '{11}',       '{}',   2, 127),
 (31, 'enfant 29 min : 29/30',                         '31', 29, 29, 0, '{11}',       '{}',   2, 184),
 (32, 'adulte 15 min : comme un enfant',               '32', 15, 15, 0, '{21}',       '{}',   2, 95),
 (23, 'enfant 45 min, commence avant la regle',         '31', 45, 45, 0, '{11}',       '{}',   1, 143);
-- Un mois du guide : 13 cours, un enfant a 45 minutes, un adulte a 30 minutes.
INSERT INTO cas(n, dit, classe, prevu, tenu, remplacante, presents, absents, jour, attendu) SELECT 100 + i, 'mois enfant', '31', 45, 45, 0, '{11}', '{}', 9 + i, 190 FROM generate_series(1,13) i;
INSERT INTO cas(n, dit, classe, prevu, tenu, remplacante, presents, absents, jour, attendu) SELECT 200 + i, 'mois adulte', '32', 30, 30, 0, '{21}', '{}', 9 + i, 190 FROM generate_series(1,13) i;
-- Les reglages changent apres l'installation (phases 1 a 3, fermees plus bas).
INSERT INTO cas VALUES
 (41, 'duree baissee a 45 et 60 : enfant 45 min',       '31', 45, 45, 0, '{11}', '{}', 24, 190, 1),
 (42, 'duree baissee : enfant 60 min',                  '31', 60, 60, 0, '{11}', '{}', 24, 190, 1),
 (43, 'duree baissee : adulte 90 min',                  '32', 90, 90, 0, '{21}', '{}', 24, 236, 1),
 (44, 'duree baissee : adulte 45 min',                  '32', 45, 45, 0, '{21}', '{}', 24, 190, 1),
 (45, 'duree montee a 75 et 120 : enfant 45 min',       '31', 45, 45, 0, '{11}', '{}', 25, 238, 2),
 (46, 'duree montee : enfant 60 min',                   '31', 60, 60, 0, '{11}', '{}', 25, 238, 2),
 (47, 'duree montee : adulte 90 min',                   '32', 90, 90, 0, '{21}', '{}', 25, 238, 2),
 (48, 'plus petit cours illisible : enfant 45 min',     '31', 45, 45, 0, '{11}', '{}', 26, NULL, 3),
 (49, 'plus petit cours illisible : enfant 60 min',     '31', 60, 60, 0, '{11}', '{}', 26, 190, 3);

CREATE FUNCTION pg_temp.s(n int) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT pg_temp.u((1000 + n)::text) $$;
-- Chaque cas a son heure : jamais deux seances de l'enseignante en meme temps.
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.s(c.n), pg_temp.u('1'), d.t, d.t + c.prevu * interval '1 minute', 'planned', pg_temp.u(c.classe)
  FROM cas c CROSS JOIN LATERAL (SELECT pg_temp.mois() + (c.jour - 1) * interval '1 day'
         + (8 + 3 * CASE WHEN c.n < 100 THEN c.n % 4 ELSE c.n / 100 END) * interval '1 hour' AS t) d;
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.s(c.n), pg_temp.u(e), 'student' FROM cas c, unnest(c.presents || c.absents) e;
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le)
SELECT s.id, 'remplacement_pris', pg_temp.u('1'), pg_temp.u('2'), pg_temp.u('2'), gen_random_uuid(), s.started_at + interval '15 minutes'
  FROM public.sessions s WHERE s.id = pg_temp.s(16);
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT s.id, x.qui, x.t::public.session_event_type, s.started_at + x.m * interval '1 minute', 'livekit_webhook'
  FROM cas c JOIN public.sessions s ON s.id = pg_temp.s(c.n)
  CROSS JOIN LATERAL (
    SELECT pg_temp.u('1') AS qui, 'joined' AS t, 0 AS m UNION ALL SELECT pg_temp.u('1'), 'left', c.tenu
    UNION ALL SELECT pg_temp.u('2'), 'joined', c.tenu WHERE c.remplacante > 0
    UNION ALL SELECT pg_temp.u('2'), 'left', c.tenu + c.remplacante WHERE c.remplacante > 0
    UNION ALL SELECT pg_temp.u(e), 'joined', 0 FROM unnest(c.presents) e
    UNION ALL SELECT pg_temp.u(e), 'left', c.prevu FROM unnest(c.presents) e) x
 ORDER BY c.n, x.m, x.t;
CREATE FUNCTION pg_temp.fermer(p_phase int) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
  UPDATE public.sessions SET status = 'preflight' WHERE id IN (SELECT pg_temp.s(n) FROM cas WHERE phase = p_phase);
  UPDATE public.sessions SET status = 'in_progress' WHERE id IN (SELECT pg_temp.s(n) FROM cas WHERE phase = p_phase);
  UPDATE public.sessions SET finance_started_at = started_at, finance_ended_at = ended_at, status = 'ended'
   WHERE id IN (SELECT pg_temp.s(n) FROM cas WHERE phase = p_phase);
  ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;
  PERFORM public.remuneration_due_seance(pg_temp.s(n)) FROM cas WHERE phase = p_phase;
END $$;
SELECT pg_temp.fermer(0);

-- L'individuel : son taux vient du prix du mois et de ses creneaux ; le montant est taux x minutes / 60, comme avant.
UPDATE cas c SET attendu = round(private.ind_taux_heure(pg_temp.u('33'), 'v2.3.0', private.ind_prix(pg_temp.u('33'), pg_temp.mois()))
                                 * CASE c.n WHEN 21 THEN 45 ELSE 20 END / 60.0) WHERE c.n IN (21, 22);
CREATE TEMP VIEW vu AS
SELECT c.*, m.montant_minor AS paye, mo.minutes_payees, mo.duree_due_minutes AS suffit,
       (SELECT sum(e.part_mineur) FROM public.paie_seance_eleves e WHERE e.session_id = pg_temp.s(c.n)) AS somme_eleves,
       (SELECT string_agg(e.part_mineur::text, ' + ' ORDER BY e.part_mineur) FROM public.paie_seance_enseignants e WHERE e.session_id = pg_temp.s(c.n)) AS partage
  FROM cas c
  LEFT JOIN public.tresorerie_mouvements m ON m.source_type = 'prestation' AND m.source_id = pg_temp.s(c.n)::text
       AND m.regle = 'remuneration_due' AND m.coffre = 'paie_a_decaisser' AND m.sens = 'entree'
  LEFT JOIN public.paie_seances_motifs mo ON mo.session_id = pg_temp.s(c.n);
\o
SELECT n, dit, prevu, tenu + remplacante AS tenu, suffit, minutes_payees, paye, attendu, partage FROM vu WHERE n < 100 AND phase = 0 ORDER BY n;
SELECT dit, count(*) AS cours, sum(paye) AS total_cents, 'environ 24 $' AS guide_enfant
  FROM vu WHERE n >= 100 GROUP BY dit ORDER BY dit DESC;
\o /dev/null

SELECT pg_temp.vrai(paye IS NOT DISTINCT FROM attendu, format('%s : paye %s, attendu %s', dit, paye, attendu)) FROM vu WHERE phase = 0 ORDER BY n;
SELECT pg_temp.vrai(somme_eleves = paye, format('%s : les parts des eleves font le montant', dit)) FROM vu WHERE phase = 0;
SELECT pg_temp.vrai((SELECT partage FROM vu WHERE n = 16) = '63 + 127', 'partage : 63 et 127, selon les minutes de chacune');
SELECT pg_temp.vrai((SELECT sum(paye) FROM vu WHERE n BETWEEN 101 AND 113) = 2470 AND (SELECT sum(paye) FROM vu WHERE n BETWEEN 201 AND 213) = 2470,
  '13 cours : 24,70 $ par enfant, et autant par adulte a 30 minutes');
-- L'enseignante lit ses vraies minutes, et la duree qui suffisait.
SELECT pg_temp.vrai((SELECT minutes_payees = 45 AND suffit = 34 FROM vu WHERE n = 2) AND (SELECT minutes_payees = 22 AND suffit = 23 FROM vu WHERE n = 14)
  AND (SELECT suffit FROM vu WHERE n = 3) = 45 AND (SELECT suffit FROM vu WHERE n = 8) = 70, 'les minutes montrees restent les vraies');
-- L'estimation de la direction et la relecture de la duree payee suivent le meme calcul.
SELECT pg_temp.vrai(e.montant = v.paye, format('%s : estimation de la direction %s, paye %s', v.dit, e.montant, v.paye))
  FROM vu v CROSS JOIN LATERAL private.h1s_due_estimee(pg_temp.s(v.n), private.pai_politique_au(pg_temp.mois()), (v.tenu + v.remplacante)::numeric) e
 WHERE v.n <> 19 AND v.phase = 0;
CREATE TEMP TABLE empreinte AS SELECT md5(string_agg(v::text, '|' ORDER BY v.n)) AS e FROM vu v WHERE v.phase = 0;
UPDATE public.paie_seances_motifs SET minutes_payees = NULL WHERE session_id IN (pg_temp.s(2), pg_temp.s(7), pg_temp.s(14), pg_temp.s(23));
SELECT pg_temp.vrai(private.pai_minutes_payees(pg_temp.s(x.n), private.pai_politique_au(pg_temp.mois())) = x.m, format('duree payee relue, cas %s', x.n))
  FROM (VALUES (2, 45), (7, 30), (14, 22), (23, 45)) x(n, m);
UPDATE public.paie_seances_motifs mo SET minutes_payees = x.m FROM (VALUES (2, 45), (7, 30), (14, 22), (23, 45)) x(n, m) WHERE mo.session_id = pg_temp.s(x.n);
-- Rejoue : rien d'ecrit ne bouge, meme si la date d'effet ou la regle changeait ensuite.
SELECT public.remuneration_due_seance(pg_temp.s(n)) FROM cas WHERE phase = 0;
SELECT private.h1s_traiter_seance(pg_temp.s(n), NULL, 'essai') FROM cas WHERE phase = 0;
SELECT pg_temp.vrai((SELECT md5(string_agg(v::text, '|' ORDER BY v.n)) FROM vu v WHERE v.phase = 0) = (SELECT e FROM empreinte), 'rejoue : rien d''ecrit ne change');
SELECT pg_temp.vrai((SELECT count(*) FROM public.tresorerie_mouvements m JOIN cas c ON m.source_id = pg_temp.s(c.n)::text
                      WHERE m.source_type = 'prestation' AND m.regle = 'remuneration_due') = (SELECT count(*) FROM cas WHERE phase = 0), 'une seule paie par seance');

-- Le plus petit cours paye plein est un reglage, garde comme les autres.
DO $$ BEGIN
  UPDATE public.app_config SET value = '61' WHERE key = 'paie.cours_entier_minimum_minutes';
  RAISE EXCEPTION 'ROUGE : 61 minutes accepte';
EXCEPTION WHEN invalid_parameter_value THEN NULL; END $$;
-- Les durees baissent : un cours ne perd rien. Elles montent : il gagne (le plus favorable a l'enseignant).
UPDATE public.app_config SET value = CASE key WHEN 'seance.duree_minutes_enfant' THEN '45'::jsonb ELSE '60'::jsonb END
 WHERE key IN ('seance.duree_minutes_enfant', 'seance.duree_minutes_adulte');
SELECT pg_temp.fermer(1);
UPDATE public.app_config SET value = CASE key WHEN 'seance.duree_minutes_enfant' THEN '75'::jsonb ELSE '120'::jsonb END
 WHERE key IN ('seance.duree_minutes_enfant', 'seance.duree_minutes_adulte');
SELECT pg_temp.fermer(2);
UPDATE public.app_config SET value = CASE key WHEN 'seance.duree_minutes_enfant' THEN '60'::jsonb ELSE '90'::jsonb END
 WHERE key IN ('seance.duree_minutes_enfant', 'seance.duree_minutes_adulte');
-- Le reglage manque : le cours court part a la direction, rien n'est ecrit ; le cours de duree normale n'en depend pas.
DELETE FROM public.app_config WHERE key = 'paie.cours_entier_minimum_minutes';
SELECT pg_temp.fermer(3);
\o
SELECT n, dit, paye, attendu FROM vu WHERE phase > 0 ORDER BY n;
\o /dev/null
SELECT pg_temp.vrai(paye IS NOT DISTINCT FROM attendu, format('%s : paye %s, attendu %s', dit, paye, attendu)) FROM vu WHERE phase > 0 ORDER BY n;
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.tresorerie_a_reprendre q WHERE q.source_id = pg_temp.s(48)::text AND q.raison = 'regle_remuneration_absente' AND q.traite_le IS NULL)
  AND NOT EXISTS (SELECT 1 FROM public.paie_seances_motifs mo WHERE mo.session_id = pg_temp.s(48)), 'reglage absent : a la direction, sans motif ecrit');
-- Le reglage revenu, la meme seance se paie.
INSERT INTO public.app_config(key, value) VALUES ('paie.cours_entier_minimum_minutes', '30');
SELECT public.remuneration_due_seance(pg_temp.s(48));
SELECT pg_temp.vrai((SELECT paye = 190 FROM vu WHERE n = 48), 'reglage revenu : 1,90 $');
\o
SELECT 'UN COURS DONNE SE PAIE PLEIN : scenarios verts' AS resultat;
ROLLBACK;
