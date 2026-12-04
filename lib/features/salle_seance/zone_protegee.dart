// FERMETURE-15, revue adverse du 04/12 (D) : « le bandeau et le compte a
// rebours ne recouvrent jamais l'en-tete ni le chrono. Placez-les sous
// l'en-tete et n'y deplacez rien d'autre. »
//
// L'en-tete de la salle ([ChromeSeance]) et la zone du chrono ([ZoneChrono])
// se declarent ici, sans rien changer a leur place ni a leur taille. La
// couche de fin de seance ([CoucheFinSeance]) lit le bas de ces zones et pose
// son bandeau dessous. Hors de cette couche, la declaration ne fait rien.

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/app_mouvement.dart';

/// Le registre des zones que la couche de fin de seance ne recouvre jamais.
class RegistreZonesProtegees {
  final Set<BuildContext> _zones = <BuildContext>{};

  void _ajouter(BuildContext zone) => _zones.add(zone);

  void _retirer(BuildContext zone) => _zones.remove(zone);

  /// Arbitrage du pilote du 04/12, 05:20 (b) : au telephone, puis (revue
  /// adverse finale du 04/12, point 5) sur tablette et ordinateur, la
  /// hauteur que le bandeau de fin reserve au-dessus du contenu pendant qu'il
  /// est visible ; 0 sinon. Posee par la couche, lue par [ReserveFinSeance].
  final ValueNotifier<double> reserve = ValueNotifier<double>(0);

  final Set<BuildContext> _reserves = <BuildContext>{};

  /// Vrai quand une [ReserveFinSeance] est posee au-dessus du contenu : le
  /// bandeau peut s'y loger, sans rien recouvrir.
  bool get aUneReserve => _reserves.isNotEmpty;

  /// Le haut, dans le repere de [repere], de la [ReserveFinSeance] posee ;
  /// null sans reserve mesurable.
  double? hautDeLaReserve(RenderBox repere) {
    if (!repere.hasSize) return null;
    for (final BuildContext place in _reserves) {
      final RenderObject? objet = place.findRenderObject();
      if (objet is! RenderBox || !objet.attached || !objet.hasSize) continue;
      return objet.localToGlobal(Offset.zero, ancestor: repere).dy;
    }
    return null;
  }

  /// Appele quand une zone change de taille (revue finale du 04/12, point
  /// 7 : a 1440 en arabe, l'en-tete grandit apres la mesure de la couche ;
  /// le bandeau se reposait sur l'ancien bas). La couche y relance sa
  /// mesure.
  VoidCallback? surChangement;

  /// Le bas le plus bas, dans le repere de [repere], des zones posees dans
  /// la moitie haute de [repere] ; null sans zone mesurable.
  double? basDesZones(RenderBox repere) {
    if (!repere.hasSize) return null;
    double? bas;
    for (final BuildContext zone in _zones) {
      final RenderObject? objet = zone.findRenderObject();
      if (objet is! RenderBox || !objet.attached || !objet.hasSize) continue;
      if (objet.size.isEmpty) continue;
      final Offset haut = objet.localToGlobal(Offset.zero, ancestor: repere);
      if (haut.dy > repere.size.height / 2) continue;
      final double fin = haut.dy + objet.size.height;
      if (bas == null || fin > bas) bas = fin;
    }
    return bas;
  }
}

/// Pose le registre pour le sous-arbre (la couche de fin de seance).
class PorteeZonesProtegees extends InheritedWidget {
  const PorteeZonesProtegees({
    required this.registre,
    required super.child,
    super.key,
  });

  final RegistreZonesProtegees registre;

  static RegistreZonesProtegees? de(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PorteeZonesProtegees>()?.registre;

  @override
  bool updateShouldNotify(PorteeZonesProtegees ancien) =>
      registre != ancien.registre;
}

/// Declare [child] comme zone que la couche de fin ne recouvre pas.
class ZoneProtegee extends StatefulWidget {
  const ZoneProtegee({required this.child, super.key});

  final Widget child;

  @override
  State<ZoneProtegee> createState() => _ZoneProtegeeEtat();
}

class _ZoneProtegeeEtat extends State<ZoneProtegee> {
  RegistreZonesProtegees? _registre;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final RegistreZonesProtegees? registre = PorteeZonesProtegees.de(context);
    if (registre == _registre) return;
    _registre?._retirer(context);
    _registre = registre?.._ajouter(context);
  }

  @override
  void dispose() {
    _registre?._retirer(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SignaleTaille(
    surTaille: () => _registre?.surChangement?.call(),
    child: widget.child,
  );
}

/// Signale chaque changement de taille de son enfant, sans rien changer a
/// sa place ni a sa taille.
class SignaleTaille extends SingleChildRenderObjectWidget {
  const SignaleTaille({required this.surTaille, super.child, super.key});

  final VoidCallback surTaille;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenduSignaleTaille(surTaille);

  @override
  void updateRenderObject(
    BuildContext context,
    RenduSignaleTaille renderObject,
  ) {
    renderObject.surTaille = surTaille;
  }
}

/// Le rendu de [SignaleTaille].
class RenduSignaleTaille extends RenderProxyBox {
  RenduSignaleTaille(this.surTaille);

  VoidCallback surTaille;
  Size? _avant;

  @override
  void performLayout() {
    super.performLayout();
    if (size != _avant) {
      _avant = size;
      surTaille();
    }
  }
}

/// Arbitrage du pilote du 04/12, 05:20 (b) : sous l'en-tete de la salle, la
/// place que le bandeau de fin reserve au telephone pendant qu'il est
/// visible ; revue adverse finale du 04/12 (point 5) : sur ordinateur aussi,
/// sous l'en-tete ou en tete de la colonne du contenu ([SalleOrdinateur]) ; elle s'ouvre et se ferme en douceur ([AppMouvement], zero si les
/// animations sont reduites). Hors de la couche de fin, ou a 0, elle ne prend
/// aucune place.
class ReserveFinSeance extends StatefulWidget {
  const ReserveFinSeance({super.key});

  @override
  State<ReserveFinSeance> createState() => _ReserveFinSeanceEtat();
}

class _ReserveFinSeanceEtat extends State<ReserveFinSeance> {
  RegistreZonesProtegees? _registre;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final RegistreZonesProtegees? registre = PorteeZonesProtegees.de(context);
    if (registre == _registre) return;
    _registre?._reserves.remove(context);
    _registre = registre;
    registre?._reserves.add(context);
  }

  @override
  void dispose() {
    _registre?._reserves.remove(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RegistreZonesProtegees? registre = _registre;
    if (registre == null) return const SizedBox.shrink();
    return ValueListenableBuilder<double>(
      valueListenable: registre.reserve,
      builder: (BuildContext context, double hauteur, Widget? _) =>
          AnimatedContainer(
            key: const ValueKey<String>('reserve-fin-seance'),
            height: hauteur,
            duration: AppMouvement.duree(
              context,
              hauteur > 0
                  ? AppMouvement.deplacementEntree
                  : AppMouvement.deplacementSortie,
            ),
            curve: hauteur > 0 ? AppMouvement.entree : AppMouvement.sortie,
          ),
    );
  }
}
