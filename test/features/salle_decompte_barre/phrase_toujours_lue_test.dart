// SALLE-DECOMPTE-BARRE, revue independante du 16/12/2026 : « jamais le point
// seul, la phrase se lit toujours ». La vraie salle (`SallePage`, la page 42
// presentee), dans les quatre etats de la fin (avertissement des cinq
// minutes, finie, compte, coupure) :
// - ordinateur 1280 et 1440 : la phrase est dans la barre, qui reste dans sa
//   colonne (le texte peut passer sur deux lignes) ;
// - telephone 320, texte x2 : la phrase est dans la barre (elle peut se
//   reduire) et la barre ne grandit pas vers le bas par rapport a la barre
//   au repos, avant la fin.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/salle_ordinateur.dart';

import '../../capture/outil_capture.dart';
import 'harnais_decompte.dart';

final DateTime _avant = finDecompte.subtract(const Duration(minutes: 5));

enum _Etat { avertissement, finie, compte, coupure }

DateTime _instant(_Etat e) => switch (e) {
  _Etat.finie => finDecompte.add(const Duration(seconds: 3)),
  _Etat.avertissement => coupureDecompte.subtract(
    const Duration(minutes: 5, seconds: -3),
  ),
  _Etat.compte => instantDecompte,
  _Etat.coupure => coupureDecompte.add(const Duration(seconds: 1)),
};

String _phrase(_Etat e) => switch (e) {
  _Etat.finie => t.salle.finSeance.finieTitre,
  _Etat.avertissement => titreFermeDans(
    coupureDecompte,
    _instant(_Etat.avertissement),
  ),
  _Etat.compte => t.salle.finSeance.fermeDansMoinsUneMinute,
  _Etat.coupure => t.salle.finSeance.coupureTitre,
};

Key _cle(_Etat e) => switch (e) {
  _Etat.finie => CoucheFinSeance.cleFinie,
  _Etat.avertissement => CoucheFinSeance.cleAvertissement,
  _Etat.compte => CoucheFinSeance.cleCompteFort,
  _Etat.coupure => CoucheFinSeance.cleCoupure,
};

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  final List<(String, Size, double, double, bool)> cadres =
      <(String, Size, double, double, bool)>[
        ('ordinateur 1280', const Size(1280, 800), 1, 1, true),
        ('ordinateur 1280 sans page', const Size(1280, 800), 1, 1, false),
        ('ordinateur 1440', const Size(1440, 900), 1, 1, true),
        ('ordinateur 1440 sans page', const Size(1440, 900), 1, 1, false),
        ('telephone 320 texte x2', const Size(320, 844), 3, 2, true),
      ];

  for (final (String nom, Size cadre, double densite, double texte, bool page)
      in cadres) {
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final _Etat etat in _Etat.values) {
        testWidgets('$nom ${langue.name} ${etat.name} : la phrase se lit '
            'dans la barre', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final (_, void Function(DateTime) regler) = await monterSalleDecompte(
            tester,
            'teacher',
            cadre: cadre,
            densite: densite,
            echelleTexte: texte,
            page: page,
          );
          await tester.pump(const Duration(seconds: 4));
          final Rect repos = tester.getRect(capsuleBarre());
          final Rect? colonne = densite == 1
              ? tester.getRect(find.byKey(SalleOrdinateur.cleTete))
              : null;
          await allerA(tester, regler, _avant, _instant(etat));

          expect(find.byKey(_cle(etat)), findsOneWidget);
          expect(
            find.descendant(
              of: capsuleBarre(),
              matching: find.text(_phrase(etat)),
            ),
            findsOneWidget,
          );
          // La phrase entiere, jamais coupee (ni « … », ni ligne perdue).
          final RenderParagraph rendu = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: capsuleBarre(),
              matching: find.text(_phrase(etat)),
            ),
          );
          expect(rendu.didExceedMaxLines, isFalse);
          final Rect barre = tester.getRect(capsuleBarre());
          expect(barre.top, repos.top);
          if (colonne != null) {
            // Dans sa colonne : jamais etiree sur la page.
            expect(barre.left, greaterThanOrEqualTo(colonne.left));
            expect(barre.right, lessThanOrEqualTo(colonne.right));
          } else {
            // Au telephone, la barre ne grandit pas vers le bas.
            expect(barre.height, lessThanOrEqualTo(repos.height + 0.01));
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
