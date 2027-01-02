// TABLETTE-ORDINATEUR, lot 1 (directeur, 24/12/2026 : « pour chaque appareil,
// les elements doivent etre dessines pour cet appareil, pas adaptes » ;
// 21/11/2026 : « sur ordinateur, jamais une carte ou une colonne de telephone
// etiree sur toute la largeur »).
//
// Les accueils et « Classes », montes dans leur vraie coquille (la navigation
// prend sa place), avec les vraies polices, aux quatre largeurs de l'ordre et au
// telephone, qui ne change pas. Le temps restant de la salle :
// `dynamique_chrono_salle_test.dart`.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref, WidgetRef;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/accessibilite/port_accueil_accessibilite.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/theme/app_gabarit.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/bento_tile.dart';
import 'package:rewayah_academy/core/widgets/brand_logo.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_classe_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/ligne_bibliotheque_classe.dart';
import 'package:rewayah_academy/features/accueil_famille/liste_preparation.dart';
import 'package:rewayah_academy/features/enseignant_classes/mes_classes_page.dart';
import 'package:rewayah_academy/features/semaine/lien_semaine.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/emplacements_groupe.dart';

import '../capture/outil_capture.dart'
    show chargerPolicesDuDepot, fixerVueCapture, hoteCapture;
import '../fixtures/tuteur/faux_classes_foyer.dart';
import '../fixtures/tuteur/faux_seances_famille.dart';
import '../router/support_routeur.dart';
import '../support/aucun_mot_coupe.dart';
import '../support/demo/accessibilite_demo.dart';
import '../support/demo/classe_demo.dart' show EtatDemoClasse;
import '../support/demo/demo_adulte_page.dart';
import '../support/demo/demo_enseignant_page.dart';
import '../support/demo/enseignant_demo.dart' show EcranDemoEnseignant;
import '../support/ecrans_larges.dart';
import '../support/ecrans_roles.dart' show monterEcranRouteur;
import '../support/harnais.dart' show FausseSourceSession;
import '../support/mois_de_cours.dart';
import 'historique/support_historique.dart'
    show libellePartielle23, monterHistorique, seancesFoyerA;

/// Les largeurs de l'ordre, sans le telephone.
const List<Size> _larges = <Size>[
  tabletteDebout,
  tabletteCouchee,
  ordinateur,
  grandOrdinateur,
];

/// Un seul paragraphe, sur une seule ligne.
void _surUneLigne(WidgetTester tester, Finder texte) {
  final Text rendu = tester.widget<Text>(texte);
  final TextPainter mesure = TextPainter(
    text: TextSpan(
      text: rendu.data,
      style: DefaultTextStyle.of(tester.element(texte)).style
          .merge(rendu.style),
    ),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(tester.element(texte)),
  )..layout();
  expect(
    tester.getSize(texte).height,
    lessThan(mesure.height * 1.5),
    reason: '« ${rendu.data} » passe a la ligne',
  );
  mesure.dispose();
}

/// L'accueil de l'eleve, presentation standard ; [seances] nul : la lecture ne
/// finit pas.
Future<void> _accueilEleve(
  WidgetTester tester,
  Size taille, {
  List<Seance>? seances = const <Seance>[],
  TextDirection? sens,
  double echelle = 1,
}) async {
  final SessionState session = sessionActive(AppRole.student);
  await monterRouteur(
    tester,
    Routes.eleve,
    source: FausseSourceSession(session),
    taille: taille,
    planFil: planFilPour(session),
    direction: sens,
    echelle: echelle,
    surcharges: <Override>[
      seancesProvider.overrideWith(
        (Ref _) => seances == null
            ? Completer<List<Seance>>().future
            : Future<List<Seance>>.value(seances),
      ),
    ],
  );
}

Future<void> _famille(WidgetTester tester, String adresse, Size taille) async {
  await monterHistorique(
    tester,
    depart: adresse,
    taille: taille,
    plan: planFilPour(sessionActive(AppRole.guardian)),
    autres: <Override>[
      portSeancesFamilleProvider.overrideWithValue(
        FauxSeancesFamille(
          seances: <SeanceFamille>[
            seanceFictive(
              seanceId: 's1',
              debutUtc: instantServeurFige.add(const Duration(hours: 3)),
              heureFoyer: heureRendue('Europe/Paris', 'Paris', '19:00'),
            ),
          ],
        ),
      ),
      portClassesFoyerProvider.overrideWithValue(
        FauxClassesFoyer(
          classes: <ClasseFoyer>[
            ClasseFoyer(eleveId: 'foyer-a-eleve-1', classe: classeFictive()),
          ],
        ),
      ),
    ],
  );
}

