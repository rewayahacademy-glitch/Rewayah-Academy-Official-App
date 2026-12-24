/// CTA-FIN-1 : le bouton principal d'une seance selon son moment.
///
/// **Fonctions pures, sans widget, sans horloge propre** : le temps arrive en
/// parametre, la fenetre d'acces et la grace viennent de la base (jamais de
/// valeur redeclaree ici, ADR-005). Le bouton d'une seance n'est jamais grise :
/// il change de sens selon le moment (regle K-56).
///
/// | Moment                                         | Etat            |
/// |------------------------------------------------|-----------------|
/// | avant l'ouverture de la salle                  | [preparer]      |
/// | salle ouverte, jusqu'a la fin (et au-dela tant  | [rejoindre]     |
/// | que la salle est ouverte : le cours deborde)   |                 |
/// | salle fermee, point de fin de seance attendu   | [remplirPoint]  |
/// | salle fermee, point envoye                     | [voirPoint]     |
/// | sinon, cahier qui la couvre manquant (*)       | [remplirCahier] |
/// | sinon, cahier qui la couvre depose (*)         | [voirCahier]    |
/// | seance annulee ou enseignant absent            | [voirClasse]    |
///
/// (*) La regle est celle du serveur (`private.cahier_semaine_couvert`) : le
/// cahier de la semaine avant la coupure C3, le cahier de CETTE seance a
/// partir d'elle (CAHIER-C3-LISTE, decision du directeur du 05/11).
library;

import '../domain/enums.dart';
import '../point_seance/port_point_seance.dart' show EtatPoint;
import '../tc_horloge/fenetre_seance.dart';
import '../video/pre_vol.dart' show seuleAvantSalleOuverte;
import 'modeles_enseignant.dart';

/// Le sens du bouton principal d'une seance.
enum EtatCtaSeance {
  /// Avant l'heure : « Preparer la seance ».
  preparer,

  /// Pendant le creneau, et tant que la salle est ouverte : « Rejoindre la
  /// salle ».
  rejoindre,

  /// Temps ecoule, point de fin de seance attendu : « Ecrire le point de fin
  /// de seance » (le versement du mois en depend, jamais du cahier).
  remplirPoint,

  /// Point envoye : « Voir le point de fin de seance », en lien discret.
  voirPoint,

  /// Temps ecoule, cahier non depose : « Remplir le cahier de transmission »
  /// (obligatoire).
  remplirCahier,

  /// Cahier depose : « Voir le cahier », en lien discret.
  voirCahier,

  /// La seance n'aura pas lieu : « Voir la Classe ».
  voirClasse;

  /// Il reste quelque chose a ecrire apres le cours.
  bool get aCompleter => this == remplirPoint || this == remplirCahier;

  /// Ce qui etait a ecrire apres le cours l'est.
  bool get complete => this == voirPoint || this == voirCahier;
}

/// L'etat du bouton, avec ce qu'il faut pour la pastille.
class CtaSeance {
  /// Cree un etat de bouton.
  const CtaSeance({
    required this.etat,
    required this.enDirect,
    this.essaiSeulement = false,
  });

  /// Le sens du bouton.
  final EtatCtaSeance etat;

  /// Vrai quand la seance se tient (de T0 a la fermeture de la salle,
  /// prolongation comprise) : la pastille « En direct » se montre.
  final bool enDirect;

  /// Vrai de T-20 a T-5, quand [etat] vaut [EtatCtaSeance.rejoindre] mais que
  /// seule l'avant-salle est ouverte : le bouton dit « Essayer la camera et le
  /// micro ».
  final bool essaiSeulement;
}

/// Ce que la base dit de la salle, a partir du statut de la seance.
///
/// `true` : la salle est ouverte. `false` : la seance est close. `null` :
/// information absente, la grace de [FenetreSeance] tranche.
bool? salleOuverteSelon(StatutSeance? statut) => switch (statut) {
  StatutSeance.enCours => true,
  StatutSeance.terminee ||
  StatutSeance.eleveAbsent ||
  StatutSeance.incidentTechnique => false,
  _ => null,
};

