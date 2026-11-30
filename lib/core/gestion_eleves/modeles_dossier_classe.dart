// GESTION-CLASSES, CL-E3 : ce que `dossier_classe` rend (contrat CL-S2, une
// lecture, neuf sections) et ce que `eleves_conseilles_classe` rend (le moteur
// inverse). L'ecran lit ces modeles ; il ne calcule ni phase, ni signal, ni
// droit.

import 'package:flutter/foundation.dart';

import 'modeles_classes.dart';
import 'port_conseils.dart' show BandeConseil, RaisonConseil;

Map<String, dynamic> _objet(Object? v) => v is Map
    ? <String, dynamic>{
        for (final MapEntry<dynamic, dynamic> e in v.entries)
          e.key.toString(): e.value,
      }
    : const <String, dynamic>{};

List<Map<String, dynamic>> _liste(Object? v) => <Map<String, dynamic>>[
  if (v is List)
    for (final Object? x in v)
      if (x is Map) _objet(x),
];

int _entier(Object? v) => (v as num?)?.toInt() ?? 0;

/// La marque de famille d'un eleve (« Famille X · 3 »).
@immutable
class FamilleEleveClasse {
  /// Cree la marque.
  const FamilleEleveClasse({required this.id, this.nom, this.membres = 1});

  /// Lit la marque.
  factory FamilleEleveClasse.depuisJson(Map<String, dynamic> j) =>
      FamilleEleveClasse(
        id: j['id'] as String? ?? '',
        nom: j['nom'] as String?,
        membres: _entier(j['membres']),
      );

  /// L'identifiant du foyer.
  final String id;

  /// Le nom ; nul sans `eleves.voir`.
  final String? nom;

  /// Le nombre de membres.
  final int membres;
}

/// Un eleve de la classe, avec ses presences.
@immutable
class EleveDossierClasse {
  /// Cree un eleve.
  const EleveDossierClasse({
    required this.id,
    required this.type,
    this.prenom,
    this.nom,
    this.matricule,
    this.photo = false,
    this.phase,
    this.signaux = const <String>[],
    this.entreLe,
    this.famille,
    this.etape,
    this.etapeLe,
    this.presences = const <String>[],
  });

  /// Lit un eleve.
  factory EleveDossierClasse.depuisJson(Map<String, dynamic> j) {
    final Map<String, dynamic> etape = _objet(j['etape']);
    final Map<String, dynamic> fam = _objet(j['famille']);
    return EleveDossierClasse(
      id: j['id'] as String? ?? '',
      prenom: j['prenom'] as String?,
      nom: j['nom'] as String?,
      matricule: j['matricule'] as String?,
      photo: j['photo'] == true,
      type: j['type'] as String? ?? 'enfant',
      phase: j['phase'] as String?,
      signaux: <String>[
        for (final Object? s in (j['signaux'] as List?) ?? const <Object?>[])
          if (s is String) s,
      ],
      entreLe: j['entreLe'] as String?,
      famille: fam.isEmpty ? null : FamilleEleveClasse.depuisJson(fam),
      etape: etape['nom'] as String?,
      etapeLe: etape['entreLe'] as String?,
      presences: <String>[
        for (final Map<String, dynamic> p in _liste(j['presences']))
          p['etat'] as String? ?? 'absente',
      ],
    );
  }

  /// L'identifiant du profil d'eleve.
  final String id;

  /// Le prenom ; nul sans `eleves.voir`.
  final String? prenom;

  /// Le nom ; nul sans `eleves.voir`.
  final String? nom;

  /// Le matricule.
  final String? matricule;

  /// Une photo existe.
  final bool photo;

  /// `enfant` ou `adulte`.
  final String type;

  /// La phase de l'eleve.
  final String? phase;

  /// Les signaux de l'eleve.
  final List<String> signaux;

  /// Date d'entree dans la classe.
  final String? entreLe;

  /// La marque de famille.
  final FamilleEleveClasse? famille;

  /// Le nom de l'etape.
  final String? etape;

