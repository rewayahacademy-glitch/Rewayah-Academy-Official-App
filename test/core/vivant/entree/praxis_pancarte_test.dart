// PRAXIS-PANCARTE (directeur, 11/12/2026) : Praxis tient la pancarte B et
// bouge avec elle (levee, balancement, retournement, baisse) ; immobile et
// lisible sous « Reduire les animations » ; de l'autre cote en arabe.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/vivant/entree/praxis_pancarte.dart';

Widget _hote(
  Widget enfant, {
  TextDirection sens = TextDirection.ltr,
  bool reduit = false,
  Brightness luminosite = Brightness.light,
}) => MaterialApp(
  theme: AppTheme.pour(InterfaceMode.standard, luminosite),
  home: MediaQuery(
    data: MediaQueryData(size: const Size(390, 844), disableAnimations: reduit),
    child: Directionality(
      textDirection: sens,
      child: Scaffold(body: Center(child: enfant)),
    ),
  ),
);

/// L'angle du panneau (la rotation autour du haut du manche).
double _angle(WidgetTester tester) {
  final Transform rotation = tester
      .widgetList<Transform>(
        find.ancestor(
          of: find.byKey(PraxisPancarte.clePanneau),
          matching: find.byType(Transform),
        ),
      )
      .last;
  final Matrix4 m = rotation.transform;
  return m.entry(1, 0);
}

/// Le repli du panneau pendant le tour (1 : a plat, 0 : de profil).
double _repli(WidgetTester tester) {
  final Transform repli = tester
      .widgetList<Transform>(
        find.ancestor(
          of: find.byKey(PraxisPancarte.clePanneau),
          matching: find.byType(Transform),
        ),
      )
      .first;
  return repli.transform.entry(0, 0);
}

double _opacite(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(
        of: find.byKey(PraxisPancarte.clePanneau),
        matching: find.byType(Opacity),
      ),
    )
    .opacity;

void main() {
  tearDown(() => PraxisPancarte.boucle = false);

  testWidgets('la phrase et la precision sont du vrai texte, lu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _hote(
        const PraxisPancarte(
          phrase: 'Vous êtes le premier arrivé.',
          precision: 'Votre enseignant arrive bientôt.',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vous êtes le premier arrivé.'), findsOneWidget);
    expect(find.text('Votre enseignant arrive bientôt.'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('premier arrivé')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a l apparition il leve la pancarte (baissee, puis droite)', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_hote(const PraxisPancarte(phrase: 'Bonjour')));
    // Premiere image : la pancarte est encore baissee, sur le cote, effacee.
    expect(_angle(tester).abs(), greaterThan(0.5));
    expect(_opacite(tester), lessThan(0.1));
    await tester.pump(AppMouvement.leveePancarte ~/ 2);
    final double mi = _angle(tester).abs();
    expect(mi, lessThan(0.9));
    await tester.pumpAndSettle();
    // Levee : droite (le balancement est pose dans la suite de tests).
    expect(_angle(tester).abs(), lessThan(0.01));
    expect(_opacite(tester), 1);
  });

  testWidgets('quand la phrase change, il retourne la pancarte', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_hote(const PraxisPancarte(phrase: 'Avant')));
    await tester.pumpAndSettle();
    expect(_repli(tester), 1);
    await tester.pumpWidget(_hote(const PraxisPancarte(phrase: 'Après')));
    await tester.pump(AppMouvement.retournementPancarte ~/ 4);
    // Au premier quart du tour : le panneau se replie, l'ancienne phrase.
    expect(_repli(tester), lessThan(1));
    expect(find.text('Avant'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Après'), findsOneWidget);
    expect(find.text('Avant'), findsNothing);
    expect(_repli(tester), 1);
  });

  testWidgets('il baisse la pancarte quand il disparait', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_hote(const PraxisPancarte(phrase: 'Bonjour')));
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _hote(const PraxisPancarte(phrase: 'Bonjour', presente: false)),
    );
    await tester.pumpAndSettle();
    expect(_angle(tester).abs(), greaterThan(0.5));
    expect(_opacite(tester), lessThan(0.01));
  });

  testWidgets('il ne reste pas fige : la pancarte balance', (
    WidgetTester tester,
  ) async {
    PraxisPancarte.boucle = true;
    await tester.pumpWidget(_hote(const PraxisPancarte(phrase: 'Bonjour')));
    // L'horloge avance du temps reellement ecoule, image par image.
    Future<void> attendre(Duration d) async {
      const Duration image = Duration(milliseconds: 16);
      for (int i = 0; i < d.inMilliseconds ~/ 16; i++) {
        await tester.pump(image);
      }
    }

    await attendre(AppMouvement.leveePancarte);
    await attendre(AppMouvement.balancementPancarte ~/ 4);
    final double a = _angle(tester);
    await attendre(AppMouvement.balancementPancarte ~/ 2);
    final double b = _angle(tester);
    expect((a - b).abs(), greaterThan(0.05));
    // La boucle tourne : on demonte avant la fin du test.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduire les animations : levee, immobile, lisible', (
    WidgetTester tester,
  ) async {
    PraxisPancarte.boucle = true;
    await tester.pumpWidget(
      _hote(const PraxisPancarte(phrase: 'Avant'), reduit: true),
    );
    // Des la premiere image, sans horloge.
    expect(_angle(tester), 0);
    expect(_opacite(tester), 1);
    // Et il le reste : aucun balancement.
    await tester.pump(AppMouvement.balancementPancarte ~/ 4);
    await tester.pump(AppMouvement.balancementPancarte ~/ 4);
    expect(_angle(tester), 0);
    await tester.pumpWidget(
      _hote(const PraxisPancarte(phrase: 'Après'), reduit: true),
    );
    // La phrase change d'un coup, sans tour.
    expect(find.text('Après'), findsOneWidget);
    expect(_repli(tester), 1);
  });

  testWidgets('en arabe, la pancarte passe de l autre cote de Praxis', (
    WidgetTester tester,
  ) async {
    Future<double> centre(TextDirection sens) async {
      await tester.pumpWidget(
        _hote(const PraxisPancarte(phrase: 'مرحبا'), sens: sens),
      );
      await tester.pumpAndSettle();
      final Rect dessin = tester.getRect(find.byKey(PraxisPancarte.cleDessin));
      return tester.getCenter(find.byKey(PraxisPancarte.clePanneau)).dx -
          dessin.center.dx;
    }

    final double gauche = await centre(TextDirection.ltr);
    final double droite = await centre(TextDirection.rtl);
    expect(gauche, greaterThan(0));
    expect(droite, lessThan(0));
  });

  testWidgets('clair et sombre : la pancarte se dessine sans erreur', (
    WidgetTester tester,
  ) async {
    for (final Brightness l in Brightness.values) {
      await tester.pumpWidget(
        _hote(const PraxisPancarte(phrase: 'Bonjour'), luminosite: l),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
