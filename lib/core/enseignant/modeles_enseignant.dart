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

/// Une page de « A terminer » : les points d'abord, puis les cahiers, la seance
/// la plus ancienne en tete (l'ordre du serveur).
@immutable
class PageATerminer extends PageCurseur<LigneATerminer> {
  /// Cree la page.
  const PageATerminer({
    required super.lignes,
    required super.total,
    required super.suivant,
    required super.taille,
    this.classesPoint = const <String>{},
    this.classesCahier = const <String>{},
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
      classesPoint: classes('point'),
      classesCahier: classes('cahier'),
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
        for (final LigneATerminer l in toutes)
          if (l.point) ?l.groupeId,
      },
      classesCahier: <String>{
        for (final LigneATerminer l in toutes)
          if (!l.point) ?l.groupeId,
      },
      recentes: <String, bool>{
        for (final LigneATerminer l in toutes)
          l.seanceId: parSeance.contains(l.seanceId),
      },
    );
  }

  /// Les Classes dont une seance attend son point.
  final Set<String> classesPoint;

  /// Les Classes dont une seance attend son cahier.
  final Set<String> classesCahier;

  /// Les seances de moins de deux jours qui attendent encore : la premiere page
  /// ne les porte pas forcement, la plus ancienne venant en tete. Vrai : son
  /// cahier libere sa propre paie ; faux : la regle de la semaine.
  final Map<String, bool> recentes;
}

/// L'unite de curriculum d'un eleve, quand le programme existe.
///
/// **Nulle tant que les migrations `0020` a `0024` ne sont pas appliquees**, et
/// l'ecran doit alors taire le sujet : une ligne « unite : - » serait une
/// promesse non tenue a chaque eleve.
@immutable
class UniteCurriculum {
  /// Cree une unite.
  const UniteCurriculum({
    required this.niveauId,
    required this.nomHumain,
    required this.codeTechnique,
    required this.cycle,
    required this.ordre,
    this.depuis,
  });

  /// Lit l'objet `unite_curriculum` du brouillon. `null` quand le programme
  /// pedagogique n'est pas installe.
  static UniteCurriculum? depuisJson(Map<String, dynamic>? json) {
    if (json == null) {
      return null;
    }
    return UniteCurriculum(
      niveauId: json['niveau_id'] as String? ?? '',
      nomHumain: json['nom_humain'] as String? ?? '',
      codeTechnique: json['code_technique'] as String? ?? '',
      cycle: json['cycle'] as String? ?? '',
      ordre: (json['ordre'] as num?)?.toInt() ?? 0,
      depuis: DateTime.tryParse(json['depuis'] as String? ?? '')?.toLocal(),
    );
  }

  /// L'identifiant du niveau.
  final String niveauId;

  /// **Le libelle a afficher.**
  final String nomHumain;

  /// **Interdiction UX explicite** : il ne sert jamais de titre, seulement de
  /// sous-texte technique discret (`0020_programme_pedagogique.sql`).
  final String codeTechnique;

  /// Le cycle auquel ce niveau appartient.
  final String cycle;

  /// La place du niveau dans son cycle.
  final int ordre;

  /// Depuis quand l'eleve est a ce niveau.
  final DateTime? depuis;
}

/// Un eleve, tel que le brouillon du cahier le prerempli.
@immutable
class ParticipantBrouillon {
  /// Cree une ligne de brouillon.
  const ParticipantBrouillon({
    required this.membre,
    required this.presence,
    this.entreLe,
    this.derniereTraceLe,
    this.position,
    this.unite,
    this.devoirPrecedent,
    this.suspensionPermise = true,
    this.performancePrecedente,
    this.faiblessesPrecedentes = const <FaiblesseRecitation>{},
  });

