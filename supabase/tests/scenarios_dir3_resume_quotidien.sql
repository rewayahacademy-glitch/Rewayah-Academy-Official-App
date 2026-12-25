-- DIR-3 RESUME QUOTIDIEN DE LA DIRECTION (19/12/2026) : migration 20261221400000.
-- Regle : chaque personne de la direction au compte actif recoit au plus un courriel automatique non urgent par jour,
-- son resume, a son heure locale (reglage courriels.resume_direction.heure, 7), et seulement s'il s'est passe quelque
-- chose ; plus aucun courriel d'information par fait ; l'urgent reste en push (et en repli H15 quand le push ne marche
-- pas).
-- Prouve, avec ses contre-epreuves :
--   0. les reglages et leur garde ; le fuseau de chaque personne (foyer, sinon l'academie) ;
--   1. a 06:03 (heure locale) : rien ; a 07:03 : un resume pour la personne dont c'est l'heure, et pour elle seule ;
--      son contenu : des nombres par sorte et des liens, dans l'ordre, sans les faits exclus (signalement, resume des
--      creneaux, essai du push), sans les faits de plus de 24 h ni ceux d'apres l'heure ; aucun nom, aucun montant ;
--   2. un second passage, et un passage 20 minutes plus tard : toujours un seul resume ;
--   3. une autre personne, a son heure (New York) : son resume ; plus de lignes que le reglage : toutes gardees, le
--      reglage dit au modele ou couper ;
--   4. le lendemain : seulement les faits d'apres le resume precedent ; le surlendemain sans fait : rien ; l'heure du
--      reglage change : aucun fait perdu entre les deux resumes ;
--   5. aucun compte inactif (desactive, acces echu, supprime), ni le controle, ni un enseignant, ni une personne sans
--      fait ;
--   6. aucun courriel par fait pour la direction dont le push marche (par le vrai pont des notifications) ; pour celle
--      dont le push ne marche pas, le repli urgent H15 inchange, et le resume ne le bloque pas ; le controle garde sa
--      limite d'un courriel par 24 h ; le courriel de compte et le rappel d'entretien passent toujours ;
--   7. le resume n'agit jamais : aucune notification marquee lue ;
--   8. le reglage existant courriels.modeles_jamais coupe le resume ;
--   9. droits fermes au client.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK).
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'DIR3 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'DIR3 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid LANGUAGE sql AS $$
  SELECT ('d3000000-0000-4000-8000-' || lpad(p, 12, '0'))::uuid $$;
-- Un instant donne en heure locale : le jour d'aujourd'hui (dans ce fuseau) plus p_jours, a p_heure.
CREATE FUNCTION pg_temp.a(p_fuseau text, p_jours integer, p_heure text) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT (((now() AT TIME ZONE p_fuseau)::date + p_jours) + p_heure::time) AT TIME ZONE p_fuseau $$;
CREATE FUNCTION pg_temp.r(p_jours integer, p_heure text) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT pg_temp.a('Asia/Riyadh', p_jours, p_heure) $$;
CREATE FUNCTION pg_temp.ny(p_jours integer, p_heure text) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT pg_temp.a('America/New_York', p_jours, p_heure) $$;
-- Un fait dans la cloche, a un instant donne (comme le serveur le pose ; le pont vers les courriels et le push jouent).
CREATE FUNCTION pg_temp.fait(p_qui text, p_evenement text, p_destination text, p_cree timestamptz,
                             p_params jsonb DEFAULT '{}'::jsonb) RETURNS void LANGUAGE sql AS $$
  INSERT INTO public.notifications (destinataire, evenement, params, destination, cree_le)
  VALUES (pg_temp.u(p_qui), p_evenement, p_params, p_destination, p_cree) $$;
