# Espace de l'enseignant : autocritique des maquettes (lot D2, 03/12/2026)

**Ce qui est faux, inconnu ou non prouvé, d'abord.**

- Les notes ci-dessous sont **les miennes**, données sur mes propres maquettes : ce n'est pas un test avec un
  enseignant, et pas l'avis du directeur. Une note de 8 veut dire « je ne vois plus de défaut bloquant », rien de plus.
- Les contrastes ne sont **pas mesurés** par un outil ; je les juge à l'œil sur les captures.
- Les maquettes sont du HTML statique : aucun geste (bascule grille / liste, filtre, feuille) n'est fonctionnel au-delà
  des liens entre pages. Le mode sombre n'est capturé que pour Aujourd'hui (412 et 1440).
- Je n'ai pas regardé une à une les 59 captures : j'ai regardé chaque écran à au moins une largeur de téléphone et une
  d'ordinateur, et je m'appuie sur les mesures automatiques pour le reste.

Méthode : grille `design:design-critique` (première impression, utilisabilité, hiérarchie, cohérence, accessibilité),
sur les captures Playwright de `captures/`, à 412, 820, 1280 et 1440.

## 1. Mesures automatiques (`captures/MESURES.txt`)

| Contrôle | Résultat sur 59 captures |
| :-- | :-- |
| Débordement horizontal | Aucun |
| Carte la plus large à 1280 et 1440 | 576 et 736 ; 800 pour l'état d'erreur (à la limite de B5, pas au-dessus) |
| Bouton le plus large sur ordinateur | 240 (limite B5 : 640) |
| Bouton le plus large à 820 | 386 (feuille de remplacement) |
| Carte étirée sur toute la largeur à 1280 ou 1440 | Aucune : contenu utile de 1120 à 1184, toujours en deux colonnes au moins |

## 2. Note par écran

| Écran | Première impression (2 s) | Ce qui a été corrigé en cours de route | Ce qui reste | Note |
| :-- | :-- | :-- | :-- | :-- |
| Aujourd'hui | L'œil va à la carte de la séance puis à « Rejoindre la salle » : c'est le bon ordre | Au téléphone, la pastille d'état écrasait le titre ; le bouton « Faire le point » écrasait son texte ; les visages s'empilaient en colonne | « Avant de rentrer » porte quatre lignes : dense à 412. La ligne des revenus est peut-être de trop ici | 8,5 |
| Remplacement | Le bandeau se lit avant la séance ; « J'accepte » est le seul bouton plein de la feuille | Feuille du bas remplacée par une feuille latérale dès 840 | L'état « un autre a accepté avant vous » est décrit, pas dessiné | 8 |
| Classes, grille | Quatre cartes distinctes par leur couleur ; « Commun » clairement à part | La barre du bas apparaissait au milieu de la capture pleine page | À 1280, deux cartes par rangée seulement : correct pour 4 classes, à revoir au-delà de 8 | 8,5 |
| Classes, liste | Une table lisible | Colonnes coupées à 1280 : réduites à quatre ; « à faire » passé sous le nom | À 412 la table perd l'horaire habituel | 8 |
| Dossier d'une classe | L'en-tête coloré dit « Classe An-Nour » avant tout le reste | Titre en double supprimé ; matricule qui se coupait ; fil d'Ariane remonté sur la ligne des outils | Sept ancres : à 412 elles défilent en largeur (seule exception au « tout visible ») | 8,5 |
| Fiche d'un élève | Cinq questions, cinq cartes ; on lit « où il en est » en premier | Les cartes allaient en une colonne étroite : mises par deux | Les carrés de présence ne sont distingués que par la couleur : il faut une forme ou une lettre. Deux cartes ont un vide en bas à 1280 | 8 |
| Bibliothèque | « Reprendre où vos classes se sont arrêtées » en premier | Glyphe arabe illisible remplacé par « قرآن » | Les vignettes sont des aplats, pas de vraies couvertures | 8 |
| Messages | La puce « Filtré sur la Classe An-Nour · Tout afficher » se voit tout de suite | Rien de notable | À 412 seule la liste est montrée, pas le fil ouvert | 8 |
| Revenus | Le total, puis par classe, puis la règle | Total faux corrigé (83,25 $, 12 h 30) | Les contradictions avec le guide (P1 à P3) ne sont pas tranchées : la page suit `DECISION-TARIFS` | 8 |
| Chargement | La forme de la page est là, sans saut | Rien | Praxis absent (lot C6) | 8 |
| Aucune classe | Une phrase vraie et un geste | La colonne « Commun » montrait des élèves et des documents qui n'existent pas : réduite à la Bibliothèque | Rien | 8 |
| Aucune séance | La prochaine séance prend la place | Rien | Rien | 8 |
| Erreur | La cause et « Réessayer » | Rien | Carte de 800 de large, seule sur sa rangée : à la limite de B5 | 8 |
| Hors ligne | Bandeau et bouton désactivé avec sa raison | Rien | L'heure de la dernière lecture est un exemple | 8 |

