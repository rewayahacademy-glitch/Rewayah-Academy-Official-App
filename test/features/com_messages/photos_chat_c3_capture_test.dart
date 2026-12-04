// C3 PHOTOS DU CHAT : captures R3 (sautees sans CAPTURE_DIR), dans
// `docs/current/captures/E2E/C3-PHOTOS/`. Le fil avec une photo envoyee et une
// photo recue, puis l'apercu en grand, a 390 et 1440, en francais et en arabe.
//
// Revue adverse du 04/12, point 13 : les nouveaux etats, aux memes tailles et
// dans les memes langues : la photo qui ne s'affiche pas (« Reessayer »), la
// phrase du plafond, l'apercu en erreur, puis le choix de photo refuse et le
// choix qui n'a pas abouti.
//
// Relecture adverse du 04/12, point 5 : l'envoi qui n'a pas abouti (apres la
// borne de 10 min, a cote d'une photo encore en attente, puis la phrase d'un
// « Supprimer » en echec) ; le cadre d'erreur sur une miniature peinte (apercu
// en grand) ; les phrases d'« Enregistrer », une par cause.
//
// Revue adverse finale du 04/12, point 4 : la liste des miniatures en echec
// (et le secours aussi) : la phrase et « Reessayer ».
//
// Le chemin capture est celui du constat du directeur : les adresses signees
// ne se lisent pas (octets illisibles, comme le GET refuse du navigateur) ;
// les images peintes sont les octets rendus par le serveur (secours C3).

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/apercu_image.dart';
import 'package:rewayah_academy/core/communications/image_bulle.dart';
import 'package:rewayah_academy/core/communications/image_message.dart';
import 'package:rewayah_academy/core/communications/textes_fil_communication.dart';
import 'package:rewayah_academy/core/fichiers/selecteur_image.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/com_messages/barre_conversation.dart';

import '../../capture/outil_capture.dart';

/// Une photo de paysage (ciel, soleil, deux collines), pour que la capture
/// montre une vraie image et non un aplat.
Future<Uint8List> _paysage(int l, int h, {bool soir = false}) async {
  final ui.PictureRecorder enregistreur = ui.PictureRecorder();
  final ui.Canvas toile = ui.Canvas(enregistreur);
  final ui.Rect tout = ui.Rect.fromLTWH(0, 0, l.toDouble(), h.toDouble());
  toile.drawRect(
    tout,
    ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset.zero,
        ui.Offset(0, h.toDouble()),
        soir
            ? const <ui.Color>[ui.Color(0xFF3B2A6B), ui.Color(0xFFF2A65A)]
            : const <ui.Color>[ui.Color(0xFF6FB7E8), ui.Color(0xFFDCEFFA)],
      ),
  );
  toile.drawCircle(
    ui.Offset(l * 0.72, h * 0.34),
    h * 0.12,
    ui.Paint()
      ..color = soir ? const ui.Color(0xFFFFD27A) : const ui.Color(0xFFFFF3B0),
  );
  for (final (double y, ui.Color c) in <(double, ui.Color)>[
    (0.62, soir ? const ui.Color(0xFF5B3F6E) : const ui.Color(0xFF7DB36A)),
    (0.74, soir ? const ui.Color(0xFF2E2240) : const ui.Color(0xFF4E8A43)),
  ]) {
    final ui.Path colline = ui.Path()
      ..moveTo(0, h * y)
      ..quadraticBezierTo(l * 0.35, h * (y - 0.18), l * 0.7, h * y)
      ..quadraticBezierTo(
        l * 0.88,
        h * (y + 0.08),
        l.toDouble(),
        h * (y - 0.04),
      )
      ..lineTo(l.toDouble(), h.toDouble())
      ..lineTo(0, h.toDouble())
      ..close();
    toile.drawPath(colline, ui.Paint()..color = c);
  }
  final ui.Image image = await enregistreur.endRecording().toImage(l, h);
  final ByteData? donnees = await image.toByteData(
    format: ui.ImageByteFormat.png,
  );
  image.dispose();
  return donnees!.buffer.asUint8List();
}

