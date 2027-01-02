// CL-E2 : les modeles de la liste des classes. Le serveur calcule la phase, les
// signaux, les compteurs et les facettes ; ces modeles les lisent, ils ne
// calculent rien.

import 'package:flutter/foundation.dart';

/// Les vues de la liste des classes (`lister_classes.p_vue`).
enum VueClasses {
  /// Phase differente de fermee (par defaut).
  ouvertes('ouvertes'),

  /// Au moins un signal a traiter.
  aSurveiller('a_surveiller'),

  /// Sans enseignant.
  sansEnseignant('sans_enseignant'),

  /// Ouvertes avec des places.
  placesLibres('places_libres'),

  /// Sous le minimum de lancement.
  sousMinimum('sous_minimum'),

  /// Fermees.
  fermees('fermees'),

  /// Toutes.
  toutes('toutes'),

  /// Par horaire et categorie (l'ex-Pilotage).
  parHoraire('par_horaire');

  const VueClasses(this.valeurSql);

  /// La valeur serveur.
  final String valeurSql;

  /// La vue d'une valeur d'adresse ou serveur ; nulle si inconnue.
  static VueClasses? depuisSql(String? valeur) {
    for (final VueClasses v in values) {
      if (v.valeurSql == valeur) return v;
    }
    return null;
  }
}

/// Le tri de la liste des classes.
enum TriClasses {
  /// Nom.
  nom('nom'),

  /// Premier creneau.
  horaire('horaire'),

  /// Les plus anciennes d'abord.
  creation('creation');

  const TriClasses(this.valeurSql);

  /// La valeur serveur.
  final String valeurSql;
}

/// La phase d'une classe (`phase`), une seule valeur calculee par le serveur.
enum PhaseClasse {
  /// Sans enseignant.
  sansEnseignant,

  /// Enseignant affecte, aucune seance tenue.
  pasEncoreCommencee,

  /// La classe vit.
  active,

  /// Une fermeture du calendrier la vise.
  enPause,

  /// Fermee.
  fermee,

  /// Valeur inconnue (un serveur plus recent).
  inconnue;

  /// Lit la valeur serveur.
  static PhaseClasse depuisSql(String? valeur) => switch (valeur) {
    'sans_enseignant' => sansEnseignant,
    'pas_encore_commencee' => pasEncoreCommencee,
    'active' => active,
    'en_pause' => enPause,
    'fermee' => fermee,
    _ => inconnue,
  };
}

/// Les filtres de la liste (`p_filtre`).
@immutable
class FiltreListeClasses {
  /// Cree un filtre.
  const FiltreListeClasses({
    this.type,
    this.genre,
    this.langue,
    this.jour,
    this.heure,
    this.fuseau,
    this.enseignant,
    this.etape,
    this.remplissage,
    this.signal,
  });

  /// `enfant` ou `adulte`.
  final String? type;

  /// `hommes`, `femmes`, `mixte` ou `indetermine`.
  final String? genre;

  /// Code de langue.
  final String? langue;

  /// Jour, de 1 a 7.
  final int? jour;

  /// Heure, de 0 a 23.
  final int? heure;

  /// Fuseau IANA.
  final String? fuseau;

  /// Identifiant de l'enseignant.
  final String? enseignant;

  /// Identifiant de l'etape.
  final String? etape;

  /// `pleine` ou `avec_places`.
  final String? remplissage;

  /// Seulement dans la vue par horaire : `penurie`, `sous_minimum`,
  /// `attente_enseignant`.
  final String? signal;

  /// Aucun filtre actif.
  bool get vide =>
      type == null &&
      genre == null &&
      langue == null &&
      jour == null &&
      heure == null &&
      fuseau == null &&
      enseignant == null &&
      etape == null &&
      remplissage == null &&
      signal == null;

  /// Une copie ; chaque champ se change par une fonction (`() => null`
  /// l'efface).
  FiltreListeClasses avec({
    String? Function()? type,
    String? Function()? genre,
    String? Function()? langue,
    int? Function()? jour,
    int? Function()? heure,
    String? Function()? fuseau,
    String? Function()? enseignant,
    String? Function()? etape,
    String? Function()? remplissage,
    String? Function()? signal,
  }) => FiltreListeClasses(
    type: type != null ? type() : this.type,
    genre: genre != null ? genre() : this.genre,
    langue: langue != null ? langue() : this.langue,
    jour: jour != null ? jour() : this.jour,
    heure: heure != null ? heure() : this.heure,
    fuseau: fuseau != null ? fuseau() : this.fuseau,
    enseignant: enseignant != null ? enseignant() : this.enseignant,
    etape: etape != null ? etape() : this.etape,
    remplissage: remplissage != null ? remplissage() : this.remplissage,
    signal: signal != null ? signal() : this.signal,
  );

