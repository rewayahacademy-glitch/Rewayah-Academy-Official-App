-- V1-S-EQUIPE (29/11/2026) : les capacites des collaborateurs, l'attribution des dossiers et le routage des alertes
-- (migrations 20261210116000, 20261210117000, 20261210118000 ; CONTRAT-V1 3.5). Cas couverts :
--  g : les gardes (un tuteur, un eleve, un anonyme n'entrent nulle part ; un collaborateur sans `equipe.voir` non plus) ;
--  c : donner, retirer, regler (double verification, soi-meme, collaborateur invalide, capacite inconnue, non
--      delegable, indisponible, deja fait, motif, cle rejouee, cle detournee, notification, tout-ou-rien) ;
--  i : l'invitation d'un collaborateur, ses capacites prevues posees a l'inscription, et la preuve qu'il ne peut
--      RIEN de plus (ensemble exact des capacites effectives) ;
--  s : le super administrateur garde tout (42 capacites) ;
--  d : attribuer un dossier (libre, pris, reattribue, libere, deja decide, responsable invalide, motif, notification),
--      mes_dossiers (pagination a curseur) ;
--  r : le routage (responsable puis capacite, tous, super administrateur seul, copie, evenement inconnu) et son reglage ;
--  p : les droits (anon n'a rien, les aides privees ne sont executables par aucun role de l'API).
-- Chaque controle leve 'EQUIPE ROUGE : ...' s'il echoue. A rejouer sur une base NEUVE ; le scenario annule tout.
-- La concurrence (deux changements simultanes) est tenue par un verrou consultatif par personne et par l'index
-- unique partiel capacites_accordees_active : le scenario prouve l'index (ecriture directe refusee), pas la course.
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
    RAISE EXCEPTION 'EQUIPE ROUGE : %', p_label;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.garde(p_nom text, p_valeur jsonb) RETURNS void
LANGUAGE sql AS $$ SELECT pg_catalog.set_config('test.' || p_nom, coalesce(p_valeur::text, 'null'), true); $$;
CREATE FUNCTION pg_temp.lu(p_nom text) RETURNS jsonb
LANGUAGE sql AS $$ SELECT pg_catalog.current_setting('test.' || p_nom)::jsonb; $$;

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
    RAISE EXCEPTION 'EQUIPE ROUGE : % (aucun refus)', p_label;
  END IF;
  IF v_code <> p_code THEN
    RAISE EXCEPTION 'EQUIPE ROUGE : % (code % au lieu de % : %)', p_label, v_code, p_code, v_msg;
  END IF;
  RAISE NOTICE 'OK %', p_label;
END $$;

CREATE FUNCTION pg_temp.u(p_n text) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e90e0000-0000-4000-8000-0000000000' || CASE p_n
    WHEN 'a1' THEN '01' WHEN 's1' THEN '02' WHEN 's2' THEN '03' WHEN 't1' THEN '04' WHEN 'g1' THEN '05'
    WHEN 'st1' THEN '06' WHEN 'g2' THEN '07' WHEN 'x' THEN '08' WHEN 'a2' THEN '09' WHEN 'z' THEN '10' END)::uuid $$;
CREATE FUNCTION pg_temp.k(p_n integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e90e1111-0000-4000-8000-' || pg_catalog.lpad(p_n::text, 12, '0'))::uuid $$;
CREATE FUNCTION pg_temp.h(p_n integer) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e90effff-0000-4000-8000-' || pg_catalog.lpad(p_n::text, 12, '0'))::uuid $$;
GRANT EXECUTE ON FUNCTION pg_temp.qui(uuid, text, text), pg_temp.vrai(boolean, text), pg_temp.garde(text, jsonb),
  pg_temp.lu(text), pg_temp.en(uuid, text, text, text), pg_temp.refus_en(uuid, text, text, text, text, text, text),
  pg_temp.u(text), pg_temp.k(integer), pg_temp.h(integer) TO authenticated, anon;

-- Appels courts : un geste du lot sous un compte donne.
CREATE FUNCTION pg_temp.donner(p_qui text, p_role text, p_profil uuid, p_cap text, p_motif text, p_cle integer,
                               p_aal text DEFAULT 'aal2') RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.donner_capacite(%L, %L, %L, %L)', p_profil, p_cap, p_motif, pg_temp.k(p_cle)), p_aal) $$;
CREATE FUNCTION pg_temp.retirer(p_qui text, p_role text, p_profil uuid, p_cap text, p_motif text, p_cle integer,
                                p_aal text DEFAULT 'aal2') RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.retirer_capacite(%L, %L, %L, %L)', p_profil, p_cap, p_motif, pg_temp.k(p_cle)), p_aal) $$;
GRANT EXECUTE ON FUNCTION pg_temp.donner(text, text, uuid, text, text, integer, text),
  pg_temp.retirer(text, text, uuid, text, text, integer, text) TO authenticated, anon;

-- Les capacites effectives d'une personne, sous son propre jeton (private.a_capacite lit l'appelant).
CREATE FUNCTION pg_temp.capacites_de(p_qui text, p_role text) RETURNS text[] LANGUAGE plpgsql AS $$
DECLARE v text[];
BEGIN
  PERFORM pg_temp.qui(pg_temp.u(p_qui), p_role, 'aal2');
  SELECT coalesce(pg_catalog.array_agg(c.code ORDER BY c.code), ARRAY[]::text[]) INTO v
    FROM private.capacites_catalogue c WHERE private.a_capacite(c.code);
  RETURN v;
END $$;

-- ------------------------------------------------------------
-- Fixtures (donnees inventees) : a1, a2 directions (admin) ; s1, s2 associes ; t1 enseignant ; g1 tuteur et st1
-- eleve du foyer 1 ; g2 tuteur du foyer 2 ; x invite sans profil ; z invite sans profil.
-- ------------------------------------------------------------
INSERT INTO auth.users (id, email) VALUES
  (pg_temp.u('a1'), 'eq-a1@test.invalid'), (pg_temp.u('a2'), 'eq-a2@test.invalid'),
  (pg_temp.u('s1'), 'eq-s1@test.invalid'), (pg_temp.u('s2'), 'eq-s2@test.invalid'),
  (pg_temp.u('t1'), 'eq-t1@test.invalid'), (pg_temp.u('g1'), 'eq-g1@test.invalid'),
  (pg_temp.u('st1'), 'eq-st1@test.invalid'), (pg_temp.u('g2'), 'eq-g2@test.invalid'),
  (pg_temp.u('x'), 'nouveau@invite.test'), (pg_temp.u('z'), 'autre@invite.test');
