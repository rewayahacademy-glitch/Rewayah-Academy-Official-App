-- ELV-2-BIS (20261220400000) : dans la salle, l'eleve lit ce qui se passe vraiment ; une seance annulee dit pourquoi.
-- Prouve :
--   A. les droits : public.salle_etat_attente n'est ouverte qu'a authenticated (ni anon, ni agent_ro) ; un enseignant,
--      la direction, un eleve ou un tuteur d'un autre foyer, un appelant sans compte, une seance inconnue : la meme
--      erreur 42501 ;
--   B. les etats, lus par l'eleve de la seance et par son tuteur, les memes : attente_titulaire, remplacant_cherche
--      (pre-alerte ouverte ; absence declaree ; cycle suivant apres un retour), remplacant_arrive (pris ; designe par la
--      direction), reportee (nouvelle date a venir ; nouvelle date fixee), annulee (texte libre ; acces suspendu ;
--      classe fermee ; sans motif), terminee ; la pre-alerte fermee par un vrai retour revient a attente_titulaire ;
--   C. les vues mes_seances_v (eleve, tuteur) et mes_seances_enseignant_v (titulaire) portent le meme motif et le meme
--      code que la salle, seulement pour une seance annulee, en derniere position ; un autre foyer ne lit rien ;
--   D. regarder n'ecrit rien : aucune notification, aucune ligne de remplacement ni de report de plus apres les lectures.
-- Rejeu : stub_auth.sql, toutes les migrations, puis ce fichier (ROLLBACK). Sorties "ELV2 OK ...".
\set ON_ERROR_STOP on
BEGIN;
SET CONSTRAINTS ALL IMMEDIATE;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'ELV2 ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'ELV2 OK %', p_label;
END $$;
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql AS $$ SELECT ('e2b00000-0000-0000-0000-' || pg_catalog.lpad(p, 12, '0'))::uuid $$;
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
-- L'etat lu par une personne (le garde lit l'appelant dans le jeton).
CREATE FUNCTION pg_temp.etat(p_qui text, p_role text, p_seance text) RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_qui, p_role);
  v := public.salle_etat_attente(pg_temp.u(p_seance));
  PERFORM pg_temp.personne();
  RETURN v;
END $$;
-- Vrai si la lecture est refusee (42501, SalleAttenteNonAutorisee).
CREATE FUNCTION pg_temp.refus(p_qui text, p_role text, p_seance text) RETURNS boolean
LANGUAGE plpgsql AS $$
BEGIN
  IF p_qui IS NULL THEN
    PERFORM pg_temp.personne();
  ELSE
    PERFORM pg_temp.qui(p_qui, p_role);
  END IF;
  BEGIN
    PERFORM public.salle_etat_attente(pg_temp.u(p_seance));
  EXCEPTION WHEN insufficient_privilege THEN
    PERFORM pg_temp.personne();
    RETURN SQLERRM = 'SalleAttenteNonAutorisee';
  END;
  PERFORM pg_temp.personne();
  RETURN false;
END $$;
-- L'attente du titulaire quand personne n'est encore entre (les trois champs de 20261226230000).
CREATE FUNCTION pg_temp.attente_seule() RETURNS jsonb
LANGUAGE sql AS $$ SELECT '{"etat": "attente_titulaire", "enseignant_present": false, "enseignant_venu": false,
                            "par_remplacant": false}'::jsonb $$;
CREATE FUNCTION pg_temp.ecritures() RETURNS bigint
LANGUAGE sql AS $$ SELECT (SELECT count(*) FROM public.notifications)
                        + (SELECT count(*) FROM public.remplacements_seance)
                        + (SELECT count(*) FROM public.remplacements_preparation)
                        + (SELECT count(*) FROM public.seances_reportees)
                        + (SELECT count(*) FROM public.seances_sans_eleve) $$;
GRANT EXECUTE ON FUNCTION pg_temp.vrai(boolean, text), pg_temp.u(text), pg_temp.attente_seule() TO authenticated;