  /// Le JSON du parametre `p_filtre` (seules les cles permises).
  Map<String, Object?> versJson() => <String, Object?>{
    if (type != null) 'type': type,
    if (genre != null) 'genre': genre,
    if (langue != null) 'langue': langue,
    if (jour != null) 'jour': jour,
    if (heure != null) 'heure': heure,
    if (fuseau != null) 'fuseau': fuseau,
    if (enseignant != null) 'enseignant': enseignant,
    if (etape != null) 'etape': etape,
    if (remplissage != null) 'remplissage': remplissage,
    if (signal != null) 'signal': signal,
  };

  @override
  bool operator ==(Object other) =>
      other is FiltreListeClasses &&
      other.type == type &&
      other.genre == genre &&
      other.langue == langue &&
      other.jour == jour &&
      other.heure == heure &&
      other.fuseau == fuseau &&
      other.enseignant == enseignant &&
      other.etape == etape &&
      other.remplissage == remplissage &&
      other.signal == signal;

  @override
  int get hashCode => Object.hash(
    type,
    genre,
    langue,
    jour,
    heure,
    fuseau,
    enseignant,
    etape,
    remplissage,
    signal,
  );
}

/// Un creneau d'une classe : jour (1 a 7), heure de la classe, duree.
@immutable
class CreneauLigneClasse {
  /// Cree un creneau.
  const CreneauLigneClasse({
    required this.jour,
    required this.heure,
    required this.duree,
    this.minute = 0,
  });

  /// Lit un creneau.
  factory CreneauLigneClasse.depuisJson(Map<String, dynamic> j) =>
      CreneauLigneClasse(
        jour: (j['jour'] as num?)?.toInt() ?? 1,
        heure: (j['heure'] as num?)?.toInt() ?? 0,
        duree: (j['duree'] as num?)?.toInt() ?? 60,
        minute: (j['minute'] as num?)?.toInt() ?? 0,
      );

  /// Le jour, de 1 (lundi) a 7.
  final int jour;

  /// L'heure dans le fuseau de la classe.
  final int heure;

  final int minute;

  /// La duree, en minutes.
  final int duree;
}

/// L'enseignant attitre d'une ligne.
@immutable
class EnseignantLigneClasse {
  /// Cree un enseignant de ligne.
  const EnseignantLigneClasse({
    required this.id,
    this.prenom,
    this.nom,
    this.titre,
    this.pays,
  });

  /// Lit un enseignant.
  factory EnseignantLigneClasse.depuisJson(Map<String, dynamic> j) =>
      EnseignantLigneClasse(
        id: j['id'] as String? ?? '',
        prenom: j['prenom'] as String?,
        nom: j['nom'] as String?,
        titre: j['titre'] as String?,
        pays: j['pays'] as String?,
      );

  /// L'identifiant.
  final String id;

  /// Le pays de l'enseignant, quand le serveur le rend (ENS-PAYS-1).
  final String? pays;

  /// Le prenom ; nul sous identite masquee.
  final String? prenom;

  /// Le nom.
  final String? nom;

  /// Le titre (« Cheikh », « Ustadha »).
  final String? titre;

  /// Le nom entier, ou vide.
  String get complet =>
      <String>[?prenom, ?nom].where((String s) => s.isNotEmpty).join(' ');
}

/// Une valeur de langue (`code`, `nom`).
@immutable
class LangueClasse {
  /// Cree une langue.
  const LangueClasse({required this.code, required this.nom});

  /// Lit une langue.
  factory LangueClasse.depuisJson(Map<String, dynamic> j) => LangueClasse(
    code: j['code'] as String? ?? '',
    nom: j['nom'] as String? ?? '',
  );

  /// Le code.
  final String code;

  /// Le nom.
  final String nom;
}

/// Un eleve d'une ligne de classe.
typedef EleveLigneClasse = ({String id, String prenom});

/// Le cours qui se tient, ou le suivant.
typedef ProchainCoursClasse = ({String id, DateTime debut, DateTime fin});

