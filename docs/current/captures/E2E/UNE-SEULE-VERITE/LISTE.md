# L'application qui se contredit (26/12/2026)

Suite de la relecture des écrans de #1212. Rien de neuf : les textes, cartes et lectures existaient. Chaque ligne dit ce
que la personne lisait, puis ce qu'elle lit maintenant. Joué en local ; rien n'est prouvé en production.

| N° | Qui | Avant | Maintenant |
| :--- | :--- | :--- | :--- |
| 2 | Enseignant, fiche d'un élève | « Rien de noté à renforcer » au-dessus de « À renforcer : prononciation » | Le point de fin de séance et l'ancien cahier sont lus ensemble ; le plus récent parle |
| 3 | Famille, détail d'une séance | « Compte rendu pas encore disponible » pour toujours | Les mots du point, ceux du Suivi, rien de plus (ni la note, ni un autre élève) ; « pas encore disponible » tant que le point n'est pas envoyé. Partage coupé par la direction : la phrase le dit, aucun mot du point (migration `20261226400800`) |
| 5 | Famille, travail à préparer | « Rien à préparer » alors qu'une leçon est à relire | La leçon à relire ; sans leçon écrite, la phrase du Suivi (« relire ce qui a été vu ») |
| 6 | Famille, page de la classe et Planning | La séance reportée ne se disait que sur l'accueil | La même carte, aux trois endroits |
| 7 | Enseignant, Ma journée | Une séance reportée comptée dans « cours donnés » | « Séance reportée » ou « Séance non tenue », hors du compte |
| 8 | Direction, Planning | « Enseignant absent », et « Aucune absence » en bas | « Reportée » (ou « Séance non tenue » sans élève) ; en bas, « Aucun remplacement demandé cette semaine. » |
| 9 | Direction, Journal | Des codes : `identite_modifiee`, `session_id … true` | Un titre en mots pour chaque geste relevé en production ; le détail ne montre que le motif écrit |
| 10 | Enseignant, en salle | « Connexion perdue » quand le parent entré pour son enfant quitte | La sortie de l'enfant est notée au moment du geste (migration `20261226400700`) ; minutes et paie identiques à celles d'un enfant qui quitte lui-même. À la limite exacte (la moitié du cours, 10 minutes), le geste peut changer le résultat, comme quand l'enfant quitte seul |
| 11 | Enseignant, Mes classes | Une séance déplacée ajoutait un jour de cours | L'horaire de la classe, jamais déduit des séances |
| 12 | Direction, dossier d'un élève | « N'est dans aucune classe » après « En classe, An-Nour » | La phrase dit seulement qu'aucune étape n'est lue |
| 14 | Enseignant, page de la classe | « Dernier point de fin de séance : À écrire », sans dire de quel cours | « Lundi 21 septembre · À écrire » |
| 16 | Famille, cours en direct | « Rejoindre la salle » et « Observer la séance », même poids | « Rejoindre » en bouton principal, « Observer » en second, sans rien déplacer |
| 17 | Direction, page de la classe | « Aucun geste écrit au journal » après un report | « Aucun geste de la direction sur cette classe pour l'instant. » : ce journal ne tient que ses gestes, un report se lit plus haut |
| Heure | Tous, appareil ailleurs que la ville | Trois heures pour un même cours selon la personne | L'heure de l'appareil pour chacun, dite « Heure de cet appareil », puis La Mecque (règle des trois cas) |
| Salle | Enseignant | « Fermer pour toute la classe », confirmé pendant qu'un partage part encore, ne faisait rien et ne le disait pas | La fermeture part, le partage en retard ne rouvre rien |
| Salle | Tous | Un document partagé, tableau ouvert : le tableau restait devant alors que la salle disait « La classe voit la page 1 » | Le tableau se range, chez l'enseignant et chez les élèves ; ses traits ne sont pas effacés |
| Mots | Arabe | « صف » dans quatre textes | « فصل » |

## « La salle est ouverte », après sa relecture (réunie ici, #1214)

