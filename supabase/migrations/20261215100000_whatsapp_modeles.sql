-- WHATSAPP-MODELES (15/12/2026) : ecrire a une famille avec un modele (partie 1) et noter le contact (partie 5).
-- Plan : docs/current/WHATSAPP-LIENS/PLAN.md (PR #971), decisions du directeur du 15/12/2026 (§0 bis) : ouverture
-- « Assalamou alaykum », signature « #RA_STAFF » puis « Rewayah Academy », titres par les cles i18n de l'application,
-- modeles modifiables dans les reglages et semes avec les textes confirmes le 15/12, trace seulement sur
-- « Oui, noter le contact » (Q1), langue de communication de la personne, changeable (Q3), mois et jour de suspension,
-- jamais un montant (Q5).
--
--   1. private.whatsapp_modeles_catalogue (code, ordre, public, variables) et private.whatsapp_modeles (code, langue,
--      texte) : RLS activee, aucune politique, aucun droit ; lues par les fonctions seulement. 18 codes x 3 langues.
--   2. whatsapp_modeles_direction() (reglages.generaux) : les textes, pour la page des reglages.
--   3. modifier_whatsapp_modele(code, langue, texte, cle) : geste du catalogue (reglages.generaux) ; seuls les champs
--      du modele sont admis ; journal (cible reglage), jamais le texte au journal.
--   4. whatsapp_modeles_eleve(eleve, langue) (eleves.voir_contact ou inscriptions.contacter, nulle sous masquage) :
--      les modeles remplis par le serveur pour la famille de cet eleve ; un champ inconnu rend le modele impossible
--      avec sa raison, jamais un texte a trous ; le dernier contact WhatsApp note. Lecture seule (STABLE).
--   5. private.notes_eleve.contact_modele (nulle, code du catalogue) et noter_contact_whatsapp(eleve, modele, texte,
--      moment, cle) : appelle le geste existant noter_contact_eleve (eleves.noter, canal whatsapp, idempotence, journal) puis
--      pose le code du modele sur la note.
--
-- Additif : deux tables, une colonne nulle, des fonctions, deux gestes au catalogue. Aucune donnee de personne ecrite.
-- Aucun mot d'effacement. Sans BEGIN ni COMMIT de premier niveau. Rejouable : non (preflight).
-- Must-pass : supabase/tests/scenarios_whatsapp_modeles.sql.

-- ---------------------------------------------------------------------------
-- 0. Preflight
-- ---------------------------------------------------------------------------
DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.whatsapp_modeles') IS NOT NULL
     OR pg_catalog.to_regprocedure('public.whatsapp_modeles_eleve(uuid,text)') IS NOT NULL THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES : deja installee';
  END IF;
  IF pg_catalog.to_regprocedure('private.ge_ouvrir(text,uuid,jsonb,text,boolean)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_conclure(text,uuid,jsonb,text,jsonb,jsonb,text,uuid,uuid,text,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_refuser(text,jsonb,text,jsonb,text,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.ge_reponse(boolean,text,jsonb,jsonb)') IS NULL
     OR pg_catalog.to_regprocedure('private.a_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.exiger_capacite(text)') IS NULL
     OR pg_catalog.to_regprocedure('private.lot5_candidature(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.mg_manques(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_eleve_suspendu(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_paiement_en_attente(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.fac_bourse_couvre(uuid,date)') IS NULL
     OR pg_catalog.to_regprocedure('public.etat_presence(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.agent_identite_masquee()') IS NULL
     OR pg_catalog.to_regprocedure('public.noter_contact_eleve(uuid,text,text,timestamp with time zone,text)') IS NULL
     OR pg_catalog.to_regclass('private.notes_eleve') IS NULL
     OR pg_catalog.to_regclass('public.groupe_creneaux') IS NULL
     OR pg_catalog.to_regclass('public.factures_mensuelles') IS NULL THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES : socle des gestes, LOT 5A, MANQUES-GESTES, factures ou classes absents';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM private.capacites_catalogue c WHERE c.code = 'reglages.generaux')
     OR NOT EXISTS (SELECT 1 FROM private.capacites_catalogue c WHERE c.code = 'eleves.noter') THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES : capacites reglages.generaux ou eleves.noter absentes';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
              WHERE a.attrelid = 'private.notes_eleve'::pg_catalog.regclass AND a.attname = 'contact_modele'
                AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES : colonne contact_modele deja presente';
  END IF;
END
$preflight$;

-- ---------------------------------------------------------------------------
-- 1. Les modeles
-- ---------------------------------------------------------------------------
CREATE TABLE private.whatsapp_modeles_catalogue (
  code text PRIMARY KEY CHECK (code ~ '^[a-z_]{3,40}$'),
  ordre integer NOT NULL UNIQUE,
  public text NOT NULL CHECK (public IN ('famille', 'enseignant', 'tous')),
  variables text[] NOT NULL DEFAULT '{}'
);
ALTER TABLE private.whatsapp_modeles_catalogue ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.whatsapp_modeles_catalogue FROM PUBLIC;
COMMENT ON TABLE private.whatsapp_modeles_catalogue IS
  'WHATSAPP-MODELES : les modeles WhatsApp de l''academie, leur ordre, a qui ils s''adressent et les champs admis. Lue par fonction seulement.';

CREATE TABLE private.whatsapp_modeles (
  code text NOT NULL REFERENCES private.whatsapp_modeles_catalogue(code),
  langue text NOT NULL CHECK (langue IN ('fr', 'en', 'ar')),
  texte text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(texte)) BETWEEN 1 AND 2000),
  modifie_par uuid REFERENCES public.profiles(id),
  modifie_le timestamptz,
  PRIMARY KEY (code, langue)
);
ALTER TABLE private.whatsapp_modeles ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.whatsapp_modeles FROM PUBLIC;
COMMENT ON TABLE private.whatsapp_modeles IS
  'WHATSAPP-MODELES : le texte de chaque modele par langue (semes avec les textes confirmes par le directeur le 15/12/2026, modifiables dans les reglages). [A / B] : forme du tuteur / forme de l''eleve adulte.';

DO $droits_tables$
DECLARE
  v_role text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
      EXECUTE pg_catalog.format('REVOKE ALL ON private.whatsapp_modeles_catalogue FROM %I', v_role);
      EXECUTE pg_catalog.format('REVOKE ALL ON private.whatsapp_modeles FROM %I', v_role);
    END IF;
  END LOOP;
END
$droits_tables$;

