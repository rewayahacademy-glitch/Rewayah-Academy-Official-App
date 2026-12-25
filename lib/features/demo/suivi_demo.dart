// Le suivi de la demonstration : des cours fictifs, aucun appel serveur.

import '../../core/planning/service_planning.dart' show Seance;
import '../../core/suivi/service_suivi.dart';
import '../../core/tc_horloge/mon_horloge.dart';

/// Le suivi fictif : les cours [finis], ou l'echec [erreur] (reseau coupe).
class SuiviDemo implements ServiceSuivi {
  /// Cree le suivi.
  const SuiviDemo({this.finis = const <CoursFini>[], this.erreur});

  /// Les cours finis, dans n'importe quel ordre. Un cours sans eleve est celui
  /// de la personne qui regarde.
  final List<CoursFini> finis;

  /// Ce que chaque lecture leve, ou nul.
  final Error? erreur;

  List<CoursFini> _de(String eleveId) {
    if (erreur case final Error e) throw e;
    return <CoursFini>[
      for (final CoursFini c in finis)
        if (c.seance.eleveId.isEmpty || c.seance.eleveId == eleveId) c,
    ]..sort(
      (CoursFini a, CoursFini b) => a.seance.debut.compareTo(b.seance.debut),
    );
  }

  @override
  Future<MoisDeCours> mois(CleMoisDeCours cle) async {
    final List<CoursFini> siens = _de(cle.eleveId);
    return MoisDeCours(
      premier: siens.firstOrNull?.seance.debut,
      dernier: siens.lastOrNull?.seance.debut,
      cours: <CoursFini>[
        for (final CoursFini c in siens)
          if (chezMoi(c.seance.debut) case final DateTime d
              when d.year == cle.annee && d.month == cle.mois)
            c,
      ],
    );
  }

  @override
  Future<Map<String, int>> nombres() async {
    if (erreur case final Error e) throw e;
    final Map<String, int> n = <String, int>{};
    for (final CoursFini c in finis) {
      n.update(c.seance.eleveId, (int v) => v + 1, ifAbsent: () => 1);
    }
    return n;
  }

  @override
  Future<Seance?> derniere(String eleveId) async =>
      _de(eleveId).lastOrNull?.seance;

  @override
  Future<CoursFini?> cours(String seanceId, {String? eleveId}) async {
    if (erreur case final Error e) throw e;
    return finis.where((CoursFini c) => c.seance.id == seanceId).firstOrNull;
  }
}
