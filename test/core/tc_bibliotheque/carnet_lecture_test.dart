// Le carnet de lecture : la place et l'affichage de chacun, sur l'appareil tout
// de suite, sur le compte ensuite (directeur, 24/12/2026 : « dire ou la personne
// s'est arretee […] et ou reprendre »). La lecture la plus recente gagne, rien ne
// se perd sans reseau, et regarder n'ecrit rien.

import 'dart:async';
import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/preferences/stockage_lecture.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/carnet_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';

import '../../support/faux_ma_lecture.dart';

const String _livre = 'c1a55e00-0000-4000-8000-000000000004';
const String _aicha = '5f0c4a1e-0000-4000-8000-0000000000a1';
const String _bilal = '5f0c4a1e-0000-4000-8000-0000000000b2';

PlaceLecture _place(String endroit, {Duration age = Duration.zero}) =>
    PlaceLecture(
      ressource: _livre,
      le: DateTime.now().toUtc().subtract(age),
      endroit: endroit,
    );

/// Une session qui change de compte.
class _Session extends SessionFixe {
  _Session(super.profil);

  void passer(String? profil) => state = SessionFixe(profil).build();
}

/// Le serveur : il repond pour qui est connecte au moment de l'appel.
class _Serveur implements PortMaLecture {
  _Serveur(this.compteConnecte);

  final FauxMaLecture Function() compteConnecte;

  @override
  Future<ReponseLecture?> echanger({
    List<PlaceLecture> places = const <PlaceLecture>[],
    String? mode,
    String? bibliotheque,
    String? lecteur,
  }) => compteConnecte().echanger(
    places: places,
    mode: mode,
    bibliotheque: bibliotheque,
    lecteur: lecteur,
  );
}

