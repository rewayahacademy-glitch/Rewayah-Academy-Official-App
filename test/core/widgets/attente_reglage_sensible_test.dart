// H11-SUITE (directeur, 18/12/2026 : « tout bouton qui attend le serveur
// montre son attente ») : l'interrupteur d'un reglage SENSIBLE (politique de
// revue, placement direct des familles) et la ligne qui demande un paiement
// attendent le serveur, attente visible, jamais posee d'avance
// (DECISION-FLUIDITE §1).
//
// - `LigneRubrique.enCours` sur une ligne a controle : l'anneau partage se pose
//   devant l'interrupteur, qui garde sa valeur ;
// - `SettingRow.enCours` : meme chose devant un controle ; sans controle,
//   l'anneau prend la place du chevron et la ligne ne se presse plus.
//
// Contre-epreuve (18/12) : `enCours` ignore par les deux composants, les
// quatre tests echouent (aucun anneau, le chevron reste, le second appui
// repart).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/core/widgets/setting_row.dart';

import '../../support/hote_theme.dart';

const Key _interrupteur = ValueKey<String>('interrupteur');

Widget _cadre(Widget enfant) =>
    hoteTheme(Center(child: SizedBox(width: 390, child: enfant)));

Widget _ligneRubrique({required bool enCours}) => _cadre(
  GroupeReglages(
    lignes: <LigneRubrique>[
      LigneRubrique(
        libelle: 'Appliquer le genre du relecteur',
        legende: 'Un dossier est relu par une personne du même genre.',
        enCours: enCours,
        controle: Switch.adaptive(
          key: _interrupteur,
          value: true,
          onChanged: enCours ? null : (bool _) {},
        ),
      ),
    ],
  ),
);

void main() {
  testWidgets('ligne de groupe a interrupteur : l anneau se pose devant, '
      'l interrupteur garde sa valeur', (WidgetTester tester) async {
    await tester.pumpWidget(_ligneRubrique(enCours: false));
    expect(find.byType(AttenteVivante), findsNothing);

    await tester.pumpWidget(_ligneRubrique(enCours: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AttenteVivante), findsOneWidget);
    expect(tester.widget<Switch>(find.byKey(_interrupteur)).value, isTrue);
    final Rect anneau = tester.getRect(find.byType(AttenteVivante));
    final Rect bascule = tester.getRect(find.byKey(_interrupteur));
    // Devant l'interrupteur (de gauche a droite), sur la meme ligne.
    expect(anneau.right, lessThanOrEqualTo(bascule.left));
    expect((anneau.center.dy - bascule.center.dy).abs(), lessThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ligne de reglage a interrupteur : l anneau se pose devant', (
    WidgetTester tester,
  ) async {
    Widget hote(bool enCours) => _cadre(
      SettingRow(
        title: 'Placement direct des familles',
        description: 'Les familles se placent seules dans une classe.',
        icon: AppIcons.classes,
        enCours: enCours,
        controle: Switch.adaptive(
          key: _interrupteur,
          value: false,
          onChanged: enCours ? null : (bool _) {},
        ),
      ),
    );
    await tester.pumpWidget(hote(false));
    expect(find.byType(AttenteVivante), findsNothing);
    await tester.pumpWidget(hote(true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AttenteVivante), findsOneWidget);
    expect(
      tester.getRect(find.byType(AttenteVivante)).right,
      lessThanOrEqualTo(tester.getRect(find.byKey(_interrupteur)).left),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('ligne de reglage qui se touche : l anneau prend la place du '
      'chevron, a sa taille', (WidgetTester tester) async {
    Widget hote(bool enCours) => _cadre(
      SettingRow(
        title: 'Demander le paiement',
        description: 'La famille reçoit la demande.',
        lien: true,
        enCours: enCours,
        onPress: () {},
      ),
    );
    await tester.pumpWidget(hote(false));
    final Finder chevron = find.byIcon(AppIcons.chevron.repos);
    expect(chevron, findsOneWidget);
    final Rect avant = tester.getRect(chevron);

    await tester.pumpWidget(hote(true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(chevron, findsNothing);
    final Rect anneau = tester.getRect(
      find
          .ancestor(
            of: find.byType(AttenteVivante),
            matching: find.byType(SizedBox),
          )
          .first,
    );
    expect(anneau.size, avant.size);
    expect(anneau.center.dx, closeTo(avant.center.dx, 1));
  });

  testWidgets('ligne de reglage en attente : un second appui ne relance rien', (
    WidgetTester tester,
  ) async {
    int appuis = 0;
    await tester.pumpWidget(
      _cadre(
        SettingRow(
          title: 'Demander le paiement',
          lien: true,
          enCours: true,
          onPress: () => appuis++,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Demander le paiement'), warnIfMissed: false);
    await tester.pump();
    expect(appuis, 0);
  });
}
