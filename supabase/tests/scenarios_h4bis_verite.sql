-- H4-BIS « Candidats : la verite, courte » (18/12/2026). Migrations 20261218200000_h4bis_verite_entretien.sql,
-- 20261218200100_h4bis_refus_pause_canaux.sql et 20261218200200_h4bis_pas_clair.sql.
-- Chaine des consequences : docs/current/HARMONISATION-2026-12-17/H4-BIS-CANDIDATS.md.
--
-- Ce que le scenario prouve, par les gestes reels (il ECHOUE sans les migrations, il PASSE avec) :
--   A. admission : la notification `retenu_entretien` porte la portee `sans_moment` quand aucun moment d'entretien
--      n'est ouvert, `moment_ouvert` quand un moment tenable du bon cote l'est ; un seul courriel, inchange ;
--   B. refus et mise en pause d'un candidat enseignant : une notification (modele, destination /attente) et un
--      courriel du meme nom ; le rejeu du geste n'en pose pas de second ; une candidature de famille n'en recoit
--      aucun ; dans un lot de plus de `notifications.seuil_diffusion` candidatures (ou de taille inconnue), la
--      notification sans courriel ; le lot reel passe sa taille ; les droits de l'aide privee ;
--   C. « Pas clair » : anon n'a aucun droit (has_function_privilege), authenticated oui ; un lecteur sans « Pas clair »
--      sur la partie est refuse ; une ligne trop longue ou vide est refusee ; les sauts de ligne deviennent une
--      espace ; la direction lit qui, depuis quand et la phrase ; un « Pas clair » retire disparait ; lire n'ecrit rien ;
--   D. le guide du 18/12/2026 : trois langues, l'avis de la partie 7, la partie 13 sans promesse, le reste identique ;
--   E. les CHECK des notifications gardent tout ce qu'ils acceptaient.
-- Chaque controle leve 'H4-BIS ROUGE : ...' s'il echoue. A rejouer sur une base NEUVE. Tout est annule.
BEGIN;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', CASE WHEN p_id IS NULL THEN '' ELSE pg_catalog.json_build_object(
    'sub', p_id, 'role', 'authenticated', 'aal', 'aal1',
    'app_metadata', pg_catalog.json_build_object('role', p_role))::text END, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H4-BIS ROUGE : %', p_label;
  END IF;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.en(p_id uuid, p_role text, p_sql text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;

-- L'etat SQL d'un appel fait sous le jeton de [p_id] : 'ok' ou le code d'erreur.
CREATE FUNCTION pg_temp.code(p_id uuid, p_role text, p_sql text) RETURNS text
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  BEGIN
    EXECUTE p_sql;
    EXECUTE 'RESET ROLE';
    RETURN 'ok';
  EXCEPTION WHEN OTHERS THEN
    EXECUTE 'RESET ROLE';
    RETURN SQLSTATE;
  END;
END $$;

CREATE FUNCTION pg_temp.p(p_n text) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT pg_catalog.md5('h4bis-p-' || p_n)::uuid $$;
CREATE FUNCTION pg_temp.c(p_n text) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$ SELECT pg_catalog.md5('h4bis-c-' || p_n)::uuid $$;
CREATE FUNCTION pg_temp.v(p_n text) RETURNS integer
LANGUAGE sql AS $$ SELECT version FROM public.candidatures WHERE id = pg_temp.c(p_n) $$;
CREATE FUNCTION pg_temp.notifs(p_n text, p_ev text) RETURNS integer
LANGUAGE sql AS $$
  SELECT count(*)::int FROM public.notifications n WHERE n.destinataire = pg_temp.p(p_n) AND n.evenement = p_ev $$;
CREATE FUNCTION pg_temp.notif(p_n text, p_ev text) RETURNS public.notifications
LANGUAGE sql AS $$
  SELECT n.* FROM public.notifications n WHERE n.destinataire = pg_temp.p(p_n) AND n.evenement = p_ev
   ORDER BY n.cree_le DESC LIMIT 1 $$;
CREATE FUNCTION pg_temp.courriels(p_n text, p_modele text) RETURNS integer
LANGUAGE sql AS $$
  SELECT count(*)::int FROM public.courriels_sortants s
   WHERE s.destinataire_profil = pg_temp.p(p_n) AND s.modele = p_modele $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text), pg_temp.vrai(boolean, text), pg_temp.p(text), pg_temp.c(text),
  pg_temp.v(text) TO authenticated, anon;

