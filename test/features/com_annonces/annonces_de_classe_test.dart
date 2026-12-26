// L'emplacement `AnnoncesDeClasse` rempli (spec section 13.3), etat par etat :
// rien tant que rien n'est a dire (chargement, port neutre, aucune annonce), la
// section et ses cartes sinon, l'echec avec « Reessayer », la publication
// seulement avec la capacite, la lecture enregistree ou dite non confirmee, le
// detail en surface contextuelle. Puis dans les VRAIES pages hotes : Espace
// Classe du tuteur (en tete) et Ma classe de l'eleve adulte.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/badge_non_lu.dart';
import 'package:rewayah_academy/core/widgets/pile_cartes.dart';
import 'package:rewayah_academy/core/widgets/section_header.dart';
import 'package:rewayah_academy/features/classe_tuteur/carte_seance_classe.dart';
import 'package:rewayah_academy/features/classe_tuteur/classe_tuteur_page.dart';
import 'package:rewayah_academy/features/com_annonces/annonces_de_classe.dart';
import 'package:rewayah_academy/features/com_annonces/carte_annonce_classe.dart';
import 'package:rewayah_academy/features/com_annonces/port_annonces.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../router/support_routeur.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart' show attendreAvisEchec, coucheAvisDeTest;
import '../../support/listes_par_pages.dart'
    show pageSuivante, piedDeListe, trancheMontree;
import 'faux_annonces.dart';
import 'support_annonces.dart';

const String _classe = 'c1';

/// Un port dont la lecture est tenue par le test.
class _LectureTenue extends FauxAnnonces {
  _LectureTenue()
    : super(
        parClasse: <String, List<AnnonceClasse>>{
          _classe: <AnnonceClasse>[annonceDeTest()],
        },
      );

  final Completer<void> reponse = Completer<void>();

  @override
  Future<void> marquerLue(String annonceId) async {
    await reponse.future;
    await super.marquerLue(annonceId);
  }
}

/// [n] annonces de la Classe : an1, an2...
FauxAnnonces _huit(int n) => FauxAnnonces(
  parClasse: <String, List<AnnonceClasse>>{
    _classe: <AnnonceClasse>[
      for (int i = 1; i <= n; i++) annonceDeTest(id: 'an$i'),
    ],
  },
);

/// Les annonces a l'ecran, dans l'ordre.
List<String> _montrees(WidgetTester tester) => <String>[
  for (final CarteAnnonceClasse c in tester.widgetList<CarteAnnonceClasse>(
    find.byType(CarteAnnonceClasse),
  ))
    c.annonce.id,
];

Future<void> _tourner(WidgetTester tester) async {
  await tester.ensureVisible(pageSuivante);
  await tester.tap(pageSuivante);
  await stabiliser(tester);
}

Future<GoRouter> _monter(
  WidgetTester tester, {
  PortAnnonces? port,
  Size taille = const Size(390, 844),
  bool avis = false,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GoRouter routeur = GoRouter(
    initialLocation: '/classe',
    routes: <RouteBase>[
      GoRoute(
        path: '/classe',
        builder: (BuildContext _, GoRouterState _) => const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('avant'),
                AnnoncesDeClasse(
                  classeId: _classe,
                  ecartAvant: SizedBox(
                    key: ValueKey<String>('ecart-avant'),
                    height: AppSpacing.section,
                  ),
                ),
                Text('apres'),
              ],
            ),
          ),
        ),
      ),
      GoRoute(
        path: Routes.publierAnnoncePour(_classe),
        builder: (BuildContext _, GoRouterState _) =>
            const Text('publier une annonce'),
      ),
    ],
  );
  addTearDown(routeur.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        if (port != null) portAnnoncesProvider.overrideWithValue(port),
      ],
      child: TranslationProvider(
        child: MaterialApp.router(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          builder: avis ? coucheAvisDeTest : null,
          routerConfig: routeur,
        ),
      ),
    ),
  );
  await stabiliser(tester);
  return routeur;
}

