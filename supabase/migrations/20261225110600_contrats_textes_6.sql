-- Les textes des contrats, version 2026-12-22, morceau 6 sur 6.
--
-- Fichier genere par tool/contrats/generer.py depuis docs/current/CONTRATS-1222/modeles/ : corriger la-bas.
-- Un nombre n'est jamais ecrit ici : les jetons entre accolades sont remplis par le serveur, depuis les reglages, au
-- moment ou la personne lit. Le dernier bloc compare l'empreinte de chaque texte : mal recopie, rien n'est installe.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrats : 20261225100000 doit etre installee avant, rien n''est installe';
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '2026-12-22'
               AND (m.sorte, m.langue) IN (('teacher_pay_conditions', 'en'), ('recording_and_control_notice', 'fr'), ('recording_and_control_notice', 'en'), ('teacher_conduct_code', 'fr'), ('teacher_conduct_code', 'en'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-22', v.langue,
       v.corps,
       v.points::jsonb
  FROM (VALUES
  ('teacher_pay_conditions', 'en', $texte$These conditions explain how your pay is worked out. They are annex 3 of your contract and complete its articles 8 to 12. The figures are those of the day of signature.

1. The rule
You are paid per student and per hour of session. The more students you have and the more they attend, the more a session brings. Without students, there is no pay.

2. The rates
Child (ages 6 to 17): the public price is {prix_enfant} per month, before tax. Your share is {part_enfant}, that is {taux_enfant} per student per hour.
Adult (18 and over): the public price is {prix_adulte} per month, before tax. Your share is {part_adulte}, that is {taux_adulte} per student per hour.
The rate is the public price, multiplied by your share, then divided by the hours in a month of {seances_mois} sessions.
If a family has a discount, a reduced price or a bursary, your rate does not change: the academy bears the difference.

3. Some examples
A session of {duree_enfant} with {capacite_enfant} children present: {ex_enfant_plein}.
The same session with one absent child whose month is paid: {ex_enfant_un_absent}.
A session of {duree_adulte} with {capacite_adulte} adults present: {ex_adulte_plein}.
These examples show the calculation. They promise neither a class nor a number of students.

4. Present or absent
A student is present once they have spent {presence_eleve} in the room. They count in full.
Below that, they are absent. They count for {part_absent} if their month is paid, and for nothing if their month is not paid or if their access is free of charge.
If the whole class is absent, the same rule applies, provided that you came in no later than {perte} after the start time and stayed at least {classe_vide}.

5. Your own presence
From {due_enfant} of presence in a children's class and {due_adulte} in an adult class, the whole session is paid to you. Below that, the minutes you were there are paid.
If a substitute gives part of the session, it is shared according to each one's minutes. If they give all of it, it is theirs.

6. The individual course
The management sets the monthly price of each individual course. Your share is {part_enfant} for a child and {part_adulte} for an adult. It is divided by the hours planned in a month. You may ask for this rate before accepting the course. The whole session is paid from three quarters of its length.

7. What is not paid
Waiting for a class or a student, a session cancelled before it starts, a month when a student is on a break, your own absences, and the academy's closures: at most {fermeture_ramadan} at the end of Ramadan and for Eid al-Fitr, at most {fermeture_aid} around Eid al-Adha.

8. Other amounts
The management may grant you help with your internet costs, a bonus or an assignment. It writes the amount in "My income", and the money is paid with that of the month. None of this is promised.

9. Payment
The total for a month goes out no later than day {jour_paie} of the following month, to the account entered in the app. This account may belong to a close relative, with your written agreement in the app; the management checks it before the first payment. The academy pays the sending fees.
As long as an end-of-session check is missing, the month's payment waits. It goes out as soon as the check is done.

10. Contesting
You have up to {contestation} after the end of a session's month to contest its pay, in one sentence. The management goes back over the measured minutes, decides and writes its reason.

11. When rates are reviewed
The management looks at the rates every six months. Looking does not mean raising. A change is written to you at least {preavis_taux} beforehand, starts on the first day of a month and never touches a month already worked.

12. Your taxes and contributions
The academy withholds nothing from these amounts. You declare what you receive yourself, under the rules of your country.$texte$,
   $points$[]$points$),
  ('recording_and_control_notice', 'fr', $texte$Cette information dit ce que l'académie voit, mesure et garde pendant vos séances, et quels sont vos droits. Elle est l'annexe 4 de votre contrat.

1. Pourquoi
Nous confions des enfants à des adultes, en ligne. Les visites et les mesures servent à protéger les élèves, à suivre la qualité des cours, à compter les séances, à comprendre une panne et à vous protéger si une famille se plaint à tort. Elles ne servent à rien d'autre. Retirer une classe ou mettre fin à un contrat, c'est toujours une personne qui le décide, jamais une machine.

2. Les visites de contrôle
Une personne de l'académie, approuvée par la direction, peut entrer dans une séance sans vous prévenir du moment. Elle voit l'écran partagé, votre vidéo et celle des élèves, et elle entend le son. Elle n'a ni micro, ni caméra, ni messagerie, et elle n'enregistre rien. Quand une enseignante donne le cours, la visite est faite par une femme.
Après la visite, elle écrit à la direction ce qu'elle a observé sur le cours. Ce compte rendu n'est jamais réécrit. Le nom de la personne ne vous est pas donné, pour la protéger des pressions.

3. Les visites des parents
Un parent peut observer la séance de son enfant : {visites_parent} au plus par séance, de {visite_parent_duree} chacune. Il entend l'enseignant et les élèves qui prennent la parole. Il ne peut ni parler, ni écrire, ni apparaître à l'écran. La salle vous en avertit.

4. Ce que l'application mesure
Pendant une séance, l'application note vos heures d'entrée et de sortie, celles des élèves, et la qualité de votre connexion : bonne, faible ou perdue. Pour cela, elle ne garde ni le son ni l'image. Ces mesures servent à compter les séances, à calculer votre rémunération et à appeler un remplaçant si vous n'êtes pas là.

5. L'enregistrement
Aujourd'hui, l'académie n'enregistre pas les séances. Si elle le fait un jour, elle vous dira avant pourquoi, combien de temps et qui peut écouter. Elle enregistrera seulement le son, jamais l'image, et la salle l'affichera pendant le cours. Un enregistrement sera effacé après {conservation_son}, sauf si un signalement est en cours d'examen. Seules les personnes chargées de la qualité et de la protection pourront l'écouter, pour une raison précise, et chaque écoute sera notée dans un journal.

6. Qui lit, et combien de temps
Les comptes rendus de visite sont lus par la direction et par la personne qui les a écrits. Ils sont gardés 12 mois, plus longtemps seulement si un dossier est en cours.
La qualité de votre connexion est lue par la direction. Elle est effacée après 180 jours.
Vos heures d'entrée et de sortie sont lues par vous et par la direction. Elles sont gardées avec vos relevés, car elles prouvent ce qui vous est dû.
Rien n'est publié, ni montré aux familles ou aux autres enseignants.

7. Vos droits
Vous pouvez demander à lire ce qui vous concerne, faire corriger un fait faux, répondre à un compte rendu et demander qu'une décision soit relue. Écrivez à la direction dans l'application ou à {contact} : elle répond sous un mois. Les noms des élèves et du visiteur sont masqués.
Vous pouvez vous opposer à une visite ou à un enregistrement. La direction examine votre demande et vous répond par écrit. Comme ces mesures protègent des enfants, elle peut les maintenir ; elle ne peut alors pas vous confier de classe.
Vous pouvez aussi vous plaindre à l'autorité de protection des données de votre pays ou, au Royaume-Uni, à l'ICO.

8. La base légale
L'académie s'appuie sur son intérêt légitime : protéger des enfants et suivre la qualité des cours (article 6(1)(f) du UK GDPR). Elle ne vous demande pas un « consentement » aux visites, car vous ne pourriez pas le refuser librement. Elle vous en informe avant que vous signiez.$texte$,
   $points$[]$points$),
  ('recording_and_control_notice', 'en', $texte$This notice says what the academy sees, measures and keeps during your sessions, and what your rights are. It is annex 4 of your contract.

1. Why
We entrust children to adults, online. Visits and measures are used to protect students, to follow the quality of lessons, to count sessions, to understand a breakdown and to protect you if a family complains wrongly. They are used for nothing else. Taking away a class or ending a contract is always decided by a person, never by a machine.

2. Review visits
A person from the academy, approved by the management, may enter a session without telling you when. They see the shared screen, your video and the students' video, and they hear the sound. They have no microphone, camera or chat, and they record nothing. When a woman is teaching, the visit is made by a woman.
After the visit, they write to the management what they observed about the lesson. This report is never rewritten. You are not given the person's name, to protect them from pressure.

3. Parents' visits
A parent may watch their child's session: at most {visites_parent} per session, of {visite_parent_duree} each. They hear the teacher and the students who speak. They cannot speak, write or appear on screen. The room lets you know.

4. What the app measures
During a session, the app notes when you come in and leave, when the students do, and the quality of your connection: good, weak or lost. For this, it keeps neither sound nor images. These measures are used to count sessions, to work out your pay and to call a substitute if you are not there.

5. Recording
Today, the academy does not record sessions. If it ever does, it will tell you beforehand why, for how long and who may listen. It will record sound only, never images, and the room will show it during the lesson. A recording will be erased after {conservation_son}, unless a report is being looked into. Only the people in charge of quality and protection will be able to listen to it, for a specific reason, and each time will be noted in a log.

6. Who reads, and for how long
Visit reports are read by the management and by the person who wrote them. They are kept for 12 months, longer only if a case is open.
The quality of your connection is read by the management. It is erased after 180 days.
The times you come in and leave are read by you and by the management. They are kept with your statements, because they prove what is owed to you.
Nothing is published, or shown to families or to other teachers.

7. Your rights
You may ask to read what concerns you, have a wrong fact corrected, answer a report and ask for a decision to be reviewed. Write to the management in the app or to {contact}: it answers within one month. The names of students and of the visitor are hidden.
You may object to a visit or to a recording. The management looks into your request and answers in writing. As these measures protect children, it may keep them; it then cannot entrust a class to you.
You may also complain to the data protection authority in your country or, in the United Kingdom, to the ICO.

8. The legal basis
The academy relies on its legitimate interest: protecting children and following the quality of lessons (article 6(1)(f) of the UK GDPR). It does not ask for your "consent" to visits, because you could not freely refuse it. It informs you of them before you sign.$texte$,
   $points$[]$points$),
  ('teacher_conduct_code', 'fr', $texte$Ces règles protègent les élèves, et elles vous protègent aussi. Elles complètent votre contrat, dont elles sont l'annexe 1.

1. Où vous enseignez
Toutes vos séances se tiennent dans la salle de l'académie, jamais ailleurs : ni WhatsApp, ni Zoom, ni téléphone. Vous entrez avec votre propre compte. Vous ne prêtez ni votre compte ni votre mot de passe, et personne n'enseigne à votre place.

2. À l'heure et présent
Vous êtes à l'heure et vous ouvrez la salle avant le début. Vous restez avec vos élèves jusqu'à la fin. Vous ne donnez pas deux cours en même temps et vous ne faites pas autre chose pendant la séance.

3. Votre tenue et l'endroit où vous êtes
Devant la caméra, votre tenue est correcte et respecte les règles de l'islam. L'endroit est calme et le fond derrière vous est neutre. Aucune autre personne n'apparaît à l'image et ne parle aux élèves.

4. Votre parole
Vous êtes aussi des prédicateurs : soyez exemplaires dans vos paroles et dans vos gestes, et patients avec chaque élève. Pas d'insulte, pas de moquerie, pas de menace. Vous ne rabaissez jamais un élève devant les autres. Une erreur se corrige avec douceur.

5. Aucun contact privé
Vous ne contactez jamais un élève ou sa famille en privé, hors de l'application. Vous ne leur demandez jamais un numéro, une adresse, une photo ou un compte sur un réseau social, et vous ne donnez pas les vôtres. Si une famille ou un élève vous écrit ailleurs, ne répondez pas et prévenez la direction.

6. Ni argent ni cadeau
Vous ne demandez et vous n'acceptez ni argent, ni cadeau, ni service d'un élève ou d'une famille. Pendant une séance, vous ne vendez rien, vous ne collectez rien et vous ne faites de publicité pour personne.

7. Aucune image, aucun enregistrement
Vous ne filmez pas, vous ne photographiez pas et vous n'enregistrez pas une séance, même pour vous. Une capture d'écran où l'on voit ou lit un élève est interdite aussi.

8. Ce que vous savez d'un élève
Vous voyez le prénom de vos élèves. Vous ne voyez pas les coordonnées des familles. Ce que vous savez d'un élève reste à l'académie : vous ne le rendez pas public et vous ne le montrez pas à une autre famille.

9. Ce que vous enseignez
Le Coran et le programme de l'académie, dans le cadre religieux de l'annexe 2. La séance n'est pas un lieu de politique, de polémique ou d'appel à rejoindre une organisation.

10. Si un enfant se confie à vous ou semble en danger
Écoutez-le calmement. Ne lui promettez pas de garder le secret et ne menez pas d'enquête vous-même. Signalez-le le jour même dans l'application : « Signaler un besoin », puis « Sécurité d'un enfant ». La direction le lit en priorité.

11. Les visites
Une personne chargée du contrôle peut suivre une séance en direct, sans vous prévenir du moment. Un parent peut aussi observer quelques minutes la séance de son enfant. Vous acceptez ces visites : elles protègent les enfants et elles vous protègent.

12. Si une règle n'est pas respectée
La direction vous écoute avant de décider, sauf en cas de danger. Selon la gravité, elle peut vous rappeler la règle, confier une classe à un autre enseignant, suspendre vos séances ou mettre fin au contrat (articles 22 et 23). Si vous refusez ces règles, l'académie ne peut pas vous confier d'élèves.$texte$,
   $points$[]$points$),
  ('teacher_conduct_code', 'en', $texte$These rules protect students, and they protect you too. They complete your contract, of which they are annex 1.

1. Where you teach
All your sessions are held in the academy's room, never elsewhere: not on WhatsApp, Zoom or the phone. You come in with your own account. You lend neither your account nor your password, and no one teaches in your place.

2. On time and present
You are on time and you open the room before the start. You stay with your students until the end. You do not give two lessons at once and you do nothing else during the session.

3. Your dress and where you are
In front of the camera, your dress is appropriate and follows the rules of Islam. The place is quiet and the background behind you is neutral. No other person appears on screen or speaks to the students.

4. Your words
You are also callers to the faith: be exemplary in your words and gestures, and patient with each student. No insults, no mockery, no threats. You never belittle a student in front of the others. A mistake is corrected gently.

5. No private contact
You never contact a student or their family privately, outside the app. You never ask them for a number, an address, a photo or a social media account, and you do not give yours. If a family or a student writes to you elsewhere, do not answer and tell the management.

6. No money, no gifts
You neither ask for nor accept money, gifts or services from a student or a family. During a session, you sell nothing, collect nothing and advertise for no one.

7. No images, no recording
You do not film, photograph or record a session, even for yourself. A screenshot in which a student can be seen or read is forbidden too.

8. What you know about a student
You see your students' first names. You do not see families' contact details. What you know about a student stays with the academy: you do not make it public and you do not show it to another family.

9. What you teach
The Qur'an and the academy's programme, within the religious framework of annex 2. The session is not a place for politics, controversy or calls to join an organisation.

10. If a child confides in you or seems to be in danger
Listen calmly. Do not promise to keep the secret and do not investigate by yourself. Report it the same day in the app: "Report a need", then "A child's safety". The management reads it first.

11. Visits
A person in charge of review may follow a session live, without telling you when. A parent may also watch their child's session for a few minutes. You accept these visits: they protect children and they protect you.

12. If a rule is not respected
The management hears you before deciding, except in case of danger. Depending on how serious it is, it may remind you of the rule, entrust a class to another teacher, suspend your sessions or end the contract (articles 22 and 23). If you refuse these rules, the academy cannot entrust students to you.$texte$,
   $points$[]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('teacher_pay_conditions', 'en',
       '728b1545b64ca1b3ff06dd3e1d20e051' || '92cc9eabe22217e02bc6ae6b19e83d4d',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('recording_and_control_notice', 'fr',
       '43ed8641ccbca69a2ed874cb3c53b0bc' || '5e96a761173630fd71c6369a3f672270',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('recording_and_control_notice', 'en',
       '3d37036daf377734113c037c46852fd7' || '16f4431cd41787664f11482e38bda674',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('teacher_conduct_code', 'fr',
       'e80c9158352a47ad017241ebc01e2e6d' || '104ac29f09d16540c70e2f5f63816ecd',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('teacher_conduct_code', 'en',
       '7249f5a3c599045a0d3775629147c556' || '052e85bb42291caeca46568127a60060',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855')
    ) AS a(sorte, langue, corps, points)
    LEFT JOIN private.contrats_modeles m ON m.sorte = a.sorte AND m.langue = a.langue AND m.version = '2026-12-22'
   WHERE pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(m.corps, 'UTF8')), 'hex') IS DISTINCT FROM a.corps
      OR pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(coalesce(
           (SELECT pg_catalog.string_agg((p.v ->> 'titre') || E'\n' || (p.v ->> 'texte'), E'\n\n' ORDER BY p.n)
              FROM pg_catalog.jsonb_array_elements(m.points) WITH ORDINALITY AS p(v, n)), ''), 'UTF8')), 'hex')
         IS DISTINCT FROM a.points;
  IF v_faux IS NOT NULL THEN
    RAISE EXCEPTION 'contrats : texte mal recopie (%), rien n''est installe', v_faux;
  END IF;
END
$controle$;

-- Les versions ne se posent qu'avec tous leurs textes. Les poser ne demande rien a personne : une version devient
-- demandee quand la direction la met en vigueur dans l'application.
DO $complet$
DECLARE
  v_manque text;
BEGIN
  SELECT pg_catalog.string_agg(s.sorte || ' ' || l.langue, ', ') INTO v_manque
    FROM pg_catalog.unnest(ARRAY['teacher_service_contract', 'family_service_contract', 'teacher_conduct_code', 'teacher_pay_conditions', 'recording_and_control_notice']) AS s(sorte)
    CROSS JOIN pg_catalog.unnest(ARRAY['fr', 'en', 'ar']) AS l(langue)
   WHERE NOT EXISTS (SELECT 1 FROM private.contrats_modeles m
                      WHERE m.sorte = s.sorte AND m.langue = l.langue AND m.version = '2026-12-22');
  IF v_manque IS NOT NULL THEN
    RAISE EXCEPTION 'contrats : il manque des textes (%), rien n''est installe', v_manque;
  END IF;
END
$complet$;

INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES
  ('teacher_service_contract', '2026-12-22',
   (SELECT r.version FROM public.contract_required_versions r WHERE r.contract_kind = 'teacher_religious_framework')),
  ('family_service_contract', '2026-12-22', NULL);

DO $postflight$
BEGIN
  IF EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.en_vigueur_le IS NOT NULL) THEN
    RAISE EXCEPTION 'contrats : aucune version ne doit etre en vigueur a l''installation';
  END IF;
END
$postflight$;
