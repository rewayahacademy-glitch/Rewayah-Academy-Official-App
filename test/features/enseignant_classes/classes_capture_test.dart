// CLASSES-ENSEIGNANT : captures de la page Classes (grille et liste), vraies
// polices, donnees de demonstration, 412 et 1280. Sautees sans CAPTURE_DIR
// (test/capture/LISEZ-MOI.md).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/enseignant_classes/mes_classes_page.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart'
    show maintenantJourneeProvider;

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../router/support_routeur.dart' show sessionActive;
import '../../support/harnais.dart';

void main() {
  group('Captures CLASSES-ENSEIGNANT', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    // Lundi 28 septembre 2026, 16 h.
    final DateTime maintenant = DateTime(2026, 9, 28, 16);
    final List<(String, String, TypePublicGroupe, List<int>, int, int)> defs =
        <(String, String, TypePublicGroupe, List<int>, int, int)>[
          ('g-1', 'An-Nour', TypePublicGroupe.enfant, <int>[1, 3, 6], 19, 5),
          ('g-2', 'Al-Fajr', TypePublicGroupe.enfant, <int>[2, 4, 7], 17, 4),
          ('g-3', 'As-Safa', TypePublicGroupe.adulte, <int>[1, 3, 5], 21, 6),
          ('g-4', 'Ar-Rahma', TypePublicGroupe.enfant, <int>[2, 4, 7], 20, 3),
        ];
    const List<String> prenoms = <String>[
      'Yahya',
      'Amina',
      'Ibrahim',
      'Sara',
      'Omar',
      'Layla',
    ];

    List<GroupeEnseignant> groupes() => <GroupeEnseignant>[
      for (final (
            String id,
            String nom,
            TypePublicGroupe type,
            List<int> j,
            int h,
            int n,
          )
          in defs)
        GroupeEnseignant(
          id: id,
          libelle: nom,
          type: type,
          seuilMax: 6,
          creneau: Creneau(jour: j.first, heure: h, fuseau: 'Europe/Paris'),
          nbMembres: n,
          creeLe: DateTime(2026, 9),
        ),
    ];

    List<SeanceEnseignant> seances() {
      final List<SeanceEnseignant> r = <SeanceEnseignant>[];
      for (final (
            String id,
            String _,
            TypePublicGroupe _,
            List<int> j,
            int h,
            int _,
          )
          in defs) {
        for (final int jour in j) {
          // Du lundi 28 septembre : jour 1 = le 28.
          final DateTime d = DateTime(2026, 9, 27 + jour, h);
          r.add(
            SeanceEnseignant(
              id: '$id-$jour',
              debut: d.isBefore(maintenant)
                  ? d.add(const Duration(days: 7))
                  : d,
              fin: (d.isBefore(maintenant) ? d.add(const Duration(days: 7)) : d)
                  .add(const Duration(minutes: 45)),
              statut: StatutSeance.planifiee,
              nbParticipants: 4,
              cahierDepose: false,
              groupeId: id,
            ),
          );
        }
      }
      return r;
    }

    List<Override> surcharges() => <Override>[
      maintenantJourneeProvider.overrideWithValue(() => maintenant),
      groupesEnseignantProvider.overrideWith((Ref _) async => groupes()),
      seancesEnseignantProvider.overrideWith((Ref _) async => seances()),
      cahiersEnRetardProvider.overrideWith(
        (Ref _) async => <CahierEnRetard>[
          CahierEnRetard(
            seanceId: 'g-2-1',
            debut: DateTime(2026, 9, 24, 17),
            fin: DateTime(2026, 9, 24, 17, 45),
            nbParticipants: 4,
            heuresDeRetard: 40,
            groupeId: 'g-2',
          ),
        ],
      ),
      membresGroupeEnseignantProvider.overrideWith(
        (Ref _, String id) async => <MembreSeance>[
          for (int i = 0; i < 4; i++)
            MembreSeance(
              studentId: '$id-$i',
              identifiantImmuable: 'RA-26-000$i',
              prenom: prenoms[i],
            ),
        ],
      ),
      // Une session d'enseignant : la Bibliotheque et les entrees du « Commun ».
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(sessionActive(AppRole.teacher)),
      ),
      detailsClassesProvider.overrideWithValue(<String, DetailClasse>{
        'g-1': const DetailClasse(
          etapeOrdre: 2,
          etapeNom: 'Lire avec les voyelles',
        ),
        'g-2': const DetailClasse(etapeOrdre: 1, etapeNom: 'Les lettres'),
        'g-3': const DetailClasse(
          etapeOrdre: 3,
          etapeNom: 'Lire dans le Coran',
        ),
        'g-4': const DetailClasse(
          etapeOrdre: 4,
          etapeNom: 'Les sourates courtes',
          remplacement: true,
        ),
      }),
    ];

    for (final (double l, bool liste, bool sombre) in <(double, bool, bool)>[
      (412, false, false),
      (412, true, false),
      (1280, false, false),
      (1280, true, false),
      (1280, false, true),
    ]) {
      {
        testWidgets('${l.round()} ${liste ? 'liste' : 'grille'} $sombre', (
          WidgetTester tester,
        ) async {
          tester.view.physicalSize = Size(l, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            sombre
                ? ProviderScope(
                    overrides: surcharges(),
                    child: TranslationProvider(
                      child: MaterialApp(
                        theme: AppTheme.pour(
                          InterfaceMode.standard,
                          Brightness.dark,
                        ),
                        home: const MesClassesPage(),
                      ),
                    ),
                  )
                : hote(const MesClassesPage(), surcharges: surcharges()),
          );
          for (int i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          if (liste) {
            await tester.tap(
              l < 600
                  ? find.byIcon(AppIcons.liste.repos)
                  : find.text(t.enseignant.classes.vueListe),
            );
            for (int i = 0; i < 5; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
          }
          await capturerVue(
            tester,
            'classes-${liste ? 'liste' : 'grille'}-${l.round()}${sombre ? '-sombre' : ''}',
          );
        });
      }
    }
  });
}
