// H1 (ENS-5) : « Recevoir mes paiements » ne pose sa question au serveur que
// si le jeton ne dit pas deja que la reponse est un refus. Le serveur reste le
// juge (`private.versement_enseignant`) ; l'ecran n'envoie plus de 403.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_coordonnees_versement.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/paiements_recus/etat_coordonnees.dart';

import 'faux_versement.dart';

class _Compteur extends FauxCoordonnees {
  int lectures = 0;

  @override
  Future<MesCoordonneesVersement> mesCoordonnees() {
    lectures++;
    return super.mesCoordonnees();
  }
}

class _Session extends SessionControleur {
  _Session(this._etat);
  final SessionState _etat;

  @override
  SessionState build() => _etat;
}

Future<(Object?, int)> _lire(SessionState session) async {
  final _Compteur port = _Compteur();
  final ProviderContainer c = ProviderContainer(
    overrides: <Override>[
      sessionProvider.overrideWith(() => _Session(session)),
      portCoordonneesVersementProvider.overrideWithValue(port),
    ],
  );
  addTearDown(c.dispose);
  Object? erreur;
  try {
    await c.read(mesCoordonneesVersementProvider.future);
  } on Object catch (e) {
    erreur = e;
  }
  return (erreur, port.lectures);
}

void main() {
  test('enseignant au compte valide : la question est posee', () async {
    for (final AccountStatus statut in <AccountStatus>[
      AccountStatus.active,
      AccountStatus.provisionalActive,
    ]) {
      final (Object? erreur, int lectures) = await _lire(
        SessionState(
          resolue: true,
          role: AppRole.teacher,
          accountStatus: statut,
        ),
      );
      expect(erreur, isNull, reason: '$statut');
      expect(lectures, 1, reason: '$statut');
    }
  });

  test('une famille (tuteur, eleve) : aucune question, la rubrique est '
      'absente', () async {
    for (final AppRole role in <AppRole>[AppRole.guardian, AppRole.student]) {
      final (Object? erreur, int lectures) = await _lire(
        SessionState(
          resolue: true,
          role: role,
          accountStatus: AccountStatus.active,
        ),
      );
      expect(erreur, isA<CapaciteIndisponible>(), reason: '$role');
      expect(lectures, 0, reason: '$role');
    }
  });

  test("l'equipe (hors enseignant) : la question part, le serveur reste le "
      'seul juge de qui est paye', () async {
    for (final AppRole role in AppRole.values) {
      if (role == AppRole.teacher ||
          role == AppRole.guardian ||
          role == AppRole.student) {
        continue;
      }
      final (Object? erreur, int lectures) = await _lire(
        SessionState(
          resolue: true,
          role: role,
          accountStatus: AccountStatus.active,
        ),
      );
      expect(erreur, isNull, reason: '$role');
      expect(lectures, 1, reason: '$role');
    }
  });

  test('candidat enseignant (compte pas encore valide) ou compte suspendu : '
      'aucune question', () async {
    for (final AccountStatus statut in <AccountStatus>[
      AccountStatus.pendingKyc,
      AccountStatus.disabled,
    ]) {
      final (Object? erreur, int lectures) = await _lire(
        SessionState(
          resolue: true,
          role: AppRole.teacher,
          accountStatus: statut,
        ),
      );
      expect(erreur, isA<CapaciteIndisponible>(), reason: '$statut');
      expect(lectures, 0, reason: '$statut');
    }
  });

  test('jeton pas encore lu : la question part, le serveur decide', () async {
    final (Object? erreur, int lectures) = await _lire(
      const SessionState.chargement(),
    );
    expect(erreur, isNull);
    expect(lectures, 1);
  });
}
