// « Reprendre » (directeur, 24/12/2026 : « dire ou la personne s'est arretee,
// derniere visite, et ou reprendre ») : la carte du dernier document lu, la page
// sous chaque couverture, et chez un parent la rangee qui dit avec qui il lit.
// Par le vrai routeur : la Bibliotheque, puis le livre, a la bonne page.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/apprendre/planche_documents.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferences, StockagePreferencesMemoire;
import 'package:rewayah_academy/core/preferences/stockage_lecture.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/carnet_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/tc_catalogue/carte_reprendre.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';

import '../../router/support_routeur.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/livres_du_site.dart';
import '../../teaching_core/b/faux/faux_ports_b.dart';

const String _aicha = '5f0c4a1e-0000-4000-8000-0000000000a1';
const String _bilal = '5f0c4a1e-0000-4000-8000-0000000000b2';

/// Le rayon tel que la migration le seme : le Coran, puis les cinq livres.
final List<LibraryResource> _rayon = <LibraryResource>[
  ressource(id: ressourceCoran, titre: 'Coran', type: TypeRessource.quran),
  for (final LivreClasse l in LivreClasse.values)
    ressource(id: l.ressourceId, titre: l.name),
];

/// Arrete a la page [page] de [livre], il y a [age].
PlaceLecture _arrete(
  LivreClasse livre,
  int page, {
  Duration age = Duration.zero,
}) {
  final PlanLivre plan = const ReglageLivre().plan(livre);
  final VoletLivre volet = plan.voletDe(page);
  return PlaceLecture(
    ressource: livre.ressourceId,
    le: DateTime.now().toUtc().subtract(age),
    endroit: PlaceLivre(
      partie: volet.partie,
      pages: PlaceLivre.pagesDe(livre, volet),
      page: page,
      lieu: const LieuLivre(1),
    ).garde,
  );
}

LectureDe _enfant(
  String id,
  String prenom, {
  bool femme = true,
  List<PlaceLecture> places = const <PlaceLecture>[],
}) => LectureDe(
  id: id,
  prenom: prenom,
  places: placesDe(places),
  age: AgeLivre.enfants.name,
  femme: femme,
);

List<Override> _bibliotheque(
  FauxMaLecture compte, {
  StockagePreferences? appareil,
}) {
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
    portMaLectureProvider.overrideWithValue(compte),
    if (appareil != null) stockageMushafProvider.overrideWithValue(appareil),
  ];
}

Future<GoRouter> _monter(
  WidgetTester tester,
  AppRole role,
  FauxMaLecture compte, {
  StockagePreferences? appareil,
  Size taille = const Size(1200, 2600),
  double echelle = 1,
}) => monterRouteur(
  tester,
  role == AppRole.student ? Routes.eleveApprendre : Routes.tcBibliotheque,
  source: FausseSourceSession(sessionActive(role)),
  taille: taille,
  echelle: echelle,
  surcharges: _bibliotheque(compte, appareil: appareil),
);

final Finder _carte = find.byKey(BlocReprendre.carteKey);
final Finder _rangee = find.byKey(BlocReprendre.rangeeKey);

/// Les mots de la carte.
String _dit(WidgetTester tester) => tester
    .widgetList<RichText>(
      find.descendant(of: _carte, matching: find.byType(RichText)),
    )
    .map((RichText x) => x.text.toPlainText())
    .join(' | ');

/// Les mots sous la couverture de [livre].
Finder _sous(LivreClasse livre, String mots) => find.descendant(
  of: find.byKey(PlancheDocuments.cleDocument(livre.ressourceId)),
  matching: find.text(mots),
);

int _page(WidgetTester tester) => tester
    .widgetList<PageLivreClasse>(find.byType(PageLivreClasse).hitTestable())
    .map((PageLivreClasse p) => p.numero)
    .reduce((int a, int b) => a < b ? a : b);

