-- ADULTE-FICHE (14/12/2026) : scenarios de la migration 20261214800000 (portee de `famille_manques` fondee sur le
-- destinataire). Chaine : docs/current/captures/E2E/ADULTE-FICHE/LIRE.md.
--  S1. (a) Titulaire adulte inscrit pour lui-meme (role guardian, fiche autonomous titulaire de lui-meme), seul tuteur :
--      la relance le previent lui-meme, `portee` = soi, destination `/eleve`, manques ["dossier"] (jamais photo) ; il
--      peut terminer sa fiche lui-meme (enregistrer_profil_apprentissage sous son propre jeton) et le manque tombe.
--  S2. (b) Eleve adulte autonome (role student), aucun tuteur : prevenu lui-meme, `soi`, `/eleve` ; il termine sa fiche
--      lui-meme ; le manque tombe.
--  S3. Tuteur d'un mineur : `foyer`, `/tuteur`, le prenom de l'enfant ; l'enfant n'est jamais prevenu.
--  S4. Foyer avec un titulaire adulte ET un autre tuteur : la relance du titulaire donne `soi` vers `/eleve` au titulaire
--      et `foyer` vers `/tuteur` a l'autre tuteur (notifies = 2) ; la relance d'un enfant du meme foyer donne `foyer`
--      aux deux.
--  S5. Eleve adulte autonome (role student) avec un tuteur actif dans son foyer : seul le tuteur est prevenu, `foyer`
--      (les destinataires de private.ge_notifier_famille ne changent pas).
--  S6. La nouvelle aide privee n'est executable par aucun client ; le geste garde ses droits.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Chaque cas est une sous-transaction
-- annulee. Aucun nom reel. Contre-epreuve : sans 20261214800000, S1 a S5 echouent (aucune `portee`).
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

-- Un titulaire adulte inscrit pour lui-meme dans le foyer p_foyer : profil guardian, fiche autonomous dont il est le
-- titulaire (0052), fiche d'inscription non terminee.
CREATE FUNCTION pg_temp.titulaire(p_foyer uuid) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_tuteur(p_foyer);
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET first_name = 'Titulaire' WHERE id = v;
  INSERT INTO public.student_profiles (profile_id, titulaire_profile_id, student_type, interface_mode, camera_policy, cohorte)
  VALUES (v, v, 'autonomous', 'standard', 'forbidden', 'adulte_18_plus');
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- La seule notification `famille_manques` d'un destinataire.
CREATE FUNCTION pg_temp.notif(p_dest uuid) RETURNS public.notifications LANGUAGE sql AS $$
  SELECT n.* FROM public.notifications n WHERE n.destinataire = p_dest AND n.evenement = 'famille_manques' $$;

CREATE FUNCTION pg_temp.nb(p_dest uuid) RETURNS integer LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n
   WHERE n.destinataire = p_dest AND n.evenement = 'famille_manques' $$;

