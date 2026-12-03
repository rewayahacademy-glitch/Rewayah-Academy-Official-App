# Le mushaf : autocritique des maquettes (lot D4)

03/12/2026. Méthode : compétence `design:design-critique` (première impression, usage, hiérarchie, cohérence,
accessibilité), sur les 33 captures de `captures/`. Note donnée par l'auteur lui-même : ce n'est pas un avis
indépendant, le directeur et le pilote jugent.

## En premier

- **Note finale : 8 sur 10**, après deux tours de correction. Elle vaut pour la page et le lecteur hors salle. Les
  écrans de salle valent moins (7) : leur habillage n'est pas de ce lot.
- La compétence `design-taste-frontend` a été lue ; elle vise des pages de présentation et impose sa propre palette.
  Ici la marque fixe les couleurs et les polices : je n'ai gardé que ses règles d'écran de travail (pas de dégradé,
  pas de verre, pas d'étiquette en capitales, une seule couleur d'accent, les surfaces séparées par un pas de ton).
  Je n'ai pas lancé ses scripts de mesure. Écart assumé à sa règle « pas d'ombre au repos » : le directeur demande
  que la page se détache, le papier garde une ombre courte.
- Références étudiées : Quran.com et l'application du Complexe du roi Fahd (page exacte par polices page par page,
  bornes dans la marge, bande de tête sourate et juz), Tarteel (lecteur page par page, feuille de navigation basse),
  Ayah (une page par écran, habillage qui s'efface). Je n'ai pas pu ouvrir ces applications depuis cette session : je
  m'appuie sur leur documentation publique (Quran Foundation, QUL de Tarteel) et sur ma connaissance, pas sur des
  captures.

## Tour 1 : ce que la première version avait de faux (corrigé)

| Constat | Gravité | Correction |
| :-- | :-- | :-- |
| Les flèches étaient à l'envers (flèche de gauche « page précédente » dans un livre qui se lit de droite à gauche) | Critique | Gauche = page suivante, droite = page précédente |
| Verset choisi : une boîte de couleur par mot, hachée | Modérée | Une bande continue par ligne |
| Le menu du verset nommait la mauvaise sourate (celle de la page, pas celle du verset) | Critique | Nom tiré du verset |
| Deux pages en vis-à-vis de hauteurs différentes d'un pixel ou deux | Modérée | Même corps pour les deux pages |
| Une ligne de la page 467 centrée au milieu du texte (garde d'étirement trop sévère, 1 corps) | Modérée | Seuil porté à 1,5 corps : seule la page 604 est touchée |
| Borne de quart absente quand le quart commence avec une sourate (pas de signe dans le texte) | Modérée | Borne posée sur la première ligne de la sourate |
| Téléphone : « Lecture agrandie » sur deux lignes dans la barre du bas | Mineure | Bouton « Affichage » |
| Lecture agrandie : cadre fermé en bas alors que le texte continue | Modérée | Le papier continue sous le bas de l'écran |
| Élève en salle sur ordinateur : la mise en page du téléphone étirée | Critique (règle répétée du directeur) | Ruban des visages sur le côté, barre centrée |

## Tour 2 : ce qui restait (corrigé)

| Constat | Gravité | Correction |
| :-- | :-- | :-- |
| Boutons du choix d'affichage, du zoom et de la taille à 40 points | Modérée (cible de 48) | Tous à 48 |
| Page 2 au téléphone : une ligne touchait le cadre | Mineure | 4 % de marge sur les pages d'ouverture |
| Feuille « Aller à » de la tablette avec un grand vide sous la grille des juz | Mineure | Hauteur à son contenu |
| Texte des bornes trop petit sur ordinateur | Mineure | Agrandi (environ 11 points à 1440) |

## Critique finale

### Première impression
L'œil va à la page : papier blanc, cadre violet net, texte noir. C'est le bon ordre. La page ressemble à un livre posé
sur une table et non à un texte flottant. La planche `40-…` montre la différence avec aujourd'hui sans commentaire.

### Usage
| Constat | Gravité | Recommandation |
| :-- | :-- | :-- |
| La languette « Reprendre » couvre la bande de tête de la page pendant quelques secondes | Mineure | Acceptable (comportement actuel, elle s'efface) ; sinon la poser dans la barre du haut |
| Sur ordinateur en une page, « Sur cette page » redit la ligne sous le titre | Mineure | Garder la carte, retirer la ligne sous le titre en une page |
| En lecture agrandie sur ordinateur, le côté gauche est vide tant que « Aller à » est fermé | Modérée | Ouvrir « Aller à » d'office, comme en une page |
| La feuille « Affichage » du téléphone n'est pas maquettée | Modérée | À dessiner avant de coder ce bouton |
| Aucun état de chargement, d'erreur ni hors ligne n'est maquetté | Modérée | Décrits dans `SPEC.md` §9 ; à maquetter si le directeur le demande |

### Hiérarchie
Titre (nom de la sourate), position, page : trois niveaux nets. Le choix de l'affichage est au centre de la barre,
visible sans menu. Les bornes de marge sont discrètes : c'est voulu (elles ne doivent pas concurrencer le texte), mais
à 1280 le mot dans le médaillon reste petit.

### Cohérence
Couleurs, rayons et espacements pris dans la palette et l'échelle du dépôt (4 à 64). Un seul violet. Icônes dessinées
à la main dans le style du jeu Phosphor : l'agent qui codera prendra les vraies (`app_icons.dart`). La colonne sombre
de la salle suit la règle du 11/11.

### Accessibilité
- Contraste du texte du Coran : 19,0:1 en clair, 13,3:1 en sombre. Repères de tête (`inkMuted`) : 6,2:1. Rosaces et
  signes (`inkAccent`) : 6,5:1.
- Cibles de 48 partout, sauf les lignes de liste (56) et les boutons des juz (48).
- Le verset choisi se lit par la bande **et** par le menu qui le nomme ; la page lue dans « Aller à » par le fond
  **et** le rond plein.
- Non vérifié : lecteur d'écran, navigation au clavier dans la feuille, texte du système à ×2 sur l'habillage.

### Ce qui marche
- Une page entière par écran au téléphone et sur tablette debout, sans perte de place.
- Deux pages qui se regardent, même corps, sur tablette couchée et ordinateur.
- « Aller à » ne cache plus la page ; les juz en une grille de 30, sans défiler.
- La lecture agrandie a le même papier et le même cadre que la page : elle n'a plus l'air d'un brouillon.

### Les trois priorités restantes
1. Maquetter la feuille « Affichage » et les états (chargement, erreur, hors ligne) avant le code.
2. Faire juger l'étirement restant (23 lignes au-dessus d'un corps) et décider des polices page par page.
3. Reprendre les écrans de salle avec le lot D3, pour que la page et son habillage soient dessinés ensemble.
