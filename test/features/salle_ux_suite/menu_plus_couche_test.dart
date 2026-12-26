// Telephone couche : « Plus » s'ouvrait presque vide, la video de l'enseignant
// ecrasait le menu (pilote, 25/12/2026). Tout le menu s'atteint, en defilant une
// seule liste. Depuis le tableau couche (directeur, 25/12/2026), sa video n'est
// plus sur la page du tout, « Plus » s'ouvre contre la bande de l'appel, et la
// bande de l'ecriture cede sa place le temps du menu.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/phrase_classe/port_phrase_classe.dart';
import 'package:rewayah_academy/features/salle_seance/bande_ecriture.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart'
    show BoutonAppel;
import 'package:rewayah_academy/features/salle_seance/panneau_bibliotheque_salle.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart';
import '../../support/salle_chrono.dart';

final Finder _menu = find.byKey(TiroirCommandesTelephone.cle);
final Finder _capsule = find.byType(CapsuleVideoTelephone);
final Finder _ecriture = find.byKey(BandeEcriture.cle);
final Finder _appel = find.byKey(BarreCommandesTelephone.cle);

/// Le serveur ouvre « Écrire à la classe ».
class _Ecrire implements PortPhraseClasse {
  const _Ecrire();

  @override
  Future<EtatPhraseClasse> lire(String seanceId) async =>
      const EtatPhraseClasse(peutEcrire: true);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// La seule zone du menu qui defile de haut en bas.
Finder get _defile => find.descendant(
  of: _menu,
  matching: find.byWidgetPredicate(
    (Widget w) => w is Scrollable && w.axis == Axis.vertical,
  ),
);

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final Size taille in const <Size>[
    Size(568, 320),
    Size(667, 375),
    Size(740, 360),
    Size(800, 360),
  ]) {
    for (final double echelle in const <double>[1, 1.3, 2]) {
      for (final AppLocale langue in const <AppLocale>[
        AppLocale.fr,
        AppLocale.ar,
      ]) {
        final String nom =
            '${taille.width.toInt()}, texte x$echelle, ${langue.languageCode}';
        testWidgets('enseignant : tout « Plus » s atteint ($nom)', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await monterSalleChrono(
            tester,
            role: 'teacher',
            taille: const Size(390, 844),
            echelleTexte: echelle,
            autres: <Override>[
              portPhraseClasseProvider.overrideWithValue(const _Ecrire()),
            ],
          );
          // La page est la ; on couche le telephone.
          tester.view.physicalSize = taille;
          await tester.pumpAndSettle();
          expect(_capsule, findsNothing);
          expect(_ecriture, findsOneWidget);
          await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(_menu, findsOneWidget);
          expect(_ecriture, findsNothing);
          expect(_defile, findsOneWidget);

          final Rect zone = tester.getRect(_defile);
          final Rect barre = tester.getRect(_appel);
          // De quoi montrer au moins une ligne entiere.
          expect(zone.height, greaterThanOrEqualTo(48 * echelle));
          expect(zone.top, greaterThanOrEqualTo(0));
          expect(zone.bottom, lessThanOrEqualTo(taille.height));
          expect(zone.overlaps(barre), isFalse);
          if (dossierCapture != null) {
            await capturerVue(
              tester,
              'plus-${taille.width.toInt()}-x$echelle-${langue.languageCode}',
            );
          }
          // Chaque geste du menu s'atteint entier, jusqu'au dernier document.
          for (final Finder ligne in <Finder>[
            find.byKey(const ValueKey<String>('bouton-ecrire-classe')),
            find.byKey(TiroirCommandesTelephone.cleRanger),
          ]) {
            await tester.scrollUntilVisible(ligne, 40, scrollable: _defile);
            await tester.pumpAndSettle();
            await Scrollable.ensureVisible(
              tester.element(ligne),
              alignment: 0.5,
            );
            await tester.pumpAndSettle();
            final Rect r = tester.getRect(ligne);
            expect(r.center.dy, inInclusiveRange(zone.top, zone.bottom));
            expect(ligne.hitTestable(), findsOneWidget);
          }
          final ScrollPosition fin = tester
              .state<ScrollableState>(_defile)
              .position;
          fin.jumpTo(fin.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(fin.extentAfter, 0);
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(PanneauSeance.cleReduire).first);
          await tester.pumpAndSettle();
          expect(_menu, findsNothing);
          expect(_ecriture, findsOneWidget);
        });
      }
    }
  }

  for (final Size taille in const <Size>[
    Size(568, 320),
    Size(667, 375),
    Size(740, 360),
    Size(800, 360),
    Size(840, 390),
  ]) {
    testWidgets('eleve : trois boutons, pas de « Plus » '
        '(${taille.width.toInt()})', (WidgetTester tester) async {
      await monterSalleChrono(
        tester,
        role: 'student',
        taille: const Size(390, 844),
      );
      tester.view.physicalSize = taille;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(BarreCommandesTelephone.clePlus), findsNothing);
      expect(find.byType(BoutonAppel), findsNWidgets(3));
    });
  }

  for (final Size taille in const <Size>[
    Size(568, 320),
    Size(667, 375),
    Size(740, 360),
    Size(800, 360),
  ]) {
    for (final double echelle in const <double>[1, 1.3, 2]) {
      testWidgets('enseignant : la feuille « Eleves » montre les eleves '
          '(${taille.width.toInt()}, texte x$echelle)', (
        WidgetTester tester,
      ) async {
        await monterSalleChrono(
          tester,
          role: 'teacher',
          taille: const Size(390, 844),
          echelleTexte: echelle,
        );
        tester.view.physicalSize = taille;
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(BarreCommandesTelephone.cleEleves),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(BarreCommandesTelephone.cleEleves));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_capsule, findsNothing);
        final Finder feuille = find.byKey(FeuilleElevesTelephone.cle);
        final Finder eleve = find.descendant(
          of: feuille,
          matching: find.text('Yasmine'),
        );
        await tester.ensureVisible(eleve.first);
        await tester.pumpAndSettle();
        expect(eleve.first.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(feuille).overlaps(tester.getRect(_appel)),
          isFalse,
        );
      });
    }
  }

  for (final double echelle in const <double>[1, 1.3, 2]) {
    testWidgets('enseignant, 840, texte x$echelle : la meme salle que sur un '
        'petit telephone, la Bibliotheque s ouvre avec ses documents', (
      WidgetTester tester,
    ) async {
      await monterSalleChrono(
        tester,
        role: 'teacher',
        taille: const Size(390, 844),
        echelleTexte: echelle,
      );
      tester.view.physicalSize = const Size(840, 390);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(PanneauBibliothequeSalle.cle)).height,
        greaterThan(200),
      );
    });
  }
}
