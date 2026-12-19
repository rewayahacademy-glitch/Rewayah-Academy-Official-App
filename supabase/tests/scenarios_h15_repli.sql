-- H15 REPLI SANS PUSH (18/12/2026) : migration 20261218500000.
-- Regle : une alerte de remplacement, ou un incident de seance de la direction, part par courriel a un enseignant ou a
-- une personne de la direction au compte actif dont le push ne marche pas ; des que le push marche, plus de courriel.
-- Les candidats, les familles et les diffusions restent sans courriel ; un modele hors de la liste de repli reste
-- interdit.
-- Prouve :
--   0. les reglages (liste de repli, remplacement_propose rejoint les modeles « jamais ») ;
--   1. private.push_marche : sans abonnement, dernier envoi reussi, dernier envoi en echec, abonnement neuf ;
--   2. la pre-alerte (par la notification, comme le circuit H2) : enseignant actif sans push -> une ligne de repli ;
--      avec push -> aucune ; push en echec -> une ; candidat, enseignant provisoire, famille -> aucune ;
--      la meme alerte deux fois -> une ligne ; un nouveau cycle -> une seconde ;
--   3. l'alerte « J'accepte » (remplacement_propose) : seulement en repli ;
--   4. la direction : « personne en salle » arrive par deux chemins (notification, puis appel direct avec la classe) ->
--      une seule ligne, completee ; la limite d'un courriel par jour (DIR-3) ne bloque pas le repli ; la seance reportee
--      et la sortie de l'enseignant -> une ligne, la cloche toujours posee ;
--   5. un modele hors de la liste (remplacement_inutile, remplacement_pris) reste interdit ;
--   6. une diffusion a des enseignants sans push -> aucun courriel ;
--   7. au plus notifications.seuil_diffusion courriels de repli par alerte ;
--   8. le push se met a marcher -> plus de courriel ;
--   9. droits fermes au client.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H15 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H15 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('a1500000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
-- Les lignes de repli d'une personne pour un modele.
CREATE FUNCTION pg_temp.replis(p_qui text, p_modele text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants s
   WHERE s.destinataire_profil = pg_temp.u(p_qui) AND s.modele = p_modele AND (s.donnees ->> 'repli')::boolean IS TRUE $$;
CREATE FUNCTION pg_temp.lignes(p_qui text, p_modele text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants s
   WHERE s.destinataire_profil = pg_temp.u(p_qui) AND s.modele = p_modele $$;
-- Une pre-alerte, telle que le circuit H2 la pose (private.push1_ajouter, source = seance et cycle).
CREATE FUNCTION pg_temp.pre_alerte(p_qui text, p_seance text, p_cycle integer) RETURNS integer LANGUAGE sql AS $$
  SELECT private.push1_ajouter(pg_temp.u(p_qui), 'remplacement_pre_alerte',
    jsonb_build_object('session_id', pg_temp.u(p_seance), 'cycle', p_cycle),
    '/enseignant/journee/remplacements', pg_temp.u(p_seance)::text || ':' || p_cycle) $$;
-- Un envoi push dont l'issue est connue, il y a p_age.
CREATE FUNCTION pg_temp.envoi_push(p_qui text, p_statut text, p_age text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_n uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.notifications (id, destinataire, evenement, params, destination)
  VALUES (v_n, pg_temp.u(p_qui), 'annonce_direction', '{"titre":"t","extrait":"e"}', '/enseignant/journee');
  INSERT INTO public.push_sortants (notification_id, destinataire, evenement, destination, statut, tentatives,
                                    derniere_erreur, cree_le, envoye_le)
  VALUES (v_n, pg_temp.u(p_qui), 'annonce_direction', '/enseignant/journee', p_statut,
          CASE p_statut WHEN 'echec' THEN 5 ELSE 1 END,
          CASE p_statut WHEN 'echec' THEN 'http 403' END,
          now() - p_age::interval, CASE p_statut WHEN 'envoye' THEN now() - p_age::interval END)
  ON CONFLICT (notification_id) DO UPDATE
    SET statut = EXCLUDED.statut, tentatives = EXCLUDED.tentatives, derniere_erreur = EXCLUDED.derniere_erreur,
        cree_le = EXCLUDED.cree_le, envoye_le = EXCLUDED.envoye_le;
END $$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Fixtures. A1 direction sans push ; A2 direction dont le push marche ; T1 enseignant sans abonnement ; T2 abonne, dernier
-- envoi reussi ; T3 abonne, dernier envoi en echec ; T4 abonne depuis peu, aucun envoi ; C candidat (pending_kyc) ;
-- P enseignant provisoire ; G tuteur ; M1..M60 enseignants actifs sans push (limite par alerte).
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
 (pg_temp.u('1'), 'h15-a1@test.invalid'), (pg_temp.u('2'), 'h15-a2@test.invalid'),
 (pg_temp.u('11'), 'h15-t1@test.invalid'), (pg_temp.u('12'), 'h15-t2@test.invalid'),
 (pg_temp.u('13'), 'h15-t3@test.invalid'), (pg_temp.u('14'), 'h15-t4@test.invalid'),
 (pg_temp.u('15'), 'h15-c@test.invalid'), (pg_temp.u('16'), 'h15-p@test.invalid'),
 (pg_temp.u('17'), 'h15-g@test.invalid');
INSERT INTO auth.users (id, email)
SELECT pg_temp.u((1000 + i)::text), 'h15-m' || i || '@test.invalid' FROM generate_series(1, 60) i;
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('1'), 'RA-26-1501', 'admin', NULL, 'Fixture', 'A1', 'active', 'male'),
 (pg_temp.u('2'), 'RA-26-1502', 'admin', NULL, 'Fixture', 'A2', 'active', 'female'),
 (pg_temp.u('11'), 'RA-26-1511', 'teacher', NULL, 'Fixture', 'T1', 'provisional_active', 'male'),
 (pg_temp.u('12'), 'RA-26-1512', 'teacher', NULL, 'Fixture', 'T2', 'provisional_active', 'male'),
 (pg_temp.u('13'), 'RA-26-1513', 'teacher', NULL, 'Fixture', 'T3', 'provisional_active', 'female'),
 (pg_temp.u('14'), 'RA-26-1514', 'teacher', NULL, 'Fixture', 'T4', 'provisional_active', 'female'),
 (pg_temp.u('15'), 'RA-26-1515', 'teacher', NULL, 'Fixture', 'C', 'pending_kyc', 'male'),
 (pg_temp.u('16'), 'RA-26-1516', 'teacher', NULL, 'Fixture', 'P', 'provisional_active', 'male'),
 (pg_temp.u('17'), 'RA-26-1517', 'guardian', pg_temp.u('f1'), 'Fixture', 'G', 'active', 'female');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u((1000 + i)::text), 'RA-26-5' || lpad(i::text, 3, '0'), 'teacher', NULL, 'Fixture', 'M' || i,
       'provisional_active', 'male'
  FROM generate_series(1, 60) i;
INSERT INTO public.teacher_profiles (profile_id, kyc_status)
SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE 'a1500000-%' AND role = 'teacher' AND account_status = 'provisional_active';
-- Les enseignants actifs le deviennent comme en production : contrats signes, puis compte actif (P reste provisoire).
DO $fixture_contrats$
DECLARE v_t record; v_version_ens text; v_version_avis text;
BEGIN
  SELECT version INTO v_version_ens FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_version_avis FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND account_status = 'provisional_active'
                AND id::text LIKE 'a1500000-%' AND id <> pg_temp.u('16') LOOP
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
SELECT pg_temp.vrai((SELECT count(*) FROM public.profiles WHERE id::text LIKE 'a1500000-%' AND role = 'teacher'
                      AND account_status = 'active') = 64, 'fixtures : 64 enseignants actifs');

-- Abonnements : A2, T2, T3, T4. Issues connues : A2 et T2 ont recu il y a une heure ; T3 a echoue il y a une heure.
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth) VALUES
 (pg_temp.u('2'), 'https://fcm.googleapis.com/fcm/send/h15-a2', repeat('A', 87), repeat('B', 22)),
 (pg_temp.u('12'), 'https://fcm.googleapis.com/fcm/send/h15-t2', repeat('C', 87), repeat('D', 22)),
 (pg_temp.u('13'), 'https://web.push.apple.com/h15-t3', repeat('E', 87), repeat('F', 22)),
 (pg_temp.u('14'), 'https://fcm.googleapis.com/fcm/send/h15-t4', repeat('G', 87), repeat('H', 22));
SELECT pg_temp.envoi_push('2', 'envoye', '1 hour');
SELECT pg_temp.envoi_push('12', 'envoye', '1 hour');
SELECT pg_temp.envoi_push('13', 'envoye', '2 hours');
SELECT pg_temp.envoi_push('13', 'echec', '1 hour');

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Reglages.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(private.app_config_liste('courriels.repli_sans_push') @> ARRAY[
  'remplacement_pre_alerte', 'remplacement_avertissement', 'remplacement_propose', 'remplacement_personne_en_salle',
  'enseignant_sorti_salle', 'seance_reportee_direction'], 'reglage courriels.repli_sans_push : les six alertes');
SELECT pg_temp.vrai('remplacement_propose' = ANY (private.app_config_liste('courriels.modeles_jamais'))
  AND NOT private.notification_avec_courriel('remplacement_propose', NULL)
  AND NOT EXISTS (SELECT 1 FROM private.notification_courriel WHERE evenement = 'remplacement_propose' AND courriel),
  'remplacement_propose : plus de courriel a toute l''equipe (table de decision d''accord)');
SELECT pg_temp.vrai('remplacement_pris' = ANY (private.app_config_liste('courriels.modeles_jamais'))
  AND NOT ('remplacement_pris' = ANY (private.app_config_liste('courriels.repli_sans_push')))
  AND NOT private.notification_avec_courriel('remplacement_pris', NULL)
  AND NOT private.notification_avec_courriel('remplacement_pris', 'foyer')
  AND NOT EXISTS (SELECT 1 FROM private.notification_courriel WHERE evenement = 'remplacement_pris' AND courriel),
  'remplacement_pris : plus de courriel (decision du pilote du 18/12), ni repli');
SELECT pg_temp.vrai(NOT ('remplacement_inutile' = ANY (private.app_config_liste('courriels.repli_sans_push')))
  AND 'remplacement_inutile' = ANY (private.app_config_liste('courriels.modeles_jamais')),
  'remplacement_inutile : interdit et hors du repli');

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. Le push marche-t-il ?
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(NOT private.push_marche(pg_temp.u('11')), 'T1 sans abonnement : le push ne marche pas');
SELECT pg_temp.vrai(private.push_marche(pg_temp.u('12')), 'T2 abonne, dernier envoi reussi : le push marche');
SELECT pg_temp.vrai(NOT private.push_marche(pg_temp.u('13')), 'T3 abonne, dernier envoi en echec : le push ne marche pas');
SELECT pg_temp.vrai(private.push_marche(pg_temp.u('14')), 'T4 abonne, aucun envoi encore : presume qui marche');
SELECT pg_temp.vrai(NOT private.push_marche(pg_temp.u('1')) AND private.push_marche(pg_temp.u('2')),
  'direction : A1 sans push, A2 avec');
SELECT pg_temp.vrai(NOT private.push_marche(NULL), 'personne inconnue : faux');
SELECT pg_temp.vrai(
  private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('11'))
  AND NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('12'))
  AND NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('15'))
  AND NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('16'))
  AND NOT private.courriel_repli_sans_push('remplacement_pre_alerte', pg_temp.u('17'))
  AND NOT private.courriel_repli_sans_push('remplacement_inutile', pg_temp.u('11'))
  AND NOT private.courriel_repli_sans_push('remplacement_pris', pg_temp.u('11'))
  AND NOT private.courriel_repli_sans_push(NULL, pg_temp.u('11')),
  'repli : enseignant actif sans push seulement, et seulement pour un modele de la liste');

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. La pre-alerte, par la notification (chemin du circuit H2).
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.pre_alerte(q, 'd1', 1) FROM unnest(ARRAY['11', '12', '13', '14', '15', '16', '17']) q;
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'remplacement_pre_alerte'
                      AND destinataire::text LIKE 'a1500000-%') = 7, 'la cloche est posee pour tous');
