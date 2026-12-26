// La navigation precedent / suivant, facon lecteur de musique.
//
// Fleche a gauche, position courante au centre, fleche a droite : deux icones
// rondes de meme taille, centrees dans leur disque, cible tactile du mode
// d'interface (48 en standard). Aux bornes (premiere page, derniere page) la
// fleche DISPARAIT : elle n'est pas grisee, une commande qui ne peut pas
// aboutir n'est pas rendue. Sa place reste reservee, pour que la position reste
// au centre et que l'autre fleche ne bouge pas.
//
// Sens de lecture : la fleche « precedent » est au bord de debut de la ligne (a
// gauche en francais, a droite en arabe) et pointe vers lui ; « suivant » au
// bord de fin. Le glyphe est celui du jeu d'icones des jetons
// ([AppIcons.suivant], qui ne se miroite pas seul) : c'est ici, et ici
// seulement, qu'il est retourne selon `Directionality`.
//
// Un seul composant pour la salle, le lecteur de Coran et la presentation de
// l'enseignant : on l'ameliore, on n'en recree pas un.

import 'package:flutter/material.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../i18n/isolat_bidi.dart';
import '../icons/app_icons.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_metriques.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'pressable.dart';

/// La barre precedent / position / suivant.
class BarrePrecedentSuivant extends StatelessWidget {
  const BarrePrecedentSuivant({
    required this.position,
    required this.libellePrecedent,
    required this.libelleSuivant,
    this.positionSemantique,
    this.onPrecedent,
    this.garderPlace = true,
    this.onSuivant,
    this.etendue = true,
    this.colonne = false,
    this.actives = true,
    this.encrePosition,
    this.motsEntiers = false,
    this.action,
    super.key,
  });

  /// La position courante, au centre (« 12 / 604 »).
  final String position;

  /// Un geste de la page ouverte, a cote de la position (« Jouer » dans un
  /// livre de lettres). `null` : rien ne change.
  final Widget? action;

  /// Ce que le lecteur d'ecran annonce pour la position (« Page 12 sur 604 »).
  /// Par defaut, [position].
  final String? positionSemantique;

  /// Ce que le lecteur d'ecran annonce pour la fleche de debut
  /// (« Verset precedent », « Page precedente »).
  final String libellePrecedent;

  /// Idem pour la fleche de fin (« Verset suivant »).
  final String libelleSuivant;

  /// `null` : on est au debut, la fleche n'est pas rendue (pas grisee).
  final VoidCallback? onPrecedent;

  /// `null` : on est a la fin, la fleche n'est pas rendue (pas grisee).
  final VoidCallback? onSuivant;

  /// Vrai (par defaut) : une fleche sans action garde sa place vide, la
  /// position ne bouge pas d'une page a l'autre. Faux : la fleche absente ne
  /// laisse aucun trou (le dossier d'un creneau, au premier ou au dernier).
  final bool garderPlace;

  /// Vrai : la barre prend toute la largeur offerte, la position au centre.
  /// Faux : la barre se resserre autour de son contenu (pastille de la salle).
  final bool etendue;

  /// Vrai : l'une sous l'autre, la position entre les deux (la colonne des
  /// pages d'un telephone couche). Quand la hauteur manque, la position cede sa
  /// place aux fleches ; le lecteur d'ecran la dit toujours.
  final bool colonne;

  /// Faux : la commande est momentanement inactive (reconnexion, envoi en
  /// cours). Une fleche qui a un rappel reste PRESENTE, inerte et attenuee : la
  /// barre ne change pas de forme sans explication. C'est different de la borne
  /// atteinte (rappel nul), ou la fleche disparait.
  final bool actives;

  /// La paire de la surface sur laquelle la barre est posee, quand ce n'est pas
  /// celle de la page : la salle en direct. Seule la position (« 42 / 604 ») en
  /// prend l'encre ; les fleches gardent leur disque `surfaceRaised`. `null` :
  /// `inkStrong`.
  final AppColorPair? encrePosition;

