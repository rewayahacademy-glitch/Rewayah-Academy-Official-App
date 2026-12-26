-- VT-ADMIN-S : scenarios de la migration 20261210206000 (la vitrine d'un profil pour la direction).
-- Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une sous-transaction annulee.
--  0. l'installation : droits, STABLE, catalogue des gestes.
--  A. un profil voit d'abord la classe ouverte, puis les places (creneau publie, cellules), sans doublon ; ce sont les cartes
--     de la famille d'un eleve de ce profil, dans le meme ordre, plus sorte, offre et groupe.
--  B. un creneau publie a la main et une cellule ne different que par leur sorte (et l'offre pour la direction).
--  C. une famille n'ouvre pas la vitrine d'un profil (42501) ; parametres invalides (22023).
--  D. of_nombres_cartes est inchange pour un eleve (valeurs attendues ecrites a la main) et egal au calcul du profil.
--  E. une famille choisit un creneau publie : la reponse porte l'etat `place`, et la demande s'ecrit comme avant (source offre).
--  K. la mesure : 400 candidats, 8 recrutes, 12 creneaux publies (objectif : moins d'une seconde).
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans les migrations VT-ADMIN.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Un candidat enseignant pret (etape verifications) : meme definition que scenarios_of_s4a.sql et scenarios_vt_stock.sql.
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

-- Deux candidates francaises (6-9 ans), libres tous les jours de 8 h a 22 h ; la seconde parle aussi anglais.
CREATE FUNCTION pg_temp.decor() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
  PERFORM pg_temp.cand('female', ARRAY['francais', 'english'], ARRAY['6_9', '10_13'], pg_temp.disp(ARRAY[1,2,3,4,5,6,7], '08:00', '22:00'));
END $$;

-- Une fillette de 6 a 9 ans SANS niveau declare (comme un profil), photo, connectee comme son tuteur. Rend l'eleve.
CREATE FUNCTION pg_temp.famille() RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); e uuid; g uuid := pg_temp.mk_tuteur(f);
BEGIN
  e := pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_6_9', 'francais', NULL, f, true);
  PERFORM pg_temp.photo(e);
  PERFORM pg_temp.etre_tuteur(g, f);
  RETURN e;
END $$;

-- La vitrine d'un profil, comme la direction (role authenticated, JWT deja pose).
CREATE FUNCTION pg_temp.profil(p_cohorte text DEFAULT 'enfant_6_9', p_genre text DEFAULT 'female', p_langue text DEFAULT 'francais',
  p_fuseau text DEFAULT 'Europe/Paris', p_voeu jsonb DEFAULT NULL, p_curseur text DEFAULT NULL, p_taille integer DEFAULT 24)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE r jsonb;
BEGIN
  SET LOCAL ROLE authenticated;
  r := public.vitrine_profil_direction(p_cohorte, p_genre, p_langue, p_fuseau, p_voeu, p_curseur, p_taille);
  RESET ROLE;
  RETURN r;
EXCEPTION WHEN OTHERS THEN
  RESET ROLE;
  RAISE;
END $$;

-- La carte de la direction sans ce que la famille ne voit pas.
CREATE FUNCTION pg_temp.sans(p_cartes jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.jsonb_agg(c.x - 'sorte' - 'offre' - 'groupe' ORDER BY c.o), '[]'::jsonb)
    FROM pg_catalog.jsonb_array_elements(p_cartes) WITH ORDINALITY c(x, o) $$;
-- La carte d'une sorte donnee (la premiere).
CREATE FUNCTION pg_temp.de_sorte(p_cartes jsonb, p_sorte text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT c.x FROM pg_catalog.jsonb_array_elements(p_cartes) WITH ORDINALITY c(x, o) WHERE c.x ->> 'sorte' = p_sorte ORDER BY c.o LIMIT 1 $$;
-- Le jeton interne d'une sorte donnee pour un eleve (lu en superutilisateur, comme le recalcul du choix).
CREATE FUNCTION pg_temp.jeton(p_eleve uuid, p_sorte text) RETURNS text LANGUAGE sql AS $$
  SELECT c ->> 'jeton' FROM pg_catalog.jsonb_array_elements(
    private.vitrine_completer(private.vitrine_cartes(p_eleve, 'Europe/Paris', NULL), p_eleve, 'Europe/Paris', NULL) -> 'cartes') c
   WHERE c ->> 'sorte' = p_sorte LIMIT 1 $$;

-- ===== 0. L'installation
DO $cas$ BEGIN
  PERFORM pg_temp.verifier(
    has_function_privilege('authenticated', 'public.vitrine_profil_direction(text,text,text,text,jsonb,text,integer)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.vitrine_profil_direction(text,text,text,text,jsonb,text,integer)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.of_nombres_profil(text,text,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.vitrine_sujet(uuid,jsonb)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'private.of_nombres_profil(text,text,jsonb)', 'EXECUTE'), 'droits');
  PERFORM pg_temp.verifier((SELECT count(*) FROM pg_proc WHERE oid = 'public.vitrine_profil_direction(text,text,text,text,jsonb,text,integer)'::regprocedure
    AND provolatile = 's' AND prosecdef) = 1, 'la porte est STABLE, SECURITY DEFINER');
  PERFORM pg_temp.verifier((SELECT count(*) FROM private.gestes_catalogue WHERE nom = 'vitrine_profil_direction'
    AND capacite = 'classes.voir' AND lecture) = 1, 'catalogue des gestes');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('0-installation', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A et B. La classe ouverte d'abord, puis les places ; les cartes de la famille ; creneau publie = cellule
DO $cas$ DECLARE adm uuid; t uuid; c uuid; o uuid; e uuid; r jsonb; rf jsonb; k jsonb; v_x jsonb; v_y jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.decor();
  o := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  c := pg_temp.mk_classe('Ouverte', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2, 4, 6], ARRAY[19, 19, 19], 'Europe/Paris', 5, t);
  PERFORM pg_temp.remplir(c, 1, 'female');
  -- Une classe de garcons et une classe pleine ne se montrent pas a une fillette.
  PERFORM pg_temp.mk_classe('Garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[1, 2, 3], ARRAY[17, 17, 17], 'Europe/Paris', 5,
                            pg_temp.mk_ens('male', ARRAY['francais'], 'Titulaire'));
  PERFORM pg_temp.remplir(pg_temp.mk_classe('Pleine', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[3, 5, 7], ARRAY[10, 10, 10],
                            'Europe/Paris', 2, pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire')), 2, 'female');
  PERFORM pg_temp.admin();
  r := pg_temp.profil();
  k := r -> 'cartes';
  PERFORM pg_temp.verifier(k -> 0 ->> 'sorte' = 'classe' AND k -> 0 ->> 'groupe' = c::text AND k -> 0 ->> 'etat' = 'place'
    AND k -> 0 -> 'offre' = 'null'::jsonb, 'A : la classe ouverte d''abord : ' || (k -> 0)::text);
  PERFORM pg_temp.verifier(k -> 1 ->> 'sorte' = 'creneau' AND k -> 1 ->> 'offre' = o::text AND k -> 1 -> 'groupe' = 'null'::jsonb,
    'A : puis le creneau publie : ' || (k -> 1)::text);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(k) = 24 AND (SELECT bool_and(x ->> 'sorte' = 'cellule' AND x -> 'offre' = 'null'::jsonb
    AND x -> 'groupe' = 'null'::jsonb) FROM pg_catalog.jsonb_array_elements(k) WITH ORDINALITY q(x, n) WHERE q.n > 2), 'A : puis les cellules');
  PERFORM pg_temp.verifier((SELECT count(DISTINCT x ->> 'carte') FROM pg_catalog.jsonb_array_elements(k) x) = 24, 'A : sans doublon');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(k) x WHERE x ->> 'groupe' IS NOT NULL AND x ->> 'groupe' <> c::text),
    'A : ni la classe de garcons ni la classe pleine');
  PERFORM pg_temp.verifier(r -> 'sujet' = '{"cohorte":"enfant_6_9","type_public":"enfant","genre":"female","langue":"francais","fuseau":"Europe/Paris","voeu":{"mode":"inconnu","creneaux":[]}}'::jsonb,
    'A : le sujet minimal : ' || (r -> 'sujet')::text);
  PERFORM pg_temp.verifier(r -> 'page' ->> 'curseur_suivant' IS NOT NULL
    AND (pg_temp.profil(p_curseur => r -> 'page' ->> 'curseur_suivant') -> 'cartes' -> 0 ->> 'sorte') = 'cellule', 'A : la page suivante');
  -- La famille d'une fillette de ce profil voit les memes cartes, dans le meme ordre, sans sorte, offre, groupe.
  e := pg_temp.famille();
  rf := pg_temp.vitrine(e, NULL, 'Europe/Paris', 24);
  PERFORM pg_temp.verifier(pg_temp.sans(k) = rf -> 'cartes' AND r -> 'page' = rf -> 'page',
    'A : les cartes de la famille : ' || pg_temp.sans(k)::text || ' / ' || (rf -> 'cartes')::text);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(rf -> 'cartes') x WHERE x ? 'sorte' OR x ? 'offre' OR x ? 'groupe'),
    'A : la famille ne lit ni sorte, ni offre, ni classe');
  -- B. Le creneau publie a la main et une cellule : memes cles, memes valeurs, sauf la carte, ses jours, sa sorte et son offre.
  v_x := k -> 1; v_y := k -> 2;
  PERFORM pg_temp.verifier((SELECT array_agg(z ORDER BY z) FROM jsonb_object_keys(v_x) z) = (SELECT array_agg(z ORDER BY z) FROM jsonb_object_keys(v_y) z),
    'B : memes cles');
  PERFORM pg_temp.verifier(v_x - 'carte' - 'creneaux' - 'sorte' - 'offre' = v_y - 'carte' - 'creneaux' - 'sorte' - 'offre',
    'B : memes valeurs : ' || v_x::text || ' / ' || v_y::text);
  PERFORM pg_temp.verifier(v_x ->> 'etat' = 'place' AND (v_x ->> 'nb_enseignants')::integer = 2, 'B : le creneau publie est une place, deux enseignants');
  -- Le meme ordre avec un voeu simule (classement par l'horaire) : la famille et le profil.
  rf := pg_temp.vitrine(e, '{"creneaux":[{"jour":1,"heure":18},{"jour":3,"heure":18},{"jour":5,"heure":18}]}'::jsonb, 'Europe/Paris', 24);
  PERFORM pg_temp.admin();
  r := pg_temp.profil(p_voeu => '{"creneaux":[{"jour":1,"heure":18},{"jour":3,"heure":18},{"jour":5,"heure":18}]}'::jsonb);
  PERFORM pg_temp.verifier(r -> 'cartes' -> 0 ->> 'sorte' = 'creneau', 'A : avec le voeu du creneau publie, il passe en tete');
  PERFORM pg_temp.verifier(pg_temp.sans(r -> 'cartes') = rf -> 'cartes', 'A : avec un voeu, les memes cartes');
  PERFORM pg_temp.verifier(r -> 'sujet' -> 'voeu' ->> 'mode' = 'simule', 'A : le voeu simule');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A-B-profil', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. Une famille n'entre pas ; parametres invalides
DO $cas$ DECLARE e uuid; BEGIN
  PERFORM pg_temp.decor();
  e := pg_temp.famille();
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT pg_temp.profil()') = '42501', 'C : la famille n''ouvre pas la vitrine d''un profil');
  PERFORM pg_temp.admin();
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT pg_temp.profil(''enfant_3_5'')') = '22023', 'C : tranche inconnue');
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT pg_temp.profil(p_genre => ''autre'')') = '22023', 'C : genre inconnu');
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT pg_temp.profil(p_langue => ''klingon'')') = '22023', 'C : langue inconnue');
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT pg_temp.profil(p_fuseau => ''Mars/Base'')') = '22023', 'C : fuseau inconnu');
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT pg_temp.profil(p_taille => 25)') = '22023', 'C : taille');
  PERFORM pg_temp.verifier(pg_temp.erreur_de('SELECT pg_temp.profil(p_voeu => ''{"creneaux":[]}''::jsonb)') = '22023', 'C : voeu mal forme');
  -- Un adulte homme anglophone : aucune carte d'enfant.
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(pg_temp.profil('adulte_18_plus', 'male', 'english') -> 'cartes') x
    WHERE x ->> 'langue' <> 'english'), 'C : un adulte anglophone ne voit que sa langue');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-droits', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. of_nombres_cartes inchange pour un eleve
DO $cas$ DECLARE e uuid; v_c jsonb; v_r jsonb; BEGIN
  PERFORM pg_temp.decor();
  e := pg_temp.famille();
  v_c := '[{"jeton":"a","langue":"francais","groupe":null,"creneaux":[{"jour":1,"heure":18,"duree":60,"fuseau":"Europe/Paris"},{"jour":3,"heure":18,"duree":60,"fuseau":"Europe/Paris"},{"jour":5,"heure":18,"duree":60,"fuseau":"Europe/Paris"}]},
           {"jeton":"b","langue":"english","groupe":null,"creneaux":[{"jour":2,"heure":20,"duree":60,"fuseau":"Europe/Paris"}]},
           {"jeton":"c","langue":"francais","groupe":null,"creneaux":[{"jour":2,"heure":23,"duree":60,"fuseau":"Europe/Paris"}]}]';
  v_r := private.of_nombres_cartes(e, v_c);
  PERFORM pg_temp.verifier(v_r = '{"a":{"nb_enseignants":2,"nb_actifs":0,"nb_candidats":2,"nb_langues":2,"langues":["english","francais"]},
                                    "b":{"nb_enseignants":1,"nb_actifs":0,"nb_candidats":1,"nb_langues":2,"langues":["english","francais"]},
                                    "c":{"nb_enseignants":0,"nb_actifs":0,"nb_candidats":0,"nb_langues":0,"langues":[]}}'::jsonb, 'D : les nombres de l''eleve : ' || v_r::text);
  PERFORM pg_temp.verifier(v_r = private.of_nombres_profil('female', 'enfant_6_9', v_c), 'D : le meme calcul pour le profil');
  PERFORM pg_temp.verifier(private.of_nombres_profil('male', 'enfant_6_9', v_c) -> 'a' ->> 'nb_enseignants' = '0', 'D : un garcon : aucune candidate');
  PERFORM pg_temp.verifier(private.of_nombres_profil('autre', 'enfant_6_9', v_c) = '{}'::jsonb
    AND private.of_nombres_profil('female', NULL, v_c) = '{}'::jsonb AND private.of_nombres_cartes(NULL, v_c) = '{}'::jsonb, 'D : sans genre ou tranche : rien');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-nombres', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. Le choix d'un creneau publie par la famille : etat `place`, demande inchangee (source offre)
