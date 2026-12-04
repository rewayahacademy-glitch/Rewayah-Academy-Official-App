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

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_test;
import 'package:rewayah_academy/core/communications/apercu_image.dart';
import 'package:rewayah_academy/core/communications/image_bulle.dart';
import 'package:rewayah_academy/core/communications/libelles_communication_slang.dart';
import 'package:rewayah_academy/core/communications/phrases_images.dart';
import 'package:rewayah_academy/core/communications/textes_fil_communication.dart';
import 'package:rewayah_academy/core/communications/trace_envoi_image.dart';
import 'package:rewayah_academy/core/fichiers/selecteur_image.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/observabilite/supervision.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/com_messages/images_du_fil.dart';
import 'package:rewayah_academy/features/com_messages/messages_metier_supabase.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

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

/// Une image est-elle vraiment peinte sous [dans] avec les octets [png] ?
/// Revue adverse finale 3 du 04/12, point 2 : une `Image` d'une `MemoryImage`
/// aux octets EGAUX a [png] (jamais leur seule longueur), dont la `RawImage`
/// porte une image decodee, et aucune phrase d'echec (`ImageDeBulle.cleEchec`)
/// sous [dans] (tout l'ecran sans [dans]). [echecAdmis] : seuls les tests ou
/// la phrase d'echec s'affiche, voulue, sous une miniature deja peinte.
bool _peint(
  WidgetTester tester,
  Uint8List png, {
  Finder? dans,
  bool echecAdmis = false,
}) {
  final Finder echec = dans == null
      ? find.byKey(ImageDeBulle.cleEchec)
      : find.descendant(of: dans, matching: find.byKey(ImageDeBulle.cleEchec));
  if (!echecAdmis && echec.evaluate().isNotEmpty) return false;
  final Finder images = find.byWidgetPredicate((Widget w) {
    if (w is! Image) return false;
    ImageProvider<Object> p = w.image;
    if (p is ResizeImage) p = p.imageProvider;
    return p is MemoryImage && listEquals(p.bytes, png);
  });
  final Finder portees = dans == null
      ? images
      : find.descendant(of: dans, matching: images);
  for (final Element e in portees.evaluate()) {
    final Finder brute = find.descendant(
      of: find.byElementPredicate((Element x) => x == e),
      matching: find.byWidgetPredicate(
        (Widget w) => w is RawImage && w.image != null,
      ),
    );
    if (brute.evaluate().isNotEmpty) return true;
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

    test('revue 7 : un vide prouve par le serveur est retenu 2 min, puis '
        'redemande', () async {
      DateTime maintenant = DateTime.utc(2026, 12, 3, 22);
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final MessagesMetierSupabase p = port(
        appels,
        vide: true,
        horloge: () => maintenant,
      );
      expect(await p.octetsMiniature(fil, id(1)), isNull);
      expect(await p.octetsMiniature(fil, id(1)), isNull);
      expect(appels, hasLength(1), reason: 'le defilement ne relance rien');
      maintenant = maintenant.add(const Duration(minutes: 3));
      expect(await p.octetsMiniature(fil, id(1)), isNull);
      expect(appels, hasLength(2));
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

  group('revue du 04/12, la bulle', () {
    Widget bulle({
      Future<AdresseImage?> Function()? repli,
      Future<AdresseImage?> Function()? secours,
      Future<AdresseImage?> Function()? secoursComplet,
      AdresseImage? adresse,
      bool introuvable = false,
      List<Override> surcharges = const <Override>[],
    }) => hoteTheme(
      ProviderScope(
        overrides: surcharges,
        child: Center(
          child: ImageDeBulle(
            image: _image,
            taille: const TailleImageBulle(300, 225),
            adresse:
                adresse ??
                (introuvable ? null : _illisible('miniature-refusee')),
            adresseIntrouvable: introuvable,
            repli: repli,
            secours: secours,
            secoursComplet: secoursComplet,
          ),
        ),
      ),
    );

    testWidgets('point 1 : le plafond du serveur (429) se dit sur la bulle, '
        'avec « Reessayer »', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      int completes = 0;
      await tester.pumpWidget(
        bulle(
          secours: () async => throw const EchecImage(RefusImage.limiteLecture),
          secoursComplet: () async {
            completes++;
            return null;
          },
        ),
      );
      await _laisserCharger(tester);
      expect(find.text(phraseRefusImage(RefusImage.limiteLecture)), findsOne);
      expect(find.text(t.commun.reessayer), findsOne);
      expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
      expect(completes, 0, reason: 'aucune image complete apres un refus');
    });

    testWidgets('point 2 : secours en erreur : ni image complete ni repli, '
        '« Reessayer » relit le seul secours et peint', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      int secours = 0;
      int completes = 0;
      int replis = 0;
      await tester.pumpWidget(
        bulle(
          secours: () async {
            secours++;
            if (secours == 1) throw const EchecImage(RefusImage.reseau);
            return _octets('octets:m:img-c3', png);
          },
          secoursComplet: () async {
            completes++;
            return null;
          },
          repli: () async {
            replis++;
            return null;
          },
        ),
      );
      await _laisserCharger(tester);
      expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
      expect(find.text(t.com.messages.images.affichageEchec), findsOne);
      expect((completes, replis), (0, 0));
      await tester.tap(find.text(t.commun.reessayer));
      await _laisserCharger(tester);
      expect(secours, 2);
      expect((completes, replis), (0, 0));
      expect(_peint(tester, png), isTrue);
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
    });

    testWidgets('point 2 : la bulle ne borne plus le futur du port : une '
        'reussite a 22 s est peinte', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      await tester.pumpWidget(
        bulle(
          introuvable: true,
          secours: () => Future<AdresseImage?>.delayed(
            const Duration(seconds: 22),
            () => _octets('octets:m:img-c3', png),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 21));
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
      expect(find.byKey(ImageDeBulle.cleReflet), findsOne);
      await tester.pump(const Duration(seconds: 1));
      await _laisserCharger(tester);
      expect(_peint(tester, png), isTrue);
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
    });

    testWidgets('point 2 : la troisieme image complete attend son tour dans '
        'la file du port (24 s) sans etre declaree en echec', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      const String fil = '7c400000-0000-4000-8000-0000000000c3';
      String id(int n) =>
          '7c400000-0000-4000-8000-${n.toString().padLeft(12, '0')}';
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) async {
          // Chaque image complete met 12 s a venir du serveur.
          await Future<void>.delayed(const Duration(seconds: 12));
          return <String, dynamic>{
            'images': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': corps['image_id'],
                'mime': 'image/png',
                'octets_base64': base64Encode(png),
              },
            ],
          };
        },
      );
      // Deux images completes occupent les deux places.
      unawaited(p.octetsImage(fil, id(1)));
      unawaited(p.octetsImage(fil, id(2)));
      await tester.pumpWidget(
        bulle(
          introuvable: true,
          secoursComplet: () => p.octetsImage(fil, id(3)),
        ),
      );
      await tester.pump();
      await tester.pump();
      for (int s = 0; s < 23; s++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await _laisserCharger(tester);
      expect(_peint(tester, png), isTrue);
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
    });

    testWidgets('point 2 : une bulle en echec reecoute le cache et peint les '
        'octets arrives apres son echec', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      final ValueNotifier<int> arrivees = ValueNotifier<int>(0);
      addTearDown(arrivees.dispose);
      AdresseImage? gardee;
      await tester.pumpWidget(
        hoteTheme(
          Center(
            child: ImageDeBulle(
              image: _image,
              taille: const TailleImageBulle(300, 225),
              adresseIntrouvable: true,
              secours: () async => throw const EchecImage(RefusImage.reseau),
              ecouteOctets: arrivees,
              octetsGardes: () => gardee,
            ),
          ),
        ),
      );
      await _laisserCharger(tester);
      expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
      gardee = _octets('octets:m:img-c3', png);
      arrivees.value += 1;
      await _laisserCharger(tester);
      expect(_peint(tester, png), isTrue);
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
    });

    testWidgets('point 3 (revue precedente) : un secours qui ne repond jamais '
        's\'arrete a la borne du port', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) =>
            Completer<Map<String, dynamic>>().future,
      );
      await tester.pumpWidget(
        bulle(
          introuvable: true,
          secoursComplet: () => p.octetsImage(
            '7c400000-0000-4000-8000-0000000000c3',
            '7c400000-0000-4000-8000-000000000003',
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byKey(ImageDeBulle.cleReflet), findsOne);
      // Revue finale du 04/12, point 2 : une image complete a la borne du
      // depot (90 s), plus 20 s.
      await tester.pump(AppDelais.requeteMax);
      await tester.pump();
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
      await tester.pump(AppDelais.depotImageMax - AppDelais.requeteMax);
      await tester.pump();
      expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
      expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
      // Verification du 04/12, point 3 : la place est rendue a sa borne dure.
      await tester.pump(AppDelais.finTardiveMax);
    });

    testWidgets('point 5 : au retour du reseau, la seule source en erreur '
        'est relue', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      final _ReseauReglable reseau = _ReseauReglable();
      addTearDown(reseau.fermer);
      int secours = 0;
      int completes = 0;
      await tester.pumpWidget(
        bulle(
          surcharges: <Override>[
            horsLigneProvider.overrideWith((Ref _) => reseau.horsLigne()),
          ],
          secours: () async {
            secours++;
            if (secours == 1) throw const EchecImage(RefusImage.reseau);
            return _octets('octets:m:img-c3', png);
          },
          secoursComplet: () async {
            completes++;
            return null;
          },
        ),
      );
      await _laisserCharger(tester);
      expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
      reseau.etat(true);
      await _laisserCharger(tester);
      expect(secours, 1);
      reseau.etat(false);
      await _laisserCharger(tester);
      expect(secours, 2);
      expect(completes, 0);
      expect(_peint(tester, png), isTrue);
    });

    testWidgets('point 9 : onglet cache, la minuterie de 6 s attend le '
        'retour au premier plan', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      debugNetworkImageHttpClientProvider = _ClientPendant.new;
      try {
        int secours = 0;
        await tester.pumpWidget(
          bulle(
            adresse: AdresseImage(
              url: 'https://stockage.test/lente.webp',
              expireLe: DateTime.utc(2099),
            ),
            secours: () async {
              secours++;
              return _octets('octets:m:img-c3', png);
            },
          ),
        );
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump(const Duration(seconds: 30));
        expect(secours, 0, reason: 'onglet cache : rien n\'est declare mort');
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 7));
        await _laisserCharger(tester);
        expect(secours, 1);
        expect(_peint(tester, png), isTrue);
      } finally {
        debugNetworkImageHttpClientProvider = null;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      }
    });

    testWidgets('point 9 : une miniature deja peinte reste a l\'ecran quand '
        'son adresse est renouvelee', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      // Un renouvellement : le meme objet, seule la requete signee change.
      const String objet = 'https://r2.test/fil/img-c3/miniature.webp';
      Widget monter(String signature) => bulle(
        adresse: _octets('$objet?X-Amz-Signature=$signature', png),
        secours: () async => null,
      );
      await tester.pumpWidget(monter('1'));
      await _laisserCharger(tester);
      expect(_peint(tester, png), isTrue);
      await tester.pumpWidget(monter('2'));
      await tester.pump();
      expect(
        find.byKey(
          const ValueKey<String>('miniature:$objet?X-Amz-Signature=1'),
        ),
        findsOne,
      );
      expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
      expect(find.byType(AnimatedOpacity), findsNothing);
    });

    testWidgets('point 7 (revue adverse) : une bulle en echec ne clignote pas '
        'au renouvellement de son adresse ; la phrase et « Reessayer » restent '
        'jusqu\'a ce que la nouvelle adresse soit peinte', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      const String objet = 'https://r2.test/fil/img-c3/miniature.webp';
      Widget monter(AdresseImage adresse) => bulle(
        adresse: adresse,
        secours: () async => throw const EchecImage(RefusImage.reseau),
      );
      await tester.pumpWidget(monter(_illisible('$objet?X-Amz-Signature=1')));
      await _laisserCharger(tester);
      expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
      // Nouvelle adresse, qui met du temps a venir du stockage : la phrase et
      // « Reessayer » restent, sans reflet, tant qu'elle n'est pas peinte.
      debugNetworkImageHttpClientProvider = _ClientPendant.new;
      try {
        await tester.pumpWidget(
          monter(
            AdresseImage(
              url: '$objet?X-Amz-Signature=2',
              expireLe: DateTime.utc(2099),
            ),
          ),
        );
        for (int i = 0; i < 5; i++) {
          expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
          expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
          await tester.pump(const Duration(seconds: 1));
        }
      } finally {
        debugNetworkImageHttpClientProvider = null;
      }
      // Une adresse qui se peint retire la phrase.
      await tester.pumpWidget(monter(_octets('$objet?X-Amz-Signature=3', png)));
      await _laisserCharger(tester);
      expect(_peint(tester, png), isTrue);
      expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
    });
  });

  group('revue du 04/12, l\'apercu en grand', () {
    Widget apercu({
      required Future<AdresseImage?> Function() complete,
      Future<AdresseImage?> Function()? secoursComplet,
    }) => hoteTheme(
      ApercuImage(
        image: _image,
        adresseComplete: complete,
        secoursComplet: secoursComplet,
      ),
      defilant: false,
    );

    testWidgets('point 4 : adresse en echec et aucune miniature : le secours '
        'complet peint l\'image', (WidgetTester tester) async {
      fixerVue(tester, const Size(1440, 900));
      int completes = 0;
      await tester.pumpWidget(
        apercu(
          complete: () async => throw const EchecImage(RefusImage.reseau),
          secoursComplet: () async {
            completes++;
            return _octets('octets:c:img-c3', png);
          },
        ),
      );
      await _laisserCharger(tester);
      expect(completes, 1);
      expect(_peint(tester, png), isTrue);
    });

    testWidgets('point 1 : miniature peinte, l\'adresse complete arrive : '
        'l\'apercu peint l\'image complete (la miniature reste dessous '
        'jusque-la)', (WidgetTester tester) async {
      fixerVue(tester, const Size(1440, 900));
      final Uint8List grande = (await tester.runAsync(
        () => fabriquerPng(640, 480, g: 120),
      ))!;
      final Completer<AdresseImage?> complete = Completer<AdresseImage?>();
      await tester.pumpWidget(
        hoteTheme(
          ApercuImage(
            image: _image,
            adresseComplete: () => complete.future,
            miniature: _octets(
              'https://r2.test/fil/img-c3/miniature.webp?X-Amz-Signature=1',
              png,
            ),
          ),
          defilant: false,
        ),
      );
      await _laisserCharger(tester);
      expect(_peint(tester, png), isTrue);
      complete.complete(
        _octets(
          'https://r2.test/fil/img-c3/image.webp?X-Amz-Signature=2',
          grande,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        _peint(tester, png),
        isTrue,
        reason:
            'la miniature reste dessous tant que la complete n\'est pas '
            'peinte',
      );
      await _laisserCharger(tester);
      expect(_peint(tester, grande), isTrue);
      expect(_peint(tester, png), isFalse);
    });

    testWidgets('point 4 : sans adresse ni secours, l\'apercu dit que la '
        'photo ne s\'affiche pas (jamais un reflet sans fin)', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(1440, 900));
      await tester.pumpWidget(
        apercu(
          complete: () => Completer<AdresseImage?>().future,
          secoursComplet: () async => null,
        ),
      );
      await tester.pump();
      expect(find.byKey(ImageDeBulle.cleReflet), findsOne);
      await tester.pump(AppDelais.requeteMax);
      await _laisserCharger(tester);
      expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
      expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
      expect(find.text(t.com.messages.images.affichageEchec), findsOne);
    });
  });

  group('revue du 04/12, l\'adaptateur', () {
    const String fil = '7c400000-0000-4000-8000-0000000000c3';
    String id(int n) =>
        '7c400000-0000-4000-8000-${n.toString().padLeft(12, '0')}';

    test('point 1 : un fil de 200 photos relu apres le demontage de ses '
        'bulles ne redemande rien au serveur', () async {
      int appels = 0;
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) async {
          appels++;
          return <String, dynamic>{
            'images': <Map<String, dynamic>>[
              for (final Object? i in corps['image_ids'] as List<Object?>)
                <String, dynamic>{
                  'id': i,
                  'mime': 'image/webp',
                  // 20 Ko : une miniature ordinaire.
                  'octets_base64': base64Encode(Uint8List(20 * 1024)),
                },
            ],
          };
        },
      );
      Future<void> parcourir() => Future.wait(<Future<AdresseImage?>>[
        for (int n = 1; n <= 200; n++) p.octetsMiniature(fil, id(n)),
      ]);
      await parcourir();
      final int premiers = appels;
      expect(premiers, 17, reason: '200 miniatures par 12 : 17 appels');
      await parcourir();
      expect(appels, premiers);
    });

    test('point 2 : un lot en echec passager est reessaye UNE fois, groupe, '
        'puis chaque bulle recoit l\'erreur', () async {
      final List<Map<String, dynamic>> appels = <Map<String, dynamic>>[];
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) async {
          appels.add(corps);
          throw const EchecImage(RefusImage.reseau);
        },
      );
      final List<Object?> issues = await Future.wait(<Future<Object?>>[
        for (int n = 1; n <= 3; n++)
          p
              .octetsMiniature(fil, id(n))
              .then<Object?>((AdresseImage? a) => a, onError: (Object e) => e),
      ]);
      expect(appels, hasLength(2));
      expect(
        appels.every((Map<String, dynamic> a) => a['image_ids'] != null),
        isTrue,
      );
      expect(issues.every((Object? e) => e is EchecImage), isTrue);
    });

    test(
      'point 2 : au plus deux images completes lues en meme temps',
      () async {
        int enVol = 0;
        int auPlus = 0;
        final MessagesMetierSupabase p = MessagesMetierSupabase(
          (String f, Map<String, dynamic> x) async => <String, dynamic>{},
          libelles: const LibellesCommunicationSlang(),
          fonctions: (String f, Map<String, dynamic> corps) async {
            enVol++;
            auPlus = enVol > auPlus ? enVol : auPlus;
            await Future<void>.delayed(const Duration(milliseconds: 20));
            enVol--;
            return <String, dynamic>{'images': <Object>[]};
          },
        );
        await Future.wait(<Future<AdresseImage?>>[
          for (int n = 1; n <= 6; n++) p.octetsImage(fil, id(n)),
        ]);
        expect(auPlus, 2);
      },
    );

    test('point 5 : un echec n\'est pas retenu (la bulle suivante redemande) ; '
        'seul un vide prouve l\'est', () async {
      int appels = 0;
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) async {
          appels++;
          throw StateError('panne');
        },
      );
      await expectLater(p.octetsImage(fil, id(1)), throwsStateError);
      await expectLater(p.octetsImage(fil, id(1)), throwsStateError);
      expect(appels, 2);
    });

    group('point 3 : une lecture R2 passagere n\'est jamais un vide', () {
      Map<String, dynamic> lue(Object? i) => <String, dynamic>{
        'id': i,
        'mime': 'image/webp',
        'octets_base64': base64Encode(<int>[7, 8, 9]),
      };
      Map<String, dynamic> passagere(Object? i) => <String, dynamic>{
        'id': i,
        'erreur': 'lecture_passagere',
      };

      test('dans un lot : seule l\'image passagere est relue, groupee, '
          'une fois', () async {
        final List<List<Object?>> lots = <List<Object?>>[];
        final MessagesMetierSupabase p = MessagesMetierSupabase(
          (String f, Map<String, dynamic> x) async => <String, dynamic>{},
          libelles: const LibellesCommunicationSlang(),
          fonctions: (String f, Map<String, dynamic> corps) async {
            final List<Object?> ids = corps['image_ids'] as List<Object?>;
            lots.add(ids);
            return <String, dynamic>{
              'images': <Map<String, dynamic>>[
                for (final Object? i in ids)
                  lots.length == 1 && i == id(2) ? passagere(i) : lue(i),
              ],
            };
          },
        );
        final List<AdresseImage?> lues = await Future.wait(
          <Future<AdresseImage?>>[
            p.octetsMiniature(fil, id(1)),
            p.octetsMiniature(fil, id(2)),
          ],
        );
        expect(lues.every((AdresseImage? a) => a?.octets != null), isTrue);
        expect(lots, <List<Object?>>[
          <Object?>[id(1), id(2)],
          <Object?>[id(2)],
        ]);
      });

      test('toujours passagere : une erreur, jamais retenue comme vide '
          '(la bulle suivante redemande)', () async {
        int appels = 0;
        final MessagesMetierSupabase p = MessagesMetierSupabase(
          (String f, Map<String, dynamic> x) async => <String, dynamic>{},
          libelles: const LibellesCommunicationSlang(),
          fonctions: (String f, Map<String, dynamic> corps) async {
            appels++;
            final List<Object?> ids = corps['image_ids'] is List
                ? corps['image_ids'] as List<Object?>
                : <Object?>[corps['image_id']];
            return <String, dynamic>{
              'images': <Map<String, dynamic>>[
                for (final Object? i in ids) passagere(i),
              ],
            };
          },
        );
        await expectLater(
          p.octetsMiniature(fil, id(3)),
          throwsA(isA<EchecImage>()),
        );
        expect(appels, 2, reason: 'une seule nouvelle tentative groupee');
        await expectLater(
          p.octetsMiniature(fil, id(3)),
          throwsA(isA<EchecImage>()),
        );
        expect(appels, 4, reason: 'rien n\'est retenu : on redemande');
        // L'image complete : de meme, une erreur passagere et rien de retenu.
        await expectLater(
          p.octetsImage(fil, id(4)),
          throwsA(
            isA<EchecImage>().having(erreurPassagereImage, 'passagere', isTrue),
          ),
        );
        await expectLater(
          p.octetsImage(fil, id(4)),
          throwsA(isA<EchecImage>()),
        );
        expect(appels, 6);
      });
    });
  });

  test('revue adverse du 04/12, point 10 : les phrases fr des photos ont '
      'l\'espace insecable avant « : ; ? ! » et dans les guillemets', () {
    final Map<String, dynamic> fr = jsonDecode(
      File('assets/i18n/fr.i18n.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final Map<String, dynamic> images =
        ((fr['com'] as Map<String, dynamic>)['messages']
                as Map<String, dynamic>)['images']
            as Map<String, dynamic>;
    final List<String> fautes = <String>[];
    void parcourir(Object? v, String cle) {
      if (v is Map<String, dynamic>) {
        v.forEach((String k, Object? x) => parcourir(x, '$cle.$k'));
      } else if (v is String && RegExp(r' [:;?!»]|« ').hasMatch(v)) {
        fautes.add(cle);
      }
    }

    parcourir(images, 'com.messages.images');
    expect(fautes, isEmpty);
    expect(t.com.messages.images.refus.limiteLecture, contains(' :'));
  });

  group('revue du 04/12, l\'envoi', () {
    testWidgets('point 6 : une demande de depot figee s\'arrete a sa borne, '
        'en panne passagere (« Reessayer »)', (WidgetTester tester) async {
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{
          'id': '7c400000-0000-4000-8000-0000000000d1',
        },
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) =>
            Completer<Map<String, dynamic>>().future,
      );
      Object? erreur;
      unawaited(
        p
            .envoyerImage(
              '7c400000-0000-4000-8000-0000000000c3',
              '[image]',
              'cle-c3',
              ImagePrete(
                octets: png,
                mime: 'image/png',
                largeur: 160,
                hauteur: 100,
                miniature: png,
                mimeMiniature: 'image/png',
              ),
            )
            .then<void>((_) {}, onError: (Object e) => erreur = e),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(erreur, isNull);
      await tester.pump(AppDelais.requeteMax);
      expect(erreur, isA<EchecImage>());
      expect((erreur! as EchecImage).refus, RefusImage.reseau);
      expect(RefusImage.reseau.reessayable, isTrue);
    });

    testWidgets('point 4 : confirmation coupee a sa borne, puis « Reessayer » '
        'refuse par deja_une_image : l\'image confirmee est montree envoyee, '
        'jamais renvoyee', (WidgetTester tester) async {
      const String messageId = '7c400000-0000-4000-8000-0000000000d1';
      final List<String> actions = <String>[];
      final List<String> relus = <String>[];
      int depots = 0;
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{
          'id': messageId,
        },
        libelles: const LibellesCommunicationSlang(),
        transport: http_test.MockClient((http.Request r) async {
          depots++;
          return http.Response('', 200);
        }),
        etatImageDuMessage: (String id) async {
          relus.add(id);
          return 'confirmee';
        },
        fonctions: (String f, Map<String, dynamic> corps) async {
          final String action = corps['action'] as String;
          actions.add(action);
          if (action == 'demander') {
            if (actions.where((String a) => a == 'demander').length > 1) {
              throw const EchecImage(RefusImage.dejaUneImage);
            }
            return <String, dynamic>{
              'image_id': '7c400000-0000-4000-8000-0000000000e1',
              'image': <String, dynamic>{
                'url': 'https://r2.test/image',
                'en_tetes_exiges': <String, dynamic>{},
              },
              'miniature': <String, dynamic>{
                'url': 'https://r2.test/miniature',
                'en_tetes_exiges': <String, dynamic>{},
              },
            };
          }
          // La confirmation aboutit au serveur, sa reponse se perd.
          return Completer<Map<String, dynamic>>().future;
        },
      );
      final ImagePrete prete = ImagePrete(
        octets: png,
        mime: 'image/png',
        largeur: 160,
        hauteur: 100,
        miniature: png,
        mimeMiniature: 'image/png',
      );
      Object? erreur;
      unawaited(
        p
            .envoyerImage(
              '7c400000-0000-4000-8000-0000000000c3',
              '[image]',
              'cle-c3',
              prete,
            )
            .then<void>((_) {}, onError: (Object e) => erreur = e),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(AppDelais.requeteMax);
      expect((erreur! as EchecImage).refus, RefusImage.reseau);
      expect(depots, 2);
      // « Reessayer » : meme cle, meme message.
      double fin = 0;
      await p.envoyerImage(
        '7c400000-0000-4000-8000-0000000000c3',
        '[image]',
        'cle-c3',
        prete,
        progression: ProgressionImage((double f) => fin = f),
      );
      expect(fin, 1, reason: 'la photo est montree envoyee');
      expect(relus, <String>[messageId]);
      expect(depots, 2, reason: 'aucun second envoi de la photo');
      expect(actions, <String>['demander', 'confirmer', 'demander']);
    });

    testWidgets('point 5 : le PUT fige est vraiment interrompu a 90 s, et un '
        'nouvel essai de la meme photo attend sa fermeture', (
      WidgetTester tester,
    ) async {
      final _ClientDepotFige client = _ClientDepotFige();
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{
          'id': '7c400000-0000-4000-8000-0000000000d1',
        },
        libelles: const LibellesCommunicationSlang(),
        transport: client,
        fonctions: (String f, Map<String, dynamic> corps) async =>
            <String, dynamic>{
              'image_id': '7c400000-0000-4000-8000-0000000000e1',
              'image': <String, dynamic>{
                'url': 'https://r2.test/image',
                'en_tetes_exiges': <String, dynamic>{},
              },
              'miniature': <String, dynamic>{
                'url': 'https://r2.test/miniature',
                'en_tetes_exiges': <String, dynamic>{},
              },
            },
      );
      final ImagePrete prete = ImagePrete(
        octets: png,
        mime: 'image/png',
        largeur: 160,
        hauteur: 100,
        miniature: png,
        mimeMiniature: 'image/png',
      );
      final List<Object?> erreurs = <Object?>[];
      Future<void> envoyer() => p
          .envoyerImage(
            '7c400000-0000-4000-8000-0000000000c3',
            '[image]',
            'cle-c3',
            prete,
          )
          .then<void>((_) {}, onError: erreurs.add);
      unawaited(envoyer());
      await tester.pump(const Duration(seconds: 1));
      // Un second essai de la meme photo pendant que le premier PUT est
      // ouvert : il attend.
      unawaited(envoyer());
      await tester.pump(const Duration(seconds: 1));
      expect(client.envoyes, 1);
      await tester.pump(AppDelais.depotImageMax);
      expect(client.interrompus, 1, reason: 'le PUT est vraiment interrompu');
      expect((erreurs.first! as EchecImage).refus, RefusImage.reseau);
      await tester.pump(const Duration(seconds: 1));
      expect(
        client.envoyes,
        2,
        reason: 'le second PUT ne part qu\'apres la fermeture du premier',
      );
      await tester.pump(AppDelais.depotImageMax);
      expect(client.interrompus, 2);
      expect(erreurs, hasLength(2));
    });

    for (final (String code, String Function() phrase) cas
        in <(String, String Function())>[
          ('photo_access_denied', () => t.com.messages.images.choixRefuse),
          ('already_active', () => t.com.messages.images.choixEchec),
        ]) {
      testWidgets('point 7 : selecteur en echec (${cas.$1}) : une phrase '
          'vraie, et le code dans la trace', (WidgetTester tester) async {
        fixerVue(tester, const Size(390, 844));
        // Revue adverse du 04/12, point 11 : la trace REELLEMENT emise par
        // _joindreImage vers la supervision, interceptee a sa source.
        final List<(String, String, String, Map<String, Object?>)> traces =
            <(String, String, String, Map<String, Object?>)>[];
        Supervision.temoin = (
          String genre,
          String categorie,
          String message,
          Map<String, Object?> donnees,
        ) => traces.add((genre, categorie, message, donnees));
        addTearDown(() => Supervision.temoin = null);
        await tester.pumpWidget(
          hoteTheme(
            FilDiscussion(
              messages: const <MessageFil>[],
              textes: textesFilCommunication(),
              onEnvoyer: (String _) async {},
              choisirImage: (SourceImage _) async =>
                  throw PlatformException(code: cas.$1, message: 'x'),
              deuxChoixPhoto: false,
              onEnvoyerImage: (
                String _,
                String _,
                ImagePrete _,
                ProgressionImage _,
              ) async {},
            ),
            defilant: false,
          ),
        );
        await tester.tap(find.byKey(FilDiscussion.cleImage));
        await tester.pump();
        await tester.pump();
        expect(find.byKey(FilDiscussion.cleChoixEchec), findsOne);
        expect(find.text(cas.$2()), findsOne);
        expect(
          traces.where(
            ((String, String, String, Map<String, Object?>) x) =>
                x.$1 == 'miette' &&
                x.$2 == 'photos-chat' &&
                x.$3 == 'envoi:choix',
          ),
          hasLength(1),
        );
        final List<(String, String, String, Map<String, Object?>)> arrets =
            traces
                .where(
                  ((String, String, String, Map<String, Object?>) x) =>
                      x.$1 == 'avertissement',
                )
                .toList();
        expect(arrets, hasLength(1));
        expect(arrets.single.$2, 'photos-chat');
        expect(arrets.single.$3, 'envoi de photo arrete');
        expect(arrets.single.$4, <String, Object?>{
          'etape': 'choix',
          'classe': 'PlatformException:${cas.$1}',
        });
      });
    }

    test(
      'point 7 : un code de selecteur douteux ne passe pas dans la trace',
      () {
        expect(
          classeErreurEnvoi(PlatformException(code: 'a b/c?d=nom@mail')),
          'PlatformException:autre',
        );
        expect(classeErreurEnvoi(TimeoutException('x')), 'Timeout');
      },
    );

    testWidgets('point 12 (revue adverse) : une preparation qui ne finit '
        'jamais s\'arrete a 45 s (TimeoutException) : sa phrase et '
        '« Reessayer » sur la bulle, l\'arret trace a son etape', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      final List<Map<String, Object?>> arrets = <Map<String, Object?>>[];
      Supervision.temoin =
          (String genre, String _, String _, Map<String, Object?> donnees) {
            if (genre == 'avertissement') arrets.add(donnees);
          };
      addTearDown(() => Supervision.temoin = null);
      await tester.pumpWidget(
        hoteTheme(
          FilDiscussion(
            messages: const <MessageFil>[],
            textes: textesFilCommunication(),
            onEnvoyer: (String _) async {},
            choisirImage: (SourceImage _) async => png,
            preparer: (Uint8List _) => Completer<ImagePrete>().future,
            deuxChoixPhoto: false,
            onEnvoyerImage: (
              String _,
              String _,
              ImagePrete _,
              ProgressionImage _,
            ) async {},
          ),
          defilant: false,
        ),
      );
      await tester.tap(find.byKey(FilDiscussion.cleImage));
      await tester.pump();
      await tester.pump(
        AppDelais.preparationImageMax - const Duration(seconds: 1),
      );
      expect(find.byKey(FilDiscussion.cleLigneEchec), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      // Sous la bulle : la ligne courte qui invite a toucher ; la phrase de la
      // cause est dite avec elle (lecteur d'ecran, decision du 16/11 : elle
      // n'est plus ecrite sous la bulle).
      expect(find.text(t.com.messages.images.nonConfirmeToucher), findsOne);
      expect(
        tester
            .widget<MenuActions>(find.byKey(FilDiscussion.cleLigneEchec))
            .libelle,
        contains(t.com.messages.images.preparationBloquee),
      );
      expect(arrets, <Map<String, Object?>>[
        <String, Object?>{'etape': 'preparation', 'classe': 'Timeout'},
      ]);
      await tester.tap(find.byKey(FilDiscussion.cleIconeEchec));
      await tester.pumpAndSettle();
      expect(find.text(t.com.socle.composants.composer.reessayer), findsOne);
    });

    testWidgets('point 8 (revue adverse) : « Reessayer » apres une '
        'preparation coupee reprend la preparation en cours, sans seconde '
        'compression', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      final Completer<ImagePrete> preparation = Completer<ImagePrete>();
      int preparations = 0;
      int envois = 0;
      await tester.pumpWidget(
        hoteTheme(
          FilDiscussion(
            messages: const <MessageFil>[],
            textes: textesFilCommunication(),
            onEnvoyer: (String _) async {},
            choisirImage: (SourceImage _) async => png,
            preparer: (Uint8List _) {
              preparations++;
              return preparation.future;
            },
            deuxChoixPhoto: false,
            onEnvoyerImage:
                (String _, String _, ImagePrete _, ProgressionImage _) async {
                  envois++;
                },
          ),
          defilant: false,
        ),
      );
      await tester.tap(find.byKey(FilDiscussion.cleImage));
      await tester.pump();
      await tester.pump(AppDelais.preparationImageMax);
      await tester.pump();
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsOne);
      await tester.tap(find.byKey(FilDiscussion.cleIconeEchec));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.com.socle.composants.composer.reessayer));
      await tester.pump();
      expect(preparations, 1, reason: 'aucune seconde compression');
      preparation.complete(
        ImagePrete(
          octets: png,
          mime: 'image/png',
          largeur: 160,
          hauteur: 100,
          miniature: png,
          mimeMiniature: 'image/png',
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(preparations, 1);
      expect(envois, 1, reason: 'la preparation reprise part');
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });
  });

  group('C3 revue finale du 04/12', () {
    const ImageMessage enAttente = ImageMessage(
      id: '00000000-0000-4000-8000-0000000000e1',
      largeur: 800,
      hauteur: 600,
      etat: EtatImageMessage.enAttente,
    );
    MessageFil message({bool deSoi = true}) => MessageFil(
      id: 'm-attente',
      auteur: deSoi ? 'Vous' : 'Amina',
      texte: '[image]',
      horodatage: '10:04',
      deSoi: deSoi,
      instant: DateTime.utc(2026, 12, 3, 10, 4),
      image: enAttente,
    );

    // Relecture adverse du 04/12, points 1 et 2 : l'abandon d'un depot n'est
    // prouve que par son age ; revue adverse finale du 04/12, point 2 : cet
    // age est celui que rend la BASE (`age_s`), jamais l'heure de l'appareil.
    // « Supprimer » attend la reponse du serveur.
    final DateTime maintenant = DateTime.utc(2026, 12, 4, 12);
    Future<void> monter(
      WidgetTester tester,
      _SourceEnAttente source, {
      bool deSoi = true,
    }) async {
      fixerVue(tester, const Size(390, 844));
      await tester.pumpWidget(
        hoteTheme(
          FilDiscussion(
            messages: <MessageFil>[message(deSoi: deSoi)],
            textes: textesFilCommunication(),
            onEnvoyer: (String _) async {},
            images: source,
            // L'appareil avance d'une heure : seul l'age rendu par la base
            // juge un depot.
            horloge: () => maintenant.add(const Duration(hours: 1)),
          ),
          defilant: false,
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    Future<void> supprimer(WidgetTester tester) async {
      await tester.tap(find.byKey(FilDiscussion.cleIconeEchec));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.com.messages.images.supprimerEchec));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('point 1 : une photo recente en attente dit qu\'elle n\'est '
        'pas encore arrivee, sans « Supprimer » ni reflet ; passee la borne de '
        '10 min, l\'envoi non abouti et « Supprimer »', (
      WidgetTester tester,
    ) async {
      final _SourceEnAttente source = _SourceEnAttente(
        png,
        age: const Duration(minutes: 1),
      );
      await monter(tester, source);
      expect(find.byKey(FilDiscussion.cleEnvoiEnAttente), findsOne);
      expect(find.text(t.com.messages.images.envoiAttente), findsOne);
      expect(find.text(t.com.messages.images.envoiInabouti), findsNothing);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
      expect(find.byType(ImageDeBulle), findsNothing);
      expect(source.lectures, 1);
      // Neuf minutes plus tard, la base rend un age qui passe la borne : le
      // fil le relit au moment voulu et se repeint.
      source.age = const Duration(minutes: 10, seconds: 5);
      await tester.pump(const Duration(minutes: 9) + AppDelais.margeAgeDepot);
      await tester.pump();
      await tester.pump();
      expect(source.lectures, 2, reason: 'l\'age est relu, pas calcule');
      expect(find.text(t.com.messages.images.envoiInabouti), findsOne);
      expect(find.byKey(FilDiscussion.cleEnvoiInabouti), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsOne);
      expect(find.byType(ImageDeBulle), findsNothing);
    });

    testWidgets('point 1 : age illisible : l\'attente seule, '
        'jamais l\'abandon', (WidgetTester tester) async {
      await monter(tester, _SourceEnAttente(png));
      await tester.pump(const Duration(hours: 1));
      expect(find.text(t.com.messages.images.envoiAttente), findsOne);
      expect(find.text(t.com.messages.images.envoiInabouti), findsNothing);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });

    testWidgets('point 1 : sans chemin pour dater le depot, l\'attente seule', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      await tester.pumpWidget(
        hoteTheme(
          FilDiscussion(
            messages: <MessageFil>[message()],
            textes: textesFilCommunication(),
            onEnvoyer: (String _) async {},
            images: _SourceRefusee(png),
          ),
          defilant: false,
        ),
      );
      await tester.pump();
      expect(find.text(t.com.messages.images.envoiAttente), findsOne);
      expect(find.text(t.com.messages.images.envoiInabouti), findsNothing);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
      expect(find.byType(ImageDeBulle), findsNothing);
    });

    // Revue adverse finale 2, point 5 : l'age d'un message qui n'est pas a
    // soi n'est jamais lu ; la bulle garde l'attente (le fil du serveur ne
    // rend d'ailleurs pas le depot en attente d'un autre).
    testWidgets('point 1 : chez un autre que l\'auteur, l\'attente seule, '
        'sans « Supprimer »', (WidgetTester tester) async {
      await monter(
        tester,
        _SourceEnAttente(png, age: const Duration(minutes: 11)),
        deSoi: false,
      );
      expect(find.text(t.com.messages.images.envoiAttente), findsOne);
      expect(find.text(t.com.messages.images.envoiInabouti), findsNothing);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });

    testWidgets('point 2 : « Supprimer », le serveur abandonne le depot : le '
        'message disparait', (WidgetTester tester) async {
      final _SourceEnAttente source = _SourceEnAttente(
        png,
        age: const Duration(minutes: 11),
        reponse: () async => IssueAbandon.abandonne,
      );
      await monter(tester, source);
      await supprimer(tester);
      expect(source.abandons, <String>[enAttente.id]);
      expect(find.text(t.com.messages.images.envoiInabouti), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('message-m-attente')),
        findsNothing,
      );
    });

    testWidgets('point 2 : « Supprimer », l\'image a ete confirmee '
        'entre-temps : elle s\'affiche, sans phrase d\'echec', (
      WidgetTester tester,
    ) async {
      final _SourceEnAttente source = _SourceEnAttente(
        png,
        age: const Duration(minutes: 11),
        reponse: () async => IssueAbandon.confirmee,
      );
      await monter(tester, source);
      await supprimer(tester);
      expect(find.byKey(const ValueKey<String>('message-m-attente')), findsOne);
      expect(find.byType(ImageDeBulle), findsOne);
      expect(find.text(t.com.messages.images.envoiInabouti), findsNothing);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });

    final Map<String, (Future<IssueAbandon> Function(), String Function())>
    echecs = <String, (Future<IssueAbandon> Function(), String Function())>{
      // Verification du 04/12, point 1 : une phrase vraie par cause.
      'depot plus en attente, etat illisible': (
        () async => throw const EchecImage(RefusImage.depotIndisponible),
        () => t.com.messages.images.abandonIndisponible,
      ),
      'demande impossible dans l\'application': (
        () async => throw const EchecImage(RefusImage.demandeInvalide),
        () => t.com.messages.images.abandonApplication,
      ),
      'reseau': (
        () async => throw const EchecImage(RefusImage.reseau),
        () => t.com.messages.images.abandonReseau,
      ),
      'refus du serveur': (
        () async => throw const EchecImage(RefusImage.stockageIndisponible),
        () => t.com.messages.images.abandonServeur,
      ),
      'delai depasse': (
        () async => throw TimeoutException('annuler'),
        () => t.com.messages.images.abandonDelai,
      ),
    };
    echecs.forEach((
      String nom,
      (Future<IssueAbandon> Function(), String Function()) c,
    ) {
      testWidgets('point 2 : « Supprimer » echoue ($nom) : sa phrase, le '
          'message reste', (WidgetTester tester) async {
        await monter(
          tester,
          _SourceEnAttente(
            png,
            age: const Duration(minutes: 11),
            reponse: c.$1,
          ),
        );
        await supprimer(tester);
        expect(find.text(c.$2()), findsOne);
        for (final (Future<IssueAbandon> Function(), String Function()) autre
            in echecs.values) {
          if (autre.$2() != c.$2()) {
            expect(find.text(autre.$2()), findsNothing);
          }
        }
        expect(find.text(t.com.messages.images.envoiInabouti), findsOne);
        expect(find.byKey(FilDiscussion.cleIconeEchec), findsOne);
      });
    });

    testWidgets('verification point 1 : « Supprimer », l\'image est deja '
        'retiree (ou de plus d\'un jour) : le message n\'est plus montre, sans '
        'phrase d\'echec', (WidgetTester tester) async {
      await monter(
        tester,
        _SourceEnAttente(
          png,
          age: const Duration(days: 2),
          reponse: () async => IssueAbandon.retiree,
        ),
      );
      await supprimer(tester);
      expect(
        find.byKey(const ValueKey<String>('message-m-attente')),
        findsNothing,
      );
      expect(find.text(t.com.messages.images.abandonServeur), findsNothing);
    });

    testWidgets('verification point 2 : l\'appareil avance d\'une heure, la '
        'base dit 2 min : toujours « pas encore arrivee »', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        _SourceEnAttente(png, age: const Duration(minutes: 2)),
      );
      expect(find.text(t.com.messages.images.envoiAttente), findsOne);
      expect(find.byKey(FilDiscussion.cleIconeEchec), findsNothing);
    });

    testWidgets('verification point 5 : « pas encore arrivee » porte '
        'l\'horloge, jamais l\'icone de l\'image retiree', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        _SourceEnAttente(png, age: const Duration(minutes: 1)),
      );
      final Finder ligne = find.byKey(FilDiscussion.cleEnvoiEnAttente);
      expect(
        find.descendant(
          of: ligne,
          matching: find.byIcon(AppIcons.horloge.repos),
        ),
        findsOne,
      );
      expect(
        find.descendant(
          of: ligne,
          matching: find.byIcon(AppIcons.imageRetiree.repos),
        ),
        findsNothing,
      );
    });

    test('point 2 : la borne du secours depend de la sorte', () {
      expect(MessagesMetierSupabase.borneOctets('c'), AppDelais.depotImageMax);
      expect(MessagesMetierSupabase.borneOctets('m'), AppDelais.requeteMax);
    });

    testWidgets('point 2 : une image complete lente (30 s) arrive ; au-dela de '
        '90 s, echec, puis la reponse tardive est gardee en memoire', (
      WidgetTester tester,
    ) async {
      const String fil = '7c400000-0000-4000-8000-0000000000c3';
      const String img1 = '7c400000-0000-4000-8000-0000000000f1';
      const String img2 = '7c400000-0000-4000-8000-0000000000f2';
      final Map<String, Duration> delais = <String, Duration>{
        img1: const Duration(seconds: 30),
        img2: const Duration(seconds: 100),
      };
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) async {
          final String id = corps['image_id'] as String;
          await Future<void>.delayed(delais[id]!);
          return <String, dynamic>{
            'images': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': id,
                'mime': 'image/png',
                'octets_base64': base64Encode(png),
              },
            ],
          };
        },
      );
      AdresseImage? lue;
      Object? erreur;
      unawaited(p.octetsImage(fil, img1).then((AdresseImage? a) => lue = a));
      await tester.pump(const Duration(seconds: 31));
      expect(lue?.octets, png, reason: 'plus de coupure a 20 s');

      int arrivees = 0;
      p.octetsArrives.addListener(() => arrivees++);
      unawaited(
        p
            .octetsImage(fil, img2)
            .then<void>(
              (AdresseImage? _) {},
              onError: (Object e) => erreur = e,
            ),
      );
      await tester.pump(AppDelais.depotImageMax + const Duration(seconds: 1));
      expect(erreur, isNotNull, reason: 'borne de 90 s');
      expect(p.octetsImageGardes(fil, img2), isNull);
      await tester.pump(const Duration(seconds: 10));
      expect(p.octetsImageGardes(fil, img2)?.octets, png);
      expect(arrivees, greaterThan(0), reason: 'la bulle qui ecoute repeint');
    });

    testWidgets('point 4 : une lecture d\'image complete en file est '
        'abandonnee quand sa bulle disparait ; partagee, elle part encore', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(390, 844));
      const String fil = '7c400000-0000-4000-8000-0000000000c3';
      String id(int n) =>
          '7c400000-0000-4000-8000-${n.toString().padLeft(12, '0')}';
      final Map<String, Completer<Map<String, dynamic>>> appels =
          <String, Completer<Map<String, dynamic>>>{};
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) =>
            (appels[corps['image_id'] as String] =
                    Completer<Map<String, dynamic>>())
                .future,
      );
      Map<String, dynamic> reponse(String i) => <String, dynamic>{
        'images': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': i,
            'mime': 'image/png',
            'octets_base64': base64Encode(png),
          },
        ],
      };
      // Deux images completes occupent les deux places.
      unawaited(p.octetsImage(fil, id(1)));
      unawaited(p.octetsImage(fil, id(2)));
      // La troisieme : une bulle qui l'attend en file, puis disparait.
      await tester.pumpWidget(
        hoteTheme(
          Center(
            child: ImageDeBulle(
              image: _image,
              taille: const TailleImageBulle(300, 225),
              adresseIntrouvable: true,
              secoursComplet: () => p.octetsImage(fil, id(3)),
              abandonComplet: () => p.abandonnerOctetsImage(fil, id(3)),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // La quatrieme : attendue par deux bulles ; une seule s'en va.
      unawaited(p.octetsImage(fil, id(4)).then<void>((_) {}, onError: (_) {}));
      unawaited(p.octetsImage(fil, id(4)).then<void>((_) {}, onError: (_) {}));
      p.abandonnerOctetsImage(fil, id(4));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      appels[id(1)]!.complete(reponse(id(1)));
      appels[id(2)]!.complete(reponse(id(2)));
      await tester.pump();
      await tester.pump();
      expect(appels.containsKey(id(3)), isFalse, reason: 'abandonnee');
      expect(appels.containsKey(id(4)), isTrue, reason: 'encore attendue');
      appels[id(4)]!.complete(reponse(id(4)));
      await tester.pump();
    });

    for (final bool secoursRend in <bool>[true, false]) {
      testWidgets('point 5 : adresse complete en echec, miniature connue : le '
          'secours complet est essaye (${secoursRend ? 'il peint' : 'en '
                    'echec, la miniature reste'})', (
        WidgetTester tester,
      ) async {
        fixerVue(tester, const Size(1440, 900));
        final Uint8List grande = (await tester.runAsync(
          () => fabriquerPng(640, 480, g: 120),
        ))!;
        int secours = 0;
        await tester.pumpWidget(
          hoteTheme(
            ApercuImage(
              image: _image,
              adresseComplete: () async =>
                  throw const EchecImage(RefusImage.reseau),
              secoursComplet: () async {
                secours++;
                if (!secoursRend) {
                  throw const EchecImage(RefusImage.stockageIndisponible);
                }
                return _octets('octets:c:img-c3', grande);
              },
              miniature: _octets(
                'https://r2.test/fil/img-c3/miniature.webp?X-Amz-Signature=1',
                png,
              ),
            ),
            defilant: false,
          ),
        );
        await _laisserCharger(tester);
        await _laisserCharger(tester);
        expect(secours, 1);
        if (secoursRend) {
          expect(_peint(tester, grande), isTrue);
        } else {
          expect(_peint(tester, png), isTrue, reason: 'la miniature reste');
          expect(find.byKey(ImageDeBulle.cleEchec), findsNothing);
        }
      });
    }

    testWidgets('point 6 : l\'image complete du serveur en erreur ne couvre '
        'pas la miniature deja peinte ; phrase et « Reessayer » dessous, puis '
        'le repli', (WidgetTester tester) async {
      fixerVue(tester, const Size(1440, 900));
      final Completer<AdresseImage?> repli = Completer<AdresseImage?>();
      int replis = 0;
      Widget monter(AdresseImage adresse) => hoteTheme(
        Center(
          child: ImageDeBulle(
            image: _image,
            taille: const TailleImageBulle(400, 300),
            adresse: adresse,
            secoursComplet: () async =>
                throw const EchecImage(RefusImage.reseau),
            repli: () {
              replis++;
              return repli.future;
            },
          ),
        ),
      );
      final AdresseImage miniature = _octets(
        'https://r2.test/fil/img-c3/miniature.webp?X-Amz-Signature=1',
        png,
      );
      await tester.pumpWidget(monter(miniature));
      await _laisserCharger(tester);
      expect(_peint(tester, png), isTrue);
      // L'adresse de l'image complete (un autre objet) ne se lit pas.
      await tester.pumpWidget(
        monter(
          _illisible('https://r2.test/fil/img-c3/image.webp?X-Amz-Signature=2'),
        ),
      );
      await _laisserCharger(tester);
      await _laisserCharger(tester);
      expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
      expect(
        _peint(tester, png, echecAdmis: true),
        isTrue,
        reason: 'la miniature reste visible',
      );
      final Size cadre = tester.getSize(find.byKey(ImageDeBulle.cleEchec));
      expect(
        cadre.height,
        lessThan(300 / 2),
        reason: 'la phrase ne couvre pas l\'image',
      );
      expect(replis, 1, reason: 'le repli est essaye quand meme');
      repli.complete(miniature);
      await _laisserCharger(tester);
      expect(_peint(tester, png), isTrue);
    });

    // Revue adverse finale 3 du 04/12, point 2, contre-epreuve de `_peint` :
    // des octets illisibles de la meme longueur que la photo ne passent ni
    // pour une image peinte, ni pour la photo.
    testWidgets('contre-epreuve de _peint : octets illisibles de la bonne '
        'longueur, rien n\'est peint', (WidgetTester tester) async {
      fixerVue(tester, const Size(390, 844));
      final Uint8List illisibles = Uint8List(png.length)
        ..fillRange(0, png.length, 7);
      await tester.pumpWidget(
        hoteTheme(
          Center(
            child: ImageDeBulle(
              image: _image,
              taille: const TailleImageBulle(400, 300),
              adresse: _octets(
                'https://r2.test/fil/img-c3/miniature.webp?X-Amz-Signature=1',
                illisibles,
              ),
            ),
          ),
        ),
      );
      // Premiere image : l'`Image` porte deja ces octets, rien n'est decode.
      // L'ancien `_peint` (la seule longueur) la comptait comme peinte.
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Image &&
              (w.image is ResizeImage
                      ? (w.image as ResizeImage).imageProvider
                      : w.image)
                  is MemoryImage,
        ),
        findsOne,
      );
      expect(_peint(tester, illisibles, echecAdmis: true), isFalse);
      expect(_peint(tester, png, echecAdmis: true), isFalse);
      await _laisserCharger(tester);
      await _laisserCharger(tester);
      expect(_peint(tester, illisibles), isFalse);
      expect(_peint(tester, illisibles, echecAdmis: true), isFalse);
      expect(_peint(tester, png), isFalse);
    });

    // Relecture adverse du 04/12, point 4 : une phrase par cause. Chaque
    // entree : le secours, le refus de l'appareil, la phrase, hors ligne.
    final Map<
      String,
      (Future<AdresseImage?> Function(), bool, String Function(), bool)
    >
    causes =
        <
          String,
          (Future<AdresseImage?> Function(), bool, String Function(), bool)
        >{
          'plafond du serveur': (
            () async => throw const EchecImage(RefusImage.limiteLecture),
            false,
            () => t.com.messages.images.enregistrementLimite,
            false,
          ),
          'refus du stockage': (
            () async => throw const EchecImage(RefusImage.stockageIndisponible),
            false,
            () => t.com.messages.images.enregistrementServeur,
            false,
          ),
          'delai depasse': (
            () async => throw TimeoutException('lecture'),
            false,
            () => t.com.messages.images.enregistrementDelai,
            false,
          ),
          'reseau': (
            () async => throw const EchecImage(RefusImage.reseau),
            false,
            () => t.com.messages.images.enregistrementReseau,
            false,
          ),
          'hors ligne': (
            () async => throw const EchecImage(RefusImage.stockageIndisponible),
            false,
            () => t.com.messages.images.enregistrementReseau,
            true,
          ),
          'image absente': (
            () async => null,
            false,
            () => t.com.messages.images.enregistrementAbsente,
            false,
          ),
          'refus de l\'appareil': (
            () async => _octets('octets:c:img-c3', png),
            true,
            () => t.com.messages.images.enregistrementEchec,
            false,
          ),
        };
    causes.forEach((
      String nom,
      (Future<AdresseImage?> Function(), bool, String Function(), bool) c,
    ) {
      testWidgets('point 7 : « Enregistrer », $nom : sa phrase', (
        WidgetTester tester,
      ) async {
        fixerVue(tester, const Size(1440, 900));
        await tester.pumpWidget(
          hoteTheme(
            ApercuImage(
              image: _image,
              adresseComplete: () async => null,
              secoursComplet: c.$1,
            ),
            defilant: false,
            surcharges: <Override>[
              portEnregistrementFichierProvider.overrideWithValue(
                _EnregistrementRefuse(refuse: c.$2),
              ),
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(c.$4),
              ),
            ],
          ),
        );
        await _laisserCharger(tester);
        await tester.tap(find.byKey(ApercuImage.cleEnregistrer));
        await _laisserCharger(tester);
        expect(find.text(c.$3()), findsOne);
        final String serveur = t.com.messages.images.enregistrementServeur;
        if (c.$3() != serveur) {
          expect(
            find.text(serveur),
            findsNothing,
            reason: 'jamais « ce n\'est pas votre appareil » hors de sa cause',
          );
        }
      });
    });

    testWidgets('relecture point 3 : apres la borne de 90 s, la place reste '
        'prise jusqu\'a la vraie fin de l\'appel ; une relance n\'est pas '
        'ecrasee', (WidgetTester tester) async {
      const String fil = '7c400000-0000-4000-8000-0000000000c3';
      String id(int n) =>
          '7c400000-0000-4000-8000-${n.toString().padLeft(12, '0')}';
      final List<String> partis = <String>[];
      final Map<String, Completer<Map<String, dynamic>>> appels =
          <String, Completer<Map<String, dynamic>>>{};
      Map<String, dynamic> reponse(String i) => <String, dynamic>{
        'images': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': i,
            'mime': 'image/png',
            'octets_base64': base64Encode(png),
          },
        ],
      };
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) {
          final String i = corps['image_id'] as String;
          partis.add(i);
          final Completer<Map<String, dynamic>> c =
              Completer<Map<String, dynamic>>();
          appels['$i#${partis.where((String x) => x == i).length}'] = c;
          return c.future;
        },
      );
      Object? erreur1;
      unawaited(
        p
            .octetsImage(fil, id(1))
            .then<void>((_) {}, onError: (Object e) => erreur1 = e),
      );
      unawaited(p.octetsImage(fil, id(2)).then<void>((_) {}, onError: (_) {}));
      unawaited(p.octetsImage(fil, id(3)).then<void>((_) {}, onError: (_) {}));
      await tester.pump();
      expect(partis, <String>[id(1), id(2)]);
      await tester.pump(AppDelais.depotImageMax + const Duration(seconds: 1));
      expect(erreur1, isA<TimeoutException>());
      expect(partis, <String>[
        id(1),
        id(2),
      ], reason: 'la troisieme attend : la premiere telecharge encore');
      // Une relance de la premiere, en file.
      AdresseImage? relance;
      unawaited(
        p.octetsImage(fil, id(1)).then((AdresseImage? a) => relance = a),
      );
      await tester.pump();
      // La reponse tardive arrive : la place se libere, les octets sont gardes.
      appels['${id(1)}#1']!.complete(reponse(id(1)));
      await tester.pump();
      await tester.pump();
      expect(p.octetsImageGardes(fil, id(1))?.octets, png);
      expect(partis.length, 3, reason: 'une place, une seule lecture de plus');
      // La relance n'a pas ete ecrasee : elle rend ce qu'elle a lu.
      appels['${id(2)}#1']!.complete(reponse(id(2)));
      await tester.pump();
      await tester.pump();
      for (final String cle in appels.keys.toList()) {
        if (!appels[cle]!.isCompleted) {
          appels[cle]!.complete(reponse(cle.split('#').first));
        }
      }
      await tester.pump();
      await tester.pump();
      expect(relance?.octets, png);
    });

    // Verification du 04/12, point 1 : `depot_indisponible` (410) n'est pas
    // une panne ; l'etat de l'image est relu. Revue adverse finale 2 : ces
    // cas sont ceux de l'abandon par la fonction Edge seule, sans la fonction
    // d'intention (`message_image_poser_abandon` absente : PGRST202).
    group('verification point 1, l\'adaptateur', () {
      const String img = '7c400000-0000-4000-8000-0000000000a1';
      MessagesMetierSupabase adaptateur(
        Future<Map<String, dynamic>> Function() annuler,
        ({String etat, DateTime? creeLe})? lu,
      ) => MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async =>
            f == 'message_image_poser_abandon'
            ? throw const PostgrestException(
                message: 'Could not find the function',
                code: 'PGRST202',
              )
            : <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) => annuler(),
        lireDepot: (String id) async => lu,
      );
      Future<Map<String, dynamic>> refuse() async =>
          throw const EchecImage(RefusImage.depotIndisponible);

      test('annule : abandonne', () async {
        expect(
          await adaptateur(
            () async => <String, dynamic>{'annule': true},
            null,
          ).abandonnerDepotImage(img),
          IssueAbandon.abandonne,
        );
      });
      test('410, image confirmee : confirmee', () async {
        expect(
          await adaptateur(refuse, (
            etat: 'confirmee',
            creeLe: null,
          )).abandonnerDepotImage(img),
          IssueAbandon.confirmee,
        );
      });
      test('410, image retiree : retiree', () async {
        expect(
          await adaptateur(refuse, (
            etat: 'supprimee',
            creeLe: null,
          )).abandonnerDepotImage(img),
          IssueAbandon.retiree,
        );
      });
      test('410, encore en attente (plus d\'un jour) : retiree', () async {
        expect(
          await adaptateur(refuse, (
            etat: 'en_attente',
            creeLe: DateTime.utc(2026, 12, 2),
          )).abandonnerDepotImage(img),
          IssueAbandon.retiree,
        );
      });
      test('410, etat illisible : le refus remonte', () async {
        await expectLater(
          adaptateur(refuse, null).abandonnerDepotImage(img),
          throwsA(
            isA<EchecImage>().having(
              (EchecImage e) => e.refus,
              'refus',
              RefusImage.depotIndisponible,
            ),
          ),
        );
      });
      test('annule false (course), image confirmee : confirmee', () async {
        expect(
          await adaptateur(() async => <String, dynamic>{'annule': false}, (
            etat: 'confirmee',
            creeLe: null,
          )).abandonnerDepotImage(img),
          IssueAbandon.confirmee,
        );
      });
      test('depot_en_cours : le refus remonte, sans relecture', () async {
        await expectLater(
          adaptateur(
            () async => throw const EchecImage(RefusImage.depotEnCours),
            (etat: 'confirmee', creeLe: null),
          ).abandonnerDepotImage(img),
          throwsA(
            isA<EchecImage>().having(
              (EchecImage e) => e.refus,
              'refus',
              RefusImage.depotEnCours,
            ),
          ),
        );
      });
      test('le code depot_en_cours se lit', () {
        expect(
          RefusImage.depuisCode('depot_en_cours'),
          RefusImage.depotEnCours,
        );
      });
    });

    // Verification du 04/12, points 3 et 4 : la place d'une image complete a
    // une borne dure ; une relance en file relit la memoire avant de partir.
    String idV(int n) =>
        '7c400000-0000-4000-8000-${(100 + n).toString().padLeft(12, '0')}';
    Map<String, dynamic> reponseV(String i) => <String, dynamic>{
      'images': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': i,
          'mime': 'image/png',
          'octets_base64': base64Encode(png),
        },
      ],
    };

    testWidgets('verification point 3 : deux appels qui ne finissent jamais '
        'rendent leur place 90 s + 30 s apres leur depart', (
      WidgetTester tester,
    ) async {
      const String fil = '7c400000-0000-4000-8000-0000000000c3';
      final List<String> partis = <String>[];
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) {
          partis.add(corps['image_id'] as String);
          // Une connexion a moitie ouverte : jamais de reponse.
          return Completer<Map<String, dynamic>>().future;
        },
      );
      for (int n = 1; n <= 3; n++) {
        unawaited(
          p.octetsImage(fil, idV(n)).then<void>((_) {}, onError: (_) {}),
        );
      }
      await tester.pump();
      expect(partis, <String>[idV(1), idV(2)]);
      await tester.pump(AppDelais.depotImageMax + const Duration(seconds: 1));
      expect(partis.length, 2, reason: 'apres 90 s, la place reste prise');
      await tester.pump(AppDelais.finTardiveMax);
      await tester.pump();
      expect(
        partis,
        contains(idV(3)),
        reason: 'au plus tard 90 s + 30 s, la place est rendue',
      );
      // La troisieme, figee elle aussi, va a sa borne.
      await tester.pump(AppDelais.depotImageMax + AppDelais.finTardiveMax);
    });

    testWidgets('verification point 4 : la reponse tardive arrive, la relance '
        'en file ne repart pas ; elle rend les octets gardes', (
      WidgetTester tester,
    ) async {
      const String fil = '7c400000-0000-4000-8000-0000000000c3';
      final List<String> partis = <String>[];
      final Map<String, Completer<Map<String, dynamic>>> appels =
          <String, Completer<Map<String, dynamic>>>{};
      final MessagesMetierSupabase p = MessagesMetierSupabase(
        (String f, Map<String, dynamic> x) async => <String, dynamic>{},
        libelles: const LibellesCommunicationSlang(),
        fonctions: (String f, Map<String, dynamic> corps) {
          final String i = corps['image_id'] as String;
          partis.add(i);
          final Completer<Map<String, dynamic>> c =
              Completer<Map<String, dynamic>>();
          appels['$i#${partis.where((String x) => x == i).length}'] = c;
          return c.future;
        },
      );
      unawaited(p.octetsImage(fil, idV(1)).then<void>((_) {}, onError: (_) {}));
      unawaited(p.octetsImage(fil, idV(2)).then<void>((_) {}, onError: (_) {}));
      await tester.pump();
      await tester.pump(AppDelais.depotImageMax + const Duration(seconds: 1));
      // « Reessayer » : la relance attend sa place.
      AdresseImage? relance;
      unawaited(
        p.octetsImage(fil, idV(1)).then((AdresseImage? a) => relance = a),
      );
      await tester.pump();
      expect(partis, <String>[idV(1), idV(2)]);
      // La reponse tardive de la premiere lecture arrive.
      appels['${idV(1)}#1']!.complete(reponseV(idV(1)));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(relance?.octets, png);
      expect(
        partis.where((String x) => x == idV(1)).length,
        1,
        reason: 'la relance n\'a pas relu l\'image complete',
      );
      appels['${idV(2)}#1']!.complete(reponseV(idV(2)));
      await tester.pump();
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

/// Relecture adverse du 04/12, points 1 et 2 : une source qui dit l'age du
/// depot d'une image en attente, tel que la base le rend, et l'abandonne
/// selon [reponse].
class _SourceEnAttente extends _SourceRefusee implements DepotsEnAttenteFil {
  _SourceEnAttente(super.png, {this.age, this.reponse});

  /// L'age rendu par la base ; `null` : illisible.
  Duration? age;
  final Future<IssueAbandon> Function()? reponse;
  final List<String> abandons = <String>[];
  int lectures = 0;

  @override
  Future<Duration?> ageDepot(String imageId) async {
    lectures++;
    return age;
  }

  @override
  Future<IssueAbandon> abandonnerDepot(String imageId) {
    abandons.add(imageId);
    return (reponse ?? () async => IssueAbandon.abandonne)();
  }
}

/// Un stockage dont le `PUT` ne repond jamais : seule l'interruption de la
/// requete (`abortTrigger`) le ferme.
class _ClientDepotFige extends http.BaseClient {
  int envoyes = 0;
  int interrompus = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    envoyes++;
    final Completer<http.StreamedResponse> reponse =
        Completer<http.StreamedResponse>();
    if (request case http.Abortable(:final Future<void> abortTrigger)) {
      unawaited(
        abortTrigger.then<void>((_) {
          interrompus++;
          reponse.completeError(http.RequestAbortedException(request.url));
        }),
      );
    }
    return reponse.future;
  }
}

/// Un reseau qui passe hors ligne puis revient, a la demande.
class _ReseauReglable implements ServiceReseau {
  final StreamController<bool> _flux = StreamController<bool>.broadcast();
  bool _hors = false;

  void etat(bool hors) {
    _hors = hors;
    _flux.add(hors);
  }

  Future<void> fermer() => _flux.close();

  @override
  Stream<bool> horsLigne() async* {
    yield _hors;
    yield* _flux.stream;
  }
}

/// Revue finale du 04/12, point 7 : l'enregistrement de l'appareil, refuse ou
/// non.
class _EnregistrementRefuse implements PortEnregistrementFichier {
  _EnregistrementRefuse({required this.refuse});

  final bool refuse;

  @override
  Future<String?> enregistrerCopie({
    required List<int> octets,
    required String nomFichierPropose,
    required String typeMime,
  }) async {
    if (refuse) throw StateError('refus du navigateur');
    return 'image.jpg';
  }
}
