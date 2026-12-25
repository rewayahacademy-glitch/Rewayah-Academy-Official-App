# Le mode d'un livre : on le voit, et il change vraiment (24/12/2026)

Le directeur : « il faut juste afficher un petit icône en haut qui désigne l'enfant ou l'adulte. On doit savoir le mode
activé… ça doit être visible en haut » ; « quand tu cliques entre les différents types d'affichage, rien ne change sur
l'écran » (24/12/2026).

**Le « mode », ici, c'est pour qui le livre est montré** : l'âge, et pour un livre dessiné la personne (garçon, fille,
homme, femme) et « Lecture et sens ». Ce n'est pas un choix entre tourner les pages et les faire défiler : il n'y en a pas.

## D'abord : ce qui n'est pas prouvé

- Personne n'a encore essayé sur un vrai téléphone ni une vraie tablette. Les images viennent des tests de l'application,
  avec les vraies pages et les vraies polices.
- Rien n'est en ligne tant que la demande n'est pas fusionnée.
- **La prière, Les ablutions et Les invocations changent encore peu d'un âge à l'autre : la personne dessinée, et
  presque rien d'autre.** Leurs nouvelles pages, plus différentes à chaque âge, arrivent dans trois demandes à part
  (session des livres, arbitrage du pilote du 24/12). Cette demande-ci ne touche à aucune de leurs pages.
- **En sombre, « La prière » garde une jupe et un tapis mauve clair**, et la correction des dessins n'est pas dans cette
  demande : elle vient avec les nouvelles pages (#1131, #1132, #1133).
- Dans la salle, l'enseignant garde sa feuille « Taille et dessins », avec les mêmes petits dessins : elle s'ouvre
  toujours sur un voile. Seul le lecteur de la Bibliothèque change ici.

## Ce qui change

| Où | Avant → après | Image |
| :-- | :-- | :-- |
| En haut d'un livre | Un bouton de réglages, sans rien dire du choix. → À la même place, le petit dessin de la personne (enfant, adolescent, adulte, garçon ou fille) et son âge, toujours visibles | `telephone-priere` (à gauche) |
| Un appui sur ce dessin | Une feuille montait du bas et couvrait la page. → Le choix s'ouvre juste au-dessous, sans voile : la page reste entière et change à chaque appui. Un autre appui, ou une page tournée, le referme | `telephone-priere`, `tablette-*`, `ordinateur-*` |
| Au téléphone, changer d'âge dans un livre dessiné | Le livre revenait à la page où on l'avait ouvert. → Il reste à la même | le geste ne se voit pas sur une image |
| Changer d'âge puis revenir | On pouvait revenir une page trop tôt. → On revient à sa page | le geste ne se voit pas sur une image |
| Une taille qui n'arrive pas (réseau coupé) | Le livre s'ouvrait à la page 1, et la page 1 se gardait à la place de la sienne. → Une feuille le dit, sans numéro de page ; « Réessayer », ou revenir à sa taille, rend la même ligne. Rien ne se garde d'ici là | le geste ne se voit pas sur une image |
| Choisir une leçon pendant qu'une taille arrive | On tombait sur une autre leçon, et elle se gardait. → La bonne leçon, dans la nouvelle taille | le geste ne se voit pas sur une image |
| Petit téléphone, texte agrandi | Le nom de l'âge coupait le titre au milieu des mots ; le choix ouvert débordait et cachait la page. → Le titre tient sur deux lignes, mots entiers ; le dessin de la personne reste, son âge se lit dans le choix ; l'ensemble défile quand la place manque | mesuré sur 5 téléphones, 6 tailles de texte et 3 langues |
| La première ouverture d'un livre dessiné | « Un garçon » était coché d'avance : le toucher ne faisait rien, et la question revenait. → Rien n'est coché ; chaque réponse compte | `telephone-autres` (troisième image) |
| « À dire », pour l'enseignant | Le signe de l'allongement, écrit seul, ne se lisait presque pas. → Il est posé sur un alif | `a-dire-avant-apres` |

La place lue et le réseau : `test/features/livres_classe/place_et_reseau_test.dart` (24 essais, au téléphone et sur une
tablette couchée ; douze étaient rouges avant la correction). Chaque ligne de la correction a été retirée exprès : un
essai le voit à chaque fois.

Les images se refont avec `CAPTURE_DIR=<dossier> flutter test test/capture/mode_du_livre_capture_test.dart`.
