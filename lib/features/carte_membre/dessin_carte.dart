// La carte de membre, dessinee au dixieme de millimetre (856 x 540 pour
// 85,6 x 54 mm).
//
// Une seule idee : la porte du logo traverse la carte. Au recto, la personne se
// tient dans la porte (sa photo, ou la porte ouverte de l'academie) ; au verso,
// au meme endroit du plastique, la porte s'ouvre sur le code de verification.
// Les deux faces ont donc leurs mesures en commun, et une carte retournee ou
// pliee garde sa porte en place.
//
// Chaque espace a sa robe, prise dans la palette des affiches : on reconnait un
// eleve d'un enseignant avant de lire. Aucun texte sous 6 points une fois
// imprime, un QR de plus de 20 mm avec sa zone de silence.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/documents/carte_membre.dart';
import '../../core/documents/format_page.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_bibliotheque/contenu_arabe.dart' show contientArabe;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/ornement_marque.dart';
import '../fiche_partage/decor_fiche.dart';
import 'textes_carte.dart';

/// Les couleurs d'un espace : le fond, la bande du role et le logo qui s'y lit.
@immutable
class RobeCarte {
  const RobeCarte._(this.fond, this.bande, this.logo);

  /// La robe d'un espace.
  factory RobeCarte.de(EspaceCarte espace) => switch (espace) {
    EspaceCarte.eleve => const RobeCarte._(
      AppPaletteFiche.violet,
      AppPaletteFiche.lavande,
      FondLogo.violet,
    ),
    EspaceCarte.tuteur => const RobeCarte._(
      AppPaletteFiche.lavande,
      AppPaletteFiche.violetProfond,
      FondLogo.page,
    ),
    EspaceCarte.enseignant => const RobeCarte._(
      AppPaletteFiche.violetProfond,
      AppPaletteFiche.lavande,
      FondLogo.violet,
    ),
    EspaceCarte.equipe => const RobeCarte._(
      AppPaletteFiche.papier,
      AppPaletteFiche.violet,
      FondLogo.page,
    ),
    EspaceCarte.direction => const RobeCarte._(
      AppPaletteFiche.encre,
      AppPaletteFiche.lavande,
      FondLogo.violet,
    ),
  };

  /// Le fond de la carte et l'encre du texte.
  final AppColorPair fond;

  /// La bande du role.
  final AppColorPair bande;

  /// Le fond que voit le logo, d'ou sa couleur.
  final FondLogo logo;

  /// Un fond blanc : la porte du verso, blanche elle aussi, prend un contour.
  bool get surPapier => fond == AppPaletteFiche.papier;
}

/// Les styles d'une carte, en unites de dessin. Une carte ne suit ni la taille
/// de texte ni le theme de l'appareil.
class StylesCarte {
  /// Cree les styles d'une carte en arabe ou non.
  StylesCarte({required this.arabe});

  /// La carte est en arabe : le texte courant passe au Naskh.
  final bool arabe;

  static final TextTheme _t = AppTypography.standard;

  /// Le Naskh se lit plus petit que le latin a taille egale.
  TextStyle _texte(TextStyle? base, double taille, {double arabeFois = 1.2}) =>
      AppTypography.communication(
        base ?? const TextStyle(),
        arabe: arabe,
      ).copyWith(
        fontSize: arabe ? taille * arabeFois : taille,
        height: arabe ? 1.4 : 1.3,
      );

  /// Un nom, dans la police de son ecriture : un nom latin garde le titre latin
  /// sur une carte en arabe, et l'inverse.
  TextStyle nom(String nom, double taille) => AppTypography.communication(
    _t.headlineLarge ?? const TextStyle(),
    arabe: contientArabe(nom),
  ).copyWith(fontSize: taille, height: contientArabe(nom) ? 1.35 : 1.12);

  /// Le role, dans sa bande.
  TextStyle role(double taille) =>
      _texte(_t.titleLarge, taille).copyWith(height: arabe ? 1.5 : 1.35);

  /// Un titre du verso.
  TextStyle titre(double taille) => _texte(_t.titleLarge, taille);

  /// Un intitule ou une phrase.
  TextStyle corps(double taille) => _texte(_t.bodyMedium, taille);

