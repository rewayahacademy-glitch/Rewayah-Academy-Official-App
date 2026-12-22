import '../../core/router/routes.dart';

/// Les vues de premier niveau du Studio (sa navigation propre), dans
/// l'ordre de la navigation.
enum VueStudio {
  /// Aujourd'hui : l'accueil du Studio.
  aujourdhui,

  /// Les canaux, et le canal ouvert.
  canaux,

  /// Les elements enregistres.
  enregistres,

  /// Les brouillons.
  brouillons,
}

/// La vue demandee par l'adresse (`?vue=canaux`) ; Aujourd'hui sinon.
VueStudio vueStudioDepuis(String? nom) {
  for (final VueStudio v in VueStudio.values) {
    if (v.name == nom) return v;
  }
  return VueStudio.aujourdhui;
}

/// L'adresse d'un canal du Studio, son identifiant encode.
String cheminCanalStudio(String canalId) =>
    Routes.canalStudioPour(Uri.encodeComponent(canalId));

/// L'adresse d'une vue du Studio.
String adresseVueStudio(VueStudio vue) => switch (vue) {
  VueStudio.aujourdhui => Routes.adminStudio,
  VueStudio.canaux || VueStudio.enregistres || VueStudio.brouillons => Uri(
    path: Routes.adminStudio,
    queryParameters: <String, String>{'vue': vue.name},
  ).toString(),
};
