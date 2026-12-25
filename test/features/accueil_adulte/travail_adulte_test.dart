// « Réviser » de l'eleve adulte ouvre sa page du travail a preparer : son
// contenu, le vide, l'echec et le compte sans classe ou sans lecture, chacun dit.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_outils/intention_pedagogique.dart';
import 'package:rewayah_academy/core/tc_outils/learning_assignment.dart';
import 'package:rewayah_academy/core/tc_outils/port_assignations.dart';
import 'package:rewayah_academy/core/tc_parcours/port_travail_a_venir.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/classe_tuteur/travail_classe_page.dart';
import 'package:rewayah_academy/features/ma_classe_adulte/ma_classe_adulte_page.dart';

import '../../support/harnais.dart';
import '../../teaching_core/h/faux/faux_ports_externes.dart';

const String _soi = 'p-adulte';
const String _classe = 'classe-a1';

class _Session extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.student,
    profileId: _soi,
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
  );
}

/// Une lecture en echec, puis reussie.
class _EnEchec extends FauxAssignations {
  _EnEchec({super.travaux});

  int lectures = 0;

  @override
  Future<List<LearningAssignment>> pourGroupe(
    String groupId, {
    String? studentId,
  }) async {
    if (lectures++ == 0) throw StateError('reseau fictif');
    return super.pourGroupe(groupId, studentId: studentId);
  }
}

LearningAssignment _travail(String id, String consigne, {String? pour}) =>
    LearningAssignment(
      id: id,
      groupId: _classe,
      studentId: pour,
      resourceId: 'r1',
      purpose: IntentionPedagogique.aRevoir,
      instructions: consigne,
      startsAtUtc: DateTime.utc(2026, 9, 20),
      status: StatutAssignation.aFaire,
      createdBy: 'enseignant',
    );

Future<void> _monter(
  WidgetTester tester, {
  required PortAssignations? port,
  Future<MaClasseAdulteVM> Function()? classe,
}) async {
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const TravailAdultePage(),
      surcharges: <Override>[
        sessionProvider.overrideWith(_Session.new),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        maClasseAdulteProvider.overrideWith(
          (Ref _) =>
              classe?.call() ??
              Future<MaClasseAdulteVM>.value(
                const MaClasseAdulteVM(groupeId: _classe),
              ),
        ),
        assignationsFamilleProvider.overrideWithValue(port),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('son travail et celui de la classe, jamais celui d un autre', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxAssignations(
        travaux: <LearningAssignment>[
          _travail('t1', 'relire la page 602'),
          _travail('t2', 'les versets 1 à 3', pour: _soi),
          _travail('t3', 'pour un autre', pour: 'autre'),
        ],
      ),
    );
    expect(
      tester.widget<PageShell>(find.byType(PageShell)).titre,
      t.classe.travail,
    );
    expect(find.textContaining('relire la page 602'), findsOneWidget);
    expect(find.textContaining('les versets 1 à 3'), findsOneWidget);
    expect(find.textContaining('pour un autre'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rien a preparer : dit, avec ce qui viendra ici', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: FauxAssignations());
    expect(find.text(t.classe.pageTravail.aucun), findsOneWidget);
    expect(find.text(t.classe.pageTravail.aucunDetail), findsOneWidget);
  });

  testWidgets('sans classe : rien a preparer, aucune lecture inventee', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: FauxAssignations(
        travaux: <LearningAssignment>[_travail('t1', 'relire la page 602')],
      ),
      classe: () async => const MaClasseAdulteVM(),
    );
    expect(find.text(t.classe.pageTravail.aucun), findsOneWidget);
    expect(find.textContaining('page 602'), findsNothing);
  });

  testWidgets('lecture en echec : « Réessayer » relit', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: _EnEchec(
        travaux: <LearningAssignment>[_travail('t1', 'relire la page 602')],
      ),
    );
    expect(find.textContaining('page 602'), findsNothing);
    expect(find.text(t.classe.pageTravail.aucun), findsNothing);
    await tester.tap(find.text(t.commun.reessayer));
    await tester.pumpAndSettle();
    expect(find.textContaining('relire la page 602'), findsOneWidget);
  });

  testWidgets('compte sans cette lecture : indisponible, sans « Réessayer »', (
    WidgetTester tester,
  ) async {
    for (final bool sansClasse in <bool>[true, false]) {
      await _monter(
        tester,
        port: null,
        classe: sansClasse
            ? () async => throw const CapaciteIndisponible('espace adulte')
            : null,
      );
      expect(find.text(t.classe.pageTravail.indisponible), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsNothing);
      expect(find.text(t.classe.pageTravail.aucun), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