CREATE FUNCTION pg_temp.resumes(p_qui text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants s
   WHERE s.destinataire_profil = pg_temp.u(p_qui) AND s.modele = 'direction_resume_quotidien' $$;
CREATE FUNCTION pg_temp.resume(p_qui text, p_jour date) RETURNS public.courriels_sortants LANGUAGE sql AS $$
  SELECT s.* FROM public.courriels_sortants s
   WHERE s.cle_idempotence = 'dir3-resume:' || pg_temp.u(p_qui)::text || ':' || to_char(p_jour, 'YYYY-MM-DD') $$;
CREATE FUNCTION pg_temp.autres_courriels(p_qui text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants s
   WHERE s.destinataire_profil = pg_temp.u(p_qui) AND s.modele <> 'direction_resume_quotidien'
     AND NOT coalesce((s.donnees ->> 'repli')::boolean, false) $$;
CREATE FUNCTION pg_temp.replis(p_qui text, p_modele text) RETURNS bigint LANGUAGE sql AS $$
  SELECT count(*) FROM public.courriels_sortants s
   WHERE s.destinataire_profil = pg_temp.u(p_qui) AND s.modele = p_modele AND (s.donnees ->> 'repli')::boolean IS TRUE $$;
-- Le jour local de Riyad (A2) aux instants du scenario.
CREATE FUNCTION pg_temp.jour_r(p_jours integer) RETURNS date LANGUAGE sql AS $$
  SELECT (now() AT TIME ZONE 'Asia/Riyadh')::date + p_jours $$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Fixtures. A1 direction, foyer a New York, push qui marche ; A2 direction sans foyer (heure de l'academie, Riyad),
-- sans push ; A3 desactivee ; A4 acces echu ; A5 supprimee ; A6 active sans aucun fait ; C1 controle ; T1 enseignant.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
 (pg_temp.u('1'), 'dir3-a1@test.invalid'), (pg_temp.u('2'), 'dir3-a2@test.invalid'),
 (pg_temp.u('3'), 'dir3-a3@test.invalid'), (pg_temp.u('4'), 'dir3-a4@test.invalid'),
 (pg_temp.u('5'), 'dir3-a5@test.invalid'), (pg_temp.u('6'), 'dir3-a6@test.invalid'),
 (pg_temp.u('7'), 'dir3-c1@test.invalid'), (pg_temp.u('8'), 'dir3-t1@test.invalid');
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('f1'), 'America/New_York');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('1'), 'RA-26-9301', 'admin', pg_temp.u('f1'), 'Fixture', 'A1', 'active', 'male'),
 (pg_temp.u('2'), 'RA-26-9302', 'admin', NULL, 'Fixture', 'A2', 'active', 'female'),
 (pg_temp.u('3'), 'RA-26-9303', 'admin', NULL, 'Fixture', 'A3', 'disabled', 'male'),
 (pg_temp.u('4'), 'RA-26-9304', 'admin', NULL, 'Fixture', 'A4', 'active', 'female'),
 (pg_temp.u('5'), 'RA-26-9305', 'admin', NULL, 'Fixture', 'A5', 'active', 'male'),
 (pg_temp.u('6'), 'RA-26-9306', 'admin', NULL, 'Fixture', 'A6', 'active', 'female'),
 (pg_temp.u('7'), 'RA-26-9307', 'controller', NULL, 'Fixture', 'C1', 'active', 'male'),
 (pg_temp.u('8'), 'RA-26-9308', 'teacher', NULL, 'Fixture', 'T1', 'provisional_active', 'female');
UPDATE public.profiles SET access_until = now() - interval '1 day' WHERE id = pg_temp.u('4');
UPDATE public.profiles SET deleted_at = now() - interval '1 day' WHERE id = pg_temp.u('5');
-- A1 a un abonnement push actif : son push marche (H15). A2 n'en a aucun.
INSERT INTO public.abonnements_push (profile_id, endpoint, p256dh, auth)
VALUES (pg_temp.u('1'), 'https://fcm.googleapis.com/fcm/send/dir3-a1', repeat('A', 87), repeat('B', 22));
SELECT pg_temp.vrai(private.push_marche(pg_temp.u('1')) AND NOT private.push_marche(pg_temp.u('2')),
  'fixtures : A1 a un push qui marche, A2 non');

-- ---------------------------------------------------------------------------------------------------------------------
-- 0. Reglages, garde, fuseaux.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(public.app_config_int('courriels.resume_direction.heure', -1) = 7
  AND public.app_config_int('courriels.resume_direction.lignes', -1) = 5, 'reglages : 7 h, 5 lignes');
DO $garde$
DECLARE
  v_refus integer := 0;
  v_valeur text;
BEGIN
  FOREACH v_valeur IN ARRAY ARRAY['24', '-1', '7.5', '"7"', 'null'] LOOP
    BEGIN
      UPDATE public.app_config SET value = v_valeur::jsonb WHERE key = 'courriels.resume_direction.heure';
    EXCEPTION WHEN invalid_parameter_value OR not_null_violation THEN
      v_refus := v_refus + 1;
    END;
  END LOOP;
  FOREACH v_valeur IN ARRAY ARRAY['0', '21', '"5"'] LOOP
    BEGIN
      UPDATE public.app_config SET value = v_valeur::jsonb WHERE key = 'courriels.resume_direction.lignes';
    EXCEPTION WHEN invalid_parameter_value THEN
      v_refus := v_refus + 1;
    END;
  END LOOP;
  PERFORM pg_temp.vrai(v_refus = 8, 'garde : heure hors de 0..23 et lignes hors de 1..20 refusees (' || v_refus || ')');
END
$garde$;
SELECT pg_temp.vrai(public.app_config_int('courriels.resume_direction.heure', -1) = 7, 'reglage intact apres les refus');
SELECT pg_temp.vrai(private.dir3_resume_fuseau(pg_temp.u('1')) = 'America/New_York'
  AND private.dir3_resume_fuseau(pg_temp.u('2')) = private.fuseau_academie()
  AND private.fuseau_academie() = 'Asia/Riyadh', 'fuseau : le foyer, sinon l''heure de l''academie (La Mecque)');

-- ---------------------------------------------------------------------------------------------------------------------
-- Les faits. Pour A2 (Riyad), autour de demain 07:03 ; pour A1 (New York), autour de demain 07:03 a New York.
-- ---------------------------------------------------------------------------------------------------------------------
-- A2 : 2 seances reportees, 1 seance sans enseignant et 1 sortie de salle (alertes urgentes), 4 candidatures, 2 messages
-- d'un meme candidat, 2 autres avis (deux pages differentes), et ce qui ne compte pas.
SELECT pg_temp.fait('2', 'seance_reportee', '/admin/operations/planning', pg_temp.r(1, '05:03'),
  jsonb_build_object('session_id', pg_temp.u('51'), 'portee', 'direction'));
SELECT pg_temp.fait('2', 'seance_reportee', '/admin/operations/planning', pg_temp.r(1, '02:03'),
  jsonb_build_object('session_id', pg_temp.u('52'), 'portee', 'direction'));
SELECT pg_temp.fait('2', 'remplacement_personne_en_salle', '/admin/operations/planning', pg_temp.r(0, '19:00'),
  jsonb_build_object('session_id', pg_temp.u('53'), 'portee', 'direction', 'source_id', pg_temp.u('53')::text));
SELECT pg_temp.fait('2', 'enseignant_sorti_salle', '/admin/operations/planning', pg_temp.r(0, '20:00'),
  jsonb_build_object('session_id', pg_temp.u('54'), 'portee', 'direction', 'cycle', 1));
SELECT pg_temp.fait('2', 'candidature_enseignant_a_examiner', '/admin/personnes/candidatures', pg_temp.r(1, '06:00') - (i || ' hours')::interval)
  FROM generate_series(0, 3) i;
SELECT pg_temp.fait('2', 'message_candidat_recu', '/admin/operations/communications/messages/' || pg_temp.u('c1')::text,
  pg_temp.r(1, '04:00') - (i || ' minutes')::interval, '{"portee":"direction"}'::jsonb)
  FROM generate_series(0, 1) i;
SELECT pg_temp.fait('2', 'compte_corrige', '/admin', pg_temp.r(1, '01:00'));
SELECT pg_temp.fait('2', 'capacites_changees', '/admin/equipe', pg_temp.r(1, '01:30'));
-- Ne comptent pas : un signalement (jamais dans un courriel), le resume des creneaux (deja un resume), un essai du push,
-- un fait de plus de 24 h, un fait d'apres l'heure du resume.
SELECT pg_temp.fait('2', 'signalement_eleve_recu', '/admin/alertes', pg_temp.r(1, '03:00'));
SELECT pg_temp.fait('2', 'creneaux_resume_matin', '/admin/operations/demandes-creneaux', pg_temp.r(1, '05:00'));
SELECT pg_temp.fait('2', 'push_essai', '/admin', pg_temp.r(1, '05:30'));
SELECT pg_temp.fait('2', 'seance_reportee', '/admin/operations/planning', pg_temp.r(0, '06:00'),
  jsonb_build_object('session_id', pg_temp.u('55'), 'portee', 'direction'));
SELECT pg_temp.fait('2', 'seance_reportee', '/admin/operations/planning', pg_temp.r(1, '07:13'),
  jsonb_build_object('session_id', pg_temp.u('56'), 'portee', 'direction'));
-- A1 : neuf sortes, une notification chacune ; dont un message de candidat et une seance sans enseignant.
SELECT pg_temp.fait('1', e.evenement, e.destination, pg_temp.ny(1, '06:00') - (e.n || ' minutes')::interval, e.params)
  FROM (VALUES
    (1, 'seance_reportee', '/admin/operations/planning', jsonb_build_object('session_id', pg_temp.u('511'), 'portee', 'direction')),
    (2, 'remplacement_personne_en_salle', '/admin/operations/planning',
        jsonb_build_object('session_id', pg_temp.u('512'), 'portee', 'direction', 'source_id', pg_temp.u('512')::text)),
    (3, 'titulaire_en_retard', '/admin/operations/planning', '{}'::jsonb),
    (4, 'absence_periode', '/admin/operations/planning', '{}'::jsonb),
    (5, 'remplacement_pris', '/admin/operations/planning', '{}'::jsonb),
    (6, 'paiement_echoue', '/admin/finance/paiements', '{}'::jsonb),
    (7, 'admission_recue', '/admin/personnes/demandes', '{}'::jsonb),
    (8, 'piece_identite_deposee', '/admin/personnes/dossiers', '{}'::jsonb),
    (9, 'message_candidat_recu', '/admin/operations/communications/messages', '{"portee":"direction"}'::jsonb)
  ) AS e(n, evenement, destination, params);
-- Les comptes inactifs, le controle et l'enseignant ont des faits aussi.
SELECT pg_temp.fait(q, 'seance_reportee', '/admin/operations/planning', pg_temp.r(1, '06:00'),
  jsonb_build_object('session_id', pg_temp.u('57'), 'portee', 'direction'))
  FROM unnest(ARRAY['3', '4', '5', '7']) q;
SELECT pg_temp.fait('8', 'seance_terminee', '/enseignant/journee', pg_temp.r(1, '06:00'),
  jsonb_build_object('session_id', pg_temp.u('58')));

-- ---------------------------------------------------------------------------------------------------------------------
-- 6 (d'abord, par le vrai pont des notifications). Aucun courriel par fait pour la direction ; repli urgent inchange.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.autres_courriels('1') = 0 AND pg_temp.replis('1', 'remplacement_personne_en_salle') = 0,
  'A1 (push qui marche) : aucun courriel par fait, ni seance reportee, ni message de candidat, ni alerte');
SELECT pg_temp.vrai(pg_temp.autres_courriels('2') = 0,
  'A2 : aucun courriel d''information par fait (seance reportee, message de candidat, candidature)');
SELECT pg_temp.vrai(pg_temp.replis('2', 'remplacement_personne_en_salle') = 1 AND pg_temp.replis('2', 'enseignant_sorti_salle') = 1,
  'A2 (sans push) : le repli urgent H15 inchange, un courriel par alerte');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('2')
                       AND evenement = 'remplacement_personne_en_salle') = 1,
  'A2 : une seule cloche pour la seance sans enseignant (pas de doublon par le repli)');
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants WHERE destinataire_profil = pg_temp.u('7')
                       AND modele = 'message_candidat_recu') = 0
  AND public.courriel_enfiler('recrutement', 'message_candidat_recu', 'dir3-c1@test.invalid', pg_temp.u('7'),
        '{}'::jsonb, 'dir3:c1:1') IS NOT NULL
  AND public.courriel_enfiler('recrutement', 'message_candidat_recu', 'dir3-c1@test.invalid', pg_temp.u('7'),
        '{}'::jsonb, 'dir3:c1:2') IS NULL,
  'controle : la limite H3 d''un courriel automatique par 24 h, inchangee');
