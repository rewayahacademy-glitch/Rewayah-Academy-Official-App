// Le Coran sur une tablette et un ordinateur (directeur, 24/12/2026 : « pour
// chaque appareil, les elements doivent etre dessines pour cet appareil, pas
// adaptes… surtout pour les tablettes »).
//
// Le lecteur est monte par le VRAI routeur dans la vraie coquille de l'eleve (la
// navigation prend sa place), avec les vraies polices.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/widgets/bouton_icone.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../router/support_routeur.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/ecrans_larges.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;

Future<void> _ouvrir(
  WidgetTester tester,
  Size taille, {
  ModeRenduCoran? mode,
}) async {
  final SessionState session = sessionActive(AppRole.student);
  await monterRouteur(
    tester,
    Routes.eleveCoran,
    source: FausseSourceSession(session),
    taille: taille,
    planFil: planFilPour(session),
    surcharges: <Override>[
      ...mode == null
          ? surchargesMadina15(page: 293)
          : surchargesMadina15(page: 293, mode: mode),
      portNavigationCoranProvider.overrideWithValue(FauxNavigationCoran()),
    ],
  );
}

/// Les pages du Coran sous les yeux.
List<int> _pages(WidgetTester tester) => <int>[
  for (final PageMadina15 p in tester.widgetList<PageMadina15>(
    find.byType(PageMadina15).hitTestable(),
  ))
    p.vue.numero,
]..sort();

void main() {
  servirLeTexteDuCoran();
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });

  for (final (Size taille, bool deux) in const <(Size, bool)>[
    (tabletteDebout, false),
    (tabletteCouchee, true),
    (ordinateur, true),
    (grandOrdinateur, true),
  ]) {
    testWidgets('$taille : « Deux pages » n est offert que si deux pages se '
        'montrent vraiment', (WidgetTester tester) async {
      await _ouvrir(tester, taille);
      expect(
        find.text(t.tc.coran.modes.deuxPages),
        deux ? findsOneWidget : findsNothing,
      );
      expect(_pages(tester), deux ? <int>[293, 294] : <int>[293]);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (Size taille, bool enMots) in const <(Size, bool)>[
    (tabletteDebout, false),
    (tabletteCouchee, false),
    (ordinateur, false),
    (grandOrdinateur, true),
  ]) {
    testWidgets('$taille, lecture agrandie : chaque choix tient sur une ligne, '
        'le reglage de taille lui laisse la place', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, taille, mode: ModeRenduCoran.versetAgrandi);
      final Finder choix = find.byKey(MushafPage.choixModeKey);
      verifierAucunMotCoupe(tester, choix);
      // Une rangee de cibles : jamais un libelle sur deux lignes.
      expect(tester.getSize(choix).height, lessThan(64));
      expect(
        find.byKey(MushafPage.agrandirKey),
        enMots ? findsNothing : findsOneWidget,
      );
      if (!enMots) {
        for (final Key cle in <Key>[
          MushafPage.reduireKey,
          MushafPage.agrandirKey,
        ]) {
          final Size bouton = tester.getSize(find.byKey(cle));
          expect(bouton.width, greaterThanOrEqualTo(48));
          expect(bouton.height, greaterThanOrEqualTo(48));
          expect(
            tester.widget<BoutonIcone>(find.byKey(cle)).libelle,
            isNotEmpty,
          );
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final Size taille in const <Size>[tabletteDebout, tabletteCouchee]) {
    testWidgets('$taille, lecture agrandie : la page se tourne au doigt, la '
        'suivante vient de la gauche', (WidgetTester tester) async {
      await _ouvrir(tester, taille, mode: ModeRenduCoran.versetAgrandi);
      String entete() => tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(MushafPage.enteteKey),
              matching: find.byType(Text),
            ),
          )
          .map((Text x) => x.data ?? '')
          .join(' | ');
      expect(entete(), contains('293'));
      await tester.fling(
        find.byType(FeuilletageDesModes),
        const Offset(300, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(entete(), contains('294'));
      await tester.tap(find.bySemanticsLabel(t.eleve.coran.pagePrecedente));
      await tester.pumpAndSettle();
      expect(entete(), contains('293'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'ordinateur, lecture agrandie : la souris garde la selection du texte',
    (WidgetTester tester) async {
      await _ouvrir(tester, ordinateur, mode: ModeRenduCoran.versetAgrandi);
      expect(find.byType(FeuilletageDesModes), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
