// LIVRES-1, captures « apres » : la page du Mushaf quand les polices du Coran
// ne sont plus dans le manifeste (pubspec modifie par le directeur). Le
// harnais ne charge PAS UthmanicHafs ni UthmanTahaNaskh : c'est le moteur des
// livres qui les donne (chemin du navigateur : lues, verifiees, gardees), et
// aucune surcharge ne dit la police disponible. Page 544, 390 et 1440, clair ;
// puis l'attente (police en chargement) et l'echec (« Reessayer »), en 390.
//
// Saute sans CAPTURE_DIR. Sortie : docs/current/captures/E2E/LIVRES-1/.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/catalogue_livres.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/theme/polices_differees.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../support/mushaf_15l.dart';
import 'outil_capture.dart';

/// Le paquet de l'application, sans les polices du Coran dans le manifeste :
/// ce que produira le `pubspec.yaml` modifie.
class _PaquetSansCoran extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key != 'FontManifest.json') return rootBundle.load(key);
    final List<Object?> familles =
        jsonDecode(await rootBundle.loadString(key)) as List<Object?>;
    return ByteData.sublistView(
      utf8.encode(
        jsonEncode(<Object?>[
          for (final Object? f in familles)
            if (!policesLivres.containsKey(
              (f! as Map<String, Object?>)['family'],
            ))
              f,
        ]),
      ),
    );
  }
}

void main() {
  group('Capture : LIVRES-1 apres', skip: sautSansCapture, () {
    setUpAll(() async {
      neutraliserStockageAppareil();
      final _PaquetSansCoran paquet = _PaquetSansCoran();
      // Les familles du manifeste modifie, comme `chargerPolicesDuDepot`, sans
      // celles du Coran.
      for (final Object? f in jsonDecode(
        await paquet.loadString('FontManifest.json'),
      ) as List<Object?>) {
        final Map<String, Object?> famille = f! as Map<String, Object?>;
        final FontLoader chargeur = FontLoader(famille['family']! as String);
        for (final Object? a in famille['fonts']! as List<Object?>) {
          chargeur.addFont(
            rootBundle.load((a! as Map<String, Object?>)['asset']! as String),
          );
        }
        await chargeur.load();
      }
      await chargerPolicesDifferees(familles: policesDifferees.keys);
      // Le moteur des livres, chemin du navigateur : le depot est vide, les
      // fichiers sont lus, verifies, gardes, puis enregistres.
      oublierPolicesLivres();
      final DepotLivresMemoire depot = DepotLivresMemoire();
      final bool pretes = await PolicesLivres(
        chargeur: ChargeurLivres(depot: depot, fichiersAppLocaux: false),
        paquet: paquet,
      ).preparer(policesCoran);
      expect(pretes, isTrue);
      final List<EntreeDepot> gardees = await depot.inventaire();
      expect(gardees.map((EntreeDepot e) => e.id).toSet(), <String>{
        'police/UthmanicHafs',
        'police/UthmanTahaNaskh',
      });
      debugPrint(
        'MOTEUR polices chargees par le moteur et gardees : '
        '${gardees.map((EntreeDepot e) => '${e.cle} (${e.taille} octets)').join(', ')}',
      );
    });
    setUp(masquerRubanDebug);

    for (final (String nom, Size taille) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1440', const Size(1440, 900)),
    ]) {
      testWidgets('page 544 $nom, police donnee par le moteur', (
        WidgetTester tester,
      ) async {
        await monterPageMadina15(
          tester,
          page: 544,
          taille: taille,
          policeParLeMoteur: true,
          ecranComplet: true,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(PageMadina15), findsWidgets);
        expect(find.byKey(TexteDePage.cleCoranIndisponible), findsNothing);
        debugPrint('PNG ${await capturer(tester, 'apres_mushaf_p544_$nom')}');
      });
    }

    testWidgets('police en chargement 390 : l attente, jamais le texte', (
      WidgetTester tester,
    ) async {
      await monterPageMadina15(
        tester,
        page: 544,
        taille: const Size(390, 844),
        policeEnAttente: true,
        ecranComplet: true,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(PageMadina15), findsNothing);
      expect(find.byType(Skeleton), findsWidgets);
      debugPrint('PNG ${await capturer(tester, 'apres_chargement_390')}');
    });

    testWidgets('police en echec 390 : la phrase et « Reessayer »', (
      WidgetTester tester,
    ) async {
      await monterPageMadina15(
        tester,
        page: 544,
        taille: const Size(390, 844),
        policeMushaf: false,
        ecranComplet: true,
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(TexteDePage.cleCoranIndisponible), findsWidgets);
      expect(find.text('Réessayer'), findsWidgets);
      debugPrint('PNG ${await capturer(tester, 'apres_echec_390')}');
    });
  });
}
