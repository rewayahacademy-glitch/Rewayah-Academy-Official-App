// PAIE-SUITE (11/12/2026) : ce que l'enseignant voit de deux regles du
// serveur, sans rien calculer.
//  * la correction d'une seance de decembre payee sous l'ancienne regle
//    (migration 20261211260000) : l'ancien et le nouveau montant, sous la
//    seance ; le montant de la seance la compte deja ;
//  * P5 du guide (migration 20261211261000) : les gains de remplacement
//    gardes sous le montant minimum fixe par la direction, et ceux des mois
//    precedents verses ce mois-ci.
//
// Captures R3 (`CAPTURE_DIR`, sautees sinon) : francais, arabe et anglais, 390
// et 1440, donnees de demonstration.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/capacites/revenus_enseignant_supabase.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

/// Le mois de demonstration : une seance corrigee (1,99 $ -> 2,85 $), une
/// seance de remplacement, et les gains de remplacement gardes ou reportes.
RevenusEnseignant _mois({required RemplacementsVersement remplacements}) {
  final RevenusEnseignant b = DonneesFinanceDemo.revenus();
  final RevenusClasse c = b.classes.first;
  RevenusSeance seance(
    String id,
    int jour,
    int montant, {
    CorrectionPaie? correction,
    bool remplacement = false,
  }) => RevenusSeance(
    seanceId: id,
    debut: DateTime(2026, 12, jour, 18),
    classeId: c.classeId,
    classe: c.classe,
    type: c.type,
    minutes: 60,
    minutesPayees: 60,
    minutesConnectees: 60,
    montant: _usd(montant),
    enRemplacement: remplacement,
    correction: correction,
    eleves: <RevenusEleveSeance>[
      RevenusEleveSeance(
        eleveId: 'e1-$id',
        prenom: 'Lina',
        present: true,
        montant: _usd(montant),
      ),
    ],
  );
  return RevenusEnseignant(
    debut: DateTime(2026, 12),
    fin: DateTime(2026, 12, 31),
    classes: b.classes,
    total: b.total,
    totalEstime: b.totalEstime,
    versement: FenetreVersement(
      du: DateTime(2027),
      au: DateTime(2027, 1, 10),
    ),
    totalARecevoir: _usd(285),
    remplacements: remplacements,
    seances: <RevenusSeance>[
      seance(
        'c-1',
        2,
        285,
        correction: CorrectionPaie(
          ancien: _usd(199),
          nouveau: _usd(285),
          ecart: _usd(86),
        ),
      ),
      seance('c-2', 9, 190, remplacement: true),
    ],
  );
}

final RemplacementsVersement _gardes = RemplacementsVersement(
  gainsMois: _usd(190),
  reportEntrant: _usd(0),
  minimum: _usd(3000),
  verse: _usd(0),
  retenu: _usd(190),
);

final RemplacementsVersement _reportes = RemplacementsVersement(
  gainsMois: _usd(190),
  reportEntrant: _usd(2900),
  minimum: _usd(3000),
  verse: _usd(3090),
  retenu: _usd(0),
);

class _PortFige implements PortRevenusEnseignant {
  const _PortFige(this.r);

  final RevenusEnseignant r;

  @override
  Future<RevenusEnseignant> moisEnCours() async => r;

  @override
  Future<RevenusEnseignant> duMois(DateTime mois) async => r;

  @override
  Future<List<DateTime>> moisDisponibles() =>
      Future<List<DateTime>>.error(const CapaciteIndisponible('FI-BR-11'));

  @override
  Future<List<LigneReleve>> releve() =>
      Future<List<LigneReleve>>.error(const CapaciteIndisponible('FI-BR-11'));
}

Future<void> _attendre(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester,
  RevenusEnseignant r, {
  Size taille = const Size(390, 4000),
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      RevenusEnseignantPage(onRetour: () {}),
      themeMode: theme,
      surcharges: <Override>[
        sansPersonneConnectee(),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        portRevenusEnseignantProvider.overrideWithValue(_PortFige(r)),
      ],
    ),
  );
  await tester.pump();
  await _attendre(tester);
}