## 3. Critère de fin du lot

| Critère | Verdict | Preuve |
| :-- | :-- | :-- |
| La classe se distingue au premier coup d'œil de ses éléments secondaires | Oui, à mon avis | `captures/classe-1440.png` : en-tête coloré seul de son poids ; travail à gauche, accompagnement à droite |
| Aucun doublon de messagerie | Oui dans les maquettes | Aucune entrée dans Classes ; « Échanges » du dossier est un lien vers `messages.html` filtré |
| Aujourd'hui a une hiérarchie évidente | Oui, à mon avis | `captures/aujourdhui-1440.png`, `aujourdhui-412.png` |
| Aucune carte étirée à 1280 et 1440 | Oui, mesuré | `captures/MESURES.txt` |
| PR en brouillon ouverte | Voir le rapport | |

## 4. Écarts assumés

1. **Écrans non dessinés** : Compte, « Tous mes élèves », point de fin de séance, panneau de la cloche, réglages de la
   classe, fil de message ouvert au téléphone, état « remplacement déjà pris ».
2. **Mode sombre** : seulement Aujourd'hui.
3. **Défaut de capture** : sur les captures pleine page d'ordinateur, le fond de la barre latérale s'arrête à 900 px
   (elle fait la hauteur de l'écran, pas de la page). Dans un navigateur elle reste collée ; ce n'est pas le rendu réel.
4. **Drapeaux** : voir `docs/current/DECISION-DRAPEAUX-2026-12-03.md` (directeur, 03/12/2026) : aucun drapeau sur un avatar ; un seul drapeau, dans le détail d'un profil, avec le nom du pays écrit ; un seul pays, celui du fuseau horaire.
5. **Accessibilité** : cibles de 44 px au moins sur les lignes et les boutons ; les pastilles de filtre font 36 px de
   haut : à porter à 44 dans le code. Présence par la couleur seule (voir la fiche de l'élève).
6. **Données** : plusieurs informations montrées n'ont pas de source serveur (`ARCHITECTURE.md` §12).
7. **Sources** : articles de NN/g cités par titre, adresses non ouvertes.

## 5. Reprise du 03/12/2026 (21 h 25, puis interdits visuels)

Deux fautes de ma part, corrigées : j'avais **déplacé des éléments sans demande** (barre latérale, en-tête, colonne de
droite du dossier de classe, Communauté) et j'avais employé des **tics génériques** que le directeur interdit (lèvre,
icônes dans un carré teinté, ombres partout). Détail : `ARCHITECTURE.md` §0.2 et §0.4. Les sections 2 à 4 ci-dessus
décrivent l'état d'avant la reprise sur ces points ; les captures et `MESURES.txt` sont ceux d'après.

Après la reprise : 58 mesures, aucun débordement ; carte la plus large à 1280 et 1440 : 800 (état d'erreur).
Regardés après la reprise : Aujourd'hui (412, 1440), Classes (1440), dossier de classe (1280), fiche élève (1440) ;
les autres écrans n'ont pas été regardés de nouveau un à un.

Conséquence assumée : au dossier de classe, la colonne principale redevient longue et la colonne de droite courte
(les élèves seuls), comme dans l'application. Le dossier se distingue par son en-tête, plus par ses deux régions.
