// « La semaine » : ce que la page montre, et ce qu'une feuille a imprimer
// montrera. Aucun widget ici : [Semaine] est deja du texte, dans l'ordre de la
// lecture ; la page et la feuille lisent le meme objet.

import 'package:flutter/foundation.dart';

import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/planning/service_planning.dart' show Creneau;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart';
import '../../core/tc_horloge/mon_horloge.dart';

/// Comment se lit le detail d'une ligne.
enum TonLigne {
  /// Un fait ordinaire.
  calme,

  /// Ce cours n'aura pas lieu comme prevu, ou quelqu'un manque.
  alerte,
}

/// Un cours de la semaine.
@immutable
class LigneSemaine {
  /// Cree la ligne.
  const LigneSemaine({
    required this.id,
    required this.debut,
    required this.fin,
    required this.titre,
    required this.detail,
    this.ailleurs = const <String>[],
    this.surPapier,
    this.ton = TonLigne.calme,
    this.raison,
    this.barree = false,
    this.occupe = true,
    this.personneId,
    this.portrait,
    this.groupeId,
    this.eleveId,
  });

  /// La cle de la ligne (une seance, et l'eleve quand le foyer en a plusieurs).
  final String id;

  /// Le debut et la fin.
  final DateTime debut;

  /// Voir [debut].
  final DateTime fin;

  /// « Adam », « Al-Fajr ».
  final String titre;

  /// La seule chose a savoir.
  final String detail;

  /// L'heure de l'autre : « 18 h à Paris », « 20 h chez Omar ». Vide quand
  /// c'est la meme heure, ou quand on ne la connait pas.
  final List<String> ailleurs;

  /// Les memes heures d'ailleurs pour un papier, ou la ville est toujours
  /// dite (« 21 h chez Salma, à La Mecque ») ; nul : [ailleurs] la dit deja.
  final List<String>? surPapier;

  /// Le ton de [detail].
  final TonLigne ton;

  /// Pourquoi la seance est annulee.
  final String? raison;

  /// L'heure ne tient plus.
  final bool barree;

  /// Le cours prend du temps de l'enseignant.
  final bool occupe;

  /// La personne dont on montre le portrait ; `null` : une classe.
  final String? personneId;

  /// Le nom du portrait ; par defaut [titre].
  final String? portrait;

  /// La classe a ouvrir, ou `null`.
  final String? groupeId;

  /// L'eleve du foyer, pour ouvrir sa classe.
  final String? eleveId;

  /// « 20:00 », a l'heure de la personne.
  String get heure => heureChezMoi(debut);
}

/// Un intervalle de temps.
typedef Intervalle = ({DateTime debut, DateTime fin});

/// Un jour qui a au moins un cours.
@immutable
class JourSemaine {
  /// Cree le jour.
  const JourSemaine({required this.titre, required this.lignes, this.libre});

  /// « Aujourd'hui, mercredi », « Vendredi », « Vendredi 9 janvier ».
  final String titre;

  /// Ses cours, dans l'ordre de l'heure.
  final List<LigneSemaine> lignes;

  /// « Libre de 22 h 15 à 22 h 30 », ou `null`.
  final String? libre;
}

/// Ce que la page montre.
@immutable
class Semaine {
  /// Cree la semaine.
  const Semaine({
    required this.titre,
    required this.lieu,
    required this.cetteSemaine,
    required this.suivante,
    this.plusTard = const <JourSemaine>[],
  });

  /// « Ma semaine », « La semaine ».
  final String titre;

  /// A quelle heure se lit la page : « Heure de La Mecque ».
  final String lieu;

  /// D'aujourd'hui a dimanche.
  final List<JourSemaine> cetteSemaine;

  /// De lundi a dimanche prochains.
  final List<JourSemaine> suivante;

  /// Au-dela : seulement les cours annules ou reportes, ce qu'une notification
  /// de fermeture ou de report annonce.
  final List<JourSemaine> plusTard;

  /// Vrai sans aucun cours.
  bool get vide => cetteSemaine.isEmpty && suivante.isEmpty && plusTard.isEmpty;
}

/// Le jour civil, en UTC : deux jours se comparent sans passage a l'heure
/// d'ete.
DateTime _jour(DateTime murale) =>
    DateTime.utc(murale.year, murale.month, murale.day);

/// La fenetre de la page, en jours : aujourd'hui, le lundi prochain, celui
/// d'apres.
({DateTime aujourdhui, DateTime lundi, DateTime fin}) fenetreSemaine(
  DateTime maintenant,
) {
  final DateTime a = _jour(chezMoi(maintenant));
  final DateTime lundi = a.add(Duration(days: 8 - a.weekday));
  return (
    aujourdhui: a,
    lundi: lundi,
    fin: lundi.add(const Duration(days: DateTime.daysPerWeek)),
  );
}

/// Vrai pour un cours que la page montre : d'aujourd'hui, meme fini, a la fin
/// de la semaine prochaine ; au-dela, seulement s'il est annule ou reporte
/// ([change]).
bool surLaPage(DateTime debut, DateTime maintenant, {required bool change}) {
  final ({DateTime aujourdhui, DateTime lundi, DateTime fin}) f =
      fenetreSemaine(maintenant);
  final DateTime j = _jour(chezMoi(debut));
  return !j.isBefore(f.aujourdhui) && (change || j.isBefore(f.fin));
}

