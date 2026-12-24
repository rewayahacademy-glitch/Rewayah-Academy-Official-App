# Défaut du compilateur web : note pour la session Application (23/12/2026)

1. **Quoi** : une variable remise dans un `catch` après un `await`, puis lue par un `setState`, peut être relue avec une ancienne valeur.
2. **Règle du langage** : une variable locale garde sa dernière valeur, même lue par une fonction. Le web la viole ; ce n'est pas une différence prévue.
3. **Preuve** : `tool/compilateur_web/erreur_catch.dart`. Hors du web (`dart run`) et au niveau 0 : « ferme ; reste ouvert : echec ». Niveaux 1 à 4 : « reste ouvert : null ».
   `dart compile js -O4 -o /tmp/z.js tool/compilateur_web/erreur_catch.dart && (echo 'globalThis.self=globalThis;'; cat /tmp/z.js) > /tmp/r.js && node /tmp/r.js`
4. **Défaut reconnu** : signalement public dart-lang/sdk n° 64706, corrigé le 28/10/2026 par l'équipe de Dart. Rien trouvé dans la documentation officielle.
5. **Versions essayées** : Dart 3.13.7 (la nôtre, Flutter 3.47.9) et 3.14.4 (dernière stable) : faux. Dart 3.15.0 bêta du 22/12 : juste.
6. **Ne pas changer le niveau de construction** : aucun niveau de 1 à 4 n'est sûr. Le poids n'a donc pas été mesuré.
7. **Remède dès maintenant** : `final String? dite = lue;` après le `catch`, puis n'employer que `dite`. Vérifié au niveau 4. Ensuite, passer à la version stable qui portera Dart 3.15.
8. **Balayé** : le JavaScript de `main` et de la PR 1082 au niveau 4, 2 945 fonctions asynchrones sur 3 547 et 711 `catch` sur 720. Aucun écran faux trouvé.
9. **Juste par chance, à protéger** : `lib/features/absences_periode/feuille_absence_periode.dart`, la variable `erreur` de `_faire`.
10. **Pas balayé** : le JavaScript des autres PR ouvertes ; leur code n'ajoute pas cette tournure.
