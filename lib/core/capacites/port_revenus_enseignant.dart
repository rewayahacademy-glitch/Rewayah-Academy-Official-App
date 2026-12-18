// Les revenus estimes de l'enseignant (FI-1c, guide Finance V4 §1.4, §5.5 ;
// FI-BR-11).
//
// **Une estimation, marquee comme telle** (FI20). Regle de paie en vigueur
// (DECISION-TARIFS-2026-10-18, 19/10, redite le 06/11) : par seance, par eleve
// present et par heure ; aucun minimum. Depuis la decision du 03/12/2026
// (PAIE-45-47, version v2.3.0) un absent compte pour moitie quand son mois est
// paye, pour rien sinon, et chaque seance porte son motif ecrit par le
// serveur (`mes_motifs_paie_enseignant`) ; avant, un absent n'etait jamais
// paye. Aide
// Internet a part ; jamais un solde de famille ni un montant paye par une
// famille. Tout montant vient du serveur (`mes_revenus_enseignant`, lu dans
// la paie ecrite par seance) ou du double de demonstration, jamais d'un
// widget. REVENUS-VERITE (06/11/2026) : ni base garantie, ni plafond, ni
// sieges eligibles ; le detail par seance et par eleve, et le jour de paie.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';
import 'capacite_indisponible.dart';
import 'port_autres_revenus.dart';
import 'port_examens_paie.dart' show ExamenSeanceEnseignant;

export 'port_autres_revenus.dart' show AutreRevenu, NatureAutreRevenu;

/// Le type d'une classe, qui fixe sa capacite de politique (guide §1.4 :
/// enfant 5, debutant 4, adulte 6). L'ecran le nomme, il n'en deduit rien.
enum TypeClasseRevenus {
  /// Classe d'enfants, capacite standard.
  enfants,

  /// Classe d'enfants debutants.
  debutants,

  /// Classe d'adultes.
  adultes,
}

/// Les revenus estimes d'une classe sur la periode.
@immutable
class RevenusClasse {
  /// Cree la ligne.
  const RevenusClasse({
    required this.classeId,
    required this.classe,
    required this.type,
    required this.minutesAssurees,
    required this.capacite,
    required this.tauxHoraireEffectif,
    required this.montantEstime,
    this.enRemplacement = false,
    this.montantARecevoir,
  });

  /// L'identifiant de la classe.
  final String classeId;

  /// Le nom propre de la classe (« An-Nour ») ; l'ecran ecrit « Classe »
  /// devant, jamais « groupe ».
  final String classe;

  /// Le type de la classe (FI-BR-11).
  final TypeClasseRevenus type;

  /// La duree assuree sur la periode, en minutes.
  final int minutesAssurees;

  /// La capacite effective de la classe.
  final int capacite;

  /// Le taux horaire effectif : le montant de la Classe rapporte aux heures
  /// assurees, calcule par la source.
  final Montant tauxHoraireEffectif;

  /// Le montant estime pour cette classe.
  final Montant montantEstime;

  /// Vrai quand l'enseignant n'est pas le titulaire de la classe et y a
  /// assure des seances en remplacement. Choix de contrat (revue FI-VAGUE-R,
  /// R5-01) : la seance est remuneree a celui qui l'assure, au taux de la
  /// classe ; la ligne ne porte que les minutes assurees par cet enseignant,
  /// et le titulaire ne les retrouve pas dans ses propres revenus.
  final bool enRemplacement;

  /// Ce que la Classe rapporte a recevoir : les montants ecrits de ses
  /// seances sans attente (cahier ou direction). Rendu par le serveur depuis REVENUS
  /// (07/11/2026) ; `null` avec un serveur plus ancien.
  final Montant? montantARecevoir;
}

/// La ligne de total du detail par classe, telle que la source la rend
/// (FI-BR-11) : l'ecran n'additionne ni ne divise rien.
@immutable
class TotalRevenus {
  /// Cree le total.
  const TotalRevenus({
    required this.minutesAssurees,
    required this.capacite,
    required this.tauxHoraireMoyen,
  });

