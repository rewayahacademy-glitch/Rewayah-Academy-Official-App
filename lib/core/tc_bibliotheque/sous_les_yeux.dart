// Quand un document ouvert quitte les yeux de la personne, et quand elle le
// retrouve : une autre application, un autre onglet de l'academie, une page posee
// par-dessus. L'onglet « Apprendre » de l'eleve garde le Coran ouvert derriere les
// autres (`StatefulShellRoute.indexedStack`) : y revenir, c'est l'ouvrir de
// nouveau.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Un document qui sait quand on ne le voit plus, et quand on le retrouve.
mixin SousLesYeux<T extends StatefulWidget> on State<T> {
  late final AppLifecycleListener _cycle;
  bool _applicationLa = true;

  /// Coupe quand la page est montee sans etre montree.
  ValueListenable<TickerModeData>? _scene;
  bool _vu = true;

  /// Ce qui s'est appris pendant qu'on ne le voyait pas, dans l'ordre.
  final List<VoidCallback> _auRetour = <VoidCallback>[];

  /// La personne ne le voit plus : ce qu'elle lisait se garde.
  @protected
  void surQuitte();

  /// Elle le retrouve : c'est une nouvelle ouverture.
  @protected
  void surRetrouve();

  /// Montre quelque chose a la personne : maintenant, ou quand elle retrouve le
  /// document. Une page proposee derriere un autre onglet n'a ete vue de personne.
  @protected
  void montrer(VoidCallback geste) => _vu ? geste() : _auRetour.add(geste);

  @override
  void initState() {
    super.initState();
    _cycle = AppLifecycleListener(
      onHide: () => _regarder(applicationLa: false),
      onShow: () => _regarder(applicationLa: true),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ValueListenable<TickerModeData> scene = TickerMode.getValuesNotifier(
      context,
    );
    if (identical(scene, _scene)) return;
    _scene?.removeListener(_surScene);
    _scene = scene..addListener(_surScene);
    _surScene();
  }

  @override
  void dispose() {
    _cycle.dispose();
    _scene?.removeListener(_surScene);
    super.dispose();
  }

  /// La scene change pendant une construction : on attend qu'elle ait fini.
  void _surScene() => scheduleMicrotask(_regarder);

  void _regarder({bool? applicationLa}) {
    _applicationLa = applicationLa ?? _applicationLa;
    final bool vu = _applicationLa && (_scene?.value.enabled ?? true);
    if (!mounted || vu == _vu) return;
    _vu = vu;
    if (!vu) return surQuitte();
    surRetrouve();
    final List<VoidCallback> appris = _auRetour.toList();
    _auRetour.clear();
    for (final VoidCallback geste in appris) {
      geste();
    }
  }
}