INSERT INTO public.households (id, timezone) VALUES (pg_temp.h(1), 'Europe/Paris'), (pg_temp.h(2), 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'EQ-ADM-0001', 'admin', NULL, 'Direction', 'Alpha', 'active', 'male'),
 (pg_temp.u('a2'), 'EQ-ADM-0002', 'admin', NULL, 'Direction', 'Beta', 'active', 'female'),
 (pg_temp.u('s1'), 'EQ-ASS-0001', 'associe', NULL, 'Associe', 'Un', 'active', 'male'),
 (pg_temp.u('s2'), 'EQ-ASS-0002', 'associe', NULL, 'Associe', 'Deux', 'active', 'female'),
 (pg_temp.u('t1'), 'EQ-ENS-0001', 'teacher', NULL, 'Enseignant', 'Essai', 'pending_kyc', 'male'),
 (pg_temp.u('g1'), 'EQ-TUT-0001', 'guardian', pg_temp.h(1), 'Tuteur', 'Famille', 'active', 'female'),
 (pg_temp.u('st1'), 'EQ-ELE-0001', 'student', pg_temp.h(1), 'Eleve', 'Famille', 'active', 'male'),
 (pg_temp.u('g2'), 'EQ-TUT-0002', 'guardian', pg_temp.h(2), 'Tuteur', 'Autre', 'active', 'male');
-- Un enseignant actif exige un contrat signe : le fixture l'active hors declencheurs.
SET LOCAL session_replication_role = replica;
UPDATE public.profiles SET account_status = 'active' WHERE id = pg_temp.u('t1');
SET LOCAL session_replication_role = origin;
UPDATE public.households SET primary_guardian_id = pg_temp.u('g1') WHERE id = pg_temp.h(1);
UPDATE public.households SET primary_guardian_id = pg_temp.u('g2') WHERE id = pg_temp.h(2);

-- ------------------------------------------------------------
-- (g) Les gardes
-- ------------------------------------------------------------
SELECT pg_temp.refus_en(pg_temp.u('g1'), 'guardian', 'SELECT public.catalogue_capacites()', '42501',
  'g1 : un tuteur ne lit pas le catalogue des capacites');
SELECT pg_temp.refus_en(pg_temp.u('st1'), 'student', 'SELECT public.lister_collaborateurs()', '42501',
  'g2 : un eleve ne liste pas les collaborateurs');
SELECT pg_temp.refus_en(NULL, NULL, 'SELECT public.lire_collaborateur(NULL)', '42501',
  'g3 : sans session, refus (anon n''a aucun droit d''execution)', 'aal1', 'anon');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe', 'SELECT public.catalogue_capacites()', '42501',
  'g4 : un associe sans `equipe.voir` (defaut non) ne lit pas le catalogue');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe', 'SELECT public.lister_collaborateurs()', '42501',
  'g5 : ni la liste des collaborateurs');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe',
  pg_catalog.format('SELECT public.donner_capacite(%L, ''eleves.noter'', ''motif ok'', %L)', pg_temp.u('s2'), pg_temp.k(900)),
  '42501', 'g6 : un associe ne donne aucune capacite (`equipe.capacites` n''est pas delegable)');
SELECT pg_temp.refus_en(pg_temp.u('g1'), 'guardian',
  pg_catalog.format('SELECT public.attribuer_dossier(%L, %L, ''motif ok'', %L)', pg_temp.h(1), pg_temp.u('s1'), pg_temp.k(901)),
  '42501', 'g7 : un tuteur n''attribue aucun dossier');
SELECT pg_temp.refus_en(pg_temp.u('g1'), 'guardian', 'SELECT public.mes_dossiers()', '42501',
  'g8 : un tuteur n''a pas de dossiers');
SELECT pg_temp.refus_en(pg_temp.u('t1'), 'teacher', 'SELECT public.lire_routage_notifications()', '42501',
  'g9 : un enseignant sans capacite ne lit pas le routage');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe',
  pg_catalog.format('SELECT public.inviter_collaborateur(''a@b.test'', NULL, NULL, ''motif ok'', %L)', pg_temp.k(902)),
  '42501', 'g10 : un associe sans `equipe.inviter` n''invite personne');

-- ------------------------------------------------------------
-- (c) Donner, retirer, regler
-- ------------------------------------------------------------
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.voir', 'Il suit l''equipe', 1, 'aal1') ->> 'code'
  = 'double_verification_requise',
  'c1 : sans double verification, donner est refuse (ok = false)');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('a1'), 'equipe.voir', 'Moi-meme', 2) ->> 'code' = 'soi_meme',
  'c2 : personne ne change ses propres capacites');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('g1'), 'equipe.voir', 'Un tuteur', 3) ->> 'code' = 'pas_collaborateur'
  AND pg_temp.donner('a1', 'admin', pg_temp.u('a2'), 'equipe.voir', 'Une direction', 4) ->> 'code' = 'pas_collaborateur',
  'c3 : un tuteur ou un autre administrateur n''est pas un collaborateur');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.nexiste.pas', 'Inconnue', 5) ->> 'code' = 'capacite_inconnue'
  AND pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.nexiste_pas', 'Inconnue', 5) ->> 'code' = 'capacite_inconnue',
  'c4 : capacite inconnue');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.capacites', 'Non delegable', 6) ->> 'code' = 'capacite_non_delegable'
  AND pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'reglages.mixite_enfants', 'Non delegable', 6) ->> 'code' = 'capacite_non_delegable',
  'c5 : une capacite non delegable ne se donne a personne');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'argent.encaisser', 'Reservee', 7) ->> 'code' = 'capacite_indisponible',
  'c6 : une capacite reservee (indisponible) ne se donne pas encore');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.voir', 'ab', 8) ->> 'code' = 'motif_requis'
  AND pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.voir', NULL, 8) ->> 'code' = 'motif_requis',
  'c7 : le motif (3 a 500 signes) est obligatoire');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'inscriptions.voir', 'Deja par defaut', 9) ->> 'code' = 'deja_fait'
  AND pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'inscriptions.voir', 'Deja par defaut', 9) ->> 'ok' = 'true',
  'c8 : donner ce qu''un associe a deja par defaut : deja_fait (ok), rien d''ecrit');
