// La date et l'heure de l'appareil, en mots (`commun.dates`).
//
// Remontees de `features/accueil_famille/bloc_seance.dart` (qui les re-exporte)
// pour que le socle des communications (`core/communications`) les lise sans
// dependre d'une fonctionnalite.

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

/// L'instant d'un geste ecrit sur l'objet, « lundi 14 decembre 2026 a 09:30 »
/// (place dans une phrase), dans l'heure de l'appareil ([instant] est
/// converti). Le meme format que le journal du dossier.
String dateHeureDuGeste(DateTime instant) {
  final DateTime local = instant.toLocal();
  return t.commun.formats.dateHeure(
    date: dateAnneeDansLaPhrase(local),
    heure: heureDeLAppareil(local),
  );
}

/// La date de l'appareil avec son annee, au milieu d'une phrase : « lundi 14
/// decembre 2026 », « Monday, December 14, 2026 ».
String dateAnneeDansLaPhrase(DateTime local) {
  final String virgule = LocaleSettings.currentLocale == AppLocale.en
      ? ','
      : '';
  return dateDansLaPhrase('${dateDeLAppareil(local)}$virgule ${local.year}');
}

/// Une date placee au milieu d'une phrase (« le lundi 14 decembre »). En
/// francais le jour perd sa majuscule de debut de ligne ; l'anglais et l'arabe
/// gardent la date telle quelle.
String dateDansLaPhrase(String date) {
  if (LocaleSettings.currentLocale != AppLocale.fr || date.isEmpty) {
    return date;
  }
  return date[0].toLowerCase() + date.substring(1);
}

/// Le nom d'un jour ISO (1 pour lundi) au milieu d'une phrase : « lundi » en
/// francais, « Monday » en anglais. Aucun ecran ne met un jour ou un mois en
/// minuscules lui-meme : la regle depend de la langue, elle vit ici.
String jourDansLaPhrase(int jourIso) =>
    dateDansLaPhrase(t.commun.dates.jours[jourIso - 1]);

/// Le jour d'un cours, « lundi 21 septembre », tel qu'il se pose dans une
/// phrase ou seul. En arabe, chaque morceau est isole : la marque de tete garde
/// l'ordre « jour, numero, mois » quand la phrase isole la date a son tour.
String jourDuCours(DateTime d) => enTeteArabe(
  t.historiqueSeances.date(
    jour: t.disponibilites.joursLongs[d.weekday - 1],
    numero: '${d.day}',
    mois: t.commun.dates.mois[d.month - 1],
  ),
);
