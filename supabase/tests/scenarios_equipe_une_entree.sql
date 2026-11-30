-- EQUIPE-UNE-ENTREE (30/11/2026) : une seule porte pour donner des droits a une personne de l'equipe
-- (migration 20261210199800_equipe_une_entree.sql). Cas couverts :
--  a : une enseignante est invitee avec des capacites ET une mission ; rien n'est accorde avant sa reponse ;
--  b : elle accepte : capacites et mission posees dans la meme transaction, mission_journal et audit ecrits, l'auteur de
--      l'accord est la direction qui a invite ; mes_capacites le dit (missionCandidatures) ; elle entre dans la liste ;
--  c : idempotence (meme cle rejouee : rejoue, rien d'ecrit deux fois ; autre cle : deja_equipe) ;
--  d : une invitee refuse : ni capacite ni mission ;
--  e : invitation "mission seule" (aucune capacite) d'un compte existant, lue par la personne, acceptee ;
--  f : revocation (mission seule, et mission rattachee a une invitation de capacites) : plus rien a accepter ;
--  g : un enseignant porteur de mission lit la liste et le dossier des candidatures de son perimetre, et rien de plus ;
--      un enseignant sans mission est refuse ;
--  h : les gardes (mission reservee au super administrateur, mission archivee, perimetre invalide, liste vide sans
--      mission, genre inconnu, double verification, enseignant sans capacite) ;
--  i : le chemin par adresse : la mission est accordee a la creation du compte ; aucune capacite par defaut si la liste
--      est vide ; l'adresse d'un compte existant bascule ;
--  j : changer_mission (retrait et accord en un geste, idempotent, reserve a la direction en aal2) ;
--  k : la recherche dit "deja dans l'equipe" et "deja invitee" ;
--  l : droits (anon n'a rien, aides privees fermees, table fermee) ;
--  m : mutations : un mutant qui accorde au refus, ou qui ouvre les candidatures sans mission, est detecte ;
--  n : relecture du 30/11 : R7 (l'invitant n'est plus direction : rien n'est accorde en son nom, sur les trois chemins,
--      et la reponse le dit ; a l'acceptation, ni mission ni capacite : l'invitation reste en attente), R4 (une mission non accordable a l'acceptation ne passe jamais a "acceptee" : elle passe a
--      "non_accordee" avec sa raison, lue par la personne et par la page de l'equipe), R10 (une attribution echue mais
--      jamais retiree ne compte pas : la personne est invitable, et l'acceptation accorde la mission).
-- Chaque controle leve 'UNE-ENTREE ROUGE : ...' s'il echoue. A rejouer sur une base NEUVE ; le scenario annule tout.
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
    RAISE EXCEPTION 'UNE-ENTREE ROUGE : %', p_label;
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
    RAISE EXCEPTION 'UNE-ENTREE ROUGE : % (aucun refus)', p_label;
  END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'UNE-ENTREE ROUGE : % (code % au lieu de % : %)', p_label, v_code, p_code, v_msg;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

-- Les personnes (identifiants inventes) : a1 direction (super administrateur, homme) ; s2 associee qui porte
-- `equipe.inviter` (pas super administrateur) ; t1 enseignant (homme), t2 enseignante, t3 enseignant (homme), t4
-- enseignante, t5 enseignant sans genre connu ; c1 comptable (homme), c2 comptable (femme) ; g1 tuteur ; x1 une
-- nouvelle personne (session sans profil) ; k1 a k4 les candidats. Pour la relecture du 30/11 (n) : a3 une autre
-- direction, dont le compte sera ferme ; t6 enseignante, t9 enseignant ; t7 enseignant au compte ouvert a titre
-- provisoire ; t8 enseignant qui porte une attribution echue ; x2 une autre nouvelle personne ; c3 comptable invitee
-- avec des capacites seulement.
CREATE FUNCTION pg_temp.u(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('5e1e0000-0000-4000-8000-0000000000' || CASE p_n
    WHEN 'a1' THEN '01' WHEN 's2' THEN '02' WHEN 't1' THEN '03' WHEN 't2' THEN '04' WHEN 't3' THEN '05'
    WHEN 't4' THEN '06' WHEN 't5' THEN '07' WHEN 'c1' THEN '08' WHEN 'c2' THEN '09' WHEN 'g1' THEN '10'
    WHEN 'x1' THEN '11' WHEN 'a3' THEN '12' WHEN 't6' THEN '13' WHEN 't7' THEN '14' WHEN 't8' THEN '15'
    WHEN 't9' THEN '16' WHEN 'x2' THEN '17' WHEN 'c3' THEN '18'
    WHEN 'k1' THEN '21' WHEN 'k2' THEN '22' WHEN 'k3' THEN '23' WHEN 'k4' THEN '24' END)::uuid $$;
-- Les dossiers de candidature : M1 homme en prequalification, M2 homme en verifications, M3 homme confirme, F1 femme en
-- verifications.
CREATE FUNCTION pg_temp.d(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('5e1ed000-0000-4000-8000-0000000000' || CASE p_n
    WHEN 'M1' THEN '01' WHEN 'M2' THEN '02' WHEN 'M3' THEN '03' WHEN 'F1' THEN '04' END)::uuid $$;
CREATE FUNCTION pg_temp.k(p_n integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('5e1e1111-0000-4000-8000-' || pg_catalog.lpad(p_n::text, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.garde(p_nom text, p_valeur jsonb) RETURNS void
LANGUAGE sql AS $$ SELECT pg_catalog.set_config('test.' || p_nom, coalesce(p_valeur::text, 'null'), true); $$;
CREATE FUNCTION pg_temp.lu(p_nom text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT pg_catalog.current_setting('test.' || p_nom)::jsonb; $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.vrai(boolean, text), pg_temp.en(uuid, text, text, text),
  pg_temp.refus_en(uuid, text, text, text, text, text, text), pg_temp.u(text), pg_temp.d(text), pg_temp.k(integer),
  pg_temp.garde(text, jsonb), pg_temp.lu(text) TO authenticated, anon;

-- La mission demandee par l'ecran, avec l'identifiant de la mission gardee sous [p_nom].
CREATE FUNCTION pg_temp.mission(p_nom text, p_etapes text DEFAULT NULL, p_langues text DEFAULT NULL) RETURNS text
LANGUAGE sql AS $$
  SELECT pg_catalog.quote_literal(pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
    'mission', pg_temp.lu(p_nom) #>> '{}',
    'etapes', CASE WHEN p_etapes IS NULL THEN NULL ELSE p_etapes::jsonb END,
    'langues', CASE WHEN p_langues IS NULL THEN NULL ELSE p_langues::jsonb END))::text) || '::jsonb' $$;
-- Les gestes du lot, sous un compte donne. p_caps et p_mission sont des expressions SQL ('NULL', 'ARRAY[...]').
CREATE FUNCTION pg_temp.inviter(p_qui text, p_role text, p_profil uuid, p_caps text, p_mission text, p_cle integer,
                                p_aal text DEFAULT 'aal2') RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.inviter_collaborateur_inscrit(%L, %s, %s, ''Aide aux candidatures'', %L)',
    p_profil, p_caps, p_mission, pg_temp.k(p_cle)), p_aal) $$;
CREATE FUNCTION pg_temp.inviter_adresse(p_qui text, p_role text, p_courriel text, p_caps text, p_mission text,
                                        p_cle integer) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.inviter_collaborateur(%L, ''Une personne'', %s, %s, ''Aide aux candidatures'', %L)',
    p_courriel, p_caps, p_mission, pg_temp.k(p_cle))) $$;
CREATE FUNCTION pg_temp.repondre(p_qui text, p_role text, p_invitation uuid, p_accepter boolean, p_cle integer)
RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.repondre_invitation_equipe(%L, %L, %L)', p_invitation, p_accepter, pg_temp.k(p_cle)), 'aal1') $$;
CREATE FUNCTION pg_temp.ma_invitation(p_qui text, p_role text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, 'SELECT public.mon_invitation_equipe()', 'aal1') $$;
CREATE FUNCTION pg_temp.mes_capacites(p_qui text, p_role text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, 'SELECT public.mes_capacites()', 'aal1') $$;
GRANT EXECUTE ON FUNCTION pg_temp.mission(text, text, text), pg_temp.inviter(text, text, uuid, text, text, integer, text),
  pg_temp.inviter_adresse(text, text, text, text, text, integer), pg_temp.repondre(text, text, uuid, boolean, integer),
  pg_temp.ma_invitation(text, text), pg_temp.mes_capacites(text, text) TO authenticated, anon;

-- Lectures de controle (postgres) : l'invitation de capacites, la mission proposee, les attributions actives.
CREATE FUNCTION pg_temp.inv(p_profil uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT i.id FROM private.invitations_equipe_compte i WHERE i.profile_id = p_profil
   ORDER BY (i.etat = 'en_attente') DESC, i.cree_le DESC LIMIT 1 $$;
CREATE FUNCTION pg_temp.invm(p_profil uuid) RETURNS uuid LANGUAGE sql AS $$
  SELECT m.id FROM private.invitations_equipe_mission m WHERE m.profile_id = p_profil
   ORDER BY (m.etat = 'en_attente') DESC, m.cree_le DESC LIMIT 1 $$;
CREATE FUNCTION pg_temp.attributions(p_profil uuid) RETURNS bigint LANGUAGE sql AS $$
  SELECT pg_catalog.count(*) FROM private.mission_attributions a WHERE a.profile_id = p_profil AND a.retiree_le IS NULL $$;
CREATE FUNCTION pg_temp.capacites_de(p_qui text, p_role text) RETURNS text[] LANGUAGE plpgsql AS $$
DECLARE v text[];
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p_qui), p_role, 'aal2');
  SELECT coalesce(pg_catalog.array_agg(c.code ORDER BY c.code), ARRAY[]::text[]) INTO v
    FROM private.capacites_catalogue c WHERE private.a_capacite(c.code);
  RETURN v;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.inv(uuid), pg_temp.invm(uuid), pg_temp.attributions(uuid),
  pg_temp.capacites_de(text, text) TO authenticated, anon;

-- ------------------------------------------------------------
-- Fixtures (donnees inventees)
-- ------------------------------------------------------------
INSERT INTO auth.users (id, email) SELECT pg_temp.u(s), 'ue-' || s || '@test.invalid'
  FROM unnest(ARRAY['a1', 's2', 't1', 't2', 't3', 't4', 't5', 'c1', 'c2', 'g1', 'x1', 'k1', 'k2', 'k3', 'k4',
                    'a3', 't6', 't7', 't8', 't9', 'x2', 'c3']) AS s;
INSERT INTO public.households (id, timezone) VALUES ('5e1effff-0000-4000-8000-000000000001', 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'UE-ADM-0001', 'admin', NULL, 'Direction', 'Alpha', 'active', 'male'),
 (pg_temp.u('s2'), 'UE-ASS-0002', 'associe', NULL, 'Associee', 'Deux', 'active', 'female'),
 (pg_temp.u('t1'), 'UE-ENS-0001', 'teacher', NULL, 'Omar', 'Essai', 'pending_kyc', 'male'),
 (pg_temp.u('t2'), 'UE-ENS-0002', 'teacher', NULL, 'Salma', 'Essai', 'pending_kyc', 'female'),
 (pg_temp.u('t3'), 'UE-ENS-0003', 'teacher', NULL, 'Bilal', 'Essai', 'pending_kyc', 'male'),
 (pg_temp.u('t4'), 'UE-ENS-0004', 'teacher', NULL, 'Nour', 'Essai', 'pending_kyc', 'female'),
 (pg_temp.u('t5'), 'UE-ENS-0005', 'teacher', NULL, 'Sans', 'Genre', 'pending_kyc', NULL),
 (pg_temp.u('c1'), 'UE-CPT-0001', 'accountant', NULL, 'Hamid', 'Comptable', 'pending_kyc', 'male'),
 (pg_temp.u('c2'), 'UE-CPT-0002', 'accountant', NULL, 'Lina', 'Comptable', 'pending_kyc', 'female'),
 (pg_temp.u('g1'), 'UE-TUT-0001', 'guardian', '5e1effff-0000-4000-8000-000000000001', 'Tuteur', 'Famille', 'active', 'female'),
 (pg_temp.u('a3'), 'UE-ADM-0003', 'admin', NULL, 'Direction', 'Trois', 'active', 'female'),
 (pg_temp.u('t6'), 'UE-ENS-0006', 'teacher', NULL, 'Hiba', 'Essai', 'pending_kyc', 'female'),
 (pg_temp.u('t7'), 'UE-ENS-0007', 'teacher', NULL, 'Yanis', 'Essai', 'pending_kyc', 'male'),
 (pg_temp.u('t8'), 'UE-ENS-0008', 'teacher', NULL, 'Karim', 'Essai', 'pending_kyc', 'male'),
 (pg_temp.u('t9'), 'UE-ENS-0009', 'teacher', NULL, 'Ilyas', 'Essai', 'pending_kyc', 'male'),
 (pg_temp.u('c3'), 'UE-CPT-0003', 'accountant', NULL, 'Rania', 'Comptable', 'pending_kyc', 'female');
INSERT INTO public.profiles (id, immutable_id, role, first_name, last_name, account_status, gender)
SELECT pg_temp.u(s), 'UE-CAN-' || s, 'teacher', 'Candidat', s, 'pending_kyc',
       CASE WHEN s = 'k4' THEN 'female'::public.gender ELSE 'male'::public.gender END
  FROM unnest(ARRAY['k1', 'k2', 'k3', 'k4']) AS s;
INSERT INTO public.teacher_profiles (profile_id, country, languages, kyc_status)
SELECT pg_temp.u(s), 'SA', ARRAY[]::text[], 'pending' FROM unnest(ARRAY['k1', 'k2', 'k3', 'k4']) AS s
ON CONFLICT (profile_id) DO NOTHING;
-- Un enseignant actif exige un contrat signe : le fixture l'active hors declencheurs.
SET LOCAL session_replication_role = replica;
UPDATE public.profiles SET account_status = 'active'
 WHERE id IN (pg_temp.u('t1'), pg_temp.u('t2'), pg_temp.u('t3'), pg_temp.u('t4'), pg_temp.u('t5'), pg_temp.u('c1'),
              pg_temp.u('c2'), pg_temp.u('t6'), pg_temp.u('t8'), pg_temp.u('t9'), pg_temp.u('c3'));
UPDATE public.profiles SET account_status = 'provisional_active' WHERE id = pg_temp.u('t7');
SET LOCAL session_replication_role = origin;
UPDATE public.households SET primary_guardian_id = pg_temp.u('g1') WHERE id = '5e1effff-0000-4000-8000-000000000001';
INSERT INTO public.candidatures (id, profile_id, type_code, genre, nom_complet, etape, etat, issue, en_pause, source)
SELECT pg_temp.d(n), pg_temp.u(p), 'enseignant', g::public.gender, 'Fixture UE ' || n, e,
       CASE e WHEN 'verifications' THEN 'entretien_a_planifier' ELSE 'en_examen' END, 'en_cours', false, 'lien_public'
  FROM (VALUES ('M1', 'k1', 'male', 'prequalification'), ('M2', 'k2', 'male', 'verifications'),
               ('M3', 'k3', 'male', 'verifications'), ('F1', 'k4', 'female', 'verifications')) v(n, p, g, e);
-- M3 passe en confirmee (l'etape suit son cours normal hors fixture).
SET LOCAL session_replication_role = replica;
UPDATE public.candidatures SET etape = 'confirmee', etat = NULL WHERE id = pg_temp.d('M3');
SET LOCAL session_replication_role = origin;

-- s2 porte `equipe.inviter` (pas super administrateur).
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin',
    pg_catalog.format('SELECT public.donner_capacite(%L, ''equipe.inviter'', ''Pour le scenario'', %L)',
                      pg_temp.u('s2'), pg_temp.k(1))) ->> 'code' = 'fait',
  'fixture : s2 recoit `equipe.inviter`');
-- Deux missions : m1 (lire, admettre en verifications), m2 archivee.
SELECT pg_temp.garde('m1', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
  'SELECT pg_catalog.to_jsonb(public.creer_mission(''Candidatures des hommes'', ARRAY[''lire'',''admettre_verifications''], %L))',
  pg_temp.k(2))));
