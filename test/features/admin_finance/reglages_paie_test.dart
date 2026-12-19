// REGLAGES-PAIE (11/12/2026) : la direction fixe le minimum de versement des
// remplacements (P5 du guide) depuis la paie des enseignants ; le detail de la
// paie d'un enseignant montre sa part des remplacements et la correction de
// paie de decembre (PAIE-SUITE).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/obligations_payables_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_obligations_payables.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_paie.dart';
import 'package:rewayah_academy/core/capacites/reglages_paie_supabase.dart';
import 'package:rewayah_academy/core/comptable/modeles_comptable.dart';
import 'package:rewayah_academy/core/comptable/statuts_comptable.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/choix_nombre.dart';
import 'package:rewayah_academy/core/widgets/selecteur_mois.dart';
import 'package:rewayah_academy/features/admin_finance/reglages_paie.dart';
import 'package:rewayah_academy/features/comptable/paiements/detail_paiement_page.dart';
import 'package:rewayah_academy/features/comptable/paiements/ligne_obligation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../comptable/paiements/support_paiements.dart';

Map<String, Object?> _m(int mineur) => <String, Object?>{
  'mineur': mineur,
  'devise': 'USD',
};

class _Port implements PortReglagesPaie {
  _Port({this.indisponible = false, this.refus});

  final bool indisponible;
  final RefusReglagePaie? refus;
  final List<({int mineur, DateTime mois})> gestes =
      <({int mineur, DateTime mois})>[];
  int lectures = 0;

  @override
  Future<ReglagesPaie> lire() async {
    lectures++;
    if (indisponible) throw const CapaciteIndisponible('REGLAGES-PAIE');
    return ReglagesPaie(
      moisCourant: DateTime(2026, 12),
      devise: 'USD',
      minimumEnVigueur: const Montant(2000, 'USD'),
      minimumDepuis: DateTime(2026, 12),
      minimumsAVenir: <MinimumAVenir>[
        MinimumAVenir(
          moisEffet: DateTime(2027, 2),
          montant: const Montant(3000, 'USD'),
        ),
      ],
    );
  }

  @override
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  }) async {
    final RefusReglagePaie? r = refus;
    if (r != null) throw ReglagePaieRefuse(r);
    gestes.add((mineur: montantMineur, mois: mois));
  }

  ReglagesPointSeance point = const ReglagesPointSeance(
    modifiableHeures: 24,
    aSuiviParSemaine: 1,
    tientLieuDeCahier: true,
  );
  final List<ReglagesPointSeance> gestesPoint = <ReglagesPointSeance>[];

  @override
  Future<ReglagesPointSeance> lirePointSeance() async {
    if (indisponible) throw const CapaciteIndisponible('REGLAGES-PAIE');
    return point;
  }

  @override
  Future<ReglagesPointSeance> fixerPointSeance(ReglagesPointSeance r) async {
    final RefusReglagePaie? refuse = refus;
    if (refuse != null) throw ReglagePaieRefuse(refuse);
    gestesPoint.add(r);
    point = r;
    return r;
  }

  // H1-SUITE : la file des seances a decider n'est pas l'objet de ce test.
  @override
  Future<SeancesPaieADecider> seancesADecider() =>
      Future<SeancesPaieADecider>.error(const CapaciteIndisponible('H1-SUITE'));

  @override
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  }) => Future<SeancePaie>.error(const CapaciteIndisponible('H1-SUITE'));

  @override
  Future<SeancePaie> retenirDureeSeance(String seanceId) =>
      Future<SeancePaie>.error(const CapaciteIndisponible('H1-SUITE'));

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) =>
      Future<SeancePaie>.error(const CapaciteIndisponible('H1-SUITE'));

  @override
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  }) => Future<SommeARemettre>.error(const CapaciteIndisponible('H1-SUITE'));
}

