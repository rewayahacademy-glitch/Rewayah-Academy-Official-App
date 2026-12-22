-- Les textes des contrats, version 2026-12-23, morceau 2 sur 6.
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
               AND (m.sorte, m.langue) IN (('teacher_service_contract', 'fr'), ('teacher_pay_conditions', 'ar'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-23', v.langue,
       pg_catalog.replace(pg_catalog.replace(v.corps, '<', U&'\2068'), '>', U&'\2069'),
       pg_catalog.replace(pg_catalog.replace(v.points, '<', U&'\2068'), '>', U&'\2069')::jsonb
  FROM (VALUES
  ('teacher_service_contract', 'fr', $texte$Ce contrat lie l'académie et un enseignant indépendant. Il est écrit pour être compris sans juriste. Les nombres qu'il contient sont ceux du jour de la signature : ils sont figés dans votre exemplaire.

1. Les deux parties
L'académie : Rewayah Academy Ltd, société enregistrée en Angleterre et au pays de Galles sous le numéro 16624644. Son siège est au 71-75 Shelton Street, Covent Garden, London WC2H 9JQ, Royaume-Uni. Elle est représentée par {signataire}, {signataire_fonction}.
L'enseignant : {nom}, matricule {matricule}. Son pays de résidence et les autres informations qu'il a choisi de donner sont écrits en tête de ce contrat.
Dans ce texte, « l'académie » désigne la société, « vous » désigne l'enseignant, et « la direction » désigne les personnes qui dirigent l'académie.

2. Votre mission
Vous enseignez le Coran en ligne, dans la salle de classe de l'application de l'académie, à une classe ou à un seul élève dans un cours individuel. Vos tâches sont :
- donner les séances des classes que vous avez acceptées, aux jours et aux heures fixés ;
- faire lire, réciter et corriger chaque élève ;
- suivre les étapes, les objectifs et les dates du programme de l'académie ;
- remplir le point de fin de séance : ce que la classe a vu et où elle s'est arrêtée ;
- prévenir la direction quand un élève, une séance ou la sécurité d'un enfant pose problème.
La manière d'expliquer vous appartient. Les autres sciences islamiques ne font pas partie de cette mission.

3. Votre statut d'indépendant
Vous êtes un enseignant indépendant, prestataire de services. Ce contrat n'est pas un contrat de travail.
Vous choisissez les heures que vous proposez. Vous pouvez refuser une classe ou un remplacement, sans donner de raison et sans conséquence. Vous pouvez enseigner ailleurs et travailler pour d'autres, tant que deux cours ne tombent pas à la même heure.
Vous utilisez votre propre matériel : un ordinateur ou une tablette avec caméra et micro, une bonne connexion et un endroit calme. L'académie fournit la salle de classe et le programme, sans frais pour vous.
Vous déclarez et payez vous-même vos impôts et vos cotisations dans votre pays. L'académie ne retient rien et ne paie rien à votre place. Elle ne verse ni congés, ni assurance maladie, ni retraite.
La loi de certains pays peut voir votre situation autrement. Dans ce cas, ce contrat ne vous retire aucun droit que cette loi vous donne.

4. Votre droit de travailler
Avant votre première séance, vérifiez que vous avez le droit d'exercer cette activité là où vous vivez : titre de séjour, permis, autorisation ou inscription comme indépendant. Cette vérification vous revient, car les règles changent d'un pays à l'autre. Si votre droit change, vous prévenez la direction.
L'académie peut vous remettre des papiers qui décrivent votre activité réelle (article 24). Elle ne parraine pas de visa et ne promet aucun titre de séjour : seules les autorités décident.

5. La durée
Ce contrat commence le jour où vous le signez. Il n'a pas de date de fin et il n'y a pas de période d'essai. Chacun peut y mettre fin selon l'article 22.
Il remplace l'accord que vous avez signé pendant votre candidature. Cet ancien accord reste dans vos documents, tel que vous l'avez signé.

6. Vos classes et vos horaires
Vous indiquez dans l'application les jours et les heures où vous êtes libre. L'académie vous confie une classe seulement si son horaire vous convient.
Une classe garde ses élèves, ses jours et son heure chaque semaine. Une classe d'enfants (6 à 17 ans) compte au plus {capacite_enfant} élèves et ses séances durent {duree_enfant}. Une classe d'adultes compte au plus {capacite_adulte} élèves et ses séances durent {duree_adulte}. La pause est comprise.
Quand vous acceptez une classe, vous vous engagez à la tenir. L'académie peut vous demander un autre horaire ; vous pouvez dire non.
Les heures sont fixées à l'heure de La Mecque, qui est celle de l'académie, et affichées aussi à votre heure.

7. Ce que l'académie ne promet pas
L'académie ne promet ni un nombre de classes, ni un nombre d'élèves, ni un revenu. Cela dépend des inscriptions, de la langue, du genre et des horaires des élèves. Vous pouvez rester des mois sans classe. Pendant ce temps, personne ne doit rien à l'autre.
Nous vous conseillons de ne quitter aucune autre activité pour ce contrat.

8. Votre rémunération
Vous êtes payé par élève et par heure de séance :
- classe d'enfants (6 à 17 ans) : {part_enfant} du prix public, soit {taux_enfant} par élève et par heure ;
- classe d'adultes (18 ans et plus) : {part_adulte} du prix public, soit {taux_adulte} par élève et par heure ;
- cours individuel : {part_enfant} pour un enfant ou {part_adulte} pour un adulte, du prix mensuel de ce cours, ramené à l'heure.
Pour un mois de {seances_mois} séances, un élève présent à toutes les séances vous rapporte environ {mois_enfant} si c'est un enfant et {mois_adulte} si c'est un adulte. C'est un exemple, pas une promesse.
Les montants sont en {devise}. Les remises que l'académie accorde aux familles ne baissent jamais votre part. Vous ne payez rien à l'académie, ni pour entrer, ni pour être formé, ni pour enseigner.

9. Comment une séance est comptée
Un élève est présent à partir de {presence_eleve} passées dans la salle. Il compte alors en entier.
Un élève absent compte pour {part_absent} de votre part si son mois est payé. Si son mois n'est pas payé, il ne compte pas.
Vous êtes payé pour toute la séance à partir de {due_enfant} de présence dans une classe d'enfants et de {due_adulte} dans une classe d'adultes. En dessous, vous êtes payé pour les minutes où vous étiez là. Dans un cours individuel, toute la séance est payée à partir des trois quarts de sa durée.
Si aucun élève ne vient, les élèves absents comptent comme ci-dessus, à condition que vous soyez entré au plus tard {perte} après l'heure et que vous soyez resté au moins {classe_vide}.
Si un remplaçant donne une partie de la séance, la rémunération est partagée selon les minutes de chacun. S'il la donne en entier, elle lui revient en entier.
Une séance annulée avant de commencer, une fermeture de l'académie et le mois de pause d'un élève ne sont pas payés. Si une panne de l'académie arrête une séance, la direction décide de ce qui vous est dû et l'écrit sur la séance.
Les minutes sont mesurées par la salle, jamais déclarées à la main.

10. Quand et comment vous êtes payé
Après chaque séance, l'application calcule ce que vous avez gagné. Vous le lisez dans « Mes revenus », séance par séance.
Le total d'un mois vous est versé au plus tard le {jour_paie} du mois suivant, par Wise ou par un autre moyen autorisé dans votre pays, sur le compte que vous avez enregistré dans l'application. L'académie paie les frais d'envoi. Votre banque peut appliquer ses propres frais et son taux de change.
Tant qu'un point de fin de séance manque, le versement du mois attend. Rien n'est perdu : il part dès que le point est fait. La direction peut fixer un montant minimum pour verser les remplacements ; en dessous, la somme reste à vous et passe au mois suivant.
L'académie établit le relevé du mois à votre place, et ce relevé tient lieu de facture. Si vous préférez envoyer votre propre facture, dites-le à la direction.
Si un versement est en retard, la direction vous dit pourquoi et quand il partira. Vous ne perdez aucune somme.

11. Contester une séance
Vous pouvez contester la rémunération d'une séance, en une phrase, jusqu'à {contestation} après la fin du mois de cette séance. La direction relit les minutes mesurées par la salle, décide, et écrit sa raison sous la séance.
Si une séance est signalée, sa rémunération attend la décision de la direction. Le reste du mois est versé normalement.

12. Si les taux changent
La direction peut revoir les taux. Elle vous l'écrit au moins {preavis_taux} avant. Un nouveau taux commence toujours le premier jour d'un mois. Un mois déjà travaillé ne change jamais.
Si le nouveau taux ne vous convient pas, vous pouvez arrêter avant qu'il commence. Dans ce cas, l'ancien taux vaut jusqu'à votre dernière séance.

13. Ponctualité, retard et remplacement
À l'heure du cours, il y a un enseignant dans la salle. La salle ouvre {ouverture} avant.
Si vous n'êtes pas entré, vous recevez un rappel à l'heure, puis un avertissement {avertissement} après. Au bout de {perte}, la séance est proposée à un autre enseignant. S'il l'a prise et qu'il est entré, vous ne donnez pas cette séance. La classe reste la vôtre.
Si vous quittez la salle plus de {sortie} pendant un cours, un remplaçant peut aussi être appelé.
Être remplacé une première fois sans avoir prévenu n'a pas de suite. Ensuite, vous recevez un avertissement à chaque fois. Après {avertissements} en {fenetre}, la direction peut confier la classe à un autre enseignant. Vous gardez votre place à l'académie.

14. S'absenter
Vous pouvez vous absenter. Dites-le dans l'application au moins {absence_preavis} avant, avec votre date de départ et votre date de retour. Une absence annoncée dure au plus {absence_max}. En cas de maladie ou d'urgence, prévenez dès que vous le pouvez.
Un enseignant vérifié par l'académie donne vos séances, et il est payé pour elles. À votre retour, vous reprenez votre classe. Si vous ne revenez pas à la date annoncée, la classe peut être confiée à un autre. Vous gardez votre place à l'académie.
Vous n'envoyez jamais une autre personne à votre place. Seul un enseignant vérifié par l'académie entre dans une classe : c'est une règle de protection des enfants.

15. Les visites et la qualité
Une personne de l'académie peut visiter une séance sans vous prévenir du moment. Elle voit et entend le cours, sans micro ni caméra, et n'enregistre rien. Quand une enseignante donne le cours, la visite est faite par une femme. Un parent peut aussi observer quelques minutes la séance de son enfant, sans parler. Un rappel reste affiché dans la salle.
Un compte rendu de visite ne sert pas à calculer votre rémunération. S'il amène une décision, la direction vous dit pourquoi. Vous pouvez répondre par écrit et demander à lire ce qui vous concerne.
L'application mesure vos entrées, vos sorties et la qualité de votre connexion. Ces mesures servent à compter les séances et à comprendre une panne. Le détail est dans l'annexe 4.

16. L'enregistrement
Aujourd'hui, l'académie n'enregistre pas les séances. Si elle le fait un jour, elle enregistrera seulement le son, jamais l'image. Elle vous préviendra avant, et la salle l'affichera pendant le cours. Un enregistrement sera effacé après {conservation_son}, sauf si un signalement est en cours d'examen.
De votre côté, vous ne filmez pas, vous n'enregistrez pas et vous ne photographiez pas une séance. C'est une règle sans exception.

17. Protéger les enfants
Vos élèves ont parfois 6 ans. Vous suivez le code de conduite (annexe 1). Vous ne demandez jamais à un élève ou à sa famille un moyen de les joindre, et vous ne leur parlez jamais hors de l'application.
Si la sécurité d'un enfant vous inquiète, signalez-le le jour même dans l'application : « Signaler un besoin », puis « Sécurité d'un enfant ».
Vous déclarez que vous n'avez jamais été condamné, ni interdit d'exercer, pour des faits commis contre un enfant. Si cela change, vous le dites tout de suite à la direction.

18. La confidentialité
Ce que vous apprenez sur un élève, une famille, un autre enseignant ou l'académie reste privé. Vous ne le publiez pas et vous n'en gardez pas de copie. Cette règle continue après la fin du contrat.
Elle ne vous empêche jamais de signaler un danger ou un acte illégal à une autorité, ni de montrer ce contrat à un conseiller, à une administration ou à votre banque.

19. Vos informations personnelles
L'académie utilise vos informations pour gérer ce contrat, vous payer, protéger les élèves et respecter la loi. Elle suit la loi britannique sur la protection des données (UK GDPR et Data Protection Act 2018) et, quand il s'applique, le RGPD européen.
Enseigner le Coran peut révéler votre religion, une information que la loi protège spécialement. Votre accord vous est demandé à part, au moment de signer. Vous pouvez le retirer à tout moment ; l'académie ne pourra alors plus vous confier de classe.
Votre pièce d'identité est gardée à part, et seule la direction la voit. Elle n'est jamais montrée aux élèves ni aux familles.
La base de données est en Irlande. Certains prestataires techniques travaillent dans d'autres pays, avec les protections que la loi demande.
Vous pouvez demander à voir, corriger, effacer ou limiter vos informations : écrivez à {contact}. L'académie répond sous un mois. Vous pouvez aussi vous plaindre à l'autorité de votre pays ou, au Royaume-Uni, à l'ICO.
Les versements et leurs justificatifs sont gardés 6 ans, comme le demande la loi comptable britannique. Le texte « Confidentialité » de l'application explique le reste.

20. Les supports, votre nom et votre image
Le programme, les documents et l'application de l'académie lui appartiennent. Vous les utilisez pour vos séances à l'académie, pas ailleurs.
Un support que vous avez créé reste à vous. Si vous le déposez dans l'application, vous permettez à l'académie de l'utiliser gratuitement avec ses élèves, même après la fin du contrat. Vous pouvez demander qu'on en retire votre nom.
Les familles de vos classes voient votre nom et votre photo. L'académie ne s'en sert pas pour sa publicité sans votre accord écrit.

21. Les familles
Les familles sont inscrites à l'académie. Vous ne fixez pas de prix avec elles et vous ne recevez jamais d'argent d'elles.
Pendant ce contrat et {non_sollicitation} après sa fin, vous ne proposez pas de cours payants, en dehors de l'académie, à un élève ou à une famille que vous avez connus par elle. Cette règle ne vise personne d'autre : vous restez libre d'enseigner à qui vous voulez, où vous voulez. La direction peut accepter une exception par écrit.

22. Mettre fin au contrat
Vous pouvez arrêter quand vous voulez, sans donner de raison. Dites-le à la direction {preavis_fin} avant, le temps de trouver un enseignant pour vos élèves.
L'académie peut arrêter aussi, {preavis_fin} avant, en vous disant pourquoi.
L'arrêt est immédiat en cas de faute grave : mettre un enfant en danger, contacter un élève ou une famille en privé, filmer ou enregistrer une séance, mentir sur son identité ou son parcours, laisser une autre personne enseigner à sa place, demander de l'argent à une famille, insulter ou humilier un élève, enseigner contre le cadre religieux de l'annexe 2.
Vous pouvez aussi arrêter tout de suite si l'académie commet une faute grave envers vous, ou si une somme due n'est toujours pas versée {reponse} après votre demande écrite.

23. Suspendre pour vérifier
Si la sécurité d'un enfant ou une faute grave est en cause, la direction peut suspendre vos séances le temps de vérifier. Elle vous dit pourquoi, sauf si cela met quelqu'un en danger. Vous pouvez répondre. Elle décide dès que les vérifications sont finies. Les séances déjà données restent dues.

24. Ce que vous recevez
À la fin du contrat, l'académie vous verse tout ce qui est dû, aux dates habituelles. Elle ne retient rien comme punition. De votre côté, vous rendez ou effacez les documents de l'académie et ce que vous avez noté sur les élèves.
À tout moment, vous pouvez demander des papiers datés et vérifiables : une attestation de collaboration indépendante, le relevé de vos séances et le relevé de vos versements. Ils disent seulement ce qui est vrai et mesuré.

25. Ce dont chacun répond
Chacun répond des dommages causés par sa propre faute. Personne ne répond d'une coupure d'internet ou d'électricité, ni d'un événement qu'il ne pouvait pas empêcher.
Ce que chacun peut devoir à l'autre en réparation ne dépasse pas le total versé et dû sur les 12 derniers mois de ce contrat. Cette limite ne touche ni votre rémunération, ni une fraude, ni un enfant mis en danger, ni les cas où la loi interdit toute limite.

26. Changer ce contrat
Une nouvelle version vous lie seulement si vous la signez. Si vous ne la signez pas, celle-ci continue, jusqu'à ce que l'un des deux y mette fin selon l'article 22.
La direction peut ajuster les délais des articles 9, 13 et 14. Elle vous prévient avant, et un nouveau délai ne vaut jamais pour une séance déjà donnée.

27. En cas de désaccord
Écrivez d'abord à la direction, dans les messages de l'application ou à {contact}. Elle répond par écrit sous {reponse}. Vous pouvez ensuite choisir ensemble un médiateur.
Ce contrat suit le droit d'Angleterre et du pays de Galles, dont les tribunaux peuvent être saisis. Vous gardez les protections obligatoires que donne la loi du pays où vous vivez et travaillez.

28. Les langues
Ce contrat existe en français, en anglais et en arabe. Vous le signez dans la langue que vous lisez le mieux, et l'exemplaire français est gardé avec le vôtre. Si deux versions se contredisent, la version française fait foi. L'académie ne peut pas vous reprocher d'avoir suivi de bonne foi la version que vous avez signée.

29. Les annexes
Ces textes font partie du contrat. Vous les lisez avant de signer et vous pouvez les imprimer :
- annexe 1 : le code de conduite, version {version_conduite} ;
- annexe 2 : le cadre religieux et pédagogique, version {version_cadre} ;
- annexe 3 : les conditions de rémunération, version {version_remuneration} ;
- annexe 4 : l'information sur les visites, les mesures et l'enregistrement, version {version_information}.
Si une annexe contredit le contrat, le contrat l'emporte.

30. Signatures et vérification
L'académie a signé ce texte la première, par {signataire}, {signataire_fonction}. Vous signez dans l'application en écrivant votre nom complet. Le serveur note la date, l'heure, la langue lue et l'empreinte du texte.
Chaque exemplaire imprimé porte un code et un QR. Toute personne peut les essayer sur rewayahacademy.com/fr/verifier : la page dit si l'académie a délivré ce papier, à quelle date, et s'il est toujours valable. Elle ne montre ni vos coordonnées, ni vos montants.$texte$,
   $points$[{"titre": "Vous êtes indépendant", "texte": "Vous choisissez les heures que vous proposez et vous pouvez dire non à une classe. Vos impôts, vos cotisations et votre droit de travailler dans votre pays restent à votre charge."}, {"titre": "Vous êtes payé par élève", "texte": "{part_enfant} du prix pour un enfant, soit {taux_enfant} par heure. {part_adulte} pour un adulte, soit {taux_adulte} par heure. Un élève absent compte pour {part_absent} si son mois est payé."}, {"titre": "Versement au plus tard le {jour_paie}", "texte": "Chaque mois, l'académie paie les frais d'envoi. Vous pouvez contester une séance jusqu'à {contestation} après la fin du mois."}, {"titre": "Aucun revenu promis", "texte": "Vous pouvez rester des mois sans classe, donc sans rémunération. Ne quittez pas une autre activité pour ce contrat."}, {"titre": "À l'heure à chaque séance", "texte": "Au bout de {perte} de retard, la séance est proposée à un autre enseignant, et elle lui est payée."}, {"titre": "Des visites sans prévenir du moment", "texte": "Une personne de l'académie peut suivre une séance en direct. Elle n'enregistre rien."}, {"titre": "Aucun contact privé", "texte": "Jamais de numéro, de message ou de rendez-vous avec un élève ou une famille hors de l'application. Aucune image, aucun enregistrement."}, {"titre": "Vous pouvez partir", "texte": "{preavis_fin} de préavis, des deux côtés. Tout ce qui est dû vous est versé."}]$points$),
  ('teacher_pay_conditions', 'ar', $texte$يبيّن هذا الملحق طريقة حساب مكافأة المعلم، وهو الملحق 3 من عقده ومتمّم للمواد من 8 إلى 12. والمبالغ والمدد الواردة فيه هي المعمول بها يوم التوقيع.

1. القاعدة
تُحسب المكافأة عن كل طالب وعن كل ساعة. فكلما زاد عدد الطلاب الحاضرين زادت مكافأة الحصة، ولا مكافأة عند عدم وجود طلاب.

2. النسب والمبالغ
الأطفال (من 6 سنوات إلى 17 سنة): السعر المعلن <{prix_enfant}> في الشهر قبل الضريبة، ونصيب المعلم منه {part_enfant}، أي <{taux_enfant}> عن الطالب الواحد في الساعة.
الكبار (18 سنة فأكثر): السعر المعلن <{prix_adulte}> في الشهر قبل الضريبة، ونصيب المعلم منه {part_adulte}، أي <{taux_adulte}> عن الطالب الواحد في الساعة.
وطريقة الحساب: يُضرب السعر المعلن في نصيب المعلم، ثم يُقسم الناتج على عدد ساعات شهر فيه {seances_mois} حصة.
وإذا حصلت أسرة على تخفيض أو سعر مخفّض أو منحة لم تتغيّر مكافأة المعلم، فالأكاديمية هي التي تتحمّل الفرق.

3. أمثلة
حصة مدتها {duree_enfant}، وعدد الأطفال الحاضرين {capacite_enfant}: <{ex_enfant_plein}>.
الحصة نفسها إذا غاب طفل واحد شهره مدفوع: <{ex_enfant_un_absent}>.
حصة مدتها {duree_adulte}، وعدد الحاضرين من الكبار {capacite_adulte}: <{ex_adulte_plein}>.
وهذه أمثلة لبيان طريقة الحساب، ولا يترتّب عليها ضمان لفصل ولا لعدد من الطلاب.

4. حضور الطالب وغيابه
يُعدّ الطالب حاضرًا إذا أمضى في القاعة {presence_eleve} على الأقل، وتُحتسب عنه المكافأة كاملة.
ومن قلّ حضوره عن ذلك عُدّ غائبًا، فيُحتسب عنه {part_absent} من نصيب المعلم إذا كان شهره مدفوعًا، ولا يُحتسب عنه شيء إذا لم يكن مدفوعًا أو كان الطالب معفى من الرسوم.
وتسري القاعدة نفسها إذا غاب الفصل كله، بشرط أن يكون المعلم قد دخل القاعة خلال {perte} من الموعد على الأكثر، وأن يكون قد مكث فيها {classe_vide} على الأقل.

5. حضور المعلم
يستحق المعلم مكافأة الحصة كاملة إذا حضر منها {due_enfant} على الأقل في فصول الأطفال، أو {due_adulte} على الأقل في فصول الكبار. فإن حضر أقل من ذلك استحق مكافأة الدقائق التي حضرها.
وإذا قدّم معلم بديل جزءًا من الحصة قُسمت المكافأة بحسب دقائق كل منهما، وإذا قدّمها كلها كانت له.

6. الدرس الفردي
تحدّد الإدارة السعر الشهري لكل درس فردي. ونصيب المعلم منه {part_enfant} إن كان الطالب طفلًا، أو {part_adulte} إن كان من الكبار، ويُقسم على الساعات المقرّرة في الشهر. وللمعلم أن يسأل عن المبلغ قبل قبول الدرس. ويستحق مكافأة الحصة كاملة إذا حضر ثلاثة أرباع مدتها على الأقل.

7. ما لا مكافأة عنه
لا مكافأة عن مدة انتظار فصل أو طالب، ولا عن حصة أُلغيت قبل بدايتها، ولا عن طالب في شهر توقّفه المؤقت، ولا عن غياب المعلم نفسه، ولا عن أيام إغلاق الأكاديمية، وهي لا تزيد على {fermeture_ramadan} في آخر رمضان وعيد الفطر، ولا على {fermeture_aid} حول عيد الأضحى.

8. مبالغ أخرى
للإدارة أن تمنح المعلم إعانة للإنترنت، أو مكافأة إضافية، أو أن تكلّفه بمهمة. ويظهر المبلغ في صفحة «دخلي»، ويُصرف مع مستحقات الشهر. ولا يُعدّ شيء من ذلك حقًّا مضمونًا.

9. الصرف
تُحوَّل مستحقات الشهر في موعد أقصاه اليوم {jour_paie} من الشهر التالي إلى الحساب المسجّل في التطبيق. ويجوز أن يكون الحساب لأحد أقارب المعلم بموافقة منه مكتوبة في التطبيق، وتتحقّق منه الإدارة قبل أول تحويل. وتتحمّل الأكاديمية رسوم الإرسال.
ولا تُصرف مستحقات الشهر إلا بعد اكتمال ملخّصات نهاية الحصص، فإذا كُتب الناقص منها صُرفت فورًا.

10. الاعتراض
للمعلم أن يعترض على مكافأة أي حصة بعبارة موجزة، خلال {contestation} من نهاية الشهر الذي قُدّمت فيه. وتراجع الإدارة الدقائق المسجّلة، ثم تقرّر وتدوّن سبب قرارها.

11. مراجعة النسب
تراجع الإدارة النسب كل ستة أشهر، ولا تعني المراجعة الزيادة بالضرورة. ويُبلَّغ المعلم بأي تعديل كتابةً قبل {preavis_taux} على الأقل، ويسري من أول يوم في الشهر، ولا يمسّ شهرًا سبق العمل فيه.

12. الضرائب والاشتراكات
لا تقتطع الأكاديمية من هذه المبالغ شيئًا، ويتولّى المعلم بنفسه الإقرار بما يتسلّمه وفق أنظمة بلده.$texte$,
   $points$[]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('teacher_service_contract', 'fr',
       '0b3866bd115f543e078000cfe3c52669' || 'cfaad9534a3c1d685323ef664796f19d',
       '11f08205cc59dbc0b813463f8f89c124' || '5c61b94bb4a765a58d567396dfd42088'),
      ('teacher_pay_conditions', 'ar',
       'aae2b7ccc29952dcdf4fdf2d85feb284' || 'fdafbb38d83258ee00f460b3bdc84d63',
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
