// La date et l'heure de l'appareil, en mots (`commun.dates`).
//
// Remontees de `features/accueil_famille/bloc_seance.dart` (qui les
// re-exporte) pour que le socle des communications (`core/communications`)
// les lise sans dependre d'une fonctionnalite (revue COM-R, R-07).

import 'isolat_bidi.dart' show enTeteArabe;
import 'strings.g.dart';

/// L'heure locale de l'appareil, « 13:45 ».
///
/// Seulement quand aucune heure n'est rendue par le serveur, et toujours
/// accompagnee du libelle « Heure de cet appareil » : ce n'est pas un fuseau
/// devine, c'est l'aveu de la source.
String heureDeLAppareil(DateTime local) =>
    '${local.hour.toString().padLeft(2, '0')}:'
    '${local.minute.toString().padLeft(2, '0')}';

/// La date locale de l'appareil, « Lundi 21 septembre », par les libelles
/// `commun.dates` (jamais une liste de noms en dur).
String dateDeLAppareil(DateTime local) => enTeteArabe(
  t.commun.dates.jourDate(
    jour: t.commun.dates.jours[local.weekday - 1],
    numero: local.day,
    mois: t.commun.dates.mois[local.month - 1],
  ),
);

/// LOT 5A (14/12/2026) : l'instant d'un geste ecrit sur l'objet, « lundi
/// 14 decembre 2026 a 09:30 » (place dans une phrase), dans l'heure de
/// l'appareil ([instant] est converti). Le meme format que le journal du dossier.
String dateHeureDuGeste(DateTime instant) {
  final DateTime local = instant.toLocal();
  return t.commun.formats.dateHeure(
    date: dateDansLaPhrase('${dateDeLAppareil(local)} ${local.year}'),
    heure: heureDeLAppareil(local),
  );
}

/// LOT 5A (14/12/2026) : une date placee au milieu d'une phrase (« le lundi
/// 14 decembre »). En francais le jour perd sa majuscule de debut de ligne ;
/// l'anglais et l'arabe gardent la date telle quelle.
String dateDansLaPhrase(String date) {
  if (LocaleSettings.currentLocale != AppLocale.fr || date.isEmpty) {
    return date;
  }
  return date[0].toLowerCase() + date.substring(1);
}
