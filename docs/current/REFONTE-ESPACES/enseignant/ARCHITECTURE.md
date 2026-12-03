# Espace de l'enseignant : architecture de l'information (lot D2, 03/12/2026)

**Ce qui est faux, inconnu ou non prouvé, d'abord.**

- Ceci est une **proposition**, pas une décision : rien n'est codé, rien n'est validé par le directeur.
- Les maquettes montrent des données que le serveur **ne fournit pas toutes** aujourd'hui (§12). Les lectures
  groupées du §11 sont **attendues**, pas existantes : aucune n'a été écrite ni mesurée.
- Le lot D1 (famille) n'avait rien publié quand j'ai travaillé : la grammaire commune de l'en-tête (§9) est
  **ma proposition**, à rapprocher de D1 par le pilote.
- Sources : les pages Material 3 citées ont été ouvertes (recherche du 03/12). Les articles de NN/g sont cités par
  leur titre ; **je n'ai pas ouvert leurs adresses exactes**. Les lois de Hick et de Fitts sont citées de mémoire.
- Praxis n'est pas dessiné (la compétence `praxis-rewayah` n'a pas été chargée) : l'écran de chargement avec Praxis
  est le lot C6. Les drapeaux sont des dégradés simplifiés : le vrai composant vient d'une autre session.

Maquettes : `maquettes/index.html`. Captures : `captures/`. Inventaire : `INVENTAIRE.md`.

## 0. Reprise du 03/12/2026, 21 h 25 : ce qui bouge, et seulement ce qui a une source

**Cette section prévaut sur toutes les autres de ce fichier.** Le directeur : « sur les maquettes je commence à voir
que tu déplaces des choses que je n'ai pas dit de déplacer comme la barre des actions sur web, son emplacement actuel
est bon ; ce sont les détails que j'ai cités qui grincent. » J'avais déplacé des éléments sans demande : c'était une
erreur. Tout déplacement sans source est revenu à sa place dans les maquettes ; l'idée reste au §0.3, non dessinée.

Réserve : les phrases du directeur citées ci-dessous sont des **fragments, tels que relayés dans mon mandat** ; je
n'ai pas relu le message d'origine en entier. Les images sont celles de `scratchpad/refs/` (hors dépôt).

### 0.1 Ce qui bouge par rapport à l'application actuelle

| Élément | Emplacement actuel (code de `lib/`) → emplacement dans la maquette | Source qui le demande |
| :-- | :-- | :-- |
| Entrée de la Bibliothèque | Une ligne en tête de « Mes classes » (`enseignant_classes/entree_bibliotheque.dart`) → première ligne d'une colonne de droite « Commun à toutes vos classes » | Directeur, 03/12 (PDF) : « une autre partie à droite qui affiche les choses communes à toute classe comme la bibliothèque » |
| Classes | Une liste de lignes dans une seule carte (`mes_classes_page.dart`) → une carte par classe, avec bascule grille / liste | Directeur, 03/12 (PDF) : « de vraies cartes comme un catalogue d'e-commerce », « en grille et en liste » |
| Entrée de messagerie dans l'onglet Classes | Rangées « Écrire à… » dans « Mes classes » (`entree_messages_contexte.dart`) → retirée de l'onglet Classes ; la boîte reste l'onglet Messages | Directeur, 03/12 (PDF) : « pourquoi messagerie dans l'onglet Classes », « définir une stratégie pour qu'il n'y ait pas de doublons » |
| Avant d'entrer : préparation, document, élèves attendus | Dispersés : préparation et élèves dans la fiche de classe, bibliothèque dans Classes → **repris en résumé** dans la carte « Prochaine séance » d'Aujourd'hui (ils restent aussi à leur place d'origine) | Directeur, 03/12 : « tout est éparpillé » ; message du 03/12 relayé par le pilote (la bibliothèque, la liste des élèves, etc. dispersés autour de la salle) ; images 9, 11 et 14 (carte de séance avec « votre heure », durée, compte à rebours, avant et après) ; PE-E1 |
| Contenu de la carte « Prochaine séance » | Carte courte (`journee_page.dart`, `_CarteProchaineSeance`) → même place, même rang, contenu enrichi | Directeur, 03/12 (PDF) : « la page Aujourd'hui est moche » ; images 9, 11, 14 ; PE-E1 |
| Liste « Tous mes élèves », « Historique des séances », « Annoncer à mes classes » | N'existent pas comme entrées communes → lignes de la colonne « Commun » (**ajouts**, pas des déplacements) | Même phrase : « les choses communes à toute classe » ; PE-E2 (liste des élèves, bibliothèque) |
| Drapeaux sur les avatars | Absents → pastille au coin de chaque avatar (**ajout**) | Directeur, 03/12 (relayé deux fois par le coordinateur) |
| Fiche d'un élève en cinq questions | `BlocEtapeEleve`, `BlocObservationsEleve` → mêmes informations rangées sous cinq titres ; « vitesse » et « mesure » sont des **ajouts** | `VISION-ECOLE-2026-11-05.md` (les questions du suivi) ; mandat D2 |

