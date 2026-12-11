// SALLE-1C : les captures de preuve de l'entree (E01 a E05), avec des donnees de
// demonstration (une image de demonstration a la place de la camera, jamais une
// vraie personne), pour l'enseignant, l'adulte et l'enfant, en clair et en
// sombre, aux six tailles de la recette.
//
// Regenerer :
//   CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1C \
//     flutter test test/features/salle/entree_1c_capture_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import 'entree_1c_test.dart'
    show
        MoteurLentEntree,
        Personne,
        adulte,
        enfant,
        enseignant,
        monterAvantSalle,
        monterEntree,
        personnes,
        t1280,
        t390,
        toutes;

/// Une personne de demonstration a la place de la camera.
class _ImageDemo extends StatelessWidget {
  const _ImageDemo();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFF6B5B95), Color(0xFF2E2547)],
      ),
    ),
    child: Center(child: Icon(Icons.person, size: 96, color: Colors.white70)),
  );
}

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

String _pers(Personne p) => p.nom;

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  setUp(masquerRubanDebug);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('SALLE-1C : captures de l entree', skip: sautSansCapture, () {
    FauxEssaiMateriel essaiDemo({List<AppareilEssai>? liste}) =>
        FauxEssaiMateriel(
          imageDemo: const _ImageDemo(),
          liste:
              liste ??
              const <AppareilEssai>[
                AppareilEssai(
                  id: 'c1',
                  libelle: 'camera2 1, facing front',
                  camera: true,
                ),
                AppareilEssai(
                  id: 'c2',
                  libelle: 'camera2 0, facing back',
                  camera: true,
                ),
                AppareilEssai(id: 'm1', libelle: 'Speakerphone', camera: false),
                AppareilEssai(id: 'm2', libelle: 'Earpiece', camera: false),
              ],
        );

    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      final String mode = theme == ThemeMode.light ? 'clair' : 'sombre';
      for (final Personne p in personnes) {
        for (final Size taille in toutes) {
          final String base = '${_n(taille)}-${_pers(p)}-$mode';
          testWidgets('E01 attente $base', (WidgetTester tester) async {
            final FauxEssaiMateriel essai = essaiDemo();
            await monterEntree(
              tester,
              personne: p,
              moteur: MoteurLentEntree(essai),
              essai: essai,
              taille: taille,
              theme: theme,
            );
            await tester.pump(const Duration(milliseconds: 200));
            await capturerVue(tester, '$base-e01-attente');
            expect(tester.takeException(), isNull);
          });
        }
        for (final Size taille in toutes) {
          final String base = '${_n(taille)}-${_pers(p)}-$mode';
          testWidgets('E02 avant-salle $base', (WidgetTester tester) async {
            await monterAvantSalle(
              tester,
              personne: p,
              essai: essaiDemo(),
              taille: taille,
              theme: theme,
            );
            await tester.pump(const Duration(milliseconds: 200));
            await capturerVue(tester, '$base-e02-avant-salle');
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    for (final Size taille in <Size>[t390, t1280]) {
      final String base = '${_n(taille)}-adulte-clair';
      testWidgets('E03 choix d appareil $base', (WidgetTester tester) async {
        await monterAvantSalle(
          tester,
          personne: adulte,
          essai: essaiDemo(),
          taille: taille,
        );
        await tester.ensureVisible(find.text(t.avantSalle.changerCamera));
        await tester.pump();
        await tester.tap(find.text(t.avantSalle.changerCamera));
        await tester.pumpAndSettle();
        await capturerVue(tester, '$base-e03-choix-camera');
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(t.avantSalle.changerMicro));
        await tester.pump();
        await tester.tap(find.text(t.avantSalle.changerMicro));
        await tester.pumpAndSettle();
        await capturerVue(tester, '$base-e03-choix-micro');
      });

      testWidgets('E04 attente longue $base', (WidgetTester tester) async {
        final FauxEssaiMateriel essai = essaiDemo();
        await monterEntree(
          tester,
          personne: enseignant,
          moteur: MoteurLentEntree(essai),
          essai: essai,
          taille: taille,
        );
        await tester.pump(AvantSalle.attenteLongue);
        await capturerVue(tester, '$base-e04-attente-longue');
      });

      testWidgets('E05 conseil de Praxis $base', (WidgetTester tester) async {
        await monterAvantSalle(
          tester,
          personne: enfant,
          essai: essaiDemo(),
          taille: taille,
        );
        await capturerVue(tester, '$base-e05-conseil-1');
        await tester.pump(AvantSalle.rythmeConseils);
        await capturerVue(tester, '$base-e05-conseil-2');
      });
    }
  });
}
