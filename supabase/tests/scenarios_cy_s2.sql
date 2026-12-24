-- CY-S2 : scenarios des migrations 20261210210000 (fondations), 20261210210100 (minutes, alertes regroupees, geste
-- « Creer la classe ») et 20261210210200 (suivi de la famille, demande en entier pour la direction).
-- Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une sous-transaction annulee.
--  0. installation : colonne et contrainte des minutes, table privee sous RLS, droits, catalogue.
--  A. un creneau propose a la minute : valide (0, 15, 30, 45), enseignants comptes sur toutes les heures touchees, « meme
--     creneau » compare les minutes, acceptation qui garde la minute, une cle de regroupement a la minute depuis
--     20261210216000 (la classe n'est jamais creee a la mauvaise heure), minute 0 acceptee : minutes_locales reste NULL.
--  B. les reponses et les retraits des familles : UNE notification regroupee par evenement (nb, acceptees, refusees) ;
--     apres lecture, la suivante en ouvre une autre.
--  C. « attend depuis plus de 48 h » : une seule notification pour six demandes, jamais deux fois la meme ; le nombre
--     suit la realite tant qu'elle n'est pas lue ; une alerte unitaire de CY-S1 vaut signalement.
--  D. « Creer la classe » : jamais pour une famille seule (deux enfants du meme foyer), propose a deux familles.
--  E. la demande en entier pour la direction : enfant, famille, coordonnees tracees, historique, gestes par origine,
--     liens ; la famille est refusee ; un agent masque ne lit ni nom ni coordonnees.
--  F. le suivi de la famille : les douze colonnes d'avant a l'identique, la prise en charge, l'autre creneau propose a
--     l'heure du foyer, la raison de fermeture ; une autre famille ne voit rien.
--  K. la mesure : la demande en entier sous 2 s avec 200 demandes vivantes.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans les migrations CY-S2.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- LOT1-A (13/12/2026) : le seuil est le seul reglage groupe.minimum_lancement ; ces cas eprouvent CY-S2 a 2 demandes
-- (base jetable), et a 1 dans le cas A (une seule demande).
-- LOT 1-B (13/12/2026) : la valeur d'origine est gardee, puis remise a la fin (aucune fuite vers les scenarios suivants).
CREATE TEMP TABLE minimum_origine AS SELECT value FROM public.app_config WHERE key = 'groupe.minimum_lancement';
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'groupe.minimum_lancement';

CREATE FUNCTION pg_temp.cand(p_genre text, p_langs text[], p_publics text[], p_disp jsonb DEFAULT '[]'::jsonb,
  p_tz text DEFAULT 'Europe/Paris') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, ARRAY[]::text[], 'Candidat'); c uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, recue_le)
  VALUES (c, 'enseignant', v, p_genre::public.gender, 'Candidat Fixture', 'verifications', 'entretien_a_planifier', 'en_cours',
          'invitation', pg_catalog.clock_timestamp() - interval '1 hour');
  INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
  VALUES (c, 'fixture', pg_catalog.jsonb_build_object(
            'languesExplication', pg_catalog.to_jsonb(p_langs), 'publics', pg_catalog.to_jsonb(p_publics),
            'debutPossible', 'immediat', 'classesSouhaitees', '2', 'fuseauIana', p_tz,
            'disponibilitesDeclarees', p_disp), 'candidat', pg_catalog.clock_timestamp());
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.disp(p_jours integer[], p_debut text, p_fin text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j, 'debut', p_debut, 'fin', p_fin) ORDER BY j)
    FROM pg_catalog.unnest(p_jours) j $$;
