// FLUIDITE-1 (03-04/12/2026) : la butee du defilement principal d'une page.
//
// 1. `PhysiqueButeeElastique` garde tous les parametres de
//    `ClampingScrollPhysics` (seuil de lancer, vitesse maximale, elan,
//    debut du glisse) : seule la butee change.
// 2. Mesure avant / apres, a vitesse egale, sur un contenu de 1,5 ecran :
//    la page avance image par image exactement comme avant jusqu'a la fin
//    (meme image d'arrivee) ; en butee, avant s'arrete net, apres depasse
//    puis revient. Ce test compare a l'ancienne physique : il echoue si la
//    deceleration ou l'arrivee changent.
// 3. `PageShell` sur Android pose la butee elastique, et tirer pour
//    actualiser marche toujours par-dessus. iOS, ordinateurs et mouvement
//    reduit : rien ne change.
// 4. La trace des lancers : eteinte par defaut, une ligne par lancer
//    derriere son drapeau, avec un mot fixe pour la butee.
// 5. Le repli plafonne : pret, non branche.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/relecture_page.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_defilement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

const Size _telephone = Size(412, 915);

void _vue(WidgetTester tester) {
  tester.view
    ..physicalSize = _telephone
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

/// Les positions image par image (16 ms) d'un lancer sur un contenu de 1,5
/// ecran, avec la physique [physique] posee sur le defileur (null : celle de
/// la plateforme, l'ancienne), a partir du lacher.
Future<({List<double> positions, double fin})> _lancer(
  WidgetTester tester,
  ScrollPhysics? physique, {
  double vitesse = 1500,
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
            height: _telephone.height * 1.5,
            width: double.infinity,
          ),
        ),
      ),
    ),
  );
  await tester.fling(
    find.byKey(const ValueKey<String>('contenu')),
    const Offset(0, -120),
    vitesse,
  );
  final List<double> positions = <double>[defileur.offset];
  for (int i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    positions.add(defileur.offset);
  }
  await tester.pumpAndSettle();
  return (positions: positions, fin: defileur.position.maxScrollExtent);
}

/// L'image ou la fin est atteinte (null : jamais dans la fenetre relevee).
int? _imagesJusquALaFin(List<double> positions, double fin) {
  for (int i = 0; i < positions.length; i++) {
    if (positions[i] >= fin - 0.5) return i;
  }
  return null;
}

String _serie(List<double> p, int n) =>
    p.take(n).map((double x) => x.toStringAsFixed(1)).join(' ');