  /// Date d'entree dans l'etape.
  final String? etapeLe;

  /// Les presences des dernieres seances tenues, de la plus recente a la plus
  /// ancienne : `presente`, `absente` ou la decision de la direction.
  final List<String> presences;

  /// Le nom entier, ou vide.
  String get complet =>
      <String>[?prenom, ?nom].where((String s) => s.isNotEmpty).join(' ');
}

/// Un remplacement recent de l'enseignant.
@immutable
class RemplacementDossier {
  /// Cree le remplacement.
  const RemplacementDossier({
    required this.evenement,
    this.seance,
    this.le,
    this.remplacant,
  });

  /// `absence_declaree` ou `remplacement_pris`.
  final String evenement;

  /// La seance.
  final String? seance;

  /// La date.
  final String? le;

  /// « Prenom N. », ou nul.
  final String? remplacant;
}

/// L'enseignant attitre, vu depuis le dossier.
@immutable
class EnseignantDossierClasse {
  /// Cree l'enseignant.
  const EnseignantDossierClasse({
    required this.id,
    this.prenom,
    this.nom,
    this.titre,
    this.recrute = true,
    this.classes = 0,
    this.classesMax = 0,
    this.prochaineSeance,
    this.remplacements = const <RemplacementDossier>[],
  });

  /// Lit l'enseignant.
  factory EnseignantDossierClasse.depuisJson(Map<String, dynamic> j) =>
      EnseignantDossierClasse(
        id: j['id'] as String? ?? '',
        prenom: j['prenom'] as String?,
        nom: j['nom'] as String?,
        titre: j['titre'] as String?,
        recrute: j['recrute'] != false,
        classes: _entier(j['classes']),
        classesMax: _entier(j['classesMax']),
        prochaineSeance: j['prochaineSeance'] as String?,
        remplacements: <RemplacementDossier>[
          for (final Map<String, dynamic> r in _liste(j['remplacements']))
            RemplacementDossier(
              evenement: r['evenement'] as String? ?? '',
              seance: r['seance'] as String?,
              le: r['le'] as String?,
              remplacant: r['remplacant'] as String?,
            ),
        ],
      );

  /// L'identifiant.
  final String id;

  /// Le prenom.
  final String? prenom;

  /// Le nom.
  final String? nom;

  /// Le titre.
  final String? titre;

  /// Faux quand sa candidature n'est pas confirmee.
  final bool recrute;

  /// Ses classes ouvertes.
  final int classes;

  /// Le maximum de classes.
  final int classesMax;

  /// La prochaine seance (UTC).
  final String? prochaineSeance;

  /// Les remplacements recents.
  final List<RemplacementDossier> remplacements;

  /// Le nom entier, ou vide.
  String get complet =>
      <String>[?prenom, ?nom].where((String s) => s.isNotEmpty).join(' ');
}

/// Une seance du dossier : a reprogrammer, a venir ou passee.
@immutable
class SeanceDossierClasse {
  /// Cree la seance.
  const SeanceDossierClasse({
    required this.id,
    this.debut,
    this.etat,
    this.motif,
    this.presents,
    this.remplace = false,
    this.fermee = false,
    this.depuis,
    this.seance,
  });

  /// Lit une seance de n'importe laquelle des trois listes.
  factory SeanceDossierClasse.depuisJson(Map<String, dynamic> j) =>
      SeanceDossierClasse(
        id: j['id'] as String? ?? '',
        seance: j['seance'] as String?,
        debut: j['debut'] as String?,
        etat: j['etat'] as String?,
        motif: (j['motifAnnulation'] ?? j['motif']) as String?,
        presents: (j['presents'] as num?)?.toInt(),
        remplace: j['remplace'] == true,
        fermee: j['fermee'] == true,
        depuis: j['creeLe'] as String?,
      );

  /// L'identifiant de la seance (ou du report a reprogrammer).
  final String id;

  /// La seance d'origine d'un report.
  final String? seance;

  /// Le debut (UTC).
  final String? debut;

