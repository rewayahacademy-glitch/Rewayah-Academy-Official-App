// L'horloge du telephone peut etre fausse de plusieurs minutes. Avec l'heure du
// serveur, lue par le port de l'application, ni l'ouverture de la salle ni le
// compte a rebours de la fermeture ne changent.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider, horlogeChronoProvider;

import '../../support/faux_essai.dart';
import '../../support/harnais.dart';
import '../../support/port_horloge_simule.dart';

final DateTime _serveur = DateTime.utc(2026, 12, 3, 17, 40);

/// L'heure fausse du telephone, et le serveur qui repond juste.
List<Override> _surcharges(Duration ecart) => <Override>[
  servicePlanningProvider.overrideWithValue(FauxServicePlanning()),
  portHorlogeSeanceProvider.overrideWithValue(
    PortHorlogeSimule(debutUtc: _serveur, maintenant: () => _serveur),
  ),
  horlogeAppareilProvider.overrideWithValue(() => _serveur.add(ecart)),
  chronometreAncreProvider.overrideWithValue(Stopwatch.new),
];

const List<Duration> _ecarts = <Duration>[
  Duration.zero,
  Duration(minutes: 20),
  Duration(minutes: -20),
  Duration(hours: 3),
];

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final Duration ecart in _ecarts) {
    final String cas = 'telephone decale de ${ecart.inMinutes} min';

    test('$cas : le compte a rebours de la fermeture est le meme', () async {
      final ProviderContainer c = ProviderContainer(
        overrides: _surcharges(ecart),
      );
      addTearDown(c.dispose);
      c.listen(ancreServeurMesureeProvider, (_, _) {});
      await c.read(ancreServeurMesureeProvider.future);
      final DateTime lue = c.read(horlogeChronoProvider)();
      expect(lue, _serveur);
      expect(c.read(heureServeurConnueProvider), isTrue);
      final FinDeSalle fin = FinDeSalle(
        finPrevueUtc: _serveur.subtract(const Duration(minutes: 14)),
        coupureUtc: _serveur.add(const Duration(seconds: 42)),
      );
      expect(phaseFinSalle(fin, lue), PhaseFinSalle.compteARebours);
      expect(secondesAvantCoupure(fin.coupureUtc!, lue), 42);
    });

    for (final bool ouverte in <bool>[true, false]) {
      testWidgets('$cas, salle ${ouverte ? 'ouverte' : 'fermee'} au serveur : '
          '« Rejoindre la salle » ${ouverte ? 'est la' : 'attend'}', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          hote(
            Scaffold(
              body: AvantSalleAncree(
                ouvertureUtc: _serveur.add(
                  ouverte
                      ? const Duration(minutes: -1)
                      : const Duration(minutes: 3),
                ),
                testerMateriel: true,
                onRejoindre: (_) {},
                onRetour: () {},
              ),
            ),
            surcharges: <Override>[
              ..._surcharges(ecart),
              essaiMaterielProvider.overrideWithValue(FauxEssaiMateriel()),
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(false),
              ),
            ],
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('avant-salle-rejoindre')),
          ouverte ? findsOneWidget : findsNothing,
        );
        if (!ouverte) {
          expect(find.text(t.avantSalle.dansMinutes(n: 3)), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