-- ---------------------------------------------------------------------------------------------------------------------
-- Fixtures : a1 direction (homme) ; candidats enseignants 01 a 09 (hommes, en examen) ; f1, f2 fondateurs ;
-- k1 une candidature de famille.
-- ---------------------------------------------------------------------------------------------------------------------
SET LOCAL session_replication_role = replica;
INSERT INTO auth.users (id, email)
SELECT pg_temp.p(s), 'h4bis-' || s || '@test.invalid'
  FROM unnest(ARRAY['a1', 'f1', 'f2', 'k1', '01', '02', '03', '04', '05', '06', '07', '08', '09']) AS s;
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
VALUES (pg_temp.p('a1'), 'H4B-ADM-0001', 'admin', 'Direction', 'Un', 'active', 'male'),
       (pg_temp.p('f1'), 'H4B-FON-0001', 'admin', 'Fondateur', 'Un', 'active', 'male'),
       (pg_temp.p('f2'), 'H4B-FON-0002', 'admin', 'Fondateur', 'Deux', 'active', 'male');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT pg_temp.p(s), 'H4B-ENS-00' || s, 'teacher', 'Essai' || s, 'Fictif', 'pending_kyc', 'male'::gender
  FROM unnest(ARRAY['01', '02', '03', '04', '05', '06', '07', '08', '09']) AS s;
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source)
SELECT pg_temp.c(s), 'enseignant', pg_temp.p(s), 'male'::gender, 'Fixture ' || s, 'prequalification', 'en_examen',
       'en_cours', 'lien_public'
  FROM unnest(ARRAY['01', '02', '03', '04', '05', '06', '07', '08', '09']) AS s;
INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
SELECT pg_temp.c(s), 'v1-2026-10', '{"languesExplication": ["fr"]}'::jsonb, 'candidat', now() - interval '1 day'
  FROM unnest(ARRAY['01', '02']) AS s;