  /// Une valeur qui se lit d'abord (une date en toutes lettres).
  TextStyle valeur(double taille) => _texte(_t.labelLarge, taille);

  /// Une suite de chiffres et de lettres latines (matricule, code, adresse) :
  /// toujours en chiffres tabulaires latins, de gauche a droite.
  static TextStyle latin(double taille, {bool fort = true}) =>
      AppTypography.tabulaire(
        (fort ? _t.labelLarge : _t.bodyMedium) ?? const TextStyle(),
      ).copyWith(fontSize: taille, height: 1.2);
}

/// Une suite latine, de gauche a droite meme sur une carte en arabe.
class SuiteLatine extends StatelessWidget {
  /// Cree la suite.
  const SuiteLatine(this.texte, {required this.style, super.key});

  /// Le texte.
  final String texte;

  /// Son style, couleur comprise.
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Text(texte, maxLines: 1, style: style),
  );
}

/// Les mesures communes aux deux faces.
abstract final class MesuresCarte {
  /// Le papier.
  static const FormatPage format = FormatPage.carte;

  /// La marge autour du contenu : 4,8 mm.
  static const double marge = AppSpacing.titreEcran;

  /// La largeur de la porte.
  static const double porte = 272;

  /// Le haut de la porte ; son pied est au bord de la carte.
  static const double hautPorte = 56;

  /// Le cote du QR : 20,8 mm.
  static const double qr = 208;

  /// La zone de silence du QR : quatre modules au moins.
  static const double silence = (porte - qr) / 2;

  /// La hauteur du logo.
  static const double logo = 76;

  /// Un texte qui ne descend jamais sous 6 points.
  static const double petit = 23;
}

/// Le recto : le logo, le nom, le role, le matricule, et la personne dans la
/// porte.
class RectoCarte extends StatelessWidget {
  /// Cree le recto.
  const RectoCarte({
    required this.faits,
    required this.textes,
    this.photo,
    super.key,
  });

  /// Les faits imprimes.
  final FaitsCarte faits;

  /// Les mots, dans la langue de la carte.
  final Traductions textes;

  /// La photo, deja decodee ; `null` : la porte ouverte.
  final ui.Image? photo;

  /// La cle du nom.
  static const Key cleNom = ValueKey<String>('carte-nom');

  /// La cle du matricule.
  static const Key cleMatricule = ValueKey<String>('carte-matricule');