SELECT pg_temp.vrai(pg_temp.replis('11', 'remplacement_pre_alerte') = 1,
  'T1, enseignant actif sans push : une ligne de courriel de repli');
SELECT pg_temp.vrai(pg_temp.lignes('12', 'remplacement_pre_alerte') = 0, 'T2, push qui marche : aucun courriel');
SELECT pg_temp.vrai(pg_temp.replis('13', 'remplacement_pre_alerte') = 1, 'T3, dernier push en echec : un courriel de repli');
SELECT pg_temp.vrai(pg_temp.lignes('14', 'remplacement_pre_alerte') = 0, 'T4, abonne sans envoi : aucun courriel');
SELECT pg_temp.vrai(pg_temp.lignes('15', 'remplacement_pre_alerte') = 0, 'C, candidat : aucun courriel');
SELECT pg_temp.vrai(pg_temp.lignes('16', 'remplacement_pre_alerte') = 0, 'P, enseignant provisoire : aucun courriel');
SELECT pg_temp.vrai(pg_temp.lignes('17', 'remplacement_pre_alerte') = 0, 'G, famille : aucun courriel');
SELECT pg_temp.vrai((SELECT s.categorie = 'classes' AND s.statut = 'en_attente' AND s.destinataire_adresse = 'h15-t1@test.invalid'
                          AND s.cle_idempotence LIKE 'notification:%' AND s.donnees ->> 'session_id' = pg_temp.u('d1')::text
                          AND s.donnees ->> 'destination' = '/enseignant/journee/remplacements'
                          AND NOT s.donnees ? 'jeton_desinscription'
                       FROM public.courriels_sortants s
                      WHERE s.destinataire_profil = pg_temp.u('11') AND s.modele = 'remplacement_pre_alerte'),
  'la ligne de T1 : categorie classes, en attente, seance et destination, sans jeton de desinscription');
