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
import 'signaux_cours.dart';
import 'suivi_cours.dart';

export 'signaux_cours.dart';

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

/// Le genre d'une personne, pour les accords ; inconnu : tournure neutre.
enum GenrePersonne {
  /// Masculin.
  homme,

  /// Feminin.
  femme,

  /// Le serveur ne le sait pas.
  inconnu,
}

/// Ce qui demande la direction pendant un cours, du plus leger au plus grave.
/// Le serveur n'en rend qu'un par cours.
enum CodeProbleme {
  /// L'heure de fin est passee, la salle est encore occupee.
  depassement(1),

  /// Le cours a commence sans aucun eleve, sans absence annoncee.
  elevesAbsents(2),

  /// Une personne entre et sort sans cesse.
  vaEtVient(3),

  /// Un eleve ne peut pas entrer.
  eleveBloque(4),

  /// Personne ne tient le cours, la salle est vide.
  enseignantAbsent(5),

  /// Le remplacant n'est pas entre ; celui qu'il remplace est encore la.
  remplacantAttendu(5),

  /// Des eleves sont dans la salle, personne ne tient le cours.
  elevesSeuls(6);

  const CodeProbleme(this.rang);

  /// Sa gravite.
  final int rang;
}

/// Le geste que le serveur propose.
enum GesteProbleme {
  /// Remplacer l'enseignant.
  remplacer,

  /// Regler le paiement du mois.
  reglerPaiement,

  /// Rouvrir le compte.
  reglerCompte,

  /// Le faire revenir dans la salle.
  readmettre,

  /// Ecrire a la personne (a sa famille pour un eleve).
  ecrire,

  /// Ecrire aux familles des absents.
  ecrireFamille,
}

/// Ce qui est deja en cours : le geste n'est alors pas repropose.
enum PriseEnMain {
  /// Un enseignant est nomme et n'est pas encore entre.
  enseignantDesigne,

  /// L'application cherche un remplacant.
  remplacantCherche,
}

/// Une personne nommee par un probleme.
@immutable
class PersonneDuProbleme {
  /// Cree la personne.
  const PersonneDuProbleme({
    required this.id,
    required this.appel,
    this.genre = GenrePersonne.inconnu,
    this.enseignant = false,
    this.motif,
    this.fois = 0,
  });

  /// Son profil.
  final String id;

  /// Son prenom, ou son nom.
  final String appel;

  /// Son genre.
  final GenrePersonne genre;

  /// C'est l'enseignant ; sinon un eleve.
  final bool enseignant;

  /// Pourquoi elle reste dehors.
  final MotifEleveDehors? motif;

  /// Combien de fois elle est sortie.
  final int fois;
}

/// Le probleme le plus grave d'un cours.
@immutable
class ProblemeDuCours {
  /// Cree le probleme.
  const ProblemeDuCours({
    required this.code,
    this.depuis,
    this.personnes = const <PersonneDuProbleme>[],
    this.geste,
    this.prise,
    this.minutes = 0,
  });

  /// Lequel.
  final CodeProbleme code;

  /// Depuis quand.
  final DateTime? depuis;

  /// Qui est concerne.
  final List<PersonneDuProbleme> personnes;

  /// Ce que la direction peut faire.
  final GesteProbleme? geste;

  /// Ce qui est deja en cours.
  final PriseEnMain? prise;

  /// La duree lue pour les allers et retours.
  final int minutes;

  /// Vrai : la direction est attendue. Un cours qui deborde n'est qu'une
  /// information.
  bool get attendLaDirection => code != CodeProbleme.depassement;
}

/// Ce qui est arrive pendant le cours.
enum NatureFait {
  /// Une personne est entree.
  entree,

  /// Elle est sortie.
  sortie,

  /// Un enseignant est appele pour ce cours.
  nomme,

  /// Un remplacant est cherche.
  recherche,
}

/// Un fait du cours, avec son heure.
typedef FaitDuCours = ({DateTime quand, NatureFait nature, String nom});

/// Plusieurs salles se sont videes en meme temps.
typedef CauseCommune = ({int salles, DateTime depuis});

