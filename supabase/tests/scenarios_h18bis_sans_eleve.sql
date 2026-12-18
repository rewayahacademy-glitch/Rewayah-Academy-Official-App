-- H18-BIS (20261220100000) : une seance dont aucun eleve ne peut entrer ne lance ni alerte de remplacement ni report.
-- Prouve :
--   A. la regle : « un eleve qui peut entrer » est celui que la salle laisse entrer (compte et paiement) ; une classe
--      sans eleve, ou dont tous les eleves sont suspendus, n'a personne ; un eleve qui paie, ou qui recoit une bourse
--      entiere, peut entrer aussitot ;
--   B. avant T + 30 : ni avertissement au titulaire, ni pre-alerte a l'equipe, ni alerte a la direction (push ou
--      courriel) quand aucun eleve ne peut entrer, meme avec un remplacant deja en route (H18-TER) ; le circuit ordinaire
--      partout ailleurs (deux eleves dont un suspendu, un eleve qui a paye avant la seance) ;
--   C. a l'echeance du titulaire, la famille ne lit pas « un remplacant est recherche » quand plus aucun eleve ne peut
--      entrer (suspendu apres l'ouverture du cycle) ; elle le lit dans la classe ordinaire ;
--   D. a T + 30 : la seance est annulee (planned ou in_progress), sa phrase ecrite sur elle, une trace dans
--      seances_sans_eleve, aucun report, aucune nouvelle date ; les seances ordinaires sont reportees comme avant ; deux
--      passages de plus ne changent rien ;
--   E. personne n'est prevenu de ces seances (aucune notification, aucun courriel) ; personne n'y entre plus ;
--   F. la paie : rien ; la facture : inchangee ; aucune ecriture d'argent ;
--   G. le planning de la direction lit l'etat « sans_eleve » et son motif, a la place d'une absence declaree ;
--   H. les droits : la table et la regle fermees aux clients.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK). Sorties « H18-BIS OK ... ».
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'H18-BIS ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'H18-BIS OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('b1b00000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.debut(p text) RETURNS timestamptz
LANGUAGE sql AS $$ SELECT started_at FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.statut(p text) RETURNS text
LANGUAGE sql AS $$ SELECT status::text FROM public.sessions WHERE id = pg_temp.u(p) $$;
CREATE FUNCTION pg_temp.n(p_qui text, p_evenement text, p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.notifications n
   WHERE n.destinataire = pg_temp.u(p_qui) AND n.evenement = p_evenement
     AND n.params ->> 'session_id' = pg_temp.u(p_seance)::text $$;
-- Tout ce qui previent quelqu'un d'une seance : notifications (cloche, push) et courriels.
CREATE FUNCTION pg_temp.messages(p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT (SELECT pg_catalog.count(*)::integer FROM public.notifications n
           WHERE n.params ->> 'session_id' = pg_temp.u(p_seance)::text)
       + (SELECT pg_catalog.count(*)::integer FROM public.courriels_sortants c
           WHERE c.donnees ->> 'session_id' = pg_temp.u(p_seance)::text) $$;
CREATE FUNCTION pg_temp.preparation(p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.remplacements_preparation
   WHERE session_id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.reports(p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT pg_catalog.count(*)::integer FROM public.seances_reportees WHERE session_id = pg_temp.u(p_seance) $$;
CREATE FUNCTION pg_temp.argent() RETURNS bigint
LANGUAGE sql AS $$ SELECT (SELECT count(*) FROM public.tresorerie_mouvements)
                        + (SELECT count(*) FROM public.wallet_entries)
                        + (SELECT count(*) FROM public.payouts) $$;
CREATE FUNCTION pg_temp.paie(p_seance text) RETURNS integer
LANGUAGE sql AS $$
  SELECT (SELECT pg_catalog.count(*)::integer FROM public.paie_seances_motifs WHERE session_id = pg_temp.u(p_seance))
       + (SELECT pg_catalog.count(*)::integer FROM public.paie_seance_enseignants WHERE session_id = pg_temp.u(p_seance))
       + (SELECT pg_catalog.count(*)::integer FROM public.paie_seance_eleves WHERE session_id = pg_temp.u(p_seance)) $$;
CREATE FUNCTION pg_temp.qui(p text, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_id text := pg_temp.u(p)::text;
  v_foyer text := (SELECT household_id::text FROM public.profiles WHERE id = pg_temp.u(p));
  v_jwt text := pg_catalog.json_build_object('app_metadata',
    pg_catalog.json_strip_nulls(pg_catalog.json_build_object('role', p_role, 'household_id', v_foyer)))::text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', v_id, true);
  PERFORM set_config('test.uid', v_id, true);
  PERFORM set_config('request.jwt.claims', v_jwt, true);
  PERFORM set_config('test.jwt', v_jwt, true);
END $$;
CREATE FUNCTION pg_temp.personne() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '', true); PERFORM set_config('request.jwt.claims', '', true);
  PERFORM set_config('test.uid', '', true); PERFORM set_config('test.jwt', '', true);
END $$;
-- Une facture du mois, emise il y a dix jours et impayee, puis l'acces suspendu : le chemin des relances (FAC-F).
CREATE FUNCTION pg_temp.suspendre(p text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_facture uuid;
BEGIN
  INSERT INTO public.factures_mensuelles (profile_id, household_id, mois, politique_version, devise, rang_familial,
                                          lignes, total_mineur, emise_le)
  SELECT pg_temp.u(p), pr.household_id, private.fac_mois_courant(),
         (private.fac_politique_au(private.fac_mois_courant())).version, 'USD', 1, '[]'::jsonb, 5500,
         pg_catalog.clock_timestamp() - interval '10 days'
    FROM public.profiles pr WHERE pr.id = pg_temp.u(p)
  RETURNING id INTO v_facture;
  INSERT INTO public.acces_suspensions_paiement (profile_id, facture_id, jour)
  VALUES (pg_temp.u(p), v_facture, private.fac_aujourdhui());
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.u(text) TO authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- Fixture. T1 a T7 titulaires des classes K1 a K7 ; R1 un autre enseignant (le remplacant en route de K3) ; A la
-- direction, sans abonnement push (une alerte lui partirait donc aussi par courriel). Un foyer par classe.
--   K1 : un seul eleve (E1), suspendu.                     -> annulee, jamais reportee
--   K2 : deux eleves, E2 peut entrer, E3 suspendu.          -> circuit ordinaire
--   K3 : un seul eleve (E4), suspendu ; R1 a pris.          -> annulee aussi (H18-TER : personne ne l'attend)
--   K4 : aucun eleve ; le titulaire est passe quelques     -> annulee depuis in_progress
--        secondes (seance ouverte).
--   K5 : un seul eleve (E5), suspendu, qui paie avant.      -> circuit ordinaire
--   K6 : un seul eleve (E6), qui peut entrer a T + 3 puis  -> pas de message a la famille, annulee
--        est suspendu avant l'echeance du titulaire.
--   K7 : un seul eleve (E7), suspendu, puis une bourse entiere (la regle seule).
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'h18bis-' || x || '@test.invalid'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5','6','7','9','13','21','22','31','32','33','41','42','51','52',
                               '61','62','71','72']) AS x;
INSERT INTO public.households (id, timezone)
SELECT pg_temp.u(x), 'Europe/Paris' FROM pg_catalog.unnest(ARRAY['901','902','903','905','906','907']) AS x;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
SELECT pg_temp.u(v.column1), 'H18B-' || v.column1, v.column2::public.app_role,
       CASE WHEN v.column3 IS NULL THEN NULL ELSE pg_temp.u(v.column3) END,
       v.column4, v.column1, v.column5::public.account_status, v.column6::public.gender
  FROM (VALUES
    ('1', 'teacher', NULL, 'Titulaire', 'provisional_active', 'male'),
    ('2', 'teacher', NULL, 'Titulaire', 'provisional_active', 'male'),
    ('3', 'teacher', NULL, 'Titulaire', 'provisional_active', 'male'),
    ('4', 'teacher', NULL, 'Titulaire', 'provisional_active', 'male'),
    ('5', 'teacher', NULL, 'Titulaire', 'provisional_active', 'male'),
    ('6', 'teacher', NULL, 'Titulaire', 'provisional_active', 'male'),
    ('7', 'teacher', NULL, 'Titulaire', 'provisional_active', 'male'),
    ('9', 'teacher', NULL, 'Remplacant', 'provisional_active', 'male'),
    ('13', 'admin', NULL, 'Direction', 'active', 'female'),
    ('21', 'guardian', '901', 'Tuteur', 'active', 'female'),
    ('22', 'student', '901', 'Eleve', 'active', 'male'),
    ('31', 'guardian', '902', 'Tuteur', 'active', 'female'),
    ('32', 'student', '902', 'Eleve', 'active', 'male'),
    ('33', 'student', '902', 'Eleve', 'active', 'male'),
    ('41', 'guardian', '903', 'Tuteur', 'active', 'female'),
    ('42', 'student', '903', 'Eleve', 'active', 'male'),
    ('51', 'guardian', '905', 'Tuteur', 'active', 'female'),
    ('52', 'student', '905', 'Eleve', 'active', 'male'),
    ('61', 'guardian', '906', 'Tuteur', 'active', 'female'),
    ('62', 'student', '906', 'Eleve', 'active', 'male'),
    ('71', 'guardian', '907', 'Tuteur', 'active', 'female'),
    ('72', 'student', '907', 'Eleve', 'active', 'male')) AS v;
UPDATE public.households h SET primary_guardian_id = pg_temp.u(v.column2)
  FROM (VALUES ('901', '21'), ('902', '31'), ('903', '41'), ('905', '51'), ('906', '61'), ('907', '71')) AS v
 WHERE h.id = pg_temp.u(v.column1);
INSERT INTO public.student_profiles (profile_id)
SELECT id FROM public.profiles WHERE id::text LIKE 'b1b00000-%' AND role = 'student';
INSERT INTO public.teacher_profiles (profile_id, kyc_status)
SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE 'b1b00000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND id::text LIKE 'b1b00000-%' LOOP
    PERFORM set_config('request.jwt.claim.sub', v_t.id::text, true); PERFORM set_config('test.uid', v_t.id::text, true);
    PERFORM set_config('request.jwt.claims', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM set_config('test.jwt', '{"app_metadata":{"role":"teacher"}}', true);
    PERFORM public.signer_contrat(v_nda, 'Fixture enseignant');
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'recording_and_control_notice', v_notice) ON CONFLICT DO NOTHING;
    INSERT INTO public.contract_acceptances (profile_id, contract_kind, version)
    VALUES (v_t.id, 'teacher_conduct_code', public.code_conduite_version_requise()) ON CONFLICT DO NOTHING;
    UPDATE public.profiles SET account_status = 'active' WHERE id = v_t.id;
  END LOOP;
END
$contrats$;
SELECT pg_temp.personne();

-- Le jour des classes est dans trois jours a 18 h (Paris) : les seances que leur creation genere ne chevauchent jamais
-- les seances d'essai, posees autour de maintenant.
INSERT INTO public.groupes
  (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u('10' || x), pg_temp.u(x), 'enfant', 5, 'H18-BIS classe ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, 18, 'Europe/Paris', 'hommes',
       now() - interval '1 day'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5','6','7']) AS x;
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at)
SELECT pg_temp.u(v.column1), pg_temp.u(v.column2), now() - interval '1 day'
  FROM (VALUES ('101', '22'), ('102', '32'), ('102', '33'), ('103', '42'), ('105', '52'), ('106', '62'),
               ('107', '72')) AS v;
SELECT pg_temp.suspendre(x) FROM pg_catalog.unnest(ARRAY['22', '33', '42', '52', '72']) AS x;

-- Les seances : S1 a S6 ont commence il y a 2 minutes (creees la veille) ; S7, demain.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
SELECT pg_temp.u('20' || x), pg_temp.u(x), now() - interval '2 minutes', now() + interval '43 minutes', 'planned',
       'child', pg_temp.u('10' || x), now() - interval '1 day'
  FROM pg_catalog.unnest(ARRAY['1','2','3','4','5','6']) AS x;
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, created_at)
VALUES (pg_temp.u('207'), pg_temp.u('7'), now() + interval '1 day', now() + interval '1 day 45 minutes', 'planned',
        'child', pg_temp.u('107'), now() - interval '1 day');
-- K3 : une absence, puis R1 prend (le remplacant est en route, il n'est pas encore entre).
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, origine, cree_le)
VALUES (pg_temp.u('203'), 'absence_declaree', pg_temp.u('3'), NULL, pg_temp.u('3'), gen_random_uuid(), 'auto',
        now() - interval '1 minute'),
       (pg_temp.u('203'), 'remplacement_pris', pg_temp.u('3'), pg_temp.u('9'), pg_temp.u('9'), gen_random_uuid(), 'auto',
        now());
-- K4 : le titulaire ouvre la seance et ressort aussitot (une entree de quelques secondes ne tient pas la seance).
UPDATE public.sessions SET status = 'preflight' WHERE id = pg_temp.u('204');
UPDATE public.sessions SET status = 'in_progress' WHERE id = pg_temp.u('204');
INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source) VALUES
  (pg_temp.u('204'), pg_temp.u('4'), 'joined', pg_temp.debut('204') + interval '1 minute', 'livekit_webhook'),
  (pg_temp.u('204'), pg_temp.u('4'), 'left', pg_temp.debut('204') + interval '1 minute 10 seconds', 'livekit_webhook');

-- ---------------------------------------------------------------------------------------------------------------------
-- A. La regle.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  NOT private.acces_paye(pg_temp.u('22')) AND private.acces_paye(pg_temp.u('32'))
  AND NOT private.acces_paye(pg_temp.u('33')) AND private.acces_paye(pg_temp.u('62')),
  'A. fixture : E1 et E3 suspendus (facture impayee), E2 et E6 peuvent entrer');
SELECT pg_temp.vrai(
  private.seance_sans_eleve(pg_temp.u('201')) = 'acces_suspendu'
  AND private.seance_sans_eleve(pg_temp.u('202')) IS NULL
  AND private.seance_sans_eleve(pg_temp.u('203')) = 'acces_suspendu'
  AND private.seance_sans_eleve(pg_temp.u('204')) = 'aucun_eleve'
  AND private.seance_sans_eleve(pg_temp.u('205')) = 'acces_suspendu'
  AND private.seance_sans_eleve(pg_temp.u('206')) IS NULL,
  'A. K1, K3, K5 : aucun eleve ne peut entrer ; K4 : aucun eleve ; K2 (un eleve sur deux) et K6 : quelqu''un peut entrer');
-- E5 paie (un credit confirme, puis le financement : le chemin commun de la saisie, de la validation et du webhook).
SELECT private.fac_portefeuille(pg_temp.u('905'), 'USD');
INSERT INTO public.wallet_entries (wallet_id, amount_minor, currency, reference_type, beneficiaire_id,
                                   confirme_par_prestataire_le)
SELECT w.id, 5500, 'USD', 'credit', pg_temp.u('52'), clock_timestamp()
  FROM public.wallets w WHERE w.household_id = pg_temp.u('905');
SELECT private.fac_financer_profil(pg_temp.u('52'));
SELECT pg_temp.vrai(
  private.acces_paye(pg_temp.u('52')) AND private.seance_sans_eleve(pg_temp.u('205')) IS NULL
  AND (SELECT retabli_motif FROM public.acces_suspensions_paiement WHERE profile_id = pg_temp.u('52')) = 'paiement',
  'A. E5 paie avant la seance : son acces est retabli, K5 a de nouveau un eleve qui peut entrer');
-- K7 : une bourse entiere leve la suspension (private.acces_lever_par_bourse) ; la regle le lit aussitot.
SELECT pg_temp.vrai(private.seance_sans_eleve(pg_temp.u('207')) = 'acces_suspendu',
  'A. K7 : son seul eleve est suspendu');
INSERT INTO public.bourses_eleves (profile_id, pour_mille, mois_debut, mois_fin, motif, accordee_par)
VALUES (pg_temp.u('72'), 1000, private.fac_mois_courant(), (private.fac_mois_courant() + interval '5 months')::date,
        'Bourse de test', pg_temp.u('13'));
SELECT pg_temp.vrai(private.acces_paye(pg_temp.u('72')) AND private.seance_sans_eleve(pg_temp.u('207')) IS NULL,
  'A. K7 : une bourse entiere, et l''eleve peut entrer');

CREATE TEMP TABLE argent_avant AS SELECT pg_temp.argent() AS n;
CREATE TEMP TABLE facture_avant AS
  SELECT pg_catalog.count(*) AS n, pg_catalog.sum(total_mineur) AS total, pg_catalog.string_agg(statut, ',') AS statuts,
         private.fac_mensualite(pg_temp.u('22'), private.fac_mois_courant(),
                                private.fac_politique_au(private.fac_mois_courant()), 1, false) AS mensualite
    FROM public.factures_mensuelles WHERE profile_id = pg_temp.u('22');

-- ---------------------------------------------------------------------------------------------------------------------
-- B. T + 3 : avertissement, pre-alerte et alerte a la direction, seulement la ou un eleve peut entrer.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '3 minutes');
SELECT pg_temp.vrai(
  pg_temp.preparation('201') = 0 AND pg_temp.preparation('204') = 0
  AND pg_temp.n('1', 'remplacement_avertissement', '201') = 0
  AND pg_temp.n('13', 'remplacement_personne_en_salle', '201') = 0
  AND pg_temp.n('13', 'remplacement_personne_en_salle', '204') = 0
  AND pg_temp.messages('201') = 0 AND pg_temp.messages('204') = 0,
  'B. K1 (suspendu) et K4 (aucun eleve) : ni avertissement, ni pre-alerte, ni alerte a la direction, aucun message');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id = pg_temp.u('202') AND evenement = 'pre_alerte')
  AND pg_temp.n('2', 'remplacement_avertissement', '202') = 1
  AND pg_temp.n('13', 'remplacement_personne_en_salle', '202') = 1
  AND EXISTS (SELECT 1 FROM public.courriels_sortants c
               WHERE c.modele = 'remplacement_personne_en_salle' AND c.donnees ->> 'session_id' = pg_temp.u('202')::text),
  'B. K2 (un eleve sur deux peut entrer) : avertissement, pre-alerte et alerte a la direction, comme avant');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id = pg_temp.u('205') AND evenement = 'pre_alerte')
  AND pg_temp.n('5', 'remplacement_avertissement', '205') = 1
  AND pg_temp.n('13', 'remplacement_personne_en_salle', '205') = 1,
  'B. K5 (l''eleve a paye avant la seance) : le circuit ordinaire');
