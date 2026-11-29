// GESTION-ELEVES, V1-E-EQUIPE : le port de la page « Equipe de la direction »
// (contrat §3.5, §4.3). Le serveur decide de tout (capacite, double
// verification, motif, idempotence) ; le port transmet et traduit les refus en
// codes stables. Un widget ne lit jamais une table : seulement ces fonctions.
//
// `mesCapacites` est un ajout a la ligne du contrat : tant que le socle Dart
// (`capacitesDirectionProvider`) n'est pas fusionne, cette page lit elle-meme
// `mes_capacites` pour savoir quelles commandes elle peut montrer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';
import 'modeles_equipe_direction.dart';

/// La dependance serveur de la page, pour la trace : jamais affichee.
const String dependanceEquipeDirection = 'GE-EQUIPE';

/// La reponse d'un geste (forme unique du contrat §1.2).
class ReponseGesteEquipe {
  /// Cree la reponse.
  const ReponseGesteEquipe({
    required this.ok,
    required this.code,
    this.params = const <String, Object?>{},
    this.donnees = const <String, Object?>{},
    this.rejoue = false,
  });

  /// Vrai si l'etat voulu est atteint (`deja_fait` compris).
  final bool ok;

  /// Mot stable : `fait`, `deja_fait`, `deja_invite`...
  final String code;

  /// Valeurs a glisser dans la phrase.
  final Map<String, Object?> params;

  /// Ce que l'ecran doit rafraichir.
  final Map<String, Object?> donnees;

  /// Vrai si la reponse vient de la cle d'idempotence.
  final bool rejoue;

  /// Lit la reponse d'un geste ; une forme illisible leve `FormatException`.
  static ReponseGesteEquipe depuisJson(Object? json) {
    if (json is! Map || json['ok'] is! bool || json['code'] is! String) {
      throw const FormatException('Reponse de geste illisible.');
    }
    Map<String, Object?> carte(Object? v) => v is Map
        ? <String, Object?>{
            for (final MapEntry<Object?, Object?> e in v.entries)
              if (e.key is String) e.key! as String: e.value,
          }
        : const <String, Object?>{};
    return ReponseGesteEquipe(
      ok: json['ok'] as bool,
      code: json['code'] as String,
      params: carte(json['params']),
      donnees: carte(json['donnees']),
      rejoue: json['rejoue'] == true,
    );
  }
}

/// Le serveur a refuse le geste, avec un code stable et ses valeurs.
class GesteEquipeRefuse implements Exception {
  /// Cree le refus.
  const GesteEquipeRefuse(this.code, [this.params = const <String, Object?>{}]);

  /// Le code : `deja_invite`, `soi_meme`, `capacite_non_delegable`...
  final String code;

  /// Les valeurs de la phrase.
  final Map<String, Object?> params;

  @override
  String toString() => 'GesteEquipeRefuse($code)';
}

/// Ce que la personne connectee peut faire dans l'equipe.
class CapacitesEquipe {
  /// Cree la lecture.
  const CapacitesEquipe({
    this.superAdministrateur = false,
    this.codes = const <String>{},
  });

  /// Le super administrateur a toute capacite.
  final bool superAdministrateur;

  /// Les codes des capacites effectives.
  final Set<String> codes;

  /// Vrai si la personne porte [code].
  bool a(String code) => superAdministrateur || codes.contains(code);

  /// Lit `mes_capacites`.
  static CapacitesEquipe depuisJson(Object? json) {
    if (json is! Map) return const CapacitesEquipe();
    return CapacitesEquipe(
      superAdministrateur: json['superAdministrateur'] == true,
      codes: <String>{
        if (json['capacites'] is List)
          for (final Object? c in json['capacites'] as List)
            if (c is String) c,
      },
    );
  }
}

/// Le port de l'equipe de la direction.
abstract interface class PortEquipeDirection {
  /// Ce que la personne connectee peut faire.
  Future<CapacitesEquipe> mesCapacites();

  /// Le catalogue des capacites, par rubrique.
  Future<List<RubriqueCapacites>> catalogue();

  /// Les collaborateurs et les invitations en cours.
  Future<EquipeDirection> lister();

  /// Un collaborateur, avec une valeur pour chaque capacite du catalogue.
  Future<Collaborateur?> lire(String profil);

  /// Invite un collaborateur ; [capacites] nul : les valeurs par defaut.
  Future<ReponseGesteEquipe> inviter(
    String courriel,
    String nom, {
    List<String>? capacites,
    required String motif,
    required String cle,
  });

  /// Donne une capacite.
  Future<ReponseGesteEquipe> donner(
    String profil,
    String code, {
    required String motif,
    required String cle,
  });

  /// Retire une capacite.
  Future<ReponseGesteEquipe> retirer(
    String profil,
    String code, {
    required String motif,
    required String cle,
  });

  /// Regle plusieurs capacites d'un coup.
  Future<ReponseGesteEquipe> regler(
    String profil, {
    required List<String> accordees,
    required List<String> retirees,
    required String motif,
    required String cle,
  });

  /// Attribue le dossier d'une famille ; [responsable] nul : le liberer.
  Future<ReponseGesteEquipe> attribuerDossier(
    String foyer,
    String? responsable, {
    required String motif,
    required String cle,
  });

  /// Qui recoit quelle alerte.
  Future<List<RoutageNotification>> routage();

  /// Regle l'alerte d'un evenement.
  Future<ReponseGesteEquipe> reglerRoutage(
    String evenement,
    ModeRoutage mode,
    bool copieSuperAdmin, {
    required String motif,
    required String cle,
  });
}

/// Le port : absent avant le branchement serveur (`main.dart`).
final Provider<PortEquipeDirection?> portEquipeDirectionProvider =
    Provider<PortEquipeDirection?>((Ref _) => null);

FutureProvider<T> _lecture<T>(
  Future<T> Function(PortEquipeDirection port) lire,
) => FutureProvider.autoDispose<T>((Ref ref) {
  final PortEquipeDirection? port = ref.watch(portEquipeDirectionProvider);
  if (port == null) {
    return Future<T>.error(
      const CapaciteIndisponible(dependanceEquipeDirection),
    );
  }
  return lire(port);
}, retry: (int _, Object _) => null);

/// Ce que la personne connectee peut faire dans l'equipe.
final FutureProvider<CapacitesEquipe> capacitesEquipeProvider = _lecture(
  (PortEquipeDirection p) => p.mesCapacites(),
);

/// Le catalogue des capacites.
final FutureProvider<List<RubriqueCapacites>> catalogueCapacitesProvider =
    _lecture((PortEquipeDirection p) => p.catalogue());

/// Les collaborateurs et les invitations.
final FutureProvider<EquipeDirection> equipeDirectionProvider = _lecture(
  (PortEquipeDirection p) => p.lister(),
);

/// Un collaborateur.
final collaborateurProvider = FutureProvider.autoDispose
    .family<Collaborateur?, String>((Ref ref, String profil) {
      final PortEquipeDirection? port = ref.watch(portEquipeDirectionProvider);
      if (port == null) {
        return Future<Collaborateur?>.error(
          const CapaciteIndisponible(dependanceEquipeDirection),
        );
      }
      return port.lire(profil);
    }, retry: (int _, Object _) => null);

/// Les reglages de notification.
final FutureProvider<List<RoutageNotification>> routageNotificationsProvider =
    _lecture((PortEquipeDirection p) => p.routage());
