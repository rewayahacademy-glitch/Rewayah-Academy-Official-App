import 'port_etat_partage_persistant.dart';
import 'shared_content_state.dart';

/// Le double local de [PortEtatPartagePersistant], en memoire du processus.
///
///
/// Ce qu'il reproduit fidelement, et c'est tout ce qu'on lui demande : **le
/// refus d'une revision qui ne progresse pas**. C'est la contrainte que la base
/// devra tenir, et l'ecrire ici permet de tester des maintenant le comportement
/// de l'appelant quand il perd une course.
class EtatPartageMemoire implements PortEtatPartagePersistant {
  /// Cree un magasin vide.
  EtatPartageMemoire();

  final Map<String, SharedContentState> _parSeance =
      <String, SharedContentState>{};

  /// Le nombre d'ecritures acceptees, pour les tests d'ordre d'appel.
  int ecritures = 0;

  @override
  Future<SharedContentState?> lire(String sessionId) async =>
      _parSeance[sessionId];

  @override
  Future<SharedContentState> enregistrer(SharedContentState etat) async {
    final SharedContentState? stocke = _parSeance[etat.sessionId];
    if (stocke != null && etat.revision <= stocke.revision) {
      throw EchecEtatPartage(
        MotifEchecEtatPartage.revisionObsolete,
        revisionStockee: stocke.revision,
      );
    }
    _parSeance[etat.sessionId] = etat;
    ecritures++;
    return etat;
  }

  @override
  Future<void> effacer(String sessionId) async {
    _parSeance.remove(sessionId);
  }
}
