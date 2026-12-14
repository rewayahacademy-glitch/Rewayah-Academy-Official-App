-- LOT 3 bis (13/12/2026) : scenarios de la migration 20261213430000 (relance groupee, vues enregistrees,
-- « Qui s'en occupe », fuseau du dossier).
--  R1. Relance groupee (lignes 65, 72) : l'eleve a placer est relance (notification places_disponibles a la famille,
--      ligne « fait » a SON journal, relanceLe sur sa ligne) ; l'eleve en classe ou en demande est refuse avec sa
--      raison (ligne « refuse » a son journal) ; rejouer la meme cle rend la meme reponse ; la meme journee, une seconde
--      relance ne double pas la notification.
--  R2. Relance : parametres refuses (liste vide, plus de 50) ; sans la capacite classes.placer, refusee.
--  R3. « Qui s'en occupe » (ligne 86) : filtre par membre de l'equipe et `aucun`.
--  R4. Le dossier porte fuseau, fuseauAConfirmer et relanceLe (ligne 12).
--  R7. Sans horaire ouvert dans la vitrine de l'eleve, rien ne part (refus aucun_horaire_ouvert, journal).
--  R6. La situation (a_placer, en_classe...) est la meme dans la liste, le dossier et la famille.
--  R8. « Deja relance aujourd'hui » compte le jour dans le fuseau de l'academie et se lit au journal, a toute heure.
--  R9. L'invitation de la direction (inviter_vitrine) ne part pas non plus sans creneau pour l'eleve.
--  R5. Vues enregistrees (ligne 86) : enregistrer, lire, remplacer (meme nom), jamais le texte cherche ; une autre
--      personne ne les voit ni ne les retire ; retirer les cache ; 20 au plus ; liste inconnue refusee.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Chaque cas est une sous-transaction annulee.
-- Aucun nom reel.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE FUNCTION pg_temp.ligne_de(p_res jsonb, p_eleve uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') x WHERE x ->> 'id' = p_eleve::text LIMIT 1 $$;
CREATE FUNCTION pg_temp.dans(p_vue text, p_eleve uuid, p_filtre jsonb DEFAULT '{}'::jsonb)
RETURNS boolean LANGUAGE sql AS $$
  SELECT pg_temp.ligne_de(public.lister_eleves(p_vue, NULL, p_filtre, NULL, NULL, 200), p_eleve) IS NOT NULL $$;
CREATE FUNCTION pg_temp.famille(OUT f uuid, OUT t uuid) LANGUAGE plpgsql AS $$
BEGIN
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = t WHERE id = f;
END $$;

-- ===== R1 : la relance groupee
DO $cas$ DECLARE ad uuid; fa record; a uuid; e uuid; k uuid; c uuid; r jsonb; r2 jsonb; cle uuid := gen_random_uuid();
  n integer; l jsonb; BEGIN
  ad := pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille();
  a := pg_temp.mk_eleve('Aplacer', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  e := pg_temp.eleve_e();
  k := pg_temp.mk_eleve('Enclasse', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  c := pg_temp.classe_c(18, 0);
  PERFORM pg_temp.membre(c, k);
  r := public.relancer_eleves_a_placer(ARRAY[a, e, k], NULL, cle);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait'
    AND (r -> 'donnees' ->> 'relances')::integer = 1 AND (r -> 'donnees' ->> 'familles')::integer = 1
    AND pg_catalog.jsonb_array_length(r -> 'donnees' -> 'refus') = 2, 'R1 : reponse ' || r::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications
   WHERE destinataire = fa.t AND evenement = 'places_disponibles' AND params ->> 'eleve_id' = a::text;
  PERFORM pg_temp.verifier(n = 1, 'R1 : notification a la famille ' || n);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'relancer_eleves_a_placer'
    AND j.cible_type = 'eleve' AND j.cible_id = a AND j.issue = 'fait'), 'R1 : journal de l''eleve relance');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'relancer_eleves_a_placer'
    AND j.cible_id = k AND j.issue = 'refuse' AND j.code = 'pas_a_placer'), 'R1 : refus de l''eleve en classe');
  l := pg_temp.ligne_de(public.lister_eleves('a_placer', NULL, '{}'::jsonb, NULL, NULL, 200), a);
  PERFORM pg_temp.verifier(l ->> 'relanceLe' IS NOT NULL, 'R1 : relanceLe sur la ligne ' || coalesce(l::text, 'absent'));
  -- Rejouer la meme cle : la meme reponse, rien de plus.
  r2 := public.relancer_eleves_a_placer(ARRAY[a, e, k], NULL, cle);
  PERFORM pg_temp.verifier((r2 ->> 'rejoue')::boolean, 'R1 : rejeu ' || r2::text);
  -- Une seconde relance le meme jour : aucune seconde notification, la raison est dite.
  r2 := public.relancer_eleves_a_placer(ARRAY[a], 'Seconde relance', gen_random_uuid());
  SELECT pg_catalog.count(*) INTO n FROM public.notifications
   WHERE destinataire = fa.t AND evenement = 'places_disponibles' AND params ->> 'eleve_id' = a::text;
  PERFORM pg_temp.verifier(n = 1 AND r2 ->> 'code' = 'aucune_relance'
    AND r2 -> 'donnees' -> 'refus' -> 0 ->> 'code' = 'deja_relance', 'R1 : seconde relance ' || r2::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R2 : parametres et capacite
DO $cas$ DECLARE r jsonb; fa record; a uuid; refuse boolean := false; BEGIN
  PERFORM pg_temp.admin();
  r := public.relancer_eleves_a_placer(ARRAY[]::uuid[], NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'parametre_invalide', 'R2 : liste vide ' || r::text);
  r := public.relancer_eleves_a_placer((SELECT pg_catalog.array_agg(gen_random_uuid()) FROM pg_catalog.generate_series(1, 51)),
                                       NULL, gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'parametre_invalide', 'R2 : 51 eleves ' || r::text);
  SELECT * INTO fa FROM pg_temp.famille();
  a := pg_temp.mk_eleve('Sansdroit', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  PERFORM pg_temp.etre_tuteur(fa.t, fa.f);
  BEGIN
    PERFORM public.relancer_eleves_a_placer(ARRAY[a], NULL, gen_random_uuid());
  EXCEPTION WHEN insufficient_privilege OR raise_exception THEN refuse := true;
  END;
  PERFORM pg_temp.verifier(refuse, 'R2 : un tuteur a pu relancer');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R3 : « Qui s'en occupe »
DO $cas$ DECLARE ad uuid; fa record; fb record; a uuid; b uuid; BEGIN
  ad := pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille();
  SELECT * INTO fb FROM pg_temp.famille();
  a := pg_temp.mk_eleve('Suivie', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  b := pg_temp.mk_eleve('Libre', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fb.f);
  INSERT INTO private.foyer_responsables (foyer_id, responsable_id, attribue_par, cle) VALUES (fa.f, ad, ad, gen_random_uuid());
  PERFORM pg_temp.verifier(pg_temp.dans('tous', a, pg_catalog.jsonb_build_object('responsable', ad))
    AND NOT pg_temp.dans('tous', b, pg_catalog.jsonb_build_object('responsable', ad)), 'R3 : filtre par membre');
  PERFORM pg_temp.verifier(pg_temp.dans('tous', b, '{"responsable": "aucun"}')
    AND NOT pg_temp.dans('tous', a, '{"responsable": "aucun"}'), 'R3 : filtre aucun');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R4 : le dossier dit le fuseau, s'il est confirme, et la derniere relance
DO $cas$ DECLARE fa record; a uuid; c uuid; d jsonb; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille();
  a := pg_temp.mk_eleve('Dossier', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  -- Une classe de sa categorie : la vitrine de l'eleve a un horaire ouvert.
  c := pg_temp.classe_c(18, 0);
  PERFORM pg_temp.membre(c, pg_temp.mk_eleve('Voisine', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente'));
  d := public.dossier_eleve(a);
  PERFORM pg_temp.verifier(d ->> 'fuseau' = 'Europe/Paris' AND (d ->> 'fuseauAConfirmer')::boolean
    AND d ? 'relanceLe', 'R4 : dossier ' || coalesce((d - 'journal')::text, 'nul'));
  PERFORM public.relancer_eleves_a_placer(ARRAY[a], NULL, gen_random_uuid());
  d := public.dossier_eleve(a);
  PERFORM pg_temp.verifier(d ->> 'relanceLe' IS NOT NULL, 'R4 : relanceLe apres la relance');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R5 : les vues enregistrees
DO $cas$ DECLARE r jsonb; v jsonb; vid uuid; i integer; refuse boolean := false; BEGIN
  PERFORM pg_temp.admin();
  r := public.enregistrer_vue_liste('eleves', 'Sans classe', '{"vue": "a_placer", "q": "Nom secret", "mesDossiers": true}');
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'enregistree', 'R5 : enregistrer ' || r::text);
  vid := (r -> 'donnees' ->> 'id')::uuid;
  v := public.mes_vues_liste('eleves');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(v) = 1 AND v -> 0 ->> 'nom' = 'Sans classe'
    AND NOT (v -> 0 -> 'requete') ? 'q' AND v -> 0 -> 'requete' ->> 'vue' = 'a_placer', 'R5 : lire ' || v::text);
  r := public.enregistrer_vue_liste('eleves', 'Sans classe', '{"vue": "demandes"}');
  v := public.mes_vues_liste('eleves');
  PERFORM pg_temp.verifier(r ->> 'code' = 'remplacee' AND pg_catalog.jsonb_array_length(v) = 1
    AND v -> 0 -> 'requete' ->> 'vue' = 'demandes', 'R5 : remplacer ' || v::text);
  r := public.enregistrer_vue_liste('eleves', '  ', '{}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'nom_invalide', 'R5 : nom vide ' || r::text);
  -- Une autre personne de la direction : ni lecture ni retrait.
  PERFORM pg_temp.admin();
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(public.mes_vues_liste('eleves')) = 0, 'R5 : vue d''un autre lue');
  r := public.retirer_vue_liste(vid);
  PERFORM pg_temp.verifier(r ->> 'code' = 'introuvable', 'R5 : vue d''un autre retiree ' || r::text);
  FOR i IN 1..20 LOOP
    PERFORM public.enregistrer_vue_liste('eleves', 'Vue ' || i, '{}');
  END LOOP;
  r := public.enregistrer_vue_liste('eleves', 'Vue 21', '{}');
  PERFORM pg_temp.verifier(r ->> 'code' = 'trop_de_vues', 'R5 : plus de 20 ' || r::text);
  vid := (public.mes_vues_liste('eleves') -> 0 ->> 'id')::uuid;
  r := public.retirer_vue_liste(vid);
  PERFORM pg_temp.verifier(r ->> 'code' = 'retiree' AND pg_catalog.jsonb_array_length(public.mes_vues_liste('eleves')) = 19
    AND EXISTS (SELECT 1 FROM private.ge_vues_liste WHERE ge_vues_liste.id = vid AND retiree_le IS NOT NULL),
    'R5 : retirer marque sans effacer');
  BEGIN
    PERFORM public.mes_vues_liste('classes');
  EXCEPTION WHEN invalid_parameter_value THEN refuse := true;
  END;
  PERFORM pg_temp.verifier(refuse, 'R5 : liste inconnue acceptee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R6 : un seul mot pour un meme etat : la situation de la liste, dans le dossier et la famille
DO $cas$ DECLARE fa record; a uuid; k uuid; c uuid; d jsonb; f jsonb; ea jsonb; ek jsonb; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille();
  a := pg_temp.mk_eleve('Aplacer', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  k := pg_temp.mk_eleve('Enclasse', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  c := pg_temp.classe_c(18, 0);
  PERFORM pg_temp.membre(c, k);
  d := public.dossier_eleve(a);
  PERFORM pg_temp.verifier(d ->> 'situation' = 'a_placer'
    AND d ->> 'situation' = pg_temp.ligne_de(public.lister_eleves('tous', NULL, '{}'::jsonb, NULL, NULL, 200), a) ->> 'situation',
    'R6 : dossier ' || coalesce(d ->> 'situation', 'nul'));
  f := public.lire_famille(fa.f);
  SELECT x INTO ea FROM pg_catalog.jsonb_array_elements(f -> 'enfants') x WHERE x ->> 'id' = a::text;
  SELECT x INTO ek FROM pg_catalog.jsonb_array_elements(f -> 'enfants') x WHERE x ->> 'id' = k::text;
  PERFORM pg_temp.verifier(ea ->> 'situation' = 'a_placer' AND ek ->> 'situation' = 'en_classe'
    AND ea ? 'etat', 'R6 : famille ' || coalesce(ea::text, 'nul') || ' / ' || coalesce(ek ->> 'situation', 'nul'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R7 : jamais un fait faux : sans horaire ouvert dans sa vitrine, rien ne part
DO $cas$ DECLARE fa record; a uuid; r jsonb; n integer; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille();
  a := pg_temp.mk_eleve('Sansvitrine', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(private.vitrine_pour(a, NULL, NULL, NULL, 1) -> 'cartes') = 0,
    'R7 : la base de test a deja un horaire ouvert');
  r := public.relancer_eleves_a_placer(ARRAY[a], NULL, gen_random_uuid());
  SELECT pg_catalog.count(*) INTO n FROM public.notifications
   WHERE destinataire = fa.t AND evenement = 'places_disponibles';
  PERFORM pg_temp.verifier(n = 0 AND r ->> 'code' = 'aucune_relance'
    AND r -> 'donnees' -> 'refus' -> 0 ->> 'code' = 'aucun_horaire_ouvert', 'R7 : ' || r::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'relancer_eleves_a_placer'
    AND j.cible_id = a AND j.issue = 'refuse' AND j.code = 'aucun_horaire_ouvert'), 'R7 : journal');
  PERFORM pg_temp.verifier(public.dossier_eleve(a) ->> 'relanceLe' IS NULL, 'R7 : relanceLe sans relance');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R7', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R8 : « deja relance aujourd'hui » se compte dans le fuseau de l'academie, et dans le journal
-- Verificateur de #954 : entre 21 h et minuit UTC, Riyad est deja le lendemain ; comparer en UTC donnait
-- `famille_injoignable` a une seconde relance. Le cas ne depend plus de l'heure : la relance du jour est posee a
-- 00 h 30 du jour de l'academie (la veille en UTC pour tout fuseau a l'est de Greenwich), sans aucune notification
-- en attente (lue ou ecartee : push1_ajouter ne deduplique plus) : seul le journal dit « deja relance ».
DO $cas$ DECLARE ad uuid; fa record; a uuid; c uuid; r jsonb; n integer; v_fz text; BEGIN
  ad := pg_temp.admin();
  INSERT INTO public.app_config (key, value) VALUES ('fuseau_academie', '"Asia/Riyadh"'::jsonb)
    ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
  v_fz := 'Asia/Riyadh';
  SELECT * INTO fa FROM pg_temp.famille();
  a := pg_temp.mk_eleve('Fuseau', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  -- Une classe de sa categorie : sans la relance du jour, la notification partirait.
  c := pg_temp.classe_c(18, 0);
  PERFORM pg_temp.membre(c, pg_temp.mk_eleve('Voisine', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente'));
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(private.vitrine_pour(a, NULL, NULL, NULL, 1) -> 'cartes') > 0,
    'R8 : aucun creneau pour l''eleve');
  INSERT INTO private.ge_journal (geste, acteur_id, par_agent, cible_type, cible_id, foyer_id, issue, code, details, cree_le)
  VALUES ('relancer_eleves_a_placer', ad, false, 'eleve', a, fa.f, 'fait', 'fait', '{}'::jsonb,
          ((private.ge_jour()::timestamp + interval '30 minutes') AT TIME ZONE v_fz));
  PERFORM pg_temp.verifier(
    (SELECT (j.cree_le AT TIME ZONE 'UTC')::date FROM private.ge_journal j WHERE j.cible_id = a) <> private.ge_jour(),
    'R8 : la relance posee n''est pas la veille en UTC');
  r := public.relancer_eleves_a_placer(ARRAY[a], NULL, gen_random_uuid());
  SELECT pg_catalog.count(*) INTO n FROM public.notifications
   WHERE destinataire = fa.t AND evenement = 'places_disponibles';
  PERFORM pg_temp.verifier(n = 0 AND r ->> 'code' = 'aucune_relance'
    AND r -> 'donnees' -> 'refus' -> 0 ->> 'code' = 'deja_relance', 'R8 : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R8', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R9 : l'invitation de la direction suit la meme regle (re-verification de #954, pilote, 14/12/2026)
-- inviter_vitrine sur une demande d'avant la vitrine : sans creneau pour l'eleve, refus aucun_horaire_ouvert, rien n'est
-- envoye, la demande reste ouverte, le refus est au journal ; avec un creneau, l'invitation part.
DO $cas$ DECLARE ad uuid; fa record; a uuid; m uuid; c uuid; r jsonb; n integer; BEGIN
  ad := pg_temp.admin();
  SELECT * INTO fa FROM pg_temp.famille();
  a := pg_temp.mk_eleve('Invitee', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', fa.f);
  m := gen_random_uuid();
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.matching_requests (id, kind, subject_profile_id, rule_key, rule_value, reason, requested_by, requester_role)
  VALUES (m, 'horaire_insatisfait', a, 'offre_horaire', '{"langue":"francais","cohorte":"enfant_6_9"}'::jsonb,
          'aucun horaire propose ne convient', fa.t, 'guardian');
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(private.vitrine_pour(a, NULL, NULL, NULL, 1) -> 'cartes') = 0,
    'R9 : la base de test a deja un creneau');
  r := public.inviter_vitrine(m, 'Places ouvertes', gen_random_uuid());
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = fa.t AND evenement = 'places_disponibles';
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'aucun_horaire_ouvert' AND n = 0
    AND (SELECT status = 'pending' FROM public.matching_requests WHERE id = m), 'R9 : sans creneau ' || r::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM private.ge_journal j WHERE j.geste = 'inviter_vitrine'
    AND j.cible_id = m AND j.issue = 'refuse' AND j.code = 'aucun_horaire_ouvert'), 'R9 : journal du refus');
  -- Un creneau s'ouvre pour sa categorie : l'invitation part.
  c := pg_temp.classe_c(18, 0);
  PERFORM pg_temp.membre(c, pg_temp.mk_eleve('Voisine', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente'));
  r := public.inviter_vitrine(m, 'Places ouvertes', gen_random_uuid());
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = fa.t AND evenement = 'places_disponibles';
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND n = 1, 'R9 : avec un creneau ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R9', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT pg_catalog.count(*) FILTER (WHERE ok) || ' cas verts sur ' || pg_catalog.count(*) AS bilan FROM pg_temp.resultats;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'LOT3B ROUGE : des cas echouent'; END IF;
END $verdict$;
