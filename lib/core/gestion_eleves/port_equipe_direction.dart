// GESTION-ELEVES, V1-E-EQUIPE : le port de la page « Equipe de la direction »
// (contrat §3.5, §4.3). Le serveur decide de tout (capacite, double
// verification, motif, idempotence) ; le port transmet et traduit les refus en
// codes stables. Un widget ne lit jamais une table : seulement ces fonctions.
//
// Les capacites de la personne connectee viennent du socle
// (`capacitesDirectionProvider`), jamais de cette page.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';
import 'modeles_equipe_direction.dart';
import 'modeles_personnes.dart';
import 'page_curseur.dart';
import 'reponse_geste.dart';

/// La dependance serveur de la page, pour la trace : jamais affichee.
const String dependanceEquipeDirection = 'GE-EQUIPE';

/// Le port de l'equipe de la direction.
abstract interface class PortEquipeDirection {
  /// Le catalogue des capacites, par rubrique.
  Future<List<RubriqueCapacites>> catalogue();

  /// Les collaborateurs et les invitations en cours.
  Future<EquipeDirection> lister();

  /// Un collaborateur, avec une valeur pour chaque capacite du catalogue.
  Future<Collaborateur?> lire(String profil);

  /// Invite un collaborateur ; [capacites] nul : les valeurs par defaut, vide :
  /// aucune (seulement avec une [mission]). La mission est reservee au super
  /// administrateur ; elle est accordee quand la personne cree son compte.
  Future<ReponseGeste> inviter(
    String courriel,
    String nom, {
    List<String>? capacites,
    MissionDemandee? mission,
    required String motif,
    required String cle,
  });

  /// Cherche une personne deja inscrite (enseignant, comptable, candidat) par
  /// nom, matricule ou adresse complete.
  Future<List<PersonneInvitable>> chercherInvitables(String recherche);

  /// Invite dans l'equipe une personne deja inscrite ; [capacites] nul : les
  /// valeurs par defaut, vide : aucune (seulement avec une [mission]). Les
  /// capacites et la mission ne sont posees qu'a son acceptation.
  Future<ReponseGeste> inviterInscrit(
    String profil, {
    List<String>? capacites,
    MissionDemandee? mission,
    required String motif,
    required String cle,
  });

  /// Revoque l'invitation en attente d'une personne deja inscrite.
  Future<ReponseGeste> revoquerInvitationCompte(
    String invitation, {
    required String motif,
    required String cle,
  });

  /// L'invitation en attente de la personne connectee, ou `null`.
  Future<MonInvitationEquipe?> monInvitation();

  /// La personne connectee accepte ou refuse SON invitation.
  Future<ReponseGeste> repondreInvitation(
    String invitation, {
    required bool accepter,
    required String cle,
  });

  /// Donne une capacite.
  Future<ReponseGeste> donner(
    String profil,
    String code, {
    required String motif,
    required String cle,
  });

  /// Retire une capacite.
  Future<ReponseGeste> retirer(
    String profil,
    String code, {
    required String motif,
    required String cle,
  });

  /// Regle plusieurs capacites d'un coup.
  Future<ReponseGeste> regler(
    String profil, {
    required List<String> accordees,
    required List<String> retirees,
    required String motif,
    required String cle,
  });

  /// Attribue le dossier d'une famille ; [responsable] nul : le liberer.
  Future<ReponseGeste> attribuerDossier(
    String foyer,
    String? responsable, {
    required String motif,
    required String cle,
  });

  /// Les familles dont la personne connectee est responsable (`mes_dossiers`).
  Future<PageCurseur<MarqueFamille>> mesDossiers({String? curseur});

  /// Qui recoit quelle alerte.
  Future<List<RoutageNotification>> routage();

  /// Regle l'alerte d'un evenement.
  Future<ReponseGeste> reglerRoutage(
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

/// Le catalogue des capacites.
final FutureProvider<List<RubriqueCapacites>> catalogueCapacitesProvider =
    _lecture((PortEquipeDirection p) => p.catalogue());

/// Les collaborateurs et les invitations.
final FutureProvider<EquipeDirection> equipeDirectionProvider = _lecture(
  (PortEquipeDirection p) => p.lister(),
);

/// L'invitation en attente de la personne connectee.
final FutureProvider<MonInvitationEquipe?> monInvitationEquipeProvider =
    _lecture((PortEquipeDirection p) => p.monInvitation());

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

/// Les premiers dossiers de la personne connectee.
final FutureProvider<PageCurseur<MarqueFamille>> mesDossiersProvider = _lecture(
  (PortEquipeDirection p) => p.mesDossiers(),
);

/// Les reglages de notification.
final FutureProvider<List<RoutageNotification>> routageNotificationsProvider =
    _lecture((PortEquipeDirection p) => p.routage());