INSERT INTO public.personnel_fondateurs (profile_id, fondateur, modifie_par)
SELECT pg_temp.p(s), true, pg_temp.p('a1') FROM unnest(ARRAY['f1', 'f2']) AS s;
SET LOCAL session_replication_role = origin;
-- Les controles d'admission ne sont pas l'objet de ce scenario : neutralises dans cette transaction (annulee).
CREATE OR REPLACE FUNCTION private.candidature_controles_entree(c public.candidatures, p_pour text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = '' AS $$ SELECT '[]'::jsonb $$;

-- =====================================================================================================================
-- A. Admission : la portee dit la verite du moment
-- =====================================================================================================================
SELECT set_config('test.a01', pg_temp.en(pg_temp.p('a1'), 'admin', pg_catalog.format(
  'SELECT public.admettre_salle_verification(%L, %s, %L)', pg_temp.c('01'), pg_temp.v('01'), 'h4bis-adm-01'))::text, true);
SELECT pg_temp.vrai(NOT current_setting('test.a01')::jsonb ? 'erreur'
  AND pg_temp.notifs('01', 'retenu_entretien') = 1
  AND (pg_temp.notif('01', 'retenu_entretien')).params = '{"portee": "sans_moment"}'::jsonb
  AND (pg_temp.notif('01', 'retenu_entretien')).destination = '/attente/entretien'
  AND pg_temp.courriels('01', 'retenu_entretien') = 1,
  'A1 aucun moment ouvert : une notification, portee sans_moment, un seul courriel');

INSERT INTO public.entretien_creneaux (id, cote, debut, duree_minutes, langues, ouvert_par)
VALUES (pg_temp.c('m1'), 'male', now() + interval '2 days', 30, ARRAY['fr'], pg_temp.p('a1'));
INSERT INTO public.entretien_creneau_participants (creneau_id, profile_id)
VALUES (pg_temp.c('m1'), pg_temp.p('f1')), (pg_temp.c('m1'), pg_temp.p('f2'));
SELECT set_config('test.a02', pg_temp.en(pg_temp.p('a1'), 'admin', pg_catalog.format(
  'SELECT public.admettre_salle_verification(%L, %s, %L)', pg_temp.c('02'), pg_temp.v('02'), 'h4bis-adm-02'))::text, true);
SELECT pg_temp.vrai(NOT current_setting('test.a02')::jsonb ? 'erreur'
  AND (pg_temp.notif('02', 'retenu_entretien')).params = '{"portee": "moment_ouvert"}'::jsonb
  AND (SELECT s.donnees ->> 'creneauxOuverts' FROM public.courriels_sortants s
        WHERE s.destinataire_profil = pg_temp.p('02') AND s.modele = 'retenu_entretien') = 'true',
  'A2 un moment tenable du bon cote : portee moment_ouvert, comme le courriel (creneauxOuverts vrai)');

-- Le rejeu du geste (meme cle) ne pose pas une seconde notification.
SELECT pg_temp.en(pg_temp.p('a1'), 'admin', pg_catalog.format(
  'SELECT public.admettre_salle_verification(%L, 1, %L)', pg_temp.c('02'), 'h4bis-adm-02'));
SELECT pg_temp.vrai(pg_temp.notifs('02', 'retenu_entretien') = 1,
  'A3 rejouer l''admission ne pose pas de seconde notification');

-- =====================================================================================================================
-- B. Refus et mise en pause d'un candidat enseignant
-- =====================================================================================================================
SELECT set_config('test.b03', pg_temp.en(pg_temp.p('a1'), 'admin', pg_catalog.format(
  'SELECT public.refuser_candidat(%L, %L, %L, %s, %L)', pg_temp.c('03'), 'Motif interne', 'refus_niveau',
  pg_temp.v('03'), 'h4bis-ref-03'))::text, true);
SELECT pg_temp.vrai(NOT current_setting('test.b03')::jsonb ? 'erreur'
  AND pg_temp.notifs('03', 'candidature_refusee') = 1
  AND (pg_temp.notif('03', 'candidature_refusee')).params = '{"modele": "refus_niveau"}'::jsonb
  AND (pg_temp.notif('03', 'candidature_refusee')).destination = '/attente'
  AND pg_temp.courriels('03', 'candidature_refusee') = 1
  AND (SELECT s.donnees ->> 'modele' FROM public.courriels_sortants s
        WHERE s.destinataire_profil = pg_temp.p('03') AND s.modele = 'candidature_refusee') = 'refus_niveau'
  AND (SELECT s.categorie FROM public.courriels_sortants s
        WHERE s.destinataire_profil = pg_temp.p('03') AND s.modele = 'candidature_refusee') = 'recrutement',
  'B1 refus : une notification (modele, /attente) et un courriel candidature_refusee (modele, recrutement)');
SELECT pg_temp.vrai(
  (SELECT s.donnees::text FROM public.courriels_sortants s
    WHERE s.destinataire_profil = pg_temp.p('03') AND s.modele = 'candidature_refusee') NOT LIKE '%Motif interne%'
  AND (pg_temp.notif('03', 'candidature_refusee')).params::text NOT LIKE '%Motif interne%',
  'B2 le motif interne de la direction n''est ni dans la notification ni dans le courriel');

SELECT pg_temp.en(pg_temp.p('a1'), 'admin', pg_catalog.format(
  'SELECT public.refuser_candidat(%L, %L, %L, %s, %L)', pg_temp.c('03'), 'Motif interne', 'refus_niveau', 1,
  'h4bis-ref-03'));
SELECT pg_temp.vrai(pg_temp.notifs('03', 'candidature_refusee') = 1 AND pg_temp.courriels('03', 'candidature_refusee') = 1,
  'B3 rejouer le refus (meme cle) ne previent pas une seconde fois');

SELECT set_config('test.b04', pg_temp.en(pg_temp.p('a1'), 'admin', pg_catalog.format(
  'SELECT public.mettre_en_pause_candidat(%L, %L, %L, NULL, %s, %L)', pg_temp.c('04'), 'Motif', 'pause_attente_besoin',
  pg_temp.v('04'), 'h4bis-pse-04'))::text, true);
SELECT pg_temp.vrai(NOT current_setting('test.b04')::jsonb ? 'erreur'
  AND pg_temp.notifs('04', 'candidature_en_pause') = 1
  AND (pg_temp.notif('04', 'candidature_en_pause')).params = '{"modele": "pause_attente_besoin"}'::jsonb
  AND pg_temp.courriels('04', 'candidature_en_pause') = 1
  AND pg_temp.notifs('04', 'candidature_refusee') = 0,
  'B4 mise en pause : une notification et un courriel candidature_en_pause');

-- Une candidature de famille : son refus passe par refuser_admission (courriel admission_refusee) ; l'aide ne fait rien.
SET LOCAL session_replication_role = replica;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.c('h1'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES (pg_temp.p('k1'), 'H4B-TUT-0001', 'guardian', pg_temp.c('h1'), 'Tuteur', 'Fictif', 'active', 'male');
INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source)
VALUES (pg_temp.c('k1'), 'famille', pg_temp.p('k1'), 'male', 'Famille fictive', 'prequalification', 'en_examen',
        'en_cours', 'lien_public');
SET LOCAL session_replication_role = origin;
SELECT private.h4bis_prevenir_candidat(pg_temp.c('k1'), 'refuser', 'refus_general', 'h4bis-k1', NULL, pg_temp.p('a1'));
SELECT pg_temp.vrai(pg_temp.notifs('k1', 'candidature_refusee') = 0 AND pg_temp.courriels('k1', 'candidature_refusee') = 0,
  'B5 une candidature de famille ne recoit rien de ce circuit (elle a admission_refusee)');

-- Un lot : au-dela du seuil (ou taille inconnue), la notification sans courriel ; en dessous, les deux.
SELECT private.h4bis_prevenir_candidat(pg_temp.c('05'), 'refuser', 'refus_general', 'h4bis-l-05',
  '{"lot": "x", "taille": 51}'::jsonb, pg_temp.p('a1'));
SELECT private.h4bis_prevenir_candidat(pg_temp.c('06'), 'refuser', 'refus_general', 'h4bis-l-06',
  '{"lot": "x"}'::jsonb, pg_temp.p('a1'));
SELECT private.h4bis_prevenir_candidat(pg_temp.c('07'), 'refuser', 'refus_general', 'h4bis-l-07',
  '{"lot": "x", "taille": 50}'::jsonb, pg_temp.p('a1'));
SELECT pg_temp.vrai(pg_temp.notifs('05', 'candidature_refusee') = 1 AND pg_temp.courriels('05', 'candidature_refusee') = 0
  AND pg_temp.notifs('06', 'candidature_refusee') = 1 AND pg_temp.courriels('06', 'candidature_refusee') = 0
  AND pg_temp.notifs('07', 'candidature_refusee') = 1 AND pg_temp.courriels('07', 'candidature_refusee') = 1,
  'B6 lot de 51 ou de taille inconnue : cloche sans courriel ; lot de 50 : cloche et courriel (seuil 50)');
INSERT INTO public.app_config (key, value) VALUES ('notifications.seuil_diffusion', pg_catalog.to_jsonb(2))
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
SELECT private.h4bis_prevenir_candidat(pg_temp.c('08'), 'mettre_en_pause', 'pause_general', 'h4bis-l-08',
  '{"lot": "x", "taille": 3}'::jsonb, pg_temp.p('a1'));
SELECT pg_temp.vrai(pg_temp.notifs('08', 'candidature_en_pause') = 1 AND pg_temp.courriels('08', 'candidature_en_pause') = 0,
  'B7 le seuil se lit dans le reglage de la direction (2 : un lot de 3 n''ecrit aucun courriel)');
SELECT private.h4bis_prevenir_candidat(pg_temp.c('09'), 'lever_pause', NULL, 'h4bis-l-09', NULL, pg_temp.p('a1'));
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.p('09')),
  'B8 lever une pause ne pose aucune de ces notifications');

