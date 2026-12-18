# H4 Candidats : une phrase par état, la même partout (CAN-1, CAN-2)

Lot H4 de l'harmonisation du 17/12/2026 (`00-LIRE-D-ABORD.md` §2). Relevés de production du 18/12/2026, lecture seule.
Aucune donnée personnelle ici : le dépôt est public. Statut de tout ce qui suit : **à livrer, non prouvé en production**.

## 0. Ce qui est faux, bloqué ou non prouvé, d'abord

1. **387 candidats attendent leur entretien, et il n'existe aucun moment d'entretien** (`entretien_creneaux` : 0 ligne ;
   `entretiens` : 1). Avant ce lot, l'onglet Dossier de chacun disait « Votre dossier est en cours de vérification » et, dans
   la carte « À faire maintenant », « Choisissez le moment de votre entretien » ; le lien menait à une page qui répond
   « Vous n'avez rien à faire pour l'instant ». Trois phrases pour un seul état, dont deux fausses. Corrigé dans ce lot.
   Reste vrai tant qu'aucun moment n'est ouvert : ces 387 personnes n'ont rien à faire, et personne ne leur a écrit
   depuis leur admission (le courriel `retenu_entretien` est parti à l'admission ; `entretien_creneau_ouvert` partira à
   l'ouverture du premier moment). **Le directeur doit ouvrir des moments d'entretien : sans eux, l'étape ne bouge pas.**
2. **Une personne refusée ou mise en pause ne lisait que le titre, jamais le message de la direction.** Le serveur
   (`private.candidature_etat_candidat`) rend `refusModele` / `pauseModele` (une clé) ; l'application lisait
   `refusTexte` / `pauseTexte` (un champ que le serveur n'a jamais rendu). 18 refus et 1 pause en production au 18/12.
   Corrigé : la clé est lue (`refusModele` / `pauseModele`), **mais aucun texte n'est affiché** : le titre seul, comme
   avant. Les 8 phrases proposées sont en §7 (Q1), en attente de validation du directeur (décision du pilote du 18/12).
3. **« It's said that review take less than 48 hours »** : cette promesse ne vient pas de l'application (vérifié : écrans,
   courriels, site, base). Le directeur la retire à la source. CAN-1 est tenu et désormais gardé par un test sur les
   textes du candidat en fr, en, ar (`test/i18n/candidat_sans_delai_test.dart`) et sur les courriels de candidat en cinq
   langues (`guide_candidat_test.ts`).
4. **Rien n'écrit au candidat** quand il est refusé, mis en pause, quand une pièce est refusée ou quand la direction
   demande un complément : ni courriel, ni notification. Il ne l'apprend qu'en ouvrant l'application. Je n'ai pas créé de
   courriel (voir Q2). La poussée `retenu_entretien` (`_shared/push/textes.ts`, hors de ma zone) dit « Rien à faire pour
   l'instant » même quand des moments sont ouverts : vrai aujourd'hui, faux demain.
5. Non prouvé : rien de ce lot n'a été vu par le directeur en production.

## 1. Les états que la base porte

`public.candidatures`, colonnes `etape`, `etat`, `issue`, `en_pause` (contrainte `candidatures_etat_coherent`) :

| etape | etat possibles | issue | Production au 18/12/2026 |
| :- | :- | :- | :- |
| `recue` | aucun | en_cours / refusee / retiree | 20 (18 retirées, 2 refusées) |
| `invitee` | aucun | | 0 |
| `prequalification` (salle 1, « Votre candidature ») | `a_completer`, `en_examen`, `paiement_non_disponible` | | 287 à compléter en cours, 17 en examen en cours, 15 versement impossible en cours, 1 en pause ; refusées : 14 ; retirées : 7 |
| `verifications` (salle 2, « Faisons connaissance ») | `en_examen`, `entretien_a_planifier`, `entretien_planifie`, `decision_en_attente` | | 388 à planifier en cours (dont 2 par invitation), 7 retirées, 1 refusée ; **aucun planifié ni en décision** |
| `confirmee` (salle 3, « Bienvenue dans l'équipe ») | aucun | | 17 |

`paiement_non_disponible` existe en production et dans le code (`EtatCandidature.paiementNonDisponible`) mais pas dans le
CHECK de la migration d'origine : une migration ultérieure l'a ajouté ; sans conséquence pour ce lot.
Drapeaux sans ligne en production : `restreinte`, `indisponible` (aucun cas), `en_pause` (1).
Quand la candidature n'est plus en cours, l'`etape` et l'`etat` restent figés sur leur dernière valeur : l'issue prime.

## 2. L'état → la phrase, par surface (avant)

Légende : C = candidat (`lib/features/candidature/lecture_dossier.dart`, onglet Dossier) ; D = direction (`libelles_candidatures.dart`
pour le mot de la liste, `plan_dossier.dart` pour la phrase du dossier) ; M = courriel ; N = notification (i18n
`entretien.notifications.*`, poussée `_shared/push/textes.ts`).

| État | C (avant) | D | M | N |
| :- | :- | :- | :- | :- |
| à compléter | « Votre candidature est à compléter » + liste de ce qui manque | « À compléter » ; « En attente de la personne » | `candidature_recue` à l'envoi seulement | aucune |
| en examen (salle 1) | « Votre candidature est envoyée » ; **aucune date d'envoi** | « En examen » | `candidature_recue` | aucune |
| versement impossible | « Versement pas encore possible » + phrase longue | « Versement pas encore possible » | aucun | aucune |
| à planifier | **« Votre dossier est en cours de vérification » + « La direction vous écrit dès que la vérification est faite » + carte « Choisissez le moment » (faux : aucun moment)** | « Entretien à planifier » ; « Retenu pour l'entretien : il reste à le planifier. » | `retenu_entretien` (2 variantes : moments ouverts ou non) ; `entretien_creneau_ouvert` | `retenu_entretien` : « Rien à faire pour l'instant » |
| planifié | **« Votre dossier est en cours de vérification » (faux : l'entretien est fixé)** | « Entretien planifié » | `entretien_reserve`, `entretien_rappel` | `entretien_reserve`, `entretien_rappel` |
| décision en attente | **« Votre dossier est en cours de vérification »** | « Décision en attente » ; « Entretien tenu : la décision vous attend. » | `entretien_tenu` | `entretien_tenu` : « Votre entretien a bien eu lieu : la direction étudie votre candidature et vous écrit la suite. » |
| entretien manqué | (retour à « à planifier ») | « Entretien à planifier » | `entretien_a_replanifier` | idem |
| pièce refusée (salle 2) | **« Dossier refusé »** (le même mot que le refus de la candidature) | (pastille « Refusée, à déposer de nouveau » sur la pièce) | aucun | aucune |
| en pause | « Votre candidature est en pause » ; **le message du modèle n'apparaît jamais** | « En pause » ; « Le dossier est en pause. » | aucun | aucune |
| refusée | « Votre candidature n'a pas été retenue » ; **le message du modèle n'apparaît jamais** | « Refusée » ; « Le dossier est fermé. » | aucun | aucune |
| retirée | « Candidature retirée » + carte de reprise (délai de reprise lu au serveur) | « Retirée » | aucun | aucune |
| confirmée | « Bienvenue dans l'équipe » | (aucun mot : la salle suffit) | `compte_enseignant_valide` | idem |

Autres constats, sans correction :
- **Même état, deux mots** : la direction dit « planifié », le candidat et tous les textes qui lui sont destinés disent « fixé ».
  C'est voulu (`mots-rewayah` : « Planifier l'entretien » est un geste de la direction) : je ne l'ai pas changé.
- **La phrase de l'entretien tenu** diffère d'un canal à l'autre à quelques mots près (application : « …vous écrit la suite. » ;
  courriel : « …vous écrit la suite dans l'application. ») : chaque canal a sa raison (le courriel doit dire où).
  Je ne les ai pas fusionnés.
- Aucun délai chiffré promis au candidat : « Vous pourrez la reprendre vous-même pendant {n} jours » (retrait) est une règle lue
  au serveur, pas une promesse de réponse ; « 15 minutes » (rappel d'entretien) est l'heure d'un rendez-vous fixé.
- `attente_candidat` (courriel) dit « Vous êtes près de six cents à avoir répondu » : un nombre de personnes, pas un délai.

## 3. Ce qui a été corrigé (une source par état)

La source de la phrase du candidat est `lireDossier` (`lecture_dossier.dart`) : l'onglet Dossier la lit, et la carte
d'état de la salle 1 (`StatutCandidature`, `portail_candidature.dart`) lit les mêmes aides (`phraseRefusCandidat`,
`phrasePauseCandidat`, `phraseEnvoyeeLe`). Aucun second circuit.

| État | Phrase (après) |
| :- | :- |
| en examen (salle 1) | « Votre candidature est envoyée » + « Envoyée le {date}. » ; la carte « Rien à faire » et « Ensuite : si votre candidature est retenue, nous faisons connaissance en entretien » disent la suite (la phrase « L'académie lit vos réponses » avait été retirée le 20/11 pour ne pas répéter la carte) |
| à planifier, des moments sont ouverts | « Votre entretien est à fixer » + carte « À faire maintenant : Choisissez le moment de votre entretien » |
| à planifier, aucun moment ouvert | « Votre entretien est à fixer » + carte « Rien à faire pour l'instant : Aucun moment d'entretien n'est encore ouvert. Quand il le sera, vous le choisirez ici. » (pilote, 18/12 : la première phrase proposée, « L'académie vous écrit dès qu'un moment d'entretien est ouvert », était fausse en production, voir Q6) ; le lien « Choisir le moment » n'est plus proposé |
| à planifier, moments illisibles (erreur réseau) | comme avant le lot : la carte « Choisissez le moment » (jamais une promesse d'attente sans preuve) |
| planifié | « Votre entretien est fixé » + « Le jour et l'heure sont dans « Faisons connaissance ». » (même phrase que la notification `entretien.notifications.reserve`) |
| décision en attente | « Votre entretien a eu lieu » + « La direction étudie votre candidature et vous écrit la suite ici. » |
| pièce refusée, correction possible | « Une pièce de votre dossier est à reprendre » (« Dossier refusé » reste quand la correction n'est plus possible) |
| refusée / en pause | le titre seul (inchangé) ; la clé du modèle est lue, les 8 phrases attendent le directeur (Q1) |
| arabe, en examen | « أُرسل طلب ترشحك » (était « قيد الدراسة », qui ne disait pas « envoyée » comme le français) |

## 4. Objectifs

| Code | Objectif | Statut |
| :- | :- | :- |
| CAN-1 | Aucun délai chiffré promis (application, courriels, site) | **Atteint côté application et courriels** (tests nommés au §6). Le site public : non relu par ce lot (hors zone). La source de la phrase des 48 heures est hors de l'application : à retirer par le directeur. |
| CAN-2 | Chaque étape dit son état en une phrase, la même partout | **Atteint pour le candidat** (application) ; **non atteint** : courriel et poussée n'écrivent rien pour refus, pause, pièce refusée, complément (Q2) ; la poussée `retenu_entretien` est hors de ma zone. Les tests vérifient chaque état de la salle 2 (fr, en, ar) et que refus et pause restent au titre seul. |

## 5. Carte des conséquences (geste : le candidat ouvre son Dossier)

Regarder n'écrit jamais : rien dans ce lot n'écrit.

| Maillon | Vérification |
| :- | :- |
| Bouton / carte | la carte « À faire maintenant » n'existe que s'il y a un moment à choisir (test `candidat_sans_moment`) ; sinon « Rien à faire » |
| Serveur | aucune écriture, aucune migration : `etat_dossier()` et `creneauxOuvertsProvider` sont lus |
| Objet | l'état reste celui de `candidatures.etat` ; l'application ne le déduit pas : elle lit seulement s'il existe un moment |
| Listes, compteurs | inchangés (la direction voit les mêmes mots) |
| Autres rôles | la direction voit toujours « Entretien à planifier » ; son tableau « Aucun créneau d'entretien ouvert » dit déjà la cause |
| Ce qui en découle | l'ouverture d'un moment envoie `entretien_creneau_ouvert` ; à l'ouverture de la page, la carte repasse à « Choisissez le moment » |
| Où l'on se retrouve | onglet Dossier, même page |

## 6. Preuves

Voir la PR (commandes et résultats). Tests ajoutés ou étendus : `test/features/candidature/etat_phrase_candidat_test.dart`,
`test/i18n/candidat_sans_delai_test.dart`, `guide_candidat_test.ts` (délai chiffré dans tous les courriels de candidat).

## 7. Questions au directeur

- **Q1. PROPOSITION, à valider par le directeur : rien de ceci n'est dans l'application.** Les huit phrases que lirait une
  personne refusée ou en pause, selon le modèle choisi (`refusModele` / `pauseModele`). Écrites par l'agent, sans délai
  promis. `refus_niveau` dit « le niveau demandé n'est pas encore atteint » : à confirmer ou à adoucir. Si le directeur
  les valide : clés `recrutement.portail.modeles.<clé>` (fr, en, ar), lues par `phraseRefusCandidat` /
  `phrasePauseCandidat` (`portail_candidature.dart`).

  **Français**

  - `refus_general` : Après étude, l'académie ne peut pas donner suite à votre candidature pour le moment.
  - `refus_niveau` : L'académie ne peut pas donner suite à votre candidature pour le moment : le niveau demandé n'est pas encore atteint.
  - `refus_besoins` : L'académie ne peut pas donner suite à votre candidature pour le moment : elle n'a pas besoin de ce profil actuellement.
  - `refus_sans_reponse` : L'académie ne peut pas donner suite à votre candidature : elle n'a pas reçu de réponse à son dernier message.
  - `pause_attente_besoin` : L'académie garde votre candidature. Elle la reprendra quand elle aura besoin de votre profil.
  - `pause_attente_informations` : L'académie attend des informations pour continuer l'étude de votre candidature. Écrivez-lui depuis l'onglet Messages.
  - `pause_demande_candidat` : Votre candidature est en pause, à votre demande.
  - `pause_general` : L'académie a mis votre candidature en pause.

  **Anglais**

  - `refus_general` : After review, the academy cannot take your application further for now.
  - `refus_niveau` : The academy cannot take your application further for now: the level required has not been reached yet.
  - `refus_besoins` : The academy cannot take your application further for now: it has no need for this profile at the moment.
  - `refus_sans_reponse` : The academy cannot take your application further: it did not receive a reply to its last message.
  - `pause_attente_besoin` : The academy is keeping your application. It will pick it up again when it needs your profile.
  - `pause_attente_informations` : The academy is waiting for some information before it can continue reading your application. Write to it from the Messages tab.
  - `pause_demande_candidat` : Your application is on hold, at your request.
  - `pause_general` : The academy has put your application on hold.

  **Arabe**

  - `refus_general` : بعد الدراسة، تتعذّر على الأكاديمية متابعة طلب ترشحك في الوقت الحالي.
  - `refus_niveau` : تتعذّر على الأكاديمية متابعة طلب ترشحك في الوقت الحالي: لم يُبلغ بعدُ المستوى المطلوب.
  - `refus_besoins` : تتعذّر على الأكاديمية متابعة طلب ترشحك في الوقت الحالي: لا حاجة لها بهذا الملف الآن.
  - `refus_sans_reponse` : تتعذّر على الأكاديمية متابعة طلب ترشحك: لم يصلها ردّ على رسالتها الأخيرة.
  - `pause_attente_besoin` : تحتفظ الأكاديمية بطلب ترشحك، وستستأنف دراسته حين تحتاج إلى ملفك.
  - `pause_attente_informations` : تنتظر الأكاديمية معلومات لتواصل دراسة طلب ترشحك. اكتب إليها من تبويب الرسائل.
  - `pause_demande_candidat` : طلب ترشحك متوقف مؤقتًا بناءً على طلبك.
  - `pause_general` : أوقفت الأكاديمية طلب ترشحك مؤقتًا.

- **Q2.** Refus, pause, pièce refusée, complément demandé : faut-il un courriel et une notification, comme pour l'entretien ?
  Aujourd'hui le candidat ne l'apprend qu'en ouvrant l'application (ou par le message que la direction choisit d'envoyer
  à la main). Je n'ai pas créé de modèle sans votre ordre (H3 : pas de volume de courriels de plus sans décision).
- **Q3.** Ouvrir des moments d'entretien : 387 personnes attendent, aucun moment n'existe.
- **Q4.** Le mot du candidat « fixé » et celui de la direction « planifié » : on garde les deux ?
- **Q5.** La poussée `retenu_entretien` dit « Rien à faire pour l'instant » en dur ; à rendre vraie aussi quand des moments
  sont ouverts (fichier hors de ma zone : à donner au lot H3 ou à moi sur ordre).
- **Q6 (pilote, 18/12/2026, vérifié en production).** Le courriel `retenu_entretien` (variante « aucun moment ouvert ») et sa
  poussée promettent « nous vous écrirons dès qu'un moment sera ouvert ». Rien ne le fait : `ouvrir_creneau_entretien`
  n'écrit à personne, le seul déclencheur de `entretien_creneaux` (`entretiens_signal_trg`) ne fait que rafraîchir les
  écrans, et le modèle `entretien_creneau_ouvert` (R22) existe dans `_shared/courriel/` sans qu'aucune fonction ne
  l'envoie. L'application ne reprend donc pas cette promesse. À trancher : tenir la promesse (prévenir à l'ouverture
  d'un moment, par poussée et cloche plutôt que par courriel au-delà de 50 personnes, arbitrage H3), ou la retirer du
  courriel et de la poussée.
