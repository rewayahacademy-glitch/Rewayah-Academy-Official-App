-- CORRECTION D'UNE SEANCE (directeur, 02/01/2027 : « Pour l'absence […] hier à toi de le marquer, moi j'avais demandé la
-- correction depuis hier »). Le cours du 1er janvier a 17 h UTC est note « enseignant absent » : c'est faux, l'eleve
-- etait absent et avait prevenu. Sans correction avant le 3 janvier 17 h 30 UTC, un cours de remplacement s'ajoute seul.
--
-- Memes verifications, memes ecritures et memes avis que public.corriger_seance_eleve_absent (20261226402200 et 402500),
-- qui exige la session d'un compte de la direction. Ici, aucune session empruntee : le journal dit « par un agent ».
-- Une seule seance, un seul eleve. Rejouable : rien si la seance n'existe pas (base neuve) ou si elle est deja corrigee.
-- Aucun effacement.
DO $correction$
DECLARE
  k_seance constant uuid := 'b1d015a0-8bbe-4f1d-bdd7-0e2ac49f08a3';
  v_s public.sessions;
  v_r public.seances_reportees;
  v_eleves uuid[];
  v_e uuid;
  v_f text;
  v_jour date;
  v_direction uuid[];
BEGIN
  SELECT s.* INTO v_s FROM public.sessions s WHERE s.id = k_seance AND s.deleted_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN
    RAISE NOTICE 'correction de seance : seance inconnue ici, rien a faire';
    RETURN;
  END IF;
  IF EXISTS (SELECT 1 FROM public.seances_sans_eleve x WHERE x.session_id = k_seance AND x.motif = 'absence_annoncee') THEN
    RAISE NOTICE 'correction de seance : deja corrigee, rien a faire';
    RETURN;
  END IF;
  SELECT r.* INTO v_r FROM public.seances_reportees r WHERE r.session_id = k_seance FOR UPDATE;
  v_eleves := private.absence_eleves_de_la_seance(k_seance);
  SELECT pg_catalog.array_agg(p.id) INTO v_direction
    FROM public.profiles p WHERE p.role = 'admin' AND p.deleted_at IS NULL AND p.account_status = 'active';
  IF v_s.status <> 'teacher_absent' OR v_s.started_at <> timestamptz '2027-01-01 17:00:00+00' THEN
    RAISE EXCEPTION 'correction de seance : etat inattendu (%), rien n''est change', v_s.status;
  END IF;
  IF pg_catalog.cardinality(v_eleves) <> 1 THEN
    RAISE EXCEPTION 'correction de seance : % eleves, un seul attendu, rien n''est change', pg_catalog.cardinality(v_eleves);
  END IF;
  IF v_r.seance_nouvelle_id IS NOT NULL THEN
    RAISE EXCEPTION 'correction de seance : la nouvelle date est deja fixee, rien n''est change';
  END IF;
  IF pg_catalog.cardinality(v_direction) IS DISTINCT FROM 1 THEN
    RAISE EXCEPTION 'correction de seance : un seul compte de direction attendu, rien n''est change';
  END IF;
  v_e := v_eleves[1];
  IF EXISTS (SELECT 1 FROM public.session_events ev
              WHERE ev.session_id = k_seance AND ev.event_type = 'joined' AND ev.profile_id = v_e) THEN
    RAISE EXCEPTION 'correction de seance : l''eleve est entre en salle, rien n''est change';
  END IF;

  IF NOT private.absence_eleve_couvre(v_e, v_s.started_at) THEN
    v_f := private.absence_eleve_fuseau(v_e);
    v_jour := (v_s.started_at AT TIME ZONE v_f)::date;
    INSERT INTO public.absences_eleve (eleve_id, du, au, fuseau, debut_le, fin_le, origine, notee_par)
    VALUES (v_e, v_jour, v_jour, v_f, v_jour::timestamp AT TIME ZONE v_f, (v_jour + 1)::timestamp AT TIME ZONE v_f,
            'correction', v_direction[1]);
  END IF;
  INSERT INTO public.seances_sans_eleve (session_id, motif, eleves) VALUES (k_seance, 'absence_annoncee', 1);
  UPDATE public.seances_reportees SET annule_le = pg_catalog.clock_timestamp(), annule_par = v_direction[1]
   WHERE session_id = k_seance;
  UPDATE public.sessions
     SET status = 'canceled', motif_annulation = U&'Pas de cours : \00E9l\00E8ve absent, pr\00E9venu.'
   WHERE id = k_seance;
  PERFORM private.absence_eleve_corriger_avis(k_seance, v_eleves);
  PERFORM private.absence_eleve_avis(k_seance, v_e, 'corrigee');
  INSERT INTO private.ge_journal (geste, acteur_id, par_agent, cible_type, cible_id, issue, code, motif, details)
  VALUES ('corriger_seance_eleve_absent', v_direction[1], true, 'classe', v_s.groupe_id, 'fait', 'fait',
          U&'Demand\00E9 par la direction le 2 janvier 2027, fait par un agent (migration 20261227100200)',
          pg_catalog.jsonb_build_object('seance', k_seance, 'statutAvant', 'teacher_absent', 'reportAnnule', v_r.id, 'eleves', 1));
END
$correction$;