SELECT pg_temp.vrai(
  pg_catalog.strpos(pg_catalog.pg_get_functiondef(
    'public.executer_lot_candidats(text,uuid[],text,integer,text,text,text,date)'::regprocedure),
    '''taille'', (v_ex ->> ''nombre'')::integer') > 0
  AND pg_catalog.strpos(pg_catalog.pg_get_functiondef(
    'private.candidature_geste_groupe(uuid,text,uuid,integer,text,text,text,date,jsonb)'::regprocedure),
    'private.h4bis_prevenir_candidat(p_id, p_geste, p_modele, p_cle, p_details, p_auteur)') > 0,
  'B9 le lot passe sa taille confirmee ; le geste groupe previent le candidat');
SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'private.h4bis_prevenir_candidat(uuid,text,text,text,jsonb,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.h4bis_prevenir_candidat(uuid,text,text,text,jsonb,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('service_role', 'private.h4bis_prevenir_candidat(uuid,text,text,text,jsonb,uuid)', 'EXECUTE'),
  'B10 l''aide privee n''est executable ni par anon, ni par authenticated, ni par service_role');
SELECT pg_temp.vrai(
  private.courriel_hors_plafond(false, 'candidature_refusee') AND private.courriel_hors_plafond(false, 'candidature_en_pause')
  AND private.courriel_hors_plafond(false, 'candidature_recue') AND private.courriel_hors_plafond(false, 'retenu_entretien')
  AND NOT private.courriel_hors_plafond(false, 'admission_refusee'),
  'B11 hors plafond : les deux decisions s''ajoutent, la liste d''avant reste');
SELECT pg_temp.vrai(
  (SELECT e.categorie FROM private.push_evenements e WHERE e.evenement = 'candidature_refusee') = 'admissions'
  AND (SELECT e.categorie FROM private.push_evenements e WHERE e.evenement = 'candidature_en_pause') = 'admissions'
  AND private.notification_avec_push('candidature_refusee', NULL)
  AND NOT private.notification_avec_courriel('candidature_refusee', NULL)
  AND NOT private.notification_avec_courriel('candidature_en_pause', 'soi'),
  'B12 push par defaut (categorie admissions) ; la notification ne tire aucun second courriel');

-- =====================================================================================================================
-- C. « Pas clair » : la direction lit qui, depuis quand, et sa ligne
-- =====================================================================================================================
INSERT INTO auth.users (id, email)
SELECT pg_temp.p(x), 'h4bis-' || x || '@test.invalid' FROM unnest(ARRAY['e1', 'e2']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES (pg_temp.p('e1'), 'H4B-ENS-0101', 'teacher', NULL, 'Lecteur', 'Un', 'pending_kyc', 'male'),
       (pg_temp.p('e2'), 'H4B-ENS-0102', 'teacher', NULL, 'Lectrice', 'Deux', 'pending_kyc', 'female');
INSERT INTO public.teacher_profiles (profile_id)
SELECT pg_temp.p(x) FROM unnest(ARRAY['e1', 'e2']) AS x
ON CONFLICT (profile_id) DO NOTHING;
DO $signer$
DECLARE
  x text;
BEGIN
  FOREACH x IN ARRAY ARRAY['e1', 'e2'] LOOP
    PERFORM pg_temp.qui(pg_temp.p(x), 'teacher');
    SET LOCAL ROLE authenticated;
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    SELECT pg_temp.p(x), 'teacher_nda', t.version
      FROM public.contract_texts t
     WHERE t.contract_kind = 'teacher_nda' AND t.locale = 'fr' AND t.is_current;
    RESET ROLE;
  END LOOP;
END
$signer$;
INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
SELECT pg_temp.p(x), 'teacher_conduct_code', public.code_conduite_version_requise()
  FROM unnest(ARRAY['e1', 'e2']) AS x;
INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
SELECT pg_temp.p(x), 'recording_and_control_notice', r.version
  FROM public.contract_required_versions r, unnest(ARRAY['e1', 'e2']) AS x
 WHERE r.contract_kind = 'recording_and_control_notice';
UPDATE public.profiles SET account_status = 'active' WHERE id IN (pg_temp.p('e1'), pg_temp.p('e2'));

SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'public.preciser_pas_clair(text,text)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.preciser_pas_clair(text,text)', 'EXECUTE')
  AND NOT has_function_privilege('service_role', 'public.preciser_pas_clair(text,text)', 'EXECUTE')
  AND NOT has_function_privilege('agent_ro', 'public.preciser_pas_clair(text,text)', 'EXECUTE')
  AND (SELECT p.prosecdef AND p.proconfig = ARRAY['search_path=""']
         FROM pg_catalog.pg_proc p WHERE p.oid = 'public.preciser_pas_clair(text,text)'::regprocedure),
  'C1 preciser_pas_clair : ni anon, ni service_role, ni agent_ro ; authenticated oui ; SECURITY DEFINER, search_path vide');
SELECT pg_temp.vrai(pg_temp.code(NULL, NULL, 'SELECT public.preciser_pas_clair(''p4'', ''x'')') = '42501'
  AND pg_temp.code(pg_temp.p('03'), 'teacher', 'SELECT public.preciser_pas_clair(''p4'', ''x'')') = '42501',
  'C2 sans acces au guide : 42501');
SELECT pg_temp.vrai(pg_temp.code(pg_temp.p('e1'), 'teacher', 'SELECT public.preciser_pas_clair(''p4'', ''x'')') = '22023',
  'C3 un lecteur sans « Pas clair » sur la partie est refuse (22023)');

SELECT pg_temp.en(pg_temp.p('e1'), 'teacher', 'SELECT public.donner_avis_guide(''p4'', ''pas_clair'')');
SELECT pg_temp.en(pg_temp.p('e2'), 'teacher', 'SELECT public.donner_avis_guide(''p4'', ''pas_clair'')');
SELECT pg_temp.vrai(
  pg_temp.code(pg_temp.p('e1'), 'teacher', pg_catalog.format('SELECT public.preciser_pas_clair(%L, %L)', 'p4',
    pg_catalog.repeat('a', 281))) = '22023'
  AND pg_temp.code(pg_temp.p('e1'), 'teacher', 'SELECT public.preciser_pas_clair(''p4'', E''  \n  '')') = '22023'
  AND pg_temp.code(pg_temp.p('e1'), 'teacher', 'SELECT public.preciser_pas_clair(''p99'', ''x'')') = '22023',
  'C4 ligne de plus de 280 caracteres, vide, ou partie inconnue : 22023');

SELECT set_config('test.c5', pg_temp.en(pg_temp.p('e1'), 'teacher',
  'SELECT public.preciser_pas_clair(''p4'', E''  Le calcul de la paie\n n''''est pas clair.  '')')::text, true);