### 0.2 Ce qui est revenu à sa place (reprise)

| Élément | Ce que j'avais fait | Maintenant, comme dans l'application |
| :-- | :-- | :-- |
| Barre latérale sur ordinateur | Section ajoutée « Commun à toutes vos classes » avec Bibliothèque et Revenus | Les quatre destinations seulement (`nav_shell.dart`, `destinationsPour`) ; Compte au pied ; aucune entrée secondaire (`secondairesPour` est vide) |
| Barre des actions de l'en-tête | Loupe et cloche | Bascule de thème (grand écran), loupe, cloche, à droite du titre (`app_router.dart`, `ActionsEnteteCoquille`) |
| Communauté des enseignants | Retirée d'Aujourd'hui | Ligne à la fin de « Ma journée » (`EntreeCommunaute`) |
| Revenus dans Aujourd'hui | Carte à part sous le volet | Ligne à la fin de « Ma journée » (`EntreeRevenus`) |
| « Alertes utiles » | Renommé « À savoir », avec une annonce de la direction | Garde son nom ; l'annonce reste dans la cloche |
| Dossier de classe : annonces, échanges, documents | Déplacés dans la colonne de droite | Dans le flux principal, dans l'ordre du code : documents, annonces, messages (`fiche_groupe_page.dart`) ; la colonne de droite ne porte que les élèves et la revue, comme aujourd'hui |
| Dossier de classe : sourates à retirer, cartes, pause | Cachés derrière un menu « Réglages » | Visibles dans le flux principal, après la préparation |

Non vérifié : je n'ai pas lancé l'application ; « emplacement actuel » est lu dans le code. La largeur exacte où la
bascule de thème apparaît et l'état replié ou déplié par défaut de la barre latérale ne sont pas vérifiés.

### 0.3 Propositions non dessinées (à ne faire que sur ordre)

1. Bibliothèque et Revenus comme entrées de la barre latérale sur ordinateur.
2. Dossier de classe en deux régions : le travail à gauche, ce qui accompagne (annonces, échanges, documents) à droite.
3. Réglages rares de la classe derrière un menu.
4. Communauté des enseignants comme second segment de Messages.
5. Les annonces de la direction non fermées rappelées dans Aujourd'hui.

### 0.4 Interdits visuels (directeur, 03/12 : « cette lèvre est interdite dans toute l'app. je ne veux pas de générique IA. »)

