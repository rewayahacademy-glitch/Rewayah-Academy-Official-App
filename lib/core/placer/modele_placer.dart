/// Ce que le serveur rend pour placer un eleve chez un enseignant : qui
/// attend, qui convient, la journee de l'enseignant, et ce que chacun lit
/// (`20261226402710`). L'appareil ne compare aucune heure et ne decide rien.
library;

import 'package:flutter/foundation.dart';

Map<String, Object?> _objet(Object? v) => v is Map
    ? <String, Object?>{
        for (final MapEntry<Object?, Object?> e in v.entries)
          if (e.key is String) e.key! as String: e.value,
      }
    : const <String, Object?>{};

List<Map<String, Object?>> _liste(Object? v) => <Map<String, Object?>>[
  if (v is List)
    for (final Object? x in v)
      if (x is Map) _objet(x),
];

List<String> _textes(Object? v) => <String>[
  if (v is List) ...v.whereType<String>(),
];

int? _entier(Object? v) => v is num ? v.toInt() : null;

DateTime? _instant(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Une personne montree : un eleve ou un enseignant.
@immutable
class PersonnePlacer {
  const PersonnePlacer({
    required this.id,
    required this.prenom,
    this.nom,
    this.feminin = false,
    this.age,
    this.adulte = false,
    this.niveau,
    this.fuseau,
  });

  factory PersonnePlacer.depuisJson(Object? json) {
    final Map<String, Object?> j = _objet(json);
    return PersonnePlacer(
      id: j['id'] as String? ?? '',
      prenom: j['prenom'] as String? ?? '',
      nom: j['nom'] as String?,
      feminin: j['genre'] == 'female',
      age: _entier(j['age']),
      adulte: j['adulte'] == true,
      niveau: j['niveau'] as String?,
      fuseau: j['fuseau'] as String?,
    );
  }

  /// Vide pour un eleve propose, pas encore celui de l'enseignant qui lit.
  final String id;
  final String prenom;

  /// De quoi garder la meme couleur a son visage, meme sans identifiant.
  String get cleTeinte => id.isEmpty ? prenom : id;

  /// Le nom de famille, rendu a la direction seule.
  final String? nom;
  final bool feminin;
  final int? age;
  final bool adulte;

  /// Le niveau declare (`debut_lettres`...).
  final String? niveau;
  final String? fuseau;

  String get nomComplet => <String>[prenom, ?nom].join(' ').trim();
}

/// Un cours de la semaine : un jour, une heure, une duree en minutes.
@immutable
class HeureCours {
  const HeureCours(this.jour, this.heure, this.minute, this.duree);

  static List<HeureCours> liste(Object? json) => <HeureCours>[
    for (final Map<String, Object?> c in _liste(json))
      HeureCours(
        _entier(c['jour']) ?? 1,
        _entier(c['heure']) ?? 0,
        _entier(c['minute']) ?? 0,
        _entier(c['duree']) ?? 0,
      ),
  ];

  final int jour;
  final int heure;
  final int minute;
  final int duree;

  Map<String, Object?> versJson() => <String, Object?>{
    'jour': jour,
    'heure': heure,
    'minute': minute,
    'duree': duree,
  };
}

/// Ce que l'eleve demande : ses heures chez lui et a l'heure de l'academie.
@immutable
class VoeuPlacer {
  const VoeuPlacer({
    required this.fuseau,
    required this.fuseauAcademie,
    this.code,
    this.demande,
    this.individuel = false,
    this.creneaux = const <HeureCours>[],
    this.academie = const <HeureCours>[],
    this.langue,
    this.seconde = false,
    this.langues = const <String>[],
    this.aDemander = const <String>[],
    this.langueAutre,
    this.base,
  });

  factory VoeuPlacer.depuisJson(Object? json) {
    final Map<String, Object?> j = _objet(json);
    return VoeuPlacer(
      code: j['code'] as String?,
      demande: j['demande'] as String?,
      individuel: j['format'] == 'individuel',
      fuseau: j['fuseau'] as String? ?? 'Europe/Paris',
      fuseauAcademie: j['fuseau_academie'] as String? ?? 'Asia/Riyadh',
      creneaux: HeureCours.liste(j['creneaux']),
      academie: HeureCours.liste(j['academie']),
      langue: j['langue'] as String?,
      seconde: j['seconde'] == true,
      langues: _textes(j['langues']),
      aDemander: _textes(j['a_demander']),
      langueAutre: j['langue_autre'] as String?,
      base: j['base'],
    );
  }

  /// Ce qui manque (`creneau_manquant`, `famille_reflechit`), ou `null`.
  final String? code;
  final String? demande;

  /// La langue du cours propose, et si c'est la deuxieme de l'eleve.
  final String? langue;
  final bool seconde;

  /// Les langues de l'eleve (de tous, pour une classe), dans l'ordre.
  final List<String> langues;

  /// Les eleves dont la deuxieme langue n'est pas connue.
  final List<String> aDemander;

  /// La langue que la famille a ecrite elle-meme, absente de la liste.
  final String? langueAutre;

  /// Les heures de la demande ou de la classe, telles que l'ecran les a lues :
  /// rendues au serveur avec le geste, qui refuse si elles ont change.
  final Object? base;
  final bool individuel;
  final String fuseau;
  final String fuseauAcademie;
  final List<HeureCours> creneaux;
  final List<HeureCours> academie;
}

/// Ce qu'un enseignant est a ces heures.
enum EtatCandidat {
  libre('libre'),
  nonDeclare('non_declare'),
  pris('pris'),
  heuresPleines('heures_pleines'),
  classesPleines('classes_pleines');

  const EtatCandidat(this.code);
  final String code;

  /// Vrai si la direction peut le proposer (le serveur reverifie).
  bool get possible => this == libre || this == nonDeclare;
}

/// Un enseignant qui pourrait convenir, avec sa verite a ces heures.
@immutable
class CandidatPlacer {
  const CandidatPlacer({
    required this.personne,
    required this.etat,
    this.classes = 0,
    this.minutes = 0,
    this.attente,
    this.longue = false,
    this.avant,
    this.apres,
    this.finitA,
    this.commenceA,
    this.refus,
    this.motRefus,
    this.autreHeure = const <HeureCours>[],
    this.autreHeureAcademie = const <HeureCours>[],
    this.langue,
    this.seconde = false,
  });

  factory CandidatPlacer.depuisJson(Object? json) {
    final Map<String, Object?> j = _objet(json);
    final Map<String, Object?> autre = _objet(j['autre_heure']);
    final Map<String, Object?> refus = _objet(j['refus']);
    return CandidatPlacer(
      personne: PersonnePlacer.depuisJson(j),
      etat: EtatCandidat.values.firstWhere(
        (EtatCandidat e) => e.code == j['etat'],
        // Un etat inconnu ne se propose pas.
        orElse: () => EtatCandidat.pris,
      ),
      classes: _entier(j['classes']) ?? 0,
      minutes: _entier(j['minutes']) ?? 0,
      attente: _entier(j['attente']),
      longue: j['longue'] == true,
      avant: _entier(j['avant']),
      apres: _entier(j['apres']),
      finitA: _entier(j['finit_a']),
      commenceA: _entier(j['commence_a']),
      refus: refus['raison'] as String?,
      motRefus: refus['mot'] as String?,
      autreHeure: HeureCours.liste(autre['creneaux']),
      autreHeureAcademie: HeureCours.liste(autre['academie']),
      langue: j['langue'] as String?,
      seconde: j['seconde'] == true,
    );
  }

  final PersonnePlacer personne;
  final EtatCandidat etat;
  final int classes;

  /// La langue qu'il partage avec l'eleve ; vrai si c'est sa deuxieme.
  final String? langue;
  final bool seconde;

  /// Les minutes de cours qu'il donne deja par semaine.
  final int minutes;

  /// La plus longue attente, en minutes, entre ce cours et son voisin ;
  /// `null` sans cours voisin.
  final int? attente;

  /// Vrai si cette attente est longue (reglage de la direction).
  final bool longue;
  final int? avant;
  final int? apres;

  /// Les heures voisines, en minutes depuis minuit, a l'heure de l'academie.
  final int? finitA;
  final int? commenceA;

  /// La raison de son refus a ces memes heures, et son mot.
  final String? refus;
  final String? motRefus;
  final List<HeureCours> autreHeure;
  final List<HeureCours> autreHeureAcademie;
}

/// Une proposition qui attend la reponse de l'enseignant.
@immutable
class PropositionPlacer {
  const PropositionPlacer({
    required this.id,
    required this.enseignant,
    required this.voeu,
    this.perimee = false,
  });

  static PropositionPlacer? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Map<String, Object?> j = _objet(json);
    return PropositionPlacer(
      id: j['id'] as String? ?? '',
      enseignant: PersonnePlacer.depuisJson(j['enseignant']),
      voeu: VoeuPlacer.depuisJson(j['voeu']),
      perimee: j['perimee'] == true,
    );
  }

  final String id;
  final PersonnePlacer enseignant;
  final VoeuPlacer voeu;

  /// Vrai si la famille a change sa demande depuis.
  final bool perimee;
}

