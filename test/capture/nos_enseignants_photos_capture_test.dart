// NOS-ENSEIGNANTS-PHOTOS (12/12/2026) : captures avant / apres de la liste,
// 390x844 et 1280x800, avec des donnees de demonstration seulement : des noms
// de fiction et des portraits GENERES (pastilles de couleur, tete et epaules),
// servis par un petit serveur local. Aucune vraie personne, aucune vraie photo.
//
// « Avant » : `CAPTURE_AVANT=1` (le code de `origin/main`, la signature de la
// photo refusee comme en production, donc les initiales). « Apres » : sans
// cette variable. Jamais sans CAPTURE_DIR.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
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

/// Un portrait genere, sans aucune image du monde reel : fond de couleur, tete
/// et epaules (un PNG ecrit a la main, 160 x 160, RVB).
Uint8List _portrait(int i) {
  const List<List<int>> fonds = <List<int>>[
    <int>[0x86, 0x52, 0xE6],
    <int>[0x3E, 0x8E, 0x7E],
    <int>[0xD0, 0x8C, 0x3C],
    <int>[0x4F, 0x7C, 0xBF],
    <int>[0xBF, 0x5B, 0x7B],
    <int>[0x6B, 0x8E, 0x3E],
  ];
  const int n = 160;
  final List<int> fond = fonds[i % fonds.length];
  final BytesBuilder brut = BytesBuilder();
  for (int y = 0; y < n; y++) {
    brut.addByte(0);
    for (int x = 0; x < n; x++) {
      final double tete = (x - 80) * (x - 80) + (y - 70) * (y - 70) + 0.0;
      final double epaules =
          ((x - 80) / 60) * ((x - 80) / 60) +
          ((y - 165) / 55) * ((y - 165) / 55);
      final bool clair = tete <= 900 || epaules <= 1;
      brut.add(clair ? <int>[0xF4, 0xEF, 0xE8] : fond);
    }
  }
  final BytesBuilder png = BytesBuilder()
    ..add(<int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void bloc(String type, List<int> donnees) {
    final List<int> t = type.codeUnits;
    final ByteData lg = ByteData(4)..setUint32(0, donnees.length);
    png
      ..add(lg.buffer.asUint8List())
      ..add(t)
      ..add(donnees);
    final ByteData crc = ByteData(4)
      ..setUint32(0, _crc32(<int>[...t, ...donnees]));
    png.add(crc.buffer.asUint8List());
  }

  final ByteData tete = ByteData(13)
    ..setUint32(0, n)
    ..setUint32(4, n)
    ..setUint8(8, 8)
    ..setUint8(9, 2);
  bloc('IHDR', tete.buffer.asUint8List());
  bloc('IDAT', ZLibCodec().encode(brut.toBytes()));
  bloc('IEND', const <int>[]);
  return png.toBytes();
}

int _crc32(List<int> octets) {
  int c = 0xFFFFFFFF;
  for (final int o in octets) {
    c ^= o;
    for (int k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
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
        // Les portraits generes entrent dans le cache d'images sous l'adresse
        // que la page demandera : aucun reseau, aucun serveur.
        await tester.runAsync(() async {
          for (int i = 0; i < _gens.length; i++) {
            final ui.Image image = await decodeImageFromList(_portrait(i));
            PaintingBinding.instance.imageCache.putIfAbsent(
              NetworkImage('https://demo.test/$i.png'),
              () => OneFrameImageStreamCompleter(
                SynchronousFuture<ImageInfo>(ImageInfo(image: image)),
              ),
            );
          }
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
            return 'https://demo.test/$i.png';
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
          // Les drapeaux (images embarquees) se chargent hors du temps du test.
          await tester.runAsync(() async {
            for (final Element e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await tester.pump();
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