-- La meme alerte une seconde fois (appel direct, autre cle) : toujours une ligne ; un nouveau cycle : une seconde.
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'remplacement_pre_alerte', 'h15-t1@test.invalid', pg_temp.u('11'),
  jsonb_build_object('session_id', pg_temp.u('d1'), 'cycle', 1, 'classe', 'Classe H15'), 'h15:direct:1')
  = (SELECT id FROM public.courriels_sortants WHERE destinataire_profil = pg_temp.u('11') AND modele = 'remplacement_pre_alerte'),
  'meme alerte par un second chemin : la ligne en attente est rendue');
SELECT pg_temp.vrai(pg_temp.replis('11', 'remplacement_pre_alerte') = 1
  AND (SELECT donnees ->> 'classe' FROM public.courriels_sortants
        WHERE destinataire_profil = pg_temp.u('11') AND modele = 'remplacement_pre_alerte') = 'Classe H15',
  'une seule ligne, completee par le second chemin');
SELECT pg_temp.pre_alerte('11', 'd1', 2);
SELECT pg_temp.vrai(pg_temp.replis('11', 'remplacement_pre_alerte') = 2, 'cycle 2 (nouvelle sortie) : une seconde ligne');

-- L'avertissement du titulaire.
SELECT private.push1_ajouter(pg_temp.u('11'), 'remplacement_avertissement',
  jsonb_build_object('session_id', pg_temp.u('d2'), 'groupe_id', pg_temp.u('c1'), 'minutes', 3, 'cycle', 1),
  '/enseignant/journee', pg_temp.u('d2')::text || ':1');
