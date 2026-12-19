-- H17 (18/12/2026) : verification independante « Remplacement et notifications, de bout en bout ».
-- Directeur : « Assure-toi que les notifs marchent, les push, etc. Car une grande promesse est construite autour...
-- Comme les remplacements pour etre sur que l'eleve ne manque jamais ses cours. »
-- Constat : docs/current/HARMONISATION-2026-12-17/H17-VERIF-REMPLACEMENT.md ; correctif : migration 20261219200000.
--
-- Une matinee, horloge simulee (p_maintenant), reglages de la production du 18/12/2026 relus dans app_config :
--   A (en cours, titulaire T absent)  : maillon 1 (pre-alerte, alerte a l'equipe, push a qui l'a, courriel de repli a
--                                       qui ne l'a pas, rien a personne d'autre), maillon 3 (ENS-2 : entre 3 s, sort),
--                                       maillon 2 (R1 pret, la seance lui est confiee a l'echeance : il est prevenu,
--                                       l'equipe n'est pas fausse-alertee, les alertes se ferment, son jeton de salle).
--   B (demain, titulaire T2 absent)   : « J'accepte » ; la fenetre de priorite tranche par le serveur ; R2, sans push,
--                                       est prevenu dans la cloche et par courriel de repli.
--   C (en cours, titulaire T3 absent) : maillon 5, personne n'accepte : direction, famille, report, salle fermee.
--   Paie (maillon 6, lecture) : l'enseignant de la seance A devient le remplacant ; le partage des minutes est prouve
--   par scenarios_h13_paie_juste.sql, rejoue a cote.
-- Les ecarts connus (ELV-2) sont ecrits en « H17 ECART », sans faire echouer le scenario ; le remplacant qui sort est
-- prouve depuis H27 (19/12/2026).
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK), psql -v ON_ERROR_STOP=1.
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H17 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H17 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.ecart(p_label text) RETURNS void
LANGUAGE plpgsql AS $$ BEGIN RAISE NOTICE 'H17 ECART %', p_label; END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('c1700000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
-- Les seances A et C commencent a D (il y a dix minutes) ; t('3 minutes') = D + 3 min.
CREATE FUNCTION pg_temp.t(p_decalage text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at + p_decalage::interval FROM public.sessions WHERE id = pg_temp.u('a') $$;
CREATE FUNCTION pg_temp.ev(p_seance text, p_qui text, p_type text, p_decalage text) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  VALUES (pg_temp.u(p_seance), pg_temp.u(p_qui), p_type::public.session_event_type, pg_temp.t(p_decalage),
          'livekit_webhook') $$;
CREATE FUNCTION pg_temp.passe(p_decalage text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT private.remplacement_auto_passer(pg_temp.t(p_decalage)) $$;
CREATE FUNCTION pg_temp.notifs(p_qui text, p_evenement text, p_seance text) RETURNS SETOF public.notifications
LANGUAGE sql AS $$
  SELECT n.* FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$ SELECT count(*) FROM pg_temp.notifs(p_qui, p_evenement, p_seance) $$;
-- Les courriels d'une seance, par modele ; « repli » : seulement ceux de repli.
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
CREATE FUNCTION pg_temp.pushs(p_qui text, p_evenement text, p_seance text) RETURNS bigint
LANGUAGE sql AS $$
  SELECT count(*) FROM public.push_sortants s JOIN public.notifications n ON n.id = s.notification_id
   WHERE s.destinataire = pg_temp.u(p_qui) AND s.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
CREATE FUNCTION pg_temp.qui(p_qui text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('test.uid', pg_temp.u(p_qui)::text, true);
  PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
  PERFORM set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;
-- Un envoi push passe, d'issue connue (comme scenarios_h15_repli.sql) : ce qui fait « marcher » ou non le push.
CREATE FUNCTION pg_temp.envoi_push(p_qui text, p_statut text, p_age text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_n uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.notifications (id, destinataire, evenement, params, destination)
  VALUES (v_n, pg_temp.u(p_qui), 'annonce_direction', '{"titre":"t","extrait":"e"}', '/enseignant/journee');
  INSERT INTO public.push_sortants (notification_id, destinataire, evenement, destination, statut, tentatives,
                                    derniere_erreur, cree_le, envoye_le)
  VALUES (v_n, pg_temp.u(p_qui), 'annonce_direction', '/enseignant/journee', p_statut,
          CASE p_statut WHEN 'echec' THEN 5 ELSE 1 END, CASE p_statut WHEN 'echec' THEN 'http 403' END,
          now() - p_age::interval, CASE p_statut WHEN 'envoye' THEN now() - p_age::interval END)
  ON CONFLICT (notification_id) DO UPDATE
    SET statut = EXCLUDED.statut, tentatives = EXCLUDED.tentatives, derniere_erreur = EXCLUDED.derniere_erreur,
        cree_le = EXCLUDED.cree_le, envoye_le = EXCLUDED.envoye_le;
END $$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Reglages : ceux de la production (lus le 18/12/2026). Seul le delai de sortie est pose (la base nue a une autre
-- valeur) ; le reste est lu et verifie.
-- ---------------------------------------------------------------------------------------------------------------------
UPDATE public.app_config SET value = '60'::jsonb WHERE key = 'salle.sorties.delai_secondes';
SELECT pg_temp.vrai(
  public.app_config_int('salle.sorties.delai_secondes', 30) = 60
  AND private.remplacement_reglage('remplacement.avertissement_minutes') = 3
  AND private.remplacement_reglage('remplacement.perte_acces_minutes') = 8
  AND private.remplacement_reglage('remplacement.alerte_direction_minutes') = 3
  AND private.remplacement_reglage('remplacement.seance_non_tenue_minutes') = 30
  AND public.app_config_int('notifications.seuil_diffusion', 0) = 50
  AND 'remplacement_pris:remplacant_maintenant' = ANY (private.app_config_liste('courriels.repli_sans_push'))
  AND NOT ('remplacement_pris' = ANY (private.app_config_liste('courriels.repli_sans_push'))),
  'reglages : sortie 60 s, avertissement 3, perte 8, direction 3, non tenue 30, plafond 50, repli du seul remplacant');

-- ---------------------------------------------------------------------------------------------------------------------
-- Personnes. T, T2, T3 titulaires ; R1 (push qui marche, parle arabe), R2 (aucun push), R3 (iPhone, dernier push
-- refuse) ; C candidat (pending_kyc) ; ADM direction sans push, ADM2 direction avec push ; P tuteur, S et S2 eleves.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
 (pg_temp.u('1'), 'h17-t@test.invalid'), (pg_temp.u('2'), 'h17-t2@test.invalid'), (pg_temp.u('3'), 'h17-t3@test.invalid'),
 (pg_temp.u('11'), 'h17-r1@test.invalid'), (pg_temp.u('12'), 'h17-r2@test.invalid'), (pg_temp.u('13'), 'h17-r3@test.invalid'),
 (pg_temp.u('15'), 'h17-c@test.invalid'), (pg_temp.u('21'), 'h17-adm@test.invalid'), (pg_temp.u('22'), 'h17-adm2@test.invalid'),
 (pg_temp.u('31'), 'h17-p@test.invalid'), (pg_temp.u('32'), 'h17-s@test.invalid'), (pg_temp.u('33'), 'h17-s2@test.invalid');
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris');
INSERT INTO auth.users (id, email) VALUES (pg_temp.u('34'), 'h17-s3@test.invalid');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('1'), 'H17-T', 'teacher', NULL, 'Titulaire', 'A', 'provisional_active', 'male'),
 (pg_temp.u('2'), 'H17-T2', 'teacher', NULL, 'Titulaire', 'B', 'provisional_active', 'male'),
 (pg_temp.u('3'), 'H17-T3', 'teacher', NULL, 'Titulaire', 'C', 'provisional_active', 'male'),
 (pg_temp.u('11'), 'H17-R1', 'teacher', NULL, 'Equipe', 'Un', 'provisional_active', 'male'),
 (pg_temp.u('12'), 'H17-R2', 'teacher', NULL, 'Equipe', 'Deux', 'provisional_active', 'male'),
 (pg_temp.u('13'), 'H17-R3', 'teacher', NULL, 'Equipe', 'Trois', 'provisional_active', 'male'),
 (pg_temp.u('15'), 'H17-C', 'teacher', NULL, 'Candidat', 'C', 'pending_kyc', 'male'),
 (pg_temp.u('21'), 'H17-ADM', 'admin', NULL, 'Direction', 'Un', 'active', 'female'),
 (pg_temp.u('22'), 'H17-ADM2', 'admin', NULL, 'Direction', 'Deux', 'active', 'male'),
 (pg_temp.u('31'), 'H17-P', 'guardian', pg_temp.u('f1'), 'Tuteur', 'P', 'active', 'female'),
 (pg_temp.u('32'), 'H17-S', 'student', pg_temp.u('f1'), 'Eleve', 'S', 'active', 'male'),
 (pg_temp.u('33'), 'H17-S2', 'student', pg_temp.u('f1'), 'Eleve', 'Deux', 'active', 'male'),
 (pg_temp.u('34'), 'H17-S3', 'student', pg_temp.u('f2'), 'Eleve', 'Trois', 'active', 'male');
UPDATE public.households SET primary_guardian_id = pg_temp.u('31') WHERE id = pg_temp.u('f1');
INSERT INTO public.teacher_profiles (profile_id, kyc_status, languages)
SELECT p.id, CASE WHEN p.account_status = 'pending_kyc' THEN 'pending' ELSE 'approved' END,
       CASE WHEN p.id = pg_temp.u('11') THEN ARRAY['ar', 'fr'] ELSE ARRAY['fr'] END
  FROM public.profiles p WHERE p.id::text LIKE 'c1700000-%' AND p.role = 'teacher';
DO $fixture_contrats$
DECLARE v_t record; v_version_ens text; v_version_avis text;
BEGIN
  SELECT version INTO v_version_ens FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_version_avis FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND account_status = 'provisional_active'
                AND id::text LIKE 'c1700000-%' LOOP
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

-- Push : R1 et ADM2 ont recu leur dernier push il y a une heure ; R3 (iPhone) a ete refuse (403) ; R2, T, T2, T3, ADM
-- n'ont aucun abonnement.
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth) VALUES
 (pg_temp.u('11'), 'https://fcm.googleapis.com/fcm/send/h17-r1', repeat('A', 87), repeat('B', 22)),
 (pg_temp.u('13'), 'https://web.push.apple.com/h17-r3', repeat('C', 87), repeat('D', 22)),
 (pg_temp.u('22'), 'https://fcm.googleapis.com/fcm/send/h17-adm2', repeat('E', 87), repeat('F', 22));
SELECT pg_temp.envoi_push('11', 'envoye', '1 hour');
SELECT pg_temp.envoi_push('13', 'echec', '1 hour');
SELECT pg_temp.envoi_push('22', 'envoye', '1 hour');
SELECT pg_temp.vrai(
  private.push_marche(pg_temp.u('11')) AND private.push_marche(pg_temp.u('22'))
  AND NOT private.push_marche(pg_temp.u('12')) AND NOT private.push_marche(pg_temp.u('13'))
  AND NOT private.push_marche(pg_temp.u('1')) AND NOT private.push_marche(pg_temp.u('21')),
  'fixtures : le push marche pour R1 et ADM2 ; ni pour R2 (aucun abonnement), ni pour R3 (iPhone refuse), ni pour T, ni pour ADM');

-- Classes et seances. A et C : 60 minutes, commencees il y a dix minutes, ouvertes. B : demain, en arabe.
INSERT INTO public.groupes
 (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, langue_code, created_at)
VALUES
 (pg_temp.u('aa1'), pg_temp.u('1'), 'enfant', 5, 'H17 classe A', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day'),
 (pg_temp.u('bb1'), pg_temp.u('2'), 'enfant', 5, 'H17 classe B', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '4 days')::int, 18, 'Europe/Paris', 'hommes', 'ar', now() - interval '1 day'),
 (pg_temp.u('cc1'), pg_temp.u('3'), 'enfant', 5, 'H17 classe C', extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'hommes', NULL, now() - interval '1 day');
-- H23 (18/12/2026) : une seance sans eleve qui peut entrer n'est proposee a personne ; S3 (un autre foyer) est dans la
-- classe B, pour que l'absence declaree de B (maillon 2 bis) soit proposee a l'equipe comme avant.
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
VALUES (pg_temp.u('aa1'), pg_temp.u('32'), now() - interval '1 day'),
       (pg_temp.u('cc1'), pg_temp.u('33'), now() - interval '1 day'),
       (pg_temp.u('bb1'), pg_temp.u('34'), now() - interval '1 day');
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id) VALUES
 (pg_temp.u('a'), pg_temp.u('1'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('aa1')),
 (pg_temp.u('b'), pg_temp.u('2'), date_trunc('second', now()) + interval '1 day', date_trunc('second', now()) + interval '1 day 1 hour', 'planned', 'standard', pg_temp.u('bb1')),
 (pg_temp.u('c'), pg_temp.u('3'), date_trunc('second', now()) - interval '10 minutes', date_trunc('second', now()) + interval '50 minutes', 'planned', 'standard', pg_temp.u('cc1'));
UPDATE public.sessions SET created_at = now() - interval '1 day' WHERE id IN (pg_temp.u('a'), pg_temp.u('b'), pg_temp.u('c'));
UPDATE public.sessions SET status = 'preflight' WHERE id IN (pg_temp.u('a'), pg_temp.u('c'));
UPDATE public.sessions SET status = 'in_progress' WHERE id IN (pg_temp.u('a'), pg_temp.u('c'));

-- =====================================================================================================================
-- Maillon 1 : le titulaire est absent au debut du cours (A et C).
-- =====================================================================================================================
SELECT pg_temp.passe('2 minutes');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                                 WHERE p.session_id IN (pg_temp.u('a'), pg_temp.u('c'))),
  'maillon 1, D+2 : avant T + avertissement, aucune pre-alerte');
SELECT pg_temp.passe('3 minutes');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation p
           WHERE p.session_id = pg_temp.u('a') AND p.evenement = 'pre_alerte' AND p.cycle = 1)
  AND pg_temp.n('1', 'remplacement_avertissement', 'a') = 1,
  'maillon 1, D+3 : pre-alerte du cycle 1 ; le titulaire est averti');
