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
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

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
    politique: 'v2.2.0',
    montant: _usd(332),
    taux: _usd(199),
    presents: 2,
    minutes: 50,
  ),
  montantMax: _usd(10000),
);

/// Une seance deja payee (250) dont une ligne de la file est restee
/// ouverte : le serveur la dit « payee » et propose de la relire.
SeancePaie _payeeOuverte() => SeancePaie(
  seanceId: 's2',
  debut: DateTime.utc(2026, 10, 25, 16),
  etat: EtatSeancePaie.payee,
  devise: 'USD',
  classe: 'Al-Huda',
  enseignant: 'Enseignante Demo',
  cause: CauseSeancePaie.dejaPayee,
  geste: GesteSeancePaie.reprendre,
  decision: DecisionSeancePaie(
    montant: _usd(250),
    motif: 'Ancienne politique',
    par: 'Direction Demo',
    le: DateTime.utc(2026, 12, 18, 8),
  ),
  montant: _usd(250),
  payeeLe: DateTime.utc(2026, 12, 18, 8),
  montantMax: _usd(10000),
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

/// H16-CAISSE (18/12/2026) : une seance dont la paie est due mais que
/// l'argent ne couvre pas ; rien n'est verse.
SeancePaie _fonds({int manque = 80, DecisionSeancePaie? decision}) =>
    SeancePaie(
      seanceId: 's7',
      debut: DateTime.utc(2026, 12, 16, 16),
      etat: EtatSeancePaie.enFile,
      devise: 'USD',
      classe: 'An-Nour',
      enseignant: 'Enseignante Demo',
      cause: CauseSeancePaie.fondsInsuffisants,
      geste: GesteSeancePaie.reprendre,
      decision: decision,
      montantMax: _usd(10000),
      fonds: FondsSeancePaie(
        du: _usd(190),
        manque: _usd(manque),
        depuis: DateTime.utc(2026, 12, 16, 17),
        constateLe: DateTime.utc(2026, 12, 18, 9),
      ),
    );

/// La meme seance, payee apres l'arrivee de l'argent.
SeancePaie _fondsPayee(SeancePaie s) => SeancePaie(
  seanceId: s.seanceId,
  debut: s.debut,
  etat: EtatSeancePaie.payee,
  devise: s.devise,
  classe: s.classe,
  enseignant: s.enseignant,
  montant: _usd(190),
  payeeLe: DateTime.utc(2026, 12, 18, 9, 30),
  traiteLe: DateTime.utc(2026, 12, 18, 9, 30),
  traitePar: 'Direction Demo',
);

class _File implements PortReglagesPaie {
  _File({
    this.peutDecider = true,
    List<SeancePaie>? seances,
    this.indisponible = false,
    this.refus,
    this.apresReprise,
  }) : seances = seances ?? <SeancePaie>[_octobre(), _duree()];

  /// H16-CAISSE : ce que le serveur rend apres « Reessayer la paie ».
  final SeancePaie Function(SeancePaie)? apresReprise;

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
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  }) => throw UnimplementedError();

  final List<String> reprises = <String>[];

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) async {
    reprises.add(seanceId);
    final SeancePaie s = seances.firstWhere(
      (SeancePaie x) => x.seanceId == seanceId,
    );
    if (apresReprise case final SeancePaie Function(SeancePaie) f) {
      final SeancePaie ecrite = f(s);
      seances
        ..remove(s)
        ..add(ecrite);
      return ecrite;
    }
    if (s.cause != CauseSeancePaie.dejaPayee) return s;
    // Le serveur ferme la ligne restee ouverte sans rien decider.
    seances.remove(s);
    return SeancePaie(
      seanceId: s.seanceId,
      debut: s.debut,
      etat: EtatSeancePaie.payee,
      devise: s.devise,
      classe: s.classe,
      enseignant: s.enseignant,
      decision: s.decision,
      montant: s.montant,
      payeeLe: s.payeeLe,
      traiteLe: DateTime.utc(2026, 12, 18, 9, 30),
      traitePar: 'Direction Demo',
      traiteMotif: 'Déjà payée le 18/12/2026 : aucune décision écrite.',
      dejaPayee: true,
    );
  }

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
      expect(tarif.data, contains("Au tarif de paie en vigueur aujourd'hui"));
      // La politique employee est nommee (Q13, 18/12/2026).
      expect(tarif.data, contains('v2.2.0'));
      expect(tarif.data, contains(formaterMontant(_usd(332))));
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

  group('plafond du montant tape (correctif du 18/12/2026)', () {
    Future<void> saisir(WidgetTester tester, String montant) async {
      await tester.enterText(
        find.descendant(
          of: find.byKey(FeuilleSeancesPaie.cleMontant),
          matching: find.byType(EditableText),
        ),
        montant,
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
    }

    testWidgets('l aide dit le plafond ; au-dessus, rien ne part et la '
        'phrase dit le plafond', (WidgetTester tester) async {
      final _File port = _File();
      await _monter(tester, port);
      await _ouvrir(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s1')));
      await tester.pumpAndSettle();
      final String max = formaterMontant(_usd(10000));
      expect(find.text(r.montantAidePlafond(max: max)), findsOneWidget);
      await saisir(tester, '100,01');
      expect(find.text(r.erreurPlafond(max: max)), findsOneWidget);
      expect(port.montants, isEmpty);
      // Au plafond exactement : la decision part.
      await saisir(tester, '100');
      expect(port.montants.single.mineur, 10000);
    });

    testWidgets('le refus du serveur pour le plafond, et pour un plafond '
        'absent, se disent', (WidgetTester tester) async {
      await _monter(tester, _File(refus: RefusSeancePaie.plafond));
      await _ouvrir(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s1')));
      await tester.pumpAndSettle();
      await saisir(tester, '12');
      expect(
        find.text(r.erreurPlafond(max: formaterMontant(_usd(10000)))),
        findsOneWidget,
      );
    });

    testWidgets('un plafond absent : la phrase dit quoi regler', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _File(refus: RefusSeancePaie.plafondAbsent));
      await _ouvrir(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s1')));
      await tester.pumpAndSettle();
      await saisir(tester, '12');
      expect(find.text(r.erreurPlafondAbsent), findsOneWidget);
      expect(find.text('Ancienne politique'), findsOneWidget);
    });

    test('le serveur : plafond et plafond absent avant « montant »', () async {
      Future<RefusSeancePaie?> refus(String message) async {
        final ReglagesPaieSupabase a = ReglagesPaieSupabase.avecAppel(
          (String f, Map<String, dynamic>? p) async =>
              throw PostgrestException(message: message, code: '22023'),
        );
        try {
          await a.fixerMontantSeance(
            seanceId: 's1',
            montantMineur: 1,
            motif: 'motif',
          );
        } on SeancePaieRefusee catch (e) {
          return e.raison;
        }
        return null;
      }

      expect(
        await refus(
          "montant_au_dessus_du_plafond : 10001 depasse le plafond d'une "
          "seance, 10000 (unite mineure) ; aucun montant n'est ecrit",
        ),
        RefusSeancePaie.plafond,
      );
      expect(
        await refus(
          "plafond_absent : le plafond d'une seance est absent ; aucun "
          "montant n'est ecrit",
        ),
        RefusSeancePaie.plafondAbsent,
      );
      expect(await refus('montant_invalide'), RefusSeancePaie.montant);
      expect(
        await refus('seance_deja_payee : la paie est deja ecrite'),
        RefusSeancePaie.dejaReglee,
      );
    });
  });

  group(
    'seance deja payee, ligne restee ouverte (correctif du 18/12/2026)',
    () {
      testWidgets('elle dit « payee » et propose de la relire ; la relire '
          'ferme la ligne sans rien decider, et le dit', (
        WidgetTester tester,
      ) async {
        final _File port = _File(seances: <SeancePaie>[_payeeOuverte()]);
        await _monter(tester, port);
        await _ouvrir(tester);
        final Text avant = tester.widget<Text>(
          find.byKey(FeuilleSeancesPaie.cleVerite('s2')),
        );
        expect(avant.data, startsWith('Payée '));
        expect(avant.data, contains(formaterMontant(_usd(250))));
        expect(find.text(causeSeancePaie(_payeeOuverte())), findsOneWidget);
        expect(find.text(r.geste.relireDejaPayee), findsOneWidget);
        // Aucun champ de montant : une seance payee ne se decide plus.
        await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s2')));
        await tester.pumpAndSettle();
        expect(find.byKey(FeuilleSeancesPaie.cleMontant), findsNothing);
        expect(find.text(r.reprendreDejaPayee), findsOneWidget);
        expect(find.text(r.confirmerDejaPayee), findsOneWidget);
        verifierUnSeulBoutonPlein(tester);
        await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
        await tester.pumpAndSettle();
        expect(port.reprises, <String>['s2']);
        expect(port.montants, isEmpty);
        final Text apres = tester.widget<Text>(
          find.byKey(FeuilleSeancesPaie.cleVerite('s2')),
        );
        expect(apres.data, startsWith('Déjà payée '));
        expect(apres.data, contains(formaterMontant(_usd(250))));
        expect(find.byKey(FeuilleSeancesPaie.cleGeste('s2')), findsNothing);
      });
    },
  );

  group('H16-CAISSE : la paie attend l argent (18/12/2026)', () {
    testWidgets('la seance dit qui, combien est du, combien manque, depuis '
        'quand ; le verbe est « Reessayer la paie »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _File(seances: <SeancePaie>[_fonds()]));
      await _ouvrir(tester);
      final String cause = causeSeancePaie(_fonds());
      expect(find.text(cause), findsOneWidget);
      expect(cause, contains('Enseignante Demo'));
      expect(cause, contains(formaterMontant(_usd(190))));
      expect(cause, contains(formaterMontant(_usd(80))));
      expect(cause, contains("Rien n'est versé"));
      expect(cause, contains(quandSeancePaie(DateTime.utc(2026, 12, 16, 17))));
      expect(find.text(r.geste.reessayerFonds), findsOneWidget);
      // Jamais « payee » : aucune verite tant que l'argent manque.
      expect(find.byKey(FeuilleSeancesPaie.cleVerite('s7')), findsNothing);
      verifierUnSeulBoutonPlein(tester, maximum: 0);
    });

    testWidgets('reessayer quand l argent manque toujours : aucune coche de '
        'reussite, le bouton revient pret et l issue dit ce qui manque', (
      WidgetTester tester,
    ) async {
      final _File port = _File(
        seances: <SeancePaie>[_fonds()],
        apresReprise: (SeancePaie s) => _fonds(manque: 30),
      );
      await _monter(tester, port);
      await _ouvrir(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s7')));
      await tester.pumpAndSettle();
      expect(
        find.text(r.reessayerFondsDetail(du: formaterMontant(_usd(190)))),
        findsOneWidget,
      );
      expect(find.text(r.confirmerReessayer), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
      await tester.pumpAndSettle();
      expect(port.reprises, <String>['s7']);
      final Text issue = tester.widget<Text>(
        find.byKey(FeuilleSeancesPaie.cleIssue),
      );
      expect(
        issue.data,
        r.verite.fondsManqueEncore(manque: formaterMontant(_usd(30))),
      );
      // Le bouton est toujours la, pret, avec son verbe.
      expect(find.byKey(FeuilleSeancesPaie.cleConfirmer), findsOneWidget);
      expect(find.text(r.confirmerReessayer), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('reessayer quand l argent est arrive : la paie s ecrit et '
        'la verite « Payee » reste sur la seance', (WidgetTester tester) async {
      final _File port = _File(
        seances: <SeancePaie>[_fonds()],
        apresReprise: _fondsPayee,
      );
      await _monter(tester, port);
      await _ouvrir(tester);
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s7')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
      await tester.pumpAndSettle();
      expect(find.byKey(FeuilleSeancesPaie.cleIssue), findsNothing);
      final Text verite = tester.widget<Text>(
        find.byKey(FeuilleSeancesPaie.cleVerite('s7')),
      );
      expect(verite.data, startsWith('Payée '));
      expect(verite.data, contains(formaterMontant(_usd(190))));
      expect(find.byKey(FeuilleSeancesPaie.cleGeste('s7')), findsNothing);
    });

    test('une decision ecrite que l argent ne couvre pas : « pas encore '
        'verse », jamais « payee »', () {
      final SeancePaie s = _fonds(
        decision: DecisionSeancePaie(
          montant: _usd(150),
          motif: 'Ancienne politique',
          par: 'Direction Demo',
          le: DateTime.utc(2026, 12, 18, 8),
        ),
      );
      final String? verite = veriteSeancePaie(s);
      expect(verite, isNotNull);
      expect(verite, contains(formaterMontant(_usd(150))));
      expect(verite, contains('pas encore versé'));
      expect(verite, isNot(contains('Payée')));
      expect(fondsManqueEncore(s), contains(formaterMontant(_usd(80))));
      expect(fondsManqueEncore(_octobre()), isNull);
    });

    test('decodage : la cause et le constat du serveur', () {
      final SeancePaie s = ReglagesPaieSupabase.decoderSeance(<String, Object?>{
        'seanceId': 's7',
        'debut': '2026-12-16T16:00:00+00:00',
        'devise': 'USD',
        'etat': 'en_file',
        'cause': 'fonds_insuffisants',
        'geste': 'reprendre',
        'fonds': <String, Object?>{
          'du': <String, Object?>{'mineur': 190, 'devise': 'USD'},
          'manque': <String, Object?>{'mineur': 80, 'devise': 'USD'},
          'depuis': '2026-12-16T17:00:00+00:00',
          'constateLe': '2026-12-18T09:00:00+00:00',
        },
      });
      expect(s.cause, CauseSeancePaie.fondsInsuffisants);
      expect(s.fonds!.du, _usd(190));
      expect(s.fonds!.manque, _usd(80));
      expect(s.fonds!.depuis.toUtc(), DateTime.utc(2026, 12, 16, 17));
      expect(s.fonds!.constateLe!.toUtc(), DateTime.utc(2026, 12, 18, 9));
      // Un serveur d'avant le lot : aucun constat.
      final SeancePaie avant = ReglagesPaieSupabase.decoderSeance(
        <String, Object?>{
          'seanceId': 's1',
          'debut': '2026-10-24T16:00:00+00:00',
          'devise': 'USD',
          'etat': 'en_file',
        },
      );
      expect(avant.fonds, isNull);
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
                'politique': 'v2.2.0',
                'montant': <String, Object?>{'mineur': 332, 'devise': 'USD'},
                'taux': <String, Object?>{'mineur': 199, 'devise': 'USD'},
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
      expect(s.tarifAujourdhui!.montant, _usd(332));
      expect(s.traiteSysteme, isFalse);
      // Sans les cles du correctif : aucun plafond, ni date de paie.
      expect(s.montantMax, isNull);
      expect(s.payeeLe, isNull);
      expect(s.dejaPayee, isFalse);
      final SeancePaie payee = ReglagesPaieSupabase.decoderSeance(
        <String, Object?>{
          'seanceId': 's2',
          'debut': '2026-10-25T16:00:00+00:00',
          'devise': 'USD',
          'etat': 'payee',
          'cause': 'deja_payee',
          'geste': 'reprendre',
          'montant': <String, Object?>{'mineur': 250, 'devise': 'USD'},
          'payeeLe': '2026-12-18T08:00:00+00:00',
          'montantMax': <String, Object?>{'mineur': 10000, 'devise': 'USD'},
          'dejaPayee': true,
        },
      );
      expect(payee.cause, CauseSeancePaie.dejaPayee);
      expect(payee.geste, GesteSeancePaie.reprendre);
      expect(payee.montantMax, _usd(10000));
      expect(payee.payeeLe!.toUtc(), DateTime.utc(2026, 12, 18, 8));
      expect(payee.dejaPayee, isTrue);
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