/// Une ligne de la liste, la meme dans le dossier et le moteur inverse.
@immutable
class LigneClasse {
  /// Cree une ligne.
  const LigneClasse({
    required this.id,
    required this.libelle,
    required this.phase,
    required this.signaux,
    required this.aSurveiller,
    required this.type,
    required this.genre,
    required this.mixte,
    required this.effectif,
    required this.capacite,
    required this.fuseau,
    required this.creneaux,
    this.numero,
    this.langue,
    this.niveau,
    this.etape,
    this.enseignant,
    this.mesures = const <String, int?>{},
    this.creeLe,
    this.finLe,
    this.motifFin,
    this.eleves = const <EleveLigneClasse>[],
    this.prochainCours,
  });

  /// Lit une ligne.
  factory LigneClasse.depuisJson(Map<String, dynamic> j) {
    final Object? etape = j['etape'];
    final Object? langue = j['langue'];
    final Object? ens = j['enseignant'];
    final Object? mesures = j['mesures'];
    return LigneClasse(
      id: j['id'] as String? ?? '',
      libelle: j['libelle'] as String? ?? '',
      numero: (j['numero'] as num?)?.toInt(),
      phase: PhaseClasse.depuisSql(j['phase'] as String?),
      signaux: <String>[
        for (final Object? s in (j['signaux'] as List?) ?? const <Object?>[])
          if (s is String) s,
      ],
      aSurveiller: j['aSurveiller'] == true,
      type: j['type'] as String? ?? 'enfant',
      genre: j['genre'] as String? ?? 'indetermine',
      mixte: j['mixte'] == true,
      langue: langue is Map
          ? LangueClasse.depuisJson(langue.cast<String, dynamic>())
          : null,
      niveau: j['niveau'] as String?,
      etape: etape is Map ? (etape['nom'] as String?) : null,
      effectif: (j['effectif'] as num?)?.toInt() ?? 0,
      capacite: (j['capacite'] as num?)?.toInt() ?? 0,
      fuseau: j['fuseau'] as String? ?? 'Europe/Paris',
      creneaux: <CreneauLigneClasse>[
        for (final Object? c in (j['creneaux'] as List?) ?? const <Object?>[])
          if (c is Map)
            CreneauLigneClasse.depuisJson(c.cast<String, dynamic>()),
      ],
      enseignant: ens is Map
          ? EnseignantLigneClasse.depuisJson(ens.cast<String, dynamic>())
          : null,
      mesures: mesures is Map
          ? <String, int?>{
              for (final MapEntry<dynamic, dynamic> e in mesures.entries)
                if (e.key is String)
                  e.key as String: (e.value as num?)?.toInt(),
            }
          : const <String, int?>{},
      creeLe: j['creeLe'] as String?,
      finLe: j['finLe'] as String?,
      motifFin: j['motifFin'] as String?,
      eleves: <EleveLigneClasse>[
        for (final Object? e in (j['eleves'] as List?) ?? const <Object?>[])
          if (e is Map)
            (id: '${e['id']}', prenom: e['prenom'] as String? ?? ''),
      ],
      prochainCours: _prochainCours(j['prochainCours']),
    );
  }

  static ProchainCoursClasse? _prochainCours(Object? v) {
    if (v is! Map) return null;
    final DateTime? debut = DateTime.tryParse('${v['debut']}')?.toUtc();
    final DateTime? fin = DateTime.tryParse('${v['fin']}')?.toUtc();
    return debut == null || fin == null
        ? null
        : (id: '${v['id']}', debut: debut, fin: fin);
  }

  /// Les eleves, six au plus ; [effectif] dit combien ils sont en tout.
  final List<EleveLigneClasse> eleves;

  /// Le cours qui se tient, sinon le suivant.
  final ProchainCoursClasse? prochainCours;

  /// L'identifiant de la classe.
  final String id;

  /// Le nom.
  final String libelle;

  /// Le numero dans la famille de classes.
  final int? numero;

  /// La phase.
  final PhaseClasse phase;

  /// Les codes de signaux (`sous_minimum`, `vide`...).
  final List<String> signaux;

  /// Au moins un signal a traiter.
  final bool aSurveiller;

  /// `enfant` ou `adulte`.
  final String type;

  /// `hommes`, `femmes`, `indetermine` ou `mixte`.
  final String genre;

  /// Classe mixte.
  final bool mixte;

