-- RELANCE-INSCRIPTIONS (directeur, 04/12/2026 : « il faut les relancer quand meme avec des messages simples » ;
-- « on doit vraiment recuperer ces eleves potentiels » ; comptes d'avant le mardi 01/12 = tests du directeur).
--
-- Met en file un courriel simple (modele `message_libre`, categorie `direction`) pour :
--   A. les comptes crees depuis le 01/12 sans profil, qui n'ont recu aucun courriel de recrutement
--      (donc pas des candidats enseignants) : « terminez votre inscription » ;
--   B. les tuteurs crees depuis le 01/12 qui ont un enfant mais ni classe ni demande d'horaire :
--      « il reste a choisir l'horaire ».
-- Chaque texte est ecrit dans la langue de la personne (fr, en, ar) ; langue inconnue = un seul message
-- en francais, anglais et arabe. `langue` de la ligne = langue du texte : aucune traduction automatique.
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--  1. On ne sait pas si chacun est eleve, famille ou enseignant venu seul (R23) : le texte reste neutre.
--  2. Les comptes de test du directeur crees apres le 01/12 ne sont ecartes que par l'adresse (« rewayah »).
--  3. L'envoi reel est celui de la file existante (`courriels-envoi`), verifie apres installation.
--
-- Additif : aucune donnee existante modifiee hors la colonne `langue` des lignes creees ici ; idempotent
-- (cle `relance-inscription-0412:<compte>`). Installee en production le 04/12/2026 a 22:18 UTC : 11 courriels
-- mis en file, envoyes a 22:19 UTC (2 en anglais, 9 en francais).

DO $relance$
DECLARE
  r record;
  v_id uuid;
  v_langue text;
  v_sujet text;
  v_corps text;
  v_app constant text := 'https://app.rewayahacademy.com';
BEGIN
  IF pg_catalog.to_regprocedure('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'RELANCE : courriel_enfiler manque';
  END IF;
  -- Base nue de la CI (stub auth sans metadonnees) : rien a relancer.
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
                  WHERE table_schema = 'auth' AND table_name = 'users'
                    AND column_name IN ('raw_user_meta_data', 'raw_app_meta_data')
                 HAVING pg_catalog.count(*) = 2) THEN
    RAISE NOTICE 'RELANCE : auth.users sans metadonnees, rien a faire';
    RETURN;
  END IF;

  FOR r IN
    SELECT u.id, u.email, NULL::uuid AS profil, 'A' AS cas,
           pg_catalog.lower(coalesce(u.raw_user_meta_data ->> 'langue', '')) AS langue
      FROM auth.users u
     WHERE u.created_at >= '2026-12-01'
       AND NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = u.id)
       AND u.email IS NOT NULL AND u.email NOT ILIKE '%rewayah%'
       AND NOT (u.raw_app_meta_data ? 'child_of')
       AND NOT EXISTS (SELECT 1 FROM public.courriels_sortants cs
                        WHERE pg_catalog.lower(cs.destinataire_adresse) = pg_catalog.lower(u.email)
                          AND cs.categorie = 'recrutement')
    UNION ALL
    SELECT u.id, u.email, p.id, 'B',
           pg_catalog.lower(coalesce(pg_catalog.to_jsonb(p) ->> 'langue', pg_catalog.to_jsonb(p) ->> 'locale',
                                     u.raw_user_meta_data ->> 'langue', ''))
      FROM public.profiles p
      JOIN auth.users u ON u.id = p.id
     WHERE p.role::text = 'guardian' AND p.created_at >= '2026-12-01'
       AND u.email IS NOT NULL AND u.email NOT ILIKE '%rewayah%'
       AND EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.titulaire_profile_id = p.id)
       AND NOT EXISTS (SELECT 1 FROM public.student_profiles sp
                         JOIN public.groupe_membres gm ON gm.student_id = sp.profile_id
                        WHERE sp.titulaire_profile_id = p.id)
       AND NOT EXISTS (SELECT 1 FROM public.student_profiles sp
                         JOIN public.demandes_horaires_famille d ON d.eleve_id = sp.profile_id
                        WHERE sp.titulaire_profile_id = p.id)
  LOOP
    v_langue := CASE WHEN pg_catalog.left(r.langue, 2) IN ('fr', 'en', 'ar') THEN pg_catalog.left(r.langue, 2) ELSE 'fr' END;

    IF r.cas = 'A' THEN
      IF pg_catalog.left(r.langue, 2) = 'en' THEN
        v_sujet := 'Finish your registration at Rewayah Academy';
        v_corps := 'Assalamu alaykum,' || E'\n\n' ||
          'You started creating your account at Rewayah Academy, but your registration is not finished.' || E'\n\n' ||
          'We fixed a sign-in problem this week. Open ' || v_app || ' and sign in again with this email address: you will continue where you stopped.' || E'\n\n' ||
          'Rewayah Academy';
      ELSIF pg_catalog.left(r.langue, 2) = 'ar' THEN
        v_sujet := 'أكمِلوا تسجيلكم في Rewayah Academy';
        v_corps := 'السلام عليكم ورحمة الله،' || E'\n\n' ||
          'بدأتم إنشاء حسابكم في Rewayah Academy، لكن التسجيل لم يكتمل بعد.' || E'\n\n' ||
          'أصلحنا هذا الأسبوع مشكلة في تسجيل الدخول. افتحوا ' || v_app || ' وسجّلوا الدخول من جديد بهذا البريد الإلكتروني، وتكملون من حيث توقفتم.' || E'\n\n' ||
          'Rewayah Academy';
      ELSIF pg_catalog.left(r.langue, 2) = 'fr' THEN
        v_sujet := 'Terminez votre inscription à Rewayah Academy';
        v_corps := 'Assalamu alaykum,' || E'\n\n' ||
          'Vous avez commencé à créer votre compte chez Rewayah Academy, mais votre inscription n''est pas terminée.' || E'\n\n' ||
          'Nous avons corrigé cette semaine un problème de connexion. Ouvrez ' || v_app || ' et reconnectez-vous avec cette adresse : vous reprendrez là où vous vous étiez arrêté.' || E'\n\n' ||
          'Rewayah Academy';
      ELSE
        v_sujet := 'Terminez votre inscription · Finish your registration · أكمِلوا تسجيلكم';
        v_corps := 'Assalamu alaykum,' || E'\n\n' ||
          'Votre inscription chez Rewayah Academy n''est pas terminée. Nous avons corrigé cette semaine un problème de connexion : ouvrez ' || v_app || ' et reconnectez-vous avec cette adresse.' || E'\n\n' ||
          'Your registration at Rewayah Academy is not finished. We fixed a sign-in problem this week: open ' || v_app || ' and sign in again with this email address.' || E'\n\n' ||
          'تسجيلكم في Rewayah Academy لم يكتمل بعد. أصلحنا هذا الأسبوع مشكلة في تسجيل الدخول: افتحوا ' || v_app || ' وسجّلوا الدخول من جديد بهذا البريد الإلكتروني.' || E'\n\n' ||
          'Rewayah Academy';
      END IF;
    ELSE
      IF pg_catalog.left(r.langue, 2) = 'en' THEN
        v_sujet := 'One step left: choose your child''s class time';
        v_corps := 'Assalamu alaykum,' || E'\n\n' ||
          'Your child''s profile is ready at Rewayah Academy. One step is left: choose the class time.' || E'\n\n' ||
          'Open ' || v_app || ', sign in with this email address, and choose the time that suits you.' || E'\n\n' ||
          'Rewayah Academy';
      ELSIF pg_catalog.left(r.langue, 2) = 'ar' THEN
        v_sujet := 'بقيت خطوة واحدة: اختيار موعد حصة طفلكم';
        v_corps := 'السلام عليكم ورحمة الله،' || E'\n\n' ||
          'ملف طفلكم جاهز في Rewayah Academy. بقيت خطوة واحدة: اختيار موعد الحصة.' || E'\n\n' ||
          'افتحوا ' || v_app || ' وسجّلوا الدخول بهذا البريد الإلكتروني، ثم اختاروا الموعد المناسب لكم.' || E'\n\n' ||
          'Rewayah Academy';
      ELSE
        v_sujet := 'Plus qu''une étape : choisir l''horaire de votre enfant';
        v_corps := 'Assalamu alaykum,' || E'\n\n' ||
          'Le profil de votre enfant est prêt chez Rewayah Academy. Il ne reste qu''une étape : choisir l''horaire de sa classe.' || E'\n\n' ||
          'Ouvrez ' || v_app || ', connectez-vous avec cette adresse et choisissez l''horaire qui vous convient.' || E'\n\n' ||
          'Rewayah Academy';
      END IF;
    END IF;

    v_id := public.courriel_enfiler(
      'direction', 'message_libre', r.email, r.profil,
      pg_catalog.jsonb_build_object('sujet', v_sujet, 'corps', v_corps, 'langue_source', v_langue),
      'relance-inscription-0412:' || r.id::text, 'manuel', NULL);

    IF v_id IS NOT NULL THEN
      UPDATE public.courriels_sortants SET langue = v_langue WHERE id = v_id;
    END IF;
  END LOOP;
END
$relance$;
