// La fiche d'un eleve a imprimer (feuille A4) ou a partager (story 9:16).
//
// **Aucune donnee sensible, par la forme.** Comme `CompteRenduFamille`, ce type
// n'a aucun champ pour un nom de famille, un matricule, un telephone, un
// courriel, un montant, une remise, une note interne ou un autre eleve : il ne
// peut pas les transporter. Le paiement n'y est qu'un mot (« Regle », « A
// regler », « En retard ») et seulement sur la feuille A4 ; un acces offert n'y
// figure pas (une exoneration ne se lit pas sur une feuille qui circule).
//
// Tout vient de lectures serveur existantes : `fiche_eleve_direction` (prenom,
// classe et horaire, presences, etape du programme, etat du paiement) et
// `dossier_eleve` (la situation, l'annee de naissance). Rien n'est calcule ici
// qui ne soit deja dans ces lectures, sauf l'age (annee en cours moins annee de
// naissance).
//
// **Le mot de l'enseignant** (inventaire, ligne 60) n'a aucune source en
// production : la projection familiale du partage pedagogique rend
// `commentaire_partage` nul (`20261018190000_ped_cahier_partage.sql`). Le champ
// existe pour qu'une source serveur le remplisse ; tant qu'elle manque, la
// fiche n'a pas de rubrique « Mot de l'enseignant » (jamais une rubrique vide,
// jamais une note interne a la place).
library;

import 'package:flutter/foundation.dart';

import '../admin/fiche_eleve_direction.dart';
import '../gestion_eleves/modeles_personnes.dart';
import '../presence/service_presence.dart' show CorrigePar, PresenceTemps;

/// La situation de l'eleve, dite sur la fiche : les quatre scenarios de
/// l'inventaire (ligne 60).
enum SituationFiche {
  /// Dans une classe active.
  enClasse,

  /// Accepte, pas encore dans une classe.
  sansClasse,

  /// Une pause acceptee couvre aujourd'hui.
  enPause,

  /// Acces coupe pour paiement, place gardee.
  suspendu,
}

/// Le paiement du mois, en un mot. Jamais un montant.
enum PaiementFichePartage {
  /// Le mois est regle.
  regle,

  /// Une facture attend.
  aRegler,

  /// L'acces est ferme faute de paiement.
  enRetard,

  /// Un paiement est arrive, la direction le verifie.
  aVerifier,
}

/// La presence d'une seance passee.
enum PresenceFiche {
  /// Presente (y compris reconnectee, sortie, corrigee a la main).
  presente,

  /// En retard.
  enRetard,

  /// Presente une partie de la seance.
  partielle,

  /// Absente.
  absente,

  /// Excusee.
  excusee,
}

/// Pourquoi aucune fiche ne peut etre faite.
enum RefusFiche {
  /// L'eleve a quitte l'academie.
  parti,

  /// La situation n'a pas pu etre lue.
  situationInconnue,

  /// Le prenom n'est pas rendu (masquage d'identite).
  prenomMasque,
}

/// Un creneau de la classe : jour ISO, heure et minute dans le fuseau de la
/// classe.
@immutable
class HoraireFiche {
  /// Cree le creneau.
  const HoraireFiche({
    required this.jour,
    required this.heure,
    required this.minute,
    required this.fuseau,
  });

  /// Le jour ISO (1 lundi a 7 dimanche).
  final int jour;

  /// L'heure.
  final int heure;

  /// La minute.
  final int minute;

  /// Le fuseau de la classe.
  final String fuseau;
}

/// Une seance passee et la presence de l'eleve.
@immutable
class SeanceFichePartage {
  /// Cree la seance.
  const SeanceFichePartage({
    required this.debut,
    required this.presence,
    this.retardMinutes,
    this.minutesConnectees,
    this.corrigePar,
  });

  /// Les minutes de retard a l'entree, quand le serveur les rend.
  final int? retardMinutes;

  /// Les minutes de connexion mesurees.
  final int? minutesConnectees;

  /// Qui a corrige la presence a la main.
  final CorrigePar? corrigePar;

  /// Le debut de la seance.
  final DateTime debut;

  /// La presence.
  final PresenceFiche presence;
}

/// La fiche d'un eleve, prete a etre dessinee.
@immutable
class FichePartage {
  /// Cree la fiche.
  const FichePartage({
    required this.prenom,
    required this.situation,
    required this.emiseLe,
    this.age,
    this.classe,
    this.horaires = const <HoraireFiche>[],
    this.niveau,
    this.seancesTotal = 0,
    this.seancesSuivies = 0,
    this.dernieresSeances = const <SeanceFichePartage>[],
    this.paiement,
    this.motEnseignant,
    this.feminin,
    this.personneId,
  });

  /// Le nombre de seances recentes listees sur la feuille A4.
  static const int seancesListees = 6;

  /// Le prenom, seul (jamais le nom de famille).
  final String prenom;

  /// L'age, en annees, quand l'annee de naissance est connue.
  final int? age;

  /// La situation.
  final SituationFiche situation;

  /// Le nom de la classe, quand l'eleve en a une.
  final String? classe;

  /// Les creneaux de la classe.
  final List<HoraireFiche> horaires;

  /// L'etape du programme en cours, quand elle est connue.
  final String? niveau;

  /// Les seances tenues ou manquees.
  final int seancesTotal;

  /// Les seances suivies (presente, en retard ou en partie).
  final int seancesSuivies;

  /// Les dernieres seances, la plus recente d'abord ([seancesListees] au plus).
  final List<SeanceFichePartage> dernieresSeances;

  /// Le paiement du mois ; nul quand il n'est pas connu ou que l'acces est
  /// offert.
  final PaiementFichePartage? paiement;

