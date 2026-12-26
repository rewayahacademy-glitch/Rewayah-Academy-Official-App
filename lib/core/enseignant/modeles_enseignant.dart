/// Les modeles du role Enseignant.
///
///
/// Rien ici ne duplique un modele existant. [Creneau], [TypePublicGroupe],
/// [PositionLecture] et [EtatPresence] sont importes plutot que recrees.
library;

import 'package:flutter/foundation.dart';

import '../admin/service_groupes.dart' show TypePublicGroupe;
import '../capacites/port_enseignants_classe.dart' show GenreClasse;
import '../coran/service_coran.dart' show PositionLecture;
import '../domain/enums.dart';
import '../gestion_eleves/page_curseur.dart';
import '../planning/service_planning.dart' show Creneau, numeroDeSeance;
import '../presence/service_presence.dart' show EtatPresence;
import '../seance_annulee/motif_annulation.dart';
import 'absence_remplacement.dart' show EtatAbsence, etatAbsenceDepuisVue;

/// Une seance telle que l'enseignant la lit : **une ligne par seance**.
///
/// Pourquoi un modele de plus a cote de `Seance`. `mes_seances_v` joint
/// `session_participants` et rend donc une ligne **par eleve** : pour un cours
/// de groupe, la meme seance y revient cinq fois. `Seance` est juste pour le
/// tuteur et l'eleve, qui ne voient que leur propre ligne ; elle ne peut pas
/// porter la Journee d'un enseignant de groupe. Ce modele lit
/// `mes_seances_enseignant_v`, groupee par seance (migration `0025`).
///
/// Il ne porte **aucun prenom**, volontairement : le roster se lit a part, par
/// [MembreSeance], qui applique le masquage d'observation.
@immutable
class SeanceEnseignant {
  /// Cree une seance.
  const SeanceEnseignant({
    required this.id,
    required this.debut,
    required this.fin,
    required this.statut,
    required this.nbParticipants,
    required this.cahierDepose,
    this.groupeId,
    this.groupeLibelle,
    this.typePublic,
    this.seuilMax,
    this.minutesInterruption = 0,
    this.aCreer = false,
    this.cahierSemaineDepose = false,
    this.numero,
    this.groupeGenre,
    this.motifAnnulation,
    this.absence,
  });

  /// Lit une ligne de `cours_du_moment_mes_classes()` dont la seance n'existe
  /// pas encore (`session_id` nul) : le cours du jour d'une Classe nee pendant
  /// son creneau, ou dont la seance n'a pas ete creee.
  ///
  /// Debut et fin viennent de l'horloge du serveur (`horloge_classe`), jamais
  /// d'un calcul d'horaire ici. L'identifiant est un repere local, unique par
  /// Classe, qui ne part jamais au serveur : le concierge
  /// (`seance_a_rejoindre`) cree la seance a l'appui sur « Rejoindre ».
  factory SeanceEnseignant.coursSansSeance(Map<String, dynamic> json) {
    final String groupe = json['groupe_id'] as String;
    return SeanceEnseignant(
      id: '$prefixeCoursSansSeance$groupe',
      debut: DateTime.parse(json['debut_utc'] as String).toLocal(),
      fin: DateTime.parse(json['fin_prevue_utc'] as String).toLocal(),
      statut: StatutSeance.planifiee,
      nbParticipants: (json['nb_membres'] as num?)?.toInt() ?? 0,
      cahierDepose: false,
      groupeId: groupe,
      groupeLibelle: json['groupe_libelle'] as String?,
      typePublic: json['type_public'] == null
          ? null
          : TypePublicGroupe.depuisSql(json['type_public'] as String?),
      seuilMax: (json['seuil_max'] as num?)?.toInt(),
      aCreer: true,
    );
  }

  /// Le debut du repere local d'un cours sans seance.
  static const String prefixeCoursSansSeance = 'cours-sans-seance:';