  /// Vrai : un mot trop long pour sa place se reduit au lieu de se couper («
  /// Septembre » entre deux fleches, a 320 px et texte x2). Faux : la position
  /// passe a la ligne telle quelle (un numero n'a pas de mot long).
  final bool motsEntiers;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final double cible = AppMetriques.of(context).cibleTactile;
    final bool arabe = Directionality.of(context) == TextDirection.rtl;
    const Key cle = ValueKey<String>('nav-position');
    final TextStyle style =
        (encrePosition?.applyTo ?? palette.inkStrong.applyTo)(
          Theme.of(context).textTheme.titleSmall ?? const TextStyle(),
        );
    final Widget centre = Semantics(
      label: positionSemantique ?? position,
      excludeSemantics: true,
      liveRegion: true,
      // Sans caractere fort (« 1 / 604 »), elle se lit de gauche a droite :
      // dans une interface en arabe, elle s'affichait « 604 / 1 ». Une position
      // redigee en toutes lettres garde le sens de sa langue.
      child: Directionality(
        textDirection: sensDuTexte(position) ?? TextDirection.ltr,
        child: motsEntiers
            ? TexteSansCoupure(
                position,
                key: cle,
                textAlign: TextAlign.center,
                style: style,
              )
            : Text(
                position,
                key: cle,
                textAlign: TextAlign.center,
                style: style,
              ),
      ),
    );
    return Flex(
      direction: colonne ? Axis.vertical : Axis.horizontal,
      key: const ValueKey<String>('nav-precedent-suivant'),
      mainAxisSize: etendue ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (garderPlace || onPrecedent != null)
          FlecheRonde(
            cleDisque: const ValueKey<String>('nav-precedent'),
            libelle: libellePrecedent,
            onPress: onPrecedent,
            actives: actives,
            // Le glyphe pointe a droite : « precedent » le retourne en lecture de
            // gauche a droite, « suivant » en arabe.
            retourne: !arabe,
            cote: cible,
          ),
        if (colonne)
          Flexible(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final double ligne =
                    MediaQuery.textScalerOf(context).scale(AppSpacing.xl) +
                    2 * AppSpacing.sm;
                return c.maxHeight < ligne
                    ? Semantics(
                        label: positionSemantique ?? position,
                        liveRegion: true,
                        child: SizedBox(height: c.maxHeight),
                      )
                    : Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: centre,
                      );
              },
            ),
          )
        else if (etendue)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: action == null
                  ? centre
                  // Cote a cote ; l'une sous l'autre quand le texte agrandi ne
                  // laisse plus sa largeur a la position. Elle tient alors sur
                  // une ligne : la hauteur va a la page ouverte.
                  : Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        FittedBox(fit: BoxFit.scaleDown, child: centre),
                        action!,
                      ],
                    ),
            ),
          )
        else
          // Resserree : la position cede devant les fleches. Sans `Flexible`,
          // une position longue (« Page 604 sur 604 ») a texte x2 faisait
          // deborder la rangee de 72 points a 320 ; elle passe maintenant a la
          // ligne.
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: centre,
            ),
          ),
        if (garderPlace || onSuivant != null)
          FlecheRonde(
            cleDisque: const ValueKey<String>('nav-suivant'),
            libelle: libelleSuivant,
            onPress: onSuivant,
            actives: actives,
            retourne: arabe,
            cote: cible,
          ),
      ],
    );
  }
}

/// Une fleche ronde, ou sa place vide quand [onPress] est nul.
///
/// Le bouton rond partage des fleches de page : la barre precedent / suivant
/// et les fleches de chaque cote de la page du Mushaf (`FlechePageMushaf`) le
/// reutilisent, au lieu de recreer son disque.
class FlecheRonde extends StatelessWidget {
  /// Cree une fleche.
  ///
  /// [retourne] : vrai quand la fleche pointe vers la gauche. Le glyphe de
  /// [AppIcons.suivant] pointe vers la droite et ne se miroite pas seul : c'est
  /// l'appelant qui dit le cote, selon le sens de lecture (la barre) ou selon
  /// le cote physique (les fleches du Mushaf).
  const FlecheRonde({
    required this.libelle,
    required this.onPress,
    required this.retourne,
    super.key,
    this.cleDisque,
    this.actives = true,
    this.cote,
    this.marge = EdgeInsets.zero,
  });

  /// La cle du disque : presente seulement quand la fleche est rendue (une
  /// fleche absente ne se trouve pas).
  final Key? cleDisque;

  /// Ce que le lecteur d'ecran annonce.
  final String libelle;

  /// `null` : la fleche n'est pas rendue, sa place reste.
  final VoidCallback? onPress;

  /// Vrai : la fleche pointe vers la gauche.
  final bool retourne;

  /// Faux : fleche presente mais inerte et attenuee.
  final bool actives;

  /// Le cote du disque ; par defaut la cible tactile du mode d'interface.
  final double? cote;

  /// De la place autour du disque, qui repond aussi au doigt : un disque plus
  /// petit que la cible tactile la garde.
  final EdgeInsetsGeometry marge;

  @override
  Widget build(BuildContext context) {
    final double dimension = cote ?? AppMetriques.of(context).cibleTactile;
    final VoidCallback? action = onPress;
    // La place reste reservee : la position ne bouge pas, l'autre fleche non
    // plus.
    if (action == null) {
      return Padding(
        padding: marge,
        child: SizedBox.square(dimension: dimension),
      );
    }
    final AppPalette palette = AppPalette.of(context);
    return Pressable(
      onPress: action,
      actif: actives,
      libelleSemantique: libelle,
      arrondiFocus: AppRadius.arrondiFull,
      child: Padding(
        padding: marge,
        child: SizedBox.square(
          key: cleDisque,
          dimension: dimension,
          child: DecoratedBox(
            decoration: palette.surfaceRaised.decoration(
              borderRadius: AppRadius.arrondiFull,
              side: palette.borderResting.asBorderSide(),
            ),
            child: Center(
              child: IconTheme(
                data: (actives ? palette.inkStrong : palette.inkMuted)
                    .asIconTheme(size: AppSpacing.xxl),
                child: Transform.flip(
                  flipX: retourne,
                  child: Icon(AppIcons.suivant.repos),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