SELECT pg_temp.vrai((SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('s1')) = 0,
  'c8b : aucune ligne ecrite pour un deja_fait');

-- Donner `equipe.voir` a s1 : il lit alors le catalogue et la liste.
SELECT pg_temp.garde('c10', pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.voir', 'Il suit l''equipe', 10));
SELECT pg_temp.vrai(pg_temp.lu('c10') ->> 'code' = 'fait' AND pg_temp.lu('c10') ->> 'ok' = 'true'
  AND pg_temp.lu('c10') #>> '{donnees,effective}' = 'true' AND pg_temp.lu('c10') ->> 'message' = 'ge.codes.fait',
  'c10 : donner `equipe.voir` : fait, la capacite est effective');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.voir', 'Il suit l''equipe', 10) ->> 'rejoue' = 'true'
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('s1') AND capacite = 'equipe.voir') = 1,
  'c11 : la meme cle rejouee rend la meme reponse (rejoue), rien n''est ecrit une seconde fois');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'equipe.voir', 'Il suit l''equipe', 11) ->> 'code' = 'deja_fait'
  AND pg_temp.donner('a1', 'admin', pg_temp.u('s2'), 'equipe.voir', 'Il suit l''equipe', 10) ->> 'code' = 'cle_deja_utilisee',
  'c12 : une autre cle pour le meme etat : deja_fait ; la meme cle pour une autre cible : cle_deja_utilisee');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('s1')
                      AND evenement = 'capacites_changees') = 1
  AND (SELECT params ->> 'accordees' FROM public.notifications WHERE destinataire = pg_temp.u('s1')
        AND evenement = 'capacites_changees') = '1',
  'c13 : le collaborateur est prevenu une fois (capacites_changees, 1 accordee)');
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en(pg_temp.u('s1'), 'associe', 'SELECT public.catalogue_capacites()')) = 9
  AND (pg_temp.en(pg_temp.u('s1'), 'associe', 'SELECT public.lister_collaborateurs()') -> 'collaborateurs') IS NOT NULL,
  'c14 : s1 lit maintenant le catalogue (9 rubriques) et la liste');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('s1'), 'associe', 'SELECT public.catalogue_capacites()') #>> '{0,rubrique}' = 'inscriptions'
  AND pg_temp.en(pg_temp.u('s1'), 'associe', 'SELECT public.catalogue_capacites()') #>> '{6,rubrique}' = 'equipe'
  AND pg_temp.en(pg_temp.u('s1'), 'associe', 'SELECT public.catalogue_capacites()') #>> '{6,capacites,3,gestes,0}' = 'attribuer_dossier',
  'c15 : rubriques dans l''ordre du contrat ; equipe.attribuer_dossiers expose son geste');

-- Retirer : une capacite par defaut (eleves.voir) puis la retablir.
SELECT pg_temp.vrai(pg_temp.retirer('a1', 'admin', pg_temp.u('s1'), 'eleves.voir', 'Plus d''acces aux eleves', 12) ->> 'code' = 'fait',
  'c20 : retirer une capacite par defaut ecrit une ligne `retiree`');
SELECT pg_temp.vrai(NOT ('eleves.voir' = ANY (pg_temp.capacites_de('s1', 'associe'))),
  'c21 : le retrait vaut a l''appel suivant (rien dans le jeton)');
SELECT pg_temp.vrai(pg_temp.retirer('a1', 'admin', pg_temp.u('s1'), 'eleves.voir', 'Encore', 13) ->> 'code' = 'deja_fait',
  'c22 : retirer ce qui est deja retire : deja_fait');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe', 'SELECT public.mes_dossiers()', '42501',
  'c23 : sans `eleves.voir`, mes_dossiers est refuse');
SELECT pg_temp.garde('c24', pg_temp.donner('a1', 'admin', pg_temp.u('s1'), 'eleves.voir', 'Retabli', 14));
SELECT pg_temp.vrai(pg_temp.lu('c24') ->> 'code' = 'fait'
  AND 'eleves.voir' = ANY (pg_temp.capacites_de('s1', 'associe'))
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('s1') AND capacite = 'eleves.voir'
        AND close_le IS NULL) = 1
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('s1') AND capacite = 'eleves.voir') = 2,
  'c24 : retablir ferme la ligne retiree et en ouvre une accordee (une seule active, historique gardee)');
SELECT pg_temp.refus_en(pg_temp.u('a1'), 'admin',
  pg_catalog.format($q$INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
    VALUES (%L, 'eleves.voir', 'retiree', %L, 'direct', %L)$q$, pg_temp.u('s1'), pg_temp.u('a1'), pg_temp.k(950)),
  '42501', 'c25 : la table n''est ecrivable par aucun role de l''API (ni lecture, ni ecriture directe)', 'aal2');
-- L'index unique partiel : meme en superutilisateur, deux lignes actives pour (profil, capacite) sont impossibles.
DO $$
BEGIN
  BEGIN
    INSERT INTO private.capacites_accordees (profile_id, capacite, effet, decide_par, motif, cle)
    VALUES (pg_temp.u('s1'), 'eleves.voir', 'retiree', pg_temp.u('a1'), 'direct', pg_temp.k(951));
    RAISE EXCEPTION 'EQUIPE ROUGE : c26 : une seconde ligne active a ete acceptee';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'OK c26 : l''index unique partiel interdit deux lignes actives (concurrence)';
  END;
END $$;

-- Un enseignant a qui on delegue.
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('t1'), 'eleves.voir', 'Il aide la direction', 15) ->> 'code' = 'fait'
  AND pg_temp.capacites_de('t1', 'teacher') = ARRAY['eleves.voir'],
  'c30 : un enseignant n''a que ce qu''on lui donne, ligne par ligne');
SELECT pg_temp.vrai((SELECT count(*) FROM jsonb_array_elements(pg_temp.en(pg_temp.u('a1'), 'admin',
    'SELECT public.lister_collaborateurs()') -> 'collaborateurs') e WHERE e ->> 'role' = 'teacher') = 1,
  'c31 : l''enseignant qui porte une capacite accordee est dans la liste');

