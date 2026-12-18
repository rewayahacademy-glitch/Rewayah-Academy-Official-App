-- H9 BASE (17/12/2026) : la migration 20261217900000_h9_messagerie_lot ne change aucune reponse de
-- public.com_lister_fils ni de public.com_lister_fils_resume.
-- Methode : l'ancien corps de chacune (celui de production le 17/12/2026, md5 de prosrc
-- dc8f96e5013d6335be0f48f52cc5dcd9 et 216f630dae759b77d5fd4baac42deb0a), recopie ci-dessous sous un autre nom dans
-- le schema temporaire de la seance (jamais en production), et le nouveau, installe par la migration, sont appeles
-- sur les memes donnees, pour chaque appelant : direction (super-administrateur, administratrice), comptable,
-- enseignants, candidats (enseignant, famille, eleve adulte), tuteurs, eleve adulte. Le meme jsonb, octet pour octet.
-- Puis les droits : rien pour anon, l'execution pour authenticated seulement, la fonction interne fermee a tous.
-- A rejouer sur une base NEUVE apres toutes les migrations ; tout se passe dans une transaction annulee.
\set ON_ERROR_STOP on
\o /dev/null
BEGIN;

-- Un identifiant fictif : la cle en clair si elle est hexadecimale (les fils, les messages), sinon son empreinte.
CREATE FUNCTION pg_temp.u(p text) RETURNS uuid
LANGUAGE sql IMMUTABLE AS $$
  SELECT ('e9000000-0000-4000-8000-' || CASE WHEN p ~ '^[0-9a-f]{1,12}$' THEN pg_catalog.lpad(p, 12, '0')
                                             ELSE pg_catalog.substr(pg_catalog.md5(p), 1, 12) END)::uuid
$$;