  /// Lit une ligne du tableau `participants`.
  factory ParticipantBrouillon.depuisJson(Map<String, dynamic> json) =>
      ParticipantBrouillon(
        membre: MembreSeance(
          studentId: json['student_id'] as String,
          identifiantImmuable: json['identifiant_immuable'] as String? ?? '',
          prenom: json['prenom'] as String?,
          niveau: json['niveau'] as String?,
          riwaya: json['riwaya'] as String?,
        ),
        presence: EtatPresence.depuisSql(json['presence'] as String?),
        entreLe: DateTime.tryParse(json['entre_le'] as String? ?? '')
            ?.toLocal(),
        derniereTraceLe: DateTime.tryParse(
          json['derniere_trace_le'] as String? ?? '',
        )?.toLocal(),
        position: switch (json['position']) {
          final Map<String, dynamic> p => PositionLecture.depuisJson(p),
          _ => null,
        },
        unite: UniteCurriculum.depuisJson(
          json['unite_curriculum'] as Map<String, dynamic>?,
        ),
        devoirPrecedent: json['devoir_precedent'] as String?,
        suspensionPermise: json['suspension_permise'] as bool? ?? true,
        performancePrecedente: NiveauPerformance.depuisNom(
          json['performance_precedente'] as String?,
        ),
        faiblessesPrecedentes: FaiblesseRecitation.depuisNoms(
          json['faiblesses_precedentes'] as List<Object?>?,
        ),
      );

  /// Le niveau retenu a la seance precedente, pour preremplir le cahier. Nul
  /// s'il n'y en avait pas.
  final NiveauPerformance? performancePrecedente;

  /// Les faiblesses cochees a la seance precedente, pour preremplir le cahier.
  final Set<FaiblesseRecitation> faiblessesPrecedentes;

  /// Le devoir donne a la seance precedente, tel que le systeme l'a garde. Nul
  /// s'il n'y en avait pas.
  final String? devoirPrecedent;

  /// Vrai quand la logique academique permet de proposer « Suspendre le nouveau
  /// » pour cet eleve. Vrai par defaut tant que le serveur ne le dit pas.
  final bool suspensionPermise;

  /// L'eleve.
  final MembreSeance membre;

  /// La presence **deduite par la base**, jamais saisie par l'enseignant.
  ///
  /// Jamais nulle : [EtatPresence.inconnu] porte deja l'absence de reponse, et
  /// une presence indisponible s'affiche « inconnu », jamais « absent ». Un
  /// second « je ne sais pas » sous forme de `null` ferait deux facons de dire
  /// la meme chose.
  final EtatPresence presence;

  /// Premiere entree en salle.
  final DateTime? entreLe;

  /// Derniere trace laissee dans la seance.
  final DateTime? derniereTraceLe;

  /// Ou l'eleve en etait dans sa lecture.
  ///
  /// **Sa position lui appartient** (invariant J2) : l'enseignant la LIT pour
  /// preremplir « ce qui a ete travaille », il ne l'ecrit jamais. Une page
  /// tournee par l'enseignant pour tout le groupe n'ecrase pas l'endroit ou
  /// chacun en etait.
  final PositionLecture? position;

  /// L'unite de curriculum, quand le programme existe.
  final UniteCurriculum? unite;

  /// Vrai quand cet eleve est une **exception** a confirmer par l'enseignant.
  ///
  /// C'est tout le principe anti-burnout : par defaut chaque ligne vaut
  /// « Continuer », et l'enseignant ne touche que celles-ci. Une presence
  /// inconnue en fait partie : ne pas savoir demande un regard, exactement
  /// comme une absence.
  bool get estUneException => switch (presence) {
    EtatPresence.presente ||
    EtatPresence.reconnectee ||
    EtatPresence.finalisee => false,
    _ => true,
  };
}

/// Un evenement de seance, tel que le serveur l'a consigne.
@immutable
class EvenementSeance {
  /// Cree un evenement.
  const EvenementSeance({
    required this.type,
    required this.instant,
    this.profilId,
  });

