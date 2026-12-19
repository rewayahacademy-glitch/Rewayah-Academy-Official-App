-- H27-BIS (19/12/2026) : le choix de la personne est respecte ; le courriel "seance annulee" dit pourquoi.
-- Migration 20261221100000 ; chaines et preuves : docs/current/HARMONISATION-2026-12-17/H27BIS-CHOIX-MOTIF.md.
--
-- Point 1, horloge simulee (p_maintenant), reglages de la production (relus le 19/12/2026) :
--   A (en cours) : le titulaire T n'entre pas. A D+3, T est averti et l'equipe pre-alertee ; E1 se dit pret ; a D+8,
--   l'application lui confie la seance. F5 (demain) : T declare son absence, la seance est proposee a l'equipe.
--     T  : categorie "remplacements" coupee, push qui marche -> l'avertissement part par courriel (le concerne).
--     E1 : categorie coupee, push qui marche -> ni push ni courriel pour la pre-alerte ni pour la proposition ; la
--          seance qui lui est confiee ("entrez maintenant") part par courriel (le concerne).
--     E2 : categorie coupee, aucun appareil -> courriel pour la pre-alerte et la proposition (H15 inchange).
--     E3 : rien de coupe, push qui marche -> push, aucun courriel.
--     E4 : categorie coupee, dernier envoi en echec (son push ne marche pas) -> courriel (H15 inchange).
--     ADM : categorie coupee, push qui marche -> l'alerte de la direction part par courriel (H27 inchange).
-- Point 2 : quatre seances a venir annulees (texte de la direction, classe fermee, acces suspendu, aucun motif) : le
--   courriel "seance annulee" de l'enseignant et du tuteur porte le motif et la portee (le texte en est choisi dans
--   supabase/functions/_shared/courriel/, tests Deno).
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK), psql -v ON_ERROR_STOP=1.
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H27-BIS ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H27-BIS OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('c27b0000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
-- La seance A commence a D (il y a dix minutes) ; t('3 minutes') = D + 3 min.
CREATE FUNCTION pg_temp.t(p_decalage text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at + p_decalage::interval FROM public.sessions WHERE id = pg_temp.u('a') $$;
CREATE FUNCTION pg_temp.passe(p_decalage text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT private.remplacement_auto_passer(pg_temp.t(p_decalage)) $$;
-- Les notifications, les push et les courriels d'une personne pour une seance et un evenement.
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$
  SELECT count(*) FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.pushs(p_qui text, p_evenement text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$
  SELECT count(*) FROM public.push_sortants s JOIN public.notifications n ON n.id = s.notification_id
   WHERE s.destinataire = pg_temp.u(p_qui) AND s.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.courriels(p_qui text, p_modele text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants c
   WHERE c.destinataire_profil = pg_temp.u(p_qui) AND c.modele = p_modele
     AND c.donnees ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.replis(p_qui text, p_modele text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants c
   WHERE c.destinataire_profil = pg_temp.u(p_qui) AND c.modele = p_modele
     AND c.donnees ->> 'session_id' = pg_temp.u(p_seance)::text AND (c.donnees ->> 'repli')::boolean IS TRUE $$;
-- Le courriel "seance annulee" d'une personne : ses donnees.
CREATE FUNCTION pg_temp.annulee(p_qui text, p_seance text) RETURNS jsonb
LANGUAGE sql AS $$
  SELECT c.donnees FROM public.courriels_sortants c
   WHERE c.destinataire_profil = pg_temp.u(p_qui) AND c.modele = 'seance_annulee'
     AND c.donnees ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.qui(p_qui text, p_role text DEFAULT 'teacher') RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('test.uid', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', format('{"app_metadata":{"role":"%s"}}', p_role), true);
  PERFORM set_config('test.jwt', format('{"app_metadata":{"role":"%s"}}', p_role), true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;
-- Un envoi push passe, de statut donne (le dernier envoi connu decide si le push marche, H15).
CREATE FUNCTION pg_temp.envoi_push(p_qui text, p_statut text DEFAULT 'envoye') RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_n uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.notifications (id, destinataire, evenement, params, destination)
  VALUES (v_n, pg_temp.u(p_qui), 'annonce_direction', '{"titre":"t","extrait":"e"}', '/enseignant/journee');
  INSERT INTO public.push_sortants (notification_id, destinataire, evenement, destination, statut, tentatives,
                                    cree_le, envoye_le, derniere_erreur)
  VALUES (v_n, pg_temp.u(p_qui), 'annonce_direction', '/enseignant/journee', p_statut, 1,
          now() - interval '1 hour', CASE WHEN p_statut = 'envoye' THEN now() - interval '1 hour' END,
          CASE WHEN p_statut = 'echec' THEN 'gone' END)
  ON CONFLICT (notification_id) DO UPDATE
    SET statut = EXCLUDED.statut, cree_le = EXCLUDED.cree_le, envoye_le = EXCLUDED.envoye_le,
        derniere_erreur = EXCLUDED.derniere_erreur;
END $$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Reglages : ceux de la production (delais du remplacement, listes du repli) ; le reglage nouveau de ce lot.
-- ---------------------------------------------------------------------------------------------------------------------
UPDATE public.app_config SET value = '60'::jsonb WHERE key = 'salle.sorties.delai_secondes';
SELECT pg_temp.vrai(
  private.remplacement_reglage('remplacement.avertissement_minutes') = 3
  AND private.remplacement_reglage('remplacement.perte_acces_minutes') = 8
  AND private.remplacement_reglage('remplacement.alerte_direction_minutes') = 3
  AND private.app_config_liste('courriels.repli_respecte_choix')
      = ARRAY['remplacement_pre_alerte', 'remplacement_propose']
  AND private.app_config_liste('courriels.repli_sans_push') @> ARRAY['remplacement_pre_alerte',
        'remplacement_avertissement', 'remplacement_propose', 'remplacement_personne_en_salle',
        'enseignant_sorti_salle', 'seance_reportee_direction', 'remplacement_pris:remplacant_maintenant',
        'remplacement_pris:remplacant'],
  'reglages : avertissement 3, perte 8, direction 3 ; les offres a toute l''equipe respectent le choix (reglage nouveau) ; la liste du repli est celle de la production');

-- ---------------------------------------------------------------------------------------------------------------------
-- Personnes. T titulaire de A (en cours) et de F (a venir) ; T2 titulaire de B (a venir) ; E1 a E4 l'equipe ; ADM la
-- direction ; P tuteur de S (classe A) ; P2 tuteur de S2 (classe B). Push : voir l'en-tete.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
 (pg_temp.u('1'), 'h27bis-t@test.invalid'), (pg_temp.u('2'), 'h27bis-t2@test.invalid'),
 (pg_temp.u('11'), 'h27bis-e1@test.invalid'), (pg_temp.u('12'), 'h27bis-e2@test.invalid'),
 (pg_temp.u('13'), 'h27bis-e3@test.invalid'), (pg_temp.u('14'), 'h27bis-e4@test.invalid'),
 (pg_temp.u('21'), 'h27bis-adm@test.invalid'),
 (pg_temp.u('31'), 'h27bis-p@test.invalid'), (pg_temp.u('32'), 'h27bis-s@test.invalid'),
 (pg_temp.u('33'), 'h27bis-p2@test.invalid'), (pg_temp.u('34'), 'h27bis-s2@test.invalid');
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('1'), 'H27BIS-T', 'teacher', NULL, 'Titulaire', 'A', 'provisional_active', 'male'),
 (pg_temp.u('2'), 'H27BIS-T2', 'teacher', NULL, 'Titulaire', 'B', 'provisional_active', 'male'),
 (pg_temp.u('11'), 'H27BIS-E1', 'teacher', NULL, 'Equipe', 'Un', 'provisional_active', 'male'),
 (pg_temp.u('12'), 'H27BIS-E2', 'teacher', NULL, 'Equipe', 'Deux', 'provisional_active', 'male'),
 (pg_temp.u('13'), 'H27BIS-E3', 'teacher', NULL, 'Equipe', 'Trois', 'provisional_active', 'male'),
 (pg_temp.u('14'), 'H27BIS-E4', 'teacher', NULL, 'Equipe', 'Quatre', 'provisional_active', 'male'),
 (pg_temp.u('21'), 'H27BIS-ADM', 'admin', NULL, 'Direction', 'Un', 'active', 'female'),
 (pg_temp.u('31'), 'H27BIS-P', 'guardian', pg_temp.u('f1'), 'Tuteur', 'P', 'active', 'female'),
 (pg_temp.u('32'), 'H27BIS-S', 'student', pg_temp.u('f1'), 'Eleve', 'S', 'active', 'male'),
 (pg_temp.u('33'), 'H27BIS-P2', 'guardian', pg_temp.u('f2'), 'Tuteur', 'Deux', 'active', 'male'),
 (pg_temp.u('34'), 'H27BIS-S2', 'student', pg_temp.u('f2'), 'Eleve', 'Deux', 'active', 'male');
UPDATE public.households SET primary_guardian_id = pg_temp.u('31') WHERE id = pg_temp.u('f1');
UPDATE public.households SET primary_guardian_id = pg_temp.u('33') WHERE id = pg_temp.u('f2');
INSERT INTO public.teacher_profiles (profile_id, kyc_status, languages)
SELECT p.id, 'approved', ARRAY['fr'] FROM public.profiles p WHERE p.id::text LIKE 'c27b0000-%' AND p.role = 'teacher';
DO $fixture_contrats$
DECLARE v_t record; v_version_ens text; v_version_avis text;
BEGIN
  SELECT version INTO v_version_ens FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_version_avis FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND account_status = 'provisional_active'
                AND id::text LIKE 'c27b0000-%' LOOP
    PERFORM set_config('request.jwt.claim.sub', v_t.id::text, true); PERFORM set_config('test.uid', v_t.id::text, true);
    PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM public.signer_contrat(v_version_ens, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'recording_and_control_notice', v_version_avis) ON CONFLICT DO NOTHING;
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'teacher_conduct_code', public.code_conduite_version_requise())
    ON CONFLICT (profile_id, contract_kind, version) DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v_t.id;
  END LOOP;
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END
$fixture_contrats$;
-- Appareils : T, T2, E1, E3, E4, ADM, P, P2 (E2 n'en a aucun). Le dernier envoi de E4 a echoue.
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
SELECT pg_temp.u(x), 'https://fcm.googleapis.com/fcm/send/h27bis-' || x, repeat('A', 87), repeat('B', 22)
  FROM unnest(ARRAY['1', '2', '11', '13', '14', '21', '31', '33']) x;
SELECT pg_temp.envoi_push(x) FROM unnest(ARRAY['1', '2', '11', '13', '21', '31', '33']) x;
SELECT pg_temp.envoi_push('14', 'echec');
-- Preferences : T, E1, E2, E4 et ADM ont coupe la categorie "remplacements".
INSERT INTO public.push_preferences (profile_id, categorie, actif)
SELECT pg_temp.u(x), 'remplacements', false FROM unnest(ARRAY['1', '11', '12', '14', '21']) x;

-- Classes. A : en cours (60 minutes, commencee il y a dix minutes) ; F1, F3, F4, F5 a venir. B : F2 a venir.
INSERT INTO public.groupes
 (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, langue_code, created_at)
VALUES
 (pg_temp.u('aa1'), pg_temp.u('1'), 'enfant', 5, 'H27BIS classe A', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('bb1'), pg_temp.u('2'), 'enfant', 5, 'H27BIS classe B', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '4 days')::int, 18, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day');
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.u('aa1'), pg_temp.u('32'), now() - interval '1 day'),
       (pg_temp.u('bb1'), pg_temp.u('34'), now() - interval '1 day');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
 (pg_temp.u('a'), pg_temp.u('1'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('aa1')),
 (pg_temp.u('f1'), pg_temp.u('1'), date_trunc('second', now()) + interval '2 days', date_trunc('second', now()) + interval '2 days 1 hour', 'planned', 'standard', pg_temp.u('aa1')),
 (pg_temp.u('f2'), pg_temp.u('2'), date_trunc('second', now()) + interval '15 days', date_trunc('second', now()) + interval '15 days 1 hour', 'planned', 'standard', pg_temp.u('bb1')),
 (pg_temp.u('f3'), pg_temp.u('1'), date_trunc('second', now()) + interval '9 days', date_trunc('second', now()) + interval '9 days 1 hour', 'planned', 'standard', pg_temp.u('aa1')),
 (pg_temp.u('f4'), pg_temp.u('1'), date_trunc('second', now()) + interval '16 days', date_trunc('second', now()) + interval '16 days 1 hour', 'planned', 'standard', pg_temp.u('aa1')),
 (pg_temp.u('f5'), pg_temp.u('1'), date_trunc('second', now()) + interval '1 day', date_trunc('second', now()) + interval '1 day 1 hour', 'planned', 'standard', pg_temp.u('aa1'));
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id::text LIKE 'c27b0000-%';
UPDATE public.sessions SET status = 'preflight' WHERE id = pg_temp.u('a');
UPDATE public.sessions SET status = 'in_progress' WHERE id = pg_temp.u('a');

-- =====================================================================================================================
-- Point 1 : la regle, lue directement.
-- =====================================================================================================================
SELECT pg_temp.vrai(
  private.push_marche(pg_temp.u('11')) AND NOT private.push_marche(pg_temp.u('11'), 'remplacement_pre_alerte')
  AND NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('11'))
  AND NOT private.courriel_repli_sans_push('remplacement_propose', pg_temp.u('11')),
  'point 1 : E1 a coupe "remplacements" et son push marche : aucun courriel pour une offre a toute l''equipe (pre-alerte, proposition)');
SELECT pg_temp.vrai(
  private.courriel_repli_sans_push('remplacement_avertissement', pg_temp.u('11'))
  AND private.courriel_repli_sans_push('remplacement_pris:remplacant', pg_temp.u('11'))
  AND private.courriel_repli_sans_push('remplacement_pris:remplacant_maintenant', pg_temp.u('11'))
  AND private.courriel_repli_sans_push('remplacement_personne_en_salle', pg_temp.u('21')),
  'point 1 : categorie coupee et push qui marche : un courriel pour une alerte qui la concerne (avertissement, seance confiee) et pour celle de la direction (H27 inchange)');
SELECT pg_temp.vrai(
  NOT private.push_marche(pg_temp.u('12'))
  AND private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('12'))
  AND private.courriel_repli_sans_push('remplacement_propose', pg_temp.u('12'))
  AND NOT private.push_marche(pg_temp.u('14'))
  AND private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('14')),
  'point 1 : push qui ne marche pas du tout (E2 sans appareil, E4 dont le dernier envoi a echoue) : le repli par courriel de la pre-alerte reste (H15 inchange)');
SELECT pg_temp.vrai(
  NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('13'))
  AND NOT private.courriel_repli_sans_push('remplacement_avertissement', pg_temp.u('13'))
  AND NOT private.courriel_repli_sans_push('seance_annulee', pg_temp.u('11'))
  AND NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('31')),
  'point 1 : rien de coupe et push qui marche : aucun repli ; un modele hors du repli, ou une famille : jamais');

-- =====================================================================================================================
-- Point 1, la chaine : le titulaire T de A n'entre pas.
-- =====================================================================================================================
SELECT pg_temp.passe('3 minutes');
SELECT pg_temp.vrai(
  private.remplacement_cycle(pg_temp.u('a')) = 1
  AND pg_temp.n('1', 'remplacement_avertissement', 'a') = 1
  AND pg_temp.n('11', 'remplacement_pre_alerte', 'a') = 1 AND pg_temp.n('12', 'remplacement_pre_alerte', 'a') = 1
  AND pg_temp.n('13', 'remplacement_pre_alerte', 'a') = 1 AND pg_temp.n('14', 'remplacement_pre_alerte', 'a') = 1,
  'D+3 : le cycle s''ouvre ; T est averti ; l''equipe (E1 a E4) est pre-alertee dans la cloche');
SELECT pg_temp.vrai(
  pg_temp.pushs('11', 'remplacement_pre_alerte', 'a') = 0 AND pg_temp.courriels('11', 'remplacement_pre_alerte', 'a') = 0,
  'point 1, D+3 : E1 (categorie coupee, push qui marche) : ni push ni courriel pour la pre-alerte ; la cloche la garde');
SELECT pg_temp.vrai(
  pg_temp.pushs('12', 'remplacement_pre_alerte', 'a') = 0 AND pg_temp.replis('12', 'remplacement_pre_alerte', 'a') = 1
  AND pg_temp.pushs('14', 'remplacement_pre_alerte', 'a') = 0 AND pg_temp.replis('14', 'remplacement_pre_alerte', 'a') = 1,
  'point 1, D+3 : E2 (aucun appareil) et E4 (dernier envoi en echec) : le courriel de repli de la pre-alerte part');
SELECT pg_temp.vrai(
  pg_temp.pushs('13', 'remplacement_pre_alerte', 'a') = 1 AND pg_temp.courriels('13', 'remplacement_pre_alerte', 'a') = 0,
  'point 1, D+3 : E3 (rien de coupe) : le push, aucun courriel');
SELECT pg_temp.vrai(
  pg_temp.pushs('1', 'remplacement_avertissement', 'a') = 0 AND pg_temp.replis('1', 'remplacement_avertissement', 'a') = 1,
  'point 1, D+3 : T (categorie coupee, push qui marche) : l''avertissement le concerne : aucun push, le courriel de repli part (H27 inchange)');
SELECT pg_temp.vrai(
  pg_temp.n('21', 'remplacement_personne_en_salle', 'a') >= 1
  AND pg_temp.pushs('21', 'remplacement_personne_en_salle', 'a') = 0
  AND pg_temp.replis('21', 'remplacement_personne_en_salle', 'a') >= 1,
  'point 1, D+3 : la direction (categorie coupee, push qui marche) : l''alerte de la direction part par courriel (H27 inchange)');

-- E1 se dit pret a D+3 ; a D+8, l'application lui confie la seance ("entrez maintenant") : elle le concerne.
DO $pret$
DECLARE v text;
BEGIN
  PERFORM pg_temp.qui('11');
  SET LOCAL ROLE authenticated;
  v := public.se_declarer_pret_remplacement(pg_temp.u('a')) ->> 'etat';
  RESET ROLE;
  PERFORM pg_temp.personne();
  IF v IS DISTINCT FROM 'retenu' THEN
    RAISE EXCEPTION 'H27-BIS ROUGE : E1 pret pour A : etat %', v;
  END IF;
  RAISE NOTICE 'H27-BIS OK D+3 : E1 se dit pret pour A, retenu';
END
$pret$;
SELECT pg_temp.passe('8 minutes');
SELECT pg_temp.vrai(
  (SELECT count(*) FROM public.notifications n WHERE n.destinataire = pg_temp.u('11') AND n.evenement = 'remplacement_pris'
     AND n.params ->> 'session_id' = pg_temp.u('a')::text AND n.params ->> 'portee' = 'remplacant_maintenant') = 1
  AND pg_temp.pushs('11', 'remplacement_pris', 'a') = 0
  AND pg_temp.replis('11', 'remplacement_pris', 'a') = 1,
  'point 1, D+8 : la seance est confiee a E1 ("entrez maintenant") : elle le concerne : aucun push (categorie coupee), le courriel de repli part (H27 inchange)');
SELECT pg_temp.vrai(
  pg_temp.n('12', 'remplacement_pris', 'a') = 1 AND pg_temp.n('13', 'remplacement_pris', 'a') = 1
  AND pg_temp.courriels('12', 'remplacement_pris', 'a') = 0 AND pg_temp.courriels('13', 'remplacement_pris', 'a') = 0
  AND pg_temp.courriels('14', 'remplacement_pris', 'a') = 0,
  'point 1, D+8 : "le remplacement est attribue", a l''equipe : la cloche, aucun courriel, meme sans appareil (H15 inchange)');

-- =====================================================================================================================
-- Point 1, la proposition a toute l'equipe ("J'accepte") : T declare son absence pour F5, demain.
-- =====================================================================================================================
DO $absence$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui('1');
  SET LOCAL ROLE authenticated;
  v := public.declarer_absence_seance(pg_temp.u('f5'), gen_random_uuid());
  RESET ROLE;
  PERFORM pg_temp.personne();
  RAISE NOTICE 'H27-BIS OK T declare son absence pour F5 (%)', v ->> 'etat';
END
$absence$;
SELECT pg_temp.vrai(
  pg_temp.n('11', 'remplacement_propose', 'f5') = 1 AND pg_temp.n('12', 'remplacement_propose', 'f5') = 1
  AND pg_temp.n('13', 'remplacement_propose', 'f5') = 1 AND pg_temp.n('14', 'remplacement_propose', 'f5') = 1,
  'F5 : la seance est proposee a l''equipe (E1 a E4) dans la cloche');
SELECT pg_temp.vrai(
  pg_temp.pushs('11', 'remplacement_propose', 'f5') = 0 AND pg_temp.courriels('11', 'remplacement_propose', 'f5') = 0,
  'point 1, F5 : E1 (categorie coupee, push qui marche) : ni push ni courriel pour la proposition ; la cloche la garde');
SELECT pg_temp.vrai(
  pg_temp.pushs('12', 'remplacement_propose', 'f5') = 0 AND pg_temp.replis('12', 'remplacement_propose', 'f5') = 1
  AND pg_temp.pushs('14', 'remplacement_propose', 'f5') = 0 AND pg_temp.replis('14', 'remplacement_propose', 'f5') = 1,
  'point 1, F5 : E2 (aucun appareil) et E4 (dernier envoi en echec) : le courriel de repli de la proposition part');
SELECT pg_temp.vrai(
  pg_temp.pushs('13', 'remplacement_propose', 'f5') = 1 AND pg_temp.courriels('13', 'remplacement_propose', 'f5') = 0,
  'point 1, F5 : E3 (rien de coupe) : le push, aucun courriel');

-- =====================================================================================================================
-- Point 2 : le courriel "seance annulee" porte le motif et la portee.
-- =====================================================================================================================
UPDATE public.sessions SET status = 'canceled', motif_annulation = 'Changement d''horaire de la classe.'
 WHERE id = pg_temp.u('f1');
UPDATE public.groupes SET nature_fermeture = 'fusionnee' WHERE id = pg_temp.u('bb1');
UPDATE public.sessions SET status = 'canceled',
       motif_annulation = 'fermeture de la classe (fusionnee) : regroupement avec la classe du mardi'
 WHERE id = pg_temp.u('f2');
INSERT INTO public.seances_sans_eleve (session_id, motif, eleves) VALUES (pg_temp.u('f4'), 'acces_suspendu', 1);
UPDATE public.sessions SET status = 'canceled' WHERE id = pg_temp.u('f4');
UPDATE public.sessions SET status = 'canceled' WHERE id = pg_temp.u('f3');
SELECT pg_temp.vrai(
  pg_temp.annulee('1', 'f1') ->> 'motif_annulation' = 'Changement d''horaire de la classe.'
  AND pg_temp.annulee('1', 'f1') ->> 'portee' = 'classe'
  AND NOT (pg_temp.annulee('1', 'f1') ? 'motif_annulation_code')
  AND pg_temp.annulee('31', 'f1') ->> 'motif_annulation' = 'Changement d''horaire de la classe.'
  AND pg_temp.annulee('31', 'f1') ->> 'portee' = 'foyer',
  'point 2 : le texte de la direction arrive au courriel de l''enseignant (portee classe) et du tuteur (portee foyer), tel quel');
SELECT pg_temp.vrai(
  pg_temp.annulee('2', 'f2') ->> 'motif_annulation_code' = 'classe_fermee'
  AND pg_temp.annulee('2', 'f2') ->> 'motif_annulation' = 'regroupement avec la classe du mardi'
  AND pg_temp.annulee('33', 'f2') ->> 'motif_annulation_code' = 'classe_fermee'
  AND pg_temp.annulee('33', 'f2') ->> 'motif_annulation' = 'regroupement avec la classe du mardi',
  'point 2 : une classe fermee : le code et ce que la direction a ajoute arrivent au courriel');
SELECT pg_temp.vrai(
  pg_temp.annulee('1', 'f4') ->> 'motif_annulation_code' = 'acces_suspendu'
  AND NOT (pg_temp.annulee('1', 'f4') ? 'motif_annulation')
  AND pg_temp.annulee('31', 'f4') ->> 'motif_annulation_code' = 'acces_suspendu',
  'point 2 : le code de private.seance_sans_eleve (acces_suspendu) arrive au courriel, sans texte');
SELECT pg_temp.vrai(
  pg_temp.annulee('31', 'f3') IS NOT NULL
  AND NOT (pg_temp.annulee('31', 'f3') ? 'motif_annulation') AND NOT (pg_temp.annulee('31', 'f3') ? 'motif_annulation_code'),
  'point 2 : sans motif ecrit, le courriel part sans motif (le texte d''avant)');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'seance_annulee'
               AND c.donnees ->> 'session_id' IN (SELECT pg_temp.u(x)::text FROM unnest(ARRAY['f1', 'f2', 'f3', 'f4']) x)
               AND ((c.donnees ->> 'repli')::boolean IS TRUE OR c.cle_idempotence NOT LIKE 'notification:%'))
  AND (SELECT count(*) FROM public.courriels_sortants c WHERE c.modele = 'seance_annulee'
        AND c.donnees ->> 'session_id' IN (SELECT pg_temp.u(x)::text FROM unnest(ARRAY['f1', 'f2', 'f3', 'f4']) x))
      <= (SELECT count(*) FROM public.notifications n WHERE n.evenement = 'seance_annulee'
           AND n.params ->> 'session_id' IN (SELECT pg_temp.u(x)::text FROM unnest(ARRAY['f1', 'f2', 'f3', 'f4']) x)),
  'point 2 : aucun courriel nouveau (ni repli, ni second envoi) : une ligne au plus par notification, comme avant');

ROLLBACK;
