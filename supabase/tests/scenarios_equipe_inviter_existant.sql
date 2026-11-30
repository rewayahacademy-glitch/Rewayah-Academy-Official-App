-- V1-EQUIPE-INVITER-EXISTANT (29/11/2026) : inviter dans l'equipe une personne DEJA inscrite
-- (migration 20261210197000_ge_equipe_inviter_existant.sql). Cas couverts :
--  a : un enseignant existant est invite, puis accepte : les capacites sont posees sur SON compte, son role ne change pas ;
--  b : la personne refuse : rien n'est pose ; la direction lit le refus ;
--  c : la direction revoque une invitation en attente : la personne ne peut plus l'accepter ;
--  d : un compte de famille est refuse (compte_famille), par profil et par adresse ;
--  e : l'adresse d'un compte existant bascule vers l'invitation du compte (donnees.basculee) ;
--  f : une nouvelle personne (sans compte) suit son parcours d'avant : invitations_associe, aucune ligne neuve ;
--  g : l'idempotence (meme cle rejouee, autre cle : deja_invite) ;
--  h : sans capacite, refus ; un collaborateur ne donne ni une capacite non delegable ni une capacite qu'il ne porte pas ;
--  i : la recherche (nom, matricule, adresse exacte), aucun compte de famille, aucune adresse rendue ;
--  j : une personne n'accepte que SA propre invitation ; un compte pas encore ouvert est refuse ;
--  k : droits (anon n'a rien, les aides privees ne sont executables par aucun role de l'API).
-- Chaque controle leve 'INVITER-EXISTANT ROUGE : ...' s'il echoue. A rejouer sur une base NEUVE ; le scenario annule tout.
\o /dev/null
BEGIN;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text, p_aal text DEFAULT 'aal2') RETURNS void
LANGUAGE plpgsql AS $$
DECLARE v_jwt text;
BEGIN
  v_jwt := CASE WHEN p_id IS NULL AND p_role IS NULL THEN '{}'
                ELSE pg_catalog.json_build_object(
                       'sub', p_id, 'role', 'authenticated', 'aal', p_aal,
                       'app_metadata', CASE WHEN p_role IS NULL THEN pg_catalog.json_build_object()
                                            ELSE pg_catalog.json_build_object('role', p_role) END)::text END;
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', v_jwt, true);
END $$;

CREATE FUNCTION pg_temp.vrai(p_condition boolean, p_label text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_condition IS NOT TRUE THEN
    RAISE EXCEPTION 'INVITER-EXISTANT ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.en(p_id uuid, p_role text, p_sql text, p_aal text DEFAULT 'aal2') RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role, p_aal);
  EXECUTE 'SET LOCAL ROLE authenticated';
  EXECUTE p_sql INTO v;
  EXECUTE 'RESET ROLE';
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.refus_en(p_id uuid, p_role text, p_sql text, p_code text, p_label text,
                                 p_aal text DEFAULT 'aal2', p_db_role text DEFAULT 'authenticated') RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_passe boolean := false;
  v_code text;
  v_msg text;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role, p_aal);
  BEGIN
    EXECUTE pg_catalog.format('SET LOCAL ROLE %I', p_db_role);
    EXECUTE p_sql;
    v_passe := true;
    EXECUTE 'RESET ROLE';
  EXCEPTION WHEN OTHERS THEN
    v_code := SQLSTATE;
    v_msg := SQLERRM;
  END;
  EXECUTE 'RESET ROLE';
  IF v_passe THEN
    RAISE EXCEPTION 'INVITER-EXISTANT ROUGE : % (aucun refus)', p_label;
  END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'INVITER-EXISTANT ROUGE : % (code % au lieu de % : %)', p_label, v_code, p_code, v_msg;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.u(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e91e0000-0000-4000-8000-0000000000' || CASE p_n
    WHEN 'a1' THEN '01' WHEN 's1' THEN '02' WHEN 's2' THEN '03' WHEN 't1' THEN '04' WHEN 't2' THEN '05'
    WHEN 't3' THEN '06' WHEN 'c1' THEN '07' WHEN 'k1' THEN '08' WHEN 'g1' THEN '09' WHEN 'st1' THEN '10'
    WHEN 'x' THEN '11' END)::uuid $$;
CREATE FUNCTION pg_temp.k(p_n integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e91e1111-0000-4000-8000-' || pg_catalog.lpad(p_n::text, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.h(p_n integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e91effff-0000-4000-8000-' || pg_catalog.lpad(p_n::text, 12, '0'))::uuid $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.vrai(boolean, text), pg_temp.en(uuid, text, text, text),
  pg_temp.refus_en(uuid, text, text, text, text, text, text), pg_temp.u(text), pg_temp.k(integer),
  pg_temp.h(integer) TO authenticated, anon;

