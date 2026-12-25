import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../support/ecrans_larges.dart';
import '../support/harnais.dart';

/// Sur telephone a 200 % de texte, la tete de `PageShell` defile avec le corps.
/// Un corps non defilant y recevait **toute** la hauteur de la vue, pose sous
/// la tete : il depassait donc de la hauteur de la tete, et son bas (la barre
/// de commandes de la salle d'observation) passait sous la zone sure au premier
/// affichage (390x844 : bas a 834 pour une zone sure a 810).
///
/// Il recoit maintenant la hauteur laissee sous la tete ; si la tete en laisse
/// moins de la moitie de la vue, il garde toute la hauteur de la vue, comme
/// avant.
void main() {
  Widget hotePage(Widget page) => hote(
    page,
    surcharges: <Override>[
      serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
    ],
  );

  const ValueKey<String> cleCorps = ValueKey<String>('corps');
  const ValueKey<String> cleBarre = ValueKey<String>('barre');

  /// Un corps comme la salle : une liste qui prend la place, une barre en bas.
  Widget corps() => Column(
    key: cleCorps,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Expanded(
        child: ListView(
          children: <Widget>[
            for (int i = 0; i < 40; i++)
              SizedBox(height: 40, child: Text('ligne $i')),
          ],
        ),
      ),
      const SizedBox(key: cleBarre, height: 96, child: Text('barre')),
    ],
  );

  /// La position du defileur de la page (celui de la bascule).
  ScrollPosition defileurPage(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .ancestor(
              of: find.byKey(cleCorps),
              matching: find.byType(Scrollable),
            )
            .last,
      )
      .position;

  void vue(WidgetTester tester, Size taille, EdgeInsets zoneSure) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = taille;
    tester.view.padding = FakeViewPadding(
      top: zoneSure.top,
      bottom: zoneSure.bottom,
    );
    addTearDown(tester.view.reset);
  }

  const EdgeInsets zoneSure = EdgeInsets.only(top: 47, bottom: 34);

  for (final (Size, TextDirection) cas in const <(Size, TextDirection)>[
    (Size(390, 844), TextDirection.ltr),
    (Size(320, 844), TextDirection.ltr),
    (Size(390, 844), TextDirection.rtl),
    (Size(320, 844), TextDirection.rtl),
  ]) {
    testWidgets('${cas.$1.width.toInt()}x${cas.$1.height.toInt()} a 200 %, '
        '${cas.$2.name} : le bas du corps non defilant est dans la zone sure '
        'au premier affichage', (WidgetTester tester) async {
      vue(tester, cas.$1, zoneSure);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        hotePage(
          Directionality(
            textDirection: cas.$2,
            child: PageShell(
              titre: 'Journal de seance',
              defilante: false,
              child: corps(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final double basZoneSure = cas.$1.height - zoneSure.bottom;
      // La tete defile bien (structure a 200 % sur telephone) ...
      expect(
        tester.getTopLeft(find.text('Journal de seance')).dy,
        greaterThanOrEqualTo(zoneSure.top),
      );
      // ... mais rien ne depasse : la page tient dans la vue.
      expect(defileurPage(tester).pixels, 0);
      expect(defileurPage(tester).maxScrollExtent, 0);
      expect(
        tester.getRect(find.byKey(cleBarre)).bottom,
        lessThanOrEqualTo(basZoneSure),
      );
      // Et le corps prend toute la hauteur laissee sous la tete.
      expect(
        tester.getRect(find.byKey(cleCorps)).bottom,
        closeTo(basZoneSure, 0.5),
      );
    });
  }

  testWidgets('avec une zone d\'action collee : le corps s\'arrete au-dessus '
      'd\'elle', (WidgetTester tester) async {
    vue(tester, const Size(390, 844), zoneSure);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      hotePage(
        PageShell(
          titre: 'Journal',
          defilante: false,
          actions: const SizedBox(
            key: ValueKey<String>('action'),
            height: 48,
            child: Text('Enregistrer'),
          ),
          child: corps(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(defileurPage(tester).maxScrollExtent, 0);
    final double hautAction = tester
        .getTopLeft(find.byKey(const ValueKey<String>('action')))
        .dy;
    expect(
      tester.getRect(find.byKey(cleBarre)).bottom,
      lessThanOrEqualTo(hautAction),
    );
  });

  // Non-regression AD-11 : une tete qui ne laisse pas la moitie de la vue
  // (vue tres basse) laisse le corps prendre toute la hauteur de la vue ; la
  // tete defile, puis le corps occupe l'ecran.
  testWidgets('vue tres basse, tete haute : le corps garde la hauteur de la '
      'vue', (WidgetTester tester) async {
    vue(tester, const Size(800, 300), EdgeInsets.zero);

    await tester.pumpWidget(
      hotePage(
        PageShell(
          titre: 'Journal',
          defilante: false,
          entete: const SizedBox(height: 200, child: Text('contexte')),
          child: corps(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(cleCorps)).height, 300);
    expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
    // Defile jusqu'au bout : le bas du corps est le bas de la vue.
    defileurPage(tester).jumpTo(defileurPage(tester).maxScrollExtent);
    await tester.pump();
    expect(tester.getRect(find.byKey(cleCorps)).bottom, closeTo(300, 0.5));
    expect(tester.getRect(find.byKey(cleBarre)).bottom, closeTo(300, 0.5));
  });

  // Le minimum utile est ce que ses `ColonneCorps` signalent leur manquer : un
  // bandeau et une barre agrandis qui ne tiennent pas sous la tete ne debordent
  // plus, la page defile d'autant et la barre se rejoint.
  group('PAGESHELL-200-1b : minimum utile du corps', () {
    const ValueKey<String> cleEtiree = ValueKey<String>('etiree');

    /// Une salle : un bandeau haut, une zone etiree, une barre.
    Widget salle({double bandeau = 300, Widget? enTete}) => ColonneCorps(
      key: cleCorps,
      minimumEtire: 48,
      children: <Widget>[
        ?enTete,
        SizedBox(height: bandeau, child: const Text('bandeau')),
        Expanded(
          key: cleEtiree,
          child: ListView(
            children: <Widget>[
              for (int i = 0; i < 10; i++)
                SizedBox(height: 40, child: Text('ligne $i')),
            ],
          ),
        ),
        const SizedBox(key: cleBarre, height: 96, child: Text('barre')),
      ],
    );

    Future<void> monter(
      WidgetTester tester,
      Widget corps, {
      Size taille = const Size(320, 568),
      TextDirection sens = TextDirection.ltr,
    }) async {
      vue(tester, taille, zoneSure);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        hotePage(
          Directionality(
            textDirection: sens,
            child: PageShell(titre: 'Salle', defilante: false, child: corps),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// La barre entiere se rejoint en defilant la page jusqu'au bout.
    Future<void> barreAtteignable(WidgetTester tester, Size taille) async {
      final ScrollPosition page = defileurPage(tester);
      page.jumpTo(page.maxScrollExtent);
      await tester.pump();
      expect(tester.takeException(), isNull);
      final Rect barre = tester.getRect(find.byKey(cleBarre));
      expect(barre.bottom, lessThanOrEqualTo(taille.height - zoneSure.bottom));
      expect(barre.top, greaterThanOrEqualTo(zoneSure.top));
      expect(
        tester.getSize(find.byKey(cleEtiree)).height,
        greaterThanOrEqualTo(48),
      );
    }

    for (final TextDirection sens in TextDirection.values) {
      testWidgets('320x568 a 200 %, ${sens.name} : le corps recoit ce qui '
          'lui manque, la page defile', (WidgetTester tester) async {
        await monter(tester, salle(), sens: sens);
        expect(tester.takeException(), isNull);
        // 300 + 48 + 96 ne tiennent pas sous la tete : la page defile.
        expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
        expect(
          tester.getSize(find.byKey(cleCorps)).height,
          closeTo(300 + 48 + 96, 0.5),
        );
        await barreAtteignable(tester, const Size(320, 568));
      });
    }

    testWidgets('colonnes imbriquees : les deux colonnes sont servies', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        ColonneCorps(
          key: cleCorps,
          children: <Widget>[
            // Ni la colonne exterieure ni l'interieure ne tiennent : il faut
            // plusieurs mises en page du corps pour servir les deux.
            const SizedBox(height: 320, child: Text('bandeau')),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: salle(bandeau: 120),
              ),
            ),
          ],
        ),
        taille: const Size(800, 360),
      );
      expect(tester.takeException(), isNull);
      expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
      await barreAtteignable(tester, const Size(800, 360));
    });

    testWidgets('un bandeau qui grandit seul relance la page, sans '
        'debordement', (WidgetTester tester) async {
      final ValueNotifier<double> hauteur = ValueNotifier<double>(100);
      addTearDown(hauteur.dispose);
      await monter(
        tester,
        salle(
          bandeau: 0,
          enTete: ValueListenableBuilder<double>(
            valueListenable: hauteur,
            builder: (BuildContext _, double h, Widget? _) =>
                SizedBox(height: h),
          ),
        ),
        taille: const Size(390, 844),
      );
      expect(tester.takeException(), isNull);
      expect(defileurPage(tester).maxScrollExtent, 0);

      hauteur.value = 700;
      await tester.pump();
      // L'image ou la colonne se remet en page seule : aucun debordement
      // signale, la page est relancee a la fin de l'image.
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
      await barreAtteignable(tester, const Size(390, 844));

      // Et quand il rapetisse, la page reprend sa hauteur.
      defileurPage(tester).jumpTo(0);
      hauteur.value = 100;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(defileurPage(tester).maxScrollExtent, 0);
    });
  });

  group('PAGESHELL-200-1c', () {
    const ValueKey<String> cleSupport = ValueKey<String>('support');
    const ValueKey<String> cleVignettes = ValueKey<String>('vignettes');

    Future<void> monter(
      WidgetTester tester,
      Widget corps,
      Size taille, {
      TextDirection sens = TextDirection.ltr,
      double echelle = 2,
    }) async {
      vue(tester, taille, zoneSure);
      tester.platformDispatcher.textScaleFactorTestValue = echelle;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        hotePage(
          Directionality(
            textDirection: sens,
            child: PageShell(titre: 'Salle', defilante: false, child: corps),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Une salle : un bandeau, une zone qui defile (en-tete, support,
    /// vignettes), une barre.
    Widget salle({required double bandeau}) => ColonneCorps(
      key: cleCorps,
      minimumEtire: 48,
      children: <Widget>[
        SizedBox(height: bandeau, child: const Text('bandeau')),
        Expanded(
          child: DefileurCorps(
            builder: (BuildContext _, ScrollController defileur) =>
                SingleChildScrollView(
                  controller: defileur,
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(height: 150, child: Text('en-tete')),
                      SizedBox(
                        key: cleSupport,
                        height: 200,
                        child: Text('support'),
                      ),
                      SizedBox(
                        key: cleVignettes,
                        height: 300,
                        child: Text('vignettes'),
                      ),
                    ],
                  ),
                ),
          ),
        ),
        const SizedBox(key: cleBarre, height: 96, child: Text('barre')),
      ],
    );

    /// Le defileur imbrique de la salle.
    Finder zone() => find
        .ancestor(of: find.byKey(cleSupport), matching: find.byType(Scrollable))
        .first;

    // Tout le contenu de la zone est maintenant le minimum : la page defile
    // pour le reste, vignettes comprises.
    for (final TextDirection sens in TextDirection.values) {
      testWidgets('page qui defile de toute facon, ${sens.name} : la zone '
          'montre l\'en-tete, le support et les vignettes entiers', (
        WidgetTester tester,
      ) async {
        await monter(
          tester,
          salle(bandeau: 300),
          const Size(320, 568),
          sens: sens,
        );
        expect(tester.takeException(), isNull);
        expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
        // En-tete, support et vignettes : 650, rien de cache dans la zone.
        expect(tester.getSize(zone()).height, closeTo(650, 0.5));
        expect(
          tester.state<ScrollableState>(zone()).position.maxScrollExtent,
          closeTo(0, 0.5),
        );
        final ScrollPosition page = defileurPage(tester);
        page.jumpTo(page.maxScrollExtent);
        await tester.pump();
        // Au bout : les vignettes puis la barre, dans la zone sure.
        final Rect vignettes = tester.getRect(find.byKey(cleVignettes));
        final Rect barre = tester.getRect(find.byKey(cleBarre));
        expect(vignettes.top, greaterThanOrEqualTo(zoneSure.top - 0.5));
        expect(vignettes.bottom, lessThanOrEqualTo(barre.top + 0.5));
        expect(barre.bottom, lessThanOrEqualTo(568 - zoneSure.bottom + 0.5));
      });
    }

    // Revue adverse de PAGESHELL-200-1c (majeur 1) : la salle « tenait »
    // dans la vue parce que sa zone n'etait qu'une fenetre (environ 200 pour
    // 350 d'en-tete et de support) ; le minimum du defileur ne comptait que
    // si la page defilait deja. Il compte toujours : la page defile.
    for (final TextDirection sens in TextDirection.values) {
      testWidgets('salle qui tiendrait en ecrasant la zone, ${sens.name} : '
          'la zone montre l\'en-tete et le support, la page defile', (
        WidgetTester tester,
      ) async {
        await monter(
          tester,
          salle(bandeau: 300),
          const Size(390, 844),
          sens: sens,
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(zone()).height, closeTo(650, 0.5));
        expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
        final ScrollPosition page = defileurPage(tester);
        page.jumpTo(page.maxScrollExtent);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(find.byKey(cleBarre)).bottom,
          lessThanOrEqualTo(844 - zoneSure.bottom + 0.5),
        );
      });
    }

    // A 100 %, la zone restait une fenetre.
    testWidgets('tete fixe a 100 % : un defileur qui cache son minimum fait '
        'passer la page en defilement global', (WidgetTester tester) async {
      await monter(
        tester,
        salle(bandeau: 300),
        const Size(800, 600),
        echelle: 1,
      );
      expect(tester.takeException(), isNull);
      final ScrollPosition page = defileurPage(tester);
      expect(page.maxScrollExtent, greaterThan(0));
      expect(tester.getSize(zone()).height, closeTo(650, 0.5));
      page.jumpTo(page.maxScrollExtent);
      await tester.pump();
      expect(
        tester.getRect(find.byKey(cleBarre)).bottom,
        lessThanOrEqualTo(600 - zoneSure.bottom + 0.5),
      );
    });

    // Elle reprend la geometrie de la tete fixe.
    testWidgets('a vue egale, un corps qui rapetisse reprend la geometrie de '
        'la tete fixe', (WidgetTester tester) async {
      final ValueNotifier<double> hauteur = ValueNotifier<double>(500);
      addTearDown(hauteur.dispose);
      vue(tester, const Size(800, 600), zoneSure);
      await tester.pumpWidget(
        hotePage(
          PageShell(
            titre: 'Salle',
            defilante: false,
            entete: const SizedBox(height: 300, child: Text('en-tete')),
            child: ColonneCorps(
              key: cleCorps,
              children: <Widget>[
                ValueListenableBuilder<double>(
                  valueListenable: hauteur,
                  builder: (BuildContext _, double h, Widget? _) =>
                      SizedBox(key: cleBarre, height: h),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // 500 ne tient pas sous la tete fixe : defilement global.
      expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
      final double vueUtile = 600 - zoneSure.vertical;
      final double tete =
          tester.getRect(find.byKey(cleCorps)).top - zoneSure.top;
      expect(tete, greaterThan(vueUtile / 2));

      hauteur.value = 50;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Le corps tient sous la tete : la page ne defile plus, et le corps
      // descend jusqu'au bas de la vue, comme sous une tete fixe.
      expect(
        tester.getRect(find.byKey(cleCorps)).bottom,
        closeTo(600 - zoneSure.bottom, 0.5),
      );
      // PAGESHELL-200-1d (mineur 4 de la revue PAGESHELL-200-1c) : la
      // bascule est reevaluee a vue egale, la page reprend la tete fixe
      // (plus aucun defileur au-dessus du corps).
      expect(
        find.ancestor(
          of: find.byKey(cleCorps),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );

      // Et si le corps regrandit, la page repasse en defilement global.
      hauteur.value = 500;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
    });

    testWidgets('a vue egale, sous une boite de dialogue qui se referme : '
        'retour a la tete fixe apres l\'animation', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantique = tester.ensureSemantics();
      final ValueNotifier<double> hauteur = ValueNotifier<double>(500);
      addTearDown(hauteur.dispose);
      vue(tester, const Size(800, 600), zoneSure);
      await tester.pumpWidget(
        hotePage(
          PageShell(
            titre: 'Salle',
            defilante: false,
            entete: const SizedBox(height: 300, child: Text('en-tete')),
            child: ColonneCorps(
              key: cleCorps,
              children: <Widget>[
                ValueListenableBuilder<double>(
                  valueListenable: hauteur,
                  builder: (BuildContext _, double h, Widget? _) =>
                      SizedBox(key: cleBarre, height: h),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
      final BuildContext contexte = tester.element(find.byKey(cleCorps));
      unawaited(
        showDialog<void>(
          context: contexte,
          builder: (BuildContext _) =>
              const AlertDialog(content: Text('Quitter ?')),
        ),
      );
      await tester.pumpAndSettle();
      Navigator.of(contexte).pop();
      hauteur.value = 50;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Quitter ?'), findsNothing);
      expect(
        find.ancestor(
          of: find.byKey(cleCorps),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );
      semantique.dispose();
    });

    testWidgets('tete fixe et colonne qui deborde : la page passe en '
        'defilement global, puis revient a la tete fixe quand tout tient', (
      WidgetTester tester,
    ) async {
      // Tablette a 200 % : la tete reste fixe (vue haute, gabarit large).
      await monter(tester, salle(bandeau: 500), const Size(800, 600));
      expect(tester.takeException(), isNull);
      final ScrollPosition page = defileurPage(tester);
      expect(page.maxScrollExtent, greaterThan(0));
      page.jumpTo(page.maxScrollExtent);
      await tester.pump();
      expect(tester.takeException(), isNull);
      final Rect barre = tester.getRect(find.byKey(cleBarre));
      expect(barre.top, greaterThanOrEqualTo(zoneSure.top - 0.5));
      expect(barre.bottom, lessThanOrEqualTo(600 - zoneSure.bottom + 0.5));

      // Une vue ou la salle tient : la tete redevient fixe.
      vue(tester, const Size(800, 1600), zoneSure);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.ancestor(
          of: find.byKey(cleCorps),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );
    });
  });

  // Une conversation sur un telephone couche : quand le clavier s'ouvre, la page
  // se met a defiler une image apres que Flutter a montre le champ, qui restait
  // sous le clavier.
  group('le clavier s ouvre sur une vue basse', () {
    const Size couche = Size(740, 360);
    const double clavier = 180;

    /// Une ligne fixe, des messages, et le champ au bout de la liste : on le
    /// touche. La page defile des le repos quand la liste veut plus de place
    /// ([minimumEtire]) que la vue n'en a.
    Future<void> toucherLeChamp(
      WidgetTester tester, {
      double minimumEtire = 140,
      Widget ligne = const Text('Bilal Test'),
    }) async {
      vue(tester, couche, EdgeInsets.zero);
      final ScrollController fil = ScrollController();
      addTearDown(fil.dispose);
      await tester.pumpWidget(
        hotePage(
          PageShell(
            titre: 'Messages',
            defilante: false,
            child: ColonneCorps(
              key: cleCorps,
              minimumEtire: minimumEtire,
              children: <Widget>[
                SizedBox(height: 56, child: ligne),
                Expanded(
                  child: ListView(
                    controller: fil,
                    children: <Widget>[
                      for (int i = 0; i < 10; i++)
                        SizedBox(height: 40, child: Text('message $i')),
                      const TextField(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      fil.jumpTo(fil.position.maxScrollExtent);
      await tester.pump();
      await tester.ensureVisible(find.byType(TextField));
      await tester.pump();
      await tester.tap(find.byType(TextField));
      await tester.pump();
    }

    Future<void> ecrire(
      WidgetTester tester, {
      OuvertureClavier ouverture = OuvertureClavier.dUnCoup,
    }) async {
      await toucherLeChamp(tester);
      await ouvrirClavier(tester, clavier, ouverture: ouverture);
    }

    for (final OuvertureClavier ouverture in OuvertureClavier.values) {
      testWidgets(
        '${ouverture.libelle} : le champ ou l on ecrit se voit au-dessus '
        'de lui',
        (WidgetTester tester) async {
          await ecrire(tester, ouverture: ouverture);
          expect(defileurPage(tester).maxScrollExtent, greaterThan(0));
          final Rect champ = tester.getRect(find.byType(TextField));
          expect(champ.top, greaterThanOrEqualTo(0));
          expect(champ.bottom, lessThanOrEqualTo(couche.height - clavier));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('ensuite la page ne bouge plus que sous le doigt', (
      WidgetTester tester,
    ) async {
      await ecrire(tester);
      final ScrollPosition page = defileurPage(tester);
      expect(page.pixels, greaterThan(0));
      await tester.drag(find.text('Bilal Test'), const Offset(0, 200));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(page.pixels, 0);
    });

    testWidgets('posee, la page ne bouge plus d elle-meme', (
      WidgetTester tester,
    ) async {
      await toucherLeChamp(tester);
      addTearDown(tester.view.resetViewInsets);
      tester.view.viewInsets = const FakeViewPadding(bottom: clavier);
      // Comme un appareil : une image seulement quand la page en demande une.
      await tester.pumpAndSettle(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 420));
      final ScrollPosition page = defileurPage(tester);
      expect(page.pixels, greaterThan(0));
      page.jumpTo(0);
      await tester.pumpAndSettle();
      expect(page.pixels, 0);
    });

    testWidgets(
      'le doigt qui fait defiler pendant qu il s ouvre garde la main',
      (WidgetTester tester) async {
        await toucherLeChamp(tester);
        addTearDown(tester.view.resetViewInsets);
        tester.view.viewInsets = const FakeViewPadding(bottom: clavier);
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        final ScrollPosition page = defileurPage(tester);
        final double champVu = page.pixels;
        expect(champVu, greaterThan(0));
        final TestGesture doigt = await tester.startGesture(
          tester.getCenter(find.text('Bilal Test')),
        );
        for (int i = 0; i < 6; i++) {
          await doigt.moveBy(const Offset(0, 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
        final double sousLeDoigt = page.pixels;
        expect(sousLeDoigt, lessThan(champVu));
        await tester.pump(const Duration(milliseconds: 16));
        expect(page.pixels, sousLeDoigt);
        await doigt.up();
      },
    );

    // La page defile avec et sans lui : elle revenait a son debut quand il se
    // refermait, et le champ passait sous l'ecran.
    for (final OuvertureClavier facon in OuvertureClavier.values) {
      testWidgets('referme ${facon.libelle}, la page garde sa place', (
        WidgetTester tester,
      ) async {
        await toucherLeChamp(tester, minimumEtire: 300);
        final double place = defileurPage(tester).pixels;
        expect(place, greaterThan(0));
        await ouvrirClavier(tester, clavier, ouverture: facon);
        await fermerClavier(tester, clavier, ouverture: facon);
        expect(defileurPage(tester).pixels, place);
        expect(
          tester.getRect(find.byType(TextField)).bottom,
          lessThanOrEqualTo(couche.height),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('rouvert pendant qu une animation tourne, la page ne change '
        'pas de forme', (WidgetTester tester) async {
      await toucherLeChamp(tester, ligne: const LinearProgressIndicator());
      await ouvrirClavier(tester, clavier);
      final ScrollPosition page = defileurPage(tester);
      final double place = page.pixels;
      expect(place, greaterThan(0));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump(const Duration(milliseconds: 16));
      await ouvrirClavier(tester, clavier);
      expect(defileurPage(tester), same(page));
      expect(page.pixels, place);
      expect(tester.takeException(), isNull);
    });
  });

  // Un bandeau qui arrive, l'appareil qui tourne : le champ ou l'on ecrit passait
  // sous le clavier jusqu'a la lettre suivante (relecture du 25/12/2026).
  group('la page change de place, clavier ouvert', () {
    const EcranClavier petitCouche = (taille: Size(740, 360), clavier: 180);

    final Finder champ = find.byType(EditableText);

    /// Une page de quarante paragraphes, plus hauts debout que couche, le champ
    /// au milieu ; on y ecrit. Rend la hauteur du bandeau pose au-dessus de la
    /// page.
    Future<ValueNotifier<double>> ecrire(
      WidgetTester tester,
      EcranClavier ecran,
    ) async {
      vue(tester, ecran.taille, EdgeInsets.zero);
      final ValueNotifier<double> bandeau = ValueNotifier<double>(0);
      addTearDown(bandeau.dispose);
      await tester.pumpWidget(
        hotePage(
          PageShell(
            titre: 'Mon compte',
            bandeauHorsLigne: ValueListenableBuilder<double>(
              valueListenable: bandeau,
              builder: (BuildContext _, double hauteur, Widget? _) =>
                  SizedBox(height: hauteur),
            ),
            child: Column(
              key: cleCorps,
              children: <Widget>[
                for (int i = 0; i < 40; i++) ...<Widget>[
                  if (i == 20) const TextField(),
                  Text('Paragraphe $i. ${'Un mot de plus. ' * 6}'),
                ],
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      // Au bas de l'ecran : le clavier le pousse, et la page le montre juste
      // au-dessus de lui.
      await Scrollable.ensureVisible(tester.element(champ), alignment: 1);
      await tester.pump();
      await tester.tap(champ);
      await tester.pump();
      await ouvrirClavier(tester, ecran.clavier);
      return bandeau;
    }

    Future<void> images(WidgetTester tester, [int nombre = 40]) async {
      for (int i = 0; i < nombre; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    for (final EcranClavier ecran in const <EcranClavier>[
      clavierDebout,
      petitCouche,
    ]) {
      final double bas = ecran.taille.height - ecran.clavier;
      final String nom =
          '${ecran.taille.width.toInt()}x${ecran.taille.height.toInt()}';

      testWidgets('$nom, un bandeau arrive : le champ qu on voyait reste '
          'au-dessus du clavier', (WidgetTester tester) async {
        final ValueNotifier<double> bandeau = await ecrire(tester, ecran);
        // Juste au-dessus du clavier : le bandeau le pousse dessous.
        expect(ligneEcrite(tester, champ).bottom, greaterThan(bas - 48));
        bandeau.value = 48;
        await images(tester);
        verifierLigneVisible(tester, champ, haut: 48, bas: bas);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$nom, un bandeau arrive : la page ou on lit autre chose '
          'ne bouge pas', (WidgetTester tester) async {
        final ValueNotifier<double> bandeau = await ecrire(tester, ecran);
        final ScrollPosition page = defileurPage(tester);
        final double auChamp = page.pixels;
        await tester.dragFrom(const Offset(100, 60), const Offset(0, -400));
        await tester.pumpAndSettle();
        final double lecture = page.pixels;
        expect(lecture, greaterThan(auChamp + 200));
        final double hauteur = page.viewportDimension;

        bandeau.value = 48;
        await images(tester);
        expect(page.viewportDimension, hauteur - 48);
        expect(page.pixels, lecture);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('un bandeau arrive, le champ se voit encore : la page ne bouge '
        'pas', (WidgetTester tester) async {
      final ValueNotifier<double> bandeau = await ecrire(tester, clavierDebout);
      final ScrollPosition page = defileurPage(tester);
      page.jumpTo(page.pixels + 200);
      await tester.pump();
      final double place = page.pixels;
      bandeau.value = 48;
      await images(tester);
      expect(page.pixels, place);
    });

    testWidgets('un bandeau ne laisse pas la hauteur d une ligne : elle prend '
        'toute la page, et revient entiere', (WidgetTester tester) async {
      final ValueNotifier<double> bandeau = await ecrire(tester, petitCouche);
      final double ligne = ligneEcrite(tester, champ).height;
      expect(ligne, greaterThan(20));
      for (final double hauteur in <double>[160, 0, 160]) {
        bandeau.value = hauteur;
        await images(tester);
        verifierLigneVisible(tester, champ, haut: hauteur, bas: 180);
      }
      // Le meme clavier debout : lui ne ramene pas le champ.
      await tourner(tester, (
        taille: telephone,
        clavier: petitCouche.clavier,
      ), rotation: Rotation.dUnCoup);
      verifierLigneVisible(tester, champ, haut: 160, bas: 664);
      expect(tester.takeException(), isNull);
    });

    testWidgets('le bandeau pose, la page suit aussitot qui la fait defiler', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<double> bandeau = await ecrire(tester, clavierDebout);
      bandeau.value = 48;
      await images(tester, 6);
      final ScrollPosition page = defileurPage(tester)..jumpTo(0);
      await images(tester);
      expect(page.pixels, 0);
    });

    testWidgets('un champ sorti d une longue liste, que Flutter garde ouvert, '
        'ne ramene pas la liste', (WidgetTester tester) async {
      vue(tester, clavierDebout.taille, EdgeInsets.zero);
      final ValueNotifier<double> bandeau = ValueNotifier<double>(0);
      addTearDown(bandeau.dispose);
      final ScrollController liste = ScrollController();
      addTearDown(liste.dispose);
      await tester.pumpWidget(
        hotePage(
          PageShell(
            titre: 'Mon compte',
            defilante: false,
            bandeauHorsLigne: ValueListenableBuilder<double>(
              valueListenable: bandeau,
              builder: (BuildContext _, double hauteur, Widget? _) =>
                  SizedBox(height: hauteur),
            ),
            child: ListView.builder(
              controller: liste,
              itemCount: 200,
              itemBuilder: (BuildContext _, int i) => i == 0
                  ? const TextField()
                  : SizedBox(height: 40, child: Text('ligne $i')),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(champ);
      await tester.pump();
      await ouvrirClavier(tester, clavierDebout.clavier);
      liste.jumpTo(4000);
      await tester.pump();
      expect(find.byType(EditableText, skipOffstage: false), findsOneWidget);
      expect(champ, findsNothing);

      bandeau.value = 48;
      await images(tester);
      expect(liste.offset, 4000);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un panneau se ferme avec le champ ou l on ecrivait : la page '
        'prend sa place', (WidgetTester tester) async {
      vue(tester, const Size(1280, 800), EdgeInsets.zero);
      final ValueNotifier<bool> panneau = ValueNotifier<bool>(true);
      addTearDown(panneau.dispose);
      await tester.pumpWidget(
        hotePage(
          ValueListenableBuilder<bool>(
            valueListenable: panneau,
            builder: (BuildContext _, bool ouvert, Widget? page) => Row(
              children: <Widget>[
                if (ouvert)
                  const SizedBox(
                    width: 300,
                    child: Material(child: TextField()),
                  ),
                Expanded(child: page!),
              ],
            ),
            child: const PageShell(titre: 'Mon compte', child: Text('corps')),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(champ);
      await tester.pump();
      panneau.value = false;
      await images(tester);
      expect(tester.getSize(find.byType(PageShell)).width, 1280);
      expect(tester.takeException(), isNull);
    });

    for (final Rotation rotation in Rotation.values) {
      for (final (EcranClavier de, EcranClavier vers)
          in const <(EcranClavier, EcranClavier)>[
            (clavierDebout, clavierCouche),
            (clavierCouche, clavierDebout),
            // Une tablette : son clavier est plus haut couche.
            (
              (taille: tabletteDebout, clavier: 330),
              (taille: tabletteCouchee, clavier: 400),
            ),
            (
              (taille: tabletteCouchee, clavier: 400),
              (taille: tabletteDebout, clavier: 330),
            ),
          ]) {
        testWidgets('l appareil tourne de ${de.taille.width.toInt()} a '
            '${vers.taille.width.toInt()}, ${rotation.libelle} : le champ se '
            'voit toujours', (WidgetTester tester) async {
          await ecrire(tester, de);
          verifierLigneVisible(
            tester,
            champ,
            haut: 0,
            bas: de.taille.height - de.clavier,
          );
          await tourner(tester, vers, rotation: rotation);
          verifierLigneVisible(
            tester,
            champ,
            haut: 0,
            bas: vers.taille.height - vers.clavier,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