SELECT pg_temp.vrai(
  pg_temp.n('11', 'remplacement_pre_alerte', 'a') = 1 AND pg_temp.n('12', 'remplacement_pre_alerte', 'a') = 1
  AND pg_temp.n('13', 'remplacement_pre_alerte', 'a') = 1
  AND pg_temp.n('1', 'remplacement_pre_alerte', 'a') = 0 AND pg_temp.n('15', 'remplacement_pre_alerte', 'a') = 0
  AND pg_temp.n('2', 'remplacement_pre_alerte', 'a') = 1 AND pg_temp.n('3', 'remplacement_pre_alerte', 'a') = 0,
  'maillon 1 : l''alerte va a toute l''equipe recrutee et libre a l''heure (T2 oui, T3 qui fait cours non), jamais au titulaire ni au candidat');
-- La regle (DECISION-REMPLACEMENT) : alerte a toute l'equipe, puis rang par genre puis langue a l'acceptation.
SELECT pg_temp.vrai(
  private.remplacement_rang(pg_temp.u('b'), pg_temp.u('11')) = 1
  AND private.remplacement_rang(pg_temp.u('b'), pg_temp.u('12')) = 2,
  'maillon 1 : le rang suit la regle (genre puis langue) : R1, qui parle la langue de la classe B, passe avant R2');