-- Les gestes du lot, sous un compte donne.
CREATE FUNCTION pg_temp.inviter_inscrit(p_qui text, p_role text, p_profil uuid, p_caps text, p_cle integer,
                                        p_aal text DEFAULT 'aal2') RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.inviter_collaborateur_inscrit(%L, %s, ''Il aide aux inscriptions'', %L)',
    p_profil, p_caps, pg_temp.k(p_cle)), p_aal) $$;
CREATE FUNCTION pg_temp.inviter_adresse(p_qui text, p_role text, p_courriel text, p_caps text, p_cle integer,
                                        p_aal text DEFAULT 'aal2') RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.inviter_collaborateur(%L, ''Un nom'', %s, ''Il aide aux inscriptions'', %L)',
    p_courriel, p_caps, pg_temp.k(p_cle)), p_aal) $$;
CREATE FUNCTION pg_temp.repondre(p_qui text, p_role text, p_invitation uuid, p_accepter boolean, p_cle integer)
RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.repondre_invitation_equipe(%L, %L, %L)', p_invitation, p_accepter, pg_temp.k(p_cle)), 'aal1') $$;
CREATE FUNCTION pg_temp.donner(p_profil uuid, p_cap text, p_cle integer) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT public.donner_capacite(%L, %L, ''Pour le scenario'', %L)', p_profil, p_cap, pg_temp.k(p_cle))) $$;
GRANT EXECUTE ON FUNCTION pg_temp.inviter_inscrit(text, text, uuid, text, integer, text),
  pg_temp.inviter_adresse(text, text, text, text, integer, text), pg_temp.repondre(text, text, uuid, boolean, integer),
  pg_temp.donner(uuid, text, integer) TO authenticated, anon;

CREATE FUNCTION pg_temp.capacites_de(p_qui text, p_role text) RETURNS text[] LANGUAGE plpgsql AS $$
DECLARE v text[];
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p_qui), p_role, 'aal2');
  SELECT coalesce(pg_catalog.array_agg(c.code ORDER BY c.code), ARRAY[]::text[]) INTO v
    FROM private.capacites_catalogue c WHERE private.a_capacite(c.code);
  RETURN v;
END $$;