  /// Lit une ligne de `mes_seances_enseignant_v`.
  factory SeanceEnseignant.depuisJson(Map<String, dynamic> json) =>
      SeanceEnseignant(
        id: json['session_id'] as String,
        debut:
            DateTime.tryParse(json['started_at'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        fin:
            DateTime.tryParse(json['ended_at'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        statut: StatutSeance.depuisSql(json['status'] as String?),
        nbParticipants: (json['nb_participants'] as num?)?.toInt() ?? 0,
        cahierDepose: json['cahier_depose'] as bool? ?? false,
        cahierSemaineDepose:
            json['cahier_semaine_depose'] as bool? ??
            json['cahier_depose'] as bool? ??
            false,
        groupeId: json['groupe_id'] as String?,
        groupeLibelle: json['groupe_libelle'] as String?,
        typePublic: json['type_public'] == null
            ? null
            : TypePublicGroupe.depuisSql(json['type_public'] as String?),
        seuilMax: (json['seuil_max'] as num?)?.toInt(),
        minutesInterruption:
            (json['prayer_pause_minutes'] as num?)?.toInt() ?? 0,
        numero: numeroDeSeance(json['seance_numero']),
        groupeGenre: GenreClasse.depuisSql(json['groupe_genre']),
        // Le motif d'une seance annulee, lu des que la vue le porte
        // (20261220400000), nul avant.
        motifAnnulation: MotifAnnulation.depuis(
          texte: json['motif_annulation'],
          code: json['motif_annulation_code'],
        ),
        // L'etat de l'absence du titulaire, lu des que la vue le porte
        // (20261220700000), nul avant.
        absence: etatAbsenceDepuisVue(json['absence_etat']),
      );

  /// Le genre de la classe ; `null` : seance hors classe ou vue pas encore a
  /// jour, rien ne s'affiche.
  final GenreClasse? groupeGenre;

  /// Pourquoi la seance est annulee, quand le serveur le dit ; `null` pour une
  /// seance qui n'est pas annulee, ou sans motif.
  final MotifAnnulation? motifAnnulation;

  /// L'etat de l'absence declaree par le titulaire, tel que le serveur l'a
  /// ecrit (« Absence enregistree », sans remplacement, remplacant confirme) ;
  /// `null` sans absence, pour le remplacant, ou pour une seance annulee. La
  /// carte le garde apres un rechargement.
  final EtatAbsence? absence;

  /// Le rang de la seance dans sa classe (« Seance 14 »), calcule par le
  /// serveur (`seance_numero`) ; `null` : rien ne s'affiche.
  final int? numero;

  /// Identifiant de la seance.
  final String id;

  /// Debut, dans le fuseau de l'appareil.
  final DateTime debut;

  /// Fin prevue.
  final DateTime fin;

  /// L'etat tel que la base l'a decide. `null` quand il est illisible : un etat
  /// illisible ne se replie jamais sur `planifiee`, qui ferait croire a un cours
  /// a venir.
  final StatutSeance? statut;

  /// Le nombre d'eleves attendus.
  final int nbParticipants;

  /// Vrai quand le cahier de transmission de CETTE seance a ete depose.
  final bool cahierDepose;

  /// Vrai quand chaque eleve de la seance figure deja dans un cahier de la
  /// Classe cette semaine (fuseau de la Classe). Decide par le serveur.
  final bool cahierSemaineDepose;

  /// Vrai quand plus aucun cahier n'est du pour cette seance.
  bool get cahierAJour => cahierDepose || cahierSemaineDepose;

  /// Le groupe dont cette seance est la reunion. Nul pour un cours individuel.
  final String? groupeId;

  /// Le nom du groupe. Nul pour un cours individuel.
  final String? groupeLibelle;

  /// Le public du groupe. Nul pour un cours individuel.
  final TypePublicGroupe? typePublic;

  /// Le plafond du groupe. Nul pour un cours individuel.
  final int? seuilMax;

  /// Minutes d'interruption consignees, prieres comprises.
  final int minutesInterruption;

  /// Vrai quand la seance n'existe pas encore en base
  /// ([SeanceEnseignant.coursSansSeance]) : [id] n'est alors qu'un repere
  /// local. Presence, absence et cahier n'ont rien a lire ; « Rejoindre »
  /// passe par le concierge, qui la cree.
  final bool aCreer;

  /// La duree prevue.
  Duration get duree => fin.difference(debut);

  /// Vrai quand la seance se tient a l'instant donne.
  ///
  /// Un cours que la base declare `en_cours` l'emporte sur l'heure : un cours
  /// qui deborde reste le cours courant.
  bool enCoursA(DateTime maintenant) =>
      statut == StatutSeance.enCours ||
      (!maintenant.isBefore(debut) && maintenant.isBefore(fin));

  /// Le temps restant avant le debut. Zero quand il est passe.
  Duration avantDebut(DateTime maintenant) {
    final Duration reste = debut.difference(maintenant);
    return reste.isNegative ? Duration.zero : reste;
  }

  /// Vrai quand la seance est terminee et attend son cahier.
  bool get attendSonCahier =>
      !cahierAJour &&
      (statut == StatutSeance.terminee ||
          statut == StatutSeance.eleveAbsent ||
          statut == StatutSeance.incidentTechnique);
}

/// Un eleve d'une seance ou d'un groupe, vu par son enseignant.
///
/// **Aucun champ de nom de famille n'existe ici, et c'est le point.**
/// `MembreGroupe` (`core/admin/service_groupes.dart`) en porte un parce que
/// l'administration en a le droit ; l'enseignant ne l'a pas. Un modele distinct
/// tient l'invariant par construction plutot que par vigilance : il n'y a pas
/// de champ a oublier de masquer.
@immutable
class MembreSeance {
  /// Cree un membre.
  const MembreSeance({
    required this.studentId,
    required this.identifiantImmuable,
    this.prenom,
    this.niveau,
    this.riwaya,
    this.rejointLe,
  });

  /// Lit une ligne de `teacher_roster_v`.
  factory MembreSeance.depuisRoster(Map<String, dynamic> json) => MembreSeance(
    studentId: json['student_id'] as String,
    identifiantImmuable: json['immutable_id'] as String? ?? '',
    prenom: json['first_name'] as String?,
    niveau: json['level'] as String?,
    riwaya: json['riwaya'] as String?,
  );

  /// Lit une ligne de `mon_groupe_detail()`.
  factory MembreSeance.depuisGroupe(Map<String, dynamic> json) => MembreSeance(
    studentId: json['student_id'] as String,
    identifiantImmuable: json['identifiant_immuable'] as String? ?? '',
    prenom: json['prenom'] as String?,
    niveau: json['niveau'] as String?,
    riwaya: json['riwaya'] as String?,
    rejointLe: DateTime.tryParse(json['joined_at'] as String? ?? '')?.toLocal(),
  );

  /// L'identifiant technique de l'eleve.
  final String studentId;

  /// L'identifiant immuable, celui que l'enseignant voit et prononce.
  final String identifiantImmuable;

  /// Le prenom. **Nul quand un agent observe** : le masquage vient de la base,
  /// pas de l'ecran.
  final String? prenom;

  /// Le niveau, tel que `student_profiles.level` le tient.
  final String? niveau;

  /// La riwaya suivie.
  final String? riwaya;

  /// La date d'entree dans le groupe. Nulle quand la source est un roster de
  /// seance, qui ne la porte pas.
  final DateTime? rejointLe;

  /// Ce qui s'affiche pour nommer l'eleve.
  ///
  /// L'identifiant immuable prend le relais quand le prenom est masque : un
  /// eleve doit rester designable meme sous observation.
  String get libelle {
    final String? p = prenom?.trim();
    return p == null || p.isEmpty ? identifiantImmuable : p;
  }
}

/// Un groupe, vu par son enseignant.
///
/// Distinct de `GroupeAdmin` pour la meme raison que [MembreSeance] : celui-la
/// porte `teacherNom`, que l'enseignant n'a pas a lire, et lui vient de
/// `groupes_admin()`, reserve a l'administration.
@immutable
class GroupeEnseignant {
  /// Cree un groupe.
  const GroupeEnseignant({
    required this.id,
    required this.libelle,
    required this.type,
    required this.seuilMax,
    required this.creneau,
    required this.nbMembres,
    required this.creeLe,
    this.genre,
  });

  /// Lit une ligne de `mes_groupes_v`.
  factory GroupeEnseignant.depuisJson(Map<String, dynamic> json) {
    int entier(String cle) => (json[cle] as num?)?.toInt() ?? 0;

    return GroupeEnseignant(
      id: json['groupe_id'] as String,
      libelle: json['libelle'] as String? ?? '',
      type: TypePublicGroupe.depuisSql(json['type_public'] as String?),
      seuilMax: entier('seuil_max'),
      creneau: Creneau(
        jour: entier('weekday'),
        heure: entier('hour_local'),
        // `mes_groupes_v` la rend depuis 20261210216000.
        minute: entier('minute_local'),
        fuseau: json['timezone_iana'] as String? ?? 'Europe/Paris',
      ),
      nbMembres: entier('nb_membres'),
      creeLe:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      genre: GenreClasse.depuisSql(json['genre']),
    );
  }

  /// Le genre de la classe ; `null` : vue pas encore a jour, rien ne s'affiche.
  final GenreClasse? genre;

  /// L'identifiant du groupe.
  final String id;

  /// Le nom du groupe.
  final String libelle;

  /// Le public du groupe.
  final TypePublicGroupe type;

  /// Le plafond de membres actifs.
  final int seuilMax;

  /// Le rendez-vous hebdomadaire partage.
  final Creneau creneau;

  /// Le nombre de membres actifs.
  final int nbMembres;

  /// Depuis quand le groupe existe.
  final DateTime creeLe;

  /// Les places encore libres. Jamais negatif.
  int get placesLibres => seuilMax - nbMembres < 0 ? 0 : seuilMax - nbMembres;

  /// Vrai quand le groupe est au plafond.
  bool get complet => nbMembres >= seuilMax;
}

/// Une seance tenue qui attend son point de fin de seance, ou son cahier : une
/// ligne de « A terminer », qui disparait d'elle-meme une fois le point envoye
/// ou le cahier depose.
@immutable
class LigneATerminer {
  /// Cree une ligne.
  const LigneATerminer({
    required this.seanceId,
    required this.debut,
    this.point = false,
    this.groupeId,
    this.classe,
  });

  /// Lit une ligne de `enseignant_a_terminer_page()`.
  factory LigneATerminer.depuisJson(Map<String, Object?> json) =>
      LigneATerminer(
        seanceId: json['session_id']! as String,
        debut: DateTime.parse('${json['debut']}').toLocal(),
        point: json['geste'] == 'point',
        groupeId: json['groupe_id'] as String?,
        classe: json['classe'] as String?,
      );

  /// La seance concernee.
  final String seanceId;

  /// Quand elle a commence.
  final DateTime debut;

  /// Vrai : elle attend son point de fin de seance. Faux : son cahier.
  final bool point;

  /// La Classe, s'il y en avait une.
  final String? groupeId;

  /// Le nom de la Classe, s'il y en avait une.
  final String? classe;
}

/// Une page de « A terminer » : la seance la plus ancienne en tete (l'ordre du
/// serveur, qui met d'abord celles ou des eleves etaient presents).
@immutable
class PageATerminer extends PageCurseur<LigneATerminer> {
  /// Cree la page.
  const PageATerminer({
    required super.lignes,
    required super.total,
    required super.suivant,
    required super.taille,
    this.classesPoint = const <String>{},
    this.recentes = const <String, bool>{},
  });

  /// Lit la reponse de `enseignant_a_terminer_page()`.
  factory PageATerminer.depuisJson(Object? json) {
    final PageCurseur<LigneATerminer> page =
        PageCurseur<LigneATerminer>.depuisJson(json, LigneATerminer.depuisJson);
    final Map<Object?, Object?> tout = json! as Map<Object?, Object?>;
    Set<String> classes(String geste) => <String>{
      if (tout['classes'] case final Map<Object?, Object?> c)
        for (final MapEntry<Object?, Object?> e in c.entries)
          if (e.value case final Map<Object?, Object?> v when v[geste] == true)
            '${e.key}',
    };
    return PageATerminer(
      lignes: page.lignes,
      total: page.total,
      suivant: page.suivant,
      taille: page.taille,
      // Le serveur distingue encore les seances sans present (« cahier ») : la
      // page a ecrire est la meme.
      classesPoint: <String>{...classes('point'), ...classes('cahier')},
      recentes: <String, bool>{
        if (tout['recentes'] case final Map<Object?, Object?> r)
          for (final MapEntry<Object?, Object?> e in r.entries)
            '${e.key}': e.value == true,
      },
    );
  }

  /// La page de [toutes] qui suit [curseur], comme le serveur la rend : la
  /// demonstration et les essais. [parSeance] : les seances dont le cahier
  /// libere sa propre paie.
  factory PageATerminer.enMemoire(
    List<LigneATerminer> toutes, {
    String? curseur,
    Set<String> parSeance = const <String>{},
  }) {
    final List<LigneATerminer> tries = List<LigneATerminer>.of(toutes)
      ..sort(
        (LigneATerminer a, LigneATerminer b) => a.point == b.point
            ? a.debut.compareTo(b.debut)
            : a.point
            ? -1
            : 1,
      );
    final PageCurseur<LigneATerminer> page =
        PageCurseur<LigneATerminer>.enMemoire(tries, curseur: curseur);
    return PageATerminer(
      lignes: page.lignes,
      total: page.total,
      suivant: page.suivant,
      taille: page.taille,
      classesPoint: <String>{
        for (final LigneATerminer l in toutes) ?l.groupeId,
      },
      recentes: <String, bool>{
        for (final LigneATerminer l in toutes)
          l.seanceId: parSeance.contains(l.seanceId),
      },
    );
  }

  /// Les Classes dont une seance attend son point.
  final Set<String> classesPoint;

  /// Les seances de moins de deux jours qui attendent encore : la premiere page
  /// ne les porte pas forcement, la plus ancienne venant en tete. Vrai : son
  /// cahier libere sa propre paie ; faux : la regle de la semaine.
  final Map<String, bool> recentes;
}
