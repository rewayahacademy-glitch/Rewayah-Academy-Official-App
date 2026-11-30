// VT-F (30/11/2026) : a l'Accueil du tuteur, la carte de l'enfant sans classe
// mene a l'ecran « Choisir la classe ». Elle REMPLACE `carte_horaire.dart`
// (supprime) : aucune lecture reseau, aucune decision ; l'ecran de la vitrine
// lit et dit tout. Elle disparait des qu'une demande vit pour cet enfant (la
// barre de suivi de l'attente prend le relais).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/attente_classe/modele_attente.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bento_tile.dart';
import '../parcours_offres/libelles_parcours.dart';

/// La carte « Choisir la classe » de l'enfant choisi, a l'Accueil du tuteur.
class CarteChoisirClasse extends ConsumerWidget {
  /// Cree la carte de [apprenant], dont l'etape est « Horaire a choisir ».
  const CarteChoisirClasse({required this.apprenant, super.key});

  /// L'apprenant.
  final ParcoursApprenant apprenant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<SuiviAttente> suivis =
        ref.watch(suivisAttenteProvider).value ?? const <SuiviAttente>[];
    // Une demande vit deja pour cet enfant : la barre de suivi le dit.
    if (suivis.any((SuiviAttente s) => s.eleveId == apprenant.eleveId)) {
      return const SizedBox.shrink();
    }
    final TextTheme textes = Theme.of(context).textTheme;
    return BentoTile(
      key: const ValueKey<String>('carte-choisir-classe'),
      contourFort: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(apprenant.prenom, style: textes.bodySmall),
          Ecart.vXs,
          Text(t.vitrine.titre, style: textes.titleMedium),
          Ecart.vSm,
          Text(
            detailEtape(
              EtapeParcours.horaireAChoisir,
              prenom: apprenant.prenom,
              minimumLancement: null,
            ),
            style: textes.bodyMedium,
          ),
          Ecart.vMd,
          ActionPrincipale(
            libelle: t.vitrine.titre,
            affirmee: true,
            onPress: () =>
                GoRouter.of(context).go(Routes.parcoursPour(apprenant.eleveId)),
          ),
        ],
      ),
    );
  }
}
