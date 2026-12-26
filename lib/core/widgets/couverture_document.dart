import 'package:flutter/material.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../icons/app_icons.dart';
import '../tc_bibliotheque/contenu_arabe.dart';
import '../tc_bibliotheque/couverture_ressource.dart';
import '../tc_bibliotheque/couvertures_livres.dart';
import '../tc_bibliotheque/library_resource.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';
import 'image_livre.dart';

/// La couverture d'un document qui n'a pas d'image : le cadre des livres (« Le
/// jardin », choisi par le directeur le 23/12/2026), une couleur et un signe par
/// [SorteDocument], et **son titre ecrit dedans**.
///
/// Le titre est aussi grand que le cadre le permet, trois lignes au plus, aucun
/// mot coupe ; plus long, il s'abrege en fin de mot. Il se lit dans sa langue et
/// dans son sens, quelle que soit celle de l'application. Comme sur la
/// couverture d'un livre, il fait partie de l'image : il ne suit pas
/// l'agrandissement des textes et ne se choisit pas a la souris ; il est ecrit a
/// cote, a la bonne taille.
///
/// Le cadre est une image du site. Avant qu'elle vienne, ou si elle ne vient
/// pas, la couleur, le signe et le titre sont deja la : rien ne saute.
class CouvertureDocument extends StatelessWidget {
  /// Cree la couverture.
  const CouvertureDocument({
    required this.titre,
    required this.type,
    super.key,
    this.livre,
    this.repere,
    this.mention,
  });

  /// Le titre du document.
  final String titre;

  /// Son type.
  final TypeRessource type;

  /// Le livre de l'academie dont l'image arrive : sa couleur est la avant elle,
  /// et le cadre des documents ne se charge pas pour rien.
  final CouvertureLivre? livre;

  /// Le repere dans le parcours (« Etape 1 »), au-dessus du titre, ou `null`.
  final String? repere;

  /// Une mention courte (« A valider »), sous le titre, ou `null`.
  final String? mention;

  /// Le nombre de lignes d'un titre, au plus.
  static const int lignes = 3;

  /// Tout se compte en parts de la carte, comme dans les images (900 sur 1200).
  static const double _hauteurDuSigne = 0.31;
  static const double _tailleDuSigne = 0.105;
  static const double _tailleDuSigneSeul = 0.4;

  /// Le signe d'un type.
  static AppIcon signeDe(TypeRessource type) => switch (type) {
    TypeRessource.quran => AppIcons.coran,
    TypeRessource.texteStructure => AppIcons.texteStructure,
    TypeRessource.pdf => AppIcons.fichierPdf,
    TypeRessource.image => AppIcons.image,
    TypeRessource.lecon => AppIcons.lecon,
    TypeRessource.audio => AppIcons.audio,
    TypeRessource.video => AppIcons.video,
    TypeRessource.lienExterne => AppIcons.lien,
  };

  /// La couleur d'une couverture, la meme que dans son image.
  static AppColorPair couleurDe(TypeRessource type, [CouvertureLivre? livre]) =>
      switch (livre) {
        CouvertureLivre.moushaf => AppCouleursCouverture.coran,
        CouvertureLivre.amma => AppCouleursCouverture.lavande,
        CouvertureLivre.apprendre => AppCouleursCouverture.terre,
        CouvertureLivre.ablutions => AppCouleursCouverture.eau,
        CouvertureLivre.priere => AppCouleursCouverture.vert,
        CouvertureLivre.invocations => AppCouleursCouverture.roi,
        null => switch (SorteDocument.de(type)) {
          SorteDocument.document => AppCouleursCouverture.prune,
          SorteDocument.image => AppCouleursCouverture.olive,
          SorteDocument.audio => AppCouleursCouverture.magenta,
          SorteDocument.video => AppCouleursCouverture.nuit,
          SorteDocument.lien => AppCouleursCouverture.or,
        },
      };

