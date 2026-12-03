# Autocritique des maquettes famille et élève

Agent de conception D1, 03/12/2026.

**Ce qui est faux, bloqué ou non prouvé, d'abord.** Les notes ci-dessous sont les miennes, les premières notes ont été reconstituées après coup à partir des corrections faites, et elles sont données sur
des captures que j'ai regardées moi-même : personne d'autre n'a relu ces écrans, aucune famille ne les a
essayés, et le directeur ne les a pas vus. Les contrastes n'ont pas été mesurés à l'outil. Les écrans de
niveau 2 (Famille, Fiche, Classe, Historique, Compte, Demande, espace élève, états) n'existent qu'en
thème sombre ; seul l'Accueil est fait en sombre et en clair, comme demandé. La dernière correction
(l'espace entre les blocs sous 840) n'a été revérifiée que sur l'Accueil.

Méthode : la grille de la compétence `design-critique` (première impression, usage, hiérarchie,
cohérence, accessibilité), sur les captures de `captures/` à 412, 820, 1280 et 1440. Une note sous 8 a
entraîné une correction puis une nouvelle capture.

## 1. Notes par écran

| Écran | Première note | Ce qui n'allait pas | Correction faite | Note finale |
| :--- | :--- | :--- | :--- | :--- |
| Accueil famille | 6 | Cinq profils ne tenaient pas à 412 ; la demande d'Adam était dans la pile alors que ce n'est pas un geste à faire ; « Voir tout » en haut des cartes volait le regard ; aucun espace entre les blocs sous 840 | Cases souples et avatars de 58, états en deux mots ; la demande devient la carte du profil d'Adam ; liens en bas des cartes ; espace de 16 rétabli | 8,5 |
| Famille | 6,5 | Lignes des membres qui se chevauchaient à 412 ; colonnes mal alignées à l'ordinateur | Ligne refaite pour le téléphone ; colonnes de grille fixées | 8 |
| Fiche enfant | 7 | Puce « Photo à fournir » qui poussait le nom à la ligne | Puce dans la ligne du nom | 8 |
| Classe d'un enfant | 7,5 | Liens soulignés, deux styles de liens | Un seul style de lien | 8 |
| Historique | 6 | Au téléphone, la table rétrécie était illisible | Une ligne simple par séance au téléphone, table à partir de 600 | 8 |
| Compte | 7 | « Sombre » écrit deux fois ; au rail réduit, le cercle Compte sans mot | Doublon retiré ; mot « Compte » sous le cercle | 8 |
| Suivi d'une demande | 8 | Rien de bloquant | Aucune | 8 |
| Demande avec proposition | 8 | Rien de bloquant | Aucune | 8 |
| Élève : choix du profil | 7,5 | Cases soulignées comme des liens | Soulignement retiré | 8 |
| Élève : code PIN | 7,5 | Voir les défauts restants | Aucune | 8 |
| Élève : accueil guidé | 8 | Rien de bloquant | Aucune | 8 |
| Élève : adulte | 8 | Rien de bloquant | Aucune | 8 |
| États (six) | 8 | Rien de bloquant : l'erreur ne remplace que la carte qui a échoué, les profils restent | Aucune | 8 |

## 2. Critique détaillée de l'Accueil (l'écran le plus important)

- **Première impression.** L'œil va à la carte de la séance, puis au bouton violet « Rejoindre avec
  Mariam ». C'est l'ordre voulu. À 1280 et 1440, la colonne « À faire » se lit en second, sa première
  ligne ambre attire juste assez.
- **Usage.** Rejoindre : un toucher depuis l'ouverture. Changer de profil : un toucher. Tout ce qui est à
  faire est dans une seule file.
- **Hiérarchie.** Un seul bouton plein. Le décompte est le plus gros texte de la carte après le prénom.
- **Cohérence.** Mêmes rayons, mêmes espacements, mêmes couleurs que le thème réel de l'application.
- **Accessibilité.** Cibles de 44 à 52 de haut. Les états ne reposent jamais sur la couleur seule : un
  mot accompagne chaque point.
- **Ce qui marche.** La carte de la situation change d'état sans changer de place ; la tablette en
  portrait a une vraie composition (cartes par deux), pas un téléphone élargi.

## 3. Défauts restants, connus et acceptés

1. Fiche enfant à 412 : « 10 ans · Classe An-Nour » passe à la ligne à côté du bouton « Photo ».
2. Les drapeaux sont gros sur les avatars de 28 (enseignant dans la carte) : à régler avec le composant
   réel.
3. Le pavé du code PIN emploie une croix pour effacer, faute de l'icône d'effacement dans la police
   embarquée.
4. À l'ordinateur, un écran court (suivi d'une demande, états) laisse un grand vide sous le contenu.
   C'est préférable à des cartes étirées, mais cela reste vide.
