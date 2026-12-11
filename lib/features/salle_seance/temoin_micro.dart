// SALLE-1B (SPEC §4, PDF du 01/12 p. 2 : « un petit effet quand le micro est
// allume pour permettre de le voir d'un coup ») : le temoin du micro ouvert,
// un anneau et trois barres qui suivent la voix. Il reste dans la barre du haut
// quand la barre d'actions s'efface, et dit « micro ouvert » sans la couleur
// seule (l'anneau, les barres, le libelle lu).
//
// La voix est lue sur l'appareil (`ParticipantSalle.parle`), rien n'est envoye.
// Mouvement reduit : les barres restent fixes, l'information reste.

import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import 'media_salle.dart';

/// La voix locale lue sur l'appareil (`ParticipantSalle.parle`) : [builder]
/// recoit vrai tant que la personne parle. Rien n'est envoye.
class VoixLocale extends StatelessWidget {
  /// Cree le lecteur de voix.
  const VoixLocale({required this.builder, super.key});

  /// Ce qui se dessine selon la voix.
  final Widget Function(BuildContext context, bool parle) builder;

  @override
  Widget build(BuildContext context) {
    final PorteeMediaSalle? media = PorteeMediaSalle.de(context);
    final String? moi = media?.identiteMoi;
    final Stream<bool>? voix = moi == null ? null : media?.parle?.call(moi);
    return StreamBuilder<bool>(
      stream: voix,
      initialData: false,
      builder: (BuildContext contexte, AsyncSnapshot<bool> etat) =>
          builder(contexte, etat.data ?? false),
    );
  }
}

/// L'anneau et les trois barres du micro ouvert.
class TemoinMicro extends StatelessWidget {
  /// Cree le temoin, dans [couleur].
  const TemoinMicro({required this.couleur, super.key});

  /// L'encre de la surface ou il se pose.
  final Color couleur;

  /// La cle du temoin (tests).
  static const Key cle = ValueKey<String>('temoin-micro');

  /// La cle de l'anneau (tests).
  static const Key cleAnneau = ValueKey<String>('temoin-micro-anneau');

  @override
  Widget build(BuildContext context) => VoixLocale(
    builder: (BuildContext _, bool parle) => Row(
      key: TemoinMicro.cle,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: <Widget>[
        DecoratedBox(
          key: TemoinMicro.cleAnneau,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: couleur, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs / 2),
            child: IconTheme(
              data: IconThemeData(color: couleur, size: AppSpacing.lg - 4),
              child: Icon(AppIcons.micro.repos),
            ),
          ),
        ),
        BarresVoix(couleur: couleur, parle: parle),
      ],
    ),
  );
}

/// Les trois barres qui suivent la voix (hautes quand la personne parle).
/// Mouvement reduit : elles changent de hauteur sans animation.
class BarresVoix extends StatelessWidget {
  /// Cree les barres, dans [couleur], de [hauteur].
  const BarresVoix({
    required this.couleur,
    required this.parle,
    this.hauteur = AppSpacing.lg,
    super.key,
  });

  /// L'encre des barres.
  final Color couleur;

  /// Vrai tant que la personne parle.
  final bool parle;

  /// La hauteur de la plus grande barre.
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    final Duration duree = AppMouvement.duree(context, AppMouvement.apparition);
    const List<double> repos = <double>[0.3, 0.45, 0.3];
    const List<double> voix = <double>[0.55, 1, 0.7];
    return SizedBox(
      height: hauteur,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 2,
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            AnimatedContainer(
              duration: duree,
              curve: AppMouvement.entree,
              width: 3,
              height: hauteur * (parle ? voix[i] : repos[i]),
              decoration: BoxDecoration(
                color: couleur,
                borderRadius: AppRadius.arrondiXs,
              ),
            ),
        ],
      ),
    );
  }
}
