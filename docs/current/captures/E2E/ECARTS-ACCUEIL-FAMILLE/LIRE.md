# ECARTS-MAQUETTES : Accueil de la famille (tuteur et élève adulte)

Maquettes : `docs/current/REFONTE-ESPACES/famille/maquettes/accueil.html` (images 412 et 1280 de la comparaison
https://claude.ai/artifact/3m1F5pVNKDeosu2zjiCKb1). Captures : `avant-*` et `apres-*`, 390 et 1440, page entière, clair et
sombre, données fictives du test `test/features/accueil_famille_capture_test.dart` (groupe « ecarts »), vrai routeur.
Seule la disposition et le style bougent ; contenus, couleurs de profil, actions, paiement, navigation restent (décision du
directeur du 04/12). Premier écran de la famille dans l'ordre de l'artefact.

Rien n'est prouvé en production. Captures faites sur des données fictives, jamais sur un vrai serveur. Les captures de
l'artefact datent du 11/12, avant le lot L2 (pile « À faire », deux colonnes) : une partie de l'écart qu'elles montrent
était déjà corrigée ; l'inventaire ci-dessous est celui de l'application au 12/12.

## Inventaire des écarts

| # | Écart maquette / application | Traité ? |
| :-- | :--- | :--- |
| 1 | Ordinateur : la carte de séance est une carte « mise en avant » avec « Prochaine séance », l'heure en très grand chiffre, un filet sous l'identité ; la maquette 1280 pose la même zone enfoncée qu'au téléphone : date en titre, pastille d'état au bout de la ligne, « Chez vous / Durée » côte à côte, ligne d'état, conseil d'appareil dedans | Oui |
| 2 | Zone enfoncée presque invisible en sombre (`surfaceSunken` 262534 contre carte 272734) | Oui : la zone prend `surfaceCanvas`, plus bas que la carte, en clair comme en sombre |
| 3 | « Rejoindre avec Mariam » dans la carte de la séance, à côté de « Voir la classe » | Non : décision ouverte du directeur (F-15 de `L2-ACCUEIL-FAMILLE.md`, « jamais un bouton dans la carte-lien ») ; le bouton reste dans sa carte au-dessus |
| 4 | Troisième cellule « À La Mecque 15:45 » | Déjà là : `HeureDouble` l'affiche quand l'heure de l'enseignant est lue (absente des données fictives) |
| 5 | Pastille « Photo à fournir », monogramme teinté, cercles colorés par profil dans le sélecteur, « Mariam / Classe An-Nour » | Non : dépend d'un lot serveur (règle de photo) ; monogramme teinté = carré/teinte derrière un avatar, interdit (AVATAR-1) ; couleur de profil gardée |
| 6 | « Réseau élève / enseignant : Bon » dans « Dernière séance » | Non : dépend d'un lot serveur (F-29, rien ne le mesure) |
| 7 | « Avant le prochain cours » : lignes avec précision (« Bibliothèque · Les 28 lettres, page 9 ») | Non : dépend d'un lot serveur (la précision n'est pas dans le contrat) |
| 8 | Titre « À faire » avec compteur, paiement « Payer », « Aucun appareil prêt » | Déjà en place (L2, pile `PileAFaire`), non visibles avec ces données fictives |
| 9 | « Finances de Mariam / Solde, prochain paiement, mouvements » | Existe (« Finances d'Élève A1 ») ; texte du sous-titre inchangé |
| 10 | Rangée de profils : état court sous le prénom, point d'état | Déjà en place |
| 11 | En-tête (loupe, cloche), rail (Accueil, Famille), barre du bas à 3 entrées | Non : coquille, hors de ce lot (les onglets Accueil · Messages · Suivi · Compte sont validés) |
| 12 | Bascule de thème dans l'en-tête | Non : coquille |

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |
| Carte de séance, ordinateur et tablette | Carte teintée « mise en avant », titre « Prochaine séance », grande heure, filet → carte blanche comme au téléphone, zone enfoncée (date, pastille, heures côte à côte, ligne d'état, conseil d'appareil dedans) | Maquette Accueil 1280 |
| Zone enfoncée, sombre | Presque invisible → fond de page, distincte de la carte | Contrôle de lisibilité du lot |

Rien d'autre ne se déplace : bouton « Rejoindre » et sa carte, « Voir la classe », bibliothèque, pile « À faire », alertes,
finances, ordre des blocs. Aucun texte nouveau, aucun fichier neuf sous `lib/`, aucune couleur en dur, aucune lèvre.

Retiré : `_HeuresLarges` (grande heure) et le paramètre `compact` de `BlocSeance` ; la clé `tuteur.accueil.prochaineSeance`
reste dans les libellés (plus lue par cet écran).

Autres écrans touchés : `BlocSeance` et `CarteClasseSeance` ne sont montés que par l'Accueil du tuteur et de l'élève
adulte (vérifié par recherche dans `lib/`).

Contrôle : à 1440, aucune carte étirée (colonne de gauche 3/5, droite 2/5) ; en sombre, carte, zone enfoncée et page se
distinguent.