-- Une famille (tuteur titulaire, enfant avec photo, foyer a Paris) ; rend l'eleve.
CREATE FUNCTION pg_temp.fam(p_genre text DEFAULT 'female', p_cohorte text DEFAULT 'enfant_6_9', p_prenom text DEFAULT 'Enfant',
  p_foyer uuid DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := coalesce(p_foyer, pg_temp.mk_foyer()); e uuid; g uuid;
BEGIN
  e := pg_temp.mk_eleve(p_prenom, p_genre, 'minor', p_cohorte, 'francais', 'lecture_lente', f, true);
  PERFORM pg_temp.photo(e);
  IF p_foyer IS NULL THEN
    g := pg_temp.mk_tuteur(f);
    PERFORM set_config('session_replication_role', 'replica', true);
    UPDATE public.households SET primary_guardian_id = g, timezone = 'Europe/Paris' WHERE id = f;
    UPDATE auth.users SET email = 'tuteur-' || g::text || '@exemple.invalid' WHERE id = g;
    UPDATE public.student_profiles SET annee_naissance = 2018 WHERE profile_id = e;
    PERFORM set_config('session_replication_role', 'origin', true);
  END IF;
  RETURN e;
END $$;
CREATE FUNCTION pg_temp.tuteur_de(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT h.primary_guardian_id FROM public.profiles p JOIN public.households h ON h.id = p.household_id WHERE p.id = p_eleve $$;
CREATE FUNCTION pg_temp.foyer(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT p.household_id FROM public.profiles p WHERE p.id = p_eleve $$;
-- Une demande, DECLENCHEURS ACTIFS, a l'heure de Paris ; p_age la vieillit.
CREATE FUNCTION pg_temp.dem(p_eleve uuid, p_jours integer[], p_heure integer, p_age interval DEFAULT NULL) RETURNS uuid
LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source,
                                                niveau_declare)
  VALUES (p_eleve, 'enfant', 'francais', 'Europe/Paris', p_jours::smallint[],
          pg_catalog.array_fill(p_heure, ARRAY[pg_catalog.cardinality(p_jours)])::smallint[], 'personnalisee', 'lecture_lente')
  RETURNING id INTO v;
  IF p_age IS NOT NULL THEN
    PERFORM set_config('session_replication_role', 'replica', true);
    UPDATE public.demandes_horaires_famille SET created_at = pg_catalog.now() - p_age WHERE id = v;
    PERFORM set_config('session_replication_role', 'origin', true);
  END IF;
  RETURN v;
END $$;
-- Une demande « aucun horaire ne convenait » d'avant la vitrine.
CREATE FUNCTION pg_temp.avant(p_eleve uuid, p_age interval DEFAULT interval '7 days') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.matching_requests (id, kind, subject_profile_id, rule_key, rule_value, reason, requested_by, requester_role,
                                        created_at)
  VALUES (v, 'horaire_insatisfait', p_eleve, 'offre_horaire', '{"langue":"francais","cohorte":"enfant_6_9"}'::jsonb,
          'aucun horaire propose ne convient', pg_temp.tuteur_de(p_eleve), 'guardian', pg_catalog.now() - p_age);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.q(p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  EXECUTE p_sql INTO r;
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;
CREATE FUNCTION pg_temp.file(p_etat text DEFAULT 'toutes') RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q(pg_catalog.format('SELECT public.demandes_creneaux_direction(%L, NULL, 100)', p_etat)) $$;
CREATE FUNCTION pg_temp.ligne_de(p_file jsonb, p_id uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT l FROM pg_catalog.jsonb_array_elements(p_file -> 'lignes') l WHERE l ->> 'id' = p_id::text $$;
CREATE FUNCTION pg_temp.detail(p_id uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q(pg_catalog.format('SELECT public.demande_creneau_direction(%L)', p_id)) $$;
CREATE FUNCTION pg_temp.nb_notif(p_dest uuid, p_ev text) RETURNS integer LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n WHERE n.destinataire = p_dest AND n.evenement = p_ev $$;
CREATE FUNCTION pg_temp.notif(p_dest uuid, p_ev text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT to_jsonb(n) FROM public.notifications n WHERE n.destinataire = p_dest AND n.evenement = p_ev
   ORDER BY n.cree_le DESC, n.id DESC LIMIT 1 $$;
-- La notification regroupee encore ouverte (now() est fixe dans une transaction : cree_le ne departage pas).
CREATE FUNCTION pg_temp.groupe(p_dest uuid, p_ev text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT to_jsonb(n) FROM public.notifications n
   WHERE n.destinataire = p_dest AND n.evenement = p_ev AND n.params ? 'groupe'
   ORDER BY n.lu_le IS NOT NULL, n.cree_le DESC, n.id DESC LIMIT 1 $$;
CREATE FUNCTION pg_temp.redevenir_admin(p_admin uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_admin, 'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_admin::text, true);
END $$;
CREATE FUNCTION pg_temp.proposer(p_d uuid, p_creneau text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q(pg_catalog.format('SELECT public.contre_proposer(%L, %L, %L, %L)', p_d, p_creneau, 'un autre creneau reel',
                                     gen_random_uuid())) $$;
CREATE FUNCTION pg_temp.repondre(p_d uuid, p_oui boolean) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q(pg_catalog.format('SELECT public.repondre_contre_proposition(%L, %L, %L)', p_d, p_oui, gen_random_uuid())) $$;
CREATE FUNCTION pg_temp.suivi(p_eleve uuid) RETURNS SETOF jsonb LANGUAGE plpgsql AS $$
BEGIN
  SET LOCAL ROLE authenticated;
  RETURN QUERY SELECT to_jsonb(s) FROM public.suivi_demandes_horaires_foyer_v2() s WHERE s.eleve_id = p_eleve;
  RESET ROLE;
END $$;

-- ===== 0. L'installation
DO $cas$ DECLARE v_code text; e uuid; d uuid; BEGIN
  PERFORM pg_temp.admin();
  e := pg_temp.fam(); d := pg_temp.dem(e, ARRAY[1, 3, 5], 18);
  v_code := pg_temp.erreur_de(pg_catalog.format(
    'UPDATE public.demandes_horaires_famille SET minutes_locales = ARRAY[20, 20, 20]::smallint[] WHERE id = %L', d));
  PERFORM pg_temp.verifier(v_code = '23514', 'minute 20 refusee : ' || v_code);
  v_code := pg_temp.erreur_de(pg_catalog.format(
    'UPDATE public.demandes_horaires_famille SET minutes_locales = ARRAY[30]::smallint[] WHERE id = %L', d));
  PERFORM pg_temp.verifier(v_code = '23514', 'une minute pour trois jours refusee : ' || v_code);
  PERFORM pg_temp.verifier((SELECT c.relrowsecurity FROM pg_class c WHERE c.oid = 'private.cy_attentes_signalees'::regclass)
    AND NOT has_table_privilege('authenticated', 'private.cy_attentes_signalees', 'SELECT'), 'table privee sous RLS, sans droit');
  PERFORM pg_temp.verifier(
    NOT has_function_privilege('anon', 'public.demande_creneau_direction(uuid)', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.demande_creneau_direction(uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.suivi_demandes_horaires_foyer_v2()', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.suivi_demandes_horaires_foyer_v2()', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.cy_notifier_groupe(text,uuid,jsonb,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.cy_decaler(integer[],integer[])', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.cy_creneau_paris(integer[],integer[],integer[],text)', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.contre_proposer(uuid,jsonb,text,uuid,integer)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.contre_proposer(uuid,jsonb,text,uuid,integer)', 'EXECUTE'), 'droits');
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.gestes_catalogue WHERE lot = 'CY-S2') = 1, 'catalogue : 1 ligne');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('0-installation', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A. Un creneau propose a la minute
DO $cas$ DECLARE adm uuid; e uuid; e2 uuid; g uuid; d uuid; d2 uuid; r jsonb; l jsonb; s jsonb; BEGIN
  UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'groupe.minimum_lancement';
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  e := pg_temp.fam(); g := pg_temp.tuteur_de(e);
  d := pg_temp.dem(e, ARRAY[1, 3, 5], 18);
  -- Les minutes permises : 0, 15, 30, 45 ; toute autre est refusee.
  r := pg_temp.proposer(d, '{"jours":[2,4,6],"heure":17,"minute":20}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'creneaux_invalides', 'minute 20 : ' || r::text);
  r := pg_temp.proposer(d, '{"jours":[2,4,6],"heure":17,"minute":"trente"}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'creneaux_invalides', 'minute en lettres : ' || r::text);
  -- Les enseignants sur toutes les heures touchees : 21:00 tient dans 08-22 h, 21:30 deborde sur 22 h.
  r := pg_temp.proposer(d, '{"jours":[2,4,6],"heure":21,"minute":30}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'aucun_enseignant', '21:30 deborde la disponibilite : ' || r::text);
  -- La meme heure a une autre minute n'est pas « le meme creneau ».
  r := pg_temp.proposer(d, '{"jours":[1,3,5],"heure":18,"minute":30}');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r -> 'donnees' -> 'contre_proposition' ->> 'minute' = '30'
    AND r -> 'donnees' -> 'contre_proposition' -> 'minutes_locales' = '[30, 30, 30]'::jsonb, '18:30 propose : ' || r::text);
  PERFORM pg_temp.verifier(pg_temp.notif(g, 'creneau_contre_propose') -> 'params' -> 'creneau' ->> 'minute' = '30',
    'la notification de la famille porte la minute');
  -- La famille voit l'autre creneau, a l'heure de son foyer, avec la minute et l'echeance.
  PERFORM pg_temp.etre_tuteur(g, pg_temp.foyer(e));
  SELECT x INTO s FROM pg_temp.suivi(e) x WHERE x ->> 'demande_id' = d::text;
  PERFORM pg_temp.verifier((s ->> 'pris_en_charge')::boolean AND s ->> 'prise_en_charge_le' IS NOT NULL
    AND s -> 'contre_proposition' -> 'jours' = '[1, 3, 5]'::jsonb AND s -> 'contre_proposition' -> 'heures_locales' = '[18, 18, 18]'::jsonb
    AND s -> 'contre_proposition' -> 'minutes_locales' = '[30, 30, 30]'::jsonb AND s -> 'contre_proposition' ->> 'reponse' IS NULL
    AND s ->> 'contre_proposition_echeance' IS NOT NULL AND NOT (s -> 'contre_proposition' ->> 'echeance_depassee')::boolean,
    'suivi de la famille : ' || coalesce(s::text, 'aucune ligne'));
  -- Elle accepte : la minute est gardee.
  r := pg_temp.repondre(d, true);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'acceptee : ' || r::text);
  PERFORM pg_temp.verifier((SELECT minutes_locales = ARRAY[30, 30, 30]::smallint[] AND heures_locales = ARRAY[18, 18, 18]::smallint[]
                              FROM public.demandes_horaires_famille WHERE id = d), 'la minute est gardee');
  SELECT x INTO s FROM pg_temp.suivi(e) x WHERE x ->> 'demande_id' = d::text;
  -- 20261226270000 : repondue, la proposition reste avec la reponse, sa date et qui a repondu ; plus d'echeance a tenir.
  PERFORM pg_temp.verifier(s -> 'contre_proposition' ->> 'reponse' = 'acceptee' AND s -> 'contre_proposition' ->> 'repondu_le' IS NOT NULL
    AND s -> 'contre_proposition' ->> 'repondu_par' IS NOT NULL AND s ->> 'contre_proposition_echeance' IS NULL
    AND NOT (s -> 'contre_proposition' ->> 'echeance_depassee')::boolean AND s -> 'occurrences' -> 0 ->> 'minute' = '30',
    'apres reponse : la reponse se lit, occurrences a la minute : ' || s::text);
  -- La direction lit la minute. HORAIRES-MINUTES classes (20261210216000) : la demande a la minute a une cle, faite des
  -- instants de 18:30 ; seule de son creneau, elle n'ouvre pas « Creer la classe » (une seule famille).
  PERFORM pg_temp.redevenir_admin(adm);
  l := pg_temp.ligne_de(pg_temp.file('toutes'), d);
  PERFORM pg_temp.verifier(l -> 'creneau_famille' -> 'creneaux' -> 0 ->> 'minute' = '30'
    AND l -> 'creneau_paris' -> 0 ->> 'minute' = '30' AND (l ->> 'demandes_meme_creneau')::integer = 1
    AND NOT (l -> 'gestes' ? 'creer_classe_depuis_demandes'), 'ligne a la minute : ' || l::text);
  PERFORM pg_temp.verifier((SELECT v.cle IS NOT NULL AND v.jeton IS NOT NULL FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = d),
    'jeton decale, et une cle');
  -- Jamais une classe a la mauvaise heure : creee depuis cette demande, elle est a 18:30 (essai annule).
  BEGIN
    r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, NULL, NULL, %L, %L)',
           ARRAY[d], 'classe a la minute', gen_random_uuid()));
    PERFORM pg_temp.verifier((r ->> 'ok')::boolean
      AND (SELECT g.hour_local = 18 AND g.minute_local = 30 FROM public.groupes g
            WHERE g.id = (r -> 'donnees' -> 'classe' ->> 'id')::uuid), 'jamais une classe a la mauvaise heure : ' || r::text);
    RAISE EXCEPTION 'HMC_ANNULER';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> 'HMC_ANNULER' THEN RAISE; END IF;
  END;
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille WHERE id = d AND groupe_id IS NOT NULL),
    'la demande reste sans classe');
  -- Une seconde famille a la meme minute : meme jeton (les places se comptent a la minute).
  e2 := pg_temp.fam(); d2 := pg_temp.dem(e2, ARRAY[2, 4, 6], 17);
  r := pg_temp.proposer(d2, '{"jours":[1,3,5],"heure":18,"minute":30}');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' -> 'contre_proposition' ->> 'places_restantes')::integer = 4,
    'une place deja prise a 18:30 : ' || r::text);
  -- Une proposition a la minute 0 acceptee : minutes_locales reste NULL.
  r := pg_temp.proposer(d2, '{"jours":[1,3,5],"heure":19,"minute":0}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'etat_incompatible', 'une seule proposition en attente : ' || r::text);
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(e2), pg_temp.foyer(e2));
  PERFORM pg_temp.repondre(d2, false);
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.proposer(d2, '{"jours":[1,3,5],"heure":19}');
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(e2), pg_temp.foyer(e2));
  r := pg_temp.repondre(d2, true);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT minutes_locales IS NULL AND heures_locales = ARRAY[19, 19, 19]::smallint[]
                              FROM public.demandes_horaires_famille WHERE id = d2), 'heure entiere : minutes_locales NULL');
  PERFORM pg_temp.redevenir_admin(adm);
  PERFORM pg_temp.verifier((SELECT v.cle IS NOT NULL FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = d2),
    'heure entiere : la cle revient');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A-minute', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. Les reponses et les retraits des familles, regroupes
DO $cas$ DECLARE adm uuid; e uuid[] := '{}'; d uuid[] := '{}'; i integer; n jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  FOR i IN 1 .. 5 LOOP
    e := e || pg_temp.fam();
    d := d || pg_temp.dem(e[i], ARRAY[1, 3, 5], 18);
    PERFORM pg_temp.proposer(d[i], '{"jours":[2,4,6],"heure":17}');
  END LOOP;
  -- Trois reponses : une notification, nb 3, deux acceptees, une refusee, aucune demande au hasard.
  FOR i IN 1 .. 3 LOOP
    PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(e[i]), pg_temp.foyer(e[i]));
    PERFORM pg_temp.repondre(d[i], i <> 2);
  END LOOP;
  PERFORM pg_temp.redevenir_admin(adm);
  n := pg_temp.groupe(adm, 'creneaux_reponse_famille');
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_reponse_famille') = 1
    AND (n -> 'params' ->> 'nb')::integer = 3 AND (n -> 'params' ->> 'acceptees')::integer = 2
    AND (n -> 'params' ->> 'refusees')::integer = 1 AND n -> 'params' -> 'demande_id' = 'null'::jsonb
    AND n ->> 'destination' = '/admin/operations/demandes-creneaux', 'trois reponses regroupees : ' || n::text);
  -- Lue : la suivante en ouvre une autre, d'une seule demande (elle s'ouvre sur cette demande).
  UPDATE public.notifications SET lu_le = now() WHERE destinataire = adm AND evenement = 'creneaux_reponse_famille';
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(e[4]), pg_temp.foyer(e[4]));
  PERFORM pg_temp.repondre(d[4], false);
  PERFORM pg_temp.redevenir_admin(adm);
  n := pg_temp.groupe(adm, 'creneaux_reponse_famille');
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_reponse_famille') = 2 AND (n -> 'params' ->> 'nb')::integer = 1
    AND n -> 'params' ->> 'demande_id' = d[4]::text AND n -> 'params' ->> 'reponse' = 'refusee', 'apres lecture : ' || n::text);
  -- Deux retraits de demandes deja prises en charge : une notification, nb 2.
  UPDATE public.demandes_horaires_famille SET etat = 'retiree', motif = 'retrait_famille', updated_at = now() WHERE id = d[4];
  UPDATE public.demandes_horaires_famille SET etat = 'retiree', motif = 'retrait_famille', updated_at = now() WHERE id = d[5];
  n := pg_temp.groupe(adm, 'creneaux_demande_annulee');
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_demande_annulee') = 1 AND (n -> 'params' ->> 'nb')::integer = 2
    AND n -> 'params' -> 'demande_id' = 'null'::jsonb, 'deux retraits regroupes : ' || coalesce(n::text, 'aucune'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-reponses-retraits', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. « Attend depuis plus de 48 h » : une seule notification
DO $cas$ DECLARE adm uuid; m uuid[] := '{}'; i integer; d uuid; d2 uuid; n jsonb; v_le timestamptz; BEGIN
  adm := pg_temp.admin();
  -- Le constat du 01/12 : cinq familles d'avant la vitrine, plus une demande de la vitrine de 50 heures.
  FOR i IN 1 .. 5 LOOP
    m := m || pg_temp.avant(pg_temp.fam(), make_interval(days => 3 + i));
  END LOOP;
  d := pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18, interval '50 hours');
  PERFORM pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18, interval '2 hours');
  PERFORM private.cy_tache_horaire();
  PERFORM private.cy_tache_horaire();
  n := pg_temp.groupe(adm, 'creneaux_demande_attend');
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_demande_attend') = 1 AND (n -> 'params' ->> 'nb')::integer = 6
    AND (n -> 'params' ->> 'heures')::integer = 48 AND n -> 'params' -> 'demande_id' = 'null'::jsonb
    AND n ->> 'destination' = '/admin/operations/demandes-creneaux', 'six demandes, une notification : ' || n::text);
  -- Une demande prise en charge : le nombre suit, sans remonter en tete.
  v_le := (n ->> 'cree_le')::timestamptz;
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d, gen_random_uuid()));
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', m[1], 'Famille injoignable depuis un mois', gen_random_uuid()));
  PERFORM private.cy_tache_horaire();
  n := pg_temp.groupe(adm, 'creneaux_demande_attend');
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_demande_attend') = 1 AND (n -> 'params' ->> 'nb')::integer = 4
    AND (n ->> 'cree_le')::timestamptz = v_le, 'le nombre suit la realite : ' || n::text);
  -- Lue : aucune nouvelle tant qu'aucune demande ne passe les 48 h ; une nouvelle en retard en ouvre une, avec le total.
  UPDATE public.notifications SET lu_le = now() WHERE destinataire = adm AND evenement = 'creneaux_demande_attend';
  PERFORM private.cy_tache_horaire();
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_demande_attend') = 1, 'rien de nouveau : rien');
  d2 := pg_temp.dem(pg_temp.fam(), ARRAY[2, 4, 6], 18, interval '49 hours');
  PERFORM private.cy_tache_horaire();
  n := pg_temp.groupe(adm, 'creneaux_demande_attend');
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_demande_attend') = 2 AND (n -> 'params' ->> 'nb')::integer = 5
    AND (n -> 'params' ->> 'nouvelles')::integer = 1, 'une nouvelle en retard : ' || n::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-attente-regroupee', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C2. Une alerte unitaire de CY-S1 vaut signalement ; une seule demande en retard : la notification l'ouvre
