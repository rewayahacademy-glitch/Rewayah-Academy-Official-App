-- Les textes des contrats, version 2026-12-22, morceau 4 sur 6.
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
               AND (m.sorte, m.langue) IN (('family_service_contract', 'ar'), ('teacher_pay_conditions', 'fr'), ('teacher_conduct_code', 'ar'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-22', v.langue,
       pg_catalog.replace(pg_catalog.replace(v.corps, '<', U&'\2068'), '>', U&'\2069'),
       pg_catalog.replace(pg_catalog.replace(v.points, '<', U&'\2068'), '>', U&'\2069')::jsonb
  FROM (VALUES
  ('family_service_contract', 'ar', $texte$يربط هذا العقد بين الأكاديمية ومن يسجّل ويدفع: أحد الوالدين، أو وليّ أمر، أو طالب بالغ عن نفسه. كُتب ليفهمه من ليس من أهل القانون. والأرقام الواردة فيه هي أرقام يوم التوقيع.

1. الطرفان
الأكاديمية: <Rewayah Academy Ltd>، شركة مسجّلة في إنجلترا وويلز برقم 16624644، ومقرّها المسجّل: <71-75 Shelton Street, Covent Garden, London WC2H 9JQ>، المملكة المتحدة. ويمثّلها <{signataire}>، {signataire_fonction}. وتتواصلون معها في رسائل التطبيق أو على <{contact}>.
أنتم: <{nom}>، رقم التسجيل <{matricule}>. وأسماء الطلاب الذين تسجّلونهم مكتوبة في أعلى هذا العقد.

2. ما تقدّمه الأكاديمية
دروس قرآن مباشرة عبر الإنترنت، في تطبيق الأكاديمية: قراءة وتلاوة وحفظ، مع أحكام التجويد الميسّرة.
لفصل الأطفال (من 6 إلى 17 سنة) {seances_semaine} في الأسبوع، مدة كل حصة {duree_enfant}، ولا يتجاوز عدد طلابه {capacite_enfant}. ولفصل الكبار (18 سنة فما فوق) {seances_semaine} في الأسبوع، مدة كل حصة {duree_adulte}، ولا يتجاوز عدد طلابه {capacite_adulte}. والاستراحة محسوبة ضمن المدة. أما الدرس الفردي فلطالب واحد، وتُكتب مدته ووتيرته وسعره قبل أن تدفعوا.
يحتفظ الفصل بأيامه وساعته ومعلّمه. وإذا غاب المعلّم أو تأخّر، قدّم الحصة بديل تحقّقت منه الأكاديمية.
وتتبع الأكاديمية برنامجًا على مراحل. ولا تَعِد بمستوى معيّن في تاريخ معيّن: فذلك متعلّق أيضًا باجتهاد الطالب.

3. الطالب والبالغ المسؤول عنه
يسجّل الطفلَ شخصٌ بالغ مسؤول عنه. وبتوقيعكم تصرّحون بأن هذه حالكم. وهذا البالغ هو من يقرّر ويدفع ويقدّم معلومات صحيحة.
ولا يوضَع أي قاصر في فصل للكبار. والطالب الذي يبلغ 18 سنة ينتقل إلى صيغة الكبار، ونخبركم قبل ذلك.

4. قبل الدرس الأول
تختارون الأيام والساعة، ثم تدفعون الشهر الأول خلال {premier_paiement}. وتكوّن الأكاديمية الفصل وتعيّن المعلّم.
وإذا لم يبدأ أي فصل، أو سحبتم طلبكم قبل الدرس الأول، أُعيد إليكم الشهر الأول كاملًا.

5. السعر
الطفل: <{prix_enfant}> في الشهر. الكبير: <{prix_adulte}> في الشهر. والعملة هي {devise}. اليوم لا تُضاف أي ضريبة: السعر المعروض هو ما تدفعونه. وإن وجب يومًا أن تُضاف ضريبة في بلدكم، فستُعرض قبل أن تدفعوا. وقد يطبّق مصرفكم سعر صرفه ورسومه.
وفي الأسرة الواحدة، للمسجَّل الثاني تخفيض قدره {remise_2}، ولكل مسجَّل بعده تخفيض قدره {remise_3}. وللإدارة أن تمنح سعرًا مخفّضًا، ويُكتب عندئذ في حسابكم.
وإذا بدأ الطالب في أثناء الشهر، دفعتم ثمن الحصص الباقية فقط.

6. الدفع شهرًا بشهر
كل شهر عملية شراء مستقلة. لا يُسحب شيء تلقائيًّا: تدفعون بأنفسكم في التطبيق، {mois_max} على الأكثر في كل مرة، ويُعرض سعر الشهر قبل أن تدفعوا.
ترسل إليكم الأكاديمية تذكيرات قبل بداية الشهر. وإذا لم يُدفع الشهر، يواصل الطالب دروسه في الأيام الأولى. ويتوقّف الدخول إلى الحصص في اليوم {jour_suspension} من الشهر على أقرب تقدير. ويُحفظ المقعد حتى اليوم {jour_place}؛ وبعده يجوز أن يُعطى لطالب آخر. ولكم أن تعودوا لاحقًا، دون رسوم تسجيل، إلى فصل فيه مقعد.
والشهر الذي لم تدفعوه ولم يحضر فيه الطالب غير مستحق عليكم: أخبروا الإدارة، فتلغيه.

7. العدول خلال {retractation}
تدوم مهلة العدول {retractation}، ولا يلزمكم ذكر سبب. وتبدأ في اليوم التالي لأول دفعة. اكتبوا إلينا في التطبيق أو على <{contact}>؛ وفي آخر هذا العقد نموذج رسالة.
تعيد إليكم الأكاديمية ما دفعتموه، ناقصًا الحصص التي حضرها الطالب. وثمن الحصة هو سعر الشهر مقسومًا على {seances_mois}. ويعود المال بوسيلة الدفع نفسها، في موعد أقصاه 14 يومًا من رسالتكم.
وعند التوقيع يُطرح عليكم سؤال على حدة: هل تريدون أن تبدأ الدروس دون انتظار نهاية هذه المدة؟

8. التوقّف
لكم أن تتوقّفوا متى شئتم، دون سبب ودون رسوم. اكتبوا إلينا في التطبيق أو على <{contact}>. تستمر الدروس إلى نهاية الشهر المدفوع، ثم يتوقّف كل شيء. وتؤكّد لكم الأكاديمية التوقّف كتابةً، ويبقى حسابكم مفتوحًا لمراجعة السجل.
وللأكاديمية أن تتوقّف أيضًا، قبل {preavis_fin}، مع إخباركم بالسبب. وتعيد إليكم عندئذ ما دفعتموه ولم يحضره الطالب. وإذا عرّض أحد طالبًا أو معلّمًا للخطر، انتهى العقد فورًا.

9. التوقّف المؤقت
يدوم التوقّف المؤقت شهرًا ميلاديًّا كاملًا. اطلبوه من الإدارة قبل بداية الشهر بـ {pause_preavis} على الأقل. ولكم حتى {pause_max} من التوقّف خلال {pause_fenetre}. وخلاله لا تدفعون شيئًا، ويبقى المقعد محفوظًا.

10. الغياب والحصص الملغاة والإغلاق
الحصة التي غاب عنها الطالب لا يُسترد ثمنها: فمقعده محجوز في فصل ثابت. ويستدرك ما فاته وحده، بما درسه الفصل.
والحصة التي تلغيها الأكاديمية أو المعلّم تُنقل إلى تاريخ آخر. فإن تعذّر ذلك، أعادت إليكم الأكاديمية ثمنها.
وتُغلق الأكاديمية {fermeture_ramadan} على الأكثر في آخر رمضان وعيد الفطر، و{fermeture_aid} على الأكثر حول عيد الأضحى. وتعلن التواريخ مسبقًا.

11. ما يلتزم به الطالب وأسرته
يحضر الطالب في موعده، في مكان هادئ، بجهاز فيه كاميرا وميكروفون. ويتكلّم الجميع باحترام مع المعلّم ومع بقية الطلاب.
لا أحد يصوّر حصة ولا يسجّلها ولا يلتقط لها صورًا. ولا أحد يعير حسابه. وتكتبون إلى المعلّم في التطبيق فقط: فليس له أن يعطيكم وسيلة تواصل خاصة، ولا أن يأخذ مالًا.

12. حماية الأطفال
تتحقّق الأكاديمية من هوية كل معلّم قبل أن تُسند إليه فصلًا، ويوقّع كل معلّم مدونة سلوك. الرجال يدرّسون الأولاد والرجال، والنساء يدرّسن البنات والنساء. والاستثناء الوحيد: إذا كانت الحصة ستضيع، قد يقدّمها في ذلك اليوم بديل من الجنس الآخر.
وإذا أقلقكم شيء، فاكتبوا إلينا فورًا. وإذا كان طفل في خطر داهم، فاتصلوا أولًا بخدمات الطوارئ في بلدكم.

13. الزيارات والتسجيل
قد يتابع شخص من الأكاديمية حصة مباشرة، لحماية الطلاب ومتابعة جودة الدروس. لا يتكلّم ولا يسجّل شيئًا.
ولأحد الوالدين أن يتابع حصة طفله: {visites_parent} على الأكثر، لا تزيد كل واحدة على {visite_parent_duree}، دون ميكروفون ولا كاميرا. ويسمع المعلّم والطلاب الذين يتكلّمون، ومنهم أبناؤكم.
واليوم لا تسجّل الأكاديمية الحصص. وإن أرادت ذلك يومًا، فستخبركم قبله بالسبب وبالمدة وبمن يحق له الاستماع، وستطلب موافقتكم.

14. معلوماتكم ومعلومات الطالب
تستعمل الأكاديمية هذه المعلومات لتقديم الدروس، ومتابعة التقدّم، وإصدار الفواتير، وحماية الطلاب، والالتزام بالقانون. وهي تتبع القانون البريطاني لحماية البيانات (<UK GDPR> و<Data Protection Act 2018>)، واللائحة الأوروبية لحماية البيانات حيث تنطبق.
وتعلّم القرآن قد يكشف عن دين الأسرة، وهذه معلومة يحميها القانون حماية خاصة. لذلك نطلب موافقتكم عليها على حدة عند التوقيع. ولكم أن تسحبوها متى شئتم، وعندها لن تستطيع الأكاديمية أن تقدّم الدروس.
ومعلومات الطفل لا تُنشر أبدًا، ولا تُعرض على أسر أخرى. وفي الفصل يرى الطلاب الأسماء الأولى لبعضهم.
ولكم أن تطلبوا الاطلاع على هذه المعلومات أو تصحيحها أو محوها أو تقييد استعمالها: تجيبكم الأكاديمية خلال شهر. ولكم أيضًا أن تشتكوا إلى الجهة المختصة في بلدكم، أو إلى <ICO> في المملكة المتحدة. وتُحفظ الفواتير والمدفوعات 6 سنوات، كما يطلب قانون المحاسبة البريطاني. ويشرح نص «الخصوصية» البقية.

15. مسؤولية كل طرف
تقدّم الأكاديمية دروسها بعناية وكفاءة، كما يطلب القانون. فإن لم تفعل، فلكم أن تطلبوا إعادة الحصة أو تخفيض ثمنها.
ولا يُسأل أحد عن انقطاع الإنترنت أو الكهرباء عند الطرف الآخر، ولا عن حدث لم يكن في وسعه منعه.
وليس في هذا العقد ما يحدّ من الحقوق التي يعطيكم إياها القانون بصفتكم مستهلكين.

16. إذا تغيّر سعر أو تغيّر هذا العقد
يُكتب إليكم بأي سعر جديد أو إصدار جديد قبل {preavis_prix} على الأقل. ولا يمسّ أبدًا شهرًا مدفوعًا. وإن لم يناسبكم، توقّفتم قبل تاريخه دون رسوم.

17. الاعتراض على دفعة لدى المصرف
اكتبوا إلينا أولًا: طلب الاسترداد لدى الأكاديمية لا يكلّف شيئًا. وإذا اعترضتم على دفعة لدى مصرفكم، عُلّق دخول الطلاب المعنيين خلال الدراسة. وإذا حكم المصرف للأكاديمية، عاد الدخول. وإذا حكم لكم، أُعيدت إليكم الدفعة، وأُضيفت إلى حساب أسرتكم الرسوم التي يفرضها مزوّد الدفع على الأكاديمية.

18. عند الخلاف
اكتبوا إلينا أولًا. تجيبكم الأكاديمية كتابةً خلال {reponse}.
يخضع هذا العقد لقانون إنجلترا وويلز. وإن كنتم تعيشون في بلد آخر، فتبقى لكم حماية القواعد الإلزامية في بلدكم، ولكم أن تلجؤوا إلى محاكمه.

19. اللغات
هذا العقد موجود بالفرنسية والإنجليزية والعربية. والنسخة التي توقّعونها هي التي تُلزمكم. وإذا احتملت جملة معنيين، فالعبرة بالمعنى الأصلح لكم.

20. التوقيع والتحقّق
وقّعت الأكاديمية هذا النص أولًا، ويمثّلها <{signataire}>، {signataire_fonction}. وتوقّعون أنتم في التطبيق بكتابة اسمكم الكامل. ويسجّل الخادم التاريخ والساعة واللغة التي قرأتم بها وبصمة النص.
وتحمل كل نسخة مطبوعة رقمًا ورمز <QR>. ولأي شخص أن يجرّبهما على <rewayahacademy.com/ar/verifier>: تقول الصفحة هل أصدرت الأكاديمية هذه الوثيقة، وفي أي تاريخ، وهل ما زالت صالحة. ولا تُظهر بيانات التواصل الخاصة بكم ولا مبالغكم.

نموذج رسالة للعدول
«عدلت عن رأيي، وألغي تسجيلي. الاسم الأول للطالب: … تاريخ أول دفعة: … اسمي: … التاريخ: …»$texte$,
   $points$[{"titre": "الدفع شهرًا بشهر", "texte": "<{prix_enfant}> في الشهر للطفل، و<{prix_adulte}> للكبير. ولا يُسحب شيء تلقائيًّا."}, {"titre": "العدول خلال {retractation}", "texte": "بعد أول دفعة لكم أن تلغوا دون ذكر سبب. ونعيد إليكم ما دفعتموه، ناقصًا الحصص التي حضرها الطالب."}, {"titre": "تتوقّفون متى شئتم", "texte": "دون رسوم ودون سبب. وتستمر الدروس إلى نهاية الشهر المدفوع."}, {"titre": "الحصة التي يغيب عنها الطالب لا يُسترد ثمنها", "texte": "فمقعده محجوز في فصل ثابت. أما الحصة التي نلغيها نحن فتُنقل إلى تاريخ آخر، أو يُعاد ثمنها."}, {"titre": "الأطفال محميّون", "texte": "هوية المعلّمين معروفة، والحصص تُزار، ولا تواصل على انفراد. واليوم لا نسجّل الحصص."}, {"titre": "حقوقكم باقية", "texte": "ليس في هذا العقد ما يحدّ من الحقوق التي يعطيكم إياها قانون بلدكم."}]$points$),
  ('teacher_pay_conditions', 'fr', $texte$Ces conditions expliquent comment votre rémunération est calculée. Elles sont l'annexe 3 de votre contrat et complètent ses articles 8 à 12. Les nombres sont ceux du jour de la signature.

1. La règle
Vous êtes payé par élève et par heure de séance. Plus vos élèves sont nombreux et présents, plus la séance rapporte. Sans élève, il n'y a pas de rémunération.

2. Les taux
Enfant (6 à 17 ans) : le prix public est de {prix_enfant} par mois, hors taxes. Votre part est de {part_enfant}, soit {taux_enfant} par élève et par heure.
Adulte (18 ans et plus) : le prix public est de {prix_adulte} par mois, hors taxes. Votre part est de {part_adulte}, soit {taux_adulte} par élève et par heure.
Le taux est le prix public, multiplié par votre part, puis divisé par les heures d'un mois de {seances_mois} séances.
Si une famille a une remise, un prix réduit ou une bourse, votre taux ne change pas : c'est l'académie qui prend la différence sur elle.

3. Des exemples
Une séance de {duree_enfant} avec {capacite_enfant} enfants présents : {ex_enfant_plein}.
La même séance avec un absent dont le mois est payé : {ex_enfant_un_absent}.
Une séance de {duree_adulte} avec {capacite_adulte} adultes présents : {ex_adulte_plein}.
Ces exemples montrent le calcul. Ils ne promettent ni une classe, ni un nombre d'élèves.

4. Présent ou absent
Un élève est présent à partir de {presence_eleve} passées dans la salle. Il compte en entier.
En dessous, il est absent. Il compte pour {part_absent} si son mois est payé, et pour rien si son mois n'est pas payé ou si son accès est offert.
Si toute la classe est absente, la même règle vaut, à condition que vous soyez entré au plus tard {perte} après l'heure et resté au moins {classe_vide}.

5. Votre propre présence
À partir de {due_enfant} de présence dans une classe d'enfants et de {due_adulte} dans une classe d'adultes, toute la séance vous est payée. En dessous, vos minutes de présence sont payées.
Si un remplaçant donne une partie de la séance, elle est partagée selon les minutes de chacun. S'il la donne en entier, elle est à lui.

6. Le cours individuel
La direction fixe le prix mensuel de chaque cours individuel. Votre part est de {part_enfant} pour un enfant et de {part_adulte} pour un adulte. Elle est divisée par les heures prévues dans un mois. Vous pouvez demander ce taux avant d'accepter le cours. Toute la séance est payée à partir des trois quarts de sa durée.

7. Ce qui n'est pas payé
L'attente d'une classe ou d'un élève, une séance annulée avant de commencer, le mois de pause d'un élève, vos propres absences, et les fermetures de l'académie : {fermeture_ramadan} au plus à la fin du Ramadan et pour l'Aïd al-Fitr, {fermeture_aid} au plus autour de l'Aïd al-Adha.

8. Les autres sommes
La direction peut vous accorder une aide pour internet, une prime ou une mission. Elle écrit le montant dans « Mes revenus », et la somme est versée avec celle du mois. Rien de cela n'est promis.

9. Le versement
Le total d'un mois part au plus tard le {jour_paie} du mois suivant, sur le compte enregistré dans l'application. Ce compte peut être celui d'un proche, avec votre accord écrit dans l'application ; la direction le vérifie avant le premier versement. L'académie paie les frais d'envoi.
Tant qu'un point de fin de séance manque, le versement du mois attend. Il part dès que le point est fait.

10. Contester
Vous avez jusqu'à {contestation} après la fin du mois d'une séance pour contester sa rémunération, en une phrase. La direction relit les minutes mesurées, décide et écrit sa raison.

11. Quand les taux sont revus
La direction regarde les taux tous les six mois. Regarder ne veut pas dire augmenter. Un changement vous est écrit au moins {preavis_taux} avant, commence le premier jour d'un mois et ne touche jamais un mois déjà travaillé.

12. Vos impôts et vos cotisations
L'académie ne retient rien sur ces sommes. Vous déclarez vous-même ce que vous recevez, selon les règles de votre pays.$texte$,
   $points$[]$points$),
  ('teacher_conduct_code', 'ar', $texte$تحمي هذه القواعد الطلاب، وتحميك أنت أيضًا. وهي تكمّل عقدك، وهي الملحق 1 منه.

1. أين تعلّم
كل حصصك تكون في قاعة الأكاديمية، ولا تكون في مكان آخر أبدًا: لا في واتساب، ولا في زوم، ولا بالهاتف. تدخل بحسابك أنت. ولا تعير حسابك ولا كلمة سرّك لأحد، ولا يعلّم أحد مكانك.

2. في الموعد وحاضر
تلتزم بالموعد وتفتح القاعة قبل البداية. وتبقى مع طلابك حتى النهاية. ولا تقدّم درسين في وقت واحد، ولا تنشغل بأمر آخر أثناء الحصة.

3. لباسك ومكانك
أمام الكاميرا يكون لباسك لائقًا ويراعي أحكام الشرع. ويكون المكان هادئًا، والخلفية وراءك محايدة. ولا يظهر شخص آخر في الصورة ولا يكلّم الطلاب.

4. كلامك
أنتم أيضًا دعاة: فكن قدوة في قولك وفعلك، وصبورًا مع كل طالب. لا شتم، ولا سخرية، ولا تهديد. ولا تُصغّر طالبًا أمام زملائه أبدًا. والخطأ يُصحَّح برفق.

5. لا تواصل على انفراد
لا تتواصل أبدًا مع طالب أو مع أسرته على انفراد خارج التطبيق. ولا تطلب منهم أبدًا رقمًا أو عنوانًا أو صورة أو حسابًا في شبكة اجتماعية، ولا تعطهم ما يخصّك من ذلك. وإن كتبت إليك أسرة أو كتب إليك طالب في مكان آخر، فلا تُجب، وأخبر الإدارة.

6. لا مال ولا هدايا
لا تطلب من طالب أو أسرة مالًا ولا هدية ولا خدمة، ولا تقبل منهم ذلك. وفي أثناء الحصة لا تبيع شيئًا، ولا تجمع شيئًا، ولا تروّج لأحد.

7. لا صور ولا تسجيل
لا تصوّر حصة ولا تسجّلها ولا تلتقط لها صورًا، ولو لنفسك. ولا يجوز كذلك التقاط صورة للشاشة يظهر فيها طالب أو كلامه.

8. ما تعرفه عن الطالب
ترى الاسم الأول لطلابك، ولا ترى بيانات التواصل الخاصة بالأسر. وما تعرفه عن طالب يبقى داخل الأكاديمية: لا تنشره، ولا تُظهره لأسرة أخرى.

9. ما تعلّمه
القرآن وبرنامج الأكاديمية، ضمن الإطار الديني في الملحق 2. وليست الحصة مكانًا للسياسة، ولا للجدل، ولا للدعوة إلى الانضمام إلى تنظيم.

10. إذا أفضى إليك طفل بسرّ أو بدا في خطر
استمع إليه بهدوء. لا تَعِده بكتمان السر، ولا تُجرِ تحقيقًا بنفسك. وأبلغ في اليوم نفسه من التطبيق: «الإشارة إلى حاجة»، ثم «سلامة طفل». تقرؤه الإدارة أولًا.

11. الزيارات
قد يتابع شخص مكلّف بالمراقبة إحدى الحصص مباشرة، دون أن يخبرك بالوقت. ولأحد الوالدين كذلك أن يتابع حصة طفله بضع دقائق. وأنت تقبل هذه الزيارات: فهي تحمي الأطفال وتحميك.

12. إذا لم تُحترم قاعدة
تستمع إليك الإدارة قبل أن تقرّر، إلا عند الخطر. ولها بحسب خطورة الأمر أن تذكّرك بالقاعدة، أو أن تُسند فصلًا إلى معلّم آخر، أو أن توقف حصصك مؤقتًا، أو أن تنهي العقد (المادتان 22 و23). وإن رفضت هذه القواعد، فلا تستطيع الأكاديمية أن تُسند إليك طلابًا.$texte$,
   $points$[]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('family_service_contract', 'ar',
       '56a64f645fa72a244da9b71e60ca9b49' || 'fec0914656af95a328af6d2700af27f1',
       'a8a6ba349fae65c96e834dfc8054b6d0' || 'eff3dd661670a6e047e6f0a254a1ed6f'),
      ('teacher_pay_conditions', 'fr',
       '929587d7be167dd02552e0d07c235eb9' || '50792f58baa70d64539a91a143f8897a',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('teacher_conduct_code', 'ar',
       'ece1c40df8603b7fd871a974d6d6a419' || '7b4550d93f8200ff1deb8161073e5e6b',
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
