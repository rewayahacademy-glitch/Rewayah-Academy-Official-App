// LOT 4 ter : l'avis en haut (`AvisFlottant`, sous `CoucheAvis`) suit le sens
// du texte. En arabe : l'icone a droite, la croix a gauche, le texte calé au
// debut (a droite). En francais et en anglais : rien ne bouge (icone a
// gauche, croix a droite, texte a gauche).
//
// Le sens vient de la langue de l'application (`MaterialApp.locale`, comme
// `app.dart`), pose AU-DESSUS de la couche des avis : c'est ainsi que
// l'application le donne en production.
//
// Ce que le test ne prouve pas : le rendu sur un vrai appareil.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart' show InterfaceMode;
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

const String _long =
    'تم الوضع جزئيًا. تم وضع 2 وتعذّر وضع 1. اقرأ السبب في كل سطر.';

Future<void> _monter(
  WidgetTester tester, {
  required Locale langue,
  required String message,
  double largeur = 390,
}) async {
  tester.view.physicalSize = Size(largeur, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      locale: langue,
      supportedLocales: const <Locale>[
        Locale('fr'),
        Locale('en'),
        Locale('ar'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (BuildContext _, Widget? enfant) => Overlay.wrap(
        child: CoucheAvis(
          avis: <Widget>[
            AvisFlottant(
              message: message,
              onFermer: () {},
              icone: AppIcons.avertissement.repos,
              croix: true,
            ),
          ],
          child: enfant ?? const SizedBox.shrink(),
        ),
      ),
      home: const Scaffold(body: SizedBox.expand()),
    ),
  );
  await tester.pumpAndSettle();
}

Rect _icone(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: find.byType(AvisFlottant),
    matching: find.byIcon(AppIcons.avertissement.repos),
  ),
);

Rect _croix(WidgetTester tester) =>
    tester.getRect(find.byKey(AvisFlottant.cleFermer));

Rect _texte(WidgetTester tester, String message) => tester.getRect(
  find.descendant(of: find.byType(AvisFlottant), matching: find.text(message)),
);

RenderParagraph _paragraphe(WidgetTester tester, String message) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(AvisFlottant),
        matching: find.text(message),
      ),
    );

void main() {
  for (final double largeur in <double>[390, 1280]) {
    testWidgets('arabe a $largeur : icone a droite, croix a gauche', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        langue: const Locale('ar'),
        message: _long,
        largeur: largeur,
      );
      final Rect icone = _icone(tester);
      final Rect croix = _croix(tester);
      final Rect texte = _texte(tester, _long);
      final Rect pilule = tester.getRect(find.byKey(AvisFlottant.clePilule));
      // L'icone au debut (a droite), apres le texte ; la croix au bout (a
      // gauche), avant le texte.
      expect(icone.left, greaterThanOrEqualTo(texte.right));
      expect(croix.right, lessThanOrEqualTo(texte.left));
      expect(icone.right, closeTo(pilule.right, 24));
      expect(croix.left, closeTo(pilule.left, 8));
      // Le texte se lit de droite a gauche et se cale au debut (a droite).
      final RenderParagraph p = _paragraphe(tester, _long);
      expect(p.textDirection, TextDirection.rtl);
      expect(p.textAlign, TextAlign.start);
      final TextBox premiere = p
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 1),
          )
          .first;
      // La premiere lettre est au bord droit du texte.
      expect(premiere.right, closeTo(p.size.width, 1));
    });
  }

  for (final (Locale langue, String message) in <(Locale, String)>[
    (
      const Locale('fr'),
      'Placement fait en partie. Placés : 2. Refusés : 1. '
          'Lisez la raison de chaque ligne.',
    ),
    (
      const Locale('en'),
      'Placement partly done. Placed: 2. Refused: 1. '
          'Read the reason on each line.',
    ),
  ]) {
    testWidgets('${langue.languageCode} a 390 : rien ne bouge', (
      WidgetTester tester,
    ) async {
      await _monter(tester, langue: langue, message: message);
      final Rect icone = _icone(tester);
      final Rect croix = _croix(tester);
      final Rect texte = _texte(tester, message);
      expect(icone.right, lessThanOrEqualTo(texte.left));
      expect(croix.left, greaterThanOrEqualTo(texte.right));
      final RenderParagraph p = _paragraphe(tester, message);
      expect(p.textDirection, TextDirection.ltr);
      final TextBox premiere = p
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 1),
          )
          .first;
      expect(premiere.left, closeTo(0, 1));
    });
  }
}
