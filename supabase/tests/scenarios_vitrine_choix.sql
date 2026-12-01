-- GE V2-VITRINE VT-S1, criteres 7 et 8 : choisir une carte. Ce qui est ecrit (UNE demande, jamais un placement), ce qui est refuse
-- (une phrase nommee par cause), l'idempotence, le remplacement d'une demande en attente, le journal de mesure (VT-12), les
-- reglages, les droits. La concurrence reelle (verrou de la classe, « place_prise ») est dans concurrence_vitrine.sh.
--   7 deux familles choisissent la derniere place : deux demandes (une carte ne reserve rien), UNE seule est placee a l'acceptation,
--     l'autre recoit un refus nomme (classe_pleine) ; deux appels de meme p_cle : un seul effet ;
--   8 refus : sans jour ni heure (creneau personnalise), pendant une dette de famille, compte invalide, jeton perime, photo
--     manquante, eleve non officiel, deja en classe, demande deja validee.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Rien ne survit.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- ===== 7 : la derniere place
DO $cas$ DECLARE adm uuid; ens uuid; c uuid; fa uuid; fb uuid; ea uuid; eb uuid; ga uuid; gb uuid; r jsonb; ra jsonb; rb jsonb; ta text; tb text; k uuid := gen_random_uuid();
  v_n integer; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Derniere place', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 4, 'female');
  fa := pg_temp.mk_foyer(); fb := pg_temp.mk_foyer();
  ea := pg_temp.fillette(fa); eb := pg_temp.fillette(fb); ga := pg_temp.mk_tuteur(fa); gb := pg_temp.mk_tuteur(fb);
  PERFORM pg_temp.etre_tuteur(ga, fa); ta := pg_temp.carte_de(pg_temp.vitrine(ea), 'place');
  PERFORM pg_temp.etre_tuteur(gb, fb); tb := pg_temp.carte_de(pg_temp.vitrine(eb), 'place');
  PERFORM pg_temp.verifier(ta IS NOT NULL AND ta = tb, 'les deux familles voient la meme carte « place » : ' || coalesce(ta, 'rien'));
  -- les deux choisissent : deux demandes
  PERFORM pg_temp.etre_tuteur(ga, fa); ra := pg_temp.choisir(ea, ta, k);
  PERFORM pg_temp.etre_tuteur(gb, fb); rb := pg_temp.choisir(eb, tb);
  PERFORM pg_temp.verifier(ra ->> 'code' = 'demande_envoyee' AND (ra ->> 'ok')::boolean AND rb ->> 'code' = 'demande_envoyee', 'les deux demandes sont envoyees : ' || ra::text || ' / ' || rb::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.groupe_membres WHERE groupe_id = c AND left_at IS NULL) = 4, 'un choix ne place personne : la classe garde 4 membres');
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id IN (ea, eb) AND etat = 'envoyee' AND source = 'classe' AND groupe_souhaite_id = c) = 2,
                           'deux demandes vivantes, source classe, classe visee');
  -- deux appels de meme cle : un seul effet, « rejoue »
  PERFORM pg_temp.etre_tuteur(ga, fa); r := pg_temp.choisir(ea, ta, k);
  PERFORM pg_temp.verifier((r ->> 'rejoue')::boolean AND r ->> 'code' = 'demande_envoyee', 'meme cle : rejoue : ' || r::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id = ea) = 1, 'meme cle : une seule demande');
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.ge_journal WHERE geste = 'choisir_carte_vitrine' AND issue = 'fait' AND cible_id = ea) = 1, 'meme cle : une seule ligne de journal');
  -- la meme cle pour autre chose : refus nomme
  r := pg_temp.choisir(ea, 'personnalise', k, '{"creneaux":[{"jour":2,"heure":20}]}'::jsonb);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'cle_deja_utilisee', 'meme cle, autre geste : cle_deja_utilisee : ' || r::text);
  -- la direction place A : fait ; B : refus nomme (la classe est pleine)
  PERFORM pg_temp.admin();
  ra := public.placer_eleve(ea, c, 'choix de la famille', gen_random_uuid());
  PERFORM pg_temp.verifier((ra ->> 'ok')::boolean, 'la direction place A : ' || ra::text);
  rb := public.placer_eleve(eb, c, 'choix de la famille', gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (rb ->> 'ok')::boolean AND rb ->> 'code' = 'classe_pleine', 'B : refus nomme classe_pleine : ' || rb::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.groupe_membres WHERE groupe_id = c AND left_at IS NULL) = 5, 'une seule place prise : 5 membres');
  -- B rouvre la vitrine : plus de carte pour cette classe ; son ancien jeton est perime
  PERFORM pg_temp.etre_tuteur(gb, fb);
  PERFORM pg_temp.verifier(pg_temp.carte_de(pg_temp.vitrine(eb), 'place') IS NULL, 'la carte « place » a disparu pour B');
  r := pg_temp.choisir(eb, tb);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'carte_perimee', 'l''ancien jeton de B : carte_perimee : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('7', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 8a : sans jour ni heure : refus nomme ; avec : une demande personnalisee