-- Canaux : push a qui l'a, cloche a tous, courriel de repli a qui n'a pas de push, rien d'autre.
SELECT pg_temp.vrai(
  pg_temp.pushs('11', 'remplacement_pre_alerte', 'a') = 1 AND pg_temp.pushs('13', 'remplacement_pre_alerte', 'a') = 1
  AND pg_temp.pushs('12', 'remplacement_pre_alerte', 'a') = 0,
  'maillon 1 : un push part a R1 et a R3 (abonnes), aucun a R2 (aucun abonnement)');
SELECT pg_temp.vrai(
  pg_temp.replis('12', 'remplacement_pre_alerte', 'a') = 1 AND pg_temp.replis('13', 'remplacement_pre_alerte', 'a') = 1
  AND pg_temp.courriels('11', 'remplacement_pre_alerte', 'a') = 0
  AND pg_temp.replis('1', 'remplacement_avertissement', 'a') = 1
  AND (SELECT count(*) FROM public.courriels_sortants c
        WHERE c.modele = 'remplacement_pre_alerte' AND c.donnees ->> 'session_id' = pg_temp.u('a')::text)
      <= public.app_config_int('notifications.seuil_diffusion', 50),
  'maillon 1 : courriel de repli a R2 et R3 (push qui ne marche pas), un chacun ; aucun a R1 ; le titulaire sans push a son avertissement ; sous le plafond');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.courriels_sortants c
               WHERE c.modele IN ('remplacement_pre_alerte', 'remplacement_avertissement', 'remplacement_propose',
                                  'remplacement_pris', 'remplacement_personne_en_salle', 'enseignant_sorti_salle',
                                  'remplacement_inutile', 'seance_reportee_direction')
                 AND c.donnees ->> 'session_id' IN (pg_temp.u('a')::text, pg_temp.u('c')::text)
                 AND (c.donnees ->> 'repli')::boolean IS NOT TRUE),
  'maillon 1 : aucun courriel d''alerte a quelqu''un dont le push marche (pas de courriel hors repli)');
