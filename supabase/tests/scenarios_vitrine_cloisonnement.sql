-- GE V2-VITRINE VT-S1, critere 1 : le cloisonnement et la liste blanche de cles.
--   * deux familles A et B : A ne lit pas la vitrine de l'eleve de B (42501) ; un enseignant, un compte sans role non plus ;
--   * la reponse de A pour son enfant ne porte QUE les cles d'une liste ecrite en dur (comparaison recursive des chemins) ;
--   * aucun identifiant (classe, offre, enseignant, eleve, foyer) ni nombre d'inscrits dans le texte de la reponse ;
--   * aucune des cles interdites (classe_id, offre, groupe, effectif, places, capacite, score, rang, bande, blocages...).
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Rien ne survit.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

DO $cas$ DECLARE
  adm uuid; fa uuid; fb uuid; ea uuid; eb uuid; ga uuid; gb uuid; ens uuid; c1 uuid; c2 uuid; cb uuid; o1 uuid; o2 uuid;
  r jsonb; v_txt text; v_chemins text[]; v_code text; v_hors text[];
  v_permis text[] := ARRAY[
    'cartes', 'cartes[].carte', 'cartes[].conseillee', 'cartes[].cote', 'cartes[].creneaux', 'cartes[].creneaux[].duree',
    'cartes[].creneaux[].heure', 'cartes[].creneaux[].jour', 'cartes[].creneaux[].minute', 'cartes[].creneaux[].varie_selon_saison',
    'cartes[].enseignant', 'cartes[].enseignant.titre_public', 'cartes[].etat', 'cartes[].langue', 'cartes[].langue_secours', 'cartes[].langues',
    'cartes[].nb_enseignants', 'cartes[].nb_langues', 'cartes[].raisons', 'cartes[].dernieres_places', -- CY-S1 (01/12/2026) : booleen, moins d'une classe de places
    'cartes[].ouvre_plus_vite', -- VT-DEMANDE-RANG (03/12/2026) : booleen, des demandes vivantes sur le creneau, jamais leur nombre
    'cartes[].raisons[].code', 'cartes[].raisons[].sens',
    'page', 'page.curseur_suivant', 'page.fin', 'page.taille',
    'suite', 'suite.code',
    'sujet', 'sujet.fuseau', 'sujet.prenom', 'sujet.prerequis', 'sujet.prerequis[].code', 'sujet.type_public',
    'sujet.voeu', 'sujet.voeu.creneaux', 'sujet.voeu.creneaux[].heure', 'sujet.voeu.creneaux[].jour', 'sujet.voeu.mode',
    'version'];
  v_interdit text[] := ARRAY['classe_id', 'offre', 'offre_id', 'groupe', 'groupe_id', 'effectif', 'places', 'capacite', 'score',
    'completude', 'rang', 'bande', 'blocages', 'reserves', 'teacher_id', 'enseignant_id', 'id', 'foyer', 'numero', 'libelle', 'prenom_enseignant'];