Future<void> _accueilAdulte(
  WidgetTester tester,
  Size taille, {
  double echelle = 1,
  EcranDemoAdulte ecran = EcranDemoAdulte.accueil,
}) async {
  fixerVueCapture(tester, taille, 1);
  await monterEcranRouteur(
    tester,
    routeur: (WidgetRef _) => GoRouter(
      initialLocation: adresseDemoAdulte(
        ecran,
        seance: EtatDemoClasse.fenetreOuverte,
      ),
      routes: routesDemoAdulte('dev'),
    ),
    mode: ThemeMode.light,
    echelle: echelle,
  );
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('les Classes de l enseignant', () {
    Future<void> monter(WidgetTester tester, Size taille) async {
      fixerVueCapture(tester, taille, 1);
      await tester.pumpWidget(
        hoteCapture(
          const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes),
        ),
      );
      await stabiliser(tester);
    }

    // La carte entiere de chaque Classe, pas son titre.
    List<Rect> cartes(WidgetTester tester) => <Rect>[
      for (final String nom in const <String>[
        'An-Nour',
        'Al-Badr',
        'Al-Ikhlas',
      ])
        tester.getRect(
          find
              .ancestor(
                of: find.textContaining(nom).first,
                matching: find.byType(AppCard),
              )
              .first,
        ),
    ];

    testWidgets('$telephone : une par rangee', (WidgetTester tester) async {
      await monter(tester, telephone);
      expect(cartesParRangee(cartes(tester)), 1);
    });

    // Revue de la PR 1113 : le nombre de colonnes sautait (768 : 2, 1024 : 1,
    // 1120 : 2, 1200 a 1279 : 1, 1280 : 2, juste au minimum).
    for (final double largeur in <double>[
      768,
      1024,
      1120,
      1200,
      1279,
      1280,
      1440,
    ]) {
      testWidgets('${largeur.toInt()} : deux par rangee, avec de la marge', (
        WidgetTester tester,
      ) async {
        await monter(tester, Size(largeur, 900));
        final List<Rect> places = cartes(tester);
        expect(cartesParRangee(places), 2);
        verifierMemeLargeur(places);
        // Ce que la grille recoit, moins ce qu'il lui faut pour deux.
        final Finder commun = find.byKey(
          const ValueKey<String>('classes-commun'),
        );
        final bool aCote = commun.evaluate().isNotEmpty;
        final double minimum = aCote
            ? MesClassesPage.largeurMinACote
            : AppGabarit.largeurMinCarte;
        expect(
          places[1].right - places[0].left - (2 * minimum + AppSpacing.lg),
          greaterThanOrEqualTo(AppSpacing.sm),
        );
        if (aCote) {
          expect(
            tester.getSize(commun).width,
            greaterThanOrEqualTo(MesClassesPage.largeurCommunMin),
          );
          // « Commun » reste a cote des Classes, jamais dessus.
          expect(tester.getRect(commun).left, greaterThan(places[1].right));
        }
        verifierEcranSansMotCoupe(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('de 744 a 1700 points, deux par rangee a toutes les largeurs', (
      WidgetTester tester,
    ) async {
      await monter(tester, const Size(744, 900));
      for (double largeur = 744; largeur <= 1700; largeur += 12) {
        tester.view.physicalSize = Size(largeur, 900);
        await tester.pump();
        expect(cartesParRangee(cartes(tester)), 2, reason: '$largeur');
      }
      expect(tester.takeException(), isNull);
    });

    for (final AppLocale langue in <AppLocale>[AppLocale.en, AppLocale.ar]) {
      testWidgets(
        '${langue.languageCode}, 1200, les cartes les plus etroites : '
        'aucun mot coupe',
        (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await monter(tester, const Size(1200, 800));
          expect(cartesParRangee(cartes(tester)), 2);
          verifierEcranSansMotCoupe(tester);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('l accueil de l eleve', () {
    for (final Size taille in _larges) {
      testWidgets(
        '$taille : ses deux cartes se partagent la rangee, au lieu de '
        's etirer sur la page',
        (WidgetTester tester) async {
          await _accueilEleve(tester, taille);
          final List<Rect> cartes = <Rect>[
            for (int i = 0; i < 2; i++)
              tester.getRect(find.byType(BentoTile).at(i)),
          ];
          expect(find.byType(BentoTile), findsNWidgets(2));
          expect(cartesParRangee(cartes), 2);
          verifierMemeLargeur(cartes);
          expect(cartes.first.height, cartes.last.height);
          expect(cartes.last.left - cartes.first.right, AppSpacing.lg);
          // Le prochain cours d'abord, le Coran ensuite.
          expect(cartes.first.right, lessThan(cartes.last.left));
          verifierEcranSansMotCoupe(tester);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('$telephone : l une sous l autre, sur toute la largeur', (
      WidgetTester tester,
    ) async {
      await _accueilEleve(tester, telephone);
      final Rect cours = tester.getRect(find.byType(BentoTile).first);
      final Rect coran = tester.getRect(find.byType(BentoTile).last);
      expect(cours.width, telephone.width - 2 * AppSpacing.lg);
      expect(coran.width, cours.width);
      expect(coran.top - cours.bottom, AppSpacing.xl);
    });

    testWidgets('l attente a la forme du contenu', (WidgetTester tester) async {
      await _accueilEleve(tester, tabletteDebout, seances: null);
      final Finder squelette = find.byType(Skeleton);
      final double hauteur = tester.widget<Skeleton>(squelette).hauteur;
      final Finder blocs = find.descendant(
        of: squelette,
        matching: find.byWidgetPredicate(
          // Un bloc, pas la bande de lumiere qui le traverse.
          (Widget w) =>
              w is SizedBox && w.height == hauteur && w.child is Stack,
        ),
      );
      final List<Rect> places = <Rect>[
        for (int i = 0; i < blocs.evaluate().length; i++)
          tester.getRect(blocs.at(i)),
      ];
      expect(places, hasLength(2));
      expect(cartesParRangee(places), 2);
    });

    testWidgets('en arabe, le prochain cours reste au debut : a droite', (
      WidgetTester tester,
    ) async {
      await _accueilEleve(tester, tabletteCouchee, sens: TextDirection.rtl);
      final Rect cours = tester.getRect(find.byType(BentoTile).first);
      final Rect coran = tester.getRect(find.byType(BentoTile).last);
      expect(cours.left, greaterThan(coran.right));
    });

    for (final Size taille in _larges) {
      testWidgets('$taille, texte x2 : aucun mot coupe, rien ne deborde', (
        WidgetTester tester,
      ) async {
        await _accueilEleve(tester, taille, echelle: 2);
        verifierAucunMotCoupe(tester, find.byType(BentoTile));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('l accueil de la famille', () {
    // Revue de la PR 1113 : a 1024 la fleche de « Voir tout » disparaissait,
    // alors qu'elle est la au telephone et a 1280. Rien ne disparait a une
    // seule largeur.
    Finder fleche() => find.descendant(
      of: find.descendant(
        of: find.byWidgetPredicate(
          (Widget w) =>
              w is EnteteSection &&
              w.titre == t.tuteur.accueil.avantProchainCours,
        ),
        matching: find.byType(LienFleche),
      ),
      matching: find.byType(Icon),
    );

    for (final AppLocale langue in AppLocale.values) {
      testWidgets(
        '${langue.languageCode}, de 390 a 1440 points : « Voir tout » '
        'garde sa fleche',
        (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _famille(tester, Routes.tuteurAccueil, telephone);
          for (final double largeur in <double>[
            390,
            for (double l = 600; l <= 1440; l += 12) l,
          ]) {
            tester.view.physicalSize =
                Size(largeur, 1400) * tester.view.devicePixelRatio;
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
            expect(fleche(), findsOneWidget, reason: '$largeur');
          }
          expect(tester.takeException(), isNull);
        },
      );
    }

    for (final Size taille in <Size>[
      tabletteDebout,
      ordinateur,
      grandOrdinateur,
    ]) {
      testWidgets('$taille : le titre garde sa taille des grands ecrans', (
        WidgetTester tester,
      ) async {
        await _famille(tester, Routes.tuteurAccueil, taille);
        final Finder titre = find.text(t.tuteur.accueil.avantProchainCours);
        expect(
          tester.widget<Text>(titre).style?.fontSize,
          Theme.of(tester.element(titre)).textTheme.titleMedium?.fontSize,
        );
      });
    }

    for (final Size taille in _larges) {
      testWidgets('$taille : titre et lien sur une ligne, le lien au bord de '
          'sa carte', (WidgetTester tester) async {
        await _famille(tester, Routes.tuteurAccueil, taille);
        final Finder section = find.byWidgetPredicate(
          (Widget w) =>
              w is EnteteSection &&
              w.titre == t.tuteur.accueil.avantProchainCours,
        );
        final Finder titre = find.descendant(
          of: section,
          matching: find.text(t.tuteur.accueil.avantProchainCours),
        );
        final Finder lien = find.descendant(
          of: section,
          matching: find.text(t.tuteur.accueil.voirTout),
        );
        _surUneLigne(tester, titre);
        expect(
          tester.getCenter(lien).dy,
          closeTo(tester.getCenter(titre).dy, 2),
        );
        expect(
          tester
              .getRect(
                find.ancestor(of: lien, matching: find.byType(Row)).first,
              )
              .right,
          closeTo(tester.getRect(section).right, 0.5),
        );
        verifierAucunMotCoupe(tester, section);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$taille : la semaine a 12 points sous la carte de la '
          'classe, la Bibliotheque a 16 points sous la semaine', (
        WidgetTester tester,
      ) async {
        await _famille(tester, Routes.tuteurAccueil, taille);
        final Rect classe = tester.getRect(
          find
              .descendant(
                of: find.byType(CarteClasseSeance),
                matching: find.byType(AppCard),
              )
              .first,
        );
        final Rect bibliotheque = tester.getRect(
          find.descendant(
            of: find.byType(LigneBibliothequeClasse),
            matching: find.byType(GroupeReglages),
          ),
        );
        final Rect semaine = tester.getRect(find.byType(LienSemaine));
        expect(semaine.top - classe.bottom, closeTo(AppSpacing.md, 0.5));
        expect(bibliotheque.top - semaine.bottom, closeTo(AppSpacing.lg, 0.5));
      });
    }

    for (final (Size taille, double echelle) in <(Size, double)>[
      for (final Size l in _larges) ...<(Size, double)>[(l, 1.3), (l, 2)],
    ]) {
      testWidgets('$taille, texte x$echelle : le titre et son lien ne coupent '
          'aucun mot', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = echelle;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _famille(tester, Routes.tuteurAccueil, taille);
        final Finder sections = find.byType(EnteteSection);
        expect(sections, findsWidgets);
        verifierAucunMotCoupe(tester, sections);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('Suivi, $tabletteDebout : « Presence partielle » et sa duree '
      'tiennent sur une ligne', (WidgetTester tester) async {
    await _famille(tester, Routes.tuteurSuivi, tabletteDebout);
    await ouvrirCours(
      tester,
      seancesFoyerA.firstWhere((Seance s) => s.id == 's-coupure'),
    );
    _surUneLigne(tester, find.text(libellePartielle23));
    expect(tester.takeException(), isNull);
  });

  group('l accueil de l eleve adulte', () {
    for (final Size taille in _larges) {
      testWidgets('$taille : « Ressources de la classe » sur une ligne, « Voir '
          'tout » au bord de la carte', (WidgetTester tester) async {
        await _accueilAdulte(tester, taille);
        final Finder bloc = find.byType(BlocBibliotheque);
        final Finder titre = find.descendant(
          of: bloc,
          matching: find.text(t.adulte.accueil.ressources),
        );
        final Finder lien = find.descendant(
          of: bloc,
          matching: find.text(LibellesGroupe.bibliothequeVoirTout),
        );
        _surUneLigne(tester, titre);
        expect(
          tester.getCenter(lien).dy,
          closeTo(tester.getCenter(titre).dy, 2),
        );
        expect(
          tester.getRect(lien).right,
          closeTo(tester.getRect(bloc).right, 0.5),
        );
        expect(tester.takeException(), isNull);
      });

      // L'accueil montre depuis le 24/12/2026 la carte « Le rendez-vous », sans
      // ligne « Duree » : la carte de la seance vit sur la page de la classe.
      testWidgets('$taille : la duree a la hauteur de sa valeur', (
        WidgetTester tester,
      ) async {
        await _accueilAdulte(tester, taille, ecran: EcranDemoAdulte.maClasse);
        expect(
          tester.getCenter(find.text(LibellesGroupe.dureeLibelle)).dy,
          closeTo(
            tester
                .getCenter(
                  find.text(
                    LibellesGroupe.dureeSeule(const Duration(minutes: 45)),
                  ),
                )
                .dy,
            1,
          ),
        );
      });
    }
  });

  group('l accueil guide', () {
    for (final Size taille in _larges) {
      testWidgets(
        '$taille : le logo est au milieu de sa cible, a la hauteur ou '
        'sur l axe du bouton du panneau',
        (WidgetTester tester) async {
          await monterRouteur(
            tester,
            Routes.eleve,
            source: FausseSourceSession(
              sessionActive(AppRole.student, mode: InterfaceMode.enfant),
            ),
            taille: taille,
            interface: InterfaceMode.enfant,
            surcharges: <Override>[
              portAccueilAccessibiliteProvider.overrideWithValue(
                const PortAccueilAccessibiliteDemo(
                  eleve: EleveDemoAccessibilite.mariam,
                ),
              ),
            ],
          );
          final Rect cible = tester.getRect(find.byType(BrandLogo).first);
          final Rect dessin = tester.getRect(find.byType(LogoPeint).first);
          expect(dessin.center.dx, closeTo(cible.center.dx, 0.5));
          expect(dessin.center.dy, closeTo(cible.center.dy, 0.5));
        },
      );
    }
  });
}