-- La direction : D+3, personne en salle pour A et C ; ADM2 par push et cloche, ADM (sans push) par un courriel de repli.
SELECT pg_temp.vrai(
  pg_temp.n('21', 'remplacement_personne_en_salle', 'a') = 1 AND pg_temp.n('22', 'remplacement_personne_en_salle', 'a') = 1
  AND pg_temp.pushs('22', 'remplacement_personne_en_salle', 'a') = 1
  AND pg_temp.replis('21', 'remplacement_personne_en_salle', 'a') = 1
  AND pg_temp.courriels('22', 'remplacement_personne_en_salle', 'a') = 0,
  'maillon 1, direction : cloche pour tous, push pour ADM2 (pas de courriel), un courriel de repli pour ADM');
-- La famille : a D+3, rien n'arrive a l'eleve ni au tuteur.
SELECT pg_temp.ecart(format('ELV-2 : a D+3, l''eleve de A a %s notification et la salle lui affiche une phrase fixe '
  '(« Votre enseignant arrive bientot »), ecrite dans l''application, pas lue au serveur',
  (SELECT count(*) FROM public.notifications n WHERE n.destinataire IN (pg_temp.u('32'), pg_temp.u('31'))
     AND n.params ->> 'session_id' = pg_temp.u('a')::text)));

