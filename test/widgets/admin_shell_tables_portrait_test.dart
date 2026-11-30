// PORTRAIT-LIENS (30/11/2026) : la coquille de la direction, du bureau
// restreint (enseignant ou comptable a capacites d'equipe) et de l'associe
// montre les memes pages a 390 en portrait (tiroir Menu) et a 1440 (panneau),
// lues dans la meme table que le panneau.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_effectives.dart'
    show capacitesToutes;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';

Future<void> _monter(
  WidgetTester tester, {
  required List<AdminDomaine> domaines,
  required AdminDomaine actif,
  required Map<AdminDomaine, List<SousLien>> table,
  required Size taille,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: AdminShell(
            domaines: domaines,
            domaineActif: actif,
            onAller: (String _) {},
            onCompte: () {},
            sousLiens: table,
            cheminCourant: table[actif]!.first.chemin,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    ),
  );
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<String> _absentes(WidgetTester tester, Finder zone, List<SousLien> l) =>
    <String>[
      for (final SousLien lien in l)
        if (find
            .descendant(of: zone, matching: find.text(lien.libelle))
            .evaluate()
            .isEmpty)
          lien.libelle,
    ];

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  const CapacitesDirection restreintes = CapacitesDirection(
    codes: <String>{'equipe.voir'},
  );
  final List<
    ({
      String nom,
      List<AdminDomaine> domaines,
      Map<AdminDomaine, List<SousLien>> table,
    })
  >
  cas =
      <
        ({
          String nom,
          List<AdminDomaine> domaines,
          Map<AdminDomaine, List<SousLien>> table,
        })
      >[
        (
          nom: 'direction',
          domaines: domainesAdmin(voitDirection: true),
          table: sousLiensAdmin(),
        ),
        (
          nom: 'associe',
          domaines: domainesDeLAssocie(capacitesToutes) ?? <AdminDomaine>[],
          table: sousLiensDeLAssocie(capacitesToutes, sousLiensAdmin()),
        ),
        (
          nom: 'bureau restreint',
          domaines: domainesDuBureau(capacitesToutes),
          table: sousLiensDuBureau(capacitesToutes, sousLiensAdmin()),
        ),
        (
          nom: 'bureau restreint (equipe seule)',
          domaines: domainesDuBureau(restreintes),
          table: sousLiensDuBureau(restreintes, sousLiensAdmin()),
        ),
      ];

  for (final cas0 in cas) {
    for (final AdminDomaine d in cas0.domaines) {
      final List<SousLien> liens = cas0.table[d] ?? const <SousLien>[];
      if (liens.isEmpty) continue;
      testWidgets('390 ${cas0.nom} / ${d.name} : le tiroir montre ses '
          '${liens.length} pages', (WidgetTester tester) async {
        await _monter(
          tester,
          domaines: cas0.domaines,
          actif: d,
          table: cas0.table,
          taille: const Size(390, 844),
        );
        tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
        for (int i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(
          _absentes(tester, find.byKey(AdminShell.tiroirKey), liens),
          isEmpty,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('1440 ${cas0.nom} / ${d.name} : le panneau montre les '
          'memes ${liens.length} pages', (WidgetTester tester) async {
        await _monter(
          tester,
          domaines: cas0.domaines,
          actif: d,
          table: cas0.table,
          taille: const Size(1440, 900),
        );
        expect(_absentes(tester, find.byType(Scaffold).first, liens), isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
