// Mes classes : « Rejoindre » parait a l'ouverture exacte de la salle, sans
// recharger, et « En direct » a T0, la fin a la fin.
//
// Le battement d'une minute de la Journee n'etait pas aligne : pose a 14:00:40,
// il ne voyait 14:40 qu'a 14:40:40. Ce minuteur se rearme a chaque passage sur
// la prochaine bascule connue (ouverture, debut, fin, fin de grace) ou, a
// defaut, sur la prochaine minute pleine, pour que le compte a rebours avance.
// Un seul `Timer` a la fois, jamais un battement a la seconde.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../controle/service_controle.dart' show graceApresFin;
import '../video/pre_vol.dart' show seuilEntreeSalle, seuilOuvertureSalle;

/// Les instants ou l'etat d'une seance change : ouverture de la salle (le
/// seuil unique [seuilOuvertureSalle]), debut, fin prevue, fin de la grace.
///
/// [grace] est le depassement de la Classe (S08), ou le repli de core.
List<DateTime> basculesSeance(
  DateTime debut,
  DateTime fin, {
  Duration grace = graceApresFin,
}) => <DateTime>[
  debut.subtract(seuilOuvertureSalle),
  debut,
  fin,
  fin.add(grace),
];

/// L'entree dans la salle a T-5 ([seuilEntreeSalle]), une heure du SERVEUR : le
/// bouton passe de « Essayer la camera et le micro » a « Rejoindre la salle » a
/// l'instant exact. A donner a [CadenceSeance.entreesServeur], qui la convertit
/// a chaque armement par `ancre.a()`. Pour les ecrans qui ne font que se
/// redessiner aux bascules (Journee, Mes classes, halo) : un ecran qui RELIT a
/// chaque bascule ne la prend pas (consigne 29).
DateTime entreeSeance(DateTime debut) => debut.subtract(seuilEntreeSalle);

/// L'heure du serveur a l'instant `appareil` de l'appareil (`ancre.a()`), ou
/// `null` quand elle ne se lit pas.
typedef HeureServeur = DateTime? Function(DateTime appareil);

/// La minute pleine qui suit [instant].
///
/// Chaque ecran qui attend T-5 se reveille aux minutes pleines de l'heure du
/// SERVEUR (`ancre.a()`), la meme grille pour tous (Journee, Mes classes, halo,
/// Accueil, Classe du tuteur, avant-salle). T-5 tombe sur cette grille ; une
/// horloge de l'appareil remise a l'heure apres la mesure est donc vue par tous
/// les ecrans au meme reveil, et ils basculent ensemble.
DateTime prochaineMinutePleine(DateTime instant) => DateTime.utc(
  instant.year,
  instant.month,
  instant.day,
  instant.hour,
  instant.minute,
).add(const Duration(minutes: 1));

/// Reconstruit [constructeur] a la prochaine bascule de [instants] et a chaque
/// minute pleine, avec l'heure lue par [lire].
class CadenceSeance extends StatefulWidget {
  /// Cree le minuteur.
  const CadenceSeance({
    required this.lire,
    required this.constructeur,
    this.instants = const <DateTime>[],
    this.entreesServeur = const <DateTime>[],
    this.heureServeur,
    super.key,
  });

  /// L'horloge (`DateTime.now` en production, simulee dans les tests).
  final DateTime Function() lire;

  /// Les bascules a voir a l'instant exact (voir [basculesSeance]).
  final List<DateTime> instants;

  /// Des bascules a l'heure du SERVEUR (voir [entreeSeance]) : comparees a
  /// [heureServeur] a chaque armement du minuteur, jamais converties une fois
  /// pour toutes.
  final List<DateTime> entreesServeur;

  /// L'heure du serveur (`ancre.a()`). Donnee, le minuteur se reveille aux
  /// minutes pleines du SERVEUR ([prochaineMinutePleine]) et non plus de
  /// l'appareil. `null`, ou une lecture qui rend `null` : [entreesServeur] ne
  /// s'arment pas, l'ecran garde « Essayer ».
  final HeureServeur? heureServeur;

  /// L'ecran, a l'heure donnee.
  final Widget Function(DateTime maintenant) constructeur;

  @override
  State<CadenceSeance> createState() => _CadenceSeanceEtat();
}