SELECT pg_temp.vrai(
  pg_temp.n('13', 'remplacement_personne_en_salle', '203') = 0,
  'B. K3 (remplacant en route, aucun eleve ne peut entrer) : la direction n''est pas alertee (H18-TER)');
SELECT pg_temp.vrai(
  EXISTS (SELECT 1 FROM public.remplacements_preparation WHERE session_id = pg_temp.u('206') AND evenement = 'pre_alerte'),
  'B. K6 (son eleve peut encore entrer) : la pre-alerte part');

-- ---------------------------------------------------------------------------------------------------------------------
-- C. L'echeance du titulaire (T + 8) : « un remplacant est recherche », seulement si un eleve peut entrer.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.suspendre('62');
SELECT pg_temp.vrai(private.seance_sans_eleve(pg_temp.u('206')) = 'acces_suspendu',
  'C. K6 : son eleve est suspendu apres l''ouverture du cycle');
SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '8 minutes');
SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '9 minutes');
SELECT pg_temp.vrai(
  pg_temp.n('31', 'titulaire_en_retard', '202') = 1 AND pg_temp.n('32', 'titulaire_en_retard', '202') = 1,
  'C. K2 : le tuteur et l''eleve lisent « un remplacant est recherche », une fois');
SELECT pg_temp.vrai(
  pg_temp.n('61', 'titulaire_en_retard', '206') = 0 AND pg_temp.n('62', 'titulaire_en_retard', '206') = 0
  AND NOT EXISTS (SELECT 1 FROM public.seances_attente_prevenue WHERE session_id = pg_temp.u('206')),
  'C. K6 : plus aucun eleve ne peut entrer, la famille ne lit rien');