  /// La duree assuree sur la periode, toutes classes, en minutes.
  final int minutesAssurees;

  /// La somme des capacites des classes.
  final int capacite;

  /// Le taux horaire moyen de la periode : le total estime rapporte aux
  /// heures assurees, calcule par la source.
  final Montant tauxHoraireMoyen;
}

/// Un mois du releve arrete par l'academie (guide §4, FI-BR-11). Aucun statut
/// « paye » : la paie reelle et son versement sont hors lot (ADR-007), le
/// releve dit seulement ce que l'academie a arrete.
@immutable
class LigneReleve {
  /// Cree la ligne.
  const LigneReleve({
    required this.mois,
    required this.minutesAssurees,
    required this.montant,
  });

  /// Le premier jour du mois arrete.
  final DateTime mois;

  /// La duree assuree sur ce mois, en minutes.
  final int minutesAssurees;

  /// Le montant arrete pour ce mois, hors aide Internet.
  final Montant montant;
}

/// Pourquoi le versement d'une seance attend.
enum AttenteVersement {
  /// Le cahier de la semaine manque : le montant est du, il sera verse une
  /// fois le cahier depose (DECISION-TARIFS, 18/10).
  cahier,

  /// La direction doit encore trancher la duree : aucun montant tant
  /// qu'elle ne l'a pas fait.
  direction,

  /// H13 : le cours est signale (une famille, un eleve ou la direction) ; sa
  /// paie attend la decision de la direction, le reste du mois est verse.
  signalee,
}

/// H16-CAISSE (directeur, 18/12/2026, Q11) : la seance est due a
/// l'enseignant, mais son versement attend que l'argent arrive (la paie n'est
/// pas encore ecrite). Rendu par le serveur ; jamais calcule ici.
@immutable
class AttenteFonds {
  /// Cree l'attente.
  const AttenteFonds({required this.du, required this.depuis});

  /// Ce qui lui est du pour la seance (sa part quand le cours est partage).
  final Montant du;

  /// Depuis quand le versement attend.
  final DateTime depuis;
}

/// La presence d'un eleve a une seance, telle que la mesure la salle
/// (`private.presence_temps_reel`). Une presence partielle etait payee comme une
/// presence (REVENUS, 07/11/2026) ; avec PAIE-45-47 le motif ecrit par le
/// serveur ([MotifPaieEleve]) dit ce qui est paye.
enum PresenceRevenus {
  /// Present toute la seance.
  presente,

  /// Present une partie de la seance : paye comme present.
  partielle,

  /// Absent : paye a moitie ou pas du tout selon le motif ecrit par le
  /// serveur (PAIE-45-47) ; avant, jamais paye.
  absente;

  /// Lit la valeur du serveur ; `null` pour une valeur absente ou inconnue.
  static PresenceRevenus? depuisJson(Object? valeur) => switch (valeur) {
    'presente' => PresenceRevenus.presente,
    'partielle' => PresenceRevenus.partielle,
    'absente' => PresenceRevenus.absente,
    _ => null,
  };
}

/// Le motif de la paie d'un eleve a une seance, ecrit par le serveur avec le
/// montant (PAIE-45-47, `paie_seance_eleves.motif`). L'ecran le dit, il ne le
/// deduit jamais.
enum MotifPaieEleve {
  /// Connecte assez longtemps (ou presence corrigee par la direction) : la
  /// seance est payee en entier pour cet eleve.
  present,

  /// Absent, mois paye : la moitie.
  absentMoitie,

  /// Absent, mois non paye : rien.
  absentRien,

  /// Connecte moins que le seuil, mois paye : compte absent, la moitie.
  partielleMoitie,

  /// Connecte moins que le seuil, mois non paye : compte absent, rien.
  partielleRien;

