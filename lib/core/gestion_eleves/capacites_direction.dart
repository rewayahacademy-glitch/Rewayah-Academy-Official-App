// GESTION-ELEVES, socle Dart (CONTRAT-V1 §2.2 et §4.2) : ce que la personne de
// la direction peut faire. Un widget lit une capacite, jamais un role : le
// super administrateur a tout, un collaborateur a ce qu'on lui a donne. La
// barriere reste au serveur ; l'ecran ne fait que montrer ou cacher.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/enums.dart' show AppRole;
import '../session/session_controleur.dart';
import 'capacites_direction_supabase.dart';

/// Les capacites du catalogue (§2.2), une valeur par code.
enum CapaciteDirection {
  /// Voir les demandes.
  inscriptionsVoir('inscriptions.voir'),

  /// Accepter, refuser, annuler, accepter et placer.
  inscriptionsDecider('inscriptions.decider'),

  /// Ecrire a une famille en demande, demander des precisions, WhatsApp.
  inscriptionsContacter('inscriptions.contacter'),

  /// Inviter une famille.
  inscriptionsInviter('inscriptions.inviter'),

  /// Listes Eleves et Familles, dossier, journal.
  elevesVoir('eleves.voir'),

  /// Courriel, telephone et WhatsApp d'une famille.
  elevesVoirContact('eleves.voir_contact'),

  /// Enregistrer un depart.
  elevesEnregistrerDepart('eleves.enregistrer_depart'),

  /// Voir les classes, les conseils.
  classesVoir('classes.voir'),

  /// Placer, retirer d'une classe.
  classesPlacer('classes.placer'),

  /// Transferer un eleve.
  classesTransferer('classes.transferer'),

  /// Creer, clore, fusionner une classe.
  classesGerer('classes.gerer'),

  /// Voir les collaborateurs.
  equipeVoir('equipe.voir'),

  /// Inviter un collaborateur.
  equipeInviter('equipe.inviter'),

  /// Donner et retirer une capacite.
  equipeCapacites('equipe.capacites'),

  /// Attribuer un dossier.
  equipeAttribuerDossiers('equipe.attribuer_dossiers'),

  /// Prendre un dossier libre.
  equipePrendreDossier('equipe.prendre_dossier'),

  /// Regler les alertes.
  equipeNotifications('equipe.notifications'),

  /// Messages masques.
  messagesSignalementsContact('messages.signalements_contact'),

  /// Corriger les comptes.
  comptesCorriger('comptes.corriger'),

  /// Activer les classes mixtes.
  reglagesMixiteEnfants('reglages.mixite_enfants');

  const CapaciteDirection(this.code);

  /// Le code du catalogue.
  final String code;
}

/// Les capacites de la personne connectee.
class CapacitesDirection {
  /// Cree les capacites.
  const CapacitesDirection({
    this.superAdministrateur = false,
    this.codes = const <String>{},
  });

  /// Toutes les capacites (super administrateur, ou faux de test).
  const CapacitesDirection.toutes() : this(superAdministrateur: true);

  /// Aucune capacite.
  const CapacitesDirection.aucune() : this();

  /// Lit la reponse de `mes_capacites()`.
  factory CapacitesDirection.depuisJson(Object? json) {
    if (json is! Map) return const CapacitesDirection.aucune();
    return CapacitesDirection(
      superAdministrateur: json['superAdministrateur'] == true,
      codes: <String>{
        if (json['capacites'] is List)
          for (final Object? c in json['capacites'] as List<dynamic>)
            if (c is String) c,
      },
    );
  }

  /// Vrai pour tout compte `admin` valide.
  final bool superAdministrateur;

  /// Les codes accordes (un super administrateur les a tous).
  final Set<String> codes;

  /// Vrai si la personne a la capacite.
  bool a(CapaciteDirection c) => superAdministrateur || codes.contains(c.code);

  /// Vrai si la personne a au moins une des capacites.
  bool aUneDe(Iterable<CapaciteDirection> cs) => cs.any(a);

  /// Vrai si la personne n'a aucune capacite de la direction.
  bool get vide => !superAdministrateur && codes.isEmpty;
}

/// La lecture des capacites.
abstract interface class PortCapacitesDirection {
  /// Lit les capacites de la personne connectee.
  Future<CapacitesDirection> lire();
}

/// Le port employe par l'application.
final Provider<PortCapacitesDirection> portCapacitesDirectionProvider =
    Provider<PortCapacitesDirection>(
      (Ref ref) => CapacitesDirectionSupabase(Supabase.instance.client),
    );

/// Les capacites, relues a chaque reprise de session (le provider est
/// invalide par la notification `capacites_changees`).
///
/// **Repli, dit** : tant que `mes_capacites()` n'est pas installee en base
/// (migration du socle), un compte `admin` valide est le super administrateur
/// (CONTRAT-V1 §2.1 : « tout compte de role `admin` ») et garde ses domaines.
/// Ce repli ne donne rien de plus que ce que le serveur laisse faire : la
/// barriere est la RLS et la garde de chaque fonction. Un autre role sans
/// reponse n'a aucune capacite.
final FutureProvider<CapacitesDirection> capacitesDirectionProvider =
    FutureProvider<CapacitesDirection>((Ref ref) async {
      final bool admin = ref.watch(
        sessionProvider.select((s) => s.role == AppRole.admin),
      );
      try {
        return await ref.watch(portCapacitesDirectionProvider).lire();
      } on Object {
        if (admin) return const CapacitesDirection.toutes();
        rethrow;
      }
    });
