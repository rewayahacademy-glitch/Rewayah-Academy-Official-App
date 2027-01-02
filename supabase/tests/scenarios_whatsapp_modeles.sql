-- WHATSAPP-MODELES (15/12/2026) : scenarios de la migration 20261215100000 (modeles WhatsApp et contact note).
--  M1. Seme : 18 modeles x 3 langues, ouverture et signature decidees le 15/12, tables sous RLS, illisibles par un compte.
--  M2. Enfant sans classe, dossier incomplet : textes remplis (tuteur), manques en mots, raisons des impossibles,
--      aucun texte a trous, modeles d'enseignant absents, proposition « il manque au dossier », trois langues.
--  M3. Enfant en classe (lundi et jeudi 18 h, Paris) : classe attribuee et premier cours remplis, heure de La Mecque.
--  M4. Eleve adulte : la forme de l'adulte ([A / B] garde B).
--  M5. Modifier un modele : champ inconnu et crochet casse refuses ; fait ; lu par les reglages avec « par » ;
--      rejeu ; jamais le texte au journal ; le texte modifie est celui que lit la famille.
--  M6. Noter le contact : modele inconnu refuse ; une note whatsapp qui porte le modele, une ligne au journal, meme
--      apres deux touchers ; « dernierContact » ; lire les modeles n'ecrit rien.
--  M7. Un tuteur n'a ni la lecture ni les gestes (42501) ; anon n'a pas EXECUTE.
-- Rejoue sur une base neuve, apres stub_auth.sql et toutes les migrations. Chaque cas est une sous-transaction
-- annulee. Aucun nom reel.
\set ON_ERROR_STOP on
\ir _vitrine_fixtures.sql

CREATE FUNCTION pg_temp.erreur(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE p_sql;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RETURN SQLSTATE;
END $$;

-- Une famille qui a fait sa demande d'admission, et son enfant au dossier incomplet (sans photo, fiche non terminee).
CREATE FUNCTION pg_temp.famille(OUT f uuid, OUT t uuid, OUT c uuid, OUT e uuid) LANGUAGE plpgsql AS $$
BEGIN
  f := pg_temp.mk_foyer();
  t := pg_temp.mk_tuteur(f);
  c := gen_random_uuid();
  PERFORM set_config('session_replication_role', 'replica', true);
  UPDATE public.households SET primary_guardian_id = t WHERE id = f;
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, fuseau_iana)
  VALUES (c, 'famille', t, 'female', 'Tuteur Fixture', 'lien_public', 'Europe/Paris');
  PERFORM set_config('session_replication_role', 'origin', true);
  e := pg_temp.mk_eleve('Enfant', 'female', 'minor', 'enfant_6_9', 'francais', 'lecture_lente', f, false);
END $$;

CREATE FUNCTION pg_temp.modele(p jsonb, p_code text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT e FROM jsonb_array_elements(p -> 'modeles') e WHERE e ->> 'code' = p_code;
$$;

-- ===== M1 : le seme
DO $cas$ DECLARE n integer; BEGIN
  SELECT count(*) INTO n FROM private.whatsapp_modeles;
  PERFORM pg_temp.verifier(n = 90, 'M1 : 90 textes (18 modeles, 5 langues depuis 20261226402800) ' || n);
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.whatsapp_modeles WHERE texte !~ E'#RA_STAFF\nRewayah Academy$'),
    'M1 : signature');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.whatsapp_modeles WHERE langue = 'fr' AND texte !~ '^Assalamou alaykum ')
    AND NOT EXISTS (SELECT 1 FROM private.whatsapp_modeles WHERE langue IN ('en', 'es', 'pt') AND texte !~ '^Assalamu alaykum ')
    AND NOT EXISTS (SELECT 1 FROM private.whatsapp_modeles WHERE langue = 'ar' AND texte !~ '^السلام عليكم ورحمة الله وبركاته '),
    'M1 : ouverture');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM private.whatsapp_modeles WHERE texte ~* '(bonjour|hello|sayyida?|sayda|السيدة?)'),
    'M1 : ni Bonjour ni titre ecrit en dur');
  PERFORM pg_temp.verifier((SELECT relrowsecurity FROM pg_class WHERE oid = 'private.whatsapp_modeles'::regclass)
    AND NOT has_table_privilege('authenticated', 'private.whatsapp_modeles', 'SELECT')
    AND NOT has_table_privilege('authenticated', 'private.whatsapp_modeles_catalogue', 'SELECT'), 'M1 : RLS et droits');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M1', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== M2 : enfant sans classe, dossier incomplet
