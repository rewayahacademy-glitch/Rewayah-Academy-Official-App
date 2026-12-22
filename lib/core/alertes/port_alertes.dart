// La source des alertes de la direction, port neutre.
//
// Premiere source reelle, les signalements des enseignants
// (`alertes_supabase.dart`), relus une fois par minute. Restent a faire : les
// autres sources (classe sans enseignant, paiement echu...), le temps reel et
// une page qui traite un signalement.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';
import '../communications/visibilite_onglet.dart';
import 'alerte.dart';

/// Les alertes ouvertes du profil connecte, suivies en continu.
///
/// Un flux et non une lecture : une alerte qui arrive s'affiche sans recharger.
/// Une alerte traitee sort du flux ; le traitement se fait sur sa page.
abstract interface class PortAlertes {
  /// Chaque emission est la liste COMPLETE des alertes ouvertes.
  Stream<List<Alerte>> suivre();
}

/// La source tant qu'aucune n'existe : « indisponible », jamais une liste vide
/// qui ferait croire que rien n'attend.
class AlertesIndisponibles implements PortAlertes {
  /// Cree l'implementation.
  const AlertesIndisponibles();

  /// Ce qui manque.
  static const String dependance = 'DASH-BR-03';

  @override
  Stream<List<Alerte>> suivre() =>
      Stream<List<Alerte>>.error(const CapaciteIndisponible(dependance));
}

/// La source par defaut, indisponible. Application reelle : `AlertesSupabase`
/// (signalements des enseignants), surchargee dans `main.dart` ; demonstration
/// admin : `AlertesDemo`.
final Provider<PortAlertes> portAlertesProvider = Provider<PortAlertes>(
  (Ref ref) => const AlertesIndisponibles(),
);

/// Les alertes ouvertes, dans l'ordre de lecture ([trierAlertes]).
///
/// Suivies seulement quand l'application est vue ([fluxQuandVue]). Cachee, la
/// source cesse de relire ; au retour, elle relit tout de suite. Une source
/// indisponible n'est pas redemandee a chaque retour.
final StreamProvider<List<Alerte>> alertesProvider =
    StreamProvider<List<Alerte>>((Ref ref) {
      final PortAlertes port = ref.watch(portAlertesProvider);
      return fluxQuandVue<List<Alerte>>(
        ref.watch(portVisibiliteProvider),
        port.suivre,
        definitive: (Object erreur) => erreur is CapaciteIndisponible,
      ).map(trierAlertes);
    });

/// La capacite « alertes » lue par la coquille et les ecrans : le nombre
/// d'alertes urgentes ouvertes, ou `null` tant que la source ne rend rien
/// (indisponible, en echec, pas encore lue). Jamais deduite d'un role.
final Provider<int?> alertesUrgentesProvider = Provider<int?>((Ref ref) {
  final AsyncValue<List<Alerte>> alertes = ref.watch(alertesProvider);
  if (!alertes.hasValue) {
    return null;
  }
  return alertes.requireValue.where((Alerte a) => a.urgente).length;
});