-- =====================================================================================================================
-- Maillon 3 (ENS-2) : le titulaire de A entre 3 secondes, puis sort.
-- =====================================================================================================================
SELECT pg_temp.ev('a', '1', 'joined', '4 minutes');
SELECT pg_temp.ev('a', '1', 'left', '4 minutes 3 seconds');
SELECT pg_temp.passe('4 minutes 30 seconds');
SELECT pg_temp.vrai(
  private.enseignant_present(pg_temp.u('a'), pg_temp.u('1'), pg_temp.t('4 minutes 30 seconds'))
  AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                   WHERE p.session_id = pg_temp.u('a') AND p.evenement = 'remplacement_inutile')
  AND private.remplacement_cycle(pg_temp.u('a')) = 1,
  'maillon 3, D+4:30 : sorti depuis 27 s (dans le delai), le cycle 1 reste ouvert, rien n''est ferme');
SELECT pg_temp.passe('5 minutes 4 seconds');
SELECT private.as_sorties_enseignant(pg_temp.t('5 minutes 4 seconds'));
SELECT pg_temp.vrai(
  NOT private.enseignant_present(pg_temp.u('a'), pg_temp.u('1'), pg_temp.t('5 minutes 4 seconds'))
  AND NOT EXISTS (SELECT 1 FROM public.remplacements_preparation p
                   WHERE p.session_id = pg_temp.u('a') AND p.evenement = 'remplacement_inutile')
  AND private.remplacement_cycle(pg_temp.u('a')) = 1
  AND EXISTS (SELECT 1 FROM public.sorties_enseignant_salle x WHERE x.session_id = pg_temp.u('a'))
  AND pg_temp.n('21', 'enseignant_sorti_salle', 'a') = 1 AND pg_temp.pushs('22', 'enseignant_sorti_salle', 'a') = 1
  AND pg_temp.replis('21', 'enseignant_sorti_salle', 'a') = 1,
  'maillon 3, D+5:04 : sorti depuis 61 s, le passage de 3 s n''a rien ferme ; la sortie est vue par le serveur seul (tache minute), signalee a la direction');
SELECT pg_temp.qui('11');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(public.offres_remplacement()) e
                             WHERE e ->> 'seance_id' = pg_temp.u('a')::text AND e ->> 'etat' = 'preparation'),
  'maillon 3 : R1 voit toujours la preparation de A');

-- =====================================================================================================================
-- Maillon 2 : R1 se dit pret ; a l'echeance, la seance lui est confiee.
-- =====================================================================================================================
SELECT pg_temp.vrai(public.se_declarer_pret_remplacement(pg_temp.u('a')) ->> 'etat' = 'retenu',
  'maillon 2 : R1 pret, retenu');
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.passe('7 minutes 59 seconds');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('a')),
  'maillon 2, D+7:59 : avant l''echeance (pre-alerte + perte - avertissement), rien');
SELECT pg_temp.passe('8 minutes');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('a')
           AND r.evenement = 'absence_declaree' AND r.origine = 'auto')
  AND EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('a')
               AND r.evenement = 'remplacement_pris' AND r.enseignant_remplacant_id = pg_temp.u('11'))
  AND private.c29_enseignant_effectif_session(pg_temp.u('a')) = pg_temp.u('11'),
  'maillon 2, D+8 : la seance prend le remplacant (R1 devient l''enseignant de la seance)');
-- F1 : le remplacant est prevenu, dans la cloche et en push, avec sa propre phrase ; pas de courriel (son push marche).
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notifs('11', 'remplacement_pris', 'a') n
           WHERE n.params ->> 'portee' = 'remplacant_maintenant' AND n.destination = '/enseignant/journee')
  AND EXISTS (SELECT 1 FROM public.push_sortants s JOIN public.notifications n ON n.id = s.notification_id
               WHERE s.destinataire = pg_temp.u('11') AND s.evenement = 'remplacement_pris'
                 AND s.portee = 'remplacant_maintenant' AND n.params ->> 'session_id' = pg_temp.u('a')::text)
  AND pg_temp.courriels('11', 'remplacement_pris', 'a') = 0,
  'F1 : R1 apprend que la seance lui est confiee (cloche, push « entrez dans la salle maintenant ») ; aucun courriel, son push marche');