INSERT INTO private.whatsapp_modeles_catalogue (code, ordre, public, variables) VALUES
  ('bienvenue', 1, 'famille', ARRAY['prenom', 'prenomTuteur']::text[]),
  ('manque_dossier', 2, 'famille', ARRAY['manque', 'prenom', 'prenomTuteur']::text[]),
  ('classe_attribuee', 3, 'famille', ARRAY['classe', 'heure', 'heureMecque', 'jour', 'prenom', 'prenomTuteur']::text[]),
  ('premier_cours', 4, 'famille', ARRAY['classe', 'date', 'heure', 'heureMecque', 'prenom', 'prenomTuteur']::text[]),
  ('absence', 5, 'famille', ARRAY['classe', 'date', 'prenom', 'prenomTuteur']::text[]),
  ('paiement_attendu', 6, 'famille', ARRAY['date', 'mois', 'prenom', 'prenomTuteur']::text[]),
  ('paiement_suspendu', 7, 'famille', ARRAY['mois', 'prenom', 'prenomTuteur']::text[]),
  ('seance_reportee', 8, 'famille', ARRAY['classe', 'date', 'prenomTuteur']::text[]),
  ('changement_horaire', 9, 'famille', ARRAY['classe', 'date', 'heure', 'heureMecque', 'jour', 'prenom', 'prenomTuteur']::text[]),
  ('lien_groupe', 10, 'famille', ARRAY['lien', 'nomGroupe', 'prenomTuteur']::text[]),
  ('en_attente', 11, 'famille', ARRAY['prenom', 'prenomTuteur']::text[]),
  ('confirmer_numero', 12, 'famille', ARRAY['prenom', 'prenomTuteur']::text[]),
  ('candidature_manque', 13, 'enseignant', ARRAY['manque', 'prenomTuteur', 'titre']::text[]),
  ('faisons_connaissance', 14, 'enseignant', ARRAY['prenomTuteur', 'titre']::text[]),
  ('bienvenue_equipe', 15, 'enseignant', ARRAY['prenomTuteur', 'titre']::text[]),
  ('point_fin_seance', 16, 'enseignant', ARRAY['classe', 'date', 'prenomTuteur', 'titre']::text[]),
  ('coordonnees_versement', 17, 'enseignant', ARRAY['prenomTuteur', 'titre']::text[]),
  ('libre', 18, 'tous', ARRAY['prenomTuteur']::text[]);

