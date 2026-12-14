-- MANQUES-GESTES (14/12/2026) : scenarios de la migration 20261214600000 (« Relancer la famille »).
--  R1. Un enfant sans photo, fiche d'inscription non terminee : la lecture nomme `photo` et `dossier`, peutRelancer ;
--      le geste est fait, notifies = 1, une notification `famille_manques` au tuteur (params manques et prenom,
--      destination l'accueil de la famille), sans courriel ; l'objet dit « relancee par Fixture D. » ; une par jour
--      (refus deja_relance_aujourdhui, aucune seconde notification) ; rejeu de la cle.
--  R2. Rien ne manque : la lecture le dit (raison rien_ne_manque, aucun bouton), le geste le refuse ; aucune
--      notification.
--  R3. Aucun adulte joignable (tuteur au compte non valide) : la lecture le dit (famille_injoignable) ; le geste est
--      REFUSE avec notifies = 0, rien n'est ecrit comme fait (derniere reste nulle), aucune notification.
--  R4. Un eleve adulte autonome au dossier non termine : c'est lui qui est prevenu (notifies = 1).
--  R5. Un tuteur n'a ni la lecture ni le geste (42501) ; anon n'a pas EXECUTE.
--  R6. Le CHECK des notifications garde ses anciens evenements et accepte le nouveau.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Chaque cas est une sous-transaction
-- annulee. Aucun nom reel.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE FUNCTION pg_temp.erreur(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE;
END $$;

-- Un enfant sans photo, fiche d'inscription non terminee, dans un foyer qui a un tuteur actif.
CREATE FUNCTION pg_temp.enfant_incomplet(OUT f uuid, OUT t uuid, OUT e uuid) LANGUAGE plpgsql AS $$
BEGIN
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  e := pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, false);
END $$;

-- ===== R1 : la relance d'un dossier incomplet
DO $cas$ DECLARE x record; l jsonb; r jsonb; r2 jsonb; cle uuid := gen_random_uuid(); n integer; nt record; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO x FROM pg_temp.enfant_incomplet();
  l := public.relance_manques_eleve(x.e);
  PERFORM pg_temp.verifier(l -> 'manques' = '["photo", "dossier"]'::jsonb AND (l ->> 'peutRelancer')::boolean
    AND l ->> 'raison' IS NULL AND l -> 'derniere' = 'null'::jsonb AND NOT (l ->> 'aujourdhui')::boolean,
    'R1 : lecture avant ' || l::text);
  r := public.relancer_famille_manques(x.e, cle);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'R1 : geste ' || r::text);
  PERFORM pg_temp.verifier((r -> 'donnees' ->> 'notifies')::integer = 1
    AND r -> 'donnees' -> 'manques' = '["photo", "dossier"]'::jsonb, 'R1 : un tuteur prevenu ' || r::text);
  SELECT * INTO nt FROM public.notifications WHERE destinataire = x.t AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(nt.params -> 'manques' = '["photo", "dossier"]'::jsonb AND nt.params ->> 'prenom' = 'Enfant'
    AND nt.destination = '/tuteur', 'R1 : notification ' || pg_catalog.row_to_json(nt)::text);
  PERFORM pg_temp.verifier(NOT (SELECT nc.courriel FROM private.notification_courriel nc
    WHERE nc.evenement = 'famille_manques'), 'R1 : aucun courriel');
  l := public.relance_manques_eleve(x.e);
  PERFORM pg_temp.verifier(l -> 'derniere' ->> 'par' = 'Fixture D.' AND l -> 'derniere' ->> 'le' IS NOT NULL
    AND l -> 'derniere' -> 'manques' = '["photo", "dossier"]'::jsonb
    AND (l ->> 'aujourdhui')::boolean AND NOT (l ->> 'peutRelancer')::boolean
    AND l ->> 'raison' = 'deja_relance_aujourdhui', 'R1 : objet apres ' || l::text);
  r2 := public.relancer_famille_manques(x.e, cle);
  PERFORM pg_temp.verifier((r2 ->> 'rejoue')::boolean, 'R1 : rejeu ' || r2::text);
  r2 := public.relancer_famille_manques(x.e, gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r2 ->> 'ok')::boolean AND r2 ->> 'code' = 'deja_relance_aujourdhui'
    AND r2 -> 'params' ->> 'par' = 'Fixture D.', 'R1 : une par jour ' || r2::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = x.t AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(n = 1, 'R1 : pas de seconde notification ' || n);
  SELECT pg_catalog.count(*) INTO n FROM private.ge_journal
   WHERE geste = 'relancer_famille_manques' AND cible_id = x.e AND issue = 'fait';
  PERFORM pg_temp.verifier(n = 1, 'R1 : une ligne faite au journal ' || n);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R2 : rien ne manque
