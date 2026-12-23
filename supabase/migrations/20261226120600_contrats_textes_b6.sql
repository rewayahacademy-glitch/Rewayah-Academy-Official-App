-- Les textes des contrats, version 2026-12-23, morceau 6 sur 6.
--
-- Fichier genere par tool/contrats/generer.py depuis docs/current/CONTRATS-1222/modeles/ : corriger la-bas.
-- Un nombre n'est jamais ecrit ici : les jetons entre accolades sont remplis par le serveur, depuis les reglages, au
-- moment ou la personne lit. Le dernier bloc compare l'empreinte de chaque texte : mal recopie, rien n'est installe.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrats : 20261225100000 doit etre installee avant, rien n''est installe';
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '2026-12-23'
               AND (m.sorte, m.langue) IN (('recording_and_control_notice', 'fr'), ('recording_and_control_notice', 'en'), ('teacher_conduct_code', 'en'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-23', v.langue,
       v.corps,
       v.points::jsonb
  FROM (VALUES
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
  ('recording_and_control_notice', 'en', $texte$This annex explains what we see, measure and keep during your sessions, and what rights you have. It is annex 4 to your agreement.

1. Why we do this
We entrust children to adults online. Visits and measurements allow us to protect students, check the quality of teaching, count sessions, find the cause of technical faults and protect you against unfounded complaints. We use them for nothing else. A decision to take away a class or end an agreement is always made by a person, never by a machine.

2. Monitoring visits
A member of the academy approved by the management may join a session without telling you when. They can see the shared screen and the video of you and your students, and they can hear the sound. They have no microphone, camera or chat, and they record nothing. Where the teacher is a woman, the visitor will be a woman.
After the visit, they report to the management on what they observed in the lesson. The report is never altered afterwards. We do not give you the visitor's name, to protect them from pressure.

3. Visits by parents
A parent may observe their own child's session, for up to {visites_parent} per session of {visite_parent_duree} each. They hear the teacher and any students who speak. They cannot speak, write or appear on screen. The classroom lets you know when they join.

4. What the app measures
During a session, the app records when you and your students join and leave, and whether your connection is good, weak or lost. It keeps no sound or images for this purpose. We use these measurements to count sessions, work out your fees and call in cover if you are not there.

5. Recording
We do not currently record sessions. If we ever do, we will first tell you why, how long recordings will be kept and who may listen to them. We will record sound only, never video, and the classroom will show that recording is in progress. Recordings will be erased after {conservation_son}, unless a report is still being looked into. Only the people responsible for quality and safeguarding will be able to listen to them, for a specific reason, and each time will be logged.

6. Who sees this information, and for how long
Visit reports are seen by the management and by the person who wrote them. We keep them for 12 months, or longer only while a case is open.
Your connection quality is seen by the management and erased after 180 days.
The times you join and leave are seen by you and by the management. We keep them with your statements, because they show what you are owed.
We do not publish any of this or show it to families or other teachers.

7. Your rights
You may ask to see what we hold about you, have a factual error corrected, reply to a report and ask for a decision to be reviewed. Write to the management in the app or at {contact}, and you will have a reply within one month. We hide the names of students and of the visitor.
You may object to a visit or to a recording. The management will consider your request and reply in writing. Because these measures protect children, it may decide to keep them, in which case we cannot give you a class.
You may also complain to the data protection authority in your country or, in the UK, to the ICO.

8. Legal basis
We rely on our legitimate interests in protecting children and checking the quality of teaching (Article 6(1)(f) of the UK GDPR). We do not ask you to "consent" to visits, because you would not be free to refuse them. Instead, we tell you about them before you sign.$texte$,
   $points$[]$points$),
  ('teacher_conduct_code', 'en', $texte$This code protects students, and it protects you as well. It is annex 1 to your agreement and forms part of it.

1. Where you teach
Teach every session in the academy's classroom and nowhere else: not on WhatsApp, not on Zoom and not by phone. Sign in with your own account, never share your account or password, and never let anyone teach in your place.

2. Punctuality and attention
Be on time, open the classroom before the session starts and stay with your students until it ends. Never teach two lessons at once, and give the session your full attention.

3. Appearance and setting
On camera, dress modestly and in keeping with Islamic guidelines. Teach from a quiet place with a plain background. No one else should appear on screen or speak to the students.

4. How you speak
As a teacher of the Quran you are also a caller to Islam, so set an example in what you say and do, and be patient with every student. Never insult, mock or threaten a student, and never belittle one in front of others. Correct mistakes gently.

5. No private contact
Never contact a student or their family outside the app. Do not ask them for a phone number, address, photo or social media account, and do not give them yours. If a family or student contacts you elsewhere, do not reply, and tell the management.

6. No money or gifts
Do not ask for or accept money, gifts or favours from a student or their family. During sessions, do not sell anything, collect money or promote anyone.

7. No photos or recordings
Do not film, photograph or record a session, even for your own use. This includes screenshots showing a student or anything a student has written.

8. Students' privacy
You can see your students' first names, but not their families' contact details. Anything you learn about a student stays within the academy. Do not make it public or share it with another family.

9. What you teach
Teach the Quran and the academy's programme, within the religious framework in annex 2. Sessions are not the place for politics, controversy or recruiting for any organisation.

10. If a child confides in you or seems to be at risk
Listen calmly. Do not promise to keep it secret, and do not investigate it yourself. Report it the same day in the app: "Report a need", then "A child's safety". The management reads these reports first.

11. Visits
A member of our monitoring team may sit in on a live session without telling you when. A parent may also observe their own child's session for a few minutes. You accept these visits, which protect both the children and you.

12. If this code is not followed
The management will hear your side before making a decision, unless someone is at risk. Depending on how serious the matter is, it may remind you of the rule, give a class to another teacher, suspend your sessions or end your agreement (clauses 22 and 23). If you do not accept this code, we cannot give you students.$texte$,
   $points$[]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('recording_and_control_notice', 'fr',
       '43ed8641ccbca69a2ed874cb3c53b0bc' || '5e96a761173630fd71c6369a3f672270',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('recording_and_control_notice', 'en',
       '458a8fe6432fc8d0e4b1c6295ecfecab' || '128882baf4f6a837e9dad1d6b5a266ce',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('teacher_conduct_code', 'en',
       '98b1a41614db5cf6cc1f88591bc5e1ad' || 'b3ea7085e7f9a118ed337a71315df1c8',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855')
    ) AS a(sorte, langue, corps, points)
    LEFT JOIN private.contrats_modeles m ON m.sorte = a.sorte AND m.langue = a.langue AND m.version = '2026-12-23'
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
                      WHERE m.sorte = s.sorte AND m.langue = l.langue AND m.version = '2026-12-23');
  IF v_manque IS NOT NULL THEN
    RAISE EXCEPTION 'contrats : il manque des textes (%), rien n''est installe', v_manque;
  END IF;
END
$complet$;

INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES
  ('teacher_service_contract', '2026-12-23',
   (SELECT r.version FROM public.contract_required_versions r WHERE r.contract_kind = 'teacher_religious_framework')),
  ('family_service_contract', '2026-12-23', NULL);

-- La version precedente n'a ete signee par personne : elle est dite remplacee, son texte reste garde. Si la direction
-- l'avait mise en vigueur entre-temps, elle ne bouge pas.
UPDATE private.contrats_versions v SET remplacee_le = pg_catalog.now()
 WHERE v.version = '2026-12-22' AND v.en_vigueur_le IS NULL AND v.remplacee_le IS NULL;

DO $postflight$
BEGIN
  IF (SELECT pg_catalog.count(*) FROM private.contrats_versions v
       WHERE v.version = '2026-12-23' AND v.en_vigueur_le IS NULL AND v.remplacee_le IS NULL) <> 2 THEN
    RAISE EXCEPTION 'contrats : les deux versions nouvelles doivent etre pretes, et pas en vigueur';
  END IF;
END
$postflight$;
