// PORTRAIT-LIENS (30/11/2026) : une capture par role a 390 en portrait (barre
// basse de chaque coquille NavShell) et le tiroir Menu de la direction et du
// bureau restreint. Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_effectives.dart'
    show capacitesToutes;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

import 'outil_capture.dart';

Widget _habiller(Widget corps) => ProviderScope(
  child: TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      home: corps,
    ),
  ),
);

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('PORTRAIT-LIENS roles', skip: sautSansCapture, () {
    final List<(String, AppRole, bool)> roles = <(String, AppRole, bool)>[
      ('eleve', AppRole.student, false),
      ('eleve-adulte', AppRole.student, true),
      ('tuteur', AppRole.guardian, false),
      ('enseignant', AppRole.teacher, false),
      ('controleur', AppRole.controller, false),
      ('comptable', AppRole.accountant, false),
    ];
    for (final (String nom, AppRole role, bool adulte) in roles) {
      testWidgets('role $nom 390', (WidgetTester tester) async {
        fixerVueCapture(tester, const Size(390, 844), 1);
        await tester.pumpWidget(
          _habiller(
            Scaffold(
              body: NavShell(
                destinations: destinationsPour(
                  role: role,
                  mode: InterfaceMode.standard,
                  eleveAdulte: adulte,
                ),
                indexActif: 0,
                onAller: (String _) {},
                libellesDansLeRail: false,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await stabiliser(tester);
        debugPrint('PNG ${await capturerVue(tester, 'role-${nom}_390')}');
      });
    }

    final Map<AdminDomaine, List<SousLien>> restreint = sousLiensDuBureau(
      capacitesToutes,
      sousLiensAdmin(),
    );
    final List<
      (
        String,
        List<AdminDomaine>,
        Map<AdminDomaine, List<SousLien>>,
        AdminDomaine,
      )
    >
    tiroirs =
        <
          (
            String,
            List<AdminDomaine>,
            Map<AdminDomaine, List<SousLien>>,
            AdminDomaine,
          )
        >[
          (
            'direction-operations',
            domainesAdmin(voitDirection: true),
            sousLiensAdmin(),
            AdminDomaine.operations,
          ),
          (
            'bureau-restreint-equipe',
            domainesDuBureau(capacitesToutes),
            restreint,
            AdminDomaine.equipe,
          ),
        ];
    for (final (
          String nom,
          List<AdminDomaine> domaines,
          Map<AdminDomaine, List<SousLien>> table,
          AdminDomaine actif,
        )
        in tiroirs) {
      testWidgets('tiroir $nom 390', (WidgetTester tester) async {
        fixerVueCapture(tester, const Size(390, 844), 1);
        await tester.pumpWidget(
          _habiller(
            AdminShell(
              domaines: domaines,
              domaineActif: actif,
              onAller: (String _) {},
              onCompte: () {},
              sousLiens: table,
              cheminCourant: table[actif]!.first.chemin,
              child: const SizedBox.expand(),
            ),
          ),
        );
        await stabiliser(tester);
        tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
        await stabiliser(tester);
        debugPrint('PNG ${await capturerVue(tester, 'tiroir-${nom}_390')}');
      });
    }
  });
}