-- regler_capacites : tout ou rien.
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT public.regler_capacites(%L, ARRAY[''classes.gerer'',''argent.voir''], ARRAY[''inscriptions.decider''], ''Reglage'', %L)',
    pg_temp.u('s2'), pg_temp.k(20))) ->> 'code' = 'capacite_indisponible'
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('s2')) = 0,
  'c40 : une capacite refusee dans la liste annule tout (aucune ligne ecrite)');
SELECT pg_temp.garde('c41', pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT public.regler_capacites(%L, ARRAY[''classes.gerer'',''inscriptions.voir''], ARRAY[''inscriptions.decider'',''eleves.voir''], ''Reglage'', %L)',
    pg_temp.u('s2'), pg_temp.k(21))));
SELECT pg_temp.vrai(pg_temp.lu('c41') ->> 'code' = 'fait' AND pg_temp.lu('c41') #>> '{params,accordees}' = '1'
  AND pg_temp.lu('c41') #>> '{params,retirees}' = '2'
  AND 'classes.gerer' = ANY (pg_temp.capacites_de('s2', 'associe'))
  AND NOT ('inscriptions.decider' = ANY (pg_temp.capacites_de('s2', 'associe')))
  AND (SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('s2') AND evenement = 'capacites_changees') = 1,
  'c41 : regler donne 1 (inscriptions.voir etait deja la : ignoree), retire 2, une seule notification');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT public.regler_capacites(%L, ARRAY[''classes.gerer''], ARRAY[''classes.gerer''], ''Reglage'', %L)',
    pg_temp.u('s2'), pg_temp.k(22))) ->> 'code' = 'parametre_invalide'
  AND pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT public.regler_capacites(%L, ARRAY[]::text[], ARRAY[]::text[], ''Reglage'', %L)',
    pg_temp.u('s2'), pg_temp.k(23))) ->> 'code' = 'parametre_invalide',
  'c42 : une meme capacite des deux cotes, ou rien du tout : parametre_invalide');
SELECT pg_temp.garde('lire_s2', pg_temp.en(pg_temp.u('a1'), 'admin',
  pg_catalog.format('SELECT public.lire_collaborateur(%L)', pg_temp.u('s2'))));
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.lu('lire_s2') -> 'capacites') = 42
  AND (SELECT e ->> 'source' FROM jsonb_array_elements(pg_temp.lu('lire_s2') -> 'capacites') e WHERE e ->> 'code' = 'classes.gerer') = 'accordee'
  AND (SELECT e ->> 'source' FROM jsonb_array_elements(pg_temp.lu('lire_s2') -> 'capacites') e WHERE e ->> 'code' = 'eleves.voir') = 'retiree'
  AND (SELECT e ->> 'source' FROM jsonb_array_elements(pg_temp.lu('lire_s2') -> 'capacites') e WHERE e ->> 'code' = 'classes.voir') = 'defaut'
  AND jsonb_array_length(pg_temp.lu('lire_s2') -> 'historique') = 3,
  'c43 : lire_collaborateur rend les 42 capacites avec leur source, et 3 decisions d''historique');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format('SELECT public.lire_collaborateur(%L)', pg_temp.u('g1')))
    ->> 'code' = 'introuvable',
  'c44 : lire un tuteur comme collaborateur : introuvable');

-- ------------------------------------------------------------
-- (s) Le super administrateur garde tout
-- ------------------------------------------------------------
SELECT pg_temp.vrai(cardinality(pg_temp.capacites_de('a1', 'admin')) = 42
  AND cardinality(pg_temp.capacites_de('a2', 'admin')) = 42,
  's1 : chaque administrateur a les 42 capacites du catalogue');
SELECT pg_temp.vrai(NOT ('equipe.capacites' = ANY (pg_temp.capacites_de('s1', 'associe')))
  AND NOT ('reglages.mixite_enfants' = ANY (pg_temp.capacites_de('s1', 'associe'))),
  's2 : un collaborateur n''a jamais les capacites non delegables');

-- ------------------------------------------------------------
-- (i) L'invitation d'un collaborateur
-- ------------------------------------------------------------
-- ------------------------------------------------------------
-- (i) L'invitation d'un collaborateur
-- ------------------------------------------------------------
CREATE FUNCTION pg_temp.inviter(p_qui text, p_role text, p_courriel text, p_caps text, p_cle integer,
                                p_aal text DEFAULT 'aal2') RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format(
    'SELECT public.inviter_collaborateur(%L, ''Un nouveau'', %s, ''Il aide aux inscriptions'', %L)',
    p_courriel, p_caps, pg_temp.k(p_cle)), p_aal) $$;
CREATE FUNCTION pg_temp.inscrire(p_qui text, p_code text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), NULL, pg_catalog.format(
    'SELECT public.inscrire_associe_invite(%L, ''Un'', ''Nouveau'', ''male''::public.gender)', p_code), 'aal1') $$;
GRANT EXECUTE ON FUNCTION pg_temp.inviter(text, text, text, text, integer, text),
  pg_temp.inscrire(text, text) TO authenticated, anon;

SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', 'nouveau@invite.test', 'NULL', 30, 'aal1') ->> 'code' = 'double_verification_requise',
  'i1 : sans double verification, l''invitation est refusee');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', 'nouveau@invite.test', 'ARRAY[''equipe.capacites'']', 31) ->> 'code' = 'capacite_non_delegable'
  AND pg_temp.inviter('a1', 'admin', 'nouveau@invite.test', 'ARRAY[''nexiste.pas'']', 31) ->> 'code' = 'capacite_inconnue'
  AND (SELECT count(*) FROM public.invitations_associe) = 0,
  'i2 : une capacite non delegable ou inconnue refuse l''invitation, rien n''est ecrit');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', 'pas-une-adresse', 'NULL', 32) ->> 'code' = 'courriel_invalide'
  AND pg_temp.inviter('a1', 'admin', 'eq-s1@test.invalid', 'NULL', 33) ->> 'code' = 'compte_existant',
  'i3 : adresse illisible : courriel_invalide ; adresse d''un compte : compte_existant');