-- ---------------------------------------------------------------------------------------------------------------------
-- A. Les droits de la fonction.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  NOT pg_catalog.has_function_privilege('anon', 'public.salle_etat_attente(uuid)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('agent_ro', 'public.salle_etat_attente(uuid)', 'EXECUTE')
  AND pg_catalog.has_function_privilege('authenticated', 'public.salle_etat_attente(uuid)', 'EXECUTE')
  AND (SELECT p.prosecdef AND p.provolatile = 's' AND p.proconfig = ARRAY['search_path=""']
         FROM pg_catalog.pg_proc p WHERE p.oid = 'public.salle_etat_attente(uuid)'::pg_catalog.regprocedure),
  'A. salle_etat_attente : authenticated seulement, SECURITY DEFINER, STABLE, search_path vide');

-- ---------------------------------------------------------------------------------------------------------------------
-- Fixture. T1 titulaire des classes 1 et 3 ; T2 titulaire de la classe 2 et remplacant ; A la direction ; P tuteur de S
-- (classe 1), foyer 1 ; Q tuteur de R (classe 2), foyer 2. La classe 3 est fermee (fusionnee) : S n'en est plus
-- membre mais reste inscrit a sa seance annulee.
-- ---------------------------------------------------------------------------------------------------------------------
INSERT INTO auth.users (id, email)
SELECT pg_temp.u(x), 'elv2-' || x || '@test.invalid'
  FROM pg_catalog.unnest(ARRAY['1','2','13','21','22','31','32']) AS x;