/// Un eleve de la classe, vu de la carte.
@immutable
class EleveDuCours {
  /// Cree la ligne.
  const EleveDuCours({
    required this.id,
    required this.nom,
    required this.etat,
    this.motif,
    this.prenom,
    this.genre = GenrePersonne.inconnu,
    this.depuis,
    this.prevenu = false,
    this.foyer,
    this.age,
    this.fuseau,
  });

  /// Sa famille, pour lui ecrire.
  final ({String id, String nom})? foyer;

  /// Son age, si son annee de naissance est connue.
  final int? age;

  /// Le fuseau de sa famille.
  final String? fuseau;

  /// Son prenom seul, quand le serveur le rend.
  final String? prenom;

  /// Son genre, pour les accords.
  final GenrePersonne genre;

  /// Depuis quand il est la, ou l'heure de sa sortie.
  final DateTime? depuis;

  /// Son absence est annoncee : on ne l'attend pas.
  final bool prevenu;

  /// Comment on l'appelle dans une phrase.
  String get appel => prenom ?? nom;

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
    this.termineTotLe,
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
    this.probleme,
    this.prochainChangement,
    this.causeCommune,
    this.tenuPrenom,
    this.tenuGenre = GenrePersonne.inconnu,
    this.tenuSortiLe,
    this.fuseau,
    this.recuLe,
    this.faits,
  });

  /// Ce qui s'est passe, le plus recent d'abord ; lu pour un seul cours, `null`
  /// dans une lecture entiere.
  final List<FaitDuCours>? faits;

  /// Ce qui demande la direction, ou rien.
  final ProblemeDuCours? probleme;

  /// L'instant ou la seule marche de l'heure change cette lecture.
  final DateTime? prochainChangement;

  /// La salle s'est videe en meme temps que d'autres.
  final CauseCommune? causeCommune;

  /// Le prenom seul de qui tient le cours.
  final String? tenuPrenom;

  /// Son genre.
  final GenrePersonne tenuGenre;

  /// L'heure de sa derniere sortie, quand il n'est pas dans la salle.
  final DateTime? tenuSortiLe;

  /// Le fuseau de la classe.
  final String? fuseau;

  /// L'heure de cet appareil quand la lecture est arrivee ; `null` dans les
  /// tests : le temps ne passe pas.
  final DateTime? recuLe;

  /// Comment on appelle dans une phrase qui tient le cours.
  String get tenuAppel => tenuPrenom ?? tenuPar.nom;

  /// Vrai quand la direction est attendue dans ce cours.
  bool get aBesoinDeVous => probleme?.attendLaDirection ?? false;

  /// L'heure du serveur a cet instant : celle de la lecture, et le temps passe
  /// depuis sur l'appareil. Une horloge d'appareil fausse ne change rien.
  DateTime get aCetInstant {
    final DateTime? r = recuLe;
    if (r == null) return maintenant;
    final Duration passe = DateTime.now().difference(r);
    return passe.isNegative ? maintenant : maintenant.add(passe);
  }

  /// Les minutes qui restent, jamais negatives ; la minute entamee compte.
  int get minutesRestantes {
    final int s = fin.difference(aCetInstant).inSeconds;
    return s <= 0 ? 0 : (s / 60).ceil();
  }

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

  /// Le cours s'est fini avant l'heure, a cet instant ; `null` sinon.
  final DateTime? termineTotLe;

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
    final int m = aCetInstant.difference(quand).inMinutes;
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

Stream<List<CoursDirect>> _suivre(
  Ref ref, {
  String? classeId,
  String? seanceId,
}) {
  final PortCoursDirect? port = ref.watch(portCoursDirectProvider);
  if (port == null) {
    return Stream<List<CoursDirect>>.value(const <CoursDirect>[]);
  }
  final PortSignauxCours? signaux = ref.watch(portSignauxCoursProvider);
  return fluxQuandVue<List<CoursDirect>>(
    ref.watch(portVisibiliteProvider),
    () => suivreCoursDirect(
      port,
      signaux: signaux,
      classeId: classeId,
      seanceId: seanceId,
      tempsReel: ({required bool vivant}) =>
          ref.read(tempsReelCoursProvider.notifier).dire(vivant: vivant),
    ),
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
