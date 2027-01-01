-- PAIEMENT S2f (25/12/2026) : apres un depart enregistre, la page de paiement ne compte ni ne propose un mois qui commence le
-- jour du depart ou apres. Un mois d'avant reste du et payable. Foyers fictifs, transaction annulee.
-- L'essai porte sa propre horloge : now() et clock_timestamp() lisent « essai.horloge » le temps de la transaction. Il ne
-- depend d'aucun jour reel. (Il faut etre superutilisateur, comme sur la base nue du controle.)
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;
CREATE OR REPLACE FUNCTION pg_catalog.now() RETURNS timestamptz LANGUAGE sql STABLE STRICT PARALLEL SAFE AS
  $$ SELECT pg_catalog.current_setting('essai.horloge')::timestamptz $$;
CREATE OR REPLACE FUNCTION pg_catalog.clock_timestamp() RETURNS timestamptz LANGUAGE sql VOLATILE STRICT PARALLEL SAFE AS
  $$ SELECT pg_catalog.current_setting('essai.horloge')::timestamptz $$;
SELECT set_config('essai.horloge', '2026-12-10 10:00+00', true);
\ir _paiement_fixtures.sql
UPDATE public.app_config SET value = '"Asia/Riyadh"' WHERE key = 'fuseau_academie';
UPDATE public.app_config SET value = '"Europe/Paris"' WHERE key = 'fuseau_comptable';

CREATE FUNCTION essai.heure(p timestamptz) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('essai.horloge', p::text, true);
  PERFORM essai.vrai(now() = p AND clock_timestamp() = p AND private.jour_academie() = (p AT TIME ZONE 'Asia/Riyadh')::date
    AND private.fac_aujourdhui() = (p AT TIME ZONE 'Europe/Paris')::date, 'l''horloge de l''essai est lue partout : ' || p);