BEGIN
  adm := pg_temp.admin();
  ens := pg_temp.mk_ens('female', ARRAY['francais']);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.teacher_profiles SET titre = 'sayyida' WHERE profile_id = ens;
  PERFORM set_config('session_replication_role', 'origin', true);
  -- Le decor : une classe de filles avec une place (lundi, mercredi, vendredi 18 h), une autre le mardi, une de garcons, deux offres.
  c1 := pg_temp.mk_classe('Classe C1', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(c1, 3, 'female');
  c2 := pg_temp.mk_classe('Classe C2', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[20], 'Europe/Paris', 5, NULL);
  cb := pg_temp.mk_classe('Classe garcons', 'enfant', 'hommes', 'francais', 'lecture_lente', ARRAY[4], ARRAY[17], 'Europe/Paris', 5, ens);
  PERFORM pg_temp.remplir(cb, 2, 'male');
  o1 := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[6], 10);
  o2 := pg_temp.mk_offre(adm, 'adulte', 'francais', ARRAY[6], 11);

  fa := pg_temp.mk_foyer(); fb := pg_temp.mk_foyer();
  ea := pg_temp.fillette(fa); eb := pg_temp.fillette(fb);
  ga := pg_temp.mk_tuteur(fa); gb := pg_temp.mk_tuteur(fb);
  PERFORM pg_temp.mk_demande(ea, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');

  -- 1.1 A lit la vitrine de son enfant : des cartes, rien que les cles permises.
  PERFORM pg_temp.etre_tuteur(ga, fa);
  r := pg_temp.vitrine(ea);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'cartes') >= 3, 'A voit au moins 3 cartes : ' || pg_catalog.jsonb_array_length(r -> 'cartes'));
  v_chemins := pg_temp.chemins(r);
  SELECT coalesce(pg_catalog.array_agg(x ORDER BY x), '{}') INTO v_hors FROM pg_catalog.unnest(v_chemins) x WHERE NOT (x = ANY (v_permis));
  PERFORM pg_temp.verifier(pg_catalog.cardinality(v_hors) = 0, 'cles hors liste blanche : ' || pg_catalog.array_to_string(v_hors, ', '));
  PERFORM pg_temp.verifier('cartes[].enseignant.titre_public' = ANY (v_chemins), 'le titre public de l''enseignant est rendu (etat place)');
  PERFORM pg_temp.verifier('cartes[].creneaux[].varie_selon_saison' = ANY (v_chemins), 'les creneaux sont rendus');
  -- aucune cle interdite, a aucune profondeur
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_chemins) x
                                        WHERE pg_catalog.regexp_replace(x, '^.*[.]', '') = ANY (v_interdit)),
    'une cle interdite est rendue');
  -- aucun identifiant ni nombre d'inscrits dans le texte
  v_txt := r::text;
  PERFORM pg_temp.verifier(v_txt !~ '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', 'un identifiant (uuid) apparait dans la reponse');
  PERFORM pg_temp.verifier(position(c1::text in v_txt) = 0 AND position(c2::text in v_txt) = 0 AND position(cb::text in v_txt) = 0
                           AND position(o1::text in v_txt) = 0 AND position(o2::text in v_txt) = 0 AND position(ens::text in v_txt) = 0
                           AND position(ea::text in v_txt) = 0 AND position(fa::text in v_txt) = 0, 'un identifiant connu apparait dans la reponse');
  -- les trois etats en mots : une classe avec enseignant, une classe en attente, un creneau publie
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'etat' = 'place'), 'un etat place');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'etat' = 'ouvre_bientot'), 'un etat ouvre_bientot (classe en attente d''enseignant)');
  PERFORM pg_temp.verifier(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'etat' = 'place' AND c -> 'enseignant' = 'null'::jsonb), 'un creneau publie : une place sans enseignant (VT-ADMIN, 01/12/2026)');
  -- les cartes sont des creneaux : jamais deux cartes pour le meme creneau, jamais la classe de garcons, jamais l'offre des adultes
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(r -> 'cartes') = 3, 'trois cartes exactement : ' || pg_catalog.jsonb_array_length(r -> 'cartes'));
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE c ->> 'cote' IN ('garcons', 'hommes')), 'aucune carte de garcons');

  -- 1.2 A ne lit pas l'eleve de B
  v_code := pg_temp.vitrine_erreur(eb);
  PERFORM pg_temp.verifier(v_code = '42501', 'A pour l''eleve de B : 42501, obtenu ' || v_code);
  -- 1.3 B lit le sien, A ne le voit pas dans le sien
  PERFORM pg_temp.etre_tuteur(gb, fb);
  r := pg_temp.vitrine(eb);
  PERFORM pg_temp.verifier(r -> 'sujet' ->> 'prenom' = 'Enfant', 'B lit la vitrine de son enfant');
  v_code := pg_temp.vitrine_erreur(ea);
  PERFORM pg_temp.verifier(v_code = '42501', 'B pour l''eleve de A : 42501, obtenu ' || v_code);
  -- 1.4 un enseignant, la direction, un compte sans role : refuses
  PERFORM set_config('request.jwt.claim.sub', ens::text, true);
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', ens, 'role', 'authenticated',
    'app_metadata', pg_catalog.jsonb_build_object('role', 'teacher'))::text, true);
  v_code := pg_temp.vitrine_erreur(ea);
  PERFORM pg_temp.verifier(v_code = '42501', 'un enseignant : 42501, obtenu ' || v_code);
  PERFORM pg_temp.admin();
  v_code := pg_temp.vitrine_erreur(ea);
  PERFORM pg_temp.verifier(v_code = '42501', 'la direction n''a pas cette porte : 42501, obtenu ' || v_code);
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM set_config('request.jwt.claims', '{}', true);
  v_code := pg_temp.vitrine_erreur(ea);
  PERFORM pg_temp.verifier(v_code = '42501', 'sans compte : 42501, obtenu ' || v_code);
  -- 1.5 parametres invalides : 22023
  PERFORM pg_temp.etre_tuteur(ga, fa);
  PERFORM pg_temp.verifier(pg_temp.vitrine_erreur(ea, 0) = '22023' AND pg_temp.vitrine_erreur(ea, 25) = '22023', 'p_taille hors de 1 a 24 : 22023');
  -- 1.6 curseur perime ou etranger : erreur nommee
  PERFORM pg_temp.verifier(pg_temp.vitrine_erreur(ea, 12, 'pas-un-curseur') = 'P0001', 'curseur invalide : P0001 (VitrineCurseurPerime)');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'cloisonnement : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_vitrine_cloisonnement : un cas est rouge'; END IF;
END $fin$;
