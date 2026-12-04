// FLUIDITE-1 (03-04/12/2026) : le plafond du lancer d'une page
// (`PhysiqueLancerPlafonne`, 4000 px/s), pose autour de toute `PageShell`
// par un `ScrollConfiguration` (`AppDefilement.plafonner`), arbitrages du
// pilote du 04/12/2026. Chaque groupe a sa contre-epreuve (le test sait
// voir l'ecart).
//
// (a) Au-dela du plafond, un lancer ne va pas plus loin : 8000 parcourt la
//     meme distance que 4000 (2217 points). Contre-epreuve : sans plafond
//     (main), 8000 va bien plus loin (7246). Sur une page de 2 ecrans, les
//     deux atteignent encore la fin.
// (b) Sous le plafond, rien ne change : 1500 parcourt 453 points, comme sur
//     main. Contre-epreuve : un plafond plus bas (1000) se voit.
// (c) Tirer pour actualiser : meme distance de tirage, page immobile sous le
//     disque, aucune relecture sur une pichenette. Contre-epreuve : un bord
//     qui rebondit fait glisser la page sous le disque.
// (d) Ordinateur : aucun plafond, la molette deplace la page comme sur main.
//     Contre-epreuve : sur Android, le plafond est bien lu (4000).
// (e) Une page qui porte son propre defilement (`defilante: false`, une
//     `DataCollection`) : 8000 = 4000 avec le plafond ; contre-epreuve :
//     sans plafond (plateforme non tactile, physique de main), plus long.
// (f) Le second plafond (au lancement de la simulation) : sur iOS, une
//     vitesse de 8000 qui arrive a la simulation (elan d'un lancer au
//     suivant) est ramenee a 4000. Contre-epreuve : sans lui, 8000 va plus
//     loin.
// (g) Une reconstruction de la page pendant un lancer (clavier, setState)
//     garde la meme position et la meme distance : le comportement plafonne
//     est stable. Sans cela (tete 98e5096a), ce test est rouge.
// Et : `PageShell` pose le plafond sur Android et iOS, mouvement reduit
// compris, en gardant le bord de la plateforme ; la place est retrouvee au
// retour.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/relecture_page.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_defilement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/data_collection.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

const Size _telephone = Size(412, 915);

/// Les distances ecrites dans `docs/current/FLUIDITE-1-SUIVI.md`, en points,
/// pour un petit geste de 60 points : 4000 px/s (et tout lancer plus rapide
/// avec le plafond), 8000 px/s sans plafond, 1500 px/s.
const double _avecPlafond = 2217;
const double _sansPlafond8000 = 7246;
const double _a1500 = 453;

void _vue(WidgetTester tester, [Size taille = _telephone]) {
  tester.view
    ..physicalSize = taille
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Android, pose et retire par `flutter_test` lui-meme (la plateforme est
/// remise a la fin de chaque test, meme en echec).
final TargetPlatformVariant _android = TargetPlatformVariant.only(
  TargetPlatform.android,
);

/// Les types de la chaine de physique, de la plus haute a la plus basse.
List<Type> _chaine(ScrollPhysics? p) => <Type>[
  for (; p != null; p = p.parent) p.runtimeType,
];

/// Un plafond plus bas que celui de l'application : la contre-epreuve (b).
class _PlafondBas extends ClampingScrollPhysics {
  const _PlafondBas({super.parent});

  @override
  _PlafondBas applyTo(ScrollPhysics? ancestor) =>
      _PlafondBas(parent: buildParent(ancestor));

  @override
  double get maxFlingVelocity => 1000;
}

/// Un bord qui rebondit, donne par le `ScrollBehavior` : la contre-epreuve
/// (c).
class _Rebond extends MaterialScrollBehavior {
  const _Rebond();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics();
}

/// La distance parcourue par un petit geste (60 points) lache a [vitesse],
/// sur un contenu de [ecrans] hauteurs d'ecran, avec [physique] posee sur le
/// defileur (null : celle de la plateforme, celle de main).
Future<({double distance, double fin})> _lancer(
  WidgetTester tester,
  ScrollPhysics? physique, {
  required double vitesse,
  double ecrans = 20,
}) async {
  final ScrollController defileur = ScrollController();
  addTearDown(defileur.dispose);
  // Un arbre neuf : sinon le `Scrollable` garde la position du lancer
  // precedent.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      home: Scaffold(
        body: SingleChildScrollView(
          controller: defileur,
          physics: physique,
          child: SizedBox(
            key: const ValueKey<String>('contenu'),
            height: _telephone.height * ecrans,
            width: double.infinity,
          ),
        ),
      ),
    ),
  );
  await tester.flingFrom(const Offset(206, 600), const Offset(0, -60), vitesse);
  await tester.pumpAndSettle();
  return (distance: defileur.offset, fin: defileur.position.maxScrollExtent);
}

