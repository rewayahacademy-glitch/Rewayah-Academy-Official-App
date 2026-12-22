-- Les textes des contrats, version 2026-12-22, morceau 5 sur 6.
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
               AND (m.sorte, m.langue) IN (('family_service_contract', 'fr'), ('family_service_contract', 'en'))) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '2026-12-22', v.langue,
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
   $points$[{"titre": "Vous payez mois par mois", "texte": "{prix_enfant} par mois pour un enfant, {prix_adulte} pour un adulte. Rien n'est prélevé automatiquement."}, {"titre": "{retractation} pour changer d'avis", "texte": "Après votre premier paiement, vous pouvez annuler sans raison. Nous vous rendons ce que vous avez payé, moins les séances déjà suivies."}, {"titre": "Vous arrêtez quand vous voulez", "texte": "Sans frais et sans raison. Les cours continuent jusqu'à la fin du mois payé."}, {"titre": "Une séance manquée par l'élève n'est pas remboursée", "texte": "Sa place est tenue dans une classe fixe. Une séance que nous annulons est reportée, ou son prix vous est rendu."}, {"titre": "Les enfants sont protégés", "texte": "L'identité des enseignants est vérifiée, des séances sont visitées, aucun contact privé n'est permis. Aujourd'hui, les séances ne sont pas enregistrées."}, {"titre": "Vos droits restent entiers", "texte": "Rien dans ce contrat ne limite les droits que la loi de votre pays vous donne."}]$points$),
  ('family_service_contract', 'en', $texte$This contract binds the academy and the person who enrols and pays: a parent, a guardian, or an adult student for themselves. It is written to be understood without a lawyer. The figures in it are those of the day of signature.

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
   $points$[{"titre": "You pay month by month", "texte": "{prix_enfant} per month for a child, {prix_adulte} for an adult. Nothing is charged automatically."}, {"titre": "{retractation} to change your mind", "texte": "After your first payment, you may cancel without a reason. We give back what you paid, less the sessions already attended."}, {"titre": "You stop whenever you want", "texte": "Without a fee and without a reason. Lessons go on until the end of the month you paid for."}, {"titre": "A session the student misses is not refunded", "texte": "Their place is held in a fixed class. A session we cancel is moved to another date, or its price is given back to you."}, {"titre": "Children are protected", "texte": "Teachers' identity is checked, sessions are visited, no private contact is allowed. Today, sessions are not recorded."}, {"titre": "Your rights remain whole", "texte": "Nothing in this contract limits the rights the law of your country gives you."}]$points$)
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
      ('family_service_contract', 'fr',
       'b547da58e499b2a6864f90330ec3dcc9' || '041fa97907f9e97b8b8247de0b31ca51',
       '3cc1e544f34aaeda02b37f740891d6a2' || 'daeeeff71736ce00817b3e50293aaa11'),
      ('family_service_contract', 'en',
       '40a81b014cbd2120d1019a4e34a6e0d0' || '6c11e470c0872d8a7fd0f79a73990303',
       'cac298d419ccf3f9f71fa8b2e832adbe' || '58e18475130271b1cfc83084bbe06a92')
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
