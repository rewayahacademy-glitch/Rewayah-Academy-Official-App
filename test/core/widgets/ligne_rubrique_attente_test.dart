// H11 GESTES (directeur, 18/12/2026 : « les états de chargement partout, il
// faut les ajouter ») : `LigneRubrique.enCours`. La ligne d'un groupe dont le
// geste attend le serveur (ouvrir une conversation, supprimer un profil)
// montre l'attente partagee d'`ActionPrincipale` (`AttenteVivante`) a la
// place de son chevron, a la meme taille et au meme endroit : rien ne bouge.
// Elle ne se presse plus : un second appui ne relance rien.
//
// Contre-epreuve (18/12) : `enCours` ignore par la ligne, les quatre tests
// echouent (aucun anneau, le chevron reste, le second appui repart, rien
// n'est dit au lecteur d'ecran).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';

import '../../support/hote_theme.dart';

Widget _hote({
  required bool enCours,
  required VoidCallback onPress,
  bool reduit = false,
}) => hoteTheme(
  Builder(
    builder: (BuildContext context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduit),
      child: Center(
        child: SizedBox(
          width: 390,
          child: GroupeReglages(
            lignes: <LigneRubrique>[
              LigneRubrique(
                cle: const ValueKey<String>('ligne'),
                icone: AppIcons.discussion,
                libelle: "Écrire à l'administration",
                legende: enCours
                    ? 'Ouverture de la conversation'
                    : 'Direction de l’académie',
                onPress: onPress,
                enCours: enCours,
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

Finder get _chevron => find.byIcon(AppIcons.chevron.repos);

void main() {
  testWidgets('en attente : l anneau prend la place du chevron, a sa taille', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_hote(enCours: false, onPress: () {}));
    expect(_chevron, findsOneWidget);
    expect(find.byType(AttenteVivante), findsNothing);
    final Rect chevron = tester.getRect(_chevron);

    await tester.pumpWidget(_hote(enCours: true, onPress: () {}));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_chevron, findsNothing);
    expect(find.byType(AttenteVivante), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final Rect anneau = tester.getRect(find.byType(AttenteVivante));
    // Meme place, meme taille : rien ne bouge dans la ligne.
    expect(anneau.size, chevron.size);
    expect(anneau.center.dx, moreOrLessEquals(chevron.center.dx));
  });

  testWidgets('en attente : un second appui ne relance rien', (
    WidgetTester tester,
  ) async {
    int appuis = 0;
    await tester.pumpWidget(_hote(enCours: true, onPress: () => appuis++));
    await tester.tap(find.text("Écrire à l'administration"));
    await tester.pump();
    expect(appuis, 0);

    await tester.pumpWidget(_hote(enCours: false, onPress: () => appuis++));
    await tester.tap(find.text("Écrire à l'administration"));
    await tester.pump();
    expect(appuis, 1);
  });

  testWidgets('« Réduire les effets » : le pictogramme fixe d attente, '
      'jamais rien', (WidgetTester tester) async {
    await tester.pumpWidget(_hote(enCours: true, onPress: () {}, reduit: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AttenteVivante), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(AppIcons.attente.repos), findsOneWidget);
    expect(_chevron, findsNothing);
  });

  testWidgets('l attente est dite au lecteur d ecran', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantique = tester.ensureSemantics();
    await tester.pumpWidget(_hote(enCours: true, onPress: () {}));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.bySemanticsLabel(RegExp('Chargement')), findsWidgets);
    semantique.dispose();
  });
}