DO $cas$ DECLARE x record; l jsonb; m jsonb; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO x FROM pg_temp.famille();
  l := public.whatsapp_modeles_eleve(x.e);
  PERFORM pg_temp.verifier(l ->> 'langue' = 'fr' AND NOT (l ->> 'adulte')::boolean AND l ->> 'propose' = 'manque_dossier'
    AND (l ->> 'peutNoter')::boolean AND l -> 'dernierContact' = 'null'::jsonb, 'M2 : tete ' || (l - 'modeles')::text);
  m := pg_temp.modele(l, 'bienvenue');
  PERFORM pg_temp.verifier((m ->> 'possible')::boolean AND m ->> 'texte' LIKE E'Assalamou alaykum Tuteur,\nBienvenue à Rewayah Academy. Le compte de Enfant est prêt.%',
    'M2 : bienvenue ' || m::text);
  m := pg_temp.modele(l, 'manque_dossier');
  PERFORM pg_temp.verifier(m ->> 'texte' LIKE '%Il manque encore au dossier de Enfant : la photo et la fiche d''inscription à terminer.%',
    'M2 : manque ' || m::text);
  PERFORM pg_temp.verifier(pg_temp.modele(l, 'classe_attribuee') ->> 'raison' = 'sans_classe'
    AND pg_temp.modele(l, 'premier_cours') ->> 'raison' = 'sans_classe'
    AND pg_temp.modele(l, 'absence') ->> 'raison' = 'sans_absence'
    AND pg_temp.modele(l, 'paiement_attendu') ->> 'raison' = 'paiement_a_jour'
    AND pg_temp.modele(l, 'paiement_suspendu') ->> 'raison' = 'pas_suspendu'
    AND pg_temp.modele(l, 'lien_groupe') ->> 'raison' = 'registre_groupes_absent'
    AND pg_temp.modele(l, 'seance_reportee') ->> 'raison' = 'hors_dossier'
    AND (pg_temp.modele(l, 'en_attente') ->> 'possible')::boolean
    AND (pg_temp.modele(l, 'libre') ->> 'possible')::boolean
    AND pg_temp.modele(l, 'classe_attribuee') -> 'texte' = 'null'::jsonb, 'M2 : raisons');
  PERFORM pg_temp.verifier(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(l -> 'modeles') e WHERE e ->> 'texte' ~ '[{}\[\]]'),
    'M2 : aucun texte a trous');
  PERFORM pg_temp.verifier(pg_temp.modele(l, 'candidature_manque') IS NULL AND jsonb_array_length(l -> 'modeles') = 13,
    'M2 : modeles d''enseignant absents');
  l := public.whatsapp_modeles_eleve(x.e, 'ar');
  m := pg_temp.modele(l, 'manque_dossier');
  PERFORM pg_temp.verifier(l ->> 'langue' = 'ar' AND m ->> 'texte' LIKE E'السلام عليكم ورحمة الله وبركاته Tuteur،\nما زال ملف Enfant ينقصه: الصورة وإكمال استمارة التسجيل.%',
    'M2 : arabe ' || m::text);
  l := public.whatsapp_modeles_eleve(x.e, 'en');
  PERFORM pg_temp.verifier(pg_temp.modele(l, 'manque_dossier') ->> 'texte' LIKE
    E'Assalamu alaykum Tuteur,\nEnfant''s file is still missing: the photo and the registration form to finish.%', 'M2 : anglais');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M2', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== M3 : enfant en classe
