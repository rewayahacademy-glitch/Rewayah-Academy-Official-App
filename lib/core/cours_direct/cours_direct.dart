/// « Cours en direct » : ce que la direction lit d'un cours qui se tient, et ce
/// qu'elle peut y faire (migration `20261227100000`).
///
/// Un seul modele pour la carte (accueil, planning, fiche de la classe), la
/// salle et la feuille « Remplacer l'enseignant ». Le serveur decide de tout :
/// qui tient le cours, depuis quand, qui est dehors et pourquoi, et quels gestes
/// sont permis. L'application ne deduit rien de l'heure de l'appareil : les
/// durees se comptent jusqu'a [CoursDirect.maintenant], l'heure du serveur.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, StreamProviderFamily;

import '../communications/visibilite_onglet.dart';

/// A quel titre une personne tient le cours.
enum RoleDuCours {
  /// L'enseignant de la classe.
  titulaire,

  /// Un autre enseignant, pour ce cours seulement.
  remplacant,

  /// La direction elle-meme.
  direction,
}

/// Une personne, par son identifiant et son nom.
typedef PersonneDuCours = ({String id, String nom});

/// Ou en est un eleve de la classe.
enum EtatEleveDuCours {
  /// Il est dans la salle.
  present,

  /// Il ne peut pas entrer ([EleveDuCours.motif] dit pourquoi).
  bloque,

  /// Il etait dans la salle et n'y est plus.
  sorti,

  /// Il n'est pas encore venu.
  absent,
}

/// Pourquoi un eleve ne peut pas entrer.
enum MotifEleveDehors {
  /// On l'a fait sortir de la salle.
  exclu,

  /// Le mois n'est pas regle.
  paiement,

  /// Son compte n'est pas actif.
  compte,
}

/// Un eleve de la classe, vu de la carte.
@immutable
class EleveDuCours {
  /// Cree la ligne.
  const EleveDuCours({
    required this.id,
    required this.nom,
    required this.etat,
    this.motif,
  });

  /// Son profil.
  final String id;

  /// Son nom.
  final String nom;

  /// Ou il en est.
  final EtatEleveDuCours etat;

  /// Pourquoi il reste dehors, quand il est bloque.
  final MotifEleveDehors? motif;
}

/// Un cours en direct.
@immutable
class CoursDirect {
  /// Cree le cours.
  const CoursDirect({
    required this.seanceId,
    required this.classeId,
    required this.classe,
    required this.debut,
    required this.fin,
    required this.maintenant,
    required this.commence,
    required this.tenuPar,
    required this.role,
    required this.present,
    required this.titulaire,
    this.parMoi = false,
    this.depuis,
    this.personneDepuis,
    this.eleves = const <EleveDuCours>[],
    this.directionPresente = false,
    this.recherche = false,
    this.designe = false,
    this.designeEntre = false,
    this.proposerAutre = false,
    this.peutRemplacer = false,
    this.peutDonner = false,
    this.peutReporter = false,
    this.regarderPermis = false,
  });

  /// La seance.
  final String seanceId;

  /// La classe.
  final String classeId;

  /// Son nom.
  final String classe;

  /// Le debut et la fin prevus.
  final DateTime debut;

  /// La fin prevue.
  final DateTime fin;

  /// L'heure du serveur a cette lecture.
  final DateTime maintenant;

  /// L'heure du cours est passee.
  final bool commence;

  /// Qui tient le cours (ou doit le tenir).
  final PersonneDuCours tenuPar;

  /// A quel titre.
  final RoleDuCours role;

  /// Vrai quand cette personne est dans la salle.
  final bool present;

  /// Vrai quand c'est moi.
  final bool parMoi;

  /// Depuis quand elle y est.
  final DateTime? depuis;

  /// L'enseignant de la classe.
  final PersonneDuCours titulaire;

  /// Depuis quand personne ne tient le cours ; `null` quand il est tenu.
  final DateTime? personneDepuis;

  /// Les eleves, presents d'abord.
  final List<EleveDuCours> eleves;

  /// Quelqu'un de la direction est dans la salle.
  final bool directionPresente;

  /// L'application cherche un remplacant.
  final bool recherche;

  /// Un remplacant a ete designe ou retenu.
  final bool designe;

  /// Il est entre.
  final bool designeEntre;

  /// Il n'entre pas : proposer un autre nom.
  final bool proposerAutre;

