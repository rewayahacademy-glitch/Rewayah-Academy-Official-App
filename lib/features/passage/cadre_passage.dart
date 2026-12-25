import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/passage/passage.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/pressable.dart';
import '../tc_mushaf/fleches_page_mushaf.dart';
import 'mots_du_passage.dart';

/// Ce qui entoure la page d'un passage, la meme chose pour le Coran et pour nos
/// livres.
///
/// On marque ([marque]) : ou l'eleve a commence, ou il s'est arrete, la phrase
/// qui dit le geste, la page, puis les fleches. On lit : une ligne, « Fin » a
/// gauche et « Debut » a droite, comme sur la page.
///
/// En grand, la page est a cote de ses commandes : elle tient entiere dans la
/// fenetre, et rien ne s'etire.
class CadreDuPassage extends StatelessWidget {
  /// Cree le cadre.
  const CadreDuPassage({
    required this.passage,
    required this.marque,
    required this.mots,
    required this.ratio,
    required this.page,
    required this.titre,
    this.onTitre,
    this.onSuivante,
    this.onPrecedente,
    super.key,
  });

  /// Le passage.
  final Passage passage;

  /// Vrai : on le marque ; faux : on le lit.
  final bool marque;

  /// Les premiers mots d'un bout, en arabe ; `null` tant qu'on ne les a pas.
  final String? Function(Borne borne) mots;

  /// La hauteur de la page sur sa largeur.
  final double ratio;

  /// La page, a la largeur donnee.
  final Widget Function(double largeur) page;

  /// Le nom de la page, entre les deux fleches ; `null` tant qu'on ne le sait
  /// pas.
  final String? titre;

  /// Choisir un autre endroit, loin d'ici ; `null` : le nom ne se touche pas.
  final VoidCallback? onTitre;

  /// `null` : pas de page suivante.
  final VoidCallback? onSuivante;

  /// `null` : pas de page precedente.
  final VoidCallback? onPrecedente;

  /// La cle d'un bout du passage.
  static Key cleBout(Bout bout) => ValueKey<String>('passage-ou-${bout.name}');

  /// La cle du nom de la page.
  static const Key cleTitre = ValueKey<String>('passage-page');

  /// Au telephone, la page garde toute la largeur, quitte a defiler ; plus
  /// large que cela, elle s'arrete a la hauteur de la fenetre.
  static const double _pageMin = 400;