DO $cas$ DECLARE x record; g uuid; l jsonb; m jsonb; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO x FROM pg_temp.famille();
  g := pg_temp.mk_classe('Classe Fixture', 'enfant', 'femmes', 'francais', 'lecture_lente', ARRAY[1, 4], ARRAY[18, 18],
    'Europe/Paris', 5, NULL);
  PERFORM pg_temp.membre(g, x.e);
  -- Le declencheur de l'ancre (coupe par la fixture) recopie le creneau de groupes dans groupe_creneaux.
  INSERT INTO public.groupe_creneaux (groupe_id, weekday, hour_local) VALUES (g, 1, 18) ON CONFLICT DO NOTHING;
  l := public.whatsapp_modeles_eleve(x.e);
  m := pg_temp.modele(l, 'classe_attribuee');
  PERFORM pg_temp.verifier((m ->> 'possible')::boolean AND m ->> 'texte' ~
    '^Assalamou alaykum Tuteur,\nEnfant a sa place dans la classe Classe Fixture [A-Z0-9]+ : le lundi et jeudi à 18:00 \((19|20):00 à La Mecque\)\.',
    'M3 : classe attribuee ' || m::text);
  m := pg_temp.modele(l, 'premier_cours');
  PERFORM pg_temp.verifier((m ->> 'possible')::boolean
    AND m ->> 'texte' ~ 'a lieu le (lundi|jeudi) [0-9]+ [a-zéû]+ à 18:00', 'M3 : premier cours ' || m::text);
  PERFORM pg_temp.verifier(pg_temp.modele(l, 'en_attente') ->> 'raison' = 'deja_en_classe', 'M3 : en attente');
  m := pg_temp.modele(public.whatsapp_modeles_eleve(x.e, 'ar'), 'classe_attribuee');
  PERFORM pg_temp.verifier(m ->> 'texte' LIKE '%يوم الاثنين والخميس الساعة 18:00%', 'M3 : arabe ' || m::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M3', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== M4 : eleve adulte
DO $cas$ DECLARE a uuid; l jsonb; BEGIN
  PERFORM pg_temp.admin();
  a := pg_temp.adulte();
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, source, fuseau_iana)
  VALUES (gen_random_uuid(), 'eleve_adulte', a, 'female', 'Adulte Fixture', 'lien_public', 'Europe/Paris');
  PERFORM set_config('session_replication_role', 'origin', true);
  l := public.whatsapp_modeles_eleve(a);
  PERFORM pg_temp.verifier((l ->> 'adulte')::boolean AND pg_temp.modele(l, 'bienvenue') ->> 'texte'
    LIKE E'Assalamou alaykum Adulte,\nBienvenue à Rewayah Academy. Votre compte est prêt.%', 'M4 : ' || l::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M4', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== M5 : modifier un modele
DO $cas$ DECLARE x record; r jsonb; r2 jsonb; d jsonb; cle uuid := gen_random_uuid(); j jsonb;
  v_texte text := E'Assalamou alaykum {prenomTuteur},\nNouveau texte [pour {prenom} / pour vous].\n#RA_STAFF\nRewayah Academy'; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO x FROM pg_temp.famille();
  r := public.modifier_whatsapp_modele('bienvenue', 'fr', 'Le montant est {montant}', gen_random_uuid());
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r ->> 'code' = 'parametre_invalide'
    AND r -> 'params' -> 'inconnus' = '["montant"]'::jsonb, 'M5 : champ inconnu ' || r::text);
  r := public.modifier_whatsapp_modele('bienvenue', 'fr', 'Texte [casse', gen_random_uuid());
  PERFORM pg_temp.verifier(r -> 'params' ->> 'champ' = 'crochets', 'M5 : crochet ' || r::text);
  r := public.modifier_whatsapp_modele('inconnu', 'fr', 'x', gen_random_uuid());
  PERFORM pg_temp.verifier(r ->> 'code' = 'introuvable', 'M5 : code inconnu ' || r::text);
  r := public.modifier_whatsapp_modele('bienvenue', 'de', 'x', gen_random_uuid());
  PERFORM pg_temp.verifier(r -> 'params' ->> 'champ' = 'langue', 'M5 : langue ' || r::text);
  r := public.modifier_whatsapp_modele('bienvenue', 'fr', v_texte, cle);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'M5 : fait ' || r::text);
  r2 := public.modifier_whatsapp_modele('bienvenue', 'fr', v_texte, cle);
  PERFORM pg_temp.verifier((r2 ->> 'rejoue')::boolean, 'M5 : rejeu ' || r2::text);
  SELECT e INTO d FROM jsonb_array_elements(public.whatsapp_modeles_direction()) e WHERE e ->> 'code' = 'bienvenue';
  PERFORM pg_temp.verifier(d -> 'textes' ->> 'fr' = v_texte AND d -> 'modifie' ->> 'par' = 'Fixture D.'
    AND d -> 'variables' = '["prenom", "prenomTuteur"]'::jsonb, 'M5 : lu par les reglages ' || d::text);
  SELECT details INTO j FROM private.ge_journal WHERE geste = 'modifier_whatsapp_modele' AND issue = 'fait'
   ORDER BY id DESC LIMIT 1;
  PERFORM pg_temp.verifier(j = '{"code": "bienvenue", "langue": "fr"}'::jsonb, 'M5 : journal sans texte ' || j::text);
  PERFORM pg_temp.verifier(pg_temp.modele(public.whatsapp_modeles_eleve(x.e), 'bienvenue') ->> 'texte'
    = E'Assalamou alaykum Tuteur,\nNouveau texte pour Enfant.\n#RA_STAFF\nRewayah Academy', 'M5 : texte lu par la famille');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M5', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== M6 : noter le contact