CREATE FUNCTION pg_temp.garde(p_nom text, p_valeur jsonb) RETURNS void
LANGUAGE sql AS $$ SELECT pg_catalog.set_config('test.' || p_nom, coalesce(p_valeur::text, 'null'), true); $$;
CREATE FUNCTION pg_temp.lu(p_nom text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT pg_catalog.current_setting('test.' || p_nom)::jsonb; $$;
GRANT EXECUTE ON FUNCTION pg_temp.garde(text, jsonb), pg_temp.lu(text) TO authenticated, anon;

CREATE FUNCTION pg_temp.inv(p_profil uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT i.id FROM private.invitations_equipe_compte i WHERE i.profile_id = p_profil ORDER BY (i.etat = 'en_attente') DESC, i.cree_le DESC LIMIT 1 $$;
GRANT EXECUTE ON FUNCTION pg_temp.inv(uuid) TO authenticated, anon;

-- ------------------------------------------------------------
-- Fixtures (donnees inventees) : a1 direction ; s1 associe sans `equipe.inviter` ; s2 associe qui l'a ;
-- t1, t2, t3 enseignants actifs ; c1 comptable actif ; k1 enseignant dont le compte n'est pas ouvert ;
-- g1 tuteur et st1 son eleve ; x invite sans profil.
-- ------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
  (pg_temp.u('a1'), 'ie-a1@test.invalid'), (pg_temp.u('s1'), 'ie-s1@test.invalid'), (pg_temp.u('s2'), 'ie-s2@test.invalid'),
  (pg_temp.u('t1'), 'ie-t1@test.invalid'), (pg_temp.u('t2'), 'ie-t2@test.invalid'), (pg_temp.u('t3'), 'ie-t3@test.invalid'),
  (pg_temp.u('c1'), 'ie-c1@test.invalid'), (pg_temp.u('k1'), 'ie-k1@test.invalid'), (pg_temp.u('g1'), 'ie-g1@test.invalid'),
  (pg_temp.u('st1'), 'ie-st1@test.invalid');
INSERT INTO public.households (id, timezone) VALUES (pg_temp.h(1), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'IE-ADM-0001', 'admin', NULL, 'Direction', 'Alpha', 'active', 'male'),
 (pg_temp.u('s1'), 'IE-ASS-0001', 'associe', NULL, 'Associe', 'Un', 'active', 'male'),
 (pg_temp.u('s2'), 'IE-ASS-0002', 'associe', NULL, 'Associe', 'Deux', 'active', 'female'),
 (pg_temp.u('t1'), 'IE-ENS-0001', 'teacher', NULL, 'Yasmine', 'Benali', 'pending_kyc', 'female'),
 (pg_temp.u('t2'), 'IE-ENS-0002', 'teacher', NULL, 'Omar', 'Haddad', 'pending_kyc', 'male'),
 (pg_temp.u('t3'), 'IE-ENS-0003', 'teacher', NULL, 'Salma', 'Zaidi', 'pending_kyc', 'female'),
 (pg_temp.u('c1'), 'IE-CPT-0001', 'accountant', NULL, 'Karim', 'Comptable', 'pending_kyc', 'male'),
 (pg_temp.u('k1'), 'IE-ENS-0004', 'teacher', NULL, 'Nadia', 'Candidate', 'pending_kyc', 'female'),
 (pg_temp.u('g1'), 'IE-TUT-0001', 'guardian', pg_temp.h(1), 'Tuteur', 'Famille', 'active', 'female'),
 (pg_temp.u('st1'), 'IE-ELE-0001', 'student', pg_temp.h(1), 'Eleve', 'Famille', 'active', 'male');
INSERT INTO auth.users (id, email) VALUES (pg_temp.u('x'), 'nouveau@invite.test');
-- Un enseignant actif exige un contrat signe : le fixture l'active hors declencheurs (k1 reste a ouvrir).
SET LOCAL session_replication_role = replica;
UPDATE public.profiles SET account_status = 'active'
 WHERE id IN (pg_temp.u('t1'), pg_temp.u('t2'), pg_temp.u('t3'), pg_temp.u('c1'));
SET LOCAL session_replication_role = origin;
UPDATE public.households SET primary_guardian_id = pg_temp.u('g1') WHERE id = pg_temp.h(1);

-- s2 : `equipe.inviter` et `inscriptions.voir` (defaut des associes) ; pas `argent.voir`.
SELECT pg_temp.vrai(pg_temp.donner(pg_temp.u('s2'), 'equipe.inviter', 1) ->> 'code' = 'fait',
  'fixture : s2 recoit `equipe.inviter`');

-- ------------------------------------------------------------
-- (h) Les gardes
-- ------------------------------------------------------------
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe',
  pg_catalog.format('SELECT public.inviter_collaborateur_inscrit(%L, NULL, ''motif ok'', %L)', pg_temp.u('t1'), pg_temp.k(900)),
  '42501', 'h1 : sans `equipe.inviter`, on n''invite pas une personne inscrite');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe', 'SELECT public.chercher_invitables_equipe(''benali'')', '42501',
  'h2 : sans `equipe.inviter`, on ne cherche pas');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe', 'SELECT public.lister_invitations_comptes_existants()', '42501',
  'h3 : sans `equipe.voir`, on ne liste pas');
SELECT pg_temp.refus_en(pg_temp.u('t1'), 'teacher',
  pg_catalog.format('SELECT public.inviter_collaborateur_inscrit(%L, NULL, ''motif ok'', %L)', pg_temp.u('t2'), pg_temp.k(901)),
  '42501', 'h4 : un enseignant sans capacite n''invite personne');
SELECT pg_temp.refus_en(pg_temp.u('g1'), 'guardian',
  pg_catalog.format('SELECT public.repondre_invitation_equipe(%L, true, %L)', pg_temp.k(1), pg_temp.k(902)),
  '42501', 'h5 : un tuteur ne repond a aucune invitation d''equipe');
