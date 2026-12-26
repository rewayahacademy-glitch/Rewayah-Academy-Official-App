// L'heure du serveur dans les seances du foyer : le port de l'application, tel
// que `portSeancesFamilleProvider` le construit, sans double a sa place. Une
// heure qui manque, qui tarde ou qui echoue ne retient jamais une seance.

import 'dart:async';

// ignore: depend_on_referenced_packages, fourni par flutter_test.
import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/billet_salle.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/classe_tuteur/rejoindre_avec_eleve.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider;

import '../support/harnais.dart'
    show FauxServicePlanning, hoteRoutant, sansPersonneConnectee;
import '../support/port_horloge_simule.dart';

/// Une seance qui a commence il y a un quart d'heure, et l'heure du serveur.
final DateTime _debut = DateTime.now().toUtc().subtract(
  const Duration(minutes: 15),
);
final DateTime _serveur = _debut.add(const Duration(minutes: 12));

Seance _seance() => Seance(
  id: 's1',
  debut: _debut,
  fin: _debut.add(const Duration(minutes: 45)),
  statut: StatutSeance.enCours,
  eleveId: 'e1',
  elevePrenom: '',
  eleveIdentifiant: '',
  enseignantId: 'x',
  enseignantPrenom: 'Enseignant X',
  enseignantIdentifiant: '',
  groupeId: 'g1',
);

/// Une horloge qui ne repond pas : une erreur, ou jamais rien.
class _HorlogeMuette implements PortHorlogeSeance {
  _HorlogeMuette({required this.jamais});

  final bool jamais;

  Future<T> _rien<T>() => jamais
      ? Completer<T>().future
      : Future<T>.error(StateError('reseau fictif'));

  @override
  Future<SessionClockVM?> horlogeDe({
    required String groupeId,
    String? sessionId,
  }) => _rien<SessionClockVM?>();

  @override
  Future<DateTime> maintenantServeurUtc() => _rien<DateTime>();

  @override
  Stream<SessionClockVM> suivre({
    required String groupeId,
    String? sessionId,
  }) => const Stream<SessionClockVM>.empty();
}

ProviderContainer _conteneur(PortHorlogeSeance horloge) => ProviderContainer(
  overrides: <Override>[
    servicePlanningProvider.overrideWithValue(
      FauxServicePlanning()..seancesRendues = <Seance>[_seance()],
    ),
    portHorlogeSeanceProvider.overrideWithValue(horloge),
    sansPersonneConnectee(),
  ],
);

