// La seconde etape est exigee du controleur (L1-10) et de la direction tant que
// le jeton n'est pas en aal2 ; jamais d'un autre role.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/session/session_state.dart';

void main() {
  test('direction : exigee en aal1 et sans niveau, levee en aal2', () {
    expect(
      secondeEtapeExigee(role: AppRole.admin, niveauAssurance: 'aal1'),
      isTrue,
    );
    expect(
      secondeEtapeExigee(role: AppRole.admin, niveauAssurance: null),
      isTrue,
    );
    expect(
      secondeEtapeExigee(role: AppRole.admin, niveauAssurance: 'aal2'),
      isFalse,
    );
  });

  test('controleur : inchange (L1-10)', () {
    expect(
      secondeEtapeExigee(role: AppRole.controller, niveauAssurance: 'aal1'),
      isTrue,
    );
    expect(
      secondeEtapeExigee(role: AppRole.controller, niveauAssurance: 'aal2'),
      isFalse,
    );
  });

  test('tout autre role : jamais, quel que soit le niveau', () {
    for (final AppRole role in AppRole.values) {
      if (role == AppRole.admin || role == AppRole.controller) continue;
      for (final String? niveau in <String?>['aal1', 'aal2', null]) {
        expect(
          secondeEtapeExigee(role: role, niveauAssurance: niveau),
          isFalse,
          reason: '${role.name} $niveau',
        );
      }
    }
    expect(secondeEtapeExigee(role: null, niveauAssurance: 'aal1'), isFalse);
  });

  test('la capacite de la direction suit le role, jamais en observation', () {
    const SessionState direction = SessionState(
      resolue: true,
      profileId: 'd',
      role: AppRole.admin,
      accountStatus: AccountStatus.active,
      lectureProfil: LectureProfil.presente,
    );
    expect(direction.peutActiverDoubleVerification, isTrue);
    const SessionState tuteur = SessionState(
      resolue: true,
      profileId: 't',
      role: AppRole.guardian,
      accountStatus: AccountStatus.active,
      lectureProfil: LectureProfil.presente,
    );
    expect(tuteur.peutActiverDoubleVerification, isFalse);
    expect(tuteur.mfaRequise, isFalse);
  });

  test('le code pour les versements : la comptabilite, personne d autre', () {
    for (final AppRole role in AppRole.values) {
      expect(
        SessionState(
          resolue: true,
          profileId: 'x',
          role: role,
        ).codePourVersements,
        role == AppRole.accountant,
        reason: role.name,
      );
    }
    expect(const SessionState(resolue: true).codePourVersements, isFalse);
  });
}
