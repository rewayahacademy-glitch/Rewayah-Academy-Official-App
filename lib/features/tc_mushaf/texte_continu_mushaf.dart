import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/tc_coran/metrique_texte_coran.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/rosace_verset.dart';
import 'police_mushaf.dart';

/// Le rapport interligne / corps des rendus « lecture agrandie » et « focus »
/// avec la mise en page de Medine. **Fixe**, calibre sur la hauteur des signes
/// empiles de UthmanicHafs : le meme d'une ligne a l'autre, d'un verset a
/// l'autre, a tous les zooms.
const double ratioInterligneModes = 2.0;

/// Les versets d'une page en **texte continu**, comme dans un Mushaf : un seul
/// flux, aligne a droite, a espacement naturel entre les mots (jamais
/// justifie), la rosace du numero **en ligne** a la fin de chaque verset, sans
/// marge entre deux versets au-dela de l'interligne.
///
/// La reference « sourate:verset » est dans l'etiquette semantique de chaque
/// rosace, pour les lecteurs d'ecran. Les versets de [surlignes] (references)
/// portent un fond discret : la plage que l'enseignant designe en classe.
class ColonneContinueMushaf extends StatelessWidget {
  /// Cree la colonne.
  const ColonneContinueMushaf({
    required this.versets,
    required this.zoom,
    required this.policeKfgqpc,
    this.surlignes = const <String>{},
    this.selectionnable = true,
    this.papier = false,
    super.key,
  });

  /// Le texte sur le papier de la page (`surfaceRaised`, filet net, aucune
  /// ombre), dans le cadre a deux filets. Le flux reste un seul texte continu :
  /// le cartouche de sourate n'y entre pas. Faux : la colonne nue (focus de la
  /// classe).
  final bool papier;

  /// Les versets, dans l'ordre : KFGQPC avec [policeKfgqpc], Tanzil sinon.
  final List<VersetTexte> versets;

  /// Le grossissement local du lecteur.
  final double zoom;

  /// Vrai : le texte est celui du KFGQPC et se dessine en UthmanicHafs. Faux :
  /// texte Tanzil simple, police arabe de l'application.
  final bool policeKfgqpc;

  /// Les references (« 17:105 ») a surligner.
  final Set<String> surlignes;

  /// Faux dans un feuilletage tactile : la zone de selection garde le geste
  /// horizontal.
  final bool selectionnable;

  @override
  Widget build(BuildContext context) {
    final Gabarit gabarit = AppGabarit.de(context);
    final AppPalette palette = AppPalette.of(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        final MetriqueTexteCoran metrique = MetriqueTexteCoran.calculer(
          largeurDisponible: contraintes.maxWidth,
          zoom: zoom,
          marge: gabarit.gouttiere,
          largeurMaximaleColonne: AppPage.largeurLecture,
        );
        final TextStyle style = palette.inkStrong.applyTo(
          policeKfgqpc
              ? AppTypography.mushaf15L(
                  taille: metrique.tailleTexte,
                  interligne: ratioInterligneModes,
                )
              : AppTypography.document(
                  taille: metrique.tailleTexte,
                  interligne: ratioInterligneModes,
                ),
        );
        Widget flux(List<VersetTexte> versets) => Text.rich(
          TextSpan(
            children: <InlineSpan>[
              for (final VersetTexte verset in versets) ...<InlineSpan>[
                TextSpan(
                  text: verset.texte,
                  style: surlignes.contains(verset.reference)
                      ? TextStyle(
                          backgroundColor: palette.washAccent.background,
                        )
                      : null,
                ),
                // Une espace insecable : la rosace ne passe jamais seule sur
                // une ligne, elle reste collee au dernier mot du verset.
                const TextSpan(text: '\u00A0'),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: MarqueEnOrdre(
                    child: Semantics(
                      label: verset.reference,
                      excludeSemantics: true,
                      // `UnconstrainedBox` : la rosace centre son chiffre par
                      // un `Container` a `alignment`, qui prendrait toute la
                      // largeur de la ligne et passerait seul sur la sienne.
                      child: UnconstrainedBox(
                        child: RosaceVerset(
                          numero: verset.numero,
                          echelle: metrique.echelleRosace,
                        ),
                      ),
                    ),
                  ),
                ),
                const TextSpan(text: ' '),
              ],
            ],
          ),
          // A droite, espacement naturel : jamais de justification etiree.
          textAlign: TextAlign.start,
          style: style,
          // Une interligne forcee : identique d'une ligne a l'autre, meme
          // quand un glyphe de repli est plus haut.
          strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
        );
        final Widget texte = Directionality(
          textDirection: TextDirection.rtl,
          child: flux(versets),
        );
        final Widget colonne = selectionnable
            ? SelectionArea(child: texte)
            : texte;

        return SingleChildScrollView(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: gabarit.gouttiere,
            vertical: AppSpacing.lg,
          ),
          child: Center(
            child: SizedBox(
              width: metrique.largeurColonne,
              child: papier ? _Papier(child: colonne) : colonne,
            ),
          ),
        );
      },
    );
  }
}

