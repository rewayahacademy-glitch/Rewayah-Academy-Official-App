// TABLETTE-2 (24/12/2026) : dans la tete d'une page de liste, les actions de la
// page tiennent dans la place que celles de la coquille (recherche, theme,
// messages, cloche) leur laissent.
//
// Le defaut, mesure sur la version en ligne : les cinq menus des eleves
// sortaient la cloche de l'ecran de 55 points a 1200, et de 89 a 1280 des que
// « Absences repetees » etait retenu.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/core/widgets/rangee_filtres.dart';

import '../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../support/harnais.dart';

const Key _coquille = ValueKey<String>('actions-coquille');
const Key _creer = ValueKey<String>('creer');

const List<String> _menus = <String>[
  'Classe',
  'Paiement',
  'Absences répétées',
  'Famille',
  'Qui s’en occupe',
];

Future<void> _monter(
  WidgetTester tester,
  double largeur,
  List<Widget> actions,
) async {
  tester.view.physicalSize = Size(largeur, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      ActionsEnteteCoquille(
        actions: const <Widget>[
          SizedBox(key: _coquille, width: 252, height: 48),
        ],
        child: PageShell(
          titre: 'Élèves',
          teteAvecLaListe: true,
          entete: const Text('Élèves'),
          actionsEntete: actions,
          defilante: false,
          child: const SizedBox.expand(),
        ),
      ),
      surcharges: <Override>[
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

RangeeFiltres _rangee() => RangeeFiltres(
  visiblesMax: _menus.length,
  filtres: <Widget>[
    for (final String m in _menus)
      FilterPill(
        key: ValueKey<String>(m),
        libelle: m,
        retenue: false,
        onPress: () {},
      ),
  ],
);

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final double largeur in <double>[912, 992, 1100]) {
    testWidgets('$largeur : ce qui ne tient pas passe sous « Plus », la '
        'coquille reste entiere', (WidgetTester tester) async {
      await _monter(tester, largeur, <Widget>[_rangee()]);
      expect(tester.takeException(), isNull);
      final Rect coquille = tester.getRect(find.byKey(_coquille));
      expect(coquille.width, 252);
      expect(coquille.right, lessThanOrEqualTo(largeur));
      expect(
        tester.getRect(find.byType(RangeeFiltres)).right,
        lessThanOrEqualTo(coquille.left),
      );
      expect(find.text('Classe').hitTestable(), findsOneWidget);
      expect(
        find.text(t.commun.filtres.plus).hitTestable(),
        find.text(_menus.last).hitTestable().evaluate().isEmpty
            ? findsOneWidget
            : findsNothing,
      );
    });
  }

  testWidgets('une action qui tient ne bouge pas : contre celles de la '
      'coquille', (WidgetTester tester) async {
    await _monter(tester, 1200, const <Widget>[
      SizedBox(key: _creer, width: 164, height: 48),
    ]);
    final Rect creer = tester.getRect(find.byKey(_creer));
    final Rect coquille = tester.getRect(find.byKey(_coquille));
    expect(creer.width, 164);
    expect(coquille.left - creer.right, AppSpacing.xs);
    expect(creer.center.dy, coquille.center.dy);
    expect(tester.takeException(), isNull);
  });
}
