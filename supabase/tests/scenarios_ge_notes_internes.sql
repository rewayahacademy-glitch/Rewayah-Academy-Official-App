-- Scenarios d'acceptation SQL de GE NOTES-INTERNES (20261210132000_ge_notes_internes.sql, decision C3).
-- Sur un Postgres nu, apres stub_auth.sql et TOUTES les migrations. Tout dans une transaction annulee a la fin.
-- Personnes fictives.

BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('9f000000-0000-0000-0000-000000000001', 'ni-admin@example.test'),
  ('9f000000-0000-0000-0000-000000000002', 'ni-associe@example.test'),
  ('9f000000-0000-0000-0000-000000000003', 'ni-compta@example.test'),
  ('9f000000-0000-0000-0000-000000000004', 'ni-tuteur@example.test'),
  ('9f000000-0000-0000-0000-000000000005', 'ni-eleve@example.test'),
  ('9f000000-0000-0000-0000-000000000006', 'ni-associe2@example.test'),
  ('9f000000-0000-0000-0000-000000000007', 'ni-eleve2@example.test');
INSERT INTO public.households (id, timezone) VALUES
  ('9fffffff-0000-0000-0000-00000000000a', 'Europe/Paris'),
  ('9fffffff-0000-0000-0000-00000000000b', 'Europe/Paris');
INSERT INTO public.profiles (id, immutable_id, role, household_id, first_name, last_name, account_status, gender) VALUES
  ('9f000000-0000-0000-0000-000000000001', 'NI-ADMIN-000001', 'admin', '9fffffff-0000-0000-0000-00000000000b', 'Nadia', 'Cherif', 'active', 'female'),
  ('9f000000-0000-0000-0000-000000000002', 'NI-ASSOC-000001', 'associe', '9fffffff-0000-0000-0000-00000000000b', 'Karim', 'Benali', 'active', 'male'),
  ('9f000000-0000-0000-0000-000000000003', 'NI-COMPT-000001', 'accountant', '9fffffff-0000-0000-0000-00000000000b', 'Omar', 'Sow', 'active', 'male'),
  ('9f000000-0000-0000-0000-000000000004', 'NI-GUARD-000001', 'guardian', '9fffffff-0000-0000-0000-00000000000a', 'Aminata', 'Sarr', 'active', 'female'),
  ('9f000000-0000-0000-0000-000000000005', 'NI-STUD-000001', 'student', '9fffffff-0000-0000-0000-00000000000a', 'Yacine', 'Sarr', 'active', NULL),
  ('9f000000-0000-0000-0000-000000000006', 'NI-ASSOC-000002', 'associe', '9fffffff-0000-0000-0000-00000000000b', 'Lina', 'Haddad', 'active', 'female'),
  ('9f000000-0000-0000-0000-000000000007', 'NI-STUD-000002', 'student', '9fffffff-0000-0000-0000-00000000000a', 'Samba', 'Sarr', 'active', NULL);
UPDATE public.households SET primary_guardian_id = '9f000000-0000-0000-0000-000000000004'
 WHERE id = '9fffffff-0000-0000-0000-00000000000a';
INSERT INTO public.student_profiles (profile_id, student_type) VALUES
  ('9f000000-0000-0000-0000-000000000005', 'minor'),
  ('9f000000-0000-0000-0000-000000000007', 'minor');

CREATE FUNCTION pg_temp.moi(p_id uuid, p_role text) RETURNS void LANGUAGE sql AS $$
  SELECT set_config('test.uid', coalesce(p_id::text, ''), true),
         set_config('test.jwt', jsonb_build_object('sub', p_id::text, 'role', 'authenticated',
                  'app_metadata', jsonb_build_object('role', p_role))::text, true);
$$;
CREATE FUNCTION pg_temp.admin() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9f000000-0000-0000-0000-000000000001', 'admin') $$;
CREATE FUNCTION pg_temp.associe() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9f000000-0000-0000-0000-000000000002', 'associe') $$;
CREATE FUNCTION pg_temp.associe2() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9f000000-0000-0000-0000-000000000006', 'associe') $$;
CREATE FUNCTION pg_temp.compta() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9f000000-0000-0000-0000-000000000003', 'accountant') $$;
CREATE FUNCTION pg_temp.tuteur() RETURNS void LANGUAGE sql AS $$ SELECT pg_temp.moi('9f000000-0000-0000-0000-000000000004', 'guardian') $$;

