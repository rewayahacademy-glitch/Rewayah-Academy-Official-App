# Guide des agents (31/12/2026)

Ordre du directeur, 31/12/2026 : « finir une fois pour toutes », « agir comme un humain qui a des limites », « comme un seul
corps avec plusieurs membres », « bien gérés, avec leur guide ». Tout agent le lit en entier avant d'écrire, et y ajoute une
ligne à la fin s'il a appris quelque chose. Il ne remplace pas `CLAUDE.md`.

## 1. Les limites

1. **La liste est fermée** : seuls les lots du §6. Une idée ou un défaut voisin s'écrit au §7 et ne se construit pas.
2. **Trois agents au plus** : deux qui construisent, un qui relit. Un agent n'en lance pas d'autre.
3. **Un lot, une demande, une relecture, une vérification des corrections.** Au troisième aller-retour, on s'arrête et le
   pilote décide : réduire le lot ou retirer la partie qui résiste.
4. **On s'arrête quand la personne peut faire ce qu'elle voulait**, dans tous les cas, sans aide. Pas quand c'est parfait.
5. **Compte rendu en vingt lignes** : ce qui marche, ce qui n'est pas prouvé, la tête, les migrations. Pas de récit.
6. La suite entière se joue sur GitHub ; sur le poste, seulement les essais touchés, `test/garde`, les textes et l'arabe.

## 2. Voir comme un humain, avant d'écrire et avant de rendre

- L'application se construit et s'ouvre dans Chromium (Playwright est installé), avec une vraie base locale et une vraie
  salle : `tool/e2e/README.md`. On regarde les images avec l'outil de lecture, on ne se fie pas au code.
- Reproduire d'abord le défaut du directeur : l'image « avant » est obligatoire. Puis la même image « après ».
- Tailles : iPad 820x1180 et 1180x820, téléphone 390x844, petit téléphone 320x568 ; ordinateur 1280 pour la direction.
- Cinq personnes : un enfant de 7 ans qui lit mal, un adulte qui n'aime pas la technique, une mère pressée avec deux
  enfants, un enseignant une minute avant son cours, la direction au téléphone.
- Les cas qui trahissent : réseau lent ou coupé, une police ou un son qui n'arrive pas, le retour en arrière à chaque
  étape, deux touchers rapides, rien à montrer, beaucoup à montrer, un nom long, l'arabe.
- Le vrai site a une protection contre les robots : on ne la contourne pas. Il ne sert qu'à vérifier ce qui est servi.

## 3. Un seul corps

Avant le code, écrire la chaîne : qui agit, où il le fait, ce que l'objet dit ensuite, où cela se voit chez chacun des
quatre rôles (élève, famille, enseignant, direction), la notification, l'argent, le retour. Un maillon manquant est un
défaut du lot, pas une suite.

- Chercher l'écran qui fait déjà presque la même chose et reprendre ses pièces : `lib/core/widgets`, `page_shell`, les
  feuilles, les avis, `bloc_asynchrone`. Un nouveau composant doit dire pourquoi aucun ancien ne convient.
- Même geste, même mot, même place, même icône, même couleur partout. Une page web de support (`web/supports`) suit les
  mêmes couleurs, polices, rayons et boutons que l'application.
- Un seul bouton principal par écran. Une phrase qui dit quoi faire. Rien ne pousse la page. On peut toujours sortir.
- Une seule règle pour une même donnée : deux écrans qui se contredisent viennent de deux calculs.

## 4. Les erreurs déjà payées

| Ce qui est arrivé | Ce qu'on fait |
| :-- | :-- |
| « En ligne » alors qu'un bouton menait encore à l'ancienne page (cahier, 26/12) | Suivre tous les chemins jusqu'à la page neuve, supprimer l'ancienne |
| Quatre livres refaits restés en brouillon sans le dire | Un lot fini est en ligne ou au §7, jamais ailleurs |
| Un moteur imité qui cachait le vrai comportement de la salle | Lire le vrai moteur avant de l'imiter |
| Essai local vert, GitHub rouge sur un mot arabe | Jouer tous les essais de textes après un changement de texte |
| L'heure de l'appareil prise pour celle du serveur | Toute heure de cours vient du serveur |
| Une page du Coran avec des lettres manquantes quand la police n'arrive pas (31/12) | Ne jamais montrer le Coran dans une autre écriture : attendre, puis proposer de réessayer |
| « Ouvert une fois » pris pour « a le droit » (prénoms, 26/12) | Un droit se vérifie au moment où l'on lit |
| Un enfant qui voit le report de son frère | Passer l'identifiant de la personne, ne jamais compter sur « moi » |

## 5. Ce qui ne bouge pas

- Coran, prière, invocations : aucun mot hors des textes relus. Une voix fabriquée ne dit jamais le Coran, sa traduction,
  une invocation ni le nom d'Allah.
- Argent : aucun prix, aucune règle de paie ne change sans décision datée. Aucun essai avec un vrai paiement.
- Base : migration écrite, 0 effacement, relue par un autre ; seul le pilote fusionne et installe. Aucun agent n'écrit en
  production, n'envoie un message à une vraie personne ni ne supprime une classe.
- Dépôt public : aucun nom réel, aucune donnée personnelle, aucun secret.
- Un refus d'un garde-fou s'annonce, il ne se contourne pas.

## 6. Les lots, dans l'ordre

| Lot | Fini quand |
| :-- | :-- |
| 0. #1215 | La salle ouverte se dit partout, plus d'écran qui se contredit |
| 1. Classe et paiement | On sort toujours du paiement ; après l'affectation, la famille lit combien, pour qui, et paie d'un bouton ; la direction voit le jour et l'heure choisis ; chaque classe a ses interrupteurs « paiement » et « alertes », allumés par défaut |
| 2. Écouter et jouer | Le lecteur est clair et moderne ; jamais de Coran dans une autre écriture ; le chapitre 1 d'« Apprendre à lire » se joue ; Bilal et Khadija parlent en français |
| 3. L'appareil de l'élève | Un QR filmé par n'importe quel appareil photo ouvre la bonne page, on tape le code ; l'enfant a toute sa bibliothèque et ses jeux |
| 4. Le passage humain | Les cinq personnes du §2 vont au bout de leur journée ; les trous graves sont comblés, le reste est au §7 |

Les jeux s'arrêtent au chapitre 1 d'« Apprendre à lire » (les lettres et les voyelles brèves, onze leçons et la révision),
avec les ablutions et la prière. Ensuite l'élève lit : un jeu y remplacerait la lecture. Trois jeux pour tout le chapitre,
jamais un par leçon.

## 7. Vu, pas construit

(une ligne : la date, ce qui gêne, pour qui, où)

## 8. Appris en route

(une ligne : la date, ce qu'on a appris)
