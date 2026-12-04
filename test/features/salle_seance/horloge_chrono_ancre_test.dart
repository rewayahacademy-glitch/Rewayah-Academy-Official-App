// FERMETURE-15, revue adverse du 04/12/2026 (A) : l'horloge du chrono part de
// l'instant ou la reponse du serveur est ARRIVEE, jamais de l'instant ou un
// ecran la lit pour la premiere fois.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart';

import '../../fixtures/tuteur/faux_seances_famille.dart';

/// Un chronometre monotone pilote par le test.
class _Chrono implements Stopwatch {
  Duration ecoule = Duration.zero;

  @override
  Duration get elapsed => ecoule;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  ProviderContainer conteneur(
    DateTime Function() appareil,
    DateTime serveur,
    Stopwatch Function() chrono,
  ) {
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[
        portSeancesFamilleProvider.overrideWithValue(
          FauxSeancesFamille(maintenant: serveur),
        ),
        horlogeAppareilProvider.overrideWithValue(appareil),
        chronometreAncreProvider.overrideWithValue(chrono),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('revue finale (3 et 1) : l\'heure de l\'appareil recule, l\'heure '
      'du serveur lue ne recule pas ; un petit ecart suit le chronometre', () async {
    DateTime appareil = DateTime(2026, 12, 3, 14, 52);
    final DateTime serveur = DateTime.utc(2026, 12, 3, 15, 52);
    final _Chrono chrono = _Chrono();
    final ProviderContainer c = conteneur(
      () => appareil,
      serveur,
      () => chrono,
    );
    final AncreServeur? ancre = await c.read(
      ancreServeurMesureeProvider.future,
    );
    expect(ancre?.chrono, same(chrono));
    final DateTime Function() horloge = c.read(horlogeChronoProvider);
    expect(horloge(), serveur);
    // L'heure de l'appareil recule de quatre minutes : le chronometre fait foi.
    chrono.ecoule = const Duration(minutes: 1);
    appareil = DateTime(2026, 12, 3, 14, 49);
    expect(horloge(), serveur.add(const Duration(minutes: 1)));
    // Une derive de deux secondes au plus : toujours le chronometre.
    chrono.ecoule = const Duration(minutes: 2);
    appareil = DateTime(2026, 12, 3, 14, 54, 2);
    expect(horloge(), serveur.add(const Duration(minutes: 2)));
  });

  test('revue finale (1, arbitrage de 04:35) : ecran verrouille quatre '
      'minutes, le chronometre fige : l\'heure lue suit l\'horloge de '
      'l\'appareil', () async {
    DateTime appareil = DateTime(2026, 12, 3, 15, 5);
    final DateTime serveur = DateTime.utc(2026, 12, 3, 16, 5);
    final _Chrono chrono = _Chrono();
    final ProviderContainer c = conteneur(
      () => appareil,
      serveur,
      () => chrono,
    );
    await c.read(ancreServeurMesureeProvider.future);
    final DateTime Function() horloge = c.read(horlogeChronoProvider);
    // 16 h 05 a 16 h 09 en veille : le chronometre n'avance pas.
    appareil = appareil.add(const Duration(minutes: 4));
    expect(horloge(), DateTime.utc(2026, 12, 3, 16, 9));
  });

  testWidgets('revue finale (1) : au retour au premier plan, l\'heure du '
      'serveur se relit', (WidgetTester tester) async {
    int mesures = 0;
    final ProviderContainer c = conteneur(
      DateTime.now,
      DateTime.utc(2026, 12, 3, 16),
      () {
        mesures++;
        return _Chrono();
      },
    );
    final ProviderSubscription<AsyncValue<AncreServeur?>> abonnement = c.listen(
      ancreServeurMesureeProvider,
      (AsyncValue<AncreServeur?>? _, AsyncValue<AncreServeur?> _) {},
    );
    addTearDown(abonnement.close);
    await tester.runAsync(() => c.read(ancreServeurMesureeProvider.future));
    expect(mesures, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => c.read(ancreServeurMesureeProvider.future));
    expect(mesures, 2);
    abonnement.close();
    await tester.pump(const Duration(seconds: 1));
  });

  test('ancre lue a 15 h 52, salle ouverte huit minutes plus tard : la '
      'premiere lecture de l\'horloge donne l\'heure du serveur exacte', () async {
    // L'appareil retarde d'une heure sur le serveur : seul l'ecoulement compte.
    DateTime appareil = DateTime(2026, 12, 3, 14, 52);
    final DateTime serveur = DateTime.utc(2026, 12, 3, 15, 52);
    final _Chrono chrono = _Chrono();
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[
        portSeancesFamilleProvider.overrideWithValue(
          FauxSeancesFamille(maintenant: serveur),
        ),
        horlogeAppareilProvider.overrideWithValue(() => appareil),
        chronometreAncreProvider.overrideWithValue(() => chrono),
      ],
    );
    addTearDown(c.dispose);

    // L'Accueil lit l'ancre.
    expect(await c.read(ancreServeurProvider.future), serveur);
    // La famille entre dans la salle huit minutes plus tard.
    appareil = appareil.add(const Duration(minutes: 8));
    chrono.ecoule = const Duration(minutes: 8);
    final DateTime Function() horloge = c.read(horlogeChronoProvider);
    expect(horloge(), DateTime.utc(2026, 12, 3, 16));
    appareil = appareil.add(const Duration(seconds: 42));
    chrono.ecoule = const Duration(minutes: 8, seconds: 42);
    expect(horloge(), DateTime.utc(2026, 12, 3, 16, 0, 42));
  });

  test(
    'sans horloge serveur : l\'horloge de l\'appareil, et aucune ancre',
    () async {
      final DateTime appareil = DateTime.utc(2026, 12, 3, 16);
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          portSeancesFamilleProvider.overrideWithValue(
            FauxSeancesFamille()..maintenant = null,
          ),
          horlogeAppareilProvider.overrideWithValue(() => appareil),
        ],
      );
      addTearDown(c.dispose);
      expect(await c.read(ancreServeurMesureeProvider.future), isNull);
      expect(c.read(horlogeChronoProvider)(), appareil);
    },
  );
}