/// La physique du defileur principal d'une `PageShell` montee sous
/// [mouvementReduit] ; [relire] la rend tirable ; [comportement] remplace
/// le `ScrollBehavior` de l'application.
Future<ScrollPhysics> _physiquePage(
  WidgetTester tester, {
  bool mouvementReduit = false,
  Future<void> Function()? relire,
  ScrollBehavior? comportement,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  const Widget page = PageShell(
    titre: 'Accueil',
    child: SizedBox(height: 2000, child: Text('contenu')),
  );
  await tester.pumpWidget(
    ProviderScope(
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          scrollBehavior: comportement,
          builder: (BuildContext context, Widget? enfant) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: mouvementReduit),
            child: enfant!,
          ),
          home: relire == null
              ? page
              : RelecturePage(
                  relire: relire,
                  relireAuRetour: () {},
                  child: page,
                ),
        ),
      ),
    ),
  );
  await tester.pump();
  return Scrollable.of(tester.element(find.text('contenu'))).position.physics;
}

void main() {
  group('(a) au-dela du plafond, un lancer ne va pas plus loin', () {
    testWidgets('8000 px/s parcourt la meme distance que 4000 px/s', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      const ScrollPhysics plafond = PhysiqueLancerPlafonne();
      final double a4000 = (await _lancer(
        tester,
        plafond,
        vitesse: 4000,
      )).distance;
      final double a8000 = (await _lancer(
        tester,
        plafond,
        vitesse: 8000,
      )).distance;
      debugPrint('FLUIDITE-1 plafond : 4000 -> $a4000, 8000 -> $a8000');
      expect(a8000, closeTo(a4000, 1));
      // La distance ecrite dans FLUIDITE-1-SUIVI.md (a 2 % pres) : une
      // montee de Flutter qui la change rend ce test rouge.
      expect(a4000, closeTo(_avecPlafond, _avecPlafond * 0.02));
    }, variant: _android);

    testWidgets('contre-epreuve : sans plafond (main), 8000 va bien plus '
        'loin que 4000', (WidgetTester tester) async {
      _vue(tester);
      final double a4000 = (await _lancer(
        tester,
        null,
        vitesse: 4000,
      )).distance;
      final double a8000 = (await _lancer(
        tester,
        null,
        vitesse: 8000,
      )).distance;
      debugPrint('FLUIDITE-1 main : 4000 -> $a4000, 8000 -> $a8000');
      expect(a8000, greaterThan(a4000 + 1000));
      expect(a8000, closeTo(_sansPlafond8000, _sansPlafond8000 * 0.02));
      expect(a4000, closeTo(_avecPlafond, _avecPlafond * 0.02));
    }, variant: _android);

    testWidgets('page de 2 ecrans : avec le plafond, 8000 ne va pas plus '
        'loin que 4000, et les deux atteignent encore la fin', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      const ScrollPhysics plafond = PhysiqueLancerPlafonne();
      final a4000 = await _lancer(tester, plafond, vitesse: 4000, ecrans: 2);
      final a8000 = await _lancer(tester, plafond, vitesse: 8000, ecrans: 2);
      expect(a8000.distance, lessThanOrEqualTo(a4000.distance + 0.5));
      expect(a4000.distance, closeTo(a4000.fin, 0.5));
      expect(a8000.distance, closeTo(a8000.fin, 0.5));
    }, variant: _android);
  });

  group('(b) sous le plafond, rien ne change', () {
    testWidgets('1500 px/s : la meme distance que sur main', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      final double main = (await _lancer(tester, null, vitesse: 1500)).distance;
      final double plafond = (await _lancer(
        tester,
        const PhysiqueLancerPlafonne(),
        vitesse: 1500,
      )).distance;
      debugPrint('FLUIDITE-1 1500 : main $main, plafond $plafond');
      expect(plafond, closeTo(main, 0.5));
      expect(main, closeTo(_a1500, _a1500 * 0.02));
    }, variant: _android);

    testWidgets('contre-epreuve : un plafond a 1000 change la distance a '
        '1500 px/s', (WidgetTester tester) async {
      _vue(tester);
      final double main = (await _lancer(tester, null, vitesse: 1500)).distance;
      final double bas = (await _lancer(
        tester,
        const _PlafondBas(),
        vitesse: 1500,
      )).distance;
      expect(bas, lessThan(main - 50));
    }, variant: _android);
  });

  group('PageShell : le plafond sur les plateformes tactiles', () {
    for (final (TargetPlatform, Type) cas in const <(TargetPlatform, Type)>[
      (TargetPlatform.android, ClampingScrollPhysics),
      (TargetPlatform.iOS, BouncingScrollPhysics),
    ]) {
      testWidgets('${cas.$1.name} : plafond pose, bord de la plateforme '
          'garde', (WidgetTester tester) async {
        _vue(tester);
        final ScrollPhysics p = await _physiquePage(tester);
        expect(_chaine(p), contains(PhysiqueLancerPlafonne));
        expect(_chaine(p), contains(cas.$2));
        expect(p.maxFlingVelocity, PhysiqueLancerPlafonne.plafond);
      }, variant: TargetPlatformVariant.only(cas.$1));
    }

    testWidgets('Android, mouvement reduit : le plafond reste (moins de '
        'mouvement)', (WidgetTester tester) async {
      _vue(tester);
      final ScrollPhysics p = await _physiquePage(
        tester,
        mouvementReduit: true,
      );
      expect(_chaine(p), contains(PhysiqueLancerPlafonne));
      expect(_chaine(p), contains(ClampingScrollPhysics));
    }, variant: _android);

    test('le plafond est une constante nommee : 4000 px/s', () {
      expect(PhysiqueLancerPlafonne.plafond, 4000);
      expect(
        const PhysiqueLancerPlafonne(parent: ClampingScrollPhysics())
            .maxFlingVelocity,
        4000,
      );
    });
  });

  group('(e) page qui porte son propre defilement : DataCollection', () {
    /// Une `PageShell` `defilante: false` dont le corps est une
    /// `DataCollection` de 400 lignes ; un petit geste lache a [vitesse].
    Future<double> lancerDansLaListe(
      WidgetTester tester,
      double vitesse,
    ) async {
      _vue(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        ProviderScope(
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              home: PageShell(
                titre: 'Eleves',
                defilante: false,
                child: DataCollection<int>(
                  colonnes: <ColonneDonnees<int>>[
                    ColonneDonnees<int>(
                      titre: 'Nom',
                      texte: (int i) => 'ligne $i',
                      role: RoleColonne.identifiante,
                    ),
                  ],
                  lignes: List<int>.generate(400, (int i) => i),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final ScrollPosition position = Scrollable.of(
        tester.element(find.text('ligne 0')),
      ).position;
      expect(position.maxScrollExtent, greaterThan(_sansPlafond8000 + 1000));
      await tester.flingFrom(
        const Offset(206, 700),
        const Offset(0, -60),
        vitesse,
      );
      await tester.pumpAndSettle();
      return position.pixels;
    }

    testWidgets('Android : 8000 px/s ne va pas plus loin que 4000 px/s', (
      WidgetTester tester,
    ) async {
      final double a4000 = await lancerDansLaListe(tester, 4000);
      final double a8000 = await lancerDansLaListe(tester, 8000);
      debugPrint('FLUIDITE-1 liste plafond : 4000 -> $a4000, 8000 -> $a8000');
      expect(a8000, closeTo(a4000, 1));
    }, variant: _android);

    testWidgets('contre-epreuve : sans plafond (physique de main), 8000 va '
        'bien plus loin que 4000', (WidgetTester tester) async {
      final double a4000 = await lancerDansLaListe(tester, 4000);
      final double a8000 = await lancerDansLaListe(tester, 8000);
      debugPrint('FLUIDITE-1 liste main : 4000 -> $a4000, 8000 -> $a8000');
      expect(a8000, greaterThan(a4000 + 1000));
    }, variant: TargetPlatformVariant.only(TargetPlatform.fuchsia));
  });

  group('(f) le second plafond, au lancement de la simulation', () {
    /// La distance finale d'une simulation lancee a [vitesse] par
    /// [physique], depuis le haut d'un contenu tres long.
    double distance(ScrollPhysics physique, double vitesse) {
      final ScrollMetrics position = FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: 100000,
        pixels: 0,
        viewportDimension: _telephone.height,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 1,
      );
      final Simulation simulation = physique.createBallisticSimulation(
        position,
        vitesse,
      )!;
      double t = 0;
      while (!simulation.isDone(t) && t < 30) {
        t += 0.01;
      }
      return simulation.x(t);
    }

    test('iOS : une vitesse de 8000 arrivee a la simulation (elan) va aussi '
        'loin que 4000, pas plus', () {
      const ScrollPhysics ios = BouncingScrollPhysics();
      const ScrollPhysics plafonnee = PhysiqueLancerPlafonne(parent: ios);
      expect(
        distance(plafonnee, 8000),
        closeTo(distance(plafonnee, PhysiqueLancerPlafonne.plafond), 0.5),
      );
      expect(distance(plafonnee, 4000), closeTo(distance(ios, 4000), 0.5));
    });

    test('contre-epreuve : sans le second plafond, 8000 va plus loin', () {
      const ScrollPhysics ios = BouncingScrollPhysics();
      expect(distance(ios, 8000), greaterThan(distance(ios, 4000) + 1000));
    });

    test('iOS : l elan de deux lancers enchaines depasse 4000, et le second '
        'plafond le ramene a 4000', () {
      const ScrollPhysics ios = BouncingScrollPhysics();
      // L'elan que BouncingScrollPhysics ajoute au second lancer, quand le
      // premier va encore a 4000.
      final double vitesse = 4000 + ios.carriedMomentum(4000);
      expect(vitesse, greaterThan(PhysiqueLancerPlafonne.plafond));
      const ScrollPhysics plafonnee = PhysiqueLancerPlafonne(parent: ios);
      expect(
        distance(plafonnee, vitesse),
        closeTo(distance(plafonnee, 4000), 0.5),
      );
    });
  });

  group('(g) une reconstruction de la page ne casse pas un lancer', () {
    testWidgets('Android : clavier qui bouge et setState pendant un lancer, '
        'la meme position et la meme distance', (WidgetTester tester) async {
      _vue(tester);
      double clavier = 0;
      int reconstructions = 0;
      late StateSetter reconstruire;
      await tester.pumpWidget(
        ProviderScope(
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              home: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  reconstruire = setState;
                  return MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(viewInsets: EdgeInsets.only(bottom: clavier)),
                    child: PageShell(
                      titre: 'Accueil $reconstructions',
                      child: SizedBox(
                        height: _telephone.height * 20,
                        child: const Align(
                          alignment: Alignment.topCenter,
                          child: Text('contenu'),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final ScrollPosition position = Scrollable.of(
        tester.element(find.text('contenu')),
      ).position;

      Future<double> lancer({required bool reconstruireEnVol}) async {
        position.jumpTo(0);
        await tester.pump();
        await tester.flingFrom(
          const Offset(206, 600),
          const Offset(0, -60),
          8000,
        );
        for (int i = 0; i < 30; i++) {
          if (reconstruireEnVol) {
            reconstruire(() {
              reconstructions++;
              clavier = (i % 2) * 8.0;
            });
          }
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        return position.pixels;
      }

      final double sansReconstruction = await lancer(reconstruireEnVol: false);
      final double avecReconstruction = await lancer(reconstruireEnVol: true);
      debugPrint(
        'FLUIDITE-1 lancer : sans reconstruction $sansReconstruction, '
        'avec $avecReconstruction ($reconstructions reconstructions)',
      );
      expect(reconstructions, 30);
      expect(
        Scrollable.of(tester.element(find.text('contenu'))).position,
        same(position),
        reason: 'la position du defilement n est pas recreee',
      );
      expect(avecReconstruction, closeTo(sansReconstruction, 1));
      expect(sansReconstruction, closeTo(_avecPlafond, _avecPlafond * 0.02));
    }, variant: _android);
  });

  group('(d) ordinateur : ni plafond, ni changement de la molette', () {
    /// La page sur ordinateur, puis un cran de molette de 300 points.
    Future<({ScrollPhysics physique, double apresMolette})> molette(
      WidgetTester tester,
    ) async {
      _vue(tester, const Size(1280, 800));
      final ScrollPhysics p = await _physiquePage(tester);
      await tester.pumpAndSettle();
      final ScrollPosition position = Scrollable.of(
        tester.element(find.text('contenu')),
      ).position;
      final TestPointer souris = TestPointer(1, PointerDeviceKind.mouse);
      // Le milieu de l'ecran, dans la page.
      const Offset centre = Offset(640, 400);
      await tester.sendEventToBinding(souris.hover(centre));
      await tester.sendEventToBinding(souris.scroll(const Offset(0, 300)));
      await tester.pumpAndSettle();
      return (physique: p, apresMolette: position.pixels);
    }

    for (final TargetPlatform plateforme in <TargetPlatform>[
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    ]) {
      testWidgets('${plateforme.name} : aucun plafond, la molette avance de '
          '300', (WidgetTester tester) async {
        final m = await molette(tester);
        expect(_chaine(m.physique), isNot(contains(PhysiqueLancerPlafonne)));
        // La vitesse maximale de la plateforme, inchangee (8000, ou 64000
        // pour le rebond rapide de macOS) : jamais le plafond.
        expect(
          m.physique.maxFlingVelocity,
          greaterThanOrEqualTo(kMaxFlingVelocity),
        );
        expect(m.apresMolette, 300);
      }, variant: TargetPlatformVariant.only(plateforme));
    }

    testWidgets('contre-epreuve : sur Android le plafond est lu (4000), et '
        'la molette avance toujours de 300', (WidgetTester tester) async {
      final m = await molette(tester);
      expect(m.physique.maxFlingVelocity, PhysiqueLancerPlafonne.plafond);
      expect(m.apresMolette, 300);
    }, variant: _android);
  });

  // Revue adverse de #819 (04/12/2026), points 1 et 2 : une page qui se tire
  // garde le geste de main. Avec le plafond pose, ces tests restent verts.
  group('(c) tirer pour actualiser : le geste de main', () {
    /// Une `PageShell` tirable ; rend sa position et le compteur de
    /// relectures.
    Future<({ScrollPosition position, int Function() relectures})> monter(
      WidgetTester tester, {
      ScrollBehavior? comportement,
    }) async {
      _vue(tester);
      int relectures = 0;
      final ScrollPhysics p = await _physiquePage(
        tester,
        comportement: comportement,
        relire: () {
          relectures++;
          return Future<void>.value();
        },
      );
      expect(p, isA<AlwaysScrollableScrollPhysics>());
      expect(_chaine(p), contains(PhysiqueLancerPlafonne));
      await tester.pumpAndSettle();
      return (
        position: Scrollable.of(tester.element(find.text('contenu'))).position,
        relectures: () => relectures,
      );
    }

    Future<void> laisserFinir(WidgetTester tester) async {
      for (int i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    /// Un tirage lent d'un quart d'ecran plus 40 points ; rend la position
    /// la plus haute atteinte par la page pendant le tirage.
    Future<double> tirer(WidgetTester tester, ScrollPosition position) async {
      final double distance = position.viewportDimension * 0.25 + 40;
      final TestGesture doigt = await tester.startGesture(
        const Offset(206, 300),
      );
      double plusHaut = 0;
      for (double fait = 0; fait < distance; fait += 10) {
        await doigt.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
        if (position.pixels < plusHaut) plusHaut = position.pixels;
      }
      // Le doigt s'arrete avant de se lever : aucun lancer.
      await tester.pump(const Duration(milliseconds: 300));
      await doigt.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      return plusHaut;
    }

    testWidgets('meme distance qu\'avant : un tirage lent du quart de '
        'l\'ecran actualise, et la page reste immobile sous le disque', (
      WidgetTester tester,
    ) async {
      final page = await monter(tester);
      final double plusHaut = await tirer(tester, page.position);
      expect(page.relectures(), 1, reason: 'le tirage de main suffit');
      expect(plusHaut, 0, reason: 'la page ne glisse pas sous le disque');
      await laisserFinir(tester);
    }, variant: _android);

    testWidgets('une pichenette rapide en haut de page ne lance aucune '
        'relecture', (WidgetTester tester) async {
      final page = await monter(tester);
      await tester.flingFrom(
        const Offset(206, 300),
        const Offset(0, 100),
        8000,
      );
      // Image par image (8 ms), comme sur le telephone.
      double plusHaut = 0;
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 8));
        if (page.position.pixels < plusHaut) plusHaut = page.position.pixels;
      }
      await laisserFinir(tester);
      expect(page.relectures(), 0, reason: 'une pichenette, aucune relecture');
      expect(plusHaut, 0, reason: 'arret net en haut, comme sur main');
    }, variant: _android);

    testWidgets('contre-epreuve : un bord qui rebondit fait glisser la page '
        'sous le disque', (WidgetTester tester) async {
      final page = await monter(tester, comportement: const _Rebond());
      final double plusHaut = await tirer(tester, page.position);
      expect(plusHaut, lessThan(-10));
      await laisserFinir(tester);
    }, variant: _android);
  });

  group('la place est retrouvee au retour (CI #819, be_liste_test)', () {
    /// Une `PageShell` de 60 lignes ; on ouvre un « dossier »
    /// (`Navigator.push`), dont on revient.
    Future<ScrollPosition> monter(WidgetTester tester) async {
      _vue(tester);
      await tester.pumpWidget(
        ProviderScope(
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              home: PageShell(
                titre: 'Candidatures',
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < 60; i++)
                      SizedBox(height: 48, child: Text('ligne $i')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return Scrollable.of(tester.element(find.text('ligne 0'))).position;
    }

    Future<void> ouvrirPuisRevenir(WidgetTester tester) async {
      final NavigatorState nav = tester.state<NavigatorState>(
        find.byType(Navigator),
      );
      unawaited(
        nav.push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext _) => const Scaffold(body: Text('dossier')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('dossier'), findsOneWidget);
      nav.pop();
      await tester.pumpAndSettle();
    }

    double relire(WidgetTester tester) =>
        Scrollable.of(tester.element(find.text('ligne 0', skipOffstage: false)))
            .position
            .pixels;

    testWidgets('lancee au milieu, arretee, dossier ouvert puis ferme : la '
        'meme position, exactement', (WidgetTester tester) async {
      final ScrollPosition position = await monter(tester);
      await tester.flingFrom(
        const Offset(206, 600),
        const Offset(0, -150),
        900,
      );
      await tester.pumpAndSettle();
      final double avant = position.pixels;
      expect(avant, greaterThan(100));
      expect(avant, lessThan(position.maxScrollExtent));
      await ouvrirPuisRevenir(tester);
      expect(relire(tester), avant);
    }, variant: _android);

    testWidgets('glissee au-dela de la fin : posee exactement sur la fin, '
        'et retrouvee au retour', (WidgetTester tester) async {
      final ScrollPosition position = await monter(tester);
      // Comme be_liste_test : la fin a 180 points, un glisse de 700 vers le
      // haut, puis huit images de 100 ms avant de lire la position.
      position.jumpTo(position.maxScrollExtent - 180);
      await tester.pump();
      await tester.dragFrom(const Offset(206, 600), const Offset(0, -700));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final double avant = position.pixels;
      expect(avant, position.maxScrollExtent, reason: 'posee sur la fin');
      expect(position.activity, isA<IdleScrollActivity>());
      await ouvrirPuisRevenir(tester);
      expect(relire(tester), avant);
    }, variant: _android);
  });
}
