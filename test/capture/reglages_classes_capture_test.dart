// REGLAGES-CLASSES (directeur, 13/12/2026) : captures de la section « Classes »
// de la page Regles de la direction, a 390, 1280 et 1440, clair en francais,
// vraies polices : (1) la section et ses quatre lignes ; (2) la feuille du
// minimum, avec ses bornes ; (3) le refus du declencheur serveur
// (`app_config_classes_bornes`) tel qu'il s'affiche dans la feuille.
// Rangees dans `docs/current/captures/E2E/REGLAGES-CLASSES/`. Sautees sans
// CAPTURE_DIR. Aucune donnee de personne.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_configuration_regles/regles_page.dart';

import 'outil_capture.dart';

/// Ce que `app_config` rendrait : les valeurs de production du 13/12/2026
/// pour les quatre reglages des classes.
class _Config implements ServiceConfiguration {
  _Config({this.refus});

  final String? refus;

  static const Map<String, Object?> _valeurs = <String, Object?>{
    'absence_threshold_minutes': 5,
    'session_duration_minutes': 60,
    'session_paid_minimum_minutes': 45,
    'break_minutes_between_sessions': 30,
    'max_students_per_teacher': 5,
    'matching_horizon_weeks': 4,
    'camera_auto_allow_min_age': 11,
    'child_ui_mode_max_age': 9,
    'max_devices_per_student': 2,
    'max_concurrent_sessions_per_profile': 1,
    'enseignant.classes_max': 3,
    'remplacement.avertissement_minutes': 3,
    'remplacement.perte_acces_minutes': 8,
    'remplacement.debut_remplacant_minutes': 11,
    'groupe.minimum_lancement': 4,
    'groupe.capacite_enfant': 5,
    'groupe.capacite_adulte': 6,
    'groupe.capacite_debutant': 4,
  };

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async => <ValeurConfig>[
    for (final String c in cles) ValeurConfig(cle: c, valeur: _valeurs[c]),
  ];

  @override
  Future<void> ecrire(String cle, Object valeur) async {
    final String? r = refus;
    if (r != null) throw Exception(r);
  }
}

void main() {
  group('Capture : REGLAGES-CLASSES', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (String, Size) cas in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1280', const Size(1280, 800)),
      ('1440', const Size(1440, 900)),
    ]) {
      Future<void> monter(WidgetTester tester, {String? refus}) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr));
        fixerVueCapture(tester, cas.$2, 1);
        await tester.pumpWidget(
          hoteCapture(
            const ReglesPage(),
            surcharges: <Override>[
              serviceConfigurationProvider.overrideWithValue(
                _Config(refus: refus),
              ),
              peutReglerPolitiqueKycProvider.overrideWithValue(false),
            ],
          ),
        );
        await stabiliser(tester);
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('regles-classes')),
        );
        // La section en haut de la vue : son titre et ses quatre lignes.
        await stabiliser(tester);
      }

      Future<void> ouvrirMinimum(WidgetTester tester) async {
        final Finder f = find.text(t.admin.regles.classes.minimum);
        await tester.ensureVisible(f);
        await tester.tap(f);
        await stabiliser(tester);
      }

      testWidgets('section ${cas.$1}', (WidgetTester tester) async {
        await monter(tester);
        expect(find.text(t.admin.regles.classes.maxDebutants), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'section_${cas.$1}')}');
      });

      testWidgets('feuille minimum ${cas.$1}', (WidgetTester tester) async {
        await monter(tester);
        await ouvrirMinimum(tester);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(tester, 'feuille_minimum_${cas.$1}')}',
        );
      });

      testWidgets('refus ${cas.$1}', (WidgetTester tester) async {
        await monter(
          tester,
          refus:
              'bornes des classes : le minimum pour ouvrir une classe (4) '
              'depasse le maximum groupe.capacite_enfant (3)',
        );
        await ouvrirMinimum(tester);
        await tester.tap(find.text(t.admin.regles.envoyer));
        await stabiliser(tester);
        expect(find.text(t.admin.regles.classes.refus), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'refus_${cas.$1}')}');
      });
    }
  });
}