  /// Lit la valeur du serveur ; `null` pour une valeur absente ou inconnue.
  static MotifPaieEleve? depuisJson(Object? valeur) => switch (valeur) {
    'present' => MotifPaieEleve.present,
    'absent_moitie' => MotifPaieEleve.absentMoitie,
    'absent_rien' => MotifPaieEleve.absentRien,
    'partielle_moitie' => MotifPaieEleve.partielleMoitie,
    'partielle_rien' => MotifPaieEleve.partielleRien,
    _ => null,
  };
}

/// Le motif de la paie d'une seance, ecrit par le serveur (PAIE-45-47,
/// `paie_seances_motifs.motif`).
enum MotifPaieSeance {
  /// Au moins un eleve present : le detail par eleve dit tout.
  normale,

  /// Aucun eleve venu, mais l'enseignant etait dans la salle a l'heure le
  /// temps voulu : la seance est comptee.
  classeAbsenteComptee,

  /// Aucun eleve venu, et la salle ne prouve pas la presence de l'enseignant
  /// a l'heure : rien n'est du.
  classeAbsenteSansPreuve,

  /// Aucun eleve venu, et aucun n'est a jour de son mois : rien n'est du.
  classeAbsenteAucunEleveAJour,

  /// Montant fixe par la direction.
  decideeDirection;

  /// Lit la valeur du serveur ; `null` pour une valeur absente ou inconnue.
  static MotifPaieSeance? depuisJson(Object? valeur) => switch (valeur) {
    'normale' => MotifPaieSeance.normale,
    'classe_absente_comptee' => MotifPaieSeance.classeAbsenteComptee,
    'classe_absente_sans_preuve' => MotifPaieSeance.classeAbsenteSansPreuve,
    'classe_absente_aucun_eleve_a_jour' =>
      MotifPaieSeance.classeAbsenteAucunEleveAJour,
    'decidee_direction' => MotifPaieSeance.decideeDirection,
    _ => null,
  };
}

/// Les seuils de la regle de paie du mois, rendus par le serveur
/// (`politique_regles_paie`) : l'ecran les dit, il ne les connait pas. `null`
/// pour un mois paye avec l'ancienne regle (un absent n'etait jamais paye).
@immutable
class RegleAbsence {
  /// Cree la regle.
  const RegleAbsence({
    required this.presenceMinutes,
    required this.classeVideMinutes,
  });

  /// Les minutes de connexion a partir desquelles un eleve compte present.
  final int presenceMinutes;

  /// Les minutes de presence de l'enseignant qui prouvent une classe entiere
  /// absente.
  final int classeVideMinutes;
}

/// Ce qu'un eleve inscrit a rapporte a une seance.
@immutable
class RevenusEleveSeance {
  /// Cree la ligne.
  const RevenusEleveSeance({
    required this.eleveId,
    required this.prenom,
    required this.present,
    required this.montant,
    this._presence,
    this.motif,
    this.minutesConnecte,
  });

  /// L'identifiant de l'eleve.
  final String eleveId;

  /// Le prenom de l'eleve.
  final String prenom;

  /// Vrai quand l'eleve etait present (presence mesuree par la salle, ou
  /// corrigee par la direction) : seul un present est paye.
  final bool present;

  /// Sa part du montant de la seance, calculee par le serveur : 0 pour un
  /// absent ; `null` quand la direction doit encore trancher la seance.
  final Montant? montant;

  final PresenceRevenus? _presence;

  /// Le motif de sa paie pour cette seance, ecrit par le serveur (PAIE-45-47) ;
  /// `null` pour une seance payee avant cette regle : l'ecran garde alors la
  /// presence seule.
  final MotifPaieEleve? motif;

  /// Ses minutes de connexion a la seance, mesurees par la salle ; `null`
  /// quand le serveur ne les rend pas.
  final int? minutesConnecte;

