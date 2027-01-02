// La couverture d'un support, comme un livre pose sur une etagere.
//
//
// Deux maquettes, un seul composant :
// - **un livre ou un document** ([CouvertureDocument]) : la couleur du livre,
// ou celle de la sorte de document, son titre, le cadre « Le jardin » (directeur,
// 23/12/2026) ;
// - **le Coran** : violet profond de la marque, double filet lavande,
// medaillon, « القرآن الكريم » en arabe dans la police KFGQPC Uthman Taha
// Naskh, l'edition dessous. Aucune marque de l'academie (ce n'est pas un livre
// de l'academie), aucune image d'un mushaf reel, aucun verset. Le KFGQPC ne
// publie aucune couverture reutilisable.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/strings.g.dart';
import '../tc_bibliotheque/couverture_ressource.dart';
import '../tc_bibliotheque/couvertures_livres.dart';
import '../tc_bibliotheque/library_resource.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'couverture_document.dart';
import 'image_livre.dart';

/// La couverture d'un support : un livre, un document, ou la couverture standard
/// du Coran. La meme dans la Bibliotheque et sur l'etagere de la salle.
///
/// **Aucune couleur n'est posee ici** : elles viennent de
/// [AppCouleursCouverture], identiques en clair et en sombre (une couverture
/// est un objet). Le titre ne se reduit que si la hauteur manque, jamais en
/// coupant un mot ; il est lu en entier, dans la langue de l'interface, par le
/// lecteur d'ecran.
class CouvertureSupport extends StatelessWidget {
  /// Cree une couverture.
  ///
  /// Le Coran a toujours son image : elle vient de son type, l'appelant n'a pas
  /// a la nommer (02/01/2027, l'ancienne couverture restait sur l'accueil).
  const CouvertureSupport({
    required this.titre,
    required this.couverture,
    this.mention,
    this.repere,
    this._livre,
    this.aSonImage = false,
    super.key,
  });

  /// Le titre du support, dans la langue de l'interface : ecrit sur la
  /// couverture de l'academie, lu par le lecteur d'ecran (le Coran ecrit, lui,
  /// son titre arabe).
  final String titre;

  /// Ce qui choisit la couverture : le type du support.
  final CouvertureRessource couverture;

  /// Une mention courte sous le titre (« A valider »), ou `null`.
  final String? mention;

  /// Le repere du support dans le parcours (« Etape 1 »), ou `null`.
  final String? repere;

  /// La couverture dessinee du livre, quand il en a une : elle se pose sur la
  /// couverture ci-dessous des que son image est la. Un support a valider garde
  /// la couverture qui porte sa mention.
  CouvertureLivre? get livre =>
      _livre ?? (coran ? CouvertureLivre.moushaf : null);
  final CouvertureLivre? _livre;

  /// Vrai quand une image deposee par la direction arrive par-dessus.
  final bool aSonImage;

  /// Le rapport largeur sur hauteur : celui d'un livre, jamais un carre.
  static const double rapport = 3 / 4;

  /// En dessous, une couverture est petite (une ligne de liste).
  static const double largeurPetite = 96;

  /// La part du blanc reprise par le dos et le filet de l'academie.
  static const double opaciteFilet = 0.36;

  /// Vrai pour la couverture du Coran.
  bool get coran => couverture.type == TypeRessource.quran;

  @override
  Widget build(BuildContext context) {
    final String? mention = this.mention;
    return Semantics(
      label: <String>[titre, ?repere, ?mention].join(', '),
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: rapport,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) => coran
                  ? _CouvertureCoran(largeur: c.maxWidth)
                  : CouvertureDocument(
                      titre: titre,
                      type: couverture.type,
                      livre: mention == null ? livre : null,
                      aSonImage: aSonImage,
                      repere: repere,
                      mention: mention,
                    ),
            ),
            if (livre case final CouvertureLivre l when mention == null)
              ClipRRect(
                borderRadius: AppRadius.arrondiXs,
                child: ImageLivre(livre: l),
              ),
          ],
        ),
      ),
    );
  }
}

/// La couverture standard du Coran : violet profond de la marque, double filet
/// lavande, medaillon, « القرآن الكريم » et l'edition, toujours en arabe.
class _CouvertureCoran extends StatelessWidget {
  const _CouvertureCoran({required this.largeur});

  final double largeur;

  @override
  Widget build(BuildContext context) {
    const AppColorPair fond = AppCouleursCouverture.coran;
    final Color filet = AppCouleursCouverture.filetCoran.asBorderSide().color;
    final double marge = largeur / 14;
    final String titre = t.salle.etagere.coranCouverture.titre;
    final String edition = t.salle.etagere.coranCouverture.edition;
    // Le titre arabe suit sa propre direction, quelle que soit la langue de
    // l'interface.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DecoratedBox(
        decoration: fond.decoration(borderRadius: AppRadius.arrondiXs),
        child: Padding(
          padding: EdgeInsets.all(marge),
          // Le double filet, classique des couvertures de mushaf.
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.fromBorderSide(
                BorderSide(color: filet, width: AppSpacing.xs / 2),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(marge / 2),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.fromBorderSide(BorderSide(color: filet)),
                ),
                child: Padding(
                  padding: EdgeInsets.all(marge / 2),
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 4 / 5,
                      // Le medaillon : un ovale a filet filet.
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: OvalBorder(side: BorderSide(color: filet)),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(marge),
                          child: _Ajuste(
                            mots: titre,
                            style: _styleTitre,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  titre,
                                  key: const ValueKey<String>(
                                    'couverture-coran-titre',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: fond.applyTo(_styleTitre),
                                ),
                                Ecart.vXs,
                                Text(
                                  edition,
                                  textAlign: TextAlign.center,
                                  style: fond.applyTo(_styleEdition),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// KFGQPC Uthman Taha Naskh (licence du Complexe : usage, copie et
  /// distribution gratuits, sans modification de la police) : la police des
  /// documents arabes de l'application.
  static final TextStyle _styleTitre = AppTypography.arabeContenu(
    AppTypography.document(taille: AppSpacing.xxxl, interligne: 1.4),
  );

  static final TextStyle _styleEdition = AppTypography.arabeContenu(
    AppTypography.document(taille: AppSpacing.lg, interligne: 1.4),
  );
}

/// Pose [child] dans toute la largeur disponible, au moins celle du mot le
/// plus long de [mots] au [style] donne, puis le reduit si la place manque :
/// jamais un mot coupe, jamais un debordement.
class _Ajuste extends StatelessWidget {
  const _Ajuste({required this.mots, required this.style, required this.child});

  final String mots;
  final TextStyle style;
  final Widget child;

  double _motLePlusLong(BuildContext context) {
    double largeur = 0;
    for (final String mot in mots.split(RegExp(r'\s+'))) {
      final TextPainter peintre = TextPainter(
        text: TextSpan(text: mot, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      largeur = math.max(largeur, peintre.width.ceilToDouble());
      peintre.dispose();
    }
    return largeur;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) => FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: math.max(c.maxWidth, _motLePlusLong(context)),
        child: child,
      ),
    ),
  );
}