SELECT private.push1_ajouter(pg_temp.u('12'), 'remplacement_avertissement',
  jsonb_build_object('session_id', pg_temp.u('d3'), 'groupe_id', pg_temp.u('c1'), 'minutes', 3, 'cycle', 1),
  '/enseignant/journee', pg_temp.u('d3')::text || ':1');
SELECT pg_temp.vrai(pg_temp.replis('11', 'remplacement_avertissement') = 1
  AND pg_temp.lignes('12', 'remplacement_avertissement') = 0,
  'avertissement du titulaire : courriel si son push ne marche pas, rien sinon');

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. L'alerte « J'accepte » a toute l'equipe.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.notifications (destinataire, evenement, params, destination)
SELECT pg_temp.u(q), 'remplacement_propose', jsonb_build_object('session_id', pg_temp.u('d4')), '/enseignant/journee/remplacements'
  FROM unnest(ARRAY['11', '12', '14', '15', '16']) q;
SELECT pg_temp.vrai(pg_temp.replis('11', 'remplacement_propose') = 1
  AND (SELECT count(*) FROM public.courriels_sortants WHERE modele = 'remplacement_propose'
         AND destinataire_profil::text LIKE 'a1500000-%') = 1,
  'remplacement_propose : seul T1 (sans push) recoit un courriel');

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. La direction.
-- ---------------------------------------------------------------------------------------------------------------------
-- DIR-3 en place : depuis le 19/12/2026 (migration 20261221400000), la direction ne recoit plus aucun courriel
-- automatique d'information par fait, des le premier du jour ; le repli ci-dessous passe quand meme.
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'classe_creee', 'h15-a1@test.invalid', pg_temp.u('1'),
  '{}'::jsonb, 'h15:dir3:1') IS NULL, 'direction : aucun courriel automatique d''information (DIR-3)');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'classe_creee', 'h15-a1@test.invalid', pg_temp.u('1'),
  '{}'::jsonb, 'h15:dir3:2') IS NULL, 'direction : le second ordinaire est refuse (DIR-3)');
