// C3 PHOTOS DU CHAT (03/12/2026) : constat du directeur en production, « les
// photos envoyees sur le chat ne s'affichent plus », ni chez l'expediteur ni
// chez le destinataire. Le serveur rend les adresses signees, mais le
// navigateur ne lit plus l'objet du stockage : miniature ET image complete
// echouent, la bulle restait un aplat de couleur.
//
// Ces tests reproduisent cet echec (des octets illisibles ou une adresse qui
// ne repond pas, comme un GET refuse) et prouvent que la bulle peint l'image
// avec les octets lus par le serveur ; que l'adaptateur les demande en UN
// appel groupe par fil, garde en memoire, sans boucle (consigne 29) ; et les
// correctifs de la revue du 03/12 (photo arrivee fil ouvert, lecture pendante,
// image au-dela des 200 recentes, octets illisibles, vides retenus, compte).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_test;
import 'package:rewayah_academy/core/communications/apercu_image.dart';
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

AdresseImage _octets(String url, Uint8List octets) =>
    AdresseImage(url: url, expireLe: DateTime.utc(2099), octets: octets);

Future<void> _laisserCharger(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Une image peinte sous [dans] porte-t-elle les octets [png] ?
bool _peint(WidgetTester tester, Uint8List png, {Finder? dans}) {
  final Finder images = dans == null
      ? find.byType(Image)
      : find.descendant(of: dans, matching: find.byType(Image));
  for (final Image i in tester.widgetList<Image>(images)) {
    final ImageProvider<Object> p = i.image is ResizeImage
        ? (i.image as ResizeImage).imageProvider
        : i.image;
    if (p is MemoryImage && p.bytes.length == png.length) return true;
  }
  return false;
}

/// Un client HTTP dont les reponses n'arrivent jamais : une image du reseau
/// qui reste pendante, sans erreur.
class _ClientPendant implements HttpClient {
  @override
  bool autoUncompress = false;

  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      Completer<HttpClientRequest>().future;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      Completer<HttpClientRequest>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
      Future<AdresseImage?> Function()? secoursComplet,
      AdresseImage? adresse,
      bool introuvable = false,
    }) => hoteTheme(
      Center(
        child: ImageDeBulle(
          image: _image,
          taille: const TailleImageBulle(200, 150),
          adresse:
              adresse ?? (introuvable ? null : _illisible('miniature-refusee')),
          adresseIntrouvable: introuvable,
          repli: repli,
          secours: secours,
          secoursComplet: secoursComplet,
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
            return _octets('octets:m:img-c3', png);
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
            return _octets('octets:c:img-c3', png);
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

    testWidgets('revue 4 : secours de la miniature vide (au-dela des 200 '
        'recentes) : l\'image complete du serveur, une fois', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      int completes = 0;
      int replis = 0;
      await tester.pumpWidget(
        bulle(
          repli: () async {
            replis++;
            return _illisible('complete-refusee');
          },
          secours: () async => null,
          secoursComplet: () async {
            completes++;
            return _octets('octets:c:img-c3', png);
          },
        ),
      );
      await _laisserCharger(tester);
      expect(completes, 1);
      expect(replis, 0);
      expect(_peint(tester, png), isTrue);
    });

    testWidgets('revue 2 : photo arrivee fil ouvert (introuvable, puis '
        'adresse, puis repli en echec) : la photo s\'affiche', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      final Completer<AdresseImage?> repli = Completer<AdresseImage?>();
      int secours = 0;
      Widget monter({required bool introuvable}) => bulle(
        introuvable: introuvable,
        adresse: introuvable ? null : _illisible('miniature-arrivee'),
        repli: () => repli.future,
        secours: () async {
          secours++;
          return _octets('octets:m:img-c3', png);
        },
      );
      // La liste des miniatures ne connait pas encore la photo : le repli part.
      await tester.pumpWidget(monter(introuvable: true));
      await tester.pump();
      await tester.pump();
      // La liste relue la connait : son adresse arrive (et ne se lit pas).
      await tester.pumpWidget(monter(introuvable: false));
      await _laisserCharger(tester);
      // Le repli revient, illisible lui aussi.
      repli.complete(_illisible('complete-refusee'));
      await _laisserCharger(tester);
      await _laisserCharger(tester);
      expect(secours, 1);
      expect(_peint(tester, png), isTrue);
      expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
    });

    testWidgets('revue 3 : une image qui ne repond jamais compte comme en '
        'echec apres 6 s, et le secours la remplace', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      debugNetworkImageHttpClientProvider = _ClientPendant.new;
      try {
        int secours = 0;
        await tester.pumpWidget(
          bulle(
            adresse: AdresseImage(
              url: 'https://stockage.test/pendante.webp',
              expireLe: DateTime.utc(2099),
            ),
            repli: () async => null,
            secours: () async {
              secours++;
              return _octets('octets:m:img-c3', png);
            },
          ),
        );
        await tester.pump(const Duration(seconds: 5));
        expect(secours, 0, reason: 'avant 6 s, on attend encore');
        await tester.pump(const Duration(seconds: 2));
        await _laisserCharger(tester);
        expect(secours, 1);
        expect(_peint(tester, png), isTrue);
      } finally {
        debugNetworkImageHttpClientProvider = null;
      }
    });

    testWidgets('revue 6 : des octets de secours qui ne forment pas une '
        'image : source en echec, la suivante est essayee', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      int replis = 0;
      await tester.pumpWidget(
        bulle(
          repli: () async {
            replis++;
            return _octets('complete', png);
          },
          secours: () async => _illisible('octets:m:img-c3'),
        ),
      );
      await _laisserCharger(tester);
      await _laisserCharger(tester);
      expect(replis, 1);
      expect(_peint(tester, png), isTrue);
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

    testWidgets('revue 9 : l\'apercu en grand reprend les octets de miniature '
        'deja lus', (WidgetTester tester) async {
      fixerVue(tester, const Size(1440, 900));
      final _SourceRefusee source = _SourceRefusee(png, gardee: true);
      await tester.pumpWidget(
        hoteTheme(
          FilDiscussion(
            messages: <MessageFil>[
              MessageFil(
                id: 'm-1',
                auteur: 'Amina',
                texte: '[image]',
                horodatage: '10:00',
                deSoi: false,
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
      await tester.tap(find.byType(ImageDeBulle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _laisserCharger(tester);
      expect(find.byType(ApercuImage), findsOneWidget);
      expect(_peint(tester, png, dans: find.byType(ApercuImage)), isTrue);
    });
  });

  group('de bout en bout, sur le vrai adaptateur', () {
    const String fil = '7c400000-0000-4000-8000-0000000000c3';
    const String imageId = '7c400000-0000-4000-8000-0000000000a1';

    testWidgets('revue 4 et 5 : miniature refusee, image hors des 200 '
        'recentes : l\'image complete du serveur se peint, avec ce que le '
        'navigateur a vu', (WidgetTester tester) async {
      fixerVue(tester, const Size(1440, 900));
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final String b64 = base64Encode(png);
      final MessagesMetierSupabase port = MessagesMetierSupabase(
        (String f, Map<String, dynamic> p) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        // La lecture d'essai du navigateur : R2 repond 403.
        transport: http_test.MockClient(
          (http.Request _) async => http.Response('', 403),
        ),
        fonctions: (String f, Map<String, dynamic> corps) async {
          appels.add(<String, dynamic>{...corps});
          if (corps['octets'] == true) {
            // Au-dela des 200 plus recentes : aucune miniature en secours.
            if (corps['image_ids'] != null) {
              return <String, dynamic>{'images': <Object>[]};
            }
            return <String, dynamic>{
              'images': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': imageId,
                  'mime': 'image/png',
                  'octets_base64': b64,
                },
              ],
            };
          }
          return <String, dynamic>{
            'images': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': imageId,
                'url': 'https://r2.test/miniature-refusee.webp',
                'expire_dans_secondes': 3600,
              },
            ],
          };
        },
      );
      await tester.pumpWidget(
        hoteTheme(
          FilDiscussion(
            messages: <MessageFil>[
              MessageFil(
                id: 'm-1',
                auteur: 'Amina',
                texte: '[image]',
                horodatage: '10:00',
                deSoi: false,
                instant: DateTime.utc(2026, 12, 3, 10),
                image: const ImageMessage(
                  id: imageId,
                  largeur: 800,
                  hauteur: 600,
                ),
              ),
            ],
            textes: textesFilCommunication(),
            onEnvoyer: (String _) async {},
            images: SourceImagesPort(port, fil),
            deuxChoixPhoto: false,
          ),
          defilant: false,
        ),
      );
      for (int i = 0; i < 4; i++) {
        await _laisserCharger(tester);
      }
      final List<Map<String, dynamic>> octets = <Map<String, dynamic>>[
        for (final Map<String, dynamic> a in appels)
          if (a['octets'] == true) a,
      ];
      expect(octets, hasLength(2));
      expect(octets[0]['image_ids'], <String>[imageId]);
      expect(octets[1]['image_id'], imageId);
      expect(
        octets.every((Map<String, dynamic> a) => a['diag'] == 'http:403'),
        isTrue,
      );
      expect(_peint(tester, png), isTrue);
    });
  });

  group('l\'adaptateur', () {
    const String fil = '7c400000-0000-4000-8000-0000000000c3';
    String id(int n) =>
        '7c400000-0000-4000-8000-${n.toString().padLeft(12, '0')}';

    MessagesMetierSupabase port(
      List<Map<String, dynamic>> appels, {
      String? Function()? utilisateur,
      DateTime Function()? horloge,
      bool vide = false,
    }) => MessagesMetierSupabase(
      (String f, Map<String, dynamic> p) async => <String, dynamic>{},
      libelles: const LibellesCommunicationSlang(),
      utilisateur: utilisateur,
      horloge: horloge,
      fonctions: (String f, Map<String, dynamic> corps) async {
        appels.add(<String, dynamic>{'fonction': f, ...corps});
        if (vide) return <String, dynamic>{'images': <Object>[]};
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
      // L'apercu les reprend sans attendre (revue 9).
      expect(p.octetsMiniatureGardes(fil, id(2))?.octets?.length, 3);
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

    test('revue 7 : un echec du serveur rend null, retenu 2 min, puis '
        'redemande', () async {
      DateTime maintenant = DateTime.utc(2026, 12, 3, 22);
      int appels = 0;
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        horloge: () => maintenant,
        fonctions: (String f, Map<String, dynamic> corps) async {
          appels++;
          throw StateError('hors ligne');
        },
      );
      expect(await p.octetsMiniature(fil, id(1)), isNull);
      expect(await p.octetsMiniature(fil, id(1)), isNull);
      expect(appels, 1, reason: 'le defilement ne relance pas le serveur');
      maintenant = maintenant.add(const Duration(minutes: 3));
      expect(await p.octetsMiniature(fil, id(1)), isNull);
      expect(appels, 2);
    });

    test('revue 7 : une reponse vide est retenue de meme', () async {
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final MessagesMetierSupabase p = port(appels, vide: true);
      expect(await p.octetsImage(fil, id(1)), isNull);
      expect(await p.octetsImage(fil, id(1)), isNull);
      expect(appels, hasLength(1));
    });

    test('revue 8 : un autre compte ne recoit jamais les images gardees, '
        'et les lots en attente sont rendus vides', () async {
      String? compte = 'compte-a';
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final MessagesMetierSupabase p = port(appels, utilisateur: () => compte);
      await p.octetsMiniature(fil, id(1));
      expect(appels, hasLength(1));
      // Un lot part en attente, puis la personne se deconnecte.
      final Future<AdresseImage?> enAttente = p.octetsMiniature(fil, id(2));
      compte = null;
      expect(p.octetsMiniatureGardes(fil, id(1)), isNull);
      expect(await enAttente, isNull);
      // Un autre compte redemande au serveur.
      compte = 'compte-b';
      await p.octetsMiniature(fil, id(1));
      expect(
        appels.where((Map<String, dynamic> a) => a['octets'] == true),
        hasLength(greaterThanOrEqualTo(2)),
      );
    });

    test('revue 8 : des octets perimes (expireLe) sont relus', () async {
      DateTime maintenant = DateTime.utc(2026, 12, 3, 22);
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final MessagesMetierSupabase p = port(appels, horloge: () => maintenant);
      await p.octetsImage(fil, id(1));
      maintenant = maintenant.add(const Duration(hours: 13));
      await p.octetsImage(fil, id(1));
      expect(appels, hasLength(2));
    });

    test('la source du fil passe par le port', () async {
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final SourceImagesPort source = SourceImagesPort(port(appels), fil);
      expect(source, isA<SecoursImagesFil>());
      expect((await source.octetsMiniature(id(4)))?.octets, isNotNull);
      expect(source.miniatureGardee(id(4))?.octets, isNotNull);
      // Un port sans secours rend null, sans erreur.
      const SourceImagesPort neutre = SourceImagesPort(
        MessagesMetierIndisponibles(),
        fil,
      );
      expect(await neutre.octetsMiniature(id(4)), isNull);
      expect(neutre.miniatureGardee(id(4)), isNull);
    });
  });
}

/// Une source dont les adresses ne se lisent pas (comme le GET refuse du
/// navigateur), mais dont le serveur rend les octets.
class _SourceRefusee implements SourceImagesFil, SecoursImagesFil {
  _SourceRefusee(this.png, {this.gardee = false});

  final Uint8List png;
  final bool gardee;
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
    return _octets('octets:m:$imageId', png);
  }

  @override
  Future<AdresseImage?> octetsImage(String imageId) async => null;

  @override
  AdresseImage? miniatureGardee(String imageId) =>
      gardee ? _octets('octets:m:$imageId', png) : null;
}