INSERT INTO public.households (id, timezone) VALUES
  (pg_temp.u('901'), 'Europe/Paris'), (pg_temp.u('902'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender)
VALUES
  (pg_temp.u('1'), 'ELV2-T1', 'teacher', NULL, 'Titulaire', 'Un', 'provisional_active', 'male'),
  (pg_temp.u('2'), 'ELV2-T2', 'teacher', NULL, 'Remplacant', 'Deux', 'provisional_active', 'male'),
  (pg_temp.u('13'), 'ELV2-A', 'admin', NULL, 'Direction', 'A', 'active', 'female'),
  (pg_temp.u('21'), 'ELV2-P', 'guardian', pg_temp.u('901'), 'Tuteur', 'P', 'active', 'female'),
  (pg_temp.u('22'), 'ELV2-S', 'student', pg_temp.u('901'), 'Eleve', 'S', 'active', 'male'),
  (pg_temp.u('31'), 'ELV2-Q', 'guardian', pg_temp.u('902'), 'Tuteur', 'Q', 'active', 'female'),
  (pg_temp.u('32'), 'ELV2-R', 'student', pg_temp.u('902'), 'Eleve', 'R', 'active', 'male');
UPDATE public.households SET primary_guardian_id = pg_temp.u('21') WHERE id = pg_temp.u('901');
UPDATE public.households SET primary_guardian_id = pg_temp.u('31') WHERE id = pg_temp.u('902');
INSERT INTO public.teacher_profiles (profile_id, kyc_status)
SELECT id, 'approved' FROM public.profiles WHERE id::text LIKE 'e2b00000-%' AND role = 'teacher';
DO $contrats$
DECLARE v_t record; v_nda text; v_notice text;
BEGIN
  SELECT version INTO v_nda FROM public.contract_texts WHERE contract_kind = 'teacher_nda' AND locale = 'fr' AND is_current;
  SELECT version INTO v_notice FROM public.contract_required_versions WHERE contract_kind = 'recording_and_control_notice';
  FOR v_t IN SELECT id FROM public.profiles WHERE role = 'teacher' AND id::text LIKE 'e2b00000-%' LOOP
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

-- Le jour des classes est dans trois jours a 18 h et 20 h (Paris) : les seances que leur creation genere ne chevauchent jamais
-- les seances d'essai, posees autour de maintenant.
INSERT INTO public.groupes
  (id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana, genre_public, created_at)
SELECT pg_temp.u('10' || x), pg_temp.u(t), 'enfant', 5, 'ELV2 classe ' || x,
       extract(isodow FROM (now() AT TIME ZONE 'Europe/Paris') + interval '3 days')::int, v.h, 'Europe/Paris', 'hommes',
       now() - interval '10 days'
  FROM (VALUES ('1', '1', 18), ('2', '2', 18), ('3', '1', 20)) AS v(x, t, h);
INSERT INTO public.groupe_membres (groupe_id, student_id, joined_at) VALUES
  (pg_temp.u('101'), pg_temp.u('22'), now() - interval '10 days'),
  (pg_temp.u('102'), pg_temp.u('32'), now() - interval '10 days');

-- Les seances de la classe 1 (titulaire T1). Une seance par etat ; celles qui attendent (planned) ne se chevauchent pas.
INSERT INTO public.sessions (id, teacher_id, started_at, ended_at, status, session_type, groupe_id, motif_annulation,
                             created_at)
SELECT pg_temp.u(v.id), pg_temp.u('1'), now() + v.debut, now() + v.debut + interval '45 minutes',
       v.statut::public.session_status, 'child', pg_temp.u(v.classe), v.motif, now() - interval '10 days'
  FROM (VALUES
    ('201', interval '-10 minutes', 'planned', '101', NULL),                       -- attente du titulaire
    ('202', interval '1 hour', 'planned', '101', NULL),                            -- pre-alerte ouverte
    ('203', interval '2 hours', 'planned', '101', NULL),                           -- pre-alerte fermee par un retour
    ('204', interval '3 hours', 'planned', '101', NULL),                           -- cycle 2 ouvert apres le retour
    ('205', interval '4 hours', 'planned', '101', NULL),                           -- absence declaree
    ('206', interval '5 hours', 'planned', '101', NULL),                           -- remplacement pris
    ('207', interval '6 hours', 'planned', '101', NULL),                           -- remplacant designe
    ('208', interval '-3 hours', 'teacher_absent', '101', NULL),                   -- reportee, date a venir
    ('209', interval '-4 hours', 'teacher_absent', '101', NULL),                   -- reportee, date fixee
    ('210', interval '-5 hours', 'canceled', '101', 'changement de jour'),         -- annulee, texte de la direction
    ('211', interval '-6 hours', 'canceled', '101',
     'Aucun élève de la classe ne pouvait entrer (accès suspendu) : pas de remplacement ni de report.'),
    ('212', interval '-7 hours', 'canceled', '103',
     'fermeture de la classe (fusionnee) : Élèves transférés dans d''autres classes'),
    ('213', interval '-8 hours', 'canceled_late', '101', NULL),                    -- annulee sans motif
    ('214', interval '-26 hours', 'ended', '101', NULL),                           -- terminee
    ('219', interval '2 days', 'planned', '101', NULL)                             -- la nouvelle date de 209
  ) AS v(id, debut, statut, classe, motif);
INSERT INTO public.session_participants (session_id, profile_id, role)
SELECT pg_temp.u(x), pg_temp.u('22'), 'student'
  FROM pg_catalog.unnest(ARRAY['201','202','208','209','210','211','212','213','214']) AS x;
-- La classe 3 est fermee apres ses seances (fusionnee) : S la quitte.
UPDATE public.groupes SET ended_at = now() - interval '1 hour', ended_by = pg_temp.u('13'),
       end_reason = 'Élèves transférés dans d''autres classes', nature_fermeture = 'fusionnee'
 WHERE id = pg_temp.u('103');

-- Le remplacement.
INSERT INTO public.remplacements_preparation (session_id, evenement, cycle, cree_le) VALUES
  (pg_temp.u('202'), 'pre_alerte', 1, now() - interval '2 minutes'),
  (pg_temp.u('203'), 'pre_alerte', 1, now() - interval '9 minutes'),
  (pg_temp.u('203'), 'remplacement_inutile', 1, now() - interval '3 minutes'),
  (pg_temp.u('204'), 'pre_alerte', 1, now() - interval '20 minutes'),
  (pg_temp.u('204'), 'remplacement_inutile', 1, now() - interval '15 minutes'),
  (pg_temp.u('204'), 'pre_alerte', 2, now() - interval '1 minute');
INSERT INTO public.remplacements_seance
  (session_id, evenement, enseignant_titulaire_id, enseignant_remplacant_id, acteur_id, cle_idempotence, cree_le, origine)
VALUES
  (pg_temp.u('205'), 'absence_declaree', pg_temp.u('1'), NULL, pg_temp.u('1'), gen_random_uuid(),
   now() - interval '4 minutes', 'auto'),
  (pg_temp.u('206'), 'absence_declaree', pg_temp.u('1'), NULL, pg_temp.u('1'), gen_random_uuid(),
   now() - interval '4 minutes', 'auto'),
  (pg_temp.u('206'), 'remplacement_pris', pg_temp.u('1'), pg_temp.u('2'), pg_temp.u('2'), gen_random_uuid(),
   now() - interval '1 minute', 'manuelle'),
  (pg_temp.u('207'), 'remplacement_designe_admin', pg_temp.u('1'), pg_temp.u('2'), pg_temp.u('13'), gen_random_uuid(),
   now() - interval '1 minute', 'manuelle');

-- Le report (H18) et la seance sans eleve (H18-BIS).
INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id, echeance, cree_le) VALUES
  (pg_temp.u('208'), pg_temp.u('101'), pg_temp.u('1'), now() + interval '48 hours', now() - interval '2 hours');