SELECT pg_temp.refus_en(NULL, NULL, 'SELECT public.mon_invitation_equipe()', '42501',
  'h6 : sans session, aucun droit d''execution', 'aal1', 'anon');
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t1'), 'NULL', 2, 'aal1') ->> 'code'
  = 'double_verification_requise', 'h7 : sans double verification, l''invitation est refusee');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin',
    pg_catalog.format('SELECT public.inviter_collaborateur_inscrit(%L, NULL, ''ab'', %L)', pg_temp.u('t1'), pg_temp.k(3)))
    ->> 'code' = 'motif_requis', 'h8 : le motif (3 a 500 signes) est obligatoire');
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('s2', 'associe', pg_temp.u('t1'), 'ARRAY[''equipe.capacites'']', 4) ->> 'code'
    = 'capacite_non_delegable'
  AND pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t1'), 'ARRAY[''equipe.capacites'']', 5) ->> 'code'
    = 'capacite_non_delegable'
  AND pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t1'), 'ARRAY[''nexiste.pas'']', 6) ->> 'code' = 'capacite_inconnue',
  'h9 : une capacite non delegable est refusee a un collaborateur ET au super administrateur ; une inconnue aussi');
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('s2', 'associe', pg_temp.u('t1'), 'ARRAY[''argent.voir'']', 7) ->> 'code'
    = 'capacite_non_detenue',
  'h10 : un collaborateur ne donne pas une capacite qu''il ne porte pas lui-meme');
SELECT pg_temp.vrai((SELECT count(*) FROM private.invitations_equipe_compte) = 0,
  'h11 : tous ces refus n''ecrivent aucune invitation');

-- ------------------------------------------------------------
-- (d) Un compte de famille
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('g1'), 'NULL', 10) ->> 'code' = 'compte_famille'
  AND pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('st1'), 'NULL', 11) ->> 'code' = 'compte_famille'
  AND pg_temp.inviter_adresse('a1', 'admin', 'ie-g1@test.invalid', 'NULL', 12) ->> 'code' = 'compte_famille',
  'd1 : un tuteur ou un eleve est refuse, par profil et par adresse : il faut une autre adresse');
SELECT pg_temp.vrai(pg_temp.inviter_adresse('a1', 'admin', 'ie-s1@test.invalid', 'NULL', 13) ->> 'code' = 'compte_existant'
  AND pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('s1'), 'NULL', 14) ->> 'code' = 'compte_existant',
  'd2 : une direction ou un associe garde le refus d''avant (compte_existant)');
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('k1'), 'NULL', 15) ->> 'code' = 'compte_pas_actif',
  'd3 : un compte pas encore ouvert est refuse, rien n''est cree');
INSERT INTO public.candidatures (type_code, profile_id, genre, nom_complet, etape, etat, source)
VALUES ('enseignant', pg_temp.u('k1'), 'female', 'Nadia Candidate', 'verifications', 'en_examen', 'lien_public');
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('k1'), 'NULL', 16) ->> 'code' = 'candidat_pas_admis'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Candidate'')') #>> '{0,raison}' = 'candidat_pas_admis'
  AND (SELECT count(*) FROM private.invitations_equipe_compte) = 0,
  'd4 : une candidate dont le dossier est en cours : candidat_pas_admis (invitable des que son compte est ouvert)');

-- ------------------------------------------------------------
-- (a) Un enseignant existant est invite, puis accepte
-- ------------------------------------------------------------
SELECT pg_temp.garde('a1', pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t1'),
    'ARRAY[''inscriptions.voir'',''eleves.voir'',''eleves.voir'',''classes.voir'']', 20));
SELECT pg_temp.vrai(pg_temp.lu('a1') ->> 'code' = 'fait'
  AND (SELECT count(*) FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t1') AND etat = 'en_attente') = 1
  AND (SELECT capacites FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t1'))
      = ARRAY['classes.voir', 'eleves.voir', 'inscriptions.voir'],
  'a1 : la direction en aal2 invite une enseignante deja inscrite : une invitation en attente, capacites rangees sans doublon');
SELECT pg_temp.vrai(pg_temp.capacites_de('t1', 'teacher') = ARRAY[]::text[]
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('t1')) = 0,
  'a2 : AVANT l''acceptation, rien n''est pose : l''enseignante n''a aucune capacite d''equipe');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('t1')
      AND evenement = 'capacites_changees' AND (params ->> 'invitation')::boolean AND destination = '/enseignant/journee') = 1,
  'a3 : une notification previent l''enseignante (vers sa journee)');
