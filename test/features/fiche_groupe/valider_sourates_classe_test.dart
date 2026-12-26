// Les sourates recitees et « Pret pour le petit bilan », sur la page de la
// Classe : ce que l'ancien cahier portait.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/noms_sourates.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/features/fiche_groupe/observations_eleve.dart';
import 'package:rewayah_academy/features/fiche_groupe/sourates_classe.dart';
import 'package:rewayah_academy/features/fiche_groupe/valider_sourates_classe.dart';

import '../../capture/outil_capture.dart';

class _Port implements PortSouratesClasse, PortObservationsClasse {
  final Set<int> validees = <int>{1};
  bool pret = false;
  Exception? echec;

  @override
  Future<Map<String, List<SourateBases>>> souratesDeLaClasse(
    String _,
  ) async => <String, List<SourateBases>>{
    'e1': <SourateBases>[
      for (final (int i, int n) in const <int>[1, 114, 113].indexed)
        SourateBases(ordre: i + 1, numero: n, validee: validees.contains(n)),
    ],
  };

  @override
  Future<Map<String, Map<int, DateTime?>>> souratesRetirables(String _) async =>
      const <String, Map<int, DateTime?>>{};

  @override
  Future<void> retirer({
    required String eleveId,
    required int numero,
    String? motif,
  }) => throw UnimplementedError('hors du test');

  @override
  Future<void> valider({
    required String groupeId,
    required String eleveId,
    required int numero,
  }) async {
    if (echec case final Exception e) throw e;
    validees.add(numero);
  }

  @override
  Future<Map<String, ObservationsEleve>> observationsDeLaClasse(
    String _,
  ) async => <String, ObservationsEleve>{
    if (pret)
      'e1': ObservationsEleve(
        studentId: 'e1',
        notees: DateTime(2026, 12, 20),
        aRenforcer: const <String>[],
        pretBilan: true,
      ),
  };

  @override
  Future<void> direPretBilan({
    required String groupeId,
    required String eleveId,
    required bool pret,
  }) async => this.pret = pret;
}

Future<void> _monter(
  WidgetTester tester,
  _Port port, {
  bool horsLigne = false,
}) async {
  fixerVueCapture(tester, const Size(390, 1600), 1);
  await tester.pumpWidget(
    hoteCapture(
      const Scaffold(
        body: SingleChildScrollView(
          child: SouratesAValiderClasse(
            groupeId: 'g1',
            noms: <String, String>{'e1': 'Khadija'},
          ),
        ),
      ),
      surcharges: [
        portSouratesClasseProvider.overrideWithValue(port),
        portObservationsClasseProvider.overrideWithValue(port),
        horsLigneProvider.overrideWith(
          (Ref _) => Stream<bool>.value(horsLigne),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final Finder ligne = find.byKey(SouratesAValiderClasse.cleEleve('e1'));
  final Finder enregistrer = find.byKey(FeuilleRecitation.cleEnregistrer);

  testWidgets('valider une sourate et dire « pret », puis revenir dessus', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port();
    await _monter(tester, port);
    expect(
      find.text(t.cahierSourates.dejaValidees(n: '1', total: '3')),
      findsOneWidget,
    );
    await _toucher(tester, ligne);
    // Al-Fatiha, deja validee, ne se propose plus.
    expect(find.byKey(FeuilleRecitation.cleSourate(1)), findsNothing);
    expect(find.text(nomDeSourate(114)), findsOneWidget);
    await _toucher(tester, find.byKey(FeuilleRecitation.cleSourate(114)));
    bool? coche() => tester
        .widget<CaseACocher>(
          find.descendant(
            of: find.byKey(FeuilleRecitation.clePret),
            matching: find.byType(CaseACocher),
          ),
        )
        .valeur;
    expect(coche(), isFalse);
    await _toucher(tester, find.byKey(FeuilleRecitation.clePret));
    expect(coche(), isTrue, reason: 'ce qui est coche se voit');
    expect(port.validees, <int>{1}, reason: 'rien avant le bouton');
    await _toucher(tester, enregistrer);
    expect(port.validees, <int>{1, 114});
    expect(port.pret, isTrue);
    expect(find.byType(FeuilleRecitation), findsNothing);
    expect(
      find.textContaining(t.cahierSourates.dejaValidees(n: '2', total: '3')),
      findsOneWidget,
    );
    expect(find.textContaining(t.cahierC3.pretBilan), findsOneWidget);

    await _toucher(tester, ligne);
    await _toucher(tester, find.byKey(FeuilleRecitation.clePret));
    await _toucher(tester, enregistrer);
    expect(port.pret, isFalse);
  });

  testWidgets('refus et panne se disent dans la feuille, le choix reste', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port()..echec = const ValidationSourateRefusee();
    await _monter(tester, port);
    await _toucher(tester, ligne);
    await _toucher(tester, find.byKey(FeuilleRecitation.cleSourate(113)));
    await _toucher(tester, enregistrer);
    expect(find.text(t.cahierSourates.validerRefus), findsOneWidget);
    port.echec = Exception('panne');
    await _toucher(tester, enregistrer);
    expect(find.text(t.cahierSourates.validerEchec), findsOneWidget);
    port.echec = null;
    await _toucher(tester, enregistrer);
    expect(port.validees, contains(113));
  });

  testWidgets('hors ligne : la ligne se lit, sans geste', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Port(), horsLigne: true);
    await _toucher(tester, ligne);
    expect(find.byType(FeuilleRecitation), findsNothing);
  });
}
