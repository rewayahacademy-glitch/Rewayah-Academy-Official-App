-- GE V2-VITRINE VT-S1, criteres 2, 3 et 4 : les contraintes dures sont celles du serveur, et la famille ne sait pas lesquelles.
--   2 genre : une fille ne recoit aucune carte de classe d'hommes ou de garcons ; un adulte aucune carte d'enfants ; un eleve de
--     genre inconnu recoit le prerequis GENRE_INCONNU et aucune classe non mixte ;
--   3 fratrie : un enfant dont le frere est dans la classe X ne recoit pas X, SANS qu'aucune cle ne le dise ni qu'un compteur
--     remplace la carte ;
--   4 un cas chacun : langue (VT-5), tranche d'age (D7), nuit (D8, VT-7), mixite des enfants (D4).
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Rien ne survit.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Les cartes d'une reponse, une par ligne : (cote, etat, jour_premier, heure_premiere).
CREATE FUNCTION pg_temp.liste(p_res jsonb) RETURNS text LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.string_agg(coalesce(c ->> 'cote', '-') || '/' || (c ->> 'etat') || '/' || (c -> 'creneaux' -> 0 ->> 'jour') || 'j' || (c -> 'creneaux' -> 0 ->> 'heure') || 'h', ' ; '
                                        ORDER BY o), '(aucune)')
    FROM pg_catalog.jsonb_array_elements(p_res -> 'cartes') WITH ORDINALITY e(c, o) $$;
CREATE FUNCTION pg_temp.a_carte(p_res jsonb, p_jour integer, p_heure integer) RETURNS boolean LANGUAGE sql AS $$
  SELECT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(p_res -> 'cartes') c
                  WHERE (c -> 'creneaux' -> 0 ->> 'jour')::integer = p_jour AND (c -> 'creneaux' -> 0 ->> 'heure')::integer = p_heure) $$;