  /// L'etat serveur (`planned`, `ended`, `teacher_absent`...).
  final String? etat;

  /// Le motif (annulation, report).
  final String? motif;

  /// Le nombre de presents d'une seance tenue.
  final int? presents;

  /// Remplacee.
  final bool remplace;

  /// Fermee par le calendrier.
  final bool fermee;

  /// Depuis quand le report attend (UTC).
  final String? depuis;
}

/// Une ligne du journal : un geste ou un mouvement.
@immutable
class LigneJournalClasse {
  /// Cree la ligne.
  const LigneJournalClasse({
    required this.le,
    required this.nature,
    this.par,
    this.motif,
    this.issue,
    this.code,
    this.cible,
    this.nombre,
  });

  /// Date (UTC).
  final String le;

  /// Le geste ou la nature du mouvement.
  final String nature;

  /// L'auteur.
  final String? par;

  /// Le motif.
  final String? motif;

  /// `fait` ou `refuse`.
  final String? issue;

  /// Le code de refus.
  final String? code;

  /// L'eleve ou la cible d'un mouvement.
  final String? cible;

  /// Le nombre d'eleves d'un mouvement.
  final int? nombre;
}

/// Les reglages d'une classe.
@immutable
class ReglagesClasse {
  /// Cree les reglages.
  const ReglagesClasse({
    this.capacite = 0,
    this.nom,
    this.genre,
    this.mixte = false,
    this.langue,
    this.niveau,
    this.etape,
    this.nomBanque,
  });

  /// Lit les reglages.
  factory ReglagesClasse.depuisJson(Map<String, dynamic> j) => ReglagesClasse(
    capacite: _entier(j['capacite']),
    nom: j['nom'] as String?,
    genre: j['genre'] as String?,
    mixte: j['mixte'] == true,
    langue: j['langue'] as String?,
    niveau: j['niveau'] as String?,
    etape: j['etape'] as String?,
    nomBanque: (j['nomBanque'] as num?)?.toInt(),
  );

  /// La capacite.
  final int capacite;

  /// Le nom.
  final String? nom;

  /// Le genre.
  final String? genre;

  /// Mixte.
  final bool mixte;

  /// Le code de langue.
  final String? langue;

  /// Le niveau.
  final String? niveau;

  /// L'identifiant de l'etape.
  final String? etape;

  /// Le rang du nom dans la banque.
  final int? nomBanque;
}

/// Ce que la personne a le droit de faire (le serveur le dit).
@immutable
class DroitsDossierClasse {
  /// Cree les droits.
  const DroitsDossierClasse({
    this.placer = false,
    this.transferer = false,
    this.gerer = false,
    this.voirEleves = false,
  });

  /// Lit les droits.
  factory DroitsDossierClasse.depuisJson(Map<String, dynamic> j) =>
      DroitsDossierClasse(
        placer: j['placer'] == true,
        transferer: j['transferer'] == true,
        gerer: j['gerer'] == true,
        voirEleves: j['voirEleves'] == true,
      );

  /// Placer un eleve.
  final bool placer;

  /// Transferer un eleve.
  final bool transferer;

  /// Gerer la classe (creer, changer l'enseignant, regler, fermer...).
  final bool gerer;

  /// Voir les noms des eleves.
  final bool voirEleves;
}

/// Le dossier d'une classe : une lecture, neuf sections.
@immutable
class DossierClasse {
  /// Cree le dossier.
  const DossierClasse({
    required this.classe,
    this.eleves = const <EleveDossierClasse>[],
    this.enseignant,
    this.aReprogrammer = const <SeanceDossierClasse>[],
    this.aVenir = const <SeanceDossierClasse>[],
    this.passees = const <SeanceDossierClasse>[],
    this.choixFamilles = const <String>[],
    this.horaireNeConvientPas = 0,
    this.reglages = const ReglagesClasse(),
    this.journal = const <LigneJournalClasse>[],
    this.droits = const DroitsDossierClasse(),
  });

