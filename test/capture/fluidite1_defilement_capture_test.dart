// FLUIDITE-1 (03-04/12/2026) : captures de preuve de la butee du defilement
// principal d'une page (`PageShell`), refaites depuis la tete finale. Une page
// de 1,5 ecran est lancee vers le bas a 5000 px/s ; la capture est prise
// quatre images apres l'arrivee a la fin.
// - 412, Android, `avant` : la physique d'avant, celle que `PageShell` garde
//   sous mouvement reduit (`AppDefilement.page` rend `null`) : la page est
//   collee a sa fin.
// - 412, Android, `apres` : la butee elastique, la page depasse un peu sa
//   fin avant d'y revenir.
// - 1280, ordinateur : rien ne change (une seule capture, `inchange`) ; la
//   barre de defilement reste posee.
// - 412, Android, `tirable` (04/12/2026) : la meme page sous `RelecturePage`,
//   comme dans l'application, ou `RelectureGenerale` (lib/app.dart) rend
//   tirable toute page qui defile : la physique de main, la page est collee
//   a sa fin comme `avant`. C'est le cas de presque toutes les pages de
//   l'application : `apres` ne vaut que pour une page qui ne se tire pas.
// Une image fixe ne montre pas le mouvement : seule la video du directeur le
// prouve. Saute sans CAPTURE_DIR.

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

Widget _hote(bool mouvementReduit, double hauteur, {bool tirable = false}) =>
    ProviderScope(
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Builder(
            builder: (BuildContext context) => MaterialApp(
              debugShowCheckedModeBanner: false,
              builder: (BuildContext context, Widget? enfant) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(disableAnimations: mouvementReduit),
                child: enfant!,
              ),
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              locale: TranslationProvider.of(context).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: _tirableSi(
                tirable,
                PageShell(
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
      ),
    );

/// La page sous `RelecturePage` quand [tirable], comme dans l'application.
Widget _tirableSi(bool tirable, Widget page) => tirable
    ? RelecturePage(
        relire: Future<void>.value,
        relireAuRetour: () {},
        child: page,
      )
    : page;

void main() {
  setUpAll(() async {
    if (dossierCapture != null) await chargerPolicesDuDepot();
  });

  group('FLUIDITE-1 : la page en butee', () {
    for (final (Size, TargetPlatform, String, bool) cas
        in const <(Size, TargetPlatform, String, bool)>[
          (Size(412, 915), TargetPlatform.android, 'tirable', false),
          (Size(412, 915), TargetPlatform.android, 'avant', true),
          (Size(412, 915), TargetPlatform.android, 'apres', false),
          (Size(1280, 800), TargetPlatform.linux, 'inchange', false),
        ]) {
      {
        final String nom = 'FLUIDITE-1_butee_${cas.$1.width.toInt()}_${cas.$3}';
        testWidgets(nom, (WidgetTester tester) async {
          debugDefaultTargetPlatformOverride = cas.$2;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          fixerVueCapture(tester, cas.$1, 1);
          await tester.pumpWidget(
            _hote(cas.$4, cas.$1.height, tirable: cas.$3 == 'tirable'),
          );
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