  /// Present, present en partie ou absent. Rendu par le serveur ; un serveur
  /// plus ancien ne rend que [present] : un present est alors dit present.
  PresenceRevenus get presence =>
      _presence ??
      (present ? PresenceRevenus.presente : PresenceRevenus.absente);
}

/// Une seance tenue du mois : sa duree payee, son montant, ses eleves.
@immutable
class RevenusSeance {
  /// Cree la seance.
  const RevenusSeance({
    required this.seanceId,
    required this.debut,
    required this.classeId,
    required this.classe,
    required this.type,
    required this.minutes,
    required this.montant,
    required this.eleves,
    this.attente,
    this.attenteFonds,
    this.enRemplacement = false,
    this.minutesPayees,
    this.minutesConnectees,
    this.motifPaie,
    this.minutesEnseignantPreuve,
    this.minutesPreuveRequises,
    this.correction,
    this.duree,
    this.examen,
  });

  /// L'identifiant de la seance.
  final String seanceId;

  /// L'heure de debut prevue.
  final DateTime debut;

  /// L'identifiant de la Classe.
  final String classeId;

  /// Le nom propre de la Classe.
  final String classe;

  /// Le type de la Classe.
  final TypeClasseRevenus type;

  /// Les minutes ou l'enseignant etait connecte (mesure du releve), en
  /// minutes. Ce n'est PAS la duree payee : l'ecran dit [minutesPayees].
  final int minutes;

  /// La duree PAYEE par le serveur, en minutes (REVENUS-DUREE-PAYEE,
  /// `mes_durees_payees_enseignant`) ; `null` quand le serveur ne l'affirme
  /// pas (seance payee avant la fenetre payable, duree tranchee par la
  /// direction, lecture absente) : l'ecran renvoie alors au releve de
  /// l'academie, jamais a une duree inventee. Aucun calcul cote application.
  final int? minutesPayees;

  /// Les minutes de connexion DANS la fenetre payable, en minutes ; `null`
  /// quand la fenetre est inconnue ou la lecture absente.
  final int? minutesConnectees;

  /// Le motif de la paie de la seance, ecrit par le serveur (PAIE-45-47) ;
  /// `null` pour une seance payee avant cette regle.
  final MotifPaieSeance? motifPaie;

  /// Les minutes de presence de l'enseignant mesurees pour la preuve d'une
  /// classe entiere absente ; `null` hors de ce cas.
  final int? minutesEnseignantPreuve;

  /// Les minutes de presence exigees par la regle du mois pour une classe
  /// entiere absente (rendues par le serveur) ; `null` hors de ce cas.
  final int? minutesPreuveRequises;

  /// Le montant ecrit par le serveur pour la seance (0 sans eleve present) ;
  /// `null` quand la direction doit encore trancher.
  final Montant? montant;

  /// Chaque eleve inscrit, presents d'abord.
  final List<RevenusEleveSeance> eleves;

  /// Pourquoi le versement attend, ou `null`.
  final AttenteVersement? attente;

  /// H16-CAISSE : avec [AttenteVersement.direction], la seance est due
  /// (ce montant) et son versement attend l'argent ; `null` sinon (et pour un
  /// serveur d'avant le lot).
  final AttenteFonds? attenteFonds;

  /// Vrai quand la seance a ete assuree en remplacement.
  final bool enRemplacement;

  /// La correction de la paie de la seance, ecrite par le serveur
  /// (PAIE-SUITE : seance payee sous l'ancienne regle avant que le guide
  /// s'applique au 01/12/2026) ; `null` sans correction. [montant] la
  /// compte deja.
  final CorrectionPaie? correction;

  /// H13 : pourquoi la seance est payee cette duree, en valeurs ecrites par
  /// le serveur avec la paie (`mes_durees_payees_enseignant`, cle `duree`) ;
  /// `null` pour une seance comptee avant H13 ou quand la duree n'est pas
  /// affirmable.
  final DureePayee? duree;