SELECT pg_temp.vrai(public.courriel_enfiler('recrutement', 'message_candidat_recu', 'dir3-a2@test.invalid', pg_temp.u('2'),
        '{}'::jsonb, 'dir3:a2:mc') IS NULL
  AND public.courriel_enfiler('classes', 'classe_creee', 'dir3-a2@test.invalid', pg_temp.u('2'), '{}'::jsonb, 'dir3:a2:cc') IS NULL
  AND public.courriel_enfiler('inscription', 'demande_horaire_recue', 'dir3-a2@test.invalid', pg_temp.u('2'),
        '{}'::jsonb, 'dir3:a2:dh') IS NULL,
  'direction : aucun courriel automatique d''information, des le premier du jour');
SELECT pg_temp.vrai(public.courriel_enfiler('compte', 'compte_corrige', 'dir3-a2@test.invalid', pg_temp.u('2'),
        '{}'::jsonb, 'dir3:a2:compte') IS NOT NULL
  AND public.courriel_enfiler('recrutement', 'entretien_rappel_direction', 'dir3-a2@test.invalid', pg_temp.u('2'),
        '{}'::jsonb, 'dir3:a2:rappel') IS NOT NULL
  AND public.courriel_enfiler('recrutement', 'message_candidat_recu', 'dir3-a2@test.invalid', pg_temp.u('2'),
        '{}'::jsonb, 'dir3:a2:manuel', 'manuel', pg_temp.u('1')) IS NOT NULL,
  'direction : le courriel de compte, le rappel d''entretien et un envoi fait a la main passent toujours');