  @override
  Widget build(BuildContext context) {
    final AppColorPair couleur = couleurDe(type, livre);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double largeur = c.maxWidth;
        final double hauteur = c.maxHeight;
        final bool petite = largeur < ImageLivre.largeurMinimaleDuNom;
        return DecoratedBox(
          decoration: couleur.decoration(borderRadius: AppRadius.arrondiXs),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Le filet, avant l'image et sur une petite couverture.
              Padding(
                padding: EdgeInsets.all(largeur / 20),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.fromBorderSide(
                      BorderSide(
                        color: couleur.onBackground.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
              ),
              if (!petite && livre == null)
                ImageDuSite(cadreDocument(SorteDocument.de(type))),
              if (livre == null)
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  top: 0,
                  height: petite ? hauteur : hauteur * _hauteurDuSigne * 2,
                  child: Center(
                    child: Icon(
                      signeDe(type).repos,
                      color: couleur.onBackground,
                      size:
                          largeur *
                          (petite ? _tailleDuSigneSeul : _tailleDuSigne),
                    ),
                  ),
                ),
              if (!petite && titre.trim().isNotEmpty)
                PositionedDirectional(
                  start: largeur * 0.15,
                  end: largeur * 0.15,
                  top: hauteur * (livre == null ? 0.395 : 0.2),
                  bottom: hauteur * (livre == null ? 0.225 : 0.2),
                  child: _Mots(
                    titre: titre,
                    repere: repere,
                    mention: mention,
                    couleur: couleur,
                    carte: largeur,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Le titre, entre son repere et sa mention.
class _Mots extends StatelessWidget {
  const _Mots({
    required this.titre,
    required this.repere,
    required this.mention,
    required this.couleur,
    required this.carte,
  });

  final String titre;
  final String? repere;
  final String? mention;
  final AppColorPair couleur;

  /// La largeur de la couverture.
  final double carte;

  /// Les tailles d'un titre, en parts de la carte : celle d'un titre court, et
  /// celle sous laquelle il s'abrege plutot que de rapetisser encore (la taille
  /// du nom dans la bande d'un livre).
  static const double _grande = 0.12;
  static const double _petite = 0.067;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final bool arabe = contientArabe(titre);
    final TextStyle nu = textes.titleMedium ?? const TextStyle();
    // Le Naskh n'a qu'une graisse : seul un titre latin s'epaissit.
    final TextStyle style = couleur.applyTo(
      arabe
          ? AppTypography.communication(nu, arabe: true)
          : AppTypography.graisse(nu, FontWeight.w700).copyWith(height: 1.15),
    );
    final TextStyle petit = couleur.applyTo(
      (textes.labelMedium ?? const TextStyle()).copyWith(
        fontSize: carte * _petite,
        height: 1.2,
      ),
    );
    Widget ligne(String mots) => TexteSansCoupure(
      mots,
      lignesAbrege: 1,
      textAlign: TextAlign.center,
      style: petit,
    );
    return MediaQuery.withNoTextScaling(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: carte * 0.03,
        children: <Widget>[
          if (repere case final String r) ligne(r),
          Flexible(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final TextDirection sens = commenceParArabe(titre)
                    ? TextDirection.rtl
                    : TextDirection.ltr;
                final PoseDuTitre pose = poserTitre(
                  titre,
                  style: DefaultTextStyle.of(context).style.merge(style),
                  sens: sens,
                  largeur: c.maxWidth,
                  hauteur: c.maxHeight,
                  grande: carte * _grande,
                  petite: carte * _petite,
                );
                return Directionality(
                  textDirection: sens,
                  child: SizedBox(
                    width: pose.largeur,
                    child: TexteSansCoupure(
                      titre,
                      lignesAbrege: pose.entier
                          ? null
                          : CouvertureDocument.lignes,
                      textAlign: TextAlign.center,
                      style: style.copyWith(fontSize: pose.taille),
                      dessine: true,
                    ),
                  ),
                );
              },
            ),
          ),
          if (mention case final String m) ligne(m),
        ],
      ),
    );
  }
}

/// La taille d'un titre, la largeur ou il passe a la ligne, et s'il y tient
/// entier.
typedef PoseDuTitre = ({double taille, double largeur, bool entier});

/// Pose [titre] dans [largeur] sur [hauteur] : aussi grand que possible, trois
/// lignes au plus, aucun mot coupe. Ses lignes sont a peu pres egales : pas de
/// petit mot seul sur la derniere. A [petite], il s'abrege.
@visibleForTesting
PoseDuTitre poserTitre(
  String titre, {
  required TextStyle style,
  required TextDirection sens,
  required double largeur,
  required double hauteur,
  required double grande,
  required double petite,
}) => MesuresTexte.lire<PoseDuTitre>(
  ('titre', titre, style, sens, largeur, hauteur, grande, petite),
  () {
    for (double taille = grande; ; taille *= 0.95) {
      final bool derniere = taille <= petite;
      final double t = derniere ? petite : taille;
      final TextPainter p = MesuresTexte.peintre(
        titre,
        style.copyWith(fontSize: t),
        sens,
        TextScaler.noScaling,
        maxLignes: CouvertureDocument.lignes,
      )..layout();
      // Le mot le plus long se mesure sans largeur.
      final double mot = p.minIntrinsicWidth.ceilToDouble();
      p.layout(maxWidth: largeur);
      final bool tient =
          mot <= largeur && !p.didExceedMaxLines && p.height <= hauteur;
      if (!tient && !derniere) {
        p.dispose();
        continue;
      }
      double retenue = largeur;
      if (tient) {
        final int n = p.computeLineMetrics().length;
        double trop = mot - 1;
        while (n > 1 && retenue - trop > 1) {
          final double milieu = (retenue + trop) / 2;
          p.layout(maxWidth: milieu);
          if (p.didExceedMaxLines || p.computeLineMetrics().length > n) {
            trop = milieu;
          } else {
            retenue = milieu;
          }
        }
      }
      p.dispose();
      return (
        taille: mot > largeur ? t * largeur / mot : t,
        largeur: retenue.ceilToDouble(),
        entier: tient,
      );
    }
  },
);
