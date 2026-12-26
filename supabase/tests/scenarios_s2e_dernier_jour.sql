-- PAIEMENT S2e (25/12/2026) : un arret accepte garde le dernier jour paye. L'eleve est attendu a son cours du dernier jour,
-- sorti le lendemain, et le mois suivant n'est jamais facture. Foyers fictifs, transaction annulee.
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
-- Un cas : son foyer, son fuseau, son dernier jour paye, l'heure ou la direction accepte.
CREATE TABLE essai.cas(n int PRIMARY KEY, dit text, fuseau text, fin date, accepte timestamptz, demande uuid);
CREATE FUNCTION essai.a(p_jour date, p_heure text) RETURNS timestamptz LANGUAGE sql AS $$ SELECT (p_jour::text || ' ' || p_heure || '+00')::timestamptz $$;
-- Un cours de sa classe, a l'heure de chez lui.
CREATE FUNCTION essai.cours(p_n int, p_debut timestamptz) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  EXECUTE 'SET LOCAL session_replication_role = replica';
  INSERT INTO public.sessions(teacher_id, started_at, ended_at, groupe_id, join_opens_at)
  VALUES (essai.prof(p_n), p_debut, p_debut + interval '1 hour', essai.classe(p_n), p_debut - interval '20 minutes') RETURNING id INTO v;
  INSERT INTO public.session_participants(session_id, profile_id, role) VALUES (v, essai.eleve(p_n), 'student');
  EXECUTE 'SET LOCAL session_replication_role = origin';
  RETURN v;
END $$;
CREATE TABLE essai.seance(n int, jour text, debut timestamptz, id uuid);
CREATE FUNCTION essai.attendu(p_n int, p_seance uuid) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM public.session_participants WHERE session_id = p_seance AND profile_id = essai.eleve(p_n) AND deleted_at IS NULL)
     AND EXISTS (SELECT 1 FROM private.acces_eleves_seance(p_seance) e WHERE e = essai.eleve(p_n)) $$;
-- La famille voit le cours : le titulaire, et l'eleve avec son propre compte.
CREATE FUNCTION essai.vu(p_n int, p_seance uuid) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE a boolean; b boolean;
BEGIN
  PERFORM essai.qui(essai.titulaire(p_n), 'guardian', essai.foyer(p_n));
  EXECUTE 'SET LOCAL ROLE authenticated';
  a := EXISTS (SELECT 1 FROM public.mes_seances_v WHERE session_id = p_seance AND student_id = essai.eleve(p_n));
  PERFORM essai.qui(essai.eleve(p_n), 'student', essai.foyer(p_n));
  b := EXISTS (SELECT 1 FROM public.mes_seances_v WHERE session_id = p_seance AND student_id = essai.eleve(p_n));
  EXECUTE 'RESET ROLE';
  PERFORM essai.vrai(a = b, 'le titulaire et l''eleve lisent la meme chose');
  RETURN a;
END $$;
-- La salle s'ouvre pour lui a cette heure, son enseignant et sa famille le lisent.
CREATE FUNCTION essai.porte(p_n int, p_seance uuid) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  PERFORM public.autoriser_jeton_video_eleve(p_seance, essai.titulaire(p_n), essai.eleve(p_n), 'wss://a.test', 'wss://b.test');
  PERFORM essai.qui(essai.prof(p_n), 'teacher');
  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM 1 FROM public.mes_seances_v WHERE session_id = p_seance AND student_id = essai.eleve(p_n);
  IF NOT FOUND THEN EXECUTE 'RESET ROLE'; RETURN 'absent chez l''enseignant'; END IF;
  EXECUTE 'RESET ROLE'; RETURN CASE WHEN essai.vu(p_n, p_seance) THEN 'ouverte' ELSE 'cours cache a la famille' END;
EXCEPTION WHEN OTHERS THEN RETURN SQLERRM;
END $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA essai TO authenticated, service_role;
CREATE FUNCTION essai.en_classe(p_n int) RETURNS boolean LANGUAGE sql AS $$ SELECT EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id = essai.eleve(p_n) AND left_at IS NULL) $$;
CREATE FUNCTION essai.facture_apres(p_n int, p_fin date) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM public.factures_mensuelles WHERE profile_id = essai.eleve(p_n) AND mois > p_fin AND statut <> 'annulee') $$;
-- Les taches d'un matin, comme en ligne : la tournee des departs a 02:17 UTC, les factures a 04:45, les relances a 05:15.
CREATE FUNCTION essai.matin(p_jour date) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM essai.heure(essai.a(p_jour, '02:17')); PERFORM private.ge_departs_echus();
  PERFORM essai.heure(essai.a(p_jour, '04:45')); PERFORM private.fac_emission_planifiee(private.fac_aujourdhui());
  PERFORM essai.heure(essai.a(p_jour, '05:15')); PERFORM private.fac_traiter_relances(private.fac_aujourdhui());
END $$;