  /// La colonne des commandes, a cote de la page, et la place qui la permet.
  static const double _commandes = 300, _deuxColonnes = 740;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints place) {
      final bool cote = marque && place.maxWidth >= _deuxColonnes;
      final double fenetre = MediaQuery.sizeOf(context).height;
      final double largeur = math.min(
        cote ? place.maxWidth - _commandes - AppSpacing.xxl : place.maxWidth,
        math.max(_pageMin, (fenetre - (cote ? 80 : 160)) / ratio),
      );
      final Widget bouts = _bouts(context, cote: cote);
      final Widget? pages =
          onTitre != null || onSuivante != null || onPrecedente != null
          ? _pages(context)
          : null;
      if (cote) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.xxl,
          children: <Widget>[
            SizedBox(
              width: _commandes,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: <Widget>[bouts, _aide(context), ?pages],
              ),
            ),
            SizedBox(width: largeur, child: page(largeur)),
          ],
        );
      }
      return Center(
        child: SizedBox(
          width: largeur,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: <Widget>[
              if (marque) ...<Widget>[bouts, _aide(context)] else
                _legende(context),
              page(largeur),
              ?pages,
            ],
          ),
        ),
      );
    },
  );

  static TextStyle _phrase(BuildContext context) => AppTypography.graisse(
    Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    FontWeight.w600,
  );

  Widget _bouts(BuildContext context, {required bool cote}) {
    final Borne? fin = passage.fin;
    final List<Widget> bouts = <Widget>[
      _Bout(
        key: cleBout(Bout.debut),
        titre: t.passage.aCommence,
        mots: mots(passage.debut),
        lieu: passage.boutEnMots(passage.debut),
      ),
      _Bout(
        key: cleBout(Bout.fin),
        titre: t.passage.sEstArrete,
        mots: fin == null ? null : mots(fin),
        lieu: fin == null ? null : passage.boutEnMots(fin),
      ),
    ];
    if (cote) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: bouts,
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: <Widget>[
          for (final Widget bout in bouts) Expanded(child: bout),
        ],
      ),
    );
  }

  Widget _aide(BuildContext context) =>
      Text(switch ((passage.complet, passage.enVersets)) {
        (true, true) => t.passage.aideVersets,
        (true, false) => t.passage.aideLignes,
        (false, true) => t.passage.finVerset,
        (false, false) => t.passage.finLigne,
      }, style: AppPalette.of(context).inkAccent.applyTo(_phrase(context)));

  // La page se lit de droite a gauche, quelle que soit la langue de l'ecran.
  Widget _legende(BuildContext context) => Row(
    textDirection: TextDirection.rtl,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.md,
    children: <Widget>[
      for (final (Bout bout, Borne ou) in <(Bout, Borne)>[
        (Bout.debut, passage.debut),
        if (passage.fin case final Borne fin) (Bout.fin, fin),
      ])
        Expanded(
          child: Text(
            t.passage.bout(
              bout: bout == Bout.debut ? t.passage.debut : t.passage.fin,
              ou: passage.boutEnMots(ou),
            ),
            key: cleBout(bout),
            textAlign: bout == Bout.debut ? TextAlign.right : TextAlign.left,
            style: AppPalette.of(context).washAccent.applyTo(_phrase(context)),
          ),
        ),
    ],
  );

  // La page suivante est a gauche, comme dans tout livre arabe.
  Widget _pages(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Widget nom = Text(
      titre ?? '',
      key: cleTitre,
      textAlign: TextAlign.center,
      style: palette.inkStrong.applyTo(_phrase(context)),
    );
    return Row(
      textDirection: TextDirection.ltr,
      children: <Widget>[
        FlechePageMushaf(
          libelle: t.eleve.coran.pageSuivante,
          versLaGauche: true,
          onPress: onSuivante,
        ),
        Expanded(
          child: onTitre == null
              ? Semantics(liveRegion: true, child: nom)
              : Center(
                  child: Pressable(
                    onPress: onTitre,
                    libelleSemantique: t.passage.autreSourate,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.xs,
                        children: <Widget>[
                          Flexible(child: nom),
                          IconTheme(
                            data: palette.inkStrong.asIconTheme(
                              size: AppSpacing.lg,
                            ),
                            child: Icon(AppIcons.deplier.repos),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        FlechePageMushaf(
          libelle: t.eleve.coran.pagePrecedente,
          versLaGauche: false,
          onPress: onPrecedente,
        ),
      ],
    );
  }
}

/// Un bout du passage : « A commence a », ses premiers mots, son numero.
class _Bout extends StatelessWidget {
  const _Bout({
    required this.titre,
    required this.mots,
    required this.lieu,
    super.key,
  });

  final String titre;
  final String? mots;
  final String? lieu;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle petit = palette.inkMuted.applyTo(
      CadreDuPassage._phrase(context),
    );
    return DecoratedBox(
      decoration: palette.surfaceRaised.decoration(
        borderRadius: AppRadius.arrondiSm,
        // Vide, il attend le toucher : son contour le dit.
        side: (lieu == null ? palette.inkAccent : palette.borderHairline)
            .asBorderSide(width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(titre, style: petit),
              // Sa place reste quand les mots n'y sont pas encore : rien ne
              // saute.
              Text(
                mots ?? ' ',
                textDirection: TextDirection.rtl,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: palette.surfaceRaised.applyTo(
                  AppTypography.mushaf15L(taille: 21, interligne: 1.6),
                ),
              ),
              Text(lieu == null ? ' ' : enTeteDePhrase(lieu!), style: petit),
            ],
          ),
        ),
      ),
    );
  }
}