SELECT pg_temp.vrai((SELECT count(*) FROM public.invitations_associe) = 0,
  'a4 : aucune invitation par adresse n''est creee pour une personne qui a un compte');
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t1'),
    'ARRAY[''inscriptions.voir'',''eleves.voir'',''eleves.voir'',''classes.voir'']', 20) ->> 'rejoue' = 'true'
  AND pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t1'), 'NULL', 21) ->> 'code' = 'deja_invite'
  AND (SELECT count(*) FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t1')) = 1,
  'g1 : la meme cle rejouee : rejoue ; une autre cle pour la meme personne : deja_invite ; une seule invitation');
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_invitations_comptes_existants()')) = 1
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_invitations_comptes_existants()') #>> '{0,etat}' = 'en_attente'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_invitations_comptes_existants()') #>> '{0,role}' = 'teacher',
  'a5 : la direction voit l''invitation en attente');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('t1'), 'teacher', 'SELECT public.mon_invitation_equipe()', 'aal1') #>> '{capacites,0}' = 'classes.voir'
  AND jsonb_array_length(pg_temp.en(pg_temp.u('t1'), 'teacher', 'SELECT public.mon_invitation_equipe()', 'aal1') -> 'capacites') = 3
  AND pg_temp.en(pg_temp.u('t1'), 'teacher', 'SELECT public.mon_invitation_equipe()', 'aal1') ->> 'invitePar' IS NOT NULL
  AND pg_temp.en(pg_temp.u('t2'), 'teacher', 'SELECT public.mon_invitation_equipe()', 'aal1') IS NULL,
  'a6 : l''enseignante lit SA propre invitation (3 capacites, qui l''invite) ; une autre enseignante n''en lit aucune');

-- Une autre personne n'accepte pas l'invitation de t1.
SELECT pg_temp.vrai(pg_temp.repondre('t2', 'teacher', pg_temp.inv(pg_temp.u('t1')), true, 30) ->> 'code' = 'introuvable'
  AND (SELECT etat FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t1')) = 'en_attente',
  'j1 : une personne n''accepte que SA propre invitation (introuvable pour une autre)');
-- t1 accepte.
SELECT pg_temp.garde('a7', pg_temp.repondre('t1', 'teacher', pg_temp.inv(pg_temp.u('t1')), true, 31));
SELECT pg_temp.vrai(pg_temp.lu('a7') ->> 'code' = 'fait'
  AND (SELECT etat FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t1')) = 'acceptee',
  'a7 : l''enseignante accepte : fait, l''invitation est acceptee');
SELECT pg_temp.vrai(pg_temp.capacites_de('t1', 'teacher') = ARRAY['classes.voir', 'eleves.voir', 'inscriptions.voir']
  AND (SELECT role::text FROM public.profiles WHERE id = pg_temp.u('t1')) = 'teacher'
  AND (SELECT count(*) FROM public.profiles WHERE id = pg_temp.u('t1')) = 1,
  'a8 : APRES l''acceptation, elle a exactement les trois capacites prevues, sur son propre compte ; son role n''a pas change');
SELECT pg_temp.vrai((SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('t1') AND effet = 'accordee'
        AND decide_par = pg_temp.u('a1')) = 3,
  'a9 : trois lignes accordees, decidees par la direction qui a invite (historique lisible)');
SELECT pg_temp.garde('g2', pg_temp.repondre('t1', 'teacher', pg_temp.inv(pg_temp.u('t1')), true, 31));
SELECT pg_temp.vrai(pg_temp.lu('g2') ->> 'rejoue' = 'true'
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('t1')) = 3,
  'g2 : la meme cle rejouee : rejoue, rien n''est pose deux fois');
SELECT pg_temp.vrai(pg_temp.repondre('t1', 'teacher', pg_temp.inv(pg_temp.u('t1')), true, 32) ->> 'code' = 'invitation_close'
  AND pg_temp.repondre('t1', 'teacher', pg_temp.inv(pg_temp.u('t1')), false, 33) ->> 'code' = 'invitation_close',
  'a10 : une invitation deja acceptee ne se rejoue pas avec une autre cle (invitation_close)');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('t1'), 'teacher', 'SELECT public.mon_invitation_equipe()', 'aal1') IS NULL,
  'a11 : plus aucune invitation en attente pour elle');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('a1')
      AND evenement = 'capacites_changees' AND (params ->> 'invitation_acceptee')::boolean
      AND destination = '/admin/equipe/collaborateurs/' || pg_temp.u('t1')::text) = 1,
  'a12 : la direction est prevenue de l''acceptation');
SELECT pg_temp.vrai((SELECT count(*) FROM private.ge_journal WHERE geste = 'inviter_collaborateur_inscrit' AND issue = 'fait') = 1
  AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'repondre_invitation_equipe' AND issue = 'fait'
         AND acteur_id = pg_temp.u('t1')) = 1
  AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'inviter_collaborateur_inscrit' AND issue = 'refuse') >= 5,
  'a13 : chaque geste est journalise (invitation, reponse, refus nommes)');
-- Elle porte maintenant `equipe.voir` ? Non : seulement ce qui a ete prevu.
SELECT pg_temp.refus_en(pg_temp.u('t1'), 'teacher', 'SELECT public.lister_invitations_comptes_existants()', '42501',
  'a14 : elle n''a que les trois capacites prevues : `equipe.voir` lui reste refuse');

