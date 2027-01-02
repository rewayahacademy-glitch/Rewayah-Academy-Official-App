/// CY-E1 : les mots de la page « Demandes de creneaux ». Rien n'est calcule :
/// les jours, les heures, l'attente et les nombres viennent du serveur ; ces
/// fonctions ne font que les dire.
library;

import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/i18n/dates_appareil.dart' show dateDansLaPhrase;
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/apercu_creneau.dart' show fuseauAcademieDefaut;
import '../../core/tc_horloge/creneau_chez_moi.dart'
    show creneauDansFuseau, fuseauVuConnu, maintenantDesCreneaux;
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/tc_horloge/mon_horloge.dart' show chezMoi, horlogeAcademie;
import '../parcours_offres/libelles_vitrine.dart'
    show joindre, libelleHeureVitrine, libelleJourVitrine, majuscule;

/// « Mardi, jeudi, samedi à 19:00 » ; des heures differentes : « Mardi
/// 19:00, jeudi 20:00 ». Vide sans creneau.
String creneauEnMots(List<JourHeure> creneau) {
  if (creneau.isEmpty) return '';
  final bool memeHeure = creneau.every(
    (JourHeure c) =>
        c.heure == creneau.first.heure && c.minute == creneau.first.minute,
  );
  if (memeHeure) {
    return LibellesGroupe.insecable(
      t.cy.jourHeure(
        jours: majuscule(
          joindre(creneau.map((JourHeure c) => libelleJourVitrine(c.jour))),
        ),
        heure: libelleHeureVitrine(creneau.first.heure, creneau.first.minute),
      ),
    );
  }
  return majuscule(
    joindre(
      creneau.map(
        (JourHeure c) =>
            '${libelleJourVitrine(c.jour)} ${libelleHeureVitrine(c.heure, c.minute)}',
      ),
    ),
  );
}

/// Le creneau chez la famille, puis a La Mecque, sur deux lignes (directeur,
/// 31/12/2026). L'horloge de La Mecque se calcule depuis le fuseau de la famille
/// ([fuseauxDesCreneaux] le lit une fois) ; tant qu'il n'est pas lu, sa ligne se
/// tait. Sans creneau de famille, l'heure de Paris du serveur.
String creneauDeuxHeures(
  List<JourHeure> famille,
  String? fuseau, {
  List<JourHeure> paris = const <JourHeure>[],
}) {
  if (famille.isEmpty) {
    return paris.isEmpty ? '' : t.cy.aParis(creneau: creneauEnMots(paris));
  }
  final List<JourHeure> mecque = creneauALaMecque(famille, fuseau);
  return <String>[
    t.cy.chezFamille(creneau: creneauEnMots(famille)),
    if (mecque.isNotEmpty) t.cy.aLaMecque(creneau: creneauEnMots(mecque)),
  ].join('\n');
}

/// Les memes cours a l'heure de La Mecque ; vide quand le fuseau de la famille
/// n'est pas lu ou que le calcul n'est pas sur.
List<JourHeure> creneauALaMecque(List<JourHeure> famille, String? fuseau) {
  final FuseauVu? origine = fuseau == null ? null : fuseauVuConnu(fuseau);
  if (origine == null) return const <JourHeure>[];
  final List<JourHeure> lus = <JourHeure>[
    for (final JourHeure c in famille)
      if (creneauDansFuseau(
            jour: c.jour,
            heure: c.heure,
            minute: c.minute,
            origine: origine,
            // La Mecque n'a jamais de changement d'heure.
            vers:
                horlogeAcademie ??
                const FuseauVu(
                  fuseau: fuseauAcademieDefaut,
                  decalage: Duration(hours: 3),
                ),
            maintenant: maintenantDesCreneaux(),
          )
          case (:final int jour, :final int heure, :final int minute))
        JourHeure(jour: jour, heure: heure, minute: minute),
  ];
  return lus.length == famille.length ? lus : const <JourHeure>[];
}

/// Une date courte, au jour que l'ecran montre ([chezMoi]) : « mardi 1 decembre ».
String dateCourte(DateTime d) {
  final DateTime l = chezMoi(d);
  return enTeteArabe(
    t.commun.dates.jourDate(
      jour: t.commun.dates.jours[l.weekday - 1],
      numero: l.day,
      mois: t.commun.dates.mois[l.month - 1],
    ),
  );
}

/// La meme date au milieu d'une phrase (« Zakaria, le dimanche 29 novembre », «
/// avant le mardi 1 decembre ») : en francais, le jour prend une minuscule ;
/// l'anglais garde sa majuscule, l'arabe n'en a pas.
String dateDansPhrase(DateTime d) => dateDansLaPhrase(dateCourte(d));