-- ---------------------------------------------------------------------------------------------------------------------
-- 1. 06:03 a Riyad : rien. 07:03 : le resume de A2, et de A2 seule.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(1, '06:03')) = 0
  AND (SELECT count(*) FROM public.courriels_sortants WHERE modele = 'direction_resume_quotidien') = 0,
  '06:03 : avant l''heure, aucun resume');
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(1, '07:03')) = 1, '07:03 a Riyad : un resume enfile');
SELECT pg_temp.vrai(pg_temp.resumes('2') = 1, 'A2 : un resume');
SELECT pg_temp.vrai((SELECT count(*) FROM public.courriels_sortants WHERE modele = 'direction_resume_quotidien') = 1,
  'personne d''autre : A1 (23:03 a New York), A6 (aucun fait), les comptes inactifs, le controle, l''enseignant');
SELECT pg_temp.vrai((SELECT s.categorie = 'compte' AND s.origine = 'auto' AND s.statut = 'en_attente'
                          AND s.destinataire_adresse = 'dir3-a2@test.invalid'
                          AND NOT s.donnees ? 'jeton_desinscription'
                       FROM pg_temp.resume('2', pg_temp.jour_r(1)) s),
  'le resume : categorie compte (essentielle, sans desinscription), automatique, en attente, cle par jour local');