-- 1. Le catalogue et la table --------------------------------------------------------------------------------
DO $s1$
BEGIN
  IF NOT (SELECT disponible FROM private.capacites_catalogue WHERE code = 'eleves.noter') THEN
    RAISE EXCEPTION 'S1 : eleves.noter doit etre disponible';
  END IF;
  IF (SELECT count(*) FROM private.gestes_catalogue WHERE lot = 'NOTES-INTERNES' AND agent = 'jamais') <> 3 THEN
    RAISE EXCEPTION 'S1 : 3 gestes, agent jamais';
  END IF;
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = 'private.notes_eleve'::regclass) THEN
    RAISE EXCEPTION 'S1 : RLS inactive';
  END IF;
  RAISE NOTICE 'S1 ok : catalogue et table';
END
$s1$;

-- 2. Nominal : l'associe ajoute, la liste le montre avec son nom d'equipe ---------------------------------------
SELECT pg_temp.associe();
DO $s2$
DECLARE
  v jsonb;
  l jsonb;
BEGIN
  v := public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', '  A relancer la famille pour le paiement.  ',
                                 '9f100000-0000-0000-0000-000000000001');
  IF NOT (v ->> 'ok')::boolean OR v ->> 'code' <> 'fait' OR v ->> 'message' <> 'ge.codes.fait' OR (v ->> 'rejoue')::boolean THEN
    RAISE EXCEPTION 'S2 : reponse inattendue %', v;
  END IF;
  IF v -> 'donnees' ->> 'noteId' IS NULL THEN RAISE EXCEPTION 'S2 : noteId manquant'; END IF;
  l := public.lister_notes_eleve('9f000000-0000-0000-0000-000000000005');
  IF NOT (l ->> 'ok')::boolean OR jsonb_array_length(l -> 'donnees' -> 'notes') <> 1 OR l -> 'donnees' -> 'curseur' <> 'null'::jsonb THEN
    RAISE EXCEPTION 'S2 : liste inattendue %', l;
  END IF;
  IF l -> 'donnees' -> 'notes' -> 0 ->> 'texte' <> 'A relancer la famille pour le paiement.'
     OR l -> 'donnees' -> 'notes' -> 0 -> 'auteur' ->> 'nom' <> 'Karim Benali'
     OR NOT (l -> 'donnees' -> 'notes' -> 0 ->> 'retirable')::boolean
     OR l -> 'donnees' -> 'notes' -> 0 ? 'curseur' THEN
    RAISE EXCEPTION 'S2 : note mal formee %', l;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.ge_journal WHERE geste = 'ajouter_note_eleve' AND issue = 'fait'
                  AND cible_id = '9f000000-0000-0000-0000-000000000005' AND details::text NOT LIKE '%relancer%') THEN
    RAISE EXCEPTION 'S2 : journal absent ou contenant le texte';
  END IF;
  RAISE NOTICE 'S2 ok : nominal';
END
$s2$;

-- 3. Idempotence : meme cle, meme geste = meme reponse (rejoue), une seule note ; meme cle, autre texte = refus ------
DO $s3$
DECLARE
  v jsonb;
BEGIN
  v := public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', 'A relancer la famille pour le paiement.',
                                 '9f100000-0000-0000-0000-000000000001');
  IF NOT (v ->> 'rejoue')::boolean OR v ->> 'code' <> 'fait' THEN RAISE EXCEPTION 'S3 : rejeu attendu %', v; END IF;
  IF (SELECT count(*) FROM private.notes_eleve WHERE eleve_id = '9f000000-0000-0000-0000-000000000005') <> 1 THEN
    RAISE EXCEPTION 'S3 : le rejeu a cree une seconde note';
  END IF;
  v := public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', 'Un autre texte.', '9f100000-0000-0000-0000-000000000001');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'cle_deja_utilisee' THEN RAISE EXCEPTION 'S3 : cle_deja_utilisee attendu %', v; END IF;
  RAISE NOTICE 'S3 ok : idempotence';
