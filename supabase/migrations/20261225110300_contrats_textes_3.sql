-- Les textes des contrats, version 2026-12-22, morceau 3 sur 6.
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
  IF EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '2026-12-22'
               AND (m.sorte, m.langue) IN (('teacher_service_contract', 'en'), ('teacher_pay_conditions', 'ar'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-22', v.langue,
       pg_catalog.replace(pg_catalog.replace(v.corps, '<', U&'\2068'), '>', U&'\2069'),
       pg_catalog.replace(pg_catalog.replace(v.points, '<', U&'\2068'), '>', U&'\2069')::jsonb
  FROM (VALUES
  ('teacher_service_contract', 'en', $texte$This contract binds the academy and an independent teacher. It is written to be understood without a lawyer. The figures in it are those of the day of signature: they are fixed in your copy.

1. The two parties
The academy: Rewayah Academy Ltd, a company registered in England and Wales under number 16624644. Its registered office is 71-75 Shelton Street, Covent Garden, London WC2H 9JQ, United Kingdom. It is represented by {signataire}, {signataire_fonction}.
The teacher: {nom}, registration number {matricule}. Their country of residence and any other information they chose to give are written at the top of this contract.
In this text, "the academy" means the company, "you" means the teacher, and "the management" means the people who run the academy.

2. Your work
You teach the Qur'an online, in the classroom of the academy's app, to a class or to a single student in an individual course. Your tasks are:
- to give the sessions of the classes you have accepted, on the days and at the times set;
- to have each student read and recite, and to correct them;
- to follow the stages, goals and dates of the academy's programme;
- to fill in the end-of-session check: what the class covered and where it stopped;
- to tell the management when a student, a session or a child's safety is a concern.
How you explain is up to you. The other Islamic sciences are not part of this work.

3. Your independent status
You are an independent teacher providing services. This contract is not an employment contract.
You choose the hours you offer. You may turn down a class or a replacement, without giving a reason and without any consequence. You may teach elsewhere and work for others, as long as two lessons do not fall at the same time.
You use your own equipment: a computer or tablet with a camera and microphone, a good connection and a quiet place. The academy provides the classroom and the programme, at no cost to you.
You declare and pay your own taxes and social contributions in your country. The academy withholds nothing and pays nothing on your behalf. It provides no paid leave, health insurance or pension.
The law of some countries may see your situation differently. If so, this contract takes away none of the rights that law gives you.

4. Your right to work
Before your first session, check that you are allowed to do this work where you live: residence permit, licence, authorisation or registration as self-employed. This check is yours to make, because the rules differ from one country to another. If your right changes, you tell the management.
The academy can give you papers that describe your actual work (article 24). It does not sponsor visas and does not promise any residence permit: only the authorities decide.

5. How long it lasts
This contract starts on the day you sign it. It has no end date and there is no trial period. Either side may end it under article 22.
It replaces the agreement you signed during your application. That earlier agreement stays in your documents, exactly as you signed it.

6. Your classes and your hours
You enter in the app the days and hours when you are free. The academy entrusts a class to you only if its hours suit you.
A class keeps its students, its days and its time every week. A children's class (ages 6 to 17) has at most {capacite_enfant} students and its sessions last {duree_enfant}. An adult class has at most {capacite_adulte} students and its sessions last {duree_adulte}. The break is included.
When you accept a class, you commit to keeping it. The academy may ask you for a different time; you may say no.
Times are set on Makkah time, which is the academy's clock, and also shown in your own time.

7. What the academy does not promise
The academy promises neither a number of classes, nor a number of students, nor an income. This depends on enrolments, and on the students' language, gender and hours. You may go months without a class. During that time, neither side owes the other anything.
We advise you not to give up any other activity for this contract.

8. Your pay
You are paid per student and per hour of session:
- children's class (ages 6 to 17): {part_enfant} of the public price, that is {taux_enfant} per student per hour;
- adult class (18 and over): {part_adulte} of the public price, that is {taux_adulte} per student per hour;
- individual course: {part_enfant} for a child or {part_adulte} for an adult, of the monthly price of that course, brought down to the hour.
For a month of {seances_mois} sessions, a student who attends every session brings you about {mois_enfant} if they are a child and {mois_adulte} if they are an adult. This is an example, not a promise.
Amounts are in {devise}. The discounts the academy gives families never lower your share. You pay the academy nothing, neither to join, nor to be trained, nor to teach.

9. How a session is counted
A student is present once they have spent {presence_eleve} in the room. They then count in full.
An absent student counts for {part_absent} of your share if their month is paid. If their month is not paid, they do not count.
You are paid for the whole session from {due_enfant} of presence in a children's class and from {due_adulte} in an adult class. Below that, you are paid for the minutes you were there. In an individual course, the whole session is paid from three quarters of its length.
If no student comes, the absent students count as above, provided that you came in no later than {perte} after the start time and stayed at least {classe_vide}.
If a substitute gives part of the session, the pay is shared according to each one's minutes. If they give all of it, all of it goes to them.
A session cancelled before it starts, a closure of the academy and a month when a student is on a break are not paid. If a breakdown on the academy's side stops a session, the management decides what is owed to you and writes it on the session.
Minutes are measured by the room, never declared by hand.

10. When and how you are paid
After each session, the app works out what you have earned. You read it in "My income", session by session.
The total for a month is sent to you no later than day {jour_paie} of the following month, by Wise or by another means allowed in your country, to the account you entered in the app. The academy pays the sending fees. Your bank may apply its own fees and exchange rate.
As long as an end-of-session check is missing, the month's payment waits. Nothing is lost: it goes out as soon as the check is done. The management may set a minimum amount for paying out replacements; below it, the money remains yours and carries over to the next month.
The academy draws up the monthly statement on your behalf, and that statement serves as your invoice. If you prefer to send your own invoice, tell the management.
If a payment is late, the management tells you why and when it will go out. You lose no money.

11. Contesting a session
You may contest the pay for a session, in one sentence, up to {contestation} after the end of that session's month. The management goes back over the minutes measured by the room, decides, and writes its reason under the session.
If a session is reported, its pay waits for the management's decision. The rest of the month is paid as usual.

12. If the rates change
The management may review the rates. It writes to you at least {preavis_taux} beforehand. A new rate always starts on the first day of a month. A month already worked never changes.
If the new rate does not suit you, you may stop before it starts. In that case, the old rate applies until your last session.

13. Being on time, being late, being replaced
At lesson time, there is a teacher in the room. The room opens {ouverture} earlier.
If you have not come in, you get a reminder at the start time, then a warning {avertissement} later. After {perte}, the session is offered to another teacher. If they have taken it and come in, you do not give that session. The class remains yours.
If you leave the room for more than {sortie} during a lesson, a substitute may also be called.
Being replaced once without having given notice has no consequence. After that, you get a warning each time. After {avertissements} within {fenetre}, the management may entrust the class to another teacher. You keep your place at the academy.

14. Being away
You may take time away. Say so in the app at least {absence_preavis} beforehand, with the date you leave and the date you return. An announced absence lasts at most {absence_max}. In case of illness or emergency, let us know as soon as you can.
A teacher checked by the academy gives your sessions and is paid for them. When you return, you take back your class. If you do not return on the date you gave, the class may be entrusted to someone else. You keep your place at the academy.
You never send another person in your place. Only a teacher checked by the academy enters a class: this is a rule that protects children.

15. Visits and quality
A person from the academy may visit a session without telling you when. They see and hear the lesson, with no microphone or camera, and record nothing. When a woman is teaching, the visit is made by a woman. A parent may also watch their child's session for a few minutes, without speaking. A reminder stays on display in the room.
A visit report is not used to work out your pay. If it leads to a decision, the management tells you why. You may answer in writing and ask to read what concerns you.
The app measures when you come in, when you leave and the quality of your connection. These measures are used to count sessions and to understand a breakdown. Details are in annex 4.

16. Recording
Today, the academy does not record sessions. If it ever does, it will record sound only, never images. It will tell you beforehand, and the room will show it during the lesson. A recording will be erased after {conservation_son}, unless a report is being looked into.
For your part, you do not film, record or photograph a session. This rule has no exception.

17. Protecting children
Some of your students are only 6. You follow the code of conduct (annex 1). You never ask a student or their family for a way to reach them, and you never speak to them outside the app.
If a child's safety worries you, report it the same day in the app: "Report a need", then "A child's safety".
You declare that you have never been convicted, or banned from working, for acts against a child. If this changes, you tell the management straight away.

18. Confidentiality
What you learn about a student, a family, another teacher or the academy stays private. You do not publish it and you keep no copy of it. This rule goes on after the contract ends.
It never prevents you from reporting a danger or an illegal act to an authority, or from showing this contract to an adviser, a public office or your bank.

19. Your personal information
The academy uses your information to manage this contract, pay you, protect students and obey the law. It follows British data protection law (UK GDPR and Data Protection Act 2018) and, where it applies, the European GDPR.
Teaching the Qur'an may reveal your religion, which the law gives special protection. Your agreement is asked for separately, when you sign. You may withdraw it at any time; the academy will then no longer be able to entrust a class to you.
Your identity document is kept apart, and only the management sees it. It is never shown to students or families.
The database is in Ireland. Some technical providers work in other countries, with the safeguards the law requires.
You may ask to see, correct, erase or limit your information: write to {contact}. The academy answers within one month. You may also complain to the authority in your country or, in the United Kingdom, to the ICO.
Payments and their supporting records are kept for 6 years, as British accounting law requires. The "Privacy" text in the app explains the rest.

20. Materials, your name and your image
The academy's programme, documents and app belong to it. You use them for your sessions at the academy, not elsewhere.
Material you created remains yours. If you upload it to the app, you allow the academy to use it with its students free of charge, even after the contract ends. You may ask for your name to be taken off it.
The families of your classes see your name and photo. The academy does not use them for its advertising without your written agreement.

21. Families
Families are enrolled with the academy. You set no price with them and you never receive money from them.
During this contract and for {non_sollicitation} after it ends, you do not offer paid lessons, outside the academy, to a student or a family you met through it. This rule concerns no one else: you remain free to teach whoever you want, wherever you want. The management may agree to an exception in writing.

22. Ending the contract
You may stop whenever you want, without giving a reason. Tell the management {preavis_fin} beforehand, so that it has time to find a teacher for your students.
The academy may also stop, {preavis_fin} beforehand, telling you why.
The contract ends at once in case of serious misconduct: putting a child in danger, contacting a student or a family privately, filming or recording a session, lying about your identity or background, letting someone else teach in your place, asking a family for money, insulting or humiliating a student, teaching against the religious framework in annex 2.
You may also stop at once if the academy commits a serious wrong against you, or if a sum owed to you is still unpaid {reponse} after your written request.

23. Suspending while checks are made
If a child's safety or serious misconduct is at stake, the management may suspend your sessions while it checks. It tells you why, unless that puts someone in danger. You may answer. It decides as soon as the checks are finished. Sessions already given remain owed to you.

24. What you receive
When the contract ends, the academy pays you everything owed, on the usual dates. It keeps nothing back as a penalty. For your part, you return or erase the academy's documents and what you noted about students.
At any time, you may ask for dated papers that can be checked: a certificate of independent collaboration, the statement of your sessions and the statement of your payments. They say only what is true and measured.

25. What each side answers for
Each side answers for the harm caused by its own fault. No one answers for an internet or power cut, or for an event they could not prevent.
What either side may owe the other in compensation does not exceed the total paid and owed over the last 12 months of this contract. This limit does not touch your pay, fraud, a child put in danger, or the cases where the law forbids any limit.

26. Changing this contract
A new version binds you only if you sign it. If you do not sign it, this one goes on, until either side ends it under article 22.
The management may adjust the time limits in articles 9, 13 and 14. It tells you beforehand, and a new limit never applies to a session already given.

27. If we disagree
Write to the management first, in the app's messages or at {contact}. It answers in writing within {reponse}. You may then choose a mediator together.
This contract follows the law of England and Wales, whose courts may be used. You keep the mandatory protections given by the law of the country where you live and work.

28. Languages
This contract exists in French, English and Arabic. You sign it in the language you read best, and the French copy is kept with yours. If two versions contradict each other, the French version prevails. The academy cannot blame you for having followed in good faith the version you signed.

29. The annexes
These texts are part of the contract. You read them before signing and you can print them:
- annex 1: the code of conduct, version {version_conduite};
- annex 2: the religious and teaching framework, version {version_cadre};
- annex 3: the pay conditions, version {version_remuneration};
- annex 4: the notice on visits, measures and recording, version {version_information}.
If an annex contradicts the contract, the contract prevails.

30. Signatures and checking
The academy signed this text first, through {signataire}, {signataire_fonction}. You sign in the app by writing your full name. The server notes the date, the time, the language you read and the fingerprint of the text.
Each printed copy carries a code and a QR code. Anyone can try them at rewayahacademy.com/en/verifier: the page says whether the academy issued this paper, on what date, and whether it is still valid. It shows neither your contact details nor your amounts.$texte$,
   $points$[{"titre": "You are independent", "texte": "You choose the hours you offer and you may say no to a class. Your taxes, your social contributions and your right to work in your country remain your responsibility."}, {"titre": "You are paid per student", "texte": "{part_enfant} of the price for a child, that is {taux_enfant} per hour. {part_adulte} for an adult, that is {taux_adulte} per hour. An absent student counts for {part_absent} if their month is paid."}, {"titre": "Paid no later than day {jour_paie}", "texte": "Every month, the academy pays the sending fees. You may contest a session up to {contestation} after the end of the month."}, {"titre": "No income promised", "texte": "You may go months without a class, and so without pay. Do not give up another activity for this contract."}, {"titre": "On time for every session", "texte": "After {perte} of lateness, the session is offered to another teacher, who is then paid for it."}, {"titre": "Visits without telling you when", "texte": "A person from the academy may follow a session live. They record nothing."}, {"titre": "No private contact", "texte": "Never a number, a message or a meeting with a student or a family outside the app. No images, no recording."}, {"titre": "You may leave", "texte": "{preavis_fin} of notice, on both sides. Everything owed to you is paid."}]$points$),
  ('teacher_pay_conditions', 'ar', $texte$تشرح هذه الشروط كيف تُحسب مكافأتك. وهي الملحق 3 من عقدك، وتكمّل المواد من 8 إلى 12. والأرقام هي أرقام يوم التوقيع.

1. القاعدة
مكافأتك تكون عن كل طالب وعن كل ساعة من الحصة. كلما كثر طلابك وواظبوا على الحضور، زادت مكافأة الحصة. ومن لم يكن له طلاب، فلا مكافأة له.

2. النسب والمبالغ
الطفل (من 6 إلى 17 سنة): السعر المعلن <{prix_enfant}> في الشهر، دون الضرائب. ونصيبك {part_enfant}، أي <{taux_enfant}> عن كل طالب في الساعة.
الكبير (18 سنة فما فوق): السعر المعلن <{prix_adulte}> في الشهر، دون الضرائب. ونصيبك {part_adulte}، أي <{taux_adulte}> عن كل طالب في الساعة.
ويُحسب المبلغ هكذا: السعر المعلن مضروبًا في نصيبك، ثم مقسومًا على ساعات شهر عدد حصصه {seances_mois}.
وإذا كان لأسرة تخفيض أو سعر مخفّض أو منحة، فلا يتغيّر مبلغك: الأكاديمية هي التي تتحمّل الفرق.

3. أمثلة
حصة مدتها {duree_enfant}، حضرها {capacite_enfant} من الأطفال: <{ex_enfant_plein}>.
الحصة نفسها، وغاب طفل واحد شهره مدفوع: <{ex_enfant_un_absent}>.
حصة مدتها {duree_adulte}، حضرها {capacite_adulte} من الكبار: <{ex_adulte_plein}>.
هذه الأمثلة تُريك طريقة الحساب، ولا تَعِد بفصل ولا بعدد من الطلاب.

4. حاضر أو غائب
يُعدّ الطالب حاضرًا إذا قضى في القاعة {presence_eleve} على الأقل، فيُحسب كاملًا.
وما دون ذلك فهو غائب: يُحسب بـ {part_absent} إذا كان شهره مدفوعًا، ولا يُحسب إذا لم يكن شهره مدفوعًا أو كان دخوله مجانيًّا.
وإذا غاب الفصل كله، انطبقت القاعدة نفسها، بشرط أن تكون قد دخلت خلال {perte} من الموعد وبقيت {classe_vide} على الأقل.

5. حضورك أنت
إذا حضرت {due_enfant} على الأقل في فصل أطفال، أو {due_adulte} على الأقل في فصل كبار، فلك مكافأة الحصة كاملة. وما دون ذلك، فلك مكافأة الدقائق التي حضرتها.
وإذا قدّم بديل جزءًا من الحصة، قُسمت بحسب دقائق كل منكما. وإذا قدّمها كلها، فهي له.

6. الدرس الفردي
تحدّد الإدارة السعر الشهري لكل درس فردي. ونصيبك {part_enfant} عن الطفل و{part_adulte} عن الكبير، مقسومًا على الساعات المقرّرة في الشهر. ولك أن تسأل عن هذا المبلغ قبل أن تقبل الدرس. وتُحسب الحصة كاملة ابتداءً من ثلاثة أرباع مدتها.

7. ما لا مكافأة عنه
انتظار فصل أو طالب، والحصة التي أُلغيت قبل أن تبدأ، وشهر توقّف الطالب، وغيابك أنت، وأيام إغلاق الأكاديمية: {fermeture_ramadan} على الأكثر في آخر رمضان وعيد الفطر، و{fermeture_aid} على الأكثر حول عيد الأضحى.

8. مبالغ أخرى
للإدارة أن تمنحك مساعدة للإنترنت، أو مكافأة إضافية، أو مهمة. فتكتب المبلغ في «دخلي»، ويُحوَّل مع مبلغ الشهر. ولا وعد بشيء من ذلك.

9. التحويل
يُرسَل مجموع الشهر في موعد أقصاه اليوم {jour_paie} من الشهر التالي، إلى الحساب المسجّل في التطبيق. ويجوز أن يكون هذا الحساب لأحد أقاربك، بموافقتك المكتوبة في التطبيق؛ وتتحقّق منه الإدارة قبل أول تحويل. وتتحمّل الأكاديمية رسوم التحويل.
وما دام ملخّص نهاية حصةٍ ناقصًا، يبقى تحويل الشهر معلّقًا، ويُرسَل فور كتابة الملخّص.

10. الاعتراض
لك أن تعترض على مكافأة حصة، بجملة واحدة، خلال {contestation} من نهاية شهرها. فتراجع الإدارة الدقائق المقيسة، ثم تقرّر وتكتب سببها.

11. متى تُراجع النسب
تنظر الإدارة في النسب كل ستة أشهر. والنظر لا يعني الزيادة. ويُكتب إليك بأي تغيير قبل {preavis_taux} على الأقل، ويبدأ في أول يوم من الشهر، ولا يمسّ أبدًا شهرًا عملت فيه.

12. ضرائبك واشتراكاتك
لا تقتطع الأكاديمية شيئًا من هذه المبالغ. وتصرّح بنفسك بما يصلك، وفق قواعد بلدك.$texte$,
   $points$[]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('teacher_service_contract', 'en',
       '8f5c3e1093703fb5e6c0ea30c7c2b277' || 'fd375c0b193ce0cda8e287d6c40d5074',
       'fcd226e5e0036d9c2caab4b79ed1f7ab' || '1a9585429851b5a5bf53bc77cde0929c'),
      ('teacher_pay_conditions', 'ar',
       '19e699988f72c9db2a55327b227e4cdc' || '4161913ce535ac7ae993171e841c8538',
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
