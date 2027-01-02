// Ouvrir le Coran de l'application a une page. Ouvrir ne deplace pas le
// marque-page du lecteur (`ControleurLectureCoran.demander`).
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/coran/pages_depart_sourates.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/suivi/ma_progression.dart';
import '../../core/tc_bibliotheque/capacite_lecture_coran.dart';
import '../../core/tc_coran/etat_lecture_coran.dart';
import 'carte_chemin.dart';

/// L'eleve connecte ; `null` quand la session ne se lit pas : l'accueil garde
/// alors ce qui ne depend pas de lui.
String? eleveConnecte(WidgetRef ref) {
  try {
    return ref.watch(sessionProvider.select((SessionState s) => s.profileId));
  } on Object {
    return null;
  }
}

/// L'enfant connecte dont l'accueil montre le chemin ; `null` tant que le
/// serveur ne rend rien a montrer, ou quand la session ne se lit pas.
String? enfantAvecChemin(WidgetRef ref) {
  final String? soi = eleveConnecte(ref);
  return soi != null &&
          cheminAMontrer(ref.watch(maProgressionProvider(soi)).value)
      ? soi
      : null;
}

/// Les sourates de l'enfant [eleveId], sur son accueil ; « Ouvrir » mene a la
/// page ou commence la prochaine.
class CheminDeLEnfant extends ConsumerWidget {
  /// Cree la carte.
  const CheminDeLEnfant({required this.eleveId, super.key});

  /// L'enfant connecte ([enfantAvecChemin]).
  final String eleveId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CarteChemin.enfant(
    eleveId: eleveId,
    onOuvrir: (SourateDuChemin s) => ouvrirCoranALaPage(
      context,
      ref,
      pageDeDepartDeLaSourate(s.numero) ?? 1,
    ),
  );
}

/// Ouvre le Coran a [page] : dans la barre de l'eleve, ou empile chez le
/// parent, qui revient ainsi a son accueil.
void ouvrirCoranALaPage(BuildContext context, WidgetRef ref, int page) {
  ref.read(lectureCoranProvider.notifier).demander(page);
  final GoRouter routeur = GoRouter.of(context);
  final String chemin = ref.read(cheminLectureCoranProvider);
  if (chemin == Routes.eleveCoran) {
    routeur.go(chemin);
  } else {
    unawaited(routeur.push<void>(chemin));
  }
}
