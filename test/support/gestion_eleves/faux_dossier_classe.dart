// Les faux serveurs du dossier d'une classe (`dossier_classe`,
// `eleves_conseilles_classe`) et des sept gestes de classe (CL-S3), pour les
// tests de la page du dossier et des pages de geste. Donnees de test
// seulement : aucun nom reel.

import 'dart:async';

import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show GroupeAdmin;
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_gestes_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

import 'faux_classes.dart' show ligneDeGroupe;

/// Un eleve du dossier, pour les tests.
EleveDossierClasse eleveDossier(
  String id,
  String prenom,
  String nom, {
  String type = 'enfant',
  List<String> presences = const <String>['presente', 'presente', 'absente'],
  String? etape = 'Étape 1',
  String? famille = 'Famille Test',
}) => EleveDossierClasse(
  id: id,
  prenom: prenom,
  nom: nom,
  matricule: 'RA-26-$id',
  type: type,
  photo: true,
  phase: 'en_classe',
  presences: presences,
  etape: etape,
  famille: famille == null
      ? null
      : FamilleEleveClasse(id: 'f-$id', nom: famille, membres: 2),
);

/// Un dossier de test autour d'une [classe] (droits complets par defaut).
DossierClasse dossierDeTest(
  LigneClasse classe, {
  List<EleveDossierClasse> eleves = const <EleveDossierClasse>[],
  EnseignantDossierClasse? enseignant,
  List<SeanceDossierClasse> aReprogrammer = const <SeanceDossierClasse>[],
  List<SeanceDossierClasse> aVenir = const <SeanceDossierClasse>[],
  List<SeanceDossierClasse> passees = const <SeanceDossierClasse>[],
  List<LigneJournalClasse> journal = const <LigneJournalClasse>[],
  DroitsDossierClasse droits = const DroitsDossierClasse(
    placer: true,
    transferer: true,
    gerer: true,
    voirEleves: true,
  ),
  int horaireNeConvientPas = 0,
}) => DossierClasse(
  classe: classe,
  eleves: eleves,
  enseignant:
      enseignant ??
      (classe.enseignant == null
          ? null
          : EnseignantDossierClasse(
              id: classe.enseignant!.id,
              prenom: classe.enseignant!.prenom,
              nom: classe.enseignant!.nom,
              classes: 1,
              classesMax: 6,
            )),
  aReprogrammer: aReprogrammer,
  aVenir: aVenir,
  passees: passees,
  journal: journal,
  droits: droits,
  horaireNeConvientPas: horaireNeConvientPas,
  reglages: ReglagesClasse(
    capacite: classe.capacite,
    nom: classe.libelle,
    genre: classe.genre,
    mixte: classe.mixte,
    langue: classe.langue?.code,
  ),
);

/// Un eleve sans classe, conseille pour une classe.
EleveConseilleClasse conseilleDeTest(
  String id,
  String prenom,
  String nom, {
  BandeConseil bande = BandeConseil.conseille,
  bool possible = true,
  List<RaisonConseil> raisons = const <RaisonConseil>[
    RaisonConseil(code: 'meme_langue', sens: 'plus'),
  ],
  List<String> prerequis = const <String>[],
}) => EleveConseilleClasse(
  id: id,
  prenom: prenom,
  nom: nom,
  type: 'enfant',
  tranche: '10-13',
  bande: bande,
  placementPossible: possible,
  raisons: raisons,
  prerequis: prerequis,
);

/// Le faux de la lecture du dossier.
class FauxDossierClasse implements PortDossierClasse {
  /// Cree le faux.
  FauxDossierClasse({
    Map<String, DossierClasse> dossiers = const <String, DossierClasse>{},
    this.conseilles = const <EleveConseilleClasse>[],
  }) : dossiers = <String, DossierClasse>{...dossiers};

  /// Les dossiers de classes tenues par l'ancien service des groupes : meme
  /// classe, meme effectif, vue par le dossier (tests de la liste et du
  /// dossier ensemble).
  factory FauxDossierClasse.depuisGroupes(
    List<GroupeAdmin> groupes, {
    List<EleveDossierClasse> eleves = const <EleveDossierClasse>[],
  }) => FauxDossierClasse(
    dossiers: <String, DossierClasse>{
      for (final GroupeAdmin g in groupes)
        g.id: dossierDeTest(ligneDeGroupe(g), eleves: eleves),
    },
  );

