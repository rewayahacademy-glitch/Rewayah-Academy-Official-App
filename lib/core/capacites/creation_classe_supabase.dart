import 'port_enseignants_classe.dart' show GenreClasse;

/// La valeur serveur d'un genre de classe nouvelle ; « indetermine » n'en
/// est pas une (D1).
String genreClasseSql(GenreClasse genre) => switch (genre) {
  GenreClasse.hommes => 'hommes',
  GenreClasse.femmes => 'femmes',
  GenreClasse.mixte => 'mixte',
  GenreClasse.indetermine => throw ArgumentError.value(
    genre,
    'genre',
    'une classe nouvelle a un genre ou est mixte (D1)',
  ),
};
