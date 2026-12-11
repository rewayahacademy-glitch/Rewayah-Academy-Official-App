# L10 à L13 : l'espace de l'enseignant (maquettes `enseignant/*.html`)

Lots L10 à L13 de `LOTS-MAQUETTES-SUITE-2026-12-04.md`, codés le 11/12/2026 sur ordre du directeur (« finir tous les lots »).
Règle du 04/12 : on garde tous les détails existants, on ne prend de la maquette que la mise en page et le style global.

## Ce qui n'est pas tranché ou pas prouvé (en premier)

1. **Rien n'est prouvé en production.** Tests verts et captures de démonstration seulement ; la preuve est celle du directeur.
2. **Le point de fin de séance (L12, E-20) n'est pas touché.** `lib/features/cahier*` est interdit à ce lot (la PR 1E y travaille) ; les captures « avant » et « après » de `L12-point-fin-seance` sont identiques. Le mot « Cahier de transmission » reste dans le code : pas d'ordre écrit du directeur pour le changer.
3. **« Comment on le mesure » et « À quelle vitesse » (fiche de l'élève) : non codés.** Ni donnée serveur ni écran n'existent (`ARCHITECTURE.md` §12) ; rien n'est inventé. La fiche suit l'ordre « Où il en est », « Où il va », (ce qui le freine), présence, agir, avec les seules données existantes.
4. **« Avant de rentrer » (Aujourd'hui) est partiel.** Il porte « Ce qui est prévu » (seulement si la préparation est renseignée) et « Élèves ». **Absents faute de donnée :** document de la séance, test de la caméra et du micro (lot C1), visages des élèves attendus, note ambre (« n'a pas rattrapé »). La démonstration n'a pas de préparation pour An-Nour : la capture ne montre que la ligne « Élèves ».
5. **Cartes de Classes sans la matière de la maquette.** La maquette montre bande de couleur, monogramme, visages, barre « Séance 14 sur 22 », horaire hebdomadaire : le serveur ne rend ni couleur de classe, ni visages, ni progression en séances, ni horaire habituel à cet endroit. Les cartes portent ce que la liste avait déjà (prochaine séance, effectif, étape quand elle est lue, marques). **À trancher par le directeur.**
6. **Colonne « Commun » réduite à ce qui existe :** la Bibliothèque, « Me présenter aux familles » et l'entrée des Messages. Les lignes de la maquette « Tous mes élèves », « Historique des séances », « Annoncer à mes classes », « Documents des prochaines séances » n'existent pas comme entrées : non ajoutées.
7. **Doublon « Écrire à… » (E-23) : non retiré.** L'entrée de Messages de la page Classes ouvre déjà la liste des Messages (c'est un raccourci) ; celle du dossier de classe garde la possibilité d'écrire. Ce qui reste du doublon (trois entrées vers Messages) est à trancher par le directeur.
8. **« Réglages de la classe » : replié par défaut.** Pause programmée, cartes de la classe et sourates à retirer sont derrière une ligne (`LOTS` L11) ; `ARCHITECTURE.md` §0.2 notait que le directeur les avait un jour voulus visibles : l'ordre du 04/12 (LOTS) est suivi. Un enseignant qui cherche la pause doit ouvrir la ligne : à confirmer.
9. **Dossier de classe : pas d'en-tête coloré ni d'ancres** (maquette) : l'identité de la classe, la carte de séance et les deux colonnes sont inchangées ; seul le rangement des réglages change. **Fiche de l'élève : toujours un panneau ou une feuille** dans le dossier, pas une page à part : la maquette (cartes par deux, présence à droite) suppose une page propre, donc une route ; non faite (« pas de nouvelle page »).
10. **Bibliothèque et Messages (L13) : non modifiés.** Messages a déjà liste (360) et fil côte à côte ; la Bibliothèque n'a pas reçu « Reprendre où vos classes se sont arrêtées » (donnée d'arrêt par classe à confirmer). Revenus : déjà en deux colonnes, non modifié ; aucun montant, aucun calcul, aucune règle de paie touchés (P1 à P3 de `REGLES-NOUVELLES.md` restent à trancher).
11. **Deux tests échouent déjà sur `main`** (vérifié sur une copie propre) : `profil_enseignant_test.dart` « la déconnexion […] elle se confirme avant de partir » (minuteur en attente), et ceux déjà cités par L5-L7-L8 pour le tuteur.
12. **Les captures de démonstration montrent le texte « Les horaires de prière […] n'ont pas pu être chargés »** dans « Alertes utiles » : c'est la démonstration qui n'a pas de source de prière, pas un défaut de la page.

## Ce qui bouge par rapport à l'application actuelle

### L10. Aujourd'hui (`/enseignant/journee`)