/// L'etat du bouton principal d'une seance a [maintenant].
///
/// [fenetreAcces] et [graceApresFin] sont les bornes de la base. [statut] est
/// celui que la base a decide : il l'emporte sur l'heure quand il dit que la
/// salle est ouverte (un cours qui deborde garde « Rejoindre la salle ») ou
/// close (un cours termine en avance passe au cahier).
///
/// [point] : ce que le serveur dit du point de fin de seance. Tant qu'il est
/// attendu, ou que son etat n'est pas connu alors que la regle s'applique, le
/// bouton mene au point : envoyer un cahier a sa place laisserait la paie en
/// attente.
CtaSeance ctaSeance({
  required DateTime maintenant,
  required DateTime debut,
  required DateTime fin,
  required bool cahierDepose,
  required Duration fenetreAcces,
  required Duration graceApresFin,
  StatutSeance? statut,
  EtatPoint point = EtatPoint.horsRegle,
}) {
  if ((statut?.estAnnulee ?? false) ||
      statut == StatutSeance.enseignantAbsent) {
    return const CtaSeance(etat: EtatCtaSeance.voirClasse, enDirect: false);
  }
  final FenetreSeance fenetre = FenetreSeance(
    debutUtc: debut.toUtc(),
    finPrevueUtc: fin.toUtc(),
    fenetreAcces: fenetreAcces,
    graceApresFin: graceApresFin,
  );
  final bool? ouverte = salleOuverteSelon(statut);
  final DateTime instant = maintenant.toUtc();
  // Close par la base apres le debut : le temps prevu ne change plus rien.
  final bool close = ouverte == false && !instant.isBefore(fenetre.debutUtc);
  final PhaseSeance phase = close
      ? PhaseSeance.terminee
      : fenetre.phaseA(instant, seanceOuverte: ouverte);
  return switch (phase) {
    PhaseSeance.avantFenetre => const CtaSeance(
      etat: EtatCtaSeance.preparer,
      enDirect: false,
    ),
    PhaseSeance.salleOuverte || PhaseSeance.attenteAvantT0 => CtaSeance(
      etat: EtatCtaSeance.rejoindre,
      enDirect: false,
      // La salle de l'enseignant s'ouvre avec l'avant-salle ; jamais d'etape «
      // essai seulement ».
      essaiSeulement:
          phase == PhaseSeance.salleOuverte &&
          seuleAvantSalleOuverte(
            fenetre.debutUtc.difference(instant),
            enseignant: true,
          ),
    ),
    PhaseSeance.enCours || PhaseSeance.prolongee => const CtaSeance(
      etat: EtatCtaSeance.rejoindre,
      enDirect: true,
    ),
    PhaseSeance.terminee => CtaSeance(
      etat: switch (_pointSelonStatut(point, statut)) {
        EtatPoint.aEcrire || EtatPoint.inconnu => EtatCtaSeance.remplirPoint,
        // Le point ne tient lieu de cahier que si le reglage le dit : sinon
        // le serveur attend encore le cahier.
        EtatPoint.envoye when cahierDepose => EtatCtaSeance.voirPoint,
        EtatPoint.envoye || EtatPoint.sansPresent || EtatPoint.horsRegle =>
          cahierDepose ? EtatCtaSeance.voirCahier : EtatCtaSeance.remplirCahier,
      },
      enDirect: false,
    ),
  };
}

/// Eleve absent ou incident technique : le serveur n'attendra jamais de point
/// pour cette seance ; un etat inconnu n'y mene donc pas, le cahier reste du.
EtatPoint _pointSelonStatut(EtatPoint point, StatutSeance? statut) =>
    point == EtatPoint.inconnu &&
        (statut == StatutSeance.eleveAbsent ||
            statut == StatutSeance.incidentTechnique)
    ? EtatPoint.horsRegle
    : point;

/// « Essayer la camera et le micro » ou « Rejoindre la salle » se decidait a
/// l'heure du SERVEUR ([maintenantServeur], l'ancre deja mesuree), a defaut a
/// celle de l'appareil ([maintenantAppareil]).
///
/// La salle de l'enseignant s'ouvre avec l'avant-salle ; ce n'est plus jamais «
/// essai seulement » pour lui ([seuleAvantSalleOuverte] avec `enseignant`). Une
/// heure de l'appareil en avance est corrigee par le serveur, qui refuse le
/// jeton en donnant l'heure exacte : la salle attend alors dans l'avant-salle.
/// Un bouton autre que « Rejoindre », ou deja « En direct », reste tel quel.
CtaSeance ctaSelonServeur(
  CtaSeance cta, {
  required DateTime debut,
  required DateTime maintenantAppareil,
  required DateTime? maintenantServeur,
}) {
  if (cta.etat != EtatCtaSeance.rejoindre || cta.enDirect) return cta;
  final bool essai = seuleAvantSalleOuverte(
    debut.toUtc().difference((maintenantServeur ?? maintenantAppareil).toUtc()),
    enseignant: true,
  );
  return CtaSeance(etat: cta.etat, enDirect: false, essaiSeulement: essai);
}

