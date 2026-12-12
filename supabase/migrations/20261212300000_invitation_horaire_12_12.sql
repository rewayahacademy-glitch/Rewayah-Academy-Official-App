-- INVITATION-HORAIRE du 12/12/2026 (directeur, 12/12/2026 : « vérifie les élèves inscrits qui n'ont pas encore
-- reçu une invitation pour choisir leur créneau. Et tu leur envoies un message […] tu leur proposes les créneaux
-- susceptibles d'ouvrir très vite […] si on les incite tous à choisir entre 2 à 3 classes maximum, surtout pour
-- les enfants et les adultes, on peut y arriver » ; WhatsApp impossible depuis l'application : courriel seul).
--
-- Met en file un courriel (modele `message_libre`, categorie `direction`) pour les 9 dossiers admis
-- (candidature `famille` ou `eleve_adulte`, etape `confirmee`, issue `en_cours`) dont aucun eleve n'a de classe
-- ni de demande d'horaire, relevés en production le 12/12/2026. Chaque message propose UN horaire deja publie
-- dans la vitrine, choisi pour rassembler les nouveaux eleves :
--   enfants, poular   : offre 2871f6cd (mer., sam., dim. 17 h Paris)  -> CAND-00720, CAND-00681, CAND-00645
--   enfants, francais : offre 5eb9f946 (mer., sam., dim. 17 h Paris)  -> CAND-00710, CAND-00675
--   femmes, poular    : offre eb2f8005 (mer., sam., dim. 15 h Paris)  -> CAND-00757 (Saratou Jalloh l'a deja choisie)
--   hommes, poular    : offre da527e33 (mar., jeu., sam. 19 h Paris)  -> CAND-00758, CAND-00759, CAND-00761
-- Aucune classe de test n'est citee (directeur, 12/12 : seules les classes de Nafissatou Diallo et de Thierno
-- Amadou Barry sont reelles ; les autres eleves en classe sont des tests).
-- Seuil d'ouverture lu en production le 12/12 : `demandes_creneaux.seuil_ouverture` = 2, d'ou la phrase
-- « dès que deux élèves ont choisi cet horaire, la classe peut ouvrir ».
--
-- CE QUI EST FAUX, INCONNU OU NON PROUVE
--  1. Le fuseau de CAND-00681, CAND-00675, CAND-00758, CAND-00759, CAND-00761 est inconnu : l'heure est
--     donnee « heure de Paris », puis La Mecque.
--  2. Enfants de 6 a 13 ans et filles et garcons dans la meme proposition : choix de l'agent, a confirmer par le
--     directeur avant de creer les classes.
--  3. Langue : `en` pour CAND-00681 (langue du formulaire) ; `fr` pour CAND-00720 malgre `en` au formulaire,
--     car le directeur lui a ecrit en francais (WhatsApp du 12/12) et la famille vit a Paris.
--  4. L'envoi reel est celui de la file existante (`courriels-envoi`), verifie apres installation.
--
-- Additif : aucune donnee existante modifiee hors la colonne `langue` des lignes creees ici ; idempotent
-- (cle `invitation-horaire-1212:<profil>`) ; un dossier qui a entre-temps une classe ou une demande ouverte
-- n'est pas relance.

DO $invitation$
DECLARE
  r record;
  v_id uuid;
  v_app constant text := 'https://app.rewayahacademy.com';
  v_fin_fr constant text := E'\n\nL''équipe Rewayah Academy';
  v_spam_fr constant text := 'Si nos précédents e-mails vous ont échappé, pensez à regarder aussi dans vos courriers indésirables.';
  v_choix_fr constant text := 'Deux possibilités :' || E'\n' ||
    '- Choisir vous-même : ouvrez https://app.rewayahacademy.com, connectez-vous avec cette adresse e-mail et choisissez cet horaire.' || E'\n';
  v_autre_fr constant text := E'\n\n' || 'Si cet horaire ne vous convient pas, répondez-nous avec les jours et heures possibles pour vous.';
  v_seuil_fr constant text := 'Dès que deux élèves ont choisi cet horaire, la classe peut ouvrir.';
  v_enf_poular constant text := 'Pour que la classe ouvre au plus vite, nous rassemblons les nouveaux élèves enfants qui apprennent en poular sur un seul horaire :' || E'\n' ||
    'mercredi, samedi et dimanche à 17 h, heure de Paris (19 h à La Mecque), séances d''une heure.';
  v_enf_francais constant text := 'Pour que la classe ouvre au plus vite, nous rassemblons les nouveaux élèves enfants qui apprennent en français sur un seul horaire :' || E'\n' ||
    'mercredi, samedi et dimanche à 17 h, heure de Paris (19 h à La Mecque), séances d''une heure.';
  v_hommes constant text := 'Pour que la classe ouvre au plus vite, nous rassemblons les nouveaux élèves hommes qui apprennent en poular sur un seul horaire :' || E'\n' ||
    'mardi, jeudi et samedi à 19 h, heure de Paris (21 h à La Mecque), séances d''une heure et demie.';
BEGIN
  IF pg_catalog.to_regprocedure('public.courriel_enfiler(text,text,text,uuid,jsonb,text,text,uuid)') IS NULL THEN
    RAISE EXCEPTION 'INVITATION-HORAIRE : courriel_enfiler manque';
  END IF;

  FOR r IN
    WITH textes(reference, langue, sujet, corps) AS (
      VALUES
      ('CAND-00720', 'fr',
       'Yely peut commencer très bientôt : choisissez son horaire',
       'Assalamu alaykum,' || E'\n\n' ||
       'J''espère que vous allez bien. Je vous écris de la part de Rewayah Academy pour finaliser l''inscription de Yely : il ne reste qu''une étape, choisir l''horaire de sa classe. ' || v_spam_fr || E'\n\n' ||
       v_enf_poular || E'\n' || v_seuil_fr || E'\n\n' ||
       v_choix_fr || '- Nous laisser faire : répondez simplement « D''accord » à ce message, et nous plaçons Yely sur cet horaire.' ||
       v_autre_fr || E'\n\n' || 'Nous avons hâte d''accueillir Yely !' || v_fin_fr),
      ('CAND-00645', 'fr',
       'Abdoul Gadiri peut commencer très bientôt : choisissez son horaire',
       'Assalamu alaykum,' || E'\n\n' ||
       'J''espère que vous allez bien. Je vous écris de la part de Rewayah Academy pour finaliser l''inscription d''Abdoul Gadiri : il ne reste qu''une étape, choisir l''horaire de sa classe. ' || v_spam_fr || E'\n\n' ||
       v_enf_poular || E'\n' || v_seuil_fr || E'\n\n' ||
       v_choix_fr || '- Nous laisser faire : répondez simplement « D''accord » à ce message, et nous plaçons Abdoul Gadiri sur cet horaire.' ||
       v_autre_fr || E'\n\n' || 'Nous avons hâte d''accueillir Abdoul Gadiri !' || v_fin_fr),
      ('CAND-00710', 'fr',
       'Hadja Safiatou peut commencer très bientôt : choisissez son horaire',
       'Assalamu alaykum,' || E'\n\n' ||
       'J''espère que vous allez bien. Je vous écris de la part de Rewayah Academy pour finaliser l''inscription de Hadja Safiatou : il ne reste qu''une étape, choisir l''horaire de sa classe. ' || v_spam_fr || E'\n\n' ||
       v_enf_francais || E'\n' || v_seuil_fr || E'\n\n' ||
       v_choix_fr || '- Nous laisser faire : répondez simplement « D''accord » à ce message, et nous plaçons Hadja Safiatou sur cet horaire.' ||
       v_autre_fr || E'\n\n' || 'Nous avons hâte d''accueillir Hadja Safiatou !' || v_fin_fr),
      ('CAND-00675', 'fr',
       'Boubacar et Mariama peuvent commencer très bientôt : choisissez leur horaire',
       'Assalamu alaykum,' || E'\n\n' ||
       'J''espère que vous allez bien. Je vous écris de la part de Rewayah Academy pour finaliser l''inscription de Boubacar et Mariama : il ne reste qu''une étape, choisir l''horaire de leur classe. ' || v_spam_fr || E'\n\n' ||
       v_enf_francais || E'\n' || v_seuil_fr || E'\n\n' ||
       v_choix_fr || '- Nous laisser faire : répondez simplement « D''accord » à ce message, et nous plaçons Boubacar et Mariama sur cet horaire.' ||
       v_autre_fr || E'\n\n' || 'Nous avons hâte d''accueillir Boubacar et Mariama !' || v_fin_fr),
      ('CAND-00681', 'en',
       'Ibrahima and Mamadou Yero can start very soon: choose their class time',
       'Assalamu alaykum,' || E'\n\n' ||
       'I hope you are well. I am writing on behalf of Rewayah Academy to complete the registration of Ibrahima and Mamadou Yero: one step is left, choosing the time of their class. If our previous emails slipped past you, please also check your spam folder.' || E'\n\n' ||
       'So that the class opens as soon as possible, we are gathering the new children who learn in Pulaar on a single class time:' || E'\n' ||
       'Wednesday, Saturday and Sunday at 5:00 pm, Paris time (7:00 pm in Makkah), one-hour sessions.' || E'\n' ||
       'As soon as two students have chosen this time, the class can open.' || E'\n\n' ||
       'Two options:' || E'\n' ||
       '- Choose yourself: open ' || v_app || ', sign in with this email address and choose this time.' || E'\n' ||
       '- Let us do it: simply reply "OK" to this message, and we will place Ibrahima and Mamadou Yero on this time.' || E'\n\n' ||
       'If this time does not suit you, reply with the days and times that work for you.' || E'\n\n' ||
       'We look forward to welcoming Ibrahima and Mamadou Yero!' || E'\n\n' || 'The Rewayah Academy team'),
      ('CAND-00757', 'fr',
       'Votre classe peut ouvrir très bientôt : choisissez votre horaire',
       'Assalamu alaykum Oumou,' || E'\n\n' ||
       'J''espère que vous allez bien. Votre admission chez Rewayah Academy est acceptée : il ne reste qu''une étape, choisir l''horaire de votre classe. ' || v_spam_fr || E'\n\n' ||
       'Pour que la classe ouvre au plus vite, nous rassemblons les nouvelles élèves femmes qui apprennent en poular sur un seul horaire :' || E'\n' ||
       'mercredi, samedi et dimanche à 15 h, heure de Belgique (17 h à La Mecque), séances d''une heure et demie.' || E'\n' ||
       'Une autre élève a déjà choisi cet horaire : avec vous, la classe peut ouvrir.' || E'\n\n' ||
       v_choix_fr || '- Nous laisser faire : répondez simplement « D''accord » à ce message, et nous vous plaçons sur cet horaire.' ||
       v_autre_fr || E'\n\n' || 'Nous avons hâte de vous accueillir !' || v_fin_fr),
      ('CAND-00758', 'fr',
       'Votre classe peut ouvrir très bientôt : choisissez votre horaire',
       'Assalamu alaykum Mamadou Moustapha,' || E'\n\n' ||
       'J''espère que vous allez bien. Votre admission chez Rewayah Academy est acceptée : il ne reste qu''une étape, choisir l''horaire de votre classe. ' || v_spam_fr || E'\n\n' ||
       v_hommes || E'\n' || v_seuil_fr || E'\n\n' ||
       v_choix_fr || '- Nous laisser faire : répondez simplement « D''accord » à ce message, et nous vous plaçons sur cet horaire.' ||
       v_autre_fr || E'\n\n' || 'Nous avons hâte de vous accueillir !' || v_fin_fr),
      ('CAND-00759', 'fr',
       'Votre classe peut ouvrir très bientôt : choisissez votre horaire',
       'Assalamu alaykum Aqibou,' || E'\n\n' ||
       'J''espère que vous allez bien. Votre admission chez Rewayah Academy est acceptée : il ne reste qu''une étape, choisir l''horaire de votre classe. ' || v_spam_fr || E'\n\n' ||
       v_hommes || E'\n' || v_seuil_fr || E'\n\n' ||
       v_choix_fr || '- Nous laisser faire : répondez simplement « D''accord » à ce message, et nous vous plaçons sur cet horaire.' ||
       v_autre_fr || E'\n\n' || 'Nous avons hâte de vous accueillir !' || v_fin_fr),
      ('CAND-00761', 'fr',
       'Votre classe peut ouvrir très bientôt : choisissez votre horaire',
       'Assalamu alaykum Tidiane,' || E'\n\n' ||
       'J''espère que vous allez bien. Votre admission chez Rewayah Academy est acceptée : il ne reste qu''une étape, choisir l''horaire de votre classe. ' || v_spam_fr || E'\n\n' ||
       v_hommes || E'\n' || v_seuil_fr || E'\n\n' ||
       v_choix_fr || '- Nous laisser faire : répondez simplement « D''accord » à ce message, et nous vous plaçons sur cet horaire.' ||
       v_autre_fr || E'\n\n' || 'Nous avons hâte de vous accueillir !' || v_fin_fr)
    )
    SELECT t.reference, t.langue, t.sujet, t.corps, c.profile_id, u.email
      FROM textes t
      JOIN public.candidatures c ON c.reference = t.reference
      JOIN auth.users u ON u.id = c.profile_id
     WHERE c.type_code IN ('famille', 'eleve_adulte')
       AND c.etape = 'confirmee' AND c.issue = 'en_cours'
       AND u.email IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM public.candidature_apprenants a
                         JOIN public.groupe_membres gm ON gm.student_id = a.profil_eleve_id AND gm.left_at IS NULL
                        WHERE a.candidature_id = c.id AND a.retire_le IS NULL)
       AND NOT EXISTS (SELECT 1 FROM public.candidature_apprenants a
                         JOIN public.demandes_horaires_famille d ON d.eleve_id = a.profil_eleve_id
                        WHERE a.candidature_id = c.id AND a.retire_le IS NULL
                          AND d.fermee_le IS NULL AND d.etat <> 'retiree')
  LOOP
    v_id := public.courriel_enfiler(
      'direction', 'message_libre', r.email, r.profile_id,
      pg_catalog.jsonb_build_object('sujet', r.sujet, 'corps', r.corps, 'langue', r.langue, 'langue_source', r.langue),
      'invitation-horaire-1212:' || r.profile_id::text, 'manuel', NULL);

    IF v_id IS NOT NULL THEN
      UPDATE public.courriels_sortants SET langue = r.langue WHERE id = v_id;
    END IF;
  END LOOP;
END
$invitation$;
