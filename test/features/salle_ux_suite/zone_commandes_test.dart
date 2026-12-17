// SALLE-UX-SUITE-1216 (verificateur independant, 16/12/2026, defaut A) :
// masquees, les commandes de l'appel ne gardent une action (« Afficher les
// commandes de l'appel ») QUE sur la place de leurs zones (la barre, l'ile).
// Avant : un seul noeud couvrait tout l'ecran (0,0,390,844 ; 1280 aussi) ;
// sur le web, le moteur en fait une cible qui change tout toucher bref en
// action semantique : la page et les outils ne recevaient plus rien, et le
// lecteur d'ecran lisait l'ecran entier comme ce seul bouton.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/commandes_masquables.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';

import '../../capture/outil_capture.dart';
import '../../support/scene_salle.dart';

Rect _global(SemanticsNode n) {
  Rect r = n.rect;
  for (SemanticsNode? c = n; c != null; c = c.parent) {
    final Matrix4? m = c.transform;
    if (m != null) r = MatrixUtils.transformRect(m, r);
  }
  return r;
}

List<Rect> _noeudsAfficher() => <Rect>[
  for (final SemanticsNode n
      in find.semantics
          .byLabel(t.salle.seance.afficherCommandesAppel)
          .evaluate())
    _global(n),
];

void _tapSemantique(WidgetTester tester, Offset ou) => tester
    .binding
    .renderViews
    .first
    .owner!
    .semanticsOwner!
    .performActionAt(ou, SemanticsAction.tap);

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => CommandesMasquables.debugWeb = null);

  group('la vraie salle, web, semantiques actives', () {
    for (final (String role, Size taille, bool seul, Offset page)
        in <(String, Size, bool, Offset)>[
          ('teacher', const Size(390, 844), true, const Offset(195, 450)),
          ('student', const Size(390, 844), false, const Offset(195, 450)),
          ('student', const Size(1280, 800), false, const Offset(640, 400)),
        ]) {
      testWidgets('$role ${taille.width.toInt()} : le noeud a la place de la '
          'barre et de l ile, rien sur la page', (WidgetTester tester) async {
        CommandesMasquables.debugWeb = true;
        final SemanticsHandle h = tester.ensureSemantics();
        await monterScene(tester, role: role, taille: taille, seul: seul);
        await tester.pump(AppMouvement.masquageSalle);
        await tester.pump(const Duration(seconds: 1));
        expect(commandesVisibles(tester), isFalse);
        final List<Rect> noeuds = _noeudsAfficher();
        expect(noeuds, isNotEmpty);
        final List<Rect> zones = <Rect>[
          for (final Element e in find.byType(ZoneCommandes).evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        for (final Rect n in noeuds) {
          // Chaque noeud est exactement la place d'une zone.
          expect(
            zones.any(
              (Rect z) =>
                  (z.topLeft - n.topLeft).distance < 0.5 &&
                  (z.bottomRight - n.bottomRight).distance < 0.5,
            ),
            isTrue,
            reason: '$n hors des zones $zones',
          );
          expect(n.contains(page), isFalse);
          expect(
            n.width * n.height,
            lessThan(taille.width * taille.height / 4),
          );
        }
        // Une action semantique sur la page n'est pas l'action des commandes :
        // elles restent masquees.
        _tapSemantique(tester, page);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(commandesVisibles(tester), isFalse);
        // Sur la barre, elle les ramene.
        _tapSemantique(tester, noeuds.last.center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(commandesVisibles(tester), isTrue);
        expect(_noeudsAfficher(), isEmpty);
        h.dispose();
      });
    }
  });

  testWidgets('composant : hors de la zone, le contenu garde ses touchers et '
      'son action ; une zone dans une zone ne compte pas', (
    WidgetTester tester,
  ) async {
    CommandesMasquables.debugWeb = true;
    final SemanticsHandle h = tester.ensureSemantics();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    int toucherContenu = 0;
    int actionContenu = 0;
    int bouton = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: CommandesMasquables(
          delai: const Duration(seconds: 1),
          libelleAfficher: 'Afficher',
          contenu: Semantics(
            button: true,
            label: 'Page',
            onTap: () => actionContenu++,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () => toucherContenu++,
              child: const SizedBox.expand(),
            ),
          ),
          // Une couche des commandes plein ecran, comme au telephone.
          commandes: SizedBox(
            width: 400,
            height: 800,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ZoneCommandes(
                child: SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ZoneCommandes(
                    child: GestureDetector(
                      onTap: () => bouton++,
                      child: const Text('Micro'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    final List<Rect> noeuds = <Rect>[
      for (final SemanticsNode n
          in find.semantics.byLabel('Afficher').evaluate())
        _global(n),
    ];
    expect(noeuds, <Rect>[const Rect.fromLTRB(0, 740, 400, 800)]);
    // L'action du contenu, hors de la zone.
    _tapSemantique(tester, const Offset(200, 300));
    await tester.pump();
    expect(actionContenu, 1);
    // Le toucher du contenu passe (les commandes reviennent au toucher, le
    // contact n'est pas consomme).
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(toucherContenu, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    // Sur la zone : les commandes reviennent, le bouton cache n'agit pas.
    _tapSemantique(tester, const Offset(200, 770));
    await tester.pump();
    expect(bouton, 0);
    expect(find.semantics.byLabel('Afficher'), findsNothing);
    h.dispose();
  });
}
