/// ABSENCE-PERIODE (11/12/2026) : les mots d'une absence annoncee, communs a
/// la page de l'enseignant et a la section de la direction. Rien n'est
/// calcule : chaque nombre vient du serveur.
library;

import '../../core/calendrier/libelles_calendrier.dart';
import '../../core/enseignant/port_absences_periode.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';

/// « Du 14 décembre 2026 au 18 décembre 2026 ».
String periodeAbsenceEnMots(AbsencePeriode p) => t.absencePeriode.periode(
  depart: jourEnMots(p.depart),
  retour: jourEnMots(p.retour),
);

/// Le mot de l'etat d'une periode.
String libelleEtatAbsencePeriode(EtatAbsencePeriode etat) {
  final e = t.absencePeriode.etats;
  return switch (etat) {
    EtatAbsencePeriode.aVenir => e.aVenir,
    EtatAbsencePeriode.enCours => e.enCours,
    EtatAbsencePeriode.terminee => e.terminee,
    EtatAbsencePeriode.annulee => e.annulee,
  };
}

/// Les lignes sous la periode : les seances, et le retour avance.
String descriptionAbsencePeriode(AbsencePeriode p) {
  final d = t.absencePeriode.details;
  return <String>[
    d.seances(n: '${p.seances}'),
    d.confiees(n: '${p.seancesDeclarees}'),
    d.prises(n: '${p.seancesRemplacees}'),
    if (p.ecourtee) d.retourAvance(jour: jourEnMots(p.retourInitial)),
  ].join('\n');
}

/// Le premier jour de retour qu'on peut encore choisir pour avancer le retour :
/// le lendemain du depart, et jamais avant aujourd'hui (le serveur le verifie).
DateTime premierRetourPossible(AbsencePeriode p, DateTime aujourdhui) {
  final DateTime lendemain = p.depart.add(const Duration(days: 1));
  return lendemain.isAfter(aujourdhui) ? lendemain : aujourdhui;
}

/// Le dernier jour de retour qu'on peut choisir : la veille du retour annonce.
DateTime dernierRetourPossible(AbsencePeriode p) =>
    p.retour.subtract(const Duration(days: 1));

/// Vrai si le retour peut encore etre avance d'au moins un jour.
bool retourAvancable(AbsencePeriode p, DateTime aujourdhui) =>
    p.ecourtable &&
    !premierRetourPossible(p, aujourdhui).isAfter(dernierRetourPossible(p));

/// Vrai si l'enseignant a un geste sur cette periode (avancer, annuler).
bool absenceModifiable(AbsencePeriode p, DateTime aujourdhui) =>
    p.annulable || retourAvancable(p, aujourdhui);

/// La phrase d'un refus du serveur. [mes] donne la regle quand le refus la
/// cite.
String libelleRefusAbsence(
  MotifAbsenceRefusee motif, {
  MesAbsencesPeriode? mes,
}) {
  final r = t.absencePeriode.refus;
  return switch (motif) {
    MotifAbsenceRefusee.preavis =>
      mes == null
          ? r.preavis
          : r.preavisJour(jour: jourEnMots(mes.premierDepart)),
    MotifAbsenceRefusee.tropLongue =>
      mes == null
          ? r.tropLongue
          : LibellesGroupe.insecable(
              r.tropLongueJours(n: '${mes.dureeMaxJours}'),
            ),
    MotifAbsenceRefusee.tropLoin => r.tropLoin,
    MotifAbsenceRefusee.chevauchement => r.chevauchement,
    MotifAbsenceRefusee.dates => r.dates,
    MotifAbsenceRefusee.commencee => r.commencee,
    MotifAbsenceRefusee.terminee => r.terminee,
    MotifAbsenceRefusee.introuvable => r.introuvable,
    MotifAbsenceRefusee.nonAutorisee => r.nonAutorisee,
    MotifAbsenceRefusee.inconnu => r.inconnu,
  };
}
