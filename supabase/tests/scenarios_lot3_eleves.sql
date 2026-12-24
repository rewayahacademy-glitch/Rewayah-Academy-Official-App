-- LOT 3 (13/12/2026) : scenarios de la migration 20261213420000 (page Eleves, une liste par situation).
--  P1. Situations (ligne 20, 21) : sans demande -> a_placer ; avec demande vivante -> demandes ; en classe -> en_classe ;
--      chaque ligne porte situation, demandeLe, langue, fuseau, fuseauAConfirmer, responsable.
--  P2. Comptes de test exclus de la liste et des compteurs (ligne 71 « exclus partout »).
--  P3. Les compteurs des situations egalent le total de chaque liste (« un seul corps »).
--  P4. Recherche par telephone (ligne 49) : chiffres seulement, 4 au moins, avec la capacite eleves.voir_contact.
--  P5. Fuseau a confirmer (ligne 73) : valeur par defaut sans rien qui la confirme ; filtre ; diagnostic inchange.
--  P6. Vue inconnue refusee ; anciennes vues gardees.
--  P7. Resume du matin (ligne 24) : la charge porte les situations des eleves ; envoye s'il y a des eleves a placer.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Chaque cas est une sous-transaction annulee.
-- Aucun nom reel ; numeros sur l'indicatif 999, qui n'est attribue a aucun pays.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE FUNCTION pg_temp.ligne_de(p_res jsonb, p_eleve uuid) RETURNS jsonb LANGUAGE sql AS $$
  SELECT x FROM pg_catalog.jsonb_array_elements(p_res -> 'lignes') x WHERE x ->> 'id' = p_eleve::text LIMIT 1 $$;
CREATE FUNCTION pg_temp.dans(p_vue text, p_eleve uuid, p_recherche text DEFAULT NULL, p_filtre jsonb DEFAULT '{}'::jsonb)
RETURNS boolean LANGUAGE sql AS $$
  SELECT pg_temp.ligne_de(public.lister_eleves(p_vue, p_recherche, p_filtre, NULL, NULL, 200), p_eleve) IS NOT NULL $$;
