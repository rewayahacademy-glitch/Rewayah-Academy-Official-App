# Sources de vérité de la salle (audit du 10/12/2026)

Relevé en lecture seule de `main` (8a8815af), par un sous-agent, relu par le pilote. Chemins sous `lib/`.
Règle cible : **un état = un fournisseur**, que tous les écrans lisent. Aucun écran ne recalcule.

## 1. Page courante du mushaf (le directeur voit 493, 492 et 491 en même temps)

| Source | Écrit par | Lu par | Écart |
| :--- | :--- | :--- | :--- |
| A. Page en direct (493) | `salle_enseignant/presentation_coran.dart` (~l. 130-150) par le canal de données LiveKit | `contenuPresenteProvider` : mushaf (`salle/salle_page.dart:3476-3506`), `panneau_enseignant.dart:92` | juste |
| B. Mémoire locale (492) | `salle_page.dart:3522` **dans `build()`** | `_pageRetenue()` `salle_page.dart:2815-2821` par `ref.read` (non réactif) → Bibliothèque « La classe s'était arrêtée page N », « Partager page N » (`salle_enseignant/etagere_supports.dart:397, 629, 670, 780`) | un temps de retard ; clé `groupeId` absente pour un remplaçant → tombe sur C |
| C. Serveur (491) | `MemoirePageClasse._envoyer` → RPC `enregistrer_page_presentee` (erreurs avalées) | `FutureProvider` lus **une fois, jamais invalidés** (`salle/position_reprise.dart:50-67`) : page de la classe « On reprend page N » (`fiche_groupe/fiche_groupe_page.dart:695`), préparation, cahier (`cahier/cahier_page.dart:403, 622`) | périmé dès la première page tournée |
| D. Page de l'élève | `student_reading_position` (rôle) | fiche de séance (`salle/fiche_seance.dart:27-31, 243-246`) | autre concept (page atteinte par l'élève) montré comme la page de la classe |

**Cible** : un seul `pageClasseProvider` = A si une page est présentée, sinon B (réactif), sinon C ; C invalidé après
chaque écriture réussie et à chaque retour sur l'écran ; écriture hors de `build()`. La fiche dit « page atteinte par
Untel » et non « page ». Aucune migration.

## 2. Partage (« La classe le voit maintenant » et « Vous le regardez seul » en même temps)

Ce ne sont pas des états : ce sont deux textes d'aide de boutons, affichés dès que le bouton existe
(`etagere_supports.dart:560-566, 576-577, 657-660, 691`). L'état réel est `contenuPresenteProvider != null`
(`salle_page.dart:2405, 2420`). **Cible** : un seul texte, choisi par cet état.

## 3. Présence (« pas encore arrivé » et « Connexion interrompue » en même temps ; après : « Pas encore là » et 0/0/0)

| Source | Lu par | Écart |
| :--- | :--- | :--- |
| a. Participants LiveKit | scène « Votre élève n'est pas encore arrivé » (`salle/scene_classe.dart:189-214, 522`) | ne voit que le direct |
| b. Vue `presence_seance_v`, relue toutes les 20 s (`core/presence/service_presence.dart:297, 343`) | panneau des élèves (`salle_seance/depuis_salle.dart:309-319`) : tout état inconnu avec une entrée passée devient « Connexion interrompue » | ne s'accorde pas avec a |
| c. Brouillon du cahier | « Pas encore là » (`core/widgets/ligne_presence.dart:62`) ; compteurs (`cahier/vue_cahier.dart:~206-232`) qui **n'incluent pas** `enAttente`, `planifiee`, `inconnu` | 0/0/0 alors qu'une ligne existe |
| Même mots, autre chose | « Connexion interrompue. Reconnexion en cours… » = **mon** lien (`barre_seance_en_direct.dart:767`) | confusion |

**Cible** : une seule fonction `etatEleveEnSalle(presence, participantsLiveKit)` lue par la scène, le panneau et
l'après-séance ; le direct LiveKit prime pendant la séance. Les compteurs du cahier comptent tout le monde (« À
confirmer : 1 »). Mots distincts pour le lien de l'élève et le mien.

## 4. Horloge

Ancre unique `ancreServeurMesureeProvider` (`accueil_famille/ancre_horloge_serveur.dart:135`), mais :
- « L'heure du serveur ne se lit pas pour le moment » est affiché (`salle/avant_salle.dart:173, 588-593`) ;
- le chrono passe en silence sur l'horloge de l'appareil (`salle_seance/chrono_salle.dart:52-70, 236, 284`) ;
- lecteurs en double : `salle_page.dart:537`, `fin_seance_salle.dart:223`, `core/tc_horloge/heure_double.dart:304`,
  `DateTime.now()` bruts dans `salle/synchro_salle.dart` et `salle_page.dart:3427, 3432`.

**Cible** : un seul `maintenantProvider` (ancre, sinon appareil, sans message) ; le texte interne disparaît.
« Après la fin +05:10 » en chiffres à chasse fixe (`chrono_salle.dart:492`).

## 5. Phase de la séance (cinq énumérations parallèles)

`PhaseSeance` (`core/tc_horloge/fenetre_seance.dart:10`), `PhaseChrono` (`chrono_seance.dart:19`), `PhaseFinSalle`
(`salle/fin_seance_salle.dart:71`), `PhaseSalle` (`salle/vue_salle.dart:183`, lien et entrée, pas la leçon),
`PhasePreparationEleve`, `EtatCtaSeance`, plus `VeilleFermeture` côté serveur.

**Cible** : `PhaseSeance` reste la seule phase de la leçon ; `PhaseChrono` et `PhaseFinSalle` en dérivent ;
`PhaseSalle` ne parle que du lien. Fusion progressive, sans changer de comportement visible hors des écarts ci-dessus.

## 6. Entrée : quatre écrans pour une vérification

Une seule route (`/salle`) ; les étapes sont des états de `salle/salle_page.dart` (5 941 lignes) : préparation,
« Avant la classe » (`avant_salle.dart`, fenêtre T-20 à T-5), arche plein écran claire (`salle_page.dart:3411-3415`),
« Ouverture de la salle » et « Vérification de votre micro » (`salle_page.dart:4431-4440`). Essai matériel :
`salle/essai_materiel.dart` (noms d'appareils bruts, `l. 132-141`). Conseils de Praxis qui tournent toutes les 15 s
sous la vidéo (`avant_salle.dart:866-900`).

## 7. Barre rétractable

La carte sombre (retour, vignette, œil) est `CapsuleVideoTelephone` (`salle_seance/telephone_enseignant.dart:78`) :
un toucher sur la vignette ouvre `ProfilTelephone` **vers le bas**, sur la page. L'autre île, « Séance toujours en
direct » (`salle_seance/barre_seance_en_direct.dart`), déplie son détail par-dessus la page (`l. 971-1029`). Règle du
directeur (brief §2.10) : la barre est le moteur de ce qui va et vient, et **s'élargit horizontalement**.
