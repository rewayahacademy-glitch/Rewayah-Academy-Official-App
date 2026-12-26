-- HORAIRES-MINUTES, suite (zone CL) : scenarios de la migration 20261210216000_horaires_minutes_classes.
-- Prenoms et noms FICTIFS ; aucun nom reel. Chaque cas est une sous-transaction annulee.
--  0. installation : colonnes, contraintes (minute 20 refusee), aides privees sans droit pour authenticated ni anon.
--  A. creer une classe a 18:30 depuis la feuille de la direction (creer_classe_creneaux_admin), avec enseignant : la classe
--     et ses creneaux portent 30, toutes les seances commencent a 18:30 (heure de Paris) ; minute 20 refusee ; sans minute,
--     rien ne change (18:00).
--  B. le geste creer_classe (origine main), sans enseignant : la classe attend son enseignant, a 18:30 ; l'enseignant
--     affecte plus tard (changer_enseignant_classe), les seances naissent a 18:30 ; l'horloge de la classe dit 18:30 et la
--     salle s'ouvre sur la seance de 18:30 (seance_a_rejoindre).
--  C. le regroupement : deux familles a 18:30 ont la meme cle, une famille a 18:00 du meme jour une autre ; "Creer la
--     classe" refuse 18:30 avec 18:00 (creneaux_differents) ; propose a 18:30 pour deux familles ; la classe creee depuis
--     les demandes, sans enseignant, est a 18:30 ; la famille la lit a 18:30 (classes_attente_enseignant_foyer) ; une
--     famille d'Inde (Asia/Kolkata, 22:30) qui vise 18:00 a Paris a la cle des familles de Paris a 18:00.
--  D. les lectures et le moteur : la liste des classes (cl_creneaux_de) dit la minute ; le jeton d'une classe a 18:30 est
--     celui de 18:30 ; une classe a l'heure pleine garde exactement son jeton et sa carte d'avant (aucune cle "minute").
--  E. les lecteurs de l'horaire : la liste de la direction (classes_admin_page) et les classes de l'enseignant (mes_groupes_v)
--     rendent minute_local ; mes_groupes_v garde security_barrier et ses droits ; mes_groupes_famille_v n'a pas bouge.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Doit TOMBER sans 20261210216000.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql
-- LOT1-A (13/12/2026) : le seuil est le seul reglage groupe.minimum_lancement (4 en production) ; le cas C
-- regroupe deux familles, il le regle donc a 2. Tout est dans une transaction annulee : le scenario qui passe apres sur la
-- meme base retrouve le reglage, meme quand celui-ci echoue.
BEGIN;
UPDATE public.app_config SET value = '2'::jsonb WHERE key = 'groupe.minimum_lancement';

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
CREATE FUNCTION pg_temp.redevenir_admin(p_admin uuid) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', p_admin, 'role', 'authenticated',
      'app_metadata', pg_catalog.jsonb_build_object('role', 'admin'))::text, true);
  PERFORM set_config('request.jwt.claim.sub', p_admin::text, true);
