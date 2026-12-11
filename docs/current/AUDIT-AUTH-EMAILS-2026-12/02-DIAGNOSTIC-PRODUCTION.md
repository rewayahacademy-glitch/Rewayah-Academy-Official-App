# 02. Diagnostic de production, du 1er au 3 décembre 2026 (mission §2 et §3)

Sources : base de production en lecture seule (`auth.users`, `auth.flow_state`, `profiles`,
`courriels_sortants`), journaux Supabase (`auth_logs`, `auth_audit_logs`, `edge_logs`), code du
dépôt, un essai local. Heures en UTC. Comptes de test et techniques exclus. Aucun nom, aucune
adresse, aucun identifiant brut : les comptes sont U01 à U14.

## Ce qui n'est pas prouvé

- La cause de l'échec des codes tapés par U01 et U03 reste **indéterminée** (voir P1-D).
- La raison pour laquelle U02 s'est arrêté après une connexion Google réussie est **indéterminée**.
- « Lecteur automatique de liens » d'une messagerie : vu une fois (une requête venue d'une plage
  d'adresses de Google, une seconde après le clic), **probable, non prouvé**.
- La table `auth.audit_log_entries` est vide en production : seuls les journaux en flux servent,
  par fenêtres de 24 heures.

## 1. Les chiffres du directeur sont exacts (vérification indépendante)

Comptes créés du 1er au 3 décembre : **21**.

| Situation | Nombre |
| :--- | ---: |
| Candidats enseignants avec un profil | 10 |
| Tuteurs allés au bout | 2 |
| Adresse jamais confirmée | 4 |
| Adresse confirmée, jamais connecté | 1 |
| Connecté, mais aucun profil créé | 4 |
| **Inachevés** | **9** |

Ensemble de la base : 828 comptes, 70 sans profil, 41 jamais confirmés, 13 confirmés sans
connexion.

Correction utile : sur les 9 inachevés, **au moins 3 ne sont pas des abandons de personnes
distinctes** (adresse mal tapée puis refaite, ou double de la même personne). Il reste environ
6 personnes réellement bloquées, pour 2 familles arrivées au bout.

## 2. Compte par compte

