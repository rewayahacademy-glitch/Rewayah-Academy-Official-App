// TABLETTE-ORDINATEUR, lot 4 (directeur, 24/12/2026 : « pour chaque appareil,
// les elements doivent etre dessines pour cet appareil, pas adaptes ») : la barre
// de defilement au bord de la fenetre d'un ordinateur, les noms de la liste des
// Messages quand le texte est agrandi, et le champ d'une conversation au-dessus
// du clavier d'un telephone couche. Les tablettes debout sont dans
// `tablette_messages_capture_test.dart`.
//
// Flutter ne dote d'une barre que les ordinateurs : les pages defilent ici a la
// molette, comme sous Windows. Donnees inventees. Saute sans CAPTURE_DIR.
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/tablette_ordinateur_lot4_capture_test.dart

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';

import '../router/support_routeur.dart' hide stabiliser;
import '../support/ecrans_larges.dart';
import '../support/harnais.dart' show FausseSourceSession;
import '../support/listes_direction_demo.dart';
import '../support/messages_par_role.dart';
import '../support/monter_admin_demo.dart' show monterAdminDemo;
import '../teaching_core/b/faux/faux_ports_b.dart';
import 'outil_capture.dart';

const List<Size> _ordinateurs = <Size>[
  ordinateur,
  grandOrdinateur,
  Size(1920, 1080),
];

/// Assez de documents pour que la Bibliotheque defile a 1920.
final List<LibraryResource> _documents = <LibraryResource>[
  ressource(id: 'coran', titre: 'Coran', type: TypeRessource.quran),
  for (int i = 1; i <= 40; i++)
    ressource(
      id: 'fiche-$i',
      titre: 'Fiche de lecture $i',
      type: TypeRessource.pdf,
    ),
];

List<Override> _bibliotheque() {
  final ArtefactsLocaux artefacts = ArtefactsLocaux();
  return <Override>[
    portCatalogueProvider.overrideWithValue(
      CatalogueLocal(ressources: _documents),
    ),
    portVersionsRessourceProvider.overrideWithValue(
      VersionsLocales(
        parRessource: <String, List<ResourceVersion>>{
          for (final LibraryResource x in _documents)
            x.id: <ResourceVersion>[version(id: 'v-${x.id}', resourceId: x.id)],
        },
      ),
    ),
    portTelechargementProvider.overrideWithValue(artefacts),
    lecteurArtefactProvider.overrideWithValue(artefacts),
    depotOctetsProvider.overrideWithValue(FauxCacheMedia()),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
  ];
}

/// La molette au milieu de la page : la barre se montre, on capture.
Future<void> _defilerPuisCapturer(WidgetTester tester, String nom) async {
  final Size vue = tester.view.physicalSize;
  final TestPointer souris = TestPointer(1, PointerDeviceKind.mouse)
    ..hover(Offset(vue.width * 0.6, vue.height * 0.7));
  await tester.sendEventToBinding(souris.scroll(const Offset(0, 240)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await capturerVue(tester, nom);
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  group('Captures TABLETTE-ORDINATEUR-4', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    final TargetPlatformVariant windows = TargetPlatformVariant.only(
      TargetPlatform.windows,
    );

    for (final Size taille in _ordinateurs) {
      final int large = taille.width.toInt();
      for (final (String nom, String adresse) in const <(String, String)>[
        ('eleves', RoutesGestionEleves.eleves),
        ('familles', RoutesGestionEleves.familles),
        ('classes', RoutesGestionEleves.classes),
        ('inscriptions', RoutesGestionEleves.inscriptions),
        ('equipe', RoutesGestionEleves.equipe),
        ('direction-accueil', Routes.admin),
      ]) {
        testWidgets('barre, $nom $large', (WidgetTester tester) async {
          await monterAdminDemo(
            tester,
            route: adresse,
            taille: taille,
            plus: surchargesListesDirection(),
          );
          await _defilerPuisCapturer(tester, 'barre-$nom-$large');
        }, variant: windows);
      }

      for (final (String nom, AppRole role, String adresse)
          in const <(String, AppRole, String)>[
            ('bibliotheque-enseignant', AppRole.teacher, Routes.tcBibliotheque),
            ('bibliotheque-famille', AppRole.guardian, Routes.tcBibliotheque),
            ('famille-accueil', AppRole.guardian, Routes.tuteurAccueil),
            ('famille-foyer', AppRole.guardian, Routes.tuteurFoyer),
          ]) {
        testWidgets('barre, $nom $large', (WidgetTester tester) async {
          final SessionState session = sessionActive(role);
          await monterRouteur(
            tester,
            adresse,
            source: FausseSourceSession(session),
            taille: taille,
            planFil: planFilPour(session),
            surcharges: _bibliotheque(),
          );
          await stabiliser(tester);
          await _defilerPuisCapturer(tester, 'barre-$nom-$large');
        }, variant: windows);
      }
    }

    for (final RoleMessages role in RoleMessages.values) {
      for (final Size taille in const <Size>[
        tabletteCouchee,
        ordinateur,
        grandOrdinateur,
      ]) {
        final int large = taille.width.toInt();
        for (final double echelle in <double>[1, 1.3, 1.5, 2]) {
          testWidgets('messages, ${role.name} $large, texte x $echelle', (
            WidgetTester tester,
          ) async {
            await monterMessagesPour(
              tester,
              role,
              taille: taille,
              echelle: echelle,
            );
            await capturerVue(tester, 'messages-${role.name}-$large-x$echelle');
          });
        }
      }

      for (final double echelle in <double>[1, 1.3, 1.5, 2]) {
        testWidgets('messages, ${role.name}, telephone, texte x $echelle', (
          WidgetTester tester,
        ) async {
          await monterMessagesPour(
            tester,
            role,
            taille: telephone,
            echelle: echelle,
            ouverte: false,
          );
          await capturerVue(tester, 'messages-${role.name}-390-x$echelle');
        });
      }

      for (final (Size taille, double clavier) in const <(Size, double)>[
        (Size(740, 360), 180),
        (telephoneCouche, 200),
      ]) {
        final int large = taille.width.toInt();
        testWidgets('messages, ${role.name} $large, clavier ouvert', (
          WidgetTester tester,
        ) async {
          await monterMessagesPour(tester, role, taille: taille);
          final Finder champ = find.byKey(FilDiscussion.champKey);
          await tester.ensureVisible(champ);
          await tester.pump();
          await tester.tap(champ);
          await ouvrirClavier(tester, clavier);
          await capturerVue(tester, 'messages-${role.name}-$large-clavier');
        });
      }
    }
  });
}