Future<void> _deplierClasse(WidgetTester tester, String classeId) async {
  final Finder ligne = find.byKey(ValueKey<String>('revenus-classe-$classeId'));
  await tester.scrollUntilVisible(
    ligne,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(
    find.descendant(of: ligne, matching: find.byType(Pressable)).first,
  );
  await _attendre(tester);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('PAIE-SUITE : la lecture du serveur', () {
    Map<String, Object?> base({Object? correction, Object? remplacement}) =>
        <String, Object?>{
          'debut': '2026-12-01',
          'fin': '2026-12-31',
          'devise': 'USD',
          'regle': <String, Object?>{'parElevePresent': true},
          'classes': <Object?>[],
          'total': <String, Object?>{
            'minutesAssurees': 0,
            'capacite': 0,
            'tauxHoraireMoyen': <String, Object?>{'mineur': 0, 'devise': 'USD'},
          },
          'totalEstime': <String, Object?>{'mineur': 190, 'devise': 'USD'},
          'totalARecevoir': <String, Object?>{'mineur': 0, 'devise': 'USD'},
          'remplacement': remplacement,
          'seances': <Object?>[
            <String, Object?>{
              'seanceId': 's1',
              'debut': '2026-12-01T07:00:00+00:00',
              'classeId': 'c1',
              'classe': 'An-Nour',
              'type': 'enfants',
              'enRemplacement': true,
              'minutes': 60,
              'attente': null,
              'correction': correction,
              'montant': <String, Object?>{'mineur': 190, 'devise': 'USD'},
              'eleves': <Object?>[],
            },
          ],
        };
    Map<String, Object?> m(int mineur) => <String, Object?>{
      'mineur': mineur,
      'devise': 'USD',
    };

    test('la correction et les gains de remplacement sont lus tels quels', () {
      final RevenusEnseignant r = RevenusEnseignantSupabase.decoderRevenus(
        base(
          correction: <String, Object?>{
            'motif': 'correction : guide en vigueur au 01/12/2026',
            'nature': 'ecart',
            'ancien': m(199),
            'nouveau': m(190),
            'ecart': m(-9),
          },
          remplacement: <String, Object?>{
            'gainsMois': m(190),
            'reportEntrant': m(0),
            'minimum': m(300),
            'verse': m(0),
            'retenu': m(190),
          },
        ),
      );
      final CorrectionPaie c = r.seances.single.correction!;
      expect(c.ancien, _usd(199));
      expect(c.nouveau, _usd(190));
      expect(c.ecart, _usd(-9));
      final RemplacementsVersement rv = r.remplacements!;
      expect(rv.retenu, _usd(190));
      expect(rv.minimum, _usd(300));
      expect(rv.verse, _usd(0));
    });

    test('un serveur plus ancien (ni correction ni remplacement) : rien '
        'd\'invente', () {
      final RevenusEnseignant r = RevenusEnseignantSupabase.decoderRevenus(
        base(),
      );
      expect(r.seances.single.correction, isNull);
      expect(r.remplacements, isNull);
    });
  });

  group('PAIE-SUITE : ce que voit l\'enseignant', () {
    testWidgets('la seance corrigee dit l\'ancien et le nouveau montant', (
      WidgetTester tester,
    ) async {
      final RevenusEnseignant r = _mois(remplacements: _gardes);
      await _monter(tester, r);
      await _deplierClasse(tester, r.seances.first.classeId);
      expect(
        find.text(
          t.enseignant.revenus.correctionSeance(
            ancien: formaterMontant(_usd(199)),
            nouveau: formaterMontant(_usd(285)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('revenus-correction-c-2')),
        findsNothing,
      );
    });

    testWidgets('sous le minimum : les gains de remplacement sont dits gardes, '
        'avec le minimum de la direction', (WidgetTester tester) async {
      await _monter(tester, _mois(remplacements: _gardes));
      expect(
        find.text(
          t.enseignant.revenus.remplacementsGardes(
            montant: formaterMontant(_usd(190)),
            minimum: formaterMontant(_usd(3000)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(RevenusEnseignantPage.remplacementsReportesKey),
        findsNothing,
      );
    });

    testWidgets('minimum atteint : le report des mois precedents est dit, '
        'rien n\'est garde', (WidgetTester tester) async {
      await _monter(tester, _mois(remplacements: _reportes));
      expect(
        find.text(
          t.enseignant.revenus.remplacementsReportes(
            montant: formaterMontant(_usd(2900)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(RevenusEnseignantPage.remplacementsGardesKey),
        findsNothing,
      );
    });
  });

  group('Captures PAIE-SUITE', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);

    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.ar,
      AppLocale.en,
    ]) {
      for (final (Size taille, ThemeMode theme, String suffixe) cas
          in <(Size, ThemeMode, String)>[
            (const Size(390, 844), ThemeMode.light, 'clair'),
            (const Size(1440, 900), ThemeMode.dark, 'sombre'),
          ]) {
        // « resume » : le haut de la page, les gains de remplacement gardes ;
        // « correction » : la seance corrigee, Classe depliee.
        for (final bool resume in <bool>[true, false]) {
          final String nom =
              'paie_suite_${resume ? 'remplacements' : 'correction'}_'
              '${langue.languageCode}_'
              '${cas.$1.width.toInt()}x${cas.$1.height.toInt()}_${cas.$3}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            final RevenusEnseignant r = _mois(remplacements: _gardes);
            await _monter(tester, r, taille: cas.$1, theme: cas.$2);
            if (resume) {
              final BuildContext phrase = tester.element(
                find.byKey(RevenusEnseignantPage.remplacementsGardesKey),
              );
              await tester.runAsync(
                () => Scrollable.ensureVisible(phrase, alignment: 0.3),
              );
            } else {
              await _deplierClasse(tester, r.seances.first.classeId);
              final BuildContext seance = tester.element(
                find.byKey(const ValueKey<String>('revenus-correction-c-1')),
              );
              await tester.runAsync(
                () => Scrollable.ensureVisible(seance, alignment: 0.5),
              );
            }
            await _attendre(tester);
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturerVue(tester, nom)}');
          });
        }
      }
    }
  });
}
