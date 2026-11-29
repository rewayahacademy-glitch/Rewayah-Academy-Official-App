// V1-E-ELEVES-FAMILLES-B, CONTRAT-V1 §4.6 : rafraichir la session apres une
// correction de compte.
//
// Le serveur change le profil et augmente `authorization_version`, mais le
// jeton deja emis garde l'ancien role jusqu'a son renouvellement. A la
// reception d'une notification `compte_corrige`, `enfant_ajoute` ou
// `capacites_changees`, l'application renouvelle la session (`rafraichir`),
// puis relit les capacites. Chaque notification n'est traitee qu'une fois.
//
// NON PROUVE tant qu'un essai reel n'est pas fait (CONTRAT-V1 §0.5).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/port_notifications.dart' show NotificationTuteur;
import '../session/session_controleur.dart' show sourceSessionProvider;
import 'capacites_direction.dart' show capacitesDirectionProvider;

/// Les evenements qui demandent un renouvellement de session.
const Set<String> evenementsRenouvelantLaSession = <String>{
  'compte_corrige',
  'enfant_ajoute',
  'capacites_changees',
};

/// Les notifications deja traitees pendant cette ouverture de l'application.
final Provider<Set<String>> notificationsDeSessionTraiteesProvider =
    Provider<Set<String>>((Ref ref) => <String>{});

/// Les notifications de [liste] qui n'ont pas encore renouvele la session.
List<NotificationTuteur> aTraiterPourLaSession(
  Iterable<NotificationTuteur> liste,
  Set<String> traitees,
) => <NotificationTuteur>[
  for (final NotificationTuteur n in liste)
    if (!n.lue &&
        n.evenement != null &&
        evenementsRenouvelantLaSession.contains(n.evenement) &&
        !traitees.contains(n.id))
      n,
];

/// A appeler a chaque lecture de la liste des notifications : renouvelle la
/// session une fois par notification nouvelle. Ne leve jamais.
void surNotificationsDeSession(Ref ref, List<NotificationTuteur> liste) {
  final Set<String> traitees = ref.read(notificationsDeSessionTraiteesProvider);
  final List<NotificationTuteur> nouvelles = aTraiterPourLaSession(
    liste,
    traitees,
  );
  if (nouvelles.isEmpty) return;
  traitees.addAll(nouvelles.map((NotificationTuteur n) => n.id));
  final bool capacites = nouvelles.any(
    (NotificationTuteur n) => n.evenement == 'capacites_changees',
  );
  unawaited(() async {
    try {
      await ref.read(sourceSessionProvider).rafraichir();
      if (capacites) ref.invalidate(capacitesDirectionProvider);
    } on Object {
      // Un echec de renouvellement ne casse rien : la session se renouvelle
      // d'elle-meme a l'expiration du jeton.
    }
  }());
}