-- ------------------------------------------------------------
-- (b) La personne refuse
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t2'), 'ARRAY[''inscriptions.voir'']', 40) ->> 'code' = 'fait',
  'b1 : une seconde enseignante est invitee');
SELECT pg_temp.garde('b2', pg_temp.repondre('t2', 'teacher', pg_temp.inv(pg_temp.u('t2')), false, 41));
SELECT pg_temp.vrai(pg_temp.lu('b2') ->> 'code' = 'fait'
  AND (SELECT etat FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t2')) = 'refusee'
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('t2')) = 0
  AND pg_temp.capacites_de('t2', 'teacher') = ARRAY[]::text[],
  'b2 : elle refuse : rien n''est pose, aucune capacite');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_invitations_comptes_existants()') #>> '{0,etat}' = 'refusee'
  AND (SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('a1')
        AND (params ->> 'invitation_refusee')::boolean) = 1,
  'b3 : la direction lit le refus (liste et notification)');
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t2'), 'ARRAY[''inscriptions.voir'']', 42) ->> 'code' = 'fait',
  'b4 : apres un refus, la direction peut inviter de nouveau (une nouvelle invitation)');

-- ------------------------------------------------------------
-- (c) La direction revoque
-- ------------------------------------------------------------
SELECT pg_temp.garde('c1', pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('c1'), 'NULL', 50));
SELECT pg_temp.vrai(pg_temp.lu('c1') ->> 'code' = 'fait'
  AND pg_temp.en(pg_temp.u('c1'), 'accountant', 'SELECT public.mon_invitation_equipe()', 'aal1') IS NOT NULL,
  'c1 : un comptable existant est invite avec les valeurs par defaut ; il lit son invitation');
SELECT pg_temp.vrai((SELECT cardinality(capacites) FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('c1')) > 0
  AND (SELECT capacites FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('c1'))
      <@ (SELECT pg_catalog.array_agg(code) FROM private.capacites_catalogue WHERE defaut_collaborateur AND delegable),
  'c2 : « les valeurs par defaut » ne portent que des capacites par defaut et delegables');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe',
  pg_catalog.format('SELECT public.revoquer_invitation_equipe_compte(%L, ''motif ok'', %L)', pg_temp.inv(pg_temp.u('c1')), pg_temp.k(51)),
  '42501', 'c3 : sans `equipe.inviter`, on ne revoque pas');
SELECT pg_temp.garde('c4', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
      'SELECT public.revoquer_invitation_equipe_compte(%L, ''Changement de plan'', %L)', pg_temp.inv(pg_temp.u('c1')), pg_temp.k(52))));
SELECT pg_temp.vrai(pg_temp.lu('c4') ->> 'code' = 'fait'
  AND (SELECT etat FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('c1')) = 'revoquee',
  'c4 : la direction revoque l''invitation en attente');
SELECT pg_temp.garde('c5', pg_temp.repondre('c1', 'accountant', pg_temp.inv(pg_temp.u('c1')), true, 53));
SELECT pg_temp.vrai(pg_temp.lu('c5') ->> 'code' = 'invitation_close'
  AND pg_temp.capacites_de('c1', 'accountant') = ARRAY[]::text[]
  AND pg_temp.en(pg_temp.u('c1'), 'accountant', 'SELECT public.mon_invitation_equipe()', 'aal1') IS NULL,
  'c5 : la personne ne peut plus accepter une invitation revoquee : aucune capacite');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
      'SELECT public.revoquer_invitation_equipe_compte(%L, ''Encore'', %L)', pg_temp.inv(pg_temp.u('c1')), pg_temp.k(54)))
      ->> 'code' = 'invitation_close',
  'c6 : revoquer deux fois : invitation_close');

