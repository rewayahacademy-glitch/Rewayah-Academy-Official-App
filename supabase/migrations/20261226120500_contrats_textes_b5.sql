-- Les textes des contrats, version 2026-12-23, morceau 5 sur 6.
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
               AND (m.sorte, m.langue) IN (('family_service_contract', 'fr'), ('teacher_conduct_code', 'ar'), ('teacher_pay_conditions', 'en'), ('teacher_pay_conditions', 'fr'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-23', v.langue,
       v.corps,
       v.points::jsonb
  FROM (VALUES
  ('family_service_contract', 'fr', $texte$Ce contrat lie l'académie et la personne qui inscrit et qui paie : un parent, un tuteur, ou un élève adulte pour lui-même. Il est écrit pour être compris sans juriste. Les nombres qu'il contient sont ceux du jour de la signature.

1. Les deux parties
L'académie : Rewayah Academy Ltd, société enregistrée en Angleterre et au pays de Galles sous le numéro 16624644. Son siège est au 71-75 Shelton Street, Covent Garden, London WC2H 9JQ, Royaume-Uni. Elle est représentée par {signataire}, {signataire_fonction}. On la joint dans les messages de l'application ou à {contact}.
Vous : {nom}, matricule {matricule}. Les élèves que vous inscrivez sont écrits en tête de ce contrat.

2. Ce que l'académie fournit
Des cours de Coran en ligne et en direct, dans l'application de l'académie : lire, réciter, mémoriser, avec les règles simples du tajwid.
Une classe d'enfants (6 à 17 ans) a {seances_semaine} par semaine, de {duree_enfant}, et {capacite_enfant} élèves au plus. Une classe d'adultes (18 ans et plus) a {seances_semaine} par semaine, de {duree_adulte}, et {capacite_adulte} élèves au plus. La pause est comprise. Un cours individuel se donne à un seul élève ; sa durée, son rythme et son prix sont écrits avant que vous payiez.
Une classe garde les mêmes jours, la même heure et le même enseignant. Si l'enseignant est absent ou en retard, un remplaçant vérifié par l'académie donne la séance.
L'académie suit un programme par étapes. Elle ne promet pas un niveau à une date : cela dépend aussi du travail de l'élève.

3. L'élève et l'adulte responsable
Un enfant est inscrit par un adulte qui en a la responsabilité. En signant, vous déclarez que c'est votre cas. Cet adulte décide, paie et donne des informations exactes.
Aucun mineur n'est placé dans une classe d'adultes. Un élève qui a 18 ans passe à la formule adulte ; vous êtes prévenu avant.

4. Avant le premier cours
Vous choisissez les jours et l'heure, puis vous payez le premier mois sous {premier_paiement}. L'académie forme la classe et désigne l'enseignant.
Si aucune classe ne commence, ou si vous retirez votre demande avant le premier cours, le premier mois vous est rendu en entier.

5. Le prix
Enfant : {prix_enfant} par mois. Adulte : {prix_adulte} par mois. La monnaie est : {devise}. Aujourd'hui, aucune taxe n'est ajoutée : le prix affiché est le prix que vous payez. Si une taxe devait s'ajouter dans votre pays, elle serait affichée avant que vous payiez. Votre banque peut appliquer son taux de change et ses frais.
Dans une même famille, le deuxième inscrit a une remise de {remise_2}, et chaque inscrit suivant une remise de {remise_3}. La direction peut accorder un prix réduit ; il est alors écrit dans votre espace.
Si l'élève commence en cours de mois, vous payez seulement les séances qui restent.

6. Payer mois par mois
Chaque mois est un achat à part. Rien n'est prélevé automatiquement : vous payez vous-même dans l'application, {mois_max} à la fois au plus, et le prix du mois est affiché avant que vous payiez.
L'académie vous envoie des rappels avant le début du mois. Si le mois n'est pas payé, l'élève suit encore ses cours les premiers jours. Au plus tôt le {jour_suspension} du mois, l'accès aux séances s'arrête. La place est gardée jusqu'au {jour_place} ; ensuite, elle peut être donnée à un autre élève. Vous pouvez revenir plus tard, sans frais d'inscription, dans une classe qui a une place.
Un mois que vous n'avez pas payé et que l'élève n'a pas suivi n'est pas dû : dites-le à la direction, qui l'annule.

7. Changer d'avis dans les {retractation}
Vous avez {retractation} pour changer d'avis, sans donner de raison. Ce délai commence le lendemain de votre premier paiement. Écrivez-nous dans l'application ou à {contact} ; un modèle de message est à la fin de ce contrat.
L'académie vous rend ce que vous avez payé, moins les séances déjà suivies. Une séance vaut le prix du mois divisé par {seances_mois}. L'argent revient sur le moyen de paiement utilisé, au plus tard 14 jours après votre message.
Au moment de signer, une question à part vous demande si vous voulez que les cours commencent sans attendre la fin de ce délai.

8. Arrêter
Vous pouvez arrêter quand vous voulez, sans raison et sans frais. Écrivez-nous dans l'application ou à {contact}. Les cours continuent jusqu'à la fin du mois déjà payé, puis tout s'arrête. L'académie vous confirme l'arrêt par écrit, et votre espace reste ouvert pour relire l'historique.
L'académie peut arrêter aussi, {preavis_fin} avant, en vous disant pourquoi. Elle vous rend alors ce que vous avez payé et que l'élève n'a pas suivi. Si une personne met un élève ou un enseignant en danger, l'arrêt est immédiat.

9. Faire une pause
Une pause dure un mois civil entier. Demandez-la à la direction au moins {pause_preavis} avant le début du mois. Vous pouvez avoir jusqu'à {pause_max} de pause sur {pause_fenetre}. Pendant la pause, vous ne payez pas et la place est gardée.

10. Absences, séances annulées et fermetures
Une séance que l'élève a manquée n'est pas remboursée : sa place est tenue dans une classe fixe. Il rattrape seul, avec ce que la classe a vu.
Une séance annulée par l'académie ou par l'enseignant est reportée à une autre date. Si elle ne peut pas l'être, l'académie vous rend le prix de cette séance.
L'académie ferme {fermeture_ramadan} au plus à la fin du Ramadan et pour l'Aïd al-Fitr, et {fermeture_aid} au plus autour de l'Aïd al-Adha. Elle annonce les dates à l'avance.

11. Ce que l'élève et sa famille respectent
L'élève est présent et à l'heure, dans un endroit calme, avec un appareil qui a une caméra et un micro. Chacun parle avec respect à l'enseignant et aux autres élèves.
Personne ne filme, ne photographie et n'enregistre une séance. Personne ne prête son compte. Vous écrivez à l'enseignant dans l'application seulement : il n'a pas le droit de vous donner un contact privé, ni de recevoir de l'argent.

12. La protection des enfants
L'académie vérifie l'identité de chaque enseignant avant de lui confier une classe, et chaque enseignant signe un code de conduite. Les hommes enseignent aux garçons et aux hommes, les femmes aux filles et aux femmes. Une seule exception : pour sauver une séance, un remplaçant de l'autre genre peut la donner ce jour-là.
Si quelque chose vous inquiète, écrivez-nous tout de suite. Si un enfant est en danger immédiat, appelez d'abord les secours de votre pays.

13. Les visites et l'enregistrement
Une personne de l'académie peut suivre une séance en direct, pour protéger les élèves et suivre la qualité des cours. Elle ne parle pas et n'enregistre rien.
Un parent peut observer la séance de son enfant : {visites_parent} au plus par séance, de {visite_parent_duree} chacune, sans micro ni caméra. Il entend l'enseignant et les élèves qui parlent, donc aussi les vôtres.
Aujourd'hui, l'académie n'enregistre pas les séances. Si elle veut le faire un jour, elle vous dira avant pourquoi, combien de temps et qui peut écouter, et elle vous demandera votre accord.

14. Vos informations et celles de l'élève
L'académie utilise ces informations pour donner les cours, suivre la progression, facturer, protéger les élèves et respecter la loi. Elle suit la loi britannique sur la protection des données (UK GDPR et Data Protection Act 2018) et, quand il s'applique, le RGPD européen.
Suivre des cours de Coran peut révéler la religion d'une famille, une information que la loi protège spécialement. Votre accord vous est demandé à part, au moment de signer. Vous pouvez le retirer à tout moment ; l'académie ne pourra alors plus donner les cours.
Les informations d'un enfant ne sont jamais publiques, ni montrées aux autres familles. Dans une classe, les élèves voient le prénom des autres.
Vous pouvez demander à voir, corriger, effacer ou limiter ces informations : l'académie répond sous un mois. Vous pouvez aussi vous plaindre à l'autorité de votre pays ou, au Royaume-Uni, à l'ICO. Les factures et les paiements sont gardés 6 ans, comme le demande la loi comptable britannique. Le texte « Confidentialité » explique le reste.

15. Ce dont chacun répond
L'académie donne ses cours avec soin et compétence, comme la loi le demande. Si ce n'est pas le cas, vous pouvez demander que la séance soit refaite ou que son prix soit réduit.
Personne ne répond d'une coupure d'internet ou d'électricité chez l'autre, ni d'un événement qu'il ne pouvait pas empêcher.
Rien dans ce contrat ne limite les droits que la loi vous donne comme consommateur.

16. Si un prix ou ce contrat change
Un nouveau prix ou une nouvelle version vous est écrit au moins {preavis_prix} avant. Il ne touche jamais un mois déjà payé. S'il ne vous convient pas, vous arrêtez avant sa date, sans frais.

17. Contester un paiement auprès de sa banque
Écrivez-nous d'abord : une demande de remboursement auprès de l'académie ne coûte rien. Si vous contestez un paiement auprès de votre banque, l'accès des élèves concernés est suspendu pendant l'examen. Si la banque donne raison à l'académie, l'accès revient. Si elle vous donne raison, le paiement vous est rendu, et les frais que le prestataire de paiement facture à l'académie sont ajoutés au compte de votre famille.

18. En cas de désaccord
Écrivez-nous d'abord. L'académie répond par écrit sous {reponse}.
Ce contrat suit le droit d'Angleterre et du pays de Galles. Si vous vivez ailleurs, vous gardez la protection des règles obligatoires de votre pays, et vous pouvez saisir ses tribunaux.

19. Les langues
Ce contrat existe en français, en anglais et en arabe. La version que vous signez est celle qui vous engage. Si une phrase peut se comprendre de deux façons, c'est le sens le plus favorable pour vous qui compte.

20. Signatures et vérification
L'académie a signé ce texte la première, par {signataire}, {signataire_fonction}. Vous signez dans l'application en écrivant votre nom complet. Le serveur note la date, l'heure, la langue lue et l'empreinte du texte.
Chaque exemplaire imprimé porte un code et un QR. Toute personne peut les essayer sur rewayahacademy.com/fr/verifier : la page dit si l'académie a délivré ce papier, à quelle date, et s'il est toujours valable. Elle ne montre ni vos coordonnées, ni vos montants.

Modèle de message pour changer d'avis
« Je change d'avis et j'annule mon inscription. Prénom de l'élève : … Date de mon premier paiement : … Mon nom : … Date : … »$texte$,
   $points$[{"titre": "Vous payez mois par mois", "texte": "{prix_enfant} par mois pour un enfant, {prix_adulte} pour un adulte. Rien n'est prélevé automatiquement."}, {"titre": "{retractation} pour changer d'avis", "texte": "Après votre premier paiement, vous pouvez annuler sans raison. Nous vous rendons ce que vous avez payé, moins les séances déjà suivies."}, {"titre": "Vous arrêtez quand vous voulez", "texte": "Sans frais et sans raison. Les cours continuent jusqu'à la fin du mois payé."}, {"titre": "Une séance manquée par l'élève n'est pas remboursée", "texte": "Sa place est tenue dans une classe fixe. Une séance que nous annulons est reportée, ou son prix vous est rendu."}, {"titre": "Les enfants sont protégés", "texte": "L'identité des enseignants est vérifiée, des séances sont visitées, aucun contact privé n'est permis. Aujourd'hui, les séances ne sont pas enregistrées."}, {"titre": "Vos droits restent entiers", "texte": "Rien dans ce contrat ne limite les droits que la loi de votre pays vous donne."}]$points$),
  ('teacher_conduct_code', 'ar', $texte$وُضعت هذه المدونة حمايةً للطلاب وللمعلم معًا، وهي الملحق 1 من عقد المعلم ومتمّمة له.

1. مكان التدريس
تُقدَّم الحصص كلها داخل قاعة الأكاديمية وحدها، فلا تُعقد على واتساب ولا على زووم ولا بالهاتف. ويدخل المعلم بحسابه الخاص، ولا يعير حسابه ولا كلمة مروره لأحد، ولا يدرّس أحد مكانه.

2. الانضباط
يحضر المعلم في الموعد، ويفتح القاعة قبل بداية الحصة، ويبقى مع طلابه حتى نهايتها. ولا يجمع بين درسين في وقت واحد، ولا ينشغل أثناء الحصة بغيرها.

3. المظهر والمكان
يظهر المعلم أمام الكاميرا بلباس لائق موافق لأحكام الشرع، في مكان هادئ وأمام خلفية محايدة. ولا يظهر معه في الصورة أحد، ولا يخاطب الطلاب غيره.

4. القول والمعاملة
المعلم داعية كذلك، فليكن قدوة في قوله وفعله، وليصبر على كل طالب. ولا يصدر عنه سبّ ولا سخرية ولا تهديد، ولا ينتقص من طالب أمام زملائه، ويصحّح الخطأ برفق.

5. لا تواصل خارج التطبيق
لا يتواصل المعلم مع طالب ولا مع أسرته خارج التطبيق، ولا يطلب منهم رقمًا ولا عنوانًا ولا صورة ولا حسابًا في وسائل التواصل الاجتماعي، ولا يعطيهم شيئًا من ذلك. وإذا راسله أحد منهم في مكان آخر، لم يردّ عليه وأبلغ الإدارة.

6. لا مال ولا هدايا
لا يطلب المعلم من الطلاب ولا من أسرهم مالًا ولا هدية ولا خدمة، ولا يقبل منهم شيئًا من ذلك. ولا يبيع أثناء الحصة شيئًا، ولا يجمع مالًا، ولا يروّج لأحد.

7. لا تصوير ولا تسجيل
يُمنع تصوير الحصة أو تسجيلها أو التقاط صور لها، ولو للاستعمال الشخصي. ويشمل المنع كل لقطة شاشة يظهر فيها طالب أو شيء مما كتبه.

8. خصوصية الطلاب
يظهر للمعلم الاسم الأول لطلابه، ولا تظهر له بيانات الاتصال بأسرهم. وما يعرفه عن طالب يبقى داخل الأكاديمية، فلا ينشره ولا يُطلع عليه أسرة أخرى.

9. محتوى الدروس
يقتصر الدرس على القرآن الكريم وبرنامج الأكاديمية، في حدود الإطار الديني المبيّن في الملحق 2. وليست الحصة موضعًا للسياسة، ولا للجدل، ولا للدعوة إلى الانضمام إلى أي تنظيم.

10. إذا أسرّ طفل إلى معلمه بأمر أو بدا في خطر
يستمع إليه المعلم بهدوء، ولا يَعِده بكتمان الأمر، ولا يتولّى التحقيق بنفسه. ويُبلغ في اليوم نفسه عن طريق التطبيق: «الإشارة إلى حاجة»، ثم «سلامة طفل». وتقدّم الإدارة هذا البلاغ على غيره.

11. الزيارات
قد يحضر مكلّف بالمتابعة إحدى الحصص مباشرةً من غير إشعار المعلم بالموعد، ولأحد الوالدين أن يحضر حصة طفله بضع دقائق. ويقبل المعلم هذه الزيارات، ففيها حماية للأطفال وحماية له.

12. عند مخالفة هذه القواعد
تستمع الإدارة إلى المعلم قبل أن تتخذ قرارها، إلا في حالة الخطر. ولها بحسب جسامة المخالفة أن تذكّره بالقاعدة، أو أن تُسند فصلًا إلى غيره، أو أن توقف حصصه مؤقتًا، أو أن تنهي العقد (المادتان 22 و23). ومن لم يقبل هذه القواعد تعذّر على الأكاديمية أن تُسند إليه طلابًا.$texte$,
   $points$[]$points$),
  ('teacher_pay_conditions', 'en', $texte$This annex explains how your fees are worked out. It is annex 3 to your agreement and should be read with clauses 8 to 12. The figures are those that apply on the day you sign.

1. The basic rule
You are paid for each student and for each hour taught. The more students attend, the more a session earns. No fee is due when there are no students.

2. Rates
Children (ages 6 to 17): the published price is {prix_enfant} a month, before tax. Your share is {part_enfant}, which is {taux_enfant} per student per hour.
Adults (ages 18 and over): the published price is {prix_adulte} a month, before tax. Your share is {part_adulte}, which is {taux_adulte} per student per hour.
To work out the rate, we multiply the published price by your share and divide the result by the number of hours in a month of {seances_mois} sessions.
If a family has a discount, a reduced price or a bursary, your rate stays the same. We absorb the difference.

3. Examples
A session of {duree_enfant} with {capacite_enfant} children present: {ex_enfant_plein}.
The same session with one child absent whose month has been paid for: {ex_enfant_un_absent}.
A session of {duree_adulte} with {capacite_adulte} adults present: {ex_adulte_plein}.
These examples show how fees are worked out. They do not guarantee a class or a number of students.

4. When students are present or absent
A student who spends at least {presence_eleve} in the classroom counts as present, and you are paid for them in full.
A student who spends less time than that counts as absent. They count for {part_absent} of your share if their month has been paid for, and for nothing if it has not or if they attend free of charge.
The same rule applies if the whole class is absent, provided you joined no later than {perte} after the start time and stayed for at least {classe_vide}.

5. Your own attendance
You are paid for the whole session if you are present for at least {due_enfant} of a children's class or {due_adulte} of an adult class. If you are there for less time, you are paid for the minutes you were present.
If another teacher covers part of a session, the fee is split according to the minutes each of you taught. If they cover all of it, the whole fee is theirs.

6. Private lessons
The management sets the monthly price of each private course. Your share is {part_enfant} for a child and {part_adulte} for an adult, divided by the number of hours planned for the month. You may ask for the rate before accepting. You are paid for the whole session once you have been present for three quarters of it.

7. What is not paid
No fee is due while you are waiting for a class or a student, for a session cancelled before it starts, for a student who has paused for the month, for your own time off, or while the academy is closed: up to {fermeture_ramadan} at the end of Ramadan and for Eid al-Fitr, and up to {fermeture_aid} around Eid al-Adha.

8. Other payments
The management may offer you an internet allowance, a bonus or a separate assignment. The amount appears under "My income" and is paid with that month's fees. None of this is guaranteed.

9. Payment
We pay each month's total by day {jour_paie} of the following month, to the account registered in the app. This may be a relative's account if you agree to it in writing in the app, and the management checks it before the first payment. We cover the transfer fee.
If an end-of-session check is missing, that month's payment is held and goes out as soon as you complete it.

10. Queries
You may query the fee for a session, in a sentence, up to {contestation} after the end of the month in which it took place. The management will check the recorded minutes, make a decision and give its reason.

11. Rate reviews
The management reviews the rates every six months. A review does not necessarily mean an increase. We will write to you at least {preavis_taux} before any change, which will start on the first day of a month and will never apply to a month you have already worked.

12. Tax and social security
We make no deductions from these payments. You are responsible for declaring what you receive under the rules of your own country.$texte$,
   $points$[]$points$),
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
   $points$[]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('family_service_contract', 'fr',
       '3c7e05682c1668bf908c1060f320863e' || 'd8c783afe598dd7af30671e6a5df4403',
       '3cc1e544f34aaeda02b37f740891d6a2' || 'daeeeff71736ce00817b3e50293aaa11'),
      ('teacher_conduct_code', 'ar',
       'ff69963d8764e4381149faa467c5bcdd' || 'e8a9eac6e357d09a904cc287593c117a',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('teacher_pay_conditions', 'en',
       'c20bf562ceaeb779311e88e8165c812c' || '53327eda0614d875d860bf323846613c',
       'e3b0c44298fc1c149afbf4c8996fb924' || '27ae41e4649b934ca495991b7852b855'),
      ('teacher_pay_conditions', 'fr',
       '929587d7be167dd02552e0d07c235eb9' || '50792f58baa70d64539a91a143f8897a',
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
