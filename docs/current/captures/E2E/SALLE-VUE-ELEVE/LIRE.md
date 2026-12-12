# Salle : ce que voit l'élève et le tuteur (constat du 12/12/2026)

Vraie `SallePage`, vraies polices, données de démonstration, faux moteur. Aucun code modifié. Test :
`test/features/salle/zz_captures_vue_eleve_test.dart` (saute sans `CAPTURE_DIR`).
Préfixe `eleve-390` ou `eleve-1280`, puis thème (`clair`/`sombre`) ou numéro d'état. Toutes les images ont été regardées une à une, sauf les doublons sombres des états 3 à 8 qui n'ont pas été produits (demande : sombre pour 1 et 2 seulement).

## Ce qui n'existe pas dans le code
- **Main levée de l'élève : aucun état.** Pas de bouton, pas de message. Seul existe l'appel de l'enseignant vers l'élève (04d) et la file de récitation côté enseignant. Non inventé.
- **Barre « rétractable » dépliée/repliée** : ce qui existe est la barre de commandes (micro, caméra, raccrocher) qui s'efface seule après 2 s et revient au toucher de la page (03a/03b/03c). Pas de menu « Plus » chez l'élève.
- **Praxis en pause** : existe (06), mais la « file de récitation » n'a pas d'écran élève distinct : l'élève reçoit seulement la fenêtre « C'est à vous de réciter » (07).
- **Tuteur : aucune interaction** (hors « Quitter »). Il ne peut ni toucher la page, ni parler, ni commander.

## Tableau