  /// La langue de cours, ou nulle.
  final LangueClasse? langue;

  /// Le niveau.
  final String? niveau;

  /// Le nom de l'etape, ou nul.
  final String? etape;

  /// Les eleves actifs.
  final int effectif;

  /// La capacite.
  final int capacite;

  /// Le fuseau IANA de la classe.
  final String fuseau;

  /// Les creneaux, dans l'ordre du serveur.
  final List<CreneauLigneClasse> creneaux;

  /// L'enseignant attitre, ou nul.
  final EnseignantLigneClasse? enseignant;

  /// Les mesures (`seancesAReprogrammer`, `horaireNeConvientPas`...).
  final Map<String, int?> mesures;

  /// La date de creation.
  final String? creeLe;

  /// La date de fermeture.
  final String? finLe;

  /// Le motif de fermeture.
  final String? motifFin;

  /// Vrai pour une classe fermee.
  bool get fermee => phase == PhaseClasse.fermee;

  /// Un nombre de [mesures], 0 s'il manque.
  int mesure(String cle) => mesures[cle] ?? 0;
}

/// Une langue de la facette.
typedef FacetteLangue = ({String code, String nom});

/// Un enseignant de la facette.
typedef FacetteEnseignant = ({String id, String libelle});

/// Les valeurs des menus du panneau de filtres (toutes les classes).
@immutable
class FacettesClasses {
  /// Cree des facettes.
  const FacettesClasses({
    this.jours = const <int>[],
    this.heures = const <int>[],
    this.fuseaux = const <String>[],
    this.genres = const <String>[],
    this.langues = const <FacetteLangue>[],
    this.enseignants = const <FacetteEnseignant>[],
  });

  /// Lit les facettes.
  factory FacettesClasses.depuisJson(Object? json) {
    if (json is! Map) return const FacettesClasses();
    List<T> liste<T>(String cle, T? Function(Object?) f) => <T>[
      for (final Object? e in (json[cle] as List?) ?? const <Object?>[]) ?f(e),
    ];
    return FacettesClasses(
      jours: liste<int>('jours', (Object? e) => e is num ? e.toInt() : null),
      heures: liste<int>('heures', (Object? e) => e is num ? e.toInt() : null),
      fuseaux: liste<String>('fuseaux', (Object? e) => e is String ? e : null),
      genres: liste<String>('genres', (Object? e) => e is String ? e : null),
      langues: liste<FacetteLangue>(
        'langues',
        (Object? e) => e is Map
            ? (code: e['code'] as String? ?? '', nom: e['nom'] as String? ?? '')
            : null,
      ),
      enseignants: liste<FacetteEnseignant>(
        'enseignants',
        (Object? e) => e is Map
            ? (
                id: e['id'] as String? ?? '',
                libelle: e['libelle'] as String? ?? '',
              )
            : null,
      ),
    );
  }

  /// Les jours presents.
  final List<int> jours;

  /// Les heures presentes.
  final List<int> heures;

  /// Les fuseaux presents.
  final List<String> fuseaux;

  /// Les genres presents.
  final List<String> genres;

  /// Les langues presentes.
  final List<FacetteLangue> langues;

  /// Les enseignants presents.
  final List<FacetteEnseignant> enseignants;
}

/// Une ligne de la vue par horaire (`par_horaire`).
@immutable
class LigneHoraire {
  /// Cree une ligne.
  const LigneHoraire({
    required this.id,
    required this.jour,
    required this.heure,
    required this.fuseau,
    required this.type,
    required this.classes,
    required this.effectif,
    required this.capacite,
    required this.classesSousMinimum,
    required this.classesSansEnseignant,
    required this.demandesEnAttente,
    required this.penurie,
    required this.parGenre,
    this.minute = 0,
  });

