// La date et l'heure de l'appareil, en mots (`commun.dates`).
//
// Remontees de `features/accueil_famille/bloc_seance.dart` (qui les re-exporte)
// pour que le socle des communications (`core/communications`) les lise sans
// dependre d'une fonctionnalite.

import 'isolat_bidi.dart' show enTeteArabe;
import 'jour_du_mois.dart';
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
String dateAnneeDansLaPhrase(DateTime local) =>
    dateDansLaPhrase(_dateAvecAnnee(local));

/// La date d'une ligne qui peut remonter loin : « Lundi 21 septembre » cette
/// annee, « Lundi 21 septembre 2025 » une autre. Une liste qui va jusqu'a son
/// premier element ne laisse pas deviner l'annee.
String dateAnneeAuBesoin(DateTime local) => local.year == DateTime.now().year
    ? dateDeLAppareil(local)
    : _dateAvecAnnee(local);

String _dateAvecAnnee(DateTime local) {
  final String virgule = LocaleSettings.currentLocale == AppLocale.en
      ? ','
      : '';
  final String jour = dateDeLAppareil(local);
  // L'annee reste collee a sa date : espace insecable.
  return '$jour$virgule${avecAnnee('', local.year).replaceAll(' ', '\u00A0')}';
}

/// Le jour d'une ligne de liste : « Aujourd'hui », « Hier », « 23 déc. », et
/// « 23 déc. 2025 » pour une autre annee. Les deux instants sont deja a l'heure
/// que l'ecran montre.
String jourCourt(DateTime local, DateTime maintenant) {
  // Des jours de calendrier, comptes en UTC : un passage a l'heure d'ete (une
  // journee de 23 heures) ne fait pas d'« Hier » un « Aujourd'hui ».
  final int ecart = DateTime.utc(
    maintenant.year,
    maintenant.month,
    maintenant.day,
  ).difference(DateTime.utc(local.year, local.month, local.day)).inDays;
  final String jour = jourDuMois(local.day);
  final String mois = t.historique.moisCourts[local.month - 1];
  return switch (ecart) {
    <= 0 => t.com.socle.lexique.aujourdhui,
    1 => t.com.socle.lexique.hier,
    _ when local.year == maintenant.year => enTeteArabe(
      t.historique.dateCourteSansAnnee(jour: jour, mois: mois),
    ),
    _ => enTeteArabe(
      t.historique.dateCourte(jour: jour, mois: mois, annee: local.year),
    ),
  };
}

/// Une date placee au milieu d'une phrase (« le lundi 14 decembre »). En
/// francais, en espagnol et en portugais le jour perd sa majuscule ; l'anglais
/// et l'arabe gardent la date telle quelle.
String dateDansLaPhrase(String date) {
  if (!languesEnMinuscule || date.isEmpty) {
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
