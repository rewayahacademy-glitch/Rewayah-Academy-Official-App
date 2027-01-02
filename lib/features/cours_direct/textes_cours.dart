/// Les phrases d'un cours en direct, les memes sur la carte et dans la salle :
/// qui tient le cours, depuis quand, et ce qui est en train de se faire.
library;

import '../../core/cours_direct/cours_direct.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/mon_horloge.dart';

/// La phrase vraie d'un cours.
String veriteDuCours(CoursDirect c) {
  final d = t.coursDirect;
  if (!c.commence) {
    final String debut = heureChezMoi(c.debut);
    return c.present
        ? d.avantPresent(heure: debut, nom: c.tenuPar.nom)
        : d.avantAbsent(heure: debut, nom: c.tenuPar.nom);
  }
  if (c.present) {
    final String depuis = heureChezMoi(c.depuis ?? c.debut);
    if (c.parMoi) return d.tenuMoi(heure: depuis);
    return c.role == RoleDuCours.direction
        ? d.tenuDirection(heure: depuis)
        : d.tenu(nom: c.tenuPar.nom, heure: depuis);
  }
  final DateTime? depuis = c.personneDepuis;
  final int minutes = depuis == null ? 0 : c.minutesDepuis(depuis);
  return <String>[
    minutes > 0
        ? LibellesGroupe.insecable(d.personneDepuis(n: '$minutes'))
        : d.personne,
    if (c.elevesPresents > 0) d.attendent(n: c.elevesPresents),
    if (c.designe && !c.designeEntre)
      c.proposerAutre
          ? d.proposerAutre(nom: c.tenuPar.nom)
          : d.designe(nom: c.tenuPar.nom)
    else if (c.recherche)
      d.recherche,
  ].join(' ');
}

/// Les personnes dans la salle, ou `null` quand il n'y a personne.
String? presentsDuCours(CoursDirect c) {
  final List<String> noms = <String>[
    if (c.present)
      c.role == RoleDuCours.direction ? t.coursDirect.direction : c.tenuPar.nom,
    if (c.directionPresente && !(c.present && c.role == RoleDuCours.direction))
      t.coursDirect.direction,
    for (final EleveDuCours e in c.eleves)
      if (e.etat == EtatEleveDuCours.present) e.nom,
  ];
  return noms.isEmpty ? null : t.coursDirect.presents(noms: noms.join(', '));
}

/// Pourquoi un eleve reste dehors, ou `null`.
String? dehorsDuCours(EleveDuCours e) => switch (e.motif) {
  MotifEleveDehors.paiement => t.coursDirect.dehors.paiement(nom: e.nom),
  MotifEleveDehors.compte => t.coursDirect.dehors.compte(nom: e.nom),
  MotifEleveDehors.exclu => t.coursDirect.dehors.exclu(nom: e.nom),
  null => null,
};

/// La phrase d'un geste qui n'a pas abouti.
String refusDuCours(Object erreur) {
  final r = t.coursDirect.refus;
  return switch (erreur) {
    CoursRefuse(refus: RefusCours.tenu) => r.tenu,
    CoursRefuse(refus: RefusCours.indisponible) => r.indisponible,
    CoursRefuse(refus: RefusCours.sansEleve) => r.sansEleve,
    CoursRefuse(refus: RefusCours.incompatible) => r.incompatible,
    CoursRefuse(refus: RefusCours.occupe) => r.occupe,
    CoursRefuse(refus: RefusCours.horsDeLaSalle) => r.horsDeLaSalle,
    CoursRefuse(refus: RefusCours.interdit) => r.interdit,
    _ => r.nonConfirme,
  };
}