  /// Lit une ligne.
  factory LigneHoraire.depuisJson(Map<String, dynamic> j) => LigneHoraire(
    id: j['id'] as String? ?? '',
    jour: (j['jour'] as num?)?.toInt() ?? 1,
    heure: (j['heure'] as num?)?.toInt() ?? 0,
    minute: (j['minute'] as num?)?.toInt() ?? 0,
    fuseau: j['fuseau'] as String? ?? 'Europe/Paris',
    type: j['type'] as String? ?? 'enfant',
    classes: (j['classes'] as num?)?.toInt() ?? 0,
    effectif: (j['effectif'] as num?)?.toInt() ?? 0,
    capacite: (j['capacite'] as num?)?.toInt() ?? 0,
    classesSousMinimum: (j['classesSousMinimum'] as num?)?.toInt() ?? 0,
    classesSansEnseignant: (j['classesSansEnseignant'] as num?)?.toInt() ?? 0,
    demandesEnAttente: (j['demandesEnAttente'] as num?)?.toInt() ?? 0,
    penurie: j['penurie'] == true,
    parGenre: <GenreHoraire>[
      for (final Object? g in (j['parGenre'] as List?) ?? const <Object?>[])
        if (g is Map)
          (
            genre: g['genre'] as String? ?? 'indetermine',
            libres: (g['libres'] as num?)?.toInt() ?? 0,
            manquants: (g['manquants'] as num?)?.toInt() ?? 0,
          ),
    ],
  );

  /// L'identifiant de ligne (`enfant|1|18|Europe/Paris`).
  final String id;

  /// Le jour.
  final int jour;

  /// L'heure dans le fuseau.
  final int heure;

  /// La minute (0, 15, 30 ou 45) : une ligne par horaire a la minute, 0 pour
  /// une heure pleine.
  final int minute;

  /// Le fuseau.
  final String fuseau;

  /// `enfant` ou `adulte`.
  final String type;

  /// Le nombre de classes.
  final int classes;

  /// Les eleves.
  final int effectif;

  /// La capacite.
  final int capacite;

  /// Les classes sous le minimum.
  final int classesSousMinimum;

  /// Les classes sans enseignant.
  final int classesSansEnseignant;

  /// Les demandes en attente.
  final int demandesEnAttente;

  /// Pas assez d'enseignants.
  final bool penurie;

  /// Les enseignants libres et manquants par genre.
  final List<GenreHoraire> parGenre;

  /// Le nombre d'enseignants libres.
  int get libres =>
      parGenre.fold<int>(0, (int n, GenreHoraire g) => n + g.libres);

  /// Le nombre d'enseignants manquants.
  int get manquants =>
      parGenre.fold<int>(0, (int n, GenreHoraire g) => n + g.manquants);
}

/// Les enseignants libres et manquants d'un genre, a un horaire.
typedef GenreHoraire = ({String genre, int libres, int manquants});

/// Les totaux de la vue par horaire.
@immutable
class ResumeHoraires {
  /// Cree un resume.
  const ResumeHoraires({
    this.classes = 0,
    this.classesSansEnseignant = 0,
    this.classesSousMinimum = 0,
    this.demandesEnAttente = 0,
    this.enseignantsLibres = 0,
    this.enseignantsManquants = 0,
  });

  /// Lit le resume.
  factory ResumeHoraires.depuisJson(Object? json) {
    if (json is! Map) return const ResumeHoraires();
    int n(String c) => (json[c] as num?)?.toInt() ?? 0;
    return ResumeHoraires(
      classes: n('classes'),
      classesSansEnseignant: n('classesSansEnseignant'),
      classesSousMinimum: n('classesSousMinimum'),
      demandesEnAttente: n('demandesEnAttente'),
      enseignantsLibres: n('enseignantsLibres'),
      enseignantsManquants: n('enseignantsManquants'),
    );
  }

  /// Classes.
  final int classes;

  /// Classes sans enseignant.
  final int classesSansEnseignant;

  /// Classes sous le minimum.
  final int classesSousMinimum;

  /// Demandes en attente.
  final int demandesEnAttente;

  /// Enseignants libres.
  final int enseignantsLibres;

  /// Enseignants manquants.
  final int enseignantsManquants;
}

/// Les compteurs des vues (sur la recherche et les filtres).
@immutable
class CompteursVuesClasses {
  /// Cree des compteurs.
  const CompteursVuesClasses({
    this.ouvertes,
    this.sansEnseignant,
    this.placesLibres,
    this.sousMinimum,
    this.aSurveiller,
    this.fermees,
    this.toutes,
  });

  /// Lit les compteurs.
  factory CompteursVuesClasses.depuisJson(Object? json) {
    if (json is! Map) return const CompteursVuesClasses();
    int? n(String c) => (json[c] as num?)?.toInt();
    return CompteursVuesClasses(
      ouvertes: n('ouvertes'),
      sansEnseignant: n('sansEnseignant'),
      placesLibres: n('placesLibres'),
      sousMinimum: n('sousMinimum'),
      aSurveiller: n('aSurveiller'),
      fermees: n('fermees'),
      toutes: n('toutes'),
    );
  }