-- F2 : aucune proposition « J'accepte » a l'equipe pour une seance deja confiee.
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'remplacement_propose'
               AND n.params ->> 'session_id' = pg_temp.u('a')::text)
  AND NOT EXISTS (SELECT 1 FROM public.courriels_sortants c WHERE c.modele = 'remplacement_propose'
                   AND c.donnees ->> 'session_id' = pg_temp.u('a')::text),
  'F2 : aucune fausse alerte « un remplacement vous est propose » (ni cloche, ni push, ni courriel)');
-- Les autres : leur alerte se ferme, la cloche dit vrai, l'offre dit « pris par un collegue ».
SELECT pg_temp.vrai(
  pg_temp.n('12', 'remplacement_pris', 'a') = 1 AND pg_temp.n('13', 'remplacement_pris', 'a') = 1
  AND (SELECT n.params ->> 'portee' FROM pg_temp.notifs('12', 'remplacement_pris', 'a') n) IS NULL
  AND pg_temp.courriels('12', 'remplacement_pris', 'a') = 0 AND pg_temp.courriels('13', 'remplacement_pris', 'a') = 0
  AND NOT EXISTS (SELECT 1 FROM public.notifications n
                   WHERE n.evenement = 'remplacement_pre_alerte' AND n.params ->> 'session_id' = pg_temp.u('a')::text
                     AND n.geste_requis AND n.geste_fait_le IS NULL),
  'maillon 2 : R2 et R3 lisent « le remplacement est attribue » (cloche, sans courriel) ; toutes les pre-alertes de A sont closes');
SELECT pg_temp.qui('12');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(public.offres_remplacement()) e
                             WHERE e ->> 'seance_id' = pg_temp.u('a')::text AND e ->> 'etat' = 'prise_par_un_collegue'),
  'maillon 2 : l''ecran de R2 dit « pris par un collegue »');
RESET ROLE;
SELECT pg_temp.qui('11');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM jsonb_array_elements(public.offres_remplacement()) e
                             WHERE e ->> 'seance_id' = pg_temp.u('a')::text AND e ->> 'etat' = 'prise_par_moi'),
  'maillon 2 : l''ecran de R1 dit « pris par moi »');
RESET ROLE;
SELECT pg_temp.personne();
-- H18 (18/12/2026) : un fait, une phrase. L'absence automatique n'existe qu'avec la prise du meme instant : la famille
-- ne lit plus « l'enseignant manque » avant « un remplacant arrive ».
SELECT pg_temp.vrai(
  pg_temp.n('32', 'titulaire_en_retard', 'a') = 0 AND pg_temp.n('32', 'remplacant_arrive', 'a') = 1
  AND pg_temp.n('31', 'titulaire_en_retard', 'a') = 0 AND pg_temp.n('31', 'remplacant_arrive', 'a') = 1,
  'maillon 2 : l''eleve et son tuteur lisent une seule phrase, qu''un remplacant arrive (cloche ; H18)');
-- Le jeton de la salle : delivre par le serveur au remplacant des la prise (la tache tourne chaque minute) ; refuse au
-- titulaire une fois le remplacant entre.
DO $jeton$
BEGIN
  IF public.autoriser_jeton_video(pg_temp.u('a'), pg_temp.u('11'), 'wss://a', 'wss://b') ->> 'role' <> 'teacher' THEN
    RAISE EXCEPTION 'H17 ROUGE : R1 (pris) n''a pas son jeton enseignant';
  END IF;
  RAISE NOTICE 'H17 OK maillon 2 : R1 recoit son jeton de salle (role enseignant) des la prise';
END
$jeton$;
SELECT pg_temp.ev('a', '11', 'joined', '8 minutes 30 seconds');
DO $jeton_titulaire$
BEGIN
  BEGIN
    PERFORM public.autoriser_jeton_video(pg_temp.u('a'), pg_temp.u('1'), 'wss://a', 'wss://b');
    RAISE EXCEPTION 'H17 ROUGE : le titulaire a recu un jeton apres l''entree du remplacant';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'H17 OK maillon 2 : le titulaire qui revient apres l''entree du remplacant n''a pas de jeton';
END
$jeton_titulaire$;
SELECT pg_temp.passe('10 minutes');
SELECT pg_temp.vrai(private.remplacement_cycle(pg_temp.u('a')) = 1,
  'maillon 2 : remplacant en classe, aucun cycle nouveau');

