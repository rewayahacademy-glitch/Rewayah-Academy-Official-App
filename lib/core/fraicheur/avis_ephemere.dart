// Un avis court en tete de tous les ecrans, qui se retire de lui-meme.
//
// Premier usage (fiche du 27/10/2026, ligne 7) : « Cette classe n'existe
// plus. » quand la classe dont l'ecran est ouvert est supprimee, avant le
// retour a l'accueil du role. Second usage : « Vous avez recu un nouveau
// message. » (`veille_messages.dart`).
//
// PE-D8 (directeur, 19/11/2026) : il ne prend plus sa place dans une colonne
// au-dessus de l'ecran (il poussait toute la page et faisait rater un
// toucher) ; c'est un `AvisFlottant`, pose par-dessus dans `CoucheAvis`, qui
// se ferme seul, par sa croix ou en le glissant vers le haut.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../reseau/service_reseau.dart';
import '../theme/app_mouvement.dart';
import 'avis_flottant.dart';

/// L'avis a montrer, `null` quand il n'y en a aucun.
final NotifierProvider<AvisEphemereControleur, String?> avisEphemereProvider =
    NotifierProvider<AvisEphemereControleur, String?>(
      AvisEphemereControleur.new,
    );

/// Porte l'avis et l'efface apres [AppMouvement.retourLocalMaintien], le
/// temps de maintien d'un retour local.
class AvisEphemereControleur extends Notifier<String?> {
  Timer? _minuteur;

  /// L'icone de l'avis en cours, `null` : le point d'accent.
  IconData? icone;

  @override
  String? build() {
    ref.onDispose(() => _minuteur?.cancel());
    return null;
  }

  /// Montre [message] ; un nouvel avis remplace le precedent et repart pour
  /// la duree entiere.
  void dire(String message, {IconData? icone}) {
    _minuteur?.cancel();
    this.icone = icone;
    state = message;
    _minuteur = Timer(AppMouvement.retourLocalMaintien, effacer);
  }

  /// Retire l'avis.
  void effacer() {
    _minuteur?.cancel();
    _minuteur = null;
    icone = null;
    state = null;
  }
}

/// L'avis flottant : rien tant qu'il n'y a rien a dire.
class BandeauAvisEphemere extends ConsumerWidget {
  /// Cree l'avis.
  const BandeauAvisEphemere({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? avis = ref.watch(avisEphemereProvider);
    // FINITIONS-COQUILLE FIN-01 (directeur, 12/12/2026) : a la coupure du
    // reseau, un avis bref (celui des mises a jour et des messages), au lieu
    // d'un bandeau qui poussait le contenu ; au retour, l'avis part.
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      final AvisEphemereControleur avisCtl = ref.read(
        avisEphemereProvider.notifier,
      );
      if (apres.value ?? false) {
        if (avant?.value != true) {
          avisCtl.dire(t.reseau.coupe, icone: AppIcons.horsLigne.repos);
        }
      } else if (ref.read(avisEphemereProvider) == t.reseau.coupe) {
        avisCtl.effacer();
      }
    });
    return PassageAvis(
      child: avis == null
          ? null
          : AvisFlottant(
              // La cle porte le message : un nouvel avis rejoue l'entree.
              key: ValueKey<String>('avis-ephemere-$avis'),
              message: avis,
              icone: ref.read(avisEphemereProvider.notifier).icone,
              onFermer: ref.read(avisEphemereProvider.notifier).effacer,
            ),
    );
  }
}