END $$;
CREATE FUNCTION essai.appel(p_qui uuid, p_role text, p_foyer uuid, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb; v_d text;
BEGIN
  PERFORM essai.qui(p_qui, p_role, p_foyer);
  BEGIN
    EXECUTE 'SET LOCAL ROLE authenticated';
    EXECUTE p_sql INTO v;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_d = PG_EXCEPTION_DETAIL;
    v := jsonb_build_object('refus', SQLSTATE, 'dit', SQLERRM, 'detail', v_d);
  END;
  RETURN v;
END $$;
CREATE FUNCTION essai.a(p_jour date, p_heure text) RETURNS timestamptz LANGUAGE sql AS $$ SELECT (p_jour::text || ' ' || p_heure || '+00')::timestamptz $$;
-- Les taches d'un matin, comme en ligne : la tournee des departs a 02:17 UTC, les factures a 04:45, les relances a 05:15.
CREATE FUNCTION essai.matin(p_jour date) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.heure(essai.a(p_jour, '02:17')); PERFORM private.ge_departs_echus();
  PERFORM essai.heure(essai.a(p_jour, '04:45')); PERFORM private.fac_emission_planifiee(private.fac_aujourdhui());
  PERFORM essai.heure(essai.a(p_jour, '05:15')); PERFORM private.fac_traiter_relances(private.fac_aujourdhui());
END $$;

CREATE FUNCTION essai.dit(p_lu text, p_voulu text, p_quoi text) RETURNS void LANGUAGE sql AS $$ SELECT essai.vrai(p_lu = p_voulu, p_quoi || ' : ' || coalesce(p_lu, 'rien')) $$;
CREATE FUNCTION essai.depart(p_n int, p_jour date, k int DEFAULT 1) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v jsonb := essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.enregistrer_depart(%L,%L,''depart_famille'',''essai'',gen_random_uuid())', essai.eleve(p_n, k), p_jour));
BEGIN PERFORM essai.vrai(v ->> 'ok' = 'true', 'depart ' || p_n || ' : ' || v::text); END $$;
CREATE FUNCTION essai.annuler(p_n int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v jsonb := essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.annuler_depart(%L,''essai'',gen_random_uuid())', essai.eleve(p_n)));
BEGIN PERFORM essai.vrai(v ->> 'ok' = 'true', 'annulation ' || p_n || ' : ' || v::text); END $$;
-- Ce que la page de paiement lit : les offres, ce qui est du, et le meme refus au moment de payer.
CREATE FUNCTION essai.du(n int, k int DEFAULT 1) RETURNS bigint LANGUAGE sql AS $$ SELECT (private.rch_dette(essai.eleve(n, k)) ->> 'totalMineur')::bigint $$;
CREATE FUNCTION essai.page(n int, k int DEFAULT 1) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v jsonb; e jsonb;
BEGIN
  v := essai.appel(essai.titulaire(n), 'guardian', essai.foyer(n), 'SELECT public.recharge_beneficiaires()');
  SELECT x INTO e FROM jsonb_array_elements(v) x WHERE x ->> 'id' = essai.eleve(n, k)::text;
  RETURN jsonb_array_length(e -> 'options') || ' offre(s), suggere ' || coalesce(e #>> '{montantSuggere,mineur}', 'rien');
END $$;

-- 11 : depart au 1er janvier. 12 : au milieu de janvier. 13 : annule ensuite. 14 : reinscrit ensuite. 15 : deux enfants, le
-- second part. 16, 17 : prix special. 18 : decembre pas encore paye. 19 : aucun depart.
SELECT essai.creer_foyer(n) FROM generate_series(11, 23) n;
SELECT essai.creer_eleve(n, 1, CASE WHEN n = 18 THEN 'doit' ELSE 'a_jour' END, CASE n WHEN 16 THEN 'special_980' WHEN 17 THEN 'special_500' ELSE 'ordinaire' END) FROM generate_series(11, 22) n;
SELECT essai.creer_eleve(15, 2, 'a_jour', 'ordinaire');
SELECT essai.heure('2026-12-16 10:00+00');
CREATE TABLE essai.avant AS SELECT n, k, essai.offre(n, k) AS offre, essai.page(n, k) AS page, essai.du(n, k) AS du FROM (SELECT g AS n, 1 AS k FROM generate_series(11, 22) g UNION ALL SELECT 15, 2) x;
SELECT essai.dit((SELECT offre FROM essai.avant WHERE n = 11), '1 mois (2027-01) = 55.00 [avance]', 'avant le depart, janvier est propose');
SELECT essai.depart(n, '2027-01-01') FROM unnest(ARRAY[11, 13, 14, 16, 17, 18]) n;
SELECT essai.depart(12, '2027-01-15');
SELECT essai.depart(15, '2027-01-01', 2);
SELECT essai.dit(essai.offre(n), 'rien a payer', n || ' : depart au 1er janvier') FROM unnest(ARRAY[11, 13, 14, 16, 17]) n;
SELECT essai.dit(essai.page(n), '0 offre(s), suggere rien', n || ' : la page') FROM unnest(ARRAY[11, 13, 14, 16, 17]) n;
SELECT essai.dit(essai.offre(n), (SELECT offre FROM essai.avant a WHERE a.n = x.n AND k = 1), n || ' : inchange') FROM unnest(ARRAY[12, 15, 19]) x(n);
SELECT essai.dit(essai.offre(15, 2), 'rien a payer', '15 : le second enfant part');
SELECT essai.dit(essai.offre(18), 'le du = 55.00 [libre]', '18 : decembre reste du, janvier n''est plus propose');
SELECT essai.vrai(essai.du(18) = 5500, '18 : decembre reste compte');
SELECT essai.regler(18, 'cs_f_18');
SELECT essai.dit(essai.offre(18) || ' ' || essai.solde(18), 'rien a payer 0', '18 : decembre se paie, et rien de plus');
SELECT essai.annuler(13);
UPDATE public.eleve_departs SET reinscrit_le = now() WHERE eleve_id = essai.eleve(14);
SELECT essai.dit(essai.offre(n) || essai.page(n), (SELECT offre || page FROM essai.avant a WHERE a.n = x.n), n || ' : comme avant') FROM unnest(ARRAY[13, 14]) x(n);

-- Plusieurs mois en une fois : seuls ceux qui commencent avant le depart.
UPDATE public.app_config SET value = '3' WHERE key = 'paiement.mois_max';
SELECT essai.vrai((SELECT max(nb_mois) FROM private.rch_options(essai.eleve(19))) = 3, '19 : trois mois sans depart');
SELECT essai.depart(19, '2027-03-01');
SELECT essai.vrai((SELECT array_agg(nb_mois ORDER BY nb_mois) FROM private.rch_options(essai.eleve(19))) = ARRAY[1, 2], '19 : janvier et fevrier, pas mars');
SELECT essai.annuler(19); SELECT essai.depart(19, '2027-02-28');
SELECT essai.vrai((SELECT max(nb_mois) FROM private.rch_options(essai.eleve(19))) = 2, '19 : fevrier commence, il est du en entier');
SELECT essai.annuler(19); SELECT essai.depart(19, '2027-02-01');
SELECT essai.vrai((SELECT max(nb_mois) FROM private.rch_options(essai.eleve(19))) = 1, '19 : janvier seul');
UPDATE public.app_config SET value = '1' WHERE key = 'paiement.mois_max';

-- Un paiement en cours quand le depart s'enregistre. 20 : la page est deja ouverte. 21 : le recapitulatif seul. 22 : l'argent
-- arrive apres la sortie.
CREATE TABLE essai.p AS SELECT n, essai.recap(n, essai.choix(n)) AS recap, NULL::uuid AS c FROM generate_series(20, 22) n;
UPDATE essai.p SET c = (essai.ouvrir(n, recap, 'cs_f_' || n)).c WHERE n <> 21;
SELECT essai.depart(n, '2027-01-01') FROM generate_series(20, 22) n;
SELECT essai.vrai((essai.ouvrir(21, recap, 'cs_f_21')).dit LIKE 'REFUS%', '21 : une page pas encore ouverte ne s''ouvre plus') FROM essai.p WHERE n = 21;
SELECT essai.dit(essai.payer(c, 'cs_f_20'), 'credite', '20 : l''argent recu est inscrit') FROM essai.p WHERE n = 20;
SELECT essai.vrai(essai.solde(20) = 5500, '20 : au compte de l''eleve');

-- La nuit du depart, minute par minute de ce que la famille peut lire.
SELECT essai.heure('2026-12-31 23:30+00');
SELECT essai.dit(essai.offre(n) || ' ' || essai.du(n), 'rien a payer 0', n || ' : 23 h 30 UTC, deja janvier a Paris') FROM unnest(ARRAY[11, 16, 17, 18, 20]) n;
SELECT essai.dit(essai.offre(15, 2) || ' ' || essai.du(15, 2), 'rien a payer 0', '15 : le second enfant');
SELECT essai.vrai(essai.du(n) > 0, n || ' : janvier est du') FROM unnest(ARRAY[12, 13, 14, 15, 19]) n;
SELECT essai.matin('2027-01-01');
SELECT essai.dit(essai.offre(n) || ' ' || essai.du(n), 'rien a payer 0', n || ' : le 1er, sorti') FROM unnest(ARRAY[11, 16, 17, 18, 20]) n;
SELECT essai.vrai(EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(n) AND mois = '2027-01-01' AND statut = 'a_financer'), n || ' : janvier est facture') FROM unnest(ARRAY[12, 13, 14, 15, 19]) n;
SELECT essai.regler(12, 'cs_f_12');
SELECT essai.dit(essai.offre(12), 'rien a payer', '12 : janvier paye, fevrier jamais propose');
-- L'argent d'un mois apres le depart n'est ni perdu ni garde en silence : la direction le trouve a rendre.
SELECT essai.vrai((SELECT count(*) = 1 AND bool_and(conseille_mineur = 5500 AND origine = 'depart' AND etat = 'ouverte') FROM public.demandes_remboursement WHERE profile_id = essai.eleve(20)), '20 : a rendre en entier');
SELECT essai.dit(essai.payer(c, 'cs_f_22'), 'credite', '22 : l''argent arrive apres la sortie') FROM essai.p WHERE n = 22;
SELECT essai.vrai(essai.solde(22) = 5500, '22 : au compte de l''eleve');
SELECT essai.matin('2027-01-02');
SELECT essai.vrai((SELECT count(*) = 1 AND bool_and(conseille_mineur = 5500 AND etat = 'ouverte') FROM public.demandes_remboursement WHERE profile_id = essai.eleve(22)), '22 : a rendre en entier, le lendemain');

-- Un 1er du mois : un depart ferme le mois qui commence ce jour-la ; un compte corrige le laisse a la direction.
INSERT INTO public.eleve_departs(eleve_id, foyer_id, nature, date_effet, motif, enregistre_par)
  SELECT essai.eleve(n), essai.foyer(n), x.nature, '2027-01-01', 'essai', 'a0000000-0000-4000-8000-000000000001'
    FROM (VALUES (13, 'correction_compte'), (15, 'depart_famille')) x(n, nature);
SELECT essai.dit((SELECT string_agg(statut, ',') FROM public.factures_mensuelles WHERE profile_id = essai.eleve(x.n) AND mois = '2027-01-01'), x.statut, x.n || ' : janvier')
  FROM (VALUES (13, 'a_financer'), (15, 'annulee')) x(n, statut);

-- Deux mois payes, puis le compte est corrige et les deux paiements sont rembourses : le mois commence ce 1er redevient du,
-- jamais le suivant, et la page ne demande qu'un mois.
CREATE TABLE essai.corrige AS SELECT essai.regler(14, 'cs_f_14a') AS janvier;
ALTER TABLE essai.corrige ADD fevrier uuid;
UPDATE essai.corrige SET fevrier = essai.regler(14, 'cs_f_14b');
SELECT private.fac_emettre_facture(essai.eleve(14), '2027-02-01', NULL), private.fac_financer_profil(essai.eleve(14));
SELECT essai.dit((SELECT string_agg(to_char(mois, 'MM') || ' ' || statut, ', ' ORDER BY mois) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(14) AND mois >= '2027-01-01'),
  '01 financee, 02 financee', '14 : janvier et fevrier payes');
INSERT INTO public.eleve_departs(eleve_id, foyer_id, nature, date_effet, motif, enregistre_par)
  VALUES (essai.eleve(14), essai.foyer(14), 'correction_compte', '2027-01-01', 'essai', 'a0000000-0000-4000-8000-000000000001');
SELECT essai.rembourser(fevrier, 5500, 'f_14b') FROM essai.corrige;
SELECT essai.dit(essai.du(14)::text, '0', '14 : fevrier rembourse n''est pas redemande');
SELECT essai.rembourser(janvier, 5500, 'f_14a') FROM essai.corrige;
SELECT essai.dit(essai.du(14)::text, '5500', '14 : janvier seul reste du');
SELECT essai.dit((SELECT string_agg(to_char(mois, 'MM') || ' ' || statut, ', ' ORDER BY mois) FROM public.factures_mensuelles WHERE profile_id = essai.eleve(14) AND mois >= '2027-01-01'),
  '01 a_financer, 02 annulee', '14 : ses factures');

-- L'inscription ne change pas : un ancien eleve parti qui redemande un cours se voit proposer son premier mois.
SELECT essai.creer_eleve(23, 1, 'demande', 'ordinaire');
CREATE TABLE essai.inscription AS SELECT essai.offre(23) AS offre;
SET LOCAL session_replication_role = replica;
INSERT INTO public.eleve_departs(eleve_id, foyer_id, nature, date_effet, motif, enregistre_par) VALUES (essai.eleve(23), essai.foyer(23), 'depart_famille', '2026-11-01', 'essai', 'a0000000-0000-4000-8000-000000000001');
SET LOCAL session_replication_role = origin;
SELECT essai.dit(essai.offre(23), offre, '23 : son premier mois') FROM essai.inscription WHERE offre LIKE '1 mois%';
SELECT essai.vrai((SELECT offre LIKE '1 mois%' FROM essai.inscription), '23 : fixture');
\o
SELECT 'S2f : verts' AS resultat;
ROLLBACK;
