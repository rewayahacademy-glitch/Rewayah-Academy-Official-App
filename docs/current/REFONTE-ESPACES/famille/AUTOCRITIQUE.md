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
2. Drapeaux : voir `docs/current/DECISION-DRAPEAUX-2026-12-03.md` (directeur, 03/12/2026) : aucun drapeau sur un avatar ; un seul drapeau, dans le détail d'un profil, avec le nom du pays écrit ; un seul pays, celui du fuseau horaire.
3. Le pavé du code PIN emploie une croix pour effacer, faute de l'icône d'effacement dans la police
   embarquée.
4. À l'ordinateur, un écran court (suivi d'une demande, états) laisse un grand vide sous le contenu.
   C'est préférable à des cartes étirées, mais cela reste vide.
5. Le drapeau de la fiche d'un enfant est un dessin simplifié en trois bandes, pas le vrai drapeau.
6. Les cadres ont une hauteur fixe par format : le trait pointillé marque le pli, le contenu continue
   dessous.
7. La liste des camarades de la classe (avec la mixité des 6 à 13 ans) est dans l'inventaire mais n'est
   pas dessinée.

## 4. Écarts par rapport aux maquettes du directeur, après la reprise du 03/12 au soir

Ses maquettes restent la base. Les déplacements sans source sont revenus à leur place : le tableau complet
est dans `ARCHITECTURE.md` §9. Il reste ces écarts de détail :

| # | Sa maquette | La maquette D1 | Pourquoi |
| :--- | :--- | :--- | :--- |
| 1 | « Session » | « Séance » | Mot décidé dans `mots-rewayah` |
| 2 | Bouton « Voir la classe » même quand la salle est ouverte | « Rejoindre avec Mariam » quand la salle est ouverte, « Voir la classe » sinon | L'écran actuel a déjà un bouton « Rejoindre » à ce moment ; le bouton dit pour qui. **À confirmer** |
| 3 | Second fuseau : Abidjan (image 5) | « À La Mecque » en second | Décision HORLOGE-ET-LIEU du 12/11/2026 |
| 4 | « Avant / Après la séance » | « Avant le prochain cours · Travail à préparer » | `mots-rewayah` et le titre de l'écran actuel |
| 5 | « Ajouter un enfant » | « Ajouter un profil élève » | `mots-rewayah` |
| 6 | Une alerte | Une pile « À faire » de trois lignes au plus | La même place ; elle accueille aussi le paiement |
| 7 | Icônes dans des carrés teintés (image 1, résumé de Famille) | Chiffres seuls, sans carré | Interdit du directeur du 03/12 (voir §6) |
| 8 | Réseau affiché | Affiché, mais **non mesuré aujourd'hui** | À trancher |
| 9 | Ni Bibliothèque ni Finances sur l'Accueil (images 8, 11, 12) | Les deux y sont, à leur place actuelle | Il n'a pas dit de les retirer |

## 5. Vérification du critère de fin

| Critère | État |
| :--- | :--- |
| Les maquettes du directeur sont reconnaissables et appliquées | Oui selon moi ; à confirmer par lui |
| Aucune carte étirée à 1280 et 1440 | Regardé sur les captures refaites : « Dernière séance » et « Finances » se partagent la largeur |
| Chaque élément de l'inventaire a une place et une nature | Oui ; un élément n'est pas dessiné (camarades) |
| `maquettes/index.html` ouvre tout | Oui : neuf pages et les trois documents |
| PR en brouillon ouverte | n° 801 |

## 6. Contrôle « pas de générique IA » (ordre du directeur, 03/12/2026)

« cette lèvre est interdite dans toute l'app. je ne veux pas de générique IA. »

Contrôle fait par recherche dans `outils/style.css` puis par un regard sur les captures refaites.

| Recherche | Résultat après correction |
| :--- | :--- |
| `border-left`, `border-right` | 0 |
| `gradient` | 0 |
| `box-shadow` | 1 : l'ombre de la barre du bas, demandée par le directeur |
| `letter-spacing`, `uppercase` | 0 |
| `blur`, `backdrop` | 0 |

Ce qui a été retiré :

1. **Lèvres** : le trait vertical entre deux colonnes de la ligne d'historique au téléphone ; le trait de
   bord de la colonne de navigation (remplacé par un pas de teinte) ; le filet du haut de la barre du bas.
   Aucune carte, ligne ou alerte n'avait de barre de couleur sur un côté ; l'alerte de la pile est un fond
   entier ambre très pâle avec un mot.
2. **Icônes dans un rond teinté** : les ronds lilas de chaque ligne de la pile « À faire » ; l'icône reste
   seule, sans fond.
3. **Dégradés** : le drapeau était peint par dégradé à paliers ; il est fait de trois bandes
   pleines.
4. **Ombres et lueurs** : le reflet intérieur des cartes ; le halo lilas de l'étape en cours de la frise ;
   les anneaux faits par ombre (badges, points d'état, drapeaux, boutons à contour) sont de simples
   contours.
5. **Espacement des lettres** : retiré partout.
6. **Numéros décoratifs** : les chiffres 2 à 5 dans les ronds de la frise d'une demande ; « Étape 2 sur
   5 » reste écrit en toutes lettres.
7. **Puces saturées à texte blanc** : en thème clair, les compteurs étaient violets à texte blanc ; ils
   sont lilas pâle à texte foncé.
8. **Bannière illustrée** : Praxis au-dessus de « Bienvenue, Fatimah » dans l'état « aucun enfant ».

Ce qui reste et pourquoi : les libellés au-dessus d'une valeur dans la carte de la séance (« Chez vous »,
« Durée ») viennent de ses images 8 et 11 ; les icônes sans fond en tête des lignes de réglages de Compte
et de la fiche viennent de son image 2 ; les prénoms sont fictifs par règle du dépôt public ; les valeurs
de réseau « Bon » ne correspondent à aucune mesure réelle (voir §4, ligne 8).
