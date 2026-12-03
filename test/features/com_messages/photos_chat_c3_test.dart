// C3 PHOTOS DU CHAT (03/12/2026) : constat du directeur en production, « les
// photos envoyees sur le chat ne s'affichent plus », ni chez l'expediteur ni
// chez le destinataire. Le serveur rend les adresses signees, mais le
// navigateur ne lit plus l'objet du stockage : miniature ET image complete
// echouent, la bulle restait un aplat de couleur.
//
// Ces tests reproduisent cet echec (des octets illisibles a la place de
// l'adresse, comme un GET refuse) et prouvent que la bulle peint l'image avec
// les octets lus par le serveur ; et que l'adaptateur les demande en UN appel
// groupe par fil, garde en memoire, sans boucle (consigne 29).

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/image_bulle.dart';
import 'package:rewayah_academy/core/communications/libelles_communication_slang.dart';
import 'package:rewayah_academy/core/communications/textes_fil_communication.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/com_messages/images_du_fil.dart';
import 'package:rewayah_academy/features/com_messages/messages_metier_supabase.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

import '../../support/hote_theme.dart';
import '../../support/image_png.dart';

const ImageMessage _image = ImageMessage(
  id: 'img-c3',
  largeur: 800,
  hauteur: 600,
  couleurMoyenne: '#a1b2c3',
);

/// Une adresse que le navigateur ne lit pas : des octets illisibles.
AdresseImage _illisible(String url) => AdresseImage(
  url: url,
  expireLe: DateTime.utc(2099),
  octets: Uint8List.fromList(<int>[1, 2, 3, 4]),
);

