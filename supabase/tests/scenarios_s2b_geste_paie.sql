-- PAIEMENT S2b (24/12/2026) : un geste de l'academie (l'eleve reste, son mois reste paye) ne change pas la paie de
-- l'enseignant, que la somme soit rendue en partie ou en entier, avant ou apres les seances.
\set ON_ERROR_STOP 1
\o /dev/null
BEGIN;
SET LOCAL client_min_messages = warning;
SET CONSTRAINTS ALL IMMEDIATE;
\ir _paiement_fixtures.sql
INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                         survenu_le, source_type, regle, source_id)
VALUES ('fonds_clients_engages', 'entree', 100000000, 'USD', 100000000, 'USD', '2026-01-01', 'encaissement', 'fixture_h16', 'fixture-s2b');
-- La politique et la paie en vigueur ce mois-ci : v2.3.0, 1,90 $ par eleve et par heure (enfant).
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01' WHEN 'v2.1.0' THEN DATE '2000-03-01'
    WHEN 'v2.2.0' THEN DATE '2000-04-01' WHEN 'v2.3.0' THEN essai.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = essai.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;

SELECT essai.creer_foyer(n) FROM generate_series(1,6) n;
SELECT essai.creer_eleve(n,1,'doit','ordinaire') FROM generate_series(1,6) n;
CREATE TEMP TABLE q AS SELECT n, essai.regler(n,'cs_gp_'||n) AS c FROM generate_series(1,5) n;
SELECT public.enregistrer_paiement(essai.eleve(6),5500,'USD','essai',gen_random_uuid()) FROM (SELECT essai.qui('a0000000-0000-4000-8000-000000000001','admin',NULL)) x;
UPDATE public.commandes_recharge SET confirme_le = confirme_le - interval '40 days', cree_le = cree_le - interval '40 days' WHERE id IN (SELECT c FROM q);
CREATE FUNCTION pg_temp.geste(p_n int, p_montant bigint, p_raison text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_c uuid := (SELECT c FROM q WHERE n = p_n); v_e bigint; v jsonb;
BEGIN
  v_e := coalesce((SELECT entry_id FROM public.commandes_recharge_allocations WHERE commande_id = v_c),
                  (SELECT entry_id FROM public.paiements_saisis WHERE profile_id = essai.eleve(p_n)));
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001','admin',NULL);
  v := public.remboursement_rendre(v_e, p_montant, p_raison, 'Geste.', true, CASE WHEN v_c IS NULL THEN 'VIR' END, gen_random_uuid());
  IF v_c IS NOT NULL THEN PERFORM essai.rembourser(v_c, p_montant, 'gp' || p_n); END IF;
END $$;
-- 1 : paye, rien rendu. 2 : rendu en partie. 3 : rendu en entier. 4 : l'academie arrete, l'eleve reste. 6 : paiement saisi, rendu en entier.
SELECT pg_temp.geste(2,2000,'autre'), pg_temp.geste(3,5500,'autre'), pg_temp.geste(4,3000,'academie_arrete'), pg_temp.geste(6,5500,'autre');

-- Deux seances d'une heure par eleve : il vient a la premiere, pas a la seconde. L'enseignante est la aux deux.
CREATE FUNCTION pg_temp.s(n int, i int) RETURNS uuid LANGUAGE sql AS
$$ SELECT ('ab00000'||i||'-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid $$;
INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
SELECT pg_temp.s(n,i), essai.prof(n), essai.mois() + i * interval '1 day' + interval '8 hours',
       essai.mois() + i * interval '1 day' + interval '9 hours', 'planned', essai.classe(n)
  FROM generate_series(1,6) n, generate_series(1,2) i;
INSERT INTO public.session_participants(session_id, profile_id, role)
SELECT pg_temp.s(n,i), essai.eleve(n), 'student'::public.participant_role FROM generate_series(1,6) n, generate_series(1,2) i
ON CONFLICT DO NOTHING;
INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
SELECT pg_temp.s(n,i), CASE q WHEN 'prof' THEN essai.prof(n) ELSE essai.eleve(n) END, t::public.session_event_type,
       s.started_at + m * interval '1 minute', 'livekit_webhook'
  FROM generate_series(1,6) n, generate_series(1,2) i, (VALUES ('joined',0),('left',60)) x(t,m), (VALUES ('prof'),('eleve')) y(q),
       public.sessions s
 WHERE s.id = pg_temp.s(n,i) AND (q = 'prof' OR i = 1) ORDER BY m;
ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
UPDATE public.sessions SET status = 'preflight' WHERE id::text LIKE 'ab00000%';
UPDATE public.sessions SET status = 'in_progress' WHERE id::text LIKE 'ab00000%';
UPDATE public.sessions SET finance_started_at = started_at, finance_ended_at = ended_at, status = 'ended' WHERE id::text LIKE 'ab00000%';
ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;

CREATE FUNCTION pg_temp.paie(n int, i int) RETURNS bigint LANGUAGE sql AS
$$ SELECT coalesce((SELECT montant_minor FROM public.tresorerie_mouvements WHERE source_type = 'prestation'
     AND source_id = pg_temp.s(n,i)::text AND regle = 'remuneration_due' AND coffre = 'paie_a_decaisser' AND sens = 'entree'), 0) $$;
\o
SELECT n AS eleve, pg_temp.paie(n,1) AS present, pg_temp.paie(n,2) AS absent FROM generate_series(1,6) n;
\o /dev/null
SELECT essai.vrai(pg_temp.paie(n,1) = 190 AND pg_temp.paie(n,2) = 95, 'eleve ' || n || ' : 1,90 $ present, la moitie absent') FROM generate_series(1,5) n;
SELECT essai.vrai(pg_temp.paie(6,1) = 190 AND pg_temp.paie(6,2) = 95, 'paiement saisi, geste entier : la meme paie');
-- Un geste apres les seances ne touche pas la paie deja ecrite.
SELECT pg_temp.geste(5,5500,'autre');
SELECT essai.vrai(pg_temp.paie(5,1) = 190 AND pg_temp.paie(5,2) = 95, 'un geste apres coup : la meme paie');
SELECT essai.vrai((SELECT count(*) = 6 FROM public.factures_mensuelles f JOIN generate_series(1,6) n ON f.profile_id = essai.eleve(n) AND f.mois = essai.mois() AND f.statut = 'financee' AND f.total_mineur > 0), 'le mois reste paye pour les six');
\o
SELECT 'S2B GESTE ET PAIE : scenarios verts' AS resultat;
ROLLBACK;