  /// Lit une ligne du tableau `evenements`.
  factory EvenementSeance.depuisJson(Map<String, dynamic> json) =>
      EvenementSeance(
        type: json['type'] as String? ?? '',
        instant:
            DateTime.tryParse(json['instant'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        profilId: json['profile_id'] as String?,
      );

  /// Le type, valeur SQL de `session_event_type`.
  final String type;

  /// Quand il a eu lieu, heure serveur ramenee au fuseau de l'appareil.
  final DateTime instant;

  /// Qui il concerne. Nul pour un evenement de salle.
  final String? profilId;
}

/// Tout ce que le systeme sait deja d'une seance, avant que l'enseignant
/// n'ecrive un mot.
///
/// C'est le contrat qui rend l'objectif des 45 secondes atteignable : presence,
/// duree, contenu presente, unite et evenements sont **deduits**, et
/// l'enseignant ne confirme que les exceptions. Aucune donnee deductible ne lui
/// est redemandee.
@immutable
class BrouillonCahier {
  /// Cree un brouillon.
  const BrouillonCahier({
    required this.seanceId,
    required this.debut,
    required this.fin,
    required this.statut,
    required this.dureeMinutes,
    required this.minutesInterruption,
    required this.dejaDepose,
    required this.participants,
    required this.evenements,
    this.groupeId,
  });

  /// Lit ce que rend `brouillon_cahier()`.
  factory BrouillonCahier.depuisJson(Map<String, dynamic> json) =>
      BrouillonCahier(
        seanceId: json['session_id'] as String,
        debut:
            DateTime.tryParse(json['debut'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        fin:
            DateTime.tryParse(json['fin'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        statut: StatutSeance.depuisSql(json['statut'] as String?),
        dureeMinutes: (json['duree_minutes'] as num?)?.toInt() ?? 0,
        minutesInterruption:
            (json['minutes_interruption'] as num?)?.toInt() ?? 0,
        dejaDepose: json['deja_depose'] as bool? ?? false,
        groupeId: json['groupe_id'] as String?,
        participants: <ParticipantBrouillon>[
          for (final Object? ligne
              in json['participants'] as List<Object?>? ?? const <Object?>[])
            ParticipantBrouillon.depuisJson(ligne! as Map<String, dynamic>),
        ],
        evenements: <EvenementSeance>[
          for (final Object? ligne
              in json['evenements'] as List<Object?>? ?? const <Object?>[])
            EvenementSeance.depuisJson(ligne! as Map<String, dynamic>),
        ],
      );

  /// La seance concernee.
  final String seanceId;

  /// Debut de la seance.
  final DateTime debut;

  /// Fin de la seance.
  final DateTime fin;

  /// L'etat de la seance.
  final StatutSeance? statut;

  /// La duree reelle, calculee par la base.
  final int dureeMinutes;

  /// Les minutes d'interruption consignees.
  final int minutesInterruption;

  /// Vrai quand un cahier existe deja pour cette seance.
  final bool dejaDepose;

  /// Le groupe, s'il y en a un.
  final String? groupeId;

  /// Les eleves, prets a confirmer.
  final List<ParticipantBrouillon> participants;

  /// Les evenements consignes par le serveur.
  final List<EvenementSeance> evenements;

  /// Les seuls eleves que l'enseignant doit regarder.
  List<ParticipantBrouillon> get exceptions => participants
      .where((ParticipantBrouillon p) => p.estUneException)
      .toList(growable: false);

  /// Vrai quand rien ne demande l'attention de l'enseignant : il valide d'un
  /// geste.
  bool get toutEstNominal => exceptions.isEmpty && participants.isNotEmpty;
}

/// Ce que l'enseignant decide pour un eleve, en complement de ce que la base a
/// deduit.
///
/// Volontairement etroit. L'enseignant confirme, signale une exception, note un
/// point phonetique, ajuste un objectif personnel et le travail maison. Il ne
/// peut pas modifier le curriculum institutionnel, changer un cycle fixe, ni
/// valider un gate : aucun champ ne le lui permet.
@immutable
class DecisionEleve {
  /// Cree une decision.
  const DecisionEleve({
    required this.studentId,
    this.confirme = true,
    this.motifException,
    this.pointPhonetique,
    this.objectifPersonnel,
    this.travailMaison,
    this.devoirSuggere = false,
    this.suite = SuiteEleve.continuer,
    this.performance,
    this.faiblesses = const <FaiblesseRecitation>{},
    this.objectifsARenforcer = const <String>[],
    this.pretBilan = false,
    this.souratesValidees = const <int>{},
  });

  /// La decision de depart d'un eleve : la performance et les faiblesses de la
  /// seance precedente, reprises telles quelles (N1, cahier en moins de 45 s).
  /// L'enseignant les confirme en validant, ou les change.
  ///
  /// Aucune source de devoir propose n'existe : `brouillon_cahier()` ne rend
  /// que le devoir de la seance precedente
  /// ([ParticipantBrouillon.devoirPrecedent]), deja rappele en lecture, et le
  /// recopier comme devoir a venir serait inventer une decision pedagogique.
  /// [devoirSuggere] reste donc faux ici.
  factory DecisionEleve.preremplie(ParticipantBrouillon participant) =>
      DecisionEleve(
        studentId: participant.membre.studentId,
        performance: participant.performancePrecedente,
        faiblesses: participant.faiblessesPrecedentes,
      );

  /// L'echelle de performance, choix unique.
  final NiveauPerformance? performance;

  /// Les faiblesses constatees, choix multiple.
  final Set<FaiblesseRecitation> faiblesses;

  /// Les objectifs de l'etape de l'eleve a renforcer, choisis dans la liste de
  /// l'etape (jamais saisis). Le serveur en tire une ligne par objectif
  /// (`cahier_observations`).
  final List<String> objectifsARenforcer;

  /// L'enseignant juge l'eleve pret pour le petit bilan ; le serveur le propose
  /// ensuite (C7), l'administration planifie.
  final bool pretBilan;

  /// SOURATES : les numeros des sourates des bases que l'eleve a recitees de
  /// memoire, sans erreur de mot, a cette seance. Choisies parmi celles que le
  /// serveur propose (jamais saisies) ; le serveur les valide au depot
  /// (`sourates_validees`).
  final Set<int> souratesValidees;

  /// L'eleve concerne.
  final String studentId;

  /// Vrai quand l'enseignant confirme ce que la base a deduit. C'est le defaut.
  final bool confirme;

  /// Le motif, quand l'enseignant signale une exception. Au depot du cahier,
  /// le serveur l'applique a la presence de l'eleve (`corrigee_manuel`,
  /// migration 20261103200000).
  final String? motifException;

  /// Un point de prononciation utile, consigne dans `makharij_findings`.
  final String? pointPhonetique;

  /// L'objectif personnel, dans la marge autorisee par les regles.
  final String? objectifPersonnel;

  /// Le travail maison : saisi par l'enseignant, ou ajuste a partir d'une
  /// suggestion du systeme quand [devoirSuggere] est vrai.
  final String? travailMaison;

  /// Vrai seulement quand [travailMaison] vient d'une suggestion du systeme,
  /// pas encore modifiee par l'enseignant (K-57 : proposer, puis saisir).
  /// La feuille ne dit « Ajustez la suggestion » que dans ce cas. Provenance
  /// d'ecran : elle ne part pas dans le cahier.
  final bool devoirSuggere;

  /// La suite pedagogique choisie pour cet eleve. « Continuer » par defaut.
  final SuiteEleve suite;

  /// Vrai quand l'enseignant suspend le nouveau contenu pour cet eleve.
  bool get nouveauSuspendu => suite == SuiteEleve.suspendreNouveau;

  /// Ce qui part dans `lesson_reports.content`.
  Map<String, dynamic> versJson() => <String, dynamic>{
    'student_id': studentId,
    'confirme': confirme,
    if (motifException != null) 'motif_exception': motifException,
    if (pointPhonetique != null) 'point_phonetique': pointPhonetique,
    if (objectifPersonnel != null) 'objectif_personnel': objectifPersonnel,
    if (travailMaison != null) 'travail_maison': travailMaison,
    if (suite != SuiteEleve.continuer) 'suite': suite.name,
    if (nouveauSuspendu) 'nouveau_suspendu': true,
    if (performance case final NiveauPerformance p) 'performance': p.name,
    if (faiblesses.isNotEmpty)
      'faiblesses': <String>[
        for (final FaiblesseRecitation f in FaiblesseRecitation.values)
          if (faiblesses.contains(f)) f.name,
      ],
    if (objectifsARenforcer.isNotEmpty)
      'objectifs_a_renforcer': objectifsARenforcer,
    if (pretBilan) 'pret_bilan': true,
    if (souratesValidees.isNotEmpty)
      'sourates_validees': souratesValidees.toList()..sort(),
  };
}

/// L'echelle de performance du cahier, choix unique.
enum NiveauPerformance {
  /// A revoir.
  aRevoir,

  /// En progres.
  enProgres,

  /// Acquis.
  acquis,

  /// Maitrise.
  maitrise;

  /// Lit un nom serialise ; nul s'il est absent ou inconnu.
  static NiveauPerformance? depuisNom(String? nom) {
    for (final NiveauPerformance n in values) {
      if (n.name == nom) return n;
    }
    return null;
  }
}

/// Les faiblesses du cahier, choix multiple.
enum FaiblesseRecitation {
  /// Makharij.
  makharij,

  /// Madd.
  madd,

  /// Ghunna.
  ghunna,

  /// Waqf.
  waqf,

  /// Fluidite.
  fluidite,

  /// Memorisation.
  memorisation;

  /// Lit une liste de noms serialises ; les noms inconnus sont ignores.
  static Set<FaiblesseRecitation> depuisNoms(List<Object?>? noms) =>
      <FaiblesseRecitation>{
        for (final FaiblesseRecitation f in values)
          if (noms?.contains(f.name) ?? false) f,
      };
}

/// Les actions pedagogiques du cahier pour un eleve : « Continuer », «
/// Renforcer », « Suspendre le nouveau ».
enum SuiteEleve {
  /// L'etat par defaut, fourni par le curriculum.
  continuer,

  /// L'eleve revoit ce qui est en cours avant d'avancer.
  renforcer,

  /// La revision continue, rien de nouveau n'est ajoute.
  suspendreNouveau,
}

/// Le cahier tel qu'il part au serveur.
///
/// La cle d'idempotence n'est **pas** portee ici : elle est generee par
/// `FileRapports.enregistrer` au moment de la redaction, et jamais regeneree au
/// rejeu. C'est elle qui permet a la contrainte d'unicite C9 de refuser un
/// doublon en base.
@immutable
class CahierARendre {
  /// Cree un cahier.
  const CahierARendre({
    required this.seanceId,
    required this.decisions,
    this.noteGroupe,
    this.positionReprise,
    this.pageReprise,
  });

  /// La seance concernee.
  final String seanceId;

  /// Une decision par eleve.
  final List<DecisionEleve> decisions;

  /// Une note qui vaut pour le groupe entier. Facultative : le protocole
  /// interdit tout rapport narratif obligatoire.
  final String? noteGroupe;

  /// Ou la Classe s'est arretee : la position de reprise d'un remplacant,
  /// obligatoire a la validation (K-45, point 2).
  final String? positionReprise;

  /// La page du Mushaf ou la Classe s'est arretee, confirmee par l'enseignant ;
  /// `null` quand il a corrige par sourate et verset.
  final int? pageReprise;

  /// Le contenu serialise, tel qu'il sera ecrit dans `lesson_reports.content`.
  Map<String, dynamic> versJson() => <String, dynamic>{
    'version': 1,
    'session_id': seanceId,
    if (noteGroupe != null && noteGroupe!.trim().isNotEmpty)
      'note_groupe': noteGroupe!.trim(),
    if (positionReprise != null && positionReprise!.trim().isNotEmpty)
      'position_reprise': positionReprise!.trim(),
    'page_reprise': ?pageReprise,
    'eleves': <Map<String, dynamic>>[
      for (final DecisionEleve d in decisions) d.versJson(),
    ],
  };
}