SELECT pg_temp.vrai(pg_temp.messages('201') = 0 AND pg_temp.messages('204') = 0,
  'C. K1 et K4 : toujours aucun message');
-- La direction declare a la main l'absence du titulaire de K6 (chemin manuel, inchange) : le planning la remplacera
-- par l'etat « sans eleve » (G).
INSERT INTO public.remplacements_seance (session_id, evenement, enseignant_titulaire_id, acteur_id, cle_idempotence, origine)
VALUES (pg_temp.u('206'), 'absence_declaree', pg_temp.u('6'), pg_temp.u('13'), pg_catalog.md5('h18bis-absence-206')::uuid,
        'manuelle');

-- ---------------------------------------------------------------------------------------------------------------------
-- D. T + 30 : annulee avec sa phrase, sans report, la ou aucun eleve ne peut entrer ; reportee ailleurs.
-- ---------------------------------------------------------------------------------------------------------------------
CREATE TEMP TABLE passage_30 AS
  SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '30 minutes') AS r;
SELECT pg_temp.vrai((SELECT (r ->> 'sans_eleve')::integer = 4 AND (r ->> 'reportees')::integer = 2
                            AND (r ->> 'erreurs')::integer = 0 FROM passage_30),
  'D. T + 30 : quatre seances annulees sans eleve (K1, K3, K4, K6), deux reportees (K2, K5), aucune erreur');
