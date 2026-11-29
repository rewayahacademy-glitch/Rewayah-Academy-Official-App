-- V0-DIAG-EQUIPE (28/11/2026) : l'invitation d'un collaborateur de la direction (role `associe`), de bout en bout.
-- Migration : 20261210110000_equipe_invitation_associe.sql. Prouve le chemin que prend un invite SANS compte, sur une
-- instance dont les inscriptions sont fermees :
--   i : la direction (aal2) invite, un courriel `invitation_associe` est en file une seule fois, le rejeu n'en ajoute pas ;
--   a : la porte de la fonction Edge (`invitation_compte_autoriser`, service_role seul) autorise le code de CETTE adresse,
--       refuse une autre adresse, un autre code, un autre type, un code revoque, un code echu, une adresse qui a un compte ;
--   m : l'accueil des invites (`mon_invitation_accueil`) rend le role `associe` et le code ;
--   c : la verification et l'inscription creent le profil `associe` sans foyer ; le code ne sert qu'une fois ; l'accueil
--       n'a plus rien a dire ensuite ;
--   l : une adresse dont le compte a ete retire est liberee pour une re-invitation (`invitation_compte_ancien_a_liberer`) ;
--   d : anon et authenticated n'ont aucun droit sur la porte du serveur ni sur la fonction interne.
-- Donnees inventees. Chaque controle leve 'EQUIPE-INVITATION ROUGE : ...' s'il echoue. A rejouer sur une base NEUVE ;
-- le scenario annule tout.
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
    RAISE EXCEPTION 'EQUIPE-INVITATION ROUGE : %', p_label;
  END IF;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.garde(p_nom text, p_valeur jsonb) RETURNS void
LANGUAGE sql AS $$ SELECT pg_catalog.set_config('test.' || p_nom, coalesce(p_valeur::text, 'null'), true); $$;
CREATE FUNCTION pg_temp.lu(p_nom text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT pg_catalog.current_setting('test.' || p_nom)::jsonb; $$;

-- Execute [p_sql] sous un role de base et un jeton donnes ; rend le resultat (jsonb).
CREATE FUNCTION pg_temp.en(p_id uuid, p_role text, p_sql text, p_aal text DEFAULT 'aal2',
                           p_db_role text DEFAULT 'authenticated') RETURNS jsonb
LANGUAGE plpgsql AS $$
DECLARE v jsonb;
BEGIN
  PERFORM pg_temp.qui(p_id, p_role, p_aal);
  EXECUTE pg_catalog.format('SET LOCAL ROLE %I', p_db_role);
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
    RAISE EXCEPTION 'EQUIPE-INVITATION ROUGE : % (aucun refus)', p_label;
  END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'EQUIPE-INVITATION ROUGE : % (code % au lieu de % : %)', p_label, v_code, p_code, v_msg;
  END IF;
  PERFORM pg_catalog.set_config('test.n',
    (coalesce(nullif(pg_catalog.current_setting('test.n', true), ''), '0')::int + 1)::text, true);
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.u(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e91b0000-0000-4000-8000-0000000000' || CASE p_n WHEN 'dir' THEN '01' WHEN 'ens' THEN '02' WHEN 'inv' THEN '11'
    WHEN 'ret' THEN '12' WHEN 'intrus' THEN '13' WHEN 'ancien' THEN '14' END)::uuid $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.vrai(boolean, text), pg_temp.garde(text, jsonb),
  pg_temp.lu(text), pg_temp.en(uuid, text, text, text, text), pg_temp.refus_en(uuid, text, text, text, text, text, text),
  pg_temp.u(text) TO authenticated, anon, service_role;

-- Fixtures : la direction (aal2), un enseignant, une personne dont le compte a ete retire. L'invite (`inv`) n'a PAS de
-- compte au depart : c'est la fonction Edge qui le cree (simule plus bas par un INSERT dans auth.users).
INSERT INTO auth.users (id, email, email_confirmed_at) VALUES
  (pg_temp.u('dir'), 'eqinv-dir@test.invalid', now()), (pg_temp.u('ens'), 'eqinv-ens@test.invalid', now()),
  (pg_temp.u('ancien'), 'ancien@invite.test', now());
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender, deleted_at) VALUES
 (pg_temp.u('dir'), 'E91-ADM-0001', 'admin', NULL, 'Direction', 'Essai', 'active', 'male', NULL),
 (pg_temp.u('ens'), 'E91-ENS-0001', 'teacher', NULL, 'Enseignant', 'Essai', 'pending_kyc', 'male', NULL),
 (pg_temp.u('ancien'), 'E91-ENS-0002', 'teacher', NULL, 'Ancien', 'Retire', 'pending_kyc', 'male', now());