Future<void> _laisserCharger(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// L'image peinte porte-t-elle les octets [png] ?
bool _peint(WidgetTester tester, Uint8List png) {
  for (final Image i in tester.widgetList<Image>(find.byType(Image))) {
    final ImageProvider<Object> p = i.image is ResizeImage
        ? (i.image as ResizeImage).imageProvider
        : i.image;
    if (p is MemoryImage && p.bytes.length == png.length) return true;
  }
  return false;
}

void main() {
  late Uint8List png;

  setUpAll(() async {
    png = await fabriquerPng(160, 100);
  });

  group('la bulle', () {
    Widget bulle({
      required Future<AdresseImage?> Function() repli,
      Future<AdresseImage?> Function()? secours,
      bool introuvable = false,
    }) => hoteTheme(
      Center(
        child: ImageDeBulle(
          image: _image,
          taille: const TailleImageBulle(200, 150),
          adresse: introuvable ? null : _illisible('miniature-refusee'),
          adresseIntrouvable: introuvable,
          repli: repli,
          secours: secours,
        ),
      ),
    );

    testWidgets('sans secours, miniature et image refusees : rien ne se peint '
        '(le constat du directeur)', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      await tester.pumpWidget(
        bulle(repli: () async => _illisible('complete-refusee')),
      );
      await _laisserCharger(tester);
      expect(_peint(tester, png), isFalse);
    });

    testWidgets('miniature refusee : les octets du serveur la remplacent, '
        'une seule demande, sans repli', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      int secours = 0;
      int replis = 0;
      await tester.pumpWidget(
        bulle(
          repli: () async {
            replis++;
            return _illisible('complete-refusee');
          },
          secours: () async {
            secours++;
            return AdresseImage(
              url: 'octets:m:img-c3',
              expireLe: DateTime.utc(2099),
              octets: png,
            );
          },
        ),
      );
      await _laisserCharger(tester);
      expect(secours, 1);
      expect(replis, 0);
      expect(_peint(tester, png), isTrue);
    });

    testWidgets('aucune miniature et image complete refusee : le secours '
        'peint l\'image', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      int secours = 0;
      await tester.pumpWidget(
        bulle(
          introuvable: true,
          repli: () async => _illisible('complete-refusee'),
          secours: () async {
            secours++;
            return AdresseImage(
              url: 'octets:c:img-c3',
              expireLe: DateTime.utc(2099),
              octets: png,
            );
          },
        ),
      );
      await _laisserCharger(tester);
      expect(secours, 1);
      expect(_peint(tester, png), isTrue);
    });

    testWidgets('secours vide : on essaie le repli, puis on s\'arrete '
        '(aucune boucle)', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      int secours = 0;
      int replis = 0;
      await tester.pumpWidget(
        bulle(
          repli: () async {
            replis++;
            return _illisible('complete-refusee');
          },
          secours: () async {
            secours++;
            return null;
          },
        ),
      );
      await _laisserCharger(tester);
      await _laisserCharger(tester);
      expect(secours, 1);
      expect(replis, 1);
      expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
    });
  });

  group('le fil, chez l\'expediteur et chez le destinataire', () {
    for (final bool deSoi in <bool>[true, false]) {
      testWidgets(deSoi ? 'ma photo se peint' : 'la photo recue se peint', (
        WidgetTester tester,
      ) async {
        fixerVue(tester, const Size(1440, 900));
        final _SourceRefusee source = _SourceRefusee(png);
        await tester.pumpWidget(
          hoteTheme(
            FilDiscussion(
              messages: <MessageFil>[
                MessageFil(
                  id: 'm-1',
                  auteur: deSoi ? 'Vous' : 'Amina',
                  texte: '[image]',
                  horodatage: '10:00',
                  deSoi: deSoi,
                  instant: DateTime.utc(2026, 12, 3, 10),
                  image: _image,
                ),
              ],
              textes: textesFilCommunication(),
              onEnvoyer: (String _) async {},
              images: source,
              deuxChoixPhoto: false,
            ),
            defilant: false,
          ),
        );
        await _laisserCharger(tester);
        expect(source.octetsDemandes, <String>['img-c3']);
        expect(_peint(tester, png), isTrue);
      });
    }
  });

  group('l\'adaptateur', () {
    const String fil = '7c400000-0000-4000-8000-0000000000c3';
    String id(int n) =>
        '7c400000-0000-4000-8000-${n.toString().padLeft(12, '0')}';

    MessagesMetierSupabase port(List<Map<String, dynamic>> appels) =>
        MessagesMetierSupabase(
          (String f, Map<String, dynamic> p) async => <String, dynamic>{},
          libelles: const LibellesCommunicationSlang(),
          fonctions: (String f, Map<String, dynamic> corps) async {
            appels.add(<String, dynamic>{'fonction': f, ...corps});
            final List<Object?> ids = corps['image_ids'] is List
                ? corps['image_ids'] as List<Object?>
                : <Object?>[corps['image_id']];
            return <String, dynamic>{
              'images': <Map<String, dynamic>>[
                for (final Object? i in ids)
                  <String, dynamic>{
                    'id': i,
                    'mime': 'image/webp',
                    'octets_base64': base64Encode(<int>[7, 8, 9]),
                  },
              ],
            };
          },
        );

    test('trois bulles en echec : UN appel groupe, puis la memoire', () async {
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final MessagesMetierSupabase p = port(appels);
      final List<AdresseImage?> lues = await Future.wait(
        <Future<AdresseImage?>>[
          p.octetsMiniature(fil, id(1)),
          p.octetsMiniature(fil, id(2)),
          p.octetsMiniature(fil, id(3)),
        ],
      );
      expect(appels, hasLength(1));
      expect(appels.single['fonction'], 'message-images-lecture');
      expect(appels.single['octets'], isTrue);
      expect(appels.single['image_ids'], <String>[id(1), id(2), id(3)]);
      expect(lues.every((AdresseImage? a) => a?.octets?.length == 3), isTrue);
      // La bulle revient a l'ecran : rien n'est redemande.
      await p.octetsMiniature(fil, id(2));
      expect(appels, hasLength(1));
    });

    test('au plus 12 par appel', () async {
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final MessagesMetierSupabase p = port(appels);
      await Future.wait(<Future<AdresseImage?>>[
        for (int n = 1; n <= 13; n++) p.octetsMiniature(fil, id(n)),
      ]);
      expect(appels, hasLength(2));
      expect((appels[0]['image_ids'] as List<Object?>).length, 12);
      expect((appels[1]['image_ids'] as List<Object?>).length, 1);
    });

    test('l\'image complete : un appel par image_id, garde ensuite', () async {
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final MessagesMetierSupabase p = port(appels);
      final AdresseImage? a = await p.octetsImage(fil, id(5));
      await p.octetsImage(fil, id(5));
      expect(a?.octets, Uint8List.fromList(<int>[7, 8, 9]));
      expect(appels, hasLength(1));
      expect(appels.single['image_id'], id(5));
      expect(appels.single['octets'], isTrue);
    });

    test('un echec du serveur rend null et ne reste pas en memoire', () async {
      int appels = 0;
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) async {
          appels++;
          throw StateError('hors ligne');
        },
      );
      expect(await p.octetsMiniature(fil, id(1)), isNull);
      expect(await p.octetsMiniature(fil, id(1)), isNull);
      expect(appels, 2);
    });

    test('la source du fil passe par le port', () async {
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final SourceImagesPort source = SourceImagesPort(port(appels), fil);
      expect(source, isA<SecoursImagesFil>());
      expect((await source.octetsMiniature(id(4)))?.octets, isNotNull);
      // Un port sans secours rend null, sans erreur.
      const SourceImagesPort neutre = SourceImagesPort(
        MessagesMetierIndisponibles(),
        fil,
      );
      expect(await neutre.octetsMiniature(id(4)), isNull);
    });
  });
}

/// Une source dont les adresses ne se lisent pas (comme le GET refuse du
/// navigateur), mais dont le serveur rend les octets.
class _SourceRefusee implements SourceImagesFil, SecoursImagesFil {
  _SourceRefusee(this.png);

  final Uint8List png;
  final List<String> octetsDemandes = <String>[];

  @override
  Future<Map<String, AdresseImage>> miniatures({bool frais = false}) async =>
      <String, AdresseImage>{'img-c3': _illisible('miniature-refusee')};

  @override
  Future<AdresseImage?> image(String imageId) async =>
      _illisible('complete-refusee');

  @override
  Future<AdresseImage?> octetsMiniature(String imageId) async {
    octetsDemandes.add(imageId);
    return AdresseImage(
      url: 'octets:m:$imageId',
      expireLe: DateTime.utc(2099),
      octets: png,
    );
  }

  @override
  Future<AdresseImage?> octetsImage(String imageId) async => null;
}
