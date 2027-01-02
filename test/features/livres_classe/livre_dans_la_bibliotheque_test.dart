// Un livre de classe dans la Bibliotheque, par le vrai routeur : un toucher sur
// sa couverture l'ouvre, pour l'enseignant, l'eleve et la famille (directeur,
// 23/12/2026 : « normalement on clique sur une couverture et c'est ouvert »).
// La direction l'ouvre depuis sa fiche, meme quand elle le retient, et choisit
// livre par livre s'il est ouvert aux inscrits (pilote, 23/12/2026).
//
// Captures seulement avec CAPTURE_DIR.

import 'dart:io' show File;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/accessibilite/effacement_barre_basse.dart';
import 'package:rewayah_academy/core/admin/modeles_bibliotheque_admin.dart';
import 'package:rewayah_academy/core/admin/port_bibliotheque_admin.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/pages_vivantes/cadre_page_vivante.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/app_router.dart'
    show routeurProvider;
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ouvreur_onglet.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/barre_precedent_suivant.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart'
    show DisqueRetour;
import 'package:rewayah_academy/core/widgets/image_livre.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart' show NavShell;
import 'package:rewayah_academy/features/admin_pedagogie_bibliotheque/catalogue/petite_couverture.dart';
import 'package:rewayah_academy/features/admin_pedagogie_bibliotheque/libelles_bibliotheque.dart'
    show libelleType;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_des_lettres_page.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_points_page.dart';
import 'package:rewayah_academy/features/livres_classe/jeu_une_lettre.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_vivante.dart';
import 'package:rewayah_academy/features/livres_classe/personnages_points.dart'
    show PortraitPoints;
import 'package:rewayah_academy/features/livres_classe/scene_points.dart';
import 'package:rewayah_academy/features/tc_catalogue/detail_ressource_page.dart';
import 'package:rewayah_academy/features/tc_catalogue/jeux_bibliotheque.dart';
import 'package:rewayah_academy/features/tc_catalogue/routes_tc_b.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../router/support_routeur.dart';
import '../../support/captures_livres.dart';
import '../../support/demo/bibliotheque_admin_demo.dart';
import '../../support/faux_cadre_page_vivante.dart';
import '../../support/faux_lecteur_du_jeu.dart';
import '../../support/harnais.dart' hide FauxServiceReseau;
import '../../support/livres_du_site.dart';
import '../../support/monter_admin_demo.dart' as direction;
import '../../teaching_core/b/faux/faux_ports_b.dart';

const LivreClasse _livre = LivreClasse.apprendre;

final List<LibraryResource> _catalogue = <LibraryResource>[
  ressource(
    id: _livre.ressourceId,
    titre: 'Apprendre a lire',
    description: 'Des lettres au Coran.',
  ),
  ressource(id: 'pdf', titre: 'Un autre document', type: TypeRessource.pdf),
];

List<Override> _bibliotheque({
  List<LibraryResource>? ressources,
  bool horsLigne = false,
}) {
  final List<LibraryResource> r = ressources ?? _catalogue;
  final ArtefactsLocaux artefacts = ArtefactsLocaux();
  return <Override>[
    lecteurDuJeuProvider.overrideWithValue(FauxLecteurDuJeu.new),
    portCatalogueProvider.overrideWithValue(CatalogueLocal(ressources: r)),
    portVersionsRessourceProvider.overrideWithValue(
      VersionsLocales(
        parRessource: <String, List<ResourceVersion>>{
          for (final LibraryResource x in r)
            x.id: <ResourceVersion>[version(id: 'v-${x.id}', resourceId: x.id)],
        },
      ),
    ),
    portTelechargementProvider.overrideWithValue(artefacts),
    lecteurArtefactProvider.overrideWithValue(artefacts),
    depotOctetsProvider.overrideWithValue(FauxCacheMedia()),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
    // Un livre n'a pas de fichier : rien ne s'ouvre dans un autre onglet.
    ouvreurOngletProvider.overrideWithValue((Uri _) => fail('un onglet')),
    portCapaciteEleveProvider.overrideWithValue(
      const PortCapaciteEleveFactice(autonomes: <String>{}),
    ),
  ];
}

Future<GoRouter> _monter(
  WidgetTester tester,
  AppRole role,
  String adresse,
  List<Override> surcharges, {
  Size taille = const Size(1200, 2600),
}) => monterRouteur(
  tester,
  adresse,
  source: FausseSourceSession(sessionActive(role)),
  taille: taille,
  surcharges: surcharges,
);

/// Le rayon tel que la migration le seme : le Coran, puis les cinq livres.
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
];

String _chemin(GoRouter r) => r.routerDelegate.currentConfiguration.uri.path;

/// La bibliotheque de la direction, avec un livre de classe que l'on ouvre et
/// que l'on ferme.
class _Direction extends BibliothequeAdminDemo {
  _Direction({this.visibilite = PolitiqueAcces.admin, this.attribue = 0});

  PolitiqueAcces visibilite;

  /// Le nombre de classes a qui le livre est attribue.
  int attribue;
  int _revision = 1;

  /// Un autre membre de la direction, sur un autre appareil : il attribue le
  /// livre a des classes. Le serveur augmente la revision.
  void attribuerAilleurs(int classes) {
    attribue = classes;
    _revision++;
  }

  SupportAdmin _support(String id, String titre, TypeRessource type) =>
      SupportAdmin(
        id: id,
        titre: titre,
        type: type,
        langue: 'fr',
        categorie: 'Cours',
        numeroVersion: 1,
        statutVersion: StatutVersionRessource.publiee,
        revueDroits: RevueDroits.approuve,
        visibilite: visibilite,
        modifieLeUtc: DateTime.utc(2026, 12, 24),
      );

  /// La liste de la direction : le Coran, un livre, un autre document, une
  /// ecoute.
  @override
  Future<PageSupports> lister({
    FiltreCatalogue filtre = const FiltreCatalogue(),
    String? curseur,
    int limite = 25,
  }) async => PageSupports(
    elements: <SupportAdmin>[
      _support('coran', 'Le Coran', TypeRessource.quran),
      _support(_livre.ressourceId, 'Apprendre à lire', TypeRessource.lecon),
      _support('pdf', 'Un autre document', TypeRessource.pdf),
      _support('ecoute', 'Une écoute', TypeRessource.audio),
    ],
  );

