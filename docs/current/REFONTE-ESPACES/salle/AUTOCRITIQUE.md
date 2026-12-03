# D3, salle : autocritique

Méthode : la grille de la compétence `design:design-critique` (première impression, utilisabilité, hiérarchie, cohérence,
accessibilité), appliquée à mes propres captures, puis les règles de mouvement de `emil-design-eng`. **Une note que je me
donne n'est pas une preuve** : seul le directeur dit si c'est bon.

Non fait : les compétences `motion-design` et `animation-vocabulary` n'ont pas été chargées ; les références Meet, Zoom et
Teams sont citées de mémoire, sans capture du jour.

## Reprise du 03/12 au soir : ma première version était fausse sur le fond

Le directeur : « tu déplaces des choses que je n'ai pas dit de déplacer comme la barre des actions sur web, son emplacement
actuel est bon ; ce sont les détails que j'ai cités qui grincent ». Il a raison : j'avais redessiné la disposition au lieu de
corriger les détails. Les notes ci-dessous (6,5 puis 8) portaient sur cette version et **ne valent plus**. Je ne me redonne
pas de note : la seule mesure est la table de `SPEC.md` §0, où chaque changement a sa phrase.

**Remis à sa place actuelle** (détail dans `EMPLACEMENTS-ACTUELS.md`) : la colonne des commandes de l'ordinateur, le panneau
« Élèves », le panneau de la Bibliothèque à droite, l'île flottante en haut au centre au téléphone, les six cases de la barre
du bas avec la Bibliothèque sous « Plus », la ligne « Visite de contrôle possible. », « En salle » chez l'élève, la barre du
chrono qui ne rétrécit plus pendant la lecture, le moment de l'arche à l'entrée.

**Retiré pour l'interdit du 03/12 (« pas de générique IA »)**, vérifié par recherche dans le CSS (plus aucun `gradient`,
`box-shadow` ni `blur(` hors du dessin de Praxis) puis à l'œil sur les captures :

| Motif interdit | Ce que j'ai retiré |
| :-- | :-- |
| Dégradés | Sur les avatars, les couvertures des documents, l'aperçu de l'avant-salle |
| Lueurs, flou, ombres sur ce qui ne flotte pas | Ombres de la page, de la pancarte, du cadre, de la barre du chrono ; lueur du pointeur ; lueur derrière Praxis ; flou du texte d'un événement |
| Pastille saturée à texte blanc | « partagé » en violet plein : teinte pâle, texte sombre |
| Icône répétée sur chaque ligne, cartes identiques à icône en tête | Icônes des lignes du détail de la barre ; icônes des trois vérifications de l'avant-salle (une seule liste à filets) |
| Petit titre au-dessus d'un titre | « Le saviez-vous ? » au-dessus de l'anecdote : dans la phrase |
| Faux noms | Les prénoms inventés : « Élève A » à « Élève E », « votre enseignant » |
| La lèvre (bord coloré sur un côté) | Aucune trouvée ; rien à retirer |

**Drapeaux** : posés puis retirés le même soir sur décision du directeur (aucun dans la salle).

**Marque** (« ne supprime pas non plus tout le branding de marque, l'arche, le logo quand c'est nécessaire ») : le moment de
l'arche revient à l'entrée, et le symbole reste sous la pancarte pendant l'attente. Les tracés sont ceux de
`assets/brand/logo/violet/symbole-plein.svg`, copiés mot pour mot ; aucun logo sur une page du Coran.

**Non prouvé** : je n'ai pas fait tourner l'application ; l'écran actuel de l'élève sur ordinateur vient d'une capture du
11/11.

## Premier passage (version déplacée, caduque) : 6,5 sur 10

| Constat (sur les captures) | Gravité | Correction faite |
| :-- | :-- | :-- |
| La phrase d'un événement était coupée au téléphone (« Un élève rejoint la s… », « Pause de 10 … ») | Forte | Formes courtes : « +1 » et le prénom, « −1 » et le prénom, « Pause 10 min ? », « Reconnexion en cours… » |
| Pendant la pause, la page se voyait encore sous le voile et la barre était estompée | Forte | Voile opaque ; la barre passe au-dessus de la scène de pause |
| La pancarte cachait la bouche de Praxis | Moyenne | Pancarte descendue ; les mains sur son bord, les pieds derrière |
| Sur ordinateur, l'en-tête de l'avant-salle collait l'heure et le nom | Moyenne | En-tête sur deux lignes |
| Boutons Oui / Non de 30 points et « Partager » de 34 : trop petits pour un doigt | Moyenne | 36 dans une barre de 44, 40 dans une capsule de 48 ; dans Flutter la zone de toucher fait 48 |
| La légende des maquettes recouvrait la barre d'actions | Faible | Légende hors du cadre |
| Deux drapeaux par personne (précision du 03/12) absents | Moyenne | Deux pastilles, origine puis résidence |

## Second passage (version déplacée, caduque) : 8 sur 10

**Première impression.** L'œil va à la page, puis à la rangée du haut : c'est l'ordre voulu. Le « vide » au-dessus du
mushaf est occupé. Aucune information n'est dite deux fois sur un même écran.

**Utilisabilité.**

| Constat | Gravité | Suite |
| :-- | :-- | :-- |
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