SELECT pg_temp.garde('i4', pg_temp.inviter('a1', 'admin', 'Nouveau@Invite.test ',
  'ARRAY[''inscriptions.voir'',''eleves.voir'',''classes.voir'',''classes.voir'',''argent.voir'']', 34));
SELECT pg_temp.vrai(pg_temp.lu('i4') ->> 'code' = 'fait' AND pg_temp.lu('i4') #>> '{donnees,courrielEnFile}' = 'true'
  AND (SELECT count(*) FROM public.invitations_associe WHERE email = 'nouveau@invite.test') = 1
  AND (SELECT capacites FROM private.invitations_capacites) = ARRAY['argent.voir','classes.voir','eleves.voir','inscriptions.voir'],
  'i4 : la direction en aal2 invite : fait, courriel en file, capacites prevues rangees sans doublon');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', 'nouveau@invite.test',
    'ARRAY[''inscriptions.voir'',''eleves.voir'',''classes.voir'',''classes.voir'',''argent.voir'']', 34) ->> 'rejoue' = 'true'
  AND pg_temp.inviter('a1', 'admin', 'nouveau@invite.test', 'NULL', 35) ->> 'code' = 'deja_invite'
  AND (SELECT count(*) FROM public.invitations_associe) = 1,
  'i5 : la meme cle rejouee : rejoue ; une autre cle pour la meme adresse : deja_invite ; une seule invitation');
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_collaborateurs()') -> 'invitations') = 1
  AND (pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_collaborateurs()') #>> '{invitations,0,courriel}') = 'nouveau@invite.test'
  AND jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lister_collaborateurs()') #> '{invitations,0,capacitesPrevues}') = 4,
  'i6 : la liste montre l''invitation en cours et ses 4 capacites prevues');
SELECT pg_temp.garde('code_x', to_jsonb((SELECT code FROM public.invitations_associe WHERE email = 'nouveau@invite.test')));
SELECT pg_temp.vrai(pg_temp.inscrire('x', pg_temp.lu('code_x') #>> '{}') ->> 'resultat' = 'consommee',
  'i7 : l''invite s''inscrit avec son code');
-- La capacite `argent.voir` est reservee (indisponible) : toleree a l'invitation, posee, mais aucun geste ne la lit.
SELECT pg_temp.vrai(pg_temp.capacites_de('x', 'associe')
    = ARRAY['argent.voir', 'classes.voir', 'eleves.voir', 'inscriptions.voir'],
  'i8 : le nouvel associe a EXACTEMENT les capacites prevues : aucune de plus (inscriptions.decider, classes.placer... retirees)');
SELECT pg_temp.vrai((SELECT count(*) FROM private.ge_journal WHERE geste = 'inviter_collaborateur' AND code = 'capacites_posees') = 1
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('x') AND effet = 'accordee') = 4
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('x') AND effet = 'retiree')
      = (SELECT count(*) FROM private.capacites_catalogue WHERE defaut_collaborateur AND delegable
                AND code NOT IN ('inscriptions.voir', 'eleves.voir', 'classes.voir')),
  'i9 : 4 lignes accordees, une ligne retiree par capacite par defaut absente de la liste, une ligne de journal');
SELECT pg_temp.refus_en(pg_temp.u('x'), 'associe', 'SELECT public.catalogue_capacites()', '42501',
  'i10 : le nouvel associe n''a pas `equipe.voir` : refus');
SELECT pg_temp.refus_en(pg_temp.u('x'), 'associe',
  pg_catalog.format('SELECT public.attribuer_dossier(%L, %L, ''motif ok'', %L)', pg_temp.h(1), pg_temp.u('x'), pg_temp.k(36)),
  '42501', 'i11 : sans `equipe.prendre_dossier` (retiree), il ne prend aucun dossier');
SELECT pg_temp.vrai(pg_temp.inviter('a1', 'admin', 'autre@invite.test', 'NULL', 37) ->> 'code' = 'fait',
  'i12 : une invitation sans liste (valeurs par defaut) est acceptee');
SELECT pg_temp.vrai(pg_temp.inscrire('z', (SELECT code FROM public.invitations_associe WHERE email = 'autre@invite.test')) ->> 'resultat' = 'consommee',
  'i13a : le second invite s''inscrit');
SELECT pg_temp.vrai(pg_temp.capacites_de('z', 'associe')
      = (SELECT pg_catalog.array_agg(code ORDER BY code) FROM private.capacites_catalogue WHERE defaut_collaborateur AND delegable)
  AND (SELECT count(*) FROM private.capacites_accordees WHERE profile_id = pg_temp.u('z')) = 0,
  'i13 : sans liste, l''associe a exactement les valeurs par defaut et aucune ligne n''est ecrite');

-- ------------------------------------------------------------
-- (d) Les dossiers
-- ------------------------------------------------------------
INSERT INTO public.households (id, timezone) SELECT pg_temp.h(n), 'Europe/Paris' FROM generate_series(3, 5) n;
CREATE FUNCTION pg_temp.attribuer(p_qui text, p_role text, p_foyer uuid, p_resp uuid, p_motif text, p_cle integer)
  RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u(p_qui), p_role, pg_catalog.format('SELECT public.attribuer_dossier(%L, %L, %L, %L)',
    p_foyer, p_resp, p_motif, pg_temp.k(p_cle))) $$;
GRANT EXECUTE ON FUNCTION pg_temp.attribuer(text, text, uuid, uuid, text, integer) TO authenticated, anon;

SELECT pg_temp.vrai(pg_temp.attribuer('a1', 'admin', pg_temp.h(1), pg_temp.u('s1'), NULL, 40) ->> 'code' = 'motif_requis',
  'd1 : attribuer a quelqu''un d''autre exige un motif');
SELECT pg_temp.vrai(pg_temp.attribuer('a1', 'admin', NULL, pg_temp.u('s1'), 'Famille a suivre', 41) ->> 'code' = 'parametre_invalide'
  AND pg_temp.attribuer('a1', 'admin', pg_temp.h(99), pg_temp.u('s1'), 'Famille a suivre', 42) ->> 'code' = 'introuvable',
  'd2 : foyer absent ou inconnu : parametre_invalide, introuvable');