/// Une classe qui attend son enseignant, et ses eleves.
@immutable
class ClasseEnAttente {
  const ClasseEnAttente({
    required this.id,
    required this.libelle,
    this.eleves = const <PersonnePlacer>[],
  });

  static ClasseEnAttente? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Map<String, Object?> j = _objet(json);
    return ClasseEnAttente(
      id: j['id'] as String? ?? '',
      libelle: j['libelle'] as String? ?? '',
      eleves: <PersonnePlacer>[
        for (final Map<String, Object?> e in _liste(j['eleves']))
          PersonnePlacer.depuisJson(e),
      ],
    );
  }

  final String id;
  final String libelle;
  final List<PersonnePlacer> eleves;
}

/// Un eleve qui attend, ou une classe qui attend, ouverte par lui.
@immutable
class EleveAPlacer {
  const EleveAPlacer({
    required this.eleve,
    required this.voeu,
    this.proposition,
    this.candidat,
    this.classeProposee,
    this.empechement,
    this.classe,
    this.sansLangue = false,
  });

  factory EleveAPlacer.depuisJson(Object? json) {
    final Map<String, Object?> j = _objet(json);
    return EleveAPlacer(
      eleve: PersonnePlacer.depuisJson(j['eleve']),
      voeu: VoeuPlacer.depuisJson(j['voeu']),
      proposition: PropositionPlacer.depuisJson(j['proposition']),
      candidat: j['enseignant'] is Map
          ? CandidatPlacer.depuisJson(j['enseignant'])
          : null,
      classeProposee: j['classe_proposee'] is Map
          ? ClassePlacer.depuisJson(j['classe_proposee'])
          : null,
      empechement: j['empechement'] as String?,
      classe: ClasseEnAttente.depuisJson(j['classe']),
      sansLangue: j['sans_langue'] == true,
    );
  }