DO $cas$ DECLARE adm uuid; o uuid; e uuid; r jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.decor();
  o := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  e := pg_temp.famille();
  r := pg_temp.choisir(e, pg_temp.jeton(e, 'creneau'));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r -> 'donnees' ->> 'etat' = 'place', 'E : le creneau publie choisi : ' || r::text);
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM public.demandes_horaires_famille d WHERE d.eleve_id = e AND d.source = 'offre'
    AND d.offre_id = o AND d.etat = 'envoyee'), 'E : une demande source offre');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-choix-creneau', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== K. La mesure : 400 candidats, 8 recrutes, 12 creneaux publies (comme scenarios_vt_stock.sql, cas K)
DO $cas$ DECLARE adm uuid; e uuid; i integer; r jsonb; t0 timestamptz; ms numeric[] := '{}'; mf numeric[] := '{}'; v_p text; BEGIN
  adm := pg_temp.admin();
  FOR i IN 0 .. 11 LOOP
    PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais',
      CASE i % 3 WHEN 0 THEN ARRAY[1, 3, 5] WHEN 1 THEN ARRAY[2, 4, 6] ELSE ARRAY[3, 6, 7] END, 16 + i % 5);
  END LOOP;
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
  FOR i IN 1 .. 8 LOOP
    PERFORM pg_temp.mk_dispo(pg_temp.mk_ens('female', ARRAY['francais', 'english'], 'Recrute'), ARRAY[1, 3, 5], ARRAY[8 + i, 8 + i, 8 + i]);
  END LOOP;
  e := pg_temp.famille();
  r := pg_temp.vitrine(e, NULL, 'Europe/Paris', 24);   -- a blanc (plans)
  FOR i IN 1 .. 3 LOOP
    t0 := clock_timestamp();
    r := pg_temp.vitrine(e, NULL, 'Europe/Paris', 24);
    mf := mf || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  PERFORM pg_temp.admin();
  r := pg_temp.profil();
  FOR i IN 1 .. 5 LOOP
    t0 := clock_timestamp();
    r := pg_temp.profil();
    ms := ms || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'cartes') = 24, 'K : 24 cartes');
  v_p := 'profil ms=' || ms::text || ' ; famille ms=' || mf::text;
  RAISE NOTICE 'VT-ADMIN mesure : %', v_p;
  PERFORM pg_temp.verifier((SELECT max(x) FROM pg_catalog.unnest(ms) x) < 1000, 'K : la vitrine d''un profil depasse 1 s : ' || v_p);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('K-mesure', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'vt_admin : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_vt_admin : un cas est rouge'; END IF;
END $fin$;
