// FERMETURE-15, revue adverse du 04/12 (D) : « le bandeau et le compte a
// rebours ne recouvrent jamais l'en-tete ni le chrono. Placez-les sous
// l'en-tete et n'y deplacez rien d'autre. »
//
// La vraie salle de demonstration ([SalleSeance]) sous la couche de fin, a
// 412 et 1280, en francais et en arabe, l'eleve et l'enseignant : le haut du
// bandeau est sous le bas de l'en-tete et de tout chrono, et l'en-tete garde
// exactement la place qu'il avait avant le bandeau.
//
// Revue finale du 04/12 (point 7) : aussi a 1440, en Interface guidee, et
// avec « reduire les animations ».

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_horloge/chrono_seance.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/chrome_seance.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';
import 'package:rewayah_academy/features/salle_seance/zone_protegee.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/seance_demo.dart';

class _Cloche implements JoueurCloche {
  @override
  Future<bool> sonner() async => true;
}

void _rien() {}

final DateTime _fin = DateTime.utc(2026, 12, 3, 18);
final BornesChrono _bornes = BornesChrono(
  debutUtc: DateTime.utc(2026, 12, 3, 17),
  finPrevueUtc: _fin,
  depassementMax: const Duration(minutes: 15),
);

class _Horloge {
  DateTime maintenant = _fin.subtract(const Duration(minutes: 1));
  DateTime lire() => maintenant;
}

Future<void> _monter(
  WidgetTester tester,
  RoleSeance role,
  _Horloge h, {
  bool actif = true,
}) async {
  await tester.pumpWidget(
    hoteCapture(
      interfaceMode: role == RoleSeance.guidee
          ? InterfaceMode.enfant
          : InterfaceMode.standard,
      CoucheFinSeance(
        seanceId: 's1',
        actif: actif,
        fin: FinDeSalle.depuisBornes(_bornes),
        enseignant: role == RoleSeance.enseignant,
        child: SalleSeance(
          vue: DonneesSeanceDemo.vue(
            role,
            EtatDemoSalle.repos,
          ).copyWith(chrono: _bornes),
          local: const EtatLocalSeance(microOuvert: true, cameraAllumee: true),
          actions: const ActionsSeance(onRetour: _rien, onQuitter: _rien),
        ),
      ),
      surcharges: <Override>[
        horlogeChronoProvider.overrideWithValue(h.lire),
        heureServeurConnueProvider.overrideWithValue(true),
        joueurClocheProvider.overrideWithValue(_Cloche()),
        memoireClochesProvider.overrideWithValue(
          MemoireClochesAppareil(
            lire: (String _) => null,
            ecrire: (String _, String _) {},
          ),
        ),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// L'en-tete et tous les chronos poses a l'ecran. L'en-tete est sa zone
/// protegee : au telephone, la place reservee au bandeau (arbitrage du
/// 04/12, 05:20, b) est sous elle, dans [ChromeSeance].
List<Rect> _protegees(WidgetTester tester) => <Rect>[
  for (final Finder f in <Finder>[
    find.descendant(
      of: find.byType(ChromeSeance),
      matching: find.byType(ZoneProtegee),
    ),
    find.byType(ZoneChrono),
    find.byType(ChronoSalle),
  ])
    for (final Element e in f.evaluate())
      if ((e.renderObject as RenderBox?)?.hasSize ?? false)
        tester.getRect(find.byElementPredicate((Element x) => x == e)),
];

Future<void> _verifier(
  WidgetTester tester,
  RoleSeance role,
  _Horloge h,
  Duration apresFin,
  Key cle,
) async {
  // L'horloge et le temps du test avancent ensemble.
  final DateTime cible = _fin.add(apresFin);
  final Duration pas = cible.difference(h.maintenant);
  h.maintenant = cible;
  await tester.pump(pas);
  // L'entree du bandeau se joue, puis la mesure de l'en-tete.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
  expect(find.byKey(cle), findsOneWidget, reason: '$cle');
  final Rect bandeau = tester.getRect(find.byKey(cle));
  final List<Rect> zones = _protegees(tester);
  expect(zones, isNotEmpty);
  for (final Rect z in zones) {
    expect(
      bandeau.overlaps(z),
      isFalse,
      reason: 'bandeau $bandeau recouvre $z',
    );
    expect(bandeau.top, greaterThanOrEqualTo(z.bottom));
  }
  // Rien d'autre ne bouge : au meme instant, sans le bandeau (couche
  // inactive), l'en-tete et les chronos ont exactement la meme place.
  await _monter(tester, role, h, actif: false);
  // La sortie du bandeau se joue (le temps de l'horloge ne bouge pas).
  await tester.pump(const Duration(seconds: 1));
  expect(find.byKey(cle), findsNothing);
  expect(_protegees(tester), zones);
  await _monter(tester, role, h);
}

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  const List<(Size, double)> cadres = <(Size, double)>[
    (Size(412, 915), 1),
    (Size(1280, 800), 1),
    (Size(1440, 900), 1),
  ];
  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    for (final (Size cadre, double densite) in cadres) {
      for (final bool reduit in <bool>[false, true]) {
        final String nom =
            '${cadre.width.toInt()} ${langue.name}${reduit ? ' mouvement reduit' : ''}';

        Future<void> preparer(WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, cadre, densite);
          if (reduit) {
            tester.platformDispatcher.accessibilityFeaturesTestValue =
                const FakeAccessibilityFeatures(disableAnimations: true);
            addTearDown(
              tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
            );
          }
        }

        for (final RoleSeance eleve in <RoleSeance>[
          RoleSeance.eleve,
          RoleSeance.guidee,
        ]) {
          testWidgets('D $nom : ${eleve.name}, la phrase de fin et le compte a '
              'rebours sous l\'en-tete et le chrono, rien d\'autre ne bouge', (
            WidgetTester tester,
          ) async {
            await preparer(tester);
            final _Horloge h = _Horloge();
            await _monter(tester, eleve, h);
            await _verifier(
              tester,
              eleve,
              h,
              Duration.zero,
              CoucheFinSeance.cleFinie,
            );
            await _verifier(
              tester,
              eleve,
              h,
              const Duration(minutes: 14, seconds: 18),
              CoucheFinSeance.cleCompte,
            );
            expect(tester.takeException(), isNull);
          });
        }

        testWidgets(
          'D $nom : enseignant, l\'avertissement et le grand compte a '
          'rebours sous l\'en-tete et le chrono, rien d\'autre ne bouge',
          (WidgetTester tester) async {
            await preparer(tester);
            final _Horloge h = _Horloge();
            await _monter(tester, RoleSeance.enseignant, h);
            await _verifier(
              tester,
              RoleSeance.enseignant,
              h,
              const Duration(minutes: 10),
              CoucheFinSeance.cleAvertissement,
            );
            await _verifier(
              tester,
              RoleSeance.enseignant,
              h,
              const Duration(minutes: 14, seconds: 18),
              CoucheFinSeance.cleCompteFort,
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
