# H7 : diagnostic de la fluidité (17/12/2026)

Directeur, 17/12/2026 : « Les pages se chargent très difficilement. Les scrolls glitch. […] Surtout côté admin. […] des
petits glitches qui affichent des traits à quelques millisecondes […] autour de la dashboard ou bien autour de la séance
dans les salles. » Cahier : `H7-FLUIDITE.md`. Branche `claude/h7-fluidite`.

## 0. Ce qui est faux, bloqué ou non prouvé (à lire d'abord)

- **Rien n'est prouvé en production.** Tout ce qui suit est mesuré en local : construction web `--profile` de la
  démonstration de la direction, ouverte dans Chromium sans carte graphique (rendu logiciel), processeur ralenti 4 fois
  pour approcher un téléphone, et tests de widget. DIR-1 et DIR-2 restent à prouver par le directeur sur son téléphone.
- **« 60 images par seconde » n'est pas mesurable ici** : sans carte graphique, le navigateur cadence ses images à
  environ 66 ms quel que soit le contenu. Mesuré à la place : le travail de Flutter pour chaque image (repères
  `Frame`, `BUILD`, `LAYOUT`, `PAINT` du mode profile), à l'arrêt et pendant un défilement tactile scripté (§4).
- **Le temps du premier contenu en production n'est pas mesuré** : cet environnement n'a pas de session de la direction,
  et la démonstration n'a pas la latence du serveur. Mesuré à la place : l'ordre des lectures (test de widget) et le
  compte des appels avant le premier contenu, lu dans le code (§1).
- **Traits dans la salle : cause non prouvée.** La salle de démonstration n'a pas de vidéo ; à l'arrêt elle ne repeint
  rien (0 objet par image) et le balayage image par image n'y montre aucun trait. L'hypothèse de la vidéo (vue de
  plateforme) n'est ni confirmée ni écartée. Rien n'a été changé dans la salle.
- **NON FAIT : la relève d'une minute des alertes** (`Timer.periodic` de `AlertesSupabase.suivre`) et la veille de
  fraîcheur restent telles quelles. La preuve demandée par le pilote est incomplète (§2.3) : un signalement qui passe de
  « transmis » à « clos », ou à « en examen », n'écrit dans aucune table de la publication Realtime ; sans l'horloge,
  l'alerte resterait affichée après sa fin. Ce qui manque : un signal du serveur à chaque changement de statut de
  `student_concern` (lot H9).
- **Gardées : les relectures de 60 s** des compteurs de la gestion des élèves (`compteursGestionProvider`) et du nombre
  de demandes de créneaux à traiter (`nombreDemandesCreneauxATraiterProvider`) : leurs tables ne sont pas toutes dans la
  publication Realtime, aucun signal ne couvre tous leurs changements.
- **Inconnu : `mes_capacites` est lu deux fois et `signalements_ouverts_direction` trois fois au chargement** ; causes
  non établies (le flux des alertes `alertesProvider` est partagé ; une autre lecture vit dans
  `core/gestion_eleves/signalements_eleve.dart`), non traitées.
- **Même défaut ailleurs, hors zone, non traité** : Praxis dans l'espace du candidat (`praxis_candidat.dart`) vit sous un
  `LayoutBuilder` comme celui du tableau de bord (§3.2) ; à reprendre par le lot qui touche cet espace, avec
  `IlotVivant`.

## 1. Les appels au serveur : tableau de bord et coquille de la direction

### 1.1 En production, avant H7 (lecture seule, 17/12/2026)

`pg_stat_statements` (32 jours) : `com_lister_fils` 35 510 appels, 1 031 ms en moyenne (lot H9) ;
`signalements_ouverts_direction` 13 905 ; `com_non_lus_par_objet` 12 715 (100 ms) ; `compteurs_gestion_eleves` 2 807
(69 ms) ; `dossiers_en_attente` 914 (246 ms) ; `indicateurs_admin` 397 (342 ms) ; table `notifications` 41 143 lectures.

Journal de l'API, ouverture du tableau de bord le 17/12 à 10:33 UTC : **environ 39 appels dans la première minute** ;
rechargement à 10:37 : **89 appels**. Détail de la première minute (hors jeton et `mon_horloge`) :

