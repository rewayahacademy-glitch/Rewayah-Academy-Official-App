-- Montage commun des essais de paie des lots S1a, S1b, S1c (24/12/2026), a inclure apres _paiement_fixtures.sql.
INSERT INTO public.tresorerie_mouvements (coffre, sens, montant_minor, devise, montant_ref_minor, devise_ref,
                                         survenu_le, source_type, regle, source_id)
VALUES ('fonds_clients_engages', 'entree', 100000000, 'USD', 100000000, 'USD', '2026-01-01', 'encaissement', 'fixture_h16', 'fixture-s1');
-- La politique et la paie en vigueur : v2.3.0, 1,90 $ par eleve et par heure (enfant), absent d'un mois paye pour moitie.
ALTER TABLE public.politiques_commerciales DISABLE TRIGGER politiques_commerciales_immuable;
UPDATE public.politiques_commerciales SET date_effet = CASE version
    WHEN 'v1.0.0' THEN DATE '2000-01-01' WHEN 'v2.0.0' THEN DATE '2000-02-01' WHEN 'v2.1.0' THEN DATE '2000-03-01'
    WHEN 'v2.2.0' THEN DATE '2000-04-01' WHEN 'v2.3.0' THEN essai.mois() END
 WHERE version IN ('v1.0.0', 'v2.0.0', 'v2.1.0', 'v2.2.0', 'v2.3.0');
ALTER TABLE public.politiques_commerciales ENABLE TRIGGER politiques_commerciales_immuable;
ALTER TABLE public.politique_paie_effet DISABLE TRIGGER politique_paie_effet_immuable;
UPDATE public.politique_paie_effet SET date_effet_paie = essai.mois() WHERE politique_version = 'v2.3.0';
ALTER TABLE public.politique_paie_effet ENABLE TRIGGER politique_paie_effet_immuable;

CREATE FUNCTION essai.seance_id(n int, i int) RETURNS uuid LANGUAGE sql IMMUTABLE AS
$$ SELECT ('ab00000'||i||'-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid $$;
-- Une seance d'une heure du foyer n, le jour donne : l'enseignante est la, l'eleve ou non ; puis la cloture, qui ecrit la paie.
-- Elle se tient a 18 h (temps universel), apres les heures des classes (8 h a 15 h a Paris) : a 8 h, elle tombait sur la
-- seance que la classe fait naitre elle-meme ce jour-la, des que ce jour etait a moins de quelques semaines.
CREATE FUNCTION essai.tenir(n int, i int, p_jour date, p_present boolean) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_s uuid := essai.seance_id(n,i); v_d timestamptz := p_jour + interval '18 hours';
BEGIN
  INSERT INTO public.sessions(id, teacher_id, started_at, ended_at, status, groupe_id)
  VALUES (v_s, essai.prof(n), v_d, v_d + interval '1 hour', 'planned', essai.classe(n));
  INSERT INTO public.session_participants(session_id, profile_id, role) VALUES (v_s, essai.eleve(n), 'student') ON CONFLICT DO NOTHING;
  INSERT INTO public.session_events(session_id, profile_id, event_type, server_ts, source)
  SELECT v_s, q, t::public.session_event_type, v_d + m * interval '1 minute', 'livekit_webhook'
    FROM (VALUES ('joined',0),('left',60)) x(t,m), unnest(CASE WHEN p_present THEN ARRAY[essai.prof(n),essai.eleve(n)] ELSE ARRAY[essai.prof(n)] END) q
   ORDER BY m;
  ALTER TABLE public.sessions DISABLE TRIGGER sessions_tresorerie_timestamps;
  UPDATE public.sessions SET status = 'preflight' WHERE id = v_s;
  UPDATE public.sessions SET status = 'in_progress' WHERE id = v_s;
  UPDATE public.sessions SET finance_started_at = started_at, finance_ended_at = ended_at, status = 'ended' WHERE id = v_s;
  ALTER TABLE public.sessions ENABLE TRIGGER sessions_tresorerie_timestamps;
END $$;
-- Ce que l'enseignante recoit pour cette seance, en cents.
CREATE FUNCTION essai.paie(n int, i int) RETURNS bigint LANGUAGE sql AS
$$ SELECT coalesce(private.h13_montant_enseignant(essai.seance_id(n,i), essai.prof(n)), 0) $$;
-- Le mois verse : la direction note le versement. Puis tout ce qui est ecrit pour cette enseignante, en une empreinte.
CREATE FUNCTION essai.verser(n int, p_mois date) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE v bigint := (SELECT sum(private.h13_montant_enseignant(s.id, essai.prof(n))) FROM public.sessions s WHERE s.teacher_id = essai.prof(n));
BEGIN
  INSERT INTO public.versements_paie(enseignant_id, montant_minor, devise, verse_le, mois, moyen, cle, saisi_par)
  VALUES (essai.prof(n), v, 'USD', current_date, p_mois, 'autre', gen_random_uuid(), 'a0000000-0000-4000-8000-000000000001');
  RETURN v;
END $$;
CREATE FUNCTION essai.empreinte(n int) RETURNS text LANGUAGE sql AS $$
  WITH s AS (SELECT id FROM public.sessions WHERE teacher_id = essai.prof(n))
  SELECT md5(concat_ws('|',
    (SELECT string_agg(m::text, ';' ORDER BY m.id) FROM public.tresorerie_mouvements m WHERE m.source_id IN (SELECT id::text FROM s)),
    (SELECT string_agg(x::text, ';' ORDER BY x.session_id) FROM public.paie_seances_motifs x WHERE x.session_id IN (SELECT id FROM s)),
    (SELECT string_agg(x::text, ';' ORDER BY x.session_id, x.profile_id) FROM public.paie_seance_eleves x WHERE x.session_id IN (SELECT id FROM s)),
    (SELECT string_agg(x::text, ';' ORDER BY x.id) FROM public.versements_paie x WHERE x.enseignant_id = essai.prof(n)))) $$;
-- Les gestes de la direction qui relancent la paie d'une seance : aucun ne doit changer une paie deja ecrite.
CREATE FUNCTION essai.relancer(n int, i int) RETURNS bigint LANGUAGE plpgsql AS $$
BEGIN
  PERFORM public.remuneration_due_seance(essai.seance_id(n,i));
  PERFORM private.h1s_traiter_seance(essai.seance_id(n,i), NULL, 'essai');
  PERFORM private.pai_corriger_politique_paie(essai.mois());
  RETURN essai.paie(n,i);
END $$;
