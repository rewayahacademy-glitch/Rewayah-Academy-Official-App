# SALLE-1D : finir et transmettre (preuve du 11/12/2026)

**Ce qui est faux ou non prouvé, d'abord.**

- Aucune fonction n'est « passée » : `passe=true` exige le script à deux contextes sur l'aperçu et la validation du
  directeur. Ces images viennent de **tests widget** (la vraie `SallePage`, le vrai `CahierPage`, la vraie page de la
  classe, des faux serveurs, des données de démonstration), pas d'un navigateur. **Rien n'est prouvé sur un vrai LiveKit,
  un vrai serveur Supabase ni un vrai appareil** ; `tool/e2e/` n'a pas été rejoué.
- F01 : je n'ai pas la capture du directeur. J'ai traité la scène d'attente de la salle, seul dans la salle après la
  fin prévue (la « grande carte » dite « Votre élève n'est pas encore arrivé »). Si sa carte vide est ailleurs (l'écran
  de fin, une autre page), **ce n'est pas traité**. Deux cas restent à plusieurs touchers : une page ouverte dans la
  salle (la scène n'est alors pas à l'écran, « Quitter » ouvre sa question puis l'écran de fin) ; et l'écran de fin
  après la fermeture par le serveur (un toucher sur « Ouvrir le cahier de transmission », comme avant).
- F02 : « En ligne » n'est plus montré quand le lien tient (décision 1B) ; la pastille que j'ai unifiée est donc surtout
  vue en reconnexion, réseau faible, image coupée. Je n'ai unifié que les pastilles que j'ai trouvées dans la salle, la
  fin de séance et le cahier. Le bandeau d'état de la carte de séance de la famille (`_Bandeau`) n'est pas une pastille :
  inchangé.
- F04 : « la page de reprise juste » = la page que l'enseignant a confirmée dans le cahier est écrite au serveur
  (`enregistrer_page_presentee`, déjà là) puis les lectures sont relues. **Si l'enseignant corrige la reprise en choisissant
  une sourate et un verset, aucune page n'est connue : la page de la classe garde celle du serveur.** Je n'ai pas pu savoir
  (pas de lecture de `supabase/`) si le dépôt du cahier met déjà la reprise à jour de son côté.
- E06 : le bouton est épinglé **seulement** sur téléphone en portrait (largeur de téléphone, hauteur d'au moins 560). Sur
  tablette, ordinateur et téléphone couché, rien ne change. Épinglé, il flotte au-dessus du contenu qui défile et de la
  barre basse ; il vient **en dernier** dans l'ordre du clavier et du lecteur d'écran (avant : en premier). À vérifier sur
  un vrai téléphone.

## Une ligne par fonction

| Fonction | Verdict | Preuve |
| :-- | :-- | :-- |
| F01 après la fin, aucune carte « pas encore arrivé » | VU (tests) / NON VU (navigateur) | `test/features/salle/fin_1d_test.dart` (enseignant, adulte, enfant x 6 tailles ; la scène change toute seule à la fin prévue ; avec du monde dans la salle rien ne change) ; `*-f01-fin-seul.png` |
| F01 l'enseignant va au cahier en un toucher | VU (tests) : un toucher sur « Ouvrir le cahier de transmission » dans la scène | idem, 6 tailles |
| F02 les pastilles d'état ont le même style | VU (tests) | `test/features/salle/pastilles_1d_test.dart` (ligne d'état de la salle, panneau des élèves, fin de séance : même rayon, même corps) ; `*-f02-pastilles.png`, `*-f02-fin-recap.png` |
| F03 « Obligatoire » une seule fois | VU (tests) | `test/features/cahier/cahier_1d_test.dart` (6 états x 6 tailles) ; `*-f03-cahier-*.png` |
| F03 une seule action principale, qui dit quoi faire en premier | VU (tests) : une consigne en tête (« Regardez d'abord l'élève signalé », « Indiquez d'abord où la classe s'est arrêtée », « Tout est prêt »), « Réessayer » seule action pleine en cas d'erreur | idem |
| F04 remplir et envoyer le cahier ; la classe montre la transmission et la page de reprise | VU (tests, parcours de bout en bout dans un seul routeur, 6 tailles) | `test/features/cahier/transmission_1d_test.dart` ; `*-f04-classe-avant.png`, `*-f04-cahier-envoye.png`, `*-f04-classe-apres.png` |
| E06 le bouton « Rejoindre » sous le pouce | VU (tests) à 390 x 844 : dans la moitié basse, au-dessus de la barre basse, l'ordre du reste inchangé | `test/features/accueil_famille_test.dart` (SALLE-1C, 6 tailles) ; `*-e06-accueil.png` |

## Ce que les tests changent

- `test/features/salle_seance/fin_enseignant_test.dart` : la pastille de la fin dit « À compléter » (elle disait
  « Cahier de transmission à compléter », sur une ligne qui dit déjà « Cahier de transmission »).
- `test/features/accueil_famille_test.dart` : le test E06 de 1C ne tenait pas la position (« tiers haut ») ; il exige
  maintenant la moitié basse au téléphone.

Textes : `salle.apresFin.*` (la scène après la fin), `enseignant.cahier.premier*` (la consigne), `enseignant.cahier.sousTitre`
(« Après chaque séance », sans second « Obligatoire »), `enseignant.ficheGroupe.cahier*` (la transmission sur la classe).
Supprimé : `enseignant.cahier.aValider`.

Régénérer : `CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1D flutter test test/features/salle/fin_1d_capture_test.dart`
puis `flutter test test/features/accueil_famille_test.dart --name "captures de l accueil du parent"` (même `CAPTURE_DIR`).
