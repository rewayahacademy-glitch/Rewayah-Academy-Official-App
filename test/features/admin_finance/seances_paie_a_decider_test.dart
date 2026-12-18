// H1-SUITE E2 (18/12/2026) : les seances dont la paie attend la direction,
// en tete de Finance > Paie des enseignants, et leurs trois gestes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_paie.dart';
import 'package:rewayah_academy/core/capacites/reglages_paie_supabase.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_finance/seances_paie_a_decider.dart';

import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../comptable/paiements/support_paiements.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

/// Une seance d'octobre, ancienne politique sans taux : la direction fixe le
/// montant ; le serveur dit ce que donnerait le tarif d'aujourd'hui.
SeancePaie _octobre() => SeancePaie(
  seanceId: 's1',
  debut: DateTime.utc(2026, 10, 24, 16),
  etat: EtatSeancePaie.enFile,
  devise: 'USD',
  classe: 'An-Nour',
  enseignant: 'Enseignante Demo',
  cause: CauseSeancePaie.politiqueSansTaux,
  geste: GesteSeancePaie.fixerMontant,
  enseignantMinutes: 50,
  elevesPresents: 2,
  elevesInscrits: 3,
  tarifAujourdhui: TarifAujourdhui(
    politique: 'v2.3.0',
    montant: _usd(317),
    taux: _usd(190),
    presents: 2,
    minutes: 50,
  ),
);

/// Une seance dont la presence de l'enseignant n'est pas mesuree : le
/// serveur propose la duree de la classe.
SeancePaie _duree() => SeancePaie(
  seanceId: 's5',
  debut: DateTime.utc(2026, 11, 14, 16),
  etat: EtatSeancePaie.enFile,
  devise: 'USD',
  classe: 'Al-Fajr',
  enseignant: 'Enseignant Demo',
  cause: CauseSeancePaie.dureeNonMesuree,
  geste: GesteSeancePaie.retenirDuree,
  elevesPresents: 1,
  elevesInscrits: 1,
  fenetreMinutes: 60,
  montantDuree: _usd(199),
);

class _File implements PortReglagesPaie {
  _File({
    this.peutDecider = true,
    List<SeancePaie>? seances,
    this.indisponible = false,
    this.refus,
  }) : seances = seances ?? <SeancePaie>[_octobre(), _duree()];

  final bool peutDecider;
  final List<SeancePaie> seances;
  final bool indisponible;
  final RefusSeancePaie? refus;
  final List<({String id, int mineur, String motif})> montants =
      <({String id, int mineur, String motif})>[];
  final List<String> durees = <String>[];

  @override
  Future<SeancesPaieADecider> seancesADecider() async {
    if (indisponible) throw const CapaciteIndisponible('H1-SUITE');
    return SeancesPaieADecider(
      peutDecider: peutDecider,
      seances: List<SeancePaie>.of(seances),
    );
  }

  @override
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  }) async {
    final RefusSeancePaie? r = refus;
    if (r != null) throw SeancePaieRefusee(r);
    montants.add((id: seanceId, mineur: montantMineur, motif: motif));
    final SeancePaie s = seances.firstWhere(
      (SeancePaie x) => x.seanceId == seanceId,
    );
    seances.remove(s);
    final DateTime le = DateTime.utc(2026, 12, 18, 9, 30);
    return SeancePaie(
      seanceId: s.seanceId,
      debut: s.debut,
      etat: EtatSeancePaie.payee,
      devise: s.devise,
      classe: s.classe,
      enseignant: s.enseignant,
      decision: DecisionSeancePaie(
        montant: _usd(montantMineur),
        motif: motif,
        par: 'Direction Demo',
        le: le,
      ),
      montant: _usd(montantMineur),
      traiteLe: le,
      traitePar: 'Direction Demo',
    );
  }

  @override
  Future<SeancePaie> retenirDureeSeance(String seanceId) async {
    durees.add(seanceId);
    final SeancePaie s = seances.firstWhere(
      (SeancePaie x) => x.seanceId == seanceId,
    );
    seances.remove(s);
    final DateTime le = DateTime.utc(2026, 12, 18, 9, 30);
    return SeancePaie(
      seanceId: s.seanceId,
      debut: s.debut,
      etat: EtatSeancePaie.payee,
      devise: s.devise,
      classe: s.classe,
      enseignant: s.enseignant,
      decision: DecisionSeancePaie(minutes: 60, par: 'Direction Demo', le: le),
      montant: _usd(199),
      traiteLe: le,
      traitePar: 'Direction Demo',
    );
  }

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) async =>
      seances.firstWhere((SeancePaie x) => x.seanceId == seanceId);

  @override
  Future<ReglagesPaie> lire() =>
      Future<ReglagesPaie>.error(const CapaciteIndisponible('REGLAGES-PAIE'));

  @override
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  }) => Future<void>.error(const CapaciteIndisponible('REGLAGES-PAIE'));

  @override
  Future<ReglagesPointSeance> lirePointSeance() =>
      Future<ReglagesPointSeance>.error(
        const CapaciteIndisponible('REGLAGES-PAIE'),
      );

  @override
  Future<ReglagesPointSeance> fixerPointSeance(ReglagesPointSeance r) =>
      Future<ReglagesPointSeance>.error(
        const CapaciteIndisponible('REGLAGES-PAIE'),
      );
}

