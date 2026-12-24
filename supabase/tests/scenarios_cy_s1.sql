-- CY-S1 : scenarios des migrations 20261210207000 (fondations), 20261210207100 (lectures, capacite de la vitrine) et
-- 20261210207200 (gestes, notifications, tache horaire). Prenoms et noms FICTIFS ; aucun nom reel.
-- Chaque cas est une sous-transaction annulee.
--  0. installation : reglages valides, courriels, droits, catalogue.
--  A. une demande de cellule, de creneau publie et de classe, et une demande « aucun horaire ne convenait » : toutes dans la
--     file de la direction, les plus anciennes d'abord, curseur, compteurs ; la famille est refusee (42501).
--  B. les etats : prise en charge, contre-proposition (cellule) acceptee puis refusee, fermeture avec raison ; jamais effacee.
--  C. avant la vitrine : inviter_vitrine (notification vers la vitrine de l'enfant), fermer_demande.
--  D. le regroupement par creneau compatible : meme cellule ensemble, autre tranche a part, seuil, pret a ouvrir.
--  E. creer la classe avec les demandes : sans enseignant (attend son enseignant), avec enseignant.
--  F. la capacite de la vitrine : les places baissent avec les demandes, une cellule pleine disparait, dernieres places.
--  G. les notifications de la direction sans empilement : regroupee, seuil une fois, 48 h une fois, resume une fois.
--  H. les courriels : aucun pour les etapes de la demande, toujours pour l'affectation (temoin).
--  K. la mesure : 400 candidats, 200 demandes vivantes.
--  I, J, L, M (amendement 20261210207300) : deux courriels exactement, verrou de la derniere place, enseignant pose sur
--     une classe qui attend, file du quota.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans les migrations CY-S1.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- LOT1-A (13/12/2026) : le seuil est le seul reglage groupe.minimum_lancement (4 en production) ; ces cas eprouvent la
-- mecanique de CY-S1 a 2 demandes : on le regle a 2 ici (base jetable), et a 1 dans le cas I (une seule demande).
-- LOT 1-B (13/12/2026) : la valeur d'origine est gardee, puis remise a la fin (aucune fuite vers les scenarios suivants).
CREATE TEMP TABLE minimum_origine AS SELECT value FROM public.app_config WHERE key = 'groupe.minimum_lancement';
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'groupe.minimum_lancement';

-- Un candidat enseignant pret (etape verifications) : meme definition que scenarios_vt_stock.sql.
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

-- Une famille (tuteur titulaire, enfant avec photo) ; rend l'eleve. Le tuteur est le titulaire du foyer.
CREATE FUNCTION pg_temp.fam(p_genre text DEFAULT 'female', p_cohorte text DEFAULT 'enfant_6_9', p_prenom text DEFAULT 'Enfant')
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); e uuid; g uuid := pg_temp.mk_tuteur(f);
BEGIN
  e := pg_temp.mk_eleve(p_prenom, p_genre, 'minor', p_cohorte, 'francais', 'lecture_lente', f, true);
  PERFORM pg_temp.photo(e);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.households SET primary_guardian_id = g WHERE id = f;
  UPDATE auth.users SET email = 'tuteur-' || g::text || '@exemple.invalid' WHERE id = g;
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN e;
END $$;
CREATE FUNCTION pg_temp.tuteur_de(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT h.primary_guardian_id FROM public.profiles p JOIN public.households h ON h.id = p.household_id WHERE p.id = p_eleve $$;
CREATE FUNCTION pg_temp.foyer(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT p.household_id FROM public.profiles p WHERE p.id = p_eleve $$;

-- Une demande, DECLENCHEURS ACTIFS (comme une vraie famille), a l'heure de Paris ; p_age la vieillit.
CREATE FUNCTION pg_temp.dem(p_eleve uuid, p_jours integer[], p_heure integer, p_source text DEFAULT 'personnalisee',
  p_offre uuid DEFAULT NULL, p_groupe uuid DEFAULT NULL, p_age interval DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source,
                                                offre_id, groupe_souhaite_id, niveau_declare)
  VALUES (p_eleve, (SELECT CASE WHEN sp.cohorte = 'adulte_18_plus' THEN 'adulte' ELSE 'enfant' END
                      FROM public.student_profiles sp WHERE sp.profile_id = p_eleve),
          'francais', 'Europe/Paris', p_jours::smallint[],
          pg_catalog.array_fill(p_heure, ARRAY[pg_catalog.cardinality(p_jours)])::smallint[], p_source, p_offre, p_groupe,
          'lecture_lente')
  RETURNING id INTO v;
  IF p_age IS NOT NULL THEN
    PERFORM set_config('session_replication_role', 'replica', true);
    UPDATE public.demandes_horaires_famille SET created_at = pg_catalog.now() - p_age WHERE id = v;
    PERFORM set_config('session_replication_role', 'origin', true);
  END IF;
  RETURN v;
END $$;

-- Une demande « aucun horaire ne convenait » d'avant la vitrine (public.matching_requests).
CREATE FUNCTION pg_temp.avant(p_eleve uuid, p_age interval DEFAULT interval '7 days') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.matching_requests (id, kind, subject_profile_id, rule_key, rule_value, reason, requested_by, requester_role,
                                        created_at)
  VALUES (v, 'horaire_insatisfait', p_eleve, 'offre_horaire', '{"langue":"francais","cohorte":"enfant_6_9"}'::jsonb,
          'aucun horaire propose ne convient a ce foyer', pg_temp.tuteur_de(p_eleve), 'guardian', pg_catalog.now() - p_age);
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Appels comme le client (role authenticated, JWT deja pose).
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
CREATE FUNCTION pg_temp.file(p_etat text DEFAULT 'toutes', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50)
RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.q(pg_catalog.format('SELECT public.demandes_creneaux_direction(%L, %L, %s)', p_etat, p_curseur, p_taille)) $$;
CREATE FUNCTION pg_temp.ligne_de(p_file jsonb, p_id uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT l FROM pg_catalog.jsonb_array_elements(p_file -> 'lignes') l WHERE l ->> 'id' = p_id::text $$;
CREATE FUNCTION pg_temp.nb_notif(p_dest uuid, p_ev text) RETURNS integer LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n WHERE n.destinataire = p_dest AND n.evenement = p_ev $$;
CREATE FUNCTION pg_temp.redevenir_admin(p_admin uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_admin, 'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_admin::text, true);
END $$;
-- La carte interne de la cellule (jours, heure) pour un eleve (0 : absente).
CREATE FUNCTION pg_temp.cellule(p_eleve uuid, p_jours integer[], p_h integer) RETURNS jsonb LANGUAGE sql AS $$
  SELECT e.c FROM pg_catalog.jsonb_array_elements(
           private.vitrine_completer(private.vitrine_cartes(p_eleve, NULL, NULL), p_eleve, NULL, NULL) -> 'cartes') e(c)
   WHERE e.c ->> 'sorte' = 'cellule'
     AND ARRAY(SELECT (z ->> 'jour')::integer FROM pg_catalog.jsonb_array_elements(e.c -> 'source_creneaux') z ORDER BY 1) = p_jours
     AND (e.c -> 'source_creneaux' -> 0 ->> 'heure')::integer = p_h
   LIMIT 1 $$;

-- ===== 0. L'installation
DO $cas$ DECLARE v_code text; BEGIN
  -- LOT1-A : le doublon demandes_creneaux.seuil_ouverture est supprime ; le recreer est refuse (reglage inconnu).
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.app_config WHERE key = 'demandes_creneaux.seuil_ouverture')
    AND (SELECT value FROM public.app_config WHERE key = 'demandes_creneaux.alerte_heures') = '48'::jsonb
    AND (SELECT value FROM public.app_config WHERE key = 'demandes_creneaux.resume_heure') = '8'::jsonb, 'reglages semes');
  v_code := pg_temp.erreur_de('SELECT pg_temp.regler(''demandes_creneaux.seuil_ouverture'', ''0''::jsonb)');
  PERFORM pg_temp.verifier(v_code = '22023', 'seuil 0 refuse : ' || v_code);
  v_code := pg_temp.erreur_de('SELECT pg_temp.regler(''demandes_creneaux.resume_heure'', ''24''::jsonb)');
  PERFORM pg_temp.verifier(v_code = '22023', 'heure 24 refusee : ' || v_code);
  v_code := pg_temp.erreur_de('SELECT pg_temp.regler(''demandes_creneaux.inconnu'', ''1''::jsonb)');
  PERFORM pg_temp.verifier(v_code = '22023', 'reglage inconnu refuse : ' || v_code);
  PERFORM pg_temp.verifier(NOT private.notification_avec_courriel('demande_recue', 'foyer')
    AND NOT private.notification_avec_courriel('demande_close', NULL)
    AND NOT private.notification_avec_courriel('classe_validee', 'foyer')
    AND NOT private.notification_avec_courriel('creneaux_nouvelles_demandes', 'direction')
    AND NOT private.notification_avec_courriel('enseignant_affecte', 'foyer')
    AND NOT private.notification_avec_courriel('eleve_inscrit', 'foyer')
    AND NOT private.notification_avec_courriel('classe_creee', 'soi')
    AND private.notification_avec_courriel('premier_cours_demain', 'foyer')
    AND private.notification_avec_courriel('tout_est_pret', 'foyer'), 'courriels de la decision du 01/12');
  PERFORM pg_temp.verifier(
    NOT has_function_privilege('anon', 'public.demandes_creneaux_direction(text,text,integer)', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.demandes_creneaux_direction(text,text,integer)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.demandes_par_creneau_direction(text,integer)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.prendre_en_charge(uuid,uuid,text)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.repondre_contre_proposition(uuid,boolean,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.cy_vivantes(text,text,text,text)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.cy_tache_horaire()', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.cy_notifier_direction(text,jsonb,text)', 'EXECUTE'), 'droits');
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.gestes_catalogue WHERE lot = 'CY-S1') = 7, 'catalogue : 7 lignes');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('0-installation', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A. Toutes les sources dans la file ; ordre, curseur, compteurs ; la famille refusee
DO $cas$ DECLARE adm uuid; e1 uuid; e2 uuid; e3 uuid; e4 uuid; d1 uuid; d2 uuid; d3 uuid; m4 uuid; o uuid; c uuid; t uuid;
  r jsonb; r2 jsonb; l jsonb; v_code text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  o := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[2, 4, 6], 17);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  c := pg_temp.mk_classe('Ouverte', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2, 4, 6], ARRAY[19, 19, 19], 'Europe/Paris', 5, t);
  e1 := pg_temp.fam(); e2 := pg_temp.fam(); e3 := pg_temp.fam(); e4 := pg_temp.fam();
  d1 := pg_temp.dem(e1, ARRAY[1, 3, 5], 18, 'personnalisee', NULL, NULL, interval '3 days');
  d2 := pg_temp.dem(e2, ARRAY[2, 4, 6], 17, 'offre', o, NULL, interval '2 days');
  d3 := pg_temp.dem(e3, ARRAY[2, 4, 6], 19, 'classe', NULL, c, interval '1 day');
  m4 := pg_temp.avant(e4, interval '8 days');
  r := pg_temp.file('toutes');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'lignes') = 4, 'quatre lignes : ' || r::text);
  PERFORM pg_temp.verifier(r -> 'lignes' -> 0 ->> 'id' = m4::text AND r -> 'lignes' -> 1 ->> 'id' = d1::text
    AND r -> 'lignes' -> 2 ->> 'id' = d2::text AND r -> 'lignes' -> 3 ->> 'id' = d3::text, 'les plus anciennes d''abord');
  l := pg_temp.ligne_de(r, d1);
  PERFORM pg_temp.verifier(l ->> 'source' = 'personnalisee' AND l ->> 'source_mots' = 'Une place de la vitrine'
    AND l ->> 'etat' = 'a_traiter' AND l -> 'eleve' ->> 'prenom' = 'Enfant' AND l -> 'famille' -> 'titulaire' ->> 'prenom' = 'Tuteur'
    AND l -> 'public' ->> 'cote' = 'filles' AND l -> 'public' ->> 'tranche' = 'enfant_6_9' AND l ->> 'langue' = 'francais'
    AND l -> 'creneau_paris' -> 0 ->> 'heure' = '18' AND (l ->> 'enseignants_disponibles')::integer = 1
    AND (l ->> 'places_restantes')::integer = 4 AND (l ->> 'attente_minutes')::integer >= 3 * 24 * 60
    AND l -> 'gestes' ? 'prendre_en_charge', 'ligne d''une cellule : ' || l::text);
  PERFORM pg_temp.verifier(pg_temp.ligne_de(r, d2) ->> 'source' = 'offre' AND pg_temp.ligne_de(r, d3) ->> 'source' = 'classe'
    AND pg_temp.ligne_de(r, d3) -> 'classe' ->> 'id' = c::text AND pg_temp.ligne_de(r, d3) -> 'gestes' ? 'placer_choix_classe',
    'creneau publie et classe : ' || r::text);
  l := pg_temp.ligne_de(r, m4);
  PERFORM pg_temp.verifier(l ->> 'origine' = 'avant_vitrine' AND l ->> 'source_mots' = 'Aucun horaire ne convenait, avant la vitrine'
    AND l ->> 'raison' = 'aucun horaire propose ne convient a ce foyer' AND l ->> 'etat' = 'a_traiter'
    AND (l ->> 'attente_depassee')::boolean AND l -> 'gestes' = '["inviter_vitrine", "fermer_demande"]'::jsonb,
    'ligne d''avant la vitrine : ' || l::text);
  PERFORM pg_temp.verifier((r -> 'compteurs' ->> 'a_traiter')::integer = 4 AND (r -> 'compteurs' ->> 'avant_vitrine')::integer = 1
    AND (r -> 'compteurs' ->> 'attente_depassee')::integer = 2, 'compteurs (8 j et 3 j ; 2 j pile ne depasse pas) : ' || (r -> 'compteurs')::text);
  -- Curseur : deux par page.
  r := pg_temp.file('a_traiter', NULL, 2);
  PERFORM pg_temp.verifier(NOT (r -> 'page' ->> 'fin')::boolean AND pg_catalog.jsonb_array_length(r -> 'lignes') = 2, 'page 1 : ' || r::text);
  r2 := pg_temp.file('a_traiter', r -> 'page' ->> 'curseur_suivant', 2);
  PERFORM pg_temp.verifier((r2 -> 'page' ->> 'fin')::boolean AND r2 -> 'lignes' -> 0 ->> 'id' = d2::text
    AND r2 -> 'lignes' -> 1 ->> 'id' = d3::text, 'page 2 : ' || r2::text);
  v_code := pg_temp.erreur_de('SELECT pg_temp.file(''inconnu'')');
  PERFORM pg_temp.verifier(v_code = '22023', 'etat inconnu : ' || v_code);
  -- La famille ne lit pas la file de la direction.
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(e1), pg_temp.foyer(e1));
  v_code := pg_temp.erreur_de('SELECT pg_temp.file(''toutes'')');
  PERFORM pg_temp.verifier(v_code = '42501', 'la famille est refusee (file) : ' || v_code);
  v_code := pg_temp.erreur_de('SELECT pg_temp.q(''SELECT public.demandes_par_creneau_direction(NULL, 50)'')');
  PERFORM pg_temp.verifier(v_code = '42501', 'la famille est refusee (par creneau) : ' || v_code);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A-toutes-sources', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. Les etats : prise en charge, contre-proposition acceptee puis refusee, fermeture
