// Les morceaux communs aux papiers attestes : la signature et son sceau, les
// lignes « intitule, valeur », les tableaux, les sommes ecrites comme dans le
// texte, et la mesure d'un texte avant de le poser.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show BoxHitTestResult, RenderProxyBox, TransformLayer;

import '../../core/documents/carte_membre.dart' show LangueCarte;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../carte_membre/dessin_carte.dart';
import '../carte_membre/textes_carte.dart';
import '../fiche_partage/decor_fiche.dart';
import '../fiche_partage/decor_papier.dart';
import 'dessin_attestes.dart';

/// La hauteur de [texte] sur des lignes de [largeur].
double hauteurDuTexte(
  String texte,
  TextStyle style, {
  required double largeur,
  required bool arabe,
}) {
  final TextPainter p = TextPainter(
    text: TexteMele.morceaux(texte, style),
    textDirection: arabe ? TextDirection.rtl : TextDirection.ltr,
  )..layout(maxWidth: largeur);
  final double h = p.height;
  p.dispose();
  return h.ceilToDouble();
}

/// Vrai quand la decimale s'ecrit avec une virgule.
bool _virgule(LangueCarte langue) => switch (langue) {
  LangueCarte.fr || LangueCarte.es || LangueCarte.pt => true,
  LangueCarte.en || LangueCarte.ar => false,
};

/// `45 %`, `45%` : une part donnee pour mille, ecrite comme dans le texte.
String partPapier(int pourMille, LangueCarte langue) {
  final String n = pourMille % 10 == 0
      ? '${pourMille ~/ 10}'
      : '${pourMille ~/ 10}.${pourMille % 10}';
  return switch (langue) {
    LangueCarte.en => '$n%',
    LangueCarte.fr ||
    LangueCarte.es ||
    LangueCarte.pt => '${n.replaceAll('.', ',')}\u00A0%',
    LangueCarte.ar => '$n\u00A0%',
  };
}

/// `1,90 $`, `$1.90` : une somme ecrite comme dans le texte du contrat.
String sommePapier(int mineur, String devise, LangueCarte langue) {
  final String entier = '${mineur ~/ 100}'.replaceAllMapped(
    RegExp(r'(?<=\d)(?=(\d{3})+$)'),
    (_) => _virgule(langue) ? '\u00A0' : ',',
  );
  final String n = mineur % 100 == 0
      ? entier
      : '$entier.${'${mineur % 100}'.padLeft(2, '0')}';
  final String signe = devise == 'USD' ? r'$' : devise;
  return switch (langue) {
    LangueCarte.en when devise == 'USD' => '$signe$n',
    LangueCarte.fr || LangueCarte.es || LangueCarte.pt =>
      '${mineur % 100 == 0 ? n : n.replaceFirst('.', ',', entier.length)}'
          '\u00A0$signe',
    _ => '$n\u00A0$signe',
  };
}

/// Une signature et le sceau de l'academie, face a face.
class AvecSceau extends StatelessWidget {
  /// Pose [child] en face du sceau.
  const AvecSceau({
    required this.papier,
    required this.child,
    this.hauteur = 168,
    super.key,
  });

  /// Le papier.
  final PapierAtteste papier;

  /// Ce qui se tient en face du sceau.
  final Widget child;

  /// La hauteur du sceau.
  final double hauteur;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: <Widget>[
      Expanded(child: child),
      Ecart.hXxl,
      SceauPorte(
        texte: papier.micro,
        style: AppTypography.microDePorte(StylesCarte.latin(12)),
        hauteur: hauteur,
      ),
    ],
  );
}

/// La direction signe un certificat ou un recu.
class SigneeDirection extends StatelessWidget {
  /// Cree la signature.
  const SigneeDirection({required this.papier, super.key});

  /// Le papier.
  final PapierAtteste papier;

  @override
  Widget build(BuildContext context) {
    final StylesCarte s = papier.styles;
    final p = papier.textes.documentsAttestes.papier;
    return AvecSceau(
      papier: papier,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TexteMele(
            p.fait(
              date: dateCarte(papier.textes, papier.document.emisLe.toLocal()),
            ),
            style: AppPaletteFiche.papier.applyTo(s.corps(26)),
          ),
          TexteMele(
            p.signature,
            style: AppPaletteFiche.papier.applyTo(s.valeur(26)),
          ),
        ],
      ),
    );
  }
}

/// Des lignes « intitule, valeur », le repere de la marque devant chacune. Une
/// valeur longue passe a la ligne, puis se resserre ; jamais coupee.
class FaitsAttestes extends StatelessWidget {
  /// Cree les lignes.
  const FaitsAttestes({
    required this.papier,
    required this.faits,
    this.serre = false,
    super.key,
  });

