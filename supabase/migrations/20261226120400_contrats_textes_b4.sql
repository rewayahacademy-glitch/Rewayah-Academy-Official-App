-- Les textes des contrats, version 2026-12-23, morceau 4 sur 6.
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
               AND (m.sorte, m.langue) IN (('family_service_contract', 'ar'), ('family_service_contract', 'en'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-23', v.langue,
       pg_catalog.replace(pg_catalog.replace(v.corps, '<', U&'\2068'), '>', U&'\2069'),
       pg_catalog.replace(pg_catalog.replace(v.points, '<', U&'\2068'), '>', U&'\2069')::jsonb
  FROM (VALUES
  ('family_service_contract', 'ar', $texte$الحمد لله، والصلاة والسلام على رسول الله، أما بعد: فهذا عقد بين الأكاديمية ومن يتولّى التسجيل والدفع، سواء أكان أحد الوالدين أم وليًّا على الطالب أم طالبًا راشدًا يسجّل نفسه. والمبالغ والمدد الواردة فيه هي المعمول بها يوم توقيعه.

1. طرفا العقد
الطرف الأول: أكاديمية الرواية <Rewayah Academy Ltd>، شركة محدودة مسجّلة في إنجلترا وويلز برقم 16624644، ومقرّها المسجّل <71-75 Shelton Street, Covent Garden, London WC2H 9JQ>، المملكة المتحدة، ويمثّلها في هذا العقد <{signataire}>، {signataire_fonction}، ويشار إليها فيما يلي بـ«الأكاديمية». ويكون التواصل معها عن طريق رسائل التطبيق أو على <{contact}>.
الطرف الثاني: <{nom}>، رقم التسجيل <{matricule}>، ويشار إليه فيما يلي بـ«ولي الأمر»، ولو كان طالبًا راشدًا يسجّل نفسه. وأسماء الطلاب المسجّلين مدوّنة في صدر هذا العقد.

2. الخدمة التعليمية
تقدّم الأكاديمية دروسًا مباشرة في القرآن الكريم عن بُعد داخل تطبيقها، تشمل القراءة والتلاوة والحفظ مع أحكام التجويد الأساسية.
ولفصل الأطفال (من 6 سنوات إلى 17 سنة) {seances_semaine} في الأسبوع، مدة كل منها {duree_enfant}، ولا يزيد عدد طلابه على {capacite_enfant}. ولفصل الكبار (18 سنة فأكثر) {seances_semaine} في الأسبوع، مدة كل منها {duree_adulte}، ولا يزيد عدد طلابه على {capacite_adulte}. وتدخل الاستراحة في هذه المدة. أما الدرس الفردي فلطالب واحد، وتُبيَّن مدته وعدد حصصه وسعره كتابةً قبل الدفع.
وللفصل أيام وساعة ثابتة ومعلم ثابت. فإن غاب المعلم أو تأخّر، قدّم الحصة معلم بديل سبق أن تحقّقت منه الأكاديمية.
وتسير الأكاديمية على برنامج ذي مراحل، ولا تضمن بلوغ مستوى معيّن في تاريخ معيّن، لأن ذلك مرهون أيضًا باجتهاد الطالب.

3. من يحقّ له التسجيل
لا يسجّل الطفلَ إلا شخص راشد مسؤول عنه. ويقرّ ولي الأمر بتوقيعه بأن هذه الصفة ثابتة له، وبأنه صاحب القرار، وأن الدفع عليه، وأن ما يقدّمه من معلومات صحيح.
ولا يُلحق بفصول الكبار من لم يتمّ الثامنة عشرة. ومن أتمّها انتقل إلى نظام الكبار بعد إشعار ولي الأمر.

4. قبل الدرس الأول
يختار ولي الأمر الأيام والساعة، ثم يدفع رسوم الشهر الأول خلال {premier_paiement}. وتتولّى الأكاديمية تكوين الفصل وتعيين المعلم.
وإذا لم يبدأ أي فصل، أو سحب ولي الأمر طلبه قبل الدرس الأول، رُدّت إليه رسوم الشهر الأول كاملة.

5. الرسوم
رسوم الطفل <{prix_enfant}> في الشهر، ورسوم الطالب من الكبار <{prix_adulte}> في الشهر، والعملة المعتمدة هي {devise}. ولا تُضاف إليها أي ضريبة في الوقت الحاضر، فالمبلغ المعروض هو المبلغ المدفوع. وإذا وجبت ضريبة في بلد ولي الأمر ظهرت له قبل الدفع. وقد يطبّق مصرفه سعر صرفه ورسومه.
وللمسجَّل الثاني من الأسرة نفسها تخفيض قدره {remise_2}، ولكل مسجَّل بعده تخفيض قدره {remise_3}. وللإدارة أن تمنح رسومًا مخفّضة، وتظهر حينئذ في حساب ولي الأمر.
وإذا بدأ الطالب أثناء الشهر، لم تُدفع إلا رسوم الحصص المتبقية منه.

6. الدفع شهرًا بشهر
كل شهر عملية شراء قائمة بذاتها، ولا يُخصم أي مبلغ تلقائيًّا. ويدفع ولي الأمر بنفسه داخل التطبيق، بما لا يزيد على {mois_max} في كل مرة، ويظهر له المبلغ قبل الدفع.
وترسل الأكاديمية تذكيرات قبل بداية الشهر. فإن لم يُدفع واصل الطالب دروسه في الأيام الأولى، ثم يتوقّف دخوله إلى الحصص، ولا يكون ذلك قبل اليوم {jour_suspension} من الشهر. ويُحفظ مقعده حتى اليوم {jour_place}، ويجوز بعده أن يُعطى لطالب آخر. ولولي الأمر أن يعود لاحقًا إلى أي فصل فيه مقعد شاغر، من غير رسوم تسجيل.
ولا يُستحق على ولي الأمر شهر لم يدفعه ولم يحضر الطالب فيه، ويكفي أن يُبلغ الإدارة لتلغيه.

7. حقّ العدول خلال {retractation}
لولي الأمر أن يعدل عن التسجيل خلال {retractation} من غير إبداء سبب، وتبدأ المدة من اليوم التالي لأول دفعة. ويكون ذلك برسالة في التطبيق أو على <{contact}>، وفي آخر هذا العقد نموذج لها.
وتردّ إليه الأكاديمية ما دفعه بعد خصم الحصص التي حضرها الطالب، وقيمة الحصة هي رسوم الشهر مقسومةً على {seances_mois}. ويُردّ المبلغ بوسيلة الدفع نفسها في موعد أقصاه 14 يومًا من تاريخ الرسالة.
وعند التوقيع يُسأل ولي الأمر سؤالًا مستقلًّا: هل يرغب في أن تبدأ الدروس قبل انقضاء هذه المدة؟

8. إنهاء التسجيل
لولي الأمر أن ينهي التسجيل متى شاء من غير سبب ولا رسوم، برسالة في التطبيق أو على <{contact}>. وتستمر الدروس إلى نهاية الشهر المدفوع ثم تتوقّف. وتؤكّد له الأكاديمية ذلك كتابةً، ويبقى حسابه مفتوحًا للرجوع إلى ما سبق.
وللأكاديمية أن تنهي التسجيل كذلك، بشرط أن تُشعر ولي الأمر قبل {preavis_fin} وأن تبيّن له السبب، وتردّ إليه حينئذ قيمة ما دفعه ولم يحضره الطالب. وإذا عرّض أحد طالبًا أو معلمًا للخطر أُنهي التسجيل فورًا.

9. التوقّف المؤقت
التوقّف المؤقت شهر ميلادي كامل، ويُطلب من الإدارة قبل بداية الشهر بـ{pause_preavis} على الأقل. ولا يزيد مجموعه على {pause_max} خلال {pause_fenetre}. ولا رسوم على ولي الأمر أثناءه، ويُحفظ للطالب مقعده.

10. الغياب وإلغاء الحصص وأيام الإغلاق
لا تُردّ قيمة حصة غاب عنها الطالب، لأن مقعده محجوز في فصل ثابت، ويستدرك ما فاته بالرجوع إلى ما درسه الفصل.
وإذا ألغت الأكاديمية أو المعلم حصة نُقلت إلى موعد آخر، فإن تعذّر ذلك رُدّت قيمتها إلى ولي الأمر.
وتُغلق الأكاديمية مدة لا تزيد على {fermeture_ramadan} في آخر رمضان وعيد الفطر، ومدة لا تزيد على {fermeture_aid} حول عيد الأضحى، وتعلن التواريخ مسبقًا.

11. ما يلتزم به الطالب وأسرته
يحضر الطالب في الموعد، في مكان هادئ، بجهاز مزوّد بكاميرا وميكروفون. ويعامل الجميع المعلم وسائر الطلاب باحترام.
ويُمنع تصوير الحصص أو تسجيلها أو التقاط صور لها، كما تُمنع إعارة الحساب. ولا يكون التواصل مع المعلم إلا داخل التطبيق، إذ لا يجوز له أن يعطي وسيلة اتصال خاصة به ولا أن يتسلّم مالًا.

12. حماية الأطفال
تتحقّق الأكاديمية من هوية كل معلم قبل أن تُسند إليه فصلًا، ويوقّع كل معلم مدونة السلوك. ويدرّس المعلمون البنين والرجال، وتدرّس المعلمات البنات والنساء. ولا يُستثنى من ذلك إلا حالة واحدة: أن يقدّم بديل من الجنس الآخر حصةً في يومها حتى لا تضيع.
وإذا أقلق ولي الأمر أمر، فليكتب إلى الأكاديمية فورًا. وإذا كان طفل في خطر داهم، فليتصل أولًا بخدمات الطوارئ في بلده.

13. الزيارات والتسجيل
للأكاديمية أن توفد من يحضر إحدى الحصص مباشرةً، حمايةً للطلاب ومتابعةً لجودة الدروس. ولا يتكلّم الزائر ولا يسجّل شيئًا.
ولأحد الوالدين أن يحضر حصة طفله من غير ميكروفون ولا كاميرا. والحد الأعلى في الحصة الواحدة {visites_parent}، ولا تتجاوز مدة كل منها {visite_parent_duree}. ويسمع أثناءها المعلم ومن يتكلّم من الطلاب، ومعنى ذلك أن أولياء أمور آخرين قد يسمعون طلاب هذه الأسرة كذلك.
ولا تسجّل الأكاديمية الحصص في الوقت الحاضر. وإن أرادت ذلك مستقبلًا بيّنت مسبقًا الغرض منه ومدة حفظه ومن يحقّ له الاستماع إليه، وطلبت موافقة ولي الأمر.

14. حماية البيانات الشخصية
تستعمل الأكاديمية بيانات ولي الأمر والطلاب لتقديم الدروس، ومتابعة التقدّم، وإصدار الفواتير، وحماية الطلاب، والوفاء بما يوجبه القانون عليها. وتلتزم في ذلك بقانون حماية البيانات في المملكة المتحدة (<UK GDPR> و<Data Protection Act 2018>)، وباللائحة العامة لحماية البيانات في الاتحاد الأوروبي حيثما انطبقت.
وقد يدلّ تعلّم القرآن الكريم على ديانة الأسرة، وهي من البيانات التي يخصّها القانون بحماية أشدّ. ولذلك تُطلب موافقة ولي الأمر عليها مستقلةً عند التوقيع، وله أن يسحبها في أي وقت، ويتعذّر على الأكاديمية حينئذ أن تستمر في تقديم الدروس.
ولا تُنشر بيانات الطفل ولا تُعرض على أسر أخرى. ولا يرى طلاب الفصل من زملائهم إلا الاسم الأول.
ولولي الأمر أن يطلب الاطلاع على هذه البيانات أو تصحيحها أو حذفها أو تقييد استعمالها، وتجيبه الأكاديمية خلال شهر. وله كذلك أن يتقدّم بشكوى إلى الجهة المختصة في بلده، أو إلى مكتب مفوّض المعلومات (<ICO>) في المملكة المتحدة. وتُحفظ الفواتير وسجلات الدفع ست سنوات وفق قواعد المحاسبة في المملكة المتحدة. وفي صفحة «الخصوصية» مزيد من التفصيل.

15. المسؤولية
تقدّم الأكاديمية دروسها بعناية وكفاءة كما يوجب القانون. فإن أخلّت بذلك، فلولي الأمر أن يطلب إعادة الحصة أو تخفيض قيمتها.
ولا يُسأل أي من الطرفين عن انقطاع الإنترنت أو الكهرباء عند الآخر، ولا عن حدث خارج عن إرادته لم يكن في وسعه دفعه.
ولا يحدّ شيء في هذا العقد من الحقوق التي يقرّرها القانون لولي الأمر بصفته مستهلكًا.

16. تعديل الرسوم أو العقد
تُبلغ الأكاديمية ولي الأمر كتابةً بأي رسوم جديدة أو إصدار جديد من العقد قبل {preavis_prix} على الأقل، ولا يمسّ ذلك شهرًا سبق دفعه. وإذا لم يرضَ به فله أن ينهي التسجيل قبل سريانه من غير رسوم.

17. الاعتراض على الدفع لدى المصرف
يُرجى من ولي الأمر أن يكتب إلى الأكاديمية أولًا، فطلب الاسترداد منها لا يكلّفه شيئًا. وإذا اعترض على دفعة لدى مصرفه، أُوقف دخول الطلاب المعنيين إلى حين البتّ في الاعتراض. فإن حكم المصرف للأكاديمية عاد الدخول، وإن حكم لولي الأمر رُدّ إليه المبلغ، وأُضيفت إلى حساب الأسرة الرسوم التي يحمّلها مزوّد خدمة الدفع للأكاديمية.

18. تسوية الخلافات والقانون الواجب التطبيق
يكتب ولي الأمر أولًا إلى الأكاديمية، وتجيبه كتابةً خلال {reponse}.
ويخضع هذا العقد لقانون إنجلترا وويلز. وإذا كان ولي الأمر يقيم في بلد آخر، بقيت له الحماية الإلزامية التي يقرّرها قانون بلده، وله أن يلجأ إلى محاكمه.

19. لغة العقد
حُرّر هذا العقد بالعربية والفرنسية والإنجليزية. والنسخة الملزمة هي التي يوقّعها ولي الأمر. وإذا احتملت عبارة أكثر من معنى أُخذ بالمعنى الأصلح له.

20. التوقيع والتحقّق
وقّعت الأكاديمية هذا العقد أولًا، ويمثّلها <{signataire}>، {signataire_fonction}. ويوقّعه ولي الأمر في التطبيق بكتابة اسمه الكامل، ويُثبَت عندئذ تاريخ التوقيع وساعته ولغة النص الذي قرأه وبصمته الرقمية.
وتحمل كل نسخة مطبوعة رقمًا ورمز <QR>، ولمن شاء أن يتحقّق منها على <rewayahacademy.com/ar/verifier>. وتبيّن الصفحة هل صدرت الوثيقة عن الأكاديمية، ومتى صدرت، وهل ما زالت سارية، من غير أن تُظهر بيانات الاتصال ولا المبالغ.

نموذج رسالة العدول
«أرغب في العدول عن التسجيل وإلغائه. الاسم الأول للطالب: … تاريخ أول دفعة: … اسمي: … التاريخ: …»$texte$,
   $points$[{"titre": "الدفع شهرًا بشهر", "texte": "<{prix_enfant}> في الشهر للطفل، و<{prix_adulte}> للكبير. ولا يُخصم أي مبلغ تلقائيًّا."}, {"titre": "لكم حقّ العدول خلال {retractation}", "texte": "بعد أول دفعة، لكم أن تلغوا التسجيل من غير إبداء سبب. ونردّ إليكم ما دفعتموه بعد خصم الحصص التي حضرها الطالب."}, {"titre": "إنهاء التسجيل متى شئتم", "texte": "من غير سبب ولا رسوم. وتستمر الدروس إلى نهاية الشهر المدفوع."}, {"titre": "الحصة التي يغيب عنها الطالب لا تُردّ قيمتها", "texte": "فمقعده محجوز في فصل ثابت. أما الحصة التي نلغيها فننقلها إلى موعد آخر أو نردّ قيمتها."}, {"titre": "حماية الأطفال", "texte": "نتحقّق من هوية المعلمين، ونزور الحصص، ونمنع أي تواصل خاص. ولا تُسجَّل الحصص في الوقت الحاضر."}, {"titre": "حقوقكم محفوظة", "texte": "لا يحدّ شيء في هذا العقد من الحقوق التي يقرّرها لكم قانون بلدكم."}]$points$),
  ('family_service_contract', 'en', $texte$This agreement is between Rewayah Academy and the person who enrols and pays: a parent, a guardian, or an adult student enrolling for themselves. The prices and time limits shown are those that apply on the day you sign.

1. Who this agreement is between
Rewayah Academy Ltd is a company registered in England and Wales (company number 16624644). Its registered office is at 71-75 Shelton Street, Covent Garden, London WC2H 9JQ, United Kingdom. It is represented by {signataire}, {signataire_fonction}. You can reach us through the app's messages or at {contact}. In this agreement, "we" and "us" mean the academy.
You are {nom}, registration number {matricule}. The students you are enrolling are listed at the top of this agreement.

2. What we provide
We provide live online Quran lessons in our app, covering reading, recitation and memorisation, with the basic rules of tajwid.
A children's class (ages 6 to 17) has {seances_semaine} a week of {duree_enfant} each, with no more than {capacite_enfant} students. An adult class (ages 18 and over) has {seances_semaine} a week of {duree_adulte} each, with no more than {capacite_adulte} students. These times include the break. Private lessons are for one student, and their length, frequency and price are confirmed in writing before you pay.
Each class keeps the same days, time and teacher. If the teacher is away or late, a teacher we have vetted takes the session.
Our programme is taught in stages. We cannot promise that a student will reach a particular level by a particular date, as that also depends on their own work.

3. Who can enrol
A child must be enrolled by an adult who is responsible for them. By signing, you confirm that you are that adult, that you make the decisions and the payments, and that the information you give us is correct.
We never place anyone under 18 in an adult class. A student who turns 18 moves to the adult plan, and we will let you know beforehand.

4. Before the first lesson
You choose the days and time, then pay for the first month within {premier_paiement}. We put the class together and assign the teacher.
If no class starts, or if you withdraw your request before the first lesson, we refund the first month in full.

5. Price
The price is {prix_enfant} a month for a child and {prix_adulte} a month for an adult, in {devise}. No tax is currently added, so the price you see is the price you pay. If tax ever has to be added in your country, we will show it before you pay. Your bank may apply its own exchange rate and charges.
Within one family, the second student enrolled receives a discount of {remise_2}, and each further student a discount of {remise_3}. The management may agree a reduced price, which is then shown in your account.
If a student starts partway through a month, you pay only for the sessions that remain.

6. Paying month by month
Each month is a separate purchase. Nothing is taken automatically: you make each payment yourself in the app, for up to {mois_max} at a time, and you see the price before you pay.
We send reminders before each month begins. If the month has not been paid for, the student can still attend for the first few days. Access to sessions then stops, on day {jour_suspension} of the month at the earliest. We hold the student's place until day {jour_place}, after which it may be offered to someone else. You are welcome back later, with no enrolment fee, in any class with a place available.
You do not owe us for a month that you have not paid for and the student has not attended. Just tell the management, and it will be cancelled.

7. Your right to cancel within {retractation}
You have {retractation} to change your mind, without giving a reason. This period starts the day after your first payment. To cancel, write to us in the app or at {contact}. You can use the message at the end of this agreement.
We will refund what you have paid, less any sessions already attended. The value of a session is the monthly price divided by {seances_mois}. We will refund you by the same payment method within 14 days of your message.
When you sign, we will ask you separately whether you want lessons to begin before this period ends.

8. Stopping lessons
You can stop at any time, for any reason and at no cost, by writing to us in the app or at {contact}. Lessons continue until the end of the month you have paid for, and then they stop. We will confirm this in writing, and your account stays open so that you can look back at past records.
We may also end this agreement by telling you {preavis_fin} in advance and explaining why. We will then refund anything you have paid for that the student has not attended. If anyone puts a student or teacher at risk, we may end it immediately.

9. Taking a break
A break lasts one full calendar month. Ask the management at least {pause_preavis} before the month begins. You can take up to {pause_max} of breaks in any {pause_fenetre}. You pay nothing during a break, and we keep the student's place.

10. Missed sessions, cancellations and closures
We do not refund sessions the student misses, because their place in the class has been kept for them. They catch up on their own from what the class covered.
If we or the teacher cancel a session, we move it to another date. If that is not possible, we refund the price of that session.
The academy closes for up to {fermeture_ramadan} at the end of Ramadan and for Eid al-Fitr, and for up to {fermeture_aid} around Eid al-Adha. We announce the dates in advance.

11. What we ask of students and families
Students should attend on time, in a quiet place, using a device with a camera and microphone. Everyone is expected to treat the teacher and the other students with respect.
No one may film, photograph or record a session, or share their account. Please contact the teacher only through the app. Teachers are not allowed to give you private contact details or accept money.

12. Keeping children safe
We check the identity of every teacher before giving them a class, and every teacher signs a code of conduct. Men teach boys and men, and women teach girls and women. There is one exception: to avoid losing a session, a teacher of the other gender may cover it on the day.
If anything worries you, write to us straight away. If a child is in immediate danger, call your local emergency services first.

13. Visits and recording
Someone from the academy may sit in on a live session to protect students and check the quality of teaching. They do not speak and they record nothing.
A parent may observe their own child's session, for up to {visites_parent} per session of {visite_parent_duree} each, with no microphone or camera. They hear the teacher and any students who speak, which may include yours.
We do not currently record sessions. If we ever wish to, we will first tell you why, how long recordings would be kept and who could listen to them, and we will ask for your consent.

14. Personal data
We use your data and the student's to provide lessons, follow progress, issue invoices, protect students and meet our legal obligations. We comply with UK data protection law (the UK GDPR and the Data Protection Act 2018) and, where it applies, the EU GDPR.
Taking Quran lessons may reveal a family's religion, which the law treats as especially sensitive information. We ask for your consent to this separately when you sign. You may withdraw it at any time, but we will then no longer be able to provide lessons.
We never make a child's information public or show it to other families. Within a class, students see one another's first names.
You may ask to see, correct, erase or restrict the use of this data, and we will reply within one month. You may also complain to the data protection authority in your country or, in the UK, to the ICO. We keep invoices and payment records for 6 years, as UK accounting law requires. The "Privacy" page explains the rest.

15. Our responsibilities to each other
We provide lessons with reasonable care and skill, as the law requires. If we fall short, you may ask us to repeat the session or reduce its price.
Neither of us is responsible for a loss of internet or power on the other's side, or for events beyond our reasonable control.
Nothing in this agreement limits your legal rights as a consumer.

16. Changes to the price or to this agreement
We will write to you at least {preavis_prix} before any new price or new version of this agreement applies. It will never affect a month you have already paid for. If you do not accept it, you can stop before it takes effect, at no cost.

17. Disputing a payment with your bank
Please write to us first: asking us for a refund costs you nothing. If you dispute a payment with your bank, access is suspended for the students concerned while the bank looks into it. If the bank decides in our favour, access is restored. If it decides in yours, the payment is returned to you, and the fee our payment provider charges us is added to your family's account.

18. If we disagree
Please write to us first. You will have a written reply within {reponse}.
This agreement is governed by the law of England and Wales. If you live elsewhere, you keep the protection of the mandatory rules of your own country and may bring a claim in its courts.

19. Languages
This agreement is available in English, French and Arabic. The version you sign is the one that binds you. If a sentence can be read in two ways, the meaning that favours you applies.

20. Signature and verification
We have already signed this agreement, through {signataire}, {signataire_fonction}. You sign it in the app by typing your full name. We record the date and time, the language you read it in and a digital fingerprint of the text.
Every printed copy carries a code and a QR code that anyone can check at rewayahacademy.com/en/verifier. The page confirms whether we issued the document, when we issued it and whether it is still valid. It does not show your contact details or any amounts.

Cancellation message you can use
"I have changed my mind and would like to cancel my enrolment. Student's first name: … Date of my first payment: … My name: … Date: …"$texte$,
   $points$[{"titre": "You pay month by month", "texte": "{prix_enfant} a month for a child, {prix_adulte} for an adult. Nothing is taken automatically."}, {"titre": "{retractation} to change your mind", "texte": "After your first payment, you can cancel without giving a reason. We refund what you have paid, less any sessions already attended."}, {"titre": "Stop whenever you like", "texte": "No cost and no reason needed. Lessons continue until the end of the month you have paid for."}, {"titre": "Sessions the student misses are not refunded", "texte": "Their place in the class has been kept for them. If we cancel a session, we move it or refund it."}, {"titre": "Children are protected", "texte": "We check teachers' identities, sit in on sessions and allow no private contact. Sessions are not currently recorded."}, {"titre": "Your legal rights are unaffected", "texte": "Nothing in this agreement limits the rights you have under the law of your country."}]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('family_service_contract', 'ar',
       '6557ec28cebc7ff8a567bf47b91b1ac0' || '6be828bd28b82401011c7296ca50fd98',
       'f51b2b8098d235608f27b13561bf2f50' || 'b6055f570a8fb76224023d86f569b969'),
      ('family_service_contract', 'en',
       '77c51dd35f2036ecd266b3b5a20ecd3c' || '79cbea617c5ca459934ce4e55427ba00',
       'fd62e3f4fea49f129059ca0f2389b08d' || '260eb3e1937cb92bc1a45479b5c83e0e')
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