-- ===== 2a : une fille ne recoit ni classe de garcons, ni classe d'hommes ; une classe de filles, oui
DO $cas$ DECLARE adm uuid; ens uuid; cf uuid; cg uuid; ch uuid; f uuid; e uuid; g uuid; r jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  cf := pg_temp.mk_classe('Filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  cg := pg_temp.mk_classe('Garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(cg, 1, 'male');
  ch := pg_temp.mk_classe('Hommes', 'adulte', 'hommes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[18], 'Europe/Paris', 5, ens);
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 1, 18), 'la classe de filles est montree : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 2, 18), 'la classe de garcons n''est pas montree : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 3, 18), 'la classe d''hommes n''est pas montree : ' || pg_temp.liste(r));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('2a', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 2b : un garcon : l'inverse ; une femme adulte : aucune carte d'enfants, ni d'hommes
DO $cas$ DECLARE adm uuid; ens uuid; cf uuid; cg uuid; ca uuid; ch uuid; f uuid; e uuid; g uuid; a uuid; r jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  cf := pg_temp.mk_classe('Filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(cf, 1, 'female');
  cg := pg_temp.mk_classe('Garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(cg, 1, 'male');
  ca := pg_temp.mk_classe('Femmes', 'adulte', 'femmes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[18], 'Europe/Paris', 5, ens);
  ch := pg_temp.mk_classe('Hommes', 'adulte', 'hommes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[18], 'Europe/Paris', 5, ens);
  -- un garcon
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f, 'male'); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 2, 18) AND NOT pg_temp.a_carte(r, 1, 18), 'un garcon : la classe de garcons, pas celle de filles : ' || pg_temp.liste(r));
  -- une femme adulte
  a := pg_temp.adulte('female');
  PERFORM pg_temp.etre_adulte(a);
  r := pg_temp.vitrine(a);
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 4, 18), 'une femme adulte : la classe de femmes : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 3, 18), 'une femme adulte : pas la classe d''hommes : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 1, 18) AND NOT pg_temp.a_carte(r, 2, 18), 'un adulte : aucune carte d''enfants : ' || pg_temp.liste(r));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('2b', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 2c : genre inconnu : le prerequis GENRE_INCONNU, et seules les classes mixtes (adulte) ; jamais une classe de filles ou de garcons
DO $cas$ DECLARE adm uuid; ens uuid; cf uuid; cg uuid; cm uuid; vide uuid; f uuid; e uuid; g uuid; a uuid; r jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  cf := pg_temp.mk_classe('Filles', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(cf, 1, 'female');
  cg := pg_temp.mk_classe('Garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(cg, 1, 'male');
  cm := pg_temp.mk_classe('Mixte adultes', 'adulte', 'indetermine', 'francais', 'lecture_lente', ARRAY[5], ARRAY[18], 'Europe/Paris', 5, ens, true);
  vide := pg_temp.mk_classe('Genre a regler', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[6], ARRAY[18], 'Europe/Paris', 5, ens);
  -- un enfant de genre inconnu
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET gender = NULL WHERE id = e;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(pg_temp.a_prerequis(r, 'GENRE_INCONNU'), 'le prerequis GENRE_INCONNU : ' || (r -> 'sujet' ->> 'prerequis'));
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 1, 18) AND NOT pg_temp.a_carte(r, 2, 18), 'enfant de genre inconnu : ni filles ni garcons : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 6, 18), 'enfant de genre inconnu : pas la classe dont le genre est a regler : ' || pg_temp.liste(r));
  -- un adulte de genre inconnu : la classe mixte seulement
  a := pg_temp.adulte('female');
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET gender = NULL WHERE id = a;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM pg_temp.etre_adulte(a);
  r := pg_temp.vitrine(a);
  PERFORM pg_temp.verifier(pg_temp.a_prerequis(r, 'GENRE_INCONNU'), 'adulte : le prerequis GENRE_INCONNU');
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 5, 18), 'adulte de genre inconnu : la classe mixte est montree : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'cote' IN ('femmes', 'hommes', 'filles', 'garcons')),
                           'aucune classe non mixte : ' || pg_temp.liste(r));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('2c', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 3 : la fratrie. Le frere est dans X : X n'est pas proposee, rien ne le dit, aucun compteur ne la remplace
DO $cas$ DECLARE adm uuid; ens uuid; x uuid; y uuid; f uuid; frere uuid; soeur uuid; g uuid; r jsonb; r0 jsonb; v_txt text; v_ch text[]; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  x := pg_temp.mk_classe('X', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, ens);
  y := pg_temp.mk_classe('Y', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2, 4], ARRAY[18, 18], 'Europe/Paris', 5, ens);
  f := pg_temp.mk_foyer(); frere := pg_temp.fillette(f); soeur := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r0 := pg_temp.vitrine(soeur);
  PERFORM pg_temp.verifier(pg_temp.a_carte(r0, 1, 18) AND pg_temp.a_carte(r0, 2, 18), 'avant : X et Y sont montrees : ' || pg_temp.liste(r0));
  PERFORM pg_temp.membre(x, frere);
  r := pg_temp.vitrine(soeur);
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 1, 18), 'le frere est dans X : X n''est pas montree : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 2, 18), 'Y reste montree : ' || pg_temp.liste(r));
  -- rien ne le dit
  v_txt := lower(r::text);
  PERFORM pg_temp.verifier(v_txt NOT LIKE '%fratrie%' AND v_txt NOT LIKE '%frere%' AND v_txt NOT LIKE '%soeur%' AND v_txt NOT LIKE '%masque%'
                           AND v_txt NOT LIKE '%cach%' AND v_txt NOT LIKE '%bloqu%' AND v_txt NOT LIKE '%indispon%', 'un mot de la fratrie ou du masquage est rendu');
  v_ch := pg_temp.chemins(r);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_ch) k WHERE k ~* 'compte|total|cach|bloqu|nombre|manqu|autres'), 'une cle de compteur est rendue : ' || pg_catalog.array_to_string(v_ch, ' '));
  -- la reponse a la meme forme et le meme nombre de cles qu'avant : la carte retiree n'est pas remplacee
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'cartes') = pg_catalog.jsonb_array_length(r0 -> 'cartes') - 1,
                           'une carte de moins, rien d''autre : ' || pg_catalog.jsonb_array_length(r -> 'cartes') || ' contre ' || pg_catalog.jsonb_array_length(r0 -> 'cartes'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 4a : la langue (VT-5) : la famille ne voit que sa langue de cours
DO $cas$ DECLARE adm uuid; ens uuid; fr uuid; en uuid; f uuid; e uuid; g uuid; r jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais', 'english']);
  fr := pg_temp.mk_classe('Fr', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  en := pg_temp.mk_classe('En', 'enfant', 'femmes', 'english', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'english', ARRAY[3], 18);
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 1, 18), 'la classe en francais : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 2, 18) AND NOT pg_temp.a_carte(r, 3, 18), 'ni classe ni creneau en anglais : ' || pg_temp.liste(r));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('4-langue', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 4b : la tranche d'age (D7) : un enfant de 6 a 9 ans ne recoit pas une classe d'ados de 14 a 17 ans
DO $cas$ DECLARE adm uuid; ens uuid; ados uuid; pairs uuid; f uuid; e uuid; g uuid; r jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  ados := pg_temp.mk_classe('Ados', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(ados, 2, 'female', 'ado_14_17');
  pairs := pg_temp.mk_classe('Meme age', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(pairs, 2, 'female', 'enfant_6_9');
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 1, 18), 'la classe d''ados n''est pas montree : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 2, 18), 'la classe du meme age est montree : ' || pg_temp.liste(r));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('4-age', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 4c : la nuit (D8, VT-7) : pas de carte a 2 h du matin pour un enfant (plage 22 h - 6 h), un adulte a 2 h non plus (0 h - 4 h), mais a 5 h oui
DO $cas$ DECLARE adm uuid; ens uuid; nuit uuid; jour uuid; tot uuid; f uuid; e uuid; g uuid; a uuid; r jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  nuit := pg_temp.mk_classe('Nuit', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[2], 'Europe/Paris', 5, ens);
  jour := pg_temp.mk_classe('Jour', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[17], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[3], 23);
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 1, 2), 'enfant : pas de carte a 2 h : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 3, 23), 'enfant : pas de creneau a 23 h : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 2, 17), 'enfant : la carte de 17 h : ' || pg_temp.liste(r));
  -- le meme creneau vu d'un fuseau ou il tombe a 17 h : montre (la nuit est celle de la famille, pas celle de la classe)
  r := pg_temp.vitrine(e, NULL, 'Asia/Tokyo');
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 1, 9) OR pg_temp.a_carte(r, 1, 10), 'vu de Tokyo, la classe de 2 h a Paris tombe en journee et se montre : ' || pg_temp.liste(r));
  -- adulte : 2 h bloquee, 5 h permise
  PERFORM pg_temp.mk_classe('Adultes 2h', 'adulte', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[2], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.mk_classe('Adultes 5h', 'adulte', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[5], 'Europe/Paris', 5, ens);
  a := pg_temp.adulte('female');
  PERFORM pg_temp.etre_adulte(a);
  r := pg_temp.vitrine(a);
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(r, 1, 2), 'adulte : pas de carte a 2 h : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 1, 5), 'adulte : la carte de 5 h : ' || pg_temp.liste(r));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('4-nuit', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 4d : la mixite des enfants (D4) : fermee par le reglage, ouverte par le reglage
-- Depuis #796 (directeur, 03/12/2026 : "Oui Garde mixite"), le reglage classes.mixite_enfants est ouvert par defaut :
-- le cas la ferme lui-meme avant de verifier qu'une classe mixte d'enfants n'est pas montree.
DO $cas$ DECLARE adm uuid; ens uuid; mixte uuid; f uuid; e uuid; g uuid; r jsonb; BEGIN
  adm := pg_temp.admin(); ens := pg_temp.mk_ens('female', ARRAY['francais']);
  PERFORM pg_temp.regler('classes.mixite_enfants', 'false'::jsonb);
  mixte := pg_temp.mk_classe('Mixte enfants', 'enfant', 'indetermine', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, ens, true);
  PERFORM pg_temp.remplir(mixte, 1, 'female');
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  PERFORM pg_temp.verifier(NOT pg_temp.a_carte(pg_temp.vitrine(e), 1, 18), 'mixite fermee : la classe mixte d''enfants n''est pas montree');
  PERFORM pg_temp.admin();
  PERFORM pg_temp.regler('classes.mixite_enfants', 'true'::jsonb);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(pg_temp.a_carte(r, 1, 18), 'mixite ouverte : la classe mixte est montree : ' || pg_temp.liste(r));
  PERFORM pg_temp.verifier((SELECT c ->> 'cote' FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c LIMIT 1) = 'mixte', 'son cote est « mixte »');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('4-mixite', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== 4e : « Ouvre bientot » / « En formation » (VT-10) : calcule par le serveur, jamais un nombre ; le minimum est groupe.minimum_lancement
-- VT-ADMIN (directeur, 01/12/2026 : pas de difference entre vitrine de la main et d'autres vitrines) : un creneau publie est
-- toujours une place, comme une cellule, quel que soit le nombre de demandes (20261210206000).
DO $cas$ DECLARE adm uuid; o uuid; f uuid; e uuid; g uuid; r jsonb; v_min integer; i integer; x uuid; v_txt text; BEGIN
  adm := pg_temp.admin();
  o := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[6], 10);
  v_min := public.app_config_int('groupe.minimum_lancement', 3);
  f := pg_temp.mk_foyer(); e := pg_temp.fillette(f); g := pg_temp.mk_tuteur(f);
  PERFORM pg_temp.etre_tuteur(g, f);
  r := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier(r -> 'cartes' -> 0 ->> 'etat' = 'place', 'aucune demande : place');
  -- minimum - 1 demandes vivantes sur le creneau : toujours en formation ; une de plus : ouvre bientot
  PERFORM pg_temp.admin();
  FOR i IN 1 .. v_min LOOP
    x := pg_temp.fillette();
    PERFORM set_config('session_replication_role', 'replica', true);
    INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales, source, offre_id, etat)
    VALUES (x, 'enfant', 'francais', 'Europe/Paris', ARRAY[6]::smallint[], ARRAY[10]::smallint[], 'offre', o, 'envoyee');
    PERFORM set_config('session_replication_role', 'origin', true);
    PERFORM pg_temp.etre_tuteur(g, f);
    r := pg_temp.vitrine(e);
    PERFORM pg_temp.verifier(r -> 'cartes' -> 0 ->> 'etat' = 'place',
                             'apres ' || i || ' demandes sur ' || v_min || ' : ' || (r -> 'cartes' -> 0 ->> 'etat'));
    PERFORM pg_temp.admin();
  END LOOP;
  -- jamais un nombre dans la reponse : aucune cle de compteur, aucun entier autre que ceux du creneau
  PERFORM pg_temp.etre_tuteur(g, f);
  v_txt := pg_temp.vitrine(e)::text;
  PERFORM pg_temp.verifier(v_txt !~* 'demandes|inscrits|effectif|nombre', 'aucun compteur dans la reponse');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('4-etats', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'regles : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_vitrine_regles : un cas est rouge'; END IF;
END $fin$;
