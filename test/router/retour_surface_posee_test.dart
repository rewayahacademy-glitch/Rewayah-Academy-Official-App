// Ce qu'un geste pose sur une page n'a pas d'adresse : une boite, un panneau,
// une surface de lecture, un calendrier, une image en grand. Le retour du
// NAVIGATEUR la referme d'abord, et la page reste dessous ; le retour suivant
// quitte la page. « Avancer » la referme aussi, et ouvre la page d'apres. Sur le
// vrai routeur, au telephone et a l'ordinateur : la page changeait sous la boite,
// qui restait a l'ecran.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/confirm_destructive.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../support/harnais.dart' show FausseSourceSession;
import '../support/navigateur_simule.dart';
import 'support_routeur.dart';

const Key _surface = Key('surface');

Widget _corps(BuildContext _) =>
    const SizedBox(key: _surface, height: 80, child: Text('Corps'));

/// Ce que chaque geste pose sur la page.
final Map<String, void Function(BuildContext)> _surfaces =
    <String, void Function(BuildContext)>{
      'une boite, ou une feuille': (BuildContext c) => unawaited(
        AppBottomSheet.ouvrir<void>(c, titre: 'Titre', constructeur: _corps),
      ),
      'un panneau de cote': (BuildContext c) => unawaited(
        AppBottomSheet.ouvrir<void>(
          c,
          titre: 'Titre',
          panneauLateral: true,
          constructeur: _corps,
        ),
      ),
      'un panneau sous un bouton': (BuildContext c) => unawaited(
        AppBottomSheet.ouvrirAncre<void>(
          c,
          ancre: const Rect.fromLTWH(300, 20, 40, 40),
          constructeur: _corps,
        ),
      ),
      'une surface de lecture': (BuildContext c) => unawaited(
        AppBottomSheet.ouvrirLecture<void>(
          c,
          titre: 'Titre',
          libelleFermer: 'Fermer',
          constructeur: _corps,
        ),
      ),
      'un calendrier': (BuildContext c) => unawaited(
        showDatePicker(
          context: c,
          initialDate: DateTime(2026, 12, 26),
          firstDate: DateTime(2026),
          lastDate: DateTime(2028),
          builder: (BuildContext _, Widget? enfant) =>
              KeyedSubtree(key: _surface, child: enfant!),
        ),
      ),
      'une page en grand, au-dessus de tout': (BuildContext c) => unawaited(
        Navigator.of(c, rootNavigator: true).push<void>(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (BuildContext contexte) =>
                Scaffold(body: _corps(contexte)),
          ),
        ),
      ),
      'une page dans l onglet': (BuildContext c) => unawaited(
        Navigator.of(c).push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext contexte) =>
                Scaffold(body: _corps(contexte)),
          ),
        ),
      ),
    };

/// Un espace : la page d'ou l'on vient, celle ou le geste se pose, et celle ou
/// « Avancer » mene. Au bureau, une page couvre la fenetre ; chez la famille, elle
/// vit dans son onglet, sous un second navigateur.
typedef _Espace = ({AppRole role, String avant, String ici, String apres});

const _Espace _bureau = (
  role: AppRole.admin,
  avant: Routes.admin,
  ici: Routes.adminOperationsAvis,
  apres: Routes.adminOperationsCourriels,
);
const _Espace _famille = (
  role: AppRole.guardian,
  avant: Routes.tuteurAccueil,
  ici: Routes.tuteurFoyer,
  apres: Routes.tuteurCompte,
);

Future<(GoRouter, NavigateurSimule)> _monter(
  WidgetTester tester,
  Size vue, {
  _Espace espace = _bureau,
}) async {
  final NavigateurSimule navigateur = NavigateurSimule.avecFeuilles(tester);
  final GoRouter routeur = await monterRouteur(
    tester,
    espace.avant,
    source: FausseSourceSession(sessionActive(espace.role)),
    taille: vue,
  );
  routeur.go(espace.ici);
  await stabiliser(tester);
  return (routeur, navigateur);
}

BuildContext _page(WidgetTester tester) =>
    tester.element(find.byType(PageShell).last);

