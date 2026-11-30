/// F0 (directeur, 29/11/2026) : la direction choisit toutes les heures de la
/// journee, nuit comprise (0 h a 23 h), pour l'horaire d'une classe. Le serveur
/// accepte deja 0 a 23 ; l'ecran ne bornait que par des constantes recopiees.
///
/// Une seule source pour les quatre menus d'heure des classes. La regle de nuit
/// du moteur (22 h - 6 h enfants, 0 h - 4 h adultes) se calcule a l'heure de
/// l'eleve, chez lui : elle ne depend pas de cette plage.
library;

/// La premiere heure proposee (minuit).
const int heureClasseMin = 0;

/// La derniere heure proposee (23 h).
const int heureClasseMax = 23;

/// Toutes les heures proposees, dans l'ordre : 0, 1, ... 23.
final List<int> heuresClasse = List<int>.unmodifiable(<int>[
  for (int h = heureClasseMin; h <= heureClasseMax; h++) h,
]);

/// L'heure telle qu'on la lit dans un menu : « 00 », « 06 », « 23 » (deux
/// chiffres, pour que la liste reste alignee et dans l'ordre).
String heureClasseDeuxChiffres(int heure) => heure.toString().padLeft(2, '0');