void main() {
  late StockagePreferencesMemoire appareil;
  late FauxMaLecture compte;
  late _Session session;

  setUp(() {
    appareil = StockagePreferencesMemoire();
    compte = FauxMaLecture();
  });

  /// L'application s'ouvre, le carnet est lu.
  (ProviderContainer, ControleurCarnet) ouvrir(
    FakeAsync async, {
    String? profil = 'moi',
  }) {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(() => session = _Session(profil)),
        portMaLectureProvider.overrideWithValue(_Serveur(() => compte)),
        stockageMushafProvider.overrideWithValue(appareil),
      ],
    )..listen(carnetLectureProvider, (_, _) {});
    addTearDown(c.dispose);
    async.flushMicrotasks();
    return (c, c.read(carnetLectureProvider.notifier));
  }

  String? endroit(ProviderContainer c, [String? lecteur]) =>
      c.read(carnetLectureProvider).de(lecteur).places[_livre]?.endroit;

  Map<String, Object?> disque(FakeAsync async, [String profil = 'moi']) {
    String? garde;
    unawaited(
      appareil.lire('lecture.carnet.$profil').then((String? v) => garde = v),
    );
    async.flushMicrotasks();
    return garde == null
        ? const <String, Object?>{}
        : jsonDecode(garde!) as Map<String, Object?>;
  }

  test('ouvrir l application lit le compte et n ecrit rien', () {
    fakeAsync((FakeAsync async) {
      compte.moi = LectureDe(places: placesDe(<PlaceLecture>[_place('a')]));
      final (ProviderContainer c, _) = ouvrir(async);
      expect(endroit(c), 'a');
      async.elapse(const Duration(minutes: 5));
      expect(compte.appels, hasLength(1));
      expect(compte.envois, isEmpty);
    });
  });

  test('une page lue est sur l appareil tout de suite, sur le compte cinq '
      'secondes apres la derniere', () {
    fakeAsync((FakeAsync async) {
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      carnet.noter(_place('a'));
      async.flushMicrotasks();
      expect(endroit(c), 'a');
      expect('${disque(async)}', contains('endroit: a'));

      async.elapse(AppDelais.envoiDeLaPlace - const Duration(seconds: 1));
      carnet.noter(_place('b'));
      async.elapse(AppDelais.envoiDeLaPlace - const Duration(seconds: 1));
      expect(compte.envois, isEmpty, reason: 'on tourne encore des pages');
      async.elapse(const Duration(seconds: 1));
      expect(compte.envois.single.places.single.endroit, 'b');
      expect(
        c.read(carnetLectureProvider).moi.places[_livre]!.aEnvoyer,
        isFalse,
      );

      // Rien de neuf : rien ne repart.
      async.elapse(const Duration(minutes: 5));
      expect(compte.envois, hasLength(1));
    });
  });

  test(
    'relire le compte n y ecrit rien : une place deja partie ne repart pas',
    () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        carnet.noter(_place('lu'));
        async.elapse(AppDelais.envoiDeLaPlace);
        expect(compte.envois, hasLength(1));
        final int lectures = compte.appels.length;

        // La Bibliotheque se rouvre, deux fois.
        for (int i = 0; i < 2; i++) {
          unawaited(carnet.relire());
          async.elapse(const Duration(minutes: 1));
        }
        expect(compte.appels.length, lectures + 2);
        expect(compte.envois, hasLength(1));
        expect(endroit(c), 'lu');
      });
    },
  );

  test('le livre se ferme : la place part sans attendre', () {
    fakeAsync((FakeAsync async) {
      final (_, ControleurCarnet carnet) = ouvrir(async);
      carnet
        ..noter(_place('a'))
        ..envoyer();
      async.flushMicrotasks();
      expect(compte.envois.single.places.single.endroit, 'a');
      final int appels = compte.appels.length;
      carnet.envoyer();
      async.flushMicrotasks();
      expect(compte.appels, hasLength(appels), reason: 'rien n attendait plus');
    });
  });

  test('la lecture la plus recente gagne : celle d un autre appareil', () {
    fakeAsync((FakeAsync async) {
      unawaited(
        carnetSurAppareil(
          appareil,
          LectureDe(
            places: placesDe(<PlaceLecture>[
              _place('ici', age: const Duration(hours: 2)).avec(aEnvoyer: true),
            ]),
          ),
        ),
      );
      compte.moi = LectureDe(
        places: placesDe(<PlaceLecture>[
          _place('ailleurs', age: const Duration(hours: 1)),
        ]),
      );
      final (ProviderContainer c, _) = ouvrir(async);
      expect(endroit(c), 'ailleurs');
    });
  });

  test('celle d ici, plus recente, jamais encore partie : elle reste ici, et '
      'n efface pas celle d ailleurs avant qu on l ait vue', () {
    fakeAsync((FakeAsync async) {
      unawaited(
        carnetSurAppareil(
          appareil,
          LectureDe(
            places: placesDe(<PlaceLecture>[
              _place('ici', age: const Duration(hours: 1)).avec(aEnvoyer: true),
            ]),
          ),
        ),
      );
      compte.moi = LectureDe(
        places: placesDe(<PlaceLecture>[
          _place('ailleurs', age: const Duration(hours: 2)),
        ]),
      );
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      void laBibliothequeSeRouvre() {
        unawaited(carnet.relire());
        async.elapse(const Duration(minutes: 1));
      }

      laBibliothequeSeRouvre();
      expect(endroit(c), 'ici');
      expect(compte.moi.places[_livre]!.endroit, 'ailleurs');
      expect(compte.envois, isEmpty);

      // Le livre s'ouvre : elle se montre. Une page tournee apres, et tout suit.
      final List<String?> dits = <String?>[];
      final LectureOuverte livre = carnet.ouvrir(
        _livre,
        asseoir: () => dits.add('y va'),
        proposer: (PlaceLecture p) => dits.add('propose ${p.endroit}'),
      );
      async.elapse(const Duration(minutes: 1));
      expect(dits, <String>['y va', 'propose ailleurs']);
      laBibliothequeSeRouvre();
      expect(dits, hasLength(2), reason: 'une fois par ouverture');
      expect(compte.envois, isEmpty);
      livre
        ..tourner()
        ..garder(_place('la suite'));
      async.elapse(const Duration(minutes: 1));
      expect(compte.moi.places[_livre]!.endroit, 'la suite');
    });
  });

  test('la place du compte, deja vue ici, ne retient rien : la page tournee '
      'sans reseau part des qu il revient, meme l application relancee', () {
    fakeAsync((FakeAsync async) {
      LectureDe aLaPageA(Duration age) =>
          LectureDe(places: placesDe(<PlaceLecture>[_place('a', age: age)]));
      compte.moi = aLaPageA(const Duration(hours: 2));
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      expect(endroit(c), 'a');
      compte.panne = true;
      carnet
        ..noter(_place('b'))
        ..noter(_place('c'));
      async.elapse(const Duration(minutes: 1));
      c.dispose();

      // La meme page, relue la-bas entre-temps : rien de neuf non plus.
      compte
        ..moi = aLaPageA(const Duration(hours: 1))
        ..panne = false;
      ouvrir(async);
      expect(compte.moi.places[_livre]!.endroit, 'c');
    });
  });

  for (final bool perdue in <bool>[false, true]) {
    test('la page d avant, partie d ici, revient du compte'
        '${perdue ? ' apres que sa reponse s est perdue' : ''} : elle ne se '
        'propose pas, et ne retient pas la suivante', () {
      fakeAsync((FakeAsync async) {
        final (_, ControleurCarnet carnet) = ouvrir(async);
        final List<String?> proposees = <String?>[];
        final LectureOuverte livre = carnet.ouvrir(
          _livre,
          proposer: (PlaceLecture p) => proposees.add(p.endroit),
        );
        async.flushMicrotasks();
        // L'horloge de l'appareil avance : le compte ramene la date a la sienne.
        compte
          ..maintenant = DateTime.now().toUtc()
          ..perdreLaReponse = perdue;
        final Completer<void> attente = compte.attenteDEnvoi =
            Completer<void>();
        livre
          ..tourner()
          ..garder(_place('a', age: const Duration(minutes: -3)));
        async.elapse(AppDelais.envoiDeLaPlace);
        livre
          ..tourner()
          ..garder(_place('b', age: const Duration(minutes: -4)));
        compte.attenteDEnvoi = null;
        attente.complete();
        async.flushMicrotasks();
        expect(compte.moi.places[_livre]!.endroit, 'a');
        compte
          ..maintenant = DateTime.now().toUtc().add(const Duration(minutes: 1))
          ..perdreLaReponse = false;
        async.elapse(const Duration(minutes: 1));
        expect(proposees, isEmpty);
        expect(compte.moi.places[_livre]!.endroit, 'b');
      });
    });
  }

  test('une page tournee avant que l appareil ait dit ce qu il garde : rien de '
      'ce qu il gardait ne se perd', () {
    fakeAsync((FakeAsync async) {
      const String autre = 'c1a55e00-0000-4000-8000-000000000001';
      unawaited(
        carnetSurAppareil(
          appareil,
          LectureDe(
            places: placesDe(<PlaceLecture>[
              PlaceLecture(
                ressource: autre,
                le: DateTime.now().toUtc(),
                endroit: 'un autre livre',
              ),
            ]),
          ),
        ),
      );
      compte.panne = true;
      final ProviderContainer c = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(() => session = _Session('moi')),
          portMaLectureProvider.overrideWithValue(_Serveur(() => compte)),
          stockageMushafProvider.overrideWithValue(appareil),
        ],
      )..listen(carnetLectureProvider, (_, _) {});
      addTearDown(c.dispose);
      c.read(carnetLectureProvider.notifier).noter(_place('a'));
      async.elapse(const Duration(minutes: 1));
      expect('${disque(async)}', contains('un autre livre'));
      expect('${disque(async)}', contains('endroit: a'));
    });
  });

  test('la reponse d un autre compte ne se garde pas, et rien ne part chez '
      'lui', () {
    fakeAsync((FakeAsync async) {
      unawaited(
        carnetSurAppareil(
          appareil,
          LectureDe(
            places: placesDe(<PlaceLecture>[
              _place('ici').avec(aEnvoyer: true),
            ]),
          ),
        ),
      );
      // La personne vient de changer, l'application ne le sait pas encore.
      compte.moi = LectureDe(
        id: 'un autre',
        places: placesDe(<PlaceLecture>[_place('d un autre')]),
      );
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      carnet.choisirBibliotheque('liste');
      async.elapse(const Duration(minutes: 1));
      expect(endroit(c), 'ici');
      expect(compte.envois, isEmpty);
      expect('${disque(async)}', isNot(contains('d un autre')));

      compte = FauxMaLecture(moi: const LectureDe(id: 'moi'));
      unawaited(carnet.relire());
      async.flushMicrotasks();
      expect(compte.moi.places[_livre]!.endroit, 'ici');
      expect(compte.bibliotheque, 'liste');
    });
  });

  test('sans reseau, rien ne se perd et rien ne se dit : la place part a la '
      'prochaine ouverture', () {
    fakeAsync((FakeAsync async) {
      compte.panne = true;
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      carnet.noter(_place('a'));
      async.elapse(const Duration(minutes: 1));
      expect(endroit(c), 'a');
      c.dispose();

      compte
        ..panne = false
        ..appels.clear();
      final (ProviderContainer d, _) = ouvrir(async);
      expect(endroit(d), 'a');
      expect(compte.envois.single.places.single.endroit, 'a');
    });
  });

  test('un appareil dont l horloge retarde : la page lue maintenant reste la '
      'plus recente', () {
    fakeAsync((FakeAsync async) {
      compte.moi = LectureDe(
        places: placesDe(<PlaceLecture>[
          _place('ailleurs', age: const Duration(hours: -3)),
        ]),
      );
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      expect(endroit(c), 'ailleurs');
      carnet
        ..noter(_place('ici'))
        ..envoyer();
      async.flushMicrotasks();
      expect(endroit(c), 'ici');
      expect(compte.moi.places[_livre]!.endroit, 'ici');
    });
  });

  test(
    'une page tournee pendant un echange n est pas effacee par sa reponse',
    () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        final Completer<void> attente = compte.attente = Completer<void>();
        carnet
          ..noter(_place('a'))
          ..envoyer();
        async.flushMicrotasks();
        carnet.noter(_place('b'));
        attente.complete();
        compte.attente = null;
        async.flushMicrotasks();
        expect(endroit(c), 'b');
        async.elapse(AppDelais.envoiDeLaPlace);
        expect(compte.moi.places[_livre]!.endroit, 'b');
      });
    },
  );

  test('un livre attend le compte deux secondes au plus ; a peine, quand '
      'l appareil sait deja ou l on en est', () {
    for (final (bool su, Duration attente) in <(bool, Duration)>[
      (false, AppDelais.placeDuCompte),
      (true, AppDelais.placeDejaSue),
    ]) {
      fakeAsync((FakeAsync async) {
        appareil = StockagePreferencesMemoire();
        if (su) {
          unawaited(
            carnetSurAppareil(
              appareil,
              LectureDe(places: placesDe(<PlaceLecture>[_place('ici')])),
            ),
          );
        }
        compte.attente = Completer<void>();
        final (_, ControleurCarnet carnet) = ouvrir(async);
        final LectureOuverte lecture = carnet.ouvrir(_livre);
        bool prete = false;
        unawaited(lecture.prete.then((_) => prete = true));
        async.elapse(attente - const Duration(milliseconds: 1));
        expect(prete, isFalse);
        async.elapse(const Duration(milliseconds: 1));
        expect(prete, isTrue);
        expect(lecture.place?.endroit, su ? 'ici' : null);
      });
    }
  });

  test('un document que le compte refuse aujourd hui : sa place reste ici, et '
      'se represente', () {
    // Ce qu'il en gardait deja, plus ancien, ne la remplace pas non plus.
    for (final String? avant in <String?>[null, 'avant']) {
      fakeAsync((FakeAsync async) {
        appareil = StockagePreferencesMemoire();
        compte = FauxMaLecture(
          moi: LectureDe(
            places: placesDe(<PlaceLecture>[
              if (avant != null) _place(avant, age: const Duration(days: 1)),
            ]),
          ),
        )..refuses.add(_livre);
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        carnet
          ..noter(_place('lue'))
          ..envoyer();
        async.elapse(const Duration(minutes: 1));
        expect(compte.moi.places[_livre]?.endroit, avant);
        expect(endroit(c), 'lue');
        expect('${disque(async)}', contains('lue'));
        c.dispose();

        final (ProviderContainer d, _) = ouvrir(async);
        expect(endroit(d), 'lue');
        compte.refuses.clear();
        unawaited(d.read(carnetLectureProvider.notifier).relire());
        async.flushMicrotasks();
        expect(compte.moi.places[_livre]!.endroit, 'lue');
        expect(
          d.read(carnetLectureProvider).moi.places[_livre]!.aEnvoyer,
          isFalse,
        );
      });
    }
  });

  test(
    'une date ramenee a l heure du serveur : la place est bien arrivee, elle '
    'ne repart pas',
    () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        final DateTime maintenant = DateTime.now().toUtc();
        compte.maintenant = maintenant;
        carnet
          ..noter(_place('en avance', age: const Duration(hours: -2)))
          ..envoyer();
        async.elapse(const Duration(minutes: 1));
        expect(compte.moi.places[_livre]!.le, maintenant);
        expect(
          c.read(carnetLectureProvider).moi.places[_livre]!.aEnvoyer,
          isFalse,
        );
        unawaited(carnet.relire());
        async.elapse(const Duration(minutes: 1));
        expect(compte.envois, hasLength(1));
      });
    },
  );

  test('un livre reste ouvert quand un autre compte arrive : ce qu on y tourne '
      'et ce qu on y choisit ne vont pas chez lui', () {
    fakeAsync((FakeAsync async) {
      final (_, ControleurCarnet carnet) = ouvrir(async);
      final LectureOuverte livre = carnet.ouvrir(_livre);
      async.flushMicrotasks();
      compte = FauxMaLecture();
      session.passer('un autre');
      async.flushMicrotasks();
      livre
        ..tourner()
        ..garder(_place('a'))
        ..choisirMode('en grand')
        ..rouvrir()
        ..fermer(_place('b'));
      async.elapse(const Duration(minutes: 1));
      expect(compte.envois, isEmpty);
      expect('${disque(async, 'un autre')}', isNot(contains('en grand')));
    });
  });

  test('un autre compte sur le meme appareil ne voit rien, et une reponse '
      'tardive ne lui arrive pas', () {
    fakeAsync((FakeAsync async) {
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      final Completer<void> attente = compte.attente = Completer<void>();
      carnet
        ..noter(_place('a moi'))
        ..envoyer();
      async.flushMicrotasks();

      final FauxMaLecture leMien = compte;
      compte = FauxMaLecture();
      session.passer('un autre');
      async.elapse(const Duration(milliseconds: 1));
      expect(endroit(c), isNull);
      attente.complete();
      async.elapse(const Duration(minutes: 1));
      expect(leMien.envois, isEmpty, reason: 'il n est plus connecte');
      expect(endroit(c), isNull);
      expect(compte.envois, isEmpty);
      expect('${disque(async, 'un autre')}', isNot(contains('a moi')));

      compte = leMien;
      session.passer('moi');
      async.elapse(const Duration(milliseconds: 1));
      expect(endroit(c), 'a moi', reason: 'chacun retrouve sa place');
      expect(leMien.moi.places[_livre]!.endroit, 'a moi');
    });
  });

  test(
    'sans personne connectee, rien ne va ni sur l appareil ni au compte',
    () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(
          async,
          profil: null,
        );
        carnet.noter(_place('a'));
        async.elapse(const Duration(minutes: 1));
        expect(compte.appels, isEmpty);
        expect(disque(async, 'null'), isEmpty);
      });
    },
  );

  test('la taille change longtemps apres la derniere page tournee : celle lue '
      'ailleurs entre-temps ne s efface pas, elle se propose', () {
    fakeAsync((FakeAsync async) {
      final (_, ControleurCarnet carnet) = ouvrir(async);
      final List<String?> proposees = <String?>[];
      final LectureOuverte livre = carnet.ouvrir(
        _livre,
        proposer: (PlaceLecture p) => proposees.add(p.endroit),
      );
      async.flushMicrotasks();
      livre
        ..tourner()
        ..garder(_place('a'));
      async.elapse(const Duration(minutes: 1));
      expect(compte.moi.places[_livre]!.endroit, 'a');

      compte.moi = LectureDe(places: placesDe(<PlaceLecture>[_place('b')]));
      livre.garder(_place('a, en grand'));
      async.elapse(const Duration(minutes: 1));
      expect(compte.moi.places[_livre]!.endroit, 'b');
      expect(proposees, <String>['b']);
    });
  });

  for (final bool tournee in <bool>[false, true]) {
    test(
      'une page gardee, puis celle lue ailleurs se propose : '
      '${tournee ? 'la suivante, deja tournee, se garde ici et attend' : 'changer la taille ne remet pas celle d ici a sa place'}',
      () {
        fakeAsync((FakeAsync async) {
          final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
          final List<String?> proposees = <String?>[];
          final LectureOuverte livre = carnet.ouvrir(
            _livre,
            proposer: (PlaceLecture p) => proposees.add(p.endroit),
          );
          async.flushMicrotasks();
          livre
            ..tourner()
            ..garder(_place('a'));
          async.elapse(const Duration(minutes: 1));
          if (tournee) livre.tourner();
          compte.moi = LectureDe(places: placesDe(<PlaceLecture>[_place('b')]));
          unawaited(carnet.relire());
          async.flushMicrotasks();
          expect(proposees, <String>['b']);
          expect(livre.garder(_place('ici')), tournee);
          async.elapse(const Duration(minutes: 1));
          expect(endroit(c), tournee ? 'ici' : 'b');
          expect(compte.moi.places[_livre]!.endroit, 'b');
          expect(proposees, <String>['b']);
        });
      },
    );
  }

  test(
    'une page tournee, jamais arrivee a l ecran ; on revient, et le livre va '
    'a celle lue ailleurs : ce n est pas elle qui l a tournee',
    () {
      fakeAsync((FakeAsync async) {
        final (_, ControleurCarnet carnet) = ouvrir(async);
        final List<String> dits = <String>[];
        final LectureOuverte livre = carnet.ouvrir(
          _livre,
          asseoir: () => dits.add('y va'),
        );
        async.flushMicrotasks();
        livre.tourner();
        compte.moi = LectureDe(places: placesDe(<PlaceLecture>[_place('b')]));
        dits.clear();
        livre.rouvrir();
        async.flushMicrotasks();
        expect(dits, <String>['y va']);
        expect(livre.garder(_place('b')), isFalse);
        async.elapse(const Duration(minutes: 1));
        expect(compte.envois, isEmpty);
      });
    },
  );

  test(
    'une demande partie avant l ouverture echoue : on attend encore celle de '
    'cette ouverture, et l on y va',
    () {
      fakeAsync((FakeAsync async) {
        final Completer<void> avant = compte.attente = Completer<void>();
        final (_, ControleurCarnet carnet) = ouvrir(async);
        final List<String?> dits = <String?>[];
        carnet.ouvrir(
          _livre,
          asseoir: () => dits.add('y va'),
          proposer: (PlaceLecture p) => dits.add('propose ${p.endroit}'),
        );
        async.flushMicrotasks();
        final Completer<void> apres = Completer<void>();
        compte
          ..moi = LectureDe(places: placesDe(<PlaceLecture>[_place('b')]))
          ..attente = apres
          ..panne = true;
        avant.complete();
        async.flushMicrotasks();
        expect(dits, isEmpty);
        compte.panne = false;
        apres.complete();
        async.flushMicrotasks();
        expect(dits, <String>['y va']);
      });
    },
  );

  test('la meme page, relue aujourd hui : le compte sait que c est '
      'aujourd hui', () {
    fakeAsync((FakeAsync async) {
      compte.moi = LectureDe(
        places: placesDe(<PlaceLecture>[
          _place('a', age: const Duration(days: 3)),
        ]),
      );
      final (_, ControleurCarnet carnet) = ouvrir(async);
      final PlaceLecture relue = _place('a');
      carnet.noter(relue);
      async.elapse(const Duration(minutes: 1));
      expect(compte.moi.places[_livre]!.le, relue.le);
    });
  });

  test(
    'la page d avant est arrivee, sa reponse non ; l application relancee le '
    'sait encore, et la suivante part',
    () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        compte.perdreLaReponse = true;
        carnet
          ..noter(_place('a'))
          ..envoyer();
        async.flushMicrotasks();
        compte
          ..perdreLaReponse = false
          ..refuses.add(_livre);
        carnet
          ..noter(_place('b'))
          ..envoyer();
        async.flushMicrotasks();
        expect(compte.moi.places[_livre]!.endroit, 'a');
        c.dispose();

        compte.refuses.clear();
        ouvrir(async);
        expect(compte.moi.places[_livre]!.endroit, 'b');
      });
    },
  );

  test(
    'deux comptes sur le meme appareil, a la meme page : celle que le second '
    'a lue ailleurs ne passe pas pour celle du premier',
    () {
      fakeAsync((FakeAsync async) {
        final (_, ControleurCarnet carnet) = ouvrir(async);
        carnet
          ..noter(_place('a'))
          ..envoyer();
        async.flushMicrotasks();
        unawaited(
          carnetSurAppareil(
            appareil,
            LectureDe(
              places: placesDe(<PlaceLecture>[
                _place('b').avec(aEnvoyer: true),
              ]),
            ),
            profil: 'un autre',
          ),
        );
        compte = FauxMaLecture(
          moi: LectureDe(
            places: placesDe(<PlaceLecture>[
              _place('a', age: const Duration(hours: 1)),
            ]),
          ),
        );
        session.passer('un autre');
        async.elapse(const Duration(minutes: 1));
        expect(compte.moi.places[_livre]!.endroit, 'a');
        expect(compte.envois, isEmpty);
      });
    },
  );

  test('une page deja recue, puis le compte en rend une plus ancienne : c est '
      'lui qu on croit', () {
    fakeAsync((FakeAsync async) {
      compte.moi = LectureDe(places: placesDe(<PlaceLecture>[_place('b')]));
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      expect(endroit(c), 'b');
      compte.moi = LectureDe(
        places: placesDe(<PlaceLecture>[
          _place('a', age: const Duration(days: 1)),
        ]),
      );
      unawaited(carnet.relire());
      async.flushMicrotasks();
      expect(endroit(c), 'a');
    });
  });

  test('le compte d un adulte garde le verset seul : sa page et sa taille, '
      'sues ici, restent', () {
    fakeAsync((FakeAsync async) {
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      final DateTime le = DateTime.now().toUtc();
      PlaceLecture verset({int? page, double? zoom}) => PlaceLecture(
        ressource: ressourceCoran,
        le: le,
        sourate: 18,
        verset: 10,
        page: page,
        zoom: zoom,
      );
      carnet.noter(verset(page: 294, zoom: 1.4));
      async.elapse(const Duration(minutes: 1));
      compte.moi = LectureDe(places: placesDe(<PlaceLecture>[verset()]));
      unawaited(carnet.relire());
      async.flushMicrotasks();
      final PlaceLecture sue = c
          .read(carnetLectureProvider)
          .moi
          .places[ressourceCoran]!;
      expect((sue.page, sue.zoom), (294, 1.4));
    });
  });

  test(
    'le meme livre ouvert deux fois : chacun garde les pages qu on y tourne',
    () {
      fakeAsync((FakeAsync async) {
        final Completer<void> attente = compte.attente = Completer<void>();
        final (_, ControleurCarnet carnet) = ouvrir(async);
        final LectureOuverte dessous = carnet.ouvrir(_livre)
          ..tourner()
          ..garder(_place('a'));
        final LectureOuverte dessus = carnet.ouvrir(_livre);
        expect(dessus.place!.endroit, 'a');
        compte.attente = null;
        attente.complete();
        async.elapse(const Duration(minutes: 1));
        expect(compte.moi.places[_livre]!.endroit, 'a');
        dessous
          ..tourner()
          ..garder(_place('b'));
        async.elapse(const Duration(minutes: 1));
        expect(compte.moi.places[_livre]!.endroit, 'b');
      });
    },
  );

  test('rien n est tourne, on change la taille : une page lue ailleurs '
      'entre-temps se propose, le livre ne saute pas', () {
    fakeAsync((FakeAsync async) {
      compte.moi = LectureDe(places: placesDe(<PlaceLecture>[_place('a')]));
      final (_, ControleurCarnet carnet) = ouvrir(async);
      final List<String?> dits = <String?>[];
      final LectureOuverte livre = carnet.ouvrir(
        _livre,
        asseoir: () => dits.add('y va'),
        proposer: (PlaceLecture p) => dits.add('propose ${p.endroit}'),
      );
      async.flushMicrotasks();
      dits.clear();
      compte.moi = LectureDe(places: placesDe(<PlaceLecture>[_place('b')]));
      livre.choisirMode('en grand');
      async.flushMicrotasks();
      expect(dits, <String>['propose b']);
    });
  });

  test('la page tournee se garde ici tout de suite, avant que le compte ait '
      'repondu', () {
    fakeAsync((FakeAsync async) {
      final Completer<void> attente = compte.attente = Completer<void>();
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      carnet.ouvrir(_livre)
        ..tourner()
        ..garder(_place('a'));
      async.flushMicrotasks();
      expect(endroit(c), 'a');
      expect('${disque(async)}', contains('endroit: a'));
      async.elapse(const Duration(seconds: 20));
      compte.panne = true;
      attente.complete();
      async.flushMicrotasks();
      expect(endroit(c), 'a');
      expect('${disque(async)}', contains('endroit: a'));
    });
  });

  test('pendant qu on attend le compte, les pages suivantes ne lui redemandent '
      'rien ; il repond, la derniere part', () {
    fakeAsync((FakeAsync async) {
      final Completer<void> attente = compte.attente = Completer<void>();
      final (_, ControleurCarnet carnet) = ouvrir(async);
      final LectureOuverte livre = carnet.ouvrir(_livre);
      for (final String page in <String>['a', 'b', 'c']) {
        livre
          ..tourner()
          ..garder(_place(page));
        async.elapse(const Duration(seconds: 1));
      }
      expect(compte.appels, hasLength(1));
      compte.attente = null;
      attente.complete();
      async.elapse(const Duration(minutes: 1));
      expect(compte.envois.single.places.single.endroit, 'c');
    });
  });

  group('l affichage choisi', () {
    test('part au compte, et l autre appareil le retrouve', () {
      fakeAsync((FakeAsync async) {
        final (_, ControleurCarnet carnet) = ouvrir(async);
        carnet
          ..choisirMode('adultes')
          ..choisirBibliotheque('liste');
        async.flushMicrotasks();
        expect(compte.moi.mode, 'adultes');
        expect(compte.bibliotheque, 'liste');

        appareil = StockagePreferencesMemoire();
        final (ProviderContainer c, _) = ouvrir(async);
        expect(c.read(carnetLectureProvider).moi.mode, 'adultes');
        expect(c.read(carnetLectureProvider).bibliotheque, 'liste');
      });
    });

    test(
      'change ensuite sur l autre appareil : c est ce choix-la qui vaut',
      () {
        fakeAsync((FakeAsync async) {
          final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
          carnet
            ..choisirMode('adultes')
            ..choisirBibliotheque('liste');
          async.flushMicrotasks();
          compte
            ..moi = const LectureDe(mode: 'enfants')
            ..bibliotheque = 'grille';
          unawaited(carnet.relire());
          async.flushMicrotasks();
          expect(c.read(carnetLectureProvider).moi.mode, 'enfants');
          expect(c.read(carnetLectureProvider).bibliotheque, 'grille');
        });
      },
    );

    test('hors ligne, le choix fait ici n est pas defait par le compte', () {
      fakeAsync((FakeAsync async) {
        compte
          ..moi = const LectureDe(mode: 'enfants')
          ..bibliotheque = 'grille';
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        compte.panne = true;
        carnet
          ..choisirMode('adultes')
          ..choisirBibliotheque('liste');
        async.elapse(const Duration(minutes: 1));
        c.dispose();

        compte.panne = false;
        final (ProviderContainer d, _) = ouvrir(async);
        expect(d.read(carnetLectureProvider).moi.mode, 'adultes');
        expect(d.read(carnetLectureProvider).bibliotheque, 'liste');
        expect(compte.moi.mode, 'adultes');
        expect(compte.bibliotheque, 'liste');
      });
    });
  });

  group('un parent', () {
    setUp(() {
      compte = FauxMaLecture(
        enfants: const <LectureDe>[
          LectureDe(id: _aicha, prenom: 'Aïcha', age: 'enfants', femme: true),
          LectureDe(id: _bilal, prenom: 'Bilal', age: 'enfants', femme: false),
        ],
      );
    });

    test('lit pour lui tant qu il n a pas choisi un enfant', () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, _) = ouvrir(async);
        expect(c.read(carnetLectureProvider).enfants, hasLength(2));
        expect(c.read(lecteurProvider), isNull);
        c.read(selectionEleveProvider.notifier).choisir(_aicha);
        expect(c.read(lecteurProvider), _aicha);
        c.read(selectionEleveProvider.notifier).choisir('un inconnu');
        expect(c.read(lecteurProvider), isNull);
      });
    });

    test('choisit une taille pour un enfant que le compte n a pas encore '
        'nomme : rien chez le parent, et le choix ne se perd pas', () {
      for (final String enfant in <String>[_aicha, 'un-autre-enfant']) {
        fakeAsync((FakeAsync async) {
          appareil = StockagePreferencesMemoire();
          final Completer<void> attente = compte.attente = Completer<void>();
          final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
          c.read(selectionEleveProvider.notifier).choisir(enfant);
          carnet.ouvrir(_livre)
            ..choisirMode('en grand')
            ..fermer();
          async.elapse(const Duration(minutes: 1));
          // Rouvert, puis referme, avant que le compte l'ait nomme.
          carnet.ouvrir(_livre).fermer();
          async.elapse(const Duration(minutes: 1));
          expect(compte.envois, isEmpty);
          expect('${disque(async)}', isNot(contains('en grand')));
          compte.attente = null;
          attente.complete();
          async.elapse(const Duration(minutes: 1));
          expect(compte.moi.mode, isNull);
          expect(
            compte.enfants[_aicha]!.mode,
            enfant == _aicha ? 'en grand' : isNull,
          );
          compte
            ..enfants[_aicha] = const LectureDe(id: _aicha)
            ..appels.clear();
        });
      }
    });

    test(
      'un enfant parti du foyer, connu de cet appareil : la page du parent se '
      'propose, elle ne s efface pas sans avoir ete vue',
      () {
        fakeAsync((FakeAsync async) {
          compte.enfants[_aicha] = LectureDe(
            id: _aicha,
            places: placesDe(<PlaceLecture>[_place('d elle')]),
          );
          ouvrir(async).$1.dispose();

          compte.enfants.clear();
          compte.moi = LectureDe(
            places: placesDe(<PlaceLecture>[
              _place('du parent', age: const Duration(days: 2)),
            ]),
          );
          final Completer<void> attente = compte.attente = Completer<void>();
          final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
          c.read(selectionEleveProvider.notifier).choisir(_aicha);
          final List<String?> proposees = <String?>[];
          final LectureOuverte livre = carnet.ouvrir(
            _livre,
            proposer: (PlaceLecture p) => proposees.add(p.endroit),
          );
          expect(
            livre.place!.endroit,
            'd elle',
            reason: 'on le croit encore la',
          );
          livre.tourner();
          compte.attente = null;
          attente.complete();
          async.elapse(const Duration(minutes: 1));
          expect(proposees, <String>['du parent']);
        });
      },
    );

    test(
      'tournee avant d avoir vu ou en etait l enfant, puis rouverte avant '
      'que le compte la nomme : sa page se propose, elle ne s efface pas',
      () {
        fakeAsync((FakeAsync async) {
          compte.enfants[_aicha] = LectureDe(
            id: _aicha,
            places: placesDe(<PlaceLecture>[
              _place('d elle', age: const Duration(hours: 1)),
            ]),
          );
          ouvrir(async).$1.dispose();

          final Completer<void> attente = compte.attente = Completer<void>();
          final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
          c.read(selectionEleveProvider.notifier).choisir(_aicha);
          carnet.ouvrir(_livre)
            ..tourner(sansVoir: true)
            ..garder(_place('a deux'))
            ..fermer();
          async.elapse(const Duration(minutes: 1));
          final List<String?> proposees = <String?>[];
          final LectureOuverte livre = carnet.ouvrir(
            _livre,
            proposer: (PlaceLecture p) => proposees.add(p.endroit),
          );
          expect(livre.place!.endroit, 'a deux');
          compte.attente = null;
          attente.complete();
          async.elapse(const Duration(minutes: 1));
          expect(proposees, <String>['d elle']);
          expect(endroit(c, _aicha), 'a deux');
          expect(compte.enfants[_aicha]!.places[_livre]!.endroit, 'd elle');
        });
      },
    );

    test('un enfant que le compte ne connait pas : la suite est au parent', () {
      fakeAsync((FakeAsync async) {
        final Completer<void> attente = compte.attente = Completer<void>();
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        c.read(selectionEleveProvider.notifier).choisir('un-autre-enfant');
        final LectureOuverte livre = carnet.ouvrir(_livre)
          ..tourner()
          ..garder(_place('a'));
        compte.attente = null;
        attente.complete();
        async.elapse(const Duration(minutes: 1));
        expect(compte.moi.places, isEmpty, reason: 'lue avec un enfant');
        expect(livre.enfant, isNull);
        livre
          ..tourner()
          ..garder(_place('b'));
        async.elapse(const Duration(minutes: 1));
        expect(compte.moi.places[_livre]?.endroit, 'b');
      });
    });

    test('le reseau revient pendant qu ils lisent : la page suivante demande '
        'au compte qui est cet enfant, et s ecrit chez lui', () {
      fakeAsync((FakeAsync async) {
        compte.panne = true;
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        c.read(selectionEleveProvider.notifier).choisir(_aicha);
        final LectureOuverte livre = carnet.ouvrir(_livre);
        async.elapse(const Duration(minutes: 1));
        compte.panne = false;
        livre
          ..tourner()
          ..garder(_place('a'));
        async.elapse(const Duration(minutes: 1));
        expect(compte.enfants[_aicha]!.places[_livre]?.endroit, 'a');
        expect(compte.moi.places, isEmpty);
      });
    });

    test('avance la place de l enfant, et elle le dit', () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        carnet.noter(_place('a deux'), lecteur: _aicha);
        async.elapse(AppDelais.envoiDeLaPlace);
        expect(endroit(c), isNull, reason: 'pas la sienne');
        expect(endroit(c, _aicha), 'a deux');
        expect(endroit(c, _bilal), isNull);
        expect(compte.envois.single.lecteur, _aicha);
        expect(
          c.read(carnetLectureProvider).de(_aicha).places[_livre]!.avecUnParent,
          isTrue,
        );
      });
    });

    test(
      'hors ligne aussi, la place de l enfant dit tout de suite qu un parent '
      'lisait',
      () {
        fakeAsync((FakeAsync async) {
          final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
          compte.panne = true;
          carnet.noter(_place('a deux'), lecteur: _aicha);
          bool dit() => c
              .read(carnetLectureProvider)
              .de(_aicha)
              .places[_livre]!
              .avecUnParent;
          expect(dit(), isTrue);
          async.elapse(const Duration(minutes: 1));
          expect(dit(), isTrue);
          // Sa propre lecture, elle, ne le dit pas.
          carnet.noter(_place('seul'));
          expect(
            c.read(carnetLectureProvider).moi.places[_livre]!.avecUnParent,
            isFalse,
          );
        });
      },
    );

    test('ni le nom ni l identifiant d un enfant ne vont sur le disque ; sa '
        'place, si, et elle repart', () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        compte.panne = true;
        carnet.noter(_place('a deux'), lecteur: _aicha);
        async.elapse(const Duration(minutes: 1));
        final String garde = '${disque(async)}';
        expect(garde, contains('a deux'));
        expect(garde, isNot(contains(_aicha)));
        expect(garde, isNot(contains('Aïcha')));
        c.dispose();

        compte.panne = false;
        final (ProviderContainer d, _) = ouvrir(async);
        async.elapse(const Duration(minutes: 1));
        expect(endroit(d, _aicha), 'a deux');
        expect(compte.enfants[_aicha]!.places[_livre]!.endroit, 'a deux');
      });
    });

    test('un enfant qui quitte le foyer quitte la rangee', () {
      fakeAsync((FakeAsync async) {
        final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
        c.read(selectionEleveProvider.notifier).choisir(_bilal);
        expect(c.read(lecteurProvider), _bilal);
        compte.enfants.remove(_bilal);
        unawaited(carnet.relire());
        async.flushMicrotasks();
        expect(
          c.read(carnetLectureProvider).enfants.map((LectureDe e) => e.id),
          <String>[_aicha],
        );
        expect(c.read(lecteurProvider), isNull);
      });
    });
  });

  group('ce que l appareil gardait avant le carnet', () {
    test(
      'se retrouve, part au compte, et cede devant une lecture plus recente',
      () {
        fakeAsync((FakeAsync async) {
          for (final LivreClasse l in <LivreClasse>[
            LivreClasse.priere,
            LivreClasse.coran,
          ]) {
            unawaited(
              appareil.ecrire(
                'livresClasse.place.${l.name}.moi',
                'avant ${l.name}',
              ),
            );
          }
          unawaited(appareil.ecrire('livresClasse.reglage.moi', 'adultes'));
          compte.moi = LectureDe(
            places: placesDe(<PlaceLecture>[
              PlaceLecture(
                ressource: LivreClasse.coran.ressourceId,
                le: placeSansDate.add(const Duration(hours: 1)),
                endroit: 'depuis',
              ),
            ]),
          );
          final (ProviderContainer c, _) = ouvrir(async);
          final LectureDe moi = c.read(carnetLectureProvider).moi;
          expect(
            moi.places[LivreClasse.priere.ressourceId]!.endroit,
            'avant priere',
          );
          expect(moi.places[LivreClasse.coran.ressourceId]!.endroit, 'depuis');
          expect(moi.mode, 'adultes');
          expect(compte.moi.mode, 'adultes');
          expect(
            compte.envois.single.places.single.ressource,
            LivreClasse.priere.ressourceId,
          );
        });
      },
    );
  });
}