SELECT pg_temp.vrai(
  pg_temp.statut('201') = 'canceled'
  AND (SELECT motif_annulation FROM public.sessions WHERE id = pg_temp.u('201'))
      = 'Aucun élève de la classe ne pouvait entrer (accès suspendu) : pas de remplacement ni de report.'
  AND (SELECT motif = 'acces_suspendu' AND eleves = 1 AND constatee_le IS NOT NULL
         FROM public.seances_sans_eleve WHERE session_id = pg_temp.u('201'))
  AND pg_temp.reports('201') = 0,
  'D. K1 : annulee, la phrase sur la seance, la trace (acces suspendu, un eleve), aucun report');
SELECT pg_temp.vrai(
  pg_temp.statut('204') = 'canceled'
  AND (SELECT motif_annulation FROM public.sessions WHERE id = pg_temp.u('204'))
      = 'La classe n''avait aucun élève : pas de remplacement ni de report.'
  AND (SELECT motif = 'aucun_eleve' AND eleves = 0 FROM public.seances_sans_eleve WHERE session_id = pg_temp.u('204'))
  AND pg_temp.reports('204') = 0,
  'D. K4 (ouverte, in_progress) : annulee, « aucun eleve », aucun report');
SELECT pg_temp.vrai(
  pg_temp.statut('206') = 'canceled' AND pg_temp.reports('206') = 0
  AND (SELECT motif FROM public.seances_sans_eleve WHERE session_id = pg_temp.u('206')) = 'acces_suspendu',
  'D. K6 : annulee malgre l''absence declaree a la main, aucun report');