  final PersonnePlacer eleve;
  final VoeuPlacer voeu;
  final PropositionPlacer? proposition;

  /// Vrai si aucun enseignant ne parle l'une de ses langues.
  final bool sansLangue;

  /// L'enseignant qui convient le mieux, ou `null`.
  final CandidatPlacer? candidat;

  /// La classe qui existe et qui lui convient deja : elle passe avant.
  final ClassePlacer? classeProposee;

  /// Ce qui empeche tout placement (`photo_manquante`), ou `null`.
  final String? empechement;

  /// Sa classe, quand elle attend son enseignant ; `null` pour un eleve seul.
  final ClasseEnAttente? classe;
}

/// Une page de ceux qui attendent.
@immutable
class PageAPlacer {
  const PageAPlacer({
    required this.eleves,
    this.total = 0,
    this.suite,
    this.cherche = true,
  });

  factory PageAPlacer.depuisJson(Object? json) {
    final Map<String, Object?> j = _objet(json);
    return PageAPlacer(
      total: _entier(j['total']) ?? 0,
      suite: _entier(j['suite']),
      cherche: j['cherche'] != false,
      eleves: <EleveAPlacer>[
        for (final Map<String, Object?> e in _liste(j['eleves']))
          EleveAPlacer.depuisJson(e),
      ],
    );
  }

  final List<EleveAPlacer> eleves;
  final int total;
  final int? suite;

  /// Faux : la liste est venue seule, les enseignants se cherchent encore.
  final bool cherche;
}

/// Une classe qui existe, ou l'eleve peut entrer.
@immutable
class ClassePlacer {
  const ClassePlacer({
    required this.id,
    required this.libelle,
    required this.places,
    this.enseignant,
    this.academie = const <HeureCours>[],
    this.eleves = const <PersonnePlacer>[],
    this.reserves = const <String>[],
    this.choisie = false,
    this.conseillee = false,
    this.langue,
    this.seconde = false,
    this.horsLangue = false,
  });