  /// Lit le dossier ; `null` quand le serveur ne connait pas la classe.
  static DossierClasse? depuisJson(Object? brut) {
    if (brut is! Map) return null;
    final Map<String, dynamic> j = _objet(brut);
    final Map<String, dynamic> seances = _objet(j['seances']);
    final Map<String, dynamic> demandes = _objet(j['demandes']);
    final Map<String, dynamic> journal = _objet(j['journal']);
    final Map<String, dynamic> ens = _objet(j['enseignant']);
    List<SeanceDossierClasse> sc(String cle) => <SeanceDossierClasse>[
      for (final Map<String, dynamic> s in _liste(seances[cle]))
        SeanceDossierClasse.depuisJson(s),
    ];
    final List<LigneJournalClasse> lignes =
        <LigneJournalClasse>[
          for (final Map<String, dynamic> g in _liste(journal['gestes']))
            LigneJournalClasse(
              le: g['le'] as String? ?? '',
              nature: g['geste'] as String? ?? '',
              par: g['par'] as String?,
              motif: g['motif'] as String?,
              issue: g['issue'] as String?,
              code: g['code'] as String?,
              cible: g['cible'] as String?,
            ),
          for (final Map<String, dynamic> m in _liste(journal['mouvements']))
            LigneJournalClasse(
              le: m['le'] as String? ?? '',
              nature: m['nature'] as String? ?? '',
              par: m['par'] as String?,
              cible: m['cible'] as String?,
              nombre: (m['nombre'] as num?)?.toInt(),
            ),
        ]..sort(
          (LigneJournalClasse a, LigneJournalClasse b) => b.le.compareTo(a.le),
        );
    return DossierClasse(
      classe: LigneClasse.depuisJson(_objet(j['classe'])),
      eleves: <EleveDossierClasse>[
        for (final Map<String, dynamic> e in _liste(j['eleves']))
          EleveDossierClasse.depuisJson(e),
      ],
      enseignant: ens.isEmpty ? null : EnseignantDossierClasse.depuisJson(ens),
      aReprogrammer: sc('aReprogrammer'),
      aVenir: sc('aVenir'),
      passees: sc('passees'),
      choixFamilles: <String>[
        for (final Map<String, dynamic> c in _liste(demandes['choixFamilles']))
          (c['prenom'] as String?) ?? '',
      ],
      horaireNeConvientPas: _entier(demandes['horaireNeConvientPas']),
      reglages: ReglagesClasse.depuisJson(_objet(j['reglages'])),
      journal: lignes,
      droits: DroitsDossierClasse.depuisJson(_objet(j['droits'])),
    );
  }

  /// La ligne de la classe (la meme que celle de la liste).
  final LigneClasse classe;

  /// Les eleves.
  final List<EleveDossierClasse> eleves;

  /// L'enseignant attitre.
  final EnseignantDossierClasse? enseignant;

  /// Les seances non tenues qui attendent une date.
  final List<SeanceDossierClasse> aReprogrammer;

  /// Les seances des quatre prochaines semaines.
  final List<SeanceDossierClasse> aVenir;

  /// Les dernieres seances passees.
  final List<SeanceDossierClasse> passees;

  /// Les prenoms des enfants dont la famille a choisi cette classe.
  final List<String> choixFamilles;

  /// Les familles qui disent que l'horaire ne convient pas.
  final int horaireNeConvientPas;

  /// Les reglages.
  final ReglagesClasse reglages;

  /// Le journal, du plus recent au plus ancien.
  final List<LigneJournalClasse> journal;

  /// Les droits de la personne.
  final DroitsDossierClasse droits;
}

/// Un eleve sans classe, conseille pour une classe (moteur inverse).
@immutable
class EleveConseilleClasse {
  /// Cree la ligne.
  const EleveConseilleClasse({
    required this.id,
    required this.bande,
    required this.placementPossible,
    this.prenom,
    this.nom,
    this.type,
    this.tranche,
    this.langue,
    this.score = 0,
    this.raisons = const <RaisonConseil>[],
    this.prerequis = const <String>[],
    this.photo = false,
  });