  /// H13 (PR 2) : l'examen de la paie de ce cours (s'il peut le contester et
  /// jusqu'a quand, sa contestation, le signalement, chaque decision) ;
  /// `null` pour un serveur d'avant le lot.
  final ExamenSeanceEnseignant? examen;

  /// Vrai quand le serveur a ecrit un montant non nul pour la seance. Sinon
  /// (montant nul, ou `null` en attente de la direction), l'ecran dit
  /// « aucun montant » : il ne redit aucune regle (revue du garde-cap,
  /// 08/11/2026, option i).
  bool get aUnMontant => (montant?.mineur ?? 0) > 0;
}

/// Le cas de la duree payee d'une seance (H13).
enum CasDureePayee {
  /// La duree reglee est atteinte : le cours entier est paye.
  entier,

  /// En dessous de la duree reglee : les minutes de presence sont payees.
  partiel,

  /// Un remplacement pendant le cours : chacun est paye ses minutes.
  partage,

  /// La duree a ete tranchee par la direction.
  decidee,
}

/// La duree payee d'une seance et sa raison (H13), telle que le serveur l'a
/// ecrite au moment ou il a compte la seance : jamais recalculee ici.
@immutable
class DureePayee {
  /// Cree la duree.
  const DureePayee({
    required this.cas,
    required this.payees,
    this.mesurees,
    this.fenetre,
    this.due,
    this.autres,
    this.remplacant = false,
  });

  /// Lit la cle `duree` de `mes_durees_payees_enseignant` ; `null` quand elle
  /// est absente ou d'une forme inconnue (l'ecran garde alors la duree seule).
  static DureePayee? depuisJson(Object? j) {
    if (j is! Map<String, dynamic>) return null;
    final CasDureePayee? cas = switch (j['cas']) {
      'entier' => CasDureePayee.entier,
      'partiel' => CasDureePayee.partiel,
      'partage' => CasDureePayee.partage,
      'decidee' => CasDureePayee.decidee,
      _ => null,
    };
    final Object? payees = j['payees'];
    if (cas == null || payees is! num) return null;
    int? entier(String cle) => switch (j[cle]) {
      final num n => n.toInt(),
      _ => null,
    };
    final DureePayee d = DureePayee(
      cas: cas,
      payees: payees.toInt(),
      mesurees: entier('mesurees'),
      fenetre: entier('fenetre'),
      due: entier('due'),
      autres: entier('autres'),
      remplacant: j['role'] == 'remplacant',
    );
    final bool complet = switch (cas) {
      CasDureePayee.entier =>
        d.mesurees != null && d.fenetre != null && d.due != null,
      CasDureePayee.partiel =>
        d.mesurees != null && d.fenetre != null && d.due != null,
      CasDureePayee.partage => d.mesurees != null && d.autres != null,
      CasDureePayee.decidee => true,
    };
    return complet ? d : null;
  }

  /// Le cas.
  final CasDureePayee cas;

  /// Les minutes payees a cet enseignant.
  final int payees;

  /// Les minutes de presence mesurees de cet enseignant dans la salle.
  final int? mesurees;

  /// Les minutes du cours (la fenetre payable).
  final int? fenetre;

  /// La duree qui donnait droit au cours entier quand le cours a ete compte.
  final int? due;

  /// Pour un cours partage, les minutes des autres enseignants.
  final int? autres;

  /// Pour un cours partage, vrai quand cet enseignant etait le remplacant.
  final bool remplacant;
}

/// La correction de la paie d'une seance (PAIE-SUITE), telle que le serveur
/// l'a ecrite : l'ancien montant, le nouveau, l'ecart. Aucun calcul cote
/// application.
@immutable
class CorrectionPaie {
  /// Cree la correction.
  const CorrectionPaie({
    required this.ancien,
    required this.nouveau,
    required this.ecart,
  });

  /// Le montant ecrit sous l'ancienne regle.
  final Montant ancien;

