---
name: mots-rewayah
description: Le vocabulaire unique de Rewayah Academy pour tout texte visible (écrans, notifications, e-mails, pages publiques, documents pour les familles, enseignants ou administration). À lire avant d'écrire ou de modifier un texte i18n (assets/i18n), une fiche d'écran, un message d'erreur ou une page destinée à une personne. Évite qu'un agent invente des mots ou réintroduise un mot interdit.
---

# Les mots de Rewayah

On n'invente pas de langage. Une famille doit comprendre du premier coup, sans apprendre de vocabulaire. Les mots ci-dessous sont **décidés** : ne les change pas sans une décision datée du directeur dans `docs/current/`. Si un mot manque, prends le plus simple et le plus courant, puis ajoute-le ici dans le même commit.

Sources : les décisions du directeur (annexe 10 du dossier maître, spécification du 12/10, commentaires des 13 et 14/10), consolidées dans `docs/current/REGISTRE-RECONCILIATION-2026-10-14.md`. Pour le programme lui-même, lis aussi la compétence `programme-rewayah`.

## 1. Le ton

- **Ferme et bienveillant.** Rewayah vend la rigueur et l'assiduité. On ne promet pas de souplesse : jamais « ce n'est pas grave », « on vous trouvera un autre créneau », « vous serez remboursé de l'absence ».
- Phrases courtes, avec le bénéfice d'abord. Le vouvoiement pour les adultes et les tuteurs, le tutoiement pour l'enfant en Interface guidée.
- Ne dis jamais ce qui n'est pas vrai : pas de « Place réservée » avant que ce soit le cas, pas de « Cours enregistré » sans enregistrement réel, pas de « paiement confirmé » au retour d'une page de paiement.
- N'écris jamais « certifié », « garanti », « 100 % sécurisé » ou « gratuit » sans une preuve dans la politique publiée.
- À l'enfant, on ne parle jamais d'argent : « Tu ne peux pas rejoindre tes cours pour l'instant. Ton tuteur peut rouvrir l'entrée depuis son application. Tes livres restent ouverts. » (directeur, 01/01/2027)
- Pas de tiret long : utilise le tiret simple.
- **Messages WhatsApp de l'académie (directeur, 15/12/2026)** : l'ouverture est « Assalamou alaykum » : « Assalamou alaykum {prénom}, » en français, « Assalamu alaykum {prénom}, » en anglais, « السلام عليكم ورحمة الله وبركاته {prénom}، » en arabe ; jamais « Bonjour » ni « Hello ». Ils finissent par deux lignes : « #RA_STAFF » puis « Rewayah Academy ».
- **L'application est pour les deux genres (directeur, 01/11/2026).** Pour un enseignant, un élève, un tuteur ou un remplaçant dont on ne connaît pas le genre, on écrit le masculin générique : « l'enseignant est absent », « un remplaçant arrive », « votre enseignant ». Le féminin ne s'emploie que pour une personne précise dont le genre est connu, ou pour une classe de femmes ou de filles (« seule une enseignante peut la prendre »). Cela vaut d'abord pour les notifications, les alertes, les messages push et les courriels, les remplacements en premier. Un code interne comme `enseignante_absente` ne s'écrit jamais en clair à une personne, ni en prose dans une décision : on dit « enseignant absent ».
- **En arabe, une personne prise dans une liste mixte** (refus d'un geste d'entretien, par exemple) : « شخص مختار » (une personne choisie), jamais le pluriel masculin « أحد المختارين » (TEXTES-NEUTRES, 04/11/2026). « Fondateur » / « مؤسس » reste le mot décidé, au masculin générique tant que le serveur ne rend pas le genre de la personne.

## 2. Les mots de l'application