/// Range les [lignes] par jour. [libres] : les heures libres de l'enseignant.
Semaine composerSemaine({
  required String titre,
  required List<LigneSemaine> lignes,
  required DateTime maintenant,
  List<Intervalle> libres = const <Intervalle>[],
}) {
  final ({DateTime aujourdhui, DateTime lundi, DateTime fin}) f =
      fenetreSemaine(maintenant);
  final Map<DateTime, List<LigneSemaine>> parJour =
      <DateTime, List<LigneSemaine>>{};
  for (final LigneSemaine l in <LigneSemaine>[
    for (final LigneSemaine l in lignes)
      if (surLaPage(l.debut, maintenant, change: l.barree)) l,
  ]..sort(_parHeure)) {
    parJour.putIfAbsent(_jour(chezMoi(l.debut)), () => <LigneSemaine>[]).add(l);
  }
  JourSemaine jour(DateTime j, List<LigneSemaine> l) {
    final DateTime murale = chezMoi(l.first.debut);
    final String nom = t.disponibilites.joursLongs[j.weekday - 1];
    return JourSemaine(
      titre: j == f.aujourdhui
          ? t.semaine.aujourdhui(jour: nom)
          : j.isBefore(f.lundi)
          ? t.commun.dates.jours[j.weekday - 1]
          : dateDeLAppareil(murale),
      lignes: l,
      libre: phraseLibre(<Intervalle>[
        for (final Intervalle i in libres)
          if (_jour(chezMoi(i.debut)) == j) i,
      ]),
    );
  }

  return Semaine(
    titre: titre,
    lieu: lieuDesHeures(maintenant),
    cetteSemaine: <JourSemaine>[
      for (final MapEntry<DateTime, List<LigneSemaine>> e in parJour.entries)
        if (e.key.isBefore(f.lundi)) jour(e.key, e.value),
    ],
    suivante: <JourSemaine>[
      for (final MapEntry<DateTime, List<LigneSemaine>> e in parJour.entries)
        if (!e.key.isBefore(f.lundi) && e.key.isBefore(f.fin))
          jour(e.key, e.value),
    ],
    plusTard: <JourSemaine>[
      for (final MapEntry<DateTime, List<LigneSemaine>> e in parJour.entries)
        if (!e.key.isBefore(f.fin)) jour(e.key, e.value),
    ],
  );
}

int _parHeure(LigneSemaine a, LigneSemaine b) {
  final int h = a.debut.compareTo(b.debut);
  return h != 0 ? h : a.titre.compareTo(b.titre);
}

/// « Heure de La Mecque », « Heure de chez vous, à Paris », « Heure de cet
/// appareil ».
String lieuDesHeures(DateTime maintenant) {
  final String? iana = fuseauChezMoi(maintenant);
  if (iana == null) return t.tuteur.accueil.heureAppareil;
  return iana == horlogeAcademie?.fuseau
      ? t.tc.groupe.horloges.heureMecque
      : t.semaine.chezVous(aVille: dansLaVille(iana));
}

/// « à Paris », « au Caire », « à La Mecque » : jamais le nom technique du
/// fuseau.
String dansLaVille(String iana) {
  final String ville = iana == 'Asia/Riyadh'
      ? t.tc.groupe.horloges.laMecque
      // Le nom usuel : la table commune dit encore « London » en francais.
      : t.semaine.villes[cleVilleFuseau(iana)] ?? villeDuFuseauLibelle(iana);
  return LocaleSettings.currentLocale == AppLocale.fr && ville.startsWith('Le ')
      ? 'au\u00A0${ville.substring(3)}'
      : t.semaine.dansLaVille(ville: ville);
}

/// L'heure dans une phrase : « 18 h », « 19 h 45 » en francais, « 18:00 »
/// ailleurs.
String heureEnPhrase(DateTime murale) {
  if (LocaleSettings.currentLocale != AppLocale.fr) {
    return heureDeLAppareil(murale);
  }
  return LibellesGroupe.insecable(
    murale.minute == 0
        ? t.tc.groupe.duree.heures(heures: murale.hour)
        : t.tc.groupe.duree.heuresMinutes(
            heures: murale.hour,
            minutes: murale.minute.toString().padLeft(2, '0'),
          ),
  );
}

/// L'heure de [debut] chez l'autre, avec son jour quand il n'est pas le meme ;
/// `null` quand c'est la meme heure ou quand elle n'est pas sure. [prenom] :
/// « chez Omar » ; sans lui, la ville.
String? heureAilleurs(DateTime debut, FuseauVu f, {String? prenom}) {
  final DateTime utc = debut.toUtc();
  final DateTime? la = f.muraleA(utc);
  if (la == null) return null;
  final DateTime ici = chezMoi(debut);
  final bool memeJour = _jour(la) == _jour(ici);
  if (memeJour && la.hour == ici.hour && la.minute == ici.minute) return null;
  final String heure = heureEnPhrase(la);
  final String jour = t.commun.dates.jours[la.weekday - 1];
  if (prenom != null) {
    return memeJour
        ? t.semaine.chez(heure: heure, prenom: prenom)
        : t.semaine.chezJour(jour: jour, heure: heure, prenom: prenom);
  }
  final String ville = dansLaVille(f.fuseau);
  return memeJour
      ? t.semaine.ailleurs(heure: heure, aVille: ville)
      : t.semaine.ailleursJour(jour: jour, heure: heure, aVille: ville);
}