SELECT pg_temp.vrai(
  current_setting('test.c5')::jsonb ->> 'corps' = 'Le calcul de la paie n''est pas clair.'
  AND current_setting('test.c5')::jsonb ->> 'auteur' = 'moi'
  AND current_setting('test.c5')::jsonb ->> 'partie' = 'p4'
  AND (current_setting('test.c5')::jsonb ->> 'pas_clair')::boolean
  AND (SELECT c.pas_clair FROM private.guide_commentaires c WHERE c.id = (current_setting('test.c5')::jsonb ->> 'id')::uuid),
  'C5 la ligne entre dans le fil du lecteur, sur une seule ligne, marquee pas_clair');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(pg_temp.en(pg_temp.p('e1'), 'teacher',
            'SELECT public.lire_interactions_guide()') -> 'commentaires') c
           WHERE c ->> 'corps' = 'Le calcul de la paie n''est pas clair.'),
  'C6 le lecteur relit sa ligne dans son fil prive');

SELECT set_config('test.c7_avant', (SELECT count(*) FROM private.guide_commentaires)::text, true);
SELECT set_config('test.c7', pg_temp.en(pg_temp.p('a1'), 'admin', 'SELECT public.commentaires_guide_direction()')::text, true);
SELECT pg_temp.vrai(
  (SELECT p -> 'pas_clair_lecteurs' FROM pg_catalog.jsonb_array_elements(current_setting('test.c7')::jsonb -> 'parties') p
    WHERE p ->> 'code' = 'p4') IS NOT NULL
  AND (SELECT pg_catalog.jsonb_array_length(p -> 'pas_clair_lecteurs')
         FROM pg_catalog.jsonb_array_elements(current_setting('test.c7')::jsonb -> 'parties') p WHERE p ->> 'code' = 'p4') = 2
  AND (SELECT (p ->> 'pas_clair')::int
         FROM pg_catalog.jsonb_array_elements(current_setting('test.c7')::jsonb -> 'parties') p WHERE p ->> 'code' = 'p4') = 2
  AND EXISTS (
    SELECT 1 FROM pg_catalog.jsonb_array_elements(current_setting('test.c7')::jsonb -> 'parties') p,
                  pg_catalog.jsonb_array_elements(p -> 'pas_clair_lecteurs') l
     WHERE p ->> 'code' = 'p4' AND l ->> 'lecteur' = 'Lecteur Un'
       AND l ->> 'phrase' = 'Le calcul de la paie n''est pas clair.'
       AND (l ->> 'depuis')::timestamptz IS NOT NULL AND (l ->> 'lecteur_id')::uuid = pg_temp.p('e1'))
  AND EXISTS (
    SELECT 1 FROM pg_catalog.jsonb_array_elements(current_setting('test.c7')::jsonb -> 'parties') p,
                  pg_catalog.jsonb_array_elements(p -> 'pas_clair_lecteurs') l
     WHERE p ->> 'code' = 'p4' AND l ->> 'lecteur' = 'Lectrice Deux' AND l -> 'phrase' = 'null'::jsonb)
  AND (SELECT count(*) FROM private.guide_commentaires)::text = current_setting('test.c7_avant'),
  'C7 la direction lit, sous la partie, qui (nom), depuis quand, et la ligne ; sans ligne : phrase nulle ; lire n''ecrit rien');