| # | Élément | Avant | Après | Source de l'ordre |
| :-- | :-- | :-- | :-- | :-- |
| 1 | Remplacement urgent | Lignes « Remplacement urgent : … » dans « Alertes utiles », en bas | Bandeau en tête de page, avant la carte de la séance, une carte par offre sur fond entier teinté (aucune lèvre), toute la carte mène aux Remplacements ; mêmes textes, même lumière. La page « Alertes utiles » garde les offres | LOTS L10 « le remplacement urgent passe avant tout (règle du 07/11) » ; `remplacement.html` |
| 2 | Mise en page | Grille Bento (`GrilleBento`) | Pile à gauche (urgent, carte, remplacements confirmés, « À terminer »), volet de 360 à droite (« Ma journée », « Alertes utiles ») dès 880 de large utile ; en dessous, une colonne dans l'ordre pile puis volet | `aujourdhui.html` à 1280 et 1440 |
| 3 | Ordre sur téléphone | Carte, remplacements, Ma journée, À terminer, Alertes | Urgent, carte, remplacements, **À terminer**, Ma journée, Alertes (le point obligatoire avant l'appui) | `ARCHITECTURE.md` §4, « l'ordre est le même de haut en bas » |
| 4 | Carte de la séance | Une colonne : heure, durée, élèves, bouton | Deux régions dès 600 de large utile : à gauche heure, durée, compte à rebours, bouton unique, absence ; à droite « Avant de rentrer » (ce qui est prévu s'il existe, élèves). Une séance finie ou annulée garde l'ancienne forme (élèves à gauche) | `aujourdhui.html` ; LOTS L10 |
| 5 | Blocs vides | — | « Ce qui est prévu » ne se rend pas sans préparation | LOTS L10 « les blocs vides disparaissent » |
| 6 | Libellés | — | `enseignant.journee.avantDeRentrer`, `cePrevu` (fr, en, ar) | maquette |

### L11. Classes (`/enseignant/classes`) et dossier de classe (`/enseignant/groupe/:id`)

| # | Élément | Avant | Après | Source de l'ordre |
| :-- | :-- | :-- | :-- | :-- |
| 7 | Mise en page de Classes | Colonne de 760, vide à droite à 1440 | Classes à gauche ; à droite « Commun à toutes vos classes » (Bibliothèque, Me présenter aux familles, entrée des Messages) dès 880 ; sous 880, l'ordre d'avant (Bibliothèque en tête) | `classes.html` ; directeur 03/12 « les choses communes à toute classe » |
| 8 | Une Classe | Ligne dans une carte groupée | Une carte par Classe (nom, séance, effectif, étape, marques : « En direct », cahier à valider, « Remplacement »), deux colonnes dès 656 ; la Classe à la une (bouton « Rejoindre ») inchangée | `classes.html` ; directeur 03/12 « de vraies cartes comme un catalogue » |
| 9 | Réglages du dossier | Pause, cartes, sourates à retirer dans le flux | Derrière une ligne « Réglages de la classe » (repliée) ; mêmes blocs, mêmes capacités | LOTS L11 |
| 10 | Libellés | — | `enseignant.classes.commun`, `enseignant.ficheGroupe.reglagesClasse`, `reglagesClasseDetail`, `reglagesDeplier`, `reglagesReplier` | maquette |

### L12. Fiche de l'élève

| # | Élément | Avant | Après | Source de l'ordre |
| :-- | :-- | :-- | :-- | :-- |
| 11 | Ordre de la fiche | Un seul groupe de lignes (niveau, objectif, présence, travail…) puis étape puis observations | Titres « Où il en est » (niveau, travail, travail à préparer, dernier point, étape), « Où il va » (objectif, puis points à renforcer), présence récente, « Agir » (Signaler un besoin, inchangé) | `eleve.html` ; `VISION-ECOLE-2026-11-05.md` |
| 12 | Libellés | — | `enseignant.eleve.ouIlEnEst`, `ouIlVa`, `agir` | maquette |

### L13. Remplacements, revenus, messages, bibliothèque, compte

| # | Élément | Avant | Après | Source de l'ordre |
| :-- | :-- | :-- | :-- | :-- |
| 13 | Remplacements | Une colonne de 760 | Page jusqu'à 1120 ; cartes d'offres (urgentes, préparation) sur deux colonnes dès 816 ; un seul bouton plein (la première offre), mêmes textes et mêmes états | `remplacement.html` |
| 14 | Compte | Une colonne étirée | `PageCompte(deuxColonnes: true)` (gabarit de L8) : mêmes lignes, même ordre de lecture | LOTS L13 « passent au style global sans changer de contenu » ; L8 |
| 15 | Revenus, Messages, Bibliothèque | — | Non modifiés (voir point 10 ci-dessus) | — |

## Ce qui ne bouge pas (vérifié par les tests)

`ctaSeance` et les états du bouton, l'heure du profil, « Signaler mon absence » et ses feuilles, cours annulé, « Obligatoire », trois « À terminer » au plus et « Voir tout », alertes de présence et leur liste, attente par rang des remplacements, trois remplacements confirmés et « Voir tout », bienvenue et reste à configurer, Communauté et revenus en bas de « Ma journée », la navigation ; la Classe à la une et « Rejoindre la salle » ; la page défile, jamais un cadre.

## Fichiers

- Modifiés : `lib/features/journee/journee_page.dart`, `lib/features/enseignant_classes/mes_classes_page.dart`, `lib/features/fiche_groupe/fiche_groupe_page.dart`, `lib/features/fiche_groupe/fiche_eleve_enseignant.dart`, `lib/features/remplacements/remplacements_page.dart`, `lib/features/profil_enseignant/profil_enseignant_page.dart`.
- Libellés : `assets/i18n/{fr,en,ar}.i18n.json`, `tool/libelles_sources.json`, `lib/core/i18n/strings_*.g.dart`.
- Tests : `test/features/maquettes_l10_l13/l10_l13_test.dart` (comportement), `capture_l10_l13_test.dart` (captures, sautées sans `CAPTURE_DIR`) ; mis à jour : `journee_test.dart` (plus de grille ; À terminer avant Ma journée sur téléphone), `mes_classes_test.dart` (cartes), `fiche_groupe_test.dart`, `listes_journee_test.dart`.
- Supprimés : aucun (pas de nouvelle page à côté d'une ancienne ; `GrilleBento` n'est plus utilisée par Aujourd'hui, elle reste ailleurs).
- Captures : `docs/current/captures/E2E/L10-L13-ENSEIGNANT/` (`LIRE.md`).