-- ===== S1 : (a) le titulaire adulte, seul tuteur, prevenu en `soi`
DO $cas$ DECLARE f uuid; t uuid; r jsonb; nt public.notifications; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.titulaire(f);
  r := public.relancer_famille_manques(t, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 1, 'S1 : geste ' || r::text);
  nt := pg_temp.notif(t);
  PERFORM pg_temp.verifier(pg_temp.nb(t) = 1 AND nt.params ->> 'portee' = 'soi' AND nt.destination = '/eleve'
    AND nt.params -> 'manques' = '["dossier"]'::jsonb, 'S1 : notification ' || pg_catalog.row_to_json(nt)::text);
  -- Le chemin reel : il termine sa fiche lui-meme, sous son propre jeton de tuteur titulaire.
  PERFORM pg_temp.etre_tuteur(t, f);
  PERFORM public.enregistrer_profil_apprentissage(t, 'francais', 'adulte_18_plus', 'lecture_lente', 'devenir_fluide',
    'Europe/Paris');
  PERFORM pg_temp.admin();
  l := public.relance_manques_eleve(t);
  PERFORM pg_temp.verifier(l -> 'manques' = '[]'::jsonb AND l ->> 'raison' = 'rien_ne_manque', 'S1 : fiche terminee ' || l::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S2 : (b) l'eleve adulte autonome (role student), sans tuteur, prevenu en `soi`
DO $cas$ DECLARE a uuid; r jsonb; nt public.notifications; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  a := pg_temp.mk_eleve('Adulte', 'female', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente', NULL, false);
  r := public.relancer_famille_manques(a, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 1, 'S2 : geste ' || r::text);
  nt := pg_temp.notif(a);
  PERFORM pg_temp.verifier(pg_temp.nb(a) = 1 AND nt.params ->> 'portee' = 'soi' AND nt.destination = '/eleve'
    AND nt.params -> 'manques' = '["dossier"]'::jsonb, 'S2 : notification ' || pg_catalog.row_to_json(nt)::text);
  PERFORM pg_temp.etre_adulte(a);
  PERFORM public.enregistrer_profil_apprentissage(a, 'francais', 'adulte_18_plus', 'lecture_lente', 'devenir_fluide',
    'Europe/Paris');
  PERFORM pg_temp.admin();
  l := public.relance_manques_eleve(a);
  PERFORM pg_temp.verifier(l -> 'manques' = '[]'::jsonb, 'S2 : fiche terminee ' || l::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S3 : le tuteur d'un mineur, en `foyer`
DO $cas$ DECLARE f uuid; t uuid; e uuid; r jsonb; nt public.notifications; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  e := pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, false);
  r := public.relancer_famille_manques(e, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 1, 'S3 : geste ' || r::text);
  nt := pg_temp.notif(t);
  PERFORM pg_temp.verifier(nt.params ->> 'portee' = 'foyer' AND nt.destination = '/tuteur'
    AND nt.params ->> 'prenom' = 'Enfant' AND nt.params -> 'manques' = '["photo", "dossier"]'::jsonb,
    'S3 : notification ' || pg_catalog.row_to_json(nt)::text);
  PERFORM pg_temp.verifier(pg_temp.nb(e) = 0, 'S3 : l''enfant n''est jamais prevenu');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S4 : un titulaire adulte ET un autre tuteur dans le meme foyer
DO $cas$ DECLARE f uuid; t uuid; u uuid; e uuid; r jsonb; nt public.notifications; nu public.notifications; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.titulaire(f);
  u := pg_temp.mk_tuteur(f);
  r := public.relancer_famille_manques(t, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 2, 'S4 : geste ' || r::text);
  nt := pg_temp.notif(t);
  nu := pg_temp.notif(u);
  PERFORM pg_temp.verifier(nt.params ->> 'portee' = 'soi' AND nt.destination = '/eleve',
    'S4 : le titulaire ' || pg_catalog.row_to_json(nt)::text);
  PERFORM pg_temp.verifier(nu.params ->> 'portee' = 'foyer' AND nu.destination = '/tuteur'
    AND nu.params ->> 'prenom' = 'Titulaire', 'S4 : l''autre tuteur ' || pg_catalog.row_to_json(nu)::text);
  -- La relance d'un enfant du meme foyer : les deux tuteurs en `foyer`.
  e := pg_temp.mk_eleve('Enfant', 'male', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, false);
  r := public.relancer_famille_manques(e, gen_random_uuid());
  PERFORM pg_temp.verifier((r -> 'donnees' ->> 'notifies')::integer = 2, 'S4 : enfant ' || r::text);
  PERFORM pg_temp.verifier((SELECT pg_catalog.count(*) FROM public.notifications n
     WHERE n.evenement = 'famille_manques' AND n.params ->> 'prenom' = 'Enfant' AND n.params ->> 'portee' = 'foyer'
       AND n.destination = '/tuteur' AND n.destinataire IN (t, u)) = 2, 'S4 : enfant, deux fois foyer');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S5 : l'eleve adulte autonome avec un tuteur actif : seul le tuteur, en `foyer`
DO $cas$ DECLARE f uuid; t uuid; a uuid; r jsonb; nt public.notifications; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  a := pg_temp.mk_eleve('Adulte', 'male', 'autonomous', 'adulte_18_plus', 'francais', 'lecture_lente', f, false);
  r := public.relancer_famille_manques(a, gen_random_uuid());
  PERFORM pg_temp.verifier((r -> 'donnees' ->> 'notifies')::integer = 1, 'S5 : geste ' || r::text);
  nt := pg_temp.notif(t);
  PERFORM pg_temp.verifier(nt.params ->> 'portee' = 'foyer' AND nt.destination = '/tuteur' AND pg_temp.nb(a) = 0,
    'S5 : notification ' || pg_catalog.row_to_json(nt)::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== S6 : droits
DO $cas$ BEGIN
  PERFORM pg_temp.verifier(
    pg_catalog.to_regprocedure('private.mg_notifier_famille_portee(uuid,text,jsonb,text,text,text)') IS NOT NULL
    AND NOT pg_catalog.has_function_privilege('authenticated', 'private.mg_notifier_famille_portee(uuid,text,jsonb,text,text,text)', 'EXECUTE')
    AND NOT pg_catalog.has_function_privilege('anon', 'private.mg_notifier_famille_portee(uuid,text,jsonb,text,text,text)', 'EXECUTE')
    AND NOT pg_catalog.has_function_privilege('anon', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE')
    AND pg_catalog.has_function_privilege('authenticated', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE'),
    'S6 : droits');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('S6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) OR (SELECT pg_catalog.count(*) FROM pg_temp.resultats) <> 6 THEN
    RAISE EXCEPTION 'ADULTE-FICHE ROUGE : des cas echouent';
  END IF;
END $verdict$;
