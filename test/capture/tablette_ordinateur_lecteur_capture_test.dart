// Le Coran, les livres de classe et le haut de la Bibliotheque sur une tablette
// et un ordinateur (directeur, 24/12/2026 : « pour chaque appareil, les elements
// doivent etre dessines pour cet appareil, pas adaptes »).
//
// Les ecrans sont montes par le VRAI routeur dans leur vraie coquille, aux quatre
// largeurs de l'ordre : tablette debout (768 x 1024), tablette couchee
// (1024 x 768), ordinateur (1280 x 800 et 1440 x 900). Donnees de test
// seulement, aucune personne reelle.
//
// Saute sans CAPTURE_DIR. Le meme fichier rend « avant » (sur `main`) et
// « apres » : il n'emploie que ce qui existait avant les corrections.
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/tablette_ordinateur_lecteur_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/features/accueil_eleve/coran_accessibilite.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';

import '../router/support_routeur.dart' hide stabiliser;
import '../support/captures_livres.dart';
import '../support/harnais.dart' show FausseSourceSession;
import '../support/livres_du_site.dart';
import '../support/mushaf_15l.dart';
import '../teaching_core/b/faux/faux_ports_b.dart';
import '../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;
import 'outil_capture.dart';

/// Les quatre largeurs de l'ordre du 24/12/2026.
const List<Size> _tailles = <Size>[
  Size(768, 1024),
  Size(1024, 768),
  Size(1280, 800),
  Size(1440, 900),
];

/// Le rayon tel que la migration le seme : le Coran, puis les cinq livres ;
/// avec deux documents deposes par la direction.
final List<LibraryResource> _rayon = <LibraryResource>[
  ressource(id: 'coran', titre: 'Coran', type: TypeRessource.quran),
  for (final (LivreClasse l, String titre) in const <(LivreClasse, String)>[
    (LivreClasse.coran, "Juz 'Amma en grands mots"),
    (LivreClasse.apprendre, 'Apprendre à lire'),
    (LivreClasse.ablutions, 'Les ablutions'),
    (LivreClasse.priere, 'La prière'),
    (LivreClasse.invocations, 'Les invocations quotidiennes'),
  ])
    ressource(id: l.ressourceId, titre: titre),
  ressource(
    id: 'fiche-tajwid',
    titre: 'Fiche de tajwid : la noun et le tanwin',
    titreCourt: 'Tajwid',
    type: TypeRessource.pdf,
    description: 'Une page à garder à côté du Coran.',
  ),
];

List<Override> _bibliotheque() {
  final ArtefactsLocaux artefacts = ArtefactsLocaux();
  return <Override>[
    portCatalogueProvider.overrideWithValue(CatalogueLocal(ressources: _rayon)),
    portVersionsRessourceProvider.overrideWithValue(
      VersionsLocales(
        parRessource: <String, List<ResourceVersion>>{
          for (final LibraryResource x in _rayon)
            x.id: <ResourceVersion>[version(id: 'v-${x.id}', resourceId: x.id)],
        },
      ),
    ),
    portTelechargementProvider.overrideWithValue(artefacts),
    lecteurArtefactProvider.overrideWithValue(artefacts),
    depotOctetsProvider.overrideWithValue(FauxCacheMedia()),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    portCapaciteEleveProvider.overrideWithValue(
      const PortCapaciteEleveFactice(autonomes: <String>{}),
    ),
    memoireLivresClasseProvider.overrideWithValue(
      MemoireLivresClasse(StockagePreferencesMemoire(), 'moi'),
    ),
  ];
}

Future<GoRouter> _monter(
  WidgetTester tester,
  AppRole role,
  String adresse,
  Size taille, {
  List<Override> surcharges = const <Override>[],
  InterfaceMode mode = InterfaceMode.standard,
}) {
  final SessionState session = sessionActive(role, mode: mode);
  return monterRouteur(
    tester,
    adresse,
    source: FausseSourceSession(session),
    taille: taille,
    interface: mode,
    planFil: planFilPour(session),
    surcharges: surcharges,
  );
}

