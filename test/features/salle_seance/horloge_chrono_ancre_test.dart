// FERMETURE-15, revue adverse du 04/12/2026 (A) : l'horloge du chrono part de
// l'instant ou la reponse du serveur est ARRIVEE, jamais de l'instant ou un
// ecran la lit pour la premiere fois.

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
  test('revue finale (3) : l\'horloge de l\'appareil saute de deux minutes, '
      'le chronometre monotone n\'en avance qu\'une : l\'heure du serveur '
      'suit le chronometre', () async {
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

    final AncreServeur? ancre = await c.read(
      ancreServeurMesureeProvider.future,
    );
    expect(ancre?.chrono, same(chrono));
    final DateTime Function() horloge = c.read(horlogeChronoProvider);
    expect(horloge(), serveur);
    // Une minute passe ; le systeme remet l'heure a jour (+1 min de plus).
    chrono.ecoule = const Duration(minutes: 1);
    appareil = appareil.add(const Duration(minutes: 2));
    expect(horloge(), serveur.add(const Duration(minutes: 1)));
    // L'heure de l'appareil recule : l'heure du serveur ne recule pas.
    chrono.ecoule = const Duration(minutes: 1, seconds: 10);
    appareil = appareil.subtract(const Duration(minutes: 5));
    expect(horloge(), serveur.add(const Duration(minutes: 1, seconds: 10)));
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
