import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/local_feedback.dart';

import '../support/garde_interface.dart';

Widget _hote(Widget corps, {Brightness luminosite = Brightness.light}) =>
    ProviderScope(
      overrides: <Override>[
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, luminosite),
          home: Scaffold(body: corps),
        ),
      ),
    );

void main() {
  const String texte = 'Demande prise en charge';

  testWidgets('apres 10 secondes il est toujours affiche', (tester) async {
    await tester.pumpWidget(_hote(const LocalFeedback(message: texte)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(find.text(texte), findsOneWidget);
  });

  testWidgets('le bouton Fermer le message le retire', (tester) async {
    await tester.pumpWidget(_hote(const _Hote()));
    await tester.pump();
    final Finder fermer = find.bySemanticsLabel(t.commun.fermerLeMessage);
    expect(fermer, findsWidgets);
    await tester.tap(fermer.first);
    await tester.pumpAndSettle();
    expect(find.text(texte), findsNothing);
  });

  testWidgets('pose en bas d une page longue, il vient dans la vue', (
    tester,
  ) async {
    final ScrollController defilement = ScrollController();
    addTearDown(defilement.dispose);
    await tester.pumpWidget(
      _hote(
        SingleChildScrollView(
          controller: defilement,
          child: const Column(
            children: <Widget>[
              SizedBox(height: 3000),
              LocalFeedback(message: texte),
              SizedBox(height: 600),
            ],
          ),
        ),
      ),
    );
    expect(defilement.offset, 0);
    await tester.pumpAndSettle();
    final Rect cadre = tester.getRect(find.text(texte));
    final Size ecran = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(cadre.top, greaterThanOrEqualTo(0));
    expect(cadre.bottom, lessThanOrEqualTo(ecran.height));
  });

  testWidgets('il est annonce comme region vive', (tester) async {
    final SemanticsHandle poignee = tester.ensureSemantics();
    await tester.pumpWidget(_hote(const LocalFeedback(message: texte)));
    await tester.pump();
    final SemanticsNode noeud = tester.getSemantics(find.text(texte));
    SemanticsNode? courant = noeud;
    bool vive = false;
    while (courant != null) {
      // ignore: deprecated_member_use
      if (courant.getSemanticsData().hasFlag(SemanticsFlag.isLiveRegion)) {
        vive = true;
      }
      courant = courant.parent;
    }
    expect(vive, isTrue);
    poignee.dispose();
  });

  for (final double largeur in <double>[320, 1440]) {
    for (final double echelle in <double>[1, 2]) {
      for (final Brightness lum in Brightness.values) {
        testWidgets(
          'fermeture sans chevauchement : $largeur px, x$echelle, $lum',
          (tester) async {
            tester.view.physicalSize = Size(largeur, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              MediaQuery(
                data: MediaQueryData(
                  size: Size(largeur, 900),
                  textScaler: TextScaler.linear(echelle),
                ),
                child: _hote(
                  const LocalFeedback(message: texte),
                  luminosite: lum,
                ),
              ),
            );
            await tester.pumpAndSettle();
            verifierSansChevauchement(tester, <Finder>[
              find.text(texte),
              find.byTooltip(t.commun.fermerLeMessage),
            ]);
          },
        );
      }
    }
  }
}

class _Hote extends StatelessWidget {
  const _Hote();

  @override
  Widget build(BuildContext context) =>
      const LocalFeedback(message: 'Demande prise en charge');
}
