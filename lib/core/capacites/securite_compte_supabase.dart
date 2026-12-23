import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../magasin/version_magasin.dart';
import '../theme/app_delais.dart';
import 'port_securite_compte.dart';

/// Les gestes de securite du titulaire, par le service d'authentification de
/// Supabase. Aucune fonction nouvelle cote serveur : le service fait la
/// verification lui-meme, et la base trace la demande et le changement
/// (`20261218400000_h12_trace_compte.sql`).
class SecuriteCompteSupabase implements PortSecuriteCompte {
  /// Cree l'adaptateur.
  const SecuriteCompteSupabase(this._client);

  final SupabaseClient _client;

  /// La nouvelle adresse part au service (`PUT /user`, `updateUser`) : il
  /// envoie le lien de confirmation a la nouvelle adresse (et a l'actuelle si
  /// le projet exige la double confirmation). Rien ne change sur le compte
  /// avant la confirmation : la session rend la demande en attente
  /// (`new_email`, `email_change_sent_at`).
  ///
  /// Le lien ramene a l'origine de l'application, comme le lien de connexion
  /// (`service_auth.dart`) ; hors du web, a son adresse publique.
  @override
  Future<DemandeCourriel> demanderChangementCourriel(String nouvelle) async {
    final String adresse = nouvelle.trim();
    final UserResponse reponse;
    try {
      reponse = await _client.auth
          .updateUser(
            UserAttributes(email: adresse),
            emailRedirectTo: kIsWeb ? Uri.base.origin : VersionMagasin.origine,
          )
          .timeout(AppDelais.requeteMax);
    } on AuthException catch (erreur) {
      throw ChangementCourrielRefuse(refusDepuis(erreur));
    }
    final User? utilisateur = reponse.user;
    return DemandeCourriel(
      nouvelle: utilisateur?.newEmail?.trim().isNotEmpty ?? false
          ? utilisateur!.newEmail!.trim()
          : adresse,
      envoyeeLe: DateTime.tryParse(utilisateur?.emailChangeSentAt ?? ''),
    );
  }

  /// Toutes les sessions du compte, sauf celle de cet appareil, sont
  /// revoquees (`signOut(scope: others)`) : les autres appareils ne peuvent
  /// plus renouveler leur session et devront se reconnecter. Une erreur du
  /// service remonte (rien n'est affirme ferme sans sa reponse).
  @override
  Future<void> fermerAutresSessions() => _client.auth
      .signOut(scope: SignOutScope.others)
      .timeout(AppDelais.requeteMax);
}

/// La raison d'un refus du service, d'apres son code (`error_code`), puis son
/// statut HTTP. Pure, testee.
RefusCourriel refusDepuis(AuthException erreur) {
  switch (erreur.code) {
    case 'email_exists':
    case 'user_already_exists':
    case 'identity_already_exists':
      return RefusCourriel.dejaUtilisee;
    case 'over_email_send_rate_limit':
    case 'over_request_rate_limit':
      return RefusCourriel.tropDeDemandes;
    case 'email_address_invalid':
    case 'email_address_not_authorized':
    case 'validation_failed':
      return RefusCourriel.invalide;
  }
  // Sans code connu, le statut seul : 422 et 400 sont des refus de
  // l'adresse (jamais affirmes « deja utilisee » sans le code qui le dit).
  return switch (erreur.statusCode) {
    '429' => RefusCourriel.tropDeDemandes,
    '400' || '422' => RefusCourriel.invalide,
    _ => RefusCourriel.autre,
  };
}