SELECT pg_temp.garde('m2', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
  'SELECT pg_catalog.to_jsonb(public.creer_mission(''Ancienne mission'', ARRAY[''lire''], %L))', pg_temp.k(3))));
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT pg_catalog.to_jsonb(public.archiver_mission(%L, ''Plus utile'', %L))',
    pg_temp.lu('m2') #>> '{}', pg_temp.k(4))) = 'true'::jsonb,
  'fixture : m1 active, m2 archivee');

-- ------------------------------------------------------------
-- (h) Les gardes
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.inviter('s2', 'associe', pg_temp.u('t1'), 'NULL', pg_temp.mission('m1'), 10) ->> 'code'
    = 'mission_reservee',
  'h1 : une collaboratrice qui porte `equipe.inviter` n''invite pas avec une mission (reservee au super administrateur)');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'NULL', pg_temp.mission('m2'), 11) ->> 'code'
    = 'mission_indisponible',
  'h2 : une mission archivee est refusee');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'NULL', pg_temp.mission('m1', '["nimporte"]'), 12)
    ->> 'code' = 'parametre_invalide'
  AND pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'NULL',
        '''{"mission": "00000000-0000-4000-8000-000000000000", "cote": "male"}''::jsonb', 13) ->> 'code' = 'parametre_invalide',
  'h3 : un perimetre invalide, ou un cote choisi, est refuse');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'ARRAY[]::text[]', 'NULL', 14) ->> 'code'
    = 'parametre_invalide',
  'h4 : une liste de capacites vide sans mission n''invite a rien');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t5'), 'ARRAY[]::text[]', pg_temp.mission('m1'), 15) ->> 'code'
    = 'genre_inconnu',
  'h5 : une mission ne se propose pas a une personne dont le genre est inconnu');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'NULL', pg_temp.mission('m1'), 16, 'aal1') ->> 'code'
    = 'double_verification_requise',
  'h6 : sans double verification, refus');
SELECT pg_temp.refus_en(pg_temp.u('t2'), 'teacher',
  pg_catalog.format('SELECT public.inviter_collaborateur_inscrit(%L, NULL, NULL, ''motif ok'', %L)', pg_temp.u('t1'), pg_temp.k(17)),
  '42501', 'h7 : un enseignant sans capacite n''invite personne');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('g1'), 'NULL', pg_temp.mission('m1'), 18) ->> 'code'
    = 'compte_famille'
  AND pg_temp.inviter('a1', 'admin', pg_temp.u('s2'), 'NULL', pg_temp.mission('m1'), 19) ->> 'code' = 'compte_existant'
  AND pg_temp.inviter('a1', 'admin', pg_temp.u('a1'), 'NULL', pg_temp.mission('m1'), 20) ->> 'code' = 'soi_meme',
  'h8 : un compte de famille, une associee ou soi-meme ne s''invitent pas');
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM private.invitations_equipe_mission) = 0
  AND (SELECT pg_catalog.count(*) FROM private.invitations_equipe_compte) = 0
  AND (SELECT pg_catalog.count(*) FROM private.mission_attributions) = 0,
  'h9 : tous ces refus n''ecrivent rien');

-- ------------------------------------------------------------
-- (a) Capacites ET mission : rien avant la reponse
-- ------------------------------------------------------------
SELECT pg_temp.garde('a1', pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'ARRAY[''inscriptions.voir'']',
  pg_temp.mission('m1', '["verifications"]', '["francais"]'), 30));
SELECT pg_temp.vrai(pg_temp.lu('a1') ->> 'code' = 'fait'
  AND (SELECT pg_catalog.count(*) FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t1')
        AND etat = 'en_attente') = 1
  AND (SELECT m.perimetre FROM private.invitations_equipe_mission m WHERE m.invitation_compte = pg_temp.inv(pg_temp.u('t1')))
      = '{"etapes": ["verifications"], "langues": ["francais"]}'::jsonb,
  'a1 : une invitation de capacites en attente, et sa mission rattachee (langues, etapes, jamais le cote)');
SELECT pg_temp.vrai(pg_temp.attributions(pg_temp.u('t1')) = 0
  AND pg_temp.capacites_de('t1', 'teacher') = ARRAY[]::text[]
  AND pg_temp.mes_capacites('t1', 'teacher') ->> 'missionCandidatures' = 'false',
  'a2 : AVANT la reponse, ni capacite ni mission : l''enseignant n''a rien');
SELECT pg_temp.vrai(pg_temp.ma_invitation('t1', 'teacher') #>> '{mission,nom}' = 'Candidatures des hommes'
  AND pg_temp.ma_invitation('t1', 'teacher') #>> '{mission,etapes,0}' = 'verifications'
  AND pg_temp.ma_invitation('t1', 'teacher') #>> '{capacites,0}' = 'inscriptions.voir',
  'a3 : la personne lit la mission proposee avant d''accepter (nom, etapes) avec ses capacites');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_invitations_comptes_existants()')
    #>> '{0,mission,nom}' = 'Candidatures des hommes',
  'a4 : la direction lit la mission prevue dans la liste des invitations');
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM public.notifications WHERE destinataire = pg_temp.u('t1')
      AND evenement = 'capacites_changees' AND (params ->> 'invitation')::boolean) = 1,
  'a5 : une notification previent l''enseignant');

-- ------------------------------------------------------------
-- (b) Il accepte : capacites et mission dans la meme transaction
-- ------------------------------------------------------------
SELECT pg_temp.garde('b1', pg_temp.repondre('t1', 'teacher', pg_temp.inv(pg_temp.u('t1')), true, 31));
SELECT pg_temp.vrai(pg_temp.lu('b1') ->> 'code' = 'fait'
  AND (pg_temp.lu('b1') #>> '{donnees,mission,accordee}') = 'true'
  AND pg_temp.capacites_de('t1', 'teacher') = ARRAY['inscriptions.voir']
  AND pg_temp.attributions(pg_temp.u('t1')) = 1,
  'b1 : il accepte : la capacite ET la mission sont posees');
SELECT pg_temp.vrai((SELECT a.accorde_par FROM private.mission_attributions a WHERE a.profile_id = pg_temp.u('t1')) = pg_temp.u('a1')
  AND (SELECT a.perimetre FROM private.mission_attributions a WHERE a.profile_id = pg_temp.u('t1'))
      = '{"cote": "male", "etapes": ["verifications"], "langues": ["francais"]}'::jsonb
  AND (SELECT m.etat FROM private.invitations_equipe_mission m WHERE m.invitation_compte = pg_temp.inv(pg_temp.u('t1'))) = 'acceptee'
  AND (SELECT m.attribution_id IS NOT NULL FROM private.invitations_equipe_mission m
        WHERE m.invitation_compte = pg_temp.inv(pg_temp.u('t1'))),
  'b2 : l''attribution est decidee par la direction qui a invite, du cote de la personne (ecrit par le serveur)');
SELECT pg_temp.vrai((SELECT pg_catalog.count(*) FROM private.mission_journal j WHERE j.evenement = 'accord'
        AND j.acteur_id = pg_temp.u('a1') AND j.payload ->> 'profil' = pg_temp.u('t1')::text
        AND j.payload ? 'invitation') = 1
  AND (SELECT pg_catalog.count(*) FROM public.audit_logs l WHERE l.action = 'mission_accordee'
        AND l.payload ->> 'profil' = pg_temp.u('t1')::text) = 1,
  'b3 : mission_journal (accord) et le journal d''audit (mission_accordee), comme accorder_mission');
SELECT pg_temp.vrai(pg_temp.mes_capacites('t1', 'teacher') ->> 'missionCandidatures' = 'true'
  AND pg_temp.mes_capacites('t1', 'teacher') ->> 'role' = 'teacher',
  'b4 : mes_capacites dit a l''application que l''enseignant porte une mission ; son role n''a pas change');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(
      pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_collaborateurs()') -> 'collaborateurs') l
    WHERE l ->> 'id' = pg_temp.u('t1')::text AND l #>> '{missionsNoms,0}' = 'Candidatures des hommes'
      AND (l ->> 'missions')::int = 1),
  'b5 : il entre dans LA liste des collaborateurs, avec le nom de sa mission');

-- ------------------------------------------------------------
-- (c) Idempotence
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.repondre('t1', 'teacher', pg_temp.inv(pg_temp.u('t1')), true, 31) ->> 'rejoue' = 'true'
  AND pg_temp.attributions(pg_temp.u('t1')) = 1
  AND (SELECT pg_catalog.count(*) FROM private.mission_attributions WHERE profile_id = pg_temp.u('t1')) = 1,
  'c1 : la meme reponse rejouee : rejoue, aucune seconde attribution');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'ARRAY[''inscriptions.voir'']',
      pg_temp.mission('m1', '["verifications"]', '["francais"]'), 30) ->> 'rejoue' = 'true'
  AND pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'NULL', pg_temp.mission('m1'), 32) ->> 'code' = 'deja_equipe'
  AND pg_temp.inviter('a1', 'admin', pg_temp.u('t1'), 'ARRAY[''inscriptions.voir'']',
      pg_temp.mission('m1', '["prequalification"]'), 30) ->> 'code' = 'cle_deja_utilisee',
  'c2 : la meme invitation rejouee : rejoue ; une autre cle : deja_equipe ; la meme cle pour autre chose : refus');

-- ------------------------------------------------------------
-- (d) Une invitee refuse : rien n'est accorde
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t2'), 'ARRAY[''inscriptions.voir'']', pg_temp.mission('m1'), 40)
    ->> 'code' = 'fait', 'd1 : une enseignante est invitee (capacite et mission)');
SELECT pg_temp.garde('d2', pg_temp.repondre('t2', 'teacher', pg_temp.inv(pg_temp.u('t2')), false, 41));
SELECT pg_temp.vrai(pg_temp.lu('d2') ->> 'code' = 'fait'
  AND pg_temp.attributions(pg_temp.u('t2')) = 0
  AND pg_temp.capacites_de('t2', 'teacher') = ARRAY[]::text[]
  AND (SELECT m.etat FROM private.invitations_equipe_mission m WHERE m.invitation_compte = pg_temp.inv(pg_temp.u('t2'))) = 'refusee'
  AND pg_temp.mes_capacites('t2', 'teacher') ->> 'missionCandidatures' = 'false',
  'd2 : elle refuse : ni capacite ni mission, la mission rattachee est refusee');

-- ------------------------------------------------------------
-- (e) Mission seule (aucune capacite)
-- ------------------------------------------------------------
SELECT pg_temp.garde('e1', pg_temp.inviter('a1', 'admin', pg_temp.u('t3'), 'ARRAY[]::text[]',
  pg_temp.mission('m1', '["verifications"]'), 50));
SELECT pg_temp.vrai(pg_temp.lu('e1') ->> 'code' = 'fait'
  AND (SELECT pg_catalog.count(*) FROM private.invitations_equipe_compte WHERE profile_id = pg_temp.u('t3')) = 0
  AND (SELECT pg_catalog.count(*) FROM private.invitations_equipe_mission WHERE profile_id = pg_temp.u('t3')
        AND etat = 'en_attente') = 1
  AND pg_temp.attributions(pg_temp.u('t3')) = 0,
  'e1 : une invitation « mission seule » : aucune capacite prevue, rien d''accorde avant la reponse');
SELECT pg_temp.vrai(pg_temp.ma_invitation('t3', 'teacher') ->> 'id' = pg_temp.invm(pg_temp.u('t3'))::text
  AND pg_catalog.jsonb_array_length(pg_temp.ma_invitation('t3', 'teacher') -> 'capacites') = 0
  AND pg_temp.ma_invitation('t3', 'teacher') #>> '{mission,nom}' = 'Candidatures des hommes'
  AND EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(
        pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_invitations_comptes_existants()')) l
      WHERE l ->> 'profil' = pg_temp.u('t3')::text AND l #>> '{mission,nom}' = 'Candidatures des hommes'),
  'e2 : la personne lit son invitation (aucune capacite, la mission) ; la direction la voit dans la liste');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t3'), 'NULL', pg_temp.mission('m1'), 51) ->> 'code' = 'deja_invite'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
        'SELECT public.inviter_collaborateur_inscrit(%L, NULL, ''Ancien chemin'', %L)', pg_temp.u('t3'), pg_temp.k(52)))
      ->> 'code' = 'deja_invite',
  'e3 : une seconde invitation (nouvelle ou ancienne porte) est refusee tant que la premiere attend');
SELECT pg_temp.vrai(pg_temp.repondre('t2', 'teacher', pg_temp.invm(pg_temp.u('t3')), true, 53) ->> 'code' = 'introuvable'
  AND pg_temp.attributions(pg_temp.u('t2')) = 0,
  'e4 : une autre personne n''accepte pas cette invitation');
SELECT pg_temp.garde('e5', pg_temp.repondre('t3', 'teacher', pg_temp.invm(pg_temp.u('t3')), true, 54));
SELECT pg_temp.vrai(pg_temp.lu('e5') ->> 'code' = 'fait'
  AND pg_temp.attributions(pg_temp.u('t3')) = 1
  AND pg_temp.capacites_de('t3', 'teacher') = ARRAY[]::text[]
  AND pg_temp.mes_capacites('t3', 'teacher') ->> 'missionCandidatures' = 'true'
  AND pg_temp.ma_invitation('t3', 'teacher') IS NULL
  AND (SELECT pg_catalog.count(*) FROM public.notifications WHERE destinataire = pg_temp.u('a1')
        AND (params ->> 'invitation_acceptee')::boolean AND (params ->> 'mission')::boolean) = 1,
  'e5 : il accepte : la mission est accordee, aucune capacite ; la direction est prevenue');
SELECT pg_temp.vrai(pg_temp.repondre('t3', 'teacher', pg_temp.invm(pg_temp.u('t3')), true, 54) ->> 'rejoue' = 'true'
  AND pg_temp.repondre('t3', 'teacher', pg_temp.invm(pg_temp.u('t3')), false, 55) ->> 'code' = 'invitation_close'
  AND pg_temp.attributions(pg_temp.u('t3')) = 1,
  'e6 : rejouee : rejoue ; une autre reponse : invitation_close ; une seule attribution');

-- ------------------------------------------------------------
-- (f) Revocation
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t4'), 'ARRAY[]::text[]', pg_temp.mission('m1'), 60) ->> 'code' = 'fait',
  'f1 : t4 est invitee (mission seule)');
SELECT pg_temp.refus_en(pg_temp.u('t2'), 'teacher',
  pg_catalog.format('SELECT public.revoquer_invitation_equipe_compte(%L, ''motif ok'', %L)', pg_temp.invm(pg_temp.u('t4')), pg_temp.k(61)),
  '42501', 'f2 : sans `equipe.inviter`, on ne revoque pas');
SELECT pg_temp.garde('f3', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
  'SELECT public.revoquer_invitation_equipe_compte(%L, ''Changement de plan'', %L)', pg_temp.invm(pg_temp.u('t4')), pg_temp.k(62))));
SELECT pg_temp.vrai(pg_temp.lu('f3') ->> 'code' = 'fait'
  AND (SELECT etat FROM private.invitations_equipe_mission WHERE id = pg_temp.invm(pg_temp.u('t4'))) = 'revoquee'
  AND pg_temp.repondre('t4', 'teacher', pg_temp.invm(pg_temp.u('t4')), true, 63) ->> 'code' = 'invitation_close'
  AND pg_temp.attributions(pg_temp.u('t4')) = 0
  AND pg_temp.ma_invitation('t4', 'teacher') IS NULL,
  'f3 : la direction revoque une invitation « mission seule » : plus rien a accepter, aucune mission');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('c2'), 'ARRAY[''inscriptions.voir'']', pg_temp.mission('m1'), 64)
    ->> 'code' = 'fait', 'f4 : c2 est invitee (capacite et mission)');
SELECT pg_temp.garde('f5', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
  'SELECT public.revoquer_invitation_equipe_compte(%L, ''Changement de plan'', %L)', pg_temp.inv(pg_temp.u('c2')), pg_temp.k(65))));
SELECT pg_temp.garde('f5r', pg_temp.repondre('c2', 'accountant', pg_temp.inv(pg_temp.u('c2')), true, 66));
SELECT pg_temp.vrai(pg_temp.lu('f5') ->> 'code' = 'fait'
  AND (SELECT m.etat FROM private.invitations_equipe_mission m WHERE m.invitation_compte = pg_temp.inv(pg_temp.u('c2'))) = 'revoquee'
  AND pg_temp.lu('f5r') ->> 'code' = 'invitation_close'
  AND pg_temp.attributions(pg_temp.u('c2')) = 0,
  'f5 : revoquer une invitation de capacites revoque sa mission rattachee');

-- ------------------------------------------------------------
-- (g) L'enseignant porteur lit les candidatures de son perimetre, et rien de plus
-- ------------------------------------------------------------
-- t3 : mission m1, cote homme, etape verifications. Attendu : M2 seulement (M1 en prequalification, M3 confirme, F1
-- femme).
SELECT pg_temp.garde('g1', pg_temp.en(pg_temp.u('t3'), 'teacher', $$SELECT public.lister_candidatures('{}'::jsonb, 'recente', 1)$$));
SELECT pg_temp.vrai((SELECT pg_catalog.array_agg(l ->> 'nomComplet' ORDER BY l ->> 'nomComplet')
        FROM pg_catalog.jsonb_array_elements(pg_temp.lu('g1') -> 'lignes') l) = ARRAY['Fixture UE M2']
  AND (pg_temp.lu('g1') ->> 'total')::int = 1,
  'g1 : la liste de l''enseignant porteur ne contient que son perimetre (homme, verifications)');
SELECT pg_temp.vrai(NOT (pg_temp.en(pg_temp.u('t3'), 'teacher', $$SELECT public.lire_candidature(pg_temp.d('M2'))$$) ? 'erreur')
  AND pg_temp.en(pg_temp.u('t3'), 'teacher', $$SELECT public.lire_candidature(pg_temp.d('F1'))$$) ->> 'erreur' = 'hors_portee'
  AND pg_temp.en(pg_temp.u('t3'), 'teacher', $$SELECT public.lire_candidature(pg_temp.d('M1'))$$) ->> 'erreur' = 'hors_portee',
  'g2 : il lit le dossier de son perimetre ; les autres sont hors_portee');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('t3'), 'teacher', 'SELECT public.capacites_candidatures()') ->> 'peutLire' = 'true'
  AND pg_temp.en(pg_temp.u('t3'), 'teacher', 'SELECT public.capacites_candidatures()') ->> 'peutImporter' = 'false'
  AND pg_temp.en(pg_temp.u('t3'), 'teacher', 'SELECT public.capacites_candidatures()') #>> '{gestes,refuser}' = 'false',
  'g3 : ses capacites sur les candidatures sont celles de sa mission, rien d''autre');
SELECT pg_temp.refus_en(pg_temp.u('t3'), 'teacher', 'SELECT public.lister_collaborateurs()', '42501',
  'g4 : la mission n''ouvre pas l''equipe (aucune capacite `equipe.voir`)');
SELECT pg_temp.refus_en(pg_temp.u('t3'), 'teacher', 'SELECT public.lister_missions()', '42501',
  'g5 : la mission n''ouvre pas les missions de la direction');
SELECT pg_temp.refus_en(pg_temp.u('t2'), 'teacher', $$SELECT public.lister_candidatures('{}'::jsonb, 'recente', 1)$$, '42501',
  'g6 : une enseignante sans mission est refusee a la liste des candidatures');
SELECT pg_temp.refus_en(pg_temp.u('t2'), 'teacher', $$SELECT public.lire_candidature(pg_temp.d('F1'))$$, '42501',
  'g7 : une enseignante sans mission est refusee au dossier');

-- ------------------------------------------------------------
-- (i) Le chemin par adresse
-- ------------------------------------------------------------
SELECT pg_temp.garde('i1', pg_temp.inviter_adresse('a1', 'admin', 'ue-x1@test.invalid', 'ARRAY[]::text[]',
  pg_temp.mission('m1', '["prequalification"]'), 70));
SELECT pg_temp.vrai(pg_temp.lu('i1') ->> 'code' = 'fait'
  AND (SELECT c.capacites FROM private.invitations_capacites c
        JOIN public.invitations_associe i ON i.id = c.invitation_id WHERE i.email = 'ue-x1@test.invalid') = ARRAY[]::text[]
  AND (SELECT pg_catalog.count(*) FROM private.invitations_equipe_mission m
        JOIN public.invitations_associe i ON i.id = m.invitation_associe WHERE i.email = 'ue-x1@test.invalid') = 1
  AND EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(
        pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_collaborateurs()') -> 'invitations') l
      WHERE l ->> 'courriel' = 'ue-x1@test.invalid' AND l #>> '{mission,nom}' = 'Candidatures des hommes'
        AND pg_catalog.jsonb_array_length(l -> 'capacitesPrevues') = 0),
  'i1 : une nouvelle personne : invitation par adresse, aucune capacite prevue (liste vide), la mission rattachee lisible');
SELECT pg_temp.garde('i2', pg_temp.en(pg_temp.u('x1'), NULL, pg_catalog.format(
  'SELECT public.inscrire_associe_invite(%L, ''Nouvelle'', ''Personne'', ''male''::public.gender)',
  (SELECT i.code FROM public.invitations_associe i WHERE i.email = 'ue-x1@test.invalid')), 'aal1'));
SELECT pg_temp.vrai(pg_temp.lu('i2') ->> 'resultat' = 'consommee'
  AND pg_temp.attributions(pg_temp.u('x1')) = 1
  AND (SELECT a.perimetre FROM private.mission_attributions a WHERE a.profile_id = pg_temp.u('x1'))
      = '{"cote": "male", "etapes": ["prequalification"]}'::jsonb
  AND pg_temp.capacites_de('x1', 'associe') = ARRAY[]::text[]
  AND (SELECT pg_catalog.count(*) FROM private.ge_journal WHERE code = 'mission_posee' AND cible_id = pg_temp.u('x1')) = 1,
  'i2 : a la creation du compte, la mission est accordee et aucune capacite par defaut n''est donnee');
SELECT pg_temp.garde('i3', pg_temp.inviter_adresse('a1', 'admin', 'UE-T4@test.invalid ', 'ARRAY[]::text[]',
  pg_temp.mission('m1'), 71));
SELECT pg_temp.vrai(pg_temp.lu('i3') ->> 'code' = 'fait' AND (pg_temp.lu('i3') #>> '{donnees,basculee}') = 'true'
  AND (SELECT pg_catalog.count(*) FROM public.invitations_associe WHERE email = 'ue-t4@test.invalid') = 0
  AND pg_temp.ma_invitation('t4', 'teacher') #>> '{mission,nom}' = 'Candidatures des hommes',
  'i3 : l''adresse d''un compte existant bascule vers l''invitation du compte (mission seule)');
SELECT pg_temp.vrai(pg_temp.inviter_adresse('a1', 'admin', 'nouvelle@ue.test', 'ARRAY[]::text[]', 'NULL', 72) ->> 'code'
    = 'parametre_invalide'
  AND pg_temp.inviter_adresse('s2', 'associe', 'autre@ue.test', 'NULL', pg_temp.mission('m1'), 73) ->> 'code'
    = 'mission_reservee',
  'i4 : par adresse aussi : liste vide sans mission refusee, mission reservee au super administrateur');

-- ------------------------------------------------------------
-- (j) changer_mission
-- ------------------------------------------------------------
SELECT pg_temp.garde('j0', pg_catalog.to_jsonb((SELECT a.id FROM private.mission_attributions a
  WHERE a.profile_id = pg_temp.u('t3') AND a.retiree_le IS NULL)));
SELECT pg_temp.garde('j1', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
  'SELECT pg_catalog.to_jsonb(public.changer_mission(%L, NULL, ''{"etapes": ["prequalification", "verifications"]}''::jsonb, ''Plus large'', %L))',
  pg_temp.lu('j0') #>> '{}', pg_temp.k(80))));
SELECT pg_temp.vrai(pg_temp.attributions(pg_temp.u('t3')) = 1
  AND (SELECT a.id::text FROM private.mission_attributions a WHERE a.profile_id = pg_temp.u('t3') AND a.retiree_le IS NULL)
      = pg_temp.lu('j1') #>> '{}'
  AND (SELECT a.retiree_le IS NOT NULL FROM private.mission_attributions a WHERE a.id = (pg_temp.lu('j0') #>> '{}')::uuid)
  AND (SELECT a.perimetre FROM private.mission_attributions a WHERE a.id = (pg_temp.lu('j1') #>> '{}')::uuid)
      = '{"cote": "male", "etapes": ["prequalification", "verifications"]}'::jsonb
  AND (SELECT pg_catalog.count(*) FROM public.audit_logs WHERE action = 'mission_changee') = 1,
  'j1 : le perimetre change en un geste : l''ancienne attribution retiree, la nouvelle active, trace ecrite');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
      'SELECT pg_catalog.to_jsonb(public.changer_mission(%L, NULL, ''{"etapes": ["prequalification", "verifications"]}''::jsonb, ''Plus large'', %L))',
      pg_temp.lu('j0') #>> '{}', pg_temp.k(80))) = pg_temp.lu('j1')
  AND (SELECT pg_catalog.count(*) FROM private.mission_attributions WHERE profile_id = pg_temp.u('t3')) = 2,
  'j2 : rejoue : la meme attribution, rien d''ecrit deux fois');
SELECT pg_temp.vrai((pg_temp.en(pg_temp.u('t3'), 'teacher', $$SELECT public.lister_candidatures('{}'::jsonb, 'recente', 1)$$)
    ->> 'total')::int = 2,
  'j3 : la liste de l''enseignant suit le nouveau perimetre (M1 et M2)');
SELECT pg_temp.refus_en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT public.changer_mission(%L, NULL, ''{}''::jsonb, ''Encore'', %L)', pg_temp.lu('j0') #>> '{}', pg_temp.k(81)),
  '22023', 'j4 : une attribution deja retiree ne se change pas');
SELECT pg_temp.refus_en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT public.changer_mission(%L, NULL, ''{}''::jsonb, ''Encore'', %L)', pg_temp.lu('j1') #>> '{}', pg_temp.k(82)),
  '42501', 'j5 : sans double verification, refus', 'aal1');
SELECT pg_temp.refus_en(pg_temp.u('s2'), 'associe', pg_catalog.format(
    'SELECT public.changer_mission(%L, NULL, ''{}''::jsonb, ''Encore'', %L)', pg_temp.lu('j1') #>> '{}', pg_temp.k(83)),
  '42501', 'j6 : reserve a la direction');

-- ------------------------------------------------------------
-- (k) La recherche
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''UE-ENS-0003'')')
    #>> '{0,raison}' = 'deja_equipe'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''UE-ENS-0004'')') #>> '{0,raison}' = 'deja_invite'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''UE-ENS-0002'')') #>> '{0,invitable}' = 'true',
  'k1 : la recherche dit « deja dans l''equipe » (porteur de mission) et « deja invitee » (mission seule en attente)');

-- ------------------------------------------------------------
-- (n) Relecture du 30/11 : R7, R4, R10
-- ------------------------------------------------------------
-- La raison d'une mission non accordee se lit par to_jsonb(m) : sur la migration d'avant la relecture (sans colonne
-- raison), chaque controle est alors ROUGE par sa valeur, et non en erreur.
-- R7 : a3 (direction) invite par les trois chemins, puis son compte est ferme avant les reponses.
SELECT pg_temp.vrai(pg_temp.inviter('a3', 'admin', pg_temp.u('t6'), 'ARRAY[]::text[]', pg_temp.mission('m1'), 110)
    ->> 'code' = 'fait'
  AND pg_temp.inviter('a3', 'admin', pg_temp.u('t9'), 'ARRAY[''inscriptions.voir'']', pg_temp.mission('m1'), 111)
    ->> 'code' = 'fait'
  AND pg_temp.inviter_adresse('a3', 'admin', 'ue-x2@test.invalid', 'ARRAY[]::text[]', pg_temp.mission('m1'), 112)
    ->> 'code' = 'fait'
  AND pg_temp.inviter('a3', 'admin', pg_temp.u('c3'), 'ARRAY[''inscriptions.voir'']', 'NULL', 121) ->> 'code' = 'fait',
  'n0 : a3 invite t6 (mission seule), t9 (capacite et mission), une nouvelle personne par adresse (mission seule) et c3 (capacite seule)');
SET LOCAL session_replication_role = replica;
UPDATE public.profiles SET account_status = 'disabled' WHERE id = pg_temp.u('a3');
SET LOCAL session_replication_role = origin;
SELECT pg_temp.garde('n1', pg_temp.repondre('t6', 'teacher', pg_temp.invm(pg_temp.u('t6')), true, 113));
SELECT pg_temp.vrai(pg_temp.lu('n1') ->> 'code' = 'mission_non_donnee'
  AND pg_temp.lu('n1') #>> '{params,raison}' = 'invitant_indisponible'
  AND pg_temp.attributions(pg_temp.u('t6')) = 0
  AND (SELECT m.etat FROM private.invitations_equipe_mission m WHERE m.id = pg_temp.invm(pg_temp.u('t6'))) = 'en_attente',
  'n1 (R7) : mission seule, l''invitant n''est plus direction : rien n''est accorde, l''invitation reste en attente, la reponse dit pourquoi');
SELECT pg_temp.garde('n2', pg_temp.repondre('t9', 'teacher', pg_temp.inv(pg_temp.u('t9')), true, 114));
SELECT pg_temp.vrai(pg_temp.lu('n2') ->> 'code' = 'invitation_bloquee'
  AND pg_temp.lu('n2') #>> '{params,raison}' = 'invitant_indisponible'
  AND pg_temp.attributions(pg_temp.u('t9')) = 0
  AND pg_temp.capacites_de('t9', 'teacher') = ARRAY[]::text[]
  AND (SELECT i.etat FROM private.invitations_equipe_compte i WHERE i.id = pg_temp.inv(pg_temp.u('t9'))) = 'en_attente'
  AND (SELECT m.etat FROM private.invitations_equipe_mission m
        WHERE m.invitation_compte = pg_temp.inv(pg_temp.u('t9'))) = 'en_attente',
  'n2 (R7) : capacite et mission, l''invitant n''est plus direction : ni capacite ni mission posees en son nom, l''invitation reste en attente, la reponse dit pourquoi');
SELECT pg_temp.garde('n2c', pg_temp.repondre('c3', 'accountant', pg_temp.inv(pg_temp.u('c3')), true, 122));
SELECT pg_temp.vrai(pg_temp.lu('n2c') ->> 'code' = 'invitation_bloquee'
  AND pg_temp.lu('n2c') #>> '{params,raison}' = 'invitant_indisponible'
  AND pg_temp.capacites_de('c3', 'accountant') = ARRAY[]::text[]
  AND NOT EXISTS (SELECT 1 FROM private.capacites_accordees g WHERE g.profile_id = pg_temp.u('c3'))
  AND (SELECT i.etat FROM private.invitations_equipe_compte i WHERE i.id = pg_temp.inv(pg_temp.u('c3'))) = 'en_attente',
  'n2c (voisin de R7) : capacite seule, l''invitant n''est plus direction : aucune capacite posee en son nom, l''invitation reste en attente, la reponse dit pourquoi');
-- (instructions separees : une lecture dans la meme instruction ne verrait pas l'ecriture de la reponse)
SELECT pg_temp.garde('n2d', pg_temp.repondre('c3', 'accountant', pg_temp.inv(pg_temp.u('c3')), false, 123));
SELECT pg_temp.vrai(pg_temp.lu('n2d') ->> 'code' = 'fait'
  AND (SELECT i.etat FROM private.invitations_equipe_compte i WHERE i.id = pg_temp.inv(pg_temp.u('c3'))) = 'refusee'
  AND pg_temp.capacites_de('c3', 'accountant') = ARRAY[]::text[],
  'n2d : la personne peut encore refuser cette invitation : rien n''est pose');
SELECT pg_temp.garde('n3', pg_temp.en(pg_temp.u('x2'), NULL, pg_catalog.format(
  'SELECT public.inscrire_associe_invite(%L, ''Autre'', ''Personne'', ''female''::public.gender)',
  (SELECT i.code FROM public.invitations_associe i WHERE i.email = 'ue-x2@test.invalid')), 'aal1'));
SELECT pg_temp.vrai(pg_temp.lu('n3') ->> 'resultat' = 'consommee'
  AND pg_temp.attributions(pg_temp.u('x2')) = 0
  AND (SELECT m.etat || ':' || coalesce(pg_catalog.to_jsonb(m) ->> 'raison', '-') FROM private.invitations_equipe_mission m
        JOIN public.invitations_associe i ON i.id = m.invitation_associe WHERE i.email = 'ue-x2@test.invalid')
      = 'non_accordee:invitant_indisponible'
  AND (SELECT pg_catalog.count(*) FROM private.ge_journal WHERE code = 'mission_non_posee'
        AND cible_id = pg_temp.u('x2')) = 1,
  'n3 (R7) : par adresse, l''invitant n''est plus direction : a la creation du compte, aucune mission accordee en son nom');
SELECT pg_temp.vrai(NOT EXISTS (SELECT 1 FROM private.mission_attributions a WHERE a.accorde_par = pg_temp.u('a3')),
  'n3b (R7) : aucune attribution ne porte le nom d''une direction dont le compte est ferme');

-- R4 : t7 (compte ouvert a titre provisoire) accepte une capacite et une mission.
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', pg_temp.u('t7'), 'ARRAY[''inscriptions.voir'']', pg_temp.mission('m1'), 115)
    ->> 'code' = 'fait',
  'n4 : t7 est invite avec une capacite et une mission');
SELECT pg_temp.garde('n5', pg_temp.repondre('t7', 'teacher', pg_temp.inv(pg_temp.u('t7')), true, 116));
SELECT pg_temp.vrai(pg_temp.lu('n5') ->> 'code' = 'fait'
  AND pg_temp.capacites_de('t7', 'teacher') = ARRAY['inscriptions.voir']
  AND pg_temp.attributions(pg_temp.u('t7')) = 0
  AND pg_temp.lu('n5') #>> '{donnees,mission,accordee}' = 'false'
  AND pg_temp.lu('n5') #>> '{donnees,mission,raison}' = 'compte_pas_actif'
  AND pg_temp.lu('n5') #>> '{donnees,mission,nom}' = 'Candidatures des hommes'
  AND (SELECT m.etat || ':' || coalesce(pg_catalog.to_jsonb(m) ->> 'raison', '-') FROM private.invitations_equipe_mission m
        WHERE m.invitation_compte = pg_temp.inv(pg_temp.u('t7'))) = 'non_accordee:compte_pas_actif'
  AND (SELECT m.attribution_id IS NULL FROM private.invitations_equipe_mission m
        WHERE m.invitation_compte = pg_temp.inv(pg_temp.u('t7'))),
  'n5 (R4) : la capacite est posee, la mission ne l''est pas : la ligne passe a non_accordee (jamais acceptee sans attribution), la reponse dit pourquoi');
SELECT pg_temp.vrai(EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(
      pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_collaborateurs()') -> 'collaborateurs') l
    WHERE l ->> 'id' = pg_temp.u('t7')::text AND l #>> '{missionNonDonnee,nom}' = 'Candidatures des hommes'
      AND l #>> '{missionNonDonnee,raison}' = 'compte_pas_actif'),
  'n6 (R4) : la page de l''equipe lit, sur la ligne de la personne, la mission non donnee et pourquoi');
SET LOCAL session_replication_role = replica;
UPDATE public.profiles SET account_status = 'active' WHERE id = pg_temp.u('t7');
SET LOCAL session_replication_role = origin;
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
      'SELECT pg_catalog.to_jsonb(public.accorder_mission(%L, %L, ''{}''::jsonb, NULL, NULL, %L))',
      pg_temp.u('t7'), pg_temp.lu('m1') #>> '{}', pg_temp.k(117))) IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM pg_catalog.jsonb_array_elements(
      pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_collaborateurs()') -> 'collaborateurs') l
    WHERE l ->> 'id' = pg_temp.u('t7')::text AND l -> 'missionNonDonnee' <> 'null'::jsonb),
  'n6b (R4) : une fois la mission donnee depuis sa page, la ligne ne dit plus qu''elle manque');

-- R10 : t8 porte m1 par une attribution echue hier, jamais retiree.
INSERT INTO private.mission_attributions (mission_id, profile_id, accorde_par, debut, fin, perimetre, cle_accord)
VALUES ((pg_temp.lu('m1') #>> '{}')::uuid, pg_temp.u('t8'), pg_temp.u('a1'),
        pg_catalog.now() - pg_catalog.make_interval(days => 10), pg_catalog.now() - pg_catalog.make_interval(days => 1),
        '{"cote": "male"}'::jsonb, pg_temp.k(118));
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.chercher_invitables_equipe(''UE-ENS-0008'')')
    #>> '{0,invitable}' = 'true'
  AND pg_temp.mes_capacites('t8', 'teacher') ->> 'missionCandidatures' = 'false'
  AND pg_temp.inviter('a1', 'admin', pg_temp.u('t8'), 'ARRAY[]::text[]', pg_temp.mission('m1', '["verifications"]'), 119)
    ->> 'code' = 'fait',
  'n7 (R10) : une attribution echue ne compte pas : t8 n''a pas de mission active, il est invitable et invite');
SELECT pg_temp.garde('n8', pg_temp.repondre('t8', 'teacher', pg_temp.invm(pg_temp.u('t8')), true, 120));
SELECT pg_temp.vrai(pg_temp.lu('n8') ->> 'code' = 'fait'
  AND pg_temp.lu('n8') #>> '{donnees,mission,accordee}' = 'true'
  AND pg_temp.attributions(pg_temp.u('t8')) = 1
  AND (SELECT a.fin IS NULL AND a.perimetre = '{"cote": "male", "etapes": ["verifications"]}'::jsonb
         FROM private.mission_attributions a WHERE a.profile_id = pg_temp.u('t8') AND a.retiree_le IS NULL)
  AND pg_temp.mes_capacites('t8', 'teacher') ->> 'missionCandidatures' = 'true'
  AND (SELECT a.retiree_par = pg_temp.u('a1') AND a.cle_retrait = pg_temp.invm(pg_temp.u('t8'))
         FROM private.mission_attributions a WHERE a.cle_accord = pg_temp.k(118))
  AND (SELECT pg_catalog.count(*) FROM private.mission_journal j WHERE j.evenement = 'retrait'
        AND j.payload ->> 'profil' = pg_temp.u('t8')::text AND (j.payload ->> 'echue')::boolean) = 1
  AND (SELECT pg_catalog.count(*) FROM public.audit_logs l WHERE l.action = 'mission_retiree'
        AND l.payload ->> 'profil' = pg_temp.u('t8')::text) = 1,
  'n8 (R10) : il accepte : l''attribution echue est retiree (journal, trace) et la mission est accordee');

-- ------------------------------------------------------------
-- (l) Les droits
-- ------------------------------------------------------------
SELECT pg_temp.refus_en(NULL, NULL,
  pg_catalog.format('SELECT public.inviter_collaborateur_inscrit(%L, NULL, NULL, ''motif ok'', %L)', pg_temp.u('t2'), pg_temp.k(90)),
  '42501', 'l1 : anon n''execute pas la nouvelle porte', 'aal1', 'anon');
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'private' AND p.proname LIKE 'ge_equipe_%'
       AND p.proname IN ('ge_equipe_porte_mission', 'ge_equipe_membre', 'ge_equipe_mission_accorder',
                         'ge_equipe_mission_resoudre', 'ge_equipe_inviter_mission', 'ge_equipe_mission_preparer')
       AND (pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
            OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')))
  AND NOT pg_catalog.has_table_privilege('authenticated', 'private.invitations_equipe_mission', 'SELECT')
  AND NOT pg_catalog.has_function_privilege('anon', 'public.changer_mission(uuid,uuid,jsonb,text,uuid)', 'EXECUTE'),
  'l2 : aides privees et table fermees aux roles de l''API ; anon n''execute pas changer_mission');

-- ------------------------------------------------------------
-- (m) Mutations : le scenario detecte un mutant
-- ------------------------------------------------------------
DO $mutants$
DECLARE
  v_attr bigint;
  v_n bigint;
BEGIN
  -- Mutant 1 : la reponse « refuser » accorde quand meme la mission rattachee.
  BEGIN
    EXECUTE pg_catalog.replace(
      pg_catalog.pg_get_functiondef('private.ge_equipe_mission_resoudre(uuid,uuid,boolean,uuid)'::pg_catalog.regprocedure),
      '  IF p_accepter THEN', '  IF true THEN');
    PERFORM pg_temp.inviter('a1', 'admin', pg_temp.u('c1'), 'ARRAY[''inscriptions.voir'']', pg_temp.mission('m1'), 100);
    PERFORM pg_temp.repondre('c1', 'accountant', pg_temp.inv(pg_temp.u('c1')), false, 101);
    v_attr := pg_temp.attributions(pg_temp.u('c1'));
    RAISE EXCEPTION 'MUTANT-ANNULE' USING ERRCODE = 'P0099';
  EXCEPTION WHEN SQLSTATE 'P0099' THEN NULL;
  END;
  IF v_attr IS DISTINCT FROM 1 THEN
    RAISE EXCEPTION 'UNE-ENTREE ROUGE : m1 : le mutant qui accorde au refus n''a pas ete detecte (% attribution)', v_attr;
  END IF;
  RAISE NOTICE 'OK m1 : le mutant qui accorde au refus est detecte (le controle d2 serait rouge)';

  -- Mutant 2 : la porte des candidatures s'ouvre sans mission (mission_porteuse vraie pour tous).
  BEGIN
    EXECUTE pg_catalog.replace(
      pg_catalog.pg_get_functiondef('private.mission_porteuse()'::pg_catalog.regprocedure),
      'SELECT coalesce(auth.uid() IS NOT NULL', 'SELECT coalesce(true OR auth.uid() IS NOT NULL');
    v_n := (pg_temp.en(pg_temp.u('t2'), 'teacher', $$SELECT public.lister_candidatures('{}'::jsonb, 'recente', 1)$$) ->> 'total')::bigint;
    RAISE EXCEPTION 'MUTANT-ANNULE' USING ERRCODE = 'P0099';
  EXCEPTION WHEN SQLSTATE 'P0099' THEN NULL;
            WHEN OTHERS THEN v_n := -1;
  END;
  IF v_n IS NULL OR v_n = -1 THEN
    RAISE EXCEPTION 'UNE-ENTREE ROUGE : m2 : le mutant qui ouvre les candidatures sans mission n''a pas ete detecte';
  END IF;
  RAISE NOTICE 'OK m2 : le mutant qui ouvre les candidatures sans mission est detecte (le controle g6 serait rouge)';
END
$mutants$;
SELECT pg_temp.vrai(pg_temp.attributions(pg_temp.u('c1')) = 0
  AND pg_catalog.strpos(pg_catalog.pg_get_functiondef('private.ge_equipe_mission_resoudre(uuid,uuid,boolean,uuid)'::pg_catalog.regprocedure),
                        'IF p_accepter THEN') > 0,
  'm3 : les mutants sont annules : la vraie fonction est revenue, rien n''est reste ecrit');

SELECT pg_temp.vrai(true, 'FIN : scenarios EQUIPE-UNE-ENTREE termines');
ROLLBACK;