INSERT INTO public.seances_reportees (session_id, groupe_id, enseignant_titulaire_id, echeance, cree_le,
                                      seance_nouvelle_id, fixee_le, fixee_par, fixee_par_role) VALUES
  (pg_temp.u('209'), pg_temp.u('101'), pg_temp.u('1'), now() + interval '48 hours', now() - interval '3 hours',
   pg_temp.u('219'), now() - interval '1 hour', pg_temp.u('1'), 'enseignant');
INSERT INTO public.seances_sans_eleve (session_id, motif, eleves, constatee_le) VALUES
  (pg_temp.u('211'), 'acces_suspendu', 1, now() - interval '5 hours');

CREATE TEMP TABLE ecritures_avant AS SELECT pg_temp.ecritures() AS n;

-- ---------------------------------------------------------------------------------------------------------------------
-- A (suite). Qui lit : l'eleve de la seance et son tuteur ; personne d'autre, et la meme reponse pour une seance
-- inconnue.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.refus('1', 'teacher', '201'), 'A. le titulaire ne lit pas la pancarte de l''eleve');
SELECT pg_temp.vrai(pg_temp.refus('13', 'admin', '201'), 'A. la direction non plus');
SELECT pg_temp.vrai(pg_temp.refus('32', 'student', '201'), 'A. un eleve d''une autre classe est refuse');
SELECT pg_temp.vrai(pg_temp.refus('31', 'guardian', '201'), 'A. le tuteur d''un autre foyer est refuse');
SELECT pg_temp.vrai(pg_temp.refus('32', 'student', '212'),
  'A. une seance d''une classe fermee : seuls ses eleves inscrits la lisent');
SELECT pg_temp.vrai(pg_temp.refus(NULL, NULL, '201'), 'A. un appelant sans compte est refuse');
SELECT pg_temp.vrai(pg_temp.refus('22', 'student', '999'),
  'A. une seance inconnue : la meme erreur (on ne devine pas qu''une seance existe)');

-- ---------------------------------------------------------------------------------------------------------------------
-- B. Les etats, lus par l'eleve (sous authenticated) et par son tuteur, les memes.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.qui('22', 'student');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  public.salle_etat_attente(pg_temp.u('201')) = pg_temp.attente_seule()
  AND public.salle_etat_attente(pg_temp.u('202')) ->> 'etat' = 'remplacant_cherche',
  'B. l''eleve lit, sous authenticated : attente du titulaire, puis remplacant recherche');
RESET ROLE;
SELECT pg_temp.personne();

SELECT pg_temp.vrai(pg_temp.etat('22', 'student', '201') = pg_temp.attente_seule()
                    AND pg_temp.etat('21', 'guardian', '201') = pg_temp.attente_seule(),
  'B. rien d''ecrit sur la seance : attente du titulaire (eleve et tuteur)');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '202') ->> 'etat' = 'remplacant_cherche'
  AND (pg_temp.etat('22', 'student', '202') ->> 'depuis')::timestamptz = now() - interval '2 minutes'
  AND pg_temp.etat('21', 'guardian', '202') = pg_temp.etat('22', 'student', '202'),
  'B. pre-alerte ouverte : un remplacant est recherche, depuis la pre-alerte');