/// Le papier de la lecture agrandie : celui de la page du mushaf, son filet
/// net et ses deux filets de cadre, sans ombre.
class _Papier extends StatelessWidget {
  const _Papier({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Color violet = palette.surfacePrimary.background;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceRaised.background,
        border: Border.fromBorderSide(palette.borderResting.asBorderSide()),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.fromBorderSide(
              BorderSide(color: violet, width: 1.5),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs / 2),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.fromBorderSide(
                  BorderSide(
                    color: violet.withValues(alpha: violet.a * 0.55),
                    width: 0.75,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.lg,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Une marque de verset peinte a la place de SON verset.
///
/// Dans un paragraphe de droite a gauche, le moteur de texte rend les places des
/// marques d'une ligne de gauche a droite, et Flutter les donne aux enfants dans
/// l'ordre du texte : avec deux fins de verset sur une ligne, le numero 2 se
/// lisait avant le numero 1 (vu le 24/12/2026). Les marques ont toutes la meme
/// taille : chacune reprend, a la peinture, la place qui suit son verset.
class MarqueEnOrdre extends SingleChildRenderObjectWidget {
  /// Cree la marque.
  const MarqueEnOrdre({required Widget super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMarqueEnOrdre();
}

class _RenderMarqueEnOrdre extends RenderProxyBox {
  /// L'ecart entre la place recue et celle qui suit le verset.
  Offset get _ecart {
    RenderObject enfant = this;
    while (enfant.parentData is! TextParentData) {
      final RenderObject? parent = enfant.parent;
      if (parent == null) return Offset.zero;
      enfant = parent;
    }
    final RenderObject? paragraphe = enfant.parent;
    if (paragraphe is! RenderParagraph ||
        paragraphe.textDirection != TextDirection.rtl) {
      return Offset.zero;
    }
    final List<Offset> places = <Offset>[];
    int rang = -1;
    RenderBox? e = paragraphe.firstChild;
    while (e != null) {
      final TextParentData donnees = e.parentData! as TextParentData;
      final Offset? place = donnees.offset;
      // Une marque coupee n'a pas de place : rien a remettre en ordre.
      if (place == null) return Offset.zero;
      if (identical(e, enfant)) rang = places.length;
      places.add(place);
      e = donnees.nextSibling;
    }
    final Offset recue = places[rang];
    final double hauteur = (enfant as RenderBox).size.height;
    places.sort(
      (Offset a, Offset b) => (a.dy - b.dy).abs() < hauteur / 2
          ? b.dx.compareTo(a.dx)
          : a.dy.compareTo(b.dy),
    );
    // Le paragraphe grossit ses marques avec le texte : revenir a son echelle.
    final double echelle = size.width == 0 ? 1 : enfant.size.width / size.width;
    return (places[rang] - recue) / (echelle == 0 ? 1 : echelle);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + _ecart);

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    final Offset e = _ecart;
    transform.translateByDouble(e.dx, e.dy, 0, 1);
  }
}