SELECT pg_temp.vrai(pg_temp.attribuer('a1', 'admin', pg_temp.h(1), pg_temp.u('g1'), 'Un tuteur', 43) ->> 'code' = 'responsable_invalide'
  AND pg_temp.attribuer('a1', 'admin', pg_temp.h(1), pg_temp.u('s2'), 'Sans eleves.voir', 44) ->> 'code' = 'responsable_invalide',
  'd3 : un tuteur, ou un collaborateur sans `eleves.voir`, ne peut etre responsable');
SELECT pg_temp.vrai(pg_temp.attribuer('a1', 'admin', pg_temp.h(1), pg_temp.u('x'), 'Il a eleves.voir', 45) ->> 'code' = 'fait',
  'd3b : x (qui a eleves.voir) peut etre responsable');
SELECT pg_temp.garde('d4', pg_temp.attribuer('a1', 'admin', pg_temp.h(1), pg_temp.u('s1'), 'Famille a suivre', 46));
SELECT pg_temp.vrai(pg_temp.lu('d4') ->> 'code' = 'fait'
  AND (SELECT responsable_id FROM private.foyer_responsables WHERE foyer_id = pg_temp.h(1) AND clos_le IS NULL) = pg_temp.u('s1')
  AND (SELECT count(*) FROM private.foyer_responsables WHERE foyer_id = pg_temp.h(1)) = 2
  AND (SELECT count(*) FROM private.foyer_responsables WHERE foyer_id = pg_temp.h(1) AND clos_le IS NULL) = 1,
  'd4 : reattribuer ferme la ligne precedente (x) et en ouvre une pour s1 : un seul responsable actif, historique gardee');
SELECT pg_temp.vrai(pg_temp.attribuer('a1', 'admin', pg_temp.h(1), pg_temp.u('s1'), 'Famille a suivre', 46) ->> 'rejoue' = 'true'
  AND pg_temp.attribuer('a1', 'admin', pg_temp.h(1), pg_temp.u('s1'), 'Famille a suivre', 47) ->> 'code' = 'deja_fait',
  'd5 : la meme cle rejouee : rejoue ; le meme responsable avec une autre cle : deja_fait');
SELECT pg_temp.vrai((SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('s1') AND evenement = 'dossier_attribue') = 1
  AND (SELECT destination FROM public.notifications WHERE destinataire = pg_temp.u('s1') AND evenement = 'dossier_attribue')
      = '/admin/familles/' || pg_temp.h(1)::text,
  'd6 : le responsable est prevenu une fois, vers /admin/familles/<foyer>');
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe',
  pg_catalog.format('SELECT public.attribuer_dossier(%L, %L, ''motif ok'', %L)', pg_temp.h(2), pg_temp.u('x'), pg_temp.k(48)),
  '42501', 'd7 : sans `equipe.attribuer_dossiers`, on n''attribue pas a un autre');
SELECT pg_temp.vrai(pg_temp.attribuer('s1', 'associe', pg_temp.h(2), pg_temp.u('s1'), NULL, 49) ->> 'code' = 'fait'
  AND (SELECT count(*) FROM public.notifications WHERE destinataire = pg_temp.u('s1') AND evenement = 'dossier_attribue') = 1,
  'd8 : un collaborateur prend un dossier libre sans motif et sans se notifier');
SELECT pg_temp.vrai(pg_temp.attribuer('s1', 'associe', pg_temp.h(2), pg_temp.u('s1'), NULL, 50) ->> 'code' = 'deja_fait',
  'd9 : le reprendre : deja_fait');
SELECT pg_temp.garde('d10', pg_temp.attribuer('s2', 'associe', pg_temp.h(2), pg_temp.u('s2'), NULL, 51));
SELECT pg_temp.vrai(pg_temp.lu('d10') ->> 'code' = 'deja_decide' AND pg_temp.lu('d10') ->> 'ok' = 'false'
  AND pg_temp.lu('d10') #>> '{params,par}' = 'Associe U.' AND pg_temp.lu('d10') #>> '{params,le}' ~ '^\d{4}-\d\d-\d\dT.*Z$',
  'd10 : un dossier pris entre-temps : deja_decide avec par et le (C6)');
SELECT pg_temp.refus_en(pg_temp.u('s2'), 'associe',
  pg_catalog.format('SELECT public.attribuer_dossier(%L, NULL, ''motif ok'', %L)', pg_temp.h(2), pg_temp.k(52)),
  '42501', 'd11 : sans `equipe.attribuer_dossiers`, on ne libere pas le dossier d''un autre');
SELECT pg_temp.garde('d12', pg_temp.attribuer('a1', 'admin', pg_temp.h(2), pg_temp.u('a2'), 'La direction le reprend', 53));
SELECT pg_temp.vrai(pg_temp.lu('d12') ->> 'code' = 'fait'
  AND (SELECT responsable_id FROM private.foyer_responsables WHERE foyer_id = pg_temp.h(2) AND clos_le IS NULL) = pg_temp.u('a2'),
  'd12 : le super administrateur reprend un dossier pris (attribuer_dossiers, tout)');
SELECT pg_temp.garde('d13', pg_temp.attribuer('a1', 'admin', pg_temp.h(2), NULL, 'On le libere', 54));
SELECT pg_temp.vrai(pg_temp.lu('d13') ->> 'code' = 'fait'
  AND NOT EXISTS (SELECT 1 FROM private.foyer_responsables WHERE foyer_id = pg_temp.h(2) AND clos_le IS NULL),
  'd13 : liberer un dossier le laisse sans responsable');
SELECT pg_temp.vrai(pg_temp.attribuer('a1', 'admin', pg_temp.h(2), NULL, 'On le libere', 55) ->> 'code' = 'deja_fait',
  'd13b : le liberer encore : deja_fait');
SELECT pg_temp.vrai((SELECT count(*) FROM private.ge_journal WHERE geste = 'attribuer_dossier' AND issue = 'fait') = 5
  AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'attribuer_dossier' AND issue = 'refuse') >= 4,
  'd14 : chaque attribution faite est au journal ; chaque refus metier aussi');
SELECT pg_temp.vrai(pg_temp.attribuer('a1', 'admin', pg_temp.h(n), pg_temp.u('s1'), 'Lot de familles', 60 + n) ->> 'code' = 'fait',
  'd15 : attribuer h' || n)
  FROM generate_series(3, 5) n;