-- Un eleve paie son mois et le suivant, demande l'arret du suivant ; la direction accepte ; puis les jours passent.
CREATE FUNCTION essai.parcours(p_n int, p_dit text, p_fuseau text, p_fin date, p_accepte timestamptz,
  p_heures text[] DEFAULT ARRAY['08:00', '19:00', '21:00'], p_format text DEFAULT 'groupe') RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  v_mois date := date_trunc('month', p_fin)::date;
  v_dit text := p_dit || ' (' || p_n || ') : ';
  v_c uuid; v_e bigint; v jsonb; v_id uuid; s record; h text; v_j date; v_total bigint;
BEGIN
  PERFORM essai.heure(least(essai.a(v_mois + 4, '10:00'), p_accepte - interval '1 hour'));
  PERFORM essai.creer_foyer(p_n);
  UPDATE public.households SET timezone = p_fuseau WHERE id = essai.foyer(p_n);
  PERFORM essai.creer_eleve(p_n, 1, 'doit', 'ordinaire');
  PERFORM essai.regler(p_n, 'cs_e_' || p_n || 'a');
  v_c := essai.regler(p_n, 'cs_e_' || p_n || 'b');
  SELECT entry_id, montant_mineur INTO v_e, v_total FROM (SELECT a.entry_id, e.amount_minor AS montant_mineur FROM public.commandes_recharge_allocations a
    JOIN public.wallet_entries e ON e.id = a.entry_id WHERE a.commande_id = v_c) x;
  IF p_format = 'individuel' THEN
    UPDATE public.groupes SET format = 'individuel', seuil_max = 1 WHERE id = essai.classe(p_n);
  END IF;
  FOREACH h IN ARRAY p_heures LOOP
    INSERT INTO essai.seance SELECT p_n, 'dernier', x.d, essai.cours(p_n, x.d) FROM (SELECT (p_fin + h::time) AT TIME ZONE p_fuseau AS d) x;
  END LOOP;
  FOREACH h IN ARRAY ARRAY['08:00', '19:00'] LOOP
    INSERT INTO essai.seance SELECT p_n, 'lendemain', x.d, essai.cours(p_n, x.d) FROM (SELECT (p_fin + 1 + h::time) AT TIME ZONE p_fuseau AS d) x;
  END LOOP;

  PERFORM essai.heure(p_accepte - interval '10 minutes');
  v := essai.appel(essai.titulaire(p_n), 'guardian', essai.foyer(p_n), format('SELECT public.remboursement_demander(%s,''arret'',NULL,%L)', v_e, gen_random_uuid()));
  PERFORM essai.vrai(NOT v ? 'refus', v_dit || 'la famille demande : ' || v::text);
  SELECT id INTO v_id FROM public.demandes_remboursement WHERE entry_id = v_e;
  PERFORM essai.heure(p_accepte);
  v := essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.remboursement_demande_decider(%L,''accepter'',NULL,NULL,NULL,NULL,%L)', v_id, gen_random_uuid()));
  PERFORM essai.vrai(v ->> 'etat' = 'validee', v_dit || 'la direction accepte : ' || v::text);
  PERFORM essai.vrai(v #>> '{remboursement,finLe}' = p_fin::text, v_dit || 'le dernier jour dit est le dernier jour paye : ' || coalesce(v #>> '{remboursement,finLe}', 'rien'));
  PERFORM essai.vrai((SELECT count(*) = 1 AND bool_and(date_effet = p_fin + 1) FROM public.eleve_departs WHERE eleve_id = essai.eleve(p_n) AND annule_le IS NULL),
    v_dit || 'le premier jour dehors est le lendemain : ' || (SELECT string_agg(date_effet::text, ',') FROM public.eleve_departs WHERE eleve_id = essai.eleve(p_n) AND annule_le IS NULL));
  PERFORM essai.vrai(NOT essai.facture_apres(p_n, p_fin), v_dit || 'le mois rendu n''est plus a payer');
  PERFORM essai.heure(p_accepte + interval '5 minutes');
  EXECUTE 'SET LOCAL ROLE service_role';
  PERFORM public.remboursement_resultat_stripe((SELECT remboursement_id FROM public.demandes_remboursement WHERE id = v_id), 're_e_' || p_n, NULL);
  EXECUTE 'RESET ROLE';
  PERFORM essai.rembourser(v_c, v_total, 'e_' || p_n);
  PERFORM essai.vrai(NOT essai.facture_apres(p_n, p_fin), v_dit || 'l''argent parti, le mois rendu ne revient pas a payer');

  -- Jour par jour, de l'acceptation au surlendemain du dernier jour. Chaque cours du dernier jour l'attend a son heure.
  FOR v_j IN SELECT g::date FROM generate_series(greatest((p_accepte AT TIME ZONE 'UTC')::date, p_fin - 3), p_fin + 3, interval '1 day') g LOOP
    FOR s IN SELECT x.* FROM essai.seance x WHERE x.n = p_n AND x.jour = 'dernier' AND x.debut > p_accepte
                AND x.debut >= essai.a(v_j, '00:00') AND x.debut < essai.a(v_j, '02:17') LOOP
      PERFORM essai.heure(s.debut);
      PERFORM essai.vrai(essai.porte(p_n, s.id) = 'ouverte', v_dit || 'la salle, ' || to_char(s.debut AT TIME ZONE p_fuseau, 'HH24:MI') || ' : ' || essai.porte(p_n, s.id));
      PERFORM essai.vrai(essai.attendu(p_n, s.id), v_dit || 'attendu a son cours de ' || to_char(s.debut AT TIME ZONE p_fuseau, 'HH24:MI le DD/MM'));
    END LOOP;
    IF essai.a(v_j, '02:17') > p_accepte THEN
      PERFORM essai.matin(v_j);
      PERFORM essai.vrai(essai.en_classe(p_n) = (v_j <= p_fin), v_dit || 'le matin du ' || v_j || ' : ' || CASE WHEN v_j <= p_fin THEN 'encore en classe' ELSE 'sorti' END);
      PERFORM essai.vrai(NOT essai.facture_apres(p_n, p_fin), v_dit || 'aucune facture du mois suivant, le ' || v_j);
    END IF;
    FOR s IN SELECT x.* FROM essai.seance x WHERE x.n = p_n AND x.jour = 'dernier' AND x.debut > p_accepte
                AND x.debut >= essai.a(v_j, '02:17') AND x.debut < essai.a(v_j + 1, '00:00') LOOP
      PERFORM essai.heure(s.debut);
      PERFORM essai.vrai(essai.porte(p_n, s.id) = 'ouverte', v_dit || 'la salle, ' || to_char(s.debut AT TIME ZONE p_fuseau, 'HH24:MI') || ' : ' || essai.porte(p_n, s.id));
      PERFORM essai.vrai(essai.attendu(p_n, s.id), v_dit || 'attendu a son cours de ' || to_char(s.debut AT TIME ZONE p_fuseau, 'HH24:MI le DD/MM'));
    END LOOP;
  END LOOP;
  PERFORM essai.vrai((SELECT bool_and(essai.attendu(p_n, x.id) = (x.debut < essai.a(p_fin + 1, '02:17'))) FROM essai.seance x WHERE x.n = p_n AND x.jour = 'lendemain'),
    v_dit || 'le lendemain, attendu a aucun cours apres la tournee');
  -- (Limite connue : a Tokyo, un cours du matin du 1er passe avant la tournee ; l'eleve y est encore attendu, sans rien payer.)
  -- La paie : venu a son cours du dernier jour, il compte entier. Son mois se lit paye tant qu'il est encore ce mois a Paris.
  EXECUTE 'SET LOCAL session_replication_role = replica';
  INSERT INTO public.session_presence_override(session_id, profile_id, etat, motif, decide_par)
  SELECT x.id, essai.eleve(p_n), 'corrigee_manuel', 'essai', 'a0000000-0000-4000-8000-000000000001' FROM essai.seance x WHERE x.n = p_n AND x.jour = 'dernier' AND x.debut > p_accepte;
  EXECUTE 'SET LOCAL session_replication_role = origin';
  PERFORM essai.vrai((SELECT bool_and(coalesce(q.poids_pour_mille, 0) = 1000 AND ((x.debut AT TIME ZONE 'Europe/Paris')::date > p_fin OR q.mois_paye)) FROM essai.seance x
      LEFT JOIN LATERAL private.pai_poids_eleves(x.id, (SELECT p FROM public.politique_regles_paie p ORDER BY 1 DESC LIMIT 1)) q ON q.profile_id = essai.eleve(p_n)
     WHERE x.n = p_n AND x.jour = 'dernier' AND x.debut > p_accepte), v_dit || 'l''enseignant : l''eleve venu compte entier');
  PERFORM essai.vrai(private.remb_parti(essai.eleve(p_n), p_fin + 1) AND NOT private.remb_parti(essai.eleve(p_n), v_mois), v_dit || 'parti pour le mois suivant, pas pour le sien');
END $$;

-- 1. Milieu de mois, dernier jour avant et apres la tournee, premier du mois ; decembre, fevrier, une annee bissextile, mars.
SELECT essai.parcours(1,  'milieu de mois',                  'Europe/Paris', '2026-12-31', '2026-12-15 10:00+00');
SELECT essai.parcours(2,  'dernier jour avant la tournee',   'Europe/Paris', '2026-12-31', '2026-12-31 01:00+00');
SELECT essai.parcours(3,  'dernier jour apres la tournee',   'Europe/Paris', '2026-12-31', '2026-12-31 10:00+00');
SELECT essai.parcours(4,  'premier du mois',                 'Europe/Paris', '2027-01-31', '2027-01-01 12:00+00');
SELECT essai.parcours(5,  'fevrier, milieu',                 'Europe/Paris', '2027-02-28', '2027-02-17 10:00+00');
SELECT essai.parcours(6,  'fevrier, dernier jour',           'Europe/Paris', '2027-02-28', '2027-02-28 03:00+00');
SELECT essai.parcours(7,  'mars, changement d''heure',       'Europe/Paris', '2027-03-31', '2027-03-20 10:00+00');
-- 2. Les fuseaux. (Montreal a 21 h : deja 02:00 UTC le lendemain, juste avant la tournee.)
SELECT essai.parcours(11, 'Montreal, decembre',              'America/Montreal', '2027-12-31', '2027-12-15 10:00+00');
SELECT essai.parcours(12, 'Tokyo, decembre',                 'Asia/Tokyo',       '2027-12-31', '2027-12-15 10:00+00');
SELECT essai.parcours(13, 'Montreal, juin',                  'America/Montreal', '2027-06-30', '2027-06-30 03:00+00');
SELECT essai.parcours(14, 'Tokyo, fevrier bissextile',       'Asia/Tokyo',       '2028-02-29', '2028-02-28 21:00+00');

-- 2 bis. Le dernier soir, quand le premier du mois a deja commence a Riyad ou a Paris.
SELECT essai.parcours(15, 'Montreal, 22 h',                  'America/Montreal',    '2027-12-31', '2027-12-15 10:00+00', ARRAY['22:00']);
SELECT essai.parcours(16, 'Montreal, 23 h, juin',            'America/Montreal',    '2027-06-30', '2027-06-15 10:00+00', ARRAY['23:00']);
SELECT essai.parcours(17, 'Los Angeles, 18 h 30',            'America/Los_Angeles', '2027-12-31', '2027-12-15 10:00+00', ARRAY['18:30', '23:30']);
SELECT essai.parcours(18, 'Paris, accepte a 22 h 15',        'Europe/Paris',        '2027-12-31', '2027-12-31 21:15+00', ARRAY['22:30']);
SELECT essai.parcours(19, 'Montreal, accepte a 16 h 30',     'America/Montreal',    '2027-12-31', '2027-12-31 21:30+00', ARRAY['19:00', '22:00']);
SELECT essai.parcours(20, 'cours individuel, Montreal',      'America/Montreal',    '2027-12-31', '2027-12-15 10:00+00', ARRAY['22:00'], 'individuel');
SELECT essai.parcours(25, 'Tokyo, 22 h et 23 h',             'Asia/Tokyo',          '2027-12-31', '2027-12-15 10:00+00', ARRAY['22:00', '23:00']);

-- 2 ter. La meme regle pour un depart ordinaire ; rien n'est rendu quand l'eleve sort pour une autre raison.
CREATE FUNCTION essai.montreal(p_n int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE d timestamptz;
BEGIN
  PERFORM essai.heure('2027-12-10 10:00+00');
  PERFORM essai.creer_foyer(p_n), essai.creer_eleve(p_n, 1, 'doit', 'ordinaire');
  UPDATE public.households SET timezone = 'America/Montreal' WHERE id = essai.foyer(p_n);
  PERFORM essai.regler(p_n, 'cs_e_' || p_n);
  FOREACH d IN ARRAY ARRAY['2028-01-01 03:00+00', '2028-01-01 13:00+00', '2028-01-02 03:00+00']::timestamptz[] LOOP
    INSERT INTO essai.seance SELECT p_n, 'm', d, essai.cours(p_n, d);
  END LOOP;
END $$;
CREATE FUNCTION essai.places(p_n int) RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(CASE WHEN essai.attendu(p_n, id) THEN 'oui' ELSE 'non' END, ' ' ORDER BY debut) FROM essai.seance WHERE n = p_n $$;
CREATE FUNCTION essai.dit(p_lu text, p_voulu text, p_quoi text) RETURNS void LANGUAGE sql AS $$ SELECT essai.vrai(p_lu = p_voulu, p_quoi || ' : ' || coalesce(p_lu, 'rien')) $$;
CREATE FUNCTION essai.depart(p_n int, p_jour date) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v jsonb := essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.enregistrer_depart(%L,%L,''depart_famille'',''essai'',gen_random_uuid())', essai.eleve(p_n), p_jour));
BEGIN PERFORM essai.vrai(v ->> 'ok' = 'true', 'depart ' || p_n || ' : ' || v::text); END $$;
SELECT essai.montreal(n) FROM generate_series(41, 55) n;
SELECT essai.depart(47, '2028-01-20');
SELECT essai.vrai(essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.annuler_depart(%L,''essai'',gen_random_uuid())', essai.eleve(47))) ->> 'ok' = 'true', '47 : un premier depart, annule');
SELECT essai.depart(n, '2028-01-01') FROM unnest(ARRAY[41, 42, 43, 45, 47, 48, 50, 54]) n;
-- 55 : sorti par la direction le 10 decembre, une place restee dans la seance ; son depart est enregistre ensuite.
SET LOCAL session_replication_role = replica;
UPDATE public.groupe_membres SET left_at = now(), left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id = essai.eleve(55);
INSERT INTO public.eleve_departs(eleve_id, foyer_id, nature, date_effet, motif, enregistre_par) VALUES (essai.eleve(55), essai.foyer(55), 'depart_famille', '2028-01-01', 'essai', 'a0000000-0000-4000-8000-000000000001');
SET LOCAL session_replication_role = origin;
-- 51 : la direction enregistre un depart pour le jour meme, avant minuit a Riyad. 52 : apres minuit, encore le 31 chez lui.
SELECT essai.heure('2027-12-31 20:00+00'); SELECT essai.depart(51, '2027-12-31');
SELECT essai.heure('2027-12-31 21:30+00'); SELECT essai.depart(52, '2028-01-01');
SELECT essai.dit(essai.places(51) || ', ' || essai.places(52), 'non non non, oui non non', 'depart enregistre le jour meme');
SELECT essai.vrai(NOT essai.en_classe(51) AND NOT essai.en_classe(52), '51, 52 : sortis de leur classe tout de suite');
-- 49 : sorti par la direction, sans depart ; 53 : ancien depart. Leur place est restee dans la seance.
SET LOCAL session_replication_role = replica;
UPDATE public.groupe_membres SET left_at = now(), left_by = 'a0000000-0000-4000-8000-000000000001', left_reason = 'essai' WHERE student_id IN (essai.eleve(49), essai.eleve(53));
INSERT INTO public.eleve_departs(eleve_id, foyer_id, nature, date_effet, motif, enregistre_par) VALUES (essai.eleve(53), essai.foyer(53), 'depart_famille', '2027-12-20', 'essai', 'a0000000-0000-4000-8000-000000000001');
SET LOCAL session_replication_role = origin;
-- 43 : depart annule avant la tournee. 44 : sorti par la direction, sans depart. 45 : sorti par la direction avant son depart.
SELECT essai.heure('2028-01-01 01:00+00');
SELECT essai.vrai(essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.annuler_depart(%L,''essai'',gen_random_uuid())', essai.eleve(43))) ->> 'ok' = 'true', '43 : annule');
SELECT essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT to_jsonb(public.retirer_eleve_groupe(%L,%L,''essai'')::text)', essai.classe(n), essai.eleve(n))) FROM unnest(ARRAY[44, 45]) n;
-- 48 : sorti par un geste sur son compte (retrait, exclusion, profil en double), un depart enregistre.
SELECT private.ge_sortir_de_classe(essai.eleve(48), 'essai', 'a0000000-0000-4000-8000-000000000001');
-- 46 : un remboursement avec sortie de la classe tout de suite.
SELECT essai.vrai(NOT v ? 'refus', '46 : ' || v::text) FROM (SELECT essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL,
  format('SELECT public.remboursement_rendre(%s,100,''autre'',''essai'',false,NULL,%L)', (SELECT max(id) FROM public.wallet_entries WHERE beneficiaire_id = essai.eleve(46) AND reference_type = 'credit'), gen_random_uuid())) AS v) x;
SELECT essai.matin('2028-01-01');
SELECT essai.dit(essai.places(41), 'oui non non', 'depart ordinaire : le dernier soir seulement');
SELECT essai.dit(essai.places(47), 'oui non non', 'un ancien depart annule ne compte pas');
SELECT essai.dit(essai.places(48), 'non non non', 'sorti par un geste sur son compte');
SELECT essai.dit(essai.places(43), 'oui oui oui', 'depart annule : rien ne change');
SELECT essai.dit(essai.places(44), 'non non non', 'sorti par la direction');
SELECT essai.dit(essai.places(45), 'non non non', 'sorti par la direction, un depart enregistre');
SELECT essai.dit(essai.places(46), 'non non non', 'rembourse et sorti tout de suite');
-- Qui voit quoi ce soir-la. La vue d'avant, refaite ici, sert de mesure : pour chaque personne, la nouvelle n'ajoute que le
-- cours du dernier soir d'un eleve parti, et ne retire rien.
DO $v$
DECLARE v text := pg_get_viewdef('public.mes_seances_v'::regclass); c constant text := ' AND (NOT ((s.started_at < (gm.left_at + ''2 days''::interval)) AND private.cours_encore_a_lui(eleve.id, s.started_at, gm.left_at)))';
BEGIN
  PERFORM essai.vrai(array_length(string_to_array(v, c), 1) = 2, 'la condition est dans la vue, une fois');
  EXECUTE 'CREATE VIEW essai.vue_avant WITH (security_barrier = true) AS ' || replace(v, c, '');
END $v$;
GRANT SELECT ON essai.vue_avant TO authenticated;
CREATE TABLE essai.ecart(qui text, sens text, ligne text);
GRANT INSERT ON essai.ecart TO authenticated;
-- Une lecture de chaque vue par compte. Les statistiques d'abord : sans elles, la vue peut prendre des minutes.
ANALYZE public.sessions; ANALYZE public.session_participants; ANALYZE public.groupe_membres; ANALYZE public.profiles; ANALYZE public.groupes;
CREATE TABLE essai.lu(vue text, eleve text, debut timestamptz, ligne jsonb);
GRANT INSERT ON essai.lu TO authenticated;
CREATE FUNCTION essai.comparer(p_quand timestamptz) RETURNS text LANGUAGE plpgsql AS $$
DECLARE p record;
BEGIN
  PERFORM essai.heure(p_quand);
  DELETE FROM essai.ecart;
  FOR p IN SELECT id, role::text AS role, household_id, immutable_id FROM public.profiles ORDER BY id LOOP
    PERFORM essai.qui(p.id, p.role, p.household_id);
    DELETE FROM essai.lu;
    EXECUTE 'SET LOCAL ROLE authenticated';
    INSERT INTO essai.lu SELECT 'neuve', x.student_immutable_id, x.started_at, to_jsonb(x) FROM public.mes_seances_v x;
    INSERT INTO essai.lu SELECT 'avant', x.student_immutable_id, x.started_at, to_jsonb(x) FROM essai.vue_avant x;
    EXECUTE 'RESET ROLE';
    INSERT INTO essai.ecart SELECT p.immutable_id, 'plus', e.eleve || ' ' || (e.debut AT TIME ZONE 'UTC')::text
      FROM (SELECT eleve, debut, ligne FROM essai.lu WHERE vue = 'neuve' EXCEPT SELECT eleve, debut, ligne FROM essai.lu WHERE vue = 'avant') e;
    INSERT INTO essai.ecart SELECT p.immutable_id, 'moins', e.eleve
      FROM (SELECT eleve, debut, ligne FROM essai.lu WHERE vue = 'avant' EXCEPT SELECT eleve, debut, ligne FROM essai.lu WHERE vue = 'neuve') e;
  END LOOP;
  RETURN (SELECT string_agg(sens || ' ' || qui || ' : ' || ligne, chr(10) ORDER BY qui, ligne, sens) FROM essai.ecart);
END $$;
CREATE TABLE essai.releve AS SELECT essai.comparer('2028-01-01 02:20+00') AS dit;
SELECT essai.vrai((SELECT count(*) FROM essai.ecart WHERE sens = 'moins') = 0, 'personne ne perd un cours : ' || coalesce(dit, '')) FROM essai.releve;
SELECT essai.vrai((SELECT bool_and(e.qui IN ('ES-TUT-' || right('000' || q.n, 4), 'ES-TU2-' || right('000' || q.n, 4), 'ES-ELV-' || right('00' || q.n, 3) || '1')) FROM essai.ecart e
  CROSS JOIN LATERAL (SELECT substr(e.ligne, 8, 3)::int AS n) q), 'chacun ne lit que son foyer : ' || dit) FROM essai.releve;
SELECT essai.vrai((SELECT bool_and((debut AT TIME ZONE h.timezone)::date < d.date_effet AND essai.attendu(x.n, x.id))
  FROM (SELECT DISTINCT substr(ligne, 8, 3)::int AS n, (substr(ligne, 13) || '+00')::timestamptz AS quand FROM essai.ecart) e
  JOIN essai.seance x ON x.n = e.n AND x.debut = e.quand JOIN public.households h ON h.id = essai.foyer(x.n)
  JOIN public.eleve_departs d ON d.eleve_id = essai.eleve(x.n) AND d.annule_le IS NULL AND d.reinscrit_le IS NULL), 'seulement un dernier soir, avec une place : ' || dit) FROM essai.releve;
SELECT essai.vrai((SELECT array_agg(DISTINCT substr(ligne, 8, 3)::int ORDER BY substr(ligne, 8, 3)::int) FROM essai.ecart WHERE substr(ligne, 8, 3)::int > 40) = ARRAY[41, 42, 47, 50, 52, 54],
  'ni 43 a 46, ni 48, 49, 51, 53, 55 : ' || dit) FROM essai.releve;
-- La borne de la vue (deux jours apres la sortie) n'ecarte jamais un cours que la regle garde : chaque demi-heure, cinq fuseaux
-- pour la famille et cinq pour l'academie, UTC-12 et UTC+14 compris, tournee a l'heure ou en retard jusqu'a un jour.
SAVEPOINT borne;
SET LOCAL session_replication_role = replica;
DO $b$
DECLARE
  v_borne interval := substring(pg_get_viewdef('public.mes_seances_v'::regclass) FROM 'gm\.left_at \+ ''([^'']+)''::interval')::interval;
  v_jour date := (SELECT date_effet FROM public.eleve_departs WHERE eleve_id = essai.eleve(47) AND annule_le IS NULL AND reinscrit_le IS NULL);
  f text; a text; v_n int; v_hors int; v_ecart interval; v_max interval := '0'; v_vus int := 0;
BEGIN
  FOREACH a IN ARRAY ARRAY['Etc/GMT+12', 'America/Los_Angeles', 'UTC', 'Asia/Riyadh', 'Etc/GMT-14'] LOOP
    UPDATE public.app_config SET value = to_jsonb(a) WHERE key = 'fuseau_academie';
    FOREACH f IN ARRAY ARRAY['Etc/GMT+12', 'America/Los_Angeles', 'Europe/Paris', 'Asia/Riyadh', 'Etc/GMT-14'] LOOP
      UPDATE public.households SET timezone = f WHERE id = essai.foyer(47);
      SELECT count(*), count(*) FILTER (WHERE NOT x.debut < x.sorti + v_borne), max(x.debut - x.sorti) INTO v_n, v_hors, v_ecart
        FROM (SELECT z.sorti, z.sorti + h * interval '30 minutes' AS debut
                FROM (SELECT (v_jour::timestamp AT TIME ZONE a) + t AS sorti FROM unnest(ARRAY[interval '0', '15 minutes', '5 hours', '24 hours']) t) z,
                     generate_series(0, 144) h) x
       WHERE private.cours_encore_a_lui(essai.eleve(47), x.debut, x.sorti);
      PERFORM essai.vrai(v_hors = 0, format('la borne ecarte %s cours a garder : famille %s, academie %s', v_hors, f, a));
      v_max := greatest(v_max, v_ecart); v_vus := v_vus + v_n;
    END LOOP;
  END LOOP;
  PERFORM essai.vrai(v_vus > 0 AND v_max = interval '25 hours 30 minutes', format('le pire ecart, a la demi-heure : %s, %s cours', v_max, v_vus));
END $b$;
ROLLBACK TO SAVEPOINT borne;
-- 47, si sa sortie datait de la veille du depart, une heure avant minuit a l'academie : dans la borne, mais pas due au depart.
SELECT essai.vrai(essai.vu(47, id), '47 : sorti le jour du depart, il voit son dernier soir') FROM essai.seance WHERE n = 47 AND debut = '2028-01-01 03:00+00';
SET LOCAL session_replication_role = replica;
UPDATE public.groupe_membres SET left_at = '2027-12-31 20:00+00' WHERE student_id = essai.eleve(47) AND left_at IS NOT NULL;
SET LOCAL session_replication_role = origin;
SELECT essai.vrai(NOT essai.vu(47, id), '47 : retire la veille de son depart, il ne revoit rien') FROM essai.seance WHERE n = 47 AND debut = '2028-01-01 03:00+00';
ROLLBACK TO SAVEPOINT borne;
-- 50 : suspendu pour impaye. 54 : sorti de la seance par l'enseignant. Voir le cours n'ouvre pas la salle.
SAVEPOINT porte;
SET LOCAL session_replication_role = replica;
INSERT INTO public.acces_suspensions_paiement(profile_id, facture_id, jour) VALUES (essai.eleve(50), gen_random_uuid(), '2027-12-31');
INSERT INTO public.salle_exclusions(session_id, profile_id, exclu_par) SELECT id, essai.eleve(54), 'a0000000-0000-4000-8000-000000000001' FROM essai.seance WHERE n = 54;
SET LOCAL session_replication_role = origin;
SELECT essai.heure('2028-01-01 03:00+00');
SELECT essai.dit(essai.porte(n, id), CASE n WHEN 50 THEN 'acces suspendu pour paiement' WHEN 54 THEN 'sorti de la seance par l''enseignant' ELSE 'ouverte' END, n || ' : la porte')
  FROM essai.seance WHERE n IN (41, 47, 50, 52, 54) AND debut = '2028-01-01 03:00+00';
SELECT essai.vrai(essai.comparer('2028-01-01 03:00+00') = (SELECT dit FROM essai.releve), 'suspendu ou sorti de la seance : la vue ne montre rien de plus');
ROLLBACK TO SAVEPOINT porte;
-- Rejouee, la tournee ne rend ni ne retire rien ; la remise appelee seule, plus tard, non plus.
SELECT essai.heure('2028-01-01 02:17+00'); SELECT private.ge_departs_echus(), private.remb_dernier_soir(essai.eleve(n)) FROM generate_series(41, 55) n;
SELECT essai.heure('2028-01-01 02:30+00'); SELECT private.ge_departs_echus(), private.remb_dernier_soir(essai.eleve(n)) FROM generate_series(41, 55) n;
SELECT essai.dit(essai.places(41) || ', ' || essai.places(42) || ', ' || essai.places(43) || ', ' || essai.places(44) || ', ' || essai.places(45) || ', ' || essai.places(46),
  'oui non non, oui non non, oui oui oui, non non non, non non non, non non non', 'deux fois de suite');
-- 41 : depart annule apres la sortie, rien ne revient seul. 42 : replace dans sa classe le soir meme, une seule place par cours.
SELECT essai.vrai(essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.annuler_depart(%L,''essai'',gen_random_uuid())', essai.eleve(41))) ->> 'ok' = 'true', '41 : annule');
SELECT private.ge_departs_echus(), private.remb_dernier_soir(essai.eleve(41));
SELECT essai.dit(essai.places(41), 'oui non non', 'depart annule apres la sortie');
SELECT essai.vrai(NOT essai.vu(41, (SELECT id FROM essai.seance WHERE n = 41 ORDER BY debut LIMIT 1)), '41 : un depart annule ne montre plus rien');
UPDATE public.eleve_departs SET reinscrit_le = now() WHERE eleve_id = essai.eleve(42);
INSERT INTO public.groupe_membres(groupe_id, student_id, joined_at) VALUES (essai.classe(42), essai.eleve(42), now());
SELECT private.ge_departs_echus(), private.remb_dernier_soir(essai.eleve(42));
SELECT essai.dit(essai.places(42), 'oui oui oui', 'reinscrit le soir meme');
SELECT essai.vrai(bool_and(essai.vu(42, id)), '42 : reinscrit, il voit tous ses cours') FROM essai.seance WHERE n = 42;
SELECT essai.vrai(NOT private.cours_encore_a_lui(essai.eleve(42), '2028-01-01 03:00+00', now()), '42 : reinscrit, son ancien depart ne compte plus');
SELECT essai.vrai((SELECT count(*) = count(DISTINCT session_id) FROM public.session_participants WHERE profile_id = essai.eleve(42)), 'reinscrit : une seule place par cours');

-- 3. Un depart deja prevu : la veille, le jour meme et le lendemain du dernier jour paye se gardent ; plus tard, il est avance.
CREATE FUNCTION essai.prevu(p_n int, p_depart date, p_fin date, p_garde boolean) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_c uuid; v_e bigint; v jsonb; v_id uuid; v_d uuid; v_dit text := 'depart deja prevu le ' || p_depart || ' : ';
BEGIN
  PERFORM essai.heure('2028-04-10 10:00+00');
  PERFORM essai.creer_foyer(p_n), essai.creer_eleve(p_n, 1, 'doit', 'ordinaire');
  PERFORM essai.regler(p_n, 'cs_e_' || p_n || 'a');
  v_c := essai.regler(p_n, 'cs_e_' || p_n || 'b');
  SELECT entry_id INTO v_e FROM public.commandes_recharge_allocations WHERE commande_id = v_c;
  v := essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.enregistrer_depart(%L,%L,''depart_famille'',''essai'',gen_random_uuid())', essai.eleve(p_n), p_depart));
  PERFORM essai.vrai(v ->> 'ok' = 'true', v_dit || v::text);
  SELECT id INTO v_d FROM public.eleve_departs WHERE eleve_id = essai.eleve(p_n);
  PERFORM essai.appel(essai.titulaire(p_n), 'guardian', essai.foyer(p_n), format('SELECT public.remboursement_demander(%s,''arret'',NULL,%L)', v_e, gen_random_uuid()));
  SELECT id INTO v_id FROM public.demandes_remboursement WHERE entry_id = v_e;
  v := essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.remboursement_demande_decider(%L,''accepter'',NULL,NULL,NULL,NULL,%L)', v_id, gen_random_uuid()));
  PERFORM essai.vrai(v #>> '{remboursement,finLe}' = p_fin::text, v_dit || 'dernier jour dit : ' || v::text);
  PERFORM essai.vrai((SELECT count(*) = 1 AND bool_and(date_effet = p_fin + 1 AND (id = v_d) = p_garde) FROM public.eleve_departs WHERE eleve_id = essai.eleve(p_n) AND annule_le IS NULL), v_dit || 'un seul depart, au lendemain du dernier jour');
END $$;
SELECT essai.prevu(21, '2028-04-20', '2028-04-19', true);
SELECT essai.prevu(22, '2028-04-30', '2028-04-29', true);
SELECT essai.prevu(23, '2028-05-01', '2028-04-30', true);
SELECT essai.prevu(24, '2028-05-02', '2028-04-30', false);

-- 4. La limite des 92 jours se compte sur la date transmise. Au-dela, rien n'est enregistre et la direction le lit.
CREATE FUNCTION essai.loin(p_n int, p_jours int) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_id uuid;
BEGIN
  SELECT id INTO v_id FROM public.demandes_remboursement WHERE profile_id = essai.eleve(p_n);
  SET LOCAL session_replication_role = replica;
  UPDATE public.eleve_departs SET annule_le = now(), enregistre_le = now() - interval '1 day' WHERE eleve_id = essai.eleve(p_n);
  UPDATE public.demandes_remboursement SET fin_le = private.jour_academie() + p_jours WHERE id = v_id;
  SET LOCAL session_replication_role = origin;
  PERFORM essai.qui('a0000000-0000-4000-8000-000000000001', 'admin');
  PERFORM private.remb_arreter(v_id);
  RETURN coalesce((SELECT (date_effet - private.jour_academie())::text FROM public.eleve_departs WHERE eleve_id = essai.eleve(p_n) AND annule_le IS NULL), 'aucun')
    || ' ' || (private.remb_json(v_id) #>> '{remboursement,departAEnregistrer}');
END $$;
SELECT essai.vrai(essai.loin(21, 91) = '92 false', 'dernier jour dans 91 jours : depart au 92e');
SELECT essai.vrai(essai.loin(22, 92) = 'aucun true', 'dernier jour dans 92 jours : a enregistrer plus tard');

-- 5. Un depart ordinaire, enregistre par la direction au premier du mois : ce mois-la n'est pas facture non plus.
SELECT essai.heure('2028-06-10 10:00+00');
SELECT essai.creer_foyer(31), essai.creer_eleve(31, 1, 'doit', 'ordinaire');
SELECT essai.regler(31, 'cs_e_31');
SELECT essai.vrai(private.fac_emettre_facture(essai.eleve(31), '2028-07-01', NULL), 'fixture : juillet est deja emis');
SELECT essai.vrai(essai.appel('a0000000-0000-4000-8000-000000000001', 'admin', NULL, format('SELECT public.enregistrer_depart(%L,''2028-07-01'',''depart_famille'',''essai'',gen_random_uuid())', essai.eleve(31))) ->> 'ok' = 'true', '5 : depart au 1er juillet');
SELECT essai.vrai(NOT essai.facture_apres(31, '2028-06-30'), '5 : la facture de juillet, deja emise, est annulee');
SELECT essai.matin('2028-07-01');
SELECT essai.vrai(NOT essai.facture_apres(31, '2028-06-30') AND NOT essai.en_classe(31), '5 : le 1er juillet, sorti et rien a payer');
\o
SELECT 'S2e : verts' AS resultat;
ROLLBACK;
