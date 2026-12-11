# SALLE-1B : la scene libre (preuve du 11/12/2026)

**Ce qui est faux ou non prouve, d'abord.**

- Aucune de ces fonctions n'est « passee » : `passe=true` exige le script a deux contextes sur l'apercu et la
  validation du directeur. Ces images viennent de **tests widget** (la vraie `SallePage`, un moteur factice, le Coran
  page 42), pas d'un navigateur ni d'un iPad. Rien n'est prouve sur Safari.
- T01 : la mesure du son (`<audio>` en pause dans `#livekit_audio_container`) est ecrite et testee avec un moteur factice ;
  elle n'a **jamais tourne sur un vrai Safari iPad**. NON VU en reel.
- Les messages passagers de geste (`AnnonceGeste` : « appel », « recitation », etc.) se posent encore en tete de la salle,
  au-dessus de la page, quelques secondes. Le SPEC §0 les met dans la barre du haut : **non fait**, T02 n'est donc tenu que
  pour ce qui est permanent (capsule, barre d'appel, zoom, connexion, pastille du son, profil).
- T04 : seule la camera passe au rouge. Le micro ferme reste violet (SPEC §4 : « inchange »). Les criteres disent
  « jamais de violet pour un etat coupe » ; la decision du 25/10 (lot salle 3) disait « jamais rouge ». A trancher.
- T07 : la croix de la marge de la page et le « plein ecran » en double ne sont plus la, « Ranger le document » est dans la
  Bibliotheque. La Bibliotheque garde ses trois facons de revenir (pilule de titre, « Revenir », croix) : c'est le lot 1C.
- B04 : couche, la page est limitee par la HAUTEUR (page fixe, aucun defilement) : a 844 x 390 elle ne fait que 25 % de la
  largeur. Le centre (la zone de la page) garde 79 %, les panneaux passent par-dessus.
- B02/B03 : verifies par tests de geometrie ; la capture de « Connexion retablie » ne montre pas le texte (il est en fondu).
- Compromis du « rien ne couvre » : au telephone la page est un peu plus petite (la ligne perd ~15 % de largeur).
- L'enregistrement Playwright (`tool/e2e/`) n'a pas ete rejoue : pas de pile locale dans cet environnement.

## Une ligne par fonction

| Fonction | Verdict | Preuve |
| :-- | :-- | :-- |
| T01 pas de carte « Le son est coupe » | VU (tests) / NON VU (Safari) | `390x844-eleve-light-t01-pastille-son.png` ; tests `salle_test.dart` (e), (e2), `salle_1b_scene_test.dart` |
| T02 rien ne couvre une ligne de versets | VU, sauf messages de geste | `*-coran-partage.png` aux 6 tailles ; 12 tests de geometrie |
| T03 barre d'appel hors de la page | VU | `390x844-*`, `768x1024-*` |
| T04 camera eteinte rouge, allumee sombre | VU (camera) | `390x844-eleve-light-t04-camera-eteinte.png`, `1440x900-enseignant-light-t08-camera-eteinte.png` |
| T05 barre de gauche suit le theme, un seul onglet actif | VU | `1024x768-enseignant-light/dark-coran-partage.png`, `1024x768-enseignant-light-t06-bibliotheque.png` |
| T06 mushaf >= moitie ou panneau par-dessus | VU | `1024x768-...-t06-bibliotheque.png`, `844x390-...-t06-eleves-dessus.png` |
| T07 une facon de fermer, fleches de 48 | VU (fleches, croix de page) / PARTIEL (Bibliotheque) | `1440x900-enseignant-*` |
| T08 tuile eleve plus grande que « Vous » | VU | `1440x900-enseignant-light-t08-camera-eteinte.png` |
| B01 profil se deplie en largeur | VU | `390x844-enseignant-light-b01-profil.png` |
| B02 « Connexion retablie » ne couvre rien | VU (geometrie) / NON VU (texte) | `390x844-*-b02-retablie.png` |
| B03 chiffres sans chevauchement | VU (test image par image) / NON VU en mouvement | `salle_1b_scene_test.dart` B03 |
| B04 telephone couche | VU | `844x390-*` |
| B05 enfant : micro et quitter | VU | `390x844-enfant-light-b05-guidee.png`, `768x1024-enfant-light-b05-guidee.png` |
| SPEC : plus de point vert ni « En ligne » | VU | toutes les captures |
| SPEC : temoin du micro (anneau, barres) dans la barre du haut | VU | `390x844-eleve-light-temoin-micro.png` |
| SPEC : un toucher efface l'ile et la barre | VU | `390x844-eleve-light-toucher-efface.png` |
| SPEC : « Camera desactivee pour ce profil. » retire | VU (test) | `salle_1b_scene_test.dart` |
| SPEC : « autre appareil » en fenetre centree | VU (test, 1440) / NON VU (image) | `salle_1b_scene_test.dart` |
| Fiche du Coran 390 : « Afficher » entier | VU (test de hauteur) / NON VU en image | `etagere_supports_test.dart` |
| « Visite de controle possible » | NON TOUCHE (question en attente) | |

Regenerer : `CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1B flutter test test/features/salle_seance/salle_1b_capture_test.dart`.
