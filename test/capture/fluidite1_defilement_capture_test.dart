// FLUIDITE-1 (04/12/2026) : captures de preuve du plafond du lancer d'une
// page (`PageShell`, `PhysiqueLancerPlafonne`). Une page d'environ 6
// ecrans (une carte et son ecart font environ 130 points, pour un nombre de
// cartes calcule sur 88), tirable comme dans l'application
// (`RelecturePage`), recoit un petit geste (60 points) lache a 8000 px/s ;
// la capture est prise quand la page s'est arretee. La carte visible en haut dit ou elle s'arrete.
// - 412, Android, `apres` : le plafond, la page s'arrete avant le bout.
// - 1280, ordinateur, `inchange` : rien n'est pose.
// - `_main` (412 et 1280) : les memes captures rendues avec la physique de
//   main, pour comparer. Elles se refont en lancant ce test avec
//   `FLUIDITE1_REFERENCE=main` sur le `page_shell.dart` de main ; elles ne
//   se refont pas seules.
// Une image fixe ne montre pas le mouvement : seule la video du directeur le
// prouve. Saute sans CAPTURE_DIR.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/relecture_page.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/core/widgets/pile_cartes.dart';

import 'outil_capture.dart';

Widget _hote(double hauteur) => ProviderScope(
  child: TranslationProvider(
    child: RepaintBoundary(
      key: cadreCapture,
      child: Builder(
        builder: (BuildContext context) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: TranslationProvider.of(context).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: RelecturePage(
            relire: Future<void>.value,
            relireAuRetour: () {},
            child: PageShell(
              titre: 'Aujourd\'hui',
              child: PileCartes(
                children: <Widget>[
                  for (int i = 1; i <= (hauteur * 4 / 88).ceil(); i++)
                    AppCard(
                      key: ValueKey<String>('carte-$i'),
                      child: SizedBox(
                        height: 72,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text('Carte $i'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  setUpAll(() async {
    if (dossierCapture != null) await chargerPolicesDuDepot();
  });

  group('FLUIDITE-1 : un petit geste lache vite', () {
    final bool reference =
        Platform.environment['FLUIDITE1_REFERENCE'] == 'main';
    for (final (Size, TargetPlatform, String) cas
        in const <(Size, TargetPlatform, String)>[
          (Size(412, 915), TargetPlatform.android, 'apres'),
          (Size(1280, 800), TargetPlatform.linux, 'inchange'),
        ]) {
      final String nom =
          'FLUIDITE-1_lancer_${cas.$1.width.toInt()}_'
          '${reference ? 'main' : cas.$3}';
      testWidgets(nom, (WidgetTester tester) async {
        debugDefaultTargetPlatformOverride = cas.$2;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        fixerVueCapture(tester, cas.$1, 1);
        await tester.pumpWidget(_hote(cas.$1.height));
        await stabiliser(tester);
        await tester.flingFrom(
          tester.getCenter(find.byKey(const ValueKey<String>('carte-2'))),
          const Offset(0, -60),
          8000,
        );
        await tester.pumpAndSettle();
        await capturer(tester, nom);
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }, skip: sautSansCapture);
}
