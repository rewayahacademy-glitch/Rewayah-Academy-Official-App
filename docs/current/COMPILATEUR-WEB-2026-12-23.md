# Erreur du compilateur web : note pour la session Application (23/12/2026)

1. **Quoi** : après un `await`, une variable changée dans un `catch`, puis comparée, puis lue par un `setState`, peut être relue avec une
   ancienne valeur. L'écran croit à un échec qui n'a pas eu lieu. Les tests ne le voient pas : ils n'utilisent pas ce compilateur.
2. **Le programme** : `tool/compilateur_web/erreur_catch.dart`. Attendu : « ferme », puis « reste ouvert : echec ».
3. **La commande** : `dart compile js -O4 -o /tmp/z.js tool/compilateur_web/erreur_catch.dart && (echo 'globalThis.self=globalThis;'; cat /tmp/z.js) > /tmp/r.js && node /tmp/r.js`.
   Niveaux 1, 2, 3 et 4 : faux (« reste ouvert : null »). Niveau 0 : juste.
4. **Versions** : Flutter 3.47.9, Dart 3.13.7 (stable). Aucune autre version essayée.
5. **Ne pas changer le niveau de construction** : le niveau 2, que j'avais d'abord conseillé, se trompe aussi. Le poids n'a donc pas été mesuré.
6. **Le remède, dans le code** : recopier avant de s'en servir. `final String? dite = lue;`, puis n'utiliser que `dite` dans le `if` et le
   `setState`. Vérifié sur le programme, au niveau 4.
7. **Balayé** : le JavaScript produit au niveau 4 pour `main` et la PR 1082 (2 945 fonctions asynchrones sur 3 547, 711 `catch` sur 720).
   Le détecteur reconnaît les trois variantes du programme. Aucun écran faux.
8. **Un endroit juste par chance**, à protéger : `lib/features/absences_periode/feuille_absence_periode.dart`, la variable
   `erreur` de `_faire`. Il marche aujourd'hui ; un changement voisin peut le casser.
9. **Pas balayé** : le JavaScript des autres PR ouvertes ; leur code source n'ajoute pas cette tournure.