DO $cas$ DECLARE adm uuid; f uuid; e uuid; g uuid; r jsonb; d public.demandes_horaires_famille%ROWTYPE; BEGIN
  adm := pg_temp.admin();
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.choisir(e, 'personnalise');
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'creneau_manquant', 'sans voeu : creneau_manquant : ' || r::text);
  -- un voeu sans heure ou sans jour est un voeu invalide (22023), jamais une demande
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT pg_temp.choisir(%L, %L, gen_random_uuid(), %L::jsonb)', e, 'personnalise', '{"creneaux":[{"jour":2}]}')) = '22023', 'un creneau sans heure : 22023');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT pg_temp.choisir(%L, %L, gen_random_uuid(), %L::jsonb)', e, 'personnalise', '{"creneaux":[{"heure":18}]}')) = '22023', 'un creneau sans jour : 22023');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT pg_temp.choisir(%L, %L, gen_random_uuid(), %L::jsonb)', e, 'personnalise', '{"creneaux":[]}')) = '22023', 'aucun creneau : 22023');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille WHERE eleve_id = e), 'aucune demande ecrite par un refus');
  r := pg_temp.choisir(e, 'personnalise', gen_random_uuid(), '{"creneaux":[{"jour":3,"heure":20},{"jour":1,"heure":20}]}'::jsonb);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'demande_envoyee', 'avec jours et heure : demande envoyee : ' || r::text);
  SELECT * INTO d FROM public.demandes_horaires_famille WHERE eleve_id = e AND etat = 'envoyee';
  PERFORM pg_temp.verifier(d.source = 'personnalisee' AND d.offre_id IS NULL AND d.groupe_souhaite_id IS NULL AND d.jours = ARRAY[1, 3]::smallint[]
                           AND d.heures_locales = ARRAY[20, 20]::smallint[] AND d.fuseau_iana = 'Europe/Paris', 'la demande personnalisee : ' || row_to_json(d)::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('8-voeu', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 8b : la dette de famille, la photo, un compte invalide, un eleve non officiel, un eleve deja en classe
DO $cas$ DECLARE adm uuid; ens uuid; c uuid; f uuid; e uuid; g uuid; t text; r jsonb; f2 uuid; e2 uuid; g2 uuid; f3 uuid; e3 uuid; g3 uuid; v_code text; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('C', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 2, 'female');
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  t := pg_temp.carte_de(pg_temp.vitrine(e));
  PERFORM pg_temp.verifier(t IS NOT NULL, 'une carte');
  -- dette : refus nomme famille_en_dette, rien d'ecrit
  PERFORM pg_temp.admin(); PERFORM pg_temp.mk_dette(f); PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.choisir(e, t);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'famille_en_dette', 'dette : famille_en_dette : ' || r::text);
  PERFORM pg_temp.verifier(pg_temp.a_prerequis(pg_temp.vitrine(e), 'FAMILLE_EN_DETTE'), 'la vitrine dit la dette en tete (prerequis)');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille WHERE eleve_id = e), 'dette : aucune demande');
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.ge_journal WHERE geste = 'choisir_carte_vitrine' AND issue = 'refuse' AND code = 'famille_en_dette') = 1, 'le refus est journalise');
  -- photo manquante
  f2 := pg_temp.mk_foyer(); e2 := pg_temp.mk_eleve('SansPhoto', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f2, false); g2 := pg_temp.mk_tuteur(f2);
  PERFORM pg_temp.etre_tuteur(g2, f2);
  PERFORM pg_temp.verifier(pg_temp.a_prerequis(pg_temp.vitrine(e2), 'PHOTO_ENFANT_MANQUANTE') AND pg_temp.carte_de(pg_temp.vitrine(e2)) IS NOT NULL, 'sans photo : les cartes sont montrees, le prerequis est dit');
  r := pg_temp.choisir(e2, pg_temp.carte_de(pg_temp.vitrine(e2)));
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'photo_manquante', 'sans photo : photo_manquante : ' || r::text);
  PERFORM pg_temp.admin(); PERFORM pg_temp.regler('placement.photo_enfant_obligatoire', 'false'::jsonb); PERFORM pg_temp.etre_tuteur(g2, f2);
  PERFORM pg_temp.verifier(NOT pg_temp.a_prerequis(pg_temp.vitrine(e2), 'PHOTO_ENFANT_MANQUANTE'), 'photo non exigee : plus de prerequis');
  r := pg_temp.choisir(e2, pg_temp.carte_de(pg_temp.vitrine(e2)));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'photo non exigee : la demande part : ' || r::text);
  -- compte invalide (le compte de la famille est desactive) : 42501 ; et le compte de l'eleve a valider : refus nomme
  PERFORM pg_temp.admin();
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET account_status = 'disabled' WHERE id = g2;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.etre_tuteur(g2, f2);
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT pg_temp.choisir(%L, %L)', e2, 'x')) = '42501', 'compte de la famille desactive : 42501');
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT pg_temp.vitrine(%L)', e2)) = '42501', 'compte de la famille desactive : la vitrine aussi, 42501');
  PERFORM pg_temp.admin();
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET account_status = 'active' WHERE id = g2;
  UPDATE public.profiles SET account_status = 'pending_kyc' WHERE id = e2;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.etre_tuteur(g2, f2);
  r := pg_temp.vitrine(e2);
  PERFORM pg_temp.verifier(pg_temp.a_prerequis(r, 'ELEVE_NON_OFFICIEL') AND pg_catalog.jsonb_array_length(r -> 'cartes') = 0, 'un eleve pas encore officiel : prerequis dit, aucune carte');
  r := pg_temp.choisir(e2, 'nimporte');
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'eleve_non_officiel', 'un eleve pas encore officiel : eleve_non_officiel : ' || r::text);
  -- un jeton qui ne correspond a aucune carte ; l'eleve deja en classe (une famille sans dette)
  f3 := pg_temp.mk_foyer(); e3 := pg_temp.fillette(f3); g3 := pg_temp.mk_tuteur(f3);
  PERFORM pg_temp.etre_tuteur(g3, f3);
  t := pg_temp.carte_de(pg_temp.vitrine(e3));
  r := pg_temp.choisir(e3, 'ffffffffffffffffffffffffffffffff');
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'carte_perimee', 'un jeton inconnu : carte_perimee : ' || r::text);
  PERFORM pg_temp.admin(); PERFORM pg_temp.membre(c, e3); PERFORM pg_temp.etre_tuteur(g3, f3);
  r := pg_temp.vitrine(e3);
  PERFORM pg_temp.verifier(pg_temp.a_prerequis(r, 'DEJA_EN_CLASSE') AND pg_catalog.jsonb_array_length(r -> 'cartes') = 0, 'deja en classe : prerequis dit, aucune carte');
  r := pg_temp.choisir(e3, t);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'deja_en_classe', 'deja en classe : deja_en_classe : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('8-refus', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 8c : choisir pour l'enfant d'une autre famille : 42501 ; un enseignant, la direction : 42501
