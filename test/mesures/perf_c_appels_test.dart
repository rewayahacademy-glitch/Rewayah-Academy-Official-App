// PERF-C (directeur, 29/11/2026 : « il faut penser au jour ou on va ouvrir et
// qu'on aura plusieurs personnes de la direction qui travaillent en meme
// temps ») : combien d'appels au serveur un onglet laisse ouvert fait-il, vu
// puis cache ? Chaque faux compte ce qui partirait au serveur.
//
// Releve de production (journaux de la passerelle, 28-29/11/2026, un compte de
// la direction, onglet laisse ouvert de 06 h a 10 h UTC sans geste) : 60
// lectures des signalements par heure, 20 de toute la messagerie, 10 des
// non-lus, 10 d'un fil, 6 des photos (et 11 URL signees a chaque fois).

import 'dart:async';

// fake_async vient avec flutter_test (version fixee par le SDK).
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/alertes/alerte.dart';
import 'package:rewayah_academy/core/alertes/alertes_supabase.dart';
import 'package:rewayah_academy/core/alertes/port_alertes.dart';
import 'package:rewayah_academy/core/appairage/service_avatar.dart';
import 'package:rewayah_academy/core/candidature/entretien_candidat.dart';
import 'package:rewayah_academy/core/candidature/entretiens_temps_reel.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/communications/veille_messages.dart';
import 'package:rewayah_academy/core/communications/visibilite_onglet.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/features/candidature/messages_candidat.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

/// Une visibilite pilotee par le test (vue par defaut).
class _Visibilite implements PortVisibilite {
  // Ferme avec le test.
  // ignore: close_sinks
  final StreamController<bool> flux = StreamController<bool>.broadcast();
  bool vue = true;

  @override
  bool get visible => vue;

  @override
  Stream<bool> changements() => flux.stream;

  void changer(bool v) {
    vue = v;
    flux.add(v);
  }
}

/// Le vrai adaptateur des alertes, sur un appel RPC qui compte.
class _RpcCompte {
  int appels = 0;

  Future<Object?> appel(String fonction, Map<String, dynamic> _) async {
    expect(fonction, 'signalements_ouverts_direction');
    appels += 1;
    return const <Object?>[];
  }
}

class _CompteursComptes implements PortCompteurs {
  int lectures = 0;

  @override
  Future<CompteursGestion> lire() async {
    lectures += 1;
    return const CompteursGestion(aDecider: 2);
  }
}

class _PhotosComptees implements PortPhotos {
  int lectures = 0;
  int signatures = 0;

  @override
  Future<Map<String, SourcePhoto>> sources(List<String> profileIds) async {
    lectures += 1;
    return <String, SourcePhoto>{
      for (final String id in profileIds)
        id: SourcePhoto(seau: 'avatars', cle: '$id/1.jpg'),
    };
  }

  @override
  Future<String> urlSignee(String seau, String cle) async {
    signatures += 1;
    return 'https://signee.test/$seau/$cle?$signatures';
  }

  @override
  Future<String> televerser({
    required String profileId,
    required String seau,
    required PhotoEnfant photo,
  }) async => '$profileId/1.${photo.extension}';

  @override
  Future<SourcePhoto?> poserMaPhoto(String? cle) async => null;

  @override
  Future<SourcePhoto?> poserPhotoEleve(String eleveId, String? cle) async =>
      null;

  @override
  Future<SourcePhoto?> poserPhotoCandidat(String? cle) async => null;

  @override
  Future<bool> peutPoserMaPhoto() async => false;
}

/// Un port des messages qui sait lire les non-lus seuls, et compte les deux
/// lectures.
class _MessagesComptes extends MessagesMetierIndisponibles
    implements LectureNonLus {
  int completes = 0;
  int legeres = 0;

  @override
  Future<List<ResumeFil>> fils() async {
    completes += 1;
    return const <ResumeFil>[];
  }

  @override
  Future<List<NonLusFil>> nonLus() async {
    legeres += 1;
    return const <NonLusFil>[
      NonLusFil(
        filId: 'f1',
        type: TypeObjetLie.candidature,
        objetId: 'c1',
        nonLus: 2,
      ),
      NonLusFil(
        filId: 'f2',
        type: TypeObjetLie.candidature,
        objetId: 'c1',
        nonLus: 1,
      ),
    ];
  }
}

class _EntretienCompte implements PortEntretienCandidat {
  int lectures = 0;

  @override
  Future<List<CreneauOuvert>> creneaux() async => const <CreneauOuvert>[];