  /// « Remplacer l'enseignant » est permis.
  final bool peutRemplacer;

  /// « Je donne ce cours » est permis.
  final bool peutDonner;

  /// « Reporter le cours » est permis.
  final bool peutReporter;

  /// « Regarder sans etre vu » est permis dans cette classe.
  final bool regarderPermis;

  /// Le nombre d'eleves dans la salle.
  int get elevesPresents => eleves
      .where((EleveDuCours e) => e.etat == EtatEleveDuCours.present)
      .length;

  /// Le cours peut etre rendu a l'enseignant de la classe.
  bool get peutRendre =>
      peutRemplacer && commence && role != RoleDuCours.titulaire;

  /// Les minutes pleines ecoulees depuis [quand], a l'heure du serveur.
  int minutesDepuis(DateTime quand) {
    final int m = maintenant.difference(quand).inMinutes;
    return m < 0 ? 0 : m;
  }
}

/// Pourquoi la direction remplace.
enum MotifRemplacement {
  /// L'enseignant n'est pas venu.
  absent,

  /// Sa connexion ne tient pas.
  connexion,

  /// Une autre raison.
  autre;

  /// Le mot attendu par le serveur.
  String get code => name;
}

/// Un enseignant de la feuille « Remplacer l'enseignant ».
@immutable
class EnseignantPourCours {
  /// Cree la ligne.
  const EnseignantPourCours({
    required this.id,
    required this.nom,
    required this.identifiant,
    required this.genreCompatible,
    required this.libre,
    this.titulaire = false,
    this.dejaPasse = false,
    this.tient = false,
  });

  /// L'enseignant.
  final String id;

  /// Son nom.
  final String nom;

  /// Son identifiant, qui departage deux homonymes.
  final String identifiant;

  /// Son genre convient a la classe.
  final bool genreCompatible;

  /// Il est libre a l'heure du cours.
  final bool libre;

  /// C'est l'enseignant de la classe.
  final bool titulaire;

  /// Il a deja tenu ce cours.
  final bool dejaPasse;

  /// Il le tient en ce moment.
  final bool tient;
}

/// Ce que la feuille lit d'une seance.
@immutable
class ChoixPourCours {
  /// Cree la lecture.
  const ChoixPourCours({
    required this.classeId,
    required this.commence,
    required this.titulaire,
    required this.tenuPar,
    required this.present,
    required this.motif,
    required this.enseignants,
  });

  /// La classe.
  final String classeId;

  /// Le cours a commence.
  final bool commence;

  /// L'enseignant de la classe.
  final PersonneDuCours titulaire;

  /// Qui tient le cours.
  final PersonneDuCours tenuPar;

  /// Il est dans la salle.
  final bool present;

  /// Le motif lu dans les entrees et les sorties.
  final MotifRemplacement motif;

  /// Les enseignants, les libres d'abord.
  final List<EnseignantPourCours> enseignants;
}

/// Pourquoi le serveur refuse un geste.
enum RefusCours {
  /// Quelqu'un tient le cours : a confirmer.
  tenu,

  /// Le cours est fini, annule ou reporte.
  indisponible,

  /// Aucun eleve ne peut entrer.
  sansEleve,

  /// Cet enseignant ne peut pas prendre ce cours.
  incompatible,

  /// Il a un autre cours a cette heure.
  occupe,

  /// La direction doit d'abord etre dans la salle.
  horsDeLaSalle,

  /// Ce compte n'a pas ce droit.
  interdit,
}

/// Un refus du serveur, a dire en une phrase.
class CoursRefuse implements Exception {
  /// Cree le refus.
  const CoursRefuse(this.refus);

  /// Lequel.
  final RefusCours refus;

  @override
  String toString() => 'CoursRefuse(${refus.name})';
}

/// Les lectures et les gestes de la direction sur un cours en direct.
abstract interface class PortCoursDirect {
  /// Les cours en direct, le plus en difficulte d'abord ; d'une classe ou d'une
  /// seance quand elles sont donnees.
  Future<List<CoursDirect>> lire({String? classeId, String? seanceId});

  /// Qui peut prendre la seance.
  Future<ChoixPourCours> enseignants(String seanceId);