-- Le remplacant qui sort et ne revient pas (H2, point 6) : ecart constate par H17, ferme par H27 (19/12/2026) ;
-- le circuit du remplacement repart, au nom du remplacant parti.
SELECT pg_temp.ev('a', '11', 'left', '12 minutes');
SELECT pg_temp.passe('14 minutes');
SELECT private.as_sorties_enseignant(pg_temp.t('14 minutes'));
SELECT pg_temp.vrai(
  private.remplacement_cycle(pg_temp.u('a')) = 2
  AND EXISTS (SELECT 1 FROM public.remplacements_preparation p WHERE p.session_id = pg_temp.u('a')
                AND p.evenement = 'pre_alerte' AND p.cycle = 2 AND p.enseignant_absent_id = pg_temp.u('11'))
  AND (SELECT count(*) FROM public.sorties_enseignant_salle x WHERE x.session_id = pg_temp.u('a')) >= 1,
  'maillon 2 (H27) : R1 sorti depuis 2 minutes : le cycle 2 repart a son nom ; la direction lit la sortie');
SELECT pg_temp.ev('a', '11', 'joined', '15 minutes');

-- =====================================================================================================================
-- Maillon 2 bis : « J'accepte » sur une absence declaree (B, demain) ; la fenetre de priorite tranche par le serveur.
-- =====================================================================================================================
SELECT pg_temp.qui('2');
SET LOCAL ROLE authenticated;
SELECT public.declarer_absence_seance(pg_temp.u('b'), pg_temp.u('cb1'));
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  pg_temp.n('11', 'remplacement_propose', 'b') = 1 AND pg_temp.n('12', 'remplacement_propose', 'b') = 1
  AND pg_temp.n('13', 'remplacement_propose', 'b') = 1 AND pg_temp.n('2', 'remplacement_propose', 'b') = 0
  AND pg_temp.n('15', 'remplacement_propose', 'b') = 0
  AND pg_temp.pushs('11', 'remplacement_propose', 'b') = 1
  AND pg_temp.replis('12', 'remplacement_propose', 'b') = 1 AND pg_temp.replis('13', 'remplacement_propose', 'b') = 1
  AND pg_temp.courriels('11', 'remplacement_propose', 'b') = 0,
  'maillon 2 bis : l''absence declaree est proposee a l''equipe (push a R1, courriel de repli a R2 et R3), ni au titulaire ni au candidat');
SELECT pg_temp.qui('12');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.prendre_remplacement(pg_temp.u('b'), pg_temp.u('cb2')) ->> 'etat' = 'enAttente',
  'maillon 2 bis : R2 (rang 2) accepte : en attente, la fenetre laisse sa chance a un rang 1');
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(private.remplacement_fenetres_passer() = 0,
  'maillon 2 bis : avant la fin de la fenetre, le serveur ne tranche rien');
SELECT pg_catalog.pg_sleep(private.remplacement_reglage('remplacement.fenetre_priorite_secondes') + 0.3);
SELECT pg_temp.vrai(private.remplacement_fenetres_passer() = 1,
  'maillon 2 bis : a la fin de la fenetre (reglage lu), le serveur tranche');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('b')
                             AND r.evenement = 'remplacement_pris' AND r.enseignant_remplacant_id = pg_temp.u('12')),
  'maillon 2 bis : B est confiee a R2, seul a avoir accepte');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notifs('12', 'remplacement_pris', 'b') n
           WHERE n.params ->> 'portee' = 'remplacant' AND n.destination = '/enseignant/journee')
  AND pg_temp.replis('12', 'remplacement_pris', 'b') = 1
  AND (SELECT c.donnees ->> 'portee' FROM public.courriels_sortants c
        WHERE c.destinataire_profil = pg_temp.u('12') AND c.modele = 'remplacement_pris'
          AND c.donnees ->> 'session_id' = pg_temp.u('b')::text) = 'remplacant',
  'F1 : R2, sans push, apprend dans la cloche et par un courriel de repli que la seance de demain lui est confiee');
SELECT pg_temp.vrai(
  pg_temp.n('11', 'remplacement_pris', 'b') = 1 AND pg_temp.n('13', 'remplacement_pris', 'b') = 1
  AND pg_temp.courriels('13', 'remplacement_pris', 'b') = 0 AND pg_temp.courriels('11', 'remplacement_pris', 'b') = 0
  AND NOT EXISTS (SELECT 1 FROM public.notifications n
                   WHERE n.evenement = 'remplacement_propose' AND n.params ->> 'session_id' = pg_temp.u('b')::text
                     AND n.geste_requis AND n.geste_fait_le IS NULL),
  'maillon 2 bis : les autres lisent « attribue » (sans courriel), toutes les propositions de B sont closes');
-- Celui qui decide dans son propre appel ne recoit pas de notification en plus : son ecran le lui dit.
SELECT pg_temp.qui('12');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(public.prendre_remplacement(pg_temp.u('b'), pg_temp.u('cb2')) ->> 'etat' = 'acceptee'
  AND pg_temp.n('12', 'remplacement_pris', 'b') = 1,
  'maillon 2 bis : R2 rappelle, son ecran dit « acceptee » ; une seule notification');