SELECT pg_temp.vrai(
  (SELECT pg_catalog.jsonb_array_length(p -> 'pas_clair_lecteurs')
     FROM pg_catalog.jsonb_array_elements(current_setting('test.c7')::jsonb -> 'parties') p WHERE p ->> 'code' = 'p1') = 0,
  'C8 une partie sans « Pas clair » : liste vide');

-- Avant H4-BIS, le fil s'ouvrait apres « Pas clair » : un commentaire ordinaire ecrit depuis l'avis tient lieu de ligne.
SELECT pg_temp.en(pg_temp.p('e2'), 'teacher', 'SELECT public.commenter_guide(''p4'', ''Je ne comprends pas la prime.'')');
SELECT pg_temp.vrai(EXISTS (
    SELECT 1 FROM pg_catalog.jsonb_array_elements(pg_temp.en(pg_temp.p('a1'), 'admin',
                    'SELECT public.commentaires_guide_direction()') -> 'parties') p,
                  pg_catalog.jsonb_array_elements(p -> 'pas_clair_lecteurs') l
     WHERE p ->> 'code' = 'p4' AND l ->> 'lecteur' = 'Lectrice Deux' AND l ->> 'phrase' = 'Je ne comprends pas la prime.'),
  'C9 sans ligne marquee, le premier commentaire ecrit depuis le « Pas clair » est lu comme sa phrase');

