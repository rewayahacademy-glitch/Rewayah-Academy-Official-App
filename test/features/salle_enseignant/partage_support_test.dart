// L16 (refonte des espaces, 04/12/2026 ; salle/SPEC.md §8) : l'etat du
// partage du document ouvert par l'enseignant, et sa capsule. Directeur, PDF
// du 01/12 p. 5 : « n'oublie pas ses autres etats "partager, cacher" etc. ».
//
// Captures R3 de chaque etat (clair et sombre, 390, 1280 et 1440) avec
// CAPTURE_DIR seulement.

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle_enseignant/partage_support.dart';

import '../../capture/outil_capture.dart';

/// Les rappels de la capsule.
class _Gestes {
  int partager = 0;
  int cacher = 0;
  int revenir = 0;
}

PartageSupport _partage(EtatPartage etat, _Gestes g) => PartageSupport(
  etat: etat,
  pageMoi: 460,
  pageClasse: etat == EtatPartage.ecart ? 457 : null,
  onPartager: () => g.partager++,
  onCacher: () => g.cacher++,
  onRevenirClasse: () => g.revenir++,
);

Future<void> _monter(
  WidgetTester tester,
  PartageSupport partage, {
  Size taille = const Size(390, 200),
  ThemeMode theme = ThemeMode.light,
  double texte = 1,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: CapsulePartage(partage: partage),
          ),
        ),
      ),
      themeMode: theme,
      echelleTexte: texte,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('etatPartage : LA regle, a un seul endroit', () {
    EtatPartage e({
      String? classe,
      int? pageClasse,
      bool partageable = true,
      bool envoi = false,
      bool echec = false,
      bool cache = false,
    }) => etatPartage(
      supportMoi: 'coran',
      pageMoi: 460,
      supportClasse: classe,
      pageClasse: pageClasse,
      partageable: partageable,
      envoi: envoi,
      echec: echec,
      cache: cache,
    );

    test('pour moi seul : la classe ne voit rien, ou un autre document', () {
      expect(e(), EtatPartage.pourMoiSeul);
      expect(e(classe: 'lettres', pageClasse: 460), EtatPartage.pourMoiSeul);
    });
    test('partage : la classe voit la meme page', () {
      expect(e(classe: 'coran', pageClasse: 460), EtatPartage.partage);
    });
    test('ecart : la classe voit une autre page du meme document', () {
      expect(e(classe: 'coran', pageClasse: 457), EtatPartage.ecart);
    });
    test('envoi, echec, cache, dans cet ordre de priorite', () {
      expect(
        e(classe: 'coran', pageClasse: 460, envoi: true, echec: true),
        EtatPartage.envoi,
      );
      expect(e(echec: true, cache: true), EtatPartage.echec);
      expect(e(cache: true), EtatPartage.cache);
    });
    test('non partageable passe avant tout', () {
      expect(
        e(partageable: false, envoi: true, classe: 'coran', pageClasse: 460),
        EtatPartage.nonPartageable,
      );
    });
  });

  group('la capsule dit l etat et porte le seul geste utile', () {
    final Map<EtatPartage, (String, String?)> attendus =
        <EtatPartage, (String, String?)>{
          EtatPartage.pourMoiSeul: (
            t.salle.partage.pourMoiSeul,
            t.salle.partage.partager,
          ),
          EtatPartage.envoi: (t.salle.partage.envoi, null),
          EtatPartage.partage: (
            t.salle.partage.partage(page: 460),
            t.salle.partage.cacher,
          ),
          EtatPartage.ecart: (
            t.salle.partage.ecart(classe: 457, moi: 460),
            t.salle.partage.amener,
          ),
          EtatPartage.cache: (t.salle.partage.cache, t.salle.partage.montrer),
          EtatPartage.echec: (t.salle.partage.echec, t.commun.reessayer),
          EtatPartage.nonPartageable: (t.salle.partage.nonPartageable, null),
        };
    for (final MapEntry<EtatPartage, (String, String?)> a in attendus.entries) {
      testWidgets('${a.key.name} : « ${a.value.$1} »', (
        WidgetTester tester,
      ) async {
        final _Gestes g = _Gestes();
        await _monter(tester, _partage(a.key, g));
        expect(find.text(a.value.$1), findsOneWidget);
        final String? geste = a.value.$2;
        if (geste == null) {
          expect(find.byKey(CapsulePartage.cleGeste), findsNothing);
          return;
        }
        expect(find.text(geste), findsOneWidget);
        await tester.tap(find.byKey(CapsulePartage.cleGeste));
        await tester.pumpAndSettle();
        if (a.key == EtatPartage.partage) {
          expect(g.cacher, 1);
          expect(g.partager, 0);
        } else {
          expect(g.partager, 1);
          expect(g.cacher, 0);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('ecart : l appui long ramene a la page de la classe, et le '
        'lecteur d ecran a la meme action', (WidgetTester tester) async {
      final _Gestes g = _Gestes();
      final SemanticsHandle semantique = tester.ensureSemantics();
      await _monter(tester, _partage(EtatPartage.ecart, g));
      await tester.longPress(
        find.text(t.salle.partage.ecart(classe: 457, moi: 460)),
      );
      await tester.pumpAndSettle();
      expect(g.revenir, 1);
      expect(
        tester.getSemantics(find.byKey(CapsulePartage.cleEcart)),
        containsSemantics(
          customActions: <CustomSemanticsAction>[
            CustomSemanticsAction(label: t.salle.partage.revenirClasse),
          ],
        ),
      );
      semantique.dispose();
    });

    testWidgets('sans droit de presenter : aucun geste', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const PartageSupport(etat: EtatPartage.pourMoiSeul, pageMoi: 3),
      );
      expect(find.byKey(CapsulePartage.cleGeste), findsNothing);
    });

    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      testWidgets('320 points, texte x2, ${theme.name} : rien ne deborde', (
        WidgetTester tester,
      ) async {
        for (final EtatPartage etat in EtatPartage.values) {
          await _monter(
            tester,
            _partage(etat, _Gestes()),
            taille: const Size(320, 400),
            theme: theme,
            texte: 2,
          );
          expect(tester.takeException(), isNull, reason: etat.name);
        }
      });
    }
  });

  group('L16 : captures R3 des etats du partage', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final Size taille in const <Size>[
      Size(390, 160),
      Size(1280, 160),
      Size(1440, 160),
    ]) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        for (final EtatPartage etat in EtatPartage.values) {
          final String nom =
              'l16_capsule_${etat.name}_${taille.width.toInt()}_${theme.name}';
          testWidgets(nom, (WidgetTester tester) async {
            await _monter(
              tester,
              _partage(etat, _Gestes()),
              taille: taille,
              theme: theme,
            );
            debugPrint('PNG ${await capturer(tester, nom)}');
          });
        }
      }
    }
  });
}
