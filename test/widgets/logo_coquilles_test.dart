// LOGO-APP (10/10/2026) : ou le logo apparait, et seulement la.
//
// - coquille des roles (NavShell) : logo horizontal en tete de la barre
//   laterale (bureau), symbole en tete du rail (tablette), rien sur telephone
//   (la barre basse n'est pas un en-tete) ; un seul par ecran ; il ramene a
//   l'accueil du role ; au debut de ligne, aussi en arabe ;
// - coquille admin : horizontal (barre laterale, tiroir), symbole (rail),
//   rien dans la barre mobile ;
// - connexion : logo horizontal blanc centre en haut (25/10/2026 ;
//   le demarrage anime, PR 2 du parcours d'entree, remplace « aucun logo » du
//   10/10) ;
// - demarrage (C6-CHARGEMENT, 03/12/2026) : logo vertical sous Praxis, au
//   meme endroit que l'ouverture HTML (web/index.html).

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/etats_routeur.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_entree.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_pleine.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/brand_logo.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:rewayah_academy/features/connexion/coquille_praxis.dart';

import '../support/harnais.dart';
import '../support/hote_theme.dart';
import '../support/logo.dart';

Future<void> _monterNav(
  WidgetTester tester, {
  required Size taille,
  TextDirection direction = TextDirection.ltr,
  Brightness luminosite = Brightness.light,
  void Function(String chemin)? onAller,
}) async {
  fixerVue(tester, taille);
  await tester.pumpWidget(
    ProviderScope(
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, luminosite),
          builder: (BuildContext context, Widget? app) =>
              Directionality(textDirection: direction, child: app!),
          home: Scaffold(
            body: NavShell(
              destinations: destinationsPour(
                role: AppRole.teacher,
                mode: InterfaceMode.standard,
              ),
              indexActif: 1,
              onAller: onAller ?? (String _) {},
              child: const SizedBox.expand(key: Key('contenu')),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('coquille des roles', () {
    testWidgets('bureau : un seul logo horizontal, lien vers l accueil', (
      WidgetTester tester,
    ) async {
      final List<String> allers = <String>[];
      await _monterNav(tester, taille: vueBureau, onAller: allers.add);
      expect(find.byType(BrandLogo), findsOneWidget);
      expect(logoRendu(VarianteLogo.horizontal), findsOneWidget);
      await tester.tap(find.byType(BrandLogo));
      expect(allers, <String>[
        destinationsPour(
          role: AppRole.teacher,
          mode: InterfaceMode.standard,
        ).first.chemin,
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bureau sombre : meme violet de marque', (
      WidgetTester tester,
    ) async {
      await _monterNav(tester, taille: vueBureau, luminosite: Brightness.dark);
      expect(
        tester.renderObject<RenduLogo>(find.byType(LogoPeint)).couleur,
        BrandLogo.couleur(FondLogo.page),
      );
    });

    testWidgets('tablette : le symbole seul, en tete du rail', (
      WidgetTester tester,
    ) async {
      await _monterNav(tester, taille: vueTablette);
      expect(find.byType(BrandLogo), findsOneWidget);
      expect(logoRendu(VarianteLogo.symbole), findsOneWidget);
      expect(
        tester.renderObject<RenduLogo>(find.byType(LogoPeint)).hauteurDessin,
        greaterThanOrEqualTo(BrandLogo.minimumSymbole),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('telephone : aucun logo dans la barre basse', (
      WidgetTester tester,
    ) async {
      await _monterNav(tester, taille: vueMobile);
      expect(find.byType(BrandLogo), findsNothing);
    });

    testWidgets('arabe : le logo reste au debut de ligne (a droite)', (
      WidgetTester tester,
    ) async {
      await _monterNav(tester, taille: vueBureau, direction: TextDirection.rtl);
      final Rect logo = tester.getRect(logoRendu(VarianteLogo.horizontal));
      final Rect colonne = tester.getRect(
        find.byKey(NavShell.barreLateraleKey),
      );
      final Rect bouton = tester.getRect(find.byKey(NavShell.boutonRepliKey));
      // La colonne est a droite ; NAV-REFONTE etape 3 (maquette Panneau du
      // 09/11) : le bouton du panneau ouvre la ligne, a son bord droit, et le
      // logo le suit, a sa gauche, jamais retourne.
      expect(colonne.right, vueBureau.width);
      expect(bouton.center.dx, greaterThan(logo.center.dx));
      expect(logo.right, greaterThan(colonne.center.dx));
      expect(logo.right, lessThanOrEqualTo(bouton.left));
    });
  });

  group('coquille admin', () {
    Widget shell(void Function(String) onAller) => AdminShell(
      domaines: domainesAdmin(voitDirection: true),
      domaineActif: AdminDomaine.accueil,
      onAller: onAller,
      onCompte: () {},
      child: const PageShell(child: SizedBox()),
    );

    testWidgets('barre laterale : horizontal, lien vers l accueil admin', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, vueBureau);
      final List<String> allers = <String>[];
      await tester.pumpWidget(hote(shell(allers.add)));
      await tester.pump();
      expect(find.byType(BrandLogo), findsOneWidget);
      expect(logoRendu(VarianteLogo.horizontal), findsOneWidget);
      await tester.tap(find.byType(BrandLogo));
      expect(allers, <String>[Routes.admin]);
    });

    testWidgets('telephone : rien dans la barre, horizontal dans le tiroir', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, vueMobile);
      final List<String> allers = <String>[];
      await tester.pumpWidget(hote(shell(allers.add)));
      await tester.pump();
      expect(find.byType(BrandLogo), findsNothing);
      await tester.tap(find.bySemanticsLabel(t.nav.admin.menu));
      await tester.pumpAndSettle();
      expect(find.byType(BrandLogo), findsOneWidget);
      expect(logoRendu(VarianteLogo.horizontal), findsOneWidget);
      await tester.tap(find.byType(BrandLogo));
      await tester.pumpAndSettle();
      expect(allers, <String>[Routes.admin]);
      expect(find.byKey(AdminShell.tiroirKey), findsNothing);
    });
  });

  for (final Size vue in <Size>[const Size(320, 640), vueBureau]) {
    testWidgets('connexion : la porte du logo dans la scene de Praxis, '
        'la marque annoncee (${vue.width} px)', (WidgetTester tester) async {
      // ENTREE-PRAXIS (directeur, 20/11/2026, maquette « Praxis vous
      // accueille » confirmee) : la page d'entree n'a plus de logo horizontal
      // en tete (decision du 25/10/2026, remplacee) ; le symbole du logo est
      // la porte de la scene, d'ou sort Praxis. La marque reste annoncee par
      // son nom, une fois.
      fixerVue(tester, vue);
      await tester.pumpWidget(
        hoteTheme(
          const ConnexionPage(),
          defilant: false,
          surcharges: <Override>[
            serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
          ],
        ),
      );
      await tester.pump(AppMouvement.entreeIllustration);
      expect(find.byKey(const ValueKey<String>('entree-logo')), findsNothing);
      expect(find.byType(BrandLogo), findsNothing);
      expect(find.bySemanticsLabel(t.commun.marque), findsOneWidget);
      // La porte : en haut et au centre de la page (telephone) ; dans la
      // zone laissee libre par la carte du formulaire (bureau).
      final Rect porte = tester
          .state<CoquillePraxisState>(find.byType(CoquillePraxis))
          .regie
          .th
          .geo
          .logo;
      expect(porte.top, lessThan(vue.height / 4));
      if (vue.width >= 840) {
        expect(porte.right, lessThan(vue.width - largeurCarteEntree));
      } else {
        expect(porte.center.dx, closeTo(vue.width / 2, vue.width * 0.1));
      }
      expect(tester.takeException(), isNull);
    });
  }

  // C6-CHARGEMENT (directeur, 03/12/2026 ; DECISION-ANTI-GENERIQUE du
  // 03/12/2026 : le logo reste a sa place sur les ecrans de chargement) : le
  // demarrage montre Praxis devant la porte ET le logo vertical, au meme
  // endroit que l'ouverture HTML ; Praxis ne le recouvre pas.
  for (final Size taille in const <Size>[
    Size(412, 915),
    Size(1280, 800),
    Size(915, 412),
  ]) {
    for (final Brightness eclat in Brightness.values) {
      // Compare Flutter a `mesuresOuverture` ; que la page HTML fasse le
      // meme calcul, c'est `ouverture_geometrie_test` qui le prouve (sa
      // transcription de `placer()`, ligne a ligne).
      testWidgets(
        'demarrage : le logo vertical a la place de mesuresOuverture, '
        '$taille ${eclat.name}',
        (WidgetTester tester) async {
          fixerVue(tester, taille);
          await tester.pumpWidget(
            hoteTheme(
              const EcranDemarrage(),
              defilant: false,
              luminosite: eclat,
              surcharges: <Override>[
                sourceSessionProvider.overrideWithValue(FausseSourceSession()),
              ],
            ),
          );
          await tester.pump();
          final Finder logo = find.descendant(
            of: find.byType(EcranDemarrage),
            matching: find.byType(BrandLogo),
          );
          expect(logo, findsOneWidget);
          final BrandLogo l = tester.widget(logo);
          expect(l.variante, VarianteLogo.vertical);
          // README du logo : violet sur fond clair, blanc sur fond sombre.
          expect(
            l.fond,
            eclat == Brightness.dark ? FondLogo.violet : FondLogo.page,
          );
          final Rect page = tester.getRect(find.byType(EcranDemarrage));
          final ({
            Offset pied,
            Rect logo,
            double largeur,
            double cielHaut,
            double cielBas,
          })
          m = mesuresOuverture(
            page.size,
            // La reserve reelle du pied (la phrase peut tenir sur deux lignes
            // dans la police des tests) ; qu'elle soit celle de la page, c'est
            // le test « reserve reelle = reserve de placer() ».
            reserve: tester
                .state<ScenePleinePraxisState>(find.byType(ScenePleinePraxis))
                .reserveCible,
          );
          // Le dessin, zone de protection retiree, est la ou l'ouverture HTML
          // pose le fichier du logo.
          final Rect boite = tester.getRect(logo);
          final Rect dessin = boite.deflate(
            l.hauteur * BrandLogo.zoneProtection,
          );
          expect(dessin.left, closeTo(m.logo.left, 1));
          expect(dessin.top, closeTo(m.logo.top, 1));
          expect(dessin.width, closeTo(m.logo.width, 1));
          expect(dessin.height, closeTo(m.logo.height, 1));
          // Praxis, au repos de sa pose, a les pieds et la largeur de
          // l'ouverture HTML, au-dessus du logo, sans le toucher.
          final ScenePleinePraxisState scene = tester.state(
            find.byType(ScenePleinePraxis),
          );
          final Offset pied = scene.regie.th.piedPraxis;
          expect(pied.dx, closeTo(m.pied.dx, 1));
          expect(pied.dy, closeTo(m.pied.dy, 1));
          expect(scene.regie.th.largeurPraxis, closeTo(m.largeur, 1));
          // ECRAN-CHARGEMENT-LOGO (directeur, 16/12/2026 : « j'ai bien dit
          // RIEN SUR LE LOGO ») : le logo seul en haut, Praxis dessous ; la
          // boite de son dessin, lumiere, mains et pieds compris, 64 points
          // au moins sous le logo ; ses mots restent sous le logo.
          expect(pied.dy, greaterThan(dessin.bottom));
          final Rect praxis = Rect.fromPoints(
            scene.regie.th.versEcran(const Offset(-14, -13)),
            scene.regie.th.versEcran(const Offset(214, 210)),
          );
          expect(praxis.overlaps(dessin), isFalse);
          expect(praxis.top - dessin.bottom, greaterThanOrEqualTo(64 - 1));
          expect(scene.regie.th.plafondMots, closeTo(m.logo.bottom + 16, 1));
          // Aucune etincelle ne monte vers le logo.
          scene.regie.th.etincelle();
          expect(scene.regie.th.etincelles, isEmpty);
          // Rien ne va vers la porte invisible (16/12/2026) : ni la lumiere,
          // ni les etincelles, ni les mots (Theatre.sansPorte).
          expect(scene.regie.th.sansPorte, isTrue);
          expect(scene.regie.th.eclairage.dir, const Offset(0, -1));
          expect(
            scene.regie.th.cibleEtincelles.dy,
            lessThan(scene.regie.th.versEcran(const Offset(100, 0)).dy),
          );
          // Ni porte ni route derriere lui (« l'animation de Praxis qui sort
          // du logo et arrive » est retiree de l'ecran de chargement) ; la
          // page de connexion garde la sienne (test plus haut).
          await tester.pump(const Duration(seconds: 2));
          expect(
            find.descendant(
              of: find.byType(EcranDemarrage),
              matching: find.byWidgetPredicate(
                (Widget w) => w is CustomPaint && w.painter is DecorPeintre,
              ),
            ),
            findsNothing,
          );
        },
      );
    }
  }

  test('ouverture HTML : le vrai fichier du logo vertical, et Rewayah', () {
    final String page = File('web/index.html').readAsStringSync();
    final String fichier = File('assets/brand/logo/violet/logo-vertical.svg')
        .readAsStringSync();
    // Chaque trace du fichier, octet pour octet.
    final List<String> traces = RegExp(r'<path d="[^"]+" fill="#8652E6"/>')
        .allMatches(fichier)
        .map((RegExpMatch m) => m.group(0)!)
        .toList();
    expect(traces.length, greaterThan(10));
    for (final String trace in traces) {
      expect(page.contains(trace), isTrue);
    }
    expect(page.contains('id="ouverture-logo"'), isTrue);
    expect(page.contains('aria-label="Ouverture de Rewayah"'), isTrue);
    expect(
      page.contains(
        "ouverture.setAttribute('aria-label', arabe ? 'جارٍ فتح Rewayah' : 'Opening Rewayah');",
      ),
      isTrue,
    );
  });

  // Revue du 04/12/2026, trois defauts du passage de la page a Flutter.
  Future<void> monterDemarrage(
    WidgetTester tester, {
    double echelleTexte = 1,
    bool sansSafeArea = false,
  }) async {
    final List<Override> surcharges = <Override>[
      sourceSessionProvider.overrideWithValue(FausseSourceSession()),
    ];
    if (!sansSafeArea) {
      await tester.pumpWidget(
        hoteTheme(
          const EcranDemarrage(),
          defilant: false,
          echelleTexte: echelleTexte,
          surcharges: surcharges,
        ),
      );
      return;
    }
    // Comme l'application : aucune SafeArea au-dessus de l'ecran.
    await tester.pumpWidget(
      ProviderScope(
        overrides: surcharges,
        child: TranslationProvider(
          child: MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            builder: (BuildContext contexte, Widget? enfant) => MediaQuery(
              data: MediaQuery.of(contexte)
                  .copyWith(textScaler: TextScaler.linear(echelleTexte)),
              child: enfant!,
            ),
            home: const EcranDemarrage(),
          ),
        ),
      ),
    );
  }

  Rect dessinLogo(WidgetTester tester) {
    final Finder f = find.byKey(cleLogoScene);
    final BrandLogo l = tester.widget(f);
    return tester.getRect(f).deflate(l.hauteur * BrandLogo.zoneProtection);
  }

  // La reserve de `placer()` (web/index.html), transcrite : le pied de la
  // page mesure la barre (4), l'ecart (12), la phrase (1,5 x 16 points par
  // ligne, en rem : elle suit la taille du texte) et son bord, 64 au moins.
  double reservePlacer(double zone, double echelle, int lignes) => math.max(
    64,
    4 + 12 + 1.5 * 16 * echelle * lignes + math.max(24, zone + 8),
  );

  // Revue finale du 04/12/2026 : la reserve REELLE de la scene (celle vers
  // laquelle elle va) est celle de la page, avec ou sans zone sure, texte a
  // 100 % et a 200 % ; la phrase est a 24 ou 42 du bord ; le logo et Praxis
  // a la place de mesuresOuverture pour cette reserve ; rien ne glisse.
  for (final double zone in const <double>[0, 34]) {
    for (final double echelle in const <double>[1, 2]) {
      for (final Size taille in const <Size>[Size(390, 844), Size(1280, 800)]) {
        testWidgets('reserve reelle = reserve de placer(), zone $zone, texte '
            'x$echelle, $taille', (WidgetTester tester) async {
          fixerVue(tester, taille);
          tester.view.padding = FakeViewPadding(bottom: zone);
          tester.view.viewPadding = FakeViewPadding(bottom: zone);
          await monterDemarrage(
            tester,
            sansSafeArea: true,
            echelleTexte: echelle,
          );
          final ScenePleinePraxisState scene = tester.state(
            find.byType(ScenePleinePraxis),
          );
          // La premiere image : l'estimation, deja la bonne reserve.
          final double premiere = scene.reserveCible;
          await tester.pump();
          final Rect titre = tester.getRect(
            find.byKey(const ValueKey<String>('scene-pleine-titre')),
          );
          final int lignes = (titre.height / (1.5 * 16 * echelle)).round();
          final double attendue = reservePlacer(zone, echelle, lignes);
          expect(scene.reserveCible, closeTo(attendue, 0.5));
          expect(premiere, closeTo(attendue, 0.5));
          final double bord = zone == 0 ? 24 : 42;
          final double? piedHaut = piedHautOuverture(taille, attendue);
          if (piedHaut == null) {
            expect(taille.height - titre.bottom, closeTo(bord, 0.5));
          } else {
            // ECRAN-CHARGEMENT-1216 : le pied suit le logo (24 points, puis
            // la place de la barre) dans le bloc centre, la phrase toujours
            // hors de la zone sure.
            expect(
              titre.top,
              closeTo(piedHaut + PiedScenePraxis.placeBarre, 0.5),
            );
            expect(taille.height - titre.bottom, greaterThanOrEqualTo(bord));
          }
          final ({
            Offset pied,
            Rect logo,
            double largeur,
            double cielHaut,
            double cielBas,
          })
          m = mesuresOuverture(taille, reserve: attendue);
          final Rect logo = dessinLogo(tester);
          expect(logo.top, closeTo(m.logo.top, 1));
          expect(scene.regie.th.piedPraxis.dy, closeTo(m.pied.dy, 1));
          await tester.pump(const Duration(seconds: 1));
          expect(dessinLogo(tester).top, closeTo(logo.top, 0.5));
        });
      }
    }
  }

  for (final double zone in const <double>[0, 34]) {
    testWidgets('paysage 740x360, zone sure de $zone, attente longue : le '
        'pied hors de la zone, Praxis ne le touche pas', (
      WidgetTester tester,
    ) async {
      fixerVue(tester, const Size(740, 360));
      tester.view.padding = FakeViewPadding(bottom: zone);
      tester.view.viewPadding = FakeViewPadding(bottom: zone);
      await monterDemarrage(tester, sansSafeArea: true);
      await tester.pump();
      await tester.pump(AppDelais.chargementProlonge);
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      final Rect titre = tester.getRect(
        find.byKey(const ValueKey<String>('scene-pleine-titre')),
      );
      // Seconde reprise du pilote (04/12/2026) : a l'attente longue, la
      // phrase, 16 points, puis « Recharger » dessous, comme l'ouverture
      // HTML ; c'est le bas du bouton, l'element le plus bas du pied, qui est
      // a 24 ou 42 du bord.
      final Rect bouton = tester.getRect(
        find.descendant(
          of: find.byType(PiedScenePraxis),
          matching: find.byType(ActionPrincipale),
        ),
      );
      expect(bouton.top - titre.bottom, closeTo(16, 0.5));
      // ECRAN-CHARGEMENT-LOGO : le pied est dans le bloc centre, jamais
      // dans la zone sure.
      expect(
        360 - bouton.bottom,
        greaterThanOrEqualTo((zone == 0 ? 24 : 42) - 0.5),
      );
      final Rect zonePied = tester.getRect(find.byType(PiedScenePraxis));
      final Theatre th = tester
          .state<ScenePleinePraxisState>(find.byType(ScenePleinePraxis))
          .regie
          .th;
      final Rect praxis = Rect.fromPoints(
        th.versEcran(const Offset(-14, -13)),
        th.versEcran(const Offset(214, 210)),
      );
      expect(praxis.bottom, lessThanOrEqualTo(zonePied.top));
      expect(praxis.top, greaterThanOrEqualTo(0));
      expect(praxis.overlaps(dessinLogo(tester)), isFalse);
    });
  }

  testWidgets('texte x2 : la premiere image mesure deja le pied, rien ne '
      'glisse ensuite', (WidgetTester tester) async {
    fixerVue(tester, const Size(412, 915));
    await monterDemarrage(tester, echelleTexte: 2);
    final Rect premiere = dessinLogo(tester);
    final ScenePleinePraxisState scene = tester.state(
      find.byType(ScenePleinePraxis),
    );
    final double pied = scene.regie.th.piedPraxis.dy;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(dessinLogo(tester).top, closeTo(premiere.top, 0.5));
    expect(scene.regie.th.piedPraxis.dy, closeTo(pied, 0.5));
    // Et le logo est bien au-dessus de la phrase, agrandie.
    final Rect titre = tester.getRect(
      find.byKey(const ValueKey<String>('scene-pleine-titre')),
    );
    expect(premiere.bottom, lessThanOrEqualTo(titre.top));
  });

  for (final Size taille in const <Size>[
    Size(740, 360),
    Size(915, 412),
    Size(1280, 600),
  ]) {
    testWidgets('paysage bas $taille, attente longue : Praxis ne touche ni '
        'le message ni le bouton de relance', (WidgetTester tester) async {
      fixerVue(tester, taille);
      await monterDemarrage(tester);
      await tester.pump();
      await tester.pump(AppDelais.chargementProlonge);
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      final Finder pied = find.byType(PiedScenePraxis);
      final Rect zonePied = tester.getRect(pied);
      final ScenePleinePraxisState scene = tester.state(
        find.byType(ScenePleinePraxis),
      );
      final Theatre th = scene.regie.th;
      // La boite du dessin de Praxis (mains et pieds compris).
      final Rect praxis = Rect.fromPoints(
        th.versEcran(const Offset(-14, -13)),
        th.versEcran(const Offset(214, 210)),
      );
      expect(
        praxis.bottom,
        lessThanOrEqualTo(zonePied.top),
        reason: 'Praxis $praxis, pied $zonePied',
      );
      expect(praxis.top, greaterThanOrEqualTo(0));
      expect(praxis.overlaps(dessinLogo(tester)), isFalse);
    });
  }
}
