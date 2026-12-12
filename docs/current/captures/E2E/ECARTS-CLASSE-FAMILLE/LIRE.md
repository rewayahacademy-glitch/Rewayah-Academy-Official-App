# ECARTS-MAQUETTES : la Classe vue par la famille (tuteur et élève adulte)

Maquette : `docs/current/REFONTE-ESPACES/famille/maquettes/classe.html` (image `classe-412` / `classe-1280` de
`docs/current/REFONTE-ESPACES/famille/captures/`). L'artefact de comparaison du 11/12 ne contient, pour la famille, que
l'Accueil (fait par #931) ; la Classe est l'écran suivant de la maquette famille (cible de « Voir la classe »). Captures :
`avant-*` et `apres-*`, 390 et 1440, page entière, clair et sombre, données fictives de
`test/features/classe_tuteur/classe_tuteur_capture_test.dart` (groupe « ecarts »), vrai routeur.

Rien n'est prouvé en production. Données fictives, jamais un vrai serveur.

## Inventaire des écarts

| # | Écart maquette / application | Traité ? |
| :-- | :--- | :--- |
| 1 | Carte de séance : la maquette pose l'état, la date, les heures et le conseil dans une zone enfoncée ; l'application les pose à plat dans la carte, et sur ordinateur la carte est « mise en avant » (teintée) | Oui : zone enfoncée au fond de page (distincte de la carte en clair et en sombre), carte blanche à toutes les largeurs |
| 2 | « Où en est Mariam » avec barre de progression, « Programme » | Déjà là (`CarteSuiviPedagogique`), invisible avec ces données fictives (aucune source) |
| 3 | « Horaire habituel », « Avant le prochain cours », « Historique récent » affichés dans la page, avec leur contenu | Non : l'application les ouvre en sous-pages (lignes de « Suivre la classe ») ; les montrer ici est une navigation et des lectures nouvelles, hors périmètre de ce lot |
| 4 | Colonne de droite à 1280 : Horaire, Avant le prochain cours, Bibliothèque et Écrire | Non, même raison ; la colonne 3/5 · 2/5 existe déjà |
| 5 | « Observer la classe » seul bouton, à droite de la carte | Non : « Rejoindre la salle avec ... » (décision D6) et « Observer la séance » restent, ordre inchangé |
| 6 | Pastille « Salle ouverte » au bout de la ligne de titre « Prochaine séance · date » | Non : le bandeau d'état (pastille partagée `PastilleEtatSeance`) reste en tête de la zone ; la date reste dans sa colonne |
| 7 | Troisième colonne « À La Mecque » | Déjà là (`HeureDouble`), absente des données fictives |
| 8 | Fil d'Ariane, rail « Famille », barre à 3 entrées, cloche | Non : coquille, hors lot |

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| Carte de séance, ordinateur et tablette | Surface « mise en avant » teintée → surface de carte, comme au téléphone | Maquette Classe 1280 (carte sobre) |
| État, date, heures, heure de l'enseignant | À plat dans la carte → dans une zone enfoncée (fond de page, rayon sm) ; marge intérieure 8 sur les côtés et 12 en hauteur au téléphone, 16 sinon | Maquette Classe 412 et 1280 |

Rien d'autre ne se déplace : identité de l'enseignant (avatar rond), boutons « Rejoindre » et « Observer », rubriques,
« Où en est », annonces, cartes de classe, messages, ordre des blocs. Aucun texte nouveau, aucun fichier neuf sous `lib/`,
aucune couleur en dur, aucune lèvre.

Autres écrans touchés : `CarteSeanceClasse` n'est montée que par `ClasseTuteurPage` (vérifié par recherche dans `lib/`).

Contrôle : à 1440 la carte n'est pas étirée (colonne 3/5) ; en sombre, la zone enfoncée est plus basse que la carte et se
distingue ; en clair aussi. Le test `com_rc7_lot_l_revue_test.dart` (« 14:10 Paris » sur une ligne à 320 en texte x2) a fixé la marge latérale de la zone à 8 au téléphone.
