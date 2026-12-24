// PHOTOS-2a : une seule photo par personne, la meme partout.
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_avatar.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/photos/photos_supabase.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';

import '../../support/harnais.dart';

class _FauxPort implements PortPhotos {
  _FauxPort(this.connues);

  final Map<String, SourcePhoto> connues;
  final List<String> posees = <String>[];
  int lectures = 0;

  @override
  Future<Map<String, SourcePhoto>> sources(List<String> profileIds) async {
    lectures++;
    return <String, SourcePhoto>{
      for (final String id in profileIds)
        if (connues[id] case final SourcePhoto s) id: s,
    };
  }

  @override
  Future<String> urlSignee(String seau, String cle) async =>
      'https://signee.test/$seau/$cle';

  @override
  Future<String> televerser({
    required String profileId,
    required String seau,
    required PhotoEnfant photo,
  }) async => '$profileId/1.${photo.extension}';

  @override
  Future<SourcePhoto?> poserMaPhoto(String? cle) async {
    posees.add(cle ?? '-');
    return null;
  }

  @override
  Future<SourcePhoto?> poserPhotoCandidat(String? cle) async => null;

  @override
  Future<bool> peutPoserMaPhoto() async => true;
}

void main() {
  test('la photo visible rend une URL signee de son seau', () async {
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[
        portPhotosProvider.overrideWithValue(
          _FauxPort(<String, SourcePhoto>{
            'hakim': const SourcePhoto(seau: 'avatars', cle: 'hakim/1.jpg'),
            'prof': const SourcePhoto(
              seau: 'photos_enseignants',
              cle: 'prof/1.jpg',
            ),
          }),
        ),
      ],
    );
    addTearDown(c.dispose);
    expect(
      await c.read(photoPersonneProvider('hakim').future),
      'https://signee.test/avatars/hakim/1.jpg',
    );
    expect(
      await c.read(photoPersonneProvider('prof').future),
      'https://signee.test/photos_enseignants/prof/1.jpg',
    );
  });

  // MOUSHAF-2312 (directeur, 23/12/2026) : l'avatar repassait par les initiales
  // a chaque page.
  testWidgets('d une page a l autre, la photo est deja la ; elle s oublie a '
      'la fin de sa validite', (WidgetTester tester) async {
    final _FauxPort port = _FauxPort(<String, SourcePhoto>{
      'hakim': const SourcePhoto(seau: 'avatars', cle: 'hakim/1.jpg'),
    });
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[portPhotosProvider.overrideWithValue(port)],
    );
    ProviderSubscription<AsyncValue<String?>> page() =>
        c.listen(photoPersonneProvider('hakim'), (_, _) {});

    final ProviderSubscription<AsyncValue<String?>> premiere = page();
    await tester.pump();
    await tester.pump();
    expect(premiere.read().value, isNotNull);
    premiere.close();
    // Entre deux pages, aucun ecran ne la montre.
    await tester.pump(const Duration(seconds: 1));
    final ProviderSubscription<AsyncValue<String?>> seconde = page();
    expect(seconde.read().value, isNotNull);
    expect(port.lectures, 1);
    seconde.close();
    // Au-dela de sa validite, elle n'est plus gardee.
    await tester.pump(dureeVieUrl + const Duration(seconds: 1));
    final ProviderSubscription<AsyncValue<String?>> tard = page();
    await tester.pump();
    await tester.pump();
    expect(port.lectures, 2);
    tard.close();
    c.dispose();
  });

  test(
    'sans photo, ou sans le droit de la voir : rien (les initiales)',
    () async {
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          portPhotosProvider.overrideWithValue(
            _FauxPort(<String, SourcePhoto>{
              'sans': const SourcePhoto(seau: 'avatars'),
            }),
          ),
        ],
      );
      addTearDown(c.dispose);
      expect(await c.read(photoPersonneProvider('sans').future), isNull);
      expect(await c.read(photoPersonneProvider('invisible').future), isNull);
    },
  );

  test('par defaut, aucun port branche : les initiales', () async {
    final ProviderContainer c = ProviderContainer();
    addTearDown(c.dispose);
    expect(await c.read(photoPersonneProvider('x').future), isNull);
  });

  test('l URL est relue avant les 600 s du serveur', () {
    expect(dureeVieUrl.inSeconds, lessThan(dureeUrlPhotoSecondes));
  });

  test('les lignes du serveur, et rien d autre', () {
    final Map<String, SourcePhoto> l = PhotosSupabase.lignes(<dynamic>[
      <String, dynamic>{'profile_id': 'a', 'seau': 'avatars', 'cle': 'a/1.jpg'},
      <String, dynamic>{'profile_id': 'b', 'seau': 'avatars', 'cle': null},
      <String, dynamic>{'seau': 'avatars'},
    ]);
    expect(l.keys, <String>['a', 'b']);
    expect(l['a']!.cle, 'a/1.jpg');
    expect(l['b']!.cle, isNull);
    expect(PhotosSupabase.lignes(null), isEmpty);
  });

  test('le nom de fichier se deduit des premiers octets', () {
    expect(
      nomFichierDepuisOctets(Uint8List.fromList(<int>[0x89, 0x50, 0x4e, 0x47])),
      'photo.png',
    );
    expect(
      nomFichierDepuisOctets(Uint8List.fromList(<int>[0xff, 0xd8, 0xff, 0xe0])),
      'photo.jpg',
    );
    expect(
      nomFichierDepuisOctets(
        Uint8List.fromList(<int>[
          0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50, //
        ]),
      ),
      'photo.webp',
    );
    expect(
      nomFichierDepuisOctets(
        Uint8List.fromList(<int>[0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70]),
      ),
      'photo.heic',
    );
  });

  // Sans serveur, aucun geste ; une lecture en erreur n'est jamais un oui, et
  // elle n'est pas retentee seule.
  test('sans serveur, on ne peut pas poser sa photo', () async {
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(
            const SessionState(
              resolue: true,
              role: AppRole.guardian,
              profileId: 'moi',
              accountStatus: AccountStatus.active,
            ),
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    expect(await const PhotosNeutres().peutPoserMaPhoto(), isFalse);
    final ProviderSubscription<AsyncValue<bool>> abonnement = c.listen(
      peutPoserMaPhotoProvider,
      (_, _) {},
    );
    addTearDown(abonnement.close);
    expect(await c.read(peutPoserMaPhotoProvider.future), isFalse);
  });

  test('la capacite servie par le port est rendue telle quelle', () async {
    final ProviderContainer c = ProviderContainer(
      overrides: <Override>[
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(
            const SessionState(
              resolue: true,
              role: AppRole.guardian,
              profileId: 'moi',
              accountStatus: AccountStatus.active,
            ),
          ),
        ),
        portPhotosProvider.overrideWithValue(
          _FauxPort(const <String, SourcePhoto>{}),
        ),
      ],
    );
    addTearDown(c.dispose);
    final ProviderSubscription<AsyncValue<bool>> abonnement = c.listen(
      peutPoserMaPhotoProvider,
      (_, _) {},
    );
    addTearDown(abonnement.close);
    expect(await c.read(peutPoserMaPhotoProvider.future), isTrue);
  });
}
