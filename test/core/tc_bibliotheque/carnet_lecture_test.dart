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
    DateTime Function() heure = DateTime.now,
  }) {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(() => session = _Session(profil)),
        portMaLectureProvider.overrideWithValue(_Serveur(() => compte)),
        stockageMushafProvider.overrideWithValue(appareil),
        horlogeDuCarnetProvider.overrideWithValue(heure),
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
      carnet.envoyer();
      async.flushMicrotasks();
      expect(compte.appels, hasLength(2), reason: 'rien n attendait plus');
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

  test(
    'la lecture la plus recente gagne : celle d ici, jamais encore partie',
    () {
      fakeAsync((FakeAsync async) {
        unawaited(
          carnetSurAppareil(
            appareil,
            LectureDe(
              places: placesDe(<PlaceLecture>[
                _place(
                  'ici',
                  age: const Duration(hours: 1),
                ).avec(aEnvoyer: true),
              ]),
            ),
          ),
        );
        compte.moi = LectureDe(
          places: placesDe(<PlaceLecture>[
            _place('ailleurs', age: const Duration(hours: 2)),
          ]),
        );
        final (ProviderContainer c, _) = ouvrir(async);
        expect(endroit(c), 'ici');
        expect(compte.moi.places[_livre]!.endroit, 'ici');
      });
    },
  );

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
    fakeAsync((FakeAsync async) {
      compte.refuses.add(_livre);
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      carnet
        ..noter(_place('lue'))
        ..envoyer();
      async.elapse(const Duration(minutes: 1));
      expect(compte.moi.places, isEmpty);
      expect(endroit(c), 'lue');
      expect('${disque(async)}', contains('lue'));
      c.dispose();

      // Une place plus ancienne, qu'il gardait deja, ne la remplace pas non plus.
      compte.moi = LectureDe(
        places: placesDe(<PlaceLecture>[
          _place('avant', age: const Duration(days: 1)),
        ]),
      );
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
      expect(leMien.moi.places[_livre]!.endroit, 'a moi');
      expect(endroit(c), isNull);
      expect(compte.envois, isEmpty);
      expect('${disque(async, 'un autre')}', isNot(contains('a moi')));

      compte = leMien;
      session.passer('moi');
      async.elapse(const Duration(milliseconds: 1));
      expect(endroit(c), 'a moi', reason: 'chacun retrouve sa place');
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
      Duration plusTard = Duration.zero;
      final (_, ControleurCarnet carnet) = ouvrir(
        async,
        heure: () => DateTime.now().add(plusTard),
      );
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
      plusTard = const Duration(minutes: 20);
      livre.garder(_place('a, en grand'));
      async.elapse(const Duration(minutes: 1));
      expect(compte.moi.places[_livre]!.endroit, 'b');
      expect(proposees, <String>['b']);
    });
  });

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
        expect(dessus.place, isNull);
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

  test('le compte finit par ne pas repondre : la page tournee pendant '
      'l attente se garde ici, sans autre geste', () {
    fakeAsync((FakeAsync async) {
      final Completer<void> attente = compte.attente = Completer<void>();
      final (ProviderContainer c, ControleurCarnet carnet) = ouvrir(async);
      carnet.ouvrir(_livre)
        ..tourner()
        ..garder(_place('a'));
      async.elapse(const Duration(seconds: 20));
      expect(endroit(c), isNull, reason: 'on attend encore sa reponse');
      compte.panne = true;
      attente.complete();
      async.flushMicrotasks();
      expect(endroit(c), 'a');
      expect('${disque(async)}', contains('endroit: a'));
    });
  });

  test('pendant qu on attend le compte, les pages suivantes ne lui redemandent '
      'rien', () {
    fakeAsync((FakeAsync async) {
      Duration plusTard = Duration.zero;
      final (_, ControleurCarnet carnet) = ouvrir(
        async,
        heure: () => DateTime.now().add(plusTard),
      );
      final LectureOuverte livre = carnet.ouvrir(_livre);
      async.flushMicrotasks();
      plusTard = const Duration(minutes: 20);
      compte.appels.clear();
      final Completer<void> attente = compte.attente = Completer<void>();
      for (final String page in <String>['a', 'b', 'c']) {
        livre
          ..tourner()
          ..garder(_place(page));
        async.elapse(const Duration(seconds: 1));
      }
      compte.attente = null;
      attente.complete();
      async.flushMicrotasks();
      expect(compte.appels, hasLength(1));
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
          expect(compte.envois.single.places, hasLength(2));
        });
      },
    );
  });
}
