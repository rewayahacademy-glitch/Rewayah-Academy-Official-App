// La Bibliotheque de l'enseignant sur une tablette et un ordinateur (directeur,
// 21/11/2026 : « jamais une carte ou une colonne de telephone etiree sur toute
// la largeur »). L'ecran est monte par le VRAI routeur dans la vraie coquille :
// la navigation prend sa place.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/features/tc_catalogue/carte_ressource.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../router/support_routeur.dart';
import '../../support/ecrans_larges.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../../teaching_core/b/faux/faux_ports_b.dart';

void main() {
  setUpAll(chargerPolicesDuDepot);

  final List<LibraryResource> rayon = <LibraryResource>[
    for (int i = 1; i <= 8; i++) ressource(id: 'livre-$i', titre: 'Livre $i'),
  ];
  for (final (Size taille, int colonnes) in const <(Size, int)>[
    (telephone, 1),
    (tabletteDebout, 2),
    (tabletteCouchee, 2),
    (ordinateur, 3),
    (grandOrdinateur, 3),
  ]) {
    testWidgets('$taille : $colonnes document(s) par rangee, tous de la meme '
        'largeur', (WidgetTester tester) async {
      final ArtefactsLocaux artefacts = ArtefactsLocaux();
      final SessionState session = sessionActive(AppRole.teacher);
      await monterRouteur(
        tester,
        Routes.tcBibliotheque,
        source: FausseSourceSession(session),
        taille: taille,
        planFil: planFilPour(session),
        surcharges: <Override>[
          portCatalogueProvider.overrideWithValue(
            CatalogueLocal(ressources: rayon),
          ),
          portVersionsRessourceProvider.overrideWithValue(
            VersionsLocales(
              parRessource: <String, List<ResourceVersion>>{
                for (final LibraryResource x in rayon)
                  x.id: <ResourceVersion>[
                    version(id: 'v-${x.id}', resourceId: x.id),
                  ],
              },
            ),
          ),
          portTelechargementProvider.overrideWithValue(artefacts),
          lecteurArtefactProvider.overrideWithValue(artefacts),
          depotOctetsProvider.overrideWithValue(FauxCacheMedia()),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        ],
      );
      final List<Rect> cartes = <Rect>[
        for (final Element e in find.byType(CarteRessource).evaluate())
          tester.getRect(
            find.byElementPredicate((Element x) => identical(x, e)),
          ),
      ];
      expect(cartes.length, greaterThan(1));
      expect(cartesParRangee(cartes), colonnes);
      verifierMemeLargeur(cartes);
      if (colonnes > 1) expect(cartes.first.width, lessThan(480));
      expect(tester.takeException(), isNull);
    });
  }
}
