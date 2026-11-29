// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : les capacites que les pages et la
// barre lisent. Elles viennent de `capacitesDirectionProvider` (socle) ; une
// seule chose s'y ajoute, dite ici.
//
// **Repli** : tant que `mes_capacites()` n'est pas installee en base (migration
// du socle) ou ne repond pas, un compte `admin` est le super administrateur
// (CONTRAT-V1 §2.1 : « tout compte de role `admin` »), jamais une direction sans
// aucun droit. Ce repli ne donne rien de plus que ce que le serveur laisse
// faire : la barriere est la RLS et la garde de chaque fonction. Un autre role
// sans reponse n'a aucune capacite.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/enums.dart' show AppRole;
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import 'capacites_direction.dart';

/// Toutes les capacites : le super administrateur.
const CapacitesDirection capacitesToutes = CapacitesDirection(
  superAdministrateur: true,
);

/// Les capacites de la personne connectee, avec le repli du compte `admin`.
final FutureProvider<CapacitesDirection> capacitesEffectivesProvider =
    FutureProvider<CapacitesDirection>((Ref ref) async {
      final bool admin = _estAdmin(ref);
      try {
        final CapacitesDirection lues = await ref.watch(
          capacitesDirectionProvider.future,
        );
        return admin && lues.vide ? capacitesToutes : lues;
      } on Object {
        if (admin) return capacitesToutes;
        rethrow;
      }
    });

/// Vrai pour un compte `admin` ; faux si la session ne se lit pas.
bool _estAdmin(Ref ref) {
  try {
    return ref.watch(
      sessionProvider.select((SessionState s) => s.role == AppRole.admin),
    );
  } on Object {
    return false;
  }
}
