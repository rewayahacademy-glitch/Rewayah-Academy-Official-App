// H13 « Paie juste, sans litige » (directeur, 18/12/2026 : « Quand est-ce que
// le prof merite un tarif de cours ? [...] Il faut que ce reglage soit
// fonctionnel pour qu'on puisse changer cela ») : captures R3 de la section
// « Paie des enseignants » de la page Regles de la direction, avec ses quatre
// reglages nouveaux (cours d'enfants, cours d'adultes, presence d'un eleve,
// classe vide), a 1280 et 1440 en francais et en arabe, et a 390 en
// francais ; puis la feuille d'un reglage ouverte, a 1280 et 1440. Vraies
// polices. Rangees dans `docs/current/captures/E2E/h13-paie-juste/`.
// La phrase de paie cote enseignant est capturee par
// `test/features/revenus_enseignant/h13_paie_juste_test.dart` (groupe
// « Captures H13 »). Sautees sans CAPTURE_DIR. Aucune donnee de personne.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_configuration_regles/regles_page.dart';

import 'outil_capture.dart';

/// Ce que `app_config` rendrait : les valeurs de production du 18/12/2026,
/// et les trois reglages que H13 ecrit (70, 10 et 15 minutes).
class _Config implements ServiceConfiguration {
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
    'devise_reference': 'USD',
    'paie.fenetre_versement': <String, Object?>{'jourDebut': 1, 'jourFin': 5},
    'paie.seance_montant_max_mineur': 1000,
    'paie.duree_due_adulte_minutes': 70,
    'paie.presence_eleve_minutes': 10,
    'paie.classe_vide_minutes': 15,
  };

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async => <ValeurConfig>[
    for (final String c in cles) ValeurConfig(cle: c, valeur: _valeurs[c]),
  ];

  @override
  Future<void> ecrire(String cle, Object valeur) async {}
}

void main() {
  group('Capture : H13 PAIE-JUSTE, reglages de la paie', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    Future<void> monter(
      WidgetTester tester,
      AppLocale langue,
      Size taille,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      fixerVueCapture(tester, taille, 1);
      await tester.pumpWidget(
        hoteCapture(
          const ReglesPage(),
          surcharges: <Override>[
            serviceConfigurationProvider.overrideWithValue(_Config()),
            peutReglerPolitiqueKycProvider.overrideWithValue(false),
          ],
        ),
      );
      await stabiliser(tester);
      // La section en haut de la vue : son titre et ses reglages.
      final BuildContext section = tester.element(
        find.byKey(const ValueKey<String>('regles-paie')),
      );
      await tester.runAsync(
        () => Scrollable.ensureVisible(section, alignment: 0.05),
      );
      await stabiliser(tester);
    }

    for (final (AppLocale, Size) cas in <(AppLocale, Size)>[
      (AppLocale.fr, const Size(1280, 800)),
      (AppLocale.fr, const Size(1440, 900)),
      (AppLocale.ar, const Size(1280, 800)),
      (AppLocale.ar, const Size(1440, 900)),
      (AppLocale.fr, const Size(390, 844)),
    ]) {
      final String format = '${cas.$2.width.toInt()}x${cas.$2.height.toInt()}';
      final String langue = cas.$1.languageCode;

      testWidgets('section $format $langue', (WidgetTester tester) async {
        await monter(tester, cas.$1, cas.$2);
        expect(
          find.byKey(const ValueKey<String>('regles-paie-duree-enfants')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('regles-paie-classe-vide')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(tester, 'h13_reglages_paie_${format}_$langue')}',
        );
      });

      if (cas.$2.width < 1000 || cas.$1 != AppLocale.fr) continue;
      testWidgets('feuille $format $langue', (WidgetTester tester) async {
        await monter(tester, cas.$1, cas.$2);
        final Finder ligne = find.descendant(
          of: find.byKey(const ValueKey<String>('regles-paie-duree-enfants')),
          matching: find.text(t.admin.regles.paie.dureeEnfants),
        );
        await tester.tap(ligne);
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(tester, 'h13_feuille_duree_enfants_${format}_$langue')}',
        );
      });
    }
  });
}
