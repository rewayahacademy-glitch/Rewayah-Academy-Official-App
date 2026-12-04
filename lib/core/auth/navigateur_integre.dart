// INSCRIPTION-FACEBOOK (directeur, 04/12/2026 : « sinon on risque la
// faillite » ; cause prouvee, RETOURS-TERRAIN-INSCRIPTIONS R49 (b)).
//
// Depuis le 01/12, les familles qui n'ont pas abouti ont rempli le
// questionnaire dans le navigateur integre de Facebook (ou d'Instagram, de
// Messenger). Le lien du courriel s'ouvre ensuite dans un autre navigateur
// (Chrome, Safari), ou les reponses n'existent pas : elles restent dans la
// memoire du navigateur de Facebook. On le repere ici, une fois, par l'agent
// utilisateur ; l'ecran d'acces du questionnaire dit alors de rester sur la
// page et d'y saisir le code a 6 chiffres.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'agent_utilisateur.dart';

/// Les marques des navigateurs integres des applications de Meta : Facebook
/// (`FBAN`, `FBAV`, `FB_IAB`, `FBIOS`, `FB4A`), Messenger (`FBAN/Messenger`,
/// `MessengerForiOS`, `Orca-Android`) et Instagram.
const List<String> _marquesIntegre = <String>[
  'FBAN',
  'FBAV',
  'FB_IAB',
  'FBIOS',
  'FB4A',
  'MessengerForiOS',
  'Orca-Android',
  'Instagram',
];

/// Vrai quand [agent] (l'agent utilisateur du navigateur) est celui d'un
/// navigateur integre de Facebook, Messenger ou Instagram. Pure.
bool estNavigateurIntegre(String? agent) {
  if (agent == null || agent.isEmpty) return false;
  for (final String marque in _marquesIntegre) {
    if (agent.contains(marque)) return true;
  }
  return false;
}

/// Vrai quand la page tourne dans un navigateur integre (Facebook, Messenger,
/// Instagram). Toujours faux hors du web. Les tests le remplacent.
final Provider<bool> navigateurIntegreProvider = Provider<bool>(
  (Ref _) => estNavigateurIntegre(agentUtilisateur()),
);
