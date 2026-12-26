// La salle ouvre a T-5 a l'heure du SERVEUR. Les ecrans qui ne se refont qu'a
// un battement (30 s pour la coquille du tuteur, la minute pour la Journee)
// passent ici de « Essayer la camera et le micro » a « Rejoindre la salle » a
// l'instant exact : un seul minuteur, regle sur l'ancre serveur deja mesuree.
// Aucune lecture ajoutee : l'ancre est celle que lisent deja la coquille et
// l'avant-salle. Sans ancre, rien ne bascule : l'ecran garde « Essayer »
// (aucune entree affirmee sur l'horloge de l'appareil).

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/seance_famille/port_seances_famille.dart';
import '../../core/tc_horloge/cadence_seance.dart'
    show HeureServeur, prochaineMinutePleine;
import '../../core/video/pre_vol.dart' show seuilEntreeSalle;
import 'ancre_horloge_serveur.dart';
import 'salle_rejoignable.dart';

/// L'heure du serveur a cet instant, lue dans l'ancre deja mesuree (heure du
/// serveur plus le temps ecoule depuis sa reception), ou `null` sans ancre.
DateTime? heureServeurDepuisAncre(WidgetRef ref) => ref
    .read(ancreServeurMesureeProvider)
    .value
    ?.a(ref.read(horlogeAppareilProvider)());

/// L'heure du serveur a l'instant [appareil] de l'appareil : `ancre.a()`,
/// la seule voie (arbitrage du pilote, 04/12/2026, point 1 : jamais un
/// ecart « serveur moins appareil » ajoute a l'horloge). `null` sans ancre.
DateTime? serveurAuMoment(AncreServeur? ancre, DateTime appareil) =>
    ancre?.a(appareil).toUtc();

/// La lecture a donner a `CadenceSeance.heureServeur` : `ancre.a()`. La meme
/// ancre donne la meme fonction tant qu'elle n'est pas remesuree (le minuteur
/// ne se rearme pas a chaque construction). `null` sans ancre.
HeureServeur? heureServeurParAncre(AncreServeur? ancre) => ancre == null
    ? null
    : _lectures[ancre] ??= (DateTime a) => serveurAuMoment(ancre, a);

final Expando<HeureServeur> _lectures = Expando<HeureServeur>();

/// Comme [heureServeurParAncre], pour un ecran dont l'horloge est deja a
/// l'heure du serveur : la corriger deux fois la fausserait. Une fonction par
/// ancre, pour que le minuteur se rearme quand elle change.
HeureServeur? heureDejaServeur(AncreServeur? ancre) => ancre == null
    ? null
    : _dejaServeur[ancre] ??= (DateTime maintenant) => maintenant.toUtc();

final Expando<HeureServeur> _dejaServeur = Expando<HeureServeur>();

/// Les eleves [eleveIds] : leur ecran se refait a T-5 pile de leur prochaine
/// seance (Accueil famille, Classe du tuteur, halo du foyer). Le debut est
/// celui que l'ecran affiche deja (seance du foyer, horloge de la Classe,
/// prochaine seance) : aucune lecture ajoutee.
class BasculeEntreeEleves extends ConsumerWidget {
  /// Cree la bascule.
  const BasculeEntreeEleves({
    required this.eleveIds,
    required this.maintenantServeurUtc,
    required this.constructeur,
    super.key,
  });

  /// Les eleves dont la seance compte.
  final List<String> eleveIds;

  /// L'instant serveur donne par l'ecran (ancre), ou `null`.
  final DateTime? maintenantServeurUtc;