DO $cas$ DECLARE adm uuid; e uuid; d uuid; g uuid; k uuid := gen_random_uuid(); r jsonb; l jsonb; n integer; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  e := pg_temp.fam(); g := pg_temp.tuteur_de(e);
  d := pg_temp.dem(e, ARRAY[1, 3, 5], 18);
  n := (SELECT count(*) FROM public.demandes_horaires_famille);
  -- Prise en charge, rejouable.
  r := pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d, k));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'prise en charge : ' || r::text);
  r := pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d, k));
  PERFORM pg_temp.verifier((r ->> 'rejoue')::boolean, 'meme cle : rejoue : ' || r::text);
  r := pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d, gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_fait' AND r -> 'donnees' -> 'pris_en_charge' -> 'par' ->> 'id' = adm::text,
    'deja prise : deja_fait : ' || r::text);
  l := pg_temp.ligne_de(pg_temp.file('toutes'), d);
  PERFORM pg_temp.verifier(l ->> 'etat' = 'prise_en_charge' AND l -> 'pris_en_charge' -> 'par' ->> 'id' = adm::text, 'etat prise : ' || l::text);
  PERFORM pg_temp.verifier(pg_temp.nb_notif(g, 'demande_prise_en_charge') = 1, 'la famille est prevenue de la prise en charge');
  -- Contre-proposition d'une cellule reelle, refusee si identique ou sans enseignant.
  r := pg_temp.q(pg_catalog.format('SELECT public.contre_proposer(%L, %L, %L, %L)', d,
         '{"jours":[1,3,5],"heure":18,"fuseau":"Europe/Paris"}', 'meme creneau', gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'creneau_identique', 'creneau identique : ' || r::text);
  r := pg_temp.q(pg_catalog.format('SELECT public.contre_proposer(%L, %L, %L, %L)', d,
         '{"jours":[1,3,5],"heure":23,"fuseau":"Europe/Paris"}', 'trop tard', gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'aucun_enseignant', 'sans enseignant : ' || r::text);
  r := pg_temp.q(pg_catalog.format('SELECT public.contre_proposer(%L, %L, %L, %L)', d,
         '{"jours":[2,4,6],"heure":17,"fuseau":"Europe/Paris"}', 'une place reelle plus tot', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r -> 'donnees' -> 'contre_proposition' ->> 'sorte' = 'cellule', 'contre-proposition : ' || r::text);
  PERFORM pg_temp.verifier(pg_temp.ligne_de(pg_temp.file('contre_proposee'), d) ->> 'etat' = 'contre_proposee', 'etat contre_proposee');
  PERFORM pg_temp.verifier(pg_temp.nb_notif(g, 'creneau_contre_propose') = 1, 'la famille recoit la contre-proposition');
  -- La famille accepte : le creneau de la demande devient celui propose ; la direction est prevenue.
  PERFORM pg_temp.etre_tuteur(g, pg_temp.foyer(e));
  r := pg_temp.q(pg_catalog.format('SELECT public.repondre_contre_proposition(%L, true, %L)', d, k));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'acceptee : ' || r::text);
  PERFORM pg_temp.verifier((SELECT jours = ARRAY[2,4,6]::smallint[] AND heures_locales = ARRAY[17,17,17]::smallint[]
                              AND contre_proposition_reponse = 'acceptee' AND etat = 'envoyee'
                              FROM public.demandes_horaires_famille WHERE id = d), 'le creneau propose est pris');
  r := pg_temp.q(pg_catalog.format('SELECT public.repondre_contre_proposition(%L, false, %L)', d, gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'deja_repondu', 'une seule reponse : ' || r::text);
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_reponse_famille') = 1, 'la direction sait que la famille a accepte');
  PERFORM pg_temp.redevenir_admin(adm);
  PERFORM pg_temp.verifier(pg_temp.ligne_de(pg_temp.file('toutes'), d) ->> 'etat' = 'prise_en_charge', 'retour a prise en charge');
  -- Une seconde contre-proposition, refusee.
  r := pg_temp.q(pg_catalog.format('SELECT public.contre_proposer(%L, %L, %L, %L)', d,
         '{"jours":[1,3,5],"heure":10}', 'le matin', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'seconde contre-proposition : ' || r::text);
  PERFORM pg_temp.etre_tuteur(g, pg_temp.foyer(e));
  r := pg_temp.q(pg_catalog.format('SELECT public.repondre_contre_proposition(%L, false, %L)', d, gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT contre_proposition_reponse = 'refusee' AND jours = ARRAY[2,4,6]::smallint[]
                              FROM public.demandes_horaires_famille WHERE id = d), 'refusee : creneau inchange : ' || r::text);
  -- Un etranger ne repond pas.
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(pg_temp.fam()), gen_random_uuid());
  PERFORM pg_temp.verifier(pg_temp.erreur_de(pg_catalog.format(
    'SELECT pg_temp.q(%L)', pg_catalog.format('SELECT public.repondre_contre_proposition(%L, true, %L)', d, gen_random_uuid()))) = '42501',
    'un etranger est refuse');
  -- Fermer : motif obligatoire, raison lue par la famille, jamais effacee.
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', d, '', gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'motif_requis', 'motif requis : ' || r::text);
  r := pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', d, 'Aucune enseignante pour ce public cette annee', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'fermee : ' || r::text);
  l := pg_temp.ligne_de(pg_temp.file('fermee'), d);
  PERFORM pg_temp.verifier(l ->> 'etat' = 'fermee' AND l -> 'fermeture' ->> 'raison' = 'Aucune enseignante pour ce public cette annee'
    AND l -> 'fermeture' ->> 'qui' = 'direction' AND l -> 'fermeture' ->> 'motif' = 'refus_direction', 'ligne fermee : ' || l::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM public.notifications WHERE destinataire = g AND evenement = 'demande_close'
                             AND params ->> 'raison' = 'Aucune enseignante pour ce public cette annee'), 'la famille lit la raison');
  r := pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d, gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_deja_traitee', 'fermee : plus de geste : ' || r::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.demandes_horaires_famille) = n, 'aucune demande effacee');
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.ge_journal WHERE cible_id = d AND issue = 'fait') >= 5, 'journal des gestes');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-etats', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. Avant la vitrine : inviter, fermer
DO $cas$ DECLARE adm uuid; e1 uuid; e2 uuid; m1 uuid; m2 uuid; r jsonb; n jsonb; BEGIN
  adm := pg_temp.admin();
  e1 := pg_temp.fam('female', 'enfant_6_9', 'Amina'); e2 := pg_temp.fam();
  m1 := pg_temp.avant(e1); m2 := pg_temp.avant(e2);
  -- LOT 3B (14/12/2026) : l'invitation ne part que si l'enfant a un creneau ouvert ; une classe de sa categorie en donne un.
  PERFORM pg_temp.membre(pg_temp.classe_c(18, 0), pg_temp.mk_eleve('Voisine', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente'));
  r := pg_temp.q(pg_catalog.format('SELECT public.inviter_vitrine(%L, %L, %L)', m1, 'Les places de la vitrine sont ouvertes', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'invitee : ' || r::text);
  SELECT to_jsonb(x) INTO n FROM public.notifications x WHERE x.destinataire = pg_temp.tuteur_de(e1) AND x.evenement = 'places_disponibles';
  PERFORM pg_temp.verifier(n ->> 'destination' = '/tuteur/parcours/' || e1::text AND n -> 'params' ->> 'prenom' = 'Amina',
    'notification vers la vitrine de l''enfant : ' || coalesce(n::text, 'aucune'));
  PERFORM pg_temp.verifier((SELECT status = 'approved' AND decided_by = adm FROM public.matching_requests WHERE id = m1), 'traitee');
  r := pg_temp.q(pg_catalog.format('SELECT public.inviter_vitrine(%L, %L, %L)', m1, 'encore', gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_deja_traitee', 'deja traitee : ' || r::text);
  r := pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', m2, 'Famille injoignable depuis un mois', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT status = 'rejected' FROM public.matching_requests WHERE id = m2), 'fermee : ' || r::text);
  r := pg_temp.file('toutes');
  PERFORM pg_temp.verifier(pg_temp.ligne_de(r, m1) -> 'fermeture' ->> 'motif' = 'invitee_vitrine'
    AND pg_temp.ligne_de(r, m2) -> 'fermeture' ->> 'motif' = 'refus_direction'
    AND (r -> 'compteurs' ->> 'avant_vitrine')::integer = 0, 'deux lignes traitees, jamais effacees : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-avant-vitrine', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. Par creneau compatible
DO $cas$ DECLARE adm uuid; d1 uuid; d2 uuid; d3 uuid; r jsonb; g jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  d1 := pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18, 'personnalisee', NULL, NULL, interval '2 hours');
  d2 := pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18, 'personnalisee', NULL, NULL, interval '1 hour');
  d3 := pg_temp.dem(pg_temp.fam('female', 'enfant_10_13'), ARRAY[1, 3, 5], 18);
  r := pg_temp.q('SELECT public.demandes_par_creneau_direction(NULL, 50)');
  PERFORM pg_temp.verifier((r ->> 'total_groupes')::integer = 2, 'deux creneaux compatibles (tranches differentes) : ' || r::text);
  g := r -> 'groupes' -> 0;
  PERFORM pg_temp.verifier((g ->> 'nb_demandes')::integer = 2 AND (g ->> 'seuil')::integer = 2 AND (g ->> 'pret_a_ouvrir')::boolean
    AND (g ->> 'enseignants_possibles')::integer = 1 AND (g ->> 'places_restantes')::integer = 3 AND g ->> 'tranche' = 'enfant_6_9'
    AND g -> 'demandes' -> 0 ->> 'id' = d1::text, 'le creneau pret a ouvrir d''abord : ' || g::text);
  g := r -> 'groupes' -> 1;
  PERFORM pg_temp.verifier((g ->> 'nb_demandes')::integer = 1 AND NOT (g ->> 'pret_a_ouvrir')::boolean AND g ->> 'tranche' = 'enfant_10_13'
    AND (g ->> 'enseignants_possibles')::integer = 0, 'l''autre tranche a part, sans enseignant : ' || g::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-par-creneau', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. Creer la classe avec les demandes
DO $cas$ DECLARE adm uuid; e1 uuid; e2 uuid; e3 uuid; d1 uuid; d2 uuid; d3 uuid; t uuid; r jsonb; c uuid; BEGIN
  adm := pg_temp.admin();
  e1 := pg_temp.fam(); e2 := pg_temp.fam(); e3 := pg_temp.fam('female', 'enfant_10_13');
  d1 := pg_temp.dem(e1, ARRAY[1, 3, 5], 18); d2 := pg_temp.dem(e2, ARRAY[1, 3, 5], 18); d3 := pg_temp.dem(e3, ARRAY[1, 3, 5], 18);
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, NULL, NULL, %L, %L)',
         ARRAY[d1, d3], 'deux tranches', gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'creneaux_differents', 'deux creneaux differents refuses : ' || r::text);
  -- Sans enseignant : la classe attend son enseignant, les eleves y sont, les demandes sont placees.
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, NULL, %L, %L, %L)',
         ARRAY[d1, d2], 'Classe Fixture', 'deux familles du meme creneau', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'attend_enseignant')::boolean, 'sans enseignant : ' || r::text);
  c := (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.verifier((SELECT etat = 'en_attente_enseignant' AND teacher_id IS NULL AND seuil_max = 5 FROM public.groupes WHERE id = c)
    AND (SELECT count(*) FROM public.groupe_membres WHERE groupe_id = c AND left_at IS NULL) = 2
    AND (SELECT count(*) FROM public.groupe_creneaux WHERE groupe_id = c) = 3
    AND (SELECT bool_and(etat = 'classe_validee' AND groupe_id = c) FROM public.demandes_horaires_famille WHERE id IN (d1, d2)),
    'classe en attente, eleves places, demandes placees');
  PERFORM pg_temp.verifier(pg_temp.ligne_de(pg_temp.file('placee'), d1) ->> 'etat' = 'placee', 'placee dans la file');
  PERFORM pg_temp.verifier(pg_temp.nb_notif(pg_temp.tuteur_de(e1), 'classe_validee') = 1, 'la famille est prevenue');
  -- Avec une enseignante : la classe est active, la demande passe a enseignant_affecte.
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  PERFORM pg_temp.mk_dispo(t, ARRAY[1, 3, 5], ARRAY[18, 18, 18]);
  UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'groupe.minimum_lancement'; -- une seule demande
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, %L, NULL, %L, %L)',
         ARRAY[d3], t, 'une classe 10-13 avec son enseignante', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'avec enseignante : ' || r::text);
  c := (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.verifier((SELECT etat = 'active' AND teacher_id = t FROM public.groupes WHERE id = c)
    AND (SELECT etat = 'enseignant_affecte' AND groupe_id = c FROM public.demandes_horaires_famille WHERE id = d3),
    'classe active, enseignant affecte');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-creer-classe', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F. La capacite de la vitrine
DO $cas$ DECLARE adm uuid; e uuid; i integer; k jsonb; r jsonb; BEGIN
  adm := pg_temp.admin();
  -- Une seule candidate, lundi, mercredi et vendredi de 18 h a 19 h : une cellule [1,3,5] a 18 h, 1 enseignante, 5 places.
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 3, 5], '18:00', '19:00'));
  e := pg_temp.fam();
  k := pg_temp.cellule(e, ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 1 AND (k ->> 'places_restantes')::integer = 5
    AND NOT (k ->> 'dernieres_places')::boolean, 'cinq places : ' || coalesce(k::text, 'absente'));
  -- Une demande d'un garcon ou d'une autre tranche ne prend pas la place d'une fillette de 6-9 ans.
  PERFORM pg_temp.dem(pg_temp.fam('female', 'enfant_10_13'), ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.verifier((pg_temp.cellule(e, ARRAY[1, 3, 5], 18) ->> 'places_restantes')::integer = 5, 'autre tranche : sans effet');
  FOR i IN 1 .. 4 LOOP
    PERFORM pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18);
  END LOOP;
  k := pg_temp.cellule(e, ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.verifier((k ->> 'places_restantes')::integer = 1 AND (k ->> 'demandes_vivantes')::integer = 4
    AND (k ->> 'dernieres_places')::boolean, 'derniere place : ' || coalesce(k::text, 'absente'));
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(e), pg_temp.foyer(e));
  r := pg_temp.vitrine(e, NULL, NULL, 24);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c
                                    WHERE (c ->> 'dernieres_places')::boolean), 'la carte publique dit dernieres places : ' || r::text);
  -- Sa propre demande n'est pas comptee : la famille garde sa place.
  PERFORM pg_temp.redevenir_admin(adm);
  PERFORM pg_temp.dem(e, ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.verifier((pg_temp.cellule(e, ARRAY[1, 3, 5], 18) ->> 'places_restantes')::integer = 1, 'sa demande ne compte pas pour elle');
  -- Une cinquieme famille : la cellule est pleine pour une sixieme, elle sort de la vitrine.
  PERFORM pg_temp.verifier(pg_temp.cellule(pg_temp.fam(), ARRAY[1, 3, 5], 18) IS NULL, 'cellule pleine : absente');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('F-capacite', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== G. Les notifications de la direction, sans empilement
DO $cas$ DECLARE adm uuid; d1 uuid; d2 uuid; d3 uuid; d4 uuid; n integer; BEGIN
  adm := pg_temp.admin();
  d1 := pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_nouvelles_demandes') = 1
    AND pg_temp.nb_notif(adm, 'demande_horaire_recue') = 0, 'une notification regroupee, plus une par demande');
  PERFORM pg_temp.verifier((SELECT destination FROM public.notifications WHERE destinataire = adm AND evenement = 'creneaux_nouvelles_demandes')
    = '/admin/operations/demandes-creneaux/' || d1::text,
    'vers la demande elle-meme (RESTES-CL R-07a : une seule demande, la notification poussee l''ouvre ; regroupee, la page)');
  d2 := pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18);
  d3 := pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_nouvelles_demandes') = 1
    AND (SELECT (params ->> 'nb')::integer FROM public.notifications WHERE destinataire = adm AND evenement = 'creneaux_nouvelles_demandes') = 3,
    'trois demandes : une notification, nb = 3');
  -- Seuil : une seule alerte pour le creneau, meme a trois demandes.
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_classe_peut_ouvrir') = 1, 'la classe peut ouvrir : une fois');
  -- Lue, la suivante en ouvre une autre.
  UPDATE public.notifications SET lu_le = now() WHERE destinataire = adm AND evenement = 'creneaux_nouvelles_demandes';
  d4 := pg_temp.dem(pg_temp.fam(), ARRAY[2, 4, 6], 18);
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_nouvelles_demandes') = 2, 'apres lecture : une nouvelle');
  -- Le creneau repasse sous le seuil (deux fermees), puis le reatteint : une seconde alerte.
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', d1, 'doublon de la famille', gen_random_uuid()));
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', d2, 'doublon de la famille', gen_random_uuid()));
  PERFORM pg_temp.verifier(NOT (SELECT actif FROM private.cy_seuils LIMIT 1), 'sous le seuil : rearmee');
  PERFORM pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_classe_peut_ouvrir') = 2, 'seuil reatteint : seconde alerte');
  -- 48 heures : une alerte par demande, une seule fois.
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.demandes_horaires_famille SET created_at = now() - interval '50 hours' WHERE id = d3;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM private.cy_tache_horaire();
  PERFORM private.cy_tache_horaire();
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_demande_attend') = 1, 'attend depuis 48 h : une fois');
  -- Resume du matin : a l'heure reglee (celle de maintenant, a Paris), une fois par jour.
  PERFORM pg_temp.regler('demandes_creneaux.resume_heure', to_jsonb(extract(hour FROM now() AT TIME ZONE 'Europe/Paris')::integer));
  PERFORM private.cy_tache_horaire();
  PERFORM private.cy_tache_horaire();
  PERFORM pg_temp.verifier(pg_temp.nb_notif(adm, 'creneaux_resume_matin') = 1
    AND (SELECT (params ->> 'a_traiter')::integer FROM public.notifications WHERE destinataire = adm AND evenement = 'creneaux_resume_matin') = 3,
    'resume du matin : une fois, 3 a traiter');
  -- Aucune notification de la direction n'a de courriel.
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.courriels_sortants WHERE destinataire_profil = adm), 'direction : aucun courriel');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('G-notifications-direction', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== H. Les courriels de la famille : aucun pour les etapes de la demande ; l'affectation garde le sien (temoin)
DO $cas$ DECLARE adm uuid; e uuid; g uuid; d uuid; m uuid; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  e := pg_temp.fam(); g := pg_temp.tuteur_de(e);
  d := pg_temp.dem(e, ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d, gen_random_uuid()));
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.contre_proposer(%L, %L, %L, %L)', d, '{"jours":[2,4,6],"heure":17}', 'plus tot', gen_random_uuid()));
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', d, 'La famille a trouve ailleurs', gen_random_uuid()));
  m := pg_temp.avant(pg_temp.fam());
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.inviter_vitrine(%L, %L, %L)', m, 'places ouvertes', gen_random_uuid()));
  PERFORM pg_temp.verifier(pg_temp.nb_notif(g, 'demande_recue') = 1 AND pg_temp.nb_notif(g, 'demande_close') = 1,
    'la famille a ses notifications dans l''application');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.courriels_sortants s
                                        WHERE s.modele IN ('demande_recue', 'demande_close', 'classe_validee', 'demande_prise_en_charge',
                                                           'creneau_contre_propose', 'places_disponibles')),
    'aucun courriel pour les etapes de la demande');
  -- Temoin : l'affectation (tout est pret, avec la date) part toujours par courriel.
  INSERT INTO public.notifications (destinataire, evenement, params, destination)
  VALUES (g, 'tout_est_pret', '{"portee":"foyer","prochaine_local":"2027-01-04T18:00:00","fuseau":"Europe/Paris"}'::jsonb, '/tuteur/demandes');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM public.courriels_sortants s WHERE s.modele = 'tout_est_pret' AND s.destinataire_profil = g),
    'temoin : le courriel de l''affectation part');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('H-courriels', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== K. La mesure : 400 candidats, 200 demandes vivantes
DO $cas$ DECLARE adm uuid; e uuid; i integer; r jsonb; t0 timestamptz; ms_v numeric[] := '{}'; ms_f numeric[] := '{}';
  ms_g numeric[] := '{}'; v_p text; BEGIN
  adm := pg_temp.admin();
  FOR i IN 1 .. 400 LOOP
    PERFORM pg_temp.cand((ARRAY['male', 'female'])[1 + i % 2],
      CASE i % 5 WHEN 0 THEN ARRAY['francais'] WHEN 1 THEN ARRAY['english'] WHEN 2 THEN ARRAY['francais', 'english'] WHEN 3 THEN ARRAY['ar', 'francais'] ELSE ARRAY['poular'] END,
      CASE i % 4 WHEN 0 THEN ARRAY['6_9', '10_13'] WHEN 1 THEN ARRAY['10_13', '14_17'] WHEN 2 THEN ARRAY['6_9'] ELSE ARRAY['adultes', '6_9'] END,
      CASE i % 3
        WHEN 0 THEN pg_temp.disp(ARRAY[1, 2, 3, 4, 5, 6, 7], '08:00', '22:00')
        WHEN 1 THEN pg_temp.disp(ARRAY[1, 2, 3, 4, 5], '17:00', '22:00') || pg_temp.disp(ARRAY[6, 7], '09:00', '13:00')
        ELSE pg_temp.disp(ARRAY[1 + i % 7, 1 + (i + 2) % 7, 1 + (i + 4) % 7, 1 + (i + 5) % 7], '16:00', '20:00') END,
      (ARRAY['Europe/Paris', 'Africa/Dakar', 'Europe/London', 'Africa/Casablanca'])[1 + (i / 7) % 4]);
  END LOOP;
  FOR i IN 1 .. 200 LOOP
    PERFORM pg_temp.dem(pg_temp.fam((ARRAY['male', 'female'])[1 + i % 2], (ARRAY['enfant_6_9', 'enfant_10_13'])[1 + (i / 2) % 2]),
      CASE i % 3 WHEN 0 THEN ARRAY[1, 3, 5] WHEN 1 THEN ARRAY[2, 4, 6] ELSE ARRAY[1, 2, 3] END, 15 + i % 6);
  END LOOP;
  PERFORM pg_temp.avant(pg_temp.fam());
  e := pg_temp.fam();
  -- Six cents personnes viennent d'etre ecrites dans cette transaction : sans statistiques, la base les croit absentes et
  -- compile chaque lecture (30 fois plus lent). En service, la base les tient elle-meme a jour.
  ANALYZE;
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(e), pg_temp.foyer(e));
  PERFORM pg_temp.vitrine(e, NULL, NULL, 24);
  FOR i IN 1 .. 5 LOOP
    t0 := clock_timestamp(); PERFORM pg_temp.vitrine(e, NULL, NULL, 24);
    ms_v := ms_v || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  PERFORM pg_temp.redevenir_admin(adm);
  FOR i IN 1 .. 3 LOOP
    t0 := clock_timestamp(); r := pg_temp.file('vivantes', NULL, 50);
    ms_f := ms_f || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
    t0 := clock_timestamp(); PERFORM pg_temp.q('SELECT public.demandes_par_creneau_direction(NULL, 50)');
    ms_g := ms_g || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  v_p := 'vitrine ms (5, tri) : ' || (SELECT string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM unnest(ms_v) x)
      || ' ; file 50 lignes ms : ' || (SELECT string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM unnest(ms_f) x)
      || ' ; par creneau ms : ' || (SELECT string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM unnest(ms_g) x)
      || ' ; vivantes ' || (r -> 'compteurs' ->> 'vivantes');
  RAISE NOTICE 'MESURE CY-S1 : %', v_p;
  PERFORM pg_temp.verifier((r -> 'compteurs' ->> 'vivantes')::integer = 201 AND jsonb_array_length(r -> 'lignes') = 50, 'volume : ' || v_p);
  -- La valeur du milieu : une seule mesure lente dit la machine partagee, pas la fonction (rouge a tort le 22/12/2026).
  PERFORM pg_temp.verifier((SELECT x FROM unnest(ms_v) x ORDER BY x OFFSET 2 LIMIT 1) < 1000, 'la vitrine depasse 1 s : ' || v_p);
  PERFORM pg_temp.verifier((SELECT max(x) FROM unnest(ms_f) x) < 2000 AND (SELECT max(x) FROM unnest(ms_g) x) < 2000,
    'une lecture de la direction depasse 2 s : ' || v_p);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('K-mesure', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== I. (amendement) Exactement deux courriels pour la famille : l'affectation (tout_est_pret) et la veille du premier cours
DO $cas$ DECLARE adm uuid; e uuid; g uuid; d uuid; t uuid; c uuid; r jsonb; n integer; BEGIN
  UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'groupe.minimum_lancement';
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  e := pg_temp.fam(); g := pg_temp.tuteur_de(e);
  d := pg_temp.dem(e, ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.q(pg_catalog.format('SELECT public.prendre_en_charge(%L, %L)', d, gen_random_uuid()));
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  PERFORM pg_temp.mk_dispo(t, ARRAY[1, 3, 5], ARRAY[18, 18, 18]);
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, %L, NULL, %L, %L)',
         ARRAY[d], t, 'classe avec son enseignante', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'classe creee : ' || r::text);
  c := (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  -- SCENARIOS-ROUGES (11/12/2026) : le declencheur de 0055 materialise les seances de la classe (lundi, mercredi,
  -- vendredi a 18 h, Paris) des sa creation ; rejoue un vendredi apres-midi, la premiere tombait dans les 24 heures
  -- et le rappel partait « trois jours avant ». Le cas pose lui-meme ses seances : les seances materialisees sont
  -- retirees (deleted_at), annule a la fin du cas.
  UPDATE public.sessions SET deleted_at = now() WHERE groupe_id = c AND deleted_at IS NULL;
  -- Premiere seance dans trois jours : l'affectation part (tout_est_pret), pas encore le rappel.
  PERFORM pg_temp.mk_session(c, t, now() + interval '3 days');
  PERFORM private.suivi_attente_notifier_pret(c);
  n := private.cy_rappel_premier_cours();
  PERFORM pg_temp.verifier(n = 0, 'trois jours avant : pas de rappel (' || n || ')');
  -- Une seance demain : le rappel part une fois, meme si la tache tourne deux fois.
  PERFORM pg_temp.mk_session(c, t, now() + interval '20 hours');
  n := private.cy_rappel_premier_cours();
  PERFORM pg_temp.verifier(n = 1 AND private.cy_rappel_premier_cours() = 0, 'veille : un rappel, une seule fois (' || n || ')');
  PERFORM pg_temp.verifier((SELECT destination FROM public.notifications WHERE destinataire = g AND evenement = 'premier_cours_demain')
    = '/tuteur/classes/' || c::text, 'le rappel ouvre la classe');
  PERFORM pg_temp.verifier((SELECT array_agg(s.modele ORDER BY s.modele) FROM public.courriels_sortants s WHERE s.destinataire_profil = g)
    = ARRAY['premier_cours_demain', 'tout_est_pret'],
    'exactement deux courriels pour la famille : ' || coalesce((SELECT string_agg(s.modele, ', ') FROM public.courriels_sortants s
                                                                WHERE s.destinataire_profil = g), 'aucun'));
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.notifications WHERE destinataire = g) >= 4,
    'les autres etapes restent dans l''application');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('I-deux-courriels', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== J. (amendement) La derniere place : verrou par carte, la seconde famille recoit carte_perimee
-- (deux vraies sessions simultanees : supabase/tests/concurrence_cy_s1.sh)
DO $cas$ DECLARE adm uuid; ea uuid; eb uuid; i integer; k text; r jsonb; v_cle bigint; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1, 3, 5], '18:00', '19:00'));
  FOR i IN 1 .. 4 LOOP
    PERFORM pg_temp.dem(pg_temp.fam(), ARRAY[1, 3, 5], 18);
  END LOOP;
  ea := pg_temp.fam(); eb := pg_temp.fam();
  k := pg_temp.cellule(ea, ARRAY[1, 3, 5], 18) ->> 'jeton';
  PERFORM pg_temp.verifier(k IS NOT NULL AND (pg_temp.cellule(ea, ARRAY[1, 3, 5], 18) ->> 'places_restantes')::integer = 1,
    'une derniere place');
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(ea), pg_temp.foyer(ea));
  r := pg_temp.choisir(ea, k);
  PERFORM pg_temp.verifier(r ->> 'code' = 'demande_envoyee', 'A prend la derniere place : ' || r::text);
  v_cle := pg_catalog.hashtextextended('vitrine:carte:' || k, 0);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.pg_locks l
                                    WHERE l.locktype = 'advisory' AND l.pid = pg_catalog.pg_backend_pid() AND l.granted
                                      AND l.classid = ((v_cle >> 32) & 4294967295)::oid AND l.objid = (v_cle & 4294967295)::oid),
    'le verrou de la carte est tenu jusqu''a la fin de la transaction');
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(eb), pg_temp.foyer(eb));
  r := pg_temp.choisir(eb, k);
  PERFORM pg_temp.verifier(r ->> 'code' = 'carte_perimee', 'B recoit carte_perimee : ' || r::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille WHERE eleve_id = eb), 'aucune demande pour B');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('J-derniere-place', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== L. (amendement) Un enseignant pose sur une classe qui attend occupe ce creneau
DO $cas$ DECLARE adm uuid; e uuid; t uuid; c uuid; BEGIN
  adm := pg_temp.admin();
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Recrutee');
  PERFORM pg_temp.mk_dispo(t, ARRAY[1, 3, 5], ARRAY[18, 18, 18]);
  e := pg_temp.fam();
  PERFORM pg_temp.verifier((pg_temp.cellule(e, ARRAY[1, 3, 5], 18) ->> 'nb_enseignants')::integer = 1, 'une enseignante libre');
  c := pg_temp.mk_classe('Attend', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, t);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.groupes SET etat = 'en_attente_enseignant' WHERE id = c;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier(pg_temp.cellule(e, ARRAY[1, 3, 5], 18) IS NULL, 'posee sur une classe qui attend : le creneau est occupe');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('L-enseignant-reserve', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== M. (amendement) La file du quota (avant la vitrine) : listee, fermee, invitee ; sa notification vers la page nouvelle
DO $cas$ DECLARE adm uuid; e1 uuid; e2 uuid; q1 uuid := gen_random_uuid(); q2 uuid := gen_random_uuid(); q3 uuid; r jsonb; l jsonb; BEGIN
  adm := pg_temp.admin();
  e1 := pg_temp.fam(); e2 := pg_temp.fam();
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.demandes_creneau_personnalise (id, eleve_id, type_public, langue_code, fuseau_iana, jours, heure_locale, etat, created_at)
  VALUES (q1, e1, 'enfant', 'francais', 'Europe/Paris', ARRAY[1, 3, 5]::smallint[], 17, 'en_attente_quota', now() - interval '9 days'),
         (q2, e2, 'enfant', 'francais', 'Europe/Paris', ARRAY[2, 4, 6]::smallint[], 18, 'en_attente_quota', now() - interval '8 days');
  PERFORM set_config('session_replication_role', 'origin', true);
  r := pg_temp.file('toutes');
  l := pg_temp.ligne_de(r, q1);
  PERFORM pg_temp.verifier(l ->> 'origine' = 'avant_vitrine' AND l ->> 'source' = 'creneau_quota'
    AND l ->> 'source_mots' = U&'Cr\00E9neau demand\00E9, avant la vitrine' AND l ->> 'etat' = 'a_traiter'
    AND l -> 'eleve' ->> 'id' = e1::text AND l -> 'famille' -> 'titulaire' ->> 'prenom' = 'Tuteur'
    AND l -> 'creneau_famille' -> 'creneaux' -> 0 ->> 'heure' = '17' AND l -> 'creneau_paris' -> 0 ->> 'heure' = '17'
    AND l -> 'gestes' = '["inviter_vitrine", "fermer_demande"]'::jsonb AND (r -> 'compteurs' ->> 'avant_vitrine')::integer = 2,
    'ligne du quota : ' || coalesce(l::text, 'absente'));
  PERFORM pg_temp.verifier(r -> 'lignes' -> 0 ->> 'id' = q1::text, 'la plus ancienne d''abord');
  r := pg_temp.q(pg_catalog.format('SELECT public.fermer_demande(%L, %L, %L)', q1, 'Plus de place a cette heure', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (SELECT etat = 'retiree' FROM public.demandes_creneau_personnalise WHERE id = q1),
    'fermee, jamais effacee : ' || r::text);
  -- LOT 3B (14/12/2026) : l'invitation ne part que si l'enfant a un creneau ouvert ; une classe de sa categorie en donne un.
  PERFORM pg_temp.membre(pg_temp.classe_c(18, 0), pg_temp.mk_eleve('Voisine', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente'));
  r := pg_temp.q(pg_catalog.format('SELECT public.inviter_vitrine(%L, %L, %L)', q2, 'La vitrine est ouverte', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND pg_temp.nb_notif(pg_temp.tuteur_de(e2), 'places_disponibles') = 1, 'invitee : ' || r::text);
  r := pg_temp.file('fermee');
  PERFORM pg_temp.verifier(pg_temp.ligne_de(r, q1) -> 'fermeture' ->> 'raison' = 'Plus de place a cette heure'
    AND pg_temp.ligne_de(r, q1) -> 'fermeture' ->> 'motif' = 'refus_direction'
    AND pg_temp.ligne_de(r, q2) -> 'fermeture' ->> 'motif' = 'invitee_vitrine', 'fermeture lue au journal : ' || r::text);
  -- Une demande nouvelle de cette file : sa notification ouvre la page nouvelle.
  INSERT INTO public.demandes_creneau_personnalise (eleve_id, type_public, langue_code, fuseau_iana, jours, heure_locale)
  VALUES (pg_temp.fam(), 'enfant', 'francais', 'Europe/Paris', ARRAY[1, 3, 5]::smallint[], 19) RETURNING id INTO q3;
  PERFORM pg_temp.verifier((SELECT destination FROM public.notifications WHERE destinataire = adm AND evenement = 'creneau_personnalise_demande'
                              AND params ->> 'demande_id' = q3::text) = '/admin/operations/demandes-creneaux', 'notification du quota vers la page nouvelle');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M-file-du-quota', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

UPDATE public.app_config c SET value = o.value FROM pg_temp.minimum_origine o WHERE c.key = 'groupe.minimum_lancement';
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'cy_s1 : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_cy_s1 : un cas est rouge'; END IF;
END $fin$;