CREATE FUNCTION pg_temp.qui(p_id uuid, p_role text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
  PERFORM pg_catalog.set_config('request.jwt.claims',
    pg_catalog.json_build_object('sub', p_id, 'role', 'authenticated', 'aal', 'aal2',
      'app_metadata', pg_catalog.json_build_object('role', p_role))::text, true);
END $$;

-- L'ancien corps de public.com_lister_fils (production, 17/12/2026).
CREATE FUNCTION pg_temp.lister_avant() RETURNS jsonb
LANGUAGE plpgsql STABLE AS $function$
DECLARE
  moi record;
  v_resultat jsonb;
BEGIN
  SELECT * INTO moi FROM private.com_appelant_msg();
  IF moi.id IS NULL THEN
    RAISE EXCEPTION 'COM-BACK-1 non autorise' USING ERRCODE = '42501';
  END IF;
  SELECT coalesce(pg_catalog.jsonb_agg(x.fil ORDER BY x.activite DESC, x.id DESC), '[]'::jsonb)
    INTO v_resultat
  FROM (
    SELECT f.id, coalesce(f.dernier_message_le, f.cree_le) AS activite,
           private.com_fil_json(f.id, moi.id, moi.role, moi.foyer) AS fil
    FROM public.com_fils f
    WHERE (f.partie_a_nature = 'profil' AND f.partie_a_id = moi.id)
       OR (f.partie_a_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
           AND f.partie_a_id = moi.foyer)
       OR (f.partie_a_nature = 'equipe' AND (moi.role = 'admin'
           OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement')))
       OR (f.partie_b_nature = 'profil' AND f.partie_b_id = moi.id)
       OR (f.partie_b_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
           AND f.partie_b_id = moi.foyer)
       OR (f.partie_b_nature = 'equipe' AND (moi.role = 'admin'
           OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement')))
    OFFSET 0
  ) x
  WHERE x.fil IS NOT NULL;
  RETURN v_resultat;
END;
$function$;

-- L'ancien corps de public.com_lister_fils_resume (production, 17/12/2026).
CREATE FUNCTION pg_temp.resume_avant(p_limite integer DEFAULT 50, p_avant_activite timestamptz DEFAULT NULL,
                                     p_avant_id uuid DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE AS $function$
DECLARE
  moi record;
  r record;
  v_fil jsonb;
  v_fils jsonb[] := '{}'::jsonb[];
BEGIN
  SELECT * INTO moi FROM private.com_appelant_msg();
  IF moi.id IS NULL THEN
    RAISE EXCEPTION 'COM-BACK-1 non autorise' USING ERRCODE = '42501';
  END IF;
  IF p_limite IS NULL OR p_limite < 1 OR p_limite > 200
     OR (p_avant_activite IS NULL) <> (p_avant_id IS NULL) THEN
    RAISE EXCEPTION 'COM-BACK-1 page invalide' USING ERRCODE = '22023';
  END IF;
  FOR r IN
    SELECT f.id
      FROM public.com_fils f
     WHERE ((f.partie_a_nature = 'profil' AND f.partie_a_id = moi.id)
            OR (f.partie_a_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
                AND f.partie_a_id = moi.foyer)
            OR (f.partie_a_nature = 'equipe' AND (moi.role = 'admin'
                OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement')))
            OR (f.partie_b_nature = 'profil' AND f.partie_b_id = moi.id)
            OR (f.partie_b_nature = 'foyer' AND moi.role = 'guardian' AND moi.foyer IS NOT NULL
                AND f.partie_b_id = moi.foyer)
            OR (f.partie_b_nature = 'equipe' AND (moi.role = 'admin'
                OR (moi.role = 'accountant' AND f.type_objet = 'profilPaiement'))))
       AND (p_avant_activite IS NULL
            OR (coalesce(f.dernier_message_le, f.cree_le), f.id) < (p_avant_activite, p_avant_id))
     ORDER BY coalesce(f.dernier_message_le, f.cree_le) DESC, f.id DESC
  LOOP
    v_fil := private.com_fil_json(r.id, moi.id, moi.role, moi.foyer);
    CONTINUE WHEN v_fil IS NULL;
    v_fils := v_fils || (v_fil || pg_catalog.jsonb_build_object('messages',
      CASE WHEN pg_catalog.jsonb_array_length(v_fil -> 'messages') > 0
           THEN pg_catalog.jsonb_build_array(v_fil -> 'messages' -> -1)
           ELSE '[]'::jsonb END));
    EXIT WHEN pg_catalog.cardinality(v_fils) >= p_limite;
  END LOOP;
  RETURN pg_catalog.to_jsonb(v_fils);
END;
$function$;

-- Donnees fictives (noms faits de syllabes), declencheurs coupes : chaque date est ecrite.
SET LOCAL session_replication_role = replica;
CREATE TEMP TABLE t0 AS SELECT pg_catalog.date_trunc('second', pg_catalog.now()) AS t;

INSERT INTO auth.users(id, email)
SELECT pg_temp.u(k), 'h9-' || k || '@test.invalid'
  FROM pg_catalog.unnest(ARRAY['a1','a2','a3','b1','b2','b3','k1','k2','k3','k4','k5','k6','d1','d2','e1','e2','e3']) k;
INSERT INTO public.households(id, timezone) VALUES
 (pg_temp.u('f1'), 'Europe/Paris'), (pg_temp.u('f2'), 'Europe/Paris'), (pg_temp.u('f3'), 'Europe/Paris'),
 (pg_temp.u('f5'), 'Europe/Paris'), (pg_temp.u('f6'), 'Europe/Paris');
INSERT INTO public.profiles(id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
 (pg_temp.u('a1'), 'H9-ADM-01', 'admin', NULL, 'Bariman', 'Kolo', 'active', 'male'),
 (pg_temp.u('a2'), 'H9-ADM-02', 'admin', NULL, 'Dilora', 'Same', 'active', 'female'),
 (pg_temp.u('a3'), 'H9-CPT-01', 'accountant', NULL, 'Mulen', 'Tavi', 'active', 'male'),
 (pg_temp.u('b1'), 'H9-ENS-01', 'teacher', NULL, 'Salima', 'Nore', 'provisional_active', 'female'),
 (pg_temp.u('b2'), 'H9-ENS-02', 'teacher', NULL, 'Kodar', 'Fesi', 'provisional_active', 'male'),
 (pg_temp.u('b3'), 'H9-ENS-03', 'teacher', NULL, 'Rikam', 'Zulo', 'disabled', 'male'),
 (pg_temp.u('k1'), 'H9-CAN-01', 'teacher', NULL, 'Teman', 'Holi', 'pending_kyc', 'male'),
 (pg_temp.u('k2'), 'H9-CAN-02', 'teacher', NULL, 'Lisma', 'Rado', 'pending_kyc', 'female'),
 (pg_temp.u('k3'), 'H9-CAN-03', 'teacher', NULL, 'Nofer', 'Sake', 'pending_kyc', 'male'),
 (pg_temp.u('k4'), 'H9-CAN-04', 'teacher', NULL, 'Fezun', 'Mito', 'pending_kyc', 'female'),
 (pg_temp.u('k5'), 'H9-CAN-05', 'guardian', pg_temp.u('f5'), 'Zuhal', 'Beno', 'pending_kyc', 'female'),
 (pg_temp.u('k6'), 'H9-CAN-06', 'student', pg_temp.u('f6'), 'Harid', 'Lumo', 'pending_kyc', 'male'),
 (pg_temp.u('d1'), 'H9-TUT-01', 'guardian', pg_temp.u('f1'), 'Kaman', 'Ribo', 'active', 'female'),
 (pg_temp.u('d2'), 'H9-TUT-02', 'guardian', pg_temp.u('f2'), 'Sorin', 'Dafe', 'active', 'male'),
 (pg_temp.u('e1'), 'H9-ELV-01', 'student', pg_temp.u('f1'), 'Bilo', 'Ribo', 'active', 'female'),
 (pg_temp.u('e2'), 'H9-ELV-02', 'student', pg_temp.u('f2'), 'Tano', 'Dafe', 'active', 'male'),
 (pg_temp.u('e3'), 'H9-ELV-03', 'student', pg_temp.u('f3'), 'Mirad', 'Kesa', 'active', 'male');
INSERT INTO public.student_profiles(profile_id, student_type, interface_mode) VALUES
 (pg_temp.u('e1'), 'minor', 'standard'), (pg_temp.u('e2'), 'minor', 'child'),
 (pg_temp.u('e3'), 'autonomous', 'standard'), (pg_temp.u('k6'), 'autonomous', 'standard');
INSERT INTO private.super_admin_kyc(profile_id) VALUES (pg_temp.u('a1'));
INSERT INTO private.comptes_officiels(profile_id, code) VALUES (pg_temp.u('a3'), 'staff')
ON CONFLICT DO NOTHING;
INSERT INTO public.groupes(id, teacher_id, type_public, seuil_max, libelle, weekday, hour_local, timezone_iana) VALUES
 (pg_temp.u('c1'), pg_temp.u('b1'), 'enfant', 5, 'Halu Un', 1, 9, 'Europe/Paris'),
 (pg_temp.u('c2'), pg_temp.u('b2'), 'enfant', 5, 'Halu Deux', 2, 10, 'Europe/Paris');
INSERT INTO public.groupe_membres(groupe_id, student_id) VALUES
 (pg_temp.u('c1'), pg_temp.u('e1')), (pg_temp.u('c1'), pg_temp.u('e3')), (pg_temp.u('c2'), pg_temp.u('e2'));

-- Candidatures : enseignant homme et femme en cours, enseignant en pause, enseignante refusee, famille refusee,
-- eleve adulte confirme, enseignant au compte ferme.
INSERT INTO public.candidatures(id, type_code, profile_id, genre, nom_complet, source, etape, issue, etat, en_pause,
                                pays_residence, recue_le, derniere_activite, reference)
SELECT pg_temp.u('q' || c.k), c.type_code, pg_temp.u(c.k), c.genre::public.gender, 'Nom Fictif ' || c.k,
       'lien_public', c.etape, c.issue,
       CASE c.etape WHEN 'prequalification' THEN 'en_examen' WHEN 'verifications' THEN 'entretien_planifie' END,
       c.pause, 'FR',
       (SELECT t FROM t0) - interval '20 days', (SELECT t FROM t0) - interval '1 day', 'CAND-9' || c.n
  FROM (VALUES ('k1', 'enseignant', 'male', 'prequalification', 'en_cours', false, 90001),
               ('k2', 'enseignant', 'female', 'verifications', 'en_cours', false, 90002),
               ('k3', 'enseignant', 'male', 'prequalification', 'en_cours', true, 90003),
               ('k4', 'enseignant', 'female', 'prequalification', 'refusee', false, 90004),
               ('k5', 'famille', 'female', 'prequalification', 'refusee', false, 90005),
               ('k6', 'eleve_adulte', 'male', 'confirmee', 'en_cours', false, 90006),
               ('b3', 'enseignant', 'male', 'confirmee', 'en_cours', false, 90007))
       AS c(k, type_code, genre, etape, issue, pause, n);

-- Les fils : chaque type, chaque nature de partie, des paires autorisees ou non, des dates d'il y a 2 a 12 jours.
INSERT INTO public.com_fils(id, type_objet, objet_id, partie_a_nature, partie_a_id, partie_b_nature, partie_b_id,
                            cree_le, dernier_message_le)
SELECT pg_temp.u(x.k), x.type_objet, x.objet, x.an, x.ai, x.bn, x.bi,
       (SELECT t FROM t0) - pg_catalog.make_interval(days => x.jours, hours => 2),
       CASE WHEN x.avec_message THEN (SELECT t FROM t0) - pg_catalog.make_interval(days => x.jours) END
  FROM (VALUES
    ('101', 'classe', pg_temp.u('c1'), 'foyer', pg_temp.u('f1'), 'profil', pg_temp.u('b1'), 2, true),
    ('102', 'classe', pg_temp.u('c1'), 'foyer', pg_temp.u('f1'), 'equipe', NULL::uuid, 3, true),
    ('103', 'classe', pg_temp.u('c1'), 'profil', pg_temp.u('e3'), 'profil', pg_temp.u('b1'), 4, true),
    ('104', 'classe', pg_temp.u('c2'), 'profil', pg_temp.u('b2'), 'equipe', NULL, 5, true),
    ('105', 'eleve', pg_temp.u('e2'), 'foyer', pg_temp.u('f2'), 'profil', pg_temp.u('b2'), 6, true),
    ('106', 'eleve', pg_temp.u('e3'), 'profil', pg_temp.u('e3'), 'profil', pg_temp.u('b1'), 7, false),
    ('107', 'dossier', pg_temp.u('b1'), 'profil', pg_temp.u('b1'), 'equipe', NULL, 8, true),
    ('108', 'profilPaiement', pg_temp.u('b2'), 'profil', pg_temp.u('b2'), 'equipe', NULL, 9, true),
    ('109', 'classe', pg_temp.u('c2'), 'foyer', pg_temp.u('f2'), 'equipe', NULL, 10, true),
    ('110', 'classe', pg_temp.u('c2'), 'profil', pg_temp.u('e3'), 'profil', pg_temp.u('b2'), 11, true),
    ('111', 'remplacement', pg_temp.u('c1'), 'profil', pg_temp.u('b2'), 'equipe', NULL, 12, true),
    ('112', 'classe', pg_temp.u('c1'), 'profil', pg_temp.u('b3'), 'equipe', NULL, 3, true),
    ('121', 'candidature', pg_temp.u('qk1'), 'profil', pg_temp.u('k1'), 'equipe', NULL, 2, true),
    ('122', 'candidature', pg_temp.u('qk2'), 'profil', pg_temp.u('k2'), 'equipe', NULL, 3, true),
    ('123', 'candidature', pg_temp.u('qk3'), 'profil', pg_temp.u('k3'), 'equipe', NULL, 4, true),
    ('124', 'candidature', pg_temp.u('qk4'), 'profil', pg_temp.u('k4'), 'equipe', NULL, 5, true),
    ('125', 'candidature', pg_temp.u('qk5'), 'profil', pg_temp.u('k5'), 'equipe', NULL, 6, true),
    ('126', 'candidature', pg_temp.u('qk6'), 'profil', pg_temp.u('k6'), 'equipe', NULL, 7, false),
    ('127', 'candidature', pg_temp.u('qb3'), 'profil', pg_temp.u('b3'), 'equipe', NULL, 8, true),
    ('128', 'candidature', pg_temp.u('qk1'), 'profil', pg_temp.u('k2'), 'equipe', NULL, 9, true),
    ('129', 'candidature', pg_temp.u('q00'), 'profil', pg_temp.u('k1'), 'equipe', NULL, 10, true)
  ) AS x(k, type_objet, objet, an, ai, bn, bi, jours, avec_message);
-- Deux fils de la meme heure (l'ordre se departage par l'identifiant).
UPDATE public.com_fils SET dernier_message_le = (SELECT dernier_message_le FROM public.com_fils WHERE id = pg_temp.u('101'))
 WHERE id = pg_temp.u('121');

-- Les messages : trois par fil a message, d'auteurs varies (partie A, partie B, direction, Praxis, comptable).
INSERT INTO public.com_messages(id, fil_id, auteur_id, cle_idempotence, texte, envoye_le)
SELECT pg_temp.u(f.k || n), f.id,
       CASE n WHEN 1 THEN coalesce(CASE f.partie_a_nature WHEN 'profil' THEN f.partie_a_id END,
                                   (SELECT p.id FROM public.profiles p
                                     WHERE p.household_id = f.partie_a_id AND p.role = 'guardian'))
              WHEN 2 THEN coalesce(f.partie_b_id, pg_temp.u('a1'))
              ELSE CASE WHEN f.partie_b_nature = 'equipe' AND f.k IN ('102', '121')
                        THEN '9ae15000-0000-4000-8000-000000000001'::uuid
                        WHEN f.k = '108' THEN pg_temp.u('a3')
                        WHEN f.partie_b_nature = 'equipe' THEN pg_temp.u('a2')
                        ELSE coalesce(f.partie_b_id, pg_temp.u('a3')) END END,
       pg_temp.u('9' || f.k || n),
       CASE WHEN f.k = '103' AND n = 2 THEN ' [image] '
            WHEN f.k = '104' AND n = 1 THEN '[image]'
            ELSE 'Message fictif ' || n || ' du fil ' || f.k END,
       f.dernier_message_le - pg_catalog.make_interval(mins => (3 - n) * 10)
  FROM (SELECT x.*, pg_catalog.right(x.id::text, 3) AS k FROM public.com_fils x
         WHERE x.id::text LIKE 'e9000000-%' AND x.dernier_message_le IS NOT NULL) f
 CROSS JOIN pg_catalog.generate_series(1, 3) n;

-- Images : confirmee, confirmee expiree, en attente (de son auteur, d'un autre, abandonnee), retiree confirmee,
-- retiree sans confirmation ; et le message « [image] » sans image (cache).
INSERT INTO public.com_message_images(message_id, fil_id, auteur, cle_r2, cle_miniature, mime, mime_miniature,
                                      largeur, hauteur, octets, octets_miniature, couleur_moyenne, etat,
                                      confirmee_le, abandon_demande_le, cree_le, expire_le, supprimee_le)
SELECT m.id, m.fil_id, m.auteur_id, 'fils/' || m.fil_id || '/i.jpg', 'fils/' || m.fil_id || '/m.jpg',
       'image/jpeg', 'image/webp', 800, 600, 1000, 100, i.couleur, i.etat, i.confirmee, i.abandon,
       m.envoye_le, i.expire, CASE WHEN i.etat = 'supprimee' THEN (SELECT t FROM t0) - interval '1 day' END
  FROM (VALUES
    ('1011', 'confirmee', '#a0b1c2', (SELECT t FROM t0) - interval '2 days', NULL::timestamptz, (SELECT t FROM t0) + interval '30 days'),
    ('1012', 'confirmee', NULL, (SELECT t FROM t0) - interval '2 days', NULL, (SELECT t FROM t0) - interval '1 hour'),
    ('1032', 'en_attente', NULL, NULL, NULL, (SELECT t FROM t0) + interval '30 days'),
    ('1041', 'confirmee', '#00ff00', (SELECT t FROM t0) - interval '5 days', NULL, (SELECT t FROM t0) + interval '30 days'),
    ('1013', 'en_attente', NULL, NULL, NULL, (SELECT t FROM t0) + interval '30 days'),
    ('1051', 'en_attente', NULL, NULL, (SELECT t FROM t0) - interval '1 hour', (SELECT t FROM t0) + interval '30 days'),
    ('1072', 'supprimee', NULL, (SELECT t FROM t0) - interval '8 days', NULL, (SELECT t FROM t0) + interval '30 days'),
    ('1073', 'supprimee', NULL, NULL, NULL, (SELECT t FROM t0) + interval '30 days'),
    ('1211', 'confirmee', '#123456', (SELECT t FROM t0) - interval '2 days', NULL, (SELECT t FROM t0) + interval '30 days')
  ) AS i(k, etat, couleur, confirmee, abandon, expire)
  JOIN public.com_messages m ON m.id = pg_temp.u(i.k);

-- Coeurs : de la direction, d'un tuteur, un retire.
INSERT INTO public.com_message_coeurs(message_id, auteur, cree_le, retire_le)
SELECT pg_temp.u(c.k), pg_temp.u(c.qui), (SELECT t FROM t0) - interval '1 day', c.retire
  FROM (VALUES ('1011', 'a1', NULL::timestamptz), ('1011', 'd1', NULL), ('1012', 'a1', (SELECT t FROM t0) - interval '1 hour'),
               ('1022', 'a2', NULL), ('1211', 'a1', NULL), ('1053', 'd2', NULL), ('1072', 'b1', NULL))
       AS c(k, qui, retire)
 WHERE EXISTS (SELECT 1 FROM public.com_messages m WHERE m.id = pg_temp.u(c.k));

-- Lectures : la partie A jusqu'au deuxieme message, la direction sur quelques fils, un tuteur et un enseignant.
INSERT INTO public.com_lectures(fil_id, profile_id, lu_jusqu_au)
SELECT f.id, f.partie_a_id, f.dernier_message_le - interval '15 minutes'
  FROM public.com_fils f WHERE f.id::text LIKE 'e9000000-%' AND f.partie_a_nature = 'profil'
   AND f.dernier_message_le IS NOT NULL;
INSERT INTO public.com_lectures(fil_id, profile_id, lu_jusqu_au) VALUES
 (pg_temp.u('101'), pg_temp.u('d1'), (SELECT t FROM t0) - interval '2 days 25 minutes'),
 (pg_temp.u('101'), pg_temp.u('b1'), (SELECT t FROM t0) - interval '2 days'),
 (pg_temp.u('102'), pg_temp.u('a2'), (SELECT t FROM t0) - interval '3 days'),
 (pg_temp.u('121'), pg_temp.u('a1'), (SELECT t FROM t0) - interval '2 days 15 minutes'),
 (pg_temp.u('122'), pg_temp.u('a3'), (SELECT t FROM t0) - interval '3 days'),
 (pg_temp.u('108'), pg_temp.u('a3'), (SELECT t FROM t0) - interval '9 days 25 minutes'),
 (pg_temp.u('105'), pg_temp.u('d2'), (SELECT t FROM t0) - interval '6 days');
SET LOCAL session_replication_role = origin;
ANALYZE public.com_fils, public.com_messages, public.com_lectures, public.com_message_images, public.com_message_coeurs;

-- Les appelants.
CREATE TEMP TABLE appelants(qui text PRIMARY KEY, id uuid, role text);
INSERT INTO appelants VALUES
 ('a1 direction super', pg_temp.u('a1'), 'admin'),
 ('a2 direction', pg_temp.u('a2'), 'admin'),
 ('a3 comptable', pg_temp.u('a3'), 'accountant'),
 ('b1 enseignante', pg_temp.u('b1'), 'teacher'),
 ('b2 enseignant', pg_temp.u('b2'), 'teacher'),
 ('b3 compte ferme', pg_temp.u('b3'), 'teacher'),
 ('k1 candidat', pg_temp.u('k1'), 'teacher'),
 ('k2 candidate', pg_temp.u('k2'), 'teacher'),
 ('k3 candidat en pause', pg_temp.u('k3'), 'teacher'),
 ('k5 candidate famille', pg_temp.u('k5'), 'guardian'),
 ('k6 candidat adulte', pg_temp.u('k6'), 'student'),
 ('d1 tutrice', pg_temp.u('d1'), 'guardian'),
 ('d2 tuteur', pg_temp.u('d2'), 'guardian'),
 ('e3 eleve adulte', pg_temp.u('e3'), 'student');

CREATE TEMP TABLE resultats(qui text, appel text, avant jsonb, apres jsonb, erreur_avant text, erreur_apres text);

CREATE FUNCTION pg_temp.essai(p_qui text, p_appel text, p_avant text, p_apres text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_avant jsonb; v_apres jsonb; e_avant text; e_apres text;
BEGIN
  BEGIN EXECUTE 'SELECT ' || p_avant INTO v_avant;
  EXCEPTION WHEN OTHERS THEN e_avant := SQLSTATE || ' ' || SQLERRM; END;
  BEGIN EXECUTE 'SELECT ' || p_apres INTO v_apres;
  EXCEPTION WHEN OTHERS THEN e_apres := SQLSTATE || ' ' || SQLERRM; END;
  INSERT INTO resultats VALUES (p_qui, p_appel, v_avant, v_apres, e_avant, e_apres);
END $$;

DO $comparer$
DECLARE
  c record;
  v_page jsonb;
  v_der jsonb;
  v_curseur text;
  v_tour int;
  t text;
BEGIN
  FOR c IN SELECT * FROM appelants ORDER BY qui LOOP
    PERFORM pg_temp.qui(c.id, c.role);
    PERFORM pg_temp.essai(c.qui, 'lister', 'pg_temp.lister_avant()', 'public.com_lister_fils()');
    FOREACH t IN ARRAY ARRAY['1', '2', '3', '7', '50', '200'] LOOP
      PERFORM pg_temp.essai(c.qui, 'resume ' || t, 'pg_temp.resume_avant(' || t || ')',
                            'public.com_lister_fils_resume(' || t || ')');
    END LOOP;
    -- Les pages de deux fils, de curseur en curseur, jusqu'a la fin.
    v_curseur := NULL;
    v_tour := 0;
    LOOP
      v_tour := v_tour + 1;
      EXIT WHEN v_tour > 20;
      PERFORM pg_temp.essai(c.qui, 'page ' || v_tour,
        'pg_temp.resume_avant(2' || coalesce(v_curseur, '') || ')',
        'public.com_lister_fils_resume(2' || coalesce(v_curseur, '') || ')');
      SELECT r.apres INTO v_page FROM resultats r WHERE r.qui = c.qui AND r.appel = 'page ' || v_tour;
      EXIT WHEN v_page IS NULL OR pg_catalog.jsonb_array_length(v_page) = 0;
      v_der := v_page -> -1;
      v_curseur := ', ' || pg_catalog.quote_literal(coalesce(v_der ->> 'dernier_message_le', v_der ->> 'cree_le'))
                   || '::timestamptz, ' || pg_catalog.quote_literal(v_der ->> 'id') || '::uuid';
    END LOOP;
    -- Les refus : page invalide, curseur incomplet.
    PERFORM pg_temp.essai(c.qui, 'resume 0', 'pg_temp.resume_avant(0)', 'public.com_lister_fils_resume(0)');
    PERFORM pg_temp.essai(c.qui, 'resume 201', 'pg_temp.resume_avant(201)', 'public.com_lister_fils_resume(201)');
    PERFORM pg_temp.essai(c.qui, 'curseur incomplet', 'pg_temp.resume_avant(5, now(), NULL)',
                          'public.com_lister_fils_resume(5, now(), NULL)');
  END LOOP;
  -- Sans personne : refus.
  PERFORM pg_temp.qui(NULL, NULL);
  PERFORM pg_temp.essai('personne', 'lister', 'pg_temp.lister_avant()', 'public.com_lister_fils()');
  PERFORM pg_temp.essai('personne', 'resume 50', 'pg_temp.resume_avant(50)', 'public.com_lister_fils_resume(50)');
END $comparer$;

\o
DO $verdict$
DECLARE
  v record;
  n_cas int;
  n_fils int;
BEGIN
  FOR v IN SELECT * FROM resultats LOOP
    IF v.avant::text IS DISTINCT FROM v.apres::text OR v.erreur_avant IS DISTINCT FROM v.erreur_apres THEN
      RAISE EXCEPTION 'H9 ROUGE : % / % : avant % (%), apres % (%)',
        v.qui, v.appel, v.avant, v.erreur_avant, v.apres, v.erreur_apres;
    END IF;
  END LOOP;
  SELECT pg_catalog.count(*), coalesce(pg_catalog.sum(pg_catalog.jsonb_array_length(r.apres)), 0)
    INTO n_cas, n_fils FROM resultats r WHERE r.appel = 'lister' AND r.erreur_apres IS NULL;
  -- Le jeu n'est pas vide : chaque appelant a un compte ouvert sauf b3, et la liste rend des fils.
  IF n_fils < 40 THEN
    RAISE EXCEPTION 'H9 ROUGE : jeu trop maigre (% fils au total)', n_fils;
  END IF;
  IF (SELECT pg_catalog.count(*) FROM resultats WHERE erreur_apres LIKE '42501%') < 3 THEN
    RAISE EXCEPTION 'H9 ROUGE : les refus d''un appelant sans compte n''ont pas ete essayes';
  END IF;
  IF (SELECT pg_catalog.count(*) FROM resultats WHERE erreur_apres LIKE '22023%') < 3 * (SELECT pg_catalog.count(*) FROM appelants) - 9 THEN
    RAISE EXCEPTION 'H9 ROUGE : les pages invalides n''ont pas ete refusees';
  END IF;
  -- Les cas qui comptent ont du contenu : une image visible, une image cachee, un coeur, un compte officiel.
  IF NOT EXISTS (SELECT 1 FROM resultats r WHERE r.qui = 'a1 direction super' AND r.appel = 'lister'
                  AND r.apres::text LIKE '%"couleur_moyenne": "#123456"%'
                  AND r.apres::text LIKE '%"compte_officiel": "staff"%' AND r.apres::text LIKE '%"aime_par_moi": true%') THEN
    RAISE EXCEPTION 'H9 ROUGE : la liste de la direction ne montre pas les cas attendus';
  END IF;
  RAISE NOTICE 'H9 OK : % appels identiques avant et apres (% listes, % fils lus dans les listes completes)',
    (SELECT pg_catalog.count(*) FROM resultats), n_cas, n_fils;
END $verdict$;

-- Les droits : authenticated execute les deux listes, anon rien, la fonction interne n'est ouverte a personne.
DO $droits$
DECLARE
  f regprocedure;
BEGIN
  FOREACH f IN ARRAY ARRAY['public.com_lister_fils()'::regprocedure,
                           'public.com_lister_fils_resume(integer,timestamp with time zone,uuid)'::regprocedure] LOOP
    IF NOT pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('public', f, 'EXECUTE') THEN
      RAISE EXCEPTION 'H9 ROUGE : droits EXECUTE de %', f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = f AND p.prosecdef
                     AND p.proconfig = ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'H9 ROUGE : % sans SECURITY DEFINER a search_path vide', f;
    END IF;
    IF pg_catalog.strpos((SELECT p.prosrc FROM pg_catalog.pg_proc p WHERE p.oid = f), 'private.com_fils_lot(') = 0 THEN
      RAISE EXCEPTION 'H9 ROUGE : % ne passe pas par private.com_fils_lot (migration absente)', f;
    END IF;
  END LOOP;
  f := 'private.com_fils_lot(uuid,text,uuid,integer,timestamp with time zone,uuid,boolean)'::regprocedure;
  IF pg_catalog.has_function_privilege('authenticated', f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('public', f, 'EXECUTE')
     OR pg_catalog.has_function_privilege('service_role', f, 'EXECUTE') THEN
    RAISE EXCEPTION 'H9 ROUGE : private.com_fils_lot est ouverte';
  END IF;
  IF (SELECT p.prosecdef FROM pg_catalog.pg_proc p WHERE p.oid = f) THEN
    RAISE EXCEPTION 'H9 ROUGE : private.com_fils_lot ne doit pas etre SECURITY DEFINER';
  END IF;
  IF pg_catalog.has_function_privilege('agent_ro', 'public.com_lister_fils()'::regprocedure, 'EXECUTE') THEN
    RAISE EXCEPTION 'H9 ROUGE : agent_ro execute com_lister_fils';
  END IF;
  RAISE NOTICE 'H9 OK : droits des deux listes et de la fonction interne';
END $droits$;

-- Par le role authenticated (comme PostgREST) : la nouvelle liste repond, sans droit sur le schema private.
SELECT pg_catalog.set_config('h9.tuteur', pg_temp.u('d1')::text, true);
SET LOCAL ROLE authenticated;
DO $role$
DECLARE v jsonb;
BEGIN
  PERFORM pg_catalog.set_config('request.jwt.claim.sub', pg_catalog.current_setting('h9.tuteur'), true);
  PERFORM pg_catalog.set_config('request.jwt.claims', pg_catalog.json_build_object(
    'sub', pg_catalog.current_setting('h9.tuteur'), 'role', 'authenticated', 'aal', 'aal2',
    'app_metadata', pg_catalog.json_build_object('role', 'guardian'))::text, true);
  v := public.com_lister_fils_resume(50);
  IF pg_catalog.jsonb_array_length(v) < 2 THEN
    RAISE EXCEPTION 'H9 ROUGE : la liste du tuteur, lue par authenticated, est vide';
  END IF;
  RAISE NOTICE 'H9 OK : la liste se lit par authenticated (% fils)', pg_catalog.jsonb_array_length(v);
END $role$;
RESET ROLE;

ROLLBACK;