  /// Confie la seance a [enseignantId], puis fait suivre la salle.
  /// [confirme] : la direction sait qu'un enseignant est dans la salle ;
  /// [precision] : la raison ecrite, quand ce n'est ni l'absence ni la connexion.
  Future<void> confier({
    required String seanceId,
    required String enseignantId,
    required String cle,
    required MotifRemplacement motif,
    required bool horsGenre,
    required bool confirme,
    String? precision,
  });

  /// « Je donne ce cours ».
  Future<void> donner({required String seanceId, required String cle});

  /// « Reporter le cours ».
  Future<void> reporter(String seanceId);
}

/// Le port : absent hors de l'application reelle et de la demonstration.
final Provider<PortCoursDirect?> portCoursDirectProvider =
    Provider<PortCoursDirect?>((Ref _) => null);

/// La cadence des relectures : rapprochee pendant un cours, espacee sinon.
abstract final class CadenceCoursDirect {
  /// Un cours se tient : la carte suit les entrees et les sorties.
  static const Duration pendant = Duration(seconds: 10);

  /// Aucun cours : il suffit de voir le prochain s'ouvrir.
  static const Duration sinon = Duration(minutes: 1);
}

/// Suit les cours en direct d'un port, tant qu'on l'ecoute. Un echec apres une
/// premiere lecture ne retire pas la carte : la relecture suivante la corrige.
Stream<List<CoursDirect>> suivreCoursDirect(
  PortCoursDirect port, {
  String? classeId,
  String? seanceId,
}) {
  Timer? suivante;
  bool arrete = false;
  bool lu = false;
  late final StreamController<List<CoursDirect>> flux;

  Future<void> relever() async {
    Duration attente = CadenceCoursDirect.pendant;
    try {
      final List<CoursDirect> cours = await port.lire(
        classeId: classeId,
        seanceId: seanceId,
      );
      lu = true;
      if (cours.isEmpty) attente = CadenceCoursDirect.sinon;
      if (!arrete) flux.add(cours);
    } on CoursRefuse catch (e, pile) {
      // Pas le droit : on le dit une fois et on cesse de relire.
      if (!arrete) flux.addError(e, pile);
      return;
    } on Object catch (e, pile) {
      if (!arrete && !lu) flux.addError(e, pile);
    }
    if (!arrete) suivante = Timer(attente, () => unawaited(relever()));
  }

  flux = StreamController<List<CoursDirect>>(
    onListen: () => unawaited(relever()),
    onCancel: () {
      arrete = true;
      suivante?.cancel();
      unawaited(flux.close());
    },
  );
  return flux.stream;
}

Stream<List<CoursDirect>> _suivre(
  Ref ref, {
  String? classeId,
  String? seanceId,
}) {
  final PortCoursDirect? port = ref.watch(portCoursDirectProvider);
  if (port == null) {
    return Stream<List<CoursDirect>>.value(const <CoursDirect>[]);
  }
  return fluxQuandVue<List<CoursDirect>>(
    ref.watch(portVisibiliteProvider),
    () => suivreCoursDirect(port, classeId: classeId, seanceId: seanceId),
    definitive: (Object erreur) => erreur is CoursRefuse,
  );
}

/// Les cours en direct de toutes les classes (`null`) ou d'une classe.
final StreamProviderFamily<List<CoursDirect>, String?> coursDirectProvider =
    StreamProvider.autoDispose.family<List<CoursDirect>, String?>(
      (Ref ref, String? classeId) => _suivre(ref, classeId: classeId),
      retry: (int _, Object _) => null,
    );

/// Le cours d'une seance, lu dans sa salle ; `null` une fois fini.
final StreamProviderFamily<CoursDirect?, String> coursDeLaSalleProvider =
    StreamProvider.autoDispose.family<CoursDirect?, String>(
      (Ref ref, String seanceId) => _suivre(
        ref,
        seanceId: seanceId,
      ).map((List<CoursDirect> c) => c.isEmpty ? null : c.first),
      retry: (int _, Object _) => null,
    );

/// Ce que la feuille « Remplacer l'enseignant » lit d'une seance, relu a chaque
/// ouverture.
final FutureProviderFamily<ChoixPourCours, String> choixPourCoursProvider =
    FutureProvider.autoDispose.family<ChoixPourCours, String>((
      Ref ref,
      String seanceId,
    ) async {
      final PortCoursDirect? port = ref.watch(portCoursDirectProvider);
      if (port == null) throw const CoursRefuse(RefusCours.interdit);
      return port.enseignants(seanceId);
    }, retry: (int _, Object _) => null);