  factory ClassePlacer.depuisJson(Object? json) {
    final Map<String, Object?> c = _objet(json);
    final Object? reserves = c['reserves'];
    return ClassePlacer(
      id: c['id'] as String? ?? '',
      libelle: c['libelle'] as String? ?? '',
      places: _entier(c['places']) ?? 0,
      enseignant: c['enseignant'] is Map
          ? PersonnePlacer.depuisJson(c['enseignant'])
          : null,
      academie: HeureCours.liste(c['academie']),
      eleves: <PersonnePlacer>[
        for (final Map<String, Object?> e in _liste(c['eleves']))
          PersonnePlacer.depuisJson(e),
      ],
      reserves: <String>[if (reserves is List) ...reserves.whereType<String>()],
      choisie: c['choisie'] == true,
      conseillee: c['conseillee'] == true,
      langue: c['langue'] as String?,
      seconde: c['seconde'] == true,
      horsLangue: c['hors_langue'] == true,
    );
  }

  final String id;
  final String libelle;
  final int places;
  final PersonnePlacer? enseignant;
  final List<HeureCours> academie;

  /// Ceux qui y sont deja.
  final List<PersonnePlacer> eleves;

  /// Ce qui ne va pas tout a fait (codes du moteur).
  final List<String> reserves;

  /// Vrai si sa famille a choisi cette classe.
  final bool choisie;

  /// Vrai si le moteur la conseille.
  final bool conseillee;

  /// La langue du cours ; vrai si c'est la deuxieme de l'eleve.
  final String? langue;
  final bool seconde;

  /// Vrai si le cours est dans une langue que l'eleve n'a pas.
  final bool horsLangue;
}

/// Un eleve et tous ceux qui pourraient lui enseigner.
@immutable
class ChoixEnseignant {
  const ChoixEnseignant({
    required this.eleve,
    required this.voeu,
    this.code,
    this.proposition,
    this.candidats = const <CandidatPlacer>[],
    this.classes = const <ClassePlacer>[],
    this.total = 0,
    this.empechement,
    this.classe,
  });

  factory ChoixEnseignant.depuisJson(Object? json) {
    final Map<String, Object?> j = _objet(json);
    return ChoixEnseignant(
      code: j['code'] as String?,
      empechement: j['empechement'] as String?,
      classe: ClasseEnAttente.depuisJson(j['classe']),
      eleve: PersonnePlacer.depuisJson(j['eleve']),
      voeu: VoeuPlacer.depuisJson(j['voeu']),
      proposition: PropositionPlacer.depuisJson(j['proposition']),
      total: _entier(j['total']) ?? 0,
      classes: <ClassePlacer>[
        for (final Map<String, Object?> c in _liste(j['classes']))
          ClassePlacer.depuisJson(c),
      ],
      candidats: <CandidatPlacer>[
        for (final Map<String, Object?> e in _liste(j['enseignants']))
          CandidatPlacer.depuisJson(e),
      ],
    );
  }

  /// `introuvable`, `deja_en_classe`, `eleve_non_officiel`, ou ce qui manque.
  final String? code;
  final PersonnePlacer eleve;
  final VoeuPlacer voeu;
  final PropositionPlacer? proposition;
  final List<CandidatPlacer> candidats;

  /// Les classes qui existent et ou il peut entrer.
  final List<ClassePlacer> classes;
  final int total;

  /// Ce qui empeche tout placement (`photo_manquante`), ou `null`.
  final String? empechement;

  /// Sa classe, quand elle attend son enseignant ; `null` pour un eleve seul.
  final ClasseEnAttente? classe;
}

/// Un cours d'une journee, en minutes depuis minuit.
@immutable
class CoursJournee {
  const CoursJournee({
    required this.debut,
    required this.fin,
    required this.eleves,
    this.classe,
    this.nouveau = false,
  });

  final int debut;
  final int fin;
  final List<PersonnePlacer> eleves;
  final String? classe;

  /// Vrai pour l'eleve propose.
  final bool nouveau;
}

/// Une journee de l'enseignant, l'eleve dedans.
@immutable
class JourJournee {
  const JourJournee({
    required this.jour,
    required this.cours,
    required this.attenteLongue,
    this.libreJusqua,
  });