  /// L'ecran, a l'instant donne.
  final Widget Function(DateTime? maintenant) constructeur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<DateTime> bascules = <DateTime>[
      for (final String eleveId in eleveIds)
        if (_debut(ref, eleveId) case final DateTime debut)
          debut.toUtc().subtract(seuilEntreeSalle),
    ];
    return MaintenantABascule(
      maintenantServeurUtc: maintenantServeurUtc,
      // L'instant de l'ecran peut dater de son dernier battement (30 s) :
      // le minuteur se regle sur l'heure du serveur de cet instant-ci.
      lireMaintenant: () => heureServeurDepuisAncre(ref),
      bascules: bascules,
      constructeur: constructeur,
    );
  }

  DateTime? _debut(WidgetRef ref, String eleveId) {
    final SalleDeLEleve salle = ref.watch(
      salleDeLEleveProvider((
        eleveId: eleveId,
        maintenantServeurUtc: maintenantServeurUtc,
      )),
    );
    return salle.seance?.debutUtc ??
        salle.horlogeClasse?.debutUtc ??
        ref.watch(prochaineSeanceProvider(eleveId)).value?.debutUtc;
  }
}

/// Un instant serveur avance a ses [bascules] exactes : un seul minuteur, la
/// prochaine bascule apres [maintenantServeurUtc] ; a son heure, [constructeur]
/// recoit l'instant de la bascule. Un nouvel instant venu du parent remplace
/// la bascule vue.
class MaintenantABascule extends StatefulWidget {
  /// Cree le minuteur de bascule.
  const MaintenantABascule({
    required this.maintenantServeurUtc,
    required this.bascules,
    required this.constructeur,
    super.key,
    this.lireMaintenant,
  });

  /// L'instant serveur donne par l'ecran (ancre), ou `null`.
  final DateTime? maintenantServeurUtc;

  /// L'heure du serveur a l'instant ou le minuteur s'arme, quand elle se lit
  /// (ancre et temps ecoule depuis sa reception) : [maintenantServeurUtc] peut
  /// dater de quelques secondes. `null` : on s'en tient a l'instant donne.
  final DateTime? Function()? lireMaintenant;

  /// Les instants serveur ou l'etat change.
  final List<DateTime> bascules;

  /// L'ecran, a l'instant donne.
  final Widget Function(DateTime? maintenant) constructeur;

  @override
  State<MaintenantABascule> createState() => _MaintenantABasculeEtat();
}

class _MaintenantABasculeEtat extends State<MaintenantABascule> {
  Timer? _minuteur;
  DateTime? _vue;

  DateTime? get _maintenant {
    final DateTime? parent = widget.maintenantServeurUtc;
    final DateTime? vue = _vue;
    if (parent == null) return null;
    return vue != null && vue.isAfter(parent) ? vue : parent;
  }

  @override
  void initState() {
    super.initState();
    _armer();
  }

  @override
  void didUpdateWidget(MaintenantABascule ancien) {
    super.didUpdateWidget(ancien);
    _armer();
  }

  void _armer() {
    _minuteur?.cancel();
    final DateTime? m = _maintenant;
    if (m == null) return;
    DateTime? prochaine;
    for (final DateTime b in widget.bascules) {
      if (b.isAfter(m) && (prochaine == null || b.isBefore(prochaine))) {
        prochaine = b;
      }
    }
    if (prochaine == null) return;
    final DateTime cible = prochaine;
    final DateTime? lu = widget.lireMaintenant?.call();
    final DateTime depuis = lu ?? m;
    // Avec l'heure du serveur lue, un reveil a chaque minute pleine du
    // serveur (la grille commune a tous les ecrans, `prochaineMinutePleine`) :
    // une horloge de l'appareil remise a l'heure se voit au meme reveil que
    // la Journee, le halo et l'avant-salle.
    final DateTime reveil =
        lu != null && prochaineMinutePleine(lu).isBefore(cible)
        ? prochaineMinutePleine(lu)
        : cible;
    final Duration attente = reveil.difference(depuis);
    _minuteur = Timer(attente.isNegative ? Duration.zero : attente, () {
      if (!mounted) return;
      // Le minuteur de la bascule fait foi ; un reveil de minute relit
      // l'heure du serveur.
      final DateTime? relu = reveil == cible
          ? null
          : widget.lireMaintenant?.call();
      if (reveil == cible || (relu != null && !relu.isBefore(cible))) {
        setState(() => _vue = cible);
      }
      _armer();
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.constructeur(_maintenant);
}
