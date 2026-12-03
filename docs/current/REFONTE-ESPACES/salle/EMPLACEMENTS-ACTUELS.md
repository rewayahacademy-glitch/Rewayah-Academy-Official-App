# D3, salle : où est chaque élément aujourd'hui

Relevé demandé par le directeur le 03/12 (« tu déplaces des choses que je n'ai pas dit de déplacer comme la barre des actions
sur web, son emplacement actuel est bon »). La maquette repart de ce relevé : un élément ne change de place que si une
phrase du directeur le demande (`SPEC.md` §0).

**Ce que j'ai vu, et ce que je n'ai pas vu.** Je n'ai pas fait tourner l'application. Le relevé vient de trois sources :
le code (`lib/features/salle/salle_ordinateur.dart`, `telephone_enseignant.dart`, `dynamique_chrono.dart`,
`lib/core/widgets/entree_arche.dart`), les captures déjà dans le dépôt, datées du 11 au 13/11
(`docs/current/captures/E2E/dynamique-chrono-2/enseignant_1440_proposition_light.png`,
`enseignant_390_arrivees_light.png`, `docs/current/captures/E2E/salle-ordinateur/eleve_1440.png`), et les captures d'écran
du directeur dans son PDF du 01/12. **L'écran de l'élève sur ordinateur n'a pas été revu depuis la capture du 11/11** : s'il
a changé depuis, ma maquette de l'élève sur ordinateur est à corriger.

## Ordinateur, enseignant (1280 et 1440)

De gauche à droite :

| Zone | Contenu, de haut en bas |
| :-- | :-- |
| **Colonne des commandes**, au bord de début | Le titre du document (« Coran · Page 42 ») ; la carte du chrono (l'événement au-dessus, « Reste … » dessous) ; les lignes d'état (« En ligne », « Visite de contrôle possible. ») ; les boutons sombres, en groupes : Micro, Caméra / Élèves / Bibliothèque / Pointeur, Écrire ; en bas : Sortir (la flèche, sans couper) et Quitter (rouge) |
| **Panneau « Élèves »** | La vidéo de l'enseignant en tête (« Vous »), puis une carte par élève |
| **La page** | Au centre, sur toute la hauteur ; flèches, zoom et plein écran dans la marge de la page |
| **Panneau « Bibliothèque »** | À droite, 320 de large, quand il est ouvert |

## Ordinateur, élève (capture du 11/11)

La page sur tout l'écran ; la barre du chrono en haut à gauche ; l'île de l'enseignant et la barre d'actions flottantes,
comme au téléphone.

## Téléphone

| Élément | Place |
| :-- | :-- |
| Barre du chrono | En haut à gauche ; elle s'ouvre en carte au toucher |
| Ligne d'état | Sous la barre : « En ligne », « Visite de contrôle possible. » ; l'élève lit « En salle » |
| Île de l'enseignant | Flottante, en haut au centre, sur la page : retour, capsule de l'enseignant (avatar, barres de réseau, micro), œil (enseignant) |
| Barre d'actions | En bas, flottante : six cases. Enseignant : Micro, Caméra, Élèves, Pointeur, Plus, Quitter. Élève : Micro, Caméra, Pointeur, Plus, Quitter |
| Bibliothèque | Sous « Plus » |
| Île et barre d'actions | S'effacent seules après 3 s (`AppMouvement.masquageSalle`) |

## Entrée et attente

L'entrée joue le moment de l'arche (`EntreeArche` : l'écran sombre, la porte claire, le symbole de la marque par `BrandLogo`,
une fois, 700 ms, puis immobile). L'attente dans la salle montre une route et des anneaux.

## Ce que ma première version avait déplacé à tort, et qui est remis en place

| Élément | Ma faute | Remis |
| :-- | :-- | :-- |
| Barre d'actions de l'ordinateur | Mise en bas du centre | Colonne au bord de début, mêmes groupes, même ordre |
| Personnes sur ordinateur | Colonne à droite | Panneau « Élèves » à côté de la colonne, vidéo de l'enseignant en tête |
| Bibliothèque sur ordinateur | Fenêtre ancrée au bouton | Panneau de droite |
| Île au téléphone | Rangée du haut, à droite de la barre, avec une pile d'avatars | Flottante en haut au centre, même contenu |
| Bibliothèque au téléphone | Un bouton dans la barre du bas | Sous « Plus » |
| « Visite de contrôle possible. » | Réduite à un œil dans la barre | La ligne, sous la barre |
| Barre du chrono pendant la lecture | Réduite à un anneau | Inchangée |
| « En salle » de l'élève | Retiré | Remis |
| Moment de l'arche à l'entrée | Remplacé par Praxis | L'arche d'abord, comme aujourd'hui ; Praxis et sa pancarte ensuite (PDF p. 2) |
