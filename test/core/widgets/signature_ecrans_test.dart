// BRAND-ORN-1 : la signature de la marque. (1) Elle est affirmee : une fois au
// pied de l'accueil de l'eleve, petite et a l'opacite fixee. Le demarrage ne
// la porte plus depuis la PR 2 du parcours d'entree (25/10/2026) : logo et
// porte sur la surface de marque. (2) Rien ne deborde : a 320 points de large
// et texte x2.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/priere/service_priere.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/etats_routeur.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_entree.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_pleine.dart';
import 'package:rewayah_academy/core/widgets/ornement_marque.dart';
import 'package:rewayah_academy/core/widgets/porte_lumiere.dart';
import 'package:rewayah_academy/features/accueil_eleve/accueil_eleve_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';

final DateTime _horloge = DateTime(2026, 9, 8, 17);

List<Override> _surcharges() => <Override>[
  servicePlanningProvider.overrideWithValue(FauxServicePlanning()),
  servicePriereProvider.overrideWithValue(FauxServicePriere()),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
];

Future<void> _monterDemarrage(
  WidgetTester tester, {
  Size taille = const Size(390, 844),
  double echelle = 1,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      const EcranDemarrage(),
      echelleTexte: echelle,
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(FausseSourceSession()),
      ],
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _monterAccueil(
  WidgetTester tester, {
  Size taille = const Size(390, 844),
  double echelle = 1,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      AccueilElevePage(horloge: () => _horloge),
      surcharges: _surcharges(),
      echelleTexte: echelle,
    ),
  );
  await stabiliser(tester);
}

void _signatureUnique(WidgetTester tester) {
  expect(find.byType(OrnementMarque), findsOneWidget);
  final OrnementMarque o = tester.widget(find.byType(OrnementMarque));
  expect(o.taille, TailleOrnement.petit);
  expect(o.variante, VarianteOrnement.plein);
  expect(o.opacite, OrnementMarque.opaciteSignature);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('(1) la signature est affirmee', () {
    testWidgets(
      'au demarrage : plus de signature ni d indicateur (PR 2, 25/10/2026)',
      (WidgetTester tester) async {
        await _monterDemarrage(tester);
        expect(find.byType(OrnementMarque), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        // C6-CHARGEMENT (03/12/2026) : Praxis devant la porte, plus le
        // logo seul ni la porte du logo.
        expect(find.byType(PorteLumiere), findsNothing);
        expect(find.byKey(EcranDemarrage.cleScene), findsOneWidget);
      },
    );

    testWidgets('a l accueil de l eleve : une signature, au pied du contenu', (
      WidgetTester tester,
    ) async {
      await _monterAccueil(tester);
      _signatureUnique(tester);
      // Au pied : sous tous les blocs de contenu, jamais entre deux.
      final Rect signature = tester.getRect(find.byType(OrnementMarque));
      final Iterable<Element> textes = find.byType(Text).evaluate();
      expect(textes, isNotEmpty);
      for (final Element texte in textes) {
        final Rect r = tester.getRect(
          find.byElementPredicate((Element e) => e == texte),
        );
        expect(r.bottom, lessThanOrEqualTo(signature.top + 0.5));
      }
      final Rect corps = tester.getRect(find.byType(AccueilElevePage));
      expect(signature.center.dx, closeTo(corps.center.dx, 1));
    });

    testWidgets('la signature ne porte ni texte ni semantique', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle poignee = tester.ensureSemantics();
      await _monterAccueil(tester);
      expect(
        find.descendant(
          of: find.byType(OrnementMarque),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
      expect(tester.getSemantics(find.byType(OrnementMarque)).label, isEmpty);
      poignee.dispose();
    });
  });

  group('(2) a 320 points, texte x2 : aucun debordement', () {
    const Size etroit = Size(320, 568);

    testWidgets('demarrage', (WidgetTester tester) async {
      await _monterDemarrage(tester, taille: etroit, echelle: 2);
      expect(tester.takeException(), isNull);
      final Rect porte = tester.getRect(
        find.byKey(const ValueKey<String>('scene-pleine-titre')),
      );
      expect(porte.left, greaterThanOrEqualTo(0));
      expect(porte.right, lessThanOrEqualTo(etroit.width));
      expect(porte.bottom, lessThanOrEqualTo(etroit.height));
      // Le pied mesure (texte x2), le logo et Praxis ont glisse au-dessus.
      await tester.pump(const Duration(seconds: 1));
      // Praxis entier dans l'ecran : les quatre coins de son dessin (la boite
      // du SVG de l'ouverture, toque et pompon compris).
      final ScenePleinePraxisState scene = tester.state(
        find.byType(ScenePleinePraxis),
      );
      final Theatre th = scene.regie.th;
      final Rect praxis = Rect.fromPoints(
        th.versEcran(const Offset(-14, -13)),
        th.versEcran(const Offset(214, 210)),
      );
      for (final Offset coin in <Offset>[
        praxis.topLeft,
        praxis.topRight,
        praxis.bottomLeft,
        praxis.bottomRight,
      ]) {
        expect(coin.dx, inInclusiveRange(0, etroit.width), reason: '$coin');
        expect(coin.dy, inInclusiveRange(0, etroit.height), reason: '$coin');
      }
      // ECRAN-CHARGEMENT-LOGO (directeur, 16/12/2026 : « RIEN SUR LE
      // LOGO ») : le logo seul en haut, Praxis entierement dessous, puis la
      // phrase.
      final Rect logo = tester.getRect(find.byKey(cleLogoScene));
      expect(logo.left, greaterThanOrEqualTo(0));
      expect(logo.right, lessThanOrEqualTo(etroit.width));
      // La boite du logo porte sa zone de protection (un quart de la hauteur
      // du dessin de chaque cote) : le dessin en occupe 1 / 1,5.
      final Rect dessin = logo.deflate(logo.height / 6);
      expect(dessin.bottom, lessThan(praxis.top));
      expect(th.piedPraxis.dy, lessThanOrEqualTo(porte.top + 1));
    });

    testWidgets('accueil de l eleve', (WidgetTester tester) async {
      await _monterAccueil(tester, taille: etroit, echelle: 2);
      expect(tester.takeException(), isNull);
      _signatureUnique(tester);
      final Rect signature = tester.getRect(find.byType(OrnementMarque));
      expect(signature.left, greaterThanOrEqualTo(0));
      expect(signature.right, lessThanOrEqualTo(etroit.width));
      // L'accueil defile : la signature, au pied, se trouve en faisant defiler.
      await tester.ensureVisible(find.byType(OrnementMarque));
      await stabiliser(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