class _CadenceSeanceEtat extends State<CadenceSeance> with CadenceSeanceEtat {
  @override
  DateTime lireCadence() => widget.lire();

  @override
  void initState() {
    super.initState();
    suivreBascules(
      widget.instants,
      serveur: widget.entreesServeur,
      heureServeur: widget.heureServeur,
    );
  }

  @override
  void didUpdateWidget(CadenceSeance ancien) {
    super.didUpdateWidget(ancien);
    // L'heure du serveur vient d'arriver, ou d'etre relue : l'ecran la montre
    // tout de suite, pas a la minute suivante.
    if (!identical(ancien.lire, widget.lire)) relireCadence();
    suivreBascules(
      widget.instants,
      serveur: widget.entreesServeur,
      heureServeur: widget.heureServeur,
    );
  }

  @override
  Widget build(BuildContext context) => widget.constructeur(maintenantCadence);
}

/// Le minuteur de [CadenceSeance], pour un ecran qui porte lui-meme l'heure
/// (un `ConsumerState` dont les lectures doivent rester dans son `build`).
/// [maintenantCadence] avance a la prochaine bascule donnee a
/// [suivreBascules] et a chaque minute pleine ; un seul `Timer` a la fois.
mixin CadenceSeanceEtat<T extends StatefulWidget> on State<T> {
  Timer? _minuteurCadence;
  List<DateTime> _instantsCadence = const <DateTime>[];
  List<DateTime> _serveurCadence = const <DateTime>[];
  HeureServeur? _heureServeur;
  bool _armeCadence = false;

  /// L'horloge (`DateTime.now` en production, simulee dans les tests).
  DateTime lireCadence();

  /// L'heure de la derniere bascule ou minute vue.
  late DateTime maintenantCadence = lireCadence();

  /// Les bascules a voir a l'instant exact. Sans effet si elles n'ont pas
  /// change : peut s'appeler a chaque `build`.
  ///
  /// [serveur] : des bascules a l'heure du serveur, lues par [heureServeur]
  /// a chaque armement (voir [CadenceSeance.entreesServeur]).
  void suivreBascules(
    List<DateTime> instants, {
    List<DateTime> serveur = const <DateTime>[],
    HeureServeur? heureServeur,
  }) {
    if (_armeCadence &&
        _memes(instants, _instantsCadence) &&
        _memes(serveur, _serveurCadence) &&
        identical(heureServeur, _heureServeur)) {
      return;
    }
    _instantsCadence = List<DateTime>.of(instants);
    _serveurCadence = List<DateTime>.of(serveur);
    _heureServeur = heureServeur;
    _armeCadence = true;
    _armer();
  }

  /// L'horloge a change : l'heure se relit, et le minuteur se rearme sur elle.
  void relireCadence() {
    maintenantCadence = lireCadence();
    if (_armeCadence) _armer();
  }

  static bool _memes(List<DateTime> a, List<DateTime> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (!a[i].isAtSameMomentAs(b[i])) return false;
    }
    return true;
  }

  void _armer() {
    _minuteurCadence?.cancel();
    final DateTime m = lireCadence();
    final DateTime? serveur = _heureServeur?.call(m)?.toUtc();
    // Sans heure du serveur, les minutes pleines de l'appareil ; avec, celles
    // du serveur, en heure de l'appareil (la grille commune a tous les
    // ecrans), et T-5 lu a l'heure du serveur.
    DateTime prochain = serveur == null
        ? DateTime(
            m.year,
            m.month,
            m.day,
            m.hour,
            m.minute,
          ).add(const Duration(minutes: 1))
        : m.add(prochaineMinutePleine(serveur).difference(serveur));
    for (final DateTime i in <DateTime>[
      ..._instantsCadence,
      if (serveur != null)
        for (final DateTime s in _serveurCadence)
          m.add(s.toUtc().difference(serveur)),
    ]) {
      if (i.isAfter(m) && i.isBefore(prochain)) prochain = i;
    }
    _minuteurCadence = Timer(prochain.difference(m), () {
      if (!mounted) return;
      setState(() => maintenantCadence = lireCadence());
      _armer();
    });
  }

  @override
  void dispose() {
    _minuteurCadence?.cancel();
    super.dispose();
  }
}
