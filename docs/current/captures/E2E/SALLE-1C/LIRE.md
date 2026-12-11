# SALLE-1C : entrer dans la salle en un toucher (preuve du 11/12/2026)

**Ce qui est faux ou non prouvé, d'abord.**

- Aucune fonction n'est « passée » : `passe=true` exige le script à deux contextes sur l'aperçu et la validation du
  directeur. Ces images viennent de **tests widget** (la vraie `SallePage`, un moteur factice, un essai factice dont
  l'image est une silhouette de démonstration), pas d'un navigateur. **Rien n'est prouvé sur une vraie caméra ni un vrai
  micro, ni sur Safari iPad, ni sur Android.** L'enregistrement Playwright (`tool/e2e/`) n'a pas été rejoué (pas de pile
  locale ici).
- E06, « d'une main » : **FAUX.** Sur l'Accueil du parent à 390 x 844, le bouton « Essayer la caméra et le micro avec … » est
  à 32 % de la hauteur de l'écran (tiers haut), pas sous le pouce. Le bouton fait presque toute la largeur et plus de 48 de
  haut, il n'y en a qu'un, mais il n'est pas en bas. Le remettre en bas change l'Accueil de la famille : non fait.
- E03 : les noms sont traduits par mots-clés sur les libellés anglais que donnent Chrome et Safari (`front`, `back`, `rear`,
  `speakerphone`, `earpiece`, `headset`) et sur « avant », « arrière », « écouteur », « casque ». Les libellés réels d'un
  iPhone ou d'un Android n'ont **pas** été relevés ici : un libellé inconnu reste affiché tel quel (sans identifiant matériel).
- L'attente de l'entrée est maintenant l'avant-salle elle-même. Conséquences à connaître : pendant l'entrée, la sortie est
  « Retour » (sans confirmation, puisqu'on n'est pas encore dans la salle) ; la salle n'affiche plus ses commandes ni son
  bandeau pendant ces quelques instants ; le navigateur demande l'accès à la caméra et au micro **dès l'arrivée** à
  l'avant-salle (avant : après un toucher sur « Essayer »).
- Le moteur n'ouvre ni caméra ni micro en rejoignant (ils s'ouvrent au geste, `reglerMicro`, `reglerCamera`) : l'image de
  l'attente reste donc ouverte pendant toute l'entrée et se ferme quand l'écran s'en va. À vérifier sur un vrai appareil.
- `FaconPassage.voile` et `AppMouvement.passageArche` (le voile de l'ancienne arche) sont toujours dans `core/mouvement` et
  ses tests, mais plus rien ne les déclenche dans l'application : code mort laissé, à retirer sur ordre.
- NON FAIT, hors des critères E : Praxis qui tient une pancarte à l'entrée (SPEC §6) et ses gestes neufs (§9, à montrer au
  directeur avant d'entrer dans l'application) ; l'erreur de caméra dans la barre (SPEC §0) ; l'en-tête de l'avant-salle
  (classe, enseignant), les trois barres de connexion et « Écouter un son » (SPEC §7).
- T07 : la Bibliothèque a désormais **une** croix (celle de sa tête). « Ranger le document » est une ligne avec l'icône
  d'un document. La flèche « Revenir » de la fiche reste : elle va de la fiche à l'étagère, elle ne ferme pas le panneau.

## Une ligne par fonction

| Fonction | Verdict | Preuve |
| :-- | :-- | :-- |
| E01 un toucher sur « Rejoindre », l'attente avec son image et le niveau du micro, un second écran au plus | VU (tests) / NON VU (navigateur) | `test/features/salle/entree_1c_test.dart` E01 (enseignant, adulte, enfant x 6 tailles) ; `*-e01-attente.png` (36 images) |
| E02 « Essayer la caméra et le micro » mène à la même attente, sans plein écran clair ni écran de vérification | VU (tests) / NON VU (navigateur) | E02 (x 18 + 3 en sombre) ; `*-e02-avant-salle.png` (36 images) |
| E03 « Caméra avant », « Caméra arrière », « Haut-parleur », « Écouteur » | VU (tests) / NON VU (vrais libellés) | E03 (unitaires et menu 390 et 1280) ; `*-e03-choix-camera.png`, `*-e03-choix-micro.png` |
| E04 une phrase par étape, aucun écran muet plus de 2 s | VU (tests) / NON VU (durées réelles) | E04 (une phrase à chaque étape, « plus long que d'habitude » à 8 s) ; `*-e04-attente-longue.png` |
| E05 au plus un conseil de Praxis, qui ne pousse pas l'aperçu | VU (tests) | E05 (6 tailles, dix tours de conseil : l'aperçu et « Conseil suivant » ne bougent pas ; aucun conseil en entrée) ; `*-e05-conseil-1.png`, `*-e05-conseil-2.png` |
| E06 l'heure locale une fois et le bouton | VU (tests) | `test/teaching_core/a/carte_seance_1c_test.dart` (6 tailles, enseignant et élève), `test/features/accueil_famille_test.dart` (6 tailles) ; `*-e06-carte.png`, `*-e06-accueil.png` |
| E06 le parent entre en un toucher | VU pour le bouton unique (un toucher = un appel) / NON VU pour la navigation réelle de l'Accueil | idem |
| E06 d'une main | **FAUX** (32 % de la hauteur à 390 x 844) | `390x844-parent-clair-e06-accueil.png` |
| T07 (reste) une seule croix de panneau, « Ranger le document » n'en est pas une | VU (tests) | `test/features/salle_seance/bibliotheque_1c_test.dart` (1024, 1280, 1440) |

## Ce que les tests changent

Les tests suivants visaient l'ancien parcours ; leur objet est mis à jour, jamais leur exigence :
`test/features/salle/avant_salle_test.dart` (l'essai s'ouvre seul), `test/features/salle_test.dart` (l'arche devient
l'attente, « Quitter » devient « Retour », l'essai de l'attente), `test/core/mouvement/transitions_salle_test.dart`,
`test/core/tc_horloge/heure_double_test.dart` (« En ce moment » retiré),
`test/teaching_core/a/espace_groupe_page_test.dart`, `test/widgets/catalogue_galerie_test.dart`.

Supprimés : `lib/core/widgets/entree_arche.dart` (l'arche claire), la classe `HeureCouranteDouble` (le troisième bloc
d'heures), les clés de texte `salle.ouverture`, `salle.verificationMateriel`, `salle.connexion`.

Régénérer : `CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1C flutter test test/features/salle/entree_1c_capture_test.dart
test/teaching_core/a/carte_seance_1c_test.dart` puis, pour l'Accueil du parent,
`flutter test test/features/accueil_famille_test.dart --name "captures de l accueil du parent"` (même `CAPTURE_DIR`).