void main() {
  servirLeTexteDuCoran();

  final int total = const ReglageLivre().plan(LivreClasse.priere).dernier;

  testWidgets('eleve : le dernier livre lu, l endroit en mots, la page et '
      'quand ; un appui l ouvre la', (WidgetTester tester) async {
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        places: placesDe(<PlaceLecture>[
          _arrete(LivreClasse.priere, 9, age: const Duration(days: 1)),
          _arrete(LivreClasse.ablutions, 4, age: const Duration(days: 5)),
        ]),
        age: AgeLivre.enfants.name,
        femme: false,
      ),
    );
    await _monter(tester, AppRole.student, compte);
    await stabiliser(tester);

    expect(_carte, findsOneWidget);
    final String dit = _dit(tester);
    final String page = t.commun.formats.pageSur(page: 9, total: total);
    expect(dit, contains(page));
    expect(dit, contains(t.com.socle.lexique.hier));
    expect(dit, isNot(contains(t.reprendre.avecUnParent)));
    // La page sous chaque couverture commencee, rien sous les autres.
    expect(_sous(LivreClasse.priere, page), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(
          PlancheDocuments.cleDocument(LivreClasse.invocations.ressourceId),
        ),
        matching: find.textContaining(RegExp(r'\d')),
      ),
      findsNothing,
    );
    expect(_rangee, findsNothing);

    await tester.tap(_carte);
    await stabiliser(tester);
    expect(find.byType(LecteurLivrePage), findsOneWidget);
    expect(_page(tester), 9);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le Coran : la sourate et le verset, puis sa page', (
    WidgetTester tester,
  ) async {
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        places: placesDe(<PlaceLecture>[
          PlaceLecture(
            ressource: ressourceCoran,
            le: DateTime.now().toUtc(),
            sourate: 18,
            verset: 10,
          ),
        ]),
      ),
    );
    await _monter(tester, AppRole.teacher, compte);
    await stabiliser(tester);
    final String dit = _dit(tester);
    // Le compte garde le verset ; la page vient du texte du Coran.
    expect(dit, contains(t.commun.formats.pageSur(page: 294, total: 604)));
    expect(dit, contains('10'));
    expect(dit, contains(t.com.socle.lexique.aujourdhui));
    await tester.tap(_carte);
    await stabiliser(tester);
    expect(find.byType(MushafPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('une page lue sur un autre appareil, pas encore vue ici : la carte '
      'la dit, puis le livre la propose', (WidgetTester tester) async {
    final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
    // Hier soir, la page 14 sur la tablette ; ce matin, sans reseau, la page 9
    // ici.
    await carnetSurAppareil(
      appareil,
      LectureDe(
        places: placesDe(<PlaceLecture>[
          _arrete(LivreClasse.priere, 9).avec(aEnvoyer: true),
        ]),
      ),
      profil: 'p-${AppRole.student.valeurSql}',
    );
    await _monter(
      tester,
      AppRole.student,
      FauxMaLecture(
        moi: LectureDe(
          places: placesDe(<PlaceLecture>[
            _arrete(LivreClasse.priere, 14, age: const Duration(days: 1)),
          ]),
          age: AgeLivre.enfants.name,
          femme: false,
        ),
      ),
      appareil: appareil,
    );
    await stabiliser(tester);
    expect(
      _dit(tester),
      contains(t.commun.formats.pageSur(page: 9, total: total)),
    );
    expect(_dit(tester), contains(t.reprendre.luAilleurs(page: 14)));
    await tester.tap(_carte);
    await stabiliser(tester);
    expect(_page(tester), 9);
    expect(find.text(t.salle.coranEleve.revenirPage(page: 14)), findsOne);
  });

  testWidgets('un document lu ailleurs n a pas de page : la carte dit '
      'seulement quand', (WidgetTester tester) async {
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        places: placesDe(<PlaceLecture>[
          PlaceLecture(
            ressource: LivreClasse.priere.ressourceId,
            le: DateTime.now().toUtc().subtract(const Duration(days: 3)),
          ),
        ]),
      ),
    );
    await _monter(tester, AppRole.teacher, compte);
    await stabiliser(tester);
    final String dit = _dit(tester);
    expect(dit, contains(t.reprendre.ilYa(n: 3)));
    expect(dit, isNot(contains('604')));
  });

  group('un parent', () {
    FauxMaLecture foyer() => FauxMaLecture(
      moi: LectureDe(
        places: placesDe(<PlaceLecture>[
          _arrete(LivreClasse.priere, 3, age: const Duration(days: 3)),
        ]),
        age: AgeLivre.adultes.name,
      ),
      enfants: <LectureDe>[
        _enfant(
          _aicha,
          'Aïcha',
          places: <PlaceLecture>[
            _arrete(LivreClasse.priere, 9).avec(avecUnParent: true),
          ],
        ),
        _enfant(_bilal, 'Bilal', femme: false),
      ],
    );

    testWidgets('voit d abord ou il en est, lui ; une rangee dit avec qui il '
        'lit', (WidgetTester tester) async {
      await _monter(tester, AppRole.guardian, foyer());
      await stabiliser(tester);
      expect(_rangee, findsOneWidget);
      for (final String nom in <String>[t.reprendre.moi, 'Aïcha', 'Bilal']) {
        expect(
          find.descendant(of: _rangee, matching: find.text(nom)),
          findsOneWidget,
        );
      }
      expect(
        _dit(tester),
        contains(t.commun.formats.pageSur(page: 3, total: total)),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('avec Aicha : sa carte, ses pages, et elle dit qu on lisait '
        'avec elle ; le livre s ouvre a sa place, avec son nom', (
      WidgetTester tester,
    ) async {
      final FauxMaLecture compte = foyer();
      await _monter(tester, AppRole.guardian, compte);
      await stabiliser(tester);
      await tester.tap(find.text('Aïcha'));
      await stabiliser(tester);
      final String page = t.commun.formats.pageSur(page: 9, total: total);
      expect(_dit(tester), contains(page));
      expect(_dit(tester), contains(t.reprendre.avecUnParent));
      expect(_sous(LivreClasse.priere, page), findsOneWidget);

      await tester.tap(_carte);
      await stabiliser(tester);
      expect(_page(tester), 9);
      expect(
        find.textContaining(t.eleve.accueil.avec(prenom: 'Aïcha')),
        findsOneWidget,
      );
      // Une page de plus : c'est la place d'Aicha qui avance, pas la sienne.
      await tester.tap(find.bySemanticsLabel(t.eleve.coran.pageSuivante).first);
      await stabiliser(tester);
      await tester.pump(AppDelais.pageLue);
      await tester.pump(AppDelais.envoiDeLaPlace);
      await stabiliser(tester);
      final PlaceLecture sienne =
          compte.enfants[_aicha]!.places[LivreClasse.priere.ressourceId]!;
      expect(PlaceLivre.depuis(sienne.endroit)!.page, greaterThan(9));
      expect(sienne.avecUnParent, isTrue);
      expect(
        PlaceLivre.depuis(
          compte.moi.places[LivreClasse.priere.ressourceId]!.endroit,
        )!.page,
        3,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('un enfant qui n a rien commence : pas de carte ; « Moi » '
        'ramene la sienne', (WidgetTester tester) async {
      await _monter(tester, AppRole.guardian, foyer());
      await stabiliser(tester);
      await tester.tap(find.text('Bilal'));
      await stabiliser(tester);
      expect(_carte, findsNothing);
      expect(_rangee, findsOneWidget);
      await tester.tap(find.text(t.reprendre.moi));
      await stabiliser(tester);
      expect(
        _dit(tester),
        contains(t.commun.formats.pageSur(page: 3, total: total)),
      );
      // Le meme enfant de nouveau : le choix compte encore.
      await tester.tap(find.text('Bilal'));
      await stabiliser(tester);
      expect(_carte, findsNothing);
    });

    testWidgets('sans enfant dans son foyer : pas de rangee', (
      WidgetTester tester,
    ) async {
      final FauxMaLecture seul = foyer()..enfants.clear();
      await _monter(tester, AppRole.guardian, seul);
      await stabiliser(tester);
      expect(_rangee, findsNothing);
      expect(_carte, findsOneWidget);
    });
  });

  group('la carte et la rangee tiennent partout', () {
    for (final (Size ecran, double texte, AppLocale langue)
        in const <(Size, double, AppLocale)>[
          (Size(320, 568), 1, AppLocale.fr),
          (Size(360, 640), 2, AppLocale.fr),
          (Size(390, 844), 1, AppLocale.ar),
          (Size(768, 1024), 1.5, AppLocale.en),
          (Size(1440, 900), 1, AppLocale.ar),
        ]) {
      testWidgets('$ecran, texte $texte, ${langue.name}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        final FauxMaLecture compte = FauxMaLecture(
          moi: LectureDe(
            places: placesDe(<PlaceLecture>[
              _arrete(LivreClasse.apprendre, 120).avec(avecUnParent: true),
            ]),
          ),
          enfants: <LectureDe>[
            for (int i = 0; i < 5; i++)
              _enfant('$i$_aicha'.substring(0, 36), 'Abdourahmane $i'),
          ],
        );
        await _monter(
          tester,
          AppRole.guardian,
          compte,
          taille: ecran,
          echelle: texte,
        );
        await stabiliser(tester);
        expect(_carte, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('quand on a lu', () {
    test('aujourd hui, hier, il y a trois jours, puis la date', () {
      final DateTime la = DateTime.now().toUtc();
      expect(quandLu(la), t.com.socle.lexique.aujourdhui);
      expect(
        quandLu(la.subtract(const Duration(days: 1))),
        t.com.socle.lexique.hier,
      );
      expect(
        quandLu(la.subtract(const Duration(days: 6))),
        t.reprendre.ilYa(n: 6),
      );
      expect(
        quandLu(la.add(const Duration(hours: 1))),
        t.com.socle.lexique.aujourdhui,
        reason: 'une horloge en avance ne dit pas demain',
      );
    });

    test('une place d avant les dates ne dit pas quand', () {
      expect(quandLu(placeSansDate), isNull);
    });
  });
}