/// Le meme calcul, depuis une [SeanceEnseignant].
CtaSeance ctaDeSeance(
  SeanceEnseignant seance,
  DateTime maintenant, {
  required Duration fenetreAcces,
  required Duration graceApresFin,
  Duration Function(String? groupeId)? graceDe,
  EtatPoint Function(SeanceEnseignant seance)? pointDe,
}) => ctaSeance(
  maintenant: maintenant,
  debut: seance.debut,
  fin: seance.fin,
  // Un cahier par eleve et par semaine : la seance ne demande plus son cahier
  // quand la semaine de la Classe est deja couverte.
  cahierDepose: seance.cahierAJour,
  statut: seance.statut,
  fenetreAcces: fenetreAcces,
  // Le depassement reglage de la Classe, quand il est lu ; sinon le repli.
  graceApresFin: graceDe?.call(seance.groupeId) ?? graceApresFin,
  point: pointDe?.call(seance) ?? EtatPoint.horsRegle,
);

/// La seance que la carte « Prochaine seance » doit montrer.
///
/// Dans l'ordre :
/// 1. la seance dont la salle est ouverte (en cours, ou qui deborde) ;
/// 2. la seance du jour dont le temps est ecoule et dont le point ou le cahier
///    manque (obligatoire : il passe avant la suivante, tant que la salle de la
///    suivante n'est pas ouverte) ;
/// 3. la prochaine seance a venir ;
/// 4. a defaut de seance a venir, la derniere seance du jour dont le point ou
///    le cahier est envoye.
///
/// Une seance annulee n'est jamais retenue, ni un cours sans seance en base
/// ([SeanceEnseignant.aCreer]) dont le temps est ecoule.
SeanceEnseignant? seanceDeLaCarte(
  List<SeanceEnseignant> seances,
  DateTime maintenant, {
  required Duration fenetreAcces,
  required Duration graceApresFin,
  Duration Function(String? groupeId)? graceDe,
  EtatPoint Function(SeanceEnseignant seance)? pointDe,
  bool Function(SeanceEnseignant seance)? dejaDansATerminer,
}) {
  Duration graceDeLaSeance(SeanceEnseignant s) =>
      graceDe?.call(s.groupeId) ?? graceApresFin;
  final List<SeanceEnseignant> retenues =
      <SeanceEnseignant>[
        for (final SeanceEnseignant s in seances)
          if (!(s.statut?.estAnnulee ?? false) &&
              s.statut != StatutSeance.enseignantAbsent &&
              // Un cours sans seance en base, fini sans que personne n'y
              // entre, n'a ni cahier ni salle : il quitte la carte.
              !(s.aCreer &&
                  !maintenant.isBefore(s.fin.add(graceDeLaSeance(s)))))
            s,
      ]..sort(
        (SeanceEnseignant a, SeanceEnseignant b) => a.debut.compareTo(b.debut),
      );

  CtaSeance cta(SeanceEnseignant s) => ctaDeSeance(
    s,
    maintenant,
    fenetreAcces: fenetreAcces,
    graceApresFin: graceApresFin,
    graceDe: graceDe,
    pointDe: pointDe,
  );
  bool memeJour(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  for (final SeanceEnseignant s in retenues) {
    if (cta(s).etat == EtatCtaSeance.rejoindre) return s;
  }
  SeanceEnseignant? derniereTerminee;
  SeanceEnseignant? aCompleter;
  SeanceEnseignant? prochaine;
  for (final SeanceEnseignant s in retenues) {
    final EtatCtaSeance etat = cta(s).etat;
    if (etat == EtatCtaSeance.preparer) {
      prochaine ??= s;
    } else if (memeJour(s.debut, maintenant)) {
      if (etat.aCompleter) aCompleter = s;
      if (etat.complete) derniereTerminee = s;
    }
  }
  // Un autre cours aujourd'hui passe d'abord (pilote, 23/12/2026) : ce qui
  // reste a ecrire se lit dans « A terminer ». Demain ou plus tard, la chose
  // utile maintenant est ce qui reste a ecrire : il garde la carte. De meme si
  // « A terminer » ne le montre pas (pas encore lu, lecture en echec) : le
  // rappel ne se perd jamais.
  final bool rappele =
      aCompleter != null && (dejaDansATerminer?.call(aCompleter) ?? false);
  final bool encoreAujourdhui =
      prochaine != null && memeJour(prochaine.debut, maintenant);
  return (rappele && encoreAujourdhui ? prochaine : null) ??
      aCompleter ??
      prochaine ??
      derniereTerminee;
}