DO $cas$ DECLARE x record; r jsonb; r2 jsonb; l jsonb; cle text := gen_random_uuid()::text; n integer; nj integer;
  le timestamptz := now() - interval '1 minute'; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO x FROM pg_temp.famille();
  SELECT count(*) INTO nj FROM private.ge_journal;
  l := public.whatsapp_modeles_eleve(x.e);
  SELECT count(*) INTO n FROM private.ge_journal;
  PERFORM pg_temp.verifier(n = nj AND NOT EXISTS (SELECT 1 FROM private.notes_eleve WHERE eleve_id = x.e),
    'M6 : lire n''ecrit rien');
  r := public.noter_contact_whatsapp(x.e, 'pigeon', 'texte', le, gen_random_uuid()::text);
  PERFORM pg_temp.verifier(NOT (r ->> 'ok')::boolean AND r -> 'params' ->> 'champ' = 'modele', 'M6 : modele inconnu ' || r::text);
  r := public.noter_contact_whatsapp(x.e, 'manque_dossier', pg_temp.modele(l, 'manque_dossier') ->> 'texte', le, cle);
  PERFORM pg_temp.verifier((r ->> 'ok')::boolean AND r ->> 'code' = 'fait', 'M6 : fait ' || r::text);
  r2 := public.noter_contact_whatsapp(x.e, 'manque_dossier', pg_temp.modele(l, 'manque_dossier') ->> 'texte', le, cle);
  PERFORM pg_temp.verifier((r2 ->> 'rejoue')::boolean, 'M6 : rejeu ' || r2::text);
  SELECT count(*) INTO n FROM private.notes_eleve WHERE eleve_id = x.e AND contact_canal = 'whatsapp' AND contact_modele = 'manque_dossier';
  PERFORM pg_temp.verifier(n = 1, 'M6 : une note ' || n);
  SELECT count(*) INTO n FROM private.ge_journal WHERE geste = 'noter_contact_eleve' AND cible_id = x.e AND issue = 'fait';
  PERFORM pg_temp.verifier(n = 1, 'M6 : une ligne au journal ' || n);
  l := public.whatsapp_modeles_eleve(x.e);
  PERFORM pg_temp.verifier(l -> 'dernierContact' ->> 'par' = 'Fixture D.' AND l -> 'dernierContact' ->> 'modele' = 'manque_dossier'
    AND l -> 'dernierContact' ->> 'le' IS NOT NULL, 'M6 : dernier contact ' || (l -> 'dernierContact')::text);
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M6', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== M7 : un tuteur n'a rien ; anon n'a pas EXECUTE
DO $cas$ DECLARE x record; BEGIN
  PERFORM pg_temp.admin();
  SELECT * INTO x FROM pg_temp.famille();
  PERFORM pg_temp.etre_tuteur(x.t, x.f);
  PERFORM pg_temp.verifier(pg_temp.erreur(format('SELECT public.whatsapp_modeles_eleve(%L::uuid)', x.e)) = '42501', 'M7 : lecture');
  PERFORM pg_temp.verifier(pg_temp.erreur('SELECT public.whatsapp_modeles_direction()') = '42501', 'M7 : reglages');
  PERFORM pg_temp.verifier(pg_temp.erreur(format('SELECT public.modifier_whatsapp_modele(''libre'', ''fr'', ''x'', %L::uuid)',
    gen_random_uuid())) = '42501', 'M7 : modifier');
  PERFORM pg_temp.verifier(pg_temp.erreur(format('SELECT public.noter_contact_whatsapp(%L::uuid, ''libre'', ''x'', now(), %L)',
    x.e, gen_random_uuid())) = '42501', 'M7 : noter');
  PERFORM pg_temp.verifier(NOT has_function_privilege('anon', 'public.whatsapp_modeles_eleve(uuid,text)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.modifier_whatsapp_modele(text,text,text,uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.noter_contact_whatsapp(uuid,text,text,timestamp with time zone,text)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.wm_remplir(text,boolean,jsonb)', 'EXECUTE'), 'M7 : droits');
  RAISE EXCEPTION 'CAS_OK';
EXCEPTION WHEN OTHERS THEN INSERT INTO pg_temp.resultats VALUES ('M7', SQLERRM = 'CAS_OK', CASE WHEN SQLERRM = 'CAS_OK' THEN NULL ELSE SQLERRM END);
END $cas$;

-- ===== Verdict
SELECT cas, ok, detail FROM pg_temp.resultats ORDER BY cas;
DO $verdict$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.resultats WHERE NOT ok) OR (SELECT pg_catalog.count(*) FROM pg_temp.resultats) <> 7 THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES ROUGE : des cas echouent';
  END IF;
END $verdict$;
