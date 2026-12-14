# LOT 4 ter : captures (14/12/2026)

Ces captures viennent des tests du dépôt, lancés contre des faux et avec les vraies polices : `chargerPolicesDuDepot` de `test/capture/outil_capture.dart`. Elles sont prises à 390 et à 1280 de large. Aucune n'a été prise en production. Les noms (« Famille Exemple », Yasmine, Adam, Sara) sont inventés.

Pour les refaire : `CAPTURE_DIR=docs/current/captures/E2E/LOT4TER flutter test test/features/admin_inscriptions/inscriptions_page_test.dart --name 'captures LOT 4 ter'`.

| Image | Ce qu'elle montre |
| :--- | :--- |
| `lot4ter_01_avis_ar_{390,1280}.png` | Inscriptions, file Acceptées, en arabe, après un placement groupé de 3 élèves (2 placés, 1 refusé) puis « Fermer ». L'avis en haut est en miroir : l'icône d'échec à droite, la croix à gauche, le texte calé à droite et lu de droite à gauche. |
| `lot4ter_01_avis_fr_{390,1280}.png` | Le même avis en français, pour comparer : icône à gauche, croix à droite, texte calé à gauche. Rien n'a bougé. |

## Ce qui était faux, et où

Le composant de l'avis (`AvisFlottant` dans `lib/core/fraicheur/avis_flottant.dart`) était déjà écrit dans le sens du texte (`Row`, `EdgeInsetsDirectional`). En production, la langue de l'application pose le sens au-dessus de la couche des avis (`MaterialApp.locale` dans `lib/app.dart`). L'avis non mis en miroir des captures du LOT 4 bis venait de l'hôte des tests : `hoteRoutant` (`test/support/harnais.dart`) posait le sens droite à gauche sous la couche des avis. Il le pose maintenant au-dessus, comme l'application. Le composant n'a pas été modifié. Le test `test/core/fraicheur/avis_flottant_sens_test.dart` vérifie les positions en arabe (390 et 1280), avec la langue posée comme en production, et vérifie que le français et l'anglais ne bougent pas.

## Reste visible sur ces images

- À 390, l'avis couvre le sélecteur de file (« Acceptées ») et le champ de recherche. Il se pose sous la sous-navigation du domaine, qui est le seul repère (`RepereNavigationHaut`) de cette page. Ce point n'est pas corrigé ici.
- À 390, la sous-navigation du domaine dit « Sections de la page » sur la file Acceptées : cette file n'est pas une page de la barre de la direction.