const ImageMessage _envoyee = ImageMessage(
  id: 'img-envoyee',
  largeur: 1200,
  hauteur: 900,
  couleurMoyenne: '#8fc4e6',
);
const ImageMessage _recue = ImageMessage(
  id: 'img-recue',
  largeur: 900,
  hauteur: 1200,
  couleurMoyenne: '#7a5a8c',
);

AdresseImage _illisible(String url) => AdresseImage(
  url: url,
  expireLe: DateTime.utc(2099),
  octets: Uint8List.fromList(<int>[1, 2, 3, 4]),
);

/// Adresses refusees, octets rendus par le serveur.
class _SourceC3 implements SourceImagesFil, SecoursImagesFil {
  _SourceC3(this.photos);

  final Map<String, Uint8List> photos;

  AdresseImage? _octets(String id) {
    final Uint8List? o = photos[id];
    return o == null
        ? null
        : AdresseImage(
            url: 'octets:$id',
            expireLe: DateTime.utc(2099),
            octets: o,
          );
  }

  @override
  Future<Map<String, AdresseImage>> miniatures({bool frais = false}) async =>
      <String, AdresseImage>{
        for (final String id in photos.keys) id: _illisible('m-$id'),
      };

  @override
  Future<AdresseImage?> image(String imageId) async => _illisible('c-$imageId');

  @override
  Future<AdresseImage?> octetsMiniature(String imageId) async =>
      _octets(imageId);

  @override
  Future<AdresseImage?> octetsImage(String imageId) async => _octets(imageId);

  @override
  AdresseImage? miniatureGardee(String imageId) => _octets(imageId);
}

/// Revue adverse du 04/12, point 13 : les adresses ne se lisent pas, et le
/// serveur ne rend rien : la photo recue en panne passagere, la photo envoyee
/// au plafond ; l'image complete est absente.
class _SourceEnEchec implements SourceImagesFil, SecoursImagesFil {
  _SourceEnEchec(this.ids, {required this.plafond});

  final List<String> ids;

  /// L'image dont la lecture tombe sur le plafond du serveur.
  final String plafond;

  @override
  Future<Map<String, AdresseImage>> miniatures({bool frais = false}) async =>
      <String, AdresseImage>{
        for (final String id in ids) id: _illisible('m-$id'),
      };

  @override
  Future<AdresseImage?> image(String imageId) async => null;

  @override
  Future<AdresseImage?> octetsMiniature(String imageId) async =>
      throw EchecImage(
        imageId == plafond ? RefusImage.limiteLecture : RefusImage.reseau,
      );

  @override
  Future<AdresseImage?> octetsImage(String imageId) async =>
      throw const EchecImage(RefusImage.reseau);

  @override
  AdresseImage? miniatureGardee(String imageId) => null;
}

/// Revue adverse finale du 04/12, point 4 : la liste des miniatures echoue
/// (refus du serveur), le repli et le secours aussi.
class _ListeEnPanne implements SourceImagesFil, SecoursImagesFil {
  @override
  Future<Map<String, AdresseImage>> miniatures({bool frais = false}) async =>
      throw const EchecImage(RefusImage.stockageIndisponible);

  @override
  Future<AdresseImage?> image(String imageId) async =>
      throw const EchecImage(RefusImage.stockageIndisponible);

  @override
  Future<AdresseImage?> octetsMiniature(String imageId) async =>
      throw const EchecImage(RefusImage.stockageIndisponible);

  @override
  Future<AdresseImage?> octetsImage(String imageId) async =>
      throw const EchecImage(RefusImage.stockageIndisponible);

  @override
  AdresseImage? miniatureGardee(String imageId) => null;
}