SELECT pg_temp.vrai(pg_temp.etat('22', 'student', '203') = pg_temp.attente_seule(),
  'B. pre-alerte fermee par un vrai retour du titulaire : de nouveau l''attente du titulaire');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '204') ->> 'etat' = 'remplacant_cherche'
  AND (pg_temp.etat('22', 'student', '204') ->> 'depuis')::timestamptz = now() - interval '1 minute',
  'B. nouvelle sortie, cycle 2 ouvert : de nouveau un remplacant recherche, depuis la pre-alerte du cycle 2');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '205') ->> 'etat' = 'remplacant_cherche'
  AND pg_temp.etat('21', 'guardian', '205') ->> 'etat' = 'remplacant_cherche',
  'B. absence declaree, pas encore prise : un remplacant est recherche');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '206') ->> 'etat' = 'remplacant_arrive'
  AND (pg_temp.etat('22', 'student', '206') ->> 'depuis')::timestamptz = now() - interval '1 minute'
  AND NOT (pg_temp.etat('22', 'student', '206') ? 'remplacant'),
  'B. remplacement pris : un remplacant arrive (sans nom, sans heure promise)');
SELECT pg_temp.vrai(pg_temp.etat('21', 'guardian', '207') ->> 'etat' = 'remplacant_arrive',
  'B. remplacant designe par la direction : un remplacant arrive');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '208') ->> 'etat' = 'reportee'
  AND pg_temp.etat('22', 'student', '208') -> 'nouvelle_debut' = 'null'::jsonb
  AND pg_temp.etat('21', 'guardian', '208') = pg_temp.etat('22', 'student', '208'),
  'B. reportee, nouvelle date a venir');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '209') ->> 'etat' = 'reportee'
  AND (pg_temp.etat('22', 'student', '209') ->> 'nouvelle_debut')::timestamptz
      = (SELECT started_at FROM public.sessions WHERE id = pg_temp.u('219')),
  'B. reportee, nouvelle date fixee : le debut de la nouvelle seance');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '210') = '{"etat": "annulee", "motif": "changement de jour", "depuis": null, "motif_code": null}'::jsonb
  AND pg_temp.etat('21', 'guardian', '210') = pg_temp.etat('22', 'student', '210'),
  'B. annulee par la direction : son texte, tel quel');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '211') ->> 'etat' = 'annulee'
  AND pg_temp.etat('22', 'student', '211') ->> 'motif_code' = 'acces_suspendu'
  AND pg_temp.etat('22', 'student', '211') -> 'motif' = 'null'::jsonb
  AND (pg_temp.etat('22', 'student', '211') ->> 'depuis')::timestamptz = now() - interval '5 hours',
  'B. annulee sans eleve (H18-BIS, acces suspendu) : un code, que l''ecran dit dans la langue de la personne');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '212') ->> 'motif_code' = 'classe_fermee'
  AND pg_temp.etat('22', 'student', '212') ->> 'motif' = 'Élèves transférés dans d''autres classes',
  'B. annulee par la fermeture de la classe : le code, et ce que la direction a ecrit (sans la nature technique)');
SELECT pg_temp.vrai(
  pg_temp.etat('22', 'student', '213') = '{"etat": "annulee", "motif": null, "depuis": null, "motif_code": null}'::jsonb,
  'B. annulee sans motif : ni texte ni code (l''ecran dit "motif non communique")');
SELECT pg_temp.vrai(pg_temp.etat('21', 'guardian', '214') = '{"etat": "terminee"}'::jsonb,
  'B. seance terminee : plus rien a attendre');

