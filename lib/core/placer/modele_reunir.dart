/// Reunir des eleves (`20261226402730`) et ce que l'application a place seule
/// (`20261226402740`). L'appareil ne decide rien : il montre ce que le serveur
/// a trouve et transmet les reponses.
library;

import 'package:flutter/foundation.dart';

import 'modele_placer.dart';

List<Map<Object?, Object?>> _liste(Object? v) => <Map<Object?, Object?>>[
  if (v is List) ...v.whereType<Map<Object?, Object?>>(),
];

DateTime? _instant(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Une petite classe, ou un eleve sans classe, qui pourrait rejoindre les
/// autres.
@immutable
class VenantReunir {
  const VenantReunir({
    required this.personnes,
    required this.academie,
    required this.memesHeures,
    this.classe,
  });

  factory VenantReunir.depuisJson(Map<Object?, Object?> j) {
    final ClassePlacer? classe = j['classe'] is Map
        ? ClassePlacer.depuisJson(j['classe'])
        : null;
    return VenantReunir(
      classe: classe?.id,
      personnes:
          classe?.eleves ??
          <PersonnePlacer>[PersonnePlacer.depuisJson(j['eleve'])],
      academie: classe?.academie ?? HeureCours.liste(j['academie']),
      memesHeures: j['memes_heures'] == true,
    );
  }

  /// La classe qui attend son enseignant ; `null` pour un eleve sans classe.
  final String? classe;
  final List<PersonnePlacer> personnes;
  final List<HeureCours> academie;

  /// Faux : la famille doit d'abord accepter l'autre heure.
  final bool memesHeures;
}

/// Ceux qui pourraient etre ensemble, dans la classe [cible].
@immutable
class ReunionPossible {
  const ReunionPossible({
    required this.cible,
    required this.venants,
    this.langue,
    this.seconde = false,
  });

  factory ReunionPossible.depuisJson(Map<Object?, Object?> j) =>
      ReunionPossible(
        cible: ClassePlacer.depuisJson(j['cible']),
        venants: <VenantReunir>[
          for (final Map<Object?, Object?> v in _liste(j['ensemble']))
            VenantReunir.depuisJson(v),
        ],
        langue: j['langue'] as String?,
        seconde: j['seconde'] == true,
      );

  final ClassePlacer cible;
  final List<VenantReunir> venants;

  /// La langue que tous comprennent ; vrai si c'est la deuxieme de l'un d'eux.
  final String? langue;
  final bool seconde;

  List<PersonnePlacer> get personnes => <PersonnePlacer>[
    ...cible.eleves,
    for (final VenantReunir v in venants) ...v.personnes,
  ];
}

/// Une demande posee aux familles, ou refusee par l'une d'elles.
@immutable
class ReunionDemandee {
  const ReunionDemandee({
    required this.id,
    required this.classe,
    required this.cible,
    this.ontDitOui = const <PersonnePlacer>[],
    this.attendent = const <PersonnePlacer>[],
  });

  factory ReunionDemandee.depuisJson(Map<Object?, Object?> j) {
    List<PersonnePlacer> ceux(bool oui) => <PersonnePlacer>[
      for (final Map<Object?, Object?> a in _liste(j['accords']))
        if ((a['accepte'] == true) == oui)
          PersonnePlacer.depuisJson(a['eleve']),
    ];
    return ReunionDemandee(
      id: j['id'] as String? ?? '',
      classe: ClassePlacer.depuisJson(j['classe']),
      cible: ClassePlacer.depuisJson(j['cible']),
      ontDitOui: ceux(true),
      attendent: ceux(false),
    );
  }

  final String id;
  final ClassePlacer classe;
  final ClassePlacer cible;
  final List<PersonnePlacer> ontDitOui;
  final List<PersonnePlacer> attendent;
}

/// Ce que la direction lit : qui reunir, ce qui attend, ce qui a ete refuse.
@immutable
class Reunions {
  const Reunions({
    this.fuseau = 'Asia/Riyadh',
    this.possibles = const <ReunionPossible>[],
    this.enCours = const <ReunionDemandee>[],
    this.refusees = const <ReunionDemandee>[],
  });

  factory Reunions.depuisJson(Object? json) {
    if (json is! Map) throw const FormatException('reunions illisibles');
    return Reunions(
      fuseau: json['fuseau'] as String? ?? 'Asia/Riyadh',
      possibles: <ReunionPossible>[
        for (final Map<Object?, Object?> j in _liste(json['possibles']))
          ReunionPossible.depuisJson(j),
      ],
      enCours: <ReunionDemandee>[
        for (final Map<Object?, Object?> j in _liste(json['en_cours']))
          ReunionDemandee.depuisJson(j),
      ],
      refusees: <ReunionDemandee>[
        for (final Map<Object?, Object?> j in _liste(json['refusees']))
          ReunionDemandee.depuisJson(j),
      ],
    );
  }

  final String fuseau;
  final List<ReunionPossible> possibles;
  final List<ReunionDemandee> enCours;
  final List<ReunionDemandee> refusees;

  bool get vide => possibles.isEmpty && enCours.isEmpty && refusees.isEmpty;
}

/// L'autre heure qu'on demande a une famille, lue par elle.
@immutable
class AutreHeureDemandee {
  const AutreHeureDemandee({
    required this.id,
    required this.eleve,
    required this.prenom,
    required this.fuseau,
    required this.avant,
    required this.apres,
    this.moi = false,
    this.repondu = false,
    this.enseignant,
    this.langue,
    this.seconde = false,
  });

  factory AutreHeureDemandee.depuisJson(Map<Object?, Object?> j) =>
      AutreHeureDemandee(
        id: j['id'] as String? ?? '',
        eleve: j['eleve'] as String? ?? '',
        prenom: j['prenom'] as String? ?? '',
        moi: j['moi'] == true,
        fuseau: j['fuseau'] as String? ?? 'Europe/Paris',
        repondu: j['repondu'] == true,
        langue: j['langue'] as String?,
        seconde: j['seconde'] == true,
        avant: HeureCours.liste(j['avant']),
        apres: HeureCours.liste(j['apres']),
        enseignant: j['enseignant'] is Map
            ? PersonnePlacer.depuisJson(j['enseignant'])
            : null,
      );

  static List<AutreHeureDemandee> liste(Object? json) => <AutreHeureDemandee>[
    for (final Map<Object?, Object?> j in _liste(json))
      AutreHeureDemandee.depuisJson(j),
  ];

  final String id;
  final String eleve;
  final String prenom;

  /// Vrai quand la personne qui lit est l'eleve, adulte.
  final bool moi;
  final String fuseau;

  /// Vrai : cette famille a dit oui, les autres repondent encore.
  final bool repondu;
  final List<HeureCours> avant;
  final List<HeureCours> apres;
  final PersonnePlacer? enseignant;

  /// La langue du cours ; vrai si c'est la deuxieme de l'eleve.
  final String? langue;
  final bool seconde;
}

/// Un eleve que l'application a place seule.
@immutable
class PlacementAutomatique {
  const PlacementAutomatique({
    required this.eleve,
    required this.le,
    this.enseignant,
  });

  final PersonnePlacer eleve;
  final DateTime? le;
  final PersonnePlacer? enseignant;
}

/// Le placement automatique : s'il est allume, et ce qu'il a fait.
@immutable
class PlacementsAutomatiques {
  const PlacementsAutomatiques({
    this.allume = false,
    this.delaiHeures = 0,
    this.faits = const <PlacementAutomatique>[],
  });

  factory PlacementsAutomatiques.depuisJson(Object? json) {
    if (json is! Map) throw const FormatException('placements illisibles');
    final Object? delai = json['delai_heures'];
    return PlacementsAutomatiques(
      allume: json['allume'] == true,
      delaiHeures: delai is num ? delai.toInt() : 0,
      faits: <PlacementAutomatique>[
        for (final Map<Object?, Object?> j in _liste(json['faits']))
          PlacementAutomatique(
            eleve: PersonnePlacer.depuisJson(j['eleve']),
            le: _instant(j['le']),
            enseignant: j['enseignant'] is Map
                ? PersonnePlacer.depuisJson(j['enseignant'])
                : null,
          ),
      ],
    );
  }

  final bool allume;
  final int delaiHeures;
  final List<PlacementAutomatique> faits;
}
