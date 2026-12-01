/// Les mots du formulaire d'un creneau de la vitrine (L2-05) : fuseaux,
/// heure par defaut, duree.
library;

import '../../core/i18n/strings.g.dart';

/// Les fuseaux proposes a la creation (liste courte : les villes des familles
/// visees, `commun.fuseaux`). Le serveur valide l'identifiant IANA.
const List<String> fuseauxProposes = <String>[
  'Europe/Paris',
  'Europe/London',
  'America/Toronto',
  'America/New_York',
  'America/Los_Angeles',
  'Africa/Conakry',
  'Africa/Casablanca',
  'Asia/Riyadh',
];

/// Le fuseau propose d'abord : celui de l'academie.
const String fuseauParDefaut = 'Asia/Riyadh';

/// L'heure par defaut : une heure de soiree pour les familles visees.
const int heureParDefaut = 18;

/// « 60 min ».
String libelleDuree(int minutes) => t.admin.offres.duree(minutes: '$minutes');