-- ------------------------------------------------------------
-- (e) L'adresse d'un compte existant bascule vers l'invitation du compte
-- ------------------------------------------------------------
SELECT pg_temp.garde('e1', pg_temp.inviter_adresse('a1', 'admin', 'IE-T3@test.invalid ', 'ARRAY[''eleves.voir'']', 60));
SELECT pg_temp.garde('e1b', pg_temp.inviter_adresse('a1', 'admin', 'IE-T3@test.invalid ', 'ARRAY[''eleves.voir'']', 60));
SELECT pg_temp.vrai(pg_temp.lu('e1') ->> 'code' = 'fait' AND pg_temp.lu('e1b') ->> 'rejoue' = 'true'
  AND (pg_temp.lu('e1') #>> '{donnees,basculee}') = 'true'
  AND (SELECT count(*) FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t3') AND etat = 'en_attente') = 1
  AND (SELECT count(*) FROM public.invitations_associe) = 0,
  'e1 : l''adresse (casse et espace compris) d''un compte existant bascule vers l''invitation du compte, sans refus ni invitation par adresse');
SELECT pg_temp.vrai(pg_temp.inviter_adresse('a1', 'admin', 'ie-t3@test.invalid', 'NULL', 61) ->> 'code' = 'deja_invite',
  'e2 : la meme personne par son adresse, avec une autre cle : deja_invite');
SELECT pg_temp.garde('e3', pg_temp.repondre('t3', 'teacher', pg_temp.inv(pg_temp.u('t3')), true, 62));
SELECT pg_temp.vrai(pg_temp.lu('e3') ->> 'code' = 'fait'
  AND pg_temp.capacites_de('t3', 'teacher') = ARRAY['eleves.voir'],
  'e3 : la personne basculee accepte : exactement la capacite prevue');

-- ------------------------------------------------------------
-- (f) Une nouvelle personne : le parcours d'avant, inchange
-- ------------------------------------------------------------
SELECT pg_temp.garde('f1', pg_temp.inviter_adresse('a1', 'admin', 'nouvelle@personne.test', 'ARRAY[''inscriptions.voir'']', 70));
SELECT pg_temp.vrai(pg_temp.lu('f1') ->> 'code' = 'fait'
  AND (pg_temp.lu('f1') #>> '{donnees,courrielEnFile}') = 'true'
  AND (pg_temp.lu('f1') #>> '{donnees,basculee}') IS NULL
  AND (SELECT count(*) FROM public.invitations_associe WHERE email = 'nouvelle@personne.test') = 1
  AND (SELECT count(*) FROM private.invitations_capacites) = 1
  AND (SELECT count(*) FROM private.invitations_equipe_compte) = 5,
  'f1 : une adresse sans compte : invitation par adresse (courriel en file), aucune ligne neuve dans la table des comptes existants');
SELECT pg_temp.vrai(pg_temp.inviter_adresse('a1', 'admin', 'pas-une-adresse', 'NULL', 71) ->> 'code' = 'courriel_invalide'
  AND pg_temp.inviter_adresse('a1', 'admin', 'nouvelle@personne.test', 'NULL', 72) ->> 'code' = 'deja_invite',
  'f2 : adresse illisible : courriel_invalide ; adresse deja invitee : deja_invite (comme avant)');

-- ------------------------------------------------------------
-- (h bis) Un collaborateur qui porte `equipe.inviter`
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.inviter_inscrit('s2', 'associe', pg_temp.u('t2'), 'ARRAY[''inscriptions.voir'']', 80) ->> 'code' = 'deja_invite',
  'h12 : s2 voit les memes regles que la direction (t2 a deja une invitation en attente)');
SELECT pg_temp.vrai(pg_temp.repondre('t2', 'teacher', pg_temp.inv(pg_temp.u('t2')), false, 81) ->> 'code' = 'fait',
  'h13 : t2 refuse de nouveau');
SELECT pg_temp.garde('h14', pg_temp.inviter_inscrit('s2', 'associe', pg_temp.u('t2'), 'ARRAY[''inscriptions.voir'']', 82));
SELECT pg_temp.vrai(pg_temp.lu('h14') ->> 'code' = 'fait'
  AND (SELECT decide_par FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t2') AND etat = 'en_attente')
      = pg_temp.u('s2'),
  'h14 : un collaborateur qui porte `equipe.inviter` et la capacite invite aussi, sous son propre nom');

-- ------------------------------------------------------------
-- (i) La recherche
-- ------------------------------------------------------------
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''benali'')')) = 1
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Yasmine Ben'')') #>> '{0,id}' = pg_temp.u('t1')::text
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''IE-ENS-0001'')') #>> '{0,matricule}' = 'IE-ENS-0001'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''ie-t1@test.invalid'')') #>> '{0,id}' = pg_temp.u('t1')::text,
  'i1 : on trouve une personne par son nom, son matricule ou son adresse exacte');
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''ie-t1@test'')')) = 0
  AND jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''%%'')')) = 0
  AND jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''b'')')) = 0,
  'i2 : une adresse partielle, un joker ou un seul signe ne trouvent rien (aucune moisson)');
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Famille'')')) = 0
  AND jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Associe'')')) = 0,
  'i3 : un tuteur, un eleve ou un associe n''apparait jamais dans la recherche');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Candidate'')') #>> '{0,invitable}' = 'false'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Candidate'')') #>> '{0,raison}' = 'candidat_pas_admis'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Karim'')') #>> '{0,invitable}' = 'true'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Karim'')') #>> '{0,role}' = 'accountant',
  'i4 : une personne dont le compte n''est pas ouvert est montree avec sa raison, un comptable est invitable');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Omar'')') #>> '{0,raison}' = 'deja_invite'
  AND NOT (pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''Omar'')') -> 0) ? 'courriel',
  'i5 : une invitation en attente est dite, et aucune adresse n''est rendue');

