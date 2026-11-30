// PORTRAIT-LIENS (30/11/2026) : pour chaque role a coquille `NavShell`
// (eleve, eleve adulte, tuteur, enseignant, controleur, comptable), le meme
// ensemble de destinations est atteignable a 390 en portrait, a 844 x 390 en
// paysage et a 1440 : une seule liste (`destinationsPour`) alimente la barre
// basse, le rail et la barre laterale. Une destination qui n'existerait que
// d'une certaine largeur ferait tomber ce test.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

Future<void> _monter(
  WidgetTester tester,
  List<Destination> destinations,
  Size taille,
) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: Scaffold(
            body: NavShell(
              destinations: destinations,
              indexActif: 0,
              onAller: (String _) {},
              libellesDansLeRail: false,
              child: const SizedBox.expand(key: Key('contenu')),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  final List<({String nom, AppRole role, bool adulte})> roles =
      <({String nom, AppRole role, bool adulte})>[
        (nom: 'eleve', role: AppRole.student, adulte: false),
        (nom: 'eleve adulte', role: AppRole.student, adulte: true),
        (nom: 'tuteur', role: AppRole.guardian, adulte: false),
        (nom: 'enseignant', role: AppRole.teacher, adulte: false),
        (nom: 'controleur', role: AppRole.controller, adulte: false),
        (nom: 'comptable', role: AppRole.accountant, adulte: false),
      ];
  final List<({String nom, Size taille})> formats =
      <({String nom, Size taille})>[
        (nom: '390 portrait', taille: const Size(390, 844)),
        (nom: '844 x 390 paysage', taille: const Size(844, 390)),
        (nom: '1440', taille: const Size(1440, 900)),
      ];

  for (final ({String nom, AppRole role, bool adulte}) r in roles) {
    for (final ({String nom, Size taille}) f in formats) {
      testWidgets('${r.nom} a ${f.nom} : chaque destination est atteignable', (
        WidgetTester tester,
      ) async {
        final List<Destination> destinations = destinationsPour(
          role: r.role,
          mode: InterfaceMode.standard,
          eleveAdulte: r.adulte,
        );
        expect(destinations, isNotEmpty);
        await _monter(tester, destinations, f.taille);
        final List<String> absentes = <String>[
          for (final Destination d in destinations)
            if (find.text(d.libelle).evaluate().isEmpty &&
                find.bySemanticsLabel(d.libelle).evaluate().isEmpty &&
                find.byTooltip(d.libelle).evaluate().isEmpty)
              d.libelle,
        ];
        expect(absentes, isEmpty, reason: 'absentes : $absentes');
        expect(tester.takeException(), isNull);
      });
    }
  }
}