| Compte | Création | Appareil | Ce qui s'est passé (preuve dans les journaux) | Cause |
| :--- | :--- | :--- | :--- | :--- |
| U01 | 01/12 13:57 | Chrome Android | 3 demandes de confirmation en 4 minutes ; 5 codes tapés, tous refusés (403 « token has expired or is invalid ») ; lien jamais ouvert | Codes périmés par les nouvelles demandes (probable) ; reste indéterminé |
| U02 | 01/12 14:32 | Chrome Android, Google | Connexion réussie ; seuls les appels de démarrage, pendant une minute ; aucun appel qui crée un profil ; aucune erreur serveur | Arrêt au premier écran après connexion ; raison indéterminée |
| U03 | 01/12 17:37 | Chrome Android, compte créé par invitation | 16 demandes de lien en deux jours, 12 codes refusés, 3 erreurs 404 « invalid flow state », 5 connexions, 2 déconnexions, 3 chargements sans aucun profil créé | P0-A (lien d'invitation) + P1-A (liens périmés) |
| U04 | 02/12 15:07 | | Même début d'adresse que U03, autre domaine, 3 demandes, jamais confirmé | Adresse mal tapée par U03 (prouvé par le début identique) |
| U05 | 02/12 15:13 | Chrome Android | 1 demande, jamais confirmé, 6 minutes après U04 | Probablement la même personne que U03 (non prouvé) |
| U06 | 01/12 22:25 | | Jamais confirmé ; même début d'adresse que U07, créé une minute après, candidat avec profil | Adresse mal tapée puis refaite : pas un abandon |
| U08 | 01/12 23:38 | Demande dans le navigateur intégré de Facebook ou d'Instagram ; lien ouvert dans Chrome iOS | Lien ouvert à 23:39:07, échange jamais fait ; puis dans Chrome iOS : code accepté à 23:40:07, refusé à 23:40:08 et 23:40:18, nouvelle demande, code accepté à 23:40:51, refusé à 23:40:54 ; **2 connexions réussies côté serveur, un seul appel ensuite, aucun profil** | P0-B puis P0-A : connecté deux fois, l'écran n'a pas avancé |
| U09 | 02/12 07:51 | Demande dans le navigateur intégré ; confirmation dans Chrome iOS | Échange jamais fait ; connexion Google dans Chrome iOS ; appels de démarrage seulement ; ancien lien recliqué (« One-time token not found ») | P0-B : les réponses du questionnaire sont restées dans l'autre navigateur |
| U10 | 02/12 12:39 | Demande dans une vue web Android intégrée ; confirmation dans Chrome Android | Lien ouvert à 12:41:23, échange jamais fait, aucune connexion, aucun appel | P0-B, prouvé |
| U11 | 02/12 | Google dans le navigateur intégré | Allé au bout | (réussite) |
| U12 | 02/12 09:54 | Première demande dans le navigateur intégré, tout refait dans Safari iOS à 09:57 | 4 clics sur le premier lien, périmé ; second lien accepté ; profil à 09:59 | P0-B contourné par la personne elle-même, P1-A |
| U13 | 30/11 | | Jamais confirmé | non analysé en détail |

Sur les inscriptions par courriel du 1er au 3 décembre, **4 ont commencé dans un navigateur
intégré** (Facebook, Instagram, vue web Android). Une seule est arrivée au bout, en
recommençant tout dans Safari.

## 3. Les messages d'erreur du serveur et leur cause

| Message | Volume | Cause | Niveau de preuve |
| :--- | :--- | :--- | :--- |
| « One-time token not found » | 13 le 02/12 | Clic sur un lien remplacé par une demande plus récente, ou déjà servi | prouvé (séquences U09, U12) |
| « email link has expired » | 7 le 02/12 | Ancien lien recliqué ; une personne 5 fois en 12 minutes, sans issue proposée | prouvé |
| « token has expired or is invalid » sur la saisie du code | 20 le 01/12 (pour 4 réussites), 2 le 02/12 | Codes périmés par une nouvelle demande ; **nouvel envoi du même code juste après une réussite** (écran resté en place) | prouvé pour U08 ; probable pour U01, U03 |
| « invalid flow state, no valid flow state found » (404) | 8 le 01/12, 5 le 02/12, 4 le 03/12, plus 1 « flow state has expired » | Le `code=` du **lien d'invitation** envoyé au serveur comme un code PKCE, à la même seconde qu'un rafraîchissement réussi depuis la même adresse | prouvé par le code et l'essai local ; les traces de production concordent |
| « State has already been used » | 1 | Double appel du retour Google, l'autre a réussi | sans gravité |
| « OAuth state not found or expired » | 1 | Retour Google rejoué 22 secondes après une réussite (retour arrière ou rechargement) | sans gravité |
| 6 débuts de flux Google en 3 secondes | 1 | Plusieurs appuis sur le bouton Google | P2 |
| « captcha protection: request disallowed (timeout-or-duplicate) » | 2 le 03/12 | Jeton anti-robot réutilisé ou périmé (déjà R30, R43 des retours terrain) | connu |

Volumes : 01/12, 33 demandes de lien, 24 échanges réussis ; 02/12, 15 et 13 ; 03/12, 4 et 10.

## 4. Les deux causes racines (P0)

### P0-A. Le flux de session meurt, et une connexion réussie ne fait plus avancer l'écran

Chaîne prouvée, maillon par maillon :

1. Au chargement, `supabase_flutter` lit l'adresse. Avec le prédicat par défaut, toute adresse
   qui porte `code` ou `error` (requête ou fragment) est prise pour un retour d'authentification.
2. Le lien d'invitation porte `code=XXXX` dans le fragment
   (`/#/connexion?mode=creer&invitation=1&code=XXXX`). Un vrai lien ouvert dans un autre
   navigateur, un lien expiré ou un retour d'erreur produisent le même effet.
3. L'échange échoue. La bibliothèque appelle `notifyException`, qui pousse l'erreur dans
   `onAuthStateChange`. Ce flux est un `ReplaySubject` : **l'erreur est rejouée à tout abonné
   qui arrive ensuite**.
4. `SourceSessionSupabase.etats()` boucle sur ce flux sans traiter l'erreur. Le générateur se
   termine. `SessionControleur` n'a ni `onError` ni réabonnement.
5. La personne tape ensuite le bon code : le serveur répond 200, la session existe dans le
   navigateur, mais plus rien n'en informe le routeur. L'écran reste sur « Lien envoyé », le
   bouton redevient actif (`saisie_code_courriel.dart:114-118`), elle renvoie le même code, qui
   est refusé puisqu'il vient de servir.

Preuves :

- **Essai local** (fichier temporaire, non versé) : `getSessionFromUrl` sur une adresse
  d'invitation lève « Code verifier could not be found in local storage » ; après
  `notifyException`, `etats()` émet `déconnecté`, puis l'erreur, puis **se ferme** ; un
  `signedIn` émis ensuite n'est pas vu. Statut : testé localement.
- **Production** : U08, deux codes acceptés (200) suivis chacun d'un refus une à trois secondes
  plus tard, deux connexions enregistrées, un seul appel d'API ensuite, aucun profil.
- **Production** : les 404 « invalid flow state » arrivent à la même seconde qu'un
  rafraîchissement de session réussi depuis la même adresse, sans passage par `/verify`.

Ce que la personne voit : elle fait tout correctement et rien ne se passe.

### P0-B. Le lien du courriel s'ouvre dans un autre navigateur que celui de la demande

1. La personne arrive depuis Facebook ou Instagram : la page s'ouvre dans le navigateur
   intégré de l'application.
2. Elle demande le lien. Le vérificateur PKCE et les réponses du questionnaire restent dans ce
   navigateur intégré.
3. Elle ouvre sa messagerie. Le lien s'ouvre dans Chrome ou Safari : pas de vérificateur, donc
   pas de session. Le passage par `/verify` a pourtant **consommé le jeton** : le code à
   6 chiffres du même message ne vaut plus rien.
4. Même si elle se connecte autrement dans ce second navigateur (U09, par Google), le
   questionnaire rempli est resté dans le premier : elle retombe au début.

Preuves : U08, U09, U10, U12, avec l'agent utilisateur de la demande et celui de la
confirmation, et les lignes de `auth.flow_state` restées avec un code émis jamais échangé.

Ce risque est connu du dépôt depuis le 14/11 (en-tête de `saisie_code_courriel.dart` :
« demande répétée plus de dix fois »). La réponse apportée, le code à saisir, est **présentée
en second** à l'écran (« Ou saisissez le code reçu ») et **en second** dans le courriel (le
bouton d'abord), et elle est détruite par le P0-A et par l'étape 3 ci-dessus.

## 5. Les autres anomalies

Liste complète, classée P0 à P3, avec critères d'acceptation : `08-SPEC-ET-PLAN.md`.

- **P1-A** Chaque nouvelle demande périme le lien et le code précédents, sans délai d'attente,
  avec un sujet identique (les messages s'empilent dans le même fil).
- **P1-B** La page « lien expiré » ne mène nulle part de sûr : clics répétés sur le même lien.
- **P1-C** Adresse mal tapée : aucun contrôle des domaines proches des grands fournisseurs,
  aucune relecture proposée (U04, U06 ; déjà R25, R42).
- **P1-D** Codes refusés sans explication distincte (périmé, déjà servi, faux).
- **P1-E** Premier écran après une connexion sans profil : abandon de U02, raison inconnue,
  aucune mesure de cette étape.
- **P1-F** Langue des candidats non enregistrée : 705 profils d'enseignants sur 721 sans
  `langue_communication`, alors que 455 candidatures sont en arabe et 208 en anglais.
- **P1-G** Aucun courriel d'accusé de réception au candidat enseignant (voir `04`, §8).

## 6. Ce qui manque pour lever les « indéterminé »

| Question | Ce qu'il faut |
| :--- | :--- |
| Le courriel de confirmation de production porte-t-il bien le code à 6 chiffres ? | Le directeur s'inscrit avec une adresse neuve et transmet le message reçu ; ou une capture des modèles du tableau de bord |
| Durée du code, limites d'envoi, adresses de retour autorisées | Capture de la page Auth du tableau de bord Supabase |
| Pourquoi U02 s'est arrêté | La mesure du lot L7 (un événement par étape) ; aucun journal actuel ne le dit |
| Lecteur automatique de liens | Passer au lien par `token_hash` (lot L3) supprime la question |