Future<void> _monterBloc(WidgetTester tester, _Port port) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const Scaffold(
        body: Padding(padding: EdgeInsets.all(16), child: BlocReglagesPaie()),
      ),
      surcharges: <Override>[
        portReglagesPaieProvider.overrideWithValue(port),
        ...surchargesCommunes(montantsAffiches: true),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

class _Obligations implements PortObligationsPayables {
  _Obligations(this.o);

  final ObligationPayable o;

  @override
  Future<List<ObligationPayable>> liste(FiltreObligations filtre) async =>
      <ObligationPayable>[o];

  @override
  Future<ObligationPayable> detail(String obligationId) async => o;

  @override
  Future<SignalementEcart> signalerEcart({
    required String obligationId,
    required String ligneId,
    required String motif,
    required String cleIdempotence,
  }) => throw UnimplementedError();

  @override
  Future<List<EntreeJournal>> journal(String obligationId) async =>
      const <EntreeJournal>[];
}

final Map<String, Object?> _detail = <String, Object?>{
  'debut': '2026-12-01',
  'fin': '2026-12-31',
  'devise': 'USD',
  'enseignant': <String, Object?>{
    'enseignantId': 'b1',
    'prenom': 'Enseignante',
    'nom': 'Demo',
  },
  'seances': <Object?>[
    <String, Object?>{
      'seanceId': 's1',
      'classeId': 'c1',
      'classe': 'An-Nour',
      'debut': '2026-12-02T07:00:00+00:00',
      'minutes': 60,
      'elevesPresents': 2,
      'elevesInscrits': 3,
      'montant': _m(468),
      'enAttente': false,
      'correction': <String, Object?>{
        'motif': 'correction : guide en vigueur au 01/12/2026',
        'nature': 'ecart',
        'politiqueAncienne': 'v2.2.0',
        'politiqueNouvelle': 'v2.3.0',
        'ancien': _m(398),
        'nouveau': _m(468),
        'ecart': _m(70),
        'ecritLe': '2026-12-11T10:00:00+00:00',
      },
    },
  ],
  'remplacement': <String, Object?>{
    'gainsMois': _m(190),
    'reportEntrant': _m(0),
    'minimum': _m(300),
    'verse': _m(0),
    'retenu': _m(190),
  },
  'total': _m(278),
};

void main() {
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('decodage', () {
    test('reglages : en vigueur, depuis, a venir', () {
      final ReglagesPaie r = ReglagesPaieSupabase.decoder(<String, Object?>{
        'moisCourant': '2026-12-01',
        'devise': 'USD',
        'minimumRemplacement': <String, Object?>{
          'enVigueur': _m(0),
          'depuis': null,
          'aVenir': <Object?>[
            <String, Object?>{'moisEffet': '2027-01-01', 'montant': _m(500)},
          ],
        },
      });
      expect(r.moisCourant, DateTime(2026, 12));
      expect(r.minimumEnVigueur.mineur, 0);
      expect(r.minimumDepuis, isNull);
      expect(r.minimumsAVenir.single.moisEffet, DateTime(2027));
      expect(r.minimumsAVenir.single.montant.mineur, 500);
    });

    test('un refus du serveur n est jamais une coupure', () async {
      final ReglagesPaieSupabase a = ReglagesPaieSupabase.avecAppel((
        String f,
        Map<String, dynamic>? p,
      ) async {
        expect(f, 'fixer_minimum_remplacement');
        expect(p, <String, dynamic>{
          'p_montant_minor': 300,
          'p_mois': '2026-11-01',
        });
        throw const PostgrestException(message: 'passe', code: '22023');
      });
      await expectLater(
        a.fixerMinimumRemplacement(
          montantMineur: 300,
          mois: DateTime(2026, 11),
        ),
        throwsA(
          isA<ReglagePaieRefuse>().having(
            (ReglagePaieRefuse e) => e.raison,
            'raison',
            RefusReglagePaie.valeur,
          ),
        ),
      );
    });

    test('saisie du minimum : 0 permis, bornes du serveur', () {
      expect(minimumDepuisSaisie('0', 'USD'), 0);
      expect(minimumDepuisSaisie('0,00', 'USD'), 0);
      expect(minimumDepuisSaisie('12,50', 'USD'), 1250);
      expect(minimumDepuisSaisie('100000', 'USD'), 10000000);
      expect(minimumDepuisSaisie('100000,01', 'USD'), isNull);
      expect(minimumDepuisSaisie('-1', 'USD'), isNull);
      expect(minimumDepuisSaisie('', 'USD'), isNull);
    });

    test('detail : correction de seance et part des remplacements', () {
      final ObligationPayable o = ObligationsPayablesSupabase.decoderDetail(
        _detail,
      );
      final CorrectionPaie c = o.lignes.single.correction!;
      expect(c.ancien.mineur, 398);
      expect(c.nouveau.mineur, 468);
      expect(c.ecart.mineur, 70);
      expect(o.remplacement!.retenu.mineur, 190);
      expect(resumeRemplacement(o), t.comptable.paiements.remplacementRetenu);
    });

    test('releve : sans remplacement, rien a dire', () {
      final List<ObligationPayable> l =
          ObligationsPayablesSupabase.decoderReleve(<String, Object?>{
            'debut': '2026-12-01',
            'fin': '2026-12-31',
            'devise': 'USD',
            'enseignants': <Object?>[
              <String, Object?>{
                'enseignantId': 'b1',
                'seancesTenues': 1,
                'seancesEnAttente': 0,
                'montant': _m(380),
                'classes': <Object?>['An-Nour'],
                'remplacement': <String, Object?>{
                  'gainsMois': _m(190),
                  'reportEntrant': _m(190),
                  'minimum': _m(300),
                  'verse': _m(380),
                  'retenu': _m(0),
                },
              },
            ],
            'total': _m(380),
          });
      expect(
        resumeRemplacement(l.single),
        t.comptable.paiements.remplacementVerse,
      );
    });
  });

  testWidgets('le bloc dit le minimum en vigueur et celui a venir', (
    WidgetTester tester,
  ) async {
    await _monterBloc(tester, _Port());
    final r = t.admin.finance.reglagesPaie;
    expect(find.text(r.titre), findsOneWidget);
    expect(
      find.text(
        r.enVigueur(
          montant: formaterMontant(const Montant(2000, 'USD')),
          mois: SelecteurMois.enMots(DateTime(2026, 12)),
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        r.aVenir(
          montant: formaterMontant(const Montant(3000, 'USD')),
          mois: SelecteurMois.enMots(DateTime(2027, 2)),
        ),
      ),
      findsOneWidget,
    );
    expect(find.byKey(BlocReglagesPaie.cleChanger), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('point de fin de seance : decodage et parametres', () async {
    final ReglagesPaieSupabase a = ReglagesPaieSupabase.avecAppel((
      String f,
      Map<String, dynamic>? p,
    ) async {
      if (f == 'fixer_reglages_point_seance') {
        expect(p, <String, dynamic>{
          'p_modifiable_heures': 48,
          'p_a_suivi_par_semaine': 0,
          'p_tient_lieu_de_cahier': false,
        });
      }
      return <String, Object?>{
        'modifiableHeures': 48,
        'aSuiviParSemaine': 0,
        'tientLieuDeCahier': false,
      };
    });
    final ReglagesPointSeance r = await a.fixerPointSeance(
      const ReglagesPointSeance(
        modifiableHeures: 48,
        aSuiviParSemaine: 0,
        tientLieuDeCahier: false,
      ),
    );
    expect(r.modifiableHeures, 48);
    expect(r.tientLieuDeCahier, isFalse);
    expect((await a.lirePointSeance()).aSuiviParSemaine, 0);
  });

  testWidgets('point de fin de seance : le bloc le dit, la feuille l ecrit', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port();
    await _monterBloc(tester, port);
    final p = t.admin.finance.reglagesPaie.point;
    expect(find.text(p.titre), findsOneWidget);
    expect(find.text(p.resume(heures: 24, n: 1)), findsOneWidget);
    expect(find.text(p.cahierOui), findsOneWidget);
    await tester.tap(find.byKey(BlocReglagesPaie.cleChangerPoint));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(FeuillePointSeance.cleHeures),
        matching: find.byKey(ChoixNombre.clePlus),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(FeuillePointSeance.cleCahier));
    await tester.pumpAndSettle();
    final Finder bouton = find.byKey(FeuillePointSeance.cleConfirmer);
    await tester.ensureVisible(bouton);
    await tester.pumpAndSettle();
    verifierUnSeulBoutonPlein(tester);
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(port.gestesPoint, hasLength(1));
    expect(port.gestesPoint.single.modifiableHeures, 25);
    expect(port.gestesPoint.single.aSuiviParSemaine, 1);
    expect(port.gestesPoint.single.tientLieuDeCahier, isFalse);
    expect(find.byKey(FeuillePointSeance.cleConfirmer), findsNothing);
    expect(find.text(p.cahierNon), findsOneWidget);
  });

  testWidgets('sans serveur, aucun bloc', (WidgetTester tester) async {
    await _monterBloc(tester, _Port(indisponible: true));
    expect(find.text(t.admin.finance.reglagesPaie.titre), findsNothing);
  });

  testWidgets('fixer le minimum : un geste, mois en cours, puis relecture', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port();
    await _monterBloc(tester, port);
    final int avant = port.lectures;
    await tester.tap(find.byKey(BlocReglagesPaie.cleChanger));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(FeuilleMinimumRemplacement.cleMontant),
        matching: find.byType(EditableText),
      ),
      '25',
    );
    await tester.pumpAndSettle();
    final Finder bouton = find.byKey(FeuilleMinimumRemplacement.cleConfirmer);
    await tester.ensureVisible(bouton);
    await tester.pumpAndSettle();
    expect(
      find.text(
        t.admin.finance.reglagesPaie.confirmer(
          montant: formaterMontant(const Montant(2500, 'USD')),
          mois: SelecteurMois.enMots(DateTime(2026, 12)),
        ),
      ),
      findsOneWidget,
    );
    verifierUnSeulBoutonPlein(tester);
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(port.gestes, hasLength(1));
    expect(port.gestes.single.mineur, 2500);
    expect(port.gestes.single.mois, DateTime(2026, 12));
    expect(find.byKey(FeuilleMinimumRemplacement.cleConfirmer), findsNothing);
    expect(port.lectures, greaterThan(avant));
  });

  testWidgets('un refus du serveur se dit, la saisie reste', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port(refus: RefusReglagePaie.valeur);
    await _monterBloc(tester, port);
    await tester.tap(find.byKey(BlocReglagesPaie.cleChanger));
    await tester.pumpAndSettle();
    final Finder bouton = find.byKey(FeuilleMinimumRemplacement.cleConfirmer);
    await tester.ensureVisible(bouton);
    await tester.pumpAndSettle();
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(
      find.text(t.admin.finance.reglagesPaie.erreurValeur),
      findsOneWidget,
    );
    expect(find.byKey(FeuilleMinimumRemplacement.cleConfirmer), findsOneWidget);
  });

  testWidgets('le detail montre la correction et la part des remplacements', (
    WidgetTester tester,
  ) async {
    final ObligationPayable o = ObligationsPayablesSupabase.decoderDetail(
      _detail,
    );
    await monterPaiements(
      tester,
      DetailPaiementPage(obligationId: o.id),
      taille: const Size(1440, 2400),
      surcharges: <Override>[
        portObligationsPayablesProvider.overrideWithValue(_Obligations(o)),
        ...surchargesCommunes(montantsAffiches: true),
      ],
    );
    final d = t.comptable.paiements.detail;
    expect(find.text(d.remplacementTitre), findsOneWidget);
    expect(find.text(d.remplacementRetenu), findsOneWidget);
    expect(
      find.textContaining('${d.correction} · Correction : guide'),
      findsOneWidget,
    );
    expect(find.text(d.correctionAvant), findsOneWidget);
    expect(o.etat, EtatPaiementSortant.calcule);
    expect(tester.takeException(), isNull);
  });
}
