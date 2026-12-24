// « Resultat inconnu » : la reponse s'est perdue. On ne recommence pas a
// l'aveugle, on relit d'abord.

import 'package:flutter/material.dart';

import '../../../../core/i18n/strings.g.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/action_principale.dart';
import '../../../../core/widgets/bandeau_attention.dart';
import '../../../../core/widgets/status_pill.dart' show TonEtat;

/// Le bandeau et « Verifier ».
class ResultatInconnu extends StatelessWidget {
  /// Cree le bloc.
  const ResultatInconnu({
    required this.enCours,
    required this.ratee,
    required this.onVerifier,
    super.key,
  });

  /// Vrai pendant la relecture.
  final bool enCours;

  /// Vrai si la relecture vient d'echouer elle aussi.
  final bool ratee;

  /// Relit.
  final VoidCallback onVerifier;

  /// La cle de « Verifier ».
  static const Key cleVerifier = ValueKey<String>('versement-verifier');

  @override
  Widget build(BuildContext context) {
    final x = t.admin.finance.versements.inconnu;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        BandeauAttention(
          titre: x.titre,
          message: ratee ? x.encore : x.phrase,
          ton: TonEtat.alerte,
        ),
        Ecart.vLg,
        ActionPrincipale(
          key: cleVerifier,
          libelle: x.verifier,
          enCours: enCours,
          onPress: onVerifier,
        ),
      ],
    );
  }
}

/// « Rien n'etait enregistre : vous pouvez recommencer. »
class RienEnregistre extends StatelessWidget {
  /// Cree la phrase.
  const RienEnregistre({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
    child: Semantics(
      liveRegion: true,
      child: Text(
        t.admin.finance.versements.inconnu.rien,
        style: AppPalette.of(context).inkStrong.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
    ),
  );
}