Future<void> _monter(WidgetTester tester, _File port) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: BlocSeancesPaieADecider(),
        ),
      ),
      surcharges: <Override>[
        portReglagesPaieProvider.overrideWithValue(port),
        ...surchargesCommunes(montantsAffiches: true),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _ouvrir(WidgetTester tester) async {
  await tester.tap(find.byKey(BlocSeancesPaieADecider.cleOuvrir));
  await tester.pumpAndSettle();
}

void main() {
  final r = t.admin.finance.seancesPaie;

  group('le bloc', () {
    testWidgets('une file vide ne rend rien', (WidgetTester tester) async {
      await _monter(tester, _File(seances: <SeancePaie>[]));
      expect(find.byKey(BlocSeancesPaieADecider.cle), findsNothing);
      expect(find.text(r.titre), findsNothing);
    });

    testWidgets('un serveur d avant le lot ne rend rien', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _File(indisponible: true));
      expect(find.byKey(BlocSeancesPaieADecider.cle), findsNothing);
    });

    testWidgets('la direction : le nombre et le verbe « decider »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _File());
      expect(find.byKey(BlocSeancesPaieADecider.cle), findsOneWidget);
      expect(find.text(r.resume(n: 2)), findsOneWidget);
      expect(find.text(r.decider), findsOneWidget);
      verifierUnSeulBoutonPlein(tester, maximum: 0);
    });

    testWidgets('la comptabilite : la file se voit, sans geste', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _File(peutDecider: false));
      expect(find.text(r.voir), findsOneWidget);
      await _ouvrir(tester);
      expect(find.text(r.introLecture), findsOneWidget);
      expect(find.byKey(FeuilleSeancesPaie.cleGeste('s1')), findsNothing);
      expect(find.byKey(FeuilleSeancesPaie.cleGeste('s5')), findsNothing);
    });
  });

  group('la feuille', () {
    testWidgets('chaque seance dit sa classe, son enseignant, sa cause, et '
        'le tarif d aujourd hui a titre d information', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _File());
      await _ouvrir(tester);
      expect(find.text(titreSeancePaie(_octobre())), findsOneWidget);
      expect(find.text(causeSeancePaie(_octobre())), findsOneWidget);
      expect(causeSeancePaie(_octobre()), startsWith('Séance du '));
      expect(
        causeSeancePaie(_octobre()),
        contains('ancienne politique sans taux par élève'),
      );
      final Text tarif = tester.widget<Text>(
        find.byKey(const ValueKey<String>('seance-paie-tarif-s1')),
      );
      expect(tarif.data, contains("Au tarif d'aujourd'hui"));
      expect(tarif.data, contains(formaterMontant(_usd(317))));
      expect(tarif.data, contains("Rien n'est appliqué sans votre décision"));
      expect(
        find.text(
          r.proposition(minutes: 60, montant: formaterMontant(_usd(199))),
        ),
        findsOneWidget,
      );
      expect(find.text(r.geste.fixerMontant), findsOneWidget);
      expect(find.text(r.geste.retenirDuree), findsOneWidget);
      verifierUnSeulBoutonPlein(tester, maximum: 0);
    });

    testWidgets('fixer le montant : rien n est prerempli, le montant et le '
        'motif sont exiges, puis la verite s ecrit sur la seance', (
      WidgetTester tester,
    ) async {
      final _File port = _File();
      await _monter(tester, port);
      await _ouvrir(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s1')));
      await tester.pumpAndSettle();
      final EditableText montant = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(FeuilleSeancesPaie.cleMontant),
          matching: find.byType(EditableText),
        ),
      );
      expect(montant.controller.text, isEmpty);
      verifierUnSeulBoutonPlein(tester);

      await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
      await tester.pumpAndSettle();
      expect(find.text(r.erreurMontant), findsOneWidget);
      expect(find.text(r.erreurMotif), findsOneWidget);
      expect(port.montants, isEmpty);

      await tester.enterText(
        find.descendant(
          of: find.byKey(FeuilleSeancesPaie.cleMontant),
          matching: find.byType(EditableText),
        ),
        '12,50',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(FeuilleSeancesPaie.cleMotif),
          matching: find.byType(EditableText),
        ),
        'Ancienne politique, séance tenue',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(r.confirmerMontant(montant: formaterMontant(_usd(1250)))),
        findsOneWidget,
      );
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
      await tester.pumpAndSettle();
      expect(port.montants, hasLength(1));
      expect(port.montants.single.id, 's1');
      expect(port.montants.single.mineur, 1250);
      expect(port.montants.single.motif, 'Ancienne politique, séance tenue');

      // Revenue a la liste : la verite ecrite par le serveur reste lue.
      final Text verite = tester.widget<Text>(
        find.byKey(FeuilleSeancesPaie.cleVerite('s1')),
      );
      expect(verite.data, contains(formaterMontant(_usd(1250))));
      expect(verite.data, contains('Direction Demo'));
      expect(verite.data, contains('Ancienne politique, séance tenue'));
      expect(find.byKey(FeuilleSeancesPaie.cleGeste('s1')), findsNothing);
      expect(find.byKey(FeuilleSeancesPaie.cleGeste('s5')), findsOneWidget);
    });

    testWidgets('retenir la duree proposee par le serveur', (
      WidgetTester tester,
    ) async {
      final _File port = _File();
      await _monter(tester, port);
      await _ouvrir(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s5')));
      await tester.pumpAndSettle();
      expect(find.text(r.retenirDetail(minutes: 60)), findsOneWidget);
      expect(find.text(r.confirmerDuree(minutes: 60)), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
      await tester.pumpAndSettle();
      expect(port.durees, <String>['s5']);
      final Text verite = tester.widget<Text>(
        find.byKey(FeuilleSeancesPaie.cleVerite('s5')),
      );
      expect(verite.data, contains(formaterMontant(_usd(199))));
      expect(verite.data, contains('Direction Demo'));
    });

    testWidgets('un refus du serveur se dit, la saisie reste', (
      WidgetTester tester,
    ) async {
      final _File port = _File(refus: RefusSeancePaie.dejaReglee);
      await _monter(tester, port);
      await _ouvrir(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byKey(FeuilleSeancesPaie.cleMontant),
          matching: find.byType(EditableText),
        ),
        '12',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(FeuilleSeancesPaie.cleMotif),
          matching: find.byType(EditableText),
        ),
        'Ancienne politique',
      );
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
      await tester.pumpAndSettle();
      expect(find.text(r.erreurDejaReglee), findsOneWidget);
      expect(find.text('Ancienne politique'), findsOneWidget);
    });
  });

  group('decodage', () {
    test('la file et une seance telles que le serveur les rend', () {
      final SeancesPaieADecider f = ReglagesPaieSupabase.decoderFile(
        <String, Object?>{
          'peutDecider': false,
          'seances': <Object?>[
            <String, Object?>{
              'seanceId': 's1',
              'debut': '2026-10-24T16:00:00+00:00',
              'fin': '2026-10-24T17:00:00+00:00',
              'classeId': 'c1',
              'classe': 'An-Nour',
              'public': 'enfant',
              'enseignant': <String, Object?>{'id': 'b1', 'nom': 'Demo'},
              'politique': 'v1.0.0',
              'devise': 'USD',
              'etat': 'en_file',
              'cause': 'politique_sans_taux',
              'geste': 'fixer_montant',
              'raisons': <Object?>['regle_remuneration_absente'],
              'enseignantMinutes': 50,
              'elevesPresents': 2,
              'elevesInscrits': 3,
              'fenetreMinutes': 60,
              'montantDuree': null,
              'tarifAujourdhui': <String, Object?>{
                'politique': 'v2.3.0',
                'montant': <String, Object?>{'mineur': 317, 'devise': 'USD'},
                'taux': <String, Object?>{'mineur': 190, 'devise': 'USD'},
                'presents': 2,
                'minutes': 50,
              },
              'decision': null,
              'montant': null,
              'traiteLe': null,
              'traitePar': null,
              'traiteSysteme': null,
              'traiteMotif': null,
            },
          ],
        },
      );
      expect(f.peutDecider, isFalse);
      final SeancePaie s = f.seances.single;
      expect(s.cause, CauseSeancePaie.politiqueSansTaux);
      expect(s.geste, GesteSeancePaie.fixerMontant);
      expect(s.etat, EtatSeancePaie.enFile);
      expect(s.tarifAujourdhui!.montant, _usd(317));
      expect(s.traiteSysteme, isFalse);
      expect(
        () => ReglagesPaieSupabase.decoderSeance(<String, Object?>{
          'seanceId': 's1',
          'debut': '2026-10-24T16:00:00+00:00',
          'devise': 'USD',
          'etat': 'inconnu',
        }),
        throwsFormatException,
      );
    });
  });
}