/// Relecture adverse du 04/12, point 5 : deux photos envoyees restees « en
/// attente » sans brouillon local ; [ages] dit l'age de leur depot, tel que
/// la base le rend ; « Supprimer » tombe sur une panne du reseau.
class _SourceAttente
    implements SourceImagesFil, SecoursImagesFil, DepotsEnAttenteFil {
  _SourceAttente(this.ages);

  final Map<String, Duration> ages;

  @override
  Future<Map<String, AdresseImage>> miniatures({bool frais = false}) async =>
      <String, AdresseImage>{};

  @override
  Future<AdresseImage?> image(String imageId) async => null;

  @override
  Future<AdresseImage?> octetsMiniature(String imageId) async => null;

  @override
  Future<AdresseImage?> octetsImage(String imageId) async => null;

  @override
  AdresseImage? miniatureGardee(String imageId) => null;

  @override
  Future<Duration?> ageDepot(String imageId) async => ages[imageId];

  @override
  Future<IssueAbandon> abandonnerDepot(String imageId) async =>
      throw const EchecImage(RefusImage.reseau);
}

/// Le navigateur accepte (ou refuse) la copie de l'image.
class _Enregistrement implements PortEnregistrementFichier {
  _Enregistrement({required this.refuse});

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

AdresseImage _peinte(Uint8List o) => AdresseImage(
  url: 'octets:miniature',
  expireLe: DateTime.utc(2099),
  octets: o,
);

Future<void> _laisserCharger(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('captures', () {
    late Uint8List jour;
    late Uint8List soir;

    setUpAll(() async {
      await chargerPolicesDuDepot();
      jour = await _paysage(1200, 900);
      soir = await _paysage(900, 1200, soir: true);
    });
    setUp(masquerRubanDebug);

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      // Revue adverse finale 2 du 04/12, point 8 : le theme sombre (bulle
      // violette, etats en attente et en echec), a 390 et 1440, en francais.
      for (final (double largeur, bool sombre) in <(double, bool)>[
        (390, false),
        (1440, false),
        (390, true),
        (1440, true),
      ]) {
        if (sombre && langue == AppLocale.ar) continue;
        final bool ar = langue == AppLocale.ar;
        final String suffixe =
            '${largeur.toInt()}-${langue.languageCode}${sombre ? '-sombre' : ''}';
        final ThemeMode theme = sombre ? ThemeMode.dark : ThemeMode.light;
        testWidgets('fil et apercu $suffixe', (WidgetTester tester) async {
          fixerVueCapture(tester, Size(largeur, largeur < 600 ? 844 : 900), 1);
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          final _SourceC3 source = _SourceC3(<String, Uint8List>{
            _envoyee.id: jour,
            _recue.id: soir,
          });
          await tester.pumpWidget(
            hoteCapture(
              themeMode: theme,
              Scaffold(
                body: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      BarreConversation.libre(
                        titre: 'Amina',
                        ligne: ar ? 'ولية أمر' : 'Parent',
                      ),
                      Expanded(
                        child: FilDiscussion(
                          pleinEcran: true,
                          messages: <MessageFil>[
                            MessageFil(
                              id: 'm1',
                              auteur: 'Amina',
                              texte: ar
                                  ? 'السلام عليكم، هذه صورة دفتر ابني.'
                                  : 'Bonjour, voici le cahier de mon fils.',
                              horodatage: '10:01',
                              deSoi: false,
                              instant: DateTime.utc(2026, 12, 3, 10, 1),
                            ),
                            MessageFil(
                              id: 'm2',
                              auteur: 'Amina',
                              texte: '[image]',
                              horodatage: '10:02',
                              deSoi: false,
                              instant: DateTime.utc(2026, 12, 3, 10, 2),
                              image: _recue,
                            ),
                            MessageFil(
                              id: 'm3',
                              auteur: 'Vous',
                              texte: '[image]',
                              horodatage: '10:04',
                              deSoi: true,
                              instant: DateTime.utc(2026, 12, 3, 10, 4),
                              image: _envoyee,
                            ),
                            MessageFil(
                              id: 'm4',
                              auteur: 'Vous',
                              texte: ar
                                  ? 'شكرًا، وصلت الصورة.'
                                  : 'Merci, la photo est bien arrivée.',
                              horodatage: '10:05',
                              deSoi: true,
                              instant: DateTime.utc(2026, 12, 3, 10, 5),
                            ),
                          ],
                          textes: textesFilCommunication(),
                          onEnvoyer: (String _) async {},
                          images: source,
                          deuxChoixPhoto: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await _laisserCharger(tester);
          await _laisserCharger(tester);
          expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
          await capturerVue(tester, 'C3-PHOTOS/fil-$suffixe');

          // L'apercu en grand de la photo envoyee (la premiere bulle du fil inverse).
          await tester.tap(find.byType(ImageDeBulle).first);
          await tester.pump();
          await stabiliser(tester);
          await _laisserCharger(tester);
          await _laisserCharger(tester);
          await capturerVue(tester, 'C3-PHOTOS/apercu-$suffixe');
        });

        if (!sombre) {
          testWidgets('etats en echec $suffixe', (WidgetTester tester) async {
            fixerVueCapture(
              tester,
              Size(largeur, largeur < 600 ? 844 : 900),
              1,
            );
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            int choix = 0;
            await tester.pumpWidget(
              hoteCapture(
                Scaffold(
                  body: SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        BarreConversation.libre(
                          titre: 'Amina',
                          ligne: ar ? 'ولية أمر' : 'Parent',
                        ),
                        Expanded(
                          child: FilDiscussion(
                            pleinEcran: true,
                            messages: <MessageFil>[
                              MessageFil(
                                id: 'm2',
                                auteur: 'Amina',
                                texte: '[image]',
                                horodatage: '10:02',
                                deSoi: false,
                                instant: DateTime.utc(2026, 12, 3, 10, 2),
                                image: _recue,
                              ),
                              MessageFil(
                                id: 'm3',
                                auteur: 'Vous',
                                texte: '[image]',
                                horodatage: '10:04',
                                deSoi: true,
                                instant: DateTime.utc(2026, 12, 3, 10, 4),
                                image: _envoyee,
                              ),
                            ],
                            textes: textesFilCommunication(),
                            onEnvoyer: (String _) async {},
                            images: _SourceEnEchec(<String>[
                              _recue.id,
                              _envoyee.id,
                            ], plafond: _envoyee.id),
                            deuxChoixPhoto: false,
                            // Le premier choix : acces refuse ; le second : un
                            // selecteur deja ouvert.
                            choisirImage: (SourceImage _) async {
                              choix++;
                              throw PlatformException(
                                code: choix == 1
                                    ? 'photo_access_denied'
                                    : 'already_active',
                              );
                            },
                            onEnvoyerImage: (
                              String _,
                              String _,
                              ImagePrete _,
                              ProgressionImage _,
                            ) async {},
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
            await _laisserCharger(tester);
            await _laisserCharger(tester);
            expect(find.byKey(ImageDeBulle.cleEchec), findsNWidgets(2));
            await capturerVue(tester, 'C3-PHOTOS/echec-fil-$suffixe');

            // L'apercu en grand de la photo envoyee : ni adresse ni octets.
            final Finder bulle = find.byType(ImageDeBulle).first;
            await tester.tapAt(tester.getTopLeft(bulle) + const Offset(16, 16));
            await tester.pump();
            await stabiliser(tester);
            await _laisserCharger(tester);
            await tester.pump(AppDelais.requeteMax);
            await _laisserCharger(tester);
            expect(find.byKey(ImageDeBulle.cleEchec), findsWidgets);
            await capturerVue(tester, 'C3-PHOTOS/echec-apercu-$suffixe');
            tester.state<NavigatorState>(find.byType(Navigator).first).pop();
            await tester.pump();
            await stabiliser(tester);

            await tester.tap(find.byKey(FilDiscussion.cleImage));
            await tester.pump();
            await tester.pump();
            expect(find.byKey(FilDiscussion.cleChoixEchec), findsOne);
            await capturerVue(tester, 'C3-PHOTOS/choix-refuse-$suffixe');
            await tester.tap(find.byKey(FilDiscussion.cleImage));
            await tester.pump();
            await tester.pump();
            expect(find.byKey(FilDiscussion.cleChoixEchec), findsOne);
            await capturerVue(tester, 'C3-PHOTOS/choix-echec-$suffixe');
          });
        }

        testWidgets('envoi non abouti $suffixe', (WidgetTester tester) async {
          fixerVueCapture(tester, Size(largeur, largeur < 600 ? 844 : 900), 1);
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          final DateTime maintenant = DateTime.utc(2026, 12, 4, 12);
          const ImageMessage ancienne = ImageMessage(
            id: 'img-ancienne',
            largeur: 1200,
            hauteur: 900,
            etat: EtatImageMessage.enAttente,
          );
          const ImageMessage recente = ImageMessage(
            id: 'img-recente',
            largeur: 1200,
            hauteur: 900,
            etat: EtatImageMessage.enAttente,
          );
          await tester.pumpWidget(
            hoteCapture(
              themeMode: theme,
              Scaffold(
                body: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      BarreConversation.libre(
                        titre: 'Amina',
                        ligne: ar ? 'ولية أمر' : 'Parent',
                      ),
                      Expanded(
                        child: FilDiscussion(
                          pleinEcran: true,
                          horloge: () => maintenant,
                          messages: <MessageFil>[
                            MessageFil(
                              id: 'm1',
                              auteur: 'Vous',
                              texte: '[image]',
                              horodatage: '11:40',
                              deSoi: true,
                              instant: DateTime.utc(2026, 12, 4, 11, 40),
                              image: ancienne,
                            ),
                            MessageFil(
                              id: 'm2',
                              auteur: 'Vous',
                              texte: '[image]',
                              horodatage: '11:59',
                              deSoi: true,
                              instant: DateTime.utc(2026, 12, 4, 11, 59),
                              image: recente,
                            ),
                          ],
                          textes: textesFilCommunication(),
                          onEnvoyer: (String _) async {},
                          images: _SourceAttente(<String, Duration>{
                            ancienne.id: const Duration(minutes: 20),
                            recente.id: const Duration(minutes: 1),
                          }),
                          deuxChoixPhoto: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await _laisserCharger(tester);
          expect(find.byKey(FilDiscussion.cleEnvoiInabouti), findsOne);
          expect(find.byKey(FilDiscussion.cleEnvoiEnAttente), findsOne);
          await capturerVue(tester, 'C3-PHOTOS/envoi-non-abouti-$suffixe');

          await tester.tap(find.byKey(FilDiscussion.cleIconeEchec));
          await tester.pump();
          await stabiliser(tester);
          await tester.tap(find.text(t.com.messages.images.supprimerEchec));
          await tester.pump();
          await stabiliser(tester);
          await _laisserCharger(tester);
          expect(find.text(t.com.messages.images.abandonReseau), findsOne);
          await capturerVue(
            tester,
            'C3-PHOTOS/envoi-non-abouti-supprimer-echec-$suffixe',
          );
        });

        // Revue adverse finale du 04/12, point 4 : la liste des miniatures
        // echoue, et le secours aussi : la phrase et « Reessayer », jamais le
        // reflet sans fin.
        testWidgets('liste en echec $suffixe', (WidgetTester tester) async {
          fixerVueCapture(tester, Size(largeur, largeur < 600 ? 844 : 900), 1);
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          const ImageMessage photo = ImageMessage(
            id: 'img-liste',
            largeur: 1200,
            hauteur: 900,
            couleurMoyenne: '#8fb8d8',
          );
          await tester.pumpWidget(
            hoteCapture(
              themeMode: theme,
              Scaffold(
                body: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      BarreConversation.libre(
                        titre: 'Amina',
                        ligne: ar ? 'ولية أمر' : 'Parent',
                      ),
                      Expanded(
                        child: FilDiscussion(
                          pleinEcran: true,
                          horloge: () => DateTime.utc(2026, 12, 4, 12),
                          messages: <MessageFil>[
                            MessageFil(
                              id: 'm-liste',
                              auteur: 'Amina',
                              texte: '[image]',
                              horodatage: '11:40',
                              deSoi: false,
                              instant: DateTime.utc(2026, 12, 4, 11, 40),
                              image: photo,
                            ),
                          ],
                          textes: textesFilCommunication(),
                          onEnvoyer: (String _) async {},
                          images: _ListeEnPanne(),
                          deuxChoixPhoto: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await _laisserCharger(tester);
          expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
          expect(find.byKey(ImageDeBulle.cleReflet), findsNothing);
          await capturerVue(tester, 'C3-PHOTOS/liste-en-echec-$suffixe');
        });

        if (!sombre) {
          testWidgets('cadre d\'erreur sur miniature peinte $suffixe', (
            WidgetTester tester,
          ) async {
            fixerVueCapture(
              tester,
              Size(largeur, largeur < 600 ? 844 : 900),
              1,
            );
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            // Le composant de l'apercu, ImageDeBulle, isole : dans l'apercu reel
            // ce cadre ne dure que le temps du repli (la miniature deja lue,
            // rendue aussitot) ; ici le repli ne repond pas, pour le montrer.
            final double l = largeur < 600 ? largeur - 32 : 640;
            Widget monter(AdresseImage adresse) => hoteCapture(
              Scaffold(
                body: Center(
                  child: ImageDeBulle(
                    image: _envoyee,
                    taille: TailleImageBulle(l, l * 3 / 4),
                    adresse: adresse,
                    secoursComplet: () async =>
                        throw const EchecImage(RefusImage.reseau),
                    repli: () => Completer<AdresseImage?>().future,
                  ),
                ),
              ),
            );
            await tester.pumpWidget(
              monter(
                AdresseImage(
                  url: 'https://r2.test/fil/img-envoyee/miniature.webp',
                  expireLe: DateTime.utc(2099),
                  octets: jour,
                ),
              ),
            );
            await _laisserCharger(tester);
            // L'image complete (un autre objet) ne se lit pas, et le serveur ne
            // la rend pas.
            await tester.pumpWidget(
              monter(_illisible('https://r2.test/fil/img-envoyee/image.webp')),
            );
            await _laisserCharger(tester);
            await _laisserCharger(tester);
            expect(find.byKey(ImageDeBulle.cleEchec), findsOne);
            expect(
              find.byKey(const ValueKey<String>('image-bulle-dessous')),
              findsOne,
            );
            await capturerVue(
              tester,
              'C3-PHOTOS/cadre-erreur-miniature-$suffixe',
            );
          });
        }

        // Une capture par phrase d'« Enregistrer » : le nom, le secours du
        // serveur, le refus du navigateur, hors ligne.
        if (!sombre) {
          for (final (String, Future<AdresseImage?> Function(), bool, bool) c
              in <(String, Future<AdresseImage?> Function(), bool, bool)>[
                (
                  'limite',
                  () async => throw const EchecImage(RefusImage.limiteLecture),
                  false,
                  false,
                ),
                (
                  'serveur',
                  () async =>
                      throw const EchecImage(RefusImage.stockageIndisponible),
                  false,
                  false,
                ),
                (
                  'delai',
                  () async => throw TimeoutException('lecture'),
                  false,
                  false,
                ),
                (
                  'hors-ligne',
                  () async =>
                      throw const EchecImage(RefusImage.stockageIndisponible),
                  false,
                  true,
                ),
                ('absente', () async => null, false, false),
                ('appareil', () async => _peinte(jour), true, false),
              ]) {
            testWidgets('enregistrer ${c.$1} $suffixe', (
              WidgetTester tester,
            ) async {
              fixerVueCapture(
                tester,
                Size(largeur, largeur < 600 ? 844 : 900),
                1,
              );
              await tester.runAsync(() => LocaleSettings.setLocale(langue));
              addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
              await tester.pumpWidget(
                hoteCapture(
                  ApercuImage(
                    image: _envoyee,
                    miniature: _peinte(jour),
                    adresseComplete: () async => null,
                    secoursComplet: c.$2,
                  ),
                  surcharges: <Override>[
                    portEnregistrementFichierProvider.overrideWithValue(
                      _Enregistrement(refuse: c.$3),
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
              await capturerVue(
                tester,
                'C3-PHOTOS/enregistrer-${c.$1}-$suffixe',
              );
            });
          }
        }
      }
    }
  }, skip: sautSansCapture);
}