-- ------------------------------------------------------------
-- (i) La direction invite : l'invitation ET le courriel
-- ------------------------------------------------------------
SELECT pg_temp.refus_en(pg_temp.u('ens'), 'teacher',
  $$SELECT public.inviter_associe('collab@invite.test', 'Collab', 'e91b1111-0000-4000-8000-000000000001'::uuid)$$,
  '42501', 'i1 : un enseignant n''invite pas un collaborateur');
SELECT pg_temp.refus_en(pg_temp.u('dir'), 'admin',
  $$SELECT public.inviter_associe('collab@invite.test', 'Collab', 'e91b1111-0000-4000-8000-000000000001'::uuid)$$,
  '42501', 'i2 : la direction sans double verification (aal1) n''invite pas', 'aal1');
SELECT pg_temp.garde('inv', pg_temp.en(pg_temp.u('dir'), 'admin',
  $$SELECT public.inviter_associe('Collab@Invite.test ', ' Un collaborateur ', 'e91b1111-0000-4000-8000-000000000001'::uuid)$$));
SELECT pg_temp.vrai(pg_temp.lu('inv') ->> 'statut' = 'creee'
  AND pg_temp.lu('inv') #>> '{invitation,email}' = 'collab@invite.test'
  AND pg_temp.lu('inv') #>> '{invitation,etat}' = 'active',
  'i3 : la direction en aal2 invite : adresse normalisee, invitation active');
SELECT pg_temp.vrai((pg_temp.lu('inv') -> 'courriel_en_file')::boolean IS TRUE,
  'i4 : la reponse dit que le courriel est en file');
SELECT pg_temp.vrai((SELECT count(*) = 1 FROM public.courriels_sortants c
                      WHERE c.modele = 'invitation_associe' AND c.destinataire_adresse = 'collab@invite.test'
                        AND c.categorie = 'compte'
                        AND c.donnees ->> 'code' = pg_temp.lu('inv') #>> '{invitation,code}'
                        AND c.donnees ? 'expire_le'),
  'i5 : une ligne de courriel invitation_associe en file, pour cette adresse, avec le code et l''echeance');
SELECT pg_temp.garde('inv2', pg_temp.en(pg_temp.u('dir'), 'admin',
  $$SELECT public.inviter_associe('collab@invite.test', 'Un collaborateur', 'e91b1111-0000-4000-8000-000000000001'::uuid)$$));
SELECT pg_temp.en(pg_temp.u('dir'), 'admin',
  $$SELECT public.inviter_associe('collab@invite.test', 'Un collaborateur', 'e91b1111-0000-4000-8000-000000000009'::uuid)$$);
SELECT pg_temp.vrai(pg_temp.lu('inv2') ->> 'rejoue' = 'true'
  AND (SELECT count(*) FROM public.courriels_sortants WHERE modele = 'invitation_associe') = 1
  AND (SELECT count(*) FROM public.invitations_associe WHERE email = 'collab@invite.test') = 1,
  'i6 : le rejeu (meme cle) et une seconde invitation de la meme adresse n''ajoutent ni invitation ni courriel');

