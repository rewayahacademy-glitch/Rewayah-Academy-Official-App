// NOS-ENSEIGNANTS-PHOTOS (12/12/2026) : captures avant / apres de la liste,
// 390x844 et 1280x800, avec des donnees de demonstration seulement : des noms
// de fiction et des portraits GENERES (pastilles de couleur, tete et epaules),
// servis par un petit serveur local. Aucune vraie personne, aucune vraie photo.
//
// « Avant » : `CAPTURE_AVANT=1` (le code de `origin/main`, la signature de la
// photo refusee comme en production, donc les initiales). « Apres » : sans
// cette variable. Jamais sans CAPTURE_DIR.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/nos_enseignants/nos_enseignants_page.dart';
import 'package:rewayah_academy/features/nos_enseignants/port_nos_enseignants.dart';

import '../support/harnais.dart';
import 'outil_capture.dart';

const List<(String, String, String, String, String)> _gens =
    <(String, String, String, String, String)>[
      ('Aminata', 'D', 'female', 'Africa/Dakar', 'francais'),
      ('Bilal', 'N', 'male', 'Europe/Paris', 'francais'),
      ('Chafik', 'S', 'male', 'Africa/Casablanca', 'ar'),
      ('Dalila', 'K', 'female', 'Africa/Algiers', 'ar'),
      ('Ibrahima', 'T', 'male', 'Africa/Conakry', 'poular'),
      ('Khadija', 'M', 'female', 'Europe/Brussels', 'francais'),
    ];

class _Port implements PortNosEnseignants {
  final List<EnseignantVitrine> _l = <EnseignantVitrine>[
    for (int i = 0; i < _gens.length; i++)
      EnseignantVitrine.depuisJson(<String, Object?>{
        'id': 'demo-$i',
        'prenom': _gens[i].$1,
        'initiale': _gens[i].$2,
        'genre': _gens[i].$3,
        'fuseau': _gens[i].$4,
        'langues': <String>[_gens[i].$5],
        'photo': <String, Object?>{
          'seau': 'photos_enseignants',
          'cle': 'demo-$i/photo.jpg',
        },
      }),
  ];

  @override
  Future<PageCurseur<EnseignantVitrine>> lister({
    String? recherche,
    String? genre,
    String? langue,
    List<String>? fuseaux,
    String? curseur,
    int taille = taillePageVitrine,
  }) async => PageCurseur<EnseignantVitrine>(
    lignes: curseur == null ? _l.sublist(0, 4) : _l.sublist(4),
    total: 577,
    suivant: curseur == null ? '4' : '8',
    taille: 4,
  );

  @override
  Future<ValeursFiltresVitrine> filtres() async => const ValeursFiltresVitrine(
    total: 577,
    genres: <String>['female', 'male'],
    langues: <String>['francais', 'ar', 'poular'],
    fuseaux: <String>['Africa/Dakar', 'Europe/Paris'],
  );

  @override
  Future<FicheEnseignantVitrine?> fiche(String id) async => null;
}

/// Un portrait genere : fond de couleur, tete et epaules.
Future<Uint8List> _portrait(int i) async {
  const List<Color> fonds = <Color>[
    Color(0xFF8652E6),
    Color(0xFF3E8E7E),
    Color(0xFFD08C3C),
    Color(0xFF4F7CBF),
    Color(0xFFBF5B7B),
    Color(0xFF6B8E3E),
  ];
  final ui.PictureRecorder r = ui.PictureRecorder();
  final Canvas c = Canvas(r);
  c.drawRect(
    const Rect.fromLTWH(0, 0, 160, 160),
    Paint()..color = fonds[i % fonds.length],
  );
  final Paint corps = Paint()..color = const Color(0xFFF4EFE8);
  c.drawOval(const Rect.fromLTWH(20, 110, 120, 110), corps);
  c.drawCircle(const Offset(80, 70), 30, corps);
  final ui.Image img = await r.endRecording().toImage(160, 160);
  return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer
      .asUint8List();
}

void main() {
  final bool avant = Platform.environment['CAPTURE_AVANT'] == '1';
  setUpAll(chargerPolicesDuDepot);

  group('Capture : NOS-ENSEIGNANTS-PHOTOS', skip: sautSansCapture, () {
    for (final (String nom, Size taille) in <(String, Size)>[
      ('390x844', const Size(390, 844)),
      ('1280x800', const Size(1280, 800)),
    ]) {
      testWidgets('liste_$nom', (WidgetTester tester) async {
        masquerRubanDebug();
        LocaleSettings.setLocaleSync(AppLocale.fr);
        fixerVueCapture(tester, taille, 1);
        late HttpServer serveur;
        final HttpOverrides? ancien = HttpOverrides.current;
        await tester.runAsync(() async {
          serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          final List<Uint8List> png = <Uint8List>[
            for (int i = 0; i < _gens.length; i++) await _portrait(i),
          ];
          unawaited(
            serveur.forEach((HttpRequest q) {
              final int i =
                  int.tryParse(q.uri.pathSegments.last.split('.').first) ?? 0;
              q.response.headers.contentType = ContentType('image', 'png');
              q.response.add(png[i]);
              unawaited(q.response.close());
            }),
          );
        });
        HttpOverrides.global = null;
        addTearDown(() async {
          HttpOverrides.global = ancien;
          await serveur.close(force: true);
        });
        final List<Override> surcharges = <Override>[
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(
              const SessionState(
                resolue: true,
                role: AppRole.guardian,
                profileId: 'moi',
                accountStatus: AccountStatus.active,
                lectureProfil: LectureProfil.presente,
              ),
            ),
          ),
          serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
          portNosEnseignantsProvider.overrideWithValue(_Port()),
          photoPersonneProvider.overrideWith((Ref ref, String id) async {
            // Avant : la signature etait refusee par le seau, donc aucune URL.
            if (avant) return null;
            final int i = int.parse(id.split('-').last);
            return 'http://127.0.0.1:${serveur.port}/$i.png';
          }),
        ];
        await tester.pumpWidget(
          hoteCapture(
            NosEnseignantsPage(
              ouvrirFiche: (BuildContext _, String id) {},
              onRetour: () {},
            ),
            surcharges: surcharges,
            themeMode: ThemeMode.light,
          ),
        );
        await stabiliser(tester);
        Future<void> precharger() async {
          await tester.runAsync(() async {
            for (final Element e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
        }

        await precharger();
        final String d = avant ? 'avant' : 'apres';
        debugPrint(
          'PNG ${await capturerVue(tester, 'NOS-ENSEIGNANTS-PHOTOS/${d}_liste_$nom')}',
        );
        if (!avant) {
          await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
          await stabiliser(tester);
          await precharger();
          debugPrint(
            'PNG ${await capturerVue(tester, 'NOS-ENSEIGNANTS-PHOTOS/apres_page2_$nom')}',
          );
        }
      });
    }
  });
}