SELECT pg_temp.vrai((SELECT s.donnees -> 'groupes' FROM pg_temp.resume('2', pg_temp.jour_r(1)) s) = jsonb_build_array(
    jsonb_build_object('sorte', 'seances_reportees', 'nombre', 2, 'lien', '/admin/operations/planning'),
    jsonb_build_object('sorte', 'sans_enseignant', 'nombre', 1, 'lien', '/admin/operations/planning'),
    jsonb_build_object('sorte', 'sorties_salle', 'nombre', 1, 'lien', '/admin/operations/planning'),
    jsonb_build_object('sorte', 'candidatures', 'nombre', 4, 'lien', '/admin/personnes/candidatures'),
    jsonb_build_object('sorte', 'messages_candidats', 'nombre', 2,
                       'lien', '/admin/operations/communications/messages/' || pg_temp.u('c1')::text),
    jsonb_build_object('sorte', 'autres', 'nombre', 2, 'lien', '/admin/notifications')),
  'le resume : six sortes dans l''ordre, un nombre et la page ou l''on agit ; une seule conversation : elle ; deux pages : la cloche');
SELECT pg_temp.vrai((SELECT (s.donnees ->> 'total')::int = 12 AND (s.donnees ->> 'lignes_max')::int = 5
                          AND s.donnees ->> 'destination' = '/admin/notifications'
                          AND s.donnees ->> 'jour' = to_char(pg_temp.jour_r(1), 'YYYY-MM-DD')
                          AND (s.donnees ->> 'jusqua')::timestamptz = pg_temp.r(1, '07:03')
                          AND (s.donnees ->> 'depuis')::timestamptz = pg_temp.r(1, '07:03') - interval '24 hours'
                       FROM pg_temp.resume('2', pg_temp.jour_r(1)) s),
  'le resume : 12 faits (ni signalement, ni resume des creneaux, ni essai, ni plus de 24 h, ni apres l''heure), 24 h');