-- Le lecteur retire son « Pas clair » : il disparait de la liste ; il ne peut plus preciser.
SELECT pg_temp.en(pg_temp.p('e1'), 'teacher', 'SELECT public.donner_avis_guide(''p4'', ''jaime'')');
SELECT pg_temp.vrai(
  NOT EXISTS (
    SELECT 1 FROM pg_catalog.jsonb_array_elements(pg_temp.en(pg_temp.p('a1'), 'admin',
                    'SELECT public.commentaires_guide_direction()') -> 'parties') p,
                  pg_catalog.jsonb_array_elements(p -> 'pas_clair_lecteurs') l
     WHERE p ->> 'code' = 'p4' AND l ->> 'lecteur' = 'Lecteur Un')
  AND pg_temp.code(pg_temp.p('e1'), 'teacher', 'SELECT public.preciser_pas_clair(''p4'', ''x'')') = '22023',
  'C10 un « Pas clair » retire disparait de la liste ; preciser est alors refuse');
SELECT pg_temp.vrai(pg_temp.code(pg_temp.p('e2'), 'teacher', 'SELECT public.commentaires_guide_direction()') = '42501'
  AND NOT has_function_privilege('anon', 'public.commentaires_guide_direction()', 'EXECUTE'),
  'C11 un lecteur ne lit pas la liste de la direction ; anon non plus');

