// GESTION-ELEVES (CONTRAT-V1 §4.4) : la garde d'une page de la gestion des
// eleves. Sans la capacite exigee, la page ne s'ouvre pas : retour a `/admin`.
// Ce n'est qu'une commodite de navigation : la barriere est le serveur (chaque
// lecture et chaque geste verifie la capacite).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../router/routes.dart';
import '../widgets/page_shell.dart';
import '../widgets/skeleton.dart';
import 'capacites_direction.dart';
import 'capacites_effectives.dart';

/// Montre [child] a qui a [capacite], renvoie les autres a `/admin`.
class GardeCapacite extends ConsumerStatefulWidget {
  /// Cree la garde.
  const GardeCapacite({required this.capacite, required this.child, super.key});

  /// La capacite exigee.
  final CapaciteDirection capacite;

  /// La page.
  final Widget child;

  @override
  ConsumerState<GardeCapacite> createState() => _EtatGardeCapacite();
}

class _EtatGardeCapacite extends ConsumerState<GardeCapacite> {
  bool _renvoye = false;

  void _renvoyer() {
    if (_renvoye) return;
    _renvoye = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) GoRouter.of(context).go(Routes.admin);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CapacitesDirection> lecture = ref.watch(
      capacitesEffectivesProvider,
    );
    if (lecture.hasValue) {
      if (lecture.requireValue.a(widget.capacite)) return widget.child;
      _renvoyer();
      return const SizedBox.shrink();
    }
    if (lecture.hasError) {
      // Sans reponse du serveur, aucune capacite : on ne montre rien de plus.
      _renvoyer();
      return const SizedBox.shrink();
    }
    // Capacites en lecture : la page garde sa coque (fil, retour) et son
    // squelette ; rien du contenu n'est montre avant la reponse.
    return const PageShell(child: Skeleton.liste(lignes: 4));
  }
}
