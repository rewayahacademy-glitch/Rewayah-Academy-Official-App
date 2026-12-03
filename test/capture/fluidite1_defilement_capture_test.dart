// FLUIDITE-1 (03/12/2026) : captures de preuve de la physique de
// defilement, a 412 (Android) et 1280 (ordinateur). Une page `PageShell` de
// 1,5 ecran est lancee vers le bas a 5000 px/s ; la capture est prise quatre
// images apres l'arrivee a la fin : avant (`MaterialScrollBehavior`, l'ancienne
// physique d'Android), la page est collee a sa fin ; apres (`AppDefilement`),
// elle depasse un peu sa fin avant d'y revenir. A 1280, la barre de
// defilement reste posee. Une image fixe ne montre pas le mouvement : seule
// la video du directeur le prouve. Saute sans CAPTURE_DIR.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_defilement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/core/widgets/pile_cartes.dart';

import 'outil_capture.dart';

Widget _hote(ScrollBehavior comportement, double hauteur) => ProviderScope(
  child: TranslationProvider(
    child: RepaintBoundary(
      key: cadreCapture,
      child: Builder(
        builder: (BuildContext context) => MaterialApp(
          debugShowCheckedModeBanner: false,
          scrollBehavior: comportement,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: TranslationProvider.of(context).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: PageShell(
            titre: 'Aujourd\'hui',
            child: PileCartes(
              children: <Widget>[
                for (int i = 1; i <= (hauteur * 1.5 / 120).ceil(); i++)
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
);

void main() {
  setUpAll(() async {
    if (dossierCapture != null) await chargerPolicesDuDepot();
  });

  group('FLUIDITE-1 : la page en butee', () {
    for (final (Size taille, TargetPlatform plateforme) cas
        in const <(Size, TargetPlatform)>[
          (Size(412, 915), TargetPlatform.android),
          (Size(1280, 800), TargetPlatform.linux),
        ]) {
      for (final (String moment, ScrollBehavior comportement) physique
          in const <(String, ScrollBehavior)>[
            ('avant', MaterialScrollBehavior()),
            ('apres', AppDefilement()),
          ]) {
        final String nom =
            'FLUIDITE-1_butee_${cas.$1.width.toInt()}_${physique.$1}';
        testWidgets(nom, (WidgetTester tester) async {
          debugDefaultTargetPlatformOverride = cas.$2;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          fixerVueCapture(tester, cas.$1, 1);
          await tester.pumpWidget(_hote(physique.$2, cas.$1.height));
          await stabiliser(tester);
          await tester.fling(
            find.byKey(const ValueKey<String>('carte-2')),
            const Offset(0, -60),
            5000,
          );
          // Jusqu'a la fin, puis quatre images : l'instant ou l'ancienne
          // physique est collee a la fin et la nouvelle la depasse.
          final ScrollPosition position = Scrollable.of(
            tester.element(find.byKey(const ValueKey<String>('carte-2'))),
          ).position;
          for (int i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            if (position.pixels >= position.maxScrollExtent - 0.5) break;
          }
          for (int i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await capturer(tester, nom);
          await tester.pumpAndSettle();
          debugDefaultTargetPlatformOverride = null;
        });
      }
    }
  }, skip: sautSansCapture);
}
