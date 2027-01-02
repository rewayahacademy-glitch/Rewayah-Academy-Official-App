// Les formulaires d'administration font choisir l'eleve ou l'enseignant dans
// une liste cherchable au lieu de faire taper un identifiant.
//
// Les cas partent des VRAIS ecrans (`GroupesPage`, `EvaluationsPage`) et de
// leurs vraies feuilles, ouvertes par leurs vrais boutons ; seuls les services
// sont des doubles (`support_form_l2.dart`). Horloge fixe : toutes les dates
// sont posees.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/personnes_proposables.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/selecteur_personne.dart';
import 'package:rewayah_academy/features/admin_pedagogie_evaluations/evaluations_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../support/harnais.dart';
import '../support/stabiliser_borne.dart';
import 'support_form_l2.dart';

Future<void> _presser(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  // Une liste en chargement porte un squelette dont le reflet boucle ; on
  // avance jusqu'au repos, borne.
  await stabiliserBorne(tester);
  await tester.tap(cible);
  await stabiliserBorne(tester);
}

/// Monte un ecran a 1440 x 1600 : le rendu tabulaire porte le menu de ligne.
Future<void> _monter(
  WidgetTester tester,
  Widget ecran,
  List<Override> surcharges,
) async {
  tester.view.physicalSize = const Size(1440, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(hote(ecran, surcharges: surcharges));
  await tester.pumpAndSettle();
}

Finder _carte(String id) => find.byKey(ValueKey<String>('personne-$id'));

void main() {
  group('Le filtre des personnes proposables', () {
    test(
      'garde le role demande, comptes actifs ou provisoires, tries par nom',
      () {
        final List<PersonneProposee> eleves = personnesProposablesDepuis(
          comptesFormL2,
          AppRole.student,
        );
        expect(eleves.map((PersonneProposee p) => p.id), <String>[
          'e-elias',
          'e-ines',
          'e-mariam',
        ]);
        expect(eleves.first.nom, 'Élias Haddad');
        expect(eleves.first.identifiant, 'ELV-EH-011');

        final List<PersonneProposee> enseignants = personnesProposablesDepuis(
          comptesFormL2,
          AppRole.teacher,
        );
        expect(enseignants.map((PersonneProposee p) => p.id), <String>[
          't-amina',
          't-yacine',
        ]);
      },
    );
  });

  group('Planifier une evaluation : l\'eleve se choisit dans la liste', () {
    for (final bool perdue in <bool>[false, true]) {
      testWidgets('choisir l\'eleve, le niveau et la date planifie pour lui'
          '${perdue ? ' ; la reponse se perd : la liste est relue, la feuille '
                    'reste et invite a verifier' : ''}', (
        WidgetTester tester,
      ) async {
        final FauxEvaluationsFormL2 evaluations = FauxEvaluationsFormL2()
          ..reponsePerdue = perdue;
        await _monter(
          tester,
          const EvaluationsPage(),
          surchargesFormL2(
            comptes: FauxComptesFormL2(comptesFormL2),
            evaluations: evaluations,
          ),
        );
        await _presser(tester, find.text(t.admin.evaluations.planifier).first);

        expect(find.byType(SelecteurPersonne), findsOneWidget);
        await _presser(tester, find.text(t.admin.evaluations.planifierEnvoyer));
        expect(find.text(t.admin.evaluations.manqueEleve), findsOneWidget);

        await _presser(tester, _carte('e-mariam'));
        await _presser(tester, find.text(niveauFormL2.nomHumain));
        // La date se choisit dans le calendrier, elle ne se tape plus.
        await _presser(
          tester,
          find.byKey(const ValueKey<String>('champ-date')),
        );
        await tester.tap(find.text('15'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        if (perdue) {
          // Le compte de l'eleve s'est ferme entre-temps.
          const String brut =
              "cet eleve n'existe pas ou son compte n'est pas valide";
          evaluations.refus = const PostgrestException(
            message: brut,
            code: 'P0001',
          );
          await _presser(
            tester,
            find.text(t.admin.evaluations.planifierEnvoyer),
          );
          expect(find.text(t.admin.evaluations.planifierRefus), findsOneWidget);
          expect(find.textContaining(brut), findsNothing);
          evaluations
            ..refus = null
            ..lectures = 1;
        }
        await _presser(tester, find.text(t.admin.evaluations.planifierEnvoyer));

        expect(evaluations.planifiees, hasLength(1));
        expect(evaluations.planifiees.single.$1, 'e-mariam');
        expect(evaluations.planifiees.single.$2, 'n1');
        expect(evaluations.planifiees.single.$3, DateTime(2026, 10, 15));
        expect(evaluations.lectures, 2);
        expect(
          find.text(t.admin.evaluations.planifierErreur),
          perdue ? findsOneWidget : findsNothing,
        );
        expect(
          find.byType(SelecteurPersonne),
          perdue ? findsOneWidget : findsNothing,
        );
      });
    }
  });

  group('Le composant borne la liste', () {
    testWidgets('au-dela du maximum, il dit combien restent ; la personne '
        'choisie reste visible malgre la recherche', (
      WidgetTester tester,
    ) async {
      final List<PersonneProposee> dix = <PersonneProposee>[
        for (int i = 0; i < 10; i++)
          PersonneProposee(id: 'p$i', nom: 'Eleve $i', identifiant: 'ELV-$i'),
      ];
      String? choisie;
      await tester.pumpWidget(
        hote(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) => Scaffold(
              body: SingleChildScrollView(
                child: SelecteurPersonne(
                  sorte: SortePersonne.eleve,
                  personnes: AsyncValue<List<PersonneProposee>>.data(dix),
                  choisie: choisie,
                  onChoix: (PersonneProposee p) =>
                      setState(() => choisie = p.id),
                  onReessayer: () {},
                  maximumAffiche: 4,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_carte('p3'), findsOneWidget);
      expect(_carte('p4'), findsNothing);
      expect(
        find.text(t.commun.selecteurPersonne.autresPlusieurs(n: 6)),
        findsOneWidget,
      );

      await _presser(tester, _carte('p2'));
      expect(choisie, 'p2');

      await tester.enterText(
        find.widgetWithText(
          TextField,
          t.commun.selecteurPersonne.rechercheEleve,
        ),
        'Eleve 9',
      );
      await tester.pumpAndSettle();
      expect(_carte('p9'), findsOneWidget);
      expect(_carte('p2'), findsOneWidget);
      expect(_carte('p0'), findsNothing);
    });
  });
}