DO $cas$ DECLARE f uuid; t uuid; e uuid; l jsonb; r jsonb; n integer; BEGIN
  PERFORM pg_temp.admin();
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  e := pg_temp.fillette(f);
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.student_profiles SET onboarding_fait_le = pg_catalog.now() WHERE profile_id = e;
  PERFORM set_config('session_replication_role', 'origin', true);
  l := public.relance_manques_eleve(e);
  PERFORM pg_temp.verifier(l -> 'manques' = '[]'::jsonb AND l ->> 'raison' = 'rien_ne_manque'
    AND NOT (l ->> 'peutRelancer')::boolean, 'R2 : lecture ' || l::text);
  r := public.relancer_famille_manques(e, gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'rien_ne_manque', 'R2 : refus ' || r::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = t AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(n = 0, 'R2 : aucune notification ' || n);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R3 : personne n'est joignable
DO $cas$ DECLARE x record; l jsonb; r jsonb; n integer; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO x FROM pg_temp.enfant_incomplet();
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.profiles SET account_status = 'pending_kyc' WHERE id = x.t;
  PERFORM set_config('session_replication_role', 'origin', true);
  l := public.relance_manques_eleve(x.e);
  PERFORM pg_temp.verifier(l ->> 'raison' = 'famille_injoignable' AND NOT (l ->> 'peutRelancer')::boolean,
    'R3 : lecture ' || l::text);
  r := public.relancer_famille_manques(x.e, gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'famille_injoignable'
    AND (r -> 'params' ->> 'notifies')::integer = 0, 'R3 : refus notifies 0 ' || r::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE evenement = 'famille_manques'
    AND destinataire = x.t;
  PERFORM pg_temp.verifier(n = 0, 'R3 : aucune notification ' || n);
  l := public.relance_manques_eleve(x.e);
  PERFORM pg_temp.verifier(l -> 'derniere' = 'null'::jsonb AND NOT (l ->> 'aujourdhui')::boolean,
    'R3 : rien d''ecrit comme fait ' || l::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R4 : un eleve adulte est prevenu lui-meme
DO $cas$ DECLARE a uuid; l jsonb; r jsonb; n integer; BEGIN
  PERFORM pg_temp.admin();
  a := pg_temp.adulte();
  l := public.relance_manques_eleve(a);
  PERFORM pg_temp.verifier(l -> 'manques' = '["dossier"]'::jsonb AND (l ->> 'peutRelancer')::boolean,
    'R4 : lecture ' || l::text);
  r := public.relancer_famille_manques(a, gen_random_uuid());
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND (r -> 'donnees' ->> 'notifies')::integer = 1, 'R4 : geste ' || r::text);
  SELECT pg_catalog.count(*) INTO n FROM public.notifications WHERE destinataire = a AND evenement = 'famille_manques';
  PERFORM pg_temp.verifier(n = 1, 'R4 : l''adulte prevenu ' || n);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R5 : un tuteur n'a ni la lecture ni le geste ; anon n'a pas EXECUTE
DO $cas$ DECLARE x record; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO x FROM pg_temp.enfant_incomplet();
  PERFORM pg_temp.etre_tuteur(x.t, x.f);
  PERFORM pg_temp.verifier(pg_temp.erreur(pg_catalog.format('SELECT public.relance_manques_eleve(%L)', x.e)) = '42501',
    'R5 : lecture refusee au tuteur');
  PERFORM pg_temp.verifier(pg_temp.erreur(pg_catalog.format('SELECT public.relancer_famille_manques(%L, %L)', x.e,
    gen_random_uuid())) = '42501', 'R5 : geste refuse au tuteur');
  PERFORM pg_temp.verifier(NOT pg_catalog.has_function_privilege('anon', 'public.relancer_famille_manques(uuid,uuid)', 'EXECUTE')
    AND NOT pg_catalog.has_function_privilege('anon', 'public.relance_manques_eleve(uuid)', 'EXECUTE')
    AND NOT pg_catalog.has_function_privilege('authenticated', 'private.mg_manques(uuid)', 'EXECUTE'),
    'R5 : droits');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== R6 : le CHECK garde les anciens evenements
DO $cas$ DECLARE v text; BEGIN
  v := (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
         WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check');
  PERFORM pg_temp.verifier(pg_catalog.strpos(v, '''famille_manques''') > 0 AND pg_catalog.strpos(v, '''whatsapp_demande''') > 0
    AND pg_catalog.strpos(v, '''places_disponibles''') > 0 AND pg_catalog.strpos(v, '''compte_corrige''') > 0,
    'R6 : CHECK ' || pg_catalog.left(v, 200));
  PERFORM pg_temp.verifier((SELECT c.convalidated FROM pg_catalog.pg_constraint c
    WHERE c.conrelid = 'public.notifications'::pg_catalog.regclass AND c.conname = 'notifications_evenement_check'),
    'R6 : CHECK valide');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('R6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) OR (SELECT pg_catalog.count(*) FROM pg_temp.resultats) <> 6 THEN
    RAISE EXCEPTION 'MANQUES-GESTES ROUGE : des cas echouent';
  END IF;
END $verdict$;