  /// Le mot de l'enseignant destine a la famille ; nul tant qu'aucune source
  /// serveur ne le rend.
  final String? motEnseignant;

  /// Le jour ou la fiche est faite : « Situation au ... ».
  final DateTime emiseLe;

  /// Le genre lu dans le dossier, pour accorder « Présent » ou « Présente » :
  /// `true` fille, `false` garcon, `null` inconnu (tournure neutre).
  final bool? feminin;

  /// L'identifiant du profil de l'eleve. Jamais imprime : il ne sert qu'a lire
  /// la photo par `photoPersonneProvider`, qui applique au serveur la regle de
  /// qui voit quoi, et a donner a l'eleve sans photo sa couleur stable.
  final String? personneId;

  /// Pourquoi aucune fiche ne peut etre faite pour cet eleve, ou `null`.
  static RefusFiche? refus({
    required FicheEleveDirection fiche,
    required PhaseEleve phase,
  }) {
    if (phase == PhaseEleve.parti) return RefusFiche.parti;
    if (_situation(phase) == null) return RefusFiche.situationInconnue;
    if ((fiche.prenom ?? '').trim().isEmpty) return RefusFiche.prenomMasque;
    return null;
  }

  /// La fiche de l'eleve, tiree de la fiche de la direction et de sa phase ;
  /// `null` quand [refus] en donne une raison. Pure, testee.
  static FichePartage? depuis({
    required FicheEleveDirection fiche,
    required PhaseEleve phase,
    required DateTime maintenant,
    int? anneeNaissance,
  }) {
    if (refus(fiche: fiche, phase: phase) != null) return null;
    final SituationFiche situation = _situation(phase)!;
    final ClasseFiche? classe = situation == SituationFiche.sansClasse
        ? null
        : (fiche.classes.isEmpty ? null : fiche.classes.first);
    final PresencesFiche p = fiche.presences;
    final int? age = anneeNaissance != null && anneeNaissance > 1900
        ? maintenant.year - anneeNaissance
        : fiche.admission?.age;
    return FichePartage(
      prenom: fiche.prenom!.trim(),
      age: age != null && age > 0 && age < 120 ? age : null,
      situation: situation,
      classe: classe?.libelle.isEmpty ?? true ? null : classe!.libelle,
      horaires: <HoraireFiche>[
        if (classe != null)
          for (final CreneauFiche c in classe.creneaux)
            HoraireFiche(
              jour: c.jour.clamp(1, 7),
              heure: c.heure,
              minute: c.minute,
              fuseau: classe.fuseau,
            ),
      ],
      niveau: fiche.progression?.etape,
      seancesTotal: p.total,
      seancesSuivies: p.presents + p.retards + (p.partiels ?? 0),
      dernieresSeances: <SeanceFichePartage>[
        // Une seance qui n'a pas eu lieu ne dit rien de l'eleve.
        for (final SeanceFiche s
            in p.dernieres
                .where((SeanceFiche s) => !s.nonTenue)
                .take(seancesListees))
          if (presenceDe(s) case final PresenceFiche presence)
            SeanceFichePartage(
              debut: s.debut,
              presence: presence,
              retardMinutes: s.retardMinutes,
              minutesConnectees: s.minutesConnectees,
              corrigePar: s.corrigePar,
            ),
      ],
      paiement: switch (fiche.paiement?.etatLu) {
        EtatPaiementEleve.paye => PaiementFichePartage.regle,
        EtatPaiementEleve.aPayer => PaiementFichePartage.aRegler,
        EtatPaiementEleve.enRetard => PaiementFichePartage.enRetard,
        EtatPaiementEleve.aVerifier => PaiementFichePartage.aVerifier,
        EtatPaiementEleve.exonere || null => null,
      },
      emiseLe: maintenant,
      feminin: switch (fiche.genre) {
        'female' => true,
        'male' => false,
        _ => null,
      },
      personneId: fiche.id.isEmpty ? null : fiche.id,
    );
  }

  /// La presence mesuree d'une seance, celle que lit la famille ; l'etat de la
  /// salle avec un serveur plus ancien.
  static PresenceFiche? presenceDe(SeanceFiche s) => switch (s.mesure) {
    PresenceTemps.presente =>
      s.retardMinutes == null ? PresenceFiche.presente : PresenceFiche.enRetard,
    PresenceTemps.partielle => PresenceFiche.partielle,
    PresenceTemps.absente => PresenceFiche.absente,
    PresenceTemps.excusee => PresenceFiche.excusee,
    PresenceTemps.inconnue => null,
    null => presenceDepuis(s.etat),
  };

  /// La presence d'un etat rendu par le serveur ; `null` pour un etat que la
  /// fiche ne sait pas dire (jamais une absence inventee).
  static PresenceFiche? presenceDepuis(String etat) => switch (etat) {
    'presente' ||
    'reconnectee' ||
    'sortie' ||
    'finalisee' ||
    'corrigee_manuel' ||
    'deconnectee' ||
    'en_reconnexion' => PresenceFiche.presente,
    'en_retard' => PresenceFiche.enRetard,
    'absente' => PresenceFiche.absente,
    'excusee' => PresenceFiche.excusee,
    _ => null,
  };

  static SituationFiche? _situation(PhaseEleve phase) => switch (phase) {
    PhaseEleve.enClasse => SituationFiche.enClasse,
    PhaseEleve.accepteSansClasse => SituationFiche.sansClasse,
    PhaseEleve.enPause => SituationFiche.enPause,
    PhaseEleve.suspendu => SituationFiche.suspendu,
    PhaseEleve.parti || PhaseEleve.inconnue => null,
  };
}
