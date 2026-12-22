-- Les textes des contrats, version 2026-12-22 : contrat de l'enseignant, contrat de la famille, et les annexes nouvelles.
--
-- Fichier genere par tool/contrats/generer.py depuis docs/current/CONTRATS-1222/modeles/ : corriger la-bas.
-- Un nombre n'est jamais ecrit ici : les jetons entre accolades sont remplis par le serveur, depuis les reglages, au
-- moment ou la personne lit, puis figes dans l'exemplaire qu'elle signe.
-- Poser un texte ne demande rien a personne : il devient demande quand la direction le met en vigueur dans l'application.
-- Les textes deja signes ne sont pas touches. Aucun mot d'effacement.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrats : 20261225100000 doit etre installee avant, rien n''est installe';
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '2026-12-22') THEN
    RAISE EXCEPTION 'contrats : cette version est deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points) VALUES
  ('teacher_service_contract', '2026-12-22', 'fr', $texte$Ce contrat lie l'académie et un enseignant indépendant. Il est écrit pour être compris sans juriste. Les nombres qu'il contient sont ceux du jour de la signature : ils sont figés dans votre exemplaire.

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
   $points$[{"titre": "Vous êtes indépendant", "texte": "Vous choisissez les heures que vous proposez et vous pouvez dire non à une classe. Vos impôts, vos cotisations et votre droit de travailler dans votre pays restent à votre charge."}, {"titre": "Vous êtes payé par élève", "texte": "{part_enfant} du prix pour un enfant, soit {taux_enfant} par heure. {part_adulte} pour un adulte, soit {taux_adulte} par heure. Un élève absent compte pour {part_absent} si son mois est payé."}, {"titre": "Versement au plus tard le {jour_paie}", "texte": "Chaque mois, l'académie paie les frais d'envoi. Vous pouvez contester une séance jusqu'à {contestation} après la fin du mois."}, {"titre": "Aucun revenu promis", "texte": "Vous pouvez rester des mois sans classe, donc sans rémunération. Ne quittez pas une autre activité pour ce contrat."}, {"titre": "À l'heure à chaque séance", "texte": "Au bout de {perte} de retard, la séance est proposée à un autre enseignant, et elle lui est payée."}, {"titre": "Des visites sans prévenir du moment", "texte": "Une personne de l'académie peut suivre une séance en direct. Elle n'enregistre rien."}, {"titre": "Aucun contact privé", "texte": "Jamais de numéro, de message ou de rendez-vous avec un élève ou une famille hors de l'application. Aucune image, aucun enregistrement."}, {"titre": "Vous pouvez partir", "texte": "{preavis_fin} de préavis, des deux côtés. Tout ce qui est dû vous est versé."}]$points$::jsonb),
  ('teacher_service_contract', '2026-12-22', 'en', $texte$This contract binds the academy and an independent teacher. It is written to be understood without a lawyer. The figures in it are those of the day of signature: they are fixed in your copy.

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
   $points$[{"titre": "You are independent", "texte": "You choose the hours you offer and you may say no to a class. Your taxes, your social contributions and your right to work in your country remain your responsibility."}, {"titre": "You are paid per student", "texte": "{part_enfant} of the price for a child, that is {taux_enfant} per hour. {part_adulte} for an adult, that is {taux_adulte} per hour. An absent student counts for {part_absent} if their month is paid."}, {"titre": "Paid no later than day {jour_paie}", "texte": "Every month, the academy pays the sending fees. You may contest a session up to {contestation} after the end of the month."}, {"titre": "No income promised", "texte": "You may go months without a class, and so without pay. Do not give up another activity for this contract."}, {"titre": "On time for every session", "texte": "After {perte} of lateness, the session is offered to another teacher, who is then paid for it."}, {"titre": "Visits without telling you when", "texte": "A person from the academy may follow a session live. They record nothing."}, {"titre": "No private contact", "texte": "Never a number, a message or a meeting with a student or a family outside the app. No images, no recording."}, {"titre": "You may leave", "texte": "{preavis_fin} of notice, on both sides. Everything owed to you is paid."}]$points$::jsonb),
  ('teacher_service_contract', '2026-12-22', 'ar', $texte$يربط هذا العقد بين الأكاديمية ومعلّم مستقل. كُتب ليفهمه من ليس من أهل القانون. والأرقام الواردة فيه هي أرقام يوم التوقيع، وهي ثابتة في نسختك.

1. الطرفان
الأكاديمية: ⁨Rewayah Academy Ltd⁩، شركة مسجّلة في إنجلترا وويلز برقم 16624644، ومقرّها المسجّل: ⁨71-75 Shelton Street, Covent Garden, London WC2H 9JQ⁩، المملكة المتحدة. ويمثّلها ⁨{signataire}⁩، {signataire_fonction}.
المعلّم: ⁨{nom}⁩، رقم التسجيل ⁨{matricule}⁩. وبلد إقامته وسائر المعلومات التي اختار ذكرها مكتوبة في أعلى هذا العقد.
في هذا النص، «الأكاديمية» هي الشركة، و«أنت» هو المعلّم، و«الإدارة» هم من يديرون الأكاديمية.

2. عملك
تعلّم القرآن عبر الإنترنت، في قاعة الدرس داخل تطبيق الأكاديمية، لفصل كامل أو لطالب واحد في درس فردي. ومهامك هي:
- أن تقدّم حصص الفصول التي قبلتها، في أيامها وساعاتها المحدّدة؛
- أن تستمع إلى كل طالب وهو يقرأ ويتلو، وأن تصحّح له؛
- أن تتبع مراحل برنامج الأكاديمية وأهدافه ومواعيده؛
- أن تكتب ملخّص نهاية الحصة: ما درسه الفصل وأين توقّف؛
- أن تخبر الإدارة إذا أقلقك أمر يخصّ طالبًا أو حصة أو سلامة طفل.
أما طريقة الشرح فلك. ولا تدخل بقية العلوم الشرعية في هذا العمل.

3. صفتك: معلّم مستقل
أنت معلّم مستقل تقدّم خدمة. وهذا العقد ليس عقد عمل.
تختار الساعات التي تعرضها. ولك أن تعتذر عن فصل أو عن حصة بديلة، دون ذكر سبب ودون أي أثر عليك. ولك أن تعلّم في مكان آخر وأن تعمل مع غيرنا، ما دام لا يجتمع عليك درسان في الساعة نفسها.
تستعمل أدواتك أنت: حاسوبًا أو جهازًا لوحيًّا فيه كاميرا وميكروفون، واتصالًا جيدًا، ومكانًا هادئًا. وتوفّر لك الأكاديمية قاعة الدرس والبرنامج دون أن تدفع شيئًا.
تصرّح بضرائبك واشتراكاتك الاجتماعية في بلدك وتدفعها بنفسك. لا تقتطع الأكاديمية شيئًا ولا تدفع شيئًا نيابة عنك، ولا تقدّم إجازات مدفوعة ولا تأمينًا صحيًّا ولا تقاعدًا.
وقد ينظر قانون بعض البلدان إلى وضعك نظرة أخرى. فإن كان كذلك، فهذا العقد لا يُسقط عنك أي حق يعطيك إياه ذلك القانون.

4. حقك في مزاولة هذا العمل
قبل حصتك الأولى، تأكّد من أن لك الحق في مزاولة هذا العمل حيث تعيش: إقامة، أو رخصة، أو إذن، أو تسجيل بصفة مستقل. وهذا التأكّد عليك أنت، لأن القواعد تختلف من بلد إلى آخر. وإن تغيّر حقك هذا، فأخبر الإدارة.
تستطيع الأكاديمية أن تعطيك وثائق تصف نشاطك الفعلي (المادة 24). لكنها لا تكفل أي تأشيرة، ولا تَعِد بأي إقامة: القرار للجهات الرسمية وحدها.

5. المدة
يبدأ هذا العقد يوم توقّعه. ليس له تاريخ نهاية، ولا توجد فترة تجربة. ولكل طرف أن ينهيه وفق المادة 22.
ويحلّ هذا العقد محلّ الاتفاق الذي وقّعته أثناء ترشّحك. ويبقى ذلك الاتفاق في وثائقك كما وقّعته.

6. فصولك ومواعيدك
تُدخل في التطبيق الأيام والساعات التي تكون فيها متفرّغًا. ولا تُسند إليك الأكاديمية فصلًا إلا إذا ناسبك موعده.
يحتفظ الفصل بطلابه وأيامه وساعته كل أسبوع. فصل الأطفال (من 6 إلى 17 سنة) لا يتجاوز عدد طلابه {capacite_enfant}، ومدة حصته {duree_enfant}. وفصل الكبار لا يتجاوز عدد طلابه {capacite_adulte}، ومدة حصته {duree_adulte}. والاستراحة محسوبة ضمن المدة.
إذا قبلت فصلًا التزمت به. وقد تطلب منك الأكاديمية موعدًا آخر، ولك أن ترفض.
المواعيد محدّدة بتوقيت مكة المكرمة، وهو توقيت الأكاديمية، وتُعرض لك أيضًا بتوقيتك.

7. ما لا تَعِد به الأكاديمية
لا تَعِد الأكاديمية بعدد من الفصول، ولا بعدد من الطلاب، ولا بدخل. فالأمر متعلّق بالتسجيلات، وبلغة الطلاب وجنسهم ومواعيدهم. وقد تمرّ عليك شهور دون فصل، ولا يكون خلالها لأحد الطرفين شيء على الآخر.
وننصحك بألّا تترك أي نشاط آخر من أجل هذا العقد.

8. مكافأتك
مكافأتك تكون عن كل طالب وعن كل ساعة من الحصة:
- فصل الأطفال (من 6 إلى 17 سنة): {part_enfant} من السعر المعلن، أي ⁨{taux_enfant}⁩ عن كل طالب في الساعة؛
- فصل الكبار (18 سنة فما فوق): {part_adulte} من السعر المعلن، أي ⁨{taux_adulte}⁩ عن كل طالب في الساعة؛
- الدرس الفردي: {part_enfant} للطفل أو {part_adulte} للكبير، من السعر الشهري لذلك الدرس، مقسومًا على ساعاته.
في شهر عدد حصصه {seances_mois}، يعود إليك الطالب الذي يحضر كل الحصص بنحو ⁨{mois_enfant}⁩ إن كان طفلًا، ونحو ⁨{mois_adulte}⁩ إن كان كبيرًا. وهذا مثال للتوضيح، لا وعد.
والعملة هي {devise}. والتخفيضات التي تمنحها الأكاديمية للأسر لا تُنقص نصيبك أبدًا. ولا تدفع للأكاديمية شيئًا، لا للقبول، ولا للتدريب، ولا للتدريس.

9. كيف تُحسب الحصة
يُعدّ الطالب حاضرًا إذا قضى في القاعة {presence_eleve} على الأقل، فيُحسب كاملًا.
والطالب الغائب يُحسب بـ {part_absent} من نصيبك إذا كان شهره مدفوعًا. وإن لم يكن شهره مدفوعًا، فلا يُحسب.
لك مكافأة الحصة كاملة إذا حضرت {due_enfant} على الأقل في فصل أطفال، و{due_adulte} على الأقل في فصل كبار. وإن حضرت أقل من ذلك، فلك مكافأة الدقائق التي حضرتها. وفي الدرس الفردي تُحسب الحصة كاملة ابتداءً من ثلاثة أرباع مدتها.
وإن لم يأتِ أي طالب، حُسب الغائبون كما سبق، بشرط أن تكون قد دخلت خلال {perte} من الموعد، وأن تكون قد بقيت {classe_vide} على الأقل.
وإذا قدّم بديل جزءًا من الحصة، قُسمت المكافأة بحسب دقائق كل منكما. وإذا قدّمها كلها، فالمكافأة كلها له.
ولا مكافأة عن حصة أُلغيت قبل أن تبدأ، ولا عن أيام إغلاق الأكاديمية، ولا عن طالب في شهر توقّفه. وإذا أوقف حصةً عطلٌ من جهة الأكاديمية، قرّرت الإدارة ما تستحقه وكتبته على الحصة.
والقاعة هي التي تقيس الدقائق، ولا يصرّح بها أحد يدويًّا.

10. متى وكيف تصلك المكافأة
بعد كل حصة يحسب التطبيق ما استحققته، وتقرؤه في «دخلي»، حصةً حصة.
يُحوَّل إليك مجموع الشهر في موعد أقصاه اليوم {jour_paie} من الشهر التالي، عبر ⁨Wise⁩ أو بوسيلة أخرى مسموح بها في بلدك، إلى الحساب الذي سجّلته في التطبيق. وتتحمّل الأكاديمية رسوم التحويل. وقد يطبّق مصرفك رسومه الخاصة وسعر صرفه.
وما دام ملخّص نهاية حصةٍ ناقصًا، يبقى تحويل الشهر معلّقًا. ولا يضيع شيء: يُرسَل فور كتابة الملخّص. وللإدارة أن تحدّد حدًّا أدنى لتحويل مكافآت الحصص البديلة؛ وما كان دونه يبقى لك ويُضاف إلى الشهر التالي.
تُعدّ الأكاديمية كشف الشهر نيابة عنك، ويقوم هذا الكشف مقام الفاتورة. وإن كنت تفضّل أن ترسل فاتورتك بنفسك، فأخبر الإدارة.
وإذا تأخّر تحويل، أخبرتك الإدارة بالسبب وبموعد إرساله. ولا يضيع عليك أي مبلغ.

11. الاعتراض على حصة
لك أن تعترض على مكافأة حصة، بجملة واحدة، خلال {contestation} من نهاية شهر تلك الحصة. فتراجع الإدارة الدقائق التي قاستها القاعة، ثم تقرّر، وتكتب سببها تحت الحصة.
وإذا وصل بلاغ عن حصة، بقيت مكافأتها معلّقة إلى أن تقرّر الإدارة. ويُحوَّل باقي الشهر كالمعتاد.

12. إذا تغيّرت النسب
للإدارة أن تراجع النسب والمبالغ. وتكتب إليك بذلك قبل {preavis_taux} على الأقل. ويبدأ التغيير دائمًا في أول يوم من الشهر. أما الشهر الذي عملت فيه، فلا يتغيّر أبدًا.
وإن لم يناسبك الجديد، فلك أن تتوقّف قبل أن يبدأ. وعندها يبقى القديم ساريًا إلى آخر حصة لك.

13. الموعد والتأخر والبديل
في موعد الدرس يكون في القاعة معلّم. وتُفتح القاعة قبل الموعد بـ {ouverture}.
إن لم تكن قد دخلت، وصلك تذكير في الموعد، ثم تنبيه بعده بـ {avertissement}. وبعد {perte} تُعرض الحصة على معلّم آخر. فإن أخذها ودخل القاعة، فلن تقدّم أنت تلك الحصة. ويبقى الفصل لك.
وإذا غادرت القاعة أكثر من {sortie} أثناء الدرس، فقد يُستدعى بديل أيضًا.
وإن حلّ بديل مكانك مرة واحدة دون أن تخبر أحدًا، فلا شيء عليك. وبعد ذلك يصلك إنذار في كل مرة. وبعد {avertissements} خلال {fenetre}، للإدارة أن تُسند الفصل إلى معلّم آخر. ويبقى لك مكانك في الأكاديمية.

14. الغياب
لك أن تغيب. أخبرنا في التطبيق قبل {absence_preavis} على الأقل، مع تاريخ غيابك وتاريخ رجوعك. ولا تتجاوز مدة الغياب المعلن {absence_max}. وفي حال مرض أو أمر طارئ، أخبرنا متى استطعت.
يقدّم حصصك معلّم تحقّقت منه الأكاديمية، وتكون مكافأتها له. وعند رجوعك تستعيد فصلك. وإن لم ترجع في التاريخ الذي حدّدته، جاز أن يُسند الفصل إلى غيرك. ويبقى لك مكانك في الأكاديمية.
ولا ترسل أحدًا مكانك أبدًا. فلا يدخل الفصل إلا معلّم تحقّقت منه الأكاديمية: هذه قاعدة لحماية الأطفال.

15. الزيارات والجودة
قد يزور شخص من الأكاديمية إحدى حصصك دون أن يخبرك بالوقت. يرى الدرس ويسمعه، دون ميكروفون ولا كاميرا، ولا يسجّل شيئًا. وإذا كانت من تدرّس امرأة، فالزائر امرأة أيضًا. ولأحد الوالدين كذلك أن يتابع حصة طفله بضع دقائق دون أن يتكلّم. ويبقى تذكير بذلك ظاهرًا في القاعة.
لا يُستعمل تقرير الزيارة في حساب مكافأتك. وإن أدّى إلى قرار، أخبرتك الإدارة بالسبب. ولك أن تردّ كتابةً، وأن تطلب قراءة ما يخصّك.
ويقيس التطبيق دخولك وخروجك وجودة اتصالك. وتُستعمل هذه القياسات لحساب الحصص ولفهم الأعطال. والتفصيل في الملحق 4.

16. التسجيل
اليوم لا تسجّل الأكاديمية الحصص. وإن فعلت يومًا، فستسجّل الصوت فقط، ولن تسجّل الصورة أبدًا. وستخبرك قبل ذلك، وستُظهره القاعة أثناء الدرس. ويُمحى التسجيل بعد {conservation_son}، إلا إذا كان بلاغٌ ما زال قيد الدراسة.
أما أنت فلا تصوّر حصة، ولا تسجّلها، ولا تلتقط لها أي صورة. وهذه قاعدة لا استثناء فيها.

17. حماية الأطفال
بعض طلابك في السادسة من العمر. فالتزم بمدونة السلوك (الملحق 1). لا تطلب أبدًا من طالب أو من أسرته وسيلة للتواصل، ولا تتحدّث إليهم أبدًا خارج التطبيق.
وإذا أقلقتك سلامة طفل، فأبلغ في اليوم نفسه من التطبيق: «الإشارة إلى حاجة»، ثم «سلامة طفل».
وتصرّح بأنه لم يصدر في حقك قط حكم، ولا منع من العمل، بسبب أفعال ارتُكبت ضد طفل. وإن تغيّر ذلك، أخبرت الإدارة فورًا.

18. السرّية
ما تعرفه عن طالب أو أسرة أو معلّم آخر أو عن الأكاديمية يبقى سرًّا. لا تنشره ولا تحتفظ بنسخة منه. وتستمر هذه القاعدة بعد نهاية العقد.
ولا تمنعك هذه القاعدة أبدًا من إبلاغ جهة رسمية عن خطر أو عمل مخالف للقانون، ولا من إظهار هذا العقد لمستشار أو لجهة إدارية أو لمصرفك.

19. معلوماتك الشخصية
تستعمل الأكاديمية معلوماتك لإدارة هذا العقد، ولتحويل مكافأتك، ولحماية الطلاب، وللالتزام بالقانون. وهي تتبع القانون البريطاني لحماية البيانات (⁨UK GDPR⁩ و⁨Data Protection Act 2018⁩)، واللائحة الأوروبية لحماية البيانات حيث تنطبق.
وتعليم القرآن قد يكشف عن دينك، وهذه معلومة يحميها القانون حماية خاصة. لذلك نطلب موافقتك عليها على حدة عند التوقيع. ولك أن تسحبها متى شئت، وعندها لن تستطيع الأكاديمية أن تُسند إليك فصلًا.
وثيقة هويتك محفوظة على حدة، ولا تراها إلا الإدارة. ولا تُعرض أبدًا على الطلاب ولا على الأسر.
وقاعدة البيانات في أيرلندا. ويعمل بعض مزوّدي الخدمات التقنية في بلدان أخرى، بالضمانات التي يطلبها القانون.
ولك أن تطلب الاطلاع على معلوماتك أو تصحيحها أو محوها أو تقييد استعمالها: اكتب إلى ⁨{contact}⁩. تجيبك الأكاديمية خلال شهر. ولك أيضًا أن تشتكي إلى الجهة المختصة في بلدك، أو إلى ⁨ICO⁩ في المملكة المتحدة.
وتُحفظ التحويلات ومستنداتها 6 سنوات، كما يطلب قانون المحاسبة البريطاني. ويشرح نص «الخصوصية» في التطبيق بقية التفاصيل.

20. المواد واسمك وصورتك
برنامج الأكاديمية ووثائقها وتطبيقها ملك لها. تستعملها في حصصك في الأكاديمية، لا في مكان آخر.
والمادة التي أعددتها بنفسك تبقى لك. وإذا وضعتها في التطبيق، فأنت تسمح للأكاديمية بأن تستعملها مع طلابها مجانًا، حتى بعد نهاية العقد. ولك أن تطلب إزالة اسمك منها.
وترى أسر فصولك اسمك وصورتك. ولا تستعملهما الأكاديمية في دعايتها دون موافقتك المكتوبة.

21. الأسر
الأسر مسجّلة لدى الأكاديمية. فلا تتّفق معها على سعر، ولا تأخذ منها مالًا أبدًا.
وخلال هذا العقد، ولمدة {non_sollicitation} بعد نهايته، لا تعرض دروسًا مدفوعة خارج الأكاديمية على طالب أو أسرة عرفتهم عن طريقها. ولا تشمل هذه القاعدة أحدًا غيرهم: تبقى حرًّا في أن تعلّم من تشاء، حيث تشاء. وللإدارة أن توافق كتابةً على استثناء.

22. إنهاء العقد
لك أن تتوقّف متى شئت، دون ذكر سبب. أخبر الإدارة قبل {preavis_fin}، حتى تجد معلّمًا لطلابك.
وللأكاديمية أن تتوقّف أيضًا، قبل {preavis_fin}، مع إخبارك بالسبب.
وينتهي العقد فورًا عند الخطأ الجسيم: تعريض طفل للخطر، أو التواصل مع طالب أو أسرة على انفراد، أو تصوير حصة أو تسجيلها، أو الكذب في الهوية أو المسار، أو جعل شخص آخر يعلّم مكانك، أو طلب المال من أسرة، أو شتم طالب أو إهانته، أو التعليم بما يخالف الإطار الديني في الملحق 2.
ولك أيضًا أن تتوقّف فورًا إذا ارتكبت الأكاديمية خطأً جسيمًا في حقك، أو إذا بقي مبلغ مستحق لك دون تحويل بعد {reponse} من طلبك المكتوب.

23. التوقيف المؤقت للتحقّق
إذا تعلّق الأمر بسلامة طفل أو بخطأ جسيم، فللإدارة أن توقف حصصك مؤقتًا إلى أن تتحقّق. وتخبرك بالسبب، إلا إذا كان ذلك يعرّض أحدًا للخطر. ولك أن تردّ. وتقرّر الإدارة فور انتهاء التحقّق. وتبقى مكافأة الحصص التي قدّمتها مستحقة لك.

24. ما تتسلّمه
عند نهاية العقد تحوّل إليك الأكاديمية كل ما هو مستحق لك، في المواعيد المعتادة، ولا تحجز شيئًا على سبيل العقوبة. وأنت من جهتك تعيد وثائق الأكاديمية وما دوّنته عن الطلاب، أو تمحو ذلك.
ولك في أي وقت أن تطلب وثائق مؤرّخة يمكن التحقّق منها: شهادة تعاون مستقل، وكشف حصصك، وكشف التحويلات التي وصلتك. ولا تذكر هذه الوثائق إلا ما هو صحيح ومَقيس.

25. مسؤولية كل طرف
يُسأل كل طرف عن الضرر الذي يسبّبه خطؤه هو. ولا يُسأل أحد عن انقطاع الإنترنت أو الكهرباء، ولا عن حدث لم يكن في وسعه منعه.
وما قد يلزم أحد الطرفين تعويضًا للآخر لا يتجاوز مجموع ما حُوّل وما استُحق خلال آخر 12 شهرًا من هذا العقد. ولا يشمل هذا الحدّ مكافأتك، ولا الغش، ولا تعريض طفل للخطر، ولا الحالات التي يمنع فيها القانون أي حدّ.

26. تغيير هذا العقد
لا يُلزمك إصدار جديد إلا إذا وقّعته. وإن لم توقّعه، استمر هذا العقد إلى أن ينهيه أحد الطرفين وفق المادة 22.
وللإدارة أن تعدّل المُهل المذكورة في المواد 9 و13 و14. وتخبرك قبل ذلك، ولا تسري مهلة جديدة أبدًا على حصة سبق أن قُدّمت.

27. عند الخلاف
اكتب أولًا إلى الإدارة، في رسائل التطبيق أو على ⁨{contact}⁩. تجيبك كتابةً خلال {reponse}. ويمكنكما بعد ذلك أن تختارا معًا وسيطًا.
يخضع هذا العقد لقانون إنجلترا وويلز، ويمكن اللجوء إلى محاكمها. وتبقى لك الحماية الإلزامية التي يعطيك إياها قانون البلد الذي تعيش فيه وتعمل.

28. اللغات
هذا العقد موجود بالفرنسية والإنجليزية والعربية. توقّعه باللغة التي تُحسن قراءتها، وتُحفظ النسخة الفرنسية مع نسختك. وإذا تعارضت نسختان، فالمعتمد هو النص الفرنسي. وليس للأكاديمية أن تلومك على أنك اتّبعت بحسن نية النسخة التي وقّعتها.

29. الملاحق
هذه النصوص جزء من العقد. تقرؤها قبل التوقيع، ويمكنك طباعتها:
- الملحق 1: مدونة السلوك، الإصدار ⁨{version_conduite}⁩؛
- الملحق 2: الإطار الديني والتربوي، الإصدار ⁨{version_cadre}⁩؛
- الملحق 3: شروط المكافأة، الإصدار ⁨{version_remuneration}⁩؛
- الملحق 4: بيان الزيارات والقياسات والتسجيل، الإصدار ⁨{version_information}⁩.
وإذا خالف ملحقٌ العقدَ، فالعبرة بالعقد.

30. التوقيع والتحقّق
وقّعت الأكاديمية هذا النص أولًا، ويمثّلها ⁨{signataire}⁩، {signataire_fonction}. وتوقّع أنت في التطبيق بكتابة اسمك الكامل. ويسجّل الخادم التاريخ والساعة واللغة التي قرأت بها وبصمة النص.
وتحمل كل نسخة مطبوعة رقمًا ورمز ⁨QR⁩. ولأي شخص أن يجرّبهما على ⁨rewayahacademy.com/ar/verifier⁩: تقول الصفحة هل أصدرت الأكاديمية هذه الوثيقة، وفي أي تاريخ، وهل ما زالت صالحة. ولا تُظهر بيانات التواصل الخاصة بك ولا مبالغك.$texte$,
   $points$[{"titre": "أنت مستقل", "texte": "تختار الساعات التي تعرضها، ولك أن ترفض فصلًا. أما ضرائبك واشتراكاتك وحقك في العمل في بلدك، فمسؤوليتها عليك."}, {"titre": "مكافأتك عن كل طالب", "texte": "{part_enfant} من السعر عن الطفل، أي ⁨{taux_enfant}⁩ في الساعة. و{part_adulte} عن الكبير، أي ⁨{taux_adulte}⁩ في الساعة. والطالب الغائب يُحسب بـ {part_absent} إذا كان شهره مدفوعًا."}, {"titre": "التحويل في موعد أقصاه اليوم {jour_paie}", "texte": "كل شهر تتحمّل الأكاديمية رسوم التحويل. ولك أن تعترض على حصة خلال {contestation} من نهاية الشهر."}, {"titre": "لا وعد بدخل", "texte": "قد تمرّ عليك شهور دون فصل، أي دون مكافأة. فلا تترك نشاطًا آخر من أجل هذا العقد."}, {"titre": "في الموعد في كل حصة", "texte": "بعد {perte} من التأخر تُعرض الحصة على معلّم آخر، وتكون مكافأتها له."}, {"titre": "زيارات دون إخبارك بالوقت", "texte": "قد يتابع شخص من الأكاديمية حصة مباشرة. وهو لا يسجّل شيئًا."}, {"titre": "لا تواصل على انفراد", "texte": "لا رقم ولا رسالة ولا موعد مع طالب أو أسرة خارج التطبيق. ولا صور ولا تسجيل."}, {"titre": "لك أن تغادر", "texte": "بإشعار قبل {preavis_fin} من الطرفين. ويُحوَّل إليك كل ما تستحقه."}]$points$::jsonb),
  ('family_service_contract', '2026-12-22', 'fr', $texte$Ce contrat lie l'académie et la personne qui inscrit et qui paie : un parent, un tuteur, ou un élève adulte pour lui-même. Il est écrit pour être compris sans juriste. Les nombres qu'il contient sont ceux du jour de la signature.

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
Un parent peut observer la séance de son enfant : {visites_parent} au plus, de {visite_parent_duree} chacune, sans micro ni caméra. Il entend l'enseignant et les élèves qui parlent, donc aussi les vôtres.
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
   $points$[{"titre": "Vous payez mois par mois", "texte": "{prix_enfant} par mois pour un enfant, {prix_adulte} pour un adulte. Rien n'est prélevé automatiquement."}, {"titre": "{retractation} pour changer d'avis", "texte": "Après votre premier paiement, vous pouvez annuler sans raison. Nous vous rendons ce que vous avez payé, moins les séances déjà suivies."}, {"titre": "Vous arrêtez quand vous voulez", "texte": "Sans frais et sans raison. Les cours continuent jusqu'à la fin du mois payé."}, {"titre": "Une séance manquée par l'élève n'est pas remboursée", "texte": "Sa place est tenue dans une classe fixe. Une séance que nous annulons est reportée, ou son prix vous est rendu."}, {"titre": "Les enfants sont protégés", "texte": "L'identité des enseignants est vérifiée, des séances sont visitées, aucun contact privé n'est permis. Aujourd'hui, les séances ne sont pas enregistrées."}, {"titre": "Vos droits restent entiers", "texte": "Rien dans ce contrat ne limite les droits que la loi de votre pays vous donne."}]$points$::jsonb),
  ('family_service_contract', '2026-12-22', 'en', $texte$This contract binds the academy and the person who enrols and pays: a parent, a guardian, or an adult student for themselves. It is written to be understood without a lawyer. The figures in it are those of the day of signature.

1. The two parties
The academy: Rewayah Academy Ltd, a company registered in England and Wales under number 16624644. Its registered office is 71-75 Shelton Street, Covent Garden, London WC2H 9JQ, United Kingdom. It is represented by {signataire}, {signataire_fonction}. You can reach it in the app's messages or at {contact}.
You: {nom}, registration number {matricule}. The students you enrol are written at the top of this contract.

2. What the academy provides
Live online Qur'an lessons in the academy's app: reading, reciting, memorising, with the simple rules of tajwid.
A children's class (ages 6 to 17) has {seances_semaine} per week, of {duree_enfant}, and at most {capacite_enfant} students. An adult class (18 and over) has {seances_semaine} per week, of {duree_adulte}, and at most {capacite_adulte} students. The break is included. An individual course is given to a single student; its length, pace and price are written before you pay.
A class keeps the same days, the same time and the same teacher. If the teacher is absent or late, a substitute checked by the academy gives the session.
The academy follows a programme in stages. It does not promise a level by a date: this also depends on the student's work.

3. The student and the responsible adult
A child is enrolled by an adult who is responsible for them. By signing, you declare that this is your case. This adult decides, pays and gives accurate information.
No minor is placed in an adult class. A student who turns 18 moves to the adult plan; you are told beforehand.

4. Before the first lesson
You choose the days and the time, then you pay the first month within {premier_paiement}. The academy forms the class and appoints the teacher.
If no class starts, or if you withdraw your request before the first lesson, the first month is given back to you in full.

5. The price
Child: {prix_enfant} per month. Adult: {prix_adulte} per month. The currency is: {devise}. Today, no tax is added: the price shown is the price you pay. If a tax ever had to be added in your country, it would be shown before you pay. Your bank may apply its own exchange rate and fees.
Within one family, the second person enrolled has a discount of {remise_2}, and each further person a discount of {remise_3}. The management may grant a reduced price; it is then written in your space.
If the student starts during a month, you pay only for the sessions that remain.

6. Paying month by month
Each month is a separate purchase. Nothing is charged automatically: you pay yourself in the app, at most {mois_max} at a time, and the price of the month is shown before you pay.
The academy sends you reminders before the month starts. If the month is not paid, the student still attends during the first days. From day {jour_suspension} of the month at the earliest, access to sessions stops. The place is kept until day {jour_place}; after that, it may be given to another student. You may come back later, with no enrolment fee, to a class that has a place.
A month you have not paid and the student has not attended is not owed: tell the management, which cancels it.

7. Changing your mind within {retractation}
You have {retractation} to change your mind, without giving a reason. This period starts on the day after your first payment. Write to us in the app or at {contact}; a sample message is at the end of this contract.
The academy gives back what you paid, less the sessions already attended. One session is worth the price of the month divided by {seances_mois}. The money returns to the means of payment you used, no later than 14 days after your message.
When you sign, a separate question asks whether you want lessons to start without waiting for this period to end.

8. Stopping
You may stop whenever you want, without a reason and without a fee. Write to us in the app or at {contact}. Lessons go on until the end of the month already paid, then everything stops. The academy confirms the end in writing, and your space stays open so you can read the history again.
The academy may also stop, {preavis_fin} beforehand, telling you why. It then gives back what you paid for and the student did not attend. If someone puts a student or a teacher in danger, the contract ends at once.

9. Taking a break
A break lasts one full calendar month. Ask the management for it at least {pause_preavis} before the month starts. You may have up to {pause_max} of break in {pause_fenetre}. During the break, you do not pay and the place is kept.

10. Absences, cancelled sessions and closures
A session the student missed is not refunded: their place is held in a fixed class. They catch up on their own, with what the class covered.
A session cancelled by the academy or by the teacher is moved to another date. If it cannot be, the academy gives you back the price of that session.
The academy closes for at most {fermeture_ramadan} at the end of Ramadan and for Eid al-Fitr, and for at most {fermeture_aid} around Eid al-Adha. It announces the dates in advance.

11. What the student and the family respect
The student is present and on time, in a quiet place, with a device that has a camera and a microphone. Everyone speaks respectfully to the teacher and to the other students.
No one films, photographs or records a session. No one lends their account. You write to the teacher only in the app: they are not allowed to give you a private contact or to receive money.

12. Protecting children
The academy checks each teacher's identity before entrusting a class to them, and each teacher signs a code of conduct. Men teach boys and men, women teach girls and women. There is one exception: to save a session, a substitute of the other gender may give it that day.
If something worries you, write to us straight away. If a child is in immediate danger, call your country's emergency services first.

13. Visits and recording
A person from the academy may follow a session live, to protect students and follow the quality of lessons. They do not speak and they record nothing.
A parent may watch their child's session: at most {visites_parent}, of {visite_parent_duree} each, with no microphone or camera. They hear the teacher and the students who speak, and so also yours.
Today, the academy does not record sessions. If it ever wants to, it will tell you beforehand why, for how long and who may listen, and it will ask for your agreement.

14. Your information and the student's
The academy uses this information to give lessons, follow progress, invoice, protect students and obey the law. It follows British data protection law (UK GDPR and Data Protection Act 2018) and, where it applies, the European GDPR.
Taking Qur'an lessons may reveal a family's religion, which the law gives special protection. Your agreement is asked for separately, when you sign. You may withdraw it at any time; the academy will then no longer be able to give the lessons.
A child's information is never public, nor shown to other families. In a class, students see each other's first names.
You may ask to see, correct, erase or limit this information: the academy answers within one month. You may also complain to the authority in your country or, in the United Kingdom, to the ICO. Invoices and payments are kept for 6 years, as British accounting law requires. The "Privacy" text explains the rest.

15. What each side answers for
The academy gives its lessons with care and skill, as the law requires. If it does not, you may ask for the session to be given again or for its price to be reduced.
No one answers for an internet or power cut on the other side, or for an event they could not prevent.
Nothing in this contract limits the rights the law gives you as a consumer.

16. If a price or this contract changes
A new price or a new version is written to you at least {preavis_prix} beforehand. It never touches a month already paid. If it does not suit you, you stop before its date, without a fee.

17. Disputing a payment with your bank
Write to us first: a refund request to the academy costs nothing. If you dispute a payment with your bank, access is suspended for the students concerned while it is examined. If the bank rules for the academy, access returns. If it rules for you, the payment is given back to you, and the fees the payment provider charges the academy are added to your family's account.

18. If we disagree
Write to us first. The academy answers in writing within {reponse}.
This contract follows the law of England and Wales. If you live elsewhere, you keep the protection of your country's mandatory rules, and you may go to its courts.

19. Languages
This contract exists in French, English and Arabic. The version you sign is the one that binds you. If a sentence can be understood in two ways, the meaning most favourable to you is the one that counts.

20. Signatures and checking
The academy signed this text first, through {signataire}, {signataire_fonction}. You sign in the app by writing your full name. The server notes the date, the time, the language you read and the fingerprint of the text.
Each printed copy carries a code and a QR code. Anyone can try them at rewayahacademy.com/en/verifier: the page says whether the academy issued this paper, on what date, and whether it is still valid. It shows neither your contact details nor your amounts.

Sample message for changing your mind
"I have changed my mind and I cancel my enrolment. Student's first name: … Date of my first payment: … My name: … Date: …"$texte$,
   $points$[{"titre": "You pay month by month", "texte": "{prix_enfant} per month for a child, {prix_adulte} for an adult. Nothing is charged automatically."}, {"titre": "{retractation} to change your mind", "texte": "After your first payment, you may cancel without a reason. We give back what you paid, less the sessions already attended."}, {"titre": "You stop whenever you want", "texte": "Without a fee and without a reason. Lessons go on until the end of the month you paid for."}, {"titre": "A session the student misses is not refunded", "texte": "Their place is held in a fixed class. A session we cancel is moved to another date, or its price is given back to you."}, {"titre": "Children are protected", "texte": "Teachers' identity is checked, sessions are visited, no private contact is allowed. Today, sessions are not recorded."}, {"titre": "Your rights remain whole", "texte": "Nothing in this contract limits the rights the law of your country gives you."}]$points$::jsonb),
  ('family_service_contract', '2026-12-22', 'ar', $texte$يربط هذا العقد بين الأكاديمية ومن يسجّل ويدفع: أحد الوالدين، أو وليّ أمر، أو طالب بالغ عن نفسه. كُتب ليفهمه من ليس من أهل القانون. والأرقام الواردة فيه هي أرقام يوم التوقيع.

1. الطرفان
الأكاديمية: ⁨Rewayah Academy Ltd⁩، شركة مسجّلة في إنجلترا وويلز برقم 16624644، ومقرّها المسجّل: ⁨71-75 Shelton Street, Covent Garden, London WC2H 9JQ⁩، المملكة المتحدة. ويمثّلها ⁨{signataire}⁩، {signataire_fonction}. وتتواصلون معها في رسائل التطبيق أو على ⁨{contact}⁩.
أنتم: ⁨{nom}⁩، رقم التسجيل ⁨{matricule}⁩. وأسماء الطلاب الذين تسجّلونهم مكتوبة في أعلى هذا العقد.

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
الطفل: ⁨{prix_enfant}⁩ في الشهر. الكبير: ⁨{prix_adulte}⁩ في الشهر. والعملة هي {devise}. اليوم لا تُضاف أي ضريبة: السعر المعروض هو ما تدفعونه. وإن وجب يومًا أن تُضاف ضريبة في بلدكم، فستُعرض قبل أن تدفعوا. وقد يطبّق مصرفكم سعر صرفه ورسومه.
وفي الأسرة الواحدة، للمسجَّل الثاني تخفيض قدره {remise_2}، ولكل مسجَّل بعده تخفيض قدره {remise_3}. وللإدارة أن تمنح سعرًا مخفّضًا، ويُكتب عندئذ في حسابكم.
وإذا بدأ الطالب في أثناء الشهر، دفعتم ثمن الحصص الباقية فقط.

6. الدفع شهرًا بشهر
كل شهر عملية شراء مستقلة. لا يُسحب شيء تلقائيًّا: تدفعون بأنفسكم في التطبيق، {mois_max} على الأكثر في كل مرة، ويُعرض سعر الشهر قبل أن تدفعوا.
ترسل إليكم الأكاديمية تذكيرات قبل بداية الشهر. وإذا لم يُدفع الشهر، يواصل الطالب دروسه في الأيام الأولى. ويتوقّف الدخول إلى الحصص في اليوم {jour_suspension} من الشهر على أقرب تقدير. ويُحفظ المقعد حتى اليوم {jour_place}؛ وبعده يجوز أن يُعطى لطالب آخر. ولكم أن تعودوا لاحقًا، دون رسوم تسجيل، إلى فصل فيه مقعد.
والشهر الذي لم تدفعوه ولم يحضر فيه الطالب غير مستحق عليكم: أخبروا الإدارة، فتلغيه.

7. العدول خلال {retractation}
تدوم مهلة العدول {retractation}، ولا يلزمكم ذكر سبب. وتبدأ في اليوم التالي لأول دفعة. اكتبوا إلينا في التطبيق أو على ⁨{contact}⁩؛ وفي آخر هذا العقد نموذج رسالة.
تعيد إليكم الأكاديمية ما دفعتموه، ناقصًا الحصص التي حضرها الطالب. وثمن الحصة هو سعر الشهر مقسومًا على {seances_mois}. ويعود المال بوسيلة الدفع نفسها، في موعد أقصاه 14 يومًا من رسالتكم.
وعند التوقيع يُطرح عليكم سؤال على حدة: هل تريدون أن تبدأ الدروس دون انتظار نهاية هذه المدة؟

8. التوقّف
لكم أن تتوقّفوا متى شئتم، دون سبب ودون رسوم. اكتبوا إلينا في التطبيق أو على ⁨{contact}⁩. تستمر الدروس إلى نهاية الشهر المدفوع، ثم يتوقّف كل شيء. وتؤكّد لكم الأكاديمية التوقّف كتابةً، ويبقى حسابكم مفتوحًا لمراجعة السجل.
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
تستعمل الأكاديمية هذه المعلومات لتقديم الدروس، ومتابعة التقدّم، وإصدار الفواتير، وحماية الطلاب، والالتزام بالقانون. وهي تتبع القانون البريطاني لحماية البيانات (⁨UK GDPR⁩ و⁨Data Protection Act 2018⁩)، واللائحة الأوروبية لحماية البيانات حيث تنطبق.
وتعلّم القرآن قد يكشف عن دين الأسرة، وهذه معلومة يحميها القانون حماية خاصة. لذلك نطلب موافقتكم عليها على حدة عند التوقيع. ولكم أن تسحبوها متى شئتم، وعندها لن تستطيع الأكاديمية أن تقدّم الدروس.
ومعلومات الطفل لا تُنشر أبدًا، ولا تُعرض على أسر أخرى. وفي الفصل يرى الطلاب الأسماء الأولى لبعضهم.
ولكم أن تطلبوا الاطلاع على هذه المعلومات أو تصحيحها أو محوها أو تقييد استعمالها: تجيبكم الأكاديمية خلال شهر. ولكم أيضًا أن تشتكوا إلى الجهة المختصة في بلدكم، أو إلى ⁨ICO⁩ في المملكة المتحدة. وتُحفظ الفواتير والمدفوعات 6 سنوات، كما يطلب قانون المحاسبة البريطاني. ويشرح نص «الخصوصية» البقية.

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
وقّعت الأكاديمية هذا النص أولًا، ويمثّلها ⁨{signataire}⁩، {signataire_fonction}. وتوقّعون أنتم في التطبيق بكتابة اسمكم الكامل. ويسجّل الخادم التاريخ والساعة واللغة التي قرأتم بها وبصمة النص.
وتحمل كل نسخة مطبوعة رقمًا ورمز ⁨QR⁩. ولأي شخص أن يجرّبهما على ⁨rewayahacademy.com/ar/verifier⁩: تقول الصفحة هل أصدرت الأكاديمية هذه الوثيقة، وفي أي تاريخ، وهل ما زالت صالحة. ولا تُظهر بيانات التواصل الخاصة بكم ولا مبالغكم.

نموذج رسالة للعدول
«عدلت عن رأيي، وألغي تسجيلي. الاسم الأول للطالب: … تاريخ أول دفعة: … اسمي: … التاريخ: …»$texte$,
   $points$[{"titre": "الدفع شهرًا بشهر", "texte": "⁨{prix_enfant}⁩ في الشهر للطفل، و⁨{prix_adulte}⁩ للكبير. ولا يُسحب شيء تلقائيًّا."}, {"titre": "العدول خلال {retractation}", "texte": "بعد أول دفعة لكم أن تلغوا دون ذكر سبب. ونعيد إليكم ما دفعتموه، ناقصًا الحصص التي حضرها الطالب."}, {"titre": "تتوقّفون متى شئتم", "texte": "دون رسوم ودون سبب. وتستمر الدروس إلى نهاية الشهر المدفوع."}, {"titre": "الحصة التي يغيب عنها الطالب لا يُسترد ثمنها", "texte": "فمقعده محجوز في فصل ثابت. أما الحصة التي نلغيها نحن فتُنقل إلى تاريخ آخر، أو يُعاد ثمنها."}, {"titre": "الأطفال محميّون", "texte": "هوية المعلّمين معروفة، والحصص تُزار، ولا تواصل على انفراد. واليوم لا نسجّل الحصص."}, {"titre": "حقوقكم باقية", "texte": "ليس في هذا العقد ما يحدّ من الحقوق التي يعطيكم إياها قانون بلدكم."}]$points$::jsonb),
  ('teacher_conduct_code', '2026-12-22', 'fr', $texte$Ces règles protègent les élèves, et elles vous protègent aussi. Elles complètent votre contrat, dont elles sont l'annexe 1.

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
   $points$[]$points$::jsonb),
  ('teacher_conduct_code', '2026-12-22', 'en', $texte$These rules protect students, and they protect you too. They complete your contract, of which they are annex 1.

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
   $points$[]$points$::jsonb),
  ('teacher_conduct_code', '2026-12-22', 'ar', $texte$تحمي هذه القواعد الطلاب، وتحميك أنت أيضًا. وهي تكمّل عقدك، وهي الملحق 1 منه.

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
   $points$[]$points$::jsonb),
  ('teacher_pay_conditions', '2026-12-22', 'fr', $texte$Ces conditions expliquent comment votre rémunération est calculée. Elles sont l'annexe 3 de votre contrat et complètent ses articles 8 à 12. Les nombres sont ceux du jour de la signature.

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
   $points$[]$points$::jsonb),
  ('teacher_pay_conditions', '2026-12-22', 'en', $texte$These conditions explain how your pay is worked out. They are annex 3 of your contract and complete its articles 8 to 12. The figures are those of the day of signature.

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
   $points$[]$points$::jsonb),
  ('teacher_pay_conditions', '2026-12-22', 'ar', $texte$تشرح هذه الشروط كيف تُحسب مكافأتك. وهي الملحق 3 من عقدك، وتكمّل المواد من 8 إلى 12. والأرقام هي أرقام يوم التوقيع.

1. القاعدة
مكافأتك تكون عن كل طالب وعن كل ساعة من الحصة. كلما كثر طلابك وواظبوا على الحضور، زادت مكافأة الحصة. ومن لم يكن له طلاب، فلا مكافأة له.

2. النسب والمبالغ
الطفل (من 6 إلى 17 سنة): السعر المعلن ⁨{prix_enfant}⁩ في الشهر، دون الضرائب. ونصيبك {part_enfant}، أي ⁨{taux_enfant}⁩ عن كل طالب في الساعة.
الكبير (18 سنة فما فوق): السعر المعلن ⁨{prix_adulte}⁩ في الشهر، دون الضرائب. ونصيبك {part_adulte}، أي ⁨{taux_adulte}⁩ عن كل طالب في الساعة.
ويُحسب المبلغ هكذا: السعر المعلن مضروبًا في نصيبك، ثم مقسومًا على ساعات شهر عدد حصصه {seances_mois}.
وإذا كان لأسرة تخفيض أو سعر مخفّض أو منحة، فلا يتغيّر مبلغك: الأكاديمية هي التي تتحمّل الفرق.

3. أمثلة
حصة مدتها {duree_enfant}، حضرها {capacite_enfant} من الأطفال: ⁨{ex_enfant_plein}⁩.
الحصة نفسها، وغاب طفل واحد شهره مدفوع: ⁨{ex_enfant_un_absent}⁩.
حصة مدتها {duree_adulte}، حضرها {capacite_adulte} من الكبار: ⁨{ex_adulte_plein}⁩.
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
   $points$[]$points$::jsonb),
  ('recording_and_control_notice', '2026-12-22', 'fr', $texte$Cette information dit ce que l'académie voit, mesure et garde pendant vos séances, et quels sont vos droits. Elle est l'annexe 4 de votre contrat.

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
   $points$[]$points$::jsonb),
  ('recording_and_control_notice', '2026-12-22', 'en', $texte$This notice says what the academy sees, measures and keeps during your sessions, and what your rights are. It is annex 4 of your contract.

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
   $points$[]$points$::jsonb),
  ('recording_and_control_notice', '2026-12-22', 'ar', $texte$يوضّح هذا البيان ما تراه الأكاديمية وما تقيسه وما تحتفظ به أثناء حصصك، وما هي حقوقك. وهو الملحق 4 من عقدك.

1. لماذا
نحن نأتمن بالغين على أطفال عبر الإنترنت. فالزيارات والقياسات تخدم حماية الطلاب، ومتابعة جودة الدروس، وحساب الحصص، وفهم الأعطال، وحمايتك أنت إذا اشتكت أسرة بغير حق. ولا تُستعمل في غير ذلك. وسحب فصل أو إنهاء عقد يقرّره دائمًا إنسان، ولا تقرّره آلة أبدًا.

2. زيارات المراقبة
قد يدخل شخص من الأكاديمية، اعتمدته الإدارة، إحدى الحصص دون أن يخبرك بالوقت. يرى الشاشة المشتركة وصورتك وصورة الطلاب، ويسمع الصوت. وليس له ميكروفون ولا كاميرا ولا رسائل، ولا يسجّل شيئًا. وإذا كانت من تدرّس امرأة، فالزائر امرأة أيضًا.
وبعد الزيارة يكتب إلى الإدارة ما لاحظه في الدرس. ولا يُعاد كتابة هذا التقرير أبدًا. ولا يُعطى لك اسم الزائر، حماية له من الضغوط.

3. زيارات الوالدين
لأحد الوالدين أن يتابع حصة طفله: {visites_parent} على الأكثر في الحصة، ولا تزيد كل واحدة على {visite_parent_duree}. يسمع المعلّم والطلاب الذين يتكلّمون. ولا يستطيع أن يتكلّم ولا أن يكتب ولا أن يظهر على الشاشة. وتُنبّهك القاعة إلى ذلك.

4. ما يقيسه التطبيق
أثناء الحصة يسجّل التطبيق وقت دخولك وخروجك، ووقت دخول الطلاب وخروجهم، وجودة اتصالك: جيد، أو ضعيف، أو منقطع. ولا يحتفظ في ذلك بالصوت ولا بالصورة. وتُستعمل هذه القياسات لحساب الحصص، ولحساب مكافأتك، ولاستدعاء بديل إن لم تكن حاضرًا.

5. التسجيل
اليوم لا تسجّل الأكاديمية الحصص. وإن فعلت يومًا، فستخبرك قبل ذلك بالسبب وبالمدة وبمن يحق له الاستماع. وستسجّل الصوت فقط، ولن تسجّل الصورة أبدًا، وستُظهره القاعة أثناء الدرس. ويُمحى التسجيل بعد {conservation_son}، إلا إذا كان بلاغٌ ما زال قيد الدراسة. ولن يستمع إليه إلا المكلّفون بالجودة والحماية، ولسبب محدّد، وكل استماع يُدوَّن في سجل.

6. من يقرأ، وإلى متى
تقارير الزيارات تقرؤها الإدارة ومن كتبها. وتُحفظ 12 شهرًا، ولا تُحفظ أكثر من ذلك إلا إذا كان هناك ملف مفتوح.
وجودة اتصالك تقرؤها الإدارة، وتُمحى بعد 180 يومًا.
وأوقات دخولك وخروجك تقرؤها أنت والإدارة. وتُحفظ مع كشوفك، لأنها تثبت ما تستحقه.
ولا يُنشر شيء، ولا يُعرض على الأسر ولا على معلّمين آخرين.

7. حقوقك
لك أن تطلب قراءة ما يخصّك، وأن تصحَّح معلومة غير صحيحة، وأن تردّ على تقرير، وأن تطلب مراجعة قرار. اكتب إلى الإدارة في التطبيق أو على ⁨{contact}⁩: تجيبك خلال شهر. وتُحجب أسماء الطلاب واسم الزائر.
ولك أن تعترض على زيارة أو على تسجيل. فتدرس الإدارة طلبك وتجيبك كتابةً. ولأن هذه الإجراءات تحمي الأطفال، فقد تُبقي عليها؛ وعندها لا تستطيع أن تُسند إليك فصلًا.
ولك أيضًا أن تشتكي إلى جهة حماية البيانات في بلدك، أو إلى ⁨ICO⁩ في المملكة المتحدة.

8. الأساس القانوني
تستند الأكاديمية إلى مصلحتها المشروعة: حماية الأطفال ومتابعة جودة الدروس (المادة ⁨6(1)(f)⁩ من ⁨UK GDPR⁩). وهي لا تطلب «موافقتك» على الزيارات، لأنك لا تستطيع أن ترفضها بحرية. لكنها تخبرك بها قبل أن توقّع.$texte$,
   $points$[]$points$::jsonb);

INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES
  ('teacher_service_contract', '2026-12-22',
   (SELECT r.version FROM public.contract_required_versions r WHERE r.contract_kind = 'teacher_religious_framework')),
  ('family_service_contract', '2026-12-22', NULL);

DO $postflight$
DECLARE
  v_n integer;
BEGIN
  SELECT count(*) INTO v_n FROM private.contrats_modeles m WHERE m.version = '2026-12-22';
  IF v_n <> 15 THEN
    RAISE EXCEPTION 'contrats : % textes poses au lieu de 15', v_n;
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.en_vigueur_le IS NOT NULL) THEN
    RAISE EXCEPTION 'contrats : aucune version ne doit etre en vigueur a l''installation';
  END IF;
END
$postflight$;