SELECT pg_temp.vrai(
  pg_temp.statut('202') = 'teacher_absent' AND pg_temp.reports('202') = 1
  AND pg_temp.statut('205') = 'teacher_absent' AND pg_temp.reports('205') = 1
  AND (SELECT date_proposee IS NOT NULL FROM public.seances_reportees WHERE session_id = pg_temp.u('202'))
  AND NOT EXISTS (SELECT 1 FROM public.seances_sans_eleve
                   WHERE session_id IN (pg_temp.u('202'), pg_temp.u('205'))),
  'D. K2 et K5 : reportees avec une date proposee, comme avant');
SELECT pg_temp.vrai(
  pg_temp.statut('203') = 'canceled' AND pg_temp.reports('203') = 0
  AND (SELECT motif_annulation FROM public.sessions WHERE id = pg_temp.u('203'))
      = 'Aucun élève de la classe ne pouvait entrer (accès suspendu) : pas de remplacement ni de report.'
  AND (SELECT motif = 'acces_suspendu' AND eleves = 1 FROM public.seances_sans_eleve WHERE session_id = pg_temp.u('203'))
  AND pg_temp.n('9', 'seance_reportee', '203') = 0,
  'D. K3 (H18-TER) : annulee malgre le remplacant en route, sa phrase, sa trace, aucun report ni « seance reportee »');
SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '31 minutes');
-- (Sans rien a faire, la sortie rapide de H18 rend ses compteurs sans la cle « sans_eleve » : zero.)
SELECT pg_temp.vrai(
  coalesce((private.remplacement_auto_passer(pg_temp.debut('201') + interval '32 minutes') ->> 'sans_eleve')::integer, 0) = 0
  AND (SELECT pg_catalog.count(*) FROM public.seances_sans_eleve WHERE session_id::text LIKE 'b1b00000-%') = 4
  AND (SELECT pg_catalog.count(*) FROM public.seances_reportees WHERE session_id::text LIKE 'b1b00000-%') = 2,
  'D. deux passages de plus : rien de nouveau');
-- Apres la fin prevue et apres l'echeance des reports : rien ne revient sur ces seances.
SELECT private.remplacement_auto_passer(pg_temp.debut('201') + interval '3 days');
SELECT pg_temp.vrai(
  pg_temp.statut('201') = 'canceled' AND pg_temp.statut('204') = 'canceled' AND pg_temp.statut('206') = 'canceled'
  AND pg_temp.statut('203') = 'canceled'
  AND pg_temp.reports('201') + pg_temp.reports('203') + pg_temp.reports('204') + pg_temp.reports('206') = 0,
  'D. trois jours plus tard : toujours annulees, jamais reportees ni redatees');

