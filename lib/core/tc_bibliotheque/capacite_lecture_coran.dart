import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/enums.dart';
import '../router/routes.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';

/// La capacite « lire le Coran dans le lecteur dedie » (BIBLIO-LECTURE) : un
/// eleve, un adulte eleve autonome (compte tuteur dont le serveur sert la
/// capacite `SessionState.eleveAutonome`, C-24) ou, depuis FIN-04
/// (FINITIONS-COQUILLE, 12/12/2026), un enseignant. Un tuteur seul, un
/// controleur ou l'administration ne l'ont pas.
///
/// Un widget lit cette capacite, jamais `AppRole`. Une session illisible vaut
/// « sans capacite » : on ferme, on n'ouvre rien.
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
/// `/tc/mushaf` (sous la coquille secondaire, avec son retour) pour
/// l'enseignant, qui n'a pas de branche Apprendre.
final Provider<String> cheminLectureCoranProvider = Provider<String>((Ref ref) {
  try {
    final bool enseignant = ref.watch(
      sessionProvider.select(
        (SessionState s) => s.role == AppRole.teacher && !s.eleveAutonome,
      ),
    );
    return enseignant ? Routes.tcMushaf : Routes.eleveCoran;
  } on Object {
    return Routes.eleveCoran;
  }
});