END
$s3$;

-- 4. Texte vide, trop long, eleve inconnu, cle invalide ---------------------------------------------------------
DO $s4$
DECLARE
  v jsonb;
BEGIN
  v := public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', '   ', '9f100000-0000-0000-0000-000000000002');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'parametre_invalide' OR v -> 'params' ->> 'champ' <> 'texte' THEN
    RAISE EXCEPTION 'S4 : texte vide %', v;
  END IF;
  v := public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', repeat('x', 2001), '9f100000-0000-0000-0000-000000000003');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'parametre_invalide' THEN RAISE EXCEPTION 'S4 : texte trop long %', v; END IF;
  v := public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', repeat('x', 2000), '9f100000-0000-0000-0000-000000000004');
  IF NOT (v ->> 'ok')::boolean THEN RAISE EXCEPTION 'S4 : 2000 signes doivent passer %', v; END IF;
  v := public.ajouter_note_eleve(gen_random_uuid(), 'Texte.', '9f100000-0000-0000-0000-000000000005');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'introuvable' THEN RAISE EXCEPTION 'S4 : eleve inconnu %', v; END IF;
  -- Un refus n'est pas enregistre : la meme cle corrigee passe.
  v := public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', 'Corrige.', '9f100000-0000-0000-0000-000000000002');
  IF NOT (v ->> 'ok')::boolean THEN RAISE EXCEPTION 'S4 : la cle d''un refus doit rester libre %', v; END IF;
  BEGIN
    PERFORM public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', 'Texte.', 'pas-un-uuid');
    RAISE EXCEPTION 'S4 : cle invalide acceptee';
  EXCEPTION WHEN SQLSTATE '22023' THEN NULL;
  END;
  BEGIN
    PERFORM public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', 'Texte.', NULL);
    RAISE EXCEPTION 'S4 : cle nulle acceptee';
  EXCEPTION WHEN SQLSTATE '22023' THEN NULL;
  END;
  RAISE NOTICE 'S4 ok : bornes du texte, eleve inconnu, cle';
END
$s4$;

-- 5. Refus sans capacite : comptable, tuteur ; capacite retiree a un associe ---------------------------------------
SELECT pg_temp.compta();
DO $s5a$
BEGIN
  BEGIN
    PERFORM public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', 'Texte.', '9f100000-0000-0000-0000-000000000010');
    RAISE EXCEPTION 'S5 : le comptable ajoute';
  EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
  END;
  BEGIN
    PERFORM public.lister_notes_eleve('9f000000-0000-0000-0000-000000000005');
    RAISE EXCEPTION 'S5 : le comptable lit';
  EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
  END;
END
$s5a$;
SELECT pg_temp.tuteur();
DO $s5b$
BEGIN
  BEGIN
    PERFORM public.lister_notes_eleve('9f000000-0000-0000-0000-000000000005');
    RAISE EXCEPTION 'S5 : le tuteur lit les notes de son enfant';
  EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
  END;
  BEGIN
    PERFORM public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000005', 'Texte.', '9f100000-0000-0000-0000-000000000011');
    RAISE EXCEPTION 'S5 : le tuteur ecrit';
  EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
  END;
  BEGIN
    PERFORM public.retirer_note_eleve(gen_random_uuid(), 'motif valable', '9f100000-0000-0000-0000-000000000012');
    RAISE EXCEPTION 'S5 : le tuteur retire';
  EXCEPTION WHEN SQLSTATE '42501' THEN NULL;
  END;
  RAISE NOTICE 'S5 ok : refus sans capacite';
END
$s5b$;
-- La table n'est lisible par aucun role de l'API, meme pour le tuteur de l'eleve (rien ne la rend visible d'une famille).
SET LOCAL ROLE authenticated;
DO $s5c$
BEGIN
  BEGIN
    PERFORM 1 FROM private.notes_eleve;
    RAISE EXCEPTION 'S5 : authenticated lit la table';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END
