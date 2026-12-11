// Lot SUPPORTS-ETAGERE (directeur, 11/11/2026 ; CAHIER-SALLE §7) : l'etagere
// des supports. L16 (refonte des espaces, 04/12/2026 ; salle/SPEC.md §8) : le
// dernier document en tete, une couverture ouvre le document pour
// l'enseignant seul ; plus de fiche, ni « Afficher », ni liste de pages.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/widgets/couverture_support.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/salle_enseignant/etagere_supports.dart';

import '../../capture/outil_capture.dart';
import '../../support/garde_interface.dart';

/// Ce que la salle a recu : les documents ouverts pour l'enseignant seul.
class _Rappels {
  final List<String> ouverts = <String>[];
}

List<SupportBibliotheque> _supportsDemo(
  _Rappels r, {
  int? arret,
  bool partage = false,
}) => <SupportBibliotheque>[
  SupportBibliotheque(
    id: 'coran',
    titre: t.salle.supports.coran,
    detail: arret != null
        ? t.cahierC1.onReprendPage(page: arret)
        : t.salle.supports.coranDetail,
    couverture: CouvertureRessource.coran(t.salle.supports.coran),
    onOuvrir: () => r.ouverts.add('coran'),
    pageArret: arret,
    partage: partage,
  ),
  SupportBibliotheque(
    id: 'lettres',
    titre: t.salle.etagere.demo.lettres,
    detail: t.salle.etagere.demo.lettresDetail,
    couverture: const CouvertureRessource(
      indexTeinte: 0,
      motif: MotifCouverture.lignes,
      monogramme: 'L',
      type: TypeRessource.texteStructure,
    ),
    aValider: true,
    repere: t.salle.etagere.etape(numero: 1),
  ),
  SupportBibliotheque(
    id: 'voyelles',
    titre: t.salle.etagere.demo.voyelles,
    detail: t.salle.etagere.demo.voyellesDetail,
    couverture: const CouvertureRessource(
      indexTeinte: 1,
      motif: MotifCouverture.arcs,
      monogramme: 'V',
      type: TypeRessource.texteStructure,
    ),
    aValider: true,
  ),
];

Future<void> _monter(
  WidgetTester tester,
  Widget etagere, {
  Size taille = const Size(360, 900),
  double texte = 1,
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: etagere),
      ),
      echelleTexte: texte,
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('l etagere montre une couverture par support, posee sur une '
      'planche, la mention « A valider » sur les demonstrations', (
    WidgetTester tester,
  ) async {
    final _Rappels r = _Rappels();
    await _monter(tester, EtagereSupports(supports: _supportsDemo(r)));
    expect(find.byType(CouvertureSupport), findsNWidgets(3));
    expect(find.text(t.salle.etagere.aValider), findsNWidgets(2));
    // La mention de la direction, autrefois sur la fiche, reste lisible sous
    // chaque demonstration (rien n'est perdu).
    expect(find.text(t.salle.etagere.aValiderDetail), findsNWidgets(2));
    // LISTES-1 : la recherche reste fermee sous huit supports, la loupe
    // l'ouvre.
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-recherche')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey<String>('bibliotheque-loupe')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-recherche')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('L16 : un toucher sur la couverture ouvre le document pour '
      'soi ; plus de fiche ni d « Afficher »', (WidgetTester tester) async {
    final _Rappels r = _Rappels();
    await _monter(tester, EtagereSupports(supports: _supportsDemo(r)));
    await tester.tap(
      find.byKey(const ValueKey<String>('bibliotheque-deplier-coran')),
    );
    await tester.pumpAndSettle();
    expect(r.ouverts, <String>['coran']);
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-fiche-coran')),
      findsNothing,
    );
    // Sans page retenue, pas de « dernier document » en tete.
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-dernier')),
      findsNothing,
    );
  });

  testWidgets('L16 : le dernier document en tete, « Ouvrir » a la page '
      'ou la classe s est arretee', (WidgetTester tester) async {
    final _Rappels r = _Rappels();
    await _monter(
      tester,
      EtagereSupports(supports: _supportsDemo(r, arret: 457)),
    );
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-dernier')),
      findsOneWidget,
    );
    expect(
      find.text(t.salle.etagere.dernierTitre(titre: t.salle.supports.coran)),
      findsOneWidget,
    );
    expect(find.text(t.salle.etagere.reprise(page: 457)), findsWidgets);
    await tester.tap(
      find.byKey(const ValueKey<String>('bibliotheque-ouvrir-coran')),
    );
    await tester.pumpAndSettle();
    expect(r.ouverts, <String>['coran']);
    verifierUnSeulBoutonPlein(tester);
  });

  testWidgets('L16 : la classe voit le document : « La classe voit la page »', (
    WidgetTester tester,
  ) async {
    final _Rappels r = _Rappels();
    await _monter(
      tester,
      EtagereSupports(supports: _supportsDemo(r, arret: 12, partage: true)),
    );
    expect(find.text(t.salle.etagere.classeVoit(page: 12)), findsWidgets);
  });

  testWidgets('un support qui ne s ouvre pas : sa couverture ne se touche '
      'pas, sa legende le dit', (WidgetTester tester) async {
    final _Rappels r = _Rappels();
    await _monter(tester, EtagereSupports(supports: _supportsDemo(r)));
    expect(
      find.byKey(const ValueKey<String>('bibliotheque-deplier-lettres')),
      findsNothing,
    );
    expect(find.text(t.salle.etagere.nonOuvrable), findsNWidgets(2));
  });

  testWidgets('etats : chargement (Skeleton), vide, erreur avec Reessayer, '
      'hors ligne', (WidgetTester tester) async {
    await _monter(
      tester,
      const EtagereSupports(
        supports: <SupportBibliotheque>[],
        etat: EtatEtagere.chargement,
      ),
    );
    expect(find.byType(Skeleton), findsWidgets);
    await _monter(
      tester,
      const EtagereSupports(supports: <SupportBibliotheque>[]),
    );
    expect(find.text(t.salle.etagere.vide), findsOneWidget);
    int relu = 0;
    await _monter(
      tester,
      EtagereSupports(
        supports: const <SupportBibliotheque>[],
        etat: EtatEtagere.erreur,
        onReessayer: () => relu++,
      ),
    );
    expect(find.text(t.salle.etagere.erreurTitre), findsOneWidget);
    await tester.tap(find.text(t.commun.reessayer));
    expect(relu, 1);
    await _monter(
      tester,
      const EtagereSupports(
        supports: <SupportBibliotheque>[],
        etat: EtatEtagere.horsLigne,
      ),
    );
    expect(find.text(t.salle.etagere.horsLigne), findsOneWidget);
  });

  for (final ThemeMode theme in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    testWidgets('320 points, texte x2, ${theme.name} : rien ne deborde, '
        'avec le dernier document', (WidgetTester tester) async {
      final _Rappels r = _Rappels();
      await _monter(
        tester,
        EtagereSupports(supports: _supportsDemo(r, arret: 42), onFermer: () {}),
        taille: const Size(320, 800),
        texte: 2,
        theme: theme,
      );
      expect(tester.takeException(), isNull);
      verifierUnSeulBoutonPlein(tester);
    });
  }
}