DO $cas$ DECLARE adm uuid; d uuid; d2 uuid; n jsonb; BEGIN
  adm := pg_temp.admin();
  d := pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18, interval '60 hours');
  PERFORM private.push1_ajouter(adm, 'creneaux_demande_attend', jsonb_build_object('demande_id', d, 'portee', 'direction'),
                                '/admin/operations/demandes-creneaux', 'cy_attente:' || d::text);
  PERFORM private.cy_tache_horaire();
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_demande_attend') = 1
    AND NOT (pg_temp.notif(adm, 'creneaux_demande_attend') -> 'params' ? 'groupe'), 'deja signalee par CY-S1 : rien de plus');
  d2 := pg_temp.dem(pg_temp.fam(), ARRAY[2, 4, 6], 18, interval '55 hours');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.demandes_horaires_famille SET prise_en_charge_le = now(), prise_en_charge_par = adm WHERE id = d;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM private.cy_tache_horaire();
  n := pg_temp.groupe(adm, 'creneaux_demande_attend');
  PERFORM pg_temp.verifier((n -> 'params' ->> 'nb')::integer = 1 AND n -> 'params' ->> 'demande_id' = d2::text,
    'une seule demande : la notification ouvre cette demande : ' || n::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C2-attente-heritee', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. « Creer la classe » : jamais pour une famille seule
DO $cas$ DECLARE adm uuid; e1 uuid; e2 uuid; e3 uuid; d1 uuid; d2 uuid; d3 uuid; d4 uuid; r jsonb; l jsonb; g jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  -- Une seule demande : pas de geste.
  d4 := pg_temp.dem(pg_temp.fam(), ARRAY[2, 4, 6], 10);
  PERFORM pg_temp.verifier(NOT (pg_temp.ligne_de(pg_temp.file('toutes'), d4) -> 'gestes' ? 'creer_classe_depuis_demandes'),
    'une demande seule : pas de « Creer la classe »');
  -- Deux enfants du meme foyer, meme creneau : le seuil (2) est atteint, mais une seule famille.
  e1 := pg_temp.fam(); e2 := pg_temp.fam('female', 'enfant_6_9', 'Soeur', pg_temp.foyer(e1));
  d1 := pg_temp.dem(e1, ARRAY[1, 3, 5], 18); d2 := pg_temp.dem(e2, ARRAY[1, 3, 5], 18);
  r := pg_temp.file('toutes'); l := pg_temp.ligne_de(r, d1);
  PERFORM pg_temp.verifier((l ->> 'demandes_meme_creneau')::integer = 2 AND (l ->> 'familles_meme_creneau')::integer = 1
    AND NOT (l -> 'gestes' ? 'creer_classe_depuis_demandes') AND l -> 'gestes' ? 'prendre_en_charge', 'une famille seule : ' || l::text);
  r := pg_temp.q('SELECT public.demandes_par_creneau_direction(NULL, 50)');
  SELECT x INTO g FROM jsonb_array_elements(r -> 'groupes') x WHERE (x ->> 'nb_demandes')::integer = 2;
  PERFORM pg_temp.verifier((g ->> 'familles')::integer = 1 AND NOT (g ->> 'creer_possible')::boolean, 'par creneau : ' || g::text);
  PERFORM pg_temp.verifier(NOT (pg_temp.detail(d1) -> 'gestes' ? 'creer_classe_depuis_demandes')
    AND NOT (pg_temp.detail(d1) -> 'creneau_groupe' ->> 'creer_possible')::boolean, 'detail d''une famille seule');
  -- Une seconde famille : le geste est propose partout.
  e3 := pg_temp.fam(); d3 := pg_temp.dem(e3, ARRAY[1, 3, 5], 18);
  l := pg_temp.ligne_de(pg_temp.file('toutes'), d1);
  PERFORM pg_temp.verifier(l -> 'gestes' ? 'creer_classe_depuis_demandes' AND (l ->> 'familles_meme_creneau')::integer = 2,
    'deux familles : ' || l::text);
  r := pg_temp.q('SELECT public.demandes_par_creneau_direction(NULL, 50)');
  SELECT x INTO g FROM jsonb_array_elements(r -> 'groupes') x WHERE (x ->> 'nb_demandes')::integer = 3;
  PERFORM pg_temp.verifier((g ->> 'familles')::integer = 2 AND (g ->> 'creer_possible')::boolean, 'par creneau, deux familles : ' || g::text);
  r := pg_temp.detail(d3);
  PERFORM pg_temp.verifier(r -> 'gestes' ? 'creer_classe_depuis_demandes'
    AND (r -> 'creneau_groupe' ->> 'nb_demandes')::integer = 3 AND jsonb_array_length(r -> 'creneau_groupe' -> 'demandes') = 3
    AND NOT (r -> 'creneau_groupe' ->> 'demandes_tronquees')::boolean,
    'detail, deux familles : ' || (r -> 'creneau_groupe')::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-creer-la-classe', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. La demande en entier pour la direction
DO $cas$ DECLARE adm uuid; e uuid; g uuid; d uuid; m uuid; q uuid := gen_random_uuid(); r jsonb; v_code text; n integer; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  e := pg_temp.fam('female', 'enfant_6_9', 'Amina'); g := pg_temp.tuteur_de(e);
  d := pg_temp.dem(e, ARRAY[1, 3, 5], 18, interval '5 hours');
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d, gen_random_uuid()));
  PERFORM pg_temp.proposer(d, '{"jours":[2,4,6],"heure":17,"minute":15}');
  n := (SELECT count(*) FROM public.audit_logs WHERE action = 'demande_creneau_contact_lu');
  r := pg_temp.detail(d);
  PERFORM pg_temp.verifier(r ->> 'id' = d::text AND r ->> 'origine' = 'demande' AND r ->> 'etat' = 'contre_proposee'
    AND r -> 'eleve' ->> 'prenom' = 'Amina' AND (r -> 'eleve' ->> 'photo')::boolean AND r -> 'eleve' ->> 'genre' = 'female'
    AND r -> 'eleve' ->> 'niveau' = 'lecture_lente' AND (r -> 'eleve' ->> 'annee_naissance')::integer = 2018
    AND (r -> 'eleve' ->> 'age')::integer = extract(year FROM now() AT TIME ZONE 'Europe/Paris')::integer - 2018,
    'enfant : ' || (r -> 'eleve')::text);
  PERFORM pg_temp.verifier(r -> 'famille' ->> 'fuseau' = 'Europe/Paris' AND r -> 'famille' -> 'titulaire' ->> 'prenom' = 'Tuteur'
    AND r -> 'famille' -> 'titulaire' ->> 'courriel' = 'tuteur-' || g::text || '@exemple.invalid'
    AND (r -> 'famille' ->> 'contact_permis')::boolean, 'famille et coordonnees : ' || (r -> 'famille')::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.audit_logs WHERE action = 'demande_creneau_contact_lu') = n + 1,
    'la lecture des coordonnees est tracee');
  PERFORM pg_temp.verifier(r -> 'creneau_famille' -> 'creneaux' -> 0 ->> 'heure' = '18' AND r -> 'creneau_paris' -> 0 ->> 'heure' = '18'
    AND r ->> 'cree_le' IS NOT NULL AND r ->> 'source_mots' = 'Une place de la vitrine'
    AND r -> 'contre_proposition' ->> 'minute' = '15', 'creneau, date, origine, autre creneau : ' || r::text);
  PERFORM pg_temp.verifier(jsonb_array_length(r -> 'historique') = 3 AND r -> 'historique' -> 0 ->> 'geste' = 'envoyee'
    AND r -> 'historique' -> 1 ->> 'geste' = 'prendre_en_charge' AND r -> 'historique' -> 1 ->> 'par' = 'Fixture D.'
    AND r -> 'historique' -> 2 ->> 'geste' = 'contre_proposer' AND r -> 'historique' -> 2 -> 'creneau' ->> 'minute' = '15'
    AND NOT (r -> 'historique' -> 2 -> 'creneau' ? 'enseignants'), 'historique : ' || (r -> 'historique')::text);
  PERFORM pg_temp.verifier(r -> 'gestes' = '["fermer_demande"]'::jsonb, 'gestes : prise et proposition en attente : ' || (r -> 'gestes')::text);
  PERFORM pg_temp.verifier(r -> 'liens' ->> 'dossier_eleve' = e::text AND r -> 'liens' ->> 'dossier_famille' = pg_temp.foyer(e)::text,
    'liens vers les dossiers');
  -- La famille repond : la proposition n'est plus en attente, le geste revient.
  PERFORM pg_temp.etre_tuteur(g, pg_temp.foyer(e));
  PERFORM pg_temp.repondre(d, false);
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.detail(d);
  PERFORM pg_temp.verifier(r -> 'gestes' = '["contre_proposer", "fermer_demande"]'::jsonb
    AND r -> 'historique' -> 3 ->> 'geste' = 'repondre_contre_proposition' AND r -> 'historique' -> 3 ->> 'reponse' = 'refusee',
    'apres la reponse : ' || r::text);
  -- 20261226270000 : la famille lit son refus sur sa demande, avec qui a repondu et quand.
  PERFORM pg_temp.etre_tuteur(g, pg_temp.foyer(e));
  SELECT x INTO r FROM pg_temp.suivi(e) x WHERE x ->> 'demande_id' = d::text;
  PERFORM pg_temp.verifier(r -> 'contre_proposition' ->> 'reponse' = 'refusee' AND r -> 'contre_proposition' ->> 'repondu_par' = 'Tuteur'
    AND r -> 'contre_proposition' ->> 'repondu_le' IS NOT NULL AND r ->> 'contre_proposition_echeance' IS NULL,
    'le refus se lit : ' || r::text);
  PERFORM pg_temp.redevenir_admin(adm);
  -- Avant la vitrine (matching_requests et file du quota) : « Inviter a choisir dans la vitrine », jamais « Creer la classe ».
  m := pg_temp.avant(pg_temp.fam());
  r := pg_temp.detail(m);
  PERFORM pg_temp.verifier(r ->> 'origine' = 'avant_vitrine' AND r -> 'gestes' = '["inviter_vitrine", "fermer_demande"]'::jsonb
    AND r -> 'creneau_groupe' = 'null'::jsonb AND NOT (r ->> 'a_la_minute')::boolean, 'avant la vitrine : ' || r::text);
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.demandes_creneau_personnalise (id, eleve_id, type_public, langue_code, fuseau_iana, jours, heure_locale, etat, created_at)
  VALUES (q, pg_temp.fam(), 'enfant', 'francais', 'Europe/Paris', ARRAY[1, 3, 5]::smallint[], 17, 'en_attente_quota', now() - interval '9 days');
  PERFORM set_config('session_replication_role', 'origin', true);
  r := pg_temp.detail(q);
  PERFORM pg_temp.verifier(r ->> 'source' = 'creneau_quota' AND r -> 'gestes' = '["inviter_vitrine", "fermer_demande"]'::jsonb
    AND r -> 'creneau_paris' -> 0 ->> 'heure' = '17', 'file du quota : ' || r::text);
  -- Une demande inconnue : NULL. La famille est refusee.
  PERFORM pg_temp.verifier(pg_temp.detail(gen_random_uuid()) IS NULL, 'inconnue : NULL');
  PERFORM pg_temp.etre_tuteur(g, pg_temp.foyer(e));
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT pg_temp.detail(%L)', d));
  PERFORM pg_temp.verifier(v_code = '42501', 'la famille est refusee : ' || v_code);
  -- Un agent masque : ni nom ni coordonnees, aucune trace de lecture.
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub', adm, 'app_metadata',
    jsonb_build_object('role', 'admin', 'agent_token_id', gen_random_uuid()))::text, true);
  n := (SELECT count(*) FROM public.audit_logs WHERE action = 'demande_creneau_contact_lu');
  BEGIN
    r := pg_temp.detail(d);
  EXCEPTION WHEN insufficient_privilege THEN
    r := jsonb_build_object('refuse', true);
  END;
  PERFORM pg_temp.verifier((r ? 'refuse') OR (r -> 'eleve' ->> 'prenom' IS NULL AND r -> 'famille' -> 'titulaire' ->> 'prenom' IS NULL
    AND r -> 'famille' -> 'titulaire' ->> 'courriel' IS NULL AND NOT (r -> 'famille' ->> 'contact_permis')::boolean),
    'agent masque : ' || r::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.audit_logs WHERE action = 'demande_creneau_contact_lu') = n,
    'agent masque : aucune lecture de coordonnees');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-demande-en-entier', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F. Le suivi de la famille : les douze colonnes d'avant a l'identique
