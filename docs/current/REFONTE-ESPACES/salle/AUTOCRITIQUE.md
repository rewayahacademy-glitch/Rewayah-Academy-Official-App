# D3, salle : autocritique

Méthode : la grille de la compétence `design:design-critique` (première impression, utilisabilité, hiérarchie, cohérence,
accessibilité), appliquée à mes propres captures, puis les règles de mouvement de `emil-design-eng`. **Une note que je me
donne n'est pas une preuve** : seul le directeur dit si c'est bon.

Non fait : les compétences `motion-design` et `animation-vocabulary` n'ont pas été chargées ; les références Meet, Zoom et
Teams sont citées de mémoire, sans capture du jour.

## Premier passage : 6,5 sur 10

| Constat (sur les captures) | Gravité | Correction faite |
| :-- | :-- | :-- |
| La phrase d'un événement était coupée au téléphone (« Un élève rejoint la s… », « Pause de 10 … ») | Forte | Formes courtes : « +1 Amina », « −1 Idris », « Pause 10 min ? », « Reconnexion en cours… » |
| Pendant la pause, la page se voyait encore sous le voile et la barre était estompée | Forte | Voile opaque ; la barre passe au-dessus de la scène de pause |
| La pancarte cachait la bouche de Praxis | Moyenne | Pancarte descendue ; les mains sur son bord, les pieds derrière |
| Sur ordinateur, l'en-tête de l'avant-salle collait l'heure et le nom | Moyenne | En-tête sur deux lignes |
| Boutons Oui / Non de 30 points et « Partager » de 34 : trop petits pour un doigt | Moyenne | 36 dans une barre de 44, 40 dans une capsule de 48 ; dans Flutter la zone de toucher fait 48 |
| La légende des maquettes recouvrait la barre d'actions | Faible | Légende hors du cadre |
| Deux drapeaux par personne (précision du 03/12) absents | Moyenne | Deux pastilles, origine puis résidence |

## Second passage : 8 sur 10

**Première impression.** L'œil va à la page, puis à la rangée du haut : c'est l'ordre voulu. Le « vide » au-dessus du
mushaf est occupé. Aucune information n'est dite deux fois sur un même écran.

**Utilisabilité.**

| Constat | Gravité | Suite |
| :-- | :-- | :-- |
| La barre réduite (pendant la lecture) est petite : la personne peut ne pas deviner qu'un toucher ramène tout | Moyenne | Le toucher sur la page ramène tout aussi ; à essayer sur un vrai téléphone avec un enfant |
| « Amener la classe ici » et « Revenir à la page de la classe » : le second geste est sur un appui long, peu découvrable | Moyenne | Question au directeur : deux boutons dans la capsule en état d'écart ? |
| Chez l'élève, « +1 Un élève » est peu utile | Faible | Question 1 au directeur |
| Sur ordinateur, la barre dynamique dans la colonne est moins vivante qu'au téléphone | Faible | Assumé : sur ordinateur rien ne manque de place, donc rien ne se déplie par-dessus |

**Hiérarchie.** Le temps est le texte le plus fort de la barre ; l'événement vient après un trait ; les boutons sont à
droite. Pendant la pause, le compte à rebours domine, puis la phrase de Praxis, puis l'heure de reprise.

**Cohérence.** Mêmes formes dans les deux thèmes ; la couche des commandes est sombre dans les deux (règle existante).
Violet = fermé (inchangé) ; lavande = vivant (voix, halo) ; ambre = faible ; corail = coupé, toujours avec une icône et des
mots.

**Accessibilité.** Cibles : boutons de la barre d'actions 58 × 56, barre 44 de haut (toute sa surface se touche), capsule
48. Contraste : textes secondaires vérifiés à l'œil seulement, **pas mesurés**. Mouvement réduit : prévu dans la maquette
(tout s'arrête, l'information reste). Arabe, texte agrandi, lecteur d'écran, Interface guidée : **spécifiés, pas dessinés**.

**Mouvement** (grille `emil-design-eng`).

| Avant | Après | Pourquoi |
| :-- | :-- | :-- |
| Tout animer en même temps | La largeur de la barre d'abord, le texte en fondu 80 ms après | Une seule chose bouge à la fois |
| Entrée et sortie de même durée | La barre d'actions sort plus vite qu'elle n'entre | La sortie ne doit pas retenir le regard |
| Courbe par défaut | Courbes de sortie franches, ressort sans rebond | Réponse immédiate, pas de mollesse ; ni rebond ni secousse (décision du 11/11) |
| Apparition depuis zéro | Fondu avec un léger glissement, jamais une échelle nulle | Rien n'apparaît de nulle part |
| Halo, anneau du micro | Opacité et échelle seulement | 60 images par seconde, jamais de flou ni d'ombre animés |

## Ce qui reste faible, dit franchement

1. Praxis est en aplats HTML, sans le volume du dessin de référence : sa pose avec la pancarte et le cadran est une
   intention, pas un dessin final. Les huit gestes à créer doivent être dessinés dans le vrai Praxis et montrés.
2. La page du Coran est un gabarit vide : l'équilibre réel entre la rangée du haut et une vraie page n'est pas jugé ici.
3. Aucun essai sur un petit téléphone (360 × 640), où la barre d'actions recouvre le bas de la page : c'est là que
   l'effacement compte le plus.
4. Les textes de Praxis pendant la pause sont les miens : l'humour est à valider par le directeur, phrase par phrase.
5. Les seuils nouveaux (8 s avant d'annoncer une sortie, 5 s pour remonter, 60 s entre deux phrases) sont raisonnés, pas
   mesurés sur un vrai réseau.
6. La maquette anime la largeur de la barre ; dans Flutter ce sera un ressort sur la forme, à juger sur l'appareil.