/// Sous cette duree, un trou n'est pas une heure libre.
const Duration trouMinimal = Duration(minutes: 15);

/// Entre deux cours, un trou plus court est une pause, pas une heure libre.
const Duration pauseMaximale = Duration(minutes: 30);

/// Les heures declarees libres qui restent : les cases de la semaine type, a
/// partir de maintenant, sans les [occupes]. [fuseau] : celui du profil ; une
/// case posee dans un autre fuseau est ecartee, jamais montree a une heure
/// fausse.
List<Intervalle> heuresLibres({
  required Iterable<Creneau> creneaux,
  required FuseauVu fuseau,
  required Iterable<Intervalle> occupes,
  required DateTime maintenant,
}) {
  final List<Creneau> cases = <Creneau>[
    for (final Creneau c in creneaux)
      if (c.fuseau == fuseau.fuseau) c,
  ];
  if (cases.isEmpty) return const <Intervalle>[];
  // Au quart d'heure suivant : « Libre de 21 h 15 », jamais « de 21 h 07 ».
  final int quart = trouMinimal.inMicroseconds;
  final DateTime depart = DateTime.fromMicrosecondsSinceEpoch(
    (maintenant.microsecondsSinceEpoch / quart).ceil() * quart,
    isUtc: true,
  );
  final ({DateTime aujourdhui, DateTime lundi, DateTime fin}) f =
      fenetreSemaine(maintenant);
  final List<Intervalle> ouvertes = <Intervalle>[];
  for (
    DateTime j = f.aujourdhui.subtract(const Duration(days: 1));
    !j.isAfter(f.fin);
    j = j.add(const Duration(days: 1))
  ) {
    for (final Creneau c in cases) {
      if (c.jour != j.weekday) continue;
      final DateTime murale = j.add(Duration(hours: c.heure));
      final Duration? d = fuseau.decalageA(murale.subtract(fuseau.decalage));
      if (d == null) continue;
      final DateTime debut = murale.subtract(d);
      ouvertes.add((debut: debut, fin: debut.add(const Duration(hours: 1))));
    }
  }
  ouvertes.sort((Intervalle a, Intervalle b) => a.debut.compareTo(b.debut));
  final List<Intervalle> plages = <Intervalle>[];
  for (final Intervalle o in ouvertes) {
    if (plages.isNotEmpty && !o.debut.isAfter(plages.last.fin)) {
      final Intervalle derniere = plages.removeLast();
      plages.add((
        debut: derniere.debut,
        fin: o.fin.isAfter(derniere.fin) ? o.fin : derniere.fin,
      ));
    } else {
      plages.add(o);
    }
  }
  final List<Intervalle> pris = <Intervalle>[
    (debut: DateTime.utc(depart.year - 1), fin: depart),
    for (final Intervalle o in occupes)
      (debut: o.debut.toUtc(), fin: o.fin.toUtc()),
  ]..sort((Intervalle a, Intervalle b) => a.debut.compareTo(b.debut));
  final List<Intervalle> restent = <Intervalle>[];
  for (final Intervalle p in plages) {
    DateTime curseur = p.debut;
    bool apresUnCours = false;
    for (final Intervalle o in pris) {
      if (!o.fin.isAfter(curseur) || !o.debut.isBefore(p.fin)) continue;
      if (o.debut.difference(curseur) >=
          (apresUnCours ? pauseMaximale : trouMinimal)) {
        restent.add((debut: curseur, fin: o.debut));
      }
      curseur = o.fin;
      apresUnCours = o.fin != depart;
    }
    if (p.fin.difference(curseur) >= trouMinimal) {
      restent.add((debut: curseur, fin: p.fin));
    }
  }
  return restent;
}

/// « Libre de 9 h à 12 h et de 14 h à 15 h », ou `null`.
String? phraseLibre(List<Intervalle> plages) {
  if (plages.isEmpty) return null;
  final List<String> mots = <String>[
    for (final Intervalle i in plages)
      t.semaine.plage(de: heureEnPhrase(chezMoi(i.debut)), a: _finEnPhrase(i)),
  ];
  return t.semaine.libre(
    plages: mots.length == 1
        ? mots.single
        : t.semaine.plagesEt(
            premieres: mots
                .sublist(0, mots.length - 1)
                .join(t.recrutement.parcours.creneaux.separateurListe),
            derniere: mots.last,
          ),
  );
}

String _finEnPhrase(Intervalle i) {
  final DateTime fin = chezMoi(i.fin);
  return fin.hour == 0 && fin.minute == 0
      ? t.semaine.minuit
      : heureEnPhrase(fin);
}
