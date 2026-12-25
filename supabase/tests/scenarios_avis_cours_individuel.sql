-- Les avis d'un cours individuel, lus tels qu'ils partent (les declencheurs differes compris).
--   1 cree depuis la demande d'une famille : l'enseignant recoit un seul avis, avec l'eleve, les jours et l'heure chez lui,
--     sans courriel ; tous les avis portent « individuel » ; la famille n'en recoit qu'un, « tout est pret » ;
--   2 une classe : ses avis ne changent pas, et ne portent jamais le mot ;
--   3 une demande individuelle fermee reste connue de la famille comme individuelle ;
--   4 le prix accorde que la famille a lu et jusqu'a quand il vaut, et une seance ponctuelle comparee a la minute ;
--   5 (motif) une seance annulee par la fermeture : « cours_arrete » pour un cours individuel, partout.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Ce que la famille lit aujourd'hui : l'offre du site et de l'application.
CREATE FUNCTION pg_temp.lu() RETURNS jsonb LANGUAGE sql AS
  $$ SELECT jsonb_build_object('duree_minutes', o -> 'dureeMinutes', 'seances_semaine', o -> 'seancesParSemaine', 'prix_mineur', o -> 'prixEnfantMineur')
       FROM (SELECT public.tarifs_publics() -> 'individuel' AS o) x $$;
CREATE FUNCTION pg_temp.demander(p_eleve uuid, p_voeu jsonb, p_cle uuid DEFAULT gen_random_uuid(), p_lu jsonb DEFAULT pg_temp.lu()) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.demander_cours_individuel(p_eleve, 'Europe/Paris', p_cle, p_voeu, p_lu);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;
CREATE FUNCTION pg_temp.voeu3() RETURNS jsonb LANGUAGE sql AS
  $$ SELECT '{"creneaux":[{"jour":1,"heure":18},{"jour":3,"heure":18},{"jour":5,"heure":18}]}'::jsonb $$;
CREATE FUNCTION pg_temp.dem(p_eleve uuid) RETURNS public.demandes_horaires_famille LANGUAGE sql AS
  $$ SELECT d FROM public.demandes_horaires_famille d WHERE d.eleve_id = p_eleve ORDER BY d.created_at DESC, d.id LIMIT 1 $$;

DO $cas$ DECLARE f uuid; e uuid; g uuid; ens uuid; c uuid; r jsonb; d public.demandes_horaires_famille; n public.notifications; v_n int; BEGIN
  PERFORM pg_temp.admin();
  ens := pg_temp.ens_dispo('female');
  UPDATE public.teacher_profiles SET timezone_iana = 'Africa/Dakar' WHERE profile_id = ens;
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.demander(e, pg_temp.voeu3());
  d := pg_temp.dem(e);
  PERFORM pg_temp.admin();
  r := public.creer_cours_individuel_depuis_demande(d.id, ens, NULL, NULL, 'enseignante trouvee', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'le cours est cree : ' || r::text);
  SET CONSTRAINTS ALL IMMEDIATE;
  c := (pg_temp.dem(e)).groupe_id;
  SELECT count(*) INTO v_n FROM public.notifications x WHERE x.destinataire = ens AND x.params ->> 'groupe_id' = c::text;
  SELECT x.* INTO n FROM public.notifications x WHERE x.destinataire = ens AND x.params ->> 'groupe_id' = c::text LIMIT 1;
  PERFORM pg_temp.verifier(v_n = 1 AND n.evenement = 'enseignant_affecte' AND n.params ->> 'format' = 'individuel',
    'un seul avis a l''enseignant : ' || v_n || ' ' || coalesce(n.evenement, 'aucun'));
  PERFORM pg_temp.verifier(n.params ->> 'eleve_prenom' = (SELECT p.first_name FROM public.profiles p WHERE p.id = e)
    AND n.params -> 'creneau' -> 'jours' = '[1, 3, 5]'::jsonb AND n.params -> 'creneau' -> 'minutes_locales' = '[0, 0, 0]'::jsonb
    AND (n.params -> 'creneau' -> 'heures_locales' ->> 0)::int < 18
    AND (n.params -> 'creneau' -> 'heures_locales' ->> 0)::int
      = (SELECT extract(hour FROM min(s.started_at) AT TIME ZONE 'Africa/Dakar')::int FROM public.sessions s WHERE s.groupe_id = c
          AND extract(isodow FROM s.started_at AT TIME ZONE 'Africa/Dakar') = 1),
    'avec qui, quels jours, a quelle heure chez lui : ' || n.params::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.courriels_sortants x WHERE x.destinataire_profil = ens),
    'aucun courriel a l''enseignant');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.notifications x WHERE x.params ->> 'groupe_id' = c::text
      AND x.params ->> 'format' IS DISTINCT FROM 'individuel'), 'tous les avis de ce cours portent le mot : '
      || (SELECT string_agg(x.evenement || ':' || coalesce(x.params ->> 'format', '-'), ', ') FROM public.notifications x
           WHERE x.params ->> 'groupe_id' = c::text));
  PERFORM pg_temp.verifier((SELECT array_agg(x.evenement ORDER BY x.evenement) FROM public.notifications x WHERE x.destinataire = g
      AND x.params ->> 'groupe_id' = c::text) = ARRAY['tout_est_pret'], 'la famille : un seul avis, tout est pret : '
      || (SELECT string_agg(x.evenement, ', ') FROM public.notifications x WHERE x.destinataire = g AND x.params ->> 'groupe_id' = c::text));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

