-- GESTION-CLASSES OF-S4a : scenarios de la migration 20261210202000 (nb_enseignants, nb_langues, langues sur la carte de la
-- vitrine). Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une sous-transaction annulee.
--  A. les comptes : genre, public, langue, creneau, fuseau, candidature d'une autre etape, arabe, recrute et candidat ensemble.
--  B. un enseignant deja occupe a l'heure par une classe ne compte pas ; un recrute au plafond de classes non plus ;
--     la classe de la carte ne rend pas son propre enseignant « occupe ».
--  C. une seance de 90 minutes : un candidat doit avoir declare les DEUX heures touchees.
--  D. le plafond : 22 enseignants se rendent « 21 » (Plus de 20).
--  E. l'arabe est une langue de cours (GUIDE-PRIME, 11/12/2026, le guide prime) ; eleve inconnu ou sans tranche
--     d'age : aucun nombre.
--  F. la liste blanche (trois cles de plus), aucun mot de recrutement, aucun nom, anon refuse, determinisme, la demande
--     des autres familles ne change pas le nombre.
--  K. la mesure : 400 candidats, 70 creneaux publies, une page de 24 cartes.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans la migration 20261210202000.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Un candidat enseignant : voir scenarios_of_s1_entretiens.sql (meme definition, copiee pour que ce fichier se rejoue seul).
CREATE FUNCTION pg_temp.cand(p_genre text, p_langs text[], p_publics text[], p_disp jsonb DEFAULT '[]'::jsonb,
  p_tz text DEFAULT 'Europe/Paris', p_etape text DEFAULT 'verifications', p_etat text DEFAULT 'entretien_a_planifier')
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, ARRAY[]::text[], 'Candidat'); c uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, recue_le)
  VALUES (c, 'enseignant', v, p_genre::public.gender, 'Candidat Fixture', p_etape, p_etat, 'en_cours', 'invitation',
          pg_catalog.clock_timestamp() - interval '1 hour');
  INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
  VALUES (c, 'fixture', pg_catalog.jsonb_build_object(
            'languesExplication', pg_catalog.to_jsonb(p_langs), 'publics', pg_catalog.to_jsonb(p_publics),
            'debutPossible', 'immediat', 'classesSouhaitees', '2', 'fuseauIana', p_tz,
            'disponibilitesDeclarees', p_disp), 'candidat', pg_catalog.clock_timestamp());
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Trois plages (lundi, mercredi, vendredi) de p_debut a p_fin.
CREATE FUNCTION pg_temp.disp3(p_debut text, p_fin text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_catalog.jsonb_build_array(
    pg_catalog.jsonb_build_object('jour', 1, 'debut', p_debut, 'fin', p_fin),
    pg_catalog.jsonb_build_object('jour', 3, 'debut', p_debut, 'fin', p_fin),
    pg_catalog.jsonb_build_object('jour', 5, 'debut', p_debut, 'fin', p_fin)) $$;

-- Un enseignant recrute (enseignant importe : aucune candidature), disponible lundi-mercredi-vendredi a p_h h Paris.
CREATE FUNCTION pg_temp.recrute(p_genre text, p_langs text[], p_h integer DEFAULT 18) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, p_langs, 'Recrute');
BEGIN
  PERFORM pg_temp.mk_dispo(v, ARRAY[1, 3, 5], ARRAY[p_h, p_h, p_h]);
  RETURN v;
END $$;

-- La famille d'une fillette de 6 a 9 ans (ou d'un garcon), connectee comme son tuteur. Rend l'eleve.
CREATE FUNCTION pg_temp.famille(p_genre text DEFAULT 'female', p_langue text DEFAULT 'francais') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); e uuid := pg_temp.fillette(f, p_genre, 'enfant_6_9', p_langue); g uuid := pg_temp.mk_tuteur(f);
BEGIN
  PERFORM pg_temp.etre_tuteur(g, f);
  RETURN e;
END $$;

