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
CREATE FUNCTION essai.parcours(p_n int, p_dit text, p_fuseau text, p_fin date, p_accepte timestamptz) RETURNS void LANGUAGE plpgsql AS $$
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
  FOREACH h IN ARRAY ARRAY['08:00', '19:00', '21:00'] LOOP
    INSERT INTO essai.seance SELECT p_n, 'dernier', x.d, essai.cours(p_n, x.d) FROM (SELECT (p_fin + h::time) AT TIME ZONE p_fuseau AS d) x;
  END LOOP;
  INSERT INTO essai.seance SELECT p_n, 'lendemain', x.d, essai.cours(p_n, x.d) FROM (SELECT (p_fin + 1 + time '19:00') AT TIME ZONE p_fuseau AS d) x;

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
      PERFORM essai.vrai(essai.attendu(p_n, s.id), v_dit || 'attendu a son cours de ' || to_char(s.debut AT TIME ZONE p_fuseau, 'HH24:MI le DD/MM'));
    END LOOP;
  END LOOP;
  PERFORM essai.vrai(NOT essai.attendu(p_n, (SELECT id FROM essai.seance WHERE n = p_n AND jour = 'lendemain')), v_dit || 'plus attendu le lendemain soir');
  -- La paie : au cours du dernier jour il compte, et son mois est paye.
  PERFORM essai.vrai((SELECT bool_and(coalesce(q.mois_paye, false)) FROM essai.seance x
      LEFT JOIN LATERAL private.pai_poids_eleves(x.id, (SELECT p FROM public.politique_regles_paie p ORDER BY 1 DESC LIMIT 1)) q ON q.profile_id = essai.eleve(p_n)
     WHERE x.n = p_n AND x.jour = 'dernier' AND x.debut > p_accepte AND (x.debut AT TIME ZONE 'Europe/Paris')::date <= p_fin),
    v_dit || 'l''enseignant : l''eleve compte, mois paye');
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