  @override
  Widget build(BuildContext context) {
    final RobeCarte robe = RobeCarte.de(faits.espace);
    final StylesCarte s = StylesCarte(arabe: faits.langue == LangueCarte.ar);
    const double m = MesuresCarte.marge;
    return _FaceCarte(
      robe: robe,
      langue: faits.langue,
      enfants: <Widget>[
        PositionedDirectional(
          end: m,
          top: MesuresCarte.hautPorte,
          bottom: 0,
          width: MesuresCarte.porte,
          child: PorteCarte(robe: robe, photo: photo),
        ),
        PositionedDirectional(
          start: m,
          top: m,
          bottom: m,
          end: m + MesuresCarte.porte + AppSpacing.xxxl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              LogoCarte(hauteur: MesuresCarte.logo, fond: robe.logo),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TitreAjuste(
                        faits.nomComplet,
                        key: cleNom,
                        lignes: 3,
                        hauteurMax: 184,
                        styles: <TextStyle>[
                          for (final double t in const <double>[
                            60,
                            52,
                            44,
                            36,
                            30,
                          ])
                            robe.fond.applyTo(s.nom(faits.nomComplet, t)),
                        ],
                      ),
                      Ecart.vLg,
                      BandeSituation(
                        texte: roleCarte(textes, faits),
                        style: s.role(30),
                        couleur: robe.bande,
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                textes.carteMembre.carte.matricule,
                style: robe.fond.applyTo(s.corps(MesuresCarte.petit)),
              ),
              SuiteLatine(
                faits.matricule,
                key: cleMatricule,
                style: robe.fond.applyTo(StylesCarte.latin(40)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Le verso : la porte s'ouvre sur le code a scanner ; a cote, comment verifier
/// et jusqu'a quand la carte est valable.
class VersoCarte extends StatelessWidget {
  /// Cree le verso d'une carte creee ([FaitsCarte.code] et
  /// [FaitsCarte.valableJusquAu] sont connus).
  const VersoCarte({required this.faits, required this.textes, super.key});

  /// Les faits imprimes.
  final FaitsCarte faits;

  /// Les mots, dans la langue de la carte.
  final Traductions textes;

  /// La cle du QR.
  static const Key cleQr = ValueKey<String>('carte-qr');

  /// La cle du code.
  static const Key cleCode = ValueKey<String>('carte-code');

  @override
  Widget build(BuildContext context) {
    final RobeCarte robe = RobeCarte.de(faits.espace);
    final StylesCarte s = StylesCarte(arabe: faits.langue == LangueCarte.ar);
    final k = textes.carteMembre.carte;
    final DateTime? fin = faits.valableJusquAu;
    const double m = MesuresCarte.marge;
    final TextStyle petit = robe.fond.applyTo(s.corps(MesuresCarte.petit));
    // L'intitule et sa valeur sur la meme ligne : le verso respire.
    Widget fait(String intitule, String valeur) => Text.rich(
      TextSpan(
        style: petit,
        children: <InlineSpan>[
          TextSpan(text: '$intitule '),
          TextSpan(
            text: valeur,
            style: robe.fond.applyTo(s.valeur(MesuresCarte.petit)),
          ),
        ],
      ),
    );
    return _FaceCarte(
      robe: robe,
      langue: faits.langue,
      enfants: <Widget>[
        PositionedDirectional(
          start: m,
          top: MesuresCarte.hautPorte,
          bottom: 0,
          width: MesuresCarte.porte,
          child: _PorteOuverte(
            contour: robe.surPapier,
            child: Column(
              children: <Widget>[
                const Expanded(
                  child: Center(
                    child: BrandLogo(
                      variante: VarianteLogo.symbole,
                      hauteur: MesuresCarte.logo,
                    ),
                  ),
                ),
                QrImageView(
                  key: cleQr,
                  data: lienVerification(
                    faits.langue,
                    faits.code ?? '',
                  ).toString(),
                  padding: EdgeInsets.zero,
                  size: MesuresCarte.qr,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  backgroundColor: AppPaletteFiche.papier.background,
                  eyeStyle: QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: AppPaletteFiche.papier.onBackground,
                  ),
                  dataModuleStyle: QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: AppPaletteFiche.papier.onBackground,
                  ),
                ),
                const SizedBox(height: m),
              ],
            ),
          ),
        ),
        PositionedDirectional(
          start: m + MesuresCarte.porte + AppSpacing.xxxl,
          top: m,
          bottom: m,
          end: m,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(k.verifier, style: robe.fond.applyTo(s.titre(36))),
              Ecart.vSm,
              Text(k.scanner, style: petit),
              SuiteLatine(
                adresseVerification(faits.langue),
                style: robe.fond.applyTo(StylesCarte.latin(MesuresCarte.petit)),
              ),
              Ecart.vMd,
              SuiteLatine(
                faits.codeLisible ?? '',
                key: cleCode,
                style: robe.fond.applyTo(StylesCarte.latin(42)),
              ),
              const Spacer(),
              fait(k.depuis, moisCarte(textes, faits.membreDepuis)),
              Ecart.vSm,
              if (fin != null) fait(k.jusquAu, dateCarte(textes, fin)),
              const Spacer(),
              Text(
                mentionCarte(textes),
                style: petit.copyWith(height: s.arabe ? 1.4 : 1.25),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Une face : son fond, son sens de lecture, sa taille.
class _FaceCarte extends StatelessWidget {
  const _FaceCarte({
    required this.robe,
    required this.langue,
    required this.enfants,
  });

  final RobeCarte robe;
  final LangueCarte langue;
  final List<Widget> enfants;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: langue == LangueCarte.ar
        ? TextDirection.rtl
        : TextDirection.ltr,
    child: SizedBox.fromSize(
      size: MesuresCarte.format.taille,
      child: ColoredBox(
        color: robe.fond.background,
        child: Stack(children: enfants),
      ),
    ),
  );
}

/// Le logo cale sur la marge : sa zone de protection deborde dans la marge, le
/// dessin, lui, s'aligne sur le texte.
class LogoCarte extends StatelessWidget {
  /// Cree le logo.
  const LogoCarte({required this.hauteur, required this.fond, super.key});

  /// La hauteur du dessin.
  final double hauteur;

  /// Le fond qui le porte.
  final FondLogo fond;

  @override
  Widget build(BuildContext context) {
    final double zone = hauteur * BrandLogo.zoneProtection;
    final double largeur =
        hauteur * BrandLogo.dessin(VarianteLogo.horizontal).proportion;
    return SizedBox(
      width: largeur,
      height: hauteur,
      child: OverflowBox(
        maxWidth: largeur + 2 * zone,
        maxHeight: hauteur + 2 * zone,
        child: BrandLogo(
          variante: VarianteLogo.horizontal,
          hauteur: hauteur,
          fond: fond,
        ),
      ),
    );
  }
}

/// La porte du recto : la photo de la personne debout dans l'arche du logo ;
/// sans photo, la porte ouverte de l'academie, entiere.
class PorteCarte extends StatelessWidget {
  /// Cree la porte.
  const PorteCarte({required this.robe, this.photo, super.key});

  /// Les couleurs.
  final RobeCarte robe;

  /// La photo, deja decodee.
  final ui.Image? photo;

  /// La cle de la photo.
  static const Key clePhoto = ValueKey<String>('carte-photo');

  @override
  Widget build(BuildContext context) {
    final ui.Image? image = photo;
    if (image == null) return _PorteAcademie(robe: robe);
    return ClipPath(
      key: clePhoto,
      clipper: const DecoupePorte(),
      child: RawImage(
        image: image,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

/// L'ornement du logo (la porte entrouverte), jamais recadre : il se tient a la
/// marge du bas, a la largeur de la porte.
class _PorteAcademie extends StatelessWidget {
  const _PorteAcademie({required this.robe});

  final RobeCarte robe;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: MesuresCarte.marge),
    child: Align(
      alignment: AlignmentDirectional.bottomEnd,
      child: OrnementCarte(fond: robe.logo),
    ),
  );
}

/// L'ornement plein, a la hauteur qui lui est laissee.
class OrnementCarte extends StatelessWidget {
  /// Cree l'ornement.
  const OrnementCarte({required this.fond, super.key});

  /// Le fond qui le porte, d'ou sa couleur.
  final FondLogo fond;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: FittedBox(
      alignment: AlignmentDirectional.bottomEnd,
      child: OrnementMarque(taille: TailleOrnement.grand, fond: fond),
    ),
  );
}

/// La porte blanche du verso.
class _PorteOuverte extends StatelessWidget {
  const _PorteOuverte({required this.contour, required this.child});

  final bool contour;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PeintrePorte(contour: contour),
    child: child,
  );
}

class _PeintrePorte extends CustomPainter {
  _PeintrePorte({required this.contour});

  final bool contour;

  @override
  void paint(Canvas canvas, Size size) {
    // Le seuil passe sous le bord de la carte : le contour n'y trace pas de
    // ligne.
    final Path porte = cheminPorte(
      Size(size.width, size.height + AppSpacing.sm),
    );
    canvas.drawPath(porte, Paint()..color = AppPaletteFiche.papier.background);
    if (!contour) return;
    canvas.drawPath(
      porte,
      Paint()
        ..color = AppPaletteFiche.violet.background
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
  }

  @override
  bool shouldRepaint(_PeintrePorte ancien) => ancien.contour != contour;
}

/// L'arche du logo a la largeur de [taille], ses montants prolonges jusqu'au
/// bas : la porte se tient debout, sa courbe n'est jamais etiree.
Path cheminPorte(Size taille) {
  final double echelle = taille.width / largeurArc;
  final double pied = hauteurArc * echelle;
  final Path arche = cheminArcLogo.transform(
    (Matrix4.identity()..scaleByDouble(echelle, echelle, 1, 1)).storage,
  );
  if (pied >= taille.height) return arche;
  return Path.combine(
    PathOperation.union,
    arche,
    Path()..addRect(Rect.fromLTRB(0, pied - 1, taille.width, taille.height)),
  );
}

/// La decoupe d'une photo dans la porte.
class DecoupePorte extends CustomClipper<Path> {
  /// Cree la decoupe.
  const DecoupePorte();

  @override
  Path getClip(Size size) => cheminPorte(size);

  @override
  bool shouldReclip(DecoupePorte ancien) => false;
}