void main() {
  group('AnnoncesDeClasse, etat par etat', () {
    testWidgets('production (port neutre, COM-BR-10) : rien, ni ecart', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      expect(find.byKey(AnnoncesDeClasse.cleSection), findsNothing);
      expect(find.byKey(const ValueKey<String>('ecart-avant')), findsNothing);
      expect(find.text(t.com.annonces.section), findsNothing);
      // Pas de faux vide ni d'echec.
      expect(find.text(t.com.socle.composants.etats.reessayer), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('aucune annonce, lecture seule : rien', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: FauxAnnonces());
      expect(find.byKey(AnnoncesDeClasse.cleSection), findsNothing);
    });

    testWidgets('aucune annonce, capacite de publier : « Publier une annonce » '
        'seul, sans titre ni compteur, qui mene a la publication', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        port: FauxAnnonces(
          capacites: <CapaciteAnnonces>{CapaciteAnnonces.publier},
        ),
      );
      expect(find.byKey(AnnoncesDeClasse.cleSection), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('ecart-avant')), findsOneWidget);
      expect(find.text(t.com.annonces.section), findsNothing);
      expect(find.byType(SectionHeader), findsNothing);
      await tester.tap(find.byKey(AnnoncesDeClasse.clePublier));
      await stabiliser(tester);
      expect(
        routeur.routerDelegate.currentConfiguration.uri.path,
        Routes.publierAnnoncePour(_classe),
      );
    });

    testWidgets('des annonces sans capacite : les cartes, sans « Publier » '
        'ni « Ouvrir la Classe » (on y est)', (WidgetTester tester) async {
      await _monter(
        tester,
        port: FauxAnnonces(
          parClasse: <String, List<AnnonceClasse>>{
            _classe: <AnnonceClasse>[
              annonceDeTest(),
              annonceDeTest(
                id: 'an2',
                titre: 'Révision avant jeudi',
                texte: 'Révisez avant jeudi.',
                lue: true,
              ),
            ],
          },
        ),
      );
      expect(find.text(t.com.annonces.section), findsOneWidget);
      expect(find.byType(CarteAnnonceClasse), findsNWidgets(2));
      expect(find.byType(PileCartes), findsOneWidget);
      expect(find.byKey(AnnoncesDeClasse.clePublier), findsNothing);
      expect(find.byKey(CarteAnnonceClasse.cleOuvrirClasse), findsNothing);
      // Cartes detachees, 16 au moins entre elles (K-55).
      verifierEcartCartes(
        tester,
        find.byType(CarteAnnonceClasse),
        minimum: AppSpacing.lg,
      );
      expect(tester.takeException(), isNull);
    });

    // LISTES-SANS-FIN, point 4 (directeur, 25/12/2026 : « elle ne se finit
    // jamais »).
    testWidgets('huit annonces : trois a la fois, le nombre de toutes, et la '
        'page ne s allonge pas', (WidgetTester tester) async {
      await _monter(tester, port: _huit(3));
      final double trois = tester
          .getSize(find.byKey(AnnoncesDeClasse.cleSection))
          .height;
      expect(piedDeListe, findsNothing, reason: 'tout tient');

      await tester.pumpWidget(const SizedBox.shrink());
      final FauxAnnonces port = _huit(8);
      await _monter(tester, port: port);
      expect(_montrees(tester), <String>['an1', 'an2', 'an3']);
      expect(
        tester.widget<SectionHeader>(find.byType(SectionHeader)).compteur,
        8,
      );
      expect(trancheMontree(tester), '1-3 sur 8');
      expect(
        tester.getSize(find.byKey(AnnoncesDeClasse.cleSection)).height - trois,
        lessThan(100),
        reason: 'le pied seulement',
      );

      await _tourner(tester);
      expect(_montrees(tester), <String>['an4', 'an5', 'an6']);
      await _tourner(tester);
      expect(_montrees(tester), <String>['an7', 'an8']);
      expect(trancheMontree(tester), '7-8 sur 8');
      expect(pageSuivante, findsNothing);
      expect(port.curseurs, <String?>[null, '3', '6']);
    });

    testWidgets('lue sur la deuxieme page : on y reste, et l annonce est lue', (
      WidgetTester tester,
    ) async {
      final FauxAnnonces port = _huit(8);
      await _monter(tester, port: port);
      await _tourner(tester);
      expect(find.byType(BadgeNonLu), findsNWidgets(3));
      final Finder marquer = find.byKey(CarteAnnonceClasse.cleMarquerLue).first;
      await tester.ensureVisible(marquer);
      await tester.tap(marquer);
      await stabiliser(tester);
      expect(port.lues, <String>['an4']);
      expect(_montrees(tester), <String>['an4', 'an5', 'an6']);
      expect(trancheMontree(tester), '4-6 sur 8');
      expect(find.byType(BadgeNonLu), findsNWidgets(2));
      expect(port.curseurs.skip(2).toSet(), <String?>{
        null,
        '3',
      }, reason: 'le serveur a la lecture : tout ce qui est montre se relit');
    });

    testWidgets('une autre classe repart de ses premieres annonces', (
      WidgetTester tester,
    ) async {
      final FauxAnnonces port = _huit(8)
        ..parClasse['c2'] = <AnnonceClasse>[
          for (int n = 1; n <= 5; n++)
            annonceDeTest(id: 'autre$n', classeId: 'c2'),
        ];
      final ValueNotifier<String> classe = ValueNotifier<String>(_classe);
      addTearDown(classe.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[portAnnoncesProvider.overrideWithValue(port)],
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: ValueListenableBuilder<String>(
                    valueListenable: classe,
                    builder: (BuildContext _, String id, Widget? _) =>
                        AnnoncesDeClasse(classeId: id),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await stabiliser(tester);
      // Les deux classes deja lues : la seconde s'affiche sans attendre.
      for (final String id in <String>['c2', _classe]) {
        classe.value = id;
        await stabiliser(tester);
      }
      await _tourner(tester);
      expect(trancheMontree(tester), '4-6 sur 8');
      classe.value = 'c2';
      await stabiliser(tester);
      expect(_montrees(tester), <String>['autre1', 'autre2', 'autre3']);
      expect(trancheMontree(tester), '1-3 sur 5');
    });

    testWidgets('echec : la section dit l echec, « Reessayer » relit', (
      WidgetTester tester,
    ) async {
      final FauxAnnonces port = FauxAnnonces(erreur: Exception('refus'));
      await _monter(tester, port: port);
      expect(find.text(t.com.annonces.section), findsOneWidget);
      expect(
        find.text(t.com.socle.composants.etats.erreurTitre),
        findsOneWidget,
      );
      final int avant = port.lectures;
      port
        ..erreur = null
        ..parClasse = <String, List<AnnonceClasse>>{
          _classe: <AnnonceClasse>[annonceDeTest()],
        };
      await tester.tap(find.text(t.com.socle.composants.etats.reessayer));
      await stabiliser(tester);
      expect(port.lectures, greaterThan(avant));
      expect(find.byType(CarteAnnonceClasse), findsOneWidget);
    });

    testWidgets('une relecture qui echoue garde les annonces deja lues', (
      WidgetTester tester,
    ) async {
      final FauxAnnonces port = _huit(8);
      await _monter(tester, port: port);
      port.erreur = Exception('refus');
      ProviderScope.containerOf(tester.element(find.byType(AnnoncesDeClasse)))
          .invalidate(annoncesDeClasseProvider);
      await stabiliser(tester);
      expect(_montrees(tester), <String>['an1', 'an2', 'an3']);
      expect(trancheMontree(tester), '1-3 sur 8');
      expect(find.text(t.com.socle.composants.etats.erreurTitre), findsNothing);
    });

    testWidgets('« Marquer comme lue » enregistre, puis la carte est relue '
        'lue', (WidgetTester tester) async {
      final FauxAnnonces port = FauxAnnonces(
        parClasse: <String, List<AnnonceClasse>>{
          _classe: <AnnonceClasse>[annonceDeTest()],
        },
      );
      await _monter(tester, port: port);
      expect(find.text(t.com.socle.composants.badge.aLire), findsOneWidget);
      await tester.tap(find.byKey(CarteAnnonceClasse.cleMarquerLue));
      await stabiliser(tester);
      expect(port.lues, <String>['an1']);
      expect(find.byKey(CarteAnnonceClasse.cleMarquerLue), findsNothing);
      expect(find.text(t.com.socle.composants.badge.aLire), findsNothing);
    });

    testWidgets('FLUIDITE-2 : lue D AVANCE, avant la reponse du serveur', (
      WidgetTester tester,
    ) async {
      final _LectureTenue port = _LectureTenue();
      await _monter(tester, port: port);
      expect(find.text(t.com.socle.composants.badge.aLire), findsOneWidget);
      await tester.tap(find.byKey(CarteAnnonceClasse.cleMarquerLue));
      await tester.pump();
      // Le serveur n'a pas repondu : l'annonce se lit deja lue.
      expect(port.lues, isEmpty);
      expect(find.text(t.com.socle.composants.badge.aLire), findsNothing);
      expect(find.byKey(CarteAnnonceClasse.cleMarquerLue), findsNothing);
      port.reponse.complete();
      await stabiliser(tester);
      expect(port.lues, <String>['an1']);
      expect(find.text(t.com.socle.composants.badge.aLire), findsNothing);
    });

    testWidgets('FLUIDITE-2 : refus apres l affichage d avance, l annonce '
        'redevient a lire et le dit', (WidgetTester tester) async {
      final _LectureTenue port = _LectureTenue()..echecLecture = true;
      await _monter(tester, port: port);
      await tester.tap(find.byKey(CarteAnnonceClasse.cleMarquerLue));
      await tester.pump();
      expect(find.text(t.com.socle.composants.badge.aLire), findsNothing);
      port.reponse.complete();
      await stabiliser(tester);
      expect(find.text(t.com.socle.composants.badge.aLire), findsOneWidget);
      expect(find.byKey(CarteAnnonceClasse.cleMarquerLue), findsOneWidget);
      expect(find.text(t.notifications.lectureNonConfirmee), findsOneWidget);
    });

    testWidgets('lecture non confirmee : l annonce reste non lue, et le dit', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        port: FauxAnnonces(
          echecLecture: true,
          parClasse: <String, List<AnnonceClasse>>{
            _classe: <AnnonceClasse>[annonceDeTest()],
          },
        ),
      );
      await tester.tap(find.byKey(CarteAnnonceClasse.cleMarquerLue));
      await stabiliser(tester);
      expect(find.text(t.notifications.lectureNonConfirmee), findsOneWidget);
      expect(find.byKey(CarteAnnonceClasse.cleMarquerLue), findsOneWidget);
    });

    testWidgets('LOT 4 : sous la couche des avis, la lecture non confirmee '
        'est un echec (icone d echec, jamais une coche)', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        avis: true,
        port: FauxAnnonces(
          echecLecture: true,
          parClasse: <String, List<AnnonceClasse>>{
            _classe: <AnnonceClasse>[annonceDeTest()],
          },
        ),
      );
      await tester.tap(find.byKey(CarteAnnonceClasse.cleMarquerLue));
      await stabiliser(tester);
      attendreAvisEchec(tester, t.notifications.lectureNonConfirmee);
    });

    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1440, 900),
    ]) {
      testWidgets('${taille.width.toInt()} : « Lire l annonce en entier » '
          'ouvre le detail en surface contextuelle et enregistre la lecture', (
        WidgetTester tester,
      ) async {
        final FauxAnnonces port = FauxAnnonces(
          parClasse: <String, List<AnnonceClasse>>{
            _classe: <AnnonceClasse>[annonceDeTest()],
          },
        );
        await _monter(tester, port: port, taille: taille);
        await tester.tap(find.byKey(CarteAnnonceClasse.cleLire));
        await stabiliser(tester);
        expect(port.lues, <String>['an1']);
        // La feuille (ou le dialogue sur ordinateur) porte le texte entier.
        final Finder detail = find.byWidgetPredicate(
          (Widget w) => w is CarteAnnonceClasse && w.complete,
        );
        expect(detail, findsOneWidget);
        expect(
          find.descendant(of: detail, matching: find.text(texteLong)),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Text>(
                find.descendant(of: detail, matching: find.text(texteLong)),
              )
              .maxLines,
          isNull,
        );
        expect(
          find.descendant(of: detail, matching: find.byType(BadgeNonLu)),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Dans les vraies pages hotes', () {
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1440, 1000),
    ]) {
      testWidgets('${taille.width.toInt()} : Espace Classe du tuteur, '
          'l annonce en tete de la page', (WidgetTester tester) async {
        await monterTuteurAnnonces(
          tester,
          depart: Routes.classePour(classeA, eleveId: eleveA1),
          taille: taille,
          // R-16 : seance lointaine, l'annonce garde la tete.
          seances: <SeanceFamille>[
            seanceSalleOuverte(avant: const Duration(days: 2)),
          ],
          autres: <Override>[
            portAnnoncesProvider.overrideWithValue(
              FauxAnnonces(
                parClasse: <String, List<AnnonceClasse>>{
                  classeA: <AnnonceClasse>[annonceDeTest(classeId: classeA)],
                },
              ),
            ),
          ],
        );
        expect(find.byType(ClasseTuteurPage), findsOneWidget);
        final Finder carte = find.byKey(const ValueKey<String>('annonce-an1'));
        expect(carte, findsOneWidget);
        expect(find.text(t.com.annonces.section), findsOneWidget);
        expect(find.byKey(CarteAnnonceClasse.cleOuvrirClasse), findsNothing);
        // En tete : avant la carte de seance de la Classe.
        expect(
          tester.getTopLeft(carte).dy,
          lessThan(tester.getTopLeft(find.byType(CarteSeanceClasse)).dy),
        );
        verifierUnSeulBoutonPlein(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('${taille.width.toInt()} : R-16, salle ouverte, la seance '
          'passe avant l annonce', (WidgetTester tester) async {
        await monterTuteurAnnonces(
          tester,
          depart: Routes.classePour(classeA, eleveId: eleveA1),
          taille: taille,
          seances: <SeanceFamille>[seanceSalleOuverte()],
          autres: <Override>[
            portAnnoncesProvider.overrideWithValue(
              FauxAnnonces(
                parClasse: <String, List<AnnonceClasse>>{
                  classeA: <AnnonceClasse>[annonceDeTest(classeId: classeA)],
                },
              ),
            ),
          ],
        );
        final Finder carte = find.byKey(const ValueKey<String>('annonce-an1'));
        expect(carte, findsOneWidget);
        expect(
          tester.getTopLeft(carte).dy,
          greaterThan(tester.getTopLeft(find.byType(CarteSeanceClasse)).dy),
        );
        verifierUnSeulBoutonPlein(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Espace Classe du tuteur en production : la page est '
        'inchangee, aucune section d annonces', (WidgetTester tester) async {
      await monterTuteurAnnonces(
        tester,
        depart: Routes.classePour(classeA, eleveId: eleveA1),
      );
      expect(find.byType(ClasseTuteurPage), findsOneWidget);
      expect(find.byType(AnnoncesDeClasse), findsOneWidget);
      expect(find.byKey(AnnoncesDeClasse.cleSection), findsNothing);
    });
  });

  // Captures R3 (donnees de test ; jamais sans CAPTURE_DIR) : l'annonce lue
  // d'avance, puis redevenue « a lire » apres un refus. Francais et arabe,
  // 390 et 1440.
  group('Captures FLUIDITE-2 (annonces)', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final bool arabe in <bool>[false, true]) {
      for (final Size taille in <Size>[
        const Size(390, 844),
        const Size(1440, 900),
      ]) {
        for (final bool refus in <bool>[false, true]) {
          final String nom =
              'annonce_${refus ? 'refus' : 'avant_reponse'}_'
              '${arabe ? 'ar' : 'fr'}_'
              '${taille.width.toInt()}x${taille.height.toInt()}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(
              () =>
                  LocaleSettings.setLocale(arabe ? AppLocale.ar : AppLocale.fr),
            );
            addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
            final _LectureTenue port = _LectureTenue()..echecLecture = refus;
            await _monter(tester, port: port, taille: taille);
            await tester.tap(find.byKey(CarteAnnonceClasse.cleMarquerLue));
            await tester.pump();
            if (refus) {
              port.reponse.complete();
              await stabiliser(tester);
            }
            debugPrint('PNG ${await capturerVue(tester, nom)}');
            if (!refus) {
              port.reponse.complete();
              await stabiliser(tester);
            }
          });
        }
      }
    }
  });
}
