// GESTION-CLASSES, CL-E3 : le dossier d'une classe cote direction. Une seule
// lecture (`dossier_classe`, contrat CL-S2) et les gestes du dossier
// (`regler_classe`, `fermer_classe`, `fixer_date_seance`, contrat CL-S3). Le
// changement d'enseignant passe par le port du placement
// (`changer_enseignant_classe`), deja employe par CL-SANS-PROF.
//
// Le serveur decide de tout : capacites, regles, journal, notifications.
// L'adaptateur lit et transmet ; il ne calcule rien, et aucune somme d'argent
// ne passe ici.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'modeles_classes.dart';
import 'reponse_geste.dart';

DateTime? _date(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

List<Map<String, dynamic>> _objets(Object? v) => <Map<String, dynamic>>[
  for (final Object? o in (v is List ? v : const <Object?>[]))
    if (o is Map) o.cast<String, dynamic>(),
];

/// L'enseignant de la classe, tel que le dossier le rend.
@immutable
class EnseignantDossier {
  /// Cree l'enseignant.
  const EnseignantDossier({
    required this.id,
    this.prenom,
    this.nom,
    this.titre,
    this.classes = 0,
    this.classesMax = 0,
    this.prochaineSeance,
  });

  /// Lit l'objet `enseignant` du dossier.
  factory EnseignantDossier.depuisJson(Map<String, dynamic> j) =>
      EnseignantDossier(
        id: j['id'] as String? ?? '',
        prenom: j['prenom'] as String?,
        nom: j['nom'] as String?,
        titre: j['titre'] as String?,
        classes: (j['classes'] as num?)?.toInt() ?? 0,
        classesMax: (j['classesMax'] as num?)?.toInt() ?? 0,
        prochaineSeance: _date(j['prochaineSeance']),
      );

  /// L'identifiant.
  final String id;

  /// Le prenom ; nul quand l'identite est masquee.
  final String? prenom;

  /// Le nom ; nul dans les memes conditions.
  final String? nom;

  /// Le titre declare.
  final String? titre;

  /// Le nombre de classes ouvertes de l'enseignant.
  final int classes;

  /// Le plafond de classes (reglage du serveur).
  final int classesMax;

  /// La prochaine seance de cette classe.
  final DateTime? prochaineSeance;

  /// Le nom affiche, ou nul quand l'identite est masquee.
  String? get libelle {
    final String n = <String?>[
      prenom,
      nom,
    ].whereType<String>().where((String s) => s.trim().isNotEmpty).join(' ');
    return n.isEmpty ? null : n;
  }
}

/// Une seance reportee qui attend sa nouvelle date (`seances_reportees`).
@immutable
class SeanceAReprogrammer {
  /// Cree la ligne.
  const SeanceAReprogrammer({
    required this.id,
    required this.seance,
    this.debut,
    this.fin,
  });

  /// Lit une ligne de `seances.aReprogrammer`.
  factory SeanceAReprogrammer.depuisJson(Map<String, dynamic> j) =>
      SeanceAReprogrammer(
        id: j['id'] as String? ?? '',
        seance: j['seance'] as String? ?? '',
        debut: _date(j['debut']),
        fin: _date(j['fin']),
      );

  /// L'identifiant du report (ce que `fixer_date_seance` attend).
  final String id;

  /// La seance d'origine.
  final String seance;

  /// Le debut prevu de la seance d'origine.
  final DateTime? debut;

  /// Sa fin prevue.
  final DateTime? fin;

  /// La duree de la seance d'origine, une heure a defaut.
  Duration get duree {
    final DateTime? d = debut;
    final DateTime? f = fin;
    if (d == null || f == null || !f.isAfter(d)) {
      return const Duration(hours: 1);
    }
    return f.difference(d);
  }
}

/// Une seance du dossier, a venir ou passee.
@immutable
class SeanceDossier {
  /// Cree la seance.
  const SeanceDossier({
    required this.id,
    required this.etat,
    this.debut,
    this.remplace = false,
    this.fermee = false,
    this.presents,
    this.motifAnnulation,
  });

  /// Lit une ligne de `seances.aVenir` ou `seances.passees`.
  factory SeanceDossier.depuisJson(Map<String, dynamic> j) => SeanceDossier(
    id: j['id'] as String? ?? '',
    etat: j['etat'] as String? ?? '',
    debut: _date(j['debut']),
    remplace: j['remplace'] == true,
    fermee: j['fermee'] == true,
    presents: (j['presents'] as num?)?.toInt(),
    motifAnnulation: j['motifAnnulation'] as String?,
  );

  /// L'identifiant.
  final String id;

  /// L'etat SQL (`planned`, `ended`, `cancelled`...).
  final String etat;

  /// Le debut.
  final DateTime? debut;

  /// Un remplacant a pris la seance.
  final bool remplace;

  /// Un jour de fermeture du calendrier la vise.
  final bool fermee;

  /// Le nombre d'eleves presents (seances passees).
  final int? presents;

  /// Le motif d'annulation, quand elle l'a ete.
  final String? motifAnnulation;

  /// Vrai pour une seance annulee.
  bool get annulee => etat == 'cancelled';
}

/// Une ligne du journal des gestes de la classe.
@immutable
class GesteJournalClasse {
  /// Cree la ligne.
  const GesteJournalClasse({
    required this.id,
    required this.geste,
    required this.issue,
    this.le,
    this.par,
    this.motif,
  });

  /// Lit une ligne de `journal.gestes`.
  factory GesteJournalClasse.depuisJson(Map<String, dynamic> j) =>
      GesteJournalClasse(
        id: '${j['id'] ?? ''}',
        geste: j['geste'] as String? ?? '',
        issue: j['issue'] as String? ?? '',
        le: _date(j['le']),
        par: j['par'] as String?,
        motif: j['motif'] as String?,
      );

  /// L'identifiant.
  final String id;

  /// Le nom technique du geste (`fermer_classe`...).
  final String geste;

  /// `fait` ou `refuse`.
  final String issue;

  /// Le moment.
  final DateTime? le;

  /// Qui (« Prenom N. »), nul quand masque.
  final String? par;

  /// Le motif ecrit.
  final String? motif;
}

/// Les reglages lus de la classe.
@immutable
class ReglagesDossier {
  /// Cree les reglages.
  const ReglagesDossier({
    required this.capacite,
    required this.nom,
    this.langue,
  });

  /// Lit l'objet `reglages`.
  factory ReglagesDossier.depuisJson(Map<String, dynamic> j) => ReglagesDossier(
    capacite: (j['capacite'] as num?)?.toInt() ?? 0,
    nom: j['nom'] as String? ?? '',
    langue: j['langue'] as String?,
  );

  /// La capacite (1 a 6).
  final int capacite;

  /// Le nom.
  final String nom;

  /// Le code de la langue de cours, nul quand elle n'est pas posee.
  final String? langue;
}

/// Ce que la personne connectee peut faire, selon le serveur.
@immutable
class DroitsDossier {
  /// Cree les droits.
  const DroitsDossier({
    this.placer = false,
    this.transferer = false,
    this.gerer = false,
    this.voirEleves = false,
  });

  /// Lit l'objet `droits`.
  factory DroitsDossier.depuisJson(Map<String, dynamic> j) => DroitsDossier(
    placer: j['placer'] == true,
    transferer: j['transferer'] == true,
    gerer: j['gerer'] == true,
    voirEleves: j['voirEleves'] == true,
  );

  /// `classes.placer`.
  final bool placer;

  /// `classes.transferer`.
  final bool transferer;

  /// `classes.gerer` : changer d'enseignant, regler, fermer.
  final bool gerer;

  /// `eleves.voir`.
  final bool voirEleves;
}

/// Le dossier d'une classe (`dossier_classe`).
@immutable
class DossierClasse {
  /// Cree le dossier.
  const DossierClasse({
    required this.classe,
    required this.reglages,
    required this.droits,
    this.enseignant,
    this.aReprogrammer = const <SeanceAReprogrammer>[],
    this.aVenir = const <SeanceDossier>[],
    this.passees = const <SeanceDossier>[],
    this.journal = const <GesteJournalClasse>[],
  });

  /// Lit la reponse ; nul quand la classe n'existe pas. Une reponse qui n'est
  /// ni nulle ni un objet est une erreur de format, jamais un dossier devine.
  static DossierClasse? depuisJson(Object? json) {
    if (json == null) return null;
    if (json is! Map) {
      throw const FormatException('dossier_classe illisible');
    }
    final Map<String, dynamic> j = json.cast<String, dynamic>();
    final Object? classe = j['classe'];
    if (classe is! Map) {
      throw const FormatException('dossier_classe sans classe');
    }
    final Object? ens = j['enseignant'];
    final Object? seances = j['seances'];
    final Map<String, dynamic> s = seances is Map
        ? seances.cast<String, dynamic>()
        : const <String, dynamic>{};
    final Object? journal = j['journal'];
    final Object? reglages = j['reglages'];
    final Object? droits = j['droits'];
    return DossierClasse(
      classe: LigneClasse.depuisJson(classe.cast<String, dynamic>()),
      enseignant: ens is Map
          ? EnseignantDossier.depuisJson(ens.cast<String, dynamic>())
          : null,
      aReprogrammer: <SeanceAReprogrammer>[
        for (final Map<String, dynamic> o in _objets(s['aReprogrammer']))
          SeanceAReprogrammer.depuisJson(o),
      ],
      aVenir: <SeanceDossier>[
        for (final Map<String, dynamic> o in _objets(s['aVenir']))
          SeanceDossier.depuisJson(o),
      ],
      passees: <SeanceDossier>[
        for (final Map<String, dynamic> o in _objets(s['passees']))
          SeanceDossier.depuisJson(o),
      ],
      journal: <GesteJournalClasse>[
        for (final Map<String, dynamic> o in _objets(
          journal is Map ? journal['gestes'] : null,
        ))
          GesteJournalClasse.depuisJson(o),
      ],
      reglages: ReglagesDossier.depuisJson(
        reglages is Map
            ? reglages.cast<String, dynamic>()
            : const <String, dynamic>{},
      ),
      droits: DroitsDossier.depuisJson(
        droits is Map
            ? droits.cast<String, dynamic>()
            : const <String, dynamic>{},
      ),
    );
  }

  /// La ligne de la classe (la meme que la liste).
  final LigneClasse classe;

  /// L'enseignant, nul quand la classe attend le sien.
  final EnseignantDossier? enseignant;

  /// Les seances reportees sans nouvelle date.
  final List<SeanceAReprogrammer> aReprogrammer;

  /// Les seances des 28 prochains jours (40 au plus).
  final List<SeanceDossier> aVenir;

  /// Les 20 dernieres seances passees.
  final List<SeanceDossier> passees;

  /// Les 20 derniers gestes sur la classe.
  final List<GesteJournalClasse> journal;

  /// Les reglages.
  final ReglagesDossier reglages;

  /// Les droits de la personne connectee.
  final DroitsDossier droits;

  /// Vrai quand la classe est fermee.
  bool get fermee => classe.fermee;
}

/// La nature d'une fermeture (`groupes.nature_fermeture`, CL-S3).
enum NatureFermeture {
  /// Fin normale de la classe.
  fin('fin'),

  /// Trop peu d'eleves.
  fauteEleves('faute_eleves'),

  /// Fusionnee avec une autre classe.
  fusionnee('fusionnee'),

  /// Scindee en plusieurs classes.
  scindee('scindee'),

  /// Creee par erreur.
  erreur('erreur');

  const NatureFermeture(this.valeurSql);

  /// La valeur envoyee au serveur.
  final String valeurSql;
}

/// Les changements que « Regler la classe » peut envoyer (`regler_classe`).
/// Une valeur nulle ne change pas.
@immutable
class ChangementsClasse {
  /// Cree les changements.
  const ChangementsClasse({this.nom, this.capacite, this.langue});

  /// Le nouveau nom.
  final String? nom;

  /// La nouvelle capacite (1 a 6).
  final int? capacite;

  /// Le code de la nouvelle langue de cours.
  final String? langue;

  /// Vrai quand rien n'est a changer.
  bool get vide => nom == null && capacite == null && langue == null;

  /// Le JSON de `p_changements`.
  Map<String, Object?> versJson() => <String, Object?>{
    'nom': ?nom,
    'capacite': ?capacite,
    'langue': ?langue,
  };
}

/// Le port du dossier d'une classe.
abstract interface class PortDossierClasse {
  /// Lit le dossier ; nul quand la classe n'existe pas.
  Future<DossierClasse?> lire(String classe);

  /// Regle nom, capacite ou langue (`regler_classe`, `classes.gerer`).
  Future<ReponseGeste> reglerClasse(
    String classe,
    ChangementsClasse changements, {
    required String motif,
    required String cle,
  });

  /// Ferme la classe (`fermer_classe`, `classes.gerer`) : la classe change
  /// d'etat, rien n'est supprime.
  Future<ReponseGeste> fermerClasse(
    String classe,
    NatureFermeture nature, {
    required String motif,
    required String cle,
  });

  /// Donne sa nouvelle date a une seance reportee (`fixer_date_seance`,
  /// `seances.gerer`). Le motif est facultatif.
  Future<ReponseGeste> fixerDateSeance(
    String report,
    DateTime debut, {
    required String cle,
    String? motif,
  });
}

/// L'adaptateur Supabase du dossier.
class DossierClasseSupabase implements PortDossierClasse {
  /// Cree l'adaptateur.
  const DossierClasseSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<DossierClasse?> lire(String classe) async {
    final Object? brut = await _client.rpc<Object?>(
      'dossier_classe',
      params: <String, dynamic>{'p_classe': classe},
    );
    return DossierClasse.depuisJson(brut);
  }

  @override
  Future<ReponseGeste> reglerClasse(
    String classe,
    ChangementsClasse changements, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'regler_classe', <String, Object?>{
    'p_classe': classe,
    'p_changements': changements.versJson(),
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> fermerClasse(
    String classe,
    NatureFermeture nature, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'fermer_classe', <String, Object?>{
    'p_classe': classe,
    'p_nature': nature.valeurSql,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> fixerDateSeance(
    String report,
    DateTime debut, {
    required String cle,
    String? motif,
  }) => appelerGeste(_client, 'fixer_date_seance', <String, Object?>{
    'p_report': report,
    'p_debut': debut.toUtc().toIso8601String(),
    'p_motif': motif,
    'p_cle': cle,
  });
}

/// Le port employe par l'application.
final Provider<PortDossierClasse> portDossierClasseProvider =
    Provider<PortDossierClasse>(
      (Ref ref) => DossierClasseSupabase(Supabase.instance.client),
    );

/// Le dossier d'une classe. Un echec n'est pas relance en boucle : il se
/// dit, avec « Reessayer ».
final FutureProviderFamily<DossierClasse?, String> dossierClasseProvider =
    FutureProvider.autoDispose.family<DossierClasse?, String>(
      (Ref ref, String classe) =>
          ref.watch(portDossierClasseProvider).lire(classe),
      retry: (int _, Object _) => null,
    );
