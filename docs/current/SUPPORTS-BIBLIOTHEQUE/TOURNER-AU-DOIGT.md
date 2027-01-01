# Tourner une page au doigt : les livres, le Coran, la page de la classe

État au 26/12/2026 : écrit et essayé, **pas en ligne**.

**Ce qui n'est pas prouvé** : personne ne l'a encore essayé sur un vrai iPad. Tout a été rejoué dans l'application construite, dans un navigateur réglé comme un iPad (tactile, reconnu comme tel par l'application), mais qui n'est pas Safari. Dans Safari, un glissé parti du bord même de l'écran appartient au navigateur : il peut encore quitter la page, et aucune application ne peut l'en empêcher.

Directeur, 26/12/2026, sur son iPad : « Il y a toujours des pages qui sont sautées. Et sur l'iPad, le toucher pour changer de page de gauche à droite marche parfois et parfois ça ne marche pas. »

## La règle, une seule

- **Un doigt tourne une page, jamais deux**, même s'il traverse tout l'écran.
- **Il part d'où il veut** : la page, la marge, une flèche, le menu de côté, le bord de l'écran. Dans un livre ouvert, le bord ne fait plus sortir du livre : la flèche du haut reste la sortie (pilote, 26/12/2026).
- **Il tourne dès un cinquième de la page**, ou deux centimètres sur une grande, même lentement, même s'il s'arrête avant de se lever. Vif, un geste plus court suffit.
- **Deux gestes rapprochés tournent deux pages.** Un toucher pendant que la page tourne ne la ramène pas.
- **Un pouce qui tient la tablette ne gêne pas.** Deux doigts qui pincent ne tournent rien.
- **Un doigt qui monte ou descend ne tourne rien**, même s'il dérive un peu : la page défile, quand elle dépasse, ou ne bouge pas.
- **Un simple toucher ne tourne que sur une flèche**, comme avant.
- **En classe**, avec le stylet ou le pointeur en main, le doigt écrit ou montre ; sur une page agrandie, il la déplace.

La même règle au téléphone, sur une tablette, dans les livres, dans le Coran (la page, le verset agrandi, le focus) et pour la page que l'enseignant montre à la classe. Rien ne change de place à l'écran. À la souris, rien ne change.

## Les sept causes

Rejouées une à une dans la version en ligne, avant de corriger.

| | Ce qui se passait |
|---|---|
| 1 | Un glissé plus long que la page en tournait **deux** : de la page 8 à la page 10. C'est « des pages qui sont sautées » |
| 2 | Seule la page se tournait. Un doigt posé dans la marge, sur la colonne d'une flèche ou sur le menu de côté ne faisait rien ; et c'est à gauche que commence le geste de la page suivante. Sur un grand iPad couché, 41 % de la largeur seulement répondait. Parti du bord gauche, il fermait le livre |
| 3 | Un doigt lent, ou arrêté avant de se lever, devait passer la moitié de la page |
| 4 | Un second geste pendant qu'une page tournait se perdait ; un simple toucher la ramenait en arrière |
| 5 | Un pouce posé sur la page retenait l'autre main ; et deux doigts qui pincent tournaient une page |
| 6 | Quand l'écran mettait un instant de trop à se dessiner, un geste court et vif se perdait, de temps en temps |
| 7 | Un doigt qui montait ou descendait tournait une page dès qu'il dérivait un peu : là aussi, une page « sautée » |

En classe, une huitième chose : sur un iPad couché, ou un grand iPad, l'enseignant ne pouvait **jamais** tourner la page au doigt, seulement avec les flèches. Il le peut, d'une flèche à l'autre.

## Avant, après

La même grille de gestes, rejouée par un robot dans les deux versions construites : d'où part le doigt, sa longueur, sa vitesse, sa pente, son arrêt, ses touchers.

| Ce qu'on rejoue, dans un livre et dans le Coran | Gestes | Faux avant | Faux après |
|---|---|---|---|
| Un geste, sur quatre iPad (debout et couché, normal et grand) | 936 | 483 | 0 |
| Un geste, au téléphone, debout et couché | 356 | 68 | 2 |
| Deux ou trois gestes rapprochés, une flèche puis un glissé, un toucher pendant le tour | 159 | 24 | 0 |
| Un pouce posé pendant que l'autre main tourne ; deux doigts qui pincent | 50 | 33 | 0 |

**Les deux qui restent** : sur un téléphone couché, où la page défile de haut en bas, un glissé très en biais (40 degrés) la fait défiler au lieu de la tourner. C'était déjà ainsi : la page ne peut pas deviner.

## Les pages sautées : ce qui n'est pas en cause

- **Les numéros imprimés** : 1 499 pages, tous les livres, tous les âges : aucun trou, aucun numéro répété.
- **Les livres entiers**, tournés au doigt jusqu'à la dernière page, puis aux flèches jusqu'à la première, une et deux pages : chaque numéro vu une fois, dans l'ordre. Le Coran aussi, ses 604 pages.
- **La tablette qu'on tourne**, même au milieu d'un tour ; le livre rouvert à la place gardée ; le fichier de la partie suivante lent à arriver, ou absent : aucune page sautée.

## Ce qui a été essayé

- 77 essais nouveaux : 69 dans les livres et le Coran, 8 dans la salle ; quatre tailles d'iPad, le téléphone debout et couché.
- Les 9 741 essais des livres, du Coran, de la salle, de la navigation et de l'accessibilité : aucun échec.
- Chaque cause remise exprès, une à une : l'essai qui la garde échoue à chaque fois.

## Où c'est écrit

`lib/core/mouvement/feuilletage.dart` lit le doigt, une fois pour toutes ; le lecteur des livres (`lecteur_livre_page.dart`), le Coran (`vue_page_mushaf.dart`, `mushaf_page.dart`) et la page de la classe (`glisser_page.dart`) s'en servent, à la place des cinq lectures séparées d'avant. Les essais : `test/features/livres_classe/tourner_au_doigt_test.dart`, `test/features/salle_test.dart` (« iPad »), `test/features/salle_seance/glisser_page_test.dart`. Le robot : `outils/essai-comme-en-ligne/doigt/`, sur la branche `claude/supports-vivants`.

Les images : `docs/current/captures/E2E/TOURNER-AU-DOIGT/`.