| Appel | Qui le fait (fichier, fournisseur) | Fois au chargement, avant H7 |
| :--- | :--- | :--- |
| `mes_capacites` | `core/gestion_eleves/capacites_direction_supabase.dart`, `capacitesDirectionProvider` | 2 (cause du doublon inconnue) |
| `indicateurs_admin` | `core/admin/service_admin.dart`, `indicateursProvider` | 1 |
| `signalements_ouverts_direction` | `core/alertes/alertes_supabase.dart`, `AlertesSupabase.suivre` (`alertesProvider`) | 3 (cause non établie) |
| `dossiers_en_attente` | `core/dossier/service_validation.dart`, `dossiersEnAttenteProvider` | 1 |
| `attentes_recrutement` | `core/candidature/attentes_recrutement_supabase.dart`, `attentesRecrutementProvider` | 1 |
| `etat_file_courriels` | `core/candidature/prevenir_candidats_supabase.dart`, `etatFileCourrielsProvider` | 1 |
| `lister_candidatures` | `core/candidature/candidatures_direction_supabase.dart`, `pageCandidaturesProvider` (visages, pièces) | 4 |
| `lister_creneaux_entretien` | `core/candidature/creneaux_direction.dart`, `creneauxDirectionProvider` | 1 |
| `com_non_lus_par_objet` | `features/com_messages/messages_metier_supabase.dart` : `nonLusMessagesProvider` (compteur de la barre), `dernierNonLuProvider` (tableau de bord), veille des messages à son ouverture | 3 |
| `com_lister_fils_resume` | même fichier, la case des messages | 2 |
| `notifications` (table) | `core/capacites/notifications_supabase.dart` : `notificationsTuteurProvider` (cloche), veille de fraîcheur à son ouverture | 6 |
| `com_mes_annonces` | `features/com_annonces/annonces_direction_supabase.dart`, cloche (`etat_annonces_cloche.dart`) | 2 |
| `compteurs_gestion_eleves` | `core/gestion_eleves/compteurs_supabase.dart`, `compteursGestionProvider` (barre et « À faire ») | 1 |
| `demandes_creneaux_direction` | `core/gestion_eleves/demandes_creneaux_supabase.dart`, `nombreDemandesCreneauxATraiterProvider` (barre) | 1 |
| `journal_audit` | `core/journal/service_journal.dart`, `activiteRecenteProvider` (« Ce qui a changé ») | 1 |
| `profiles`, `ma_capacite_eleve`, `mon_nom_a_corriger`, `ma_preference_theme`, `ma_langue_communication` | coquille de l'application, avant toute page | 1 à 2 chacun |

### 1.2 Lectures périodiques, page ouverte

| Lecture | Où | Cadence | Après H7 |
| :--- | :--- | :--- | :--- |
| `signalements_ouverts_direction` | `AlertesSupabase.suivre`, `Timer.periodic(intervalle)` | 1 par minute | **gardée** (NON FAIT, §2.3) |
| `compteurs_gestion_eleves` | `compteursGestionProvider`, `relireApresSiVue(60 s)` | 1 par minute, onglet visible | gardée (pas de signal complet) |
| `demandes_creneaux_direction` | `nombreDemandesCreneauxATraiterProvider`, `relireApresSiVue(60 s)` | 1 par minute, onglet visible | gardée (pas de signal complet) |
| `com_non_lus_par_objet` | veille des messages, sur signal `com_signaux` | à chaque signal | sur signal ; une seule lecture pour la barre et le tableau de bord |
| `notifications` | veille de fraîcheur, sur signal Realtime | à chaque signal | inchangé (sur signal) |
| version de l'application | `core/version/nouvelle_version.dart`, `cadenceVersion` | 1 par 15 min | inchangé (hors données) |

**Compteurs de la barre** : messages non lus relus à chaque signal `com_signaux` (et une fois à l'ouverture de la
veille) ; cloche relue à chaque signal de la veille de fraîcheur ; compteurs des élèves et des demandes, une fois par
minute tant que l'onglet est visible, en plus des signaux.

### 1.3 Après H7 (code de la branche ; non mesuré en production)

- **Avant le premier contenu, le tableau de bord ne lit plus que trois choses** : ses capacités (`mes_capacites`), ses
  alertes (`signalements_ouverts_direction`) et ses six chiffres (`indicateurs_admin`). Les autres lectures du tableau de
  bord (`dossiers_en_attente`, `attentes_recrutement`, `etat_file_courriels`, messages non lus) et celles de la barre
  (`compteurs_gestion_eleves`, `demandes_creneaux_direction`, non-lus, cloche : `notifications`, `com_mes_annonces`)
  attendent l'image qui montre les chiffres (`PremierContenu`, `lib/core/fluidite/premier_contenu.dart`). Sur toute autre
  page, rien n'attend. Les doublons de `mes_capacites` et de `signalements_ouverts_direction` restent (causes non
  établies).
