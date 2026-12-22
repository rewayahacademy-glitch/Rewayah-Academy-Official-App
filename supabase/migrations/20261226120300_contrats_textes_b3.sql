-- Les textes des contrats, version 2026-12-23, morceau 3 sur 6.
--
-- Fichier genere par tool/contrats/generer.py depuis docs/current/CONTRATS-1222/modeles/ : corriger la-bas.
-- Le signe < y tient la place du caractere invisible U+2068, retabli par la requete.
-- Le signe > y tient la place du caractere invisible U+2069, retabli par la requete.
-- Un nombre n'est jamais ecrit ici : les jetons entre accolades sont remplis par le serveur, depuis les reglages, au
-- moment ou la personne lit. Le dernier bloc compare l'empreinte de chaque texte : mal recopie, rien n'est installe.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrats : 20261225100000 doit etre installee avant, rien n''est installe';
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '2026-12-23'
               AND (m.sorte, m.langue) IN (('teacher_service_contract', 'en'), ('recording_and_control_notice', 'ar'), ('teacher_conduct_code', 'fr'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-23', v.langue,
       pg_catalog.replace(pg_catalog.replace(v.corps, '<', U&'\2068'), '>', U&'\2069'),
       pg_catalog.replace(pg_catalog.replace(v.points, '<', U&'\2068'), '>', U&'\2069')::jsonb
  FROM (VALUES
  ('teacher_service_contract', 'en', $texte$This agreement sets out the terms on which you provide teaching services to Rewayah Academy as an independent contractor. The rates and time limits shown are those that apply on the day you sign, and they stay fixed in your copy.

1. Parties
Rewayah Academy Ltd is a company registered in England and Wales (company number 16624644). Its registered office is at 71-75 Shelton Street, Covent Garden, London WC2H 9JQ, United Kingdom. It is represented by {signataire}, {signataire_fonction}.
The teacher is {nom}, registration number {matricule}. Your country of residence and any other details you have chosen to give appear at the top of this agreement.
In this agreement, "we", "us" and "the academy" mean Rewayah Academy Ltd, "you" means the teacher, and "the management" means the people who run the academy.

2. The services
You teach the Quran online, in the classroom inside our app, either to a class or to one student in private lessons. You agree to:
- teach the sessions of each class you have accepted, on the agreed days and at the agreed times;
- listen to each student read and recite, and correct their recitation;
- follow the stages, objectives and dates of our programme;
- complete the end-of-session check, recording what the class covered and where it stopped;
- tell the management about any concern over a student, a session or a child's safety.
How you explain the material is up to you. Teaching other Islamic subjects is not part of the services.

3. Independent contractor status
You are self-employed and provide services to us as an independent contractor. Nothing in this agreement makes you our employee.
You decide which hours to offer. You may turn down any class or cover session without giving a reason, and doing so will not count against you. You are free to teach elsewhere and to work for others, provided you never have two lessons at the same time.
You use your own equipment: a computer or tablet with a camera and microphone, a reliable internet connection and a quiet place to teach. We provide the online classroom and the programme at no cost to you.
You are responsible for declaring your income and paying any tax and social security contributions due in your country. We make no deductions and no payments on your behalf, and we do not provide holiday pay, sick pay, health insurance or a pension.
The law in some countries may treat your status differently. Where it does, nothing in this agreement takes away any right that law gives you.

4. Your right to work
Before your first session, you must make sure that you are allowed to do this work where you live, whether that calls for a residence permit, a licence, an authorisation or registration as self-employed. The rules vary from country to country, so this check is yours to make. Let the management know if your position changes.
We can provide documents describing the work you actually do for us (see clause 24). We do not sponsor visas or promise residence status, which only the authorities can grant.

5. Start and duration
This agreement starts on the day you sign it. It has no end date and no probationary period, and either of us may end it under clause 22.
It replaces the agreement you signed when you applied to us. That earlier agreement remains in your documents exactly as you signed it.

6. Classes and timetable
You enter the days and times you are available in the app. We will only offer you a class whose timetable suits you.
Each class keeps the same students, days and time every week. A children's class (ages 6 to 17) has no more than {capacite_enfant} students, and its sessions last {duree_enfant}. An adult class has no more than {capacite_adulte} students, and its sessions last {duree_adulte}. These times include the break.
Once you accept a class, you commit to teaching it. We may ask whether you can move to another time, and you are free to say no.
Session times are set in Makkah time, which is the academy's time, and are also shown in your own time zone.

7. No guaranteed work
We do not guarantee any number of classes or students, or any level of income. That depends on enrolments and on the students' language, gender and availability. You may go for months without a class, and during that time neither of us owes the other anything.
We advise you not to give up any other work on the strength of this agreement.

8. Your fees
We pay you for each student and for each hour taught:
- children's classes (ages 6 to 17): {part_enfant} of the published price, which is {taux_enfant} per student per hour;
- adult classes (ages 18 and over): {part_adulte} of the published price, which is {taux_adulte} per student per hour;
- private lessons: {part_enfant} of the monthly price for a child or {part_adulte} for an adult, worked out per hour.
By way of example, in a month of {seances_mois} sessions, a student who attends every session earns you about {mois_enfant} if they are a child and {mois_adulte} if they are an adult. This is an illustration, not a promise.
Fees are paid in {devise}. Discounts we give to families never reduce your fees. You pay us nothing to join, to be trained or to teach.

9. How sessions are counted
A student who spends at least {presence_eleve} in the classroom counts as present, and you are paid for them in full.
An absent student counts for {part_absent} of your share if their month has been paid for, and for nothing if it has not.
You are paid for the whole session if you are present for at least {due_enfant} of a children's class or {due_adulte} of an adult class. If you are there for less time, you are paid for the minutes you were present. In private lessons, you are paid for the whole session once you have been present for three quarters of it.
If no students turn up, they are counted as absent in the way set out above, provided you joined no later than {perte} after the start time and stayed for at least {classe_vide}.
If another teacher covers part of a session, the fee is split according to the minutes each of you taught. If they cover all of it, the whole fee is theirs.
No fee is due for a session cancelled before it starts, for periods when the academy is closed, or for a student who has paused for the month. If a fault on our side cuts a session short, the management decides what you are owed and records it against the session.
Minutes are measured by the classroom itself and are never entered by hand.

10. Payment
After each session, the app works out what you have earned and shows it, session by session, under "My income".
We pay each month's total by day {jour_paie} of the following month, through Wise or another method permitted in your country, to the account you have registered in the app. We cover the transfer fee. Your bank may apply its own charges and exchange rate.
If an end-of-session check is missing, that month's payment is held until you complete it. You lose nothing, and the payment goes out as soon as the check is done. The management may set a minimum amount for paying cover sessions. Anything below it remains yours and is carried over to the next month.
We prepare your monthly statement for you, and it serves as your invoice. If you would rather send your own invoice, let the management know.
If a payment is late, the management will tell you why and when it will be sent. You will not lose any of the money.

11. Queries about a session
If you disagree with the fee for a session, you may query it in a sentence up to {contestation} after the end of the month in which it took place. The management will check the minutes recorded by the classroom, make a decision and give its reason under the session.
If a session has been reported, its fee is held until the management has decided. The rest of the month is paid as normal.

12. Changes to rates
The management may review the rates and will tell you in writing at least {preavis_taux} before any change. A new rate always starts on the first day of a month and never applies to a month you have already worked.
If you do not accept the new rate, you may end this agreement before it takes effect. The old rate then applies until your last session.

13. Punctuality and cover
There must be a teacher in the classroom when the session is due to start. The classroom opens {ouverture} beforehand.
If you have not joined, you will receive a reminder at the start time and a warning {avertissement} later. After {perte}, the session is offered to another teacher. If they accept it and join, they teach that session instead of you. The class remains yours.
Cover may also be called in if you leave the classroom for more than {sortie} during a lesson.
The first time you have to be covered without notice, nothing follows. After that, you receive a formal warning each time. After {avertissements} within {fenetre}, the management may give the class to another teacher. You keep your place at the academy.

14. Time off
You may take time off. Tell us in the app at least {absence_preavis} in advance, giving the date you will be away from and the date you will be back. Planned time off may last no more than {absence_max}. If you are ill or have an emergency, let us know as soon as you can.
A teacher we have vetted will take your sessions and will be paid for them. You take your class back when you return. If you do not return on the date you gave, the class may be given to someone else. You keep your place at the academy.
You must never send someone in your place. Only teachers we have vetted may enter a class, for the protection of the children.

15. Visits and quality
Someone from the academy may sit in on a session without telling you when. They can see and hear the lesson, but have no microphone or camera and record nothing. Where the teacher is a woman, the visitor will be a woman. A parent may also observe their own child's session for a few minutes, without speaking. A notice to this effect is always shown in the classroom.
Visit reports are never used to work out your fees. If a report leads to a decision, the management will tell you why. You may reply in writing and ask to see what has been written about you.
The app records when you join and leave and the quality of your connection. We use this to count sessions and to find the cause of technical faults. Annex 4 gives the details.

16. Recording
We do not currently record sessions. If we ever do, we will record sound only, never video. We will tell you beforehand, and the classroom will show that recording is in progress. Recordings will be erased after {conservation_son}, unless a report is still being looked into.
You must never film, record or photograph a session. There are no exceptions.

17. Safeguarding children
Some of your students are as young as 6. You must follow the code of conduct (annex 1). Never ask a student or their family for contact details, and never speak to them outside the app.
If you are worried about a child's safety, report it the same day in the app: "Report a need", then "A child's safety".
You confirm that you have never been convicted of an offence against a child or barred from working because of one. If that changes, you must tell the management immediately.

18. Confidentiality
You must keep private anything you learn about a student, a family, another teacher or the academy. Do not publish it or keep a copy of it. This duty continues after this agreement ends.
It never prevents you from reporting a danger or a crime to the authorities, or from showing this agreement to an adviser, a public body or your bank.

19. Your personal data
We use your personal data to manage this agreement, pay you, protect students and meet our legal obligations. We comply with UK data protection law (the UK GDPR and the Data Protection Act 2018) and, where it applies, the EU GDPR.
Teaching the Quran may reveal your religion, which the law treats as especially sensitive information. We ask for your consent to this separately when you sign. You may withdraw it at any time, but we will then no longer be able to offer you classes.
Your identity document is stored separately, and only the management can see it. It is never shown to students or families.
Our database is hosted in Ireland. Some of our technical suppliers work in other countries, with the safeguards the law requires.
You may ask to see, correct, erase or restrict the use of your data by writing to {contact}. We will reply within one month. You may also complain to the data protection authority in your country or, in the UK, to the ICO.
We keep payment records for 6 years, as UK accounting law requires. The "Privacy" page in the app explains the rest.

20. Materials, name and photo
Our programme, documents and app belong to us. You may use them for your sessions with us, and not elsewhere.
Materials you create remain yours. By uploading them to the app, you allow us to use them with our students free of charge, including after this agreement ends. You may ask us to remove your name from them.
Families in your classes can see your name and photo. We will not use either in our advertising without your written consent.

21. Families
Families are enrolled with the academy. You must not agree prices with them or accept any money from them.
While this agreement is in force and for {non_sollicitation} after it ends, you must not offer paid lessons outside the academy to any student or family you met through us. This does not apply to anyone else: you remain free to teach whoever you like, wherever you like. The management may agree to an exception in writing.

22. Ending this agreement
You may end this agreement at any time, without giving a reason, by telling the management {preavis_fin} in advance, so that we can find a teacher for your students.
We may also end it by telling you {preavis_fin} in advance and explaining why.
We may end it immediately for serious misconduct, which means: putting a child at risk, contacting a student or family privately, filming or recording a session, lying about your identity or background, letting someone else teach in your place, asking a family for money, insulting or humiliating a student, or teaching contrary to the religious framework in annex 2.
You may also end it immediately if we commit a serious breach towards you, or if money we owe you is still unpaid {reponse} after you asked for it in writing.

23. Suspension
Where a child's safety or serious misconduct is in question, the management may suspend your sessions while it looks into the matter. It will tell you why, unless doing so would put someone at risk, and you will have the chance to respond. It will make its decision as soon as its enquiries are complete. You will still be paid for sessions you have already taught.

24. When this agreement ends, and your documents
When this agreement ends, we will pay you everything you are owed on the usual dates and will hold nothing back as a penalty. You must return or erase the academy's documents and any notes you have made about students.
At any time, you may ask for dated documents that can be verified: a letter confirming your work with us as an independent contractor, a statement of your sessions and a statement of your payments. They state only what is true and on record.

25. Liability
Each of us is liable for damage caused by our own fault. Neither of us is liable for a loss of internet or power, or for events beyond our reasonable control.
The most either of us can owe the other in compensation is the total paid and payable under this agreement over the previous 12 months. This limit does not apply to your fees, to fraud, to putting a child at risk, or to any liability that cannot be limited by law.

26. Changes to this agreement
A new version of this agreement binds you only if you sign it. If you do not, this version continues until one of us ends it under clause 22.
The management may adjust the time limits in clauses 9, 13 and 14. It will tell you beforehand, and a new limit will never apply to a session you have already taught.

27. Disputes and governing law
If something goes wrong, please write to the management first, through the app's messages or at {contact}. You will have a written reply within {reponse}. We may then agree on a mediator together.
This agreement is governed by the law of England and Wales, and claims may be brought in its courts. You keep any mandatory protection given by the law of the country where you live and work.

28. Languages
This agreement is available in English, French and Arabic. You sign it in the language you read best, and the French version is kept alongside your copy. If the versions differ, the French version prevails. We will not hold it against you if you acted in good faith on the version you signed.

29. Annexes
The following documents form part of this agreement. Please read them before you sign. You can print them at any time:
- annex 1: Code of Conduct, version {version_conduite};
- annex 2: Religious and Teaching Framework, version {version_cadre};
- annex 3: Fees and Payment, version {version_remuneration};
- annex 4: Visits, Monitoring and Recording, version {version_information}.
If an annex conflicts with this agreement, this agreement prevails.

30. Signature and verification
We have already signed this agreement, through {signataire}, {signataire_fonction}. You sign it in the app by typing your full name. We record the date and time, the language you read it in and a digital fingerprint of the text.
Every printed copy carries a code and a QR code that anyone can check at rewayahacademy.com/en/verifier. The page confirms whether we issued the document, when we issued it and whether it is still valid. It does not show your contact details or any amounts.$texte$,
   $points$[{"titre": "You are self-employed", "texte": "You choose the hours you offer and can turn down any class. Tax, social security and your right to work in your country are your responsibility."}, {"titre": "You are paid per student", "texte": "{part_enfant} of the price for a child, which is {taux_enfant} an hour, and {part_adulte} for an adult, which is {taux_adulte} an hour. An absent student counts for {part_absent} if their month has been paid for."}, {"titre": "Paid by day {jour_paie} of the next month", "texte": "We cover the transfer fee. You can query a session up to {contestation} after the end of the month."}, {"titre": "No guaranteed income", "texte": "You may go for months without a class, and so without pay. Please don't give up other work for this agreement."}, {"titre": "On time, every time", "texte": "If you are {perte} late, the session is offered to another teacher, who is then paid for it."}, {"titre": "Unannounced visits", "texte": "Someone from the academy may sit in on a live session. They record nothing."}, {"titre": "No private contact", "texte": "No phone numbers, messages or meetings with a student or family outside the app. No photos and no recordings."}, {"titre": "You can leave at any time", "texte": "Either side only needs to say so {preavis_fin} in advance. You are paid everything you are owed."}]$points$),
  ('recording_and_control_notice', 'ar', $texte$يبيّن هذا الملحق ما تطّلع عليه الأكاديمية وما تقيسه وما تحفظه أثناء حصص المعلم، وما له من حقوق في ذلك. وهو الملحق 4 من عقده.

1. الغرض
نأتمن المعلمين على أطفال عن بُعد، ولذلك وُضعت الزيارات والقياسات لحماية الطلاب، ومتابعة جودة الدروس، واحتساب الحصص، ومعرفة أسباب الأعطال، وحماية المعلم من شكوى لا أساس لها. ولا تُستعمل في غير ذلك. وسحب فصل أو إنهاء عقد قرار يتخذه إنسان دائمًا، ولا تتخذه آلة.

2. زيارات المتابعة
لمن تعتمده الإدارة من منسوبي الأكاديمية أن يحضر حصة من غير إشعار المعلم بالموعد. ويرى الزائر الشاشة المشتركة وصورة المعلم والطلاب ويسمع الصوت، وليس له ميكروفون ولا كاميرا ولا مراسلة، ولا يسجّل شيئًا. وإذا كانت القائمة بالدرس معلمة تولّت الزيارة امرأة.
ويرفع الزائر بعدها إلى الإدارة تقريرًا بما لاحظه في الدرس، ولا يُعدَّل هذا التقرير بعد كتابته. ولا يُفصح للمعلم عن اسم الزائر، حمايةً له من الضغوط.

3. زيارات الوالدين
لأحد الوالدين أن يحضر حصة طفله. والحد الأعلى في الحصة الواحدة {visites_parent}، ولا تتجاوز مدة كل منها {visite_parent_duree}. ويسمع المعلم ومن يتكلّم من الطلاب، ولا يستطيع أن يتكلّم ولا أن يكتب ولا أن يظهر على الشاشة. وتُنبّه القاعة المعلم إلى حضوره.

4. ما يقيسه التطبيق
يسجّل التطبيق أثناء الحصة أوقات دخول المعلم والطلاب وخروجهم، وجودة اتصال المعلم: جيدة أو ضعيفة أو منقطعة. ولا يحفظ لهذا الغرض صوتًا ولا صورة. وتُستعمل هذه القياسات في احتساب الحصص، وحساب المكافأة، واستدعاء بديل إذا لم يحضر المعلم.

5. التسجيل
لا تسجّل الأكاديمية الحصص في الوقت الحاضر. وإن قرّرت ذلك مستقبلًا بيّنت للمعلم مسبقًا الغرض منه ومدة حفظه ومن يحقّ له الاستماع إليه. ويقتصر التسجيل على الصوت دون الصورة، ويظهر ما يدلّ عليه في القاعة أثناء الدرس. ويُحذف كل تسجيل بعد {conservation_son}، ما لم يتصل ببلاغ قيد النظر. ولا يستمع إليه إلا المكلّفون بالجودة والحماية، ولسبب محدّد، ويُقيَّد كل استماع في سجل.

6. من يطّلع، وإلى متى تُحفظ البيانات
تقارير الزيارات: تطّلع عليها الإدارة وكاتب التقرير، وتُحفظ 12 شهرًا، ولا تُحفظ أكثر من ذلك إلا إذا كان ثمة ملف قيد النظر.
جودة الاتصال: تطّلع عليها الإدارة، وتُحذف بعد 180 يومًا.
أوقات الدخول والخروج: يطّلع عليها المعلم والإدارة، وتُحفظ مع كشوفه لأنها تثبت مستحقاته.
ولا يُنشر شيء من ذلك، ولا يُعرض على الأسر ولا على سائر المعلمين.

7. حقوق المعلم
للمعلم أن يطلب الاطلاع على ما يخصّه، وتصحيح ما كان خطأً، والردّ على تقرير الزيارة، ومراجعة ما اتُّخذ من قرار. ويكتب في ذلك إلى الإدارة في التطبيق أو على <{contact}>، وتجيبه خلال شهر. وتُحجب أسماء الطلاب واسم الزائر.
وله أن يعترض على زيارة أو تسجيل، فتنظر الإدارة في طلبه وتجيبه كتابةً. ولأن هذه الإجراءات وُضعت لحماية الأطفال، فللإدارة أن تُبقي عليها، ويتعذّر عليها حينئذ أن تُسند إليه فصلًا.
وله كذلك أن يتقدّم بشكوى إلى جهة حماية البيانات في بلده، أو إلى مكتب مفوّض المعلومات (<ICO>) في المملكة المتحدة.

8. الأساس القانوني
تستند الأكاديمية إلى مصلحتها المشروعة في حماية الأطفال ومتابعة جودة الدروس (المادة <6(1)(f)> من <UK GDPR>). ولا تطلب من المعلم «موافقة» على الزيارات، لأن رفضها لا يكون حرًّا في هذه الحال، وإنما تُعلمه بها قبل أن يوقّع.$texte$,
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
   $points$[]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('teacher_service_contract', 'en',
       '0c966e3760b1e39a6c4ba8e77fbfe6a7' || '334a6c6b9104a97054eba7939b2af493',
       '6479800a2eec664e7f7a733806f92d8f' || '2d975b5a46c365d75fd6c18980c9e66f'),
      ('recording_and_control_notice', 'ar',
       'b35e6d4ab32a0e6a523764c7a60c4f45' || 'a3104274073e3645d0cce37ac565742e',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('teacher_conduct_code', 'fr',
       'e80c9158352a47ad017241ebc01e2e6d' || '104ac29f09d16540c70e2f5f63816ecd',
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
