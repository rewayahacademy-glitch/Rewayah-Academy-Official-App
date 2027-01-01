// Les phrases d'une fiche, tirees de `FichePartage` et des textes de
// l'application (`fichePartage.feuille`). Un seul endroit pour la feuille A4 et
// la story : les deux disent la meme chose avec les memes mots.
library;

import '../../core/fiche_partage/fiche_partage.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/presence/presence_finie.dart';
import '../../core/presence/service_presence.dart' show PresenceTemps;
import '../../core/tc_horloge/creneau_chez_moi.dart' show nomFuseauClasse;

/// Le mot avec sa premiere lettre en capitale (l'arabe n'en a pas).
String _capitale(String mot) => mot.isEmpty
    ? mot
    : mot.replaceRange(0, 1, mot.substring(0, 1).toUpperCase());

/// Le mot de la situation (« En classe »).
String libelleSituation(SituationFiche s) {
  final k = t.fichePartage.feuille.situations;
  return switch (s) {
    SituationFiche.enClasse => k.enClasse,
    SituationFiche.sansClasse => k.sansClasse,
    SituationFiche.enPause => k.enPause,
    SituationFiche.suspendu => k.suspendu,
  };
}

/// La phrase qui suit le mot de la situation ; `null` en classe (le nom de la
/// classe la dit). La suspension ne donne pas son motif : l'A4 dit le
/// paiement en un seul mot, dans ses reperes, et la story n'en dit rien.
String? precisionSituation(SituationFiche s) {
  final k = t.fichePartage.feuille.precisions;
  return switch (s) {
    SituationFiche.enClasse => null,
    SituationFiche.sansClasse => k.sansClasse,
    SituationFiche.enPause => k.enPause,
    SituationFiche.suspendu => k.suspendu,
  };
}

/// « 13 décembre 2026 ».
String dateLongue(DateTime d) => t.fichePartage.feuille.date(
  jour: d.day.toString(),
  mois: t.commun.dates.mois[d.month - 1],
  annee: d.year.toString(),
);

/// « Lundi 7 décembre », pour une ligne du tableau des seances.
String dateSeance(DateTime d) => _capitale(
  t.fichePartage.feuille.dateSeance(
    jour: t.commun.dates.jours[d.weekday - 1],
    numero: d.day.toString(),
    mois: t.commun.dates.mois[d.month - 1],
  ),
);

/// Le jour et l'heure d'un creneau, a l'heure de la ville de la classe
/// (« Lundi », « 18:30 ») : une feuille qui circule ne connait pas le fuseau
/// de celui qui la lit ; [noteFuseau] dit lequel.
({String jour, String heure}) partiesHoraire(HoraireFiche h) => (
  jour: _capitale(t.disponibilites.joursLongs[h.jour - 1]),
  heure:
      '${h.heure.toString().padLeft(2, '0')}:'
      '${h.minute.toString().padLeft(2, '0')}',
);

/// « Heure de La Mecque » : le fuseau des heures de la fiche.
String noteFuseau(String fuseau) => t.fichePartage.feuille.horaire.fuseau(
  deVille: deDevant(nomFuseauClasse(fuseau)),
);

/// La presence d'une seance : le mot accorde, ou la phrase de la famille quand
/// elle porte des minutes ; puis qui l'a corrigee.
String libelleSeance(SeanceFichePartage s, {bool? feminin}) => <String>[
  switch (s.presence) {
    PresenceFiche.enRetard when s.retardMinutes != null => phraseRetard(
      s.retardMinutes,
    ),
    PresenceFiche.partielle => phrasePresenceFinie(
      PresenceTemps.partielle,
      minutesConnectees: s.minutesConnectees,
    )!,
    PresenceFiche.excusee when s.corrigePar == null =>
      feminin ?? false ? t.absenceEleve.absente : t.absenceEleve.absent,
    _ => libellePresence(s.presence, feminin: feminin),
  },
  ?phraseCorrection(s.corrigePar),
].join(' · ');

/// Le mot d'une presence, accorde au genre de l'eleve ([feminin]) ; genre
/// inconnu : la seance « Suivie » ou « Non suivie ».
String libellePresence(PresenceFiche p, {bool? feminin}) {
  final k = t.fichePartage.feuille.presence;
  return switch (p) {
    PresenceFiche.presente => switch (feminin) {
      true => k.presentFeminin,
      false => k.presentMasculin,
      null => k.presentNeutre,
    },
    PresenceFiche.enRetard => switch (feminin) {
      true => k.enRetardFeminin,
      false => k.enRetardMasculin,
      null => k.enRetardNeutre,
    },
    PresenceFiche.partielle => t.historique.seance.presencePartielle,
    PresenceFiche.absente => switch (feminin) {
      true => k.absentFeminin,
      false => k.absentMasculin,
      null => k.absentNeutre,
    },
    PresenceFiche.excusee => k.excusee,
  };
}

/// Le mot du paiement du mois.
String libellePaiement(PaiementFichePartage p) {
  final k = t.fichePartage.feuille.paiement;
  return switch (p) {
    PaiementFichePartage.regle => k.regle,
    PaiementFichePartage.aRegler => k.aRegler,
    PaiementFichePartage.enRetard => k.enRetard,
    PaiementFichePartage.aVerifier => t.adulte.recharge.aVerifier.pastille,
  };
}

/// « 7 séances suivies sur 8 », ou « Aucune séance pour l'instant. »
String resumePresence(FichePartage f) => f.seancesTotal == 0
    ? t.fichePartage.feuille.presence.aucune
    : t.fichePartage.feuille.presence.resume(
        suivies: f.seancesSuivies,
        total: f.seancesTotal.toString(),
      );

/// Une valeur libre (prenom, classe, niveau) prete pour une ligne : quand elle
/// a des espaces, ses noms composes ne se coupent plus a leur trait d'union
/// (« Al-Moubarak » reste entier, la ligne se coupe a l'espace) ; sans espace,
/// le trait d'union reste le seul endroit ou couper un nom trop long.
String insecableAuTrait(String valeur) =>
    valeur.contains(' ') ? valeur.replaceAll('-', '-\u2060') : valeur;