-- Les textes confirmes par le directeur le 15/12/2026 (PLAN.md §8), une ligne par modele et par langue.
INSERT INTO private.whatsapp_modeles (code, langue, texte) VALUES
  ('bienvenue', 'fr', 'Assalamou alaykum {prenomTuteur},
Bienvenue à Rewayah Academy. [Le compte de {prenom} est prêt / Votre compte est prêt]. Ce qu''il reste à faire est sur votre accueil, dans l''application.
#RA_STAFF
Rewayah Academy'),
  ('bienvenue', 'en', 'Assalamu alaykum {prenomTuteur},
Welcome to Rewayah Academy. [{prenom}''s account is ready / Your account is ready]. What is left to do is on your home page, in the app.
#RA_STAFF
Rewayah Academy'),
  ('bienvenue', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
مرحبًا بكم في Rewayah Academy. [حساب {prenom} جاهز / حسابك جاهز]. ما بقي تجدونه في الصفحة الرئيسية في التطبيق.
بارك الله فيكم.
#RA_STAFF
Rewayah Academy'),
  ('manque_dossier', 'fr', 'Assalamou alaykum {prenomTuteur},
Il manque encore [au dossier de {prenom} / à votre dossier] : {manque}. Cela se fait en quelques minutes dans l''application, depuis votre accueil.
Merci.
#RA_STAFF
Rewayah Academy'),
  ('manque_dossier', 'en', 'Assalamu alaykum {prenomTuteur},
[{prenom}''s file / Your file] is still missing: {manque}. It takes a few minutes in the app, from your home page.
Thank you.
#RA_STAFF
Rewayah Academy'),
  ('manque_dossier', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
ما زال [ملف {prenom} / ملفك] ينقصه: {manque}. يتمّ ذلك في دقائق من التطبيق، من الصفحة الرئيسية.
بارك الله فيكم.
#RA_STAFF
Rewayah Academy'),
  ('classe_attribuee', 'fr', 'Assalamou alaykum {prenomTuteur},
[{prenom} a sa place / Vous avez votre place] dans la classe {classe} : le {jour} à {heure} ({heureMecque} à La Mecque). Le jour du cours, le bouton « Rejoindre » est sur votre accueil, dans l''application.
#RA_STAFF
Rewayah Academy'),
  ('classe_attribuee', 'en', 'Assalamu alaykum {prenomTuteur},
[{prenom} has a place / You have a place] in the {classe} class: {jour} at {heure} ({heureMecque} in Makkah). On class day, the "Join" button is on your home page, in the app.
#RA_STAFF
Rewayah Academy'),
  ('classe_attribuee', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
[لـ{prenom} مكانٌ / لك مكانٌ] في فصل {classe}: يوم {jour} الساعة {heure} ({heureMecque} بتوقيت مكة المكرمة). يوم الحصة تجدون زرّ «انضمام» في الصفحة الرئيسية في التطبيق.
بارك الله فيكم.
#RA_STAFF
Rewayah Academy'),
  ('premier_cours', 'fr', 'Assalamou alaykum {prenomTuteur},
[Le premier cours de {prenom} / Votre premier cours] dans la classe {classe} a lieu le {date} à {heure} ({heureMecque} à La Mecque). Le bouton « Rejoindre » apparaît sur votre accueil, dans l''application. Merci d''être à l''heure.
#RA_STAFF
Rewayah Academy'),
  ('premier_cours', 'en', 'Assalamu alaykum {prenomTuteur},
[{prenom}''s first class / Your first class] in {classe} is on {date} at {heure} ({heureMecque} in Makkah). The "Join" button appears on your home page, in the app. Please be on time.
#RA_STAFF
Rewayah Academy'),
  ('premier_cours', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
[أوّل حصة لـ{prenom} / أوّل حصة لك] في فصل {classe} يوم {date} الساعة {heure} ({heureMecque} بتوقيت مكة المكرمة). يظهر زرّ «انضمام» في الصفحة الرئيسية في التطبيق. نرجو الحضور في الموعد.
بارك الله فيكم.
#RA_STAFF
Rewayah Academy'),
  ('absence', 'fr', 'Assalamou alaykum {prenomTuteur},
[{prenom} n''a pas assisté / Vous n''avez pas assisté] à la séance de {classe} du {date}. Chaque séance compte pour la progression. Si quelque chose empêche de venir, dites-le-nous ici.
#RA_STAFF
Rewayah Academy'),
  ('absence', 'en', 'Assalamu alaykum {prenomTuteur},
[{prenom} did not attend / You did not attend] the {classe} session on {date}. Every session counts for progress. If something is getting in the way, tell us here.
#RA_STAFF
Rewayah Academy'),
  ('absence', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
[سُجِّل غياب {prenom} / سُجِّل غيابك] عن حصة {classe} يوم {date}. كلّ حصة لها أثرها في التقدّم. وإن كان هناك ما يمنع من الحضور فأخبرونا هنا.
بارك الله فيكم.
#RA_STAFF
Rewayah Academy'),
  ('paiement_attendu', 'fr', 'Assalamou alaykum {prenomTuteur},
Le paiement de {mois} [pour {prenom} / ] n''est pas encore reçu. Il se règle dans l''application, rubrique « Paiements ». Sans paiement, l''accès aux cours est suspendu le {date}.
Merci.
#RA_STAFF
Rewayah Academy'),
  ('paiement_attendu', 'en', 'Assalamu alaykum {prenomTuteur},
The {mois} payment [for {prenom} / ] has not been received yet. It is paid in the app, under "Payments". Without payment, access to classes is suspended on {date}.
Thank you.
#RA_STAFF
Rewayah Academy'),
  ('paiement_attendu', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
لم يصلنا بعدُ دفعُ شهر {mois} [لـ{prenom} / ]. يتمّ الدفع من التطبيق، في صفحة «المدفوعات». وإن لم يتمّ الدفع يُعلَّق الوصول إلى الحصص يوم {date}.
بارك الله فيكم.
#RA_STAFF
Rewayah Academy'),
  ('paiement_suspendu', 'fr', 'Assalamou alaykum {prenomTuteur},
[L''accès de {prenom} aux cours / Votre accès aux cours] est suspendu : le paiement de {mois} n''est pas reçu. Dès qu''il l''est, dans l''application, rubrique « Paiements », l''accès revient aussitôt.
#RA_STAFF
Rewayah Academy'),
  ('paiement_suspendu', 'en', 'Assalamu alaykum {prenomTuteur},
[{prenom}''s access / Your access] to classes is suspended: the {mois} payment has not been received. As soon as it is paid in the app, under "Payments", access comes back right away.
#RA_STAFF
Rewayah Academy'),
  ('paiement_suspendu', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
[عُلِّق وصول {prenom} / عُلِّق وصولك] إلى الحصص لأنّ دفع شهر {mois} لم يصل. وبمجرّد الدفع من التطبيق، في صفحة «المدفوعات»، يعود الوصول فورًا.
#RA_STAFF
Rewayah Academy'),
  ('seance_reportee', 'fr', 'Assalamou alaykum {prenomTuteur},
La séance de {classe} du {date} est reportée. La nouvelle date sera dans l''application dès qu''elle est fixée.
#RA_STAFF
Rewayah Academy'),
  ('seance_reportee', 'en', 'Assalamu alaykum {prenomTuteur},
The {classe} session on {date} is postponed. The new date will be in the app as soon as it is set.
#RA_STAFF
Rewayah Academy'),
  ('seance_reportee', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
أُجِّلت حصة {classe} يوم {date}. سيظهر الموعد الجديد في التطبيق فور تحديده.
#RA_STAFF
Rewayah Academy'),
  ('changement_horaire', 'fr', 'Assalamou alaykum {prenomTuteur},
À partir du {date}, [le cours de {prenom} / votre cours] dans la classe {classe} a lieu le {jour} à {heure} ({heureMecque} à La Mecque). L''horaire à jour est dans l''application.
#RA_STAFF
Rewayah Academy'),
  ('changement_horaire', 'en', 'Assalamu alaykum {prenomTuteur},
From {date}, [{prenom}''s class / your class] in {classe} takes place on {jour} at {heure} ({heureMecque} in Makkah). The updated schedule is in the app.
#RA_STAFF
Rewayah Academy'),
  ('changement_horaire', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
ابتداءً من {date}، تكون [حصة {prenom} / حصتك] في فصل {classe} يوم {jour} الساعة {heure} ({heureMecque} بتوقيت مكة المكرمة). الموعد المحدَّث في التطبيق.
#RA_STAFF
Rewayah Academy'),
  ('lien_groupe', 'fr', 'Assalamou alaykum {prenomTuteur},
Voici le lien du groupe WhatsApp « {nomGroupe} » de Rewayah Academy : {lien}
Dans ce groupe, chaque membre voit le numéro des autres.
#RA_STAFF
Rewayah Academy'),
  ('lien_groupe', 'en', 'Assalamu alaykum {prenomTuteur},
Here is the link to the Rewayah Academy WhatsApp group "{nomGroupe}": {lien}
In this group, every member can see the others'' numbers.
#RA_STAFF
Rewayah Academy'),
  ('lien_groupe', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
هذا رابط مجموعة واتساب «{nomGroupe}» التابعة لـRewayah Academy: {lien}
في هذه المجموعة يرى كلّ عضو أرقام الآخرين.
#RA_STAFF
Rewayah Academy'),
  ('en_attente', 'fr', 'Assalamou alaykum {prenomTuteur},
Il n''y a pas encore de place [pour {prenom} / pour vous] à l''horaire demandé. Les horaires ouverts sont dans l''application : vous pouvez en choisir un autre.
#RA_STAFF
Rewayah Academy'),
  ('en_attente', 'en', 'Assalamu alaykum {prenomTuteur},
There is no place yet [for {prenom} / for you] at the requested time. The open times are in the app: you can choose another one.
#RA_STAFF
Rewayah Academy'),
  ('en_attente', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
لا يوجد بعدُ مكانٌ [لـ{prenom} / لك] في الموعد المطلوب. المواعيد المتاحة في التطبيق، ويمكنكم اختيار موعد آخر.
#RA_STAFF
Rewayah Academy'),
  ('confirmer_numero', 'fr', 'Assalamou alaykum {prenomTuteur},
Ce numéro WhatsApp est celui que nous avons [pour la famille de {prenom} / pour vous]. Pouvez-vous confirmer qu''il est le bon, en répondant ici ?
#RA_STAFF
Rewayah Academy'),
  ('confirmer_numero', 'en', 'Assalamu alaykum {prenomTuteur},
This is the WhatsApp number we have [for {prenom}''s family / for you]. Can you confirm it is the right one by replying here?
#RA_STAFF
Rewayah Academy'),
  ('confirmer_numero', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
هذا رقم الواتساب المسجَّل لدينا [لعائلة {prenom} / لك]. هل تؤكدون أنه الرقم الصحيح بالردّ هنا؟
#RA_STAFF
Rewayah Academy'),
  ('candidature_manque', 'fr', 'Assalamou alaykum {titre} {prenomTuteur},
Il manque encore à votre candidature : {manque}. Vous pouvez l''ajouter dans l''application, dans « Votre candidature ».
#RA_STAFF
Rewayah Academy'),
  ('candidature_manque', 'en', 'Assalamu alaykum {titre} {prenomTuteur},
Your application is still missing: {manque}. You can add it in the app, under "Your application".
#RA_STAFF
Rewayah Academy'),
  ('candidature_manque', 'ar', 'السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
ما زال ينقص طلب ترشحك: {manque}. يمكنك إضافته من التطبيق، في «طلب ترشحك».
بارك الله فيك.
#RA_STAFF
Rewayah Academy'),
  ('faisons_connaissance', 'fr', 'Assalamou alaykum {titre} {prenomTuteur},
Votre candidature avance : nous aimerions faire connaissance. La suite est dans l''application, dans « Faisons connaissance ».
#RA_STAFF
Rewayah Academy'),
  ('faisons_connaissance', 'en', 'Assalamu alaykum {titre} {prenomTuteur},
Your application is moving forward: we would like to get to know you. The next step is in the app, under "Let''s get to know each other".
#RA_STAFF
Rewayah Academy'),
  ('faisons_connaissance', 'ar', 'السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
تقدّم طلب ترشحك، ونودّ أن نتعارف. الخطوة التالية في التطبيق، في «لنتعارف».
بارك الله فيك.
#RA_STAFF
Rewayah Academy'),
  ('bienvenue_equipe', 'fr', 'Assalamou alaykum {titre} {prenomTuteur},
Bienvenue dans l''équipe de Rewayah Academy. Il vous reste à configurer votre espace, dans l''application.
#RA_STAFF
Rewayah Academy'),
  ('bienvenue_equipe', 'en', 'Assalamu alaykum {titre} {prenomTuteur},
Welcome to the Rewayah Academy team. You still need to set up your space, in the app.
#RA_STAFF
Rewayah Academy'),
  ('bienvenue_equipe', 'ar', 'السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
مرحبًا بك في فريق Rewayah Academy. بقي أن تهيّئ مساحتك في التطبيق.
بارك الله فيك.
#RA_STAFF
Rewayah Academy'),
  ('point_fin_seance', 'fr', 'Assalamou alaykum {titre} {prenomTuteur},
Le point de fin de séance de {classe} du {date} n''est pas encore rempli. Il se remplit dans l''application.
Merci.
#RA_STAFF
Rewayah Academy'),
  ('point_fin_seance', 'en', 'Assalamu alaykum {titre} {prenomTuteur},
The end-of-session check for {classe} on {date} is not filled in yet. It is filled in in the app.
Thank you.
#RA_STAFF
Rewayah Academy'),
  ('point_fin_seance', 'ar', 'السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
لم يُملأ بعدُ ملخّص نهاية الحصة لفصل {classe} يوم {date}. يُملأ من التطبيق.
بارك الله فيك.
#RA_STAFF
Rewayah Academy'),
  ('coordonnees_versement', 'fr', 'Assalamou alaykum {titre} {prenomTuteur},
Vos coordonnées de versement manquent encore. Sans elles, la paie ne peut pas être versée. Elles se saisissent dans l''application, dans « Mes coordonnées de versement ».
#RA_STAFF
Rewayah Academy'),
  ('coordonnees_versement', 'en', 'Assalamu alaykum {titre} {prenomTuteur},
Your payment details are still missing. Without them, your pay cannot be sent. You can enter them in the app, under "My payment details".
#RA_STAFF
Rewayah Academy'),
  ('coordonnees_versement', 'ar', 'السلام عليكم ورحمة الله وبركاته {titre} {prenomTuteur}،
ما زالت بيانات التحويل الخاصة بك ناقصة، ولا يمكن تحويل مستحقاتك دونها. تُدخَل من التطبيق، في «بيانات التحويل الخاصة بي».
بارك الله فيك.
#RA_STAFF
Rewayah Academy'),
  ('libre', 'fr', 'Assalamou alaykum {prenomTuteur},
(votre message)
#RA_STAFF
Rewayah Academy'),
  ('libre', 'en', 'Assalamu alaykum {prenomTuteur},
(your message)
#RA_STAFF
Rewayah Academy'),
  ('libre', 'ar', 'السلام عليكم ورحمة الله وبركاته {prenomTuteur}،
(رسالتكم)
#RA_STAFF
Rewayah Academy');

ALTER TABLE private.notes_eleve
  ADD COLUMN contact_modele text REFERENCES private.whatsapp_modeles_catalogue(code),
  ADD CONSTRAINT notes_eleve_contact_modele_whatsapp CHECK (contact_modele IS NULL OR contact_canal = 'whatsapp');
COMMENT ON COLUMN private.notes_eleve.contact_modele IS
  'WHATSAPP-MODELES : le modele WhatsApp ouvert avant « Oui, noter le contact » ; nul pour toute autre note.';

INSERT INTO private.gestes_catalogue (nom, capacite, rubrique, description, parametres, lecture, agent, lot) VALUES
  ('modifier_whatsapp_modele', 'reglages.generaux', 'reglages',
   'Modifier le texte d''un modele WhatsApp de l''academie dans une langue ; seuls les champs du modele sont admis',
   '[{"nom":"p_code","type":"text","requis":true,"sens":"le modele"},{"nom":"p_langue","type":"text","requis":true,"sens":"fr, en ou ar"},{"nom":"p_texte","type":"text","requis":true,"sens":"le texte"},{"nom":"p_cle","type":"uuid","requis":true,"sens":"cle d''idempotence"}]'::jsonb,
   false, 'jamais', 'WHATSAPP-MODELES')
ON CONFLICT (nom) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2. Aides privees : mots dans la langue du message, remplissage
-- ---------------------------------------------------------------------------
CREATE FUNCTION private.wm_jour(p_isodow integer, p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT (CASE p_langue
    WHEN 'en' THEN ARRAY['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday']
    WHEN 'ar' THEN ARRAY['الاثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت','الأحد']
    ELSE ARRAY['lundi','mardi','mercredi','jeudi','vendredi','samedi','dimanche'] END)[p_isodow];
$function$;

CREATE FUNCTION private.wm_mois(p_mois integer, p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT (CASE p_langue
    WHEN 'en' THEN ARRAY['January','February','March','April','May','June','July','August','September','October',
                         'November','December']
    WHEN 'ar' THEN ARRAY['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر']
    ELSE ARRAY['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre',
               'décembre'] END)[p_mois];
$function$;

-- « lundi 5 janvier », « Monday 5 January », « الاثنين 5 يناير ».
CREATE FUNCTION private.wm_date(p_jour date, p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.wm_jour(pg_catalog.date_part('isodow', p_jour)::integer, p_langue) || ' '
         || pg_catalog.date_part('day', p_jour)::integer::text || ' '
         || private.wm_mois(pg_catalog.date_part('month', p_jour)::integer, p_langue);
$function$;

-- « a et b », « a, b et c » ; « a and b » ; « a وb ».
CREATE FUNCTION private.wm_liste(p_mots text[], p_langue text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT CASE
    WHEN coalesce(pg_catalog.cardinality(p_mots), 0) = 0 THEN NULL
    WHEN pg_catalog.cardinality(p_mots) = 1 THEN p_mots[1]
    WHEN p_langue = 'ar' THEN pg_catalog.array_to_string(p_mots, ' و')
    ELSE pg_catalog.array_to_string(p_mots[1:pg_catalog.cardinality(p_mots) - 1], ', ')
         || CASE p_langue WHEN 'en' THEN ' and ' ELSE ' et ' END || p_mots[pg_catalog.cardinality(p_mots)] END;
$function$;

-- Remplit un modele : [A / B] garde A pour le tuteur, B pour l'eleve adulte ; {champ} prend la valeur de p_faits.
-- Nul si un champ reste sans valeur : jamais un texte a trous.
CREATE FUNCTION private.wm_remplir(p_texte text, p_adulte boolean, p_faits jsonb)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v text := p_texte;
  v_m text[];
  v_cle text;
BEGIN
  LOOP
    v_m := pg_catalog.regexp_match(v, '\[([^\[\]]*?) / ([^\[\]]*?)\]');
    EXIT WHEN v_m IS NULL;
    v := pg_catalog.regexp_replace(v, '\[([^\[\]]*?) / ([^\[\]]*?)\]',
      pg_catalog.replace(CASE WHEN p_adulte THEN v_m[2] ELSE v_m[1] END, '\', '\\'));
  END LOOP;
  FOR v_cle IN SELECT k FROM pg_catalog.jsonb_object_keys(coalesce(p_faits, '{}'::pg_catalog.jsonb)) k LOOP
    IF p_faits ->> v_cle IS NOT NULL THEN
      v := pg_catalog.replace(v, '{' || v_cle || '}', p_faits ->> v_cle);
    END IF;
  END LOOP;
  IF v ~ '\{[A-Za-z]+\}' THEN
    RETURN NULL;
  END IF;
  -- Une forme vide laisse deux espaces, ou une espace avant la ponctuation.
  v := pg_catalog.regexp_replace(v, ' {2,}', ' ', 'g');
  v := pg_catalog.regexp_replace(v, ' ([.,،])', '\1', 'g');
  RETURN v;
END;
$function$;

-- Les champs {x} d'un texte, sans doublon.
CREATE FUNCTION private.wm_champs(p_texte text)
RETURNS text[]
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT coalesce(pg_catalog.array_agg(DISTINCT m[1] ORDER BY m[1]), '{}')
    FROM pg_catalog.regexp_matches(coalesce(p_texte, ''), '\{([A-Za-z]+)\}', 'g') m;
$function$;

-- ---------------------------------------------------------------------------
-- 3. Les modeles, pour la page des reglages
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.whatsapp_modeles_direction()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM private.exiger_capacite('reglages.generaux');
  RETURN coalesce((
    SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
             'code', c.code, 'ordre', c.ordre, 'public', c.public, 'variables', pg_catalog.to_jsonb(c.variables),
             'textes', (SELECT pg_catalog.jsonb_object_agg(m.langue, m.texte)
                          FROM private.whatsapp_modeles m WHERE m.code = c.code),
             'modifie', (SELECT pg_catalog.jsonb_build_object(
                                  'par', pg_catalog.btrim(coalesce(p.first_name, '') || ' '
                                    || coalesce(pg_catalog.left(pg_catalog.btrim(p.last_name), 1) || '.', '')),
                                  'le', pg_catalog.to_char(m.modifie_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
                                  'langue', m.langue)
                           FROM private.whatsapp_modeles m LEFT JOIN public.profiles p ON p.id = m.modifie_par
                          WHERE m.code = c.code AND m.modifie_le IS NOT NULL
                          ORDER BY m.modifie_le DESC LIMIT 1))
             ORDER BY c.ordre)
      FROM private.whatsapp_modeles_catalogue c), '[]'::pg_catalog.jsonb);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Modifier un modele (geste)
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.modifier_whatsapp_modele(p_code text, p_langue text, p_texte text, p_cle uuid)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_texte text := pg_catalog.btrim(coalesce(p_texte, ''));
  v_o jsonb;
  v_variables text[];
  v_inconnus text[];
BEGIN
  v_o := private.ge_ouvrir('modifier_whatsapp_modele', p_cle,
    pg_catalog.jsonb_build_object('code', p_code, 'langue', p_langue, 'texte', pg_catalog.md5(v_texte)), NULL, false);
  IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; END IF;
  IF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;

  SELECT c.variables INTO v_variables FROM private.whatsapp_modeles_catalogue c WHERE c.code = p_code;
  IF NOT FOUND THEN
    RETURN private.ge_refuser('modifier_whatsapp_modele', v_o, 'introuvable',
      pg_catalog.jsonb_build_object('cible', 'modele'), 'reglage', NULL);
  END IF;
  IF p_langue IS NULL OR p_langue NOT IN ('fr', 'en', 'ar') THEN
    RETURN private.ge_refuser('modifier_whatsapp_modele', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'langue'), 'reglage', NULL);
  END IF;
  IF pg_catalog.length(v_texte) NOT BETWEEN 1 AND 2000 THEN
    RETURN private.ge_refuser('modifier_whatsapp_modele', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'texte'), 'reglage', NULL);
  END IF;
  SELECT coalesce(pg_catalog.array_agg(x ORDER BY x), '{}') INTO v_inconnus
    FROM pg_catalog.unnest(private.wm_champs(v_texte)) x WHERE NOT (x = ANY (v_variables));
  IF pg_catalog.cardinality(v_inconnus) > 0 THEN
    RETURN private.ge_refuser('modifier_whatsapp_modele', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'champs', 'inconnus', pg_catalog.to_jsonb(v_inconnus)), 'reglage', NULL);
  END IF;
  -- Un crochet sans sa barre (« [tuteur / adulte] ») laisserait un texte casse.
  IF pg_catalog.length(v_texte) - pg_catalog.length(pg_catalog.replace(v_texte, '[', ''))
     <> pg_catalog.length(v_texte) - pg_catalog.length(pg_catalog.replace(v_texte, ']', ''))
     OR pg_catalog.regexp_replace(v_texte, '\[[^\[\]]*? / [^\[\]]*?\]', '', 'g') ~ '[\[\]]' THEN
    RETURN private.ge_refuser('modifier_whatsapp_modele', v_o, 'parametre_invalide',
      pg_catalog.jsonb_build_object('champ', 'crochets'), 'reglage', NULL);
  END IF;

  INSERT INTO private.whatsapp_modeles (code, langue, texte, modifie_par, modifie_le)
  VALUES (p_code, p_langue, v_texte, (v_o ->> 'acteur')::uuid, pg_catalog.clock_timestamp())
  ON CONFLICT (code, langue) DO UPDATE
    SET texte = EXCLUDED.texte, modifie_par = EXCLUDED.modifie_par, modifie_le = EXCLUDED.modifie_le;

  -- Le texte n'est jamais copie dans le journal.
  RETURN private.ge_conclure('modifier_whatsapp_modele', p_cle, v_o, 'fait', '{}'::pg_catalog.jsonb,
    pg_catalog.jsonb_build_object('code', p_code, 'langue', p_langue), 'reglage', NULL, NULL, NULL,
    pg_catalog.jsonb_build_object('code', p_code, 'langue', p_langue));
END;
$function$;

-- ---------------------------------------------------------------------------
-- 5. Les modeles remplis pour la famille d'un eleve (lecture)
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.whatsapp_modeles_eleve(p_eleve uuid, p_langue text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_cand public.candidatures;
  v_contact public.profiles;
  v_eleve public.profiles;
  v_adulte boolean;
  v_langue text;
  v_fuseau text;
  v_groupe public.groupes;
  v_creneaux record;
  v_prochain timestamptz;
  v_jours text[] := '{}';
  v_heures text[] := '{}';
  v_mecque text[] := '{}';
  v_absence record;
  v_facture public.factures_mensuelles;
  v_jour_susp integer;
  v_susp date;
  v_aujourdhui date;
  v_suspendu boolean;
  v_commence boolean;
  v_faits jsonb;
  v_raisons jsonb := '{}'::pg_catalog.jsonb;
  v_dates jsonb := '{}'::pg_catalog.jsonb;
  v_modeles jsonb := '[]'::pg_catalog.jsonb;
  v_m record;
  v_texte text;
  v_raison text;
  v_propose text;
  v_dernier jsonb;
BEGIN
  IF NOT (coalesce(private.a_capacite('eleves.voir_contact'), false)
          OR coalesce(private.a_capacite('inscriptions.contacter'), false)) THEN
    RAISE EXCEPTION 'modeles WhatsApp : capacite requise' USING ERRCODE = '42501';
  END IF;
  IF public.agent_identite_masquee() THEN
    RETURN pg_catalog.jsonb_build_object('masque', true, 'modeles', '[]'::pg_catalog.jsonb);
  END IF;
  SELECT p.* INTO v_eleve FROM public.profiles p
   WHERE p.id = p_eleve AND EXISTS (SELECT 1 FROM public.student_profiles sp WHERE sp.profile_id = p.id);
  IF NOT FOUND THEN
    RAISE EXCEPTION 'eleve introuvable' USING ERRCODE = 'P0002';
  END IF;

  -- La personne a qui l'on ecrit : celle de la demande d'admission (l'adulte lui-meme, sinon le titulaire).
  SELECT c.* INTO v_cand FROM public.candidatures c WHERE c.id = private.lot5_candidature(NULL, p_eleve);
  IF v_cand.profile_id IS NOT NULL THEN
    SELECT p.* INTO v_contact FROM public.profiles p WHERE p.id = v_cand.profile_id;
  END IF;
  v_adulte := v_cand.profile_id IS NOT NULL AND v_cand.profile_id = p_eleve;
  v_langue := CASE
    WHEN p_langue IN ('fr', 'en', 'ar') THEN p_langue
    WHEN v_contact.langue_communication IN ('fr', 'en', 'ar') THEN v_contact.langue_communication
    WHEN v_cand.langue IN ('fr', 'en', 'ar') THEN v_cand.langue
    ELSE 'fr' END;
  SELECT z.name INTO v_fuseau FROM pg_catalog.pg_timezone_names z
   WHERE z.name = coalesce(
     nullif(v_cand.fuseau_iana, ''),
     (SELECT nullif(h.timezone, '') FROM public.households h WHERE h.id = coalesce(v_contact.household_id, v_eleve.household_id)),
     (SELECT c.value #>> '{}' FROM public.app_config c WHERE c.key = 'fuseau_academie'));
  v_fuseau := coalesce(v_fuseau, 'Asia/Riyadh');
  v_aujourdhui := (pg_catalog.now() AT TIME ZONE v_fuseau)::date;

  -- La classe en cours (la plus recente) et ses creneaux, lus chez la famille puis a La Mecque.
  SELECT g.* INTO v_groupe
    FROM public.groupe_membres m JOIN public.groupes g ON g.id = m.groupe_id AND g.ended_at IS NULL
   WHERE m.student_id = p_eleve AND m.left_at IS NULL
   ORDER BY m.joined_at DESC, m.groupe_id LIMIT 1;
  IF v_groupe.id IS NOT NULL THEN
    FOR v_creneaux IN
      WITH k AS (
        SELECT gc.weekday, gc.hour_local, gc.minute_local FROM public.groupe_creneaux gc WHERE gc.groupe_id = v_groupe.id
        UNION ALL
        SELECT v_groupe.weekday, v_groupe.hour_local, v_groupe.minute_local
         WHERE NOT EXISTS (SELECT 1 FROM public.groupe_creneaux gc WHERE gc.groupe_id = v_groupe.id)
      ), t AS (
        SELECT ((((pg_catalog.now() AT TIME ZONE v_groupe.timezone_iana)::date
                  + ((k.weekday - pg_catalog.date_part('isodow', pg_catalog.now() AT TIME ZONE v_groupe.timezone_iana)::integer + 7) % 7))
                 + pg_catalog.make_time(k.hour_local, k.minute_local, 0)) AT TIME ZONE v_groupe.timezone_iana) AS debut
          FROM k
      )
      SELECT CASE WHEN t.debut < pg_catalog.now() THEN t.debut + interval '7 days' ELSE t.debut END AS debut FROM t
       ORDER BY pg_catalog.date_part('isodow', (CASE WHEN t.debut < pg_catalog.now() THEN t.debut + interval '7 days' ELSE t.debut END) AT TIME ZONE v_fuseau),
                pg_catalog.to_char((CASE WHEN t.debut < pg_catalog.now() THEN t.debut + interval '7 days' ELSE t.debut END) AT TIME ZONE v_fuseau, 'HH24:MI')
    LOOP
      v_jours := v_jours || private.wm_jour(pg_catalog.date_part('isodow', v_creneaux.debut AT TIME ZONE v_fuseau)::integer, v_langue);
      v_heures := v_heures || pg_catalog.to_char(v_creneaux.debut AT TIME ZONE v_fuseau, 'HH24:MI');
      v_mecque := v_mecque || pg_catalog.to_char(v_creneaux.debut AT TIME ZONE 'Asia/Riyadh', 'HH24:MI');
      IF v_prochain IS NULL OR v_creneaux.debut < v_prochain THEN
        v_prochain := v_creneaux.debut;
      END IF;
    END LOOP;
  END IF;

  -- La derniere absence notee (presence « absente ») des 30 derniers jours.
  SELECT s.started_at, g.libelle INTO v_absence
    FROM public.session_participants sp
    JOIN public.sessions s ON s.id = sp.session_id
    LEFT JOIN public.groupes g ON g.id = s.groupe_id
   WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL AND s.deleted_at IS NULL
     AND s.started_at >= pg_catalog.now() - interval '30 days'
     AND s.status IN ('ended', 'teacher_absent', 'student_absent', 'tech_failure')
     AND public.etat_presence(s.id, p_eleve)::text = 'absente'
   ORDER BY s.started_at DESC LIMIT 1;
  SELECT EXISTS (
    SELECT 1 FROM public.session_participants sp JOIN public.sessions s ON s.id = sp.session_id
     WHERE sp.profile_id = p_eleve AND sp.deleted_at IS NULL AND s.deleted_at IS NULL
       AND s.status IN ('ended', 'teacher_absent', 'student_absent', 'tech_failure')) INTO v_commence;

  -- Le paiement : la plus ancienne facture a financer ; le jour de suspension de sa politique. Jamais un montant.
  SELECT f.* INTO v_facture FROM public.factures_mensuelles f
   WHERE f.profile_id = p_eleve AND f.statut = 'a_financer' AND f.total_mineur > 0
   ORDER BY f.mois, f.emise_le, f.id LIMIT 1;
  v_suspendu := private.fac_eleve_suspendu(p_eleve);
  IF v_facture.id IS NOT NULL THEN
    SELECT p.jour_suspension INTO v_jour_susp FROM public.politiques_commerciales p WHERE p.version = v_facture.politique_version;
    IF v_jour_susp IS NOT NULL THEN
      v_susp := v_facture.mois + (LEAST(v_jour_susp,
        pg_catalog.date_part('day', (v_facture.mois + interval '1 month - 1 day'))::integer) - 1);
    END IF;
  END IF;

  v_faits := pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
    'prenomTuteur', coalesce(nullif(pg_catalog.btrim(v_contact.first_name), ''),
                             nullif(pg_catalog.split_part(pg_catalog.btrim(v_cand.nom_complet), ' ', 1), ''),
                             CASE WHEN v_adulte OR v_cand.id IS NULL THEN nullif(pg_catalog.btrim(v_eleve.first_name), '') END),
    'prenom', nullif(pg_catalog.btrim(v_eleve.first_name), ''),
    'classe', v_groupe.libelle,
    'manque', private.wm_liste(ARRAY(
       SELECT CASE x
         WHEN 'photo' THEN CASE v_langue WHEN 'en' THEN 'the photo' WHEN 'ar' THEN 'الصورة' ELSE 'la photo' END
         ELSE CASE v_langue WHEN 'en' THEN 'the registration form to finish' WHEN 'ar' THEN 'إكمال استمارة التسجيل'
                            ELSE 'la fiche d''inscription à terminer' END END
         FROM pg_catalog.unnest(private.mg_manques(p_eleve)) WITH ORDINALITY u(x, n) ORDER BY u.n), v_langue)));
  -- Un seul horaire (meme heure chaque jour) : sinon « le {jour} a {heure} » mentirait.
  IF pg_catalog.cardinality(v_jours) > 0
     AND (SELECT pg_catalog.count(DISTINCT h) FROM pg_catalog.unnest(v_heures) h) = 1 THEN
    v_faits := v_faits || pg_catalog.jsonb_build_object('jour', private.wm_liste(v_jours, v_langue),
      'heure', v_heures[1], 'heureMecque', v_mecque[1]);
  END IF;

  FOR v_m IN SELECT c.code, c.ordre, c.public, m.texte
               FROM private.whatsapp_modeles_catalogue c
               JOIN private.whatsapp_modeles m ON m.code = c.code AND m.langue = v_langue
              WHERE c.public IN ('famille', 'tous')
              ORDER BY c.ordre LOOP
    v_raison := CASE v_m.code
      WHEN 'manque_dossier' THEN CASE WHEN NOT v_faits ? 'manque' THEN 'rien_ne_manque' END
      WHEN 'classe_attribuee' THEN CASE WHEN v_groupe.id IS NULL THEN 'sans_classe'
                                        WHEN NOT v_faits ? 'jour' THEN 'plusieurs_horaires' END
      WHEN 'premier_cours' THEN CASE WHEN v_groupe.id IS NULL THEN 'sans_classe'
                                     WHEN v_commence THEN 'deja_commence'
                                     WHEN v_prochain IS NULL THEN 'sans_premiere_seance' END
      WHEN 'absence' THEN CASE WHEN v_absence.started_at IS NULL THEN 'sans_absence' END
      WHEN 'paiement_attendu' THEN CASE WHEN v_facture.id IS NULL THEN 'paiement_a_jour'
                                        WHEN v_suspendu THEN 'deja_suspendu'
                                        WHEN private.fac_paiement_en_attente(p_eleve) THEN 'paiement_en_attente'
                                        WHEN private.fac_bourse_couvre(p_eleve, v_facture.mois) THEN 'paiement_a_jour'
                                        WHEN v_susp IS NULL THEN 'sans_jour_suspension'
                                        WHEN v_susp < v_aujourdhui THEN 'suspension_passee' END
      WHEN 'paiement_suspendu' THEN CASE WHEN NOT v_suspendu THEN 'pas_suspendu'
                                         WHEN v_facture.id IS NULL THEN 'paiement_a_jour' END
      WHEN 'seance_reportee' THEN 'hors_dossier'
      WHEN 'changement_horaire' THEN 'hors_dossier'
      WHEN 'lien_groupe' THEN 'registre_groupes_absent'
      WHEN 'en_attente' THEN CASE WHEN v_groupe.id IS NOT NULL THEN 'deja_en_classe' END
      ELSE NULL END;
    v_texte := NULL;
    IF v_raison IS NULL THEN
      v_texte := private.wm_remplir(v_m.texte, v_adulte, v_faits || pg_catalog.jsonb_strip_nulls(
        CASE v_m.code
          WHEN 'premier_cours' THEN pg_catalog.jsonb_build_object(
            'date', private.wm_date((v_prochain AT TIME ZONE v_fuseau)::date, v_langue),
            'heure', pg_catalog.to_char(v_prochain AT TIME ZONE v_fuseau, 'HH24:MI'),
            'heureMecque', pg_catalog.to_char(v_prochain AT TIME ZONE 'Asia/Riyadh', 'HH24:MI'))
          WHEN 'absence' THEN pg_catalog.jsonb_build_object(
            'date', private.wm_date((v_absence.started_at AT TIME ZONE v_fuseau)::date, v_langue),
            'classe', coalesce(v_absence.libelle, v_groupe.libelle))
          WHEN 'paiement_attendu' THEN pg_catalog.jsonb_build_object(
            'mois', private.wm_mois(pg_catalog.date_part('month', v_facture.mois)::integer, v_langue),
            'date', private.wm_date(v_susp, v_langue))
          WHEN 'paiement_suspendu' THEN pg_catalog.jsonb_build_object(
            'mois', private.wm_mois(pg_catalog.date_part('month', v_facture.mois)::integer, v_langue))
          ELSE '{}'::pg_catalog.jsonb END));
      IF v_texte IS NULL THEN
        v_raison := 'champ_inconnu';
      END IF;
    END IF;
    v_modeles := v_modeles || pg_catalog.jsonb_build_object(
      'code', v_m.code, 'ordre', v_m.ordre, 'possible', v_raison IS NULL, 'raison', v_raison, 'texte', v_texte);
  END LOOP;

  -- Le modele propose en premier : ce que la situation demande le plus.
  SELECT e ->> 'code' INTO v_propose
    FROM pg_catalog.jsonb_array_elements(v_modeles) e
   WHERE (e ->> 'possible')::boolean
     AND e ->> 'code' IN ('paiement_suspendu', 'paiement_attendu', 'absence', 'manque_dossier', 'premier_cours', 'en_attente')
   ORDER BY pg_catalog.array_position(ARRAY['paiement_suspendu', 'paiement_attendu', 'absence', 'manque_dossier',
                                            'premier_cours', 'en_attente'], e ->> 'code')
   LIMIT 1;

  -- Le dernier contact WhatsApp note sur l'eleve : « Contacte par WhatsApp par X, le ... (modele) ».
  SELECT pg_catalog.jsonb_build_object(
           'par', pg_catalog.btrim(coalesce(p.first_name, '') || ' '
                   || coalesce(pg_catalog.left(pg_catalog.btrim(p.last_name), 1) || '.', '')),
           'le', pg_catalog.to_char(n.contact_le AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
           'modele', n.contact_modele)
    INTO v_dernier
    FROM private.notes_eleve n LEFT JOIN public.profiles p ON p.id = n.auteur_id
   WHERE n.eleve_id = p_eleve AND n.contact_canal = 'whatsapp' AND n.retiree_le IS NULL AND n.efface_le IS NULL
   ORDER BY n.contact_le DESC NULLS LAST, n.cree_le DESC LIMIT 1;

  RETURN pg_catalog.jsonb_build_object(
    'masque', false,
    'langue', v_langue,
    'adulte', v_adulte,
    'propose', v_propose,
    'dernierContact', v_dernier,
    'peutNoter', coalesce(private.a_capacite('eleves.noter'), false),
    'modeles', v_modeles);
END;
$function$;

-- ---------------------------------------------------------------------------
-- 6. Noter le contact WhatsApp (le geste existant, puis le modele sur la note)
-- ---------------------------------------------------------------------------
CREATE FUNCTION public.noter_contact_whatsapp(
  p_eleve uuid, p_modele text, p_texte text, p_contact_le timestamptz, p_cle_idempotence text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_r jsonb;
BEGIN
  PERFORM private.exiger_capacite('eleves.noter');
  IF p_modele IS NULL OR NOT EXISTS (SELECT 1 FROM private.whatsapp_modeles_catalogue c WHERE c.code = p_modele) THEN
    RETURN private.ge_reponse(false, 'parametre_invalide', pg_catalog.jsonb_build_object('champ', 'modele'),
      '{}'::pg_catalog.jsonb);
  END IF;
  -- Le moment vient de l'appareil, fixe avec la cle : un second toucher rejoue le meme geste.
  v_r := public.noter_contact_eleve(p_eleve, 'whatsapp', p_texte, p_contact_le, p_cle_idempotence);
  IF coalesce((v_r ->> 'ok')::boolean, false) AND v_r #>> '{donnees,noteId}' IS NOT NULL THEN
    UPDATE private.notes_eleve n SET contact_modele = p_modele
     WHERE n.id = (v_r #>> '{donnees,noteId}')::uuid AND n.contact_modele IS NULL;
  END IF;
  RETURN v_r;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 7. Droits
-- ---------------------------------------------------------------------------
DO $droits$
DECLARE
  v_f pg_catalog.regprocedure;
  v_role text;
BEGIN
  FOREACH v_f IN ARRAY ARRAY[
    'private.wm_jour(integer,text)'::pg_catalog.regprocedure,
    'private.wm_mois(integer,text)'::pg_catalog.regprocedure,
    'private.wm_date(date,text)'::pg_catalog.regprocedure,
    'private.wm_liste(text[],text)'::pg_catalog.regprocedure,
    'private.wm_remplir(text,boolean,jsonb)'::pg_catalog.regprocedure,
    'private.wm_champs(text)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'authenticated', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
  END LOOP;

  FOREACH v_f IN ARRAY ARRAY[
    'public.whatsapp_modeles_direction()'::pg_catalog.regprocedure,
    'public.modifier_whatsapp_modele(text,text,text,uuid)'::pg_catalog.regprocedure,
    'public.whatsapp_modeles_eleve(uuid,text)'::pg_catalog.regprocedure,
    'public.noter_contact_whatsapp(uuid,text,text,timestamp with time zone,text)'::pg_catalog.regprocedure
  ] LOOP
    EXECUTE pg_catalog.format('ALTER FUNCTION %s OWNER TO postgres', v_f);
    EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', v_f);
    FOREACH v_role IN ARRAY ARRAY['anon', 'service_role', 'agent_ro'] LOOP
      IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles r WHERE r.rolname = v_role) THEN
        EXECUTE pg_catalog.format('REVOKE ALL ON FUNCTION %s FROM %I', v_f, v_role);
      END IF;
    END LOOP;
    EXECUTE pg_catalog.format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_f);
  END LOOP;

  COMMENT ON FUNCTION public.whatsapp_modeles_direction() IS
    'WHATSAPP-MODELES: guard_type=CAPACITE:reglages.generaux; owner=postgres; search_path=""; les modeles WhatsApp par langue, pour les reglages.';
  COMMENT ON FUNCTION public.modifier_whatsapp_modele(text, text, text, uuid) IS
    'WHATSAPP-MODELES: guard_type=CAPACITE:reglages.generaux (catalogue des gestes); owner=postgres; search_path=""; seuls les champs du modele ; jamais le texte au journal. Must-pass: scenarios_whatsapp_modeles.sql.';
  COMMENT ON FUNCTION public.whatsapp_modeles_eleve(uuid, text) IS
    'WHATSAPP-MODELES: guard_type=CAPACITE:eleves.voir_contact|inscriptions.contacter; owner=postgres; search_path=""; nulle sous masquage ; modeles remplis par le serveur, impossibles avec leur raison ; dernier contact WhatsApp note. Lecture seule.';
  COMMENT ON FUNCTION public.noter_contact_whatsapp(uuid, text, text, timestamp with time zone, text) IS
    'WHATSAPP-MODELES: guard_type=CAPACITE:eleves.noter (via noter_contact_eleve, catalogue des gestes); owner=postgres; search_path=""; pose le modele sur la note. Must-pass: scenarios_whatsapp_modeles.sql.';
END
$droits$;

-- ---------------------------------------------------------------------------
-- 8. Postflight
-- ---------------------------------------------------------------------------
DO $postflight$
DECLARE
  v_f text;
BEGIN
  IF (SELECT pg_catalog.count(*) FROM private.whatsapp_modeles) <> 54
     OR (SELECT pg_catalog.count(*) FROM private.whatsapp_modeles_catalogue) <> 18 THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES postflight : 18 modeles x 3 langues attendus';
  END IF;
  IF EXISTS (SELECT 1 FROM private.whatsapp_modeles m
              WHERE m.texte !~ E'#RA_STAFF\nRewayah Academy$') THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES postflight : signature manquante';
  END IF;
  IF EXISTS (SELECT 1 FROM private.whatsapp_modeles m JOIN private.whatsapp_modeles_catalogue c ON c.code = m.code
              WHERE NOT (private.wm_champs(m.texte) <@ c.variables)) THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES postflight : champ hors catalogue';
  END IF;
  IF NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c WHERE c.oid = 'private.whatsapp_modeles'::pg_catalog.regclass)
     OR NOT (SELECT c.relrowsecurity FROM pg_catalog.pg_class c
              WHERE c.oid = 'private.whatsapp_modeles_catalogue'::pg_catalog.regclass) THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES postflight : RLS absente';
  END IF;
  IF pg_catalog.has_table_privilege('authenticated', 'private.whatsapp_modeles', 'SELECT')
     OR pg_catalog.has_table_privilege('anon', 'private.whatsapp_modeles', 'SELECT') THEN
    RAISE EXCEPTION 'WHATSAPP-MODELES postflight : table des modeles lisible';
  END IF;
  FOREACH v_f IN ARRAY ARRAY['public.whatsapp_modeles_direction()', 'public.modifier_whatsapp_modele(text,text,text,uuid)',
                             'public.whatsapp_modeles_eleve(uuid,text)', 'public.noter_contact_whatsapp(uuid,text,text,timestamp with time zone,text)'] LOOP
    IF NOT pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'WHATSAPP-MODELES postflight : droits de % inattendus', v_f;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid = v_f::pg_catalog.regprocedure AND p.prosecdef
                     AND p.proconfig @> ARRAY['search_path=""']) THEN
      RAISE EXCEPTION 'WHATSAPP-MODELES postflight : % sans SECURITY DEFINER ou search_path vide', v_f;
    END IF;
  END LOOP;
  FOREACH v_f IN ARRAY ARRAY['private.wm_remplir(text,boolean,jsonb)', 'private.wm_champs(text)', 'private.wm_date(date,text)'] LOOP
    IF pg_catalog.has_function_privilege('authenticated', v_f, 'EXECUTE')
       OR pg_catalog.has_function_privilege('anon', v_f, 'EXECUTE') THEN
      RAISE EXCEPTION 'WHATSAPP-MODELES postflight : aide privee % executable', v_f;
    END IF;
  END LOOP;
END
$postflight$;
