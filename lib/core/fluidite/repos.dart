import 'package:flutter/scheduler.dart';

import '../theme/app_mouvement.dart';

/// Attend un moment ou l'ecran n'anime rien, [essais] fois [pas] au plus.
///
/// `scheduleTask(Priority.idle)` ne convient pas : tant qu'une animation
/// tourne, Flutter le redemande sans pause. Sur un ecran dont la lumiere
/// respire sans fin, l'attente ne finissait jamais et occupait le processeur
/// du telephone.
Future<void> attendreLeRepos({
  Duration pas = AppMouvement.reposApresDefilement,
  int essais = 12,
}) async {
  for (int i = 0; i < essais; i++) {
    if (SchedulerBinding.instance.transientCallbackCount == 0) return;
    await Future<void>.delayed(pas);
  }
}
