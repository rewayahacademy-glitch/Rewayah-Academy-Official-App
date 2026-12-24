import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/enums.dart';
import '../router/routes.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';

/// Qui lit le Coran dans son lecteur : `SessionState.peutLireLeCoran`.
///
/// Un widget lit cette capacite, jamais `AppRole`. Une session illisible vaut «
/// sans capacite » : on ferme, on n'ouvre rien.
final Provider<bool> capaciteLectureCoranProvider = Provider<bool>((Ref ref) {
  try {
    return ref.watch(
      sessionProvider.select((SessionState s) => s.peutLireLeCoran),
    );
  } on Object {
    return false;
  }
});

/// Ou s'ouvre le lecteur du Coran : `/eleve/coran` dans la barre de l'eleve,
/// `/tc/mushaf` (sous la coquille secondaire, avec son retour) pour ceux qui
/// n'ont pas de branche Apprendre : l'enseignant, le parent, la direction.
final Provider<String> cheminLectureCoranProvider = Provider<String>((Ref ref) {
  try {
    final bool sansApprendre = ref.watch(
      sessionProvider.select(
        (SessionState s) => s.role != AppRole.student && !s.eleveAutonome,
      ),
    );
    return sansApprendre ? Routes.tcMushaf : Routes.eleveCoran;
  } on Object {
    return Routes.eleveCoran;
  }
});
