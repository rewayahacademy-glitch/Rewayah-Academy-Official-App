// GESTION-ELEVES, V1-E-EQUIPE : le port des contacts masques (contrat §3.6,
// §4.3). Un message d'un enseignant ou d'un collaborateur a une famille a ete
// filtre par le serveur : le numero, l'adresse ou le lien est masque, l'original
// est garde a part. Ce port liste les signalements, lit l'original (avec un
// motif, lecture tracee) et enregistre la decision de la direction. Formes
// relues dans `20261210160000_ge_antifuite.sql` (branche s-antifuite).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';
import 'page_curseur.dart';
import 'reponse_geste.dart';

/// La dependance serveur de la page, pour la trace : jamais affichee.
const String dependanceContactsMasques = 'GE-ANTIFUITE';

/// Quels signalements lister.
enum VueSignalementsContact {
  /// Pas encore traites, ou « a suivre ».
  ouverts('ouverts'),

  /// Decision definitive prise.
  traites('traites'),

  /// Tous.
  tous('tous');

  const VueSignalementsContact(this.code);

  /// La valeur serveur.
  final String code;
}

/// La decision de la direction sur un signalement.
enum DecisionContact {
  /// Rien a faire.
  sansSuite('sans_suite'),

  /// Le rappel de la regle a ete fait a la personne.
  rappelFait('rappel_fait'),

  /// A surveiller : le signalement reste ouvert.
  aSuivre('a_suivre');

  const DecisionContact(this.code);

  /// La valeur serveur.
  final String code;

  /// Lit une decision ; `null` ou inconnue vaut `null`.
  static DecisionContact? depuisCode(Object? v) {
    for (final DecisionContact d in DecisionContact.values) {
      if (d.code == v) return d;
    }
    return null;
  }
}

/// Un signalement de contact masque, tel que le rend `lister_signalements_contact`.
class SignalementContact {
  /// Cree le signalement.
  const SignalementContact({
    required this.id,
    required this.messageId,
    required this.types,
    required this.nombre,
    required this.creeLe,
    this.filId = '',
    this.foyerId = '',
    this.traiteLe,
    this.decision,
    this.note = '',
    this.auteurPrenom = '',
    this.auteurNom = '',
    this.auteurRole = '',
  });

  /// L'identifiant du signalement.
  final String id;

  /// Le message filtre.
  final String messageId;

  /// Le fil.
  final String filId;

  /// La famille en face.
  final String foyerId;

  /// Ce qui a ete masque : `telephone`, `courriel`, `lien`, `pseudo`.
  final List<String> types;

  /// Le nombre de passages masques.
  final int nombre;

  /// Quand le message a ete filtre.
  final DateTime? creeLe;

  /// Quand la direction a decide.
  final DateTime? traiteLe;

  /// La decision, ou `null` tant que rien n'est decide.
  final DecisionContact? decision;

  /// La note de la decision.
  final String note;

  /// Le prenom de l'auteur ; vide si l'identite est masquee.
  final String auteurPrenom;

  /// Le nom de l'auteur ; vide si l'identite est masquee.
  final String auteurNom;

  /// Le role de l'auteur (`teacher`, `associe`, `accountant`).
  final String auteurRole;

  /// Le nom de l'auteur, ou vide.
  String get auteur => '$auteurPrenom $auteurNom'.trim();

  /// Vrai si la decision est definitive (pas « a suivre »).
  bool get traite => traiteLe != null && decision != DecisionContact.aSuivre;

  /// Lit une ligne du serveur.
  factory SignalementContact.depuisJson(Map<String, Object?> json) {
    final Object? auteur = json['auteur'];
    final Map<Object?, Object?> a = auteur is Map
        ? auteur
        : const <Object?, Object?>{};
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    return SignalementContact(
      id: (json['id'] as String?) ?? '',
      messageId: (json['messageId'] as String?) ?? '',
      filId: (json['filId'] as String?) ?? '',
      foyerId: (json['foyerId'] as String?) ?? '',
      types: <String>[
        if (json['types'] is List)
          for (final Object? t in json['types'] as List)
            if (t is String) t,
      ],
      nombre: (json['nombre'] as num?)?.toInt() ?? 0,
      creeLe: date(json['creeLe']),
      traiteLe: date(json['traiteLe']),
      decision: DecisionContact.depuisCode(json['decision']),
      note: (json['note'] as String?) ?? '',
      auteurPrenom: (a['prenom'] as String?) ?? '',
      auteurNom: (a['nom'] as String?) ?? '',
      auteurRole: (a['role'] as String?) ?? '',
    );
  }
}

/// Le message signale, lu avec un motif : ce que la famille a recu et
/// l'original (`lire_signalement_contact`).
class MessageSignale {
  /// Cree la lecture.
  const MessageSignale({
    required this.texteEnregistre,
    this.texteOriginal,
    this.envoyeLe,
    this.types = const <String>[],
  });

  /// Le texte tel que la famille l'a recu (contact masque).
  final String texteEnregistre;

  /// Le texte tel que la personne l'avait ecrit ; `null` si non garde.
  final String? texteOriginal;

  /// Quand le message a ete envoye.
  final DateTime? envoyeLe;

  /// Ce qui a ete masque.
  final List<String> types;

  /// Lit les `donnees` de la reponse.
  static MessageSignale depuisDonnees(Map<String, Object?> d) => MessageSignale(
    texteEnregistre: (d['texteEnregistre'] as String?) ?? '',
    texteOriginal: d['texteOriginal'] as String?,
    envoyeLe: d['envoyeLe'] is String
        ? DateTime.tryParse(d['envoyeLe']! as String)
        : null,
    types: <String>[
      if (d['types'] is List)
        for (final Object? t in d['types'] as List)
          if (t is String) t,
    ],
  );
}

/// Le port des contacts masques.
abstract interface class PortContactsMasques {
  /// Une page de signalements, les plus recents d'abord.
  Future<PageCurseur<SignalementContact>> lister(
    VueSignalementsContact vue, {
    String? curseur,
  });

  /// Lit le message signale. Le motif est obligatoire ; la lecture est tracee.
  Future<MessageSignale> lire(String id, {required String motif});

  /// Enregistre la decision de la direction.
  Future<ReponseGeste> traiter(
    String id,
    DecisionContact decision, {
    String? note,
    required String cle,
  });
}

/// Le port : absent avant le branchement serveur (`main.dart`).
final Provider<PortContactsMasques?> portContactsMasquesProvider =
    Provider<PortContactsMasques?>((Ref _) => null);

/// La premiere page d'une vue.
final signalementsContactProvider = FutureProvider.autoDispose
    .family<PageCurseur<SignalementContact>, VueSignalementsContact>((
      Ref ref,
      VueSignalementsContact vue,
    ) {
      final PortContactsMasques? port = ref.watch(portContactsMasquesProvider);
      if (port == null) {
        return Future<PageCurseur<SignalementContact>>.error(
          const CapaciteIndisponible(dependanceContactsMasques),
        );
      }
      return port.lister(vue);
    }, retry: (int _, Object _) => null);