  /// Ouvertes.
  final int? ouvertes;

  /// Sans enseignant.
  final int? sansEnseignant;

  /// Avec des places.
  final int? placesLibres;

  /// Sous le minimum.
  final int? sousMinimum;

  /// A surveiller.
  final int? aSurveiller;

  /// Fermees.
  final int? fermees;

  /// Toutes.
  final int? toutes;

  /// Le compteur d'une vue ; nul pour la vue par horaire.
  int? pour(VueClasses v) => switch (v) {
    VueClasses.ouvertes => ouvertes,
    VueClasses.aSurveiller => aSurveiller,
    VueClasses.sansEnseignant => sansEnseignant,
    VueClasses.placesLibres => placesLibres,
    VueClasses.sousMinimum => sousMinimum,
    VueClasses.fermees => fermees,
    VueClasses.toutes => toutes,
    VueClasses.parHoraire => null,
  };
}

/// Une page de `lister_classes`, hors vue par horaire.
@immutable
class PageListeClasses {
  /// Cree une page.
  const PageListeClasses({
    required this.lignes,
    required this.total,
    required this.suivant,
    required this.taille,
    this.compteurs = const CompteursVuesClasses(),
    this.facettes = const FacettesClasses(),
  });

  /// Lit la reponse du serveur.
  factory PageListeClasses.depuisJson(Object? json) {
    final Map<String, dynamic> m = ((json as Map?) ?? <String, dynamic>{})
        .cast<String, dynamic>();
    final List<dynamic> l = (m['lignes'] as List?) ?? const <dynamic>[];
    final Object? suivant = m['suivant'];
    return PageListeClasses(
      lignes: <LigneClasse>[
        for (final Object? e in l)
          if (e is Map) LigneClasse.depuisJson(e.cast<String, dynamic>()),
      ],
      total: (m['total'] as num?)?.toInt() ?? l.length,
      suivant: suivant is String && suivant.isNotEmpty ? suivant : null,
      taille: (m['taille'] as num?)?.toInt() ?? 50,
      compteurs: CompteursVuesClasses.depuisJson(m['compteurs']),
      facettes: FacettesClasses.depuisJson(m['facettes']),
    );
  }

  /// Les lignes de la page.
  final List<LigneClasse> lignes;

  /// Le nombre de lignes de la vue, apres recherche et filtres.
  final int total;

  /// Le curseur de la page suivante.
  final String? suivant;

  /// La taille de page.
  final int taille;

  /// Les compteurs des vues.
  final CompteursVuesClasses compteurs;

  /// Les facettes des menus.
  final FacettesClasses facettes;
}

/// Une page de la vue `par_horaire`.
@immutable
class PageHoraires {
  /// Cree une page.
  const PageHoraires({
    required this.lignes,
    required this.total,
    required this.suivant,
    required this.resume,
    this.compteurs = const <String, int>{},
  });

  /// Lit la reponse du serveur.
  factory PageHoraires.depuisJson(Object? json) {
    final Map<String, dynamic> m = ((json as Map?) ?? <String, dynamic>{})
        .cast<String, dynamic>();
    final List<dynamic> l = (m['lignes'] as List?) ?? const <dynamic>[];
    final Object? suivant = m['suivant'];
    final Object? c = m['compteurs'];
    return PageHoraires(
      lignes: <LigneHoraire>[
        for (final Object? e in l)
          if (e is Map) LigneHoraire.depuisJson(e.cast<String, dynamic>()),
      ],
      total: (m['total'] as num?)?.toInt() ?? l.length,
      suivant: suivant is String && suivant.isNotEmpty ? suivant : null,
      resume: ResumeHoraires.depuisJson(m['resume']),
      compteurs: c is Map
          ? <String, int>{
              for (final MapEntry<dynamic, dynamic> e in c.entries)
                if (e.key is String && e.value is num)
                  e.key as String: (e.value as num).toInt(),
            }
          : const <String, int>{},
    );
  }

  /// Les horaires.
  final List<LigneHoraire> lignes;

  /// Le nombre d'horaires.
  final int total;

  /// Le curseur de la page suivante.
  final String? suivant;

  /// Les totaux.
  final ResumeHoraires resume;

  /// Les compteurs (`penurie`, `sousMinimum`, `sansEnseignant`).
  final Map<String, int> compteurs;
}
