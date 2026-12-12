# CHANGER-CAMERA-2 : captures (12/12/2026)

Source : `test/capture/changer_camera_2_capture_test.dart` (vraies polices, iOS simulé, faux moteur de salle, données de démonstration, enseignant au téléphone, caméra ouverte).

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `menu_plus_changer_camera_390_clair.png` | Menu « Plus » (tiroir « Bibliothèque ») à 390, thème clair : « Changer de caméra » entre « Cacher » et « Ranger le document ». Regardée : ligne alignée sur les autres, rien ne déborde, la barre du bas n'a pas bougé. |
| `menu_plus_changer_camera_390_sombre.png` | Le même, thème sombre. Regardée : lisible, mêmes positions. |
| `ipad_couche_changer_camera_1194.png` | iPad en paysage (1194 x 834, iOS simulé, composition ordinateur) : la Bibliothèque de l'enseignant, ouverte par sa tuile ou la touche B, porte « Changer de caméra » en tête. Regardée : la colonne de gauche n'a pas bougé, la page garde sa place. |

Non fait : aucune capture de l'élève. L'élève n'a aucune surface (menu, feuille, appui long) pour porter la ligne ; rien n'a été créé.

Non montré : la bascule réelle (aucune caméra sous `flutter test`) ; elle n'est prouvée qu'une fois essayée sur un vrai iPad.
