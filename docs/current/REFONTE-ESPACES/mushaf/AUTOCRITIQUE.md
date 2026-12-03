# Le mushaf : autocritique des maquettes (lot D4)

03/12/2026. Méthode : compétence `design:design-critique` (première impression, usage, hiérarchie, cohérence,
accessibilité), sur les 33 captures de `captures/`. Note donnée par l'auteur lui-même : ce n'est pas un avis
indépendant, le directeur et le pilote jugent.

## En premier

- **Le tour 3 (ci-dessous) corrige une faute de fond des deux premiers : j'avais déplacé des éléments que le directeur
  n'avait pas cités, et employé des motifs qu'il interdit.** Les tableaux des tours 1 et 2 décrivent l'ancienne version.
- **Note finale : 8 sur 10**, après trois tours de correction. Elle vaut pour la page et le lecteur hors salle. Les
  écrans de salle valent moins (7) : leur habillage n'est pas de ce lot.
- La compétence `design-taste-frontend` a été lue ; elle vise des pages de présentation et impose sa propre palette.
  Ici la marque fixe les couleurs et les polices : je n'ai gardé que ses règles d'écran de travail (pas de dégradé,
  pas de verre, pas d'étiquette en capitales, une seule couleur d'accent, les surfaces séparées par un pas de ton).
  Je n'ai pas lancé ses scripts de mesure.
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

## Tour 3 : consignes du directeur du 03/12 au soir (corrigé)

« Tu déplaces des choses que je n'ai pas dit de déplacer […] son emplacement actuel est bon ; ce sont les détails que
j'ai cités qui grincent. » Puis : « cette lèvre est interdite dans toute l'app. je ne veux pas de générique IA. »

Remis à sa place actuelle :

| Ce que j'avais déplacé ou inventé | Retour à l'existant |
| :-- | :-- |
| Barre du bas du lecteur (Aller à, page, Affichage, Marque-pages) au téléphone et sur tablette debout | Retirée : le lecteur n'a pas de barre du bas |
| Bouton de retour dans une barre du haut | Retiré |
| Choix de l'affichage au centre d'une barre | Au début de la rangée sous le titre, comme aujourd'hui ; au téléphone, replié sous l'icône des réglages |
| Bouton « Aller à » à libellé | Le bouton rond du menu, au bord de fin |
| Curseur de taille « A A », flottant au téléphone | « Réduire le texte · 100 % · Agrandir le texte » à leur place ; deux icônes au téléphone |
| « Aller à » en panneau de côté, ouvert d'office | La feuille du bas (téléphone, tablette debout) et la boîte (840 et plus), plus légères |
| Carte « Sur cette page » et carte « Marque-pages » à droite de la page | Retirées |
| Feuille « Affichage », « À propos » déplacé dedans | Retirée ; « À propos de cette édition » reste dans « Aller à » |
| Languette de reprise au centre | En haut, au bord de début |
| En salle, enseignant : rangée du haut (titre, pastille « Présenté à la classe », pilule Aller à, une ou deux pages, zoom) | Retirée : titre en tête de la colonne, ranger, focus et zoom dans la marge de la page |
| En salle, élève : titre et pastille « Page de la classe » | Retirés |
| Captures « enseignant, deux pages » et « verset montré à la classe » | Retirées (rien ne les demandait) |

Motifs interdits retirés :

| Motif | Où il était | Remplacé par |
| :-- | :-- | :-- |
| Ombre sur ce qui ne flotte pas | Le papier de la page, le papier de la lecture agrandie, les flèches, le segment choisi, la barre de l'élève | Un bord net, aucune ombre. Les ombres restent sur la feuille, la boîte, le menu du verset et la languette, qui flottent |
| Puce saturée à texte blanc | La borne de juz (médaillon violet plein, remplacé le 03/12 par un petit texte dans la marge, sans fond), le juz lu dans la grille, le numéro de la sourate lue | Fond doux, texte foncé, filet (double pour le juz) |
| Pastille teintée répétée sur chaque ligne du sommaire | Le numéro de chaque sourate dans un rond teinté | Un numéro nu |
| Barre de couleur sur un seul côté | La barre du bas avait un filet et une ombre sur son seul bord haut | Barre retirée |

Vérifiés absents : dégradé, lueur, verre, flou, petites capitales espacées, emoji. Restent, et je les signale : les
deux filets qui séparent la tête et le pied de page du texte (ils vont d'un bord du cadre à l'autre) et les deux
filets du cartouche de sourate (déjà dans l'application) ; ce ne sont pas des lèvres sur un élément actif, au
directeur de dire s'ils gênent.

## Critique finale

### Première impression
L'œil va à la page : papier blanc au bord net, cadre violet, texte noir. C'est le bon ordre. La page ressemble à un livre posé
sur une table et non à un texte flottant. La planche `40-…` montre la différence avec aujourd'hui sans commentaire.

### Usage
| Constat | Gravité | Recommandation |
| :-- | :-- | :-- |
| La languette « Reprendre » couvre la bande de tête de la page pendant quelques secondes | Mineure | Acceptable (comportement actuel, elle s'efface) ; sinon la poser dans la barre du haut |
| Sur ordinateur, « Une page » laisse du vide de chaque côté | Mineure | C'est le prix d'un affichage sans élément déplacé ; « Deux pages » reste le défaut là où elles tiennent |
| Aucun état de chargement, d'erreur ni hors ligne n'est maquetté | Modérée | Décrits dans `SPEC.md` §9 ; à maquetter si le directeur le demande |

### Hiérarchie
Titre (nom de la sourate), position, page : trois niveaux nets. Le choix de l'affichage est à sa place actuelle. Les bornes de marge sont discrètes : c'est voulu (elles ne doivent pas concurrencer le texte), mais
à 1280 le mot de la borne, dans la marge, reste petit (corrigé le 03/12 : marge de 2,0 corps, texte hors du cadre).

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
- « Aller à » ne prend plus tout l'écran ; les juz en une grille de 30, sans défiler.
- La lecture agrandie a le même papier et le même cadre que la page : elle n'a plus l'air d'un brouillon.

### Les trois priorités restantes
1. Maquetter les états (chargement, erreur, hors ligne) avant le code.
2. Faire juger l'étirement restant (23 lignes au-dessus d'un corps) et décider des polices page par page.
3. Reprendre les écrans de salle avec le lot D3, pour que la page et son habillage soient dessinés ensemble.