  static List<JourJournee> liste(Object? json) => <JourJournee>[
    for (final Map<String, Object?> j in _liste(json))
      JourJournee(
        jour: _entier(j['jour']) ?? 1,
        attenteLongue: _entier(j['attente_longue']) ?? 0,
        libreJusqua: _entier(j['libre_jusqua']),
        cours: <CoursJournee>[
          for (final Map<String, Object?> c in _liste(j['cours']))
            CoursJournee(
              debut: _entier(c['debut']) ?? 0,
              fin: _entier(c['fin']) ?? 0,
              classe: c['classe'] as String?,
              nouveau: c['nouveau'] == true,
              eleves: <PersonnePlacer>[
                for (final Map<String, Object?> e in _liste(c['eleves']))
                  PersonnePlacer.depuisJson(e),
              ],
            ),
        ],
      ),
  ];

  final int jour;
  final List<CoursJournee> cours;

  /// Au dela de ces minutes, une attente se signale (reglage).
  final int attenteLongue;
  final int? libreJusqua;
}

/// Un eleve propose a l'enseignant connecte.
@immutable
class EleveRecu {
  const EleveRecu({
    required this.id,
    required this.eleve,
    required this.fuseauEleve,
    required this.fuseau,
    required this.chezLui,
    required this.chezVous,
    required this.jours,
    this.eleves = const <PersonnePlacer>[],
    this.langue,
    this.seconde = false,
  });

  factory EleveRecu.depuisJson(Object? json) {
    final Map<String, Object?> j = _objet(json);
    return EleveRecu(
      id: j['id'] as String? ?? '',
      eleve: PersonnePlacer.depuisJson(j['eleve']),
      eleves: <PersonnePlacer>[
        for (final Map<String, Object?> e in _liste(j['eleves']))
          PersonnePlacer.depuisJson(e),
      ],
      fuseauEleve: j['fuseau_eleve'] as String? ?? 'Europe/Paris',
      fuseau: j['fuseau'] as String? ?? 'Asia/Riyadh',
      chezLui: HeureCours.liste(j['chez_lui']),
      chezVous: HeureCours.liste(j['chez_vous']),
      jours: JourJournee.liste(j['jours']),
      langue: j['langue'] as String?,
      seconde: j['seconde'] == true,
    );
  }

  static List<EleveRecu> liste(Object? json) => <EleveRecu>[
    for (final Map<String, Object?> e in _liste(json)) EleveRecu.depuisJson(e),
  ];

  final String id;
  final PersonnePlacer eleve;

  /// Tous les eleves d'une classe qui attend ; vide pour un eleve seul.
  final List<PersonnePlacer> eleves;
  final String fuseauEleve;
  final String fuseau;
  final List<HeureCours> chezLui;
  final List<HeureCours> chezVous;
  final List<JourJournee> jours;

  /// La langue du cours ; vrai si c'est la deuxieme de l'eleve.
  final String? langue;
  final bool seconde;
}

/// L'enseignant d'un eleve, tel que sa famille le lit.
@immutable
class EnseignantDeLEleve {
  const EnseignantDeLEleve({
    required this.classe,
    required this.eleve,
    required this.enseignant,
    required this.fuseau,
    required this.chezVous,
    required this.chezEnseignant,
    this.premier,
    this.dejaCommence = false,
    this.langue,
    this.seconde = false,
  });

  static EnseignantDeLEleve? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Map<String, Object?> j = _objet(json);
    return EnseignantDeLEleve(
      classe: j['classe'] as String? ?? '',
      eleve: j['eleve'] as String? ?? '',
      enseignant: PersonnePlacer.depuisJson(j['enseignant']),
      fuseau: j['fuseau'] as String? ?? 'Europe/Paris',
      premier: _instant(j['premier']),
      dejaCommence: j['deja_commence'] == true,
      chezVous: HeureCours.liste(j['chez_vous']),
      chezEnseignant: HeureCours.liste(j['chez_enseignant']),
      langue: j['langue'] as String?,
      seconde: j['seconde'] == true,
    );
  }

  final String classe;
  final String eleve;
  final PersonnePlacer enseignant;
  final String fuseau;
  final DateTime? premier;
  final bool dejaCommence;
  final List<HeureCours> chezVous;
  final List<HeureCours> chezEnseignant;

  /// La langue du cours ; vrai si c'est la deuxieme de l'eleve.
  final String? langue;
  final bool seconde;
}
