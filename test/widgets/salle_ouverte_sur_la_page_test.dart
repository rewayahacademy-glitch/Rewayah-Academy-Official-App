// Un livre ou un jeu ouvert au telephone efface la barre du bas, donc le rond
// vert « la salle est ouverte ». La fleche de retour le dit alors a sa place :
// rien ne se pousse, rien ne se couvre (passage d'humain, 31/12/2026).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/effacement_barre_basse.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/pages_vivantes/cadre_page_vivante.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

import '../support/harnais.dart';

final EtatHaloCompte _salle = EtatHaloCompte.salle(
  action: 'Rejoindre',
  chemin: Routes.eleve,
  agir: (BuildContext _) {},
);

const Key _suite = ValueKey<String>('suite');

Future<void> _monter(
  WidgetTester tester, {
  required EtatHaloCompte? halo,
  bool livre = true,
  Size taille = const Size(390, 844),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final Widget page = Align(
    alignment: AlignmentDirectional.topStart,
    child: Row(
      children: <Widget>[
        DisqueRetour(onPress: () {}),
        const Expanded(child: SizedBox(key: _suite, height: 48)),
      ],
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[sansPersonneConnectee()],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: NavShell(
            destinations: destinationsPour(
              role: AppRole.student,
              mode: InterfaceMode.standard,
            ),
            indexActif: 0,
            onAller: (_) {},
            halo: halo,
            child: livre ? SansBarreBasse(child: page) : page,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _lumiere => find.descendant(
  of: find.byType(DisqueRetour),
  matching: find.byType(HaloCompte),
);

void main() {
  final String retour = t.commun.entete.retour;

  testWidgets('dans un livre, la fleche s allume et se lit ; rien ne bouge', (
    WidgetTester tester,
  ) async {
    await _monter(tester, halo: null);
    final Rect avant = tester.getRect(find.byKey(_suite));
    final Rect fleche = tester.getRect(find.byType(DisqueRetour));
    expect(_lumiere, findsNothing);
    expect(find.bySemanticsLabel(retour), findsOneWidget);

    await _monter(tester, halo: _salle);
    expect(_lumiere, findsOneWidget);
    expect(
      find.bySemanticsLabel(t.nav.halo.salleNom(compte: retour)),
      findsOneWidget,
    );
    expect(tester.getRect(find.byKey(_suite)), avant);
    expect(tester.getRect(find.byType(DisqueRetour)), fleche);

    await _monter(tester, halo: null);
    expect(_lumiere, findsNothing);
  });

  testWidgets('la barre est la, ou une colonne : le rond suffit', (
    WidgetTester tester,
  ) async {
    await _monter(tester, halo: _salle, livre: false);
    expect(_lumiere, findsNothing);
    await _monter(tester, halo: _salle, taille: const Size(1280, 800));
    expect(_lumiere, findsNothing);
  });

  testWidgets('des nouveautes a lire n allument pas la fleche', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      halo: EtatHaloCompte.nouveau(nombre: 2, chemin: Routes.eleve),
    );
    expect(_lumiere, findsNothing);
  });

  testWidgets('une page vivante recoit le meme nom, et s eteint', (
    WidgetTester tester,
  ) async {
    await _monter(tester, halo: _salle);
    final BuildContext c = tester.element(find.byType(DisqueRetour));
    final String allume = gesteSalleOuverte(c);
    expect(allume, contains('(true,"${t.nav.halo.salleNom(compte: retour)}")'));
    await _monter(tester, halo: null);
    expect(
      gesteSalleOuverte(tester.element(find.byType(DisqueRetour))),
      endsWith('(false,"")'),
    );
  });
}
