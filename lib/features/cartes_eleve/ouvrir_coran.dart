// Ouvrir le Coran de l'application a une page. Ouvrir ne deplace pas le
// marque-page du lecteur (`OrigineNavigation.ouverture`).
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
import '../../core/tc_coran/port_navigation_coran.dart';
import 'carte_chemin.dart';

/// Les sourates de l'enfant connecte, sur son accueil ; « Ouvrir » mene a la
/// page ou commence la prochaine. Rien tant que le serveur ne rend rien.
class CheminDeLEnfant extends ConsumerWidget {
  /// Cree la carte, [ecartApres] dessous.
  const CheminDeLEnfant({required this.ecartApres, super.key});

  /// L'ecart sous la carte, quand elle est rendue.
  final Widget ecartApres;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Une session illisible n'ajoute rien a l'accueil.
    final String? soi;
    try {
      soi = ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    } on Object {
      return const SizedBox.shrink();
    }
    if (soi == null ||
        !cheminAMontrer(ref.watch(maProgressionProvider(soi)).value)) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CarteChemin.enfant(
          eleveId: soi,
          onOuvrir: (SourateDuChemin s) => ouvrirCoranALaPage(
            context,
            ref,
            pageDeDepartDeLaSourate(s.numero) ?? 1,
          ),
        ),
        ecartApres,
      ],
    );
  }
}

/// Ouvre le Coran a [page] : dans la barre de l'eleve, ou empile chez le
/// parent, qui revient ainsi a son accueil.
void ouvrirCoranALaPage(BuildContext context, WidgetRef ref, int page) {
  ref
      .read(lectureCoranProvider.notifier)
      .allerA(page, origine: OrigineNavigation.ouverture);
  final GoRouter routeur = GoRouter.of(context);
  final String chemin = ref.read(cheminLectureCoranProvider);
  if (chemin == Routes.eleveCoran) {
    routeur.go(chemin);
  } else {
    unawaited(routeur.push<void>(chemin));
  }
}