| Image | Ce qu'on voit | Ce qui cloche |
| :-- | :-- | :-- |
| `eleve-390-clair-01-entree-sans-document` | Trois cartes vidéo (enseignante, Ilyes, Vous) empilées, barre micro/caméra/raccrocher | Mention « Visite de contrôle possible. » affichée à l'élève (elle parle d'une visite, pas de lui) ; trois cartes vidéo vides sombres (démo) ; vide de 60 px avant la première carte |
| `eleve-1280-clair-01-entree-sans-document` | Trois cartes en ligne, barre centrée en bas | Grand vide au-dessus et sous les cartes ; une forme claire fantôme (halo) passe derrière la carte du milieu ; même mention « Visite de contrôle possible. » |
| `eleve-390-sombre-01-…` / `eleve-1280-sombre-01-…` | Même écran en sombre | Lisible ; contraste des légendes correct ; mention « Visite… » pâle sur fond sombre (faible) |
| `eleve-390-clair-02-coran-ouvert` | Page 42 plein écran, capsule de l'enseignante en haut à droite avec chevron, barre en bas | La capsule cache l'en-tête de la page (sourate, hizb) et le début de la première ligne ; la barre cache la dernière ligne (les derniers mots du verset 256 sont coupés par les boutons) ; points verts « … » sur la caméra se chevauchent avec le texte ; **l'élève ne se voit plus** et ne voit pas Ilyes (seule l'enseignante est montrée) |
| `eleve-1280-clair-02-coran-ouvert` | Page centrée, enseignante à droite (carte 270 px), loupe, barre en bas à droite | Colonne gauche vide à 95 % (seule la mention « Visite… ») ; la carte de l'enseignante est grande, mais la page est étroite (570 px) ; la loupe flotte seule sans libellé ; pas de vue de soi |
| `eleve-390-sombre-02-…` / `eleve-1280-sombre-02-…` | Page claire (papier) dans une salle sombre | Éblouissement fort (page très claire au centre d'un fond sombre) ; même chevauchement capsule/en-tête et barre/dernière ligne |
| `eleve-390-clair-03a-barre-depliee` | Île « Reste 37:57 » large en haut + barre en bas | **L'île cache les trois premières lignes de la page** (sourate, hizb, début du texte) : en-tête illisible |
| `eleve-390-clair-03b-barre-repliee-apres-2s` | Île et barre effacées, page nue | Correct ; mais rien n'indique comment ramener les commandes (aucun repère visible) |
| `eleve-390-clair-03c-toucher-page` | Après toucher : île et barre reviennent | Identique à 03a : même masquage de l'en-tête |
| `eleve-390-clair-03d-ile-depliee-ok` | Île ramenée à une pilule « Reste 37:59 » | La pilule masque toujours l'en-tête de la sourate à gauche et se superpose au repère de page ; pas de libellé de ce qu'elle déplie |
| `eleve-390-clair-03e-capsule-depliee` | Après toucher du chevron : la capsule disparaît | **La capsule vidéo de l'enseignante et son chevron disparaissent sans aucune poignée visible** pour les rappeler (à confirmer : la capture est prise 700 ms après) |
| `eleve-1280-clair-03a/03b/03c`, `03d` | Île en pilule en haut à gauche, barre en bas à droite | 03a : île et mention empilées dans une colonne gauche vide ; 03d : mêmes défauts qu'au téléphone ; la barre est collée au bord bas (24 px) |
| `eleve-390-clair-04b-micro-ouvert` | Micro actif : bulle « ouverte » (micro et trois points) en haut à gauche, points verts sur micro et caméra | La bulle blanche couvre l'en-tête de la page et touche la capsule ; les points verts masquent partiellement les icônes ; **aucun texte** n'explique « micro ouvert » |
| `eleve-1280-clair-04b-micro-ouvert` | Bulle micro à gauche, barre à droite | Bulle isolée dans la colonne gauche, loin de la barre qu'elle représente |
| `eleve-390-clair-04c-camera-eteinte` | Caméra barrée, page ouverte | Le seul signe de caméra éteinte est l'icône barrée, pas d'étiquette |
| `eleve-1280-clair-04c-camera-eteinte` | Idem à 1280 | Idem |
| `eleve-390-clair-04d-appel-enseignant` | Fenêtre « Votre enseignant vous appelle » avec « Regardez l'écran… » | La fenêtre couvre cinq lignes de la page (toute la sourate et trois lignes de texte) ; aucun bouton pour répondre (texte seul) |
| `eleve-1280-clair-04d-appel-enseignant` | Idem sur toute la largeur | **Bandeau étiré sur 1240 px** pour 2 lignes de texte ; masque le haut de la page ; vide à droite |
| `eleve-390-clair-05-trait-enseignant` | Un trait gris-bleu de l'enseignant traverse la page | Le trait est fin, gris sur fond crème (contraste faible) ; **il coupe une ligne de texte sans le surligner** ; île « Reste » toujours au-dessus |
| `eleve-1280-clair-05-trait-enseignant` | Idem | Même constat ; le trait est plus lisible mais reste gris, de la couleur du texte (peu distinct) |
| `eleve-390-clair-06a-pause` / `06b` (3 s plus tard) | Praxis et sa pancarte, « La séance est en pause », « Reprise à 05:47 », barre en bas | Île de pause bien lisible ; **pancarte et Praxis occupent 40 % de l'écran** (correct) ; « Reprise à 05:47 » est une heure de la démo ; la mention « Visite de contrôle possible. » flotte sous l'île sans rapport avec la pause ; entre 06a et 06b la pancarte a bougé (animation OK) |
| `eleve-1280-clair-06a` / `06b` | Praxis centré, île étirée sur toute la largeur | **L'île de pause fait 1240 px de large** pour une ligne de texte et un compteur (règle du directeur : jamais une carte de téléphone étirée) ; grand vide autour de Praxis |
| `eleve-390-clair-07-recitation-moi` | Fenêtre « C'est à vous de réciter : ouvrez votre micro » | Cache les 4 premières lignes de la page (justement celles que l'élève doit réciter) ; le point violet n'a pas de légende ; **aucun bouton « ouvrir le micro »** dans la fenêtre, il faut le chercher dans la barre en bas |
| `eleve-1280-clair-07-recitation-moi` | Fenêtre étirée, carte « Récite / Vous » à gauche, page à droite | Bandeau étiré sur toute la largeur et cachant les 3 premières lignes ; la carte « Vous » avec avatar « Y » est bien repérée (étiquette « Récite ») ; la caméra est barrée dans la barre, donc l'élève qui récite n'est pas vu |
| `eleve-390-clair-08a-guidee-coran` (enfant) | Page ouverte, deux gros boutons (micro, raccrocher), capsule | **Aucun bouton caméra** (retiré) ; la barre cache toujours la dernière ligne ; l'écran est quasi identique au mode standard : ni texte plus grand, ni simplification de la page |
| `eleve-390-clair-08b-guidee-entree` | Trois cartes, deux boutons | Cartes plus larges ; pas de caméra non plus |
| `eleve-390-clair-08c-guidee-micro-ouvert` | Bulle micro + point vert sur le micro | La bulle recouvre l'en-tête, comme en standard |
| `eleve-1280-clair-08a/08b/08c` | Idem à 1280 | Barre étroite à droite, énormes vides ; boutons un peu plus grands (72 px) ; aucune différence de contenu avec le mode standard |
| `tuteur-390-clair-01-entree` | Fond sombre, « En direct », trois cartes (enseignante, Yasmine, Ilyes), bandeau « Vous assistez au cours. Vous n'êtes pas entendu. », bouton Quitter | **Aucune barre micro/caméra** (voulu) ; la mention « Visite de contrôle possible. » est collée sous le bandeau violet (elle double l'information) ; fond sombre alors que la salle de l'élève est claire ; seul « Quitter » est actionnable |
| `tuteur-390-clair-02-coran-ouvert` | **Identique à l'entrée** : trois cartes, pas de page | **Le tuteur ne voit jamais le Coran présenté** (l'élève le voit). Si c'est voulu, rien ne le dit ; sinon c'est un défaut majeur : le parent vient voir la leçon et ne voit pas la page |
| `tuteur-1280-clair-01-entree` / `02-coran-ouvert` | Trois cartes sur une ligne, bandeau étiré sur 1280 px, Quitter | Même défaut (Coran invisible) ; **bandeau d'information étiré sur toute la largeur** ; cartes vides ; grand vide haut et bas |

## Ce que le tuteur peut ou ne peut pas toucher
Il ne peut que **Quitter** (aucun micro, aucune caméra, aucune page, aucune commande). Il voit les vidéos des trois participants, pas le support partagé.

## Réserves sur le constat
- Les cartes vidéo sombres vides et le « Reste 37:57 » viennent du harnais de démonstration (faux moteur, pas de flux vidéo, chrono simulé) ; ce n'est pas un défaut de l'application.
- Dans les états tirés du harnais « chrono » (03, 04c/d, 06, 07), la caméra est éteinte par construction et les cartes « Vous » / Ilyes n'apparaissent pas quand la page est ouverte.
- Les captures ne montrent pas le temps réel (fondus, animations) : les durées sont simulées.
