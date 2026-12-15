import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cache/secure/stockage_securise.dart';
import '../../core/config/env.dart';
import 'port_mfa_supabase.dart';

/// Ce que le serveur d'authentification sait du second facteur du compte.
sealed class SituationMfa {
  const SituationMfa();
}

/// Aucun facteur TOTP verifie : le compte doit en enroler un.
class MfaAEnroler extends SituationMfa {
  /// Cree la situation.
  const MfaAEnroler();
}

/// Un facteur TOTP verifie existe : cette connexion doit encore le prouver.
///
/// Un controleur qui a enrole un facteur mais s'est connecte sans le verifier
/// est en `aal1` ; l'ecran propose alors la verification, jamais l'enrolement.
class MfaAVerifier extends SituationMfa {
  /// Cree la situation pour le facteur [facteurId].
  const MfaAVerifier(this.facteurId);

  /// Le facteur a verifier.
  final String facteurId;
}

/// Un facteur tout juste cree, pas encore verifie.
class EnrolementTotp {
  /// Cree un enrolement.
  const EnrolementTotp({
    required this.facteurId,
    required this.uri,
    required this.secret,
  });

  /// Le facteur a verifier avec le premier code.
  final String facteurId;

  /// L'adresse `otpauth://` que l'application d'authentification lit dans le
  /// QR. Ne se journalise jamais.
  final String uri;

  /// La cle, a saisir a la main quand le QR ne peut pas etre scanne. Ne se
  /// journalise jamais.
  final String secret;
}

/// Le reseau ne repond pas : l'ecran dit « hors ligne ».
class MfaHorsLigne implements Exception {
  /// Cree l'exception.
  const MfaHorsLigne();
}

/// Le code a six chiffres a ete refuse par le serveur.
class MfaCodeRefuse implements Exception {
  /// Cree l'exception.
  const MfaCodeRefuse();
}

/// La seconde etape de connexion (TOTP), derriere une interface : l'ecran et
/// ses tests tournent sans reseau.
abstract interface class PortMfa {
  /// Lit la situation du compte.
  Future<SituationMfa> situation();

  /// Cree un facteur TOTP et rend de quoi l'ajouter a l'application.
  Future<EnrolementTotp> enroler();

  /// Verifie [code] pour [facteurId]. Reussir eleve le jeton a `aal2` : la
  /// session se met a jour d'elle-meme, et le routeur libere le compte.
  Future<void> verifier({required String facteurId, required String code});
}

/// Le port employe par l'application.
final Provider<PortMfa> portMfaProvider = Provider<PortMfa>(
  (Ref ref) => PortMfaSupabase(Supabase.instance.client),
);

// MFA-APPAREIL (directeur, 15/12/2026) : « Se souvenir de cet appareil
// pendant 30 jours » pour la direction, derriere une interface : la page du
// code, Compte > Securite et leurs tests tournent sans reseau.

/// L'issue d'une reprise de la session memorisee sur cet appareil.
enum RepriseAppareil {
  /// Rien a reprendre : pas de memoire pour ce compte sur cet appareil.
  aucune,

  /// La session `aal2` rangee est reprise : le code n'est pas redemande.
  reprise,

  /// La memoire de 30 jours est passee : elle est effacee.
  echue,

  /// Le serveur refuse la session rangee (oubliee, revoquee, expiree) : la
  /// memoire est effacee, le code est demande.
  refusee,

  /// Le reseau ne repond pas : rien n'est efface, on peut reessayer.
  horsLigne,

  /// Le serveur a repondu autrement qu'attendu : rien n'est efface.
  indisponible,
}

/// Le reseau ne repond pas pendant un geste sur l'appareil memorise.
class AppareilHorsLigne implements Exception {
  /// Cree l'exception.
  const AppareilHorsLigne();
}

/// Ce que cet appareil sait faire de sa memoire, pour le compte connecte.
abstract interface class PortAppareil {
  /// Reprend la session `aal2` rangee pour le compte de la session courante
  /// (`aal1`, tout juste ouverte), puis revoque cette session neuve devenue
  /// inutile. Ne leve jamais : l'issue dit ce qui s'est passe.
  Future<RepriseAppareil> reprendre();

  /// Memorise cet appareil pour le compte connecte, jusqu'a 30 jours apres
  /// maintenant. Appele seulement apres un code accepte.
  Future<void> memoriser();

  /// Retire la memoire de cet appareil pour le compte connecte, sans
  /// attendre le reseau (case laissee vide apres un code accepte).
  Future<void> nePasMemoriser();

  /// La fin de la memoire de cet appareil pour le compte connecte ; nulle
  /// s'il n'est pas memorise (ou plus).
  Future<DateTime?> jusquau();

  /// « Oublier cet appareil » : revoque la session rangee, s'il y en a une,
  /// puis efface la memoire. Leve [AppareilHorsLigne] si le reseau manque
  /// (la memoire est alors gardee : rien n'est fait a moitie).
  Future<void> oublier();
}

/// Le port employe par l'application.
final Provider<PortAppareil> portAppareilProvider = Provider<PortAppareil>(
  (Ref ref) => PortAppareilSupabase(
    auth: Supabase.instance.client.auth,
    memoire: ref.watch(memoireAppareilProvider),
    rafraichir: (String jeton) => rafraichirSessionRangee(
      client: http.Client(),
      urlAuth: '${Env.supabaseUrl}/auth/v1',
      entetes: Supabase.instance.client.auth.headers,
      jeton: jeton,
    ),
  ),
);