-- =====================================================================================================================
-- D. Le guide du 18/12/2026
-- =====================================================================================================================
SELECT pg_temp.vrai(
  (SELECT count(DISTINCT t.langue) FROM private.lettre_candidats_parties t WHERE t.version = '2026-12-18') = 3
  AND (SELECT count(*) FROM private.lettre_candidats_parties t WHERE t.version = '2026-12-18') = 42
  AND (SELECT max(t.version) FROM private.lettre_candidats_parties t WHERE t.langue = 'fr') = '2026-12-18',
  'D1 trois langues, quatorze parties chacune, et c''est la version servie');
SELECT pg_temp.vrai(
  (SELECT t.corps FROM private.lettre_candidats_parties t WHERE t.langue = 'fr' AND t.version = '2026-12-18' AND t.code = 'p7')
    LIKE '%**Un dossier accepté n''est pas un appel automatique à l''entretien.**%'
  AND (SELECT t.corps FROM private.lettre_candidats_parties t WHERE t.langue = 'en' AND t.version = '2026-12-18' AND t.code = 'p7')
    LIKE '%**An accepted file is not an automatic call to an interview.**%'
  AND (SELECT t.corps FROM private.lettre_candidats_parties t WHERE t.langue = 'ar' AND t.version = '2026-12-18' AND t.code = 'p7')
    LIKE '%**قبول الملف لا يعني دعوة تلقائية إلى المقابلة.**%',
  'D2 partie 7 : l''avis court, dans les trois langues');
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM private.lettre_candidats_parties t WHERE t.version = '2026-12-18' AND t.code = 'p13'
       AND (t.corps LIKE '%puis l''entretien.%' OR t.corps LIKE '%then comes the interview.%' OR t.corps LIKE '%ثم المقابلة.%')),
  'D3 partie 13 : l''entretien n''est plus promis');
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM private.lettre_candidats_parties n
      JOIN private.lettre_candidats_parties a ON a.langue = n.langue AND a.code = n.code
       AND a.version = (SELECT max(x.version) FROM private.lettre_candidats_parties x
                         WHERE x.langue = n.langue AND x.version < '2026-12-18')
     WHERE n.version = '2026-12-18' AND n.code NOT IN ('p7', 'p10', 'p13') -- p10 : la direction dans la salle (20261227100100)
       AND (n.corps IS DISTINCT FROM a.corps OR n.titre IS DISTINCT FROM a.titre OR n.rang IS DISTINCT FROM a.rang)),
  'D4 les onze autres parties sont identiques a la version precedente');

-- =====================================================================================================================
-- E. Les CHECK des notifications
-- =====================================================================================================================
SELECT pg_temp.vrai(
  (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
    WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_evenement_check')
    LIKE ALL (ARRAY['%''retenu_entretien''%', '%''famille_manques''%', '%''candidature_refusee''%',
                    '%''candidature_en_pause''%', '%''demande_recue''%'])
  AND (SELECT pg_catalog.pg_get_constraintdef(c.oid) FROM pg_catalog.pg_constraint c
        WHERE c.conrelid = 'public.notifications'::regclass AND c.conname = 'notifications_destination_check')
    LIKE ALL (ARRAY['%''/attente/entretien''%', '%''/attente''%', '%''/tuteur''%'])
  AND (SELECT bool_and(c.convalidated) FROM pg_catalog.pg_constraint c
        WHERE c.conrelid = 'public.notifications'::regclass
          AND c.conname IN ('notifications_evenement_check', 'notifications_destination_check')),
  'E1 les CHECK acceptent les deux evenements et /attente, gardent ceux d''avant, et sont valides');

SELECT pg_temp.vrai(current_setting('test.n')::int = 31, 'compte : 31 controles');
ROLLBACK;
