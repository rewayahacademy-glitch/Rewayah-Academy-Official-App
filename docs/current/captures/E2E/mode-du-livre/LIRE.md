# Le mode d'un livre : on le voit, et il change vraiment (24/12/2026)

Le directeur : « il faut juste afficher un petit icône en haut qui désigne l'enfant ou l'adulte. On doit savoir le mode
activé… ça doit être visible en haut » ; « quand tu cliques entre les différents types d'affichage, rien ne change sur
l'écran » (24/12/2026).

## D'abord : ce qui n'est pas prouvé

- Personne n'a encore essayé sur un vrai téléphone ni une vraie tablette. Les images viennent des tests de l'application,
  avec les vraies pages et les vraies polices.
- Rien n'est en ligne tant que la demande n'est pas fusionnée.
- **La prière, Les ablutions et Les invocations changent encore peu d'un âge à l'autre : la personne dessinée, et
  presque rien d'autre.** Leurs nouvelles pages, plus différentes à chaque âge, arrivent dans trois demandes à part
  (session des livres, arbitrage du pilote du 24/12). Cette demande-ci ne touche à aucune de leurs pages.
- Dans la salle, l'enseignant garde sa feuille « Taille et dessins », avec les mêmes petits dessins : elle s'ouvre
  toujours sur un voile. Seul le lecteur de la Bibliothèque change ici.

## Ce qui change

| Où | Avant → après | Image |
| :-- | :-- | :-- |
| En haut d'un livre | Un bouton de réglages, sans rien dire du choix. → À la même place, le petit dessin de la personne (enfant, adolescent, adulte, garçon ou fille) et son âge, toujours visibles | `telephone-priere` (à gauche) |
| Un appui sur ce dessin | Une feuille montait du bas et couvrait la page. → Le choix s'ouvre juste au-dessous, sans voile : la page reste entière et change à chaque appui. Un autre appui, ou une page tournée, le referme | `telephone-priere`, `tablette-*`, `ordinateur-*` |
| Au téléphone, changer d'âge dans un livre dessiné | Le livre revenait à la page où on l'avait ouvert. → Il reste à la même | le geste ne se voit pas sur une image |
| Changer d'âge puis revenir | On pouvait revenir une page trop tôt. → On revient à sa page | le geste ne se voit pas sur une image |
| La première ouverture d'un livre dessiné | « Un garçon » était coché d'avance : le toucher ne faisait rien, et la question revenait. → Rien n'est coché ; chaque réponse compte | `telephone-autres` (troisième image) |
| « À dire », pour l'enseignant | Le signe de l'allongement, écrit seul, ne se lisait presque pas. → Il est posé sur un alif | `a-dire-avant-apres` |

Les images se refont avec `CAPTURE_DIR=<dossier> flutter test test/capture/mode_du_livre_capture_test.dart`.