- **Une seule lecture des non-lus** pour le compteur de la barre et le dernier message du tableau de bord
  (`nonLusFilsProvider`) : 3 lectures de `com_non_lus_par_objet` au chargement deviennent 2 (la seconde est la relecture
  voulue de la veille des messages à son ouverture).
- Chaque bloc garde son état de chargement : la grille a sa forme (`_SqueletteBento`) jusqu'aux chiffres, puis chaque
  case arrive seule.
- Preuve locale : `test/features/admin_tableau/h7_premier_contenu_test.dart` (avant les chiffres, seule la lecture des
  chiffres est partie ; après, chaque lecture secondaire part une fois).

## 2. Les traits fugitifs : hypothèses, une par une

Méthode : la démonstration de la direction (`/?demo=admin`) construite en `--profile`, ouverte dans Chromium à 412 × 915
avec un rapport de pixels de **2,625** puis **2,75** ; la page défile par pas de molette (40 pas), chaque image est
comparée aux autres positions : une ligne d'un pixel qui n'existe qu'à certaines positions est un trait fugitif.

### 2.1 Bords anticrénelés aux positions fractionnaires : **CONFIRMÉ, c'est la cause des traits du tableau de bord**

Dans une carte à lignes (`CarteLignes`), le filet entre deux lignes est peint sur un pixel logique, puis la ligne
suivante peint son fond plein par-dessus. Quand la ligne tombe juste sur un pixel physique, le filet est entièrement
caché ; à 2,625 ou 2,75, presque toutes les positions du défilement sont fractionnaires : le pixel partagé est lissé,
le fond ne le couvre qu'en partie et le filet transparaît en trait fin sur toute la largeur de la carte, puis disparaît
à la position suivante. C'est le « contenu en dessous qui se bat avec la première couche ».

Preuve dans le navigateur (avant) : traits à y = 882, 885, 1207 et 1210 (2,625) et 924, 1265 (2,75), entre les lignes
des alertes, sur la largeur de la carte (x 42 à 1038), présents à 34 à 71 % des positions, absents à l'arrêt quand la
ligne tombe juste. Après : **0 trait** aux mêmes positions, aux deux rapports.
Preuve en test : `test/core/widgets/h7_filet_fond_de_ligne_test.dart` (rendu réel, 2,625 et 2,75, ligne décalée de
0,3 point : écart du filet 6 et 5 niveaux avant, 0 après ; à l'arrêt, ligne tombée juste : la même image octet pour
octet).

Correction, une fois, dans le composant commun : `FondDeLigne` (`lib/core/widgets/carte_lignes.dart`) peint le fond
d'une ligne et déborde d'**un pixel physique** au-dessus d'elle quand un filet la précède ; il est utilisé par
`SettingRow` à plat et par la ligne d'alerte (`lib/features/alertes/ligne_alerte.dart`, accord du pilote). En première
ligne ou hors d'une carte, il peint exactement sa place.

Aux autres hauteurs de la page, l'outil signale encore des variations d'un pixel, en nombre égal avant et après : ce
sont des bords **permanents** (contour d'une case, haut d'un nombre), visibles aussi à l'arrêt, dont le lissage suit la
position ; segments de 125 à 370 px dans une case, écart de 3 à 27 niveaux, jamais à travers l'écran. Les faire
disparaître changerait l'aspect des cases : non fait.

### 2.2 La lumière animée et les animations sans couche propre : **CONFIRMÉ comme cause de la lourdeur, pas des traits**