  @override
  Future<IssueReservation> reserver({
    required String creneau,
    required int version,
    required String cle,
  }) => throw const CapaciteIndisponible('test');

  @override
  Future<MonEntretien?> monEntretien() async {
    lectures += 1;
    return null;
  }
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('signalements de la direction (alertesProvider)', () {
    ({int vue, int cache, int retour}) mesurer() {
      late ({int vue, int cache, int retour}) m;
      fakeAsync((FakeAsync temps) {
        final _RpcCompte rpc = _RpcCompte();
        final _Visibilite visibilite = _Visibilite();
        final ProviderContainer c = ProviderContainer(
          overrides: <Override>[
            portAlertesProvider.overrideWithValue(AlertesSupabase(rpc.appel)),
            portVisibiliteProvider.overrideWithValue(visibilite),
          ],
        );
        c.listen(alertesProvider, (_, _) {});
        temps.flushMicrotasks();
        final int depart = rpc.appels;
        temps.elapse(const Duration(hours: 1));
        final int vue = rpc.appels - depart;
        visibilite.changer(false);
        temps.flushMicrotasks();
        final int avantCache = rpc.appels;
        temps.elapse(const Duration(hours: 1));
        final int cache = rpc.appels - avantCache;
        visibilite.changer(true);
        temps.flushMicrotasks();
        final int retour = rpc.appels - avantCache - cache;
        // La valeur lue avant reste servie pendant que l'onglet est cache.
        expect(c.read(alertesProvider).hasValue, isTrue);
        c.dispose();
        m = (vue: vue, cache: cache, retour: retour);
      });
      return m;
    }

    test('vu : une lecture par minute ; cache : aucune ; retour : une '
        'lecture tout de suite', () {
      final ({int vue, int cache, int retour}) m = mesurer();
      // AVANT : 60 par heure, que l'onglet soit vu ou cache.
      expect(m.vue, 60);
      expect(m.cache, 0);
      expect(m.retour, 1);
    });

    test('une source indisponible n est pas redemandee a chaque retour', () {
      fakeAsync((FakeAsync temps) {
        int appels = 0;
        final _Visibilite visibilite = _Visibilite();
        final ProviderContainer c = ProviderContainer(
          overrides: <Override>[
            portAlertesProvider.overrideWithValue(
              AlertesSupabase((String _, Map<String, dynamic> _) async {
                appels += 1;
                throw const CapaciteIndisponible('refus');
              }),
            ),
            portVisibiliteProvider.overrideWithValue(visibilite),
          ],
        );
        c.listen(alertesProvider, (_, _) {});
        // Riverpod relance seul un fournisseur en echec, quelques fois, puis
        // s'arrete (comportement d'avant, inchange) : on mesure apres.
        temps.elapse(const Duration(hours: 1));
        final int apresRelances = appels;
        expect(c.read(alertesProvider).hasError, isTrue);
        for (int i = 0; i < 5; i++) {
          visibilite.changer(false);
          temps.elapse(const Duration(seconds: 1));
          visibilite.changer(true);
          temps.elapse(const Duration(seconds: 1));
        }
        temps.elapse(const Duration(hours: 1));
        // Les retours sur l'onglet ne redemandent rien.
        expect(appels, apresRelances);
        c.dispose();
      });
    });

    test('l ordre de lecture reste celui de trierAlertes', () {
      fakeAsync((FakeAsync temps) {
        final ProviderContainer c = ProviderContainer(
          overrides: <Override>[
            portAlertesProvider.overrideWithValue(
              AlertesSupabase((String _, Map<String, dynamic> _) async {
                return const <Object?>[];
              }),
            ),
          ],
        );
        c.listen(alertesProvider, (_, _) {});
        temps.flushMicrotasks();
        expect(c.read(alertesProvider).value, const <Alerte>[]);
        c.dispose();
      });
    });
  });

