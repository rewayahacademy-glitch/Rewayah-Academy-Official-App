# UX_REVIEW_TABLETTE-ORDINATEUR-8 : « lu », c'est quand on l'a vu (26/12/2026)

> **EN COURS, NON FINI (26/12/2026, 05 h 41 UTC, arrêté sur ordre du pilote).** Branche sans demande ouverte. Reste à faire, dans l'ordre :
> 1. **Le « 1 » qui passe sur la liste, à côté** (tablette couchée, ordinateur, quand un message arrive dans la conversation qu'on lit à
>    sa fin) : vu dans Chromium, de 45 à 130 ms. Corrigé depuis dans le code (la liste attend la conversation ouverte, deux secondes au
>    plus) ; la correction tient dans les essais, elle n'a **pas** été revue dans un vrai navigateur.
> 2. La suite entière sur ce code : **à rejouer** (arrêtée dans son premier paquet, sur douze). Ni l'analyse ni les contrôles de la tête.
> 3. Les 17 cas dans Chromium et les images datent d'avant les deux dernières corrections de la liste : à rejouer.
> 4. Puis ouvrir la demande, en brouillon, après #1161 et #1197.

- **Ordre** : pilote, 25/12/2026, « « lu » seulement quand le message a été à l'écran, application au premier plan », dans l'application
  d'abord, la base plus tard et seulement si nécessaire ; l'essai prouve en premier que l'alerte ne se ferme plus tant que le message
  n'a pas été vu.
