// ALERTE-1 : la source des alertes de la direction, port neutre.
//
// N1 (02/11/2026) : premiere source reelle, les signalements des enseignants
// (`alertes_supabase.dart`), relus une fois par minute. Restent a faire : les
// autres sources (classe sans enseignant, paiement echu...), le temps reel et
// une page qui traite un signalement. Les besoins
// sont consignes dans `docs/current/DASH_STRATEGIE.md`, section 5 bis :
// gravite et lecture triee (DASH-BR-03), temps reel par profil sous RLS
// (DASH-BR-04), Web Push puis natif (DASH-BR-05), delai mesure (DASH-BR-06).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';
import '../communications/visibilite_onglet.dart';
import 'alerte.dart';

/// Les alertes ouvertes du profil connecte, suivies en continu.
///
/// Un flux et non une lecture : une alerte qui arrive (Supabase Realtime,
/// canal par profil sous RLS, DASH-BR-04) s'affiche sans recharger. Une
/// alerte traitee sort du flux ; le traitement se fait sur sa page.
abstract interface class PortAlertes {
  /// Chaque emission est la liste COMPLETE des alertes ouvertes.
  Stream<List<Alerte>> suivre();
}

/// La source tant qu'aucune n'existe (DASH-BR-03) : « indisponible », jamais
/// une liste vide qui ferait croire que rien n'attend.
class AlertesIndisponibles implements PortAlertes {
  /// Cree l'implementation.
  const AlertesIndisponibles();

  /// Ce qui manque.
  static const String dependance = 'DASH-BR-03';

  @override
  Stream<List<Alerte>> suivre() =>
      Stream<List<Alerte>>.error(const CapaciteIndisponible(dependance));
}

/// La source par defaut, indisponible. Application reelle (N1, 02/11/2026) :
/// `AlertesSupabase` (signalements des enseignants), surchargee dans
/// `main.dart` ; demonstration admin : `AlertesDemo`.
final Provider<PortAlertes> portAlertesProvider = Provider<PortAlertes>(
  (Ref ref) => const AlertesIndisponibles(),
);

/// Les alertes ouvertes, dans l'ordre de lecture ([trierAlertes]).
///
/// PERF-C (29/11/2026) : suivies seulement quand l'application est vue
/// ([fluxQuandVue]). En production, le 29/11, un onglet du bureau laisse
/// ouvert relisait les signalements une fois par minute toute la nuit (1 638
/// lectures en 24 h, 60 par heure sans personne devant). Cachee, la source
/// cesse de relire ; au retour, elle relit tout de suite. Une source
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
