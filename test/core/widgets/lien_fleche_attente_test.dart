// H11-SUITE (directeur, 18/12/2026 : « tout bouton qui attend le serveur
// montre son attente ») : `LienFleche.enCours`. Le lien dont le geste attend le
// serveur (« Annuler la pause de … ») montre l'attente partagee
// d'`ActionPrincipale` (`AttenteVivante`) a la place de sa fleche, a la meme
// taille et au meme endroit : rien ne bouge. Il ne se presse plus : un second
// appui ne relance rien. L'attente est dite au lecteur d'ecran.
//
// Contre-epreuve (18/12) : `enCours` ignore par le lien, les quatre tests
// echouent (aucun anneau, la fleche reste, le second appui repart, rien n'est
// dit au lecteur d'ecran).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';

import '../../support/hote_theme.dart';

const String _libelle = 'Annuler la pause de février 2027';

Widget _hote({
  required bool enCours,
  required VoidCallback onPress,
  bool reduit = false,
  bool fleche = true,
}) => hoteTheme(
  Builder(
    builder: (BuildContext context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduit),
      child: Center(
        child: LienFleche(
          libelle: _libelle,
          onPress: onPress,
          enCours: enCours,
          fleche: fleche,
        ),
      ),
    ),
  ),
);

Finder get _fleche => find.byIcon(AppIcons.flecheAction.repos);

void main() {
  testWidgets(
    'en attente : l anneau prend la place de la fleche, a sa taille',
    (WidgetTester tester) async {
      await tester.pumpWidget(_hote(enCours: false, onPress: () {}));
      expect(_fleche, findsOneWidget);
      expect(find.byType(AttenteVivante), findsNothing);
      final Rect fleche = tester.getRect(_fleche);
      final Rect texte = tester.getRect(find.text(_libelle));

      await tester.pumpWidget(_hote(enCours: true, onPress: () {}));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_fleche, findsNothing);
      expect(find.byKey(LienFleche.cleAttente), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final Rect anneau = tester.getRect(find.byKey(LienFleche.cleAttente));
      // Meme place, meme taille : le libelle ne bouge pas.
      expect(anneau.size, fleche.size);
      expect(anneau.center.dx, moreOrLessEquals(fleche.center.dx));
      expect(tester.getRect(find.text(_libelle)), texte);
    },
  );

  testWidgets('en attente : un second appui ne relance rien', (
    WidgetTester tester,
  ) async {
    int appuis = 0;
    await tester.pumpWidget(_hote(enCours: true, onPress: () => appuis++));
    await tester.tap(find.text(_libelle), warnIfMissed: false);
    await tester.pump();
    expect(appuis, 0);

    await tester.pumpWidget(_hote(enCours: false, onPress: () => appuis++));
    await tester.tap(find.text(_libelle));
    await tester.pump();
    expect(appuis, 1);
  });

  testWidgets('« Réduire les effets » : le pictogramme fixe d attente, a la '
      'taille de la fleche', (WidgetTester tester) async {
    await tester.pumpWidget(_hote(enCours: true, onPress: () {}, reduit: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(AppIcons.attente.repos), findsOneWidget);
    expect(_fleche, findsNothing);
    expect(
      tester.getSize(find.byIcon(AppIcons.attente.repos)),
      tester.getSize(find.byKey(LienFleche.cleAttente)),
    );
  });

  testWidgets('sans fleche : l anneau apres le libelle ; et il est dit au '
      'lecteur d ecran', (WidgetTester tester) async {
    final SemanticsHandle semantique = tester.ensureSemantics();
    await tester.pumpWidget(
      _hote(enCours: true, onPress: () {}, fleche: false),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(LienFleche.cleAttente), findsOneWidget);
    expect(
      tester.getRect(find.byKey(LienFleche.cleAttente)).left,
      greaterThan(tester.getRect(find.text(_libelle)).right),
    );
    expect(find.bySemanticsLabel(RegExp('Chargement')), findsWidgets);
    semantique.dispose();
  });
}