void main() {
  for (final (String ou, _Espace espace, Size vue)
      in const <(String, _Espace, Size)>[
        ('au bureau, a 390', _bureau, Size(390, 844)),
        ('au bureau, a 1440', _bureau, Size(1440, 900)),
        ('dans un onglet, a 390', _famille, Size(390, 844)),
        ('dans un onglet, a 1440', _famille, Size(1440, 900)),
      ]) {
    for (final MapEntry<String, void Function(BuildContext)>(
          key: String nom,
          value: void Function(BuildContext) ouvrir,
        )
        in _surfaces.entries) {
      testWidgets('$ou, $nom : le retour la referme, la page reste ; le '
          'suivant quitte la page', (WidgetTester tester) async {
        final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
          tester,
          vue,
          espace: espace,
        );
        ouvrir(_page(tester));
        await stabiliser(tester);
        expect(find.byKey(_surface), findsOneWidget);

        await navigateur.retour();
        await stabiliser(tester);
        expect(find.byKey(_surface, skipOffstage: false), findsNothing);
        expect(routeur.state.matchedLocation, espace.ici);
        expect(navigateur.courante, espace.ici);

        await navigateur.retour();
        await stabiliser(tester);
        expect(routeur.state.matchedLocation, espace.avant);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        '$ou, $nom : « Avancer » la referme et ouvre la page d apres',
        (WidgetTester tester) async {
          final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
            tester,
            vue,
            espace: espace,
          );
          routeur.go(espace.apres);
          await stabiliser(tester);
          await navigateur.retour();
          await stabiliser(tester);
          expect(routeur.state.matchedLocation, espace.ici);
          ouvrir(_page(tester));
          await stabiliser(tester);
          expect(find.byKey(_surface), findsOneWidget);

          expect(await navigateur.avance(), isTrue);
          await stabiliser(tester);
          expect(find.byKey(_surface, skipOffstage: false), findsNothing);
          expect(routeur.state.matchedLocation, espace.apres);
          expect(navigateur.courante, espace.apres);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('une question posee depuis une boite se ferme la premiere, et '
      'repond non', (WidgetTester tester) async {
    final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
      tester,
      const Size(1440, 900),
    );
    bool? reponse;
    unawaited(
      AppBottomSheet.ouvrir<void>(
        _page(tester),
        titre: 'Titre',
        constructeur: (BuildContext boite) => TextButton(
          key: _surface,
          onPressed: () async => reponse = await ConfirmDestructive.demander(
            boite,
            question: 'Effacer ?',
            consequence: 'Rien ne revient.',
            libelleConfirmer: 'Effacer',
            libelleAnnuler: 'Garder',
          ),
          child: const Text('Effacer...'),
        ),
      ),
    );
    await stabiliser(tester);
    await tester.tap(find.byKey(_surface));
    await stabiliser(tester);
    expect(find.text('Effacer ?'), findsOneWidget);

    await navigateur.retour();
    await stabiliser(tester);
    expect(find.text('Effacer ?'), findsNothing);
    expect(reponse, isFalse);
    expect(find.byKey(_surface), findsOneWidget);
    await navigateur.retour();
    await stabiliser(tester);
    expect(find.byKey(_surface), findsNothing);
    expect(routeur.state.matchedLocation, Routes.adminOperationsAvis);
  });

  // Au bureau, la page qui s'en va emporte tout avec elle ; dans un onglet, elle
  // reste montee.
  testWidgets('dans un onglet, une question posee depuis une boite : « Avancer » retire les deux, '
      'et la question repond non', (WidgetTester tester) async {
    final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
      tester,
      const Size(1440, 900),
      espace: _famille,
    );
    routeur.go(_famille.apres);
    await stabiliser(tester);
    await navigateur.retour();
    await stabiliser(tester);
    bool? reponse;
    unawaited(
      AppBottomSheet.ouvrir<void>(
        _page(tester),
        titre: 'Titre',
        constructeur: (BuildContext boite) => TextButton(
          key: _surface,
          onPressed: () async => reponse = await ConfirmDestructive.demander(
            boite,
            question: 'Effacer ?',
            consequence: 'Rien ne revient.',
            libelleConfirmer: 'Effacer',
            libelleAnnuler: 'Garder',
          ),
          child: const Text('Effacer...'),
        ),
      ),
    );
    await stabiliser(tester);
    await tester.tap(find.byKey(_surface));
    await stabiliser(tester);
    expect(find.text('Effacer ?'), findsOneWidget);

    await navigateur.avance();
    await stabiliser(tester);
    expect(find.text('Effacer ?', skipOffstage: false), findsNothing);
    expect(find.byKey(_surface, skipOffstage: false), findsNothing);
    expect(reponse, isFalse);
    expect(routeur.state.matchedLocation, _famille.apres);
    expect(tester.takeException(), isNull);
  });

  testWidgets('une boite qui interdit sa fermeture reste, et la page ne change '
      'pas dessous', (WidgetTester tester) async {
    final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
      tester,
      const Size(1440, 900),
    );
    unawaited(
      AppBottomSheet.ouvrir<void>(
        _page(tester),
        titre: 'Titre',
        constructeur: (BuildContext contexte) =>
            PopScope(canPop: false, child: _corps(contexte)),
      ),
    );
    await stabiliser(tester);
    await navigateur.retour();
    await stabiliser(tester);
    expect(find.byKey(_surface), findsOneWidget);
    expect(routeur.state.matchedLocation, Routes.adminOperationsAvis);
  });

  testWidgets('une alerte touchee ferme la boite et ouvre sa page', (
    WidgetTester tester,
  ) async {
    final (GoRouter routeur, NavigateurSimule _) = await _monter(
      tester,
      const Size(1440, 900),
    );
    unawaited(
      AppBottomSheet.ouvrir<void>(
        _page(tester),
        titre: 'Titre',
        constructeur: _corps,
      ),
    );
    await stabiliser(tester);
    final bool Function(Uri) origine = RetourFermeFeuille.adresseVenueDAilleurs;
    RetourFermeFeuille.adresseVenueDAilleurs = (Uri _) => true;
    addTearDown(() => RetourFermeFeuille.adresseVenueDAilleurs = origine);
    await tester.binding.handlePushRoute(Routes.adminOperationsCourriels);
    await stabiliser(tester);
    expect(find.byKey(_surface), findsNothing);
    expect(routeur.state.matchedLocation, Routes.adminOperationsCourriels);
  });
}
