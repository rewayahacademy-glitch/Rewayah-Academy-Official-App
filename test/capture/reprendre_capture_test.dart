// « Reprendre » (directeur, 24/12/2026 : « dire ou la personne s'est arretee,
// derniere visite, et ou reprendre ») : la Bibliotheque de l'eleve, du parent et
// de l'enseignant, le livre lu avec un enfant, « Aller a », et le Coran ouvert a
// la derniere page lue.
//
// Les ecrans sont montes par le VRAI routeur, avec les vraies polices, les vraies
// couvertures et les vraies pages ; le compte et ses enfants sont inventes. Saute
// sans CAPTURE_DIR :
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/reprendre_capture_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show PositionLecture;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/preferences/stockage_lecture.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart'
    show horsLigneProvider;
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_navigation_coran.dart';
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/tc_catalogue/carte_reprendre.dart';

import '../router/support_routeur.dart' hide stabiliser;
import '../support/captures_livres.dart';
import '../support/faux_ma_lecture.dart';
import '../support/harnais.dart' show FausseSourceSession;
import '../support/livres_du_site.dart';
import '../support/mushaf_15l.dart';
import '../teaching_core/b/faux/faux_ports_b.dart';
import '../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;
import 'outil_capture.dart';

const String _aicha = '5f0c4a1e-0000-4000-8000-0000000000a1';
const String _bilal = '5f0c4a1e-0000-4000-8000-0000000000b2';

const List<Size> _tailles = <Size>[
  Size(360, 640),
  Size(390, 844),
  Size(768, 1024),
  Size(1440, 900),
];

/// Le rayon tel que la migration le seme : le Coran, puis les cinq livres.
final List<LibraryResource> _rayon = <LibraryResource>[
  ressource(id: ressourceCoran, titre: 'Coran', type: TypeRessource.quran),
  for (final (LivreClasse l, String titre) in const <(LivreClasse, String)>[
    (LivreClasse.coran, "Juz 'Amma en grands mots"),
    (LivreClasse.apprendre, 'Apprendre à lire'),
    (LivreClasse.ablutions, 'Les ablutions'),
    (LivreClasse.priere, 'La prière'),
    (LivreClasse.invocations, 'Les invocations quotidiennes'),
  ])
    ressource(id: l.ressourceId, titre: titre),
];

PlaceLecture _arrete(
  LivreClasse livre,
  int page, {
  Duration age = Duration.zero,
  LieuLivre lieu = const LieuLivre(1),
}) {
  final VoletLivre volet = const ReglageLivre().plan(livre).voletDe(page);
  return PlaceLecture(
    ressource: livre.ressourceId,
    le: DateTime.now().toUtc().subtract(age),
    endroit: PlaceLivre(
      partie: volet.partie,
      pages: PlaceLivre.pagesDe(livre, volet),
      page: page,
      lieu: lieu,
    ).garde,
  );
}

PlaceLecture _coran(int sourate, int verset, int page, Duration age) =>
    PlaceLecture(
      ressource: ressourceCoran,
      le: DateTime.now().toUtc().subtract(age),
      sourate: sourate,
      verset: verset,
      page: page,
    );

/// Une eleve de dix ans, au milieu de trois documents.
FauxMaLecture _eleve() => FauxMaLecture(
  moi: LectureDe(
    age: AgeLivre.enfants.name,
    femme: true,
    places: placesDe(<PlaceLecture>[
      _arrete(LivreClasse.priere, 9, age: const Duration(days: 1)),
      _arrete(LivreClasse.apprendre, 34, age: const Duration(days: 3)),
      _coran(67, 1, 562, const Duration(days: 12)),
    ]),
  ),
);

/// Un parent et ses deux enfants ; il a lu avec Aicha.
FauxMaLecture _parent() => FauxMaLecture(
  moi: LectureDe(
    age: AgeLivre.adultes.name,
    places: placesDe(<PlaceLecture>[
      _coran(18, 10, 294, const Duration(days: 2)),
    ]),
  ),
  enfants: <LectureDe>[
    LectureDe(
      id: _aicha,
      prenom: 'Aïcha',
      age: AgeLivre.enfants.name,
      femme: true,
      places: placesDe(<PlaceLecture>[
        _arrete(LivreClasse.priere, 9).avec(avecUnParent: true),
        _arrete(LivreClasse.ablutions, 4, age: const Duration(days: 6)),
      ]),
    ),
    LectureDe(
      id: _bilal,
      prenom: 'Bilal',
      age: AgeLivre.adolescents.name,
      femme: false,
      places: placesDe(<PlaceLecture>[
        _arrete(LivreClasse.apprendre, 34, age: const Duration(days: 1)),
      ]),
    ),
  ],
);

