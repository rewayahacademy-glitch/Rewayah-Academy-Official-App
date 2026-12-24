-- H19-D (18/12/2026) : les avis et les courriels de la direction disent la verite et ouvrent la bonne page.
--   1. S1-3 « Accepter et placer » : le courriel d'acceptation de ce geste (un seul) dit les classes des eleves
--      places ; le titulaire adulte place ; un eleve laisse sans classe ; une acceptation sans placement inchangee ;
--      le meme geste rejoue n'ajoute rien.
--   2. S2-4 : « Nouvelle demande d'inscription » ouvre la demande elle-meme (/admin/inscriptions/<reference>).
--   3. S2-2 et S2-3 : les avis de remboursement ouvrent la Finance (onglet Paiements) pour la direction, la page des
--      paiements de la famille pour le tuteur ou l'eleve adulte (et plus la recharge) ; le paiement echoue garde la
--      recharge.
--   4. La contrainte des destinations admet les deux pages de la famille, et refuse toujours une page inconnue.
--   5. Droits : la fonction ajoutee n'est executable par personne d'autre que son proprietaire.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Tout est annule a la fin.
-- Un echec leve 'H19-D ROUGE : ...'. Aucun nom reel de personne.
\o /dev/null
BEGIN;
UPDATE public.app_config SET value = 'false'::jsonb WHERE key = 'classes.mixite_enfants';

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN RAISE EXCEPTION 'H19-D ROUGE : %', p_label; END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.u(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT pg_catalog.md5('h19d-' || p_n)::uuid $$;
CREATE FUNCTION pg_temp.k(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$ SELECT pg_catalog.md5('h19d-cle-' || p_n)::uuid $$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := CASE WHEN p_id IS NULL THEN '{}'
                ELSE pg_catalog.json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal2',
                       'app_metadata', pg_catalog.json_build_object('role', p_role))::text END;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
  PERFORM pg_catalog.set_config('test.uid', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('test.jwt', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.en(p_id uuid, p_role text, p_sql text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;
CREATE FUNCTION pg_temp.f(p_sql text, VARIADIC p_args text[]) RETURNS text LANGUAGE plpgsql AS $$
BEGIN RETURN pg_catalog.format(p_sql, VARIADIC p_args); END $$;

-- ------------------------------------------------------------------------------------------------------------
-- Fixtures : la direction a1, un enseignant t1 ; trois classes d'hier : ck (enfants, avec t1, une seance prevue
-- dans deux jours), cs (enfants, sans enseignant), ca (adultes, femmes, avec t1, une seance dans trois jours).
-- ------------------------------------------------------------------------------------------------------------
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS created_at timestamptz;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS updated_at timestamptz;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS instance_id uuid;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS aud varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS role varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS encrypted_password varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS raw_user_meta_data jsonb;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS confirmation_token varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS recovery_token varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change_token_new varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS email_change varchar(255);
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_sso_user boolean NOT NULL DEFAULT false;
ALTER TABLE auth.users ADD COLUMN IF NOT EXISTS is_anonymous boolean NOT NULL DEFAULT false;
DO $conf$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'auth' AND table_name = 'users' AND column_name = 'confirmed_at') THEN
    ALTER TABLE auth.users ADD COLUMN confirmed_at timestamptz GENERATED ALWAYS AS (email_confirmed_at) STORED;
  END IF;
END $conf$;
CREATE TABLE IF NOT EXISTS auth.identities (
  provider_id text NOT NULL, user_id uuid NOT NULL REFERENCES auth.users(id), identity_data jsonb NOT NULL, provider text NOT NULL,
  last_sign_in_at timestamptz, created_at timestamptz, updated_at timestamptz,
  email text GENERATED ALWAYS AS (lower(identity_data ->> 'email')) STORED, id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY);

INSERT INTO auth.users (id, email, created_at) SELECT pg_temp.u(s), 'h19d-' || s || '@test.invalid', now()
  FROM unnest(ARRAY['a1','t1','famA','famB','famC','famD','famE']) AS s;
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'H19D-ADM-0001', 'admin', NULL, 'Direction', 'Essai', 'active', 'male'),
 (pg_temp.u('t1'), 'H19D-ENS-0001', 'teacher', NULL, 'Omar', 'Enseignant', 'provisional_active', 'female');
INSERT INTO public.teacher_profiles (profile_id, languages, weekly_hours_cap, kyc_status, timezone_iana)
VALUES (pg_temp.u('t1'), ARRAY['francais'], 20, 'approved', 'Europe/Paris');
-- Un eleve adulte autonome, titulaire de son propre compte eleve (le cas des « Mes mouvements »).
INSERT INTO auth.users (id, email, created_at) VALUES (pg_temp.u('ad1'), 'h19d-ad1@test.invalid', now());
INSERT INTO public.households (id, timezone) VALUES (pg_temp.u('foyer-ad1'), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender,
                             photo_storage_key)
VALUES (pg_temp.u('ad1'), 'H19D-ADU-0001', 'student', pg_temp.u('foyer-ad1'), 'Adulte', 'Autonome', 'active', 'female',
        'photos/ad1.jpg');
INSERT INTO public.student_profiles (profile_id, student_type, interface_mode, camera_policy)
VALUES (pg_temp.u('ad1'), 'autonomous', 'standard', 'forbidden');

INSERT INTO public.groupes (id, teacher_id, etat, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana,
                            langue_code, genre_public, niveau, created_at) VALUES
 (pg_temp.u('ck'), pg_temp.u('t1'), 'active', 'enfant', 5, 'H19D Al-Fatiha mardi', 2, 18, 'Europe/Paris',
  'francais', 'indetermine', 'debut_lettres', now() - interval '1 day'),
 (pg_temp.u('cs'), NULL, 'en_attente_enseignant', 'enfant', 5, 'H19D Les bases jeudi', 4, 18, 'Europe/Paris',
  'francais', 'indetermine', 'debut_lettres', now() - interval '1 day'),
 (pg_temp.u('ca'), pg_temp.u('t1'), 'active', 'adulte', 5, 'H19D Adultes samedi', 6, 10, 'Europe/Paris',
  'francais', 'femmes', 'debut_lettres', now() - interval '1 day');
-- A 3 h UTC, loin de l'heure des deux classes : l'heure du jour heurtait la seance du samedi quand le controle passait un
-- mercredi entre 8 h et 10 h UTC (23/12/2026).
INSERT INTO public.sessions (id, teacher_id, groupe_id, started_at, ended_at, status) VALUES
 (pg_temp.u('sk'), pg_temp.u('t1'), pg_temp.u('ck'), date_trunc('day', now()) + interval '2 days 3 hours',
  date_trunc('day', now()) + interval '2 days 4 hours', 'planned'),
 (pg_temp.u('sa'), pg_temp.u('t1'), pg_temp.u('ca'), date_trunc('day', now()) + interval '3 days 3 hours',
  date_trunc('day', now()) + interval '3 days 4 hours', 'planned');

-- Les eleves nes de l'acceptation ont une photo (sinon aucun placement ne peut aboutir).
CREATE FUNCTION public.h19d_photo_auto() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.role = 'student' AND NEW.photo_storage_key IS NULL THEN
    NEW.photo_storage_key := 'photos/auto.jpg';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER h19d_photo_auto BEFORE INSERT ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.h19d_photo_auto();

SELECT pg_temp.en(pg_temp.u('famA'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('famille', 'Mariam', 'Essai', 'female', 'Europe/Paris', true,
  '[{"prenom": "Lina", "age": 9, "genre": "female", "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"},
    {"prenom": "Yanis", "age": 10, "genre": "male", "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb))$$);
SELECT pg_temp.en(pg_temp.u('famB'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('famille', 'Salma', 'Simple', 'female', 'Europe/Paris', true,
  '[{"prenom": "Nour", "age": 8, "genre": "female", "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb))$$);
SELECT pg_temp.en(pg_temp.u('famC'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('famille', 'Khadija', 'Une', 'female', 'Europe/Paris', true,
  '[{"prenom": "Samia", "age": 8, "genre": "female", "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb))$$);
SELECT pg_temp.en(pg_temp.u('famD'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('moi', 'Layla', 'Adulte', 'female', 'Europe/Paris', false,
  '[{"est_titulaire": true, "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb))$$);
SELECT pg_temp.en(pg_temp.u('famE'), 'guardian', $$SELECT to_jsonb(public.inscrire_titulaire('famille', 'Hawa', 'Deux', 'female', 'Europe/Paris', true,
  '[{"prenom": "Aya", "age": 9, "genre": "female", "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"},
    {"prenom": "Sara", "age": 11, "genre": "female", "niveau": "debut_lettres", "objectif": "apprendre_a_lire", "moments": ["soir"], "langue": "francais"}]'::jsonb))$$);
SET CONSTRAINTS ALL IMMEDIATE;
SET CONSTRAINTS ALL DEFERRED;

CREATE FUNCTION pg_temp.demande(p_n text) RETURNS public.candidatures LANGUAGE sql STABLE AS $$
  SELECT c FROM public.candidatures c WHERE c.profile_id = pg_temp.u(p_n) $$;
CREATE FUNCTION pg_temp.appr(p_n text, p_prenom text) RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT a.id FROM public.candidature_apprenants a JOIN public.candidatures c ON c.id = a.candidature_id
   WHERE c.profile_id = pg_temp.u(p_n) AND (a.prenom = p_prenom OR (p_prenom IS NULL AND a.est_titulaire)) $$;
-- Le courriel d'acceptation de la demande (toutes les lignes, pour compter qu'il n'y en a qu'une).
CREATE FUNCTION pg_temp.acceptation(p_n text) RETURNS SETOF public.courriels_sortants LANGUAGE sql STABLE AS $$
  SELECT s.* FROM public.courriels_sortants s
   WHERE s.modele = 'admission_acceptee' AND s.destinataire_profil = pg_temp.u(p_n) $$;
CREATE FUNCTION pg_temp.accepter(p_n text, p_lignes jsonb, p_cle text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE d public.candidatures := pg_temp.demande(p_n);
BEGIN
  RETURN pg_temp.en(pg_temp.u('a1'), 'admin', pg_temp.f('SELECT public.accepter_et_placer(%L, %L::int, %L::jsonb, %L, %L)',
    d.id::text, d.version::text, p_lignes::text, 'acceptation et placement', pg_temp.k(p_cle)::text));
END $$;

-- ============================================================================================================
-- 2. S2-4 : « Nouvelle demande d'inscription » ouvre la demande elle-meme.
-- ============================================================================================================
SELECT pg_temp.vrai(
  (SELECT pg_catalog.count(*) FROM public.notifications n
    WHERE n.destinataire = pg_temp.u('a1') AND n.evenement = 'admission_recue') = 5
  AND NOT EXISTS (SELECT 1 FROM public.notifications n
                   WHERE n.destinataire = pg_temp.u('a1') AND n.evenement = 'admission_recue'
                     AND n.destination IS DISTINCT FROM '/admin/inscriptions/' || (SELECT c.reference FROM public.candidatures c
                                                                                   WHERE c.id = (n.params ->> 'candidature_id')::uuid)),
  'S2-4. admission_recue : chaque avis ouvre /admin/inscriptions/<reference> de sa demande');

-- ============================================================================================================
-- 1. S1-3 : Accepter et placer.
-- ============================================================================================================
DO $s13$
DECLARE
  v jsonb;
  s public.courriels_sortants;
  v_lina uuid;
BEGIN
  -- famA : Lina dans ck (avec son enseignant, une seance prevue), Yanis dans cs (sans enseignant).
  v := pg_temp.accepter('famA', pg_catalog.jsonb_build_array(
         pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('famA', 'Lina'), 'classe', pg_temp.u('ck')),
         pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('famA', 'Yanis'), 'classe', pg_temp.u('cs'))), 'a');
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND (v #>> '{params,places}')::int = 2,
    'S1-3 famA : acceptee, deux eleves places (' || coalesce(v::text, 'null') || ')');
  PERFORM pg_temp.vrai((SELECT pg_catalog.count(*) FROM pg_temp.acceptation('famA')) = 1,
    'S1-3 famA : un seul courriel d''acceptation');
  SELECT * INTO s FROM pg_temp.acceptation('famA');
  PERFORM pg_temp.vrai(s.statut = 'en_attente'
    AND s.donnees #>> '{places,0,prenom}' = 'Lina' AND s.donnees #>> '{places,0,classe}' = 'H19D Al-Fatiha mardi'
    AND (s.donnees #>> '{places,0,enseignant}')::boolean AND NOT (s.donnees #>> '{places,0,soi}')::boolean
    AND s.donnees #>> '{places,0,fuseau}' = 'Europe/Paris'
    -- La classe a aussi ses seances du mardi 18 h, creees au placement : selon le jour du controle, l'une d'elles
    -- precede celle que ce scenario pose dans deux jours. La premiere a venir fait foi.
    AND s.donnees #>> '{places,0,prochaine_local}' = pg_catalog.to_char(
          (SELECT pg_catalog.min(x.started_at) FROM public.sessions x
            WHERE x.groupe_id = pg_temp.u('ck') AND x.status = 'planned' AND x.started_at > now())
          AT TIME ZONE 'Europe/Paris', 'YYYY-MM-DD"T"HH24:MI:SS'),
    'S1-3 famA : Lina, sa classe, son enseignant, sa premiere seance a l''heure du foyer (' || (s.donnees -> 'places')::text || ')');
  PERFORM pg_temp.vrai(s.donnees #>> '{places,1,prenom}' = 'Yanis' AND s.donnees #>> '{places,1,classe}' = 'H19D Les bases jeudi'
    AND NOT (s.donnees #>> '{places,1,enseignant}')::boolean
    AND NOT (s.donnees -> 'places' -> 1) ? 'prochaine_local' AND NOT (s.donnees -> 'places' -> 1) ? 'fuseau',
    'S1-3 famA : Yanis, sa classe sans enseignant, aucune seance promise');
  PERFORM pg_temp.vrai((s.donnees ->> 'classes')::int = 2 AND NOT s.donnees ? 'a_placer'
    AND NOT (s.donnees ->> 'a_placer_soi')::boolean AND s.donnees ->> 'destination' = '/tuteur'
    AND s.donnees ? 'reference',
    'S1-3 famA : deux classes, personne a placer, le bouton ouvre l''accueil du tuteur');
  -- La cloche dit la meme chose, au COMMIT (contraintes differees) : Lina dans ck.
  SET CONSTRAINTS ALL IMMEDIATE;
  SELECT a.profil_eleve_id INTO v_lina FROM public.candidature_apprenants a WHERE a.id = pg_temp.appr('famA', 'Lina');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n
                                WHERE n.destinataire = pg_temp.u('famA') AND n.evenement = 'eleve_inscrit'
                                  AND n.destination = '/tuteur/classes/' || pg_temp.u('ck')::text),
    'S1-3 famA : la cloche du tuteur dit l''inscription de Lina dans sa classe et l''ouvre');
  SET CONSTRAINTS ALL DEFERRED;

  -- Le meme geste rejoue (meme cle) : rien de plus, le courriel reste unique.
  v := pg_temp.accepter('famA', '[]'::jsonb, 'a');
  PERFORM pg_temp.vrai((SELECT pg_catalog.count(*) FROM pg_temp.acceptation('famA')) = 1,
    'S1-3 famA : le geste rejoue n''ajoute aucun courriel');

  -- famB : acceptation sans placement : le courriel garde son texte d'avant (aucune cle ajoutee).
  v := pg_temp.accepter('famB', '[]'::jsonb, 'b');
  SELECT * INTO s FROM pg_temp.acceptation('famB');
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND s.id IS NOT NULL AND NOT s.donnees ? 'places' AND NOT s.donnees ? 'destination'
    AND NOT s.donnees ? 'classes' AND NOT s.donnees ? 'a_placer',
    'S1-3 famB : acceptation simple, courriel inchange (' || coalesce(s.donnees::text, 'aucun') || ')');

  -- famC : un seul enfant, place dans une classe avec son enseignant : le bouton ouvre la classe.
  v := pg_temp.accepter('famC', pg_catalog.jsonb_build_array(
         pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('famC', 'Samia'), 'classe', pg_temp.u('ck'))), 'c');
  SELECT * INTO s FROM pg_temp.acceptation('famC');
  PERFORM pg_temp.vrai((SELECT pg_catalog.count(*) FROM pg_temp.acceptation('famC')) = 1
    AND (s.donnees ->> 'classes')::int = 1 AND s.donnees #>> '{places,0,prenom}' = 'Samia'
    AND s.donnees ->> 'destination' = '/tuteur/classes/' || pg_temp.u('ck')::text,
    'S1-3 famC : une classe avec son enseignant, le bouton l''ouvre (' || coalesce(v::text, 'null') || ' ; ' || coalesce(s.donnees::text, 'aucun') || ')');

  -- famD : l'adulte inscrit pour lui-meme, place dans ca.
  v := pg_temp.accepter('famD', pg_catalog.jsonb_build_array(
         pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('famD', NULL), 'classe', pg_temp.u('ca'))), 'd');
  SELECT * INTO s FROM pg_temp.acceptation('famD');
  PERFORM pg_temp.vrai((v ->> 'ok')::boolean AND (v #>> '{params,places}')::int = 1
    AND (s.donnees #>> '{places,0,soi}')::boolean AND NOT (s.donnees -> 'places' -> 0) ? 'prenom'
    AND s.donnees #>> '{places,0,classe}' = 'H19D Adultes samedi' AND s.donnees #> '{places,0}' ? 'prochaine_local'
    AND NOT (s.donnees ->> 'a_placer_soi')::boolean
    -- Le titulaire qui apprend garde son compte de tuteur (private.admission_fiches_auto) : son accueil est /tuteur.
    AND (SELECT p.role::text FROM public.profiles p WHERE p.id = pg_temp.u('famD')) = 'guardian'
    AND s.donnees ->> 'destination' = '/tuteur',
    'S1-3 famD : l''adulte place, « Vous rejoignez », son accueil de tuteur (' || coalesce(v::text, 'null') || ' ; ' || coalesce(s.donnees::text, 'aucun') || ')');

  -- famE : Aya placee, Sara pas encore : elle reste a placer, aucun lien de classe impose.
  v := pg_temp.accepter('famE', pg_catalog.jsonb_build_array(
         pg_catalog.jsonb_build_object('apprenant', pg_temp.appr('famE', 'Aya'), 'classe', pg_temp.u('ck'))), 'e');
  SELECT * INTO s FROM pg_temp.acceptation('famE');
  PERFORM pg_temp.vrai(s.donnees #>> '{places,0,prenom}' = 'Aya' AND s.donnees -> 'a_placer' = '["Sara"]'::jsonb
    AND NOT s.donnees ? 'destination' AND (s.donnees ->> 'classes')::int = 1,
    'S1-3 famE : Aya placee, Sara a placer, le bouton reste « Choisir un horaire » (' || coalesce(s.donnees::text, 'aucun') || ')');

  -- Les classes d'enfants sans mixite : le premier eleve fixe le genre de ck (Lina) ; les suivantes sont des filles.
  -- Une ligne de placement refusee ne compte pas comme une classe.
  PERFORM pg_temp.vrai(private.h19d_admission_placee((pg_temp.demande('famB')).id, 'inconnue', '[]'::jsonb) = 0
    AND private.h19d_admission_placee((pg_temp.demande('famB')).id, pg_temp.k('b')::text,
          '[{"ok": false, "eleve": null, "classe": null, "code": "introuvable"}]'::jsonb) = 0
    AND private.h19d_admission_placee(NULL, NULL, NULL) = 0,
    'S1-3 : sans ligne reussie, sans courriel en attente ou sans demande, rien n''est ecrit');
END
$s13$;

-- ============================================================================================================
-- 3. S2-2 et S2-3 : les remboursements ouvrent la bonne page.
-- ============================================================================================================
SET CONSTRAINTS ALL IMMEDIATE;
DO $rb$
DECLARE
  v_adulte uuid := pg_temp.u('ad1');
  v_foyer_a uuid := (SELECT household_id FROM public.profiles WHERE id = pg_temp.u('famA'));
  v_foyer_d uuid := pg_temp.u('foyer-ad1');
BEGIN
  INSERT INTO public.recharges_recapitulatifs (id, titulaire, household_id, devise, total_mineur, expire_le)
  VALUES (pg_temp.u('recapA'), pg_temp.u('famA'), v_foyer_a, 'USD', 5500, now() + interval '1 hour'),
         (pg_temp.u('recapD'), v_adulte, v_foyer_d, 'USD', 6500, now() + interval '1 hour');
  INSERT INTO public.commandes_recharge (id, reference, recapitulatif_id, titulaire, household_id, cle, devise, total_mineur)
  VALUES (pg_temp.u('cmdA'), 'RCH-H19D-0001', pg_temp.u('recapA'), pg_temp.u('famA'), v_foyer_a, pg_temp.k('cmdA'), 'USD', 5500),
         (pg_temp.u('cmdD'), 'RCH-H19D-0002', pg_temp.u('recapD'), v_adulte, v_foyer_d, pg_temp.k('cmdD'), 'USD', 6500);

  PERFORM private.fac_notifier_remboursement(pg_temp.u('cmdA'), 'remboursement_effectue', '{"montant_mineur": 1000}'::jsonb);
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('famA')
                                  AND n.evenement = 'remboursement_effectue' AND n.destination = '/tuteur/compte/paiements')
    AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'remboursement_effectue'
                       AND n.destination = '/tuteur/foyer/recharge'),
    'S2-3 : le tuteur rembourse ouvre ses paiements, plus la recharge');
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('a1')
                                  AND n.evenement = 'remboursement_effectue' AND n.destination = '/admin/finance/paiements'),
    'S2-2 : la direction ouvre la Finance, onglet Paiements');
  -- Le paiement echoue passe par la meme fonction : la famille garde la recharge (payer de nouveau).
  PERFORM private.fac_notifier_remboursement(pg_temp.u('cmdA'), 'paiement_echoue', '{}'::jsonb);
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('famA')
                                  AND n.evenement = 'paiement_echoue' AND n.destination = '/tuteur/foyer/recharge')
    AND EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('a1')
                  AND n.evenement = 'paiement_echoue' AND n.destination = '/admin/finance/paiements'),
    'S2-3 : un paiement echoue mene toujours la famille a la recharge ; la direction a l''onglet Paiements');

  PERFORM private.fac_notifier_remboursement(pg_temp.u('cmdD'), 'litige_ouvert', '{}'::jsonb);
  PERFORM pg_temp.vrai(EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = v_adulte
                                  AND n.evenement = 'litige_ouvert' AND n.destination = '/eleve/finances/mouvements')
    AND (SELECT pg_catalog.count(*) FROM public.notifications n WHERE n.evenement = 'litige_ouvert'
            AND n.params ->> 'portee' = 'foyer') = 1,
    'S2-3 : l''eleve adulte (compte eleve) ouvre ses mouvements');

  -- La demande de remboursement : l'avis de la direction ouvre Paiements ; le comptable garde sa page.
  INSERT INTO public.remboursements_demandes (id, commande_id, profile_id, montant_propose_mineur, montant_mineur,
                                              devise, detail, cle, demande_par)
  VALUES (pg_temp.u('rb'), pg_temp.u('cmdA'), pg_temp.u('famA'), 1000, 1000, 'USD', '{}', pg_temp.k('rb'), pg_temp.u('a1'));
  UPDATE public.remboursements_demandes SET etat = 'echec' WHERE id = pg_temp.u('rb');
  PERFORM pg_temp.vrai(
    -- S2b (24/12/2026) : l'avis « demande » part quand une famille demande (scenarios_s2b_demande.sql, meme destination).
    NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.evenement = 'remboursement_demande')
    AND EXISTS (SELECT 1 FROM public.notifications n WHERE n.destinataire = pg_temp.u('a1')
                  AND n.evenement = 'remboursement_echec' AND n.destination = '/admin/finance/paiements')
    AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.destination = '/admin/finance'
                       AND n.evenement IN ('remboursement_demande', 'remboursement_echec', 'remboursement_effectue')),
    'S2-2 : remboursement en echec : la direction ouvre Paiements, jamais la Finance vide');
END
$rb$;

-- ============================================================================================================
-- 4. La contrainte des destinations.
-- ============================================================================================================
DO $ck$
BEGIN
  INSERT INTO public.notifications (destinataire, evenement, params, destination)
  VALUES (pg_temp.u('famA'), 'paiement_recu', '{"portee":"foyer"}', '/tuteur/compte/paiements');
  RAISE NOTICE 'OK contrainte : /tuteur/compte/paiements admis';
  BEGIN
    INSERT INTO public.notifications (destinataire, evenement, params, destination)
    VALUES (pg_temp.u('famA'), 'paiement_recu', '{"portee":"foyer"}', '/tuteur/compte/inconnue');
    RAISE EXCEPTION 'H19-D ROUGE : une page inconnue a ete admise';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'OK contrainte : une page inconnue est refusee';
  END;
END
$ck$;
SELECT pg_temp.vrai(pg_get_constraintdef(c.oid) LIKE '%/eleve/finances/mouvements%'
                    AND pg_get_constraintdef(c.oid) LIKE '%/tuteur/compte/paiements%' AND c.convalidated,
  'contrainte : les deux pages de la famille, contrainte validee')
  FROM pg_constraint c WHERE c.conname = 'notifications_destination_check' AND c.conrelid = 'public.notifications'::regclass;

-- ============================================================================================================
-- 5. Droits.
-- ============================================================================================================
SELECT pg_temp.vrai(NOT has_function_privilege(r, 'private.h19d_admission_placee(uuid,text,jsonb)', 'EXECUTE'),
  'droits : ' || r || ' ne peut pas executer private.h19d_admission_placee')
  FROM unnest(ARRAY['anon', 'authenticated', 'service_role']) AS r;
SELECT pg_temp.vrai(NOT has_function_privilege('anon', 'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)', 'EXECUTE')
                    AND has_function_privilege('authenticated', 'public.accepter_et_placer(uuid,integer,jsonb,text,uuid)', 'EXECUTE'),
  'droits : accepter_et_placer garde ses droits (anon non, authenticated oui)');

\o
SELECT 'H19-D : tous les scenarios sont verts' AS resultat;
ROLLBACK;
