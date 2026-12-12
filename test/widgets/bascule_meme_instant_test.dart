// C1-FENETRE, arbitrage du pilote du 04/12/2026 (point 1) : tout calcul de
// T-5 passe par `ancre.a()` (l'ancre chronometree de FERMETURE-15). Une
// horloge de l'appareil changee APRES la mesure ne fait pas basculer les
// ecrans a des instants differents : l'Accueil et la Classe du tuteur
// (`MaintenantABascule` sur `heureServeurDepuisAncre`) et l'avant-salle
// passent ensemble a « Rejoindre la salle ».
//
// SALLE-20-ENSEIGNANT (11/12/2026, guide partie 6) : la salle de l'enseignant
// s'ouvre a T-20. Son halo (la Journee, Mes classes : la meme cadence) est
// donc deja allume a T-8 ; il ne bascule plus a T-5 avec les eleves.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/accueil_famille/bascule_serveur.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart'
    show maintenantJourneeProvider;
import 'package:rewayah_academy/features/notifications/halo_salle.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';

import '../fixtures/tuteur/faux_seances_famille.dart';
import '../support/harnais.dart';

/// Un chronometre monotone pilote par le test : le temps reel ecoule.
class _Chrono implements Stopwatch {
  Duration ecoule = Duration.zero;

  @override
  Duration get elapsed => ecoule;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Le cours commence a 18:00 du serveur : la salle ouvre a 17:55.
final DateTime _debut = DateTime.utc(2026, 12, 4, 18);
final DateTime _entree = _debut.subtract(const Duration(minutes: 5));

// La mesure a lieu a 17:52:00 du serveur ; l'appareil retarde de 40 s (la
// grille des minutes du serveur n'est donc pas celle de l'appareil).
final DateTime _serveurALaMesure = DateTime.utc(2026, 12, 4, 17, 52);
const Duration _retardAppareil = Duration(seconds: 40);

/// Les instants (temps reel depuis la mesure) ou chaque ecran passe a la
/// salle ouverte, l'horloge de l'appareil changee de [saut] a 30 s.
Future<Map<String, Duration>> _basculesApresSaut(
  WidgetTester tester,
  Duration saut,
) async {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _Chrono chrono = _Chrono();
  Duration reel = Duration.zero;
  Duration sautApplique = Duration.zero;
  DateTime appareil() =>
      _serveurALaMesure.subtract(_retardAppareil).add(reel).add(sautApplique);

  bool halo = false;
  bool accueil = false;
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              // Journee, Mes classes et halo : la meme cadence.
              HaloVivant(
                source: SourceSalle.journee,
                notifications: null,
                construire: (BuildContext _, EtatHaloCompte? h) {
                  halo = h?.nature == NatureHalo.salle;
                  return const SizedBox();
                },
              ),
              // Accueil famille et Classe du tuteur : `BasculeEntreeEleves`.
              Consumer(
                // L'ecran se refait quand l'ancre arrive (le mixin de
                // l'Accueil la regarde de meme).
                builder: (BuildContext _, WidgetRef ref, Widget? _) =>
                    ref.watch(ancreServeurMesureeProvider).value == null
                    ? const SizedBox()
                    : MaintenantABascule(
                        maintenantServeurUtc: heureServeurDepuisAncre(ref),
                        lireMaintenant: () => heureServeurDepuisAncre(ref),
                        bascules: <DateTime>[_entree],
                        constructeur: (DateTime? m) {
                          accueil = m != null && !m.isBefore(_entree);
                          return const SizedBox();
                        },
                      ),
              ),
              AvantSalleAncree(
                ouvertureUtc: _entree,
                testerMateriel: false,
                onRejoindre: (_) {},
                onRetour: () {},
              ),
            ],
          ),
        ),
      ),
      surcharges: <Override>[
        portSeancesFamilleProvider.overrideWithValue(
          FauxSeancesFamille(maintenant: _serveurALaMesure),
        ),
        horlogeAppareilProvider.overrideWithValue(appareil),
        maintenantJourneeProvider.overrideWithValue(appareil),
        chronometreAncreProvider.overrideWithValue(() => chrono),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        seancesEnseignantProvider.overrideWith(
          (Ref _) async => <SeanceEnseignant>[
            SeanceEnseignant(
              id: 's1',
              debut: _debut,
              fin: _debut.add(const Duration(minutes: 45)),
              statut: StatutSeance.planifiee,
              nbParticipants: 3,
              cahierDepose: false,
              groupeId: 'g1',
            ),
          ],
        ),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();

  final Map<String, Duration> vus = <String, Duration>{};
  void noter() {
    if (halo) vus.putIfAbsent('halo', () => reel);
    if (accueil) vus.putIfAbsent('accueil', () => reel);
    if (find
        .byKey(const ValueKey<String>('avant-salle-rejoindre'))
        .evaluate()
        .isNotEmpty) {
      vus.putIfAbsent('avantSalle', () => reel);
    }
  }

  noter();
  expect(vus, <String, Duration>{
    'halo': Duration.zero,
  }, reason: 'a T-8, seule la salle de l enseignant est ouverte');
  for (int s = 1; s <= 6 * 60 && vus.length < 3; s++) {
    reel += const Duration(seconds: 1);
    chrono.ecoule = reel;
    if (s == 30) sautApplique = saut;
    await tester.pump(const Duration(seconds: 1));
    noter();
  }
  return vus;
}

void main() {
  testWidgets('horloge de l appareil avancee de 2 min apres la mesure : '
      'tous les ecrans basculent au meme instant', (WidgetTester tester) async {
    final Map<String, Duration> vus = await _basculesApresSaut(
      tester,
      const Duration(minutes: 2),
    );
    expect(vus.keys, containsAll(<String>['halo', 'accueil', 'avantSalle']));
    expect(vus['halo'], Duration.zero);
    expect(vus['accueil'], vus['avantSalle'], reason: '$vus');
    // L'ancre de FERMETURE-15 suit une horloge qui avance de plus de 2 s
    // (veille) : le serveur lu atteint 17:55 a 60 s, au reveil commun de la
    // minute pleine du serveur.
    expect(vus['accueil'], const Duration(seconds: 60));
  });

  testWidgets('horloge de l appareil reculee de 2 min apres la mesure : '
      'tous les ecrans basculent ensemble, a T-5 du serveur', (
    WidgetTester tester,
  ) async {
    final Map<String, Duration> vus = await _basculesApresSaut(
      tester,
      const Duration(minutes: -2),
    );
    expect(vus.keys, containsAll(<String>['halo', 'accueil', 'avantSalle']));
    expect(vus['halo'], Duration.zero);
    expect(vus['accueil'], vus['avantSalle'], reason: '$vus');
    // Une horloge qui recule ne fait jamais reculer l'heure lue : 17:55 du
    // serveur, trois minutes apres la mesure.
    expect(vus['accueil'], const Duration(minutes: 3));
  });
}