SELECT pg_temp.garde('p1', pg_temp.en(pg_temp.u('s1'), 'associe', 'SELECT public.mes_dossiers(NULL, 2)'));
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.lu('p1') -> 'familles') = 2 AND (pg_temp.lu('p1') ->> 'total') = '4'
  AND pg_temp.lu('p1') ->> 'suivant' IS NOT NULL,
  'd16 : mes_dossiers(taille 2) : 2 lignes, total 4, un curseur');
SELECT pg_temp.garde('p2', pg_temp.en(pg_temp.u('s1'), 'associe',
  pg_catalog.format('SELECT public.mes_dossiers(%L, 2)', pg_temp.lu('p1') ->> 'suivant')));
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.lu('p2') -> 'familles') = 2 AND pg_temp.lu('p2') ->> 'suivant' IS NULL
  AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(pg_temp.lu('p1') -> 'familles') a, jsonb_array_elements(pg_temp.lu('p2') -> 'familles') b
                   WHERE a ->> 'id' = b ->> 'id')
  AND pg_temp.lu('p1') #>> '{familles,0,nom}' IS NOT NULL AND pg_temp.lu('p1') #>> '{familles,0,eleves}' IS NOT NULL,
  'd17 : la page 2 complete la liste sans doublon et sans curseur suivant');
SELECT pg_temp.vrai(pg_temp.en(pg_temp.u('s1'), 'associe', 'SELECT public.mes_dossiers(''pas un curseur'')') ->> 'code' = 'parametre_invalide',
  'd18 : un curseur illisible est refuse');

-- ------------------------------------------------------------
-- (r) Le routage des notifications
-- ------------------------------------------------------------
SELECT pg_temp.refus_en(pg_temp.u('s1'), 'associe', 'SELECT public.lire_routage_notifications()', '42501',
  'r1 : sans `equipe.notifications` (jamais delegable), refus');
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lire_routage_notifications()') -> 'routes') = 6
  AND (SELECT e ->> 'actif' FROM jsonb_array_elements(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lire_routage_notifications()') -> 'routes') e
        WHERE e ->> 'evenement' = 'fuite_signalee') = 'true'
  AND (SELECT e ->> 'actif' FROM jsonb_array_elements(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.lire_routage_notifications()') -> 'routes') e
        WHERE e ->> 'evenement' = 'admission_recue') = 'false',
  'r2 : six routes de depart ; seuls les evenements nouveaux sont dits actifs');
SELECT pg_temp.garde('n1', to_jsonb(private.ge_notifier_responsables('depart_enregistre_equipe', pg_temp.h(1), '{}'::jsonb, '/admin', 'r-src-1')));
SELECT pg_temp.vrai(pg_temp.lu('n1')::text::int = 1
  AND (SELECT count(*) FROM public.notifications WHERE evenement = 'depart_enregistre_equipe') = 1
  AND (SELECT destinataire FROM public.notifications WHERE evenement = 'depart_enregistre_equipe') = pg_temp.u('s1'),
  'r3 : responsable puis capacite : le responsable du foyer, lui seul');
SELECT pg_temp.garde('n2', to_jsonb(private.ge_notifier_responsables('depart_enregistre_equipe', pg_temp.h(2), '{}'::jsonb, '/admin', 'r-src-2')));
SELECT pg_temp.vrai(pg_temp.lu('n2')::text::int = (SELECT count(*) FROM public.profiles p WHERE private.ge_equipe_a_capacite(p.id, 'eleves.enregistrer_depart'))
  AND EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'depart_enregistre_equipe'
               AND params ->> 'source_id' = 'r-src-2' AND destinataire = pg_temp.u('a1'))
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'depart_enregistre_equipe'
               AND params ->> 'source_id' = 'r-src-2' AND destinataire IN (pg_temp.u('t1'), pg_temp.u('g1'))),
  'r4 : sans responsable : tous ceux qui ont la capacite, jamais un tuteur ni un enseignant sans la capacite');
SELECT pg_temp.vrai(pg_temp.retirer('a1', 'admin', pg_temp.u('s1'), 'eleves.enregistrer_depart', 'Plus de departs', 70) ->> 'code' = 'fait',
  'r5a : retirer la capacite de l''evenement au responsable');
SELECT pg_temp.garde('n3', to_jsonb(private.ge_notifier_responsables('depart_enregistre_equipe', pg_temp.h(1), '{}'::jsonb, '/admin', 'r-src-3')));
SELECT pg_temp.vrai(pg_temp.lu('n3')::text::int >= 2
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'depart_enregistre_equipe'
               AND params ->> 'source_id' = 'r-src-3' AND destinataire = pg_temp.u('s1')),
  'r5 : le responsable sans la capacite n''est pas prevenu : on retombe sur tous ceux qui l''ont');
SELECT pg_temp.vrai(pg_temp.donner('a1', 'admin', pg_temp.u('s2'), 'messages.signalements_contact', 'Il traite les signalements', 71) ->> 'code' = 'fait',
  'r6a : donner la capacite des signalements de contact a s2');
SELECT pg_temp.garde('n4', to_jsonb(private.ge_notifier_responsables('fuite_signalee', NULL, '{}'::jsonb, '/admin/equipe/signalements-contact', 'r-src-4')));
SELECT pg_temp.vrai(pg_temp.lu('n4')::text::int = 3
  AND (SELECT count(*) FROM public.notifications WHERE evenement = 'fuite_signalee'
        AND destinataire IN (pg_temp.u('a1'), pg_temp.u('a2'), pg_temp.u('s2'))) = 3,
  'r6 : fuite_signalee : les deux administrateurs (copie) et s2 qui a la capacite, une fois chacun');
SELECT pg_temp.garde('n5', to_jsonb(private.ge_notifier_responsables('remboursement_demande', NULL, '{}'::jsonb, '/admin/finance', 'r-src-5')));
SELECT pg_temp.vrai(pg_temp.lu('n5')::text::int = 2
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'remboursement_demande' AND destinataire = pg_temp.u('s2')),
  'r7 : super_admin_seul : les administrateurs seulement');
SELECT pg_temp.garde('n6', to_jsonb(private.ge_notifier_responsables('demande_recue', NULL, '{}'::jsonb, '/admin', 'r-src-6')));
SELECT pg_temp.vrai(pg_temp.lu('n6')::text::int = 2,
  'r8 : un evenement absent de la table : tous les administrateurs (comportement du socle)');
