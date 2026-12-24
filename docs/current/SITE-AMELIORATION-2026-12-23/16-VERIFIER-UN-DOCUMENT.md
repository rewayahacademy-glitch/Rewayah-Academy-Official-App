# « Vérifier un document » : la page proposée

**Proposée le 24/12/2026, pas encore codée : le pilote répond d'abord.** Demande du directeur, capture de son téléphone à l'appui : « Les boutons en haut, la caméra en bas, c'est
mélangé, c'est une page très ancienne. Pourquoi ne pas moderniser cette page ? »

Les images ci-dessous ne sont pas des dessins : ce sont de vraies pages, avec les polices et les couleurs du site, prêtes à devenir la page.

## L'idée

Une personne tient un papier et veut une chose : savoir s'il est vrai. La page n'a donc qu'**un cadre**, la porte de l'académie, toujours à la même place. On y voit d'abord ce qu'il faut
chercher (la bande « Vérifiez ce document », telle qu'elle est imprimée sur les papiers), puis la caméra, puis l'attente, puis la réponse.

![Au téléphone : le parcours](captures/verifier/verifier-1-parcours-390.webp)

![Au téléphone : quand ça ne va pas](captures/verifier/verifier-2-etats-390.webp)

![À l'ordinateur](captures/verifier/verifier-3-ordinateur-1280.webp)

![En arabe](captures/verifier/verifier-4-arabe.webp)

## Ce qui bouge par rapport à la page d'aujourd'hui

| Aujourd'hui | Proposé | Pourquoi |
| :--- | :--- | :--- |
| Champ, bouton « Vérifier », bouton « Scanner », puis la caméra sous tout cela, coupée par le bas de l'écran | Le cadre en haut, le code juste dessous ; tout tient dans l'écran | « La caméra en bas, c'est mélangé » |
| Une caméra dans une carte à part | La caméra s'ouvre dans le cadre, au toucher de « Scanner le QR code », jamais toute seule | Un seul geste ; la permission se demande à ce moment-là |
| La réponse arrive plus bas que la caméra | La réponse prend la place de la caméra | Rien ne défile pour lire ce qu'on attend |
| « Rewayah Academy a émis ce document » | « Rewayah Academy a délivré ce document à Aïssatou M. le 22 décembre 2026 » | Qui, quoi, quand, en une phrase |
| « Choisir une photo » seulement quand la caméra est ouverte | Toujours visible : beaucoup de papiers arrivent par messagerie | Le cas le plus courant après le papier en main |
| Un message, puis « réessayez » quand la connexion manque | La page garde le code et réessaie seule quand la connexion revient | Dans la rue, le réseau va et vient |
| Une colonne de téléphone au milieu de l'écran d'ordinateur | Le code à gauche, le cadre à droite | Règle du directeur (21/11) |
| Rien, sur un ordinateur sans caméra | Un QR code qui ouvre la même page sur le téléphone | La personne a toujours une issue |

## Ce qui ne change pas

Les réponses du serveur, l'adresse imprimée sur les papiers (`/fr/verifier.html?c=…`, qui s'ouvre directement sur la réponse), les lignes à comparer, les cinq langues, la page
légère et hors des moteurs de recherche. Aucun essai existant n'est affaibli.

## Ce qu'elle sait faire de plus

- Sur Android, le navigateur lit lui-même les QR codes : le lecteur de 40 Ko ne se télécharge que là où il manque.
- Une lampe, si le téléphone la propose.
- À l'ordinateur, on peut déposer une photo dans le cadre.

## Tous les états

Arrivée, caméra ouverte, code lu, authentique, échu, remplacé, annulé, altéré, code inconnu, QR code d'ailleurs, photo illisible, trop de vérifications, hors ligne, caméra refusée,
pas de caméra, sans JavaScript. Chacun dit une phrase et la chose à faire ; une panne ne dit jamais rien du papier.