| Point | Avant | Maintenant |
| :--- | :--- | :--- |
| 1 | L'enseignant : l'avis suivait l'heure du téléphone | L'heure du serveur, comme sa Journée |
| 2 | L'élève : « Le cours a commencé » pour une séance que personne n'a donnée | Seules les séances prévues, en préparation ou en cours se rejoignent ; l'accueil de l'élève dit le report et la nouvelle date |
| 3 | L'avis couvrait l'en-tête jusqu'à la fin du cours | Six secondes par-dessus la page, qui ne bouge pas ; puis il se replie dans le rond du Compte, qui dit la salle ouverte et y fait entrer. L'enfant a maintenant ce rond, comme les autres. Un lecteur d'écran garde l'avis jusqu'à ce qu'on le ferme |
| 5 | L'avis restait 13 minutes chez l'enseignant, 58 secondes en famille | Il s'en va à la fin prévue, à la seconde, chez tous |

Un vrai report, fait par le serveur local en pleine heure de cours : `../AVIS-SALLE-OUVERTE/eleve-seance-reportee-390.png`.

## Laissé, et pourquoi

- La mesure de la qualité de la connexion reste refusée au parent entré pour un enfant mineur : `DROIT-RELEVE-QUALITE.md`,
  point 3, écrit « rien n'est gardé pour un élève mineur ».
- Un geste nouveau, pas encore relevé en production, s'affiche par son code dans le Journal jusqu'à ce qu'on lui donne un titre.

- Le partage coupé vaut pour le détail d'une séance, pas pour le Suivi : l'historique des séances ne lit pas ce réglage, comme
  avant ce lot. À trancher : la coupure doit-elle aussi masquer le Suivi ?
- Un élève qui quitte lui-même après que la vidéo a noté sa sortie allonge encore sa présence (`quitter_salle`, non touchée).
- Un parent qui revient, puis dont la connexion coupe vraiment dans les 30 secondes ; un parent qui demande l'entrée sans entrer.

## Après la relecture des écrans (27/12/2026)

| Où | Avant | Maintenant |
|---|---|---|
| Salle de l'enseignant, l'élève quitte (seul, ou par son parent) | « La connexion de votre élève est perdue », puis « Personne n'est encore arrivé » | « {prénom} a quitté la salle » dans la scène, « Parti » dans la liste ; la présence se relit dès le départ |
| Accueil de l'élève (enfant et adulte) | la séance reportée d'un frère ou d'une sœur | les siennes seulement |
| Direction, couper le partage | « Les familles ne voient plus les comptes rendus » | ce qui se coupe : le détail des séances ; l'accueil et le Suivi ne changent pas |
| Journal, page de la classe | deux codes ; « Aucun geste de la direction » après un changement de partage | deux phrases ; le changement est dans le journal de la classe, avec sa date |
| Livres et jeux sur tablette et ordinateur, avis replié | le rond du Compte restait éteint | le même halo vert que sur les onglets |
| « Alertes utiles » de l'enseignant | « n'a pas encore rejoint » sur une séance reportée | rien |
| Sélecteur du parent, cours après minuit | « Dans 1 j » | « Demain à 00:30 » |
| Accueil de l'enfant, cours fini | « Pas de cours aujourd'hui » | « La séance est terminée. » |

## Essais existants dont l'attente a changé

- `admin_journal` : le détail d'une ligne montrait trois couples techniques ; il ne montre plus que le motif écrit.
- `mes_classes` : l'essai attendait « Lun · 20:00 », déduit d'une séance ; la classe a cours le jeudi, « Jeu · 17:00 ».
- `fiche_groupe` : « À écrire » seul devient la date du cours suivie de « À écrire » ; l'essai vérifie en plus que c'est le bon cours.
- `etat_eleve_en_salle` : une sortie voulue était rangée avec les connexions perdues ; elle a son état.
- `etat_court_compte_a_rebours` : le lendemain se dit « Demain à … », comme sur la carte, au lieu de « Dans 1 j » ; même chose dans `accueil_famille` en arabe (« غدًا »), toujours sans mot coupé à 320 ; « Demain à … » se lit deux fois, sur la carte et sous le prénom.
- `accueil_eleve`, séance reportée : l'essai pose l'élève connecté, puisque l'écran ne montre plus que les siennes.

Sortie du parent (10) essayée dans une vraie salle locale : « entré », puis « sorti » par le geste, à la seconde du bouton.