/// La physique du defileur principal d'une `PageShell` montee sous
/// [mouvementReduit] ; [relire] la rend tirable.
Future<ScrollPhysics> _physiquePage(
  WidgetTester tester, {
  bool mouvementReduit = false,
  Future<void> Function()? relire,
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
  group('seule la butee change', () {
    test('les parametres de ClampingScrollPhysics, inchanges', () {
      const ScrollPhysics avant = ClampingScrollPhysics(
        parent: RangeMaintainingScrollPhysics(),
      );
      const ScrollPhysics apres = AppDefilement.physique;
      expect(apres.minFlingVelocity, avant.minFlingVelocity);
      expect(apres.maxFlingVelocity, avant.maxFlingVelocity);
      expect(apres.minFlingDistance, avant.minFlingDistance);
      expect(
        apres.dragStartDistanceMotionThreshold,
        avant.dragStartDistanceMotionThreshold,
      );
      for (final double v in <double>[0, 300, 1500, 5000, -5000]) {
        expect(apres.carriedMomentum(v), avant.carriedMomentum(v));
      }
      expect(apres.carriedMomentum(5000), 0);
      expect(apres.dragStartDistanceMotionThreshold, isNull);
      expect(apres.spring, avant.spring);
      expect(apres, isA<ClampingScrollPhysics>());
      expect(apres, isNot(isA<BouncingScrollPhysics>()));
    });

    testWidgets('1500 px/s : image par image comme avant, meme arrivee', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      final ({List<double> positions, double fin}) avant = await _lancer(
        tester,
        null,
      );
      final ({List<double> positions, double fin}) apres = await _lancer(
        tester,
        AppDefilement.physique,
      );
      final int? arriveeAvant = _imagesJusquALaFin(avant.positions, avant.fin);
      final int? arriveeApres = _imagesJusquALaFin(apres.positions, apres.fin);
      debugPrint('FLUIDITE-1 fin=${apres.fin.toStringAsFixed(1)}');
      debugPrint('FLUIDITE-1 1500 avant : ${_serie(avant.positions, 24)}');
      debugPrint('FLUIDITE-1 1500 apres : ${_serie(apres.positions, 24)}');
      debugPrint(
        'FLUIDITE-1 1500 image d arrivee : avant $arriveeAvant, '
        'apres $arriveeApres',
      );
      expect(arriveeApres, arriveeAvant);
      // Jusqu'a l'image d'arrivee (exclue) : la meme position. A l'arrivee,
      // avant s'arrete sur la fin, apres la depasse de peu.
      expect(arriveeAvant, isNotNull);
      for (int i = 0; i < arriveeAvant!; i++) {
        expect(
          apres.positions[i],
          closeTo(avant.positions[i], 0.5),
          reason: 'image $i',
        );
      }
    }, variant: _android);

    testWidgets('5000 px/s : meme arrivee ; avant arret net, apres retour', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      final ({List<double> positions, double fin}) avant = await _lancer(
        tester,
        null,
        vitesse: 5000,
      );
      final ({List<double> positions, double fin}) apres = await _lancer(
        tester,
        AppDefilement.physique,
        vitesse: 5000,
      );
      final int? arriveeAvant = _imagesJusquALaFin(avant.positions, avant.fin);
      final int? arriveeApres = _imagesJusquALaFin(apres.positions, apres.fin);
      debugPrint('FLUIDITE-1 5000 avant : ${_serie(avant.positions, 20)}');
      debugPrint('FLUIDITE-1 5000 apres : ${_serie(apres.positions, 20)}');
      debugPrint(
        'FLUIDITE-1 5000 image d arrivee : avant $arriveeAvant, '
        'apres $arriveeApres',
      );
      expect(arriveeAvant, isNotNull);
      expect(arriveeApres, arriveeAvant);
      for (int i = 0; i < arriveeAvant!; i++) {
        expect(
          apres.positions[i],
          closeTo(avant.positions[i], 0.5),
          reason: 'image $i',
        );
      }
      // Avant : jamais au-dela de la fin.
      expect(avant.positions.every((double x) => x <= avant.fin + 0.5), isTrue);
      // Apres : un depassement, puis le retour exactement a la fin.
      final double plusLoin = apres.positions.reduce(
        (double a, double b) => a > b ? a : b,
      );
      debugPrint(
        'FLUIDITE-1 5000 depassement : '
        '${(plusLoin - apres.fin).toStringAsFixed(1)} px',
      );
      expect(plusLoin, greaterThan(apres.fin + 1));
      final ScrollPosition position = Scrollable.of(
        tester.element(find.byKey(const ValueKey<String>('contenu'))),
      ).position;
      expect(position.pixels, closeTo(apres.fin, 0.5));
    }, variant: _android);

    testWidgets('deux lancers de suite : aucun elan ajoute', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      final List<double> vitesses = <double>[];
      final void Function(String) ecrireAvant = TraceLancer.ecrire;
      TraceLancer.active = true;
      TraceLancer.ecrire = (String l) => vitesses.add(
        double.parse(RegExp(r'vitesse=(-?\d+)').firstMatch(l)!.group(1)!),
      );
      addTearDown(() {
        TraceLancer.active = false;
        TraceLancer.ecrire = ecrireAvant;
      });
      final ScrollController defileur = ScrollController();
      addTearDown(defileur.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: SingleChildScrollView(
            controller: defileur,
            physics: const TraceLancer(parent: AppDefilement.physique),
            child: const SizedBox(height: 20000, width: 100),
          ),
        ),
      );
      final Offset centre = tester.getCenter(find.byType(Scrollable));
      await tester.flingFrom(centre, const Offset(0, -200), 3000);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.flingFrom(centre, const Offset(0, -200), 3000);
      await tester.pumpAndSettle();
      expect(vitesses, hasLength(2));
      // Le second lancer garde sa vitesse mesuree : rien de l'elan du
      // premier ne s'y ajoute (BouncingScrollPhysics l'y ajouterait).
      expect(vitesses[1].abs(), lessThanOrEqualTo(vitesses[0].abs() + 100));
      TraceLancer.active = false;
      TraceLancer.ecrire = ecrireAvant;
    }, variant: _android);
  });

  group('PageShell, le seul point ou la butee change', () {
    testWidgets('Android : la page a la butee elastique', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      final ScrollPhysics p = await _physiquePage(tester);
      expect(_chaine(p), contains(PhysiqueButeeElastique));
    }, variant: _android);

    for (final TargetPlatform plateforme in <TargetPlatform>[
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.fuchsia,
    ]) {
      testWidgets('${plateforme.name} : la physique d\'avant', (
        WidgetTester tester,
      ) async {
        _vue(tester);
        final List<Type> chaine = _chaine(await _physiquePage(tester));
        expect(chaine, isNot(contains(PhysiqueButeeElastique)));
        // La physique de `MaterialScrollBehavior` sur cette plateforme.
        expect(
          chaine,
          contains(
            plateforme == TargetPlatform.iOS ||
                    plateforme == TargetPlatform.macOS
                ? BouncingScrollPhysics
                : ClampingScrollPhysics,
          ),
        );
      }, variant: TargetPlatformVariant.only(plateforme));
    }

    testWidgets('Android, mouvement reduit : la physique d\'avant', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      final List<Type> chaine = _chaine(
        await _physiquePage(tester, mouvementReduit: true),
      );
      expect(chaine, isNot(contains(PhysiqueButeeElastique)));
      expect(chaine, contains(ClampingScrollPhysics));
    }, variant: _android);

    testWidgets('tirer pour actualiser marche toujours, au doigt', (
      WidgetTester tester,
    ) async {
      _vue(tester);
      int relectures = 0;
      final Completer<void> fin = Completer<void>();
      final ScrollPhysics p = await _physiquePage(
        tester,
        relire: () {
          relectures++;
          return fin.future;
        },
      );
      await tester.pumpAndSettle();
      expect(p, isA<AlwaysScrollableScrollPhysics>());
      expect(_chaine(p), contains(PhysiqueButeeElastique));
      await tester.flingFrom(
        const Offset(206, 500),
        const Offset(0, 400),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(relectures, 1);
      fin.complete();
      for (int i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }, variant: _android);
  });

  group('trace du lancer', () {
    testWidgets('eteinte par defaut ; une ligne par lancer derriere son '
        'drapeau, un mot fixe pour la butee', (WidgetTester tester) async {
      _vue(tester);
      expect(TraceLancer.active, isFalse);
      expect(
        _chaine(await _physiquePage(tester)),
        isNot(contains(TraceLancer)),
      );

      final List<String> lignes = <String>[];
      final void Function(String) ecrireAvant = TraceLancer.ecrire;
      TraceLancer.active = true;
      TraceLancer.ecrire = lignes.add;
      addTearDown(() {
        TraceLancer.active = false;
        TraceLancer.ecrire = ecrireAvant;
      });
      final ScrollPhysics p = await _physiquePage(tester);
      expect(_chaine(p), contains(TraceLancer));
      await tester.flingFrom(
        const Offset(206, 500),
        const Offset(0, -200),
        2500,
      );
      await tester.pumpAndSettle();
      expect(lignes, hasLength(1));
      expect(
        lignes.single,
        matches(
          RegExp(
            r'^trace_lancer vitesse=-?\d+ position=-?\d+ fin=\d+ '
            r'ecran=\d+ butee=elastique$',
          ),
        ),
      );
      TraceLancer.active = false;
      TraceLancer.ecrire = ecrireAvant;
    }, variant: _android);
  });

  group('ce qui ne change pas', () {
    test('repli plafonne : pret, clampe, 4000, non branche', () {
      const ScrollPhysics repli = AppDefilement.repliPlafonne;
      expect(repli, isA<ClampingScrollPhysics>());
      expect(PhysiqueLancerPlafonne.plafond, 4000);
      expect(repli.maxFlingVelocity, 4000);
      expect(
        repli.applyTo(const AlwaysScrollableScrollPhysics()).maxFlingVelocity,
        4000,
      );
      expect(identical(AppDefilement.physique, repli), isFalse);
    });
  });
}
