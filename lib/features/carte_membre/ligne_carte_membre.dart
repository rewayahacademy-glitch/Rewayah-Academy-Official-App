// L'entree de la carte de membre : une ligne du Compte ou de la fiche d'un
// enfant, un lien dans le dossier que tient la direction. Elle n'est montree que
// si le serveur rend une carte pour cette personne : ni candidat, ni famille en
// attente, ni lecteur sans droit ne voient une entree qui ne mene a rien.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/carte_membre.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';

/// La cle de la ligne, pour les tests.
const Key cleLigneCarteMembre = ValueKey<String>('ligne-carte-membre');

bool _aUneCarte(WidgetRef ref, String? personneId) =>
    ref.watch(cartesMembreProvider(personneId)).value?.places.isNotEmpty ??
    false;

/// « Ma carte de membre » (sans [personneId]) ou « Carte de membre » de la
/// personne ; `null` quand il n'y a rien a ouvrir.
LigneRubrique? ligneCarteMembre(
  WidgetRef ref, {
  required VoidCallback onPress,
  String? personneId,
}) {
  if (!_aUneCarte(ref, personneId)) return null;
  final k = t.carteMembre;
  return LigneRubrique(
    cle: cleLigneCarteMembre,
    icone: AppIcons.dossiers,
    libelle: personneId == null ? k.ligne : k.lignePersonne,
    legende: personneId == null ? k.ligneDetail : k.lignePersonneDetail,
    onPress: onPress,
  );
}

/// La meme ligne, seule dans son groupe, precedee de son ecart (« Mon espace » de
/// l'Interface guidee) ; rien quand il n'y a rien a ouvrir.
class RubriqueCarteMembre extends ConsumerWidget {
  /// Cree la rubrique.
  const RubriqueCarteMembre({required this.onOuvrir, super.key});

  /// Ouvre la carte.
  final VoidCallback onOuvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LigneRubrique? ligne = ligneCarteMembre(ref, onPress: onOuvrir);
    return ligne == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.section),
            child: GroupeReglages(lignes: <LigneRubrique>[ligne]),
          );
  }
}

/// Le lien « Carte de membre » d'un dossier de la direction, precede de son
/// ecart ; rien quand il n'y a rien a ouvrir.
class LienCarteMembre extends ConsumerWidget {
  /// Cree le lien.
  const LienCarteMembre({
    required this.personneId,
    required this.onPress,
    super.key,
  });

  /// La personne du dossier.
  final String personneId;

  /// Ouvre la carte.
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _aUneCarte(ref, personneId)
      ? Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: LienFleche(
            key: cleLigneCarteMembre,
            libelle: t.carteMembre.lignePersonne,
            alignerEnDebut: true,
            onPress: onPress,
          ),
        )
      : const SizedBox.shrink();
}
