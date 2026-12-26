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
   compilateur tombe juste. Comparée au compilateur sur 24 800 fonctions tirées au hasard. Quatre formes lui échappent, aucune
   trouvée dans `lib/` le 26/12/2026 : un type simple derrière un `typedef` ; une `extension type` sur un texte ; un champ changé
   dans le `catch`, puis lu par une méthode ; un champ statique écrit par sa classe (`S.s = …`). À retirer avec Dart 3.15.
7. **Remède dès maintenant** : `final String? dite = lue;` après le `catch`, puis n'employer que `dite`. Vérifié au niveau 4. Ensuite, passer à la version stable qui portera Dart 3.15.
8. **Balayé** : le JavaScript de `main` et de la PR 1082 au niveau 4, 2 945 fonctions asynchrones sur 3 547 et 711 `catch` sur 720. Aucun écran faux trouvé.
9. **Juste par chance, à protéger** : `lib/features/absences_periode/feuille_absence_periode.dart`, la variable `erreur` de `_faire`.
10. **Pas balayé** : le JavaScript des autres PR ouvertes ; leur code n'ajoute pas cette tournure.

## Complété le 26/12/2026 : un détecteur exact, et la liste

11. **La cause, lue dans la correction de l'équipe de Dart** : au passage d'un `try`, l'outil veut poser une seule fois une valeur constante (souvent `null`) qui sert plusieurs fois après. Il la pose à un endroit qu'il n'écrit jamais. Au succès, la variable n'est pas déclarée (la page plante), n'est jamais posée, ou garde un ancien objet. L'attente (`await`) n'y est pour rien.
12. **La forme touchée** : une variable qui a sa valeur avant le `try`, qu'un `catch` change, lue directement après le `try`, puis prise par une fermeture (`setState`). Seulement lue, seulement prise, ou prise d'abord et lue ensuite : épargnée. Écrire `null` dans le `try` ne protège pas. Chaque forme est dans `tool/compilateur_web/exemples.dart`.
13. **Le remède du point 7 tient** si la fermeture lit `dite` elle aussi. Une fonction à part qui rend le résultat protège aussi.
14. **Le détecteur** : `tool/compilateur_web/chercher.sh` construit l'application comme la mise en ligne et nomme chaque fonction touchée, avec son endroit et le code que l'outil a écrit pour elle. Il ne devine pas : il lit le travail interne de l'outil officiel. `tool/compilateur_web/essai.sh` le vérifie en six secondes. Jouer l'écran ne suffit pas : une fonction touchée peut être juste par chance, jusqu'au prochain changement voisin.
15. **Ce qui est en ligne** (`main`, dcbf72ddd) : 141 684 fonctions lues, paquets compris, trois touchées.
    - `lib/features/admin_candidature/piece_decision.dart`, `_decider` : **fausse**. Après une décision réussie sur une pièce, le code relit la réponse « hors ligne » et se croit en échec : aucun message, et la page n'apprend pas la décision.
    - `lib/features/absences_periode/feuille_absence_periode.dart`, `_faire` : juste par chance (le point 9).
    - `lib/features/alertes/feuille_signalement.dart`, `_faire` : sans effet, la valeur oubliée ne sert que dans un cas impossible.
16. **Les demandes de la Bibliothèque, réunies** (#1101, #1115, #1140, #1143, #1156, #1184, #1190, #1192) : aucune de plus.
17. **Dernière version stable essayée** : Dart 3.14.5 (22/12/2026), toujours faux.