  /// Le montant selon la regle du guide.
  final Montant nouveau;

  /// Le nouveau montant moins l'ancien (negatif possible).
  final Montant ecart;
}

/// Les gains de remplacement du mois et le montant minimum de versement
/// (PAIE-SUITE, P5 du guide) : sous le minimum fixe par la direction, ils
/// sont gardes et reportes au mois suivant. Rendu par le serveur.
@immutable
class RemplacementsVersement {
  /// Cree la ligne.
  const RemplacementsVersement({
    required this.gainsMois,
    required this.reportEntrant,
    required this.minimum,
    required this.verse,
    required this.retenu,
  });

  /// Ce que les remplacements du mois ont rapporte.
  final Montant gainsMois;

  /// Les gains de remplacement gardes les mois precedents.
  final Montant reportEntrant;

  /// Le montant minimum de versement du mois (0 : aucun minimum).
  final Montant minimum;

  /// Ce qui est verse ce mois (report compris).
  final Montant verse;

  /// Ce qui est garde pour un mois suivant.
  final Montant retenu;
}

/// Une seance du mois dont le point de fin de seance manque (POINT-DE-SEANCE,
/// P7 du guide de l'enseignant). Rendue par le serveur.
@immutable
class SeanceSansPoint {
  /// Cree la ligne.
  const SeanceSansPoint({
    required this.seanceId,
    required this.classe,
    required this.debut,
  });

  /// La seance.
  final String seanceId;

  /// Le nom de la Classe.
  final String classe;

  /// Le debut de la seance.
  final DateTime debut;
}

/// Le versement du mois attend le point de fin de seance (P7 du guide :
/// « Tant que ce point manque, la paie du mois attend »). Le montant reste
/// calcule ; seul le versement attend. Rendu par le serveur.
@immutable
class AttentePoint {
  /// Cree l'attente.
  const AttentePoint({required this.nombre, required this.seances});

  /// Le nombre de seances sans point.
  final int nombre;

  /// Les seances sans point, la plus ancienne d'abord.
  final List<SeanceSansPoint> seances;
}

/// La fenetre du jour de paie du mois (reglage de la direction,
/// `paie.fenetre_versement`, par defaut du 1er au 10 du mois suivant).
@immutable
class FenetreVersement {
  /// Cree la fenetre.
  const FenetreVersement({required this.du, required this.au});

  /// Le premier jour de versement.
  final DateTime du;

  /// Le dernier jour de versement.
  final DateTime au;
}

/// Les revenus estimes de l'enseignant sur une periode.
@immutable
class RevenusEnseignant {
  /// Cree la vue.
  const RevenusEnseignant({
    required this.debut,
    required this.fin,
    required this.classes,
    required this.total,
    required this.totalEstime,
    this.seances = const <RevenusSeance>[],
    this.versement,
    this.autres = const <AutreRevenu>[],
    this.totalAutres,
    this.allocationInternet,
    this.totalARecevoir,
    this.totalAttenteCahier,
    this.seancesSansDureePayee,
    this.regleAbsence,
    this.remplacements,
    this.attentePoint,
  });

  /// Le debut de la periode.
  final DateTime debut;

  /// La fin de la periode.
  final DateTime fin;

  /// Le detail par classe, dans l'ordre rendu.
  final List<RevenusClasse> classes;

  /// La ligne de total du detail, rendue par la source.
  final TotalRevenus total;

  /// Le total estime de la remuneration pedagogique, hors aide Internet.
  final Montant totalEstime;

  /// Chaque seance tenue du mois, la plus recente d'abord.
  final List<RevenusSeance> seances;

  /// Le jour de paie de ce mois, ou `null` quand la source ne le rend pas.
  final FenetreVersement? versement;

  /// Les autres revenus du mois (aide Internet, primes, missions), attribues
  /// par la direction, payables avec la paie (REVENUS-VERITE point 5).
  final List<AutreRevenu> autres;