Future<void> _ouvrir(
  WidgetTester tester,
  AppRole role,
  FauxMaLecture compte,
  Size taille, {
  ThemeMode theme = ThemeMode.light,
  AppLocale langue = AppLocale.fr,
  String? adresse,
  List<Override> surcharges = const <Override>[],
}) async {
  await tester.runAsync(() => LocaleSettings.setLocale(langue));
  addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final ArtefactsLocaux artefacts = ArtefactsLocaux();
  final SessionState session = sessionActive(role);
  await monterRouteur(
    tester,
    adresse ??
        (role == AppRole.student
            ? Routes.eleveApprendre
            : Routes.tcBibliotheque),
    source: FausseSourceSession(session),
    taille: taille,
    themeMode: theme,
    direction: langue == AppLocale.ar ? TextDirection.rtl : null,
    planFil: planFilPour(session),
    surcharges: <Override>[
      portCatalogueProvider.overrideWithValue(
        CatalogueLocal(ressources: _rayon),
      ),
      portVersionsRessourceProvider.overrideWithValue(
        VersionsLocales(
          parRessource: <String, List<ResourceVersion>>{
            for (final LibraryResource x in _rayon)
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
      portCapaciteEleveProvider.overrideWithValue(
        const PortCapaciteEleveFactice(autonomes: <String>{}),
      ),
      portMaLectureProvider.overrideWithValue(compte),
      ...surcharges,
    ],
  );
  await stabiliser(tester);
}

void main() {
  servirLeTexteDuCoran();

  group('Capture de « Reprendre »', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
      vraiesCouverturesPourCapturer();
    });
    setUp(masquerRubanDebug);

    for (final Size taille in _tailles) {
      final int l = taille.width.toInt();
      testWidgets('eleve $l', (WidgetTester tester) async {
        await _ouvrir(tester, AppRole.student, _eleve(), taille);
        await capturerLivre(tester, 'eleve-$l');
      });
      testWidgets('parent $l', (WidgetTester tester) async {
        await _ouvrir(tester, AppRole.guardian, _parent(), taille);
        await capturerLivre(tester, 'parent-$l');
        await tester.tap(find.text('Aïcha'));
        await stabiliser(tester);
        await capturerLivre(tester, 'parent-avec-aicha-$l');
      });
      testWidgets('coran $l', (WidgetTester tester) async {
        await _ouvrir(
          tester,
          AppRole.student,
          _eleve(),
          taille,
          adresse: Routes.eleveCoran,
          surcharges: <Override>[
            ...surchargesMadina15(
              page: 1,
              origine: OrigineNavigation.ouverture,
            ),
            portNavigationCoranProvider.overrideWithValue(
              FauxNavigationCoran(
                personnelle: const PositionLecture(
                  page: 562,
                  sourate: 67,
                  verset: 1,
                ),
              ),
            ),
          ],
        );
        await capturerLivre(tester, 'coran-derniere-page-$l');
      });
    }

    testWidgets('eleve, sombre 390', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        AppRole.student,
        _eleve(),
        const Size(390, 844),
        theme: ThemeMode.dark,
      );
      await capturerLivre(tester, 'eleve-390-sombre');
    });

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      final String nom = 'eleve-lu-ailleurs-390-${langue.languageCode}';
      testWidgets(nom, (WidgetTester tester) async {
        // La page 9, hier, sur la tablette ; ce matin, sans reseau, la page 6
        // ici.
        final StockagePreferencesMemoire appareil =
            StockagePreferencesMemoire();
        await carnetSurAppareil(
          appareil,
          LectureDe(
            places: placesDe(<PlaceLecture>[
              _arrete(LivreClasse.priere, 6).avec(aEnvoyer: true),
            ]),
          ),
          profil: 'p-${AppRole.student.valeurSql}',
        );
        await _ouvrir(
          tester,
          AppRole.student,
          _eleve(),
          const Size(390, 844),
          langue: langue,
          surcharges: <Override>[
            stockageMushafProvider.overrideWithValue(appareil),
          ],
        );
        await capturerLivre(tester, nom);
      });
    }

    for (final (AppLocale langue, Size taille) in const <(AppLocale, Size)>[
      (AppLocale.ar, Size(390, 844)),
      (AppLocale.ar, Size(1440, 900)),
      (AppLocale.en, Size(390, 844)),
    ]) {
      final String nom =
          'parent-${taille.width.toInt()}-${langue.languageCode}';
      testWidgets(nom, (WidgetTester tester) async {
        await _ouvrir(
          tester,
          AppRole.guardian,
          _parent(),
          taille,
          langue: langue,
        );
        await tester.tap(find.text('Aïcha'));
        await stabiliser(tester);
        await capturerLivre(tester, nom);
      });
    }

    testWidgets('livre avec Aicha, et « Aller a » 390', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, AppRole.guardian, _parent(), const Size(390, 844));
      await tester.tap(find.text('Aïcha'));
      await stabiliser(tester);
      await tester.tap(find.byKey(BlocReprendre.carteKey));
      await stabiliser(tester);
      await capturerLivre(tester, 'livre-avec-aicha-390');
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await stabiliser(tester);
      await tester.tap(find.byKey(FeuilleAllerALivre.cleEntree(1)));
      await stabiliser(tester);
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await stabiliser(tester);
      await capturerLivre(tester, 'aller-a-revenir-390');
    });

    // Le meme parent, avec Aicha, dans le Coran : l'en-tete dit avec qui, comme
    // dans le livre (pilote, 25/12/2026).
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in const <Size>[
        Size(390, 844),
        Size(740, 360),
        Size(768, 1024),
        Size(1280, 800),
      ]) {
        for (final bool coran in <bool>[true, false]) {
          final String nom =
              '${coran ? 'coran' : 'livre'}-avec-aicha-'
              '${taille.width.toInt()}-${langue.languageCode}';
          testWidgets(nom, (WidgetTester tester) async {
            final FauxMaLecture compte = _parent();
            if (coran) {
              final LectureDe elle = compte.enfants[_aicha]!;
              compte.enfants[_aicha] = elle.avec(
                places: placesDe(<PlaceLecture>[
                  _coran(18, 5, 294, const Duration(hours: 3)),
                ]),
              );
            }
            await _ouvrir(
              tester,
              AppRole.guardian,
              compte,
              taille,
              langue: langue,
              surcharges: surchargesMadina15(
                page: 294,
                origine: OrigineNavigation.ouverture,
              ),
            );
            await tester.ensureVisible(find.text('Aïcha'));
            await stabiliser(tester);
            await tester.tap(find.text('Aïcha'));
            await stabiliser(tester);
            await tester.ensureVisible(find.byKey(BlocReprendre.carteKey));
            await stabiliser(tester);
            await tester.tap(find.byKey(BlocReprendre.carteKey));
            // La languette « Revenir page 1 » s'efface.
            for (int i = 0; i < 9; i++) {
              await stabiliser(tester);
            }
            expect(
              find.textContaining(t.eleve.accueil.avec(prenom: 'Aïcha')),
              findsOneWidget,
            );
            await capturerLivre(tester, nom);
          });
        }
      }
    }

    // Le reseau est lent, elle tourne une page ; le compte dit alors ou elle en
    // etait sur sa tablette.
    for (final Size taille in const <Size>[Size(390, 844), Size(1024, 768)]) {
      final String nom = 'livre-lu-ailleurs-${taille.width.toInt()}';
      testWidgets(nom, (WidgetTester tester) async {
        final FauxMaLecture compte = _eleve();
        final Completer<void> reponse = compte.attente = Completer<void>();
        await _ouvrir(
          tester,
          AppRole.guardian,
          compte,
          taille,
          adresse: '${Routes.tcBibliotheque}/${LivreClasse.priere.ressourceId}',
        );
        for (int i = 0; i < 3; i++) {
          await stabiliser(tester);
        }
        await tester.tap(
          find.bySemanticsLabel(t.eleve.coran.pageSuivante).first,
        );
        await stabiliser(tester);
        reponse.complete();
        await stabiliser(tester);
        expect(find.byKey(LecteurLivrePage.languetteKey), findsOneWidget);
        await capturerLivre(tester, nom);
      });
    }
  });
}