DO $cas$ DECLARE adm uuid; e uuid; e2 uuid; e3 uuid; v_autre uuid; g uuid; d1 uuid; d2 uuid; d3 uuid; s jsonb; v_ecart integer;
  v_o1 uuid[]; v_o2 uuid[]; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  e := pg_temp.fam(); g := pg_temp.tuteur_de(e);
  e2 := pg_temp.fam('female', 'enfant_6_9', 'Soeur', pg_temp.foyer(e));
  e3 := pg_temp.fam('male', 'enfant_6_9', 'Frere', pg_temp.foyer(e));
  d1 := pg_temp.dem(e, ARRAY[1, 3, 5], 18, interval '3 hours');
  d2 := pg_temp.dem(e2, ARRAY[2, 4, 6], 10, interval '2 hours');
  d3 := pg_temp.dem(e3, ARRAY[1, 2, 3], 9, interval '1 hour');
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d2, gen_random_uuid()));
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', d3, 'La famille a choisi un autre creneau', gen_random_uuid()));
  PERFORM pg_temp.etre_tuteur(g, pg_temp.foyer(e));
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO v_ecart FROM (
    (SELECT demande_id, eleve_id, prenom, etape, motif, occurrences, fuseau_iana, personnalisee, enseignant, titre_public,
            debut_cours, peut_choisir_autre_creneau FROM public.suivi_demandes_horaires_foyer()
     EXCEPT ALL
     SELECT demande_id, eleve_id, prenom, etape, motif, occurrences, fuseau_iana, personnalisee, enseignant, titre_public,
            debut_cours, peut_choisir_autre_creneau FROM public.suivi_demandes_horaires_foyer_v2())
    UNION ALL
    (SELECT demande_id, eleve_id, prenom, etape, motif, occurrences, fuseau_iana, personnalisee, enseignant, titre_public,
            debut_cours, peut_choisir_autre_creneau FROM public.suivi_demandes_horaires_foyer_v2()
     EXCEPT ALL
     SELECT demande_id, eleve_id, prenom, etape, motif, occurrences, fuseau_iana, personnalisee, enseignant, titre_public,
            debut_cours, peut_choisir_autre_creneau FROM public.suivi_demandes_horaires_foyer())) x;
  SELECT array_agg(o.demande_id ORDER BY o.ordinality) INTO v_o1 FROM public.suivi_demandes_horaires_foyer() WITH ORDINALITY o;
  SELECT array_agg(o.demande_id ORDER BY o.ordinality) INTO v_o2 FROM public.suivi_demandes_horaires_foyer_v2() WITH ORDINALITY o;
  RESET ROLE;
  PERFORM pg_temp.verifier(v_ecart = 0, 'les douze colonnes d''avant, a l''identique (' || v_ecart || ' ecarts)');
  PERFORM pg_temp.verifier(v_o1 = v_o2 AND cardinality(v_o2) = 3, 'le meme ordre que la lecture d''avant : '
    || coalesce(v_o1::text, '-') || ' / ' || coalesce(v_o2::text, '-'));
  SELECT x INTO s FROM pg_temp.suivi(e2) x WHERE x ->> 'demande_id' = d2::text;
  PERFORM pg_temp.verifier((s ->> 'pris_en_charge')::boolean AND s -> 'contre_proposition' = 'null'::jsonb
    AND NOT (s ? 'prise_en_charge_par'), 'prise en charge, sans nom : ' || s::text);
  SELECT x INTO s FROM pg_temp.suivi(e) x WHERE x ->> 'demande_id' = d1::text;
  PERFORM pg_temp.verifier(NOT (s ->> 'pris_en_charge')::boolean AND s ->> 'prise_en_charge_le' IS NULL, 'pas encore prise : ' || s::text);
  SELECT x INTO s FROM pg_temp.suivi(e3) x WHERE x ->> 'demande_id' = d3::text;
  PERFORM pg_temp.verifier(s ->> 'etape' = 'close' AND s ->> 'fermeture_raison' = 'La famille a choisi un autre creneau'
    AND NOT (s ->> 'pris_en_charge')::boolean, 'fermee, avec la raison : ' || s::text);
  -- Une autre famille ne voit rien de celle-ci.
  v_autre := pg_temp.fam();
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(v_autre), pg_temp.foyer(v_autre));
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_temp.suivi(e)) AND NOT EXISTS (SELECT 1 FROM pg_temp.suivi(e2))
    AND NOT EXISTS (SELECT 1 FROM pg_temp.suivi(e3)),
    'une autre famille ne voit rien');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('F-suivi-famille', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== K. La mesure : la demande en entier sous 2 s avec 200 demandes vivantes et 400 candidats
DO $cas$ DECLARE adm uuid; i integer; d uuid; t0 timestamptz; ms numeric[] := '{}'; v_p text; BEGIN
  adm := pg_temp.admin();
  FOR i IN 1 .. 400 LOOP
    PERFORM pg_temp.cand((ARRAY['male', 'female'])[1 + i % 2], ARRAY['francais'],
      CASE i % 2 WHEN 0 THEN ARRAY['6_9', '10_13'] ELSE ARRAY['10_13', '14_17'] END,
      pg_temp.disp(ARRAY[1 + i % 7, 1 + (i + 2) % 7, 1 + (i + 4) % 7], '16:00', '20:00'));
  END LOOP;
  FOR i IN 1 .. 200 LOOP
    d := pg_temp.dem(pg_temp.fam((ARRAY['male', 'female'])[1 + i % 2], (ARRAY['enfant_6_9', 'enfant_10_13'])[1 + (i / 2) % 2]),
      CASE i % 3 WHEN 0 THEN ARRAY[1, 3, 5] WHEN 1 THEN ARRAY[2, 4, 6] ELSE ARRAY[1, 2, 3] END, 15 + i % 6);
  END LOOP;
  PERFORM pg_temp.detail(d);
  FOR i IN 1 .. 3 LOOP
    t0 := clock_timestamp(); PERFORM pg_temp.detail(d);
    ms := ms || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  v_p := 'demande en entier ms (3, tri) : ' || (SELECT string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM unnest(ms) x);
  RAISE NOTICE 'MESURE CY-S2 : %', v_p;
  PERFORM pg_temp.verifier((SELECT max(x) FROM unnest(ms) x) < 2000, 'la demande en entier depasse 2 s : ' || v_p);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('K-mesure', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

UPDATE public.app_config c SET value = o.value FROM pg_temp.minimum_origine o WHERE c.key = 'groupe.minimum_lancement';
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'cy_s2 : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_cy_s2 : un cas est rouge'; END IF;
END $fin$;