5. Les drapeaux sont trois bandes de couleur simplifiées, pas les vrais drapeaux.
6. Les cadres ont une hauteur fixe par format : le trait pointillé marque le pli, le contenu continue
   dessous.
7. La liste des camarades de la classe (avec la mixité des 6 à 13 ans) est dans l'inventaire mais n'est
   pas dessinée.

## 4. Écarts assumés par rapport aux maquettes du directeur

Ses maquettes restent la base : la rangée de profils ronds, la carte d'identité avec la puce « Photo à
fournir », la carte de la séance avec ses trois faits et son décompte, « Dernière séance » avec le
réseau, la barre du bas, le fond sombre et le violet. Ce qui change :

| # | Sa maquette | La proposition | Pourquoi |
| :--- | :--- | :--- | :--- |
| 1 | Trois onglets : Accueil · Famille · Compte | Quatre : Messages s'ajoute | Un message non lu a besoin d'une place fixe ; même barre que l'enseignant. **À trancher par le directeur.** |
| 2 | « Famille » | « Famille » gardé, alors que `mots-rewayah` dit « Foyer » | Je suis ses maquettes et sa demande du 03/12. **Le vocabulaire ne change que sur sa décision datée.** |
| 3 | « Session » | « Séance » | Mot décidé dans `mots-rewayah` |
| 4 | Bouton « Rejoindre » | « Rejoindre avec Mariam » quand la salle est ouverte ; « Voir la classe » sinon | Avec plusieurs enfants, le bouton dit pour qui ; hors de la fenêtre, pas de bouton qui ne marche pas |
| 5 | Second fuseau : Abidjan | « À La Mecque » en second | Décision HORLOGE-ET-LIEU du 12/11/2026 |
| 6 | Un autre titre pour le travail de la semaine | « Avant le prochain cours · Travail à préparer » | `mots-rewayah` |
| 7 | « Dernière séance » sur toute la largeur à l'ordinateur | Dans la colonne principale, large de 750 au plus | Règle du directeur : jamais une carte étirée |
| 8 | Halo sur le cercle de profil | Aucun halo ; la cloche seule compte les notifications | Sa remarque : le halo ne mène nulle part et passe sur l'icône |
| 9 | Lignes « Bibliothèque » et « Finances » sur l'Accueil | Retirées : Bibliothèque dans la Classe, Finances dans Compte ; une ligne « Paiement » dans la pile s'il y a à payer | « Tout est éparpillé » : l'Accueil ne garde que ce qui sert aujourd'hui |
| 10 | Rien | Pile « À faire » | Sa demande : classer l'occasionnel, l'important d'abord |
| 11 | Rien | Drapeaux sur chaque avatar, un ou deux | Sa règle du 03/12 |
| 12 | Réseau de l'élève et de l'enseignant affichés | Affichés dans la maquette, mais **l'application ne les mesure pas** : l'écran réel dira « Non mesuré » ou retirera la ligne | Ne pas montrer une mesure qui n'existe pas |
| 13 | Historique en onglet (code actuel) ou en page (sa maquette) | Niveau 2 sous Accueil, comme sa maquette | Consulté une fois par mois |
| 14 | Rien | Praxis dans l'état « aucun enfant » | Proposition, à valider ; retirable sans rien casser |
| 15 | Barre du bas sans relief | Filet et ombre légère vers le haut, coins hauts arrondis | Sa remarque sur le PDF |

## 5. Vérification du critère de fin

| Critère | État |
| :--- | :--- |
| Les maquettes du directeur sont reconnaissables et appliquées | Oui selon moi ; à confirmer par lui |
| Aucune carte étirée à 1280 et 1440 | Vérifié sur les captures : la plus large fait environ 750 |
| Chaque élément de l'inventaire a une place et une nature | Oui ; un élément n'est pas dessiné (camarades) |
| `maquettes/index.html` ouvre tout | Oui : neuf pages et les trois documents |
| PR en brouillon ouverte | Voir le rapport final |