  /// Le papier.
  final PapierAtteste papier;

  /// L'intitule et la valeur de chaque ligne.
  final List<(String, String)> faits;

  /// Vrai : des lignes plus basses.
  final bool serre;

  @override
  Widget build(BuildContext context) {
    final StylesCarte s = papier.styles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (String k, String v) in faits)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: AppPaletteFiche.lavande.background,
                  width: 2,
                ),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: serre ? AppSpacing.sm : AppSpacing.lg,
              ),
              child: Row(
                children: <Widget>[
                  RepereArc(
                    couleur: AppPaletteFiche.encreViolette.asBorderSide().color,
                    hauteur: 20,
                  ),
                  Ecart.hMd,
                  Expanded(
                    flex: 2,
                    child: TexteMele(
                      k,
                      style: AppPaletteFiche.encreProfonde.applyTo(s.corps(24)),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: TexteMele(
                      v,
                      style: AppPaletteFiche.papier.applyTo(
                        s.valeur(
                          v.length > 90
                              ? 18
                              : v.length > 45
                              ? 22
                              : 26,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Tout ce que porte la page. Un contenu exceptionnellement long se pose sur une
/// page plus grande, puis se reduit d'autant : il garde toute la largeur, et rien
/// ne deborde sur le billet.
class TientDansLaPage extends StatelessWidget {
  /// Cree la page.
  const TientDansLaPage({required this.children, super.key});

  /// Ce que porte la page, de haut en bas.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Reduit(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _Reduit extends SingleChildRenderObjectWidget {
  const _Reduit({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenduReduit();
}

class _RenduReduit extends RenderProxyBox {
  double _echelle = 1;

  static const double _pas = 0.02;
  static const double _plancher = 0.5;

  @override
  void performLayout() {
    size = constraints.biggest;
    final RenderBox? enfant = child;
    if (enfant == null) return;
    double k = 1;
    while (k > _plancher &&
        enfant.getMinIntrinsicHeight(size.width / k) > size.height / k) {
      k -= _pas;
    }
    _echelle = k;
    enfant.layout(BoxConstraints.tight(size / k));
  }

  Matrix4 get _transformation => Matrix4.diagonal3Values(_echelle, _echelle, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transformation);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_echelle == 1) {
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transformation,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _transformation,
        position: position,
        hitTest: (BoxHitTestResult r, Offset p) =>
            super.hitTestChildren(r, position: p),
      );
}

/// Un tableau aux couleurs du papier : une ligne d'intitules, puis des lignes de
/// hauteur fixe. La derniere colonne se range a la fin.
class TableauPapier extends StatelessWidget {
  /// Cree le tableau.
  const TableauPapier({
    required this.styles,
    required this.intitules,
    required this.lignes,
    required this.poids,
    super.key,
  });

  /// Les styles de la langue du papier.
  final StylesCarte styles;

  /// Les intitules.
  final List<String> intitules;

  /// Les lignes ; autant de valeurs que d'intitules.
  final List<List<String>> lignes;

  /// La largeur de chaque colonne, en parts.
  final List<int> poids;

  /// La hauteur des intitules.
  static const double tete = 58;

  /// La hauteur d'une ligne.
  static const double ligne = 44;

  /// La hauteur du tableau pour [n] lignes.
  static double hauteur(int n) => tete + n * ligne;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      SizedBox(
        height: tete,
        child: ColoredBox(
          color: AppPaletteFiche.lavande.background,
          child: _rangee(
            intitules,
            AppPaletteFiche.lavande.applyTo(styles.valeur(18)),
            2,
          ),
        ),
      ),
      for (final List<String> l in lignes)
        SizedBox(
          height: ligne,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: AppPaletteFiche.lavande.background,
                  width: 2,
                ),
              ),
            ),
            child: _rangee(
              l,
              AppPaletteFiche.papier.applyTo(styles.corps(21)),
              1,
            ),
          ),
        ),
    ],
  );

  Widget _rangee(List<String> cases, TextStyle style, int lignesMax) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: Row(
      children: <Widget>[
        for (final (int i, String x) in cases.indexed) ...<Widget>[
          if (i > 0) Ecart.hMd,
          Expanded(
            flex: poids[i],
            child: Align(
              alignment: i > 0 && i == cases.length - 1
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: TexteMele(
                x,
                style: style,
                maxLines: lignesMax,
                overflow: TextOverflow.ellipsis,
                reduit: true,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
