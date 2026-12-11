// L16 (refonte des espaces, 04/12/2026 ; salle/SPEC.md §8, PR #798) : le
// document ouvert par l'enseignant et son partage avec la classe.
//
// Directeur, PDF du 01/12 p. 4 et 5 : « pourquoi d'ailleurs ne pas permettre
// au prof d'afficher le mushaf pour lui sans qu'il le partage ? » ; « il
// affiche la page, il fait toutes les actions qu'il veut, et en un clique sur
// "partager" les eleves recoivent le signale » ; « n'oublie pas ses autres
// etats "partager, cacher" etc. ».
//
// Le document s'ouvre pour l'enseignant seul, au centre de la salle. Une
// capsule accrochee au document dit l'etat du partage et porte le seul geste
// utile : au telephone juste au-dessus de la barre d'actions (elle s'efface et
// revient avec elle), sur ordinateur en tete de la colonne, sous le titre du
// document.
//
// Ce fichier est pur : l'etat se calcule a un seul endroit ([etatPartage]),
// la capsule ne fait que le dire. La salle (`salle_page.dart`) tient la page
// lue par l'enseignant et envoie les gestes par le canal de la visio.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/domain/enums.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/pressable.dart';

/// Les etats du partage d'un document ouvert par l'enseignant (SPEC §8).
enum EtatPartage {
  /// Le document est ouvert pour l'enseignant seul : la classe ne voit rien
  /// de ce document.
  pourMoiSeul,

  /// Le partage part : aucun geste le temps de l'envoi.
  envoi,

  /// La classe voit la page que l'enseignant regarde.
  partage,

  /// La classe voit une autre page de ce document.
  ecart,

  /// L'enseignant a cache la page a la classe ; il la garde ouverte.
  cache,

  /// L'envoi n'a pas ete confirme (droit refuse, delai, panne) : la classe
  /// ne voit peut-etre pas la page.
  echec,

  /// Ce document ne se partage pas encore en classe : il se lit seulement.
  nonPartageable,
}

/// LA regle de l'etat du partage, a un seul endroit.
///
/// [supportMoi] et [pageMoi] : le document et la page que l'enseignant
/// regarde ; [supportClasse] et [pageClasse] : ce que la classe voit (`null` :
/// rien). [envoi], [echec] et [cache] viennent de la salle, dans cet ordre de
/// priorite.
EtatPartage etatPartage({
  required String supportMoi,
  required int pageMoi,
  required String? supportClasse,
  required int? pageClasse,
  required bool partageable,
  bool envoi = false,
  bool echec = false,
  bool cache = false,
}) {
  if (!partageable) return EtatPartage.nonPartageable;
  if (envoi) return EtatPartage.envoi;
  if (echec) return EtatPartage.echec;
  if (cache) return EtatPartage.cache;
  if (supportClasse != null && supportClasse == supportMoi) {
    return pageClasse == pageMoi ? EtatPartage.partage : EtatPartage.ecart;
  }
  return EtatPartage.pourMoiSeul;
}

/// Le partage du document ouvert par l'enseignant, tel que la capsule le dit.
@immutable
class PartageSupport {
  /// Cree l'etat du partage.
  const PartageSupport({
    required this.etat,
    required this.pageMoi,
    this.pageClasse,
    this.onPartager,
    this.onCacher,
    this.onRevenirClasse,
  });

  /// L'etat ([etatPartage]).
  final EtatPartage etat;

  /// La page que l'enseignant regarde.
  final int pageMoi;

  /// La page que la classe voit, ou `null`.
  final int? pageClasse;

  /// Partager la page regardee : « Partager », « Montrer », « Amener la
  /// classe ici », « Reessayer ». `null` sans le droit de presenter.
  final VoidCallback? onPartager;

  /// « Cacher » : la classe ne voit plus la page ; l'enseignant la garde.
  final VoidCallback? onCacher;

  /// L'ecart : revenir a la page que la classe voit (appui long).
  final VoidCallback? onRevenirClasse;

  /// Le geste de la capsule dans cet etat, ou `null` quand il n'y en a pas.
  ({String libelle, String semantique, VoidCallback onPress})? get geste {
    final VoidCallback? partager = onPartager;
    final VoidCallback? cacher = onCacher;
    return switch (etat) {
      EtatPartage.pourMoiSeul when partager != null => (
        libelle: t.salle.partage.partager,
        semantique: t.salle.partage.partagerSemantique(page: pageMoi),
        onPress: partager,
      ),
      EtatPartage.partage when cacher != null => (
        libelle: t.salle.partage.cacher,
        semantique: t.salle.partage.cacherSemantique(page: pageMoi),
        onPress: cacher,
      ),
      EtatPartage.ecart when partager != null => (
        libelle: t.salle.partage.amener,
        semantique: t.salle.partage.amenerSemantique(page: pageMoi),
        onPress: partager,
      ),
      EtatPartage.cache when partager != null => (
        libelle: t.salle.partage.montrer,
        semantique: t.salle.partage.montrerSemantique(page: pageMoi),
        onPress: partager,
      ),
      EtatPartage.echec when partager != null => (
        libelle: t.commun.reessayer,
        semantique: t.salle.partage.reessayerSemantique(page: pageMoi),
        onPress: partager,
      ),
      _ => null,
    };
  }