-- La carte d'une reponse qui commence a ce jour et a cette heure (chez la famille, Paris).
CREATE FUNCTION pg_temp.carte_a(p_res jsonb, p_jour integer, p_heure integer, p_nb integer DEFAULT 3) RETURNS jsonb LANGUAGE sql AS $$
  SELECT c FROM pg_catalog.jsonb_array_elements(p_res -> 'cartes') c
   WHERE (c -> 'creneaux' -> 0 ->> 'jour')::integer = p_jour AND (c -> 'creneaux' -> 0 ->> 'heure')::integer = p_heure
     AND pg_catalog.jsonb_array_length(c -> 'creneaux') = p_nb LIMIT 1 $$;

-- ===== A. Les comptes
DO $cas$ DECLARE adm uuid; e uuid; r jsonb; k jsonb; o uuid; BEGIN
  adm := pg_temp.admin();
  o := pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  -- Comptent en francais : un recrute, un recrute qui parle aussi l'arabe, un candidat a Paris, un candidat a Londres (17 h
  -- a Londres = 18 h a Paris toute l'annee), un candidat qui n'a donne que des heures larges autour de 18 h.
  PERFORM pg_temp.recrute('female', ARRAY['francais']);
  PERFORM pg_temp.recrute('female', ARRAY['ar', 'francais']);
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('18:00', '19:00'));
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9', '10_13'], pg_temp.disp3('17:00', '18:00'), 'Europe/London');
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('08:00', '22:00'));
  -- Ne comptent pas :
  PERFORM pg_temp.recrute('male', ARRAY['francais']);                                             -- le genre
  PERFORM pg_temp.recrute('female', ARRAY['ar']);                                                 -- l'arabe seul (autre langue)
  PERFORM pg_temp.recrute('female', ARRAY['francais'], 19);                                       -- une autre heure
  PERFORM pg_temp.cand('male', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('18:00', '19:00'));  -- le genre (candidat)
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['adultes'], pg_temp.disp3('18:00', '19:00'));  -- le public
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('18:00', '19:00'), 'Europe/Paris',
                       'prequalification', 'a_completer');                                      -- une autre etape
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('18:00', '19:00'), 'America/New_York');  -- 12 h a New York n'est 18 h a Paris que l'hiver
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('20:00', '21:00'), 'Asia/Riyadh');       -- 20 h a Riyad n'est 18 h a Paris que l'hiver
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'],
    '[{"jour":1,"debut":"18:00","fin":"19:00"},{"jour":3,"debut":"18:00","fin":"19:00"}]'::jsonb);  -- deux jours sur trois
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], '[]'::jsonb);                    -- aucune heure donnee
  -- Une autre langue : un recrute en anglais (sa langue ne compte pas pour la carte, mais pour « langues possibles »).
  PERFORM pg_temp.recrute('female', ARRAY['english']);
  -- L'arabe seul chez un candidat : une autre langue de cours (GUIDE-PRIME), pas le francais.
  PERFORM pg_temp.cand('female', ARRAY['ar'], ARRAY['6_9'], pg_temp.disp3('18:00', '19:00'));
  e := pg_temp.famille();
  r := pg_temp.vitrine(e);
  k := pg_temp.carte_a(r, 1, 18);
  PERFORM pg_temp.verifier(k IS NOT NULL, 'la carte du creneau est montree : ' || r::text);
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 5, 'nb_enseignants = 5 attendu : ' || (k ->> 'nb_enseignants'));
  PERFORM pg_temp.verifier((k ->> 'nb_langues')::integer = 3, 'nb_langues = 3 attendu (ar, english, francais) : ' || (k ->> 'nb_langues'));
  PERFORM pg_temp.verifier(k -> 'langues' = '["ar", "english", "francais"]'::jsonb, 'langues = ar, english, francais attendu : ' || (k ->> 'langues'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A-comptes', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A3. Toutes les saisons (20261226397000) : a La Mecque, l'heure ne change pas l'ete ; 18 h a Paris y est 20 h l'hiver et
-- 19 h l'ete. Libre de 19 h a 21 h, un enseignant couvre toute l'annee et compte ; libre une saison, il ne compte pas.
DO $cas$ DECLARE adm uuid; e uuid; r jsonb; k jsonb; v uuid; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.recrute('female', ARRAY['francais']);                                                                  -- compte (Paris)
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('19:00', '21:00'), 'Asia/Riyadh');       -- compte
  v := pg_temp.mk_ens('female', ARRAY['francais'], 'Recrute');
  PERFORM pg_temp.mk_dispo(v, ARRAY[1, 1, 3, 3, 5, 5], ARRAY[19, 20, 19, 20, 19, 20], 'Asia/Riyadh');                    -- compte (recrute)
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('19:00', '20:00'), 'Asia/Riyadh');       -- l'ete seulement
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('20:00', '21:00'), 'Asia/Riyadh');       -- l'hiver seulement
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'],
    '[{"jour":1,"debut":"19:00","fin":"21:00"},{"jour":3,"debut":"19:00","fin":"21:00"},{"jour":5,"debut":"20:00","fin":"21:00"}]'::jsonb,
    'Asia/Riyadh');                                                                                                    -- le vendredi, l'hiver seulement
  e := pg_temp.famille();
  k := pg_temp.carte_a(pg_temp.vitrine(e), 1, 18);
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 3, 'nb_enseignants = 3 attendu : ' || coalesce(k ->> 'nb_enseignants', '-'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A3-toutes-les-saisons', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A4. Un creneau que seule une candidate tient n'est pas demande dans le vide : la demande de la famille arrive a la direction
-- (notification qui ouvre cette demande), et la candidate passe dans « Entretiens a faire en premier », ses heures couvertes.
DO $cas$ DECLARE adm uuid; e uuid; k jsonb; c jsonb; en jsonb; did uuid;
  vb jsonb := '{"creneaux":[{"jour":1,"heure":18},{"jour":3,"heure":18},{"jour":5,"heure":18}],"fuseau":"Europe/Paris"}'; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['6_9'], pg_temp.disp3('19:00', '21:00'), 'Asia/Riyadh');
  e := pg_temp.famille();
  PERFORM pg_temp.photo(e);
  k := pg_temp.carte_a(pg_temp.vitrine(e, vb), 1, 18);
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 1, 'une candidate prete tient le creneau : ' || coalesce(k::text, 'aucune carte'));
  c := pg_temp.choisir(e, k ->> 'carte', gen_random_uuid(), vb);
  PERFORM pg_temp.verifier(c ->> 'code' = 'demande_envoyee', 'la demande part : ' || c::text);
  did := (c -> 'donnees' ->> 'demande')::uuid;
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.notifications n WHERE n.destinataire = adm AND n.evenement = 'creneaux_nouvelles_demandes'
                              AND n.destination = '/admin/operations/demandes-creneaux/' || did::text) = 1, 'la direction est prevenue, la notification ouvre la demande');
  -- Aucun enseignant actif, une candidate a recevoir : la cloche, la liste, la page de la demande et la famille (20261226398000).
  PERFORM pg_temp.verifier((SELECT n.params -> 'actifs' = '0'::jsonb AND n.params -> 'candidats' = '1'::jsonb FROM public.notifications n
                             WHERE n.destinataire = adm AND n.evenement = 'creneaux_nouvelles_demandes'), 'la cloche dit aucun actif, une candidate');
  PERFORM set_config('request.jwt.claim.sub', adm::text, true);
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', adm, 'role', 'authenticated', 'aal', 'aal2',
                       'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  en := public.entretiens_a_faire(10);
  c := public.demandes_par_creneau_direction(NULL, 20) -> 'groupes' -> 0;
  PERFORM pg_temp.verifier((c ->> 'enseignants_possibles')::integer = 1 AND (c ->> 'enseignants_actifs')::integer = 0
                           AND (c ->> 'candidats_a_recevoir')::integer = 1, 'par creneau : ' || c::text);
  c := public.demande_creneau_direction(did);
  PERFORM pg_temp.verifier((c ->> 'enseignants_disponibles')::integer = 1 AND (c ->> 'enseignants_actifs')::integer = 0
                           AND (c ->> 'candidats_a_recevoir')::integer = 1, 'la demande : ' || coalesce(c::text, '-'));
  -- Le resume du matin compte ce creneau ; « la classe peut ouvrir » dit la meme verite.
  UPDATE public.app_config SET value = pg_catalog.to_jsonb(extract(hour FROM (pg_catalog.now() AT TIME ZONE 'Europe/Paris'))::integer)
   WHERE key = 'demandes_creneaux.resume_heure';
  PERFORM private.cy_tache_horaire();
  PERFORM pg_temp.verifier((SELECT n.params -> 'creneaux_sans_actif' = '1'::jsonb FROM public.notifications n
                             WHERE n.destinataire = adm AND n.evenement = 'creneaux_resume_matin'), 'le resume du matin');
  UPDATE public.app_config SET value = '1'::jsonb WHERE key = 'groupe.minimum_lancement';
  PERFORM private.cy_verifier_seuil(did);
  PERFORM pg_temp.verifier((SELECT n.params -> 'actifs' = '0'::jsonb AND n.params -> 'candidats' = '1'::jsonb FROM public.notifications n
                             WHERE n.destinataire = adm AND n.evenement = 'creneaux_classe_peut_ouvrir'), 'la classe peut ouvrir');
  -- La famille ne lit rien de nouveau.
  PERFORM pg_temp.verifier(k::text !~ 'actif|candidat', 'la carte de la famille ne change pas : ' || k::text);
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(en -> 'lignes') = 1 AND en -> 'lignes' -> 0 -> 'principal' ->> 'couvertureHeures' = 'toutes'
                           AND (en -> 'lignes' -> 0 ->> 'personnesDebloquees')::integer = 1, 'la candidate est a recevoir en premier : ' || (en -> 'totaux')::text);
  -- Plus personne, ni enseignant ni candidate, ne tient le creneau : zero et zero, et le resume du matin le compte aussi.
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.candidatures SET genre = 'male';
  UPDATE public.profiles SET gender = 'male' WHERE id IN (SELECT profile_id FROM public.candidatures);
  DELETE FROM public.notifications;
  DELETE FROM private.cy_seuils;
  PERFORM set_config('session_replication_role', 'origin', true);
  PERFORM private.cy_nouvelle_demande(did);
  PERFORM private.cy_verifier_seuil(did);
  PERFORM private.cy_tache_horaire();
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.notifications n WHERE n.destinataire = adm
                              AND n.evenement IN ('creneaux_nouvelles_demandes', 'creneaux_classe_peut_ouvrir')
                              AND n.params -> 'actifs' = '0'::jsonb AND n.params -> 'candidats' = '0'::jsonb) = 2, 'personne : les deux cloches le disent');
  PERFORM pg_temp.verifier((SELECT n.params -> 'creneaux_sans_actif' = '1'::jsonb FROM public.notifications n
                             WHERE n.destinataire = adm AND n.evenement = 'creneaux_resume_matin'), 'personne : le resume du matin compte le creneau');
  -- Le calcul en panne : les trois notifications partent, sans nombre, avec leur phrase ordinaire.
  CREATE OR REPLACE FUNCTION private.cy_enseignants_detail(p_demandes uuid[]) RETURNS jsonb LANGUAGE plpgsql STABLE AS
    $panne$ BEGIN RAISE EXCEPTION 'panne provoquee'; END $panne$;
  DELETE FROM public.notifications;
  DELETE FROM private.cy_seuils;
  PERFORM private.cy_nouvelle_demande(did);
  PERFORM private.cy_verifier_seuil(did);
  PERFORM private.cy_tache_horaire();
  PERFORM pg_temp.verifier((SELECT count(*) FROM public.notifications n WHERE n.destinataire = adm
                              AND n.evenement IN ('creneaux_nouvelles_demandes', 'creneaux_classe_peut_ouvrir', 'creneaux_resume_matin')
                              AND NOT n.params ?| ARRAY['actifs', 'candidats']
                              AND coalesce(n.params -> 'creneaux_sans_actif', '0'::jsonb) = '0'::jsonb) = 3, 'le calcul en panne ne retient aucune notification');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A4-demande-a-la-direction', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A2. Une famille de garcons ne voit que des hommes ; la langue de la famille est celle de la carte
