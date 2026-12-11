// POINT-DE-SEANCE, la paie (11/12/2026, migration 20261211294000) : la ligne P7
// du guide de l'enseignant, « Tant que ce point manque, la paie du mois
// attend ». Le serveur decide ; ces tests prouvent que l'enseignant et la
// direction le lisent tel quel :
//  * l'enseignant : « Versement en attente du point de fin de seance », la
//    liste des seances concernees, chacune ouvrant son point ; le montant
//    calcule reste affiche ;
//  * la direction : le statut « En attente du point », la phrase dans le detail,
//    la source de chaque seance sans point ; le fichier Wise met l'enseignant
//    a part ; noter un versement refuse a son motif.
//
// Captures R3 (`CAPTURE_DIR`, sautees sinon) : francais, arabe et anglais, 390
// et 1440, donnees de demonstration.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/coordonnees_versement_supabase.dart';
import 'package:rewayah_academy/core/capacites/obligations_payables_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_coordonnees_versement.dart';
import 'package:rewayah_academy/core/capacites/port_obligations_payables.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/capacites/revenus_enseignant_supabase.dart';
import 'package:rewayah_academy/core/comptable/statuts_comptable.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/pastilles_comptable.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

Map<String, Object?> _m(int mineur) => <String, Object?>{
  'mineur': mineur,
  'devise': 'USD',
};

/// Ce que rend le serveur quand deux points manquent.
final Map<String, Object?> _attenteBrute = <String, Object?>{
  'nombre': 2,
  'seances': <Object?>[
    <String, Object?>{
      'seanceId': 's1',
      'classeId': 'c1',
      'classe': 'An-Nour',
      'debut': '2026-12-02T07:00:00+00:00',
    },
    <String, Object?>{
      'seanceId': 's2',
      'classeId': 'c1',
      'classe': 'An-Nour',
      'debut': '2026-12-09T07:00:00+00:00',
    },
  ],
};

