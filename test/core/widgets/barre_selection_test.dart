// La barre de selection promue du Comptable vers le core. Ce que le test prouve
// :
// - elle dit combien de lignes sont retenues et pourquoi l'action est la ou
// n'est pas la, avec les textes de l'ecran (aucun libelle propre) ;
// - « Tout relacher » est discret, l'action de la selection est le seul bouton
// plein ; sans action, il n'y en a aucun et rien n'est grise (K-56) ;
// - un complement (l'export du Comptable) se pose entre la phrase et les
// boutons ;
// - 320 px, texte x2, clair et sombre : rien ne deborde.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/barre_selection.dart';

import '../../support/garde_interface.dart';
import '../../support/hote_theme.dart';

Widget _barre({
  VoidCallback? onAction,
  VoidCallback? onRelacher,
  Widget? avant,
}) => BarreSelection(
  titre: '3 candidatures retenues',
  phrase: 'Choisissez l\'action à lancer.',
  libelleRelacher: 'Tout relâcher',
  onRelacher: onRelacher ?? () {},
  libelleAction: 'Agir sur la sélection',
  onAction: onAction,
  avantActions: avant,
);

int _pleins() => find
    .byWidgetPredicate(
      (Widget w) =>
          w is ActionPrincipale && w.niveau == NiveauAction.principale,
    )
    .evaluate()
    .length;

void main() {
  testWidgets('titre, phrase et deux gestes : un seul bouton plein', (
    tester,
  ) async {
    fixerVue(tester, vueMobile);
    int agi = 0;
    int relache = 0;
    await tester.pumpWidget(
      hoteTheme(_barre(onAction: () => agi++, onRelacher: () => relache++)),
    );
    expect(find.text('3 candidatures retenues'), findsOneWidget);
    expect(find.text('Choisissez l\'action à lancer.'), findsOneWidget);
    expect(_pleins(), 1);
    verifierUnSeulBoutonPlein(tester);
    await tester.tap(find.byKey(BarreSelection.cleAction));
    await tester.tap(find.byKey(BarreSelection.cleRelacher));
    expect(agi, 1);
    expect(relache, 1);
  });

  testWidgets('sans action : elle n\'est pas rendue, jamais grisee', (
    tester,
  ) async {
    fixerVue(tester, vueMobile);
    await tester.pumpWidget(hoteTheme(_barre()));
    expect(find.byKey(BarreSelection.cleAction), findsNothing);
    expect(find.text('Agir sur la sélection'), findsNothing);
    expect(_pleins(), 0);
    expect(find.byKey(BarreSelection.cleRelacher), findsOneWidget);
  });

  testWidgets('un complement se pose avant les boutons', (tester) async {
    fixerVue(tester, vueMobile);
    await tester.pumpWidget(
      hoteTheme(
        _barre(onAction: () {}, avant: const Text('Exporter la sélection')),
      ),
    );
    final double complement = tester
        .getTopLeft(find.text('Exporter la sélection'))
        .dy;
    final double bouton = tester
        .getTopLeft(find.byKey(BarreSelection.cleAction))
        .dy;
    expect(complement, lessThan(bouton));
  });

  for (final Brightness luminosite in Brightness.values) {
    testWidgets('320 px, texte x2, $luminosite : rien ne deborde', (
      tester,
    ) async {
      fixerVue(tester, const Size(320, 640));
      await tester.pumpWidget(
        hoteTheme(
          _barre(onAction: () {}),
          echelleTexte: 2,
          luminosite: luminosite,
        ),
      );
      expect(tester.takeException(), isNull);
      verifierUnSeulBoutonPlein(tester);
    });
  }

  // Le mode « une ligne » de la barre compacte, a l'etroit. Sans lui, rien ne
  // change (deux rangees, le mot « Deselectionner »).
  group('barre compacte, une ligne', () {
    Widget compacte({required bool uneLigne}) => BarreSelection.compacte(
      titre: '2 sélectionnées',
      uneLigne: uneLigne,
      onRelacher: () {},
      operations: <Widget>[
        ActionPrincipale(
          libelle: 'Agir',
          niveau: NiveauAction.secondaire,
          compacte: true,
          pleineLargeur: false,
          onPress: () {},
        ),
      ],
    );

    testWidgets('a 390 points : le compte, l\'operation et la croix sur une '
        'seule rangee ; sans le mode, deux rangees comme avant', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(hoteTheme(compacte(uneLigne: false)));
      final double avant = tester.getSize(find.byType(BarreSelection)).height;
      expect(find.text('Désélectionner'), findsOneWidget);
      await tester.pumpWidget(hoteTheme(compacte(uneLigne: true)));
      final double apres = tester.getSize(find.byType(BarreSelection)).height;
      expect(apres, lessThan(avant));
      expect(
        tester.getCenter(find.text('Agir')).dy,
        closeTo(tester.getCenter(find.text('2 sélectionnées')).dy, 1),
      );
      expect(find.byKey(BarreSelection.cleRelacher), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans le mode, une seule ligne des que la barre fait 640 (une '
        'liste a 768 de large) : « Deselectionner » au bout', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(768, 1024);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hoteTheme(
          Center(child: SizedBox(width: 640, child: compacte(uneLigne: false))),
        ),
      );
      final Rect barre = tester.getRect(find.byKey(BarreSelection.cleBarre));
      expect(barre.width, 640);
      expect(barre.height, lessThanOrEqualTo(64));
      final double axe = tester.getCenter(find.text('2 sélectionnées')).dy;
      expect(tester.getCenter(find.text('Agir')).dy, closeTo(axe, 1));
      expect(tester.getCenter(find.text('Désélectionner')).dy, closeTo(axe, 1));
      expect(
        barre.right -
            tester.getRect(find.byKey(BarreSelection.cleRelacher)).right,
        closeTo(AppSpacing.lg, 1),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a 320 points, texte x2 : rien ne deborde', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hoteTheme(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 800),
              textScaler: TextScaler.linear(2),
            ),
            child: compacte(uneLigne: true),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