Voir §3 : à l'arrêt, avant H7, tout le contenu du tableau de bord était remis en page et repeint **à chaque image**
(environ 790 objets par image au téléphone, 660 à l'ordinateur). Ce travail n'a pas produit de trait dans les balayages,
mais il rend chaque image chère, donc le défilement saccadé.

### 2.3 La relève des alertes (accord sous condition du pilote) : **preuve incomplète, NON FAIT**

Lu en production (lecture seule) : `signalements_ouverts_direction()` rend tous les `student_concern` dont le statut
n'est pas « clos ». Le déclencheur `push1_signalement` (après insertion, ou mise à jour du statut) appelle
`push1_depuis_signalement` : une ouverture écrit une notification à chaque membre actif de la direction (table publiée,
donc un signal) ; « transmis » ou « clos » ne met à jour que les notifications qui attendaient un geste (aucune
écriture si aucune n'attend) ; « en examen » n'écrit rien. `student_concern` n'est pas dans la publication
`supabase_realtime` (`sessions`, `groupes`, `groupe_membres`, `annotation_layer`, `session_shared_content`,
`groupe_creneaux`, `notifications`, `demande_evenements`, `com_signaux` ; depuis H9, #990, migration
`20261217900100`, `session_shared_content` en sort et `student_concern` n'y entre toujours pas). Donc une alerte qui finit peut ne produire
aucun signal : retirer l'horloge la laisserait affichée. `alertes_supabase.dart` et `veille_fraicheur.dart` ne sont pas
touchés.

### 2.4 La vidéo de la salle (vue de plateforme) : **NON PROUVÉ**

La démonstration de la salle (`/demo/salle?role=enseignant&etat=eleves`, 412 × 915 à 2,625 et 1440 × 900) n'a pas de
flux vidéo ; 30 images à l'arrêt : 0 trait, 0 objet repeint. Le découpage de l'écran en plusieurs toiles autour d'un
élément vidéo HTML ne se reproduit pas sans vidéo. À prouver sur le téléphone du directeur pendant une séance.

## 3. La lourdeur du tableau de bord : la cause trouvée

### 3.1 Ce qui se passait

Relevé par test de widget (`debugProfilePaintsEnabled`, `debugPrintMarkNeedsLayoutStacks`) sur la démonstration de la
direction posée 40 s (lumières finies, ressorts au repos), puis 30 images :

| | Téléphone 412 à 2,625 | Ordinateur 1440 |
| :--- | :--- | :--- |
| Avant H7 (base de la branche) | 23 610 objets peints, **787 par image** | 19 770, **659 par image** |
| Après H7 | 120, **4 par image** (Praxis dans son îlot) | 120, **4 par image** |

La pile de mise en page montrait la cause : `VieDesRessorts._tic` → `setState` → `_LayoutBuilderElement._scheduleRebuild`
→ `markNeedsLayout` remonté sur une soixantaine de niveaux. Un widget qui se reconstruit à chaque image sous un
`LayoutBuilder` oblige ce `LayoutBuilder` à se remettre en page ; la mise en page remonte jusqu'à la première frontière,
et tout ce qui est sur le chemin se repeint. Au tableau de bord, trois choses vivent à chaque image sous le
`LayoutBuilder` du bento : **Praxis éveillé** (`PraxisVivant`, cause principale à l'arrêt), **l'eau** des cases
(`NiveauEau`), et **le parcours des candidats** (`ParcoursCandidats`, horloge `toujours` vraie, même au téléphone où il
ne dessine aucun point). La lumière qui tourne (`HaloLumiere`) fait de même pendant ses tours.

### 3.2 La correction, une fois, dans le core

- `IlotVivant` (`lib/core/vivant/ilot_vivant.dart`) : une portée de construction à lui (un `LayoutBuilder`), une
  taille qui ne vient que des contraintes reçues (frontière de mise en page) et sa propre couche (frontière de dessin).
  Il répond lui-même aux mesures (intrinsèques, mise en page à blanc) comme l'enfant qu'il entoure. Posé autour de
  Praxis (`heros_praxis.dart`), de l'eau (`bento_vivant.dart`, `parcours_candidats.dart`) et de la lumière qui tourne
  (`halo_lumiere.dart`, pour toutes ses utilisations).
- `ParcoursCandidats` : l'horloge des ressorts se tait quand les largeurs sont posées ; les points ont leur propre
  horloge (`_HorlogeDesPoints`), qui ne fait que repeindre leurs liens, et seulement quand le parcours est en ligne (à
  l'ordinateur).
- `PageShell` : le contenu qui défile a sa propre couche (`RepaintBoundary`) : pendant le défilement, la page se
  déplace sans être redessinée.
- Preuves locales : `test/features/admin_tableau/h7_repos_test.dart` (à l'arrêt, 10 objets au plus par image et aucun
  texte, téléphone et ordinateur), `test/core/widgets/h7_couches_test.dart` (l'îlot borne le travail à son enfant, ne
  change ni sa place ni sa taille, répond aux mesures).
- **À l'arrêt, rien ne change** : captures du tableau de bord avant et après (390 à 2,625 et 1440), **0 pixel
  différent** (`test/capture/h7_fluidite_capture_test.dart`, lancé sur la base puis sur la branche).

## 4. Défilement : travail de Flutter par image, avant et après

Construction web `--profile` de la démonstration de la direction (`/?demo=admin`), avant (base de la branche) et après,
mesurées l'une après l'autre sur la même machine sans autre charge ; Chromium à 412 × 915, processeur ralenti 4 fois ;
5 s à l'arrêt, puis un défilement tactile scripté (3 000 points vers le bas puis vers le haut, vitesse d'un doigt).
Durées en millisecondes, par image ; « lentes » : images où Flutter a travaillé plus de 16,7 ms.

| Rapport | Moment | Images | Travail par image (médiane) | 95 % des images sous | Lentes (> 16,7 ms) | Dessin (médiane) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2,625 | arrêt, avant | 33 | 13,8 | 19,2 | 6 | 8,7 |
| 2,625 | arrêt, après | 33 | 8,0 | 9,5 | 1 | 2,5 |
| 2,625 | défilement, avant | 98 | 17,1 | 25,9 | **51** (52 %) | 10,2 |
| 2,625 | défilement, après | 108 | 8,5 | 22,7 | **9** (8 %) | 2,3 |
| 2,75 | arrêt, avant | 32 | 15,6 | 17,8 | 5 | 9,7 |
| 2,75 | arrêt, après | 35 | 7,6 | 8,8 | 1 | 2,2 |
| 2,75 | défilement, avant | 101 | 17,0 | 29,0 | **53** (52 %) | 10,3 |
| 2,75 | défilement, après | 111 | 8,2 | 19,2 | **6** (5 %) | 2,5 |

Le dessin de chaque image passe d'environ 10 ms à 2,5 ms : la page n'est plus redessinée à chaque image, ni à l'arrêt
(îlots, §3), ni pendant le défilement (contenu dans sa couche). Il reste quelques images lentes au départ et à l'arrêt
du geste. Ce ne sont pas des images par seconde : sans carte graphique, le navigateur ne peut pas montrer la cadence
réelle d'un téléphone (§0).

Balayage des traits après H7, même méthode qu'au §2.1 (40 pas) : **0 trait fugitif** à 2,625 et à 2,75 en haut de la
page (4 et 2 avant). Images : `docs/current/captures/E2E/h7-fluidite/trait-avant-apres-2625.png` (la même position du
défilement avant et après, puis les mêmes images au contraste multiplié par 8 : le filet avant, rien après) ;
`tableau-repos-390-2625.png` et `tableau-repos-1440.png` : le tableau de bord à l'arrêt après H7, identique pixel pour
pixel à la base (§3.2).

## 5. Ce qui reste

- Prouver en production, sur le téléphone du directeur : premier contenu et chargement complet (DIR-1), défilement et
  traits (DIR-2), sur le tableau de bord et dans une vraie séance.
- La relève d'une minute des alertes : après un signal serveur à chaque changement de statut de `student_concern`
  (H9), la remplacer par le signal, avec une relecture de secours au retour au premier plan.
- Les relectures de 60 s des compteurs des élèves et des demandes : les remplacer quand leurs tables auront un signal.
- Les doublons de `mes_capacites` et de `signalements_ouverts_direction` au chargement.
- La salle : mesurer avec une vraie vidéo ; Praxis du candidat dans un `IlotVivant` (hors zone).

## Ajout du pilote (18/12/2026) : une garde de trois secondes

La lecture des chiffres du tableau de bord (`indicateurs_admin`) n'a pas de délai de réponse. Sans garde, une lecture qui
ne répond jamais aurait retenu indéfiniment la cloche, les messages et les compteurs de la barre. Le tableau de bord
libère donc les lectures secondaires au plus tard trois secondes après son ouverture, même sans chiffres
(`_attenteMaxPremierContenu` dans `tableau_de_bord_page.dart`). Preuve : le test « chiffres sans réponse : les lectures
secondaires partent après 3 s » de `h7_premier_contenu_test.dart`, qui échoue sans la garde (seule `indicateurs` est
lue) et passe avec.