-- ------------------------------------------------------------
-- (j) Une invitation expiree
-- ------------------------------------------------------------
UPDATE private.invitations_equipe_compte SET expire_le = pg_catalog.now() - interval '1 minute', cree_le = pg_catalog.now() - interval '15 days'
 WHERE profile_id = pg_temp.u('t2') AND etat = 'en_attente';
SELECT pg_temp.garde('j2', pg_temp.repondre('t2', 'teacher', pg_temp.inv(pg_temp.u('t2')), true, 90));
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('t2'), 'teacher', 'SELECT public.mon_invitation_equipe()', 'aal1') IS NULL
  AND pg_temp.lu('j2') ->> 'code' = 'invitation_expiree'
  AND pg_temp.capacites_de('t2', 'teacher') = ARRAY[]::text[],
  'j2 : une invitation expiree ne se voit plus et ne s''accepte pas');
SELECT pg_temp.garde('j3', pg_temp.inviter_inscrit('a1', 'admin', pg_temp.u('t2'), 'ARRAY[''inscriptions.voir'']', 91));
SELECT pg_temp.vrai(pg_temp.lu('j3') ->> 'code' = 'fait'
  AND (SELECT count(*) FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t2') AND etat = 'en_attente') = 1
  AND (SELECT count(*) FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t2') AND etat = 'expiree') = 1,
  'j3 : apres expiration, une nouvelle invitation est possible, l''ancienne est marquee expiree');

-- ------------------------------------------------------------
-- (k) Les droits
-- ------------------------------------------------------------
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE ((n.nspname = 'public' AND p.proname IN ('chercher_invitables_equipe', 'lister_invitations_comptes_existants',
              'inviter_collaborateur_inscrit', 'revoquer_invitation_equipe_compte', 'mon_invitation_equipe',
              'repondre_invitation_equipe'))
         OR (n.nspname = 'private' AND p.proname IN ('ge_equipe_profil_par_courriel', 'ge_equipe_ouvrir_soi',
              'ge_equipe_inviter_compte')))
       AND (pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')
         OR pg_catalog.has_function_privilege('service_role', p.oid, 'EXECUTE')
         OR pg_catalog.has_function_privilege('agent_ro', p.oid, 'EXECUTE')
         OR (n.nspname = 'private' AND pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')))),
  'k1 : anon, service_role et agent_ro n''executent rien ; les aides privees ne sont executables par aucun role de l''API');
SELECT pg_temp.vrai(NOT pg_catalog.has_table_privilege('authenticated', 'private.invitations_equipe_compte', 'SELECT')
  AND NOT pg_catalog.has_table_privilege('anon', 'private.invitations_equipe_compte', 'SELECT'),
  'k2 : la table des invitations n''est lisible par aucun role de l''API');
-- EQUIPE-UNE-ENTREE (30/11/2026) : deux signatures portent le meme nom (la nouvelle porte une mission) : les noms se
-- comptent une fois.
SELECT pg_temp.vrai((SELECT pg_catalog.array_agg(DISTINCT p.proname::text ORDER BY p.proname::text) FROM pg_catalog.pg_proc p
      WHERE p.proname IN ('inviter_collaborateur_inscrit', 'revoquer_invitation_equipe_compte', 'repondre_invitation_equipe',
                          'inviter_collaborateur') AND p.provolatile = 'v'
        AND p.pronamespace = 'public'::pg_catalog.regnamespace)
    = ARRAY['inviter_collaborateur', 'inviter_collaborateur_inscrit', 'repondre_invitation_equipe', 'revoquer_invitation_equipe_compte'],
  'k3 : les gestes qui ecrivent sont VOLATILE (jamais STABLE : PostgREST les refuserait en lecture seule)');

SELECT pg_temp.vrai(true, 'FIN : scenarios V1-EQUIPE-INVITER-EXISTANT termines');
ROLLBACK;
