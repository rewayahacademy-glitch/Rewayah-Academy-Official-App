# 03. Matrice d'authentification, scénario par scénario (mission §4, §5, §6)

Verdicts : **OK** (se comporte comme attendu), **KO** (défaut établi), **FRAGILE** (marche,
mais avec un risque établi), **NON VÉRIFIÉ** (dépend d'un réglage ou d'un appareil que je n'ai
pas pu observer). Niveau de preuve : C = lu dans le code, L = testé localement, P = vu en
production (journaux ou base). Aucun scénario n'a été joué sur un vrai téléphone.

## A. Création de compte par courriel

| N° | Scénario | Comportement actuel | Preuve | Verdict | Renvoi |
| :--- | :--- | :--- | :--- | :--- | :--- |
| A1 | Demande et ouverture du lien dans le même navigateur, une seule demande | Session ouverte, suite de l'inscription | P (24 échanges réussis le 01/12) | OK | |
| A2 | Demande dans un navigateur intégré (Facebook, Instagram), lien ouvert dans Chrome ou Safari | Pas de session ; jeton consommé ; code du message devenu inutile ; questionnaire resté ailleurs | P (U08, U09, U10, U12) | KO | P0-B |
| A3 | Même cas, puis saisie du code dans le second navigateur après une nouvelle demande | Serveur 200, écran immobile, renvoi du code refusé | P (U08), L | KO | P0-A |
| A4 | Saisie du code dans le navigateur de la demande, lien jamais ouvert, une seule demande | Session ouverte, le routeur emmène | C, P (4 réussites le 01/12) | OK si la page n'a reçu aucune erreur d'adresse | P0-A |
| A5 | Deux demandes, puis clic sur le premier lien | « One-time token not found », page de récupération | P (U12, 13 cas le 02/12) | FRAGILE | P1-A |
| A6 | Deux demandes, puis saisie du premier code | Refusé, message unique « code incorrect » | P (U01, U03), C | KO | P1-A, P1-D |
| A7 | Lien cliqué après une heure | « email link has expired » ; la personne reclique | P (7 cas, dont 5 de suite) | FRAGILE | P1-B |
| A8 | Lien cliqué deux fois | Second clic refusé alors que la session existe déjà | P (U09) | FRAGILE | P1-B |
| A9 | Adresse mal tapée | Courriel parti à une adresse qui n'est pas la sienne ; aucune alerte | P (U04, U06) | KO | P1-C |
| A10 | Chiffres arabo-indiens dans le code (٠ à ٩) | Supprimés par `chiffresDuCode` : le champ reste vide | C (`saisie_code_courriel.dart:32`) | KO | P2-A |
| A11 | Courriel de confirmation de première inscription : contient-il le code ? | Le modèle du dépôt le contient ; celui du tableau de bord n'est pas lisible | C | NON VÉRIFIÉ | `02` §6 |
| A12 | Anti-robot expiré ou réutilisé | « request disallowed (timeout-or-duplicate) » | P (2 cas le 03/12) | FRAGILE | déjà R30, R43 |
| A13 | Nouvelle demande immédiate (aucun délai) | Acceptée ; `max_frequency = 1s` dans le dépôt | C ; production non lisible | FRAGILE | P1-A |

## B. Connexion d'un compte existant

| N° | Scénario | Comportement actuel | Preuve | Verdict | Renvoi |
| :--- | :--- | :--- | :--- | :--- | :--- |
| B1 | Lien dans le même navigateur | OK | P | OK | |
| B2 | Code saisi | OK, sous la réserve A4 | C, P | OK | |
| B3 | Google dans Chrome ou Safari | OK | P | OK | |
| B4 | Google dans un navigateur intégré | Réussi une fois (U11) ; la règle de Google est de refuser les vues web intégrées (`disallowed_useragent`) | P (1 cas), source Google | FRAGILE | P1-H |
| B5 | Plusieurs appuis sur le bouton Google | 6 flux ouverts en 3 secondes | P | FRAGILE | P2-B |
| B6 | Retour arrière ou rechargement sur l'adresse de retour Google | « OAuth state not found » ; session déjà ouverte | P (1 cas) | FRAGILE | P0-A (même mécanique d'erreur dans l'adresse) |
| B7 | Compte Google et compte par courriel à la même adresse | Identités liées par Supabase | P (U09) | OK | |
| B8 | Mot de passe oublié | Sans objet : aucun mot de passe en production | C | OK | |
| B9 | Compte bloqué | Motif `user_banned` lu, page de récupération | C | NON VÉRIFIÉ en production | |

## C. Invitation