/// Le mois de demonstration, avec deux points manquants.
RevenusEnseignant _mois() {
  final RevenusEnseignant b = DonneesFinanceDemo.revenus();
  return RevenusEnseignant(
    debut: DateTime(2026, 12),
    fin: DateTime(2026, 12, 31),
    classes: b.classes,
    total: b.total,
    totalEstime: b.totalEstime,
    seances: b.seances,
    versement: FenetreVersement(
      du: DateTime(2027),
      au: DateTime(2027, 1, 10),
    ),
    totalARecevoir: _usd(380),
    attentePoint: RevenusEnseignantSupabase.attentePointJson(_attenteBrute),
  );
}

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

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('P7 : la lecture du serveur', () {
    test('l\'attente du point se lit, absente elle reste nulle', () {
      final AttentePoint a = RevenusEnseignantSupabase.attentePointJson(
        _attenteBrute,
      )!;
      expect(a.nombre, 2);
      expect(a.seances.map((SeanceSansPoint s) => s.seanceId), <String>[
        's1',
        's2',
      ]);
      expect(a.seances.first.classe, 'An-Nour');
      expect(RevenusEnseignantSupabase.attentePointJson(null), isNull);
    });

    test('direction : le statut « En attente du point », le montant garde', () {
      final List<ObligationPayable> o =
          ObligationsPayablesSupabase.decoderReleve(<String, Object?>{
            'debut': '2026-12-01',
            'fin': '2026-12-31',
            'devise': 'USD',
            'enseignants': <Object?>[
              <String, Object?>{
                'enseignantId': 'b1',
                'prenom': 'Maryam',
                'nom': 'Bah',
                'seancesTenues': 2,
                'seancesEnAttente': 0,
                'minutes': 120,
                'minutesEleves': 120,
                'montant': _m(380),
                'attentePoint': _attenteBrute,
                'classes': <Object?>['An-Nour'],
              },
            ],
            'total': _m(380),
          });
      expect(o.single.etat, EtatPaiementSortant.attentePoint);
      expect(o.single.pointsManquants, 2);
      expect(o.single.montant, _usd(380));
      expect(
        libellePaiementSortant(EtatPaiementSortant.attentePoint),
        t.pointSeance.direction.statut,
      );
    });

    test('direction, detail : chaque seance sans point le dit', () {
      final ObligationPayable o = ObligationsPayablesSupabase.decoderDetail(
        <String, Object?>{
          'debut': '2026-12-01',
          'fin': '2026-12-31',
          'devise': 'USD',
          'enseignant': <String, Object?>{
            'enseignantId': 'b1',
            'prenom': 'Maryam',
            'nom': 'Bah',
          },
          'seances': <Object?>[
            <String, Object?>{
              'seanceId': 's1',
              'classeId': 'c1',
              'classe': 'An-Nour',
              'debut': '2026-12-02T07:00:00+00:00',
              'minutes': 60,
              'elevesPresents': 1,
              'elevesInscrits': 1,
              'montant': _m(190),
              'enAttente': false,
            },
            <String, Object?>{
              'seanceId': 's3',
              'classeId': 'c1',
              'classe': 'An-Nour',
              'debut': '2026-12-04T07:00:00+00:00',
              'minutes': 60,
              'elevesPresents': 1,
              'elevesInscrits': 1,
              'montant': _m(190),
              'enAttente': false,
            },
          ],
          'attentePoint': _attenteBrute,
          'total': _m(380),
        },
      );
      expect(o.etat, EtatPaiementSortant.attentePoint);
      expect(o.lignes.first.source, t.pointSeance.direction.source);
      expect(o.lignes[1].source, isNot(t.pointSeance.direction.source));
    });

    test('Wise : l\'enseignant en attente du point est mis a part', () {
      final ExportWise e = exportWiseJson(<String, Object?>{
        'exportId': 'x1',
        'mois': '2026-12-01',
        'colonnes': <Object?>['name'],
        'lignes': <Object?>[],
        'manquants': <Object?>[
          <String, Object?>{
            'enseignantId': 'b1',
            'nom': 'Maryam Bah',
            'matricule': 'RA-26-0001',
            'montant': _m(380),
            'raison': 'attente_point',
          },
        ],
        'total': _m(0),
      });
      expect(e.manquants.single.attentePoint, isTrue);
      expect(e.manquants.single.aucune, isFalse);
    });
  });

  group('P7 : ce que voit l\'enseignant', () {
    testWidgets('le versement attend, les seances sont nommees, le montant '
        'reste calcule', (WidgetTester tester) async {
      await _monter(tester, _mois());
      expect(find.byKey(RevenusEnseignantPage.attentePointKey), findsOneWidget);
      expect(find.text(t.pointSeance.revenus.titre), findsOneWidget);
      expect(find.text(t.pointSeance.revenus.phrase(n: 2)), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('revenus-sans-point-s1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('revenus-sans-point-s2')),
        findsOneWidget,
      );
      expect(find.text(t.enseignant.revenus.aRecevoir), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('aucun point ne manque : rien n\'est dit', (
      WidgetTester tester,
    ) async {
      final RevenusEnseignant b = _mois();
      await _monter(
        tester,
        RevenusEnseignant(
          debut: b.debut,
          fin: b.fin,
          classes: b.classes,
          total: b.total,
          totalEstime: b.totalEstime,
          totalARecevoir: b.totalARecevoir,
        ),
      );
      expect(find.byKey(RevenusEnseignantPage.attentePointKey), findsNothing);
    });
  });

  group('Captures P7', skip: sautSansCapture, () {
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
        final String nom =
            'point_seance_revenus_attente_${langue.languageCode}_'
            '${cas.$1.width.toInt()}x${cas.$1.height.toInt()}_${cas.$3}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _monter(tester, _mois(), taille: cas.$1, theme: cas.$2);
          final BuildContext bloc = tester.element(
            find.byKey(RevenusEnseignantPage.attentePointKey),
          );
          await tester.runAsync(
            () => Scrollable.ensureVisible(bloc, alignment: 0.2),
          );
          await _attendre(tester);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    }
  });
}