void main() {
  servirLeTexteDuCoran();

  group('Capture tablette et ordinateur, lecteur', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
      vraiesCouverturesPourCapturer();
    });
    setUp(masquerRubanDebug);

    for (final Size taille in _tailles) {
      final int l = taille.width.toInt();

      testWidgets('bibliotheque, en haut puis defilee $l', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          AppRole.teacher,
          Routes.tcBibliotheque,
          taille,
          surcharges: _bibliotheque(),
        );
        await capturerLivre(tester, 'bibliotheque-haut-$l');
        // Le titre part avec les livres : rien ne reste colle au-dessus.
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -220),
        );
        await stabiliser(tester);
        await capturerLivre(tester, 'bibliotheque-defilee-$l');
      });

      testWidgets('livre de classe $l', (WidgetTester tester) async {
        await _monter(
          tester,
          AppRole.teacher,
          Routes.tcBibliotheque,
          taille,
          surcharges: _bibliotheque(),
        );
        // D'un toucher sur sa couverture, comme dans l'application.
        await tester.tap(find.text("Juz 'Amma en grands mots").first);
        await stabiliser(tester);
        await capturerLivre(tester, 'livre-$l');
      });

      testWidgets('coran, enseignant $l', (WidgetTester tester) async {
        await _monter(
          tester,
          AppRole.teacher,
          Routes.tcMushaf,
          taille,
          surcharges: <Override>[
            ...surchargesMadina15(page: 293),
            portNavigationCoranProvider.overrideWithValue(
              FauxNavigationCoran(),
            ),
          ],
        );
        await capturerLivre(tester, 'coran-enseignant-$l');
      });

      testWidgets('coran, eleve $l', (WidgetTester tester) async {
        await _monter(
          tester,
          AppRole.student,
          Routes.eleveCoran,
          taille,
          surcharges: <Override>[
            ...surchargesMadina15(page: 293),
            portNavigationCoranProvider.overrideWithValue(
              FauxNavigationCoran(),
            ),
          ],
        );
        await capturerLivre(tester, 'coran-eleve-$l');
      });

      // L'ouverture dont les deux pages different le plus (37 %).
      testWidgets('coran, pages 93 et 94 $l', (WidgetTester tester) async {
        await _monter(
          tester,
          AppRole.student,
          Routes.eleveCoran,
          taille,
          surcharges: <Override>[
            ...surchargesMadina15(page: 93),
            portNavigationCoranProvider.overrideWithValue(
              FauxNavigationCoran(),
            ),
          ],
        );
        await capturerLivre(tester, 'coran-93-$l');
      });

      testWidgets('coran, lecture agrandie $l', (WidgetTester tester) async {
        await _monter(
          tester,
          AppRole.student,
          Routes.eleveCoran,
          taille,
          surcharges: <Override>[
            ...surchargesMadina15(
              page: 293,
              mode: ModeRenduCoran.versetAgrandi,
            ),
            portNavigationCoranProvider.overrideWithValue(
              FauxNavigationCoran(),
            ),
          ],
        );
        await capturerLivre(tester, 'coran-agrandi-$l');
      });
    }

    // Les petites tablettes, et le texte agrandi : le choix du rendu garde une
    // seule ligne.
    for (final (Size taille, double texte) in const <(Size, double)>[
      (Size(600, 960), 1),
      (Size(744, 1133), 1.25),
    ]) {
      final String nom =
          'coran-agrandi-${taille.width.toInt()}'
          '${texte == 1 ? '' : '-texte-${(texte * 100).round()}'}';
      testWidgets(nom, (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = texte;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _monter(
          tester,
          AppRole.student,
          Routes.eleveCoran,
          taille,
          surcharges: <Override>[
            ...surchargesMadina15(
              page: 293,
              mode: ModeRenduCoran.versetAgrandi,
            ),
            portNavigationCoranProvider.overrideWithValue(
              FauxNavigationCoran(),
            ),
          ],
        );
        await capturerLivre(tester, nom);
      });
    }

    // Le seul autre ecran qui montre la page du Mushaf : le lecteur de la
    // demonstration d'accessibilite, jamais ouvert a un eleve.
    testWidgets('coran, demonstration 1024', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(1024, 768), 1);
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: LecteurCoranAccessibilite(onRetour: () {}, tutoiement: true),
          ),
          surcharges: <Override>[
            ...surchargesMadina15(page: 293),
            portNavigationCoranProvider.overrideWithValue(
              FauxNavigationCoran(),
            ),
          ],
        ),
      );
      await stabiliser(tester);
      await capturerLivre(tester, 'coran-demonstration-1024');
    });
  });
}