SELECT pg_temp.garde('n7', to_jsonb(private.ge_notifier_responsables('fuite_signalee', NULL, '{}'::jsonb, '/admin/equipe/signalements-contact', 'r-src-4')));
SELECT pg_temp.vrai(pg_temp.lu('n7')::text::int = 0,
  'r9 : la meme source n''est pas notifiee deux fois (dedoublonnage de PUSH-1)');
SELECT pg_temp.refus_en(pg_temp.u('s2'), 'associe',
  pg_catalog.format('SELECT public.regler_routage_notification(''fuite_signalee'', ''tous_capacite'', false, ''motif ok'', %L)', pg_temp.k(80)),
  '42501', 'r10 : sans `equipe.notifications`, on ne regle rien');
CREATE FUNCTION pg_temp.regler(p_evenement text, p_mode text, p_copie text, p_cle integer) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.en(pg_temp.u('a1'), 'admin', pg_catalog.format(
    'SELECT public.regler_routage_notification(%L, %L, %s, ''Nouvelle regle'', %L)', p_evenement, p_mode, p_copie, pg_temp.k(p_cle))) $$;
GRANT EXECUTE ON FUNCTION pg_temp.regler(text, text, text, integer) TO authenticated, anon;
SELECT pg_temp.vrai(pg_temp.regler('fuite_signalee', 'nimporte', 'false', 81) ->> 'code' = 'parametre_invalide'
  AND pg_temp.regler('fuite_signalee', 'tous_capacite', 'NULL', 82) ->> 'code' = 'parametre_invalide'
  AND pg_temp.regler('evenement_inconnu', 'tous_capacite', 'false', 83) ->> 'code' = 'introuvable'
  AND pg_temp.regler('fuite_signalee', 'tous_capacite', 'true', 84) ->> 'code' = 'deja_fait',
  'r11 : mode ou copie invalide, evenement inconnu, reglage identique (deja_fait)');
SELECT pg_temp.vrai(pg_temp.regler('fuite_signalee', 'super_admin_seul', 'false', 85) ->> 'code' = 'fait',
  'r12 : regler le routage : fait');
SELECT pg_temp.vrai(pg_temp.regler('fuite_signalee', 'super_admin_seul', 'false', 85) ->> 'rejoue' = 'true',
  'r12b : la meme cle rejouee : rejoue');
SELECT pg_temp.garde('n8', to_jsonb(private.ge_notifier_responsables('fuite_signalee', NULL, '{}'::jsonb, '/admin/equipe/signalements-contact', 'r-src-7')));
SELECT pg_temp.vrai(pg_temp.lu('n8')::text::int = 2
  AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE evenement = 'fuite_signalee'
                   AND params ->> 'source_id' = 'r-src-7' AND destinataire = pg_temp.u('s2')),
  'r13 : le nouveau reglage prend effet tout de suite (administrateurs seuls)');
SELECT pg_temp.vrai((SELECT modifie_par FROM private.notif_routage WHERE evenement = 'fuite_signalee') = pg_temp.u('a1')
  AND (SELECT count(*) FROM private.ge_journal WHERE geste = 'regler_routage_notification' AND issue = 'fait') = 1,
  'r14 : qui a regle et quand est garde, et le geste est au journal');

-- ------------------------------------------------------------
-- (p) Les droits
-- ------------------------------------------------------------
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'public' AND p.proname IN ('catalogue_capacites', 'lister_collaborateurs', 'lire_collaborateur',
        'inviter_collaborateur', 'donner_capacite', 'retirer_capacite', 'regler_capacites', 'attribuer_dossier',
        'mes_dossiers', 'lire_routage_notifications', 'regler_routage_notification')
       AND (pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')
            OR pg_catalog.has_function_privilege('service_role', p.oid, 'EXECUTE')
            OR pg_catalog.has_function_privilege('agent_ro', p.oid, 'EXECUTE')
            OR NOT pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
            OR NOT p.prosecdef OR NOT (p.proconfig @> ARRAY['search_path=""']))),
  'p1 : les 11 fonctions publiques : DEFINER, search_path vide, authenticated seulement (ni anon, ni service_role, ni agent_ro)');
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
     WHERE n.nspname = 'private' AND (p.proname LIKE 'ge\_equipe\_%' OR p.proname = 'ge_notifier_responsables')
       AND (pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')
            OR pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
            OR pg_catalog.has_function_privilege('service_role', p.oid, 'EXECUTE')
            OR pg_catalog.has_function_privilege('agent_ro', p.oid, 'EXECUTE'))),
  'p2 : les aides privees (ge_equipe_*, ge_notifier_responsables) ne sont executables par aucun role de l''API');
SELECT pg_temp.vrai(NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
     WHERE n.nspname = 'private' AND c.relname IN ('invitations_capacites', 'notif_routage', 'capacites_accordees', 'foyer_responsables')
       AND (NOT c.relrowsecurity OR pg_catalog.has_table_privilege('authenticated', c.oid, 'SELECT')
            OR pg_catalog.has_table_privilege('anon', c.oid, 'SELECT'))),
  'p3 : les quatre tables : RLS active, aucun droit de lecture pour l''API');
SELECT pg_temp.vrai((SELECT count(*) FROM private.gestes_catalogue WHERE lot = 'V1-S-EQUIPE') = 11
  AND (SELECT count(*) FROM private.gestes_catalogue WHERE lot = 'V1-S-EQUIPE' AND agent = 'agir') = 5
  AND (SELECT count(*) FROM private.gestes_catalogue WHERE lot = 'V1-S-EQUIPE' AND lecture) = 5,
  'p4 : 11 gestes au catalogue (5 lectures `agir`, 6 gestes `jamais`)');
SELECT pg_temp.vrai(jsonb_array_length(pg_temp.en(pg_temp.u('a1'), 'admin', 'SELECT public.catalogue_gestes()')) >= 11
  AND jsonb_array_length(pg_temp.en(pg_temp.u('g1'), 'guardian', 'SELECT public.catalogue_gestes()')) = 0,
  'p5 : catalogue_gestes : le super administrateur les voit, un tuteur n''en voit aucun');

SELECT pg_temp.vrai(true, 'FIN : scenarios V1-S-EQUIPE termines');
ROLLBACK;