-- ---------------------------------------------------------------------------------------------------------------------
-- E. Personne n'est prevenu ; personne n'entre.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.messages('201') = 0 AND pg_temp.messages('204') = 0,
  'E. K1 et K4 : du debut a la fin, aucune notification ni aucun courriel ne porte ces seances');
SELECT pg_temp.vrai(
  pg_temp.n('61', 'seance_reportee', '206') + pg_temp.n('62', 'seance_reportee', '206')
  + pg_temp.n('61', 'seance_annulee', '206') + pg_temp.n('62', 'seance_annulee', '206')
  + pg_temp.n('6', 'seance_reportee', '206') + pg_temp.n('13', 'seance_reportee', '206') = 0
  AND NOT EXISTS (SELECT 1 FROM public.courriels_sortants c
                   WHERE c.modele = 'seance_reportee_direction' AND c.donnees ->> 'session_id' = pg_temp.u('206')::text),
  'E. K6 : ni « seance reportee » ni « seance annulee », ni a la famille, ni au titulaire, ni a la direction');
DO $salle$
BEGIN
  BEGIN
    PERFORM public.autoriser_jeton_video(pg_temp.u('201'), pg_temp.u('1'), 'wss://h18bis.cloud.test', 'wss://h18bis.auto.test');
    RAISE EXCEPTION 'H18-BIS ROUGE : E. le titulaire de K1 entre dans une seance annulee';
  EXCEPTION WHEN check_violation THEN
    IF SQLERRM <> 'seance close' THEN RAISE EXCEPTION 'H18-BIS ROUGE : E. refus inattendu : %', SQLERRM; END IF;
  END;
  RAISE NOTICE 'H18-BIS OK E. K1 : le titulaire n''entre plus (seance close)';
END
$salle$;
SELECT pg_temp.vrai(public.motif_refus_salle(pg_temp.u('201'), pg_temp.u('1')) ->> 'motif' = 'annulee'
  AND public.motif_refus_salle(pg_temp.u('204'), pg_temp.u('4')) ->> 'motif' = 'annulee',
  'E. K1 et K4 : la salle dit au titulaire que la seance est annulee');