DO $cas$ DECLARE ens uuid; c uuid; BEGIN
  PERFORM pg_temp.admin();
  ens := pg_temp.ens_dispo('female');
  c := pg_temp.mk_classe('Une classe', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[10], 'Europe/Paris', 5, NULL);
  UPDATE public.groupes SET teacher_id = ens, etat = 'active' WHERE id = c;
  SET CONSTRAINTS ALL IMMEDIATE;
  PERFORM pg_temp.verifier((SELECT array_agg(x.evenement ORDER BY x.evenement) FROM public.notifications x WHERE x.destinataire = ens
      AND x.params ->> 'groupe_id' = c::text) = ARRAY['enseignant_affecte']
    AND NOT EXISTS (SELECT 1 FROM public.notifications x WHERE x.params ->> 'groupe_id' = c::text
                     AND (x.params ? 'format' OR x.params ? 'creneau' OR x.params ? 'eleve_prenom')),
    'une classe, comme avant : ' || coalesce((SELECT string_agg(x.evenement, ', ') FROM public.notifications x WHERE x.destinataire = ens), 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

DO $cas$ DECLARE f uuid; e uuid; g uuid; d public.demandes_horaires_famille; r jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.demander(e, pg_temp.voeu3());
  d := pg_temp.dem(e);
  r := public.formats_cours_foyer() -> 0;
  PERFORM pg_temp.verifier((r -> 'demande' ->> 'id')::uuid = d.id AND r -> 'demandes_fermees' = '[]'::jsonb, 'en cours : ' || r::text);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.demandes_horaires_famille SET etat = 'refusee' WHERE id = d.id;
  PERFORM set_config('session_replication_role', 'origin', true);
  r := public.formats_cours_foyer() -> 0;
  PERFORM pg_temp.verifier(r -> 'demande' = 'null'::jsonb AND r -> 'demandes_fermees' = jsonb_build_array(d.id), 'fermee : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

DO $cas$ DECLARE f uuid; e uuid; g uuid; ens uuid; d public.demandes_horaires_famille; r jsonb; v_s timestamptz; v_lu jsonb := pg_temp.lu(); BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.bourses_eleves (profile_id, nature, montant_mineur, devise, mois_debut, mois_fin, motif, accordee_par)
  VALUES (e, 'prix_special', 500, 'USD', private.fac_mois_courant(), private.fac_mois_courant(), 'essai', g);
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.etre_tuteur(g, f);
  -- Le prix accorde lu n'est pas celui d'aujourd'hui, dans les deux sens ; ou le prix public n'est pas dit.
  r := pg_temp.demander(e, pg_temp.voeu3(), gen_random_uuid(), v_lu || '{"prix_accorde_mineur": 700}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'offre_changee', 'accord change : ' || r::text);
  r := pg_temp.demander(e, pg_temp.voeu3(), gen_random_uuid(), v_lu || '{"prix_accorde_mineur": null}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'offre_changee', 'accord apparu : ' || r::text);
  r := pg_temp.demander(e, pg_temp.voeu3(), gen_random_uuid(), v_lu - 'prix_mineur');
  PERFORM pg_temp.verifier(r ->> 'code' = 'offre_changee' AND NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille WHERE eleve_id = e), 'prix pas dit : ' || r::text);
  -- Le meme prix, mais lu plus long qu'il ne vaut ; ou lu sans fin.
  r := pg_temp.demander(e, pg_temp.voeu3(), gen_random_uuid(), v_lu || jsonb_build_object('prix_accorde_mineur', 500,
         'prix_accorde_fin', to_char(private.fac_mois_courant() + interval '2 months', 'YYYY-MM-DD')));
  PERFORM pg_temp.verifier(r ->> 'code' = 'offre_changee', 'accord raccourci : ' || r::text);
  r := pg_temp.demander(e, pg_temp.voeu3(), gen_random_uuid(), v_lu || '{"prix_accorde_mineur": 500, "prix_accorde_fin": null}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'offre_changee', 'accord lu sans fin : ' || r::text);
  -- La fin lue est celle que l'ecran a recue.
  PERFORM pg_temp.verifier(public.formats_cours_foyer() -> 0 -> 'prix_accorde' ->> 'dernier_mois' = to_char(private.fac_mois_courant(), 'YYYY-MM-DD'), 'fin lue');
  r := pg_temp.demander(e, '{"creneaux":[{"jour":1,"heure":18,"minute":30},{"jour":3,"heure":18,"minute":30},{"jour":5,"heure":18,"minute":30}]}',
         gen_random_uuid(), v_lu || jsonb_build_object('prix_accorde_mineur', 500,
         'prix_accorde_fin', to_char(private.fac_mois_courant(), 'YYYY-MM-DD')));
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_envoyee', 'le bon accord : ' || r::text);
  -- Une seance ponctuelle de 18:00 a 18:30 : l'enseignante est libre a 18:30 ; jusqu'a 18:45, elle ne l'est plus.
  PERFORM pg_temp.admin();
  ens := pg_temp.ens_dispo('female');
  d := pg_temp.dem(e);
  v_s := private.hmc_instant(1, 18, 0, 'Europe/Paris', 1, now());
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.sessions (teacher_id, started_at, ended_at, status) VALUES (ens, v_s, v_s + interval '30 minutes', 'planned');
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier((SELECT x ->> 'etat' FROM jsonb_array_elements(public.enseignants_cours_individuel(d.id)) x WHERE x ->> 'id' = ens::text)
    IN ('libre', 'hors_disponibilites'), 'seance finie a la demie : pas prise');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.sessions SET ended_at = v_s + interval '45 minutes' WHERE teacher_id = ens;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier((SELECT x ->> 'etat' FROM jsonb_array_elements(public.enseignants_cours_individuel(d.id)) x WHERE x ->> 'id' = ens::text)
    = 'pris', 'seance qui deborde : prise');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- Une seance annulee par la fermeture : « cours_arrete » pour un cours individuel, « classe_fermee » pour une classe ; le meme
-- code partout (cloche et courriel, famille, enseignant, salle).
DO $cas$ DECLARE f uuid; e uuid; g uuid; ens uuid; gr uuid; s uuid; m text; v_code text; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f); ens := pg_temp.ens_dispo('female');
  FOREACH m IN ARRAY ARRAY['individuel', 'groupe'] LOOP
    PERFORM set_config('session_replication_role', 'replica', true);
    UPDATE public.households SET primary_guardian_id = g WHERE id = f;
    UPDATE public.groupe_membres SET left_at = now(), left_reason = 'essai', left_by = g WHERE student_id = e AND left_at IS NULL;
    INSERT INTO public.groupes (id, libelle, type_public, teacher_id, format, etat, timezone_iana, ended_at, ended_by, end_reason, nature_fermeture, weekday, hour_local, seuil_max)
    VALUES (gen_random_uuid(), 'Fixture ' || m, 'enfant', ens, m, 'active', 'Europe/Paris', now(), g, 'essai', 'fin', 1, 18, CASE m WHEN 'individuel' THEN 1 ELSE 5 END)
    RETURNING id INTO gr;
    INSERT INTO public.groupe_membres (groupe_id, student_id) VALUES (gr, e);
    INSERT INTO public.sessions (teacher_id, groupe_id, started_at, ended_at, status, motif_annulation)
    VALUES (ens, gr, now() - interval '1 hour', now() - interval '15 minutes', 'canceled', 'fermeture de la classe (fin) : fin du cours')
    RETURNING id INTO s;
    INSERT INTO public.session_participants (session_id, profile_id, role) VALUES (s, e, 'student');
    PERFORM set_config('session_replication_role', 'origin', true);
    v_code := CASE m WHEN 'individuel' THEN 'cours_arrete' ELSE 'classe_fermee' END;
    PERFORM pg_temp.verifier(private.seance_motif_annulation(s) = jsonb_build_object('code', v_code, 'motif', 'fin du cours'),
      m || ' : avis ' || private.seance_motif_annulation(s)::text);
    PERFORM pg_temp.etre_tuteur(g, f);
    PERFORM pg_temp.verifier((SELECT v.motif_annulation_code FROM public.mes_seances_v v WHERE v.session_id = s LIMIT 1) = v_code, m || ' : vue de la famille');
    PERFORM pg_temp.verifier(public.salle_etat_attente(s) ->> 'motif_code' = v_code, m || ' : salle');
    PERFORM set_config('request.jwt.claim.sub', ens::text, true);
    PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', ens, 'role', 'authenticated', 'app_metadata', jsonb_build_object('role', 'teacher'))::text, true);
    PERFORM pg_temp.verifier((SELECT v.motif_annulation_code FROM public.mes_seances_enseignant_v v WHERE v.session_id = s LIMIT 1) = v_code, m || ' : vue de l''enseignant');
  END LOOP;
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('motif', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

DO $$ DECLARE v text; BEGIN
  SELECT string_agg(cas || ' : ' || coalesce(detail, ''), E'\n') INTO v FROM pg_temp.resultats WHERE NOT ok;
  IF v IS NOT NULL THEN RAISE EXCEPTION 'AVIS COURS INDIVIDUEL ROUGE : %', v; END IF;
  IF (SELECT count(*) FROM pg_temp.resultats) <> 5 THEN RAISE EXCEPTION 'AVIS COURS INDIVIDUEL ROUGE : un cas manque'; END IF;
END $$;