  /// La phrase de l'etat.
  String get phrase => switch (etat) {
    EtatPartage.pourMoiSeul => t.salle.partage.pourMoiSeul,
    EtatPartage.envoi => t.salle.partage.envoi,
    EtatPartage.partage => t.salle.partage.partage(page: pageMoi),
    EtatPartage.ecart => t.salle.partage.ecart(
      classe: pageClasse ?? pageMoi,
      moi: pageMoi,
    ),
    EtatPartage.cache => t.salle.partage.cache,
    EtatPartage.echec => t.salle.partage.echec,
    EtatPartage.nonPartageable => t.salle.partage.nonPartageable,
  };

  @override
  bool operator ==(Object other) =>
      other is PartageSupport &&
      other.etat == etat &&
      other.pageMoi == pageMoi &&
      other.pageClasse == pageClasse;

  @override
  int get hashCode => Object.hash(etat, pageMoi, pageClasse);
}

/// La capsule du partage : la phrase de l'etat et son seul geste, sur la
/// couche sombre des commandes de la salle (le violet de la marque quand la
/// classe voit la page).
class CapsulePartage extends StatelessWidget {
  /// Cree la capsule.
  const CapsulePartage({
    required this.partage,
    this.uneLigne = false,
    super.key,
  });

  /// Au telephone, juste au-dessus de la barre d'actions : une seule ligne,
  /// la phrase coupee si besoin (elle reste lue entiere), pour ne jamais
  /// prendre la hauteur de la page.
  final bool uneLigne;

  /// La cle de la capsule (tests, captures).
  static const Key cle = ValueKey<String>('salle-capsule-partage');

  /// La cle de l'ecart (toucher ou appui long : revenir a la page de la
  /// classe).
  static const Key cleEcart = ValueKey<String>('salle-capsule-partage-ecart');

  /// La cle du geste.
  static const Key cleGeste = ValueKey<String>('salle-capsule-partage-geste');

  final PartageSupport partage;

  @override
  Widget build(BuildContext context) {
    final InterfaceMode mode = AppMetriques.of(context).mode;
    final bool marque = partage.etat == EtatPartage.partage;
    // La couche sombre des commandes, dans les deux themes (SPEC §13) ; le
    // violet de la marque quand la classe voit la page (SPEC §8).
    final ThemeData theme = marque
        ? AppTheme.depuis(AppPalette.surMarque(), mode, Brightness.dark)
        : AppTheme.pour(mode, Brightness.dark);
    return Theme(
      data: theme,
      child: Builder(builder: _contenu),
    );
  }

  Widget _contenu(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final ({String libelle, String semantique, VoidCallback onPress})? geste =
        partage.geste;
    final VoidCallback? revenir = partage.etat == EtatPartage.ecart
        ? partage.onRevenirClasse
        : null;
    final AppColorPair fond = partage.etat == EtatPartage.partage
        ? palette.surfaceCanvas
        : palette.surfaceRaised;
    final Widget phraseSeule = Semantics(
      liveRegion: true,
      label: uneLigne ? partage.phrase : null,
      child: Text(
        partage.phrase,
        maxLines: uneLigne ? 1 : null,
        overflow: uneLigne ? TextOverflow.ellipsis : null,
        style: fond.applyTo(textes.bodyMedium ?? const TextStyle()),
      ),
    );
    // L'ecart : toucher (ou appui long) la phrase ramene l'enseignant a la
    // page que la classe voit ; le lecteur d'ecran dit ce que fait le geste.
    final Widget phrase = revenir == null
        ? phraseSeule
        : Pressable(
            key: cleEcart,
            onPress: revenir,
            onLongPress: revenir,
            libelleSemantique:
                '${partage.phrase}. ${t.salle.partage.revenirClasse}',
            arrondiFocus: AppRadius.arrondiSm,
            child: ExcludeSemantics(child: phraseSeule),
          );
    final Widget? icone = partage.etat == EtatPartage.cache
        ? Icon(
            AppIcons.masquer.repos,
            size: AppSpacing.lg,
            color: fond.onBackground,
          )
        : null;
    final Widget? action = geste == null
        ? null
        : ActionPrincipale(
            key: cleGeste,
            libelle: geste.libelle,
            libelleSemantique: geste.semantique,
            onPress: geste.onPress,
            niveau: NiveauAction.secondaire,
            compacte: true,
            pilule: true,
            pleineLargeur: false,
          );
    // La phrase et le geste sur une ligne quand ils tiennent ; sinon le geste
    // passe dessous (telephone etroit, texte agrandi) : rien ne deborde.
    final Widget corps = LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) {
        const double marges = AppSpacing.lg + AppSpacing.xs;
        final double largeur = c.maxWidth.isFinite
            ? math.max(0, c.maxWidth - marges)
            : AppPage.largeurEtatVide;
        return Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.lg,
            end: AppSpacing.xs,
            top: AppSpacing.xs,
            bottom: AppSpacing.xs,
          ),
          child: uneLigne
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    ?icone,
                    Flexible(child: phrase),
                    ?action,
                  ],
                )
              : Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: largeur,
                        minHeight: AppTouchTarget.standard,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.sm,
                        children: <Widget>[
                          ?icone,
                          Flexible(child: phrase),
                        ],
                      ),
                    ),
                    ?action,
                  ],
                ),
        );
      },
    );
    return DecoratedBox(
      key: cle,
      decoration: fond.decoration(
        borderRadius: AppRadius.arrondiLg,
        side: palette.borderHairline.asBorderSide(),
      ),
      child: corps,
    );
  }
}