Retiré des 14 écrans : la **lèvre** rouge de « À terminer » (remplacée par un fond entier très pâle) ; le **carré
teinté derrière chaque icône** de ligne (icône simple, sans fond ; aucune icône en tête des cinq cartes de la fiche de
l'élève) ; les **ombres** des cartes, tables et vignettes (il reste un pas de teinte ; seules la barre du bas et la
feuille, qui flottent, gardent une ombre) ; la **lueur** du point « maintenant » de la frise ; le **dégradé** du
squelette de chargement (remplacé par une variation d'opacité) ; le **contour** rouge du bandeau urgent ; les **puces
violettes saturées à texte blanc** des compteurs (pâles à texte foncé) ; les **pastilles décoratives** de l'en-tête de
classe (texte simple) ; le **petit titre au-dessus du titre** de la carte de séance.
Reste, à dire : les drapeaux sont dessinés par des bandes CSS (`linear-gradient` à arrêts nets, sans fondu) faute du
vrai composant ; les prénoms et les chiffres sont fictifs, comme l'exige un dépôt public.

## 1. Le principe : la classe d'abord, le reste autour

Le directeur (03/12) : « aucune logique dans le layout », « tout est éparpillé ». La cause, lue dans le code : chaque
page est une **pile de blocs de même poids**. La réponse est une seule règle, appliquée partout :

> Chaque écran a **un sujet** (la séance, la classe, l'élève), montré en premier et plus fort que tout ; ce qui
> l'accompagne va dans un **volet d'appui** ; ce qui est commun à toutes les classes a **une place fixe**, hors des
> classes.

C'est la disposition « volet d'appui » de Material 3 (« organizes content into primary and secondary areas »,
m3.material.io/foundations/layout/canonical-examples/supporting-pane), avec la disposition « liste et détail »
(…/canonical-examples/list-detail) pour Messages. Regrouper ce qui va ensemble dans une même région : lois de
proximité et de région commune (Gestalt).

## 2. Navigation

Vocabulaire décidé le 09/11/2026, **conservé** : Aujourd'hui · Classes · Messages, et le cercle Compte.

| Largeur | Forme | Contenu |
| :-- | :-- | :-- |
| < 600 | Barre du bas flottante, **avec ombre** (demande du directeur) | Aujourd'hui · Classes · Messages · Compte |
| 600 à 1199 | Rail de 80 | Les mêmes quatre |
| ≥ 1200 | Barre latérale de 256, repliable en rail | Les mêmes quatre, Compte au pied : **inchangé** par rapport à l'application (§0.2) |

- **Pas d'onglet « Élèves ».** Un enseignant pense par classe ; quatre choix au plus au téléphone (loi de Hick ;
  Material 3, barre de navigation : trois à cinq destinations ; `DEFINITION-PAGE-ORDINATEUR` B1). Les élèves
  s'atteignent par la classe, par « Tous mes élèves » dans « Commun », et par la recherche. **Question au directeur.**
- La barre latérale reste sous sept destinations (P4). Bibliothèque et Revenus n'y sont pas des onglets de plus au
  téléphone : ils sont dans « Commun » (page Classes) et dans Compte.
- Niveaux : 1. onglet ; 2. dossier d'une classe ; 3. fiche d'un élève. Un fil d'Ariane sur ordinateur, une flèche de
  retour au téléphone. Jamais plus de trois niveaux.

## 3. Les règles de placement

1. **TEMPORAIRE → dans la carte de la séance**, nulle part ailleurs.
2. **OCCASIONNEL → une seule pile triée** : urgent (bandeau en tête), obligatoire (« À terminer »), à savoir.
   Un élément occasionnel sans contenu **ne se rend pas** (aucun bloc « rien pour l'instant »).
3. **PERMANENT → une place fixe**, la même à toutes les largeurs.
4. **Une chose, un endroit, des raccourcis.** Une fonctionnalité a une seule page ; ailleurs on met un raccourci qui
   **ouvre cette page avec le contexte**, jamais une copie (NN/g, « The Same Link Twice on the Same Page: Do
   Duplicates Help or Hurt? »).
5. **Le rare derrière un menu** (divulgation progressive, NN/g) : pause programmée, cartes, sourates à retirer vont
   dans « Réglages de la classe ».
6. **Un seul bouton principal par écran**, grand et près du pouce au téléphone (loi de Fitts) ; jamais plus large que
   640 sur ordinateur (B5).
7. **Sur ordinateur, jamais une colonne de téléphone étirée** : deux colonnes dès 700 dans le volet, colonne
   principale + volet de 360 dès 1200, lecture ≤ 800 (B4). Mesuré : `captures/MESURES.txt`.
8. **Une seule barre de défilement**, celle de la page (`DECISION-DEFILEMENT`). Les sections du dossier sont des
   ancres dans la page, pas des cadres.
9. **Chaque avatar porte son drapeau** (directeur, 03/12) : une pastille au coin bas-début, origine ; deux pastilles
   quand la résidence diffère (origine puis résidence). Le coin bas-fin reste à l'indicateur d'état, le pourtour au
   halo de notification. L'origine est obligatoire : quand elle manque, on la demande (ligne dans Compte, et dans
   « À savoir »).

## 4. Aujourd'hui (`aujourdhui.html`)

Question à laquelle la page répond en deux secondes : **« qu'est-ce que je fais maintenant ? »**

| Zone | Contenu | Nature |
| :-- | :-- | :-- |
| Bandeau (seulement s'il existe) | Remplacement urgent : classe, heure, « Voir » | OCCASIONNEL urgent |
| **Principal 1 : la séance** | Identité de la classe (pastille de couleur, nom, catégorie), état (« Salle ouverte »), date, votre heure puis « à La Mecque », durée, compte à rebours, **« Rejoindre la salle »**, « Signaler mon absence ». Puis « Avant de rentrer » : ce qui est prévu, document de la séance, caméra et micro, élèves attendus (visages et drapeaux), une note ambre s'il y a un fait à connaître | TEMPORAIRE |
| Principal 2 : À terminer | Les points de fin de séance à faire, 3 au plus, « Tout voir » | OCCASIONNEL obligatoire |
| Appui 1 : Ma journée | Frise des cours, pauses et prières du jour | PERMANENT |
| Appui 2 : À savoir | Élève nouveau, annonce de la direction, pays d'origine à renseigner | OCCASIONNEL information |
| Appui 3 | Une ligne : revenus estimés du mois | PERMANENT, discret |

Au téléphone, l'ordre est le même de haut en bas. De 700 à 1199, le volet passe sous le principal en deux colonnes.
Ce qui disparaît de la page actuelle : le raccourci Communauté (§6) et les « Alertes utiles » comme bloc séparé
(elles entrent dans la carte de la séance pendant le direct).

**Remplacement (`remplacement.html`)** : bandeau en tête, puis une feuille (du bas au téléphone ; latérale de 560 dès
840, B9) : classe, heure, élèves, « Où reprendre », **« J'accepte »** et « Pas cette fois ». Premier arrivé, premier
servi, décidé par le serveur (`DECISION-REMPLACEMENT`) ; la feuille dit la vérité si un autre a accepté avant.
Bandeau plutôt que fenêtre bloquante : NN/g, « Indicators, Validations, and Notifications ».

## 5. Classes

**Catalogue (`classes.html`, `classes-liste.html`)**. Demande du directeur : « de vraies cartes comme un catalogue
d'e-commerce », « en grille et en liste », « une autre partie à droite qui affiche les choses communes ».

- **Colonne principale : les classes.** Une carte par classe : bande de couleur d'identité, nom, catégorie, horaire
  habituel, prochaine séance, visages des élèves, étape et barre de progression, et le rappel « Point de fin de
  séance à faire » s'il existe. Bascule **grille / liste** ; la liste est une table (classe, prochaine séance, élèves,
  étape). Le choix est retenu sur l'appareil.
- **Colonne de droite : « Commun à toutes vos classes ».** Bibliothèque (première ligne), Tous mes élèves,
  Historique des séances, Annoncer à mes classes ; puis « Documents des prochaines séances ». Au téléphone, cette
  colonne passe **sous** les classes : la classe reste première.
- **Aucune ligne de messagerie ici.** Le doublon signalé par le directeur disparaît (§6).

**Dossier d'une classe (`classe.html`)**. Critère de fin : « la classe se distingue au premier coup d'œil ».

1. **En-tête de la classe** : bande de couleur, nom en grand, catégorie, horaire, langue, effectif, et le bouton de
   la séance quand la salle est ouverte. C'est le seul élément de ce poids sur la page.
2. **Ancres** : Séance · Progression · Élèves · Historique · Annonces · Échanges · Documents (modèle des onglets de
   Google Classroom cité dans `DEFINITION-PAGE-ORDINATEUR`, mais en ancres pour garder une seule page qui défile).
3. **Colonne principale** (le travail) : prochaine séance et préparation ; progression (où en est la classe, repère
   « là où elle devrait être », date limite) ; historique des trois dernières séances.
4. **Volet d'appui** (ce qui accompagne) : élèves (visages, drapeaux, état du suivi) ; annonces ; échanges
   (raccourci) ; documents.
5. « Réglages de la classe » : menu en haut à droite.

**Fiche d'un élève (`eleve.html`)**. Priorité n° 1 de `VISION-ECOLE` : cinq cartes, une par question, dans cet ordre :
**Où il en est · Où il va · Comment on le mesure · À quelle vitesse · Ce qui le freine**. Puis la présence récente,
et « Agir » : écrire à la famille (ouvre Messages), signaler un besoin. Aucun nom de famille, courriel ni téléphone.
Sur ordinateur, les cartes vont par deux ; la fiche n'est jamais une colonne étroite centrée.

## 6. Messagerie : une boîte, des raccourcis

Le directeur : « pourquoi messagerie dans l'onglet Classes », « définir une stratégie pour qu'il n'y ait pas de
doublons ».

| Règle | Détail |
| :-- | :-- |
| **Une seule boîte** | L'onglet Messages. Toute conversation y vit, et seulement là. |
| **Un raccourci n'est pas une boîte** | Dans le dossier d'une classe, « Échanges » montre un compteur de non-lus et un lien « Messages de cette classe ». Il ouvre **l'onglet Messages**, filtré. Aucune liste de fils, aucun champ de saisie dans le dossier. |
| **Le filtre se voit et se retire** | En tête de la liste : « Filtré sur la Classe An-Nour · Tout afficher ». L'onglet actif devient Messages : l'enseignant sait où il est. |
| **Le contexte voyage avec le fil** | L'en-tête du fil dit « À propos de la Classe … » ou « À propos de … (élève) » (un seul en-tête, `MESSAGERIE-MATRICE`). |
| **Aucune entrée dans l'onglet Classes** | La ligne de messagerie de « Mes classes » est supprimée. |
| **Les annonces ne sont pas des messages** | Une annonce se lit dans le dossier de la classe et dans la cloche ; elle n'a pas de fil. |
| **Communauté des enseignants** | Proposition : second segment de Messages (« Conversations · Communauté »). **Question au directeur.** |

Écran : `messages.html` (liste et détail dès 840 ; une vue à la fois au téléphone).

## 7. Bibliothèque hors salle (`bibliotheque.html`)

Elle est **commune**, donc hors des classes : première ligne de « Commun » et entrée de la barre latérale. En tête,
« Reprendre où vos classes se sont arrêtées » (une carte par classe : document, page, ligne), puis les rayons
« Documents des cours » et « Pour aller plus loin », la recherche et les filtres. Depuis la carte de la séance, « Document
de la séance » ouvre le document à la bonne page : même page, avec contexte (règle 4).

## 8. Revenus (`revenus.html`)

Dans Compte, et dans la barre latérale sur ordinateur. Estimation du mois (calculée par le serveur), détail par
classe, la règle en clair (47 % du prix, par élève présent et par heure ; un élève absent n'est pas payé), versements
reçus. Aucun calcul côté écran. Les contradictions avec le guide de l'enseignant (P1, P2, P3 de `REGLES-NOUVELLES.md`)
ne sont **pas tranchées ici** : la maquette suit `DECISION-TARIFS`.

## 9. En-tête commun (à rapprocher de D1)

De gauche à droite : titre de la page ou fil d'Ariane · recherche · cloche (une seule, panneau de 400 sur ordinateur,
feuille au téléphone, `DECISION-ANNONCES-NOTIFS`) · avatar avec drapeau (ouvre Compte). Rien d'autre. La date et
l'heure ne sont dites qu'une fois, dans le sous-titre d'Aujourd'hui.

## 10. États (`etat-*.html`)

| État | Ce qu'on voit |
| :-- | :-- |
| Chargement | Le squelette de la page à sa forme réelle ; la navigation est déjà là. Praxis : lot C6. |
| Aucune classe | Une phrase vraie (« La direction ne vous a pas encore confié de classe »), « Voir mes disponibilités », et la Bibliothèque déjà ouverte. |
| Aucune séance aujourd'hui | La prochaine séance à venir prend la place de la carte ; « À terminer » reste. |
| Erreur | Ce qui a échoué, « Réessayer » ; la navigation reste utilisable. |
| Hors ligne | Bandeau discret, dernière lecture avec son heure, « Rejoindre » désactivé avec la raison. |

## 11. Lectures serveur attendues (consigne 29 : performance d'abord)

**Une lecture groupée par écran, jamais une par élément ; les listes par curseur.** Noms indicatifs : aucune n'existe.

| Écran | Lecture unique | Elle rend | Listes |
| :-- | :-- | :-- | :-- |
| En-tête (toutes pages) | `entete_enseignant` | Identité, drapeaux, compteurs (cloche, messages, à terminer) | Aucune ; rafraîchie par événement, pas par page |
| Aujourd'hui | `journee_enseignant` | Prochaine séance complète (classe, heures, fenêtre, prévu, document, élèves attendus avec drapeaux), journée, 3 « à terminer » + total, « à savoir », remplacement urgent, revenu estimé | Aucune (tout est borné) |
| Remplacement | compris dans `journee_enseignant` ; `accepter_remplacement` est une écriture | Détail de l'offre | Aucune |
| Classes | `classes_enseignant` | Toutes les cartes avec leurs agrégats (prochaine séance, 5 visages + total, étape, progression, à faire) et le bloc « Commun » | Curseur, 20 par page (un enseignant en a rarement plus de 10) |
| Dossier d'une classe | `dossier_classe(classe)` | En-tête, séance et préparation, progression, élèves (≤ 6), 3 séances d'historique, 3 annonces, compteur de messages, 3 documents | Historique complet et annonces : curseur, à la demande |
| Fiche d'un élève | `suivi_eleve(eleve, classe)` | Les cinq réponses et la présence récente | Observations anciennes : curseur |
| Bibliothèque | `bibliotheque_enseignant` | Reprises par classe + première page du catalogue | Curseur, 20 ; recherche côté serveur |
| Messages | `fils(filtre, curseur)` puis `fil(id, curseur)` | Liste des fils avec dernier message, contexte, non-lus | Curseur, 20 ; les messages d'un fil par curseur |
| Revenus | `revenus_enseignant(mois)` | Total, par classe, versements | Séances du mois : curseur |

Interdits : une requête par carte de classe, par visage, par drapeau ou par compteur. Les drapeaux arrivent avec la
personne (deux codes de pays), sans image à télécharger.

## 12. Ce que les maquettes montrent et que le serveur ne fournit pas (à vérifier)

| Donnée | État connu |
| :-- | :-- |
| Test de la caméra et du micro | Lot C1 en cours ; non vérifié |
| Fenêtre d'ouverture de la salle | 20 min dans le code ; C1 parle de 5 min ; réglage du serveur |
| « Ce qui est prévu », arrêt exact (document, page, ligne) | Dépend de lots du programme non livrés (`REPRISE-PROGRAMME-PEDAGOGIQUE.md`) |
| « À quelle vitesse », « Comment on le mesure » | Aucun écran ni source aujourd'hui |
| Repère « là où la classe devrait être » | Non fourni |
| Niveau, langue de la classe sur la carte | `DetailClasse` sans source serveur |
| Drapeaux, pays d'origine obligatoire | Décision du 03/12, composant sur une autre branche |
| « Tous mes élèves », page Compte | Non dessinés dans ce lot |
| Mot « Point de fin de séance » | Le code dit encore « Cahier de transmission » |

## 13. Sources

- Material 3 : dispositions canoniques (m3.material.io/foundations/adaptive-design/canonical-layouts), volet d'appui,
  liste et détail, m3.material.io/foundations/desktop/layout ; barre, rail et tiroir de navigation.
- Apple, Human Interface Guidelines : barres d'onglets, barres latérales (developer.apple.com/design/human-interface-guidelines).
- NN/g, par titre : « The Same Link Twice on the Same Page: Do Duplicates Help or Hurt? » ; « Indicators, Validations,
  and Notifications: Pick the Correct Communication Option » ; cartes ou liste ; divulgation progressive.
- Lois de Hick et de Fitts ; proximité et région commune (Gestalt).
- Dépôt : `DESIGN-GOV-2026-09-26.md`, `DECISION-DEFILEMENT-2026-11-01.md`, `DEFINITION-PAGE-ORDINATEUR`,
  `DECISION-ANNONCES-NOTIFS-2026-11-21.md`, `DECISION-REMPLACEMENT-2026-11-07.md`, `MESSAGERIE-MATRICE.md`,
  `VISION-ECOLE-2026-11-05.md`, `DECISION-TARIFS-2026-10-18.md`, compétences `mots-rewayah` et `programme-rewayah`.