$s5c$;
RESET ROLE;
DO $s5d$
BEGIN
  IF has_table_privilege('anon', 'private.notes_eleve', 'SELECT') OR has_table_privilege('service_role', 'private.notes_eleve', 'SELECT')
     OR has_function_privilege('anon', 'public.lister_notes_eleve(uuid,text,integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'S5 : droits trop larges';
  END IF;
  RAISE NOTICE 'S5 ok : aucune note visible d''une famille ni de l''API';
END
$s5d$;

-- 6. Retrait : un autre collaborateur refuse, l'auteur et le super administrateur passent ------------------------
SELECT pg_temp.associe2();
DO $s6a$
DECLARE
  v jsonb;
  v_note uuid := (SELECT id FROM private.notes_eleve WHERE texte = 'Corrige.');
BEGIN
  v := public.retirer_note_eleve(v_note, 'Pas la mienne', '9f100000-0000-0000-0000-000000000020');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'non_auteur' THEN RAISE EXCEPTION 'S6 : non_auteur attendu %', v; END IF;
  IF (SELECT retiree_le FROM private.notes_eleve WHERE id = v_note) IS NOT NULL THEN RAISE EXCEPTION 'S6 : note retiree par un autre'; END IF;
  v := public.lister_notes_eleve('9f000000-0000-0000-0000-000000000005');
  IF (v -> 'donnees' -> 'notes' -> 0 ->> 'retirable')::boolean THEN RAISE EXCEPTION 'S6 : retirable devrait etre faux'; END IF;
  v := public.retirer_note_eleve(v_note, 'ab', '9f100000-0000-0000-0000-000000000021');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'motif_requis' THEN RAISE EXCEPTION 'S6 : motif_requis attendu %', v; END IF;
  v := public.retirer_note_eleve(gen_random_uuid(), 'motif valable', '9f100000-0000-0000-0000-000000000022');
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'introuvable' THEN RAISE EXCEPTION 'S6 : introuvable attendu %', v; END IF;
END
$s6a$;
SELECT pg_temp.associe();
DO $s6b$
DECLARE
  v jsonb;
  v_note uuid := (SELECT id FROM private.notes_eleve WHERE texte = 'Corrige.');
BEGIN
  v := public.retirer_note_eleve(v_note, 'Note ecrite par erreur', '9f100000-0000-0000-0000-000000000023');
  IF NOT (v ->> 'ok')::boolean OR v ->> 'code' <> 'fait' THEN RAISE EXCEPTION 'S6 : retrait par l''auteur %', v; END IF;
  IF (SELECT retiree_le FROM private.notes_eleve WHERE id = v_note) IS NULL THEN RAISE EXCEPTION 'S6 : retrait non date'; END IF;
  -- jamais de suppression physique, jamais listee
  IF NOT EXISTS (SELECT 1 FROM private.notes_eleve WHERE id = v_note) THEN RAISE EXCEPTION 'S6 : ligne supprimee'; END IF;
  IF EXISTS (SELECT 1 FROM jsonb_array_elements(public.lister_notes_eleve('9f000000-0000-0000-0000-000000000005') -> 'donnees' -> 'notes') e
              WHERE e ->> 'id' = v_note::text) THEN RAISE EXCEPTION 'S6 : note retiree encore listee'; END IF;
  v := public.retirer_note_eleve(v_note, 'Encore une fois', '9f100000-0000-0000-0000-000000000024');
  IF NOT (v ->> 'ok')::boolean OR v ->> 'code' <> 'deja_fait' THEN RAISE EXCEPTION 'S6 : deja_fait attendu %', v; END IF;
END
$s6b$;
SELECT pg_temp.admin();
DO $s6c$
DECLARE
  v jsonb;
  v_note uuid := (SELECT id FROM private.notes_eleve WHERE texte = 'A relancer la famille pour le paiement.');
BEGIN
  v := public.retirer_note_eleve(v_note, 'Decision de la direction', '9f100000-0000-0000-0000-000000000025');
  IF NOT (v ->> 'ok')::boolean THEN RAISE EXCEPTION 'S6 : le super administrateur doit pouvoir retirer %', v; END IF;
  RAISE NOTICE 'S6 ok : retrait';
END
$s6c$;

-- 7. Pagination : 5 notes, pages de 2, ordre stable, sans doublon ni trou ---------------------------------------------
SELECT pg_temp.associe();
DO $s7$
DECLARE
  i integer;
  v jsonb;
  v_vus text[] := ARRAY[]::text[];
  v_curs text := NULL;
  v_pages integer := 0;
  e jsonb;
BEGIN
  FOR i IN 1..5 LOOP
    PERFORM public.ajouter_note_eleve('9f000000-0000-0000-0000-000000000007', 'Note numero ' || i,
                                      ('9f200000-0000-0000-0000-00000000000' || i)::text);
  END LOOP;
  LOOP
    v := public.lister_notes_eleve('9f000000-0000-0000-0000-000000000007', v_curs, 2);
    v_pages := v_pages + 1;
    FOR e IN SELECT * FROM jsonb_array_elements(v -> 'donnees' -> 'notes') LOOP
      v_vus := v_vus || (e ->> 'texte');
    END LOOP;
    EXIT WHEN v -> 'donnees' -> 'curseur' = 'null'::jsonb OR v_pages > 10;
    v_curs := v -> 'donnees' ->> 'curseur';
  END LOOP;
  IF v_pages <> 3 OR v_vus IS DISTINCT FROM ARRAY['Note numero 5', 'Note numero 4', 'Note numero 3', 'Note numero 2', 'Note numero 1'] THEN
    RAISE EXCEPTION 'S7 : pagination fausse (% pages) %', v_pages, v_vus;
  END IF;
  v := public.lister_notes_eleve('9f000000-0000-0000-0000-000000000007', 'pas|un-curseur', 2);
  IF (v ->> 'ok')::boolean OR v ->> 'code' <> 'parametre_invalide' THEN RAISE EXCEPTION 'S7 : curseur invalide %', v; END IF;
  v := public.lister_notes_eleve('9f000000-0000-0000-0000-000000000007', NULL, 500);
  IF jsonb_array_length(v -> 'donnees' -> 'notes') <> 5 THEN RAISE EXCEPTION 'S7 : taille plafonnee a 100 %', v; END IF;
  RAISE NOTICE 'S7 ok : pagination';
END
$s7$;

-- 8. L'effacement du compte de l'eleve vide les textes (jamais de suppression physique) ---------------------------------
DO $s8$
DECLARE
  v jsonb;
BEGIN
  PERFORM private.cpt_anonymiser('9f000000-0000-0000-0000-000000000007');
  IF EXISTS (SELECT 1 FROM private.notes_eleve WHERE eleve_id = '9f000000-0000-0000-0000-000000000007' AND (texte <> '' OR efface_le IS NULL)) THEN
    RAISE EXCEPTION 'S8 : textes non vides apres effacement';
  END IF;
  IF (SELECT count(*) FROM private.notes_eleve WHERE eleve_id = '9f000000-0000-0000-0000-000000000007') <> 5 THEN
    RAISE EXCEPTION 'S8 : lignes supprimees';
  END IF;
  IF EXISTS (SELECT 1 FROM private.notes_eleve WHERE eleve_id = '9f000000-0000-0000-0000-000000000005' AND efface_le IS NOT NULL) THEN
    RAISE EXCEPTION 'S8 : l''effacement a touche un autre eleve';
  END IF;
  v := public.lister_notes_eleve('9f000000-0000-0000-0000-000000000007');
  IF jsonb_array_length(v -> 'donnees' -> 'notes') <> 0 THEN RAISE EXCEPTION 'S8 : notes effacees encore listees %', v; END IF;
  -- Rejouer l'effacement ne casse rien.
  PERFORM private.cpt_anonymiser('9f000000-0000-0000-0000-000000000007');
  RAISE NOTICE 'S8 ok : effacement avec le compte';
END
$s8$;

ROLLBACK;
SELECT 'GE-NOTES-INTERNES : tous les scenarios sont passes' AS verdict;