-- ---------------------------------------------------------------------------------------------------------------------
-- C. Les vues de la famille et de l'enseignant portent le meme motif.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(
  (SELECT pg_catalog.array_agg(a.attname::text ORDER BY a.attnum DESC)
     FROM pg_catalog.pg_attribute a
    WHERE a.attrelid = 'public.mes_seances_v'::pg_catalog.regclass AND a.attnum > 0 AND NOT a.attisdropped
      -- 20261226340000 ajoute ensuite le remplacant qui donne la seance.
      AND a.attname NOT LIKE 'remplacant\_%'
      -- 20261226402500 ajoute ensuite l'absence annoncee de l'eleve.
      AND a.attname <> 'absence_annoncee')[1:2]
    = ARRAY['motif_annulation_code', 'motif_annulation']
  AND (SELECT pg_catalog.array_agg(a.attname::text ORDER BY a.attnum DESC)
         FROM pg_catalog.pg_attribute a
        WHERE a.attrelid = 'public.mes_seances_enseignant_v'::pg_catalog.regclass AND a.attnum > 0
          -- H25 (20261220700000) ajoute ensuite l'etat de l'absence du titulaire.
          AND NOT a.attisdropped AND a.attname <> 'absence_etat')[1:2]
    = ARRAY['motif_annulation_code', 'motif_annulation'],
  'C. les deux colonnes sont en derniere position des deux vues');

SELECT pg_temp.qui('21', 'guardian');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE vue_famille AS
SELECT v.session_id, v.status::text AS statut, v.motif_annulation, v.motif_annulation_code
  FROM public.mes_seances_v v
 WHERE v.session_id::text LIKE 'e2b00000-%';
RESET ROLE;
SELECT pg_temp.qui('1', 'teacher');
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE vue_enseignant AS
SELECT v.session_id, v.status::text AS statut, v.motif_annulation, v.motif_annulation_code
  FROM public.mes_seances_enseignant_v v
 WHERE v.session_id::text LIKE 'e2b00000-%';
RESET ROLE;
SELECT pg_temp.qui('31', 'guardian');
SET LOCAL ROLE authenticated;
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM public.mes_seances_v v WHERE v.session_id = pg_temp.u('210')),
  'C. le tuteur d''un autre foyer ne lit pas la seance annulee de S');
RESET ROLE;
SELECT pg_temp.personne();

SELECT pg_temp.vrai(
  (SELECT motif_annulation = 'changement de jour' AND motif_annulation_code IS NULL
     FROM vue_famille WHERE session_id = pg_temp.u('210'))
  AND (SELECT motif_annulation IS NULL AND motif_annulation_code = 'acces_suspendu'
         FROM vue_famille WHERE session_id = pg_temp.u('211'))
  AND (SELECT motif_annulation IS NULL AND motif_annulation_code IS NULL
         FROM vue_famille WHERE session_id = pg_temp.u('213')),
  'C. la famille lit le motif de ses seances annulees : texte de la direction, code H18-BIS, rien quand il n''y en a pas');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM vue_famille
               WHERE statut NOT IN ('canceled', 'canceled_late')
                 AND (motif_annulation IS NOT NULL OR motif_annulation_code IS NOT NULL))
  AND EXISTS (SELECT 1 FROM vue_famille WHERE statut = 'planned'),
  'C. une seance qui n''est pas annulee ne porte aucun motif (famille)');
SELECT pg_temp.vrai(
  (SELECT motif_annulation = 'changement de jour' AND motif_annulation_code IS NULL
     FROM vue_enseignant WHERE session_id = pg_temp.u('210'))
  AND (SELECT motif_annulation IS NULL AND motif_annulation_code = 'acces_suspendu'
         FROM vue_enseignant WHERE session_id = pg_temp.u('211'))
  AND (SELECT motif_annulation = 'Élèves transférés dans d''autres classes' AND motif_annulation_code = 'classe_fermee'
         FROM vue_enseignant WHERE session_id = pg_temp.u('212'))
  AND NOT EXISTS (SELECT 1 FROM vue_enseignant
                   WHERE statut NOT IN ('canceled', 'canceled_late')
                     AND (motif_annulation IS NOT NULL OR motif_annulation_code IS NOT NULL)),
  'C. le titulaire lit le meme motif, classe fermee comprise ; rien sur une seance qui n''est pas annulee');
SELECT pg_temp.vrai(
  (SELECT pg_catalog.count(*) FROM vue_enseignant e
     JOIN pg_catalog.unnest(ARRAY['210','211','212','213']) AS x ON e.session_id = pg_temp.u(x)
    WHERE e.motif_annulation IS NOT DISTINCT FROM (pg_temp.etat('22', 'student', x) ->> 'motif')
      AND e.motif_annulation_code IS NOT DISTINCT FROM (pg_temp.etat('22', 'student', x) ->> 'motif_code')) = 4,
  'C. la salle et la vue de l''enseignant disent le meme motif pour chaque seance annulee');