  /// Lit une ligne du moteur inverse.
  factory EleveConseilleClasse.depuisJson(Map<String, dynamic> j) {
    final Map<String, dynamic> e = _objet(j['eleve']);
    List<RaisonConseil> lire(Object? brut, String sens) => <RaisonConseil>[
      for (final Map<String, dynamic> r in _liste(brut))
        RaisonConseil(
          code: (r['code'] as String? ?? '').toLowerCase(),
          sens: r['sens'] as String? ?? sens,
          poids: (r['poids'] as num?)?.round() ?? 0,
          params: <String, Object?>{..._objet(r['valeurs'])},
        ),
    ];
    return EleveConseilleClasse(
      id: e['id'] as String? ?? '',
      prenom: e['prenom'] as String?,
      nom: e['nom'] as String?,
      type: e['type'] as String?,
      tranche: e['tranche'] as String?,
      langue: e['langue'] as String?,
      photo: e['photo'] == true,
      bande: BandeConseil.depuis(j['bande']),
      score: (((j['score'] as num?) ?? 0) * 100).round().clamp(0, 100),
      placementPossible: j['placementPossible'] == true,
      raisons: <RaisonConseil>[
        ...lire(j['blocages'], 'bloque'),
        ...lire(j['reserves'], 'moins'),
        ...lire(
          j['raisons'],
          'plus',
        ).where((RaisonConseil r) => r.sens == 'plus' || r.sens == 'moins'),
      ],
      prerequis: <String>[
        for (final Map<String, dynamic> p in _liste(j['prerequis']))
          (p['code'] as String? ?? '').toLowerCase(),
      ],
    );
  }

  /// L'identifiant de l'eleve.
  final String id;

  /// Le prenom ; nul sans `eleves.voir`.
  final String? prenom;

  /// Le nom ; nul sans `eleves.voir`.
  final String? nom;

  /// `enfant` ou `adulte`.
  final String? type;

  /// La tranche d'age.
  final String? tranche;

  /// La langue voulue.
  final String? langue;

  /// Une photo existe.
  final bool photo;

  /// La bande du serveur.
  final BandeConseil bande;

  /// Le score, de 0 a 100.
  final int score;

  /// Le serveur permet le placement maintenant.
  final bool placementPossible;

  /// Blocages, reserves, puis criteres.
  final List<RaisonConseil> raisons;

  /// Ce qui manque avant le placement (`photo_enfant_manquante`).
  final List<String> prerequis;

  /// Le nom entier, ou vide.
  String get complet =>
      <String>[?prenom, ?nom].where((String s) => s.isNotEmpty).join(' ');
}

/// Une page des eleves conseilles pour une classe.
@immutable
class PageElevesConseilles {
  /// Cree la page.
  const PageElevesConseilles({
    this.lignes = const <EleveConseilleClasse>[],
    this.tronque = false,
    this.sansClasse = 0,
    this.suivant,
  });

  /// Lit la page ; une classe inconnue ou fermee rend une page vide.
  factory PageElevesConseilles.depuisJson(Object? brut) {
    if (brut is! Map) return const PageElevesConseilles();
    final Map<String, dynamic> j = _objet(brut);
    final Map<String, dynamic> meta = _objet(j['meta']);
    final Map<String, dynamic> page = _objet(j['page']);
    return PageElevesConseilles(
      lignes: <EleveConseilleClasse>[
        for (final Map<String, dynamic> l in _liste(j['lignes']))
          EleveConseilleClasse.depuisJson(l),
      ],
      tronque: meta['tronque'] == true,
      sansClasse: _entier(meta['sansClasse']),
      suivant: page['curseur_suivant'] as String?,
    );
  }

  /// Les eleves, dans l'ordre du serveur.
  final List<EleveConseilleClasse> lignes;

  /// Des eleves sans classe n'ont pas ete balayes.
  final bool tronque;

  /// Le nombre d'eleves sans classe.
  final int sansClasse;

  /// Le curseur de la page suivante.
  final String? suivant;
}
