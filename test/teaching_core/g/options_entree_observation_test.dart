import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/guardian_session_visit.dart';
import 'package:rewayah_academy/features/tc_observation_ui/options_entree_observation.dart';

void main() {
  group('Chacun entre avec un seul role', () {
    test('la direction regarde sans etre vue', () {
      final OptionsEntreeObservation options = OptionsEntreeObservation.depuis(
        const SessionState(resolue: true, role: AppRole.admin),
      );

      expect(options.role, RoleObservateur.adminIncognito);
    });

    test('le controleur reste controleur (spec 11.6)', () {
      final OptionsEntreeObservation options = OptionsEntreeObservation.depuis(
        const SessionState(resolue: true, role: AppRole.controller),
      );

      expect(options.role, RoleObservateur.controleur);
    });

    test('le tuteur entre en tuteur', () {
      final OptionsEntreeObservation options = OptionsEntreeObservation.depuis(
        const SessionState(resolue: true, role: AppRole.guardian),
      );

      expect(options.role, RoleObservateur.tuteur);
    });
  });

  group('Les roles qui n\'observent pas', () {
    test('enseignant, eleve, comptabilite et role inconnu', () {
      for (final AppRole? role in <AppRole?>[
        AppRole.teacher,
        AppRole.student,
        AppRole.accountant,
        null,
      ]) {
        final OptionsEntreeObservation options =
            OptionsEntreeObservation.depuis(
              SessionState(resolue: true, role: role),
            );
        expect(options.observationPossible, isFalse, reason: '$role');
        expect(options.role, isNull, reason: '$role');
      }
    });
  });
}
