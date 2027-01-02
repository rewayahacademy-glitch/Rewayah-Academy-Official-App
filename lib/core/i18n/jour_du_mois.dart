// Le numero du jour dans une date en toutes lettres : le francais ecrit « 1er
// novembre 2026 », jamais « 1 novembre 2026 » ; les autres jours restent en
// chiffres (« 2 novembre »). La forme du premier jour vient de la langue
// (`commun.dates.premierJour`).

import 'strings.g.dart';

/// Vrai quand la langue met « de » entre le mois et l'annee : « septiembre de
/// 2026 », « setembro de 2026 ».
bool get _moisDeAnnee => switch (LocaleSettings.currentLocale) {
  AppLocale.es || AppLocale.pt => true,
  AppLocale.fr || AppLocale.en || AppLocale.ar => false,
};

/// Vrai quand le jour de la semaine et le nom d'une langue s'ecrivent sans
/// majuscule au milieu d'une phrase : francais, espagnol et portugais, pas
/// l'anglais ; l'arabe n'a pas de majuscule.
bool get languesEnMinuscule => switch (LocaleSettings.currentLocale) {
  AppLocale.fr || AppLocale.es || AppLocale.pt => true,
  AppLocale.en || AppLocale.ar => false,
};

/// Vrai quand la decimale s'ecrit avec une virgule (« 8,1 Mo »).
bool get decimaleAVirgule => languesEnMinuscule;

/// [date] (un mois, ou un jour et un mois) suivie de son annee.
String avecAnnee(String date, int annee) =>
    _moisDeAnnee ? '$date de $annee' : '$date $annee';

/// « 21 septembre 2026 », « 21 de septiembre de 2026 ».
String jourMoisAnnee(DateTime jour) {
  final String mois = t.commun.dates.mois[jour.month - 1];
  return avecAnnee(
    _moisDeAnnee ? '${jour.day} de $mois' : '${jour.day} $mois',
    jour.year,
  );
}

/// « septembre 2026 », « septiembre de 2026 ».
String moisAvecAnnee(DateTime jour) =>
    avecAnnee(t.commun.dates.mois[jour.month - 1], jour.year);

/// Le jour [jour] du mois tel qu'il s'ecrit dans une date : « 1er » pour le
/// premier, le nombre sinon.
String jourDuMois(int jour) =>
    jour == 1 ? t.commun.dates.premierJour : jour.toString();