END $$;
-- Une famille (tuteur titulaire, enfant avec photo) ; rend l'eleve.
CREATE FUNCTION pg_temp.fam(p_fuseau text DEFAULT 'Europe/Paris') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE f uuid := pg_temp.mk_foyer(); e uuid; g uuid;
BEGIN
  e := pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, true);
  PERFORM pg_temp.photo(e);
  g := pg_temp.mk_tuteur(f);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.households SET primary_guardian_id = g, timezone = p_fuseau WHERE id = f;
  UPDATE auth.users SET email = 'tuteur-' || g::text || '@exemple.invalid' WHERE id = g;
  UPDATE public.student_profiles SET annee_naissance = 2018 WHERE profile_id = e;
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN e;
END $$;
CREATE FUNCTION pg_temp.tuteur_de(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT h.primary_guardian_id FROM public.profiles p JOIN public.households h ON h.id = p.household_id WHERE p.id = p_eleve $$;
CREATE FUNCTION pg_temp.foyer(p_eleve uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT p.household_id FROM public.profiles p WHERE p.id = p_eleve $$;
-- Une demande, declencheurs actifs, a p_heure:p_minute dans p_fuseau, les memes jours.
CREATE FUNCTION pg_temp.dem(p_eleve uuid, p_jours integer[], p_heure integer, p_minute integer DEFAULT 0,
  p_fuseau text DEFAULT 'Europe/Paris') RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  INSERT INTO public.demandes_horaires_famille (eleve_id, type_public, langue_code, fuseau_iana, jours, heures_locales,
                                                minutes_locales, source, niveau_declare)
  VALUES (p_eleve, 'enfant', 'francais', p_fuseau, p_jours::smallint[],
          pg_catalog.array_fill(p_heure, ARRAY[pg_catalog.cardinality(p_jours)])::smallint[],
          CASE WHEN p_minute <> 0 THEN pg_catalog.array_fill(p_minute, ARRAY[pg_catalog.cardinality(p_jours)])::smallint[] END,
          'personnalisee', 'lecture_lente')
  RETURNING id INTO v;
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.cle(p_d uuid) RETURNS text LANGUAGE sql AS $$
  SELECT v.cle FROM private.cy_vivantes(NULL, NULL, NULL, NULL) v WHERE v.id = p_d $$;
-- Les debuts (heure de Paris, HH24:MI) des seances vivantes d'une classe, distincts.
CREATE FUNCTION pg_temp.debuts(p_classe uuid) RETURNS text[] LANGUAGE sql AS $$
  SELECT coalesce(pg_catalog.array_agg(DISTINCT pg_catalog.to_char(s.started_at AT TIME ZONE 'Europe/Paris', 'HH24:MI')),
                  '{}'::text[])
    FROM public.sessions s WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL $$;
CREATE FUNCTION pg_temp.nb_seances(p_classe uuid) RETURNS integer LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.sessions s WHERE s.groupe_id = p_classe AND s.deleted_at IS NULL $$;
CREATE FUNCTION pg_temp.feuille(p_ens uuid, p_creneaux text) RETURNS uuid LANGUAGE sql AS $$
  SELECT (pg_temp.q(pg_catalog.format(
    'SELECT to_jsonb(public.creer_classe_creneaux_admin(%L::uuid, %L, NULL, NULL::smallint, %L, %L::jsonb, %L))',
    p_ens, 'enfant', 'Europe/Paris', p_creneaux, 'femmes')) #>> '{}')::uuid $$;

-- ===== 0. L'installation
DO $cas$ DECLARE v_code text; v_c uuid; BEGIN
  PERFORM pg_temp.admin();
  PERFORM pg_temp.verifier(
    (SELECT a.attnotnull AND pg_catalog.pg_get_expr(d.adbin, d.adrelid) = '0'
       FROM pg_catalog.pg_attribute a JOIN pg_catalog.pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum
      WHERE a.attrelid = 'public.groupes'::regclass AND a.attname = 'minute_local')
    AND (SELECT a.attnotnull FROM pg_catalog.pg_attribute a
          WHERE a.attrelid = 'public.groupe_creneaux'::regclass AND a.attname = 'minute_local'), 'colonnes NOT NULL DEFAULT 0');
  v_c := pg_temp.mk_classe('HMC controle', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[17],
                           'Europe/Paris', 5, NULL);
  v_code := pg_temp.erreur_de(pg_catalog.format('UPDATE public.groupes SET minute_local = 20 WHERE id = %L', v_c));
  PERFORM pg_temp.verifier(v_code = '23514', 'minute 20 refusee sur la classe : ' || v_code);
  v_code := pg_temp.erreur_de(pg_catalog.format(
    'INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local, minute_local) VALUES (%L, 3, 9, 50)', v_c));
  PERFORM pg_temp.verifier(v_code = '23514', 'minute 50 refusee sur le creneau : ' || v_code);
  PERFORM pg_temp.verifier(
    NOT has_function_privilege('authenticated', 'private.hmc_instant(integer,integer,integer,text,integer,timestamptz)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'private.hmc_instant(integer,integer,integer,text,integer,timestamptz)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.hmc_minute(uuid,integer,integer)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.hmc_creneaux_classe(jsonb,uuid)', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.horloge_classe(uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)', 'EXECUTE'),
    'droits des aides');
  -- A la minute 0, l'instant est exactement celui d'avant.
  PERFORM pg_temp.verifier(private.hmc_instant(3, 18, 0, 'Europe/Paris', 2, now())
                           = public.instant_creneau_reference(3, 18, 'Europe/Paris', 2, now())
    AND private.hmc_instant(3, 18, 30, 'Europe/Paris', 2, now())
        = public.instant_creneau_reference(3, 18, 'Europe/Paris', 2, now()) + interval '30 minutes',
    'hmc_instant : minute 0 identique, minute 30 decalee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('0-installation', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== A. La feuille de la direction : une classe a 18:30, avec enseignant
DO $cas$ DECLARE adm uuid; t uuid; t2 uuid; c uuid; c0 uuid; v_code text; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Titulaire');
  c := pg_temp.feuille(t, '[{"jour":1,"heure":18,"minute":30,"duree":60},{"jour":4,"heure":18,"minute":30,"duree":60}]');
  PERFORM pg_temp.verifier((SELECT g.minute_local = 30 AND g.hour_local = 18 AND g.teacher_id = t AND g.etat = 'active'
                              FROM public.groupes g WHERE g.id = c), 'la classe porte 18:30 et son enseignant');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FILTER (WHERE gc.minute_local = 30) = 2 AND pg_catalog.count(*) = 2
                              FROM public.groupe_creneaux gc WHERE gc.groupe_id = c), 'ses deux creneaux portent 30');
  PERFORM pg_temp.verifier(pg_temp.nb_seances(c) > 0 AND pg_temp.debuts(c) = ARRAY['18:30'],
    'toutes les seances commencent a 18:30 : ' || pg_temp.debuts(c)::text);
  PERFORM pg_temp.verifier((SELECT pg_catalog.bool_and(s.ended_at - s.started_at = interval '60 minutes')
                              FROM public.sessions s WHERE s.groupe_id = c), 'et durent 60 minutes');
  -- Une minute hors du quart d'heure est refusee ; aucune classe n'est creee.
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT pg_temp.feuille(%L, %L)', t,
              '[{"jour":2,"heure":18,"minute":20,"duree":60}]'));
  PERFORM pg_temp.verifier(v_code = '22023', 'minute 20 : CreneauxInvalides (22023) : ' || v_code);
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT pg_temp.feuille(%L, %L)', t,
              '[{"jour":2,"heure":18,"minute":"trente","duree":60}]'));
  PERFORM pg_temp.verifier(v_code = '22023', 'minute en lettres : ' || v_code);
  -- Sans minute : comme avant (18:00).
  t2 := pg_temp.mk_ens('female', ARRAY['francais'], 'Autre');
  c0 := pg_temp.feuille(t2, '[{"jour":3,"heure":18,"duree":60}]');
  PERFORM pg_temp.verifier((SELECT g.minute_local = 0 FROM public.groupes g WHERE g.id = c0)
    AND pg_temp.debuts(c0) = ARRAY['18:00'], 'sans minute : 18:00 : ' || pg_temp.debuts(c0)::text);
  -- Une seance a 18:30 de l'enseignant chevauche une classe a 19:00 du meme jour : refus (controle a la minute).
  v_code := pg_temp.erreur_de(pg_catalog.format('SELECT pg_temp.feuille(%L, %L)', t,
              '[{"jour":1,"heure":19,"duree":60}]'));
  PERFORM pg_temp.verifier(v_code <> 'aucune erreur', '18:30-19:30 puis 19:00 pour le meme enseignant : refuse : ' || v_code);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('A-feuille-18h30', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B. Le geste creer_classe, sans enseignant, puis l'enseignant affecte plus tard
DO $cas$ DECLARE adm uuid; t uuid; c uuid; r jsonb; h jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe(%L, %L::jsonb, %L, %L::uuid)', 'main',
         '{"type_public":"enfant","genre":"femmes","langue":"francais","creneaux":[{"jour":2,"heure":18,"minute":30,"duree":60}]}',
         'classe a 18:30 sans enseignant', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'attend_enseignant')::boolean, 'creer_classe : ' || r::text);
  c := (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.verifier((SELECT g.minute_local = 30 AND g.etat = 'en_attente_enseignant' FROM public.groupes g WHERE g.id = c)
    AND pg_temp.nb_seances(c) = 0, 'en attente d''enseignant, a 18:30, sans seance');
  -- L'enseignant, disponible a 18 h le mardi (le predicat compte encore a l'heure pleine : limite ecrite).
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Plus tard');
  PERFORM pg_temp.mk_dispo(t, ARRAY[2], ARRAY[18]);
  r := pg_temp.q(pg_catalog.format('SELECT public.changer_enseignant_classe(%L::uuid, %L::uuid, %L, %L::uuid)', c, t,
         'l''enseignante est trouvee', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'changer_enseignant_classe : ' || r::text);
  PERFORM pg_temp.verifier(pg_temp.nb_seances(c) > 0 AND pg_temp.debuts(c) = ARRAY['18:30'],
    'les seances naissent a 18:30 : ' || pg_temp.debuts(c)::text);
  -- L'horloge de la classe dit 18:30 a l'heure de la classe.
  h := pg_temp.q(pg_catalog.format('SELECT to_jsonb(x) FROM public.horloge_classe(%L) x', c));
  PERFORM pg_temp.verifier(h ->> 'heure_groupe' = '18:30', 'horloge de la classe : ' || coalesce(h::text, 'rien'));
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B-geste-puis-enseignant', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== B2. La salle s'ouvre sur la seance de 18:30 (seance_a_rejoindre, a l'heure figee)
-- La classe a cours dans trois jours, a l'heure de Paris : un jour fixe (le vendredi) etait « en cours » une heure par semaine, et la
-- salle rendait alors, a raison, la seance du jour au lieu de la prochaine.
DO $cas$ DECLARE adm uuid; t uuid; c uuid; v_s uuid; v_debut timestamptz; v_avant integer;
  v_jour integer := EXTRACT(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::integer; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Salle');
  c := pg_temp.feuille(t, pg_catalog.format('[{"jour":%s,"heure":18,"minute":30,"duree":60}]', v_jour));
  SELECT s.started_at INTO v_debut FROM public.sessions s WHERE s.groupe_id = c ORDER BY s.started_at LIMIT 1;
  v_avant := pg_temp.nb_seances(c);
  -- L'instant de reference de la salle est now() : la premiere occurrence de ce jour a 18:30 est v_debut.
  v_s := (pg_temp.q(pg_catalog.format('SELECT to_jsonb(public.seance_a_rejoindre(%L))', c)) #>> '{}')::uuid;
  PERFORM pg_temp.verifier(v_s IS NULL OR v_s = (SELECT s.id FROM public.sessions s WHERE s.groupe_id = c AND s.started_at = v_debut),
    'seance_a_rejoindre rend la seance de 18:30 ou rien (salle pas encore ouverte)');
  PERFORM pg_temp.verifier(pg_temp.nb_seances(c) = v_avant AND pg_temp.debuts(c) = ARRAY['18:30'],
    'aucune seance a 18:00 creee a cote : ' || pg_temp.debuts(c)::text);
  PERFORM pg_temp.verifier(private.hmc_instant(v_jour, 18, 30, 'Europe/Paris', 0, now()) = v_debut,
    'la prochaine occurrence a 18:30 est la premiere seance posee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('B2-salle-18h30', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== C. Le regroupement des demandes a la minute
DO $cas$ DECLARE adm uuid; e1 uuid; e2 uuid; e3 uuid; e4 uuid; d1 uuid; d2 uuid; d3 uuid; d4 uuid; r jsonb; c uuid; a jsonb;
  l jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  e1 := pg_temp.fam(); e2 := pg_temp.fam(); e3 := pg_temp.fam(); e4 := pg_temp.fam('Asia/Kolkata');
  d1 := pg_temp.dem(e1, ARRAY[1, 3], 18, 30);
  d2 := pg_temp.dem(e2, ARRAY[1, 3], 18, 30);
  d3 := pg_temp.dem(e3, ARRAY[1, 3], 18, 0);
  PERFORM pg_temp.verifier(pg_temp.cle(d1) IS NOT NULL AND pg_temp.cle(d1) = pg_temp.cle(d2),
    'deux familles a 18:30 : la meme cle');
  PERFORM pg_temp.verifier(pg_temp.cle(d3) IS NOT NULL AND pg_temp.cle(d3) <> pg_temp.cle(d1), '18:00 : une autre cle');
  PERFORM pg_temp.verifier(private.cy_cle_demande(d1) = private.cy_cle_demande(d2)
    AND private.cy_cle_demande(d1) <> private.cy_cle_demande(d3), 'cy_cle_demande suit la meme regle');
  -- Inde (UTC+5:30, sans heure d'ete) : 22:30 a Kolkata = 18:00 a Paris en hiver, 19:00 en ete. La cle compare les
  -- instants aux quatre semaines de reference : la meme que Paris 18:00 quand ils coincident, jamais celle de 18:30.
  d4 := pg_temp.dem(e4, ARRAY[1, 3], 22, 30, 'Asia/Kolkata');
  PERFORM pg_temp.verifier(pg_temp.cle(d4) IS NOT NULL AND pg_temp.cle(d4) <> pg_temp.cle(d1),
    'Kolkata 22:30 : une cle, jamais celle de Paris 18:30');
  -- "Creer la classe" : 18:30 avec 18:00, refuse.
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, NULL, NULL, %L, %L)',
         ARRAY[d1, d3], 'melange', gen_random_uuid()));
  PERFORM pg_temp.verifier(r ->> 'code' = 'creneaux_differents', '18:30 avec 18:00 : ' || r::text);
  -- Le geste est propose sur la ligne d'une demande a 18:30 (deux familles).
  l := (SELECT x FROM pg_catalog.jsonb_array_elements(
          pg_temp.q('SELECT public.demandes_creneaux_direction(''toutes'', NULL, 100)') -> 'lignes') x
         WHERE x ->> 'id' = d1::text);
  PERFORM pg_temp.verifier(l -> 'gestes' ? 'creer_classe_depuis_demandes'
    AND (l ->> 'familles_meme_creneau')::integer = 2, 'ligne a 18:30 : ' || coalesce(l::text, 'absente'));
  -- La classe a 18:30, sans enseignant.
  r := pg_temp.q(pg_catalog.format('SELECT public.creer_classe_depuis_demandes(%L, NULL, NULL, %L, %L)',
         ARRAY[d1, d2], 'deux familles a 18:30', gen_random_uuid()));
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean, 'creer_classe_depuis_demandes : ' || r::text);
  c := (r -> 'donnees' -> 'classe' ->> 'id')::uuid;
  PERFORM pg_temp.verifier((SELECT g.minute_local = 30 AND g.hour_local = 18 AND g.timezone_iana = 'Europe/Paris'
                              FROM public.groupes g WHERE g.id = c)
    AND (SELECT pg_catalog.count(*) = 2 AND pg_catalog.bool_and(gc.minute_local = 30 AND gc.hour_local = 18)
           FROM public.groupe_creneaux gc WHERE gc.groupe_id = c), 'la classe et ses deux creneaux a 18:30');
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) = 2 FROM public.groupe_membres m WHERE m.groupe_id = c AND m.left_at IS NULL),
    'les deux enfants y sont places');
  -- La famille lit 18:30 (accueil "Classe confirmee, enseignant a venir").
  PERFORM pg_temp.etre_tuteur(pg_temp.tuteur_de(e1), pg_temp.foyer(e1));
  a := pg_temp.q('SELECT coalesce(jsonb_agg(to_jsonb(x)), ''[]''::jsonb) FROM public.classes_attente_enseignant_foyer() x');
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(a) = 1
    AND a -> 0 -> 'creneaux' -> 0 ->> 'minute' = '30'
    AND pg_catalog.to_char(((a -> 0 -> 'creneaux' -> 0 ->> 'prochaine')::timestamptz) AT TIME ZONE 'Europe/Paris', 'HH24:MI') = '18:30',
    'la famille lit 18:30 : ' || a::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('C-regroupement', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== D. Les lectures et le moteur
DO $cas$ DECLARE adm uuid; t uuid; c uuid; c0 uuid; j jsonb; m integer[]; m0 integer[]; v_l date[] := private.moteur_lundis();
  k jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Lectures');
  c := pg_temp.feuille(t, '[{"jour":6,"heure":10,"minute":45,"duree":60}]');
  c0 := pg_temp.mk_classe('HMC heure pleine', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[2], ARRAY[17],
                          'Europe/Paris', 5, NULL);
  SELECT x.creneaux INTO j FROM private.cl_creneaux_de(ARRAY[c]) x(id, creneaux);
  PERFORM pg_temp.verifier(j -> 0 ->> 'minute' = '45' AND j -> 0 ->> 'heure' = '10', 'liste des classes : ' || j::text);
  SELECT x.creneaux INTO j FROM private.cl_creneaux_de(ARRAY[c0]) x(id, creneaux);
  PERFORM pg_temp.verifier(j -> 0 ->> 'minute' = '0', 'heure pleine : minute 0 : ' || j::text);
  -- Le jeton du moteur : 10:45 pour la classe a la minute ; exactement celui d'avant a l'heure pleine.
  SELECT mc.m INTO m FROM private.moteur_classes() mc WHERE mc.id = c;
  SELECT mc.m INTO m0 FROM private.moteur_classes() mc WHERE mc.id = c0;
  PERFORM pg_temp.verifier(m = private.moteur_minutes_ref(v_l, 6, 10, 'Europe/Paris', 45), 'jeton 10:45 : ' || m::text);
  PERFORM pg_temp.verifier(m0 = private.moteur_minutes_ref(v_l, 2, 17, 'Europe/Paris'), 'jeton a l''heure pleine inchange');
  -- La carte : "minute" pour la classe a la minute, aucune cle "minute" a l'heure pleine.
  k := private.hmc_creneaux_classe(private.moteur_creneaux_json(ARRAY[6], ARRAY[10], ARRAY[60], 'Europe/Paris'), c);
  PERFORM pg_temp.verifier(k -> 0 ->> 'minute' = '45', 'carte 10:45 : ' || k::text);
  k := private.hmc_creneaux_classe(private.moteur_creneaux_json(ARRAY[2], ARRAY[17], ARRAY[60], 'Europe/Paris'), c0);
  PERFORM pg_temp.verifier(NOT (k -> 0 ? 'minute'), 'carte a l''heure pleine sans minute : ' || k::text);
  PERFORM pg_temp.verifier(private.hmc_creneaux_classe('[{"jour":2,"heure":17}]'::jsonb, NULL) = '[{"jour":2,"heure":17}]'::jsonb,
    'carte d''un creneau publie : inchangee');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('D-lectures-moteur', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== E. Les lecteurs de l'horaire
DO $cas$ DECLARE adm uuid; t uuid; c uuid; c0 uuid; j jsonb; BEGIN
  adm := pg_temp.admin();
  PERFORM pg_temp.redevenir_admin(adm);
  t := pg_temp.mk_ens('female', ARRAY['francais'], 'Lectrice');
  c := pg_temp.feuille(t, '[{"jour":3,"heure":18,"minute":30,"duree":60}]');
  c0 := pg_temp.feuille(t, '[{"jour":5,"heure":9,"duree":60}]');
  -- La liste de la direction.
  j := pg_temp.q('SELECT public.classes_admin_page(1, 100)');
  PERFORM pg_temp.verifier((SELECT (l ->> 'minute_local')::integer = 30 AND (l ->> 'hour_local')::integer = 18
                              FROM pg_catalog.jsonb_array_elements(j -> 'lignes') l WHERE l ->> 'groupe_id' = c::text),
    'classes_admin_page : 18:30 : ' || j::text);
  PERFORM pg_temp.verifier((SELECT (l ->> 'minute_local')::integer = 0
                              FROM pg_catalog.jsonb_array_elements(j -> 'lignes') l WHERE l ->> 'groupe_id' = c0::text),
    'classes_admin_page : heure pleine, minute 0');
  -- Les classes de l'enseignante, lues par elle.
  PERFORM set_config('request.jwt.claims', pg_catalog.jsonb_build_object('sub', t, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', t::text, true);
  j := pg_temp.q(pg_catalog.format(
    'SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.hour_local) FROM public.mes_groupes_v v WHERE v.groupe_id IN (%L, %L)', c, c0));
  PERFORM pg_temp.verifier(pg_catalog.jsonb_array_length(j) = 2 AND (j -> 0 ->> 'minute_local')::integer = 0
    AND (j -> 1 ->> 'minute_local')::integer = 30 AND (j -> 1 ->> 'hour_local')::integer = 18, 'mes_groupes_v : ' || j::text);
  -- La vue des familles n'a pas bouge ; les options et les droits des deux vues sont gardes.
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                                        WHERE a.attrelid = 'public.mes_groupes_famille_v'::regclass
                                          AND a.attname = 'minute_local'), 'mes_groupes_famille_v inchangee');
  PERFORM pg_temp.verifier((SELECT pg_catalog.bool_and(c.reloptions @> ARRAY['security_barrier=true'])
                              FROM pg_catalog.pg_class c WHERE c.oid IN ('public.mes_groupes_v'::regclass,
                                                                        'public.mes_groupes_famille_v'::regclass)),
    'security_barrier garde');
  PERFORM pg_temp.verifier(has_table_privilege('authenticated', 'public.mes_groupes_famille_v', 'SELECT')
    AND has_table_privilege('authenticated', 'public.mes_groupes_v', 'SELECT')
    AND NOT has_table_privilege('anon', 'public.mes_groupes_famille_v', 'SELECT'), 'droits des vues gardes');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('E-lecteurs', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
SELECT CASE WHEN count(*) FILTER (WHERE NOT ok) = 0 THEN 'horaires_minutes_classes : ' || count(*) || ' cas verts sur ' || count(*)
            ELSE 'ROUGE : ' || count(*) FILTER (WHERE NOT ok) || ' cas' END AS bilan FROM pg_temp.resultats;
DO $fin$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) THEN RAISE EXCEPTION 'scenarios_horaires_minutes_classes : un cas est rouge'; END IF;
END $fin$;
ROLLBACK;