  @override
  Future<FicheSupport> fiche(String supportId) async {
    if (supportId != _livre.ressourceId && supportId != 'coran') {
      return super.fiche(supportId);
    }
    final FicheSupport f = await super.fiche('demo-support-003');
    return FicheSupport(
      support: supportId == 'coran'
          ? _support(supportId, 'Le Coran', TypeRessource.quran)
          : _support(supportId, 'Apprendre à lire', TypeRessource.lecon),
      revision: _revision,
      // Le Coran et les livres n'ont pas de fichier, comme en production.
      versions: <VersionSupport>[
        VersionSupport(
          id: 'v-$supportId',
          numero: 1,
          statut: StatutVersionRessource.publiee,
          revueDroits: RevueDroits.approuve,
          publieeLeUtc: DateTime.utc(2026, 12, 24),
        ),
      ],
      droits: f.droits,
      historique: f.historique,
      capacites: f.capacites,
      classesServies: attribue,
    );
  }

  @override
  Future<ResultatEcriture> mettreAJour({
    required String supportId,
    required ModificationSupport modification,
    required int revisionAttendue,
  }) async {
    if (panneEcriture) throw const BibliothequeHorsLigne();
    if (revisionAttendue != _revision) return const EcritureEnConflit();
    // Seul l'acces change : le nom, le rayon et les droits restent.
    expect(modification.titre, isNull);
    visibilite = modification.visibilite!;
    return EcritureFaite(revision: ++_revision);
  }
}

Finder _cle(String k) => find.byKey(ValueKey<String>(k));