-- ---------------------------------------------------------------------------------------------------------------------
-- E. L'enseignant est en classe (20261226230000) : la presence de la regle du remplacement, jamais une autre.
-- ---------------------------------------------------------------------------------------------------------------------
UPDATE public.app_config SET value = '60'::jsonb WHERE key = 'salle.sorties.delai_secondes';
CREATE FUNCTION pg_temp.salle(p_seance text, p_qui text, p_type text, p_il_y_a interval) RETURNS void
LANGUAGE sql AS $$
  INSERT INTO public.session_events (session_id, profile_id, event_type, server_ts, source)
  VALUES (pg_temp.u(p_seance), pg_temp.u(p_qui), p_type::public.session_event_type,
          pg_catalog.clock_timestamp() - p_il_y_a, 'livekit_webhook') $$;
-- « present venu remplacant », lus par l'eleve ; le tuteur lit la meme chose.
CREATE FUNCTION pg_temp.vu(p_seance text) RETURNS text
LANGUAGE sql AS $$
  SELECT CASE WHEN e = pg_temp.etat('21', 'guardian', p_seance)
              THEN pg_catalog.concat_ws(' ', e ->> 'enseignant_present', e ->> 'enseignant_venu', e ->> 'par_remplacant')
              ELSE 'eleve et tuteur ne lisent pas la meme chose' END
    FROM (SELECT pg_temp.etat('22', 'student', p_seance) AS e) x $$;

SELECT pg_temp.salle('201', '22', 'joined', '6 minutes');
SELECT pg_temp.vrai(pg_temp.vu('201') = 'false false false', 'E. l''eleve seul dans la salle : l''enseignant n''est pas la');
SELECT pg_temp.salle('201', '1', 'joined', '5 minutes');
SELECT pg_temp.vrai(pg_temp.vu('201') = 'true true false', 'E. le titulaire est entre : il est en classe');
SELECT pg_temp.salle('201', '1', 'left', '30 seconds');
SELECT pg_temp.vrai(pg_temp.vu('201') = 'true true false', 'E. sorti depuis moins du delai regle : toujours en classe');
SELECT pg_temp.salle('203', '1', 'joined', '5 minutes');
SELECT pg_temp.salle('203', '1', 'left', '2 minutes');
SELECT pg_temp.vrai(pg_temp.vu('203') = 'false true false', 'E. sorti depuis plus que le delai : absent, mais deja venu');
SELECT pg_temp.salle('202', '1', 'joined', '1 minute');
SELECT pg_temp.vrai(pg_temp.vu('202') = 'true true false',
  'E. il arrive pendant la recherche d''un remplacant : il est en classe');
SELECT pg_temp.salle('207', '1', 'joined', '1 minute');
SELECT pg_temp.vrai(pg_temp.vu('207') = 'false false true',
  'E. remplacant designe : l''entree du titulaire ne compte plus');
SELECT pg_temp.salle('206', '2', 'joined', '1 minute');
SELECT pg_temp.vrai(pg_temp.vu('206') = 'true true true', 'E. le remplacant est entre : il est en classe');
SELECT pg_temp.vrai(
  NOT EXISTS (SELECT 1 FROM pg_catalog.unnest(ARRAY['208','210','214']) x
               WHERE pg_temp.etat('22', 'student', x) ? 'enseignant_present'),
  'E. reportee, annulee, terminee : aucune presence a dire');
SELECT pg_temp.vrai(
  NOT pg_catalog.has_function_privilege('authenticated', 'private.salle_enseignant_vu(uuid)', 'EXECUTE')
  AND NOT pg_catalog.has_function_privilege('anon', 'private.salle_enseignant_vu(uuid)', 'EXECUTE'),
  'E. aucun client n''appelle la lecture interne');

-- ---------------------------------------------------------------------------------------------------------------------
-- D. Regarder n'ecrit rien.
-- ---------------------------------------------------------------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.ecritures() = (SELECT n FROM ecritures_avant),
  'D. aucune notification, aucun remplacement, aucun report ecrit par les lectures');

ROLLBACK;