  test('compteurs de la barre : relus chaque minute vue, jamais cachee, une '
      'fois au retour', () {
    fakeAsync((FakeAsync temps) {
      final _CompteursComptes port = _CompteursComptes();
      final _Visibilite visibilite = _Visibilite();
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          portCompteursProvider.overrideWithValue(port),
          portVisibiliteProvider.overrideWithValue(visibilite),
        ],
      );
      c.listen(compteursGestionProvider, (_, _) {});
      temps.flushMicrotasks();
      expect(port.lectures, 1);
      temps.elapse(const Duration(minutes: 10));
      expect(port.lectures, 11);
      visibilite.changer(false);
      temps.elapse(const Duration(hours: 1));
      // AVANT : 60 lectures de plus pour cette heure cachee.
      expect(port.lectures, 11);
      visibilite.changer(true);
      temps.elapse(const Duration(seconds: 1));
      expect(port.lectures, 12);
      expect(c.read(compteursGestionProvider).value?.aDecider, 2);
      c.dispose();
    });
  });

  test('photo : l URL se renouvelle a 9 minutes vue ; cachee, au retour '
      'seulement', () {
    fakeAsync((FakeAsync temps) {
      final _PhotosComptees port = _PhotosComptees();
      final _Visibilite visibilite = _Visibilite();
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          portPhotosProvider.overrideWithValue(port),
          portVisibiliteProvider.overrideWithValue(visibilite),
        ],
      );
      c.listen(photoPersonneProvider('p1'), (_, _) {});
      temps.flushMicrotasks();
      expect(port.signatures, 1);
      temps.elapse(const Duration(minutes: 9));
      expect(port.signatures, 2);
      visibilite.changer(false);
      temps.elapse(const Duration(hours: 1));
      // AVANT : 6 a 7 lectures et URL signees de plus pour cette heure.
      expect(port.signatures, 2);
      expect(port.lectures, 2);
      visibilite.changer(true);
      temps.elapse(const Duration(seconds: 1));
      expect(port.signatures, 3);
      expect(
        c.read(photoPersonneProvider('p1')).value,
        'https://signee.test/avatars/p1/1.jpg?3',
      );
      c.dispose();
    });
  });

  test('non-lus du candidat : la lecture legere, jamais toute la messagerie, '
      'meme nombre de messages', () async {
    final _MessagesComptes port = _MessagesComptes();
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[portMessagesMetierProvider.overrideWithValue(port)],
    );
    addTearDown(c.dispose);
    c.listen(messagesNonLusCandidatProvider, (_, _) {});
    expect(await c.read(messagesNonLusCandidatProvider.future), 3);
    // AVANT : une lecture complete (`com_lister_fils`) par lecture du nombre.
    expect(port.completes, 0);
    expect(port.legeres, 1);

    c.read(etatVeilleMessagesProvider.notifier).relire();
    await c.read(messagesNonLusCandidatProvider.future);
    expect(port.completes, 0);
    expect(port.legeres, 2);
  });

  group('veille des entretiens', () {
    ({ProviderContainer c, _EntretienCompte port}) monter(
      StreamController<void> signal,
      _Visibilite visibilite,
    ) {
      final _EntretienCompte port = _EntretienCompte();
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          portEntretienCandidatProvider.overrideWithValue(port),
          sourceSignalEntretiensProvider.overrideWithValue(() => signal.stream),
          portVisibiliteProvider.overrideWithValue(visibilite),
          hasardEntretiensProvider.overrideWithValue(() => 0.5),
        ],
      );
      c
        ..listen(veilleEntretiensProvider, (_, _) {})
        ..listen(monEntretienProvider, (_, _) {});
      return (c: c, port: port);
    }

    test('une rafale de vingt signaux : une relecture, apres un instant', () {
      fakeAsync((FakeAsync temps) {
        final StreamController<void> signal =
            StreamController<void>.broadcast();
        final _Visibilite visibilite = _Visibilite();
        final ({ProviderContainer c, _EntretienCompte port}) m = monter(
          signal,
          visibilite,
        );
        temps.flushMicrotasks();
        expect(m.port.lectures, 1);
        for (int i = 0; i < 20; i++) {
          signal.add(null);
        }
        temps.flushMicrotasks();
        // L'instant tire au hasard n'est pas encore passe.
        expect(m.port.lectures, 1);
        temps.elapse(const Duration(seconds: 2));
        // AVANT : vingt relectures, toutes a la meme seconde.
        expect(m.port.lectures, 2);
        m.c.dispose();
        unawaited(signal.close());
      });
    });

    test('onglet cache : rien n est relu ; le retour relit une fois', () {
      fakeAsync((FakeAsync temps) {
        final StreamController<void> signal =
            StreamController<void>.broadcast();
        final _Visibilite visibilite = _Visibilite();
        final ({ProviderContainer c, _EntretienCompte port}) m = monter(
          signal,
          visibilite,
        );
        temps.flushMicrotasks();
        visibilite.changer(false);
        for (int i = 0; i < 5; i++) {
          signal.add(null);
          temps.elapse(const Duration(minutes: 5));
        }
        expect(m.port.lectures, 1);
        visibilite.changer(true);
        temps.elapse(const Duration(seconds: 2));
        expect(m.port.lectures, 2);
        m.c.dispose();
        unawaited(signal.close());
      });
    });
  });
}
