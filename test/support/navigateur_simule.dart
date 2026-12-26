// Un navigateur simule pour les tests du retour. Il tient l'historique des
// adresses que l'application publie (`routeInformationUpdated` : une entree
// nouvelle, ou a la place de la courante quand `replace` est vrai), et rejoue
// ses boutons de retour et d'avance comme le fait un vrai navigateur :
// l'adresse de l'entree, avec son etat, revient a l'application
// (`pushRouteInformation`, l'evenement `popstate`), plus tard, jamais pendant
// le geste.
//
// La fleche de l'application recule par `reculerHistorique` ; la garde des
// espaces avance par `RetourFermeFeuille.avancerHistorique` : les deux sont
// branches sur cet historique pendant le test.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/router/retour_bureau.dart';

/// Une entree de l'historique : l'adresse et l'etat que le routeur y a mis.
typedef EntreeNavigateur = ({String adresse, Object? etat});

/// L'historique d'un onglet de navigateur, rejoue dans un test.
class NavigateurSimule {
  NavigateurSimule._(this._tester);

  final WidgetTester _tester;

  /// Les entrees, de la plus ancienne a la plus recente.
  final List<EntreeNavigateur> entrees = <EntreeNavigateur>[];

  /// Le rang de l'entree courante dans [entrees] ; -1 : aucune.
  int rang = -1;

  /// Le nombre de reculs demandes par l'application (sa fleche).
  int reculsDemandes = 0;

  /// Le nombre d'avances demandees par l'application (la garde des espaces).
  int avancesDemandees = 0;

  /// Les adresses de l'historique, dans l'ordre.
  List<String> get adresses => <String>[
    for (final EntreeNavigateur e in entrees) e.adresse,
  ];

  /// L'adresse de l'entree courante.
  String get courante => entrees[rang].adresse;

  /// Le chemin (sans requete) de l'entree courante.
  String get cheminCourant => Uri.parse(courante).path;

  /// Branche le navigateur simule sur l'application du test ; tout se defait
  /// a la fin du test.
  static NavigateurSimule installer(WidgetTester tester) {
    final NavigateurSimule navigateur = NavigateurSimule._(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (MethodCall appel) async {
        if (appel.method == 'routeInformationUpdated') {
          final Map<Object?, Object?> args =
              appel.arguments as Map<Object?, Object?>;
          navigateur._publier((
            adresse: '${args['uri'] ?? args['location']}',
            etat: args['state'],
          ), remplacer: args['replace'] == true);
        }
        return null;
      },
    );
    final bool Function() reculOrigine = reculerHistorique;
    final bool Function() avanceOrigine = RetourFermeFeuille.avancerHistorique;
    final int? Function() rangOrigine = RetourFermeFeuille.rangCourant;
    reculerHistorique = navigateur._reculerDepuisLApplication;
    RetourFermeFeuille.avancerHistorique =
        navigateur._avancerDepuisLApplication;
    RetourFermeFeuille.rangCourant = () =>
        navigateur.rang < 0 ? null : navigateur.rang;
    addTearDown(() {
      reculerHistorique = reculOrigine;
      RetourFermeFeuille.avancerHistorique = avanceOrigine;
      RetourFermeFeuille.rangCourant = rangOrigine;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        null,
      );
    });
    return navigateur;
  }

  /// [installer], et l'observateur que `lib/main.dart` pose avant le routeur : le
  /// retour referme d'abord ce qui est ouvert sur la page.
  static NavigateurSimule avecFeuilles(WidgetTester tester) {
    RetourFermeFeuille.installer();
    addTearDown(RetourFermeFeuille.desinstaller);
    return installer(tester);
  }

  void _publier(EntreeNavigateur entree, {required bool remplacer}) {
    if (remplacer && rang >= 0) {
      entrees[rang] = entree;
      return;
    }
    entrees
      ..removeRange(rang + 1, entrees.length)
      ..add(entree);
    rang = entrees.length - 1;
  }

  bool _reculerDepuisLApplication() {
    if (rang <= 0) return false;
    reculsDemandes++;
    rang--;
    final EntreeNavigateur entree = entrees[rang];
    // Le navigateur rend l'adresse plus tard (`popstate`), jamais pendant le
    // geste de l'application.
    scheduleMicrotask(() => unawaited(_livrer(entree)));
    return true;
  }

  bool _avancerDepuisLApplication() {
    if (rang >= entrees.length - 1) return false;
    avancesDemandees++;
    rang++;
    final EntreeNavigateur entree = entrees[rang];
    scheduleMicrotask(() => unawaited(_livrer(entree)));
    return true;
  }

  Future<void> _livrer(EntreeNavigateur entree) async {
    final ByteData message = const JSONMethodCodec().encodeMethodCall(
      MethodCall('pushRouteInformation', <String, Object?>{
        'location': entree.adresse,
        'state': entree.etat,
      }),
    );
    await _tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      message,
      (ByteData? _) {},
    );
  }

  /// Le bouton de retour du navigateur ; `false` : rien avant.
  Future<bool> retour() async {
    if (rang <= 0) return false;
    rang--;
    await _livrer(entrees[rang]);
    return true;
  }

  /// Le bouton d'avance du navigateur ; `false` : rien apres.
  Future<bool> avance() async {
    if (rang >= entrees.length - 1) return false;
    rang++;
    await _livrer(entrees[rang]);
    return true;
  }
}