-- ------------------------------------------------------------
-- (a) La porte de la fonction Edge (service_role), avant que le compte existe
-- ------------------------------------------------------------
SELECT pg_temp.garde('code', pg_temp.lu('inv') #> '{invitation,code}');
SELECT pg_temp.vrai(
  pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('equipe', %L, 'collab@invite.test')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1', 'service_role') ->> 'autorise' = 'true'
  AND pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('equipe', lower(%L), ' Collab@Invite.test ')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1', 'service_role') ->> 'autorise' = 'true',
  'a1 : le code de l''invitation, avec l''adresse invitee (casse et espaces ignores), est autorise pour le type equipe');
SELECT pg_temp.vrai(
  pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('equipe', %L, 'autre@invite.test')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1', 'service_role') ->> 'autorise' = 'false'
  AND pg_temp.en(NULL, NULL, $$SELECT public.invitation_compte_autoriser('equipe', 'AAAA-BBBB-CCCC', 'collab@invite.test')$$,
    'aal1', 'service_role') ->> 'autorise' = 'false'
  AND pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('foyer', %L, 'collab@invite.test')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1', 'service_role') ->> 'autorise' = 'false'
  AND pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('candidat', %L, 'collab@invite.test')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1', 'service_role') ->> 'autorise' = 'false'
  AND pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('enseignant', %L, 'collab@invite.test')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1', 'service_role') ->> 'autorise' = 'false',
  'a2 : autre adresse, autre code, type foyer, candidat ou enseignant : refus (le code est lie a l''adresse et au type equipe)');
SELECT pg_temp.refus_en(NULL, NULL, $$SELECT public.invitation_compte_autoriser('equipe', 'AAAA-BBBB-CCCC', 'x@y.test')$$,
  '42501', 'a3 : un anonyme n''appelle pas la porte du serveur', 'aal1', 'anon');
SELECT pg_temp.refus_en(pg_temp.u('dir'), 'admin', $$SELECT public.invitation_compte_autoriser('equipe', 'AAAA-BBBB-CCCC', 'x@y.test')$$,
  '42501', 'a4 : meme la direction connectee n''appelle pas la porte du serveur');
SELECT pg_temp.refus_en(pg_temp.u('dir'), 'admin', $$SELECT app_private.enfiler_invitation_associe(gen_random_uuid())$$,
  '42501', 'a5 : la fonction interne du courriel n''est pas appelable par un connecte');

-- Une invitation echue ou revoquee n'autorise rien.
INSERT INTO public.invitations_associe (code, email, nom, cree_par, cle_emission, cree_le, expire_le)
VALUES ('ECHU-ECHU-ECHU', 'echu@invite.test', NULL, pg_temp.u('dir'), 'e91b1111-0000-4000-8000-0000000000a1',
        now() - interval '20 days', now() - interval '6 days');
SELECT pg_temp.vrai(
  pg_temp.en(NULL, NULL, $$SELECT public.invitation_compte_autoriser('equipe', 'ECHU-ECHU-ECHU', 'echu@invite.test')$$,
    'aal1', 'service_role') ->> 'autorise' = 'false',
  'a6 : une invitation echue n''autorise pas la creation du compte');

-- ------------------------------------------------------------
-- (m) Le compte est cree par la fonction Edge (simule) : l'accueil des invites
-- ------------------------------------------------------------
INSERT INTO auth.users (id, email, email_confirmed_at) VALUES (pg_temp.u('inv'), 'collab@invite.test', now());
SELECT pg_temp.vrai(
  pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('equipe', %L, 'collab@invite.test')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1', 'service_role') ->> 'autorise' = 'false',
  'a7 : une adresse qui a deja un compte n''est plus autorisee (rien a creer)');
SELECT pg_temp.garde('accueil', pg_temp.en(pg_temp.u('inv'), NULL, $$SELECT public.mon_invitation_accueil()$$, 'aal1'));
SELECT pg_temp.vrai(pg_temp.lu('accueil') ->> 'etat' = 'invite' AND pg_temp.lu('accueil') ->> 'role' = 'associe'
  AND pg_temp.lu('accueil') -> 'code' = pg_temp.lu('code'),
  'm1 : l''accueil des invites rend le role associe et le code de CETTE adresse');
INSERT INTO auth.users (id, email, email_confirmed_at) VALUES (pg_temp.u('intrus'), 'intrus@invite.test', now());
SELECT pg_temp.vrai(
  pg_temp.en(pg_temp.u('intrus'), NULL, $$SELECT public.mon_invitation_accueil()$$, 'aal1') ->> 'etat' = 'aucune',
  'm2 : une autre adresse ne voit aucune invitation');

-- ------------------------------------------------------------
-- (c) La verification et l'inscription creent le compte associe ; le code ne sert qu'une fois
-- ------------------------------------------------------------
SELECT pg_temp.vrai(
  pg_temp.en(pg_temp.u('inv'), NULL, format($$SELECT public.verifier_invitation_associe(%L)$$, pg_temp.lu('code') #>> '{}'), 'aal1')
    ->> 'resultat' = 'valide'
  AND pg_temp.en(pg_temp.u('intrus'), NULL, format($$SELECT public.verifier_invitation_associe(%L)$$, pg_temp.lu('code') #>> '{}'), 'aal1')
    ->> 'resultat' = 'inconnue',
  'c1 : le code est valide pour l''adresse invitee, inconnu pour une autre session');
SELECT pg_temp.vrai(
  pg_temp.en(pg_temp.u('intrus'), NULL, format($$SELECT public.inscrire_associe_invite(%L, 'Intrus', 'Essai', 'male')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1') ->> 'resultat' = 'inconnue'
  AND NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = pg_temp.u('intrus')),
  'c2 : une autre session ne peut pas consommer le code et n''obtient aucun profil');
SELECT pg_temp.garde('dbg', pg_temp.en(pg_temp.u('inv'), NULL, format($$SELECT public.inscrire_associe_invite(%L, 'Collab', 'Essai', 'female')$$, pg_temp.lu('code') #>> '{}'), 'aal1'));
SELECT pg_temp.vrai(pg_temp.lu('dbg') ->> 'resultat' = 'consommee', 'c3a : resultat consommee : ' || pg_temp.lu('dbg')::text);
SELECT pg_temp.vrai(
  (SELECT role = 'associe' AND household_id IS NULL AND account_status = 'active'
         FROM public.profiles WHERE id = pg_temp.u('inv'))
  AND (SELECT utilisee_par = pg_temp.u('inv') FROM public.invitations_associe WHERE email = 'collab@invite.test'),
  'c3 : l''inscription cree le profil associe, actif, sans foyer, et marque l''invitation utilisee');
SELECT pg_temp.refus_en(pg_temp.u('inv'), 'associe', format($$SELECT public.inscrire_associe_invite(%L, 'Collab', 'Essai', 'female')$$,
  pg_temp.lu('code') #>> '{}'), '42501', 'c5 : une session qui a deja un profil ne peut plus s''inscrire (le code ne sert qu''une fois)', 'aal1');
SELECT pg_temp.vrai(
  pg_temp.en(pg_temp.u('inv'), 'associe', $$SELECT public.mon_invitation_accueil()$$, 'aal1') ->> 'etat' = 'aucune'
  AND pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('equipe', %L, 'collab@invite.test')$$,
    pg_temp.lu('code') #>> '{}'), 'aal1', 'service_role') ->> 'autorise' = 'false',
  'c6 : apres l''inscription, plus d''accueil d''invite et plus d''autorisation');

-- Une invitation revoquee n'autorise plus, n'accueille plus.
SELECT pg_temp.garde('inv_r', pg_temp.en(pg_temp.u('dir'), 'admin',
  $$SELECT public.inviter_associe('retire@invite.test', NULL, 'e91b1111-0000-4000-8000-0000000000b1'::uuid)$$));
SELECT pg_temp.garde('id_r', pg_temp.lu('inv_r') #> '{invitation,id}');
SELECT pg_temp.en(pg_temp.u('dir'), 'admin', format(
  $$SELECT public.revoquer_invitation_associe(%L::uuid, 'essai de revocation', 'e91b1111-0000-4000-8000-0000000000b2'::uuid)$$,
  pg_temp.lu('id_r') #>> '{}'));
SELECT pg_temp.vrai(
  pg_temp.en(NULL, NULL, format($$SELECT public.invitation_compte_autoriser('equipe', %L, 'retire@invite.test')$$,
    pg_temp.lu('inv_r') #>> '{invitation,code}'), 'aal1', 'service_role') ->> 'autorise' = 'false',
  'a8 : une invitation revoquee n''autorise plus la creation du compte');

-- ------------------------------------------------------------
-- (l) Re-invitation d'une adresse dont le compte a ete retire
-- ------------------------------------------------------------
SELECT pg_temp.garde('inv_l', pg_temp.en(pg_temp.u('dir'), 'admin',
  $$SELECT public.inviter_associe('ancien@invite.test', NULL, 'e91b1111-0000-4000-8000-0000000000c1'::uuid)$$));
SELECT pg_temp.vrai(
  pg_temp.lu('inv_l') ->> 'statut' = 'creee',
  'l1 : un compte retire (profil supprime) peut etre invite de nouveau comme associe');
SELECT pg_temp.vrai(
  pg_temp.en(NULL, NULL, format($$SELECT to_jsonb(public.invitation_compte_ancien_a_liberer('equipe', %L, 'ancien@invite.test'))$$,
    pg_temp.lu('inv_l') #>> '{invitation,code}'), 'aal1', 'service_role') = to_jsonb(pg_temp.u('ancien'))
  AND pg_temp.en(NULL, NULL, $$SELECT to_jsonb(public.invitation_compte_ancien_a_liberer('equipe', 'AAAA-BBBB-CCCC', 'ancien@invite.test'))$$,
    'aal1', 'service_role') IS NULL,
  'l2 : avec le bon code, l''ancien compte retire est designe pour etre libere ; avec un faux code, rien');

-- ------------------------------------------------------------
-- (d) Les droits
-- ------------------------------------------------------------
SELECT pg_temp.vrai(
  NOT has_function_privilege('anon', 'public.invitation_compte_autoriser(text,text,text)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'public.invitation_compte_autoriser(text,text,text)', 'EXECUTE')
  AND has_function_privilege('service_role', 'public.invitation_compte_autoriser(text,text,text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'app_private.enfiler_invitation_associe(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('authenticated', 'app_private.enfiler_invitation_associe(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.inviter_associe(text,text,uuid)', 'EXECUTE')
  AND has_function_privilege('authenticated', 'public.inviter_associe(text,text,uuid)', 'EXECUTE'),
  'd1 : droits d''execution : la porte du serveur au service_role seul, la fonction interne a personne, inviter_associe aux connectes (garde interne)');

SELECT pg_temp.vrai(coalesce(nullif(current_setting('test.n', true), ''), '0')::int >= 24,
  'z : au moins 24 controles passes');
ROLLBACK;