CREATE FUNCTION pg_temp.marquer_test(p_objet uuid, p_par uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO private.marques_test (sorte, objet_id, pose_par, motif) VALUES ('compte', p_objet, p_par, 'scenario');
END $$;
-- Le decor tire au hasard l'identifiant et l'adresse (un uuid) d'une personne, et la recherche de l'effectif lit les deux :
-- un tirage qui contenait « 876 » faisait mentir P4. Ici, une etiquette sans aucun chiffre.
CREATE FUNCTION pg_temp.sans_chiffre(p_profil uuid, p_etiquette text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET immutable_id = p_etiquette WHERE id = p_profil;
  UPDATE auth.users SET email = pg_catalog.lower(p_etiquette) || '@example.test' WHERE id = p_profil;
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;
CREATE FUNCTION pg_temp.telephone(p_profil uuid, p_type text, p_numero text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, issue, source)
  VALUES (v, p_type, p_profil, 'female'::public.gender, 'Contact Fixture', 'confirmee', 'en_cours', 'lien_public');
  INSERT INTO public.candidature_contacts (candidature_id, telephone) VALUES (v, p_numero);
  PERFORM set_config('session_replication_role', 'origin', true);
END $$;

-- ===== P1 : une situation par eleve, et les champs de la ligne
DO $cas$ DECLARE f uuid; t uuid; a uuid; e uuid; k uuid; c uuid; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  a := pg_temp.mk_eleve('Aplacer', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  e := pg_temp.eleve_e();
  k := pg_temp.mk_eleve('Enclasse', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  c := pg_temp.classe_c(18, 0);
  PERFORM pg_temp.membre(c, k);

  l := pg_temp.ligne_de(public.lister_eleves('tous', NULL, '{}'::jsonb, NULL, NULL, 200), a);
  PERFORM pg_temp.verifier(l ->> 'situation' = 'a_placer' AND l -> 'demandeLe' = 'null'::jsonb, 'P1 : a placer ' || coalesce(l::text, 'absent'));
  PERFORM pg_temp.verifier(l ->> 'langue' = 'francais' AND l ->> 'fuseau' IS NOT NULL AND l ? 'fuseauAConfirmer'
    AND l ? 'responsable', 'P1 : champs de la ligne ' || l::text);
  l := pg_temp.ligne_de(public.lister_eleves('tous', NULL, '{}'::jsonb, NULL, NULL, 200), e);
  PERFORM pg_temp.verifier(l ->> 'situation' = 'demandes' AND l ->> 'demandeLe' IS NOT NULL, 'P1 : demandes ' || coalesce(l::text, 'absent'));
  l := pg_temp.ligne_de(public.lister_eleves('tous', NULL, '{}'::jsonb, NULL, NULL, 200), k);
  PERFORM pg_temp.verifier(l ->> 'situation' = 'en_classe' AND l -> 'demandeLe' = 'null'::jsonb, 'P1 : en classe ' || coalesce(l::text, 'absent'));

  PERFORM pg_temp.verifier(pg_temp.dans('a_placer', a) AND NOT pg_temp.dans('a_placer', e) AND NOT pg_temp.dans('a_placer', k),
    'P1 : vue a_placer');
  PERFORM pg_temp.verifier(pg_temp.dans('demandes', e) AND NOT pg_temp.dans('demandes', a) AND NOT pg_temp.dans('demandes', k),
    'P1 : vue demandes');
  PERFORM pg_temp.verifier(pg_temp.dans('sans_classe', a) AND pg_temp.dans('sans_classe', e), 'P1 : vue sans_classe gardee');
  PERFORM pg_temp.verifier(pg_temp.dans('en_classe', k) AND NOT pg_temp.dans('en_classe', a), 'P1 : vue en_classe');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P2 : les comptes de test sortent de la liste et des compteurs
DO $cas$ DECLARE ad uuid; f uuid; t uuid; a uuid; b uuid; avant jsonb; apres jsonb; BEGIN
  ad := pg_temp.admin();
  a := pg_temp.mk_eleve('Testeur', 'female', 'autonomous', 'adulte', 'francais', 'lecture_lente');
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = t WHERE id = f;
  b := pg_temp.mk_eleve('Enfanttest', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  avant := private.ge_compteurs_situations(CURRENT_DATE);
  PERFORM pg_temp.verifier(pg_temp.dans('tous', a) AND pg_temp.dans('tous', b), 'P2 : visibles avant la marque');
  PERFORM pg_temp.marquer_test(a, ad);
  PERFORM pg_temp.marquer_test(t, ad);
  apres := private.ge_compteurs_situations(CURRENT_DATE);
  PERFORM pg_temp.verifier(NOT pg_temp.dans('tous', a) AND NOT pg_temp.dans('a_placer', a) AND NOT pg_temp.dans('tous', b),
    'P2 : comptes de test encore listes');
  PERFORM pg_temp.verifier((apres ->> 'aPlacer')::integer = (avant ->> 'aPlacer')::integer - 2
    AND (apres ->> 'tous')::integer = (avant ->> 'tous')::integer - 2, 'P2 : compteurs ' || avant::text || ' -> ' || apres::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P3 : chaque compteur egale le total de sa liste
DO $cas$ DECLARE c uuid; s jsonb; v record; total integer; BEGIN
  PERFORM pg_temp.admin();
  PERFORM pg_temp.mk_eleve('Un', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.eleve_e();
  c := pg_temp.classe_c(18, 2);
  s := public.compteurs_gestion_eleves() -> 'eleves' -> 'situations';
  PERFORM pg_temp.verifier(s IS NOT NULL, 'P3 : compteurs_gestion_eleves sans situations');
  FOR v IN SELECT * FROM (VALUES ('a_placer', 'aPlacer'), ('demandes', 'demandes'), ('suspendus', 'bloques'),
                                  ('en_classe', 'enClasse'), ('en_pause', 'enPause'), ('partis', 'partis'),
                                  ('tous', 'tous')) x(vue, cle) LOOP
    total := (public.lister_eleves(v.vue, NULL, '{}'::jsonb, NULL, NULL, 50) ->> 'total')::integer;
    PERFORM pg_temp.verifier(total = (s ->> v.cle)::integer,
      'P3 : ' || v.vue || ' liste ' || total || ' compteur ' || coalesce(s ->> v.cle, 'absent'));
  END LOOP;
  PERFORM pg_temp.verifier((s ->> 'aPlacer')::integer >= 1 AND (s ->> 'demandes')::integer >= 1
    AND (s ->> 'enClasse')::integer >= 2, 'P3 : situations du decor ' || s::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P4 : recherche par telephone (titulaire du foyer ou eleve adulte)
DO $cas$ DECLARE f uuid; t uuid; e uuid; ad uuid; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  UPDATE public.households SET primary_guardian_id = t WHERE id = f;
  e := pg_temp.mk_eleve('Phone', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  ad := pg_temp.mk_eleve('Adulte', 'male', 'autonomous', 'adulte', 'francais', 'lecture_lente');
  PERFORM pg_temp.sans_chiffre(t, 'FXG-SANS-CHIFFRE');
  PERFORM pg_temp.sans_chiffre(e, 'FXE-SANS-CHIFFRE');
  PERFORM pg_temp.telephone(t, 'famille', '+999987654321');
  PERFORM pg_temp.telephone(ad, 'eleve_adulte', '+999111223344');
  PERFORM pg_temp.verifier(pg_temp.dans('tous', e, '87 65 43'), 'P4 : numero du titulaire introuvable');
  PERFORM pg_temp.verifier(pg_temp.dans('tous', e, '+999 98 76 54 32 1'), 'P4 : numero complet introuvable');
  PERFORM pg_temp.verifier(pg_temp.dans('tous', ad, '11-22-33'), 'P4 : numero de l''adulte introuvable');
  PERFORM pg_temp.verifier(NOT pg_temp.dans('tous', e, '876'), 'P4 : trois chiffres ne cherchent pas un numero');
  PERFORM pg_temp.verifier(NOT pg_temp.dans('tous', ad, '87 65 43'), 'P4 : numero d''un autre foyer');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P5 : fuseau a confirmer, filtre et diagnostic
DO $cas$ DECLARE f uuid; g uuid; a uuid; e uuid; l jsonb; d jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  a := pg_temp.mk_eleve('Sansfuseau', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f);
  g := pg_temp.mk_foyer();
  e := pg_temp.eleve_e(g);
  PERFORM pg_temp.verifier((SELECT timezone FROM public.households WHERE id = f) = 'Europe/Paris', 'P5 : decor');
  l := pg_temp.ligne_de(public.lister_eleves('tous', NULL, '{}'::jsonb, NULL, NULL, 200), a);
  PERFORM pg_temp.verifier((l ->> 'fuseauAConfirmer')::boolean, 'P5 : fuseau par defaut non signale ' || l::text);
  l := pg_temp.ligne_de(public.lister_eleves('tous', NULL, '{}'::jsonb, NULL, NULL, 200), e);
  PERFORM pg_temp.verifier(NOT (l ->> 'fuseauAConfirmer')::boolean, 'P5 : fuseau confirme par une demande ' || l::text);
  PERFORM pg_temp.verifier(pg_temp.dans('tous', a, NULL, '{"fuseauAConfirmer": true}')
    AND NOT pg_temp.dans('tous', e, NULL, '{"fuseauAConfirmer": true}'), 'P5 : filtre');
  d := public.diagnostics_eleves_direction();
  PERFORM pg_temp.verifier(d IS NOT NULL, 'P5 : diagnostic');
  PERFORM pg_temp.verifier(d -> 'fuseau' -> 'foyersParisNonConfirme' ? f::text
    AND NOT (d -> 'fuseau' -> 'foyersParisNonConfirme' ? g::text),
    'P5 : le diagnostic suit la meme regle');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P6 : vue inconnue refusee
DO $cas$ DECLARE m text; BEGIN
  PERFORM pg_temp.admin();
  BEGIN
    PERFORM public.lister_eleves('nimporte', NULL, '{}'::jsonb, NULL, NULL, 50);
    m := 'aucune erreur';
  EXCEPTION WHEN OTHERS THEN m := SQLERRM;
  END;
  PERFORM pg_temp.verifier(m <> 'aucune erreur', 'P6 : vue inconnue acceptee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== P7 : le resume du matin porte les situations des eleves
DO $cas$ DECLARE n jsonb; BEGIN
  PERFORM pg_temp.admin();
  PERFORM pg_temp.mk_eleve('Matin', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente');
  PERFORM pg_temp.regler('demandes_creneaux.resume_heure',
    pg_catalog.to_jsonb(extract(hour FROM (pg_catalog.now() AT TIME ZONE 'Europe/Paris'))::integer));
  PERFORM private.cy_tache_horaire();
  SELECT params INTO n FROM public.notifications WHERE evenement = 'creneaux_resume_matin' LIMIT 1;
  PERFORM pg_temp.verifier(n IS NOT NULL, 'P7 : aucun resume envoye alors qu''un eleve est a placer');
  PERFORM pg_temp.verifier((n -> 'eleves' ->> 'aPlacer')::integer >= 1, 'P7 : charge ' || n::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('P7', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT pg_catalog.count(*) FILTER (WHERE ok) || ' cas verts sur ' || pg_catalog.count(*) AS bilan FROM pg_temp.resultats;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'LOT3 ROUGE : des cas echouent'; END IF;
END $verdict$;