SELECT pg_temp.vrai((SELECT array_agg(k ORDER BY k) FROM pg_temp.resume('2', pg_temp.jour_r(1)) s,
                            jsonb_object_keys(s.donnees) k)
                    = ARRAY['depuis', 'destination', 'groupes', 'jour', 'jusqua', 'lignes_max', 'prenom', 'total'],
  'le resume ne porte que des nombres, des liens, des dates et le prenom du destinataire : aucun nom d''eleve, aucun montant');

-- ---------------------------------------------------------------------------------------------------------------------
-- 2. Jamais deux : le meme passage, puis 20 minutes plus tard.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(1, '07:03')) = 0
  AND private.dir3_resume_passer(pg_temp.r(1, '07:23')) = 0
  AND pg_temp.resumes('2') = 1, 'second passage, et 20 minutes plus tard : toujours un seul resume');

-- ---------------------------------------------------------------------------------------------------------------------
-- 3. 07:03 a New York : le resume de A1 ; neuf sortes, toutes gardees, le reglage dit ou couper.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.ny(1, '07:03')) = 1 AND pg_temp.resumes('1') = 1
  AND pg_temp.resumes('2') = 1, '07:03 a New York : le resume de A1, et rien de plus pour A2');
SELECT pg_temp.vrai((SELECT jsonb_array_length(s.donnees -> 'groupes') = 9 AND (s.donnees ->> 'lignes_max')::int = 5
                          AND (s.donnees ->> 'total')::int = 9
                          AND s.donnees -> 'groupes' -> 0 ->> 'sorte' = 'seances_reportees'
                          AND s.donnees -> 'groupes' -> 8 ->> 'sorte' = 'messages_candidats'
                          AND s.donnees -> 'groupes' -> 5 = jsonb_build_object('sorte', 'argent', 'nombre', 1,
                                                                               'lien', '/admin/finance/paiements')
                       FROM public.courriels_sortants s
                      WHERE s.destinataire_profil = pg_temp.u('1') AND s.modele = 'direction_resume_quotidien'
                        AND s.cle_idempotence = 'dir3-resume:' || pg_temp.u('1')::text || ':'
                                                || to_char((pg_temp.ny(1, '07:03') AT TIME ZONE 'America/New_York')::date, 'YYYY-MM-DD')),
  'A1 : neuf sortes gardees dans l''ordre, cle a son jour local, 5 lignes avant « Lire la suite » (le modele coupe)');
SELECT pg_temp.vrai(pg_temp.autres_courriels('1') = 0, 'A1 : son resume est son seul courriel non urgent');

-- ---------------------------------------------------------------------------------------------------------------------
-- 4. Le lendemain : seulement le fait d'apres le resume. Le surlendemain sans fait : rien. L'heure change : rien perdu.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(2, '07:03')) = 1
  AND (SELECT s.donnees -> 'groupes' = jsonb_build_array(
                jsonb_build_object('sorte', 'seances_reportees', 'nombre', 1, 'lien', '/admin/operations/planning'))
              AND (s.donnees ->> 'depuis')::timestamptz = pg_temp.r(1, '07:03')
         FROM pg_temp.resume('2', pg_temp.jour_r(2)) s),
  'le lendemain : le seul fait d''apres le resume precedent (07:13), fenetre depuis ce resume');
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(3, '07:03')) = 0 AND pg_temp.resume('2', pg_temp.jour_r(3)) IS NULL
  AND pg_temp.resumes('2') = 2, 'le surlendemain, sans fait nouveau : aucun courriel');
-- Un fait a 08:03 le jour 2 ; le reglage passe a 9 h. Le jour 3 a 09:03, la fenetre part du resume du jour 2 (07:03),
-- pas de 09:03 la veille : le fait de 08:03 n'est pas perdu.
SELECT pg_temp.fait('2', 'admission_recue', '/admin/personnes/demandes', pg_temp.r(2, '08:03'));
UPDATE public.app_config SET value = '9'::jsonb WHERE key = 'courriels.resume_direction.heure';
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(3, '07:03')) = 0, 'le reglage dit 9 h : rien a 07:03');
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(3, '09:03')) = 1
  AND (SELECT s.donnees -> 'groupes' = jsonb_build_array(
                jsonb_build_object('sorte', 'admissions', 'nombre', 1, 'lien', '/admin/personnes/demandes'))
              AND (s.donnees ->> 'depuis')::timestamptz = pg_temp.r(2, '07:03')
         FROM pg_temp.resume('2', pg_temp.jour_r(3)) s),
  'l''heure change (7 h puis 9 h) : la fenetre part du resume precedent, aucun fait perdu');
