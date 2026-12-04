/// F0 (directeur, 29/11/2026) : la direction choisit toutes les heures de la
/// journee, nuit comprise (0 h a 23 h), pour l'horaire d'une classe. Le serveur
/// accepte deja 0 a 23 ; l'ecran ne bornait que par des constantes recopiees.
///
/// Une seule source pour les quatre menus d'heure des classes. La regle de nuit
/// du moteur (22 h - 6 h enfants, 0 h - 4 h adultes) se calcule a l'heure de
/// l'eleve, chez lui : elle ne depend pas de cette plage.
library;

import 'package:flutter/widgets.dart';

import '../i18n/strings.g.dart';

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

/// La largeur du champ de l'heure du premier creneau d'une classe
/// (HORAIRES-MINUTES, 04/12/2026), a la taille de texte 1 : seul sur sa ligne,
/// assez pour « 18:30 », l'exemple et la phrase d'erreur ; jamais toute la
/// largeur de la feuille.
const double largeurChampHeureClasse = 280;

/// La largeur du champ de l'heure d'un creneau suivant : il partage sa ligne
/// avec Duree et Retirer, qui la gardent (rien ne passe a la ligne).
const double largeurChampHeureCreneauSuivant = 136;

/// La largeur au plus du champ de l'heure ([largeur] a la taille de texte 1),
/// qui suit la taille du texte de la personne ; le champ ne depasse jamais la
/// place qu'il a.
BoxConstraints contrainteChampHeureClasse(
  BuildContext context, {
  double largeur = largeurChampHeureClasse,
}) => BoxConstraints(maxWidth: MediaQuery.textScalerOf(context).scale(largeur));

/// Une heure de classe en minutes depuis minuit, telle qu'on la lit dans le
/// champ : « 18:00 » a l'heure pleine (le libelle d'avant), « 18:30 » au quart
/// d'heure.
String libelleHeureClasse(int minutes) {
  final f = t.admin.groupes.formulaire;
  final String heure = heureClasseDeuxChiffres(minutes ~/ 60);
  final int minute = minutes % 60;
  return minute == 0
      ? f.heureValeur(heure: heure)
      : f.heureMinuteValeur(
          heure: heure,
          minutes: minute.toString().padLeft(2, '0'),
        );
}