- **Cadre** : DESIGN-GOV-2026-09-26 §4 ; `CONTRAT-COMPORTEMENT-2026-12-13.md` (« regarder n'écrit jamais » : voir un message n'est pas un
  geste, mais « lu » est une vérité, et elle ne s'écrit que si elle est vraie) ; `MESSAGERIE-MATRICE.md`, V-LU.
- **Images et tableau « Ce qui bouge »** : `docs/current/captures/E2E/tablette-ordinateur-lot8/LIRE.md`.
- **Pages** : Messages (famille, enseignant, direction, élève adulte, candidat) ; la conversation ouverte sur place (candidat, dossier
  d'un candidat) ; la conversation d'un paiement (comptable).

## D'abord : ce qui est faux sur `main`, et ce qui n'est pas prouvé

« Lu » y veut dire « la conversation était ouverte ». Mesuré avec des données inventées, sur le même serveur d'essai, qui compte les
lectures qu'il reçoit :

| 17 cas dans Chromium, deux messages reçus | Avec #1161 et le lot 6 | Avec ce lot |
| :-- | :-- | :-- |
| On lit plus haut : ils comptent comme lus sans avoir été à l'écran | **14 cas sur 14** | **0 sur 14** |
| On sort sans redescendre : la liste les compte | 0 sur 8 | 8 sur 8 |
| On descend jusqu'à eux : ils sont lus, en une fois, et la liste ne compte plus rien | déjà lus | 6 sur 6 |
| L'onglet est caché, puis revient : ils attendent le retour | 0 sur 3 | 3 sur 3 |

Ces cas : la famille, l'enseignant et la direction ; 390 et 740 × 360 (téléphones), 768 et 1024 (tablettes), 1280 et 1440
(ordinateurs) ; l'arabe et le Mode Accessibilité. Aucune erreur de page. Le dernier est forcé par l'essai : en ligne, une application
cachée ne relit rien avant le retour. Ce qui s'y marquait lu à tort, c'est une conversation **ouverte** pendant ce temps.

`lu_quand_vu_test.dart` : 46 essais passent ; 25 d'entre eux échouent sur le code d'avant.

- Statut : `présent dans le code`, `testé localement`, dans les essais et dans Chromium. Ni `testé sur staging`, ni `déployé`.
  **Non vérifié** : la vraie cloche (c'est la base qui y ferme la ligne « message reçu », à la lecture ; aucune migration ici,
  son scénario n'a pas été rejoué) ; Safari et Firefox ; un vrai appareil.

## La cause

La page marquait la conversation lue dès qu'elle l'avait chargée, puis à chaque message reçu tant qu'elle était ouverte, sans savoir ce
qui était à l'écran.

## Les propositions, confrontées aux règles

Sources lues en ligne le 26/12/2026 : [Matrix, Client-Server API, Receipts](https://spec.matrix.org/latest/client-server-api/#receipts),
le protocole ouvert de messagerie ; WHATWG,
[HTML, Page visibility](https://html.spec.whatwg.org/multipage/interaction.html#page-visibility) ; Slack,
[Mark as read](https://slack.com/intl/en-gb/help/articles/360000411963-Use-Slack-with-a-screen-reader). GOV.UK exclu. Ni Material 3, ni
WCAG 2.2, ni les règles d'Apple ne parlent du « lu » d'une messagerie.

| Proposition | Règle, source | Conclusion | Modification | Écart |
| :-- | :-- | :-- | :-- | :-- |
| « Lu » quand la fin du dernier message a été à l'écran | Matrix : « Clients should send read receipts when there is some certainty that the event in question has been displayed to the user. Simply receiving an event does not provide enough certainty that the user has seen the event. » | Conforme | La conversation dit à la page quand le message a été vu ; la page ne le devine plus | En bas de la conversation, le message qui arrive est lu dès que la page descend vers lui, un quart de seconde avant qu'il soit entier. Sinon, sur tablette et ordinateur, un « 1 » passait à côté pendant la descente |
| Rien n'est lu dans un onglet caché, ni sous une autre page | WHATWG : la visibilité dit « whether the browser window is minimized, a browser tab is currently in the background, or a system element such as a task switcher obscures the page » | Conforme | Le message attend le retour | Une fenêtre visible à côté d'une autre compte comme vue |
| Ce qu'on écrit soi-même ne marque rien | Matrix : « Clients SHOULD NOT send read receipts for events sent by their own user. » | Conforme | Un appel de moins au serveur par message envoyé | Aucun |
| À l'ouverture, tout ce qui précède est lu | Slack, le réglage par défaut : « Start me where I left off, and mark the channel read (default) » | Conforme, avec un écart | Aucune : c'est l'usage d'aujourd'hui | Slack ouvre au premier message non lu ; ici, la conversation s'ouvre sur le dernier. Lire au message près demande la base |

## Vu, laissé tel quel, avec la raison

- **Trente messages non lus, on ouvre : les trente sont lus.** Le serveur garde une heure par personne et par conversation, pas un
  message. L'application pourrait lui dire jusqu'à quel message on a lu : c'est un changement de la base, à décider.
- **Une lecture que le serveur refuse** (réseau coupé) laisse le message non lu jusqu'à la prochaine arrivée ou la prochaine ouverture,
  comme aujourd'hui.
- **Tablette et ordinateur : la liste, à côté, se montre après la conversation ouverte** quand un message les fait relire toutes les
  deux. Sinon un « 1 » passait sur sa ligne avant que le message s'affiche. Une conversation qui tarde ne retient pas la liste plus de
  deux secondes, et une liste lue plus tôt ne remplace jamais une plus récente.
- **L'alerte déjà affichée sur l'écran d'un téléphone** n'est pas retirée : aujourd'hui, rien ne la retire, même après la lecture.
- **Pendant une séance**, la conversation de la salle garde sa propre règle : elle n'est pas touchée.

## Relevé par la relecture de #1161, #1197 et #1198 : pour un lot suivant, pas corrigé ici

- **Le dernier message est supprimé pendant qu'on lit plus haut** (téléphone couché, tablette, ordinateur) : ce qu'on lit saute de 84 à
  276 points, le temps d'une image, puis revient. Vient de #1161 (`_tenirLaLecture`, `_ramener`, dans `fil_discussion.dart`).
- **Téléphone couché en Mode Accessibilité (740 × 360), famille et enseignant** : une fois l'avis bref parti, rien ne dit la coupure du
  réseau sur l'Accueil et sur « Aujourd'hui ». Complète #1198.

## Ce qui garde ces règles

- `test/features/com_messages/lu_quand_vu_test.dart` : l'alerte d'abord. Sept endroits et tailles (Messages, la conversation ouverte sur
  place, de 390 à 1440, texte ×2, lecture seule) : on lit plus haut, l'alerte reste ; on descend, elle se ferme, une seule fois ; à la
  fin, elle se ferme tout de suite ; application cachée, elle attend le retour. Sur tablette et ordinateur, la ligne de la
  conversation, à côté, ne montre un nombre que si un message attend plus bas : vérifié image par image, que la liste réponde avant
  la conversation, avec elle ou après. Une conversation qui ne répond pas ne retient pas la liste, et une liste lue plus tôt ne remplace
  pas une plus récente. Et : un message vu pendant qu'une lecture part, une réponse écrite de plus haut, quarante
  messages d'affilée, une autre page par-dessus, la conversation d'un paiement.
