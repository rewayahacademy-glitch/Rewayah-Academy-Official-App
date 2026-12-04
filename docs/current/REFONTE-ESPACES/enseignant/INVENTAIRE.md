# Espace de l'enseignant : inventaire des fonctionnalités (lot D2, 03/12/2026)

**Ce qui est faux, inconnu ou non prouvé, d'abord.** Cet inventaire est lu dans le code de `main` (commit `79241a23`),
pas en production : je n'ai ouvert l'application avec aucun compte d'enseignant. La colonne « ce qui manque »
dit ce que le code ne fournit pas encore ; elle n'a pas été vérifiée côté base. Le mot de l'écran est encore
« Cahier de transmission » dans le code, alors que la décision du 13/11/2026 (compétence `mots-rewayah`) le remplace
par « Point de fin de séance » : les maquettes emploient le mot décidé.

Demande du directeur (03/12/2026) : « Lister les fonctionnalités principales, et pour chaque fonctionnalité ce dont
elle a besoin et où placer chaque chose. Il y a des choses temporaires, occasionnelles ; le système doit savoir les
classer. D'autres sont permanentes, très importantes, moins importantes. »

## 1. Les trois natures, et la règle de placement de chacune

| Nature | Définition | Où elle va, toujours |
| :-- | :-- | :-- |
| **PERMANENT** | Existe tous les jours, ne dépend d'aucun événement (mes classes, la bibliothèque, mes messages, mon compte). | **Une place fixe** : un onglet, ou une ligne fixe de la colonne « Commun à toutes vos classes ». Ne bouge jamais. |
| **OCCASIONNEL** | Apparaît sur un événement et disparaît quand il est traité (point de fin de séance à faire, remplacement demandé, élève nouveau, annonce). | **Une seule pile, triée par priorité**, dans Aujourd'hui : 1. urgent (bandeau en tête de page), 2. obligatoire (« À terminer »), 3. à savoir (« À savoir »). Jamais un bloc de plus sur la page. |
| **TEMPORAIRE** | Vrai pendant quelques minutes (salle ouverte, séance dans 13 min, élève qui n'a pas encore rejoint, matériel testé). | **Dans la carte de la séance**, nulle part ailleurs. Quand la séance est finie, il n'en reste rien. |

Importance : **A** = sans elle l'enseignant ne peut pas faire cours ; **B** = sert le suivi, chaque semaine ;
**C** = utile, rare.

## 2. Le tableau

| # | Fonctionnalité | Ce dont elle a besoin | Fréquence | Imp. | Nature | Placement retenu | Aujourd'hui dans le code (route · fichier) |
| :-- | :-- | :-- | :-- | :-- | :-- | :-- | :-- |
| 1 | Rejoindre la salle | Prochaine séance, fenêtre d'ouverture (serveur), billet de salle | Chaque séance | A | TEMPORAIRE | Bouton principal de la carte de la séance (Aujourd'hui) ; repris en tête du dossier de la classe quand la salle est ouverte | `/enseignant/journee` puis `/salle` · `features/journee/journee_page.dart` (`_CarteProchaineSeance`) |
| 2 | Compte à rebours, « Salle ouverte », « Séance toujours en direct » | Horloge de séance, état de la salle | Chaque séance | A | TEMPORAIRE | Dans la carte de la séance | `core/tc_horloge/*`, `core/widgets/pastille_etat_seance.dart` |
| 3 | Tester la caméra et le micro | Résultat du test sur l'appareil | Avant chaque séance | A | TEMPORAIRE | Ligne « Caméra et micro » de « Avant de rentrer », dans la carte de la séance | `core/video/pre_vol.dart` ; le test complet est le lot C1 (en cours, autre agent) : **non vérifié** |
| 4 | Préparer la séance : ce qui est prévu, où la classe s'est arrêtée | Plan de la classe séance par séance, position d'arrêt (document, page, ligne) | Avant chaque séance | A | TEMPORAIRE (résumé) + PERMANENT (détail) | Résumé : ligne « Ce qui est prévu » de la carte de la séance. Détail : section « Prochaine séance et préparation » du dossier de la classe | `/enseignant/groupe/:id` · `features/fiche_groupe/fiche_groupe_page.dart` (`_Preparation`), `preparation_seance.dart`. Aujourd'hui souvent « Aucune préparation renseignée » (capture du directeur) |
| 5 | Document de la séance | Document et page prévus | Avant chaque séance | A | TEMPORAIRE | Ligne « Document de la séance » de la carte ; ouvre la Bibliothèque à la page | `BlocBibliotheque` (« Ressources récentes », « Bientôt disponible » en production) |
| 6 | Élèves attendus | Effectif, pauses d'un mois, « n'a pas rattrapé » | Avant chaque séance | A | TEMPORAIRE | Ligne « Élèves attendus » de la carte, avec les visages ; la note ambre signale le seul fait à connaître avant d'entrer | `_Membres` de la fiche de classe ; rien dans Aujourd'hui |
| 7 | Ma journée (cours, pauses, prières) | Séances du jour, pauses de prière | Chaque jour | B | PERMANENT | Volet d'appui d'Aujourd'hui, en haut | `_MaJournee`, `core/planning/journee.dart` |
| 8 | Point de fin de séance à faire (aujourd'hui « Cahier de transmission ») | Séances sans point | Après chaque séance | A | OCCASIONNEL, obligatoire | Pile, rang 2 : « À terminer », sous la carte de la séance ; rappel sur la carte de la classe ; point rouge sur l'onglet Aujourd'hui | `/enseignant/journee/a-terminer`, `/enseignant/seance/:id/cahier` · `features/cahier/cahier_page.dart` |
| 9 | Remplacement urgent, « J'accepte » | Offre ouverte (serveur, filtrée par genre), où reprendre | Rare, urgent | A | OCCASIONNEL, urgent | Pile, rang 1 : bandeau en tête d'Aujourd'hui, au-dessus de tout ; feuille de détail avec « J'accepte » ; aussi notification et cloche | `/enseignant/journee/remplacements` · `features/remplacements/remplacements_page.dart`, `journee/absence_remplacement_vue.dart` |
| 10 | Signaler mon absence | Séance concernée | Rare | B | OCCASIONNEL | Lien discret sous le bouton de la carte de la séance | `absence_remplacement_vue.dart` |
| 11 | Alertes de présence en direct (élève pas encore dans la salle, coupure) | Présence en direct | Pendant la séance | B | TEMPORAIRE | Dans la carte de la séance pendant le direct ; en salle ensuite | `_AlertesUtiles`, `/enseignant/journee/alertes` |
| 12 | À savoir : élève nouveau, annonce de la direction | Événements du serveur, annonces non fermées | Quelques fois par semaine | B | OCCASIONNEL, information | Pile, rang 3 : « À savoir » dans le volet d'appui ; le reste est dans la cloche | Annonces : seulement la cloche (`features/notifications/cloche/`) ; rien dans Aujourd'hui |
| 13 | Mes classes | Liste des classes, prochaine séance, effectif, étape, à faire | Chaque jour | A | PERMANENT | Onglet **Classes** : catalogue de cartes, bascule grille / liste | `/enseignant/classes` · `features/enseignant_classes/mes_classes_page.dart` (une liste dans une carte) |
| 14 | Dossier d'une classe | Identité, horaire, séance, élèves, progression, historique, annonces, échanges, documents | Chaque semaine | A | PERMANENT | Page de niveau 2 sous Classes ; la classe en en-tête, puis sept sections nommées | `/enseignant/groupe/:id` · `fiche_groupe_page.dart` (une colonne de blocs sans hiérarchie) |
| 15 | Liste des élèves d'une classe | Prénom, matricule, état du suivi | Chaque semaine | A | PERMANENT | Section « Élèves » du dossier de la classe | `_Membres` |
| 16 | Tous mes élèves (toutes classes) | Les mêmes lignes, triées par besoin | Parfois | C | PERMANENT | Ligne de « Commun à toutes vos classes » ; aussi la recherche | N'existe pas |
| 17 | Fiche d'un élève : suivi pédagogique | Étape, arrêt, objectif, date limite, évaluations, vitesse, freins, présence | Chaque semaine | A (priorité n° 1 de la vision) | PERMANENT | Page de niveau 3 : Classes › Classe › Élève ; volet à côté de la liste sur ordinateur dans l'application | `fiche_eleve_enseignant.dart` (`BlocEtapeEleve`, `BlocObservationsEleve`) ; « vitesse » et « comment on le mesure » **absents** |
| 18 | Revue de la classe (anomalies) | Anomalies | Parfois | C | OCCASIONNEL | Lien « Revue de la classe » dans la section Élèves | `/enseignant/groupe/:id/revue` · `features/revue_groupe/` |
| 19 | Progression de la classe sur le programme | Étape, séances faites / prévues, date limite | Chaque semaine | B | PERMANENT | Section « Progression » du dossier ; barre sur la carte de la classe | `_ProgressionClasse` (rendue seulement si le serveur la fournit) |
| 20 | Historique des séances | Points de fin de séance passés | Parfois | B | PERMANENT | Section « Historique » du dossier (3 dernières) ; liste complète depuis « Commun » | `features/cahier/vue_cahier.dart` |
| 21 | Annonces de la classe (lire, publier) | Annonces de la classe | Rare | C | PERMANENT (lecture), OCCASIONNEL (publier) | Section « Annonces » du dossier ; « Annoncer à mes classes » dans « Commun » | `/enseignant/groupe/:id/annonce` · `features/com_annonces/` |
| 22 | Messages | Fils, non lus, contexte (classe, élève) | Chaque jour | A | PERMANENT | Onglet **Messages**, seule boîte ; depuis une classe ou un élève, un raccourci qui ouvre la même page filtrée | `/enseignant/messages(/:filId)` · `features/com_messages/` ; **doublon** : rangées « Écrire à… » dans Mes Classes et dans la fiche de classe (`entree_messages_contexte.dart`) |
| 23 | Communauté des enseignants | Publications | Parfois | C | PERMANENT | **Question au directeur** : second segment de Messages, ou ligne de Compte | `/enseignant/communaute` · `features/com_communaute/` (raccourci dans Aujourd'hui) |
| 24 | Bibliothèque hors salle | Catalogue, rayons, étape, arrêt de chaque classe | Chaque jour | A | PERMANENT | « Commun à toutes vos classes » : première ligne de la colonne de droite de Classes, et entrée de la barre latérale sur ordinateur | `/tc/bibliotheque` · `features/tc_catalogue/` ; entrée par une ligne en tête de Mes Classes (`entree_bibliotheque.dart`) |
| 25 | Mes revenus | Estimation du mois, par classe | Chaque mois | B | PERMANENT | Compte ; entrée de la barre latérale sur ordinateur ; une ligne discrète en bas du volet d'Aujourd'hui | `/enseignant/revenus` · `features/revenus_enseignant/` |
| 26 | Pause programmée, cartes de la classe, sourates à retirer | Réglages de la classe | Rare | C | OCCASIONNEL | Menu « Réglages de la classe » du dossier (hors maquette) | `bloc_pause_classe.dart`, `tc_espace_groupe/bloc_cartes_classe.dart`, `sourates_retirables_classe.dart` (aujourd'hui dans le flux principal de la fiche) |
| 27 | Retour des élèves (tendance) | Agrégat anonyme | Rare | C | OCCASIONNEL | Section Progression, seulement quand il y a une tendance (jamais un bloc vide) | `BlocTendanceFeedback` (bloc vide visible sur la capture du directeur) |
| 28 | Signaler un besoin | Élève, classe | Rare | C | OCCASIONNEL | « Agir » de la fiche de l'élève | `SignalerBesoin` |
| 29 | Compte : identité, sécurité, disponibilités, heures de prière, contrat, coordonnées de versement, présentation aux familles | Profil | Rare | C | PERMANENT | Cercle **Compte** (bas de la barre latérale ; quatrième onglet au téléphone) | `/enseignant/profil…`, `/enseignant/creneaux` · `features/profil_enseignant/` |
| 30 | Notifications et annonces | Cloche | Chaque jour | B | PERMANENT (la cloche), OCCASIONNEL (le contenu) | Cloche de l'en-tête, panneau « style C » (décision du 21/11) | `/enseignant/notifications` · `features/notifications/` |
| 31 | Recherche | Classes, élèves, documents | Parfois | C | PERMANENT | Loupe de l'en-tête | `features/recherche/` |
| 32 | Drapeau d'une personne (03/12/2026) | Un seul pays, celui du fuseau horaire | Rare | B | PERMANENT | Détail d'un profil seulement (fiche de l'élève), avec le nom du pays écrit ; jamais sur un avatar : voir `docs/current/DECISION-DRAPEAUX-2026-12-03.md` (directeur, 03/12/2026) : aucun drapeau sur un avatar ; un seul drapeau, dans le détail d'un profil, avec le nom du pays écrit ; un seul pays, celui du fuseau horaire. | Aucune |

## 3. Ce que l'inventaire fait apparaître

1. **Le doublon de messagerie est réel** : trois entrées (onglet Messages, ligne dans Mes Classes, rangées « Écrire à… »
   dans la fiche de classe). La stratégie est dans `ARCHITECTURE.md` §6.
2. **Des blocs vides occupent la page** de la classe : « Aucune préparation renseignée », « Bientôt disponible »,
   « Pas encore assez de retours ». Règle retenue : un bloc occasionnel sans contenu **ne se rend pas**.
3. **Les réglages rares sont au même niveau que l'essentiel** (pause programmée, cartes, sourates à retirer au milieu de
   la fiche). Ils passent derrière « Réglages de la classe ».
4. **Rien, avant d'entrer, n'est au même endroit** : la préparation est dans la fiche de classe, le test du matériel
   nulle part dans Aujourd'hui, la bibliothèque dans l'onglet Classes, la liste des élèves dans la fiche. La carte de la
   séance les réunit (lignes 3 à 6).
5. **Le suivi d'un élève ne répond pas aux quatre questions de la vision** : « comment on le mesure » et « à quelle
   vitesse » n'ont pas d'écran.