void main() {
  test(
    'l heure du serveur arrive : la seance en cours se dit en direct',
    () async {
      final ProviderContainer c = _conteneur(
        PortHorlogeSimule(
          debutUtc: _debut,
          maintenant: () => _serveur,
          sessionId: 's1',
        ),
      );
      addTearDown(c.dispose);
      final PortSeancesFamille port = c.read(portSeancesFamilleProvider);
      expect(await port.maintenantServeurUtc(), _serveur);
      final SeanceFamille? prochaine = await port.prochaine('e1');
      expect(prochaine?.fenetre, isNotNull);
      expect(prochaine?.heureFoyer?.heureLocaleRendue, '18:00');
      expect(
        etatSeanceFamille(prochaine!, maintenantServeurUtc: _serveur),
        EtatSeanceFamille.enDirect,
      );
      c.listen(ancreServeurMesureeProvider, (_, _) {});
      await c.read(ancreServeurMesureeProvider.future);
      expect(c.read(heureServeurConnueProvider), isTrue);
    },
  );

  // Relecture de #1165 (M2) : sans la Classe, l'enfant entrait depuis
  // l'appareil du parent sans sa page retenue ni le depassement de sa Classe.
  testWidgets('le billet de l enfant, depuis l appareil du parent, porte sa '
      'Classe', (WidgetTester tester) async {
    final ProviderContainer c = _conteneur(
      PortHorlogeSimule(
        debutUtc: _debut,
        maintenant: () => _serveur,
        sessionId: 's1',
      ),
    );
    addTearDown(c.dispose);
    final SeanceFamille seance = (await c
        .read(portSeancesFamilleProvider)
        .prochaine('e1'))!;
    BilletSalle? billet;
    await tester.pumpWidget(
      hoteRoutant(
        depart: '/',
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext _, GoRouterState _) => Scaffold(
              body: BoutonRejoindreAvecEleve(
                seance: seance,
                eleve: const ProfilEleveFoyer(
                  eleveId: 'e1',
                  prenom: 'Yasmine',
                  nature: NatureProfilEleve.membreDuFoyer,
                  mode: InterfaceMode.standard,
                  camera: CameraPolicy.allowed,
                ),
              ),
            ),
          ),
          GoRoute(
            path: Routes.salle,
            builder: (BuildContext _, GoRouterState e) {
              billet = e.extra as BilletSalle?;
              return const SizedBox();
            },
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(BoutonRejoindreAvecEleve.cle));
    await tester.pumpAndSettle();
    expect(billet?.sessionId, 's1');
    expect(billet?.groupeId, 'g1');
  });

  // Un signal du serveur fait relire toutes les familles d'une Classe a la fois.
  test('l horloge d une seance dont les heures n ont pas change n est lue '
      'qu une fois', () async {
    final PortHorlogeSimule horloge = PortHorlogeSimule(
      debutUtc: _debut,
      maintenant: () => _serveur,
      sessionId: 's1',
    );
    final ProviderContainer c = _conteneur(horloge);
    addTearDown(c.dispose);
    final PortSeancesFamille port = c.read(portSeancesFamilleProvider);
    await port.prochaine('e1');
    final int une = horloge.lectures;
    await Future.wait(<Future<SeanceFamille?>>[
      port.prochaine('e1'),
      port.seance('s1'),
    ]);
    final SeanceFamille? relue = await port.prochaine('e1');
    expect(horloge.lectures, une);
    expect(relue?.fenetre, isNotNull);
    // Une autre langue : l'heure et la date rendues ne sont plus les memes.
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    await LocaleSettings.setLocale(AppLocale.en);
    await port.prochaine('e1');
    expect(horloge.lectures, une + 1);
  });

  test(
    'une autre personne, ou un autre fuseau : l horloge gardee ne sert pas',
    () async {
      int lectures = 0;
      (String, String) qui = ('parent-1', 'Europe/Paris');
      final SeancesFamilleDepuisPlanning port = SeancesFamilleDepuisPlanning(
        lireSeances: () async => <Seance>[_seance()],
        horlogeAppareilUtc: () => _serveur,
        lireHorloge: (String id) {
          lectures++;
          return PortHorlogeSimule(
            debutUtc: _debut,
            maintenant: () => _serveur,
            sessionId: 's1',
          ).horlogeDe(groupeId: '', sessionId: id);
        },
        pourQui: () => qui,
      );
      await port.prochaine('e1');
      await port.prochaine('e1');
      expect(lectures, 1);
      qui = ('parent-2', 'Europe/Paris');
      await port.prochaine('e1');
      expect(lectures, 2);
      qui = ('parent-2', 'America/Toronto');
      await port.prochaine('e1');
      expect(lectures, 3);
    },
  );

  test('l heure du serveur echoue : la seance est rendue quand meme', () async {
    final ProviderContainer c = _conteneur(_HorlogeMuette(jamais: false));
    addTearDown(c.dispose);
    final PortSeancesFamille port = c.read(portSeancesFamilleProvider);
    await expectLater(port.maintenantServeurUtc(), throwsStateError);
    final SeanceFamille? prochaine = await port.prochaine('e1');
    expect(prochaine?.seanceId, 's1');
    expect(prochaine?.fenetre, isNull);
  });

  test('l heure du serveur ne repond jamais : ni la seance ni l attente de la '
      'salle ne restent bloquees', () {
    fakeAsync((FakeAsync temps) {
      final ProviderContainer c = _conteneur(_HorlogeMuette(jamais: true));
      SeanceFamille? prochaine;
      unawaited(
        c
            .read(portSeancesFamilleProvider)
            .prochaine('e1')
            .then((SeanceFamille? s) => prochaine = s),
      );
      final ProviderSubscription<AsyncValue<AncreServeur?>> ancre = c.listen(
        ancreServeurMesureeProvider,
        (_, _) {},
      );
      temps.elapse(AppDelais.requeteMax);
      expect(prochaine?.seanceId, 's1');
      // Lue sans heure : l'horloge de l'appareil, et aucune sortie locale.
      expect(ancre.read().hasValue, isTrue);
      expect(ancre.read().value, isNull);
      expect(c.read(heureServeurConnueProvider), isFalse);
      ancre.close();
      c.dispose();
    });
  });
}
