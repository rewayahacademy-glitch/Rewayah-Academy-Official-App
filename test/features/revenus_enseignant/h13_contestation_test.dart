// H13 « Paie juste, sans litige », PR 2 (directeur, 18/12/2026 : « Il faut
// eviter que le prof se plaigne qu'il a enseigne, mais qu'il n'a pas ete
// paye ») : sous une seance de « Mes revenus », l'enseignant lit l'examen de
// sa paie et conteste, en une phrase, jusqu'a la date que le serveur rend.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_examens_paie.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/revenus_enseignant/contestation_paie.dart';

import '../../support/demo/finance_demo.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../comptable/paiements/support_paiements.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

RevenusSeance _seance(ExamenSeanceEnseignant? examen) {
  final RevenusClasse c = DonneesFinanceDemo.revenus().classes.first;
  return RevenusSeance(
    seanceId: 's1',
    debut: DateTime(2026, 12, 2, 18),
    classeId: c.classeId,
    classe: c.classe,
    type: c.type,
    minutes: 60,
    montant: _usd(95),
    eleves: const <RevenusEleveSeance>[],
    examen: examen,
  );
}

class _Examens implements PortExamensPaie {
  _Examens({this.refus});

  final RefusExamenPaie? refus;
  final List<({String seance, String phrase})> contestations =
      <({String seance, String phrase})>[];

  @override
  Future<ExamenSeanceEnseignant> contester({
    required String seanceId,
    required String phrase,
  }) async {
    final RefusExamenPaie? r = refus;
    if (r != null) throw ExamenPaieRefuse(r);
    contestations.add((seance: seanceId, phrase: phrase));
    return ExamenSeanceEnseignant(
      contestation: SuiviExamenPaie(
        statut: StatutExamenPaie.ouvert,
        ouvertLe: DateTime.utc(2026, 12, 18, 9),
        phrase: phrase,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(const CapaciteIndisponible('TEST'));
}

Future<void> _monter(
  WidgetTester tester,
  RevenusSeance seance, {
  _Examens? examens,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ExamenSeanceRevenus(seance: seance),
        ),
      ),
      surcharges: <Override>[
        portExamensPaieProvider.overrideWithValue(examens ?? _Examens()),
        ...surchargesCommunes(montantsAffiches: true),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _ecrire(WidgetTester tester, String texte) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(FeuilleContestationPaie.clePhrase),
      matching: find.byType(EditableText),
    ),
    texte,
  );
  await tester.pump();
}

Future<void> _envoyer(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(FeuilleContestationPaie.cleEnvoyer));
  await tester.tap(find.byKey(FeuilleContestationPaie.cleEnvoyer));
  await tester.pumpAndSettle();
}

void main() {
  final r = t.paieExamen.enseignant;

  testWidgets('rien quand le serveur ne rend aucun examen', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _seance(null));
    expect(find.byKey(ExamenSeanceRevenus.cleContester('s1')), findsNothing);
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('le lien « Je conteste » dit jusqu a quand ; la feuille '
      'exige une phrase, puis l envoie au serveur', (
    WidgetTester tester,
  ) async {
    final _Examens examens = _Examens();
    await _monter(
      tester,
      _seance(
        ExamenSeanceEnseignant(
          peutContester: true,
          contesterJusquAu: DateTime(2027, 1, 30),
        ),
      ),
      examens: examens,
    );
    expect(find.text(r.contester), findsOneWidget);
    expect(
      find.text(r.jusquAu(date: jourCivilExamenPaie(DateTime(2027, 1, 30)))),
      findsOneWidget,
    );

    await tester.tap(find.byKey(ExamenSeanceRevenus.cleContester('s1')));
    await tester.pumpAndSettle();
    expect(find.text(r.feuilleTitre), findsOneWidget);
    verifierUnSeulBoutonPlein(tester);

    // Trop courte : rien ne part, la phrase d'erreur se pose sous le champ.
    await _ecrire(tester, 'Coupé');
    await _envoyer(tester);
    expect(find.byKey(FeuilleContestationPaie.cleErreurPhrase), findsOneWidget);
    expect(examens.contestations, isEmpty);

    await _ecrire(tester, "  J'ai enseigné toute la séance.  ");
    expect(find.byKey(FeuilleContestationPaie.cleErreurPhrase), findsNothing);
    await _envoyer(tester);
    expect(examens.contestations, hasLength(1));
    expect(examens.contestations.single.seance, 's1');
    expect(
      examens.contestations.single.phrase,
      "J'ai enseigné toute la séance.",
    );
    // La feuille se referme apres la confirmation du serveur.
    expect(find.text(r.feuilleTitre), findsNothing);
  });

  testWidgets('un refus du serveur dit pourquoi et garde la phrase', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      _seance(const ExamenSeanceEnseignant(peutContester: true)),
      examens: _Examens(refus: RefusExamenPaie.dejaContestee),
    );
    await tester.tap(find.byKey(ExamenSeanceRevenus.cleContester('s1')));
    await tester.pumpAndSettle();
    await _ecrire(tester, "J'ai enseigné toute la séance.");
    await _envoyer(tester);
    expect(find.text(r.erreurDejaContestee), findsOneWidget);
    expect(find.text("J'ai enseigné toute la séance."), findsOneWidget);
    expect(find.text(r.feuilleTitre), findsOneWidget);
  });

  testWidgets('la contestation et la decision s ecrivent sur la seance, '
      'sans lien pour contester encore', (WidgetTester tester) async {
    final DateTime ouverte = DateTime.utc(2026, 12, 3, 9);
    final DateTime decidee = DateTime.utc(2026, 12, 5, 9);
    await _monter(
      tester,
      _seance(
        ExamenSeanceEnseignant(
          contestation: SuiviExamenPaie(
            statut: StatutExamenPaie.montantFixe,
            ouvertLe: ouverte,
            phrase: "J'ai enseigné toute la séance.",
            decision: DecisionExamenPaie(
              statut: StatutExamenPaie.montantFixe,
              phrase: 'La salle a coupé, la séance est payée en entier.',
              le: decidee,
              montant: _usd(190),
            ),
          ),
        ),
      ),
    );
    expect(
      find.text(r.contesteeLe(date: jourExamenPaie(ouverte))),
      findsOneWidget,
    );
    expect(
      find.text(r.votrePhrase(phrase: "J'ai enseigné toute la séance.")),
      findsOneWidget,
    );
    expect(
      find.text(
        r.fixe(
          date: jourExamenPaie(decidee),
          montant: formaterMontant(_usd(190)),
          phrase: 'La salle a coupé, la séance est payée en entier.',
        ),
      ),
      findsOneWidget,
    );
    expect(find.byKey(ExamenSeanceRevenus.cleContester('s1')), findsNothing);
  });

  testWidgets('une seance signalee par une famille dit qui l a signalee, '
      'jamais la note de la direction', (WidgetTester tester) async {
    final DateTime ouverte = DateTime.utc(2026, 12, 4, 9);
    await _monter(
      tester,
      _seance(
        ExamenSeanceEnseignant(
          signalement: SuiviExamenPaie(
            statut: StatutExamenPaie.ouvert,
            ouvertLe: ouverte,
            origine: OrigineExamenPaie.famille,
          ),
        ),
      ),
    );
    expect(
      find.text(r.signaleFamille(date: jourExamenPaie(ouverte))),
      findsOneWidget,
    );
    expect(
      find.byKey(ExamenSeanceRevenus.cleSignalement('s1')),
      findsOneWidget,
    );
    expect(AttenteVersement.values, contains(AttenteVersement.signalee));
  });
}