  /// Le total des autres revenus, rendu par la source ; nul si elle ne le rend
  /// pas.
  final Montant? totalAutres;

  /// L'aide Internet du mois, somme des aides attribuees ; `null` quand
  /// aucune ne l'est.
  final Montant? allocationInternet;

  /// Le total a recevoir du mois : les montants ecrits des seances sans
  /// attente (cahier de la semaine manquant, duree a trancher par la
  /// direction).
  /// Rendu par le serveur depuis REVENUS (07/11/2026) ; `null` avant.
  final Montant? totalARecevoir;

  /// Ce qui attend le cahier de la semaine, montre a part du total a
  /// recevoir ; `null` avec un serveur plus ancien.
  final Montant? totalAttenteCahier;

  /// Le nombre de seances du mois comptees au temps de connexion faute d'une
  /// duree payee affirmable par le serveur (REVENUS-DUREE-PAYEE) ; `null`
  /// avec un serveur plus ancien. Le serveur compte, l'ecran le dit.
  final int? seancesSansDureePayee;

  /// La regle d'absence du mois (PAIE-45-47), rendue par le serveur ; `null`
  /// pour un mois paye avec l'ancienne regle ou quand la lecture manque.
  final RegleAbsence? regleAbsence;

  /// Les gains de remplacement et le minimum de versement (PAIE-SUITE) ;
  /// `null` sans remplacement ou avec un serveur plus ancien.
  /// [totalARecevoir] tient deja compte de ce qui est garde.
  final RemplacementsVersement? remplacements;

  /// Le versement du mois attend le point de fin de seance (POINT-DE-SEANCE,
  /// P7 du guide) ; `null` quand aucun point ne manque ou avec un serveur
  /// plus ancien. [totalARecevoir] reste le montant calcule.
  final AttentePoint? attentePoint;
}

/// Les revenus de l'enseignant connecte.
abstract interface class PortRevenusEnseignant {
  /// Les revenus estimes du mois en cours (FI-BR-11).
  Future<RevenusEnseignant> moisEnCours();

  /// Les revenus estimes du mois [mois] (premier jour), parmi
  /// [moisDisponibles] (FI-BR-11 ; choix du mois garde, FI-Q18 (a)).
  Future<RevenusEnseignant> duMois(DateTime mois);

  /// Les mois que la source sait rendre, le plus recent d'abord (premier
  /// jour de chaque mois) : le choix du mois ne propose qu'eux (FI-BR-11).
  Future<List<DateTime>> moisDisponibles();

  /// Le releve des mois arretes par l'academie, du plus recent au plus
  /// ancien (FI-BR-11). Une capacite absente se dit indisponible : l'ecran
  /// n'invente jamais un mois « paye ».
  Future<List<LigneReleve>> releve();
}

/// **Aucune source serveur a ce jour** (FI-BR-11).
class RevenusEnseignantIndisponibles implements PortRevenusEnseignant {
  /// Cree l'implementation.
  const RevenusEnseignantIndisponibles();

  @override
  Future<RevenusEnseignant> moisEnCours() =>
      Future<RevenusEnseignant>.error(const CapaciteIndisponible('FI-BR-11'));

  @override
  Future<RevenusEnseignant> duMois(DateTime mois) =>
      Future<RevenusEnseignant>.error(const CapaciteIndisponible('FI-BR-11'));

  @override
  Future<List<DateTime>> moisDisponibles() =>
      Future<List<DateTime>>.error(const CapaciteIndisponible('FI-BR-11'));

  @override
  Future<List<LigneReleve>> releve() =>
      Future<List<LigneReleve>>.error(const CapaciteIndisponible('FI-BR-11'));
}

/// Le port des revenus ; la demonstration le surcharge.
final Provider<PortRevenusEnseignant> portRevenusEnseignantProvider =
    Provider<PortRevenusEnseignant>(
      (Ref _) => const RevenusEnseignantIndisponibles(),
    );