-- « Personne en salle », comme le circuit (etape d) : la notification, puis l'appel direct qui porte la classe.
SELECT private.push1_ajouter(pg_temp.u(q), 'remplacement_personne_en_salle',
  jsonb_build_object('session_id', pg_temp.u('d5'), 'portee', 'direction'), '/admin/operations/planning', pg_temp.u('d5')::text)
  FROM unnest(ARRAY['1', '2']) q;
SELECT pg_temp.vrai(pg_temp.replis('1', 'remplacement_personne_en_salle') = 1,
  'personne en salle : A1 (sans push) a une ligne de repli des la notification, malgre DIR-3');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'remplacement_personne_en_salle', 'h15-a1@test.invalid', pg_temp.u('1'),
  jsonb_build_object('session_id', pg_temp.u('d5'), 'classe', 'Classe H15', 'enseignant', 'Fixture T1',
                     'debut_local', '18:00'), 'a3bis-alerte:' || pg_temp.u('d5')::text || ':' || pg_temp.u('1')::text)
  IS NOT NULL, 'personne en salle, appel direct : la ligne est rendue');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'remplacement_personne_en_salle', 'h15-a2@test.invalid', pg_temp.u('2'),
  jsonb_build_object('session_id', pg_temp.u('d5'), 'classe', 'Classe H15'),
  'a3bis-alerte:' || pg_temp.u('d5')::text || ':' || pg_temp.u('2')::text) IS NULL,
  'personne en salle, A2 (push qui marche) : aucun courriel');
SELECT pg_temp.vrai(pg_temp.lignes('1', 'remplacement_personne_en_salle') = 1
  AND (SELECT donnees ->> 'classe' = 'Classe H15' AND donnees ->> 'debut_local' = '18:00'
         FROM public.courriels_sortants WHERE destinataire_profil = pg_temp.u('1') AND modele = 'remplacement_personne_en_salle')
  AND pg_temp.lignes('2', 'remplacement_personne_en_salle') = 0,
  'personne en salle : une seule ligne pour A1, avec la classe ; aucune pour A2');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'remplacement_personne_en_salle'
                      AND params ->> 'session_id' = pg_temp.u('d5')::text) = 2,
  'personne en salle : une cloche par personne de la direction, pas de doublon');
