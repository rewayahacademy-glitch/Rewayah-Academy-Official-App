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

---

# Compléments (12/12/2026)

Test : `test/features/salle/zz_captures_vue_tuteur_tablette_test.dart`. Images : `tuteur-visite-{390,1280}-0N-*.png` et `eleve-tablette-{820x1180,1180x820}-0N-*.png`.

## 1. Le vrai parcours du tuteur en visite (`EntreeObservationPage`, route `RoutesTcG.versObservation`)

Les captures `tuteur-visite-*` remplacent les anciennes `tuteur-*` (qui montaient `/salle` en rôle `guardian_observer`, un chemin que le tuteur n'emprunte pas).

| Image | Ce qu'on voit | Ce qui cloche |
| :-- | :-- | :-- |
| `tuteur-visite-390-00-vestibule` | Explication « Un aperçu de son apprentissage » (2 visites de 2 minutes, sans micro ni caméra) et « Observer maintenant » | Rien ; le bouton est atteignable |
| `tuteur-visite-390-01-en-visite-sans-document` | Bandeau violet « 01:35 restantes » et « 1/2 visite restante pour cette séance » en haut ; titre et « En direct » ; grand cadre blanc « Le support partagé par l'enseignant s'affiche ici. » ; deux vignettes (initiales P et E) ; barre Son reçu, Agrandir, Quitter | Le support est un cadre vide en permanence (voir ci-dessous) ; vignettes sans image dans la démo ; le ruban rouge en haut à droite est le bandeau « DEBUG » de la démo |
| `tuteur-visite-390-02-…-coran-presente` | Identique à 01 | **Le Coran n'apparaît jamais**, même quand la classe en présente un |
| `tuteur-visite-390-03-fin-proche-25s` | Bandeau passé au ton d'avertissement (jaune), « 00:25 » | Le changement de ton se lit surtout par la couleur ; le texte ne dit rien de plus |
| `tuteur-visite-390-04-visite-terminee` | « Durée de visite atteinte », « La séance continue… », « Il vous reste 2 visites de 2 minutes. », Retour à l'accueil | Le message dit « 2 visites » alors que le budget publié disait 1 utilisée sur 2 : le texte semble lire la politique et non le budget du serveur (à vérifier) ; la moitié basse de l'écran est vide |
| `tuteur-visite-1280-01…04` | Même composition en carte unique : bandeau pleine largeur en haut (compteur à gauche, « 1/2 visite restante » à droite), support à gauche, deux vignettes à droite, barre en bas | Bandeau étiré sur 1136 px pour deux informations (compteur et visites) très écartées ; vignettes de 240 px de haut vides ; support vide |

**Le décompte et le nombre de visites restantes sont-ils visibles pendant la visite ? Oui, tous les deux**, dans `BandeauDecompteVisite` (`lib/features/tc_observation_ui/compteur_visite.dart:52`), posé tout en haut du panneau : `panneau_observation_tuteur.dart:136-140` le crée quand `widget.parent` est vrai. Le temps restant (« 01:35 », seconde par seconde, passe au ton d'avertissement à 30 s ou moins, `compteur_visite.dart:18` et `:73`) et « 1/2 visite restante » (`visitesRestantesApres`, `compteur_visite.dart:37`) s'y lisent. Réserves : (a) il disparaît pour un observateur qui n'est pas parent (direction : texte `regardeInvisible` à la place, `panneau_observation_tuteur.dart:141-145`) ; (b) « Agrandir » garde le bandeau (commentaire `:36`) ; (c) le chiffre se repeint par le battement d'affichage, que le test coupe : à l'écran réel il avance chaque seconde, ici il est figé à la valeur publiée.

**Le Coran n'est jamais montré au tuteur** : `PanneauObservationTuteur` a un paramètre `supportPartage` (`panneau_observation_tuteur.dart:56` et `:80`, « `null` = pas encore branché »), mais `EntreeObservationPage._panneau` ne le fournit pas (`entree_observation_page.dart:961-980`, l'appel n'a aucun `supportPartage`). Le panneau affiche donc le texte d'attente à vie. Le commentaire de la classe dit lui-même qu'aucun écran ne remplit ce support (`panneau_observation_tuteur.dart:39-42`). Je n'ai pas pu simuler « Coran présenté » : le faux moteur de classe n'expose pas d'émetteur de contenu, ce qui confirme que le chemin n'existe pas.

## 2. Tablette, élève, Coran ouvert (820x1180 et 1180x820)

| Image | Ce qu'on voit | Ce qui cloche |
| :-- | :-- | :-- |
| `eleve-tablette-820x1180-01-juste-apres-ouverture` | Page pleine largeur, vignette de l'enseignante (SA) en haut à droite avec sa languette, loupe, barre en bas | La vignette et la loupe recouvrent le titre « سورة البقرة » et le début de la première ligne ; la barre recouvre le pied de page (numéro 42 partiellement) |
| `…820x1180-02-3s-plus-tard` | Vignette, loupe et barre ont disparu, page nue | **La vignette de l'enseignante s'efface au bout de 3 s** avec le reste des commandes ; plus aucun visage à l'écran |
| `eleve-tablette-1180x820-01…` | Page centrée, vignette en haut à droite, loupe à gauche d'elle (cercle blanc vide à côté), barre en bas sur la page | La barre recouvre les deux dernières lignes ; un grand rectangle blanc vide à côté de la loupe (support de l'île absente dans la démo) |
| `…1180x820-02-3s-plus-tard` | Tout a disparu hors la page | Même effacement, la colonne de gauche est vide |

D'après le code, **la vignette n'est pas posée à demeure : elle s'efface avec les commandes** : elle est dans le corps que `CommandesMasquables` enveloppe (`telephone_plein_ecran.dart:1368`, délai `AppMouvement.masquageSalle`), et l'île flottante aussi (`:625-634`, « s'efface avec elles »). **Elle peut être déplacée et repliée par la personne** : `VignetteAimantee` (`telephone_plein_ecran.dart:1988`) se déplace au doigt et à la souris, s'aimante au coin le plus proche (`CoinVignette`, `:1972`), se range en la glissant au-delà d'un bord (`rangeable`, `:2020`) en laissant une `LanguetteBord` (`:2028`), et une poignée « Ranger la vidéo de … » la range d'un appui. Mesures du lot : l'élève en mode standard peut la ranger (`rangeable: cote || vue.role != RoleSeance.guidee`, `:1803`) ; en Interface guidée sur téléphone elle ne peut pas être rangée. Les coins permis sont restreints en haut à droite (et bas à gauche sur les côtés, `:1788-1795`).

## 3. Le bandeau « À vous de réciter » et « appel de l'enseignant », à 1280

- **Widget qui le pose** : la `DynamiqueChrono` (`lib/features/salle_seance/dynamique_chrono.dart:64`), dont `blocAlerte` (`:478-560`) est le bloc d'alerte (titre, détail, clé `dynamique-chrono-alerte`), posée dans une `ZoneChrono` (`:822`). Les alertes sont créées par `SeanceVivante._annoncerParole` (`lib/features/salle/seance_vivante.dart:247-285`, « C'est à vous de réciter », clé `aVousTitre`) et `alerteAppelRecu` (`pilote_dynamique.dart:1008`, « Votre enseignant vous appelle »).
- **Pourquoi toute la largeur** : la zone est montée dans `telephone_plein_ecran.dart` avec `largeur: z.maxWidth` d'un `LayoutBuilder` (`:652-654` et `:1319-1326`) et une marge de `AppSpacing.lg` de chaque côté : elle prend donc toute la largeur de l'écran, sans plafond, y compris à 1280. Seule la salle de l'ordinateur enseignant la contraint à sa colonne (`salle_ordinateur.dart:1675`, `enPlace: true`). Constaté sur l'image ; lecture du code, pas vérifié par un test ciblé.
- **Son ou animation à l'arrivée** : oui pour le son, à demi pour l'animation. L'appel recu lance `SonnerieAppel` (`seance_vivante.dart:292-298`, 3 répétitions espacées de `AppMouvement.sonnerieAppelEspace`, `signal_rappel.dart:47-96`) : vibration plus son d'alerte du système hors navigateur (`signal_rappel_natif.dart:8-20`), vibration plus bip Web Audio dans un navigateur une fois la page touchée (`signal_rappel_web.dart:47`). « À vous de réciter » joue le même signal une fois (`_jouer()`, `seance_vivante.dart:269`). Un toucher de la barre coupe la sonnerie. Pas de fichier audio ni de `AudioPlayer` pour ces deux alertes (les `AudioPlayer` de `lib/` servent à l'essai du matériel, à la fin de séance et aux vocaux). Animation : la barre se déplie par-dessus et l'alerte annonce un nœud lu à voix haute (`liveRegion`) ; aucune animation propre à l'arrivée de l'état récitation n'a été trouvée, hors celle de dépliage de la barre.