  /// Les dossiers, par identifiant de classe.
  final Map<String, DossierClasse> dossiers;

  /// Les eleves conseilles, quelle que soit la classe.
  List<EleveConseilleClasse> conseilles;

  /// Une erreur a lever a la lecture du dossier.
  Exception? erreur;

  /// Une erreur a lever a la lecture des eleves conseilles.
  Exception? erreurConseilles;

  /// Tant qu'il n'est pas complete, la lecture du dossier attend.
  Completer<void>? attente;

  /// Les lectures du dossier recues.
  final List<String> lectures = <String>[];

  @override
  Future<DossierClasse?> lire(String classe) async {
    lectures.add(classe);
    await attente?.future;
    if (erreur != null) throw erreur!;
    return dossiers[classe];
  }

  @override
  Future<PageElevesConseilles> elevesConseilles(
    String classe, {
    String? curseur,
    int taille = 20,
  }) async {
    if (erreurConseilles != null) throw erreurConseilles!;
    return PageElevesConseilles(lignes: conseilles);
  }
}

/// Un geste de classe recu.
typedef GesteRecu = ({String geste, Map<String, Object?> params});

/// Le faux des sept gestes de classe : il note chaque appel, et repond.
class FauxGestesClasse implements PortGestesClasse {
  /// Les gestes recus, dans l'ordre.
  final List<GesteRecu> gestes = <GesteRecu>[];

  /// Un refus metier a lever (le serveur dit non).
  GesteRefuse? refus;

  /// Une erreur reseau a lever (rien n'est confirme).
  Exception? erreur;

  /// Tant qu'il n'est pas complete, le geste attend (l'animation d'attente).
  Completer<void>? attente;

  /// Appele a chaque geste abouti (un test fait suivre l'effet au faux de la
  /// liste).
  void Function(String geste, Map<String, Object?> params)? surGeste;

  /// La reponse d'un geste abouti.
  ReponseGeste reponse = const ReponseGeste(
    ok: true,
    code: 'fait',
    donnees: <String, Object?>{
      'classe': <String, Object?>{'id': 'neuve', 'libelle': 'As-Sirat'},
    },
  );

  Future<ReponseGeste> _faire(String geste, Map<String, Object?> params) async {
    gestes.add((geste: geste, params: params));
    await attente?.future;
    if (erreur != null) throw erreur!;
    if (refus != null) throw refus!;
    surGeste?.call(geste, params);
    return reponse;
  }

  @override
  Future<ReponseGeste> creer(
    String origine,
    Map<String, Object?> donnees, {
    required String motif,
    required String cle,
  }) => _faire('creer', <String, Object?>{
    'origine': origine,
    'donnees': donnees,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> changerEnseignant(
    String classe,
    String enseignant, {
    required String motif,
    required String cle,
  }) => _faire('changerEnseignant', <String, Object?>{
    'classe': classe,
    'enseignant': enseignant,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> regler(
    String classe,
    Map<String, Object?> changements, {
    required String motif,
    required String cle,
  }) => _faire('regler', <String, Object?>{
    'classe': classe,
    'changements': changements,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> modifierCreneaux(
    String classe,
    List<Map<String, Object?>> operations, {
    required String motif,
    required String cle,
  }) => _faire('modifierCreneaux', <String, Object?>{
    'classe': classe,
    'operations': operations,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> fermer(
    String classe,
    NatureFermeture nature, {
    required String motif,
    required String cle,
  }) => _faire('fermer', <String, Object?>{
    'classe': classe,
    'nature': nature.code,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> fixerDate(
    String report,
    DateTime debut, {
    String? motif,
    required String cle,
  }) => _faire('fixerDate', <String, Object?>{
    'report': report,
    'debut': debut,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> designerRemplacant(
    String seance,
    String remplacant, {
    bool horsGenre = false,
    String? motif,
    required String cle,
  }) => _faire('designerRemplacant', <String, Object?>{
    'seance': seance,
    'remplacant': remplacant,
    'motif': motif,
    'cle': cle,
  });
}