| N° | Scénario | Comportement actuel | Preuve | Verdict | Renvoi |
| :--- | :--- | :--- | :--- | :--- | :--- |
| C1 | Lien d'invitation ouvert, navigateur sans vérificateur gardé | Erreur « Code verifier could not be found », flux de session fermé ; la suite ne fait plus avancer l'écran | L, C | KO | P0-A |
| C2 | Lien d'invitation ouvert, vérificateur resté d'une demande précédente | Le code d'invitation part au serveur comme code PKCE : 404 « invalid flow state » | P (17 cas en 3 jours), C | KO | P0-A |
| C3 | Invité qui demande ensuite 16 liens | Aucun profil créé en deux jours | P (U03) | KO | P0-A, P1-A |
| C4 | Lien d'invitation qui arrive sur la connexion nue | Déjà relevé (R28) | doc | connu | |

## D. Session

| N° | Scénario | Comportement actuel | Preuve | Verdict | Renvoi |
| :--- | :--- | :--- | :--- | :--- | :--- |
| D1 | Erreur sur le flux d'authentification | Flux fermé, plus aucun changement de session vu jusqu'au rechargement | L | KO | P0-A |
| D2 | Rafraîchissement du jeton | OK | P | OK | |
| D3 | Déconnexion | Locale, non attendue | C | OK | |
| D4 | Démarrage lent | Délai de 10 secondes sur l'initialisation | C | NON VÉRIFIÉ sur réseau lent | P2 |
| D5 | Compte connecté sans profil | Porte « inscription » ; 403 de `mon_horloge` sans effet | C, P | OK côté routeur ; abandon réel (U02) | P1-E |
| D6 | Deux onglets | Non vérifié | | NON VÉRIFIÉ | |

## E. Questionnaire avant le compte et reprise

| N° | Scénario | Comportement actuel | Preuve | Verdict | Renvoi |
| :--- | :--- | :--- | :--- | :--- | :--- |
| E1 | Questionnaire rempli, compte créé dans le même navigateur | Réponses reprises | C | OK | |
| E2 | Questionnaire rempli, compte ouvert dans un autre navigateur | Réponses perdues pour cette session | P (U09), C | KO | P0-B |
| E3 | Questionnaire rempli, retour le lendemain sur le même appareil | Réponses gardées sur l'appareil | C | OK | |
| E4 | Changement d'appareil | Réponses perdues | C | KO par construction | P2-C (évolution serveur, lot S2) |

L'audit du 22/11 classait « brouillon gardé sur l'appareil » en simple confort. Les faits du
1er au 3 décembre le contredisent : c'est une des deux causes de perte.

## F. Écrans : ce que la personne lit (mission §5)

| Écran | Texte actuel | Défaut | Proposition |
| :--- | :--- | :--- | :--- |
| « Lien envoyé » | « Ouvrez le message envoyé à {courriel}, puis suivez le lien. Vous pouvez laisser cette page ouverte. » puis « Ou saisissez le code reçu » | Le lien, qui casse dans un navigateur intégré, est mis en premier ; le code, qui marche partout, en second | Inverser : le code d'abord, le lien ensuite |
| Code refusé | Un seul message | Ne dit pas « un code plus récent vous a été envoyé » | Trois cas : faux, périmé, remplacé |
| « Renvoyer le lien » | Disponible tout de suite | Crée les liens et codes périmés | Attente visible de 60 secondes, et rappel « seul le dernier message compte » |
| Lien expiré ou déjà servi | Page de récupération | Si une session existe déjà, la page devrait emmener, pas expliquer | Session présente : entrer ; sinon un seul bouton « Recevoir un nouveau code » |
| Navigateur intégré | Rien | La personne ne sait pas qu'elle est dans Facebook | Bandeau : « Ouvrez cette page dans Chrome ou Safari », et le code mis en avant |

Tout texte nouveau passe par la compétence `mots-rewayah` et existe en fr, en, ar.

## G. Sécurité (mission §6)

| Point | Constat | Verdict |
| :--- | :--- | :--- |
| PKCE | Actif | OK |
| Jeton à usage unique, une heure | Selon le dépôt ; production non lisible | NON VÉRIFIÉ |
| Anti-robot sur la demande de lien | Actif (refus vus en production) | OK |
| Limite d'envoi par adresse | `max_frequency = 1s` dans le dépôt : trop court pour protéger | FRAGILE, production non lisible |
| Énumération des comptes | La demande de lien crée le compte : même réponse pour un compte connu ou non | OK |
| Force brute sur le code à 6 chiffres | Dépend des limites du tableau de bord | NON VÉRIFIÉ |
| Adresses de retour | `app.rewayahacademy.com` absent du dépôt, accepté en production | divergence dépôt et production à corriger dans le dépôt |
| Lien par `token_hash` vérifié par l'application | Non utilisé | recommandé (lot L3) : un lecteur automatique ne peut plus consommer le lien |
| Paramètre `code` de l'invitation | Collision avec PKCE | KO (P0-A) |
| Secrets côté Flutter | Clé publiable seulement | OK |