-- La seance reportee (etape e, appel direct seulement).
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'seance_reportee_direction', 'h15-a1@test.invalid', pg_temp.u('1'),
  jsonb_build_object('session_id', pg_temp.u('d6'), 'classe', 'Classe H15'), 'snt-report:' || pg_temp.u('d6')::text || ':1')
  IS NOT NULL
  AND public.courriel_enfiler('classes', 'seance_reportee_direction', 'h15-a2@test.invalid', pg_temp.u('2'),
  jsonb_build_object('session_id', pg_temp.u('d6'), 'classe', 'Classe H15'), 'snt-report:' || pg_temp.u('d6')::text || ':2')
  IS NULL, 'seance reportee : courriel pour A1 (sans push), rien pour A2');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'seance_reportee'
                      AND params ->> 'session_id' = pg_temp.u('d6')::text AND params ->> 'portee' = 'direction') = 2,
  'seance reportee : la cloche est posee pour A1 et A2');
-- La sortie de l'enseignant (notification seulement), deux fois dans la meme seance.
SELECT private.push1_ajouter(pg_temp.u(q), 'enseignant_sorti_salle',
  jsonb_build_object('portee', 'direction', 'classe', 'Classe H15', 'enseignant', 'Fixture T1',
                     'session_id', pg_temp.u('d7'), 'secondes', s), '/admin/operations/planning',
  pg_temp.u('d7')::text || ':' || s)
  FROM unnest(ARRAY['1', '2']) q, unnest(ARRAY[75, 140]) s;
SELECT pg_temp.vrai(pg_temp.replis('1', 'enseignant_sorti_salle') = 1 AND pg_temp.lignes('2', 'enseignant_sorti_salle') = 0,
  'sortie de l''enseignant : un courriel pour A1 par seance, rien pour A2');

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Un modele hors de la liste de repli reste interdit.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT private.push1_ajouter(pg_temp.u('11'), 'remplacement_inutile', jsonb_build_object('session_id', pg_temp.u('d1')),
  '/enseignant/journee', pg_temp.u('d1')::text || ':inutile');
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'remplacement_inutile', 'h15-t1@test.invalid', pg_temp.u('11'),
  jsonb_build_object('session_id', pg_temp.u('d1')), 'h15:inutile:1') IS NULL
  AND pg_temp.lignes('11', 'remplacement_inutile') = 0, 'remplacement_inutile : aucun courriel, meme sans push');

-- « Le remplacement est attribue » : aucune ligne, meme sans push.
INSERT INTO public.notifications (destinataire, evenement, params, destination)
SELECT pg_temp.u(q), 'remplacement_pris', jsonb_build_object('session_id', pg_temp.u('d4')), '/enseignant/journee/remplacements'
  FROM unnest(ARRAY['11', '12']) q;
SELECT pg_temp.vrai(public.courriel_enfiler('classes', 'remplacement_pris', 'h15-t1@test.invalid', pg_temp.u('11'),
  jsonb_build_object('session_id', pg_temp.u('d4')), 'h15:pris:1') IS NULL
  AND NOT EXISTS (SELECT 1 FROM public.courriels_sortants WHERE modele = 'remplacement_pris'),
  'remplacement_pris : aucun courriel, meme pour un enseignant sans push');

-- ---------------------------------------------------------------------------------------------------------------------
-- 6. Une diffusion a des enseignants sans push : aucun courriel.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.com_annonces (id, auteur_id, audience, titre, texte, diffusee_le, programmee, cle_idempotence) VALUES
 (pg_temp.u('a1'), pg_temp.u('1'), 'enseignants', 'Diffusion', 'Bonjour a toute l''equipe', now() - interval '1 minute',
  false, gen_random_uuid());