-- ---------------------------------------------------------------------------------------------------------------------
-- F. La paie et la facture.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.paie('201') + pg_temp.paie('204') + pg_temp.paie('206') = 0,
  'F. aucune ligne de paie pour les seances annulees (la paie ne compte que les seances terminees)');
SELECT pg_temp.vrai(pg_temp.argent() = (SELECT n FROM argent_avant),
  'F. aucune ecriture d''argent (tresorerie, portefeuilles, versements)');
SELECT pg_temp.vrai(
  (SELECT f.n = a.n AND f.total = a.total AND f.statuts = a.statuts
          AND private.fac_mensualite(pg_temp.u('22'), private.fac_mois_courant(),
                                     private.fac_politique_au(private.fac_mois_courant()), 1, false) = a.mensualite
     FROM facture_avant a,
          (SELECT pg_catalog.count(*) AS n, pg_catalog.sum(total_mineur) AS total,
                  pg_catalog.string_agg(statut, ',') AS statuts
             FROM public.factures_mensuelles WHERE profile_id = pg_temp.u('22')) f),
  'F. la facture de l''eleve de K1 et le calcul de son mois sont les memes qu''avant');

-- ---------------------------------------------------------------------------------------------------------------------
-- G. Le planning de la direction.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.qui('13', 'admin');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE planning AS
  SELECT public.remplacements_direction(now() - interval '1 day', now() + interval '1 day') -> 'seances' AS s;
RESET ROLE;
SELECT pg_temp.personne();
SELECT pg_temp.vrai(
  (SELECT pg_catalog.count(*) FROM planning, pg_catalog.jsonb_array_elements(planning.s) e
    WHERE e ->> 'seance_id' = pg_temp.u('201')::text AND e ->> 'etat' = 'sans_eleve'
      AND e ->> 'motif' = 'acces_suspendu' AND e ->> 'constatee_le' IS NOT NULL) = 1
  AND (SELECT pg_catalog.count(*) FROM planning, pg_catalog.jsonb_array_elements(planning.s) e
        WHERE e ->> 'seance_id' = pg_temp.u('204')::text AND e ->> 'etat' = 'sans_eleve'
          AND e ->> 'motif' = 'aucun_eleve') = 1,
  'G. la direction lit K1 (acces suspendu) et K4 (aucun eleve) au planning, etat « sans eleve »');
SELECT pg_temp.vrai(
  (SELECT pg_catalog.array_agg(e ->> 'etat') FROM planning, pg_catalog.jsonb_array_elements(planning.s) e
    WHERE e ->> 'seance_id' = pg_temp.u('206')::text) = ARRAY['sans_eleve']
  AND (SELECT pg_catalog.array_agg(e ->> 'etat') FROM planning, pg_catalog.jsonb_array_elements(planning.s) e
        WHERE e ->> 'seance_id' = pg_temp.u('203')::text) = ARRAY['sans_eleve'],
  'G. K6 et K3 : une seule ligne chacune, « sans eleve » a la place de l''absence declaree et du remplacement');
SELECT pg_temp.qui('1', 'teacher');
SET LOCAL ROLE authenticated;
DO $refus$
BEGIN
  BEGIN
    PERFORM public.remplacements_direction(now() - interval '1 day', now() + interval '1 day');
    RAISE EXCEPTION 'H18-BIS ROUGE : G. un enseignant lit le planning de la direction';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  RAISE NOTICE 'H18-BIS OK G. un enseignant ne lit pas le planning de la direction';
END
$refus$;
RESET ROLE;
SELECT pg_temp.personne();

-- ---------------------------------------------------------------------------------------------------------------------
-- H. Les droits.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  NOT has_table_privilege('authenticated', 'public.seances_sans_eleve', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.seances_sans_eleve', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.seances_sans_eleve', 'INSERT')
  AND (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.seances_sans_eleve'::regclass)
  AND NOT has_function_privilege('authenticated', 'private.seance_sans_eleve(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'private.seance_sans_eleve(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'private.remplacement_auto_passer(timestamptz)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.remplacements_direction(timestamptz,timestamptz)', 'EXECUTE'),
  'H. la trace et la regle fermees aux clients (RLS active) ; le planning ferme au visiteur');

ROLLBACK;