void main() {
  setUpAll(() async {
    servirLeTexteDuCoran();
    if (dossierCapture == null) return;
    await chargerPolicesDuDepot();
    vraiesCouverturesPourCapturer();
  });

  group('captures', skip: sautSansCapture, () {
    for (final (String nom, AppRole role, String adresse, Size taille)
        in const <(String, AppRole, String, Size)>[
          (
            'bibliotheque_390_enseignant_light',
            AppRole.teacher,
            Routes.tcBibliotheque,
            Size(390, 844),
          ),
          (
            'bibliotheque_1280_enseignant_light',
            AppRole.teacher,
            Routes.tcBibliotheque,
            Size(1280, 800),
          ),
          (
            'bibliotheque_390_eleve_light',
            AppRole.student,
            Routes.eleveApprendre,
            Size(390, 844),
          ),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await _monter(
          tester,
          role,
          adresse,
          _bibliotheque(ressources: _rayon),
          taille: taille,
        );
        await capturerLivre(tester, nom);
      });
    }
  });

  final String adresse = '${Routes.tcBibliotheque}/${_livre.ressourceId}';

  for (final AppRole role in <AppRole>[AppRole.teacher, AppRole.guardian]) {
    testWidgets('${role.name} : un toucher sur la couverture ouvre le livre', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _monter(
        tester,
        role,
        Routes.tcBibliotheque,
        _bibliotheque(),
      );
      // Sa couverture dessinee, pas celle que l'application compose.
      expect(find.byType(ImageLivre), findsOneWidget);
      await tester.tap(find.text('Apprendre a lire'));
      await stabiliser(tester);
      expect(_chemin(r), adresse);
      expect(find.byType(LecteurLivrePage), findsOneWidget);
      expect(find.byType(DetailRessourcePage), findsNothing);
      expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  // Pilote, 25/12/2026 : dans Safari, la barre du bas ne laissait a la page que
  // les deux tiers de la largeur d'un iPhone ; « les lettres sont le but du
  // livre ». [part] : ce que la page prend au moins de la largeur (avant : 69 %
  // a 390 x 664, 55 % a 375 x 553, 58 % a 360 x 560).
  group('au telephone, un livre ouvert prend tout l ecran', () {
    final Finder barre = find.byKey(NavShell.barreBasseKey);
    final Finder fleche = find.byType(DisqueRetour);

    // Les vraies lettres : la hauteur de l'en-tete en depend.
    setUpAll(chargerPolicesDuDepot);

    for (final (Size taille, double part) in const <(Size, double)>[
      (Size(390, 844), .97),
      (Size(390, 664), .80),
      (Size(375, 553), .66),
      (Size(360, 640), .83),
      (Size(360, 560), .70),
      (Size(412, 732), .86),
      // La premiere page a maintenant « Jouer », comme les lecons (31/12/2026).
      (Size(320, 568), .74),
      (Size(568, 320), .94),
    ]) {
      testWidgets(
        '${taille.width.toInt()} x ${taille.height.toInt()} : la '
        'barre du bas s efface ; la fleche du haut ramene, et la barre avec',
        (WidgetTester tester) async {
          final GoRouter r = await _monter(
            tester,
            AppRole.teacher,
            Routes.tcBibliotheque,
            _bibliotheque(),
            taille: taille,
          );
          expect(barre, findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Apprendre a lire'),
            80,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(find.text('Apprendre a lire'));
          await tester.pump();
          await tester.tap(find.text('Apprendre a lire'));
          await tester.pumpAndSettle();
          expect(_chemin(r), adresse);
          expect(barre, findsNothing);
          final Rect page = tester.getRect(find.byType(PageLivreClasse).first);
          expect(page.width / taille.width, greaterThanOrEqualTo(part));
          // Couche, la page va jusqu'au bas de l'ecran ; debout, la rangee
          // « Page N sur M ».
          final Rect enBas = tester.getRect(
            taille.width > taille.height
                ? find.byType(PageView)
                : find.byType(BarrePrecedentSuivant),
          );
          expect(taille.height - enBas.bottom, inInclusiveRange(0, 8));
          final Rect retour = tester.getRect(fleche);
          expect((Offset.zero & taille).contains(retour.topLeft), isTrue);
          expect(retour.bottom, lessThan(80));
          expect(fleche.hitTestable(), findsOneWidget);
          await tester.tap(fleche);
          await tester.pumpAndSettle();
          expect(_chemin(r), Routes.tcBibliotheque);
          expect(barre, findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('on tourne le telephone : elle ne revient pas ; un autre '
        'document et le Coran la gardent', (WidgetTester tester) async {
      const Size debout = Size(390, 664);
      final GoRouter r = await _monter(
        tester,
        AppRole.teacher,
        adresse,
        _bibliotheque(ressources: <LibraryResource>[..._catalogue, ..._rayon]),
        taille: debout,
      );
      await tester.pumpAndSettle();
      expect(barre, findsNothing);
      for (final Size ecran in <Size>[debout.flipped, debout]) {
        tester.view.physicalSize = ecran;
        await tester.pumpAndSettle();
        expect(barre, findsNothing, reason: '$ecran');
        expect(fleche.hitTestable(), findsOneWidget, reason: '$ecran');
      }
      for (final String autre in <String>['pdf', 'coran']) {
        r.go('${Routes.tcBibliotheque}/$autre');
        await stabiliser(tester);
        expect(barre, findsOneWidget, reason: autre);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('un message s annonce en haut, par-dessus le livre ; puis la '
        'fleche est la', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 664);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late WidgetRef lire;
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...surchargesRouteur(
              FausseSourceSession(sessionActive(AppRole.teacher)),
            ),
            ..._bibliotheque(),
          ],
          child: TranslationProvider(
            child: Consumer(
              builder: (BuildContext _, WidgetRef ref, Widget? _) {
                lire = ref;
                return MaterialApp.router(
                  theme: AppTheme.pour(
                    InterfaceMode.standard,
                    Brightness.light,
                  ),
                  // Comme `RewayahApp` : les annonces, en haut de tout.
                  builder: (BuildContext _, Widget? ecran) => CoucheAvis(
                    avis: const <Widget>[BandeauAvisEphemere()],
                    child: ecran!,
                  ),
                  routerConfig: ref.watch(routeurProvider),
                );
              },
            ),
          ),
        ),
      );
      await stabiliser(tester);
      lire.read(routeurProvider).go(adresse);
      await tester.pumpAndSettle();
      expect(barre, findsNothing);
      final String message = t.com.messages.direct.nouveau;
      lire.read(avisEphemereProvider.notifier).dire(message);
      await stabiliser(tester);
      expect(find.text(message).hitTestable(), findsOneWidget);
      expect(tester.getRect(find.text(message)).bottom, lessThan(80));
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
      expect(fleche.hitTestable(), findsOneWidget);
    });

    testWidgets('sans fleche, la barre reste : elle est la seule sortie', (
      WidgetTester tester,
    ) async {
      final ControleurBarreBasse coquille = ControleurBarreBasse();
      addTearDown(coquille.dispose);
      Future<void> ouvrir({required bool avecFleche}) async {
        await tester.pumpWidget(
          hoteCapture(
            EffacementBarreBasse(
              controleur: coquille,
              child: LecteurLivrePage(
                livre: _livre,
                onRetour: avecFleche ? () {} : null,
              ),
            ),
            surcharges: <Override>[
              accesLivreClasseProvider.overrideWith(
                (Ref _, LivreClasse _) async => true,
              ),
              feuilleEnseignantPermiseProvider.overrideWithValue(false),
            ],
          ),
        );
        await tester.pumpAndSettle();
      }

      await ouvrir(avecFleche: false);
      expect(coquille.value, isFalse);
      await ouvrir(avecFleche: true);
      expect(coquille.value, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(coquille.value, isFalse);
    });
  });

  for (final AppRole role in <AppRole>[AppRole.teacher, AppRole.guardian]) {
    testWidgets('${role.name} : toucher le Coran ouvre son lecteur, et le '
        'retour ramene a la Bibliotheque', (WidgetTester tester) async {
      final GoRouter r = await _monter(
        tester,
        role,
        Routes.tcBibliotheque,
        _bibliotheque(ressources: _rayon),
      );
      await tester.tap(find.text('Coran'));
      await stabiliser(tester);
      expect(find.byType(MushafPage), findsOneWidget);
      expect(find.byType(DetailRessourcePage), findsNothing);
      tester.widget<MushafPage>(find.byType(MushafPage)).onRetour!();
      await stabiliser(tester);
      expect(find.byType(MushafPage), findsNothing);
      expect(_chemin(r), Routes.tcBibliotheque);
      expect(find.text('Coran'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('hors ligne, la couverture d un livre s ouvre quand meme : ses '
      'pages sont gardees sur l appareil', (WidgetTester tester) async {
    await _monter(
      tester,
      AppRole.teacher,
      Routes.tcBibliotheque,
      _bibliotheque(horsLigne: true),
    );
    await tester.tap(find.text('Apprendre a lire'));
    await stabiliser(tester);
    expect(find.byType(LecteurLivrePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('eleve : depuis Apprendre, un toucher aussi', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      AppRole.student,
      Routes.eleveApprendre,
      _bibliotheque(),
    );
    await tester.tap(find.text('Apprendre a lire'));
    await stabiliser(tester);
    expect(find.byType(LecteurLivrePage), findsOneWidget);
    expect(find.byType(DetailRessourcePage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un livre que la direction retient : ni carte, ni page, meme par '
      'son adresse', (WidgetTester tester) async {
    await _monter(
      tester,
      AppRole.student,
      adresse,
      _bibliotheque(ressources: <LibraryResource>[_catalogue.last]),
    );
    expect(find.byType(LecteurLivrePage), findsOneWidget);
    expect(find.byKey(PageLivreClasse.contenuKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // Le directeur, 02/01/2027 : « sa propre entree sur le catalogue, comme avec
  // tous les autres jeux aussi [...] avec la miniature qui est adaptee ».
  for (final (AppRole role, String ou) in <(AppRole, String)>[
    (AppRole.student, Routes.eleveApprendre),
    (AppRole.guardian, Routes.tcBibliotheque),
    (AppRole.teacher, Routes.tcBibliotheque),
  ]) {
    testWidgets('${role.name} : les jeux ont leur etagere et leur miniature ; '
        'un toucher ouvre les niveaux, le retour y ramene', (
      WidgetTester tester,
    ) async {
      await _monter(tester, role, ou, _bibliotheque(ressources: _rayon));
      expect(find.byType(MiniatureDuJeu), findsNWidgets(4));
      for (final Element e in find.byType(MiniatureDuJeu).evaluate()) {
        final ImageDuSite image = tester.widget<ImageDuSite>(
          find.descendant(
            of: find.byWidget(e.widget),
            matching: find.byType(ImageDuSite),
          ),
        );
        expect(File('web/livres/${image.chemin}').existsSync(), isTrue);
      }
      await tester.tap(find.text(t.livresClasse.niveaux.titre));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(JeuDesLettresPage), findsOneWidget);
      expect(find.byType(LecteurLivrePage), findsNothing);
      await tester.tap(find.byKey(JeuDesLettresPage.retourKey));
      await stabiliser(tester);
      expect(find.byType(JeuDesLettresPage), findsNothing);
      expect(find.byType(MiniatureDuJeu), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('le jeu d un livre retenu n a pas de carte', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      AppRole.student,
      Routes.eleveApprendre,
      _bibliotheque(ressources: <LibraryResource>[_rayon.last]),
    );
    expect(find.byType(MiniatureDuJeu), findsNothing);
  });

  testWidgets('un autre document garde sa page', (WidgetTester tester) async {
    await _monter(
      tester,
      AppRole.student,
      '${Routes.tcBibliotheque}/pdf',
      _bibliotheque(),
    );
    expect(find.byType(DetailRessourcePage), findsOneWidget);
    expect(find.byType(LecteurLivrePage), findsNothing);
  });

  // Le jeu bouge sans cesse (la mer, un clin d'oeil) : il ne « s'arrete » pas.
  Future<void> attendreLeJeu(WidgetTester tester) async {
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Les niveaux, puis celui que le jeu propose.
  Future<void> jouerLeNiveau(WidgetTester tester) async {
    await attendreLeJeu(tester);
    expect(find.byType(JeuDesLettresPage), findsOneWidget);
    await tester.tap(find.byKey(JeuDesLettresPage.jouerKey));
    await attendreLeJeu(tester);
  }

  /// La partie se ferme sur les niveaux, et les niveaux sur le livre.
  Future<void> quitterLeJeu(WidgetTester tester) async {
    await tester.tap(find.byKey(JeuPointsPage.retourKey));
    await attendreLeJeu(tester);
    await tester.tap(find.byKey(JeuDesLettresPage.retourKey));
    await tester.pumpAndSettle();
  }

  testWidgets('la premiere page ouvre le jeu, qui mene a la lecon animee', (
    WidgetTester tester,
  ) async {
    final FauxCadrePageVivante cadre = FauxCadrePageVivante();
    await _monter(tester, AppRole.student, adresse, <Override>[
      ..._bibliotheque(),
      cadrePageVivanteProvider.overrideWithValue(cadre),
    ]);
    await tester.tap(find.byKey(LecteurLivrePage.jouerKey));
    await attendreLeJeu(tester);
    expect(find.byType(JeuDesLettresPage), findsOneWidget);
    await tester.tap(find.byKey(JeuDesLettresPage.leconKey));
    await attendreLeJeu(tester);
    expect(find.byType(PageVivanteLivre), findsOneWidget);
    expect(cadre.pages.single.path, '/supports/lettres.html');
    expect(cadre.pages.single.queryParameters['ton'], 'enfant');
  });

  for (final AppRole role in <AppRole>[
    AppRole.student,
    AppRole.guardian,
    AppRole.teacher,
    AppRole.admin,
  ]) {
    testWidgets('${role.name} : du livre au jeu, et retour a la meme page', (
      WidgetTester tester,
    ) async {
      await _monter(tester, role, adresse, _bibliotheque());
      final Finder jouer = find.byKey(LecteurLivrePage.jouerKey);
      // La page d'ouverture et l'annonce du chapitre 1 ouvrent le jeu a
      // ses niveaux : « Jouer » s'y voit aussi (directeur, 31/12/2026).
      for (int i = 0; i < 2; i++) {
        expect(jouer, findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
      }
      expect(jouer, findsOneWidget);
      // Le lecteur d'ecran entend que le jeu est a part.
      expect(
        find.bySemanticsLabel(
          RegExp(RegExp.escape(t.livresClasse.niveaux.ouvrir)),
        ),
        findsOneWidget,
      );
      await tester.tap(jouer);
      await jouerLeNiveau(tester);
      final JeuPointsPage jeu = tester.widget<JeuPointsPage>(
        find.byType(JeuPointsPage),
      );
      expect((jeu.lecon, jeu.age), ('L1', AgeLivre.enfants));
      // La lecon des trois lettres joue chaque lettre en entier.
      expect(find.byType(JeuUneLettre), findsOneWidget);
      await quitterLeJeu(tester);
      expect(find.byType(JeuPointsPage), findsNothing);
      expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
      expect(jouer, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('le jeu s ouvre aussi par son adresse, et le retour mene au '
      'livre', (WidgetTester tester) async {
    final GoRouter r = await _monter(
      tester,
      AppRole.student,
      RoutesTcB.versJeu(_livre.ressourceId, lecon: 'L3', age: AgeLivre.adultes),
      _bibliotheque(),
    );
    await jouerLeNiveau(tester);
    expect(_chemin(r), '$adresse/jouer');
    final ScenePoints scene = tester.widget<ScenePoints>(
      find.byType(ScenePoints),
    );
    expect(scene.moteur.partie.lettres, <String>['ب', 'ت', 'ث']);
    expect(scene.moteur.berce, isFalse);
    await quitterLeJeu(tester);
    expect(_chemin(r), adresse);
    expect(find.byType(LecteurLivrePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final Size taille in const <Size>[Size(390, 844), Size(320, 568)]) {
    testWidgets(
      'au telephone, $taille, le jeu prend tout l ecran, comme le livre '
      'dont il vient ; la barre du bas revient quand on quitte le livre',
      (WidgetTester tester) async {
        await _monter(
          tester,
          AppRole.student,
          adresse,
          _bibliotheque(),
          taille: taille,
        );
        final Finder barre = find.byKey(NavShell.barreBasseKey);
        final Finder jouer = find.byKey(LecteurLivrePage.jouerKey);
        for (int i = 0; i < 2; i++) {
          await tester.fling(find.byType(PageView), const Offset(300, 0), 1200);
          await tester.pumpAndSettle();
        }
        expect(barre, findsNothing);
        await tester.tap(jouer);
        await jouerLeNiveau(tester);
        void toutLEcran() {
          expect(barre, findsNothing);
          // Khadija et Bilal, au bord du bas.
          expect(find.byType(PortraitPoints), findsNWidgets(2));
          for (final Element p in find.byType(PortraitPoints).evaluate()) {
            expect(
              tester.getRect(find.byWidget(p.widget)).bottom,
              closeTo(tester.view.physicalSize.height, 1),
            );
          }
        }

        toutLEcran();
        final State partie = tester.state(find.byType(JeuUneLettre));
        // Le telephone se couche, puis se redresse : la partie continue, et la
        // barre ne revient pas.
        for (final Size ecran in <Size>[taille.flipped, taille]) {
          tester.view.physicalSize = ecran;
          await attendreLeJeu(tester);
          toutLEcran();
          expect(tester.state(find.byType(JeuUneLettre)), same(partie));
        }
        await quitterLeJeu(tester);
        expect(find.byType(LecteurLivrePage), findsOneWidget);
        expect(barre, findsNothing);
        await tester.tap(find.byType(DisqueRetour));
        await tester.pumpAndSettle();
        expect(find.byType(LecteurLivrePage), findsNothing);
        expect(barre, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('le jeu porte sa fleche : il efface la barre lui-meme, sans '
      'livre dessous', (WidgetTester tester) async {
    final ControleurBarreBasse coquille = ControleurBarreBasse();
    addTearDown(coquille.dispose);
    await tester.pumpWidget(
      hoteCapture(
        EffacementBarreBasse(
          controleur: coquille,
          child: JeuPointsPage(
            age: AgeLivre.enfants,
            lecon: 'L1',
            onRetour: () {},
          ),
        ),
        surcharges: <Override>[
          lecteurDuJeuProvider.overrideWithValue(FauxLecteurDuJeu.new),
          accesLivreClasseProvider.overrideWith(
            (Ref _, LivreClasse _) async => true,
          ),
        ],
      ),
    );
    await attendreLeJeu(tester);
    expect(find.byKey(JeuPointsPage.retourKey), findsOneWidget);
    expect(coquille.value, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(coquille.value, isFalse);
  });

  for (final AppRole role in <AppRole>[
    AppRole.student,
    AppRole.guardian,
    AppRole.teacher,
    AppRole.admin,
  ]) {
    testWidgets('${role.name} : du Coran aux grands mots a sa voix, et retour '
        'a la meme page', (WidgetTester tester) async {
      final FauxCadrePageVivante cadre = FauxCadrePageVivante();
      await _monter(
        tester,
        role,
        '${Routes.tcBibliotheque}/${LivreClasse.coran.ressourceId}',
        <Override>[
          ..._bibliotheque(ressources: _rayon),
          cadrePageVivanteProvider.overrideWithValue(cadre),
        ],
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LecteurLivrePage.ecouterKey));
      await attendreLeJeu(tester);
      expect(find.byType(PageVivanteLivre), findsOneWidget);
      expect(cadre.pages.single.path, '/supports/coran.html');
      expect(
        cadre.pages.single.queryParameters,
        allOf(containsPair('ton', 'enfant'), contains('s'), contains('v')),
      );
      cadre.dire(MotPageVivante.arrivee);
      await tester.pump();
      cadre.dire(MotPageVivante.retour);
      await tester.pumpAndSettle();
      expect(find.byType(PageVivanteLivre), findsNothing);
      expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (AppRole role, LivreClasse livre, String geste)
      in <(AppRole, LivreClasse, String)>[
        for (final AppRole r in <AppRole>[
          AppRole.student,
          AppRole.guardian,
          AppRole.teacher,
          AppRole.admin,
        ]) ...<(AppRole, LivreClasse, String)>[
          (r, LivreClasse.ablutions, 'Partie 1\u00a0: Du début au visage'),
          (r, LivreClasse.priere, 'Partie 2\u00a0: Debout'),
        ],
      ]) {
    testWidgets('${role.name} : du livre « ${livre.name} » a sa lecon jouee, '
        'et retour a la meme page', (WidgetTester tester) async {
      final FauxCadrePageVivante cadre = FauxCadrePageVivante();
      await _monter(
        tester,
        role,
        '${Routes.tcBibliotheque}/${livre.ressourceId}',
        <Override>[
          ..._bibliotheque(ressources: _rayon),
          cadrePageVivanteProvider.overrideWithValue(cadre),
        ],
      );
      // La premiere page qui a son jeu : l'ouverture du livre et l'appel a la
      // priere n'en ont pas.
      for (int i = 0; i < 25; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        if (find.byKey(LecteurLivrePage.jouerKey).evaluate().isNotEmpty) break;
      }
      await tester.tap(find.byKey(LecteurLivrePage.jouerKey));
      await attendreLeJeu(tester);
      expect(find.byType(PageVivanteLivre), findsOneWidget);
      expect(cadre.pages.single.path, '/supports/${livre.pageVivante}');
      expect(cadre.pages.single.queryParameters, <String, String>{
        'ton': 'enfant',
        'moment': geste,
      });
      cadre.dire(MotPageVivante.arrivee);
      await tester.pump();
      cadre.dire(MotPageVivante.retour);
      await tester.pumpAndSettle();
      expect(find.byType(PageVivanteLivre), findsNothing);
      expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('la lecon jouee s ouvre aussi par son adresse ; elle ne s ecoute '
      'pas, et la voix ne se joue pas', (WidgetTester tester) async {
    final FauxCadrePageVivante cadre = FauxCadrePageVivante();
    final List<Override> surcharges = <Override>[
      ..._bibliotheque(ressources: _rayon),
      cadrePageVivanteProvider.overrideWithValue(cadre),
    ];
    final String ablutions = LivreClasse.ablutions.ressourceId;
    final GoRouter r = await _monter(
      tester,
      AppRole.student,
      RoutesTcB.versJeu(ablutions, lecon: 'Les pieds', age: AgeLivre.adultes),
      surcharges,
    );
    await attendreLeJeu(tester);
    expect(_chemin(r), '${Routes.tcBibliotheque}/$ablutions/jouer');
    expect(cadre.pages.single.queryParameters, <String, String>{
      'ton': 'adulte',
      'moment': 'Les pieds',
    });
    cadre.dire(MotPageVivante.retour);
    await tester.pumpAndSettle();
    expect(_chemin(r), '${Routes.tcBibliotheque}/$ablutions');

    // Sans geste : elle s'ouvre a son debut.
    await tester.pumpWidget(const SizedBox.shrink());
    await _monter(
      tester,
      AppRole.student,
      '${Routes.tcBibliotheque}/$ablutions/jouer?lecon=',
      surcharges,
    );
    await attendreLeJeu(tester);
    expect(cadre.pages.last.queryParameters, <String, String>{'ton': 'enfant'});

    for (final String chemin in <String>[
      '$ablutions/ecouter',
      '${LivreClasse.coran.ressourceId}/jouer',
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await _monter(
        tester,
        AppRole.student,
        '${Routes.tcBibliotheque}/$chemin',
        surcharges,
      );
      expect(find.byType(PageVivanteLivre), findsNothing, reason: chemin);
      expect(find.byType(LecteurLivrePage), findsWidgets, reason: chemin);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('la voix s ouvre aussi par son adresse ; un livre qui n en a pas '
      'montre ses pages', (WidgetTester tester) async {
    final FauxCadrePageVivante cadre = FauxCadrePageVivante();
    final List<Override> surcharges = <Override>[
      ..._bibliotheque(ressources: _rayon),
      cadrePageVivanteProvider.overrideWithValue(cadre),
    ];
    final String coran = LivreClasse.coran.ressourceId;
    final GoRouter r = await _monter(
      tester,
      AppRole.student,
      RoutesTcB.versEcouter(
        coran,
        age: AgeLivre.adultes,
        sourate: 112,
        verset: 3,
      ),
      surcharges,
    );
    await attendreLeJeu(tester);
    expect(_chemin(r), '${Routes.tcBibliotheque}/$coran/ecouter');
    expect(cadre.pages.single.queryParameters, <String, String>{
      'ton': 'adulte',
      's': '112',
      'v': '3',
    });
    cadre.dire(MotPageVivante.retour);
    await tester.pumpAndSettle();
    expect(_chemin(r), '${Routes.tcBibliotheque}/$coran');
    expect(find.byType(LecteurLivrePage), findsOneWidget);

    // Une adresse abimee ne passe rien d'inconnu a la page.
    await tester.pumpWidget(const SizedBox.shrink());
    await _monter(
      tester,
      AppRole.student,
      '${Routes.tcBibliotheque}/$coran/ecouter?s=abc&x=1&v=',
      surcharges,
    );
    await attendreLeJeu(tester);
    expect(cadre.pages.last.queryParameters, <String, String>{'ton': 'enfant'});

    await tester.pumpWidget(const SizedBox.shrink());
    await _monter(
      tester,
      AppRole.student,
      '${Routes.tcBibliotheque}/${LivreClasse.priere.ressourceId}/ecouter',
      surcharges,
    );
    expect(find.byType(PageVivanteLivre), findsNothing);
    expect(find.byType(LecteurLivrePage), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('une adresse incomplete ouvre les niveaux ; un livre sans jeu '
      'montre le livre', (WidgetTester tester) async {
    await _monter(tester, AppRole.student, '$adresse/jouer', _bibliotheque());
    await attendreLeJeu(tester);
    expect(find.byType(JeuDesLettresPage), findsOneWidget);
    expect(find.byKey(JeuDesLettresPage.jouerKey), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _monter(
      tester,
      AppRole.student,
      '${Routes.tcBibliotheque}/${LivreClasse.invocations.ressourceId}/jouer',
      _bibliotheque(ressources: _rayon),
    );
    expect(find.byType(JeuDesLettresPage), findsNothing);
    expect(find.byType(LecteurLivrePage), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un livre que la direction retient : son jeu aussi', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      AppRole.student,
      '$adresse/jouer?lecon=L2',
      _bibliotheque(ressources: <LibraryResource>[_catalogue.last]),
    );
    expect(find.byType(JeuDesLettresPage), findsOneWidget);
    expect(find.byKey(JeuDesLettresPage.jouerKey), findsNothing);
    expect(find.text(t.tc.bibliotheque.introuvable.message), findsOneWidget);
  });

  test('qui ouvre l adresse d un livre : la direction aussi, et elle '
      'seulement un livre', () {
    String? decision(AppRole role, String chemin) => deciderRedirection(
      session: sessionActive(role),
      cheminDemande: chemin,
      maintenant: DateTime.utc(2026, 12, 24, 12),
    );
    for (final LivreClasse l in LivreClasse.values) {
      final String page = '${Routes.tcBibliotheque}/${l.ressourceId}';
      for (final AppRole role in <AppRole>[
        AppRole.student,
        AppRole.guardian,
        AppRole.teacher,
        AppRole.admin,
      ]) {
        for (final String chemin in <String>[
          page,
          '$page/jouer',
          '$page/ecouter',
        ]) {
          expect(
            decision(role, chemin),
            isNull,
            reason: '${role.name} ${l.name}',
          );
        }
      }
      for (final AppRole role in <AppRole>[
        AppRole.accountant,
        AppRole.controller,
      ]) {
        expect(
          decision(role, page),
          isNotNull,
          reason: '${role.name} ${l.name}',
        );
      }
    }
    expect(decision(AppRole.admin, Routes.tcBibliotheque), isNotNull);
    for (final String ailleurs in <String>[
      'pdf',
      'pdf/jouer',
      'pdf/ecouter',
      'jouer',
      'pdf/${_livre.ressourceId}',
    ]) {
      expect(
        decision(AppRole.admin, '${Routes.tcBibliotheque}/$ailleurs'),
        isNotNull,
        reason: ailleurs,
      );
    }
  });

  group('la liste de la direction', () {
    Finder couverture(String id) => find.byKey(PetiteCouverture.cle(id));

    for (final Size taille in const <Size>[Size(390, 1600), Size(1440, 1200)]) {
      testWidgets('${taille.width.round()} : toucher la couverture ouvre le '
          'livre, toucher la ligne ouvre sa fiche', (
        WidgetTester tester,
      ) async {
        await direction.monterAdminDemo(
          tester,
          route: Routes.adminPedagogieBibliotheque,
          bibliotheque: _Direction(),
          plus: _bibliotheque(),
          taille: taille,
        );
        // Une image sur chaque ligne ; seules celles d'un livre s'ouvrent.
        expect(find.byType(PetiteCouverture), findsNWidgets(4));
        expect(couverture(_livre.ressourceId), findsOneWidget);
        expect(couverture('coran'), findsOneWidget);
        expect(couverture('pdf'), findsNothing);
        // « Leçon », « PDF », « Coran » ne disent rien sous un titre (directeur,
        // 24/12/2026) ; « Audio », si.
        for (final TypeRessource muet in <TypeRessource>[
          TypeRessource.lecon,
          TypeRessource.pdf,
          TypeRessource.quran,
        ]) {
          expect(find.text(libelleType(muet)), findsNothing, reason: muet.name);
        }
        expect(find.text(libelleType(TypeRessource.audio)), findsOneWidget);
        // La couverture n'arrete pas le clavier : elle n'a pas de nom a dire. La
        // ligne, elle, s'atteint.
        final Set<String> atteints = <String>{};
        for (int i = 0; i < 60; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final BuildContext? ici = primaryFocus?.context;
          if (ici == null) continue;
          expect(ici.findAncestorWidgetOfExactType<PetiteCouverture>(), isNull);
          atteints.addAll(
            tester
                .widgetList<Text>(
                  find.descendant(
                    of: find.byElementPredicate((Element e) => e == ici),
                    matching: find.byType(Text),
                  ),
                )
                .map((Text x) => x.data ?? ''),
          );
        }
        expect(atteints, contains('Apprendre à lire'));

        await tester.tap(couverture(_livre.ressourceId));
        await direction.stabiliser(tester);
        expect(find.byType(LecteurLivrePage), findsOneWidget);
        expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
        tester
            .widget<LecteurLivrePage>(find.byType(LecteurLivrePage))
            .onRetour!();
        await direction.stabiliser(tester);
        expect(find.byType(LecteurLivrePage), findsNothing);

        await tester.tap(couverture('coran'));
        await direction.stabiliser(tester);
        expect(find.byType(MushafPage), findsOneWidget);
        tester.widget<MushafPage>(find.byType(MushafPage)).onRetour!();
        await direction.stabiliser(tester);
        expect(find.byType(MushafPage), findsNothing);
        expect(couverture('coran'), findsOneWidget);

        await tester.tap(find.text('Apprendre à lire'));
        await direction.stabiliser(tester);
        expect(find.byType(LecteurLivrePage), findsNothing);
        expect(_cle('fiche-livre-ouvert'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      'le Coran ou un livre ouvert par son adresse : le retour mene a '
      'la liste de la direction, pas a son accueil',
      (WidgetTester tester) async {
        await direction.monterAdminDemo(
          tester,
          route: Routes.tcMushaf,
          bibliotheque: _Direction(),
          plus: _bibliotheque(),
          taille: const Size(1440, 1800),
        );
        tester.widget<MushafPage>(find.byType(MushafPage)).onRetour!();
        await direction.stabiliser(tester, fois: 20);
        expect(find.byType(MushafPage), findsNothing);
        expect(find.byType(PetiteCouverture), findsNWidgets(4));

        GoRouter.of(tester.element(find.byType(PetiteCouverture).first))
            .go('${Routes.tcBibliotheque}/${_livre.ressourceId}');
        await direction.stabiliser(tester, fois: 20);
        tester
            .widget<LecteurLivrePage>(find.byType(LecteurLivrePage))
            .onRetour!();
        await direction.stabiliser(tester, fois: 20);
        expect(find.byType(LecteurLivrePage), findsNothing);
        expect(find.byType(PetiteCouverture), findsNWidgets(4));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('l enseignant et le parent reviennent a leur Bibliotheque', (
      WidgetTester tester,
    ) async {
      for (final AppRole role in <AppRole>[AppRole.teacher, AppRole.guardian]) {
        final GoRouter routeur = await _monter(
          tester,
          role,
          Routes.tcMushaf,
          _bibliotheque(),
        );
        tester.widget<MushafPage>(find.byType(MushafPage)).onRetour!();
        await tester.pump(const Duration(milliseconds: 400));
        expect(_chemin(routeur), Routes.tcBibliotheque, reason: role.name);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('la fiche du Coran : pas de fichier a deposer, un bouton qui '
        'l ouvre', (WidgetTester tester) async {
      await direction.monterAdminDemo(
        tester,
        route: Routes.adminPedagogieSupport('coran'),
        bibliotheque: _Direction(),
        plus: _bibliotheque(),
      );
      expect(_cle('fiche-deposer'), findsNothing);
      expect(find.text(t.tc.bibliotheque.detail.renduCoran), findsOneWidget);
      await tester.ensureVisible(_cle('fiche-ouvrir-mushaf'));
      await tester.tap(_cle('fiche-ouvrir-mushaf'));
      await direction.stabiliser(tester);
      expect(find.byType(MushafPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('la fiche de la direction', () {
    Future<void> monter(
      WidgetTester tester,
      _Direction port, {
      List<Override> plus = const <Override>[],
    }) => direction.monterAdminDemo(
      tester,
      route: Routes.adminPedagogieSupport(_livre.ressourceId),
      bibliotheque: port,
      plus: plus,
    );

    Switch interrupteur(WidgetTester tester) =>
        tester.widget<Switch>(_cle('fiche-livre-ouvert'));

    Future<void> toucher(WidgetTester tester, String cle) async {
      await tester.ensureVisible(_cle(cle));
      await direction.stabiliser(tester, fois: 2);
      await tester.tap(_cle(cle));
      await direction.stabiliser(tester);
    }

    testWidgets('elle dit qu il n y a pas de fichier, ouvre le livre aux '
        'inscrits, puis le referme', (WidgetTester tester) async {
      final _Direction port = _Direction();
      await monter(tester, port);
      expect(find.text(t.livresClasse.sansFichier), findsOneWidget);
      expect(interrupteur(tester).value, isFalse);

      await toucher(tester, 'fiche-livre-ouvert');
      expect(port.visibilite, PolitiqueAcces.inscrits);
      expect(interrupteur(tester).value, isTrue);
      expect(find.text(t.livresClasse.ouvertFait), findsOneWidget);
      Scrollable.of(tester.element(_cle('fiche-livre-ouvert'))).position
          .jumpTo(0);
      await capturerLivre(tester, 'direction_1440_fiche_light');

      await toucher(tester, 'fiche-livre-ouvert');
      expect(port.visibilite, PolitiqueAcces.admin);
      expect(interrupteur(tester).value, isFalse);
      expect(find.text(t.livresClasse.fermeFait), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'un livre reserve a des classes : ferme puis rouvert, il revient '
      'a elles seules ; « L ouvrir a tous » est un geste a part',
      (WidgetTester tester) async {
        final _Direction port = _Direction(
          visibilite: PolitiqueAcces.groupeAssigne,
          attribue: 2,
        );
        final StockagePreferencesMemoire appareil =
            StockagePreferencesMemoire();
        final List<Override> memoire = <Override>[
          memoireLivresClasseProvider.overrideWithValue(
            MemoireLivresClasse(appareil, 'direction'),
          ),
        ];
        await monter(tester, port, plus: memoire);
        expect(interrupteur(tester).value, isTrue);
        expect(find.text(t.livresClasse.ouvertAuxClasses), findsOneWidget);
        expect(find.text(t.livresClasse.ouvertAuxInscritsDetail), findsNothing);

        await toucher(tester, 'fiche-livre-ouvert');
        expect(port.visibilite, PolitiqueAcces.admin);
        expect(find.text(t.livresClasse.fermeFait), findsOneWidget);
        expect(_cle('fiche-livre-a-tous'), findsNothing);

        await toucher(tester, 'fiche-livre-ouvert');
        expect(port.visibilite, PolitiqueAcces.groupeAssigne);
        expect(find.text(t.livresClasse.ouvertAuxClassesFait), findsOneWidget);

        await toucher(tester, 'fiche-livre-a-tous');
        expect(port.visibilite, PolitiqueAcces.inscrits);
        expect(find.text(t.livresClasse.ouvertFait), findsOneWidget);
        expect(_cle('fiche-livre-a-tous'), findsNothing);

        // Ouvert a tous, ferme, rouvert : a tous, meme s'il a des classes.
        await toucher(tester, 'fiche-livre-ouvert');
        await toucher(tester, 'fiche-livre-ouvert');
        expect(port.visibilite, PolitiqueAcces.inscrits);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ferme ici, attribue a des classes ailleurs : rouvert, il ne s ouvre '
      'qu a elles',
      (WidgetTester tester) async {
        final _Direction port = _Direction(visibilite: PolitiqueAcces.inscrits);
        final StockagePreferencesMemoire appareil =
            StockagePreferencesMemoire();
        final List<Override> memoire = <Override>[
          memoireLivresClasseProvider.overrideWithValue(
            MemoireLivresClasse(appareil, 'direction'),
          ),
        ];
        await monter(tester, port, plus: memoire);
        await toucher(tester, 'fiche-livre-ouvert');
        expect(port.visibilite, PolitiqueAcces.admin);

        port.attribuerAilleurs(1);
        await tester.pumpWidget(const SizedBox.shrink());
        await monter(tester, port, plus: memoire);
        await toucher(tester, 'fiche-livre-ouvert');
        expect(port.visibilite, PolitiqueAcces.groupeAssigne);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('reserve a l enseignant : la fiche ne dit pas « ouvert aux '
        'eleves », et le livre revient a lui seul', (
      WidgetTester tester,
    ) async {
      final _Direction port = _Direction(
        visibilite: PolitiqueAcces.enseignantSeul,
        attribue: 1,
      );
      await monter(
        tester,
        port,
        plus: <Override>[
          memoireLivresClasseProvider.overrideWithValue(
            MemoireLivresClasse(StockagePreferencesMemoire(), 'direction'),
          ),
        ],
      );
      expect(interrupteur(tester).value, isTrue);
      expect(find.text(t.livresClasse.ouvertAuxInscrits), findsNothing);
      await toucher(tester, 'fiche-livre-ouvert');
      await toucher(tester, 'fiche-livre-ouvert');
      expect(port.visibilite, PolitiqueAcces.enseignantSeul);
      expect(find.text(t.livresClasse.ouvertFait), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans reponse du serveur, l interrupteur ne ment pas', (
      WidgetTester tester,
    ) async {
      final _Direction port = _Direction();
      await monter(tester, port);
      port.panneEcriture = true;
      await toucher(tester, 'fiche-livre-ouvert');
      expect(interrupteur(tester).value, isFalse);
      expect(find.text(t.livresClasse.ouvertFait), findsNothing);
      expect(_cle('fiche-echec-enregistrer'), findsOneWidget);
    });

    testWidgets('« Ouvrir le livre » montre ses pages, puis le retour ramene a '
        'la fiche', (WidgetTester tester) async {
      await monter(tester, _Direction(), plus: _bibliotheque());
      await toucher(tester, 'fiche-ouvrir-livre');
      expect(find.byType(LecteurLivrePage), findsOneWidget);
      expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
      tester
          .widget<LecteurLivrePage>(find.byType(LecteurLivrePage))
          .onRetour!();
      await direction.stabiliser(tester);
      expect(find.byType(LecteurLivrePage), findsNothing);
      expect(_cle('fiche-livre-ouvert'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