INSERT INTO public.com_annonce_destinataires (annonce_id, profile_id)
SELECT pg_temp.u('a1'), pg_temp.u(q) FROM unnest(ARRAY['11', '13', '15']) q;
INSERT INTO public.com_annonce_destinataires (annonce_id, profile_id)
SELECT pg_temp.u('a1'), pg_temp.u((1000 + i)::text) FROM generate_series(1, 60) i;
INSERT INTO public.com_annonce_envois (annonce_id, publics, cotes, destinataires, courriel) VALUES
 (pg_temp.u('a1'), ARRAY['equipe'], ARRAY['male', 'female']::public.gender[], 63, false);
SELECT private.com_annonce_distribuer(pg_temp.u('a1'));
SELECT pg_temp.vrai((SELECT notifiees FROM public.com_annonce_envois WHERE annonce_id = pg_temp.u('a1')) > public.app_config_int('notifications.seuil_diffusion', 50)
  AND (SELECT count(*) FROM public.courriels_sortants WHERE cle_idempotence LIKE 'annonce:' || pg_temp.u('a1')::text || '%') = 0
  AND NOT EXISTS (SELECT 1 FROM public.courriels_sortants WHERE modele = 'annonce_direction'),
  'diffusion a plus de 50 personnes sans push : une cloche chacune, 0 courriel');

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. Au plus notifications.seuil_diffusion courriels de repli par alerte.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.pre_alerte((1000 + i)::text, 'd8', 1) FROM generate_series(1, 60) i;
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE evenement = 'remplacement_pre_alerte'
                      AND params ->> 'session_id' = pg_temp.u('d8')::text) = 60
  AND (SELECT count(*) FROM public.courriels_sortants WHERE modele = 'remplacement_pre_alerte'
         AND donnees ->> 'session_id' = pg_temp.u('d8')::text) = public.app_config_int('notifications.seuil_diffusion', 0)
  AND public.app_config_int('notifications.seuil_diffusion', 0) = 50,
  'pre-alerte a 60 enseignants sans push : 60 cloches, 50 courriels (le seuil de diffusion)');
-- Une autre alerte a son propre compte.
SELECT pg_temp.pre_alerte('1001', 'd9', 1);
SELECT pg_temp.vrai(pg_temp.replis('1001', 'remplacement_pre_alerte') = 2, 'une autre seance : son propre courriel');

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. Le push se met a marcher : plus de courriel.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth) VALUES
 (pg_temp.u('11'), 'https://fcm.googleapis.com/fcm/send/h15-t1', repeat('I', 87), repeat('J', 22));
SELECT pg_temp.envoi_push('13', 'envoye', '10 minutes');
SELECT pg_temp.vrai(private.push_marche(pg_temp.u('11')) AND private.push_marche(pg_temp.u('13')),
  'T1 vient d''activer les notifications, T3 recoit de nouveau : le push marche');
SELECT pg_temp.pre_alerte(q, 'd10', 1) FROM unnest(ARRAY['11', '13']) q;
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.courriels_sortants WHERE modele = 'remplacement_pre_alerte'
                                 AND donnees ->> 'session_id' = pg_temp.u('d10')::text),
  'push qui marche de nouveau : aucun courriel pour la nouvelle alerte');
-- Et quand il echoue de nouveau, le repli reprend.
SELECT pg_temp.envoi_push('13', 'echec', '1 minute');
SELECT pg_temp.pre_alerte('13', 'd11', 1);
SELECT pg_temp.vrai(pg_temp.replis('13', 'remplacement_pre_alerte') = 2, 'push de nouveau en echec : le repli reprend');

-- ---------------------------------------------------------------------------------------------------------------------
-- 9. Droits.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'private.push_marche(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.push_marche(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.courriel_repli_sans_push(text,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.courriel_repli_sans_push(text,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)', 'EXECUTE'),
  'fonctions fermees a anon et authenticated');

ROLLBACK;
