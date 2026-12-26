# Défaut du compilateur web : note pour la session Application (23/12/2026, complétée le 26/12)

1. **Quoi** : une variable changée dans un `catch`, puis relue après le `try`, est relue fausse par la version en ligne. Au succès comme à l'échec,
   sans aucune erreur dans la console. Deux formes :
   - une variable locale (texte, nombre, booléen, ou qui peut être `null`) lue directement **et** par une fermeture (`setState`) ;
   - un champ ou une variable globale, sans fermeture, quand le `try` n'attend rien (`await`) ou change lui aussi ce champ.
2. **Règle du langage** : une variable garde sa dernière valeur, même lue par une fonction. Le web la viole ; ce n'est pas une différence prévue.
3. **Preuve** : `tool/compilateur_web/erreur_catch.dart`. Hors du web (`dart run`) et au niveau 0 : « ferme ; reste ouvert : echec ». Niveaux 1 à 4 : « reste ouvert : null ».
   `dart compile js -O4 -o /tmp/z.js tool/compilateur_web/erreur_catch.dart && (echo 'globalThis.self=globalThis;'; cat /tmp/z.js) > /tmp/r.js && node /tmp/r.js`
4. **Défaut reconnu** : signalement public dart-lang/sdk n° 64706, corrigé le 28/10/2026 par l'équipe de Dart. Rien trouvé dans la documentation officielle.
5. **Versions essayées** : Dart 3.13.7 (la nôtre, Flutter 3.47.9) et 3.14.4 (dernière stable) : faux. Dart 3.15.0 bêta du 22/12 : juste, pour les deux formes.
6. **Ne pas changer le niveau de construction** : aucun niveau de 1 à 4 n'est sûr. Le poids n'a donc pas été mesuré.
7. **Remède dès maintenant** : `final String? dite = lue;` juste après le `try`, puis n'employer que `dite`, dehors comme dans la fermeture ; une seule
   lecture de `lue` laissée dans la fermeture rend `dite` fausse aussi. Reposer `lue = null` dans le `try` ne corrige rien. Pour un champ : une variable
   locale, rangée dans le champ après le `try`. Ensuite, passer à la version stable qui portera Dart 3.15.
8. **Un écran faux était en ligne** (26/12/2026) : valider ou refuser la pièce d'un candidat sur sa fiche. Le serveur enregistrait, l'écran ne disait rien.
   Le balayage du 23/12 ne l'avait pas vu. Dix-huit autres endroits avaient la même forme et tombaient juste par chance : ils sont corrigés aussi.
9. **La garde** : `tool/compilateur_web/garde.dart`, jouée par `test/tool/compilateur_web_test.dart` sur tout `lib/`. Elle refuse la forme, même là où le
   compilateur tombe juste. Comparée au compilateur sur 24 800 fonctions tirées au hasard : aucune fonction fausse ne lui échappe. À retirer avec Dart 3.15.
