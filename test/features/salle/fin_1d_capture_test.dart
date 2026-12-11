// SALLE-1D : les captures de preuve de la fin et du cahier (F01 a F04), avec
// des donnees de demonstration, pour l'enseignant, l'adulte et l'enfant, en
// clair et en sombre.
//
// Regenerer :
//   CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1D \
//     flutter test test/features/salle/fin_1d_capture_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/salle_seance/actions_seance.dart';
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';
import 'package:rewayah_academy/features/salle_seance/vue_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/seance_demo.dart';
import '../../support/fin_1d.dart';
import '../cahier/cahier_1d_test.dart' show etats1d, monterCahier1d;
import '../cahier/transmission_1d_test.dart'
    show PositionsServeur, ServiceTransmission, monterTransmission;

const Size t390 = Size(390, 844);
const Size t1280 = Size(1280, 800);

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

String _th(ThemeMode m) => m == ThemeMode.light ? 'clair' : 'sombre';

void _rien() {}
void _aller(String _) {}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  setUp(masquerRubanDebug);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('SALLE-1D : captures de la fin', skip: sautSansCapture, () {
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final Size taille in <Size>[t390, t1280]) {
        for (final PersonneFin p in personnesFin) {
          // F01 : seul dans la salle apres la fin prevue.
          testWidgets('${_n(taille)}-${p.nom}-${_th(theme)}-f01-fin-seul', (
            WidgetTester tester,
          ) async {
            await monterFin(
              tester,
              personne: p,
              maintenant: finDemo.add(const Duration(minutes: 1)),
              taille: taille,
              theme: theme,
            );
            await tester.pump(const Duration(seconds: 1));
            await capturerVue(
              tester,
              '${_n(taille)}-${p.nom}-${_th(theme)}-f01-fin-seul',
            );
          });
        }

        // F02 : le panneau des eleves, l'enseignant.
        testWidgets('${_n(taille)}-enseignant-${_th(theme)}-f02-pastilles', (
          WidgetTester tester,
        ) async {
          await monterFin(
            tester,
            personne: enseignantFin,
            maintenant: finDemo.subtract(const Duration(minutes: 10)),
            taille: taille,
            theme: theme,
            seul: false,
          );
          await tester.pump(const Duration(seconds: 1));
          await capturerVue(
            tester,
            '${_n(taille)}-enseignant-${_th(theme)}-f02-pastilles',
          );
        });

        // F02 : la fin de seance et sa pastille « A completer ».
        testWidgets('${_n(taille)}-enseignant-${_th(theme)}-f02-fin-recap', (
          WidgetTester tester,
        ) async {
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              FinSeanceEnseignant(
                vue: DonneesSeanceDemo.vue(
                  RoleSeance.enseignant,
                  EtatDemoSalle.fin,
                ),
                actions: const ActionsSeance(
                  onRetour: _rien,
                  onNaviguer: _aller,
                ),
                onOuvrirCahier: _rien,
                onRevenirJournee: _rien,
              ),
              themeMode: theme,
            ),
          );
          await tester.pump(const Duration(milliseconds: 500));
          await capturerVue(
            tester,
            '${_n(taille)}-enseignant-${_th(theme)}-f02-fin-recap',
          );
        });
      }
    }
  });

  group(
    'SALLE-1D : captures du cahier et de la classe',
    skip: sautSansCapture,
    () {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        for (final Size taille in <Size>[t390, t1280]) {
          // F03 : le cahier, avec une exception, puis tout nominal.
          for (final String etat in <String>[
            'une exception',
            'constat nominal',
          ]) {
            final String nom =
                '${_n(taille)}-enseignant-${_th(theme)}-f03-cahier-'
                '${etat.replaceAll(' ', '-')}';
            testWidgets(nom, (WidgetTester tester) async {
              await monterCahier1d(
                tester,
                service: etats1d[etat]!(),
                taille: Size(taille.width, taille.height * 1.6),
                theme: theme,
              );
              await capturerVue(tester, nom);
            });
          }

          // F04 : la classe avant, le cahier, la classe apres.
          testWidgets(
            '${_n(taille)}-enseignant-${_th(theme)}-f04-classe-avant-apres',
            (WidgetTester tester) async {
              final ServiceTransmission service = ServiceTransmission();
              final PositionsServeur positions = PositionsServeur();
              final GoRouter routeur = await monterTransmission(
                tester,
                service: service,
                positions: positions,
                taille: taille,
                theme: theme,
              );
              final String base =
                  '${_n(taille)}-enseignant-${_th(theme)}-f04-classe';
              await capturerVue(tester, '$base-avant');
              routeur.go(Routes.cahierPour('s1'));
              await tester.pumpAndSettle();
              final Finder valider = find.byKey(
                const ValueKey<String>('cahier-valider'),
              );
              await tester.ensureVisible(valider);
              await tester.pumpAndSettle();
              await tester.tap(valider);
              await tester.pumpAndSettle();
              await capturerVue(
                tester,
                '${_n(taille)}-enseignant-${_th(theme)}-f04-cahier-envoye',
              );
              routeur.go(Routes.groupePour('g1'));
              await tester.pumpAndSettle();
              await capturerVue(tester, '$base-apres');
            },
          );
        }
      }
    },
  );
}