UPDATE public.app_config SET value = '7'::jsonb WHERE key = 'courriels.resume_direction.heure';

-- ---------------------------------------------------------------------------------------------------------------------
-- 5. Jamais les comptes inactifs, le controle, un enseignant, ni une personne sans fait.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.resumes('3') = 0 AND pg_temp.resumes('4') = 0 AND pg_temp.resumes('5') = 0,
  'A3 desactivee, A4 acces echu, A5 supprimee : aucun resume');
SELECT pg_temp.vrai(pg_temp.resumes('6') = 0, 'A6 active sans aucun fait : aucun resume');
SELECT pg_temp.vrai(pg_temp.resumes('7') = 0 AND pg_temp.resumes('8') = 0, 'le controle et l''enseignant : aucun resume');

-- ---------------------------------------------------------------------------------------------------------------------
-- 6 (suite). Le resume ne bloque pas le repli urgent, ni l'inverse.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.fait('2', 'remplacement_personne_en_salle', '/admin/operations/planning', now(),
  jsonb_build_object('session_id', pg_temp.u('59'), 'portee', 'direction', 'source_id', pg_temp.u('59')::text));
SELECT pg_temp.vrai(pg_temp.replis('2', 'remplacement_personne_en_salle') = 2 AND pg_temp.resumes('2') = 3,
  'A2 : une nouvelle alerte urgente part en repli le jour meme de son resume');

-- ---------------------------------------------------------------------------------------------------------------------
-- 7. Regarder n'ecrit jamais : aucune notification marquee lue, aucun geste fait.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM public.notifications n
                                 WHERE n.destinataire IN (pg_temp.u('1'), pg_temp.u('2')) AND n.lu_le IS NOT NULL),
  'le resume ne marque rien comme lu');

-- ---------------------------------------------------------------------------------------------------------------------
-- 8. Le reglage existant « jamais de courriel » coupe le resume.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.fait('2', 'admission_recue', '/admin/personnes/demandes', pg_temp.r(4, '06:00'));
UPDATE public.app_config SET value = value || '["direction_resume_quotidien"]'::jsonb
 WHERE key = 'courriels.modeles_jamais';
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(4, '07:03')) = 0 AND pg_temp.resumes('2') = 3,
  'courriels.modeles_jamais contient le modele : aucun resume');

-- ---------------------------------------------------------------------------------------------------------------------
-- 8 bis. Directeur, 25/12/2026 : toute seance reportee sans nouvelle date d'une classe ouverte est dite chaque jour, meme
-- sans autre fait et avant l'echeance, jusqu'a ce que sa date soit fixee. Le rappel de la cloche ne se compte pas une seconde fois.
-- ---------------------------------------------------------------------------------------------------------------------
UPDATE public.app_config SET value = value - 'direction_resume_quotidien' WHERE key = 'courriels.modeles_jamais';
SELECT pg_temp.vrai(pg_temp.resumes('6') = 0, 'A6 n''a toujours aucun fait ni aucun resume');
-- Le strict necessaire (les declencheurs et les cles etrangeres sont prouves par scenarios_h18_nouvelle_date.sql) : une
-- classe ouverte et une classe finie, un report chacune.
SET LOCAL session_replication_role = replica;
INSERT INTO public.groupes (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, created_at, ended_at, ended_by, end_reason) VALUES
 (pg_temp.u('81'), pg_temp.u('8'), 'enfant', 6, 'DIR3 ouverte', 1, 18, now(), NULL, NULL, NULL),
 (pg_temp.u('82'), pg_temp.u('8'), 'enfant', 6, 'DIR3 finie', 2, 18, now() - interval '9 days', now() - interval '1 day',
  pg_temp.u('6'), 'essai');