DO $cas$ DECLARE adm uuid; e uuid; r jsonb; k jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'english', ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.recrute('male', ARRAY['francais']);
  PERFORM pg_temp.recrute('male', ARRAY['english']);
  PERFORM pg_temp.recrute('female', ARRAY['francais']);
  PERFORM pg_temp.cand('male', ARRAY['francais', 'english'], ARRAY['6_9'], pg_temp.disp3('18:00', '19:00'));
  e := pg_temp.famille('male');
  r := pg_temp.vitrine(e);
  k := pg_temp.carte_a(r, 1, 18);
  PERFORM pg_temp.verifier(k IS NOT NULL, 'une carte pour le garcon : ' || r::text);
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 2, 'garcon, francais : 2 hommes attendus : ' || (k ->> 'nb_enseignants'));
  PERFORM pg_temp.verifier((k ->> 'nb_langues')::integer = 2, 'nb_langues = 2 : ' || (k ->> 'nb_langues'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A2-garcon', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. Occupation, plafond de classes, classe de la carte
DO $cas$ DECLARE adm uuid; e uuid; r jsonb; k jsonb; tA uuid; tB uuid; tC uuid; tD uuid; tE uuid; c uuid; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  -- tA : une classe le lundi a 18 h : occupe, ne compte pas.
  tA := pg_temp.recrute('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Occupee', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1], ARRAY[18], 'Europe/Paris', 5, tA);
  -- tB : une classe le mardi a 20 h : libre aux heures de la carte, compte.
  tB := pg_temp.recrute('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Libre', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[20], 'Europe/Paris', 5, tB);
  -- tC : trois classes (le plafond enseignant.classes_max vaut 3) : plus de place, ne compte pas.
  tC := pg_temp.recrute('female', ARRAY['francais']);
  PERFORM pg_temp.charger(tC, 3);
  -- tD : deux classes, une place : compte.
  tD := pg_temp.recrute('female', ARRAY['francais']);
  PERFORM pg_temp.charger(tD, 2);
  -- tE : une classe d'adultes le mercredi a 17 h (90 minutes : 17 h a 18 h 30) : chevauche 18 h, ne compte pas.
  tE := pg_temp.recrute('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Adultes', 'adulte', 'femmes', 'francais', 'lecture_lente', ARRAY[3], ARRAY[17], 'Europe/Paris', 5, tE);
  e := pg_temp.famille();
  r := pg_temp.vitrine(e);
  k := pg_temp.carte_a(r, 1, 18);
  PERFORM pg_temp.verifier(k IS NOT NULL, 'la carte du creneau est montree');
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 2, 'seuls tB et tD comptent (2) : ' || (k ->> 'nb_enseignants'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-occupe', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

DO $cas$ DECLARE e uuid; r jsonb; k jsonb; t_o uuid; t_x uuid; c uuid; BEGIN
  -- La carte d'une CLASSE : son enseignant (occupe par cette classe meme, et au plafond) se compte, un autre aussi.
  t_o := pg_temp.recrute('female', ARRAY['francais']);
  c := pg_temp.mk_classe('Classe de la carte', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 5, t_o);
  PERFORM pg_temp.remplir(c, 1, 'female');
  PERFORM pg_temp.charger(t_o, 2);
  t_x := pg_temp.recrute('female', ARRAY['francais']);
  e := pg_temp.famille();
  r := pg_temp.vitrine(e);
  k := pg_temp.carte_a(r, 1, 18, 3);
  PERFORM pg_temp.verifier(k IS NOT NULL AND k ->> 'etat' = 'place', 'la carte de la classe est montree : ' || r::text);
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 2, 'son enseignant et un autre : 2 : ' || (k ->> 'nb_enseignants'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B2-classe-de-la-carte', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. Une seance de 90 minutes (adultes) : les deux heures touchees
DO $cas$ DECLARE adm uuid; a uuid; r jsonb; k jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.mk_offre(adm, 'adulte', 'francais', ARRAY[1, 3, 5], 18, 'Europe/Paris', 90);
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['adultes'], pg_temp.disp3('18:00', '19:00'));   -- une heure sur deux : non
  PERFORM pg_temp.cand('female', ARRAY['francais'], ARRAY['adultes'], pg_temp.disp3('18:00', '20:00'));   -- les deux : oui
  PERFORM pg_temp.recrute('female', ARRAY['francais']);                                                   -- heure de debut declaree : oui
  a := pg_temp.adulte('female');
  PERFORM pg_temp.etre_adulte(a);
  r := pg_temp.vitrine(a);
  k := pg_temp.carte_a(r, 1, 18);
  PERFORM pg_temp.verifier(k IS NOT NULL, 'la carte des adultes est montree : ' || r::text);
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 2, 'seance de 90 minutes : 2 attendus : ' || (k ->> 'nb_enseignants'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-90-minutes', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. Le plafond : « Plus de 20 »
DO $cas$ DECLARE adm uuid; e uuid; r jsonb; k jsonb; i integer; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  FOR i IN 1 .. 22 LOOP PERFORM pg_temp.recrute('female', ARRAY['francais']); END LOOP;
  e := pg_temp.famille();
  k := pg_temp.carte_a(pg_temp.vitrine(e), 1, 18);
  PERFORM pg_temp.verifier((k ->> 'nb_enseignants')::integer = 21, '22 enseignants se rendent 21 : ' || (k ->> 'nb_enseignants'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-plafond', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. L'arabe, l'eleve inconnu, l'eleve sans tranche d'age
DO $cas$ DECLARE e uuid; r jsonb; cartes jsonb; inc uuid; BEGIN
  PERFORM pg_temp.recrute('female', ARRAY['ar', 'francais']);
  PERFORM pg_temp.recrute('female', ARRAY['ar']);
  e := pg_temp.famille();
  cartes := pg_catalog.jsonb_build_array(
    pg_catalog.jsonb_build_object('jeton', 'a', 'langue', 'ar', 'groupe', NULL,
      'creneaux', '[{"jour":1,"heure":18,"duree":60,"fuseau":"Europe/Paris"},{"jour":3,"heure":18,"duree":60,"fuseau":"Europe/Paris"},{"jour":5,"heure":18,"duree":60,"fuseau":"Europe/Paris"}]'::jsonb),
    pg_catalog.jsonb_build_object('jeton', 'b', 'langue', NULL, 'groupe', NULL,
      'creneaux', '[{"jour":1,"heure":18,"duree":60,"fuseau":"Europe/Paris"},{"jour":3,"heure":18,"duree":60,"fuseau":"Europe/Paris"},{"jour":5,"heure":18,"duree":60,"fuseau":"Europe/Paris"}]'::jsonb));
  r := private.of_nombres_cartes(e, cartes);
  PERFORM pg_temp.verifier((r -> 'a' ->> 'nb_enseignants')::integer = 2, 'carte en arabe : 2 enseignantes arabophones : ' || r::text);
  PERFORM pg_temp.verifier(r -> 'a' -> 'langues' = '["ar", "francais"]'::jsonb, 'l''arabe est une langue possible (guide) : ' || r::text);
  PERFORM pg_temp.verifier((r -> 'b' ->> 'nb_enseignants') IS NULL AND (r -> 'b' ->> 'nb_langues')::integer = 2,
    'carte sans langue : nb_enseignants nul, nb_langues = 2 : ' || r::text);
  PERFORM pg_temp.verifier(private.of_nombres_cartes(gen_random_uuid(), cartes) = '{}'::jsonb, 'eleve inconnu : aucun nombre');
  inc := pg_temp.mk_eleve('Sans age', 'female', 'minor', NULL, 'francais', 'lecture_lente');
  PERFORM pg_temp.verifier(private.of_nombres_cartes(inc, cartes) = '{}'::jsonb, 'eleve sans tranche d''age : aucun nombre');
  PERFORM pg_temp.verifier(private.of_nombres_cartes(e, '[]'::jsonb) = '{}'::jsonb AND private.of_nombres_cartes(e, NULL) = '{}'::jsonb,
    'aucune carte : objet vide');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-arabe-et-inconnus', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== F. La liste blanche, les mots, la porte, le determinisme, les autres familles
DO $cas$ DECLARE adm uuid; e uuid; e2 uuid; r jsonb; r2 jsonb; k jsonb; v_chemins text[]; v_txt text; v_code text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais', ARRAY[1, 3, 5], 18);
  PERFORM pg_temp.recrute('female', ARRAY['francais']);
  PERFORM pg_temp.cand('female', ARRAY['francais', 'english'], ARRAY['6_9'], pg_temp.disp3('18:00', '19:00'));
  e := pg_temp.famille();
  r := pg_temp.vitrine(e);
  v_chemins := pg_temp.chemins(r);
  PERFORM pg_temp.verifier('cartes[].nb_enseignants' = ANY (v_chemins) AND 'cartes[].nb_langues' = ANY (v_chemins)
                           AND 'cartes[].langues' = ANY (v_chemins), 'les trois cles sont rendues : ' || pg_catalog.array_to_string(v_chemins, ' '));
  -- Les seuls chemins rendus sont ceux de la liste blanche de VT-S1 plus les trois nouveaux.
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(v_chemins) x WHERE x ~ 'enseignant|langue' AND x NOT IN (
    'cartes[].enseignant', 'cartes[].enseignant.titre_public', 'cartes[].langue', 'cartes[].langue_secours', 'cartes[].nb_enseignants', 'cartes[].nb_langues',
    'cartes[].langues')), 'une cle d''enseignant ou de langue hors liste');
  v_txt := r::text;
  PERFORM pg_temp.verifier(v_txt !~* 'candidat|recrut|Fixture', 'aucun mot de recrutement ni aucun nom : ' || v_txt);
  PERFORM pg_temp.verifier(v_txt !~ '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', 'aucun identifiant');
  -- Le determinisme : deux appels, la meme reponse.
  PERFORM pg_temp.verifier(pg_temp.vitrine(e) = r, 'deux appels : meme reponse');
  -- Les autres familles : leur demande ne change pas le nombre.
  e2 := pg_temp.famille();
  PERFORM pg_temp.mk_demande(e2, ARRAY[1, 3, 5], ARRAY[18, 18, 18], 'Europe/Paris', 'enfant', 'francais', 'lecture_lente');
  PERFORM pg_temp.etre_tuteur((SELECT p.id FROM public.profiles p WHERE p.role = 'guardian' AND p.household_id = pg_temp.foyer_de(e) LIMIT 1), pg_temp.foyer_de(e));
  r2 := pg_temp.vitrine(e);
  PERFORM pg_temp.verifier((pg_temp.carte_a(r2, 1, 18) ->> 'nb_enseignants') = (pg_temp.carte_a(r, 1, 18) ->> 'nb_enseignants'),
    'la demande d''une autre famille ne change pas le nombre');
  -- La porte : anon n'a pas le droit d'executer, ni la fonction privee.
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'public.vitrine_pour_eleve(uuid,text,jsonb,text,integer)', 'EXECUTE'), 'anon : vitrine_pour_eleve');
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'private.of_nombres_cartes(uuid,jsonb)', 'EXECUTE')
                           AND NOT has_function_privilege('authenticated', 'private.of_nombres_cartes(uuid,jsonb)', 'EXECUTE'),
    'la fonction privee n''est executable ni par anon ni par authenticated');
  v_code := pg_temp.erreur_de('SET LOCAL ROLE anon; SELECT public.vitrine_pour_eleve(''' || e || ''')');
  RESET ROLE;
  PERFORM pg_temp.verifier(v_code = '42501', 'anon refuse (42501) : ' || v_code);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN RESET ROLE; INSERT INTO pg_temp.resultats VALUES ('F-liste-blanche', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== K. La mesure : 400 candidats, 70 creneaux publies, une page de 24 cartes (vitrine.cartes_max)
DO $cas$ DECLARE adm uuid; e uuid; i integer; r jsonb; t0 timestamptz; ms numeric[] := '{}'; v_p text; n integer; kk jsonb; BEGIN
  adm := pg_temp.admin();
  FOR i IN 0 .. 69 LOOP
    PERFORM pg_temp.mk_offre(adm, 'enfant', 'francais',
      CASE i % 3 WHEN 0 THEN ARRAY[1, 3, 5] WHEN 1 THEN ARRAY[2, 4, 6] ELSE ARRAY[3, 6, 7] END, 7 + ((i % 48) / 3) % 16,
      CASE WHEN i < 48 THEN 'Europe/Paris' ELSE 'Europe/London' END);
  END LOOP;
  FOR i IN 1 .. 400 LOOP
    PERFORM pg_temp.cand((ARRAY['male', 'female'])[1 + i % 2],
      CASE i % 5 WHEN 0 THEN ARRAY['francais'] WHEN 1 THEN ARRAY['english'] WHEN 2 THEN ARRAY['francais', 'english'] WHEN 3 THEN ARRAY['ar'] ELSE ARRAY['poular'] END,
      CASE i % 4 WHEN 0 THEN ARRAY['6_9', '10_13'] WHEN 1 THEN ARRAY['10_13', '14_17'] WHEN 2 THEN ARRAY['6_9'] ELSE ARRAY['adultes'] END,
      pg_catalog.jsonb_build_array(
        pg_catalog.jsonb_build_object('jour', 1 + i % 7, 'debut', lpad((6 + i % 14)::text, 2, '0') || ':00', 'fin', lpad((8 + i % 14)::text, 2, '0') || ':00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 2) % 7, 'debut', lpad((6 + i % 14)::text, 2, '0') || ':00', 'fin', lpad((9 + i % 14)::text, 2, '0') || ':00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 4) % 7, 'debut', lpad((6 + i % 14)::text, 2, '0') || ':00', 'fin', lpad((8 + i % 14)::text, 2, '0') || ':00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 1) % 7, 'debut', '08:00', 'fin', '22:00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 3) % 7, 'debut', '08:00', 'fin', '22:00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 5) % 7, 'debut', '08:00', 'fin', '22:00'),
        pg_catalog.jsonb_build_object('jour', 1 + (i + 6) % 7, 'debut', '08:00', 'fin', '22:00'),
        pg_catalog.jsonb_build_object('jour', 1 + i % 7, 'debut', '18:00', 'fin', '20:00')),
      (ARRAY['Europe/Paris', 'Asia/Riyadh', 'Europe/London', 'America/New_York'])[1 + i % 4]);
  END LOOP;
  FOR i IN 1 .. 8 LOOP PERFORM pg_temp.recrute('female', ARRAY['francais', 'english'], 8 + i); END LOOP;
  e := pg_temp.famille();
  -- Un appel a blanc (plans), puis cinq mesures.
  r := pg_temp.vitrine(e, NULL, NULL, 24);
  FOR i IN 1 .. 5 LOOP
    t0 := clock_timestamp();
    r := pg_temp.vitrine(e, NULL, NULL, 24);
    ms := ms || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
  END LOOP;
  n := pg_catalog.jsonb_array_length(r -> 'cartes');
  SELECT pg_catalog.count(*) INTO i FROM pg_catalog.jsonb_array_elements(r -> 'cartes') c WHERE (c ->> 'nb_enseignants')::integer > 0;
  PERFORM pg_temp.verifier(n = 24, 'une page de 24 cartes : ' || n);
  v_p := 'cartes ' || n || ', avec au moins un enseignant ' || i || ' ; ms (5 mesures, tri) : ' ||
         (SELECT pg_catalog.string_agg(round(x, 1)::text, ' ' ORDER BY x) FROM pg_catalog.unnest(ms) x);
  RAISE NOTICE 'MESURE : %', v_p;
  PERFORM pg_temp.verifier((SELECT max(x) FROM pg_catalog.unnest(ms) x) < 2000, 'une page de la vitrine depasse 2 s : ' || v_p);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('K-mesure', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'of_s4a : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_of_s4a : un cas est rouge'; END IF;
END $fin$;
