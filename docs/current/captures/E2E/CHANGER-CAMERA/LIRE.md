# CHANGER-CAMERA : captures (12/12/2026)

Source : `test/capture/changer_camera_capture_test.dart` (vraies polices, `chargerPolicesDuDepot`, iOS simulé, une seule caméra énumérée). L'aperçu de la caméra est un cadre vide : aucune caméra sous `flutter test`.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `avant_salle_changer_camera_390_1_repos.png` | Avant-salle à 390 : « Changer de caméra » est proposé malgré une seule caméra (CAM-05). Regardée : le bouton est lisible, aligné à droite, rien ne déborde. |
| `avant_salle_changer_camera_390_2_menu.png` | Le menu : « Caméra avant », « Caméra arrière ». Regardée : le menu s'ouvre sous le bouton, sans rien recouvrir d'illisible. |

**NON FAIT, donc aucune capture** : la ligne « Changer de caméra » dans le menu « Plus » de la salle (390 et 768). Elle n'existe pas (partie 2, plafond de lignes atteint, voir la PR). Le basculement réel n'est prouvé qu'une fois essayé sur iPad.