RESET ROLE;
SELECT pg_temp.personne();

-- =====================================================================================================================
-- Maillon 5 : personne n'accepte (C).
-- =====================================================================================================================
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.remplacements_seance r WHERE r.session_id = pg_temp.u('c'))
  AND pg_temp.n('21', 'remplacement_personne_en_salle', 'c') = 1
  AND pg_temp.pushs('22', 'remplacement_personne_en_salle', 'c') = 1
  AND pg_temp.replis('21', 'remplacement_personne_en_salle', 'c') = 1,
  'maillon 5 : sans personne de pret, rien n''est confie ; la direction a ete alertee a D+3 (push ADM2, repli ADM)');
SELECT pg_temp.ecart(format('ELV-2 : de D+0 a D+29, l''eleve et le tuteur de C ont %s notification ; la salle affiche '
  'la meme phrase fixe pendant 30 minutes',
  (SELECT count(*) FROM public.notifications n WHERE n.destinataire IN (pg_temp.u('33'), pg_temp.u('31'))
     AND n.params ->> 'session_id' = pg_temp.u('c')::text)));
SELECT pg_temp.passe('29 minutes 59 seconds');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = pg_temp.u('c')),
  'maillon 5, D+29:59 : pas encore reportee');
SELECT pg_temp.passe('30 minutes');
SELECT pg_temp.vrai(
  (SELECT status FROM public.sessions WHERE id = pg_temp.u('c')) = 'teacher_absent'
  AND EXISTS (SELECT 1 FROM public.seances_reportees r WHERE r.session_id = pg_temp.u('c')
               AND r.seance_nouvelle_id IS NULL),
  'maillon 5, D+30 : seance non tenue, reportee (sans enseignant), aucune nouvelle date fixee par le serveur');
SELECT pg_temp.vrai(
  pg_temp.n('33', 'seance_reportee', 'c') = 1 AND pg_temp.n('31', 'seance_reportee', 'c') = 1
  AND pg_temp.courriels('31', 'seance_reportee', 'c') = 1,
  'maillon 5 : l''eleve et le tuteur sont prevenus (cloche) ; le tuteur recoit le courriel « seance reportee »');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM pg_temp.notifs('21', 'seance_reportee', 'c') n WHERE n.params ->> 'portee' = 'direction')
  AND EXISTS (SELECT 1 FROM pg_temp.notifs('22', 'seance_reportee', 'c') n WHERE n.params ->> 'portee' = 'direction')
  AND pg_temp.replis('21', 'seance_reportee_direction', 'c') = 1
  AND pg_temp.courriels('22', 'seance_reportee_direction', 'c') = 0,
  'maillon 5 : la direction, cloche ; push pour ADM2 sans courriel ; un courriel de repli pour ADM (sans push)');
SELECT pg_temp.vrai(public.motif_refus_salle(pg_temp.u('c'), pg_temp.u('3')) ->> 'motif' = 'seance_reportee',
  'maillon 5 : le titulaire de C lit « seance reportee »');
DO $salle_fermee$
BEGIN
  BEGIN
    PERFORM public.autoriser_jeton_video(pg_temp.u('c'), pg_temp.u('3'), 'wss://a', 'wss://b');
    RAISE EXCEPTION 'H17 ROUGE : un jeton de salle pour une seance reportee';
  EXCEPTION WHEN check_violation THEN
    IF SQLERRM <> 'seance reportee' THEN RAISE; END IF;
  END;
  RAISE NOTICE 'H17 OK maillon 5 : la salle d''une seance reportee ne delivre plus de jeton';
END
$salle_fermee$;

-- =====================================================================================================================
-- Maillon 6 (lecture) : la paie de A va a l'enseignant de la seance, le remplacant.
-- =====================================================================================================================
SELECT pg_temp.vrai(private.c29_enseignant_effectif_session(pg_temp.u('a')) = pg_temp.u('11')
  AND (SELECT status FROM public.sessions WHERE id = pg_temp.u('a')) = 'in_progress',
  'maillon 6 : A reste en cours, son enseignant (paie comprise) est R1 ; le partage des minutes : scenarios_h13_paie_juste.sql');

-- Droits : les fonctions touchees ne s'appellent pas depuis le client.
SELECT pg_temp.vrai(
  NOT has_function_privilege('authenticated', 'public.remplacements_seance_notifier_enseignants()', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.remplacements_seance_notifier_enseignants()', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.courriel_depuis_notification()', 'EXECUTE'),
  'droits : declencheur et porte des courriels fermes au client');

ROLLBACK;