DO $cas$ DECLARE adm uuid; fa uuid; fb uuid; ea uuid; eb uuid; ga uuid; gb uuid; t text; BEGIN
  adm := pg_temp.admin();
  fa := pg_temp.mk_foyer(); fb := pg_temp.mk_foyer(); ea := pg_temp.fillette(fa); eb := pg_temp.fillette(fb);
  ga := pg_temp.mk_tuteur(fa); gb := pg_temp.mk_tuteur(fb);
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[6], 10);
  PERFORM pg_temp.etre_tuteur(gb, fb); t := pg_temp.carte_de(pg_temp.vitrine(eb));
  PERFORM pg_temp.etre_tuteur(ga, fa);
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT pg_temp.choisir(%L, %L)', eb, t)) = '42501', 'A choisit pour l''enfant de B : 42501');
  PERFORM pg_temp.admin();
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT pg_temp.choisir(%L, %L)', ea, t)) = '42501', 'la direction n''a pas cette porte : 42501');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.demandes_horaires_famille WHERE eleve_id IN (ea, eb)), 'aucune demande');
  -- les parametres : cle absente, carte vide
  PERFORM pg_temp.etre_tuteur(ga, fa);
  PERFORM pg_temp.verifier(pg_temp.erreur_de(format('SELECT public.choisir_carte_vitrine(%L, %L, %L, NULL)', ea, 'x', 'Europe/Paris')) IN ('22023', '42501'), 'sans cle : refuse');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('8-droits', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 9 : le remplacement d'une demande en attente, une demande deja validee, le choix d'un creneau publie, le journal de mesure (VT-12)
DO $cas$ DECLARE adm uuid; ens uuid; c uuid; o uuid; f uuid; e uuid; g uuid; r jsonb; t1 text; t2 text; v_d public.demandes_horaires_famille%ROWTYPE; v_j jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  c := pg_temp.mk_classe('C', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 2, 'female');
  o := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[6], 10);
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.mk_demande(e, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  -- la demande de depart (source personnalisee) est retiree : la vitrine remplace, c'est le choix de la famille qui prevaut
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  -- VT-ADMIN (01/12/2026) : le creneau publie est une place, comme une cellule ; on reconnait la classe a ses trois jours.
  t1 := (SELECT q.x ->> 'carte' FROM pg_catalog.jsonb_array_elements(r -> 'cartes') q(x) WHERE q.x ->> 'etat' = 'place' AND pg_catalog.jsonb_array_length(q.x -> 'creneaux') = 3 LIMIT 1);
  t2 := (SELECT q.x ->> 'carte' FROM pg_catalog.jsonb_array_elements(r -> 'cartes') q(x) WHERE q.x ->> 'etat' = 'place' AND pg_catalog.jsonb_array_length(q.x -> 'creneaux') = 1 LIMIT 1);
  PERFORM pg_temp.verifier(t1 IS NOT NULL AND t2 IS NOT NULL, 'une classe et un creneau publie, tous deux des places');
  -- 1. la carte du creneau publie : demande source offre, intention enregistree, diagnostic a planifier
  r := pg_temp.choisir(e, t2);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r -> 'donnees' ->> 'etat' = 'place', 'le creneau publie : ' || r::text);
  SELECT * INTO v_d FROM public.demandes_horaires_famille WHERE eleve_id = e AND etat = 'envoyee';
  PERFORM pg_temp.verifier(v_d.source = 'offre' AND v_d.offre_id = o AND v_d.groupe_souhaite_id IS NULL AND v_d.jours = ARRAY[6]::smallint[] AND v_d.heures_locales = ARRAY[10]::smallint[],
                           'demande sur le creneau : ' || row_to_json(v_d)::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM public.intentions_horaire WHERE eleve_id = e AND offre_id = o AND etat <> 'retiree'), 'l''intention d''horaire est enregistree');
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id = e AND etat = 'retiree') = 1, 'la demande de depart a ete retiree (remplacee)');
  -- 2. la meme carte avec une autre cle : deja_fait, aucun doublon
  r := pg_temp.choisir(e, t2);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'deja_fait', 'meme carte, autre cle : deja_fait : ' || r::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id = e AND etat = 'envoyee') = 1, 'toujours une seule demande vivante');
  -- 3. une autre carte remplace la demande en attente ; le remplacement est ecrit au journal
  r := pg_temp.choisir(e, t1);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'demande_envoyee' AND r -> 'donnees' ->> 'etat' = 'place', 'la carte de la classe remplace : ' || r::text);
  SELECT * INTO v_d FROM public.demandes_horaires_famille WHERE eleve_id = e AND etat = 'envoyee';
  PERFORM pg_temp.verifier(v_d.source = 'classe' AND v_d.groupe_souhaite_id = c AND v_d.offre_id IS NULL AND v_d.jours = ARRAY[1, 3, 5]::smallint[]
                           AND v_d.heures_locales = ARRAY[18, 18, 18]::smallint[] AND v_d.fuseau_iana = 'Europe/Paris', 'demande sur la classe : ' || row_to_json(v_d)::text);
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.demandes_horaires_famille WHERE eleve_id = e AND etat = 'retiree') = 2, 'deux demandes retirees (remplacees)');
  SELECT details INTO v_j FROM private.ge_journal WHERE geste = 'choisir_carte_vitrine' AND issue = 'fait' AND cible_id = e ORDER BY id DESC LIMIT 1;
  PERFORM pg_temp.verifier(v_j ->> 'remplace' IS NOT NULL, 'le remplacement est ecrit au journal : ' || v_j::text);
  -- 4. VT-12 : le journal garde de quoi mesurer
  PERFORM pg_temp.verifier(v_j ? 'rang_carte' AND v_j ? 'bande_carte' AND v_j ? 'cartes_conseillees' AND v_j ? 'cartes_total'
                           AND v_j ->> 'moteur_version' = private.moteur_version() AND v_j ->> 'reglages' = private.moteur_reglages_empreinte(),
                           'le journal de mesure (rang, bande, conseillees, version, reglages) : ' || v_j::text);
  PERFORM pg_temp.verifier((v_j ->> 'rang_carte')::integer >= 1 AND v_j ->> 'bande_carte' IN ('conseille', 'possible'), 'rang et bande de la carte choisie');
  -- 5. une demande deja validee par la direction ne se remplace pas ici
  PERFORM pg_temp.admin();
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.demandes_horaires_famille SET etat = 'classe_validee', groupe_id = c WHERE id = v_d.id;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.choisir(e, t2);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'demande_en_cours', 'demande validee : demande_en_cours : ' || r::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('9', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 10 : les reglages, leur validation, le placement direct (non branche), les droits
DO $cas$ DECLARE adm uuid; f uuid; e uuid; g uuid; ens uuid; c uuid; r jsonb; v_code text; t text; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'vitrine.placement_direct_famille') = 'false'::jsonb, 'semis : placement_direct_famille = false');
  PERFORM pg_temp.verifier((SELECT value FROM public.app_config WHERE key = 'vitrine.cartes_max') = '24'::jsonb, 'semis : cartes_max = 24');
  -- la validation (INSERT et UPDATE seulement)
  PERFORM pg_temp.verifier(pg_temp.erreur_de($q$UPDATE public.app_config SET value = '"oui"'::jsonb WHERE key = 'vitrine.placement_direct_famille'$q$) = '22023', 'booleen attendu');
  PERFORM pg_temp.verifier(pg_temp.erreur_de($q$UPDATE public.app_config SET value = '0'::jsonb WHERE key = 'vitrine.cartes_max'$q$) = '22023', 'cartes_max : 0 refuse');
  PERFORM pg_temp.verifier(pg_temp.erreur_de($q$UPDATE public.app_config SET value = '1.5'::jsonb WHERE key = 'vitrine.cartes_max'$q$) = '22023', 'cartes_max : 1.5 refuse');
  PERFORM pg_temp.verifier(pg_temp.erreur_de($q$UPDATE public.app_config SET value = '101'::jsonb WHERE key = 'vitrine.cartes_max'$q$) = '22023', 'cartes_max : 101 refuse');
  PERFORM pg_temp.verifier(pg_temp.erreur_de($q$INSERT INTO public.app_config (key, value) VALUES ('vitrine.inconnu', 'true'::jsonb)$q$) = '22023', 'reglage inconnu refuse');
  PERFORM pg_temp.verifier(pg_temp.erreur_de($q$UPDATE public.app_config SET key = 'vitrine.autre' WHERE key = 'vitrine.cartes_max'$q$) = '42501', 'un reglage vitrine ne se renomme pas');
  UPDATE public.app_config SET value = '3'::jsonb WHERE key = 'vitrine.cartes_max';
  -- cartes_max borne la page
  c := pg_temp.mk_classe('C1', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.mk_classe('C2', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.mk_classe('C3', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.mk_classe('C4', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.mk_classe('C5', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[5], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c, 1);
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e, NULL, NULL, 24);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'cartes') = 3 AND NOT (r -> 'page' ->> 'fin')::boolean AND r -> 'page' ->> 'curseur_suivant' IS NOT NULL,
                           'cartes_max = 3 borne la page : ' || pg_catalog.jsonb_array_length(r -> 'cartes'));
  -- la page suivante : les deux dernieres cartes, sans doublon, sans trou
  t := r -> 'page' ->> 'curseur_suivant';
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(pg_temp.vitrine(e, NULL, NULL, 24, t) -> 'cartes') = 2 AND (pg_temp.vitrine(e, NULL, NULL, 24, t) -> 'page' ->> 'fin')::boolean,
                           'la page suivante : 2 cartes, fin');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'cartes') a, pg_catalog.jsonb_array_elements(pg_temp.vitrine(e, NULL, NULL, 24, t) -> 'cartes') b
                                        WHERE a ->> 'carte' = b ->> 'carte'), 'aucune carte en double entre les pages');
  -- un curseur rendu perime par un changement de reglage du moteur : refuse, nomme
  PERFORM pg_temp.admin(); PERFORM pg_temp.regler('moteur.marge_equivalence', '0.05'::jsonb); PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.verifier(pg_temp.vitrine_erreur(e, 24, t) = 'P0001', 'curseur apres changement de reglage : P0001 (VitrineCurseurPerime)');
  -- le geste de la direction : « vrai » n'est pas branche, « faux » est deja fait
  PERFORM pg_temp.admin();
  r := public.regler_placement_direct_famille(true, 'essai', gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'non_branche', 'vrai : non_branche : ' || r::text);
  r := public.regler_placement_direct_famille(false, 'essai', gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'deja_fait', 'faux : deja_fait : ' || r::text);
  r := public.lire_reglages_vitrine();
  PERFORM pg_temp.verifier((r ->> 'cartesMax')::integer = 3 AND NOT (r ->> 'placementDirectFamille')::boolean AND NOT (r ->> 'placementDirectBranche')::boolean, 'lire_reglages_vitrine : ' || r::text);
  -- meme si le reglage est pose a vrai a la main, choisir une carte n'ecrit qu'une demande, jamais un placement
  UPDATE public.app_config SET value = 'true'::jsonb WHERE key = 'vitrine.placement_direct_famille';
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.choisir(e, pg_temp.carte_de(pg_temp.vitrine(e), 'place'));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'demande_envoyee', 'reglage vrai a la main : une demande, pas un placement : ' || r::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM public.groupe_membres WHERE student_id = e), 'aucun placement par la famille');
  -- la famille n'a pas le geste de la direction ; un compte hors direction non plus
  PERFORM pg_temp.verifier(pg_temp.erreur_de($q$SET LOCAL ROLE authenticated; SELECT public.lire_reglages_vitrine()$q$) = '42501', 'la famille ne lit pas les reglages de la direction : 42501');
  RESET ROLE;
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('10', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 11 : droits d'execution et forme des fonctions
DO $cas$ DECLARE f regprocedure; BEGIN
  FOREACH f IN ARRAY ARRAY['public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)'::regprocedure,
      'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::regprocedure,
      'public.regler_placement_direct_famille(boolean,text,uuid)'::regprocedure, 'public.lire_reglages_vitrine()'::regprocedure] LOOP
    PERFORM pg_temp.verifier(pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE'), f::text || ' : authenticated peut executer');
    PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('anon', f, 'EXECUTE'), f::text || ' : anon ne doit pas');
    PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('service_role', f, 'EXECUTE'), f::text || ' : service_role ne doit pas');
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'agent_ro') THEN
      PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('agent_ro', f, 'EXECUTE'), f::text || ' : agent_ro ne doit pas');
    END IF;
    PERFORM pg_temp.verifier((SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""'] AND pg_catalog.pg_get_userbyid(p.proowner) = 'postgres'
                                FROM pg_catalog.pg_proc p WHERE p.oid = f), f::text || ' : SECURITY DEFINER, search_path vide, postgres');
  END LOOP;
  PERFORM pg_temp.verifier((SELECT p.provolatile = 's' FROM pg_catalog.pg_proc p WHERE p.oid = 'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)'::regprocedure), 'la lecture est STABLE');
  PERFORM pg_temp.verifier((SELECT p.provolatile = 'v' FROM pg_catalog.pg_proc p WHERE p.oid = 'public.choisir_carte_vitrine(uuid,text,text,uuid,jsonb)'::regprocedure), 'l''ecriture est VOLATILE');
  -- aucune aide privee de la vitrine ni du coeur n'est executable par un role de l'API
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'private' AND (p.proname LIKE 'vitrine\_%' OR p.proname IN ('moteur_classer', 'moteur_candidats'))
       AND (pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE') OR pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
            OR pg_catalog.has_function_privilege('service_role', p.oid, 'EXECUTE'))), 'private.vitrine_* et le coeur : aucun EXECUTE client');
  -- les deux gestes de la direction sont au catalogue
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.gestes_catalogue WHERE nom IN ('regler_placement_direct_famille', 'lire_reglages_vitrine')) = 2, 'catalogue des gestes');
  -- l'index de la colonne et les contraintes de source
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.pg_indexes WHERE indexname = 'demandes_horaires_famille_groupe_souhaite_idx'), 'index groupe_souhaite');
  PERFORM pg_temp.verifier((SELECT pg_catalog.pg_get_constraintdef(oid) FROM pg_catalog.pg_constraint WHERE conname = 'demandes_horaires_famille_source_check') LIKE '%classe%', 'source classe permise');
  PERFORM pg_temp.verifier(pg_temp.erreur_de($q$INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source)
      VALUES ((SELECT id FROM public.profiles LIMIT 1), 'enfant', 'francais', 'Europe/Paris', ARRAY[1]::smallint[], ARRAY[18]::smallint[], 'classe')$q$) IN ('23514', '23503', '23502'), 'une demande source classe sans classe est refusee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('11', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'choix : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_vitrine_choix : un cas est rouge'; END IF;
END $fin$;
