// MFA-APPAREIL (directeur, 15/12/2026) : « Se souvenir de cet appareil
// pendant 30 jours » pour la direction, derriere une interface : la page du
// code, Compte > Securite et leurs tests tournent sans reseau.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../core/session/appareil_memorise.dart';
import 'port_appareil_supabase.dart';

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