INSERT INTO public.seances_reportees (id, session_id, groupe_id, enseignant_titulaire_id, echeance) VALUES
 (pg_temp.u('91'), pg_temp.u('71'), pg_temp.u('81'), pg_temp.u('8'), pg_temp.r(5, '07:30')),
 (pg_temp.u('92'), pg_temp.u('72'), pg_temp.u('82'), pg_temp.u('8'), pg_temp.r(4, '07:30')),
 -- Un report d'avant le 18/12, sans echeance : compte aussi.
 (pg_temp.u('93'), pg_temp.u('73'), pg_temp.u('81'), pg_temp.u('8'), NULL);
SET LOCAL session_replication_role = origin;
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(5, '07:03')) >= 1
  AND (SELECT (s.donnees ->> 'dates_a_fixer')::integer = 2 AND s.donnees -> 'groupes' = '[]'::jsonb
         FROM pg_temp.resume('6', pg_temp.jour_r(5)) s),
  'avant l''echeance et sans echeance : les deux comptent ; la classe finie ne compte pas');
SELECT pg_temp.fait('6', 'seance_reportee_sans_date', '/admin/operations/planning', pg_temp.r(5, '07:31'),
  jsonb_build_object('session_id', pg_temp.u('71'), 'portee', 'direction', 'source_id', 'h18-sans-date:dir3'));
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(6, '07:03')) >= 1
  AND (SELECT (s.donnees ->> 'dates_a_fixer')::integer = 2 AND s.donnees -> 'groupes' = '[]'::jsonb
         FROM pg_temp.resume('6', pg_temp.jour_r(6)) s),
  'echeance passee : le resume dit les memes dates a fixer ; le rappel de la cloche n''est pas compte en plus');
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(7, '07:03')) >= 1
  AND (SELECT (s.donnees ->> 'dates_a_fixer')::integer = 2 FROM pg_temp.resume('6', pg_temp.jour_r(7)) s),
  'le lendemain, toujours sans date : le resume le redit');
SET LOCAL session_replication_role = replica;
UPDATE public.seances_reportees SET seance_nouvelle_id = pg_temp.u('74'), fixee_le = now(), fixee_par = pg_temp.u('6'),
       fixee_par_role = 'direction' WHERE id = pg_temp.u('91');
SET LOCAL session_replication_role = origin;
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(8, '07:03')) >= 1
  AND (SELECT (s.donnees ->> 'dates_a_fixer')::integer = 1 FROM pg_temp.resume('6', pg_temp.jour_r(8)) s),
  'une date fixee : il en reste une');
SET LOCAL session_replication_role = replica;
UPDATE public.seances_reportees SET seance_nouvelle_id = pg_temp.u('75'), fixee_le = now(), fixee_par = pg_temp.u('6'),
       fixee_par_role = 'direction' WHERE id = pg_temp.u('93');
SET LOCAL session_replication_role = origin;
SELECT pg_temp.vrai(private.dir3_resume_passer(pg_temp.r(9, '07:03')) >= 0
  AND pg_temp.resume('6', pg_temp.jour_r(9)) IS NULL AND pg_temp.resumes('6') = 4,
  'toutes les dates fixees : le resume n''en parle plus');

-- ---------------------------------------------------------------------------------------------------------------------
-- 9. Droits.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(NOT has_function_privilege('anon', f, 'EXECUTE')
                    AND NOT has_function_privilege('authenticated', f, 'EXECUTE')
                    AND NOT has_function_privilege('agent_ro', f, 'EXECUTE')
                    AND (SELECT p.prosecdef AND p.proconfig @> ARRAY['search_path=""'] FROM pg_proc p
                          WHERE p.oid = f::regprocedure),
                    'droits fermes, SECURITY DEFINER et search_path vide : ' || f)
  FROM unnest(ARRAY['private.dir3_resume_passer(timestamp with time zone)', 'private.dir3_resume_fuseau(uuid)',
                    'private.dir3_resume_sortes()', 'private.dir3_resume_reglages_valider()',
                    'public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)']) f;
DO $tache$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'direction-resume-quotidien'
                                   AND schedule = '3 * * * *' AND command = 'SELECT private.dir3_resume_passer()'),
      'tache planifiee : chaque heure a la minute 3');
  ELSE
    RAISE NOTICE 'DIR3 : pg_cron absente ici, la tache planifiee n''est pas verifiee';
  END IF;
END
$tache$;

ROLLBACK;
