// NOS-ENSEIGNANTS : l'entree de la page, une ligne du Compte (« Mon espace »),
// seulement pour qui peut la lire (tuteur, eleve, direction). La meme ligne dans
// le Compte du tuteur et dans le portail commun.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:go_router/go_router.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/etat_routeur_sur.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import 'port_nos_enseignants.dart';
import 'routes_nos_enseignants.dart';

/// La cle de la ligne « Nos enseignants » du Compte.
const Key cleLigneNosEnseignants = ValueKey<String>('compte-nos-enseignants');

/// La ligne « Nos enseignants », qui ouvre [chemin] ; `null` pour qui ne peut
/// pas lire la page (aucune ligne qui menerait a un refus).
LigneRubrique? ligneNosEnseignants(
  BuildContext context,
  WidgetRef ref, {
  required String chemin,
}) => ref.watch(peutOuvrirNosEnseignantsProvider)
    ? LigneRubrique(
        cle: cleLigneNosEnseignants,
        icone: AppIcons.personne,
        libelle: t.nosEnseignants.ligne,
        legende: t.nosEnseignants.ligneDetail,
        onPress: () => unawaited(GoRouter.of(context).push(chemin)),
      )
    : null;

// NOS-ENSEIGNANTS-VISIBLE (directeur, 14/12/2026 : « la liste, elle est
// cachée dans les paramètres […] il faut mettre un lien ou bien un bouton sur
// un écran visible. Par exemple, sur les étapes de la demande ») : le lien
// « Nos enseignants » posé dans les étapes de la demande (choix de l'heure,
// places, demande envoyée, récapitulatif) et dans le suivi de la demande.
//
// La page ne bouge pas : la ligne du Compte reste. Le lien l'ouvre par-dessus
// l'écran courant (push, jamais go) : le retour dépile et retrouve l'étape
// telle qu'elle était. Il n'est rendu que pour qui peut lire la page
// ([peutOuvrirNosEnseignantsProvider]) : aucun lien qui mènerait à un refus.

/// La clé du lien « Nos enseignants » des étapes de la demande (posée sur le
/// lien rendu, jamais sur un lien absent).
const Key cleLienNosEnseignants = ValueKey<String>('lien-nos-enseignants');

/// Ouvre « Nos enseignants » par-dessus l'écran de [context] (push). Sous
/// `/tuteur`, la liste de la branche Compte du tuteur ; ailleurs, la liste
/// commune (`/compte/...`, que le routeur rabat sur le tuteur au besoin).
/// [genre] (`female` ou `male`) pose le filtre de la liste.
void ouvrirNosEnseignants(BuildContext context, {String? genre}) {
  final bool tuteur = (adresseRouteurSur(context)?.path ?? '').startsWith(
    Routes.tuteurAccueil,
  );
  final String base = tuteur
      ? RoutesNosEnseignants.listeTuteur
      : RoutesNosEnseignants.liste;
  unawaited(
    GoRouter.of(context).push(
      genre == null
          ? base
          : Uri(
              path: base,
              queryParameters: <String, String>{'genre': genre},
            ).toString(),
    ),
  );
}

/// Le lien « Nos enseignants », aligné sur le texte qui le précède, avec son
/// écart au-dessus ; rien du tout (ni lien ni écart) pour qui ne peut pas
/// lire la page.
class LienNosEnseignants extends ConsumerWidget {
  /// Crée le lien.
  const LienNosEnseignants({this.genre, super.key});

  /// Le filtre de genre posé à l'ouverture (`female`, `male`), ou `null`.
  final String? genre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Une session illisible (aucune source de session) ne fait jamais
    // tomber l'etape qui porte le lien : le lien n'est simplement pas rendu.
    bool peut;
    try {
      peut = ref.watch(peutOuvrirNosEnseignantsProvider);
    } on ProviderException {
      peut = false;
    }
    if (!peut) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: LienFleche(
        key: cleLienNosEnseignants,
        libelle: t.nosEnseignants.ligne,
        icone: AppIcons.personne,
        alignerEnDebut: true,
        onPress: () => ouvrirNosEnseignants(context, genre: genre),
      ),
    );
  }
}