| On écrit | On n'écrit jamais |
|---|---|
| Classe | groupe (sauf dans le code) |
| l'académie, Rewayah Academy (pour désigner Rewayah ; directeur, 13/11/2026) | « l'école », « notre école », « une vraie école » pour parler de Rewayah. « École coranique » (en général), « école juridique » et l'école d'un enfant gardent leur sens |
| Interface guidée | mode enfant |
| Ajouter un profil élève | ajouter un enfant |
| Séance toujours en direct | cours en cours, temps négatif |
| Rejoindre | entrer, se connecter au cours |
| S’inscrire (bouton court de l’en-tête du site public, sous 1100 px ; « Commencer mon inscription » au-delà) | s’enregistrer, créer un compte |
| Sayyid, Sayyida (en salle) ; dans les messages WhatsApp de l'académie, titre de l'enseignant : le mot publié de l'application, par les clés i18n existantes sayyid / sayyida (Sayyid / Sayyida, « السيد / السيدة »), jamais écrit en dur (directeur, 15/12/2026) | Ustaz, Monsieur, Madame ; cheikh, « الشيخ », « الأستاذة » |
| Travail à préparer, Avant le prochain cours | devoirs, homework |
| la direction, l'administration | admin |
| Votre parent observe le cours (à l'enfant concerné seulement) | Ton tuteur regarde le cours |
| Accueil · Foyer · Historique · Compte (navigation du tuteur) | Disponibilités, Suivi, Réglages en onglet principal |
| Aujourd'hui · Apprendre · Suivi · Profil (élève adulte) | la navigation du tuteur recopiée |
| Apprendre : l'espace de tout l'apprentissage, pour l'élève adulte ET pour l'enfant, en trois onglets Bibliothèque · Programme · Mon livret (directeur, 12/11/2026 ; noms arbitrés le 12/11) | un onglet « Coran » (le Coran est un document de la Bibliothèque), « Apprendre » réservé à l'adulte |
| Mon livret (سجلّي) : l'onglet des résultats, bilans, attestations et rapports (12/11/2026) | Mes réussites, Mon dossier, Consécration |
| Pour aller plus loin (للتعمّق أكثر) : le second rayon de la Bibliothèque, sous « Documents des cours » (وثائق الدروس) ; aucun prix tant que la vente n'est pas ouverte (12/11/2026) | Autres documents, Lectures choisies, boutique, un mot d'argent |
| Les livres à venir, à la fin de « Pour aller plus loin » (mots du pilote, 24/12/2026, sur l'ordre du directeur) : « Enfants · Jeunes · Adultes · Familles » (« للأطفال · للناشئة · للكبار · للأسرة » ; « Children · Teens · Adults · Families ») ; un appui dit « Bientôt. Ces livres sont en préparation. » (« قريبًا. هذه الكتب قيد الإعداد. » ; « Coming soon. These books are being prepared. ») | un prix, une date, un cadenas, « payant », « acheter », « boutique », le titre d'un livre qui n'existe pas |
| Aujourd'hui · Classes · Messages, et le cercle Compte (enseignant ; décision du directeur du 09/11/2026, NAV-REFONTE : les disponibilités sortent de la barre, « Mes disponibilités » s'ouvre depuis Compte) | Journée · Créneaux · Profil (caduc depuis le 09/11/2026) |
| Côté candidat enseignant : « Votre candidature » · « Faisons connaissance » · « Bienvenue dans l'équipe » (directeur, 02/11/2026 ; noms internes de la direction inchangés : Salle d'examen · Salle de vérification et d'entretien · Salle des prêts à enseigner) | un nom de salle, « examen », « vérification », « interrogatoire » ou tout mot technique montré au candidat |
| Recharger (bouton de l'ouverture de l'application quand elle dépasse 20 s, lot du 29/10/2026) | Actualiser, Rafraîchir |
| Bibliothèque (le conteneur de tous les supports, onglet du tiroir de la salle compris ; directeur, 30/10/2026) ; document (une pièce ouverte ou affichée) ; Page (l'affichage sans notes) | Support, Supports |
| Le geste attendu, sur le badge d'une notification « À faire » (pilote, 02/11/2026) : Recharger · Prendre la séance · Répondre · Observer la classe · Traiter la contestation | « À lire » sur une ligne qui demande un geste ; deux signes (badge et « Non lue ») pour dire la même chose |
| Nos prix, en toute transparence (répartition du paiement en pourcentages, jamais en montants ; 30/10/2026) | grille de coûts, détail des charges |
| Messages (la page des conversations de chacun ; directeur, 31/10/2026, UX-001) | Messages métier, messages de l'académie quand « Messages » suffit |
| Séance reportée · Nouvelle date à venir (aux familles, à l'élève, à l'enseignant) ; Fixer la nouvelle date (geste de la direction) : une séance où aucun enseignant n'a rejoint la salle à T+30 (directeur, 03/11/2026, lot SNT) | rattrapage, séance rattrapée, cours de rattrapage offert, séance remboursée ; « rattraper » reste à l'élève seul (§3) |
| La nouvelle date d'une séance reportée (H18, 18/12/2026) : « Date proposée » (celle que l'application propose à l'enseignant) · « Confirmer cette date » · « Choisir une autre date » (gestes de l'enseignant) · « Choisir la nouvelle date » (direction) · « Séance reportée · Nouvelle date fixée » (aux familles et à l'élève, avec qui l'a fixée : l'enseignant ou la direction ; jamais l'application, directeur, 25/12/2026) | rattrapage, cours de rattrapage, séance rattrapée ; « reprogrammer », « replanifier » |
| La fiche publique d'un enseignant (H21, directeur, 18/12/2026, maquette B) : « Ma bio et ma fiche » (la ligne du profil de l'enseignant et le titre de sa page) · « Ma bio » (le texte d'accueil, à la première personne, que l'enseignant accepté modifie dans son profil ; écrit par l'académie tant qu'il ne l'a pas écrit) · « Voir ma fiche » · « Les riwayat que je récite » · « Qui je suis » · « Le Coran » · « Mes élèves » | biographie, CV, « à propos », « profil public » pour la fiche ; « certifié », « vérifié » pour ce que l'enseignant a déclaré |
| Entretien d'une candidature, côté direction (V2-a, 04/11/2026 ; règle des fondateurs : directeur, 03/11/2026) : Planifier l'entretien · Ajouter un participant · Retirer · Comptes rendus · Entrées et sorties de la salle · Fondateur (la coche de la direction, PR 216) · Exiger des fondateurs · Fondateurs au minimum · Heure de cet appareil (quand l'heure vient de l'appareil) | intervieweur, jury, examinateur, présences, logs ; un compte rendu ou un avis montré au candidat |
| Entretien, côté direction (décision du directeur, 04/11/2026) : « Consigner l'issue », avec les quatre issues « Entretien tenu » · « Entretien annulé » · « Le candidat était absent » · « Une personne qui menait l'entretien était absente » ; l'avis d'un compte rendu « Avis favorable » · « Avis réservé » · « Avis défavorable » (lus par la direction seulement) ; la personne qui mène l'entretien se dit par la périphrase « une personne qui menait (mène) l'entretien » | intervieweur, jury, examinateur ; une issue ou un avis montré au candidat |
| Présence pas encore connue (une présence que l'application n'a pas pu lire ; jamais une absence, invariant J3 ; TXT-1, 02/11/2026) | État inconnu |
| Traiter le signalement · Examiner · Transmettre · Clore ; « Message pour la famille » (ce que la direction écrit et transmet) ; « Note de l'enseignant » (lue par la direction seulement) ; en arabe, « Clore » se dit « إغلاق البلاغ », jamais « إغلاق » seul, qui est « Fermer » (D1-bis, 03/11/2026) | résumé famille, détails internes, clôturer, archiver |
| Paie de l'enseignant (lot FINANCE-ENSEIGNANT, 06/11/2026 ; paie par Wise, directeur 06/11) : « Mes coordonnées de versement » (ce que l'enseignant saisit) · « Versements reçus » (ce que la direction a noté) · « Préparer le fichier Wise du mois » · « Noter un versement fait » · « Coordonnées manquantes » ; la paie « est versée » | « salaire » (on dit la paie), « payout », « bénéficiaire » montré à l'enseignant |
| Point de fin de séance (la page de l'enseignant après la séance ; 13/11/2026, remplace le cahier) : « Vu comme prévu » (par défaut) · « On a vu moins » · « On a vu plus » · « A suivi » (marque par défaut de chaque présent) · « À renforcer » (le seul toucher pour les autres) · « Acquis » ou « À renforcer » pour l'élève tiré (le seul toucher obligatoire, sans défaut) · « Pas eu le temps de l'écouter » (la sortie honnête) · « Note (facultative) » | cahier de séance, compte rendu, rapport de séance, « Valider la séance », « Maîtrisé », un bouton « Acquis » pour les élèves autres que l'élève tiré (pour eux, on écrit « A suivi ») |
| Historique des séances (« الحصص السابقة » en arabe) : ce que le système écrit seul après chaque point de fin de séance (13/11/2026, mot proposé par l'architecte) | cahier, journal de classe ; « سجلّ » en arabe (« سجلّي » est « Mon livret ») |
| Ajouter un document à la Bibliothèque, côté direction (DEPOT-SIMPLE, 13/11/2026) : « Fichier ajouté » · « Vignette ajoutée » · « Enregistrer le document » · « Document enregistré. Il est visible dans la bibliothèque. » · « Rayon » (le choix entre « Documents des cours » et « Pour aller plus loin ») · « Lire dans l'application seulement » · « Téléchargement permis » · « L'académie a le droit de diffuser ce document » · « Plus de réglages » | « Fichier vérifié », « Passez aux droits », « empreinte », « intention », « Support de l'académie », « Autre support », « Autres », « Catégorie » pour le rayon |
| « Nouveau » (« جديد » en arabe) : le badge discret à côté du nom d'un point d'entrée (onglet, ligne, bouton d'accès) d'une fonctionnalité sortie depuis moins de 14 jours et pas encore ouverte ; lu « nouveau » au lecteur d'écran (NOUVEAUTES, directeur, 07/11/2026) | « Nouveauté ! », « New », un badge sur un contenu ou dans un parcours, un point de couleur sans mot |
| « Heure de La Mecque » (توقيت مكة المكرمة) : l'horloge de l'académie, qui ne change jamais ; tout cours y est fixé ; montrée **en second**, après l'heure de la personne (« 19:00 · 21:00 à La Mecque ») ; l'annonce d'un changement d'heure dit « votre cours du mercredi passe de 19:00 à 20:00 » et que le cours reste à la même heure à La Mecque (HORLOGE-ET-LIEU, arbitrage de l'architecte pédagogique, 12/11/2026) | heure universelle, heure de l'académie, heure du serveur, heure de la classe pour dire La Mecque |
| La pause d'une séance (directeur, 12/11/2026, PAUSE-SERVEUR) : « Pause pendant la séance » (section des règles de la direction) · « Pause des classes d'adultes » · « Pause des classes d'enfants » · « Rappel après un refus » · « Cours restant après la pause » ; la pause est « proposée » à l'enseignant, qui l'accepte ou la refuse ; « la pause est un droit » ; en arabe « استراحة » | « break », « récré », « pause gelée » ; « pause d'un mois » reste le seul sens du §3 pour l'abonnement |
| Côté famille, la page où l'on choisit une classe : « Choisir un créneau » (اختيار موعد, Choose a slot) ; l'invitation à y aller : « Des créneaux sont ouverts pour {prénom} : choisissez-en un. » (« توجد مواعيد مفتوحة … », « Slots are open … »), envoyée seulement si la page a un créneau pour cet élève, quel que soit le geste qui l'envoie (relance groupée de la page Élèves, invitation d'une demande d'avant la vitrine, de la file du quota) ; sinon rien ne part et la direction lit pourquoi (décision du pilote du 14/12/2026, à confirmer par le directeur) | « vitrine », « showcase », « الواجهة » montrés à une famille (mot de la direction seulement) ; « places libres » ou « places disponibles » pour un créneau en formation ou qui ouvre bientôt |
| La page de la semaine (LA-SEMAINE, maquettes approuvées le 02/01/2027) : « La semaine » pour la famille (« دروس الأسبوع », « The week ahead »), « Ma semaine » pour l'enseignant et l'adulte (« أسبوعي », « My week ») ; « Heure de chez vous, à Paris » ; l'heure de l'autre « 18 h à Paris », « 20 h chez Omar » ; « Libre de 22 h 15 à 23 h » ; « Changer mes heures libres » ; à la famille, « Absence annoncée » | planning, emploi du temps, calendrier, créneau, fuseau ou son nom technique |
| La présentation publique d'un enseignant, ouverte depuis « Nos enseignants » : la « fiche » (« Voir ma fiche ») ; le texte qu'il écrit lui-même, à la première personne : « Ma bio » ; la ligne de son profil qui y mène : « Ma bio et ma fiche » (H21, directeur 18/12/2026 : « tu permets à l'enseignant accepté de le modifier dans son profil, la bio ») | « Ce que les familles voient de vous », « profil public », « CV » montrés à l'enseignant ou à une famille |
| Signet (l'endroit gardé dans le Moushaf : « Poser un signet », « Retirer le signet », onglet « Signets » ; ruban sur la page ; en arabe « علامة », en anglais « bookmark » ; directeur, 23/12/2026) | marque-page |
| Le rang d'un inscrit dans sa famille, en toutes lettres : « deuxième inscrit », « troisième inscrit » ; « 1er » si un nombre est nécessaire (H24, 18/12/2026 : la lettre en exposant ne s'affiche pas dans les polices de l'application) | « 2ᵉ », « 3ᵉ », « 1ᵉʳ » et toute lettre en exposant |
| Réglages (الإعدادات, Settings), la page de la direction (02/01/2027) : « Partout » · « Comme partout » · « Pour cette classe seulement. » · « Revenir à 5 élèves, comme partout » ; une ligne est une phrase, sa valeur à droite | Règles, Fonctionnalités, paramètres, valeur par défaut, surcharge, plateforme |
| Le cours qui se tient, vu par la direction (01/01/2027) : « Cours en direct » (الدروس المباشرة, la carte) · « Rejoindre » · « Remplacer l'enseignant » · « Rendre le cours à {nom} » · « Je donne ce cours » · « Regarder sans être vu » ; « tient le cours » dit qui enseigne en ce moment ; son nom dans la salle : « Direction » (الإدارة, Management) | entrer en admin, superviseur, administrateur, prendre la main, mode discret |

## 3. Les mots du programme

| On écrit | On n'écrit jamais |
|---|---|
| les bases | Fondations, F1, F2… |
| étape, niveau | palier, module, cycle, unité |
| matière principale, matière secondaire | essentiel, en plus, fil |
| à finir avant le… (date limite) | deadline, échéance académique |
| séance de consolidation | révision groupée, récap |
| les sourates courtes, d'Al-Masad (111) à Az-Zalzalah (99) (avec Al-Fatiha, An-Nâs, Al-Falaq et Al-Ikhlâs : les 17 sourates des bases) | petit Coran |
| examen de fin des bases | porte d'Az-Zalzalah, gate, G0 |
| lire tout le Coran · mémoriser le Coran | Tilawah, Hifz, T1-T6, H0-H6 |
| petit bilan | contrôle |
| rencontre de récitation | Majlis |
| rattraper ce cours (l'élève, seul) | cours de rattrapage offert |
| « Rattraper ce cours » (la tâche de l'élève absent) · « J'ai rattrapé ce cours » (le bouton de l'élève, ou du tuteur pour un enfant) · « a rattrapé » / « n'a pas rattrapé » (la marque discrète vue par l'enseignant) (12/11/2026) | rattrapage, cours rattrapé par l'enseignant |
| plan de soutien (ce qui suit une date limite dépassée, ou « Une nouvelle vérification est nécessaire » ; 12/11/2026) | plan de rattrapage, plan pour rattraper |
| demander une pause d'un mois | geler, suspendre l'abonnement |
| lecture enregistrée (du programme) | audio du cours, enregistrement du professeur |
| qiraat (lectures du Coran), pour traduire القراءات : « Institut des qiraat (lectures du Coran) » (directeur, 22/10/2026) | lectures du Coran seul |
| emploi du temps de révision | planning, programme de révision personnalisé |
| Programme (l'onglet d'« Apprendre », qui montre le chemin ; 13/11/2026) ; sur le chemin : « étape », « examen de fin des bases », « Les 28 lettres », « Les 9 règles », « Les 17 sourates », « Cette semaine » | station, porte, niveau de jeu, points, trophée, score, classement, série, « porte d'Az-Zalzalah » |
| Les noms des neuf règles du tajwid des bases (13/11/2026) : « Le point de sortie des lettres » · « Lettres épaisses et lettres fines » · « Brève ou longue » · « La chadda et la nasalisation » · « La qalqala » · « S'arrêter en fin de verset » · « Le lam du nom d'Allah » · « Le noun sans voyelle et le tanwin » · « Les allongements longs » (`docs/current/pedagogie/EVALUATIONS.md`, 4.1 bis) | règles avancées, couche, idhhar, idgham, iqlab, ikhfa montrés à une famille sans explication |
| dans la langue choisie à l'inscription | les cours sont en français |
| nos familles vivent loin des écoles coraniques | le nom d'un pays ou d'un continent |

## 4. Résultats et états

| Situation | Mots exacts |
|---|---|
| Résultat d'une évaluation | « Étape validée » · « Quelques points sont à renforcer » · « Une nouvelle vérification est nécessaire » |
| État d'une compétence, montré aux familles | « À renforcer » · « Acquis » · « Stable » (seulement si le serveur le confirme) |
| Suite décidée par l'enseignant | « Continuer » · « Renforcer » · « Suspendre le nouveau » |
| Panne de connexion pendant une évaluation | jamais « échec » : l'état reste technique |
| Certificat | « Attestation des bases », « Certificat de lecture », « Certificat de mémorisation ». Jamais « ijaza » pour un certificat Rewayah |

Les mots « Réussi », « Échec », « En progrès », « Maîtrisé » et « À revoir » ne s'affichent jamais. Ils peuvent rester dans la base de données, jamais à l'écran.

## 5. Les codes internes

F1-F4, T1-T6, H0-H6, I1, J0-J6, E1-E3, D0, G0, K-45, CAP-19, les identifiants de lot et les noms de tables ne s'affichent jamais à une famille, à un élève ou à un enseignant.

## Écrire en arabe et en anglais (directeur, 23/12/2026)

« Tu ne dois pas les traduire, tu dois les écrire de base dans la même langue. » On lit les faits, on ferme le français, on
rédige. Pareil partout : les faits, les chiffres, les délais, le numéro des articles. Propre à chaque langue : la tournure,
l'ordre, la longueur, la formule d'ouverture.

| Papier | Arabe : on écrit | On n'écrit pas (calque) | Anglais : on écrit | On n'écrit pas (calque) |
| :--- | :--- | :--- | :--- | :--- |
| Classe, partout | فصل، فصول | صف، حلقة (pilote, 26/12/2026 : un seul mot) | class | group |
| Contrat, ouverture | الحمد لله، والصلاة والسلام على رسول الله، أما بعد: فقد اتفق الطرفان… | يربط هذا العقد بين… | This agreement sets out the terms on which… | This contract binds… |
| Contrat, voix | troisième personne : « يلتزم المعلم »، « للمعلم أن »، « يستحق » | « أنت » d'un bout à l'autre | « you » et « we » | « the management » à chaque phrase |
| Adulte | من الكبار، شخص راشد | « بالغ », qui se lit « pubère » | adult | |
| Délais | في موعد أقصاه، خلال، بشرط أن يُشعر قبل | على أقرب تقدير | by day 5, within 14 days, 14 days in advance | at the latest on the 5 |
| Attestation | تشهد أكاديمية الرواية بأن … مقيّد لديها منذ | مسجّل … ويتابع فصلًا | This is to certify that … has been enrolled at | certifies that … follows a class |
| Document créé | صدرت، إصدار البطاقة | أُنشئت، إنشاء البطاقة | issued, reissue | created, remake |
| Échec | لم نتمكّن من تأكيد…، تعذّر… | « … غير مؤكَّدة » | We could not confirm… | « … is not confirmed » |
| Code à scanner | رمز QR | الرمز المربّع | QR code | square code |

Un texte déjà **signé** par quelqu'un ne se réécrit pas : une meilleure rédaction est une nouvelle version. Les textes de
référence, à imiter : `docs/current/CONTRATS-1222/modeles/*.ar.txt` et `*.en.txt` (version 2026-12-23).

## 6. Avant de pousser un texte

1. Cherche dans `assets/i18n/fr.i18n.json` si une clé existe déjà avec le bon mot : réutilise-la.
2. Vérifie qu'aucun mot de la colonne « On n'écrit jamais » n'entre dans ton diff : `git diff -U0 | grep -i -E "mode enfant|cours en cours|ajouter un enfant|essentiel|en plus|palier|fondations|majlis|tilawah|hifz|échec|maîtrisé"`.
3. Les autres langues (en, ar, es, pt) suivent le sens du français. Pas de traduction automatique des versets ni des invocations.
