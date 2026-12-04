// NOS-ENSEIGNANTS : l'entree de la page, une ligne du Compte (« Mon espace »),
// seulement pour qui peut la lire (tuteur, eleve, direction). La meme ligne dans
// le Compte du tuteur et dans le portail commun.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/widgets/groupe_reglages.dart';
import 'port_nos_enseignants.dart';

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
