import 'dart:math' as math;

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
/// mot coupe ; plus long, il s'abrege en fin de mot. Un nom de fichier passe a la
/// ligne apres ses signes (« compte_rendu_decembre.pdf »). Il se lit dans sa
/// langue et dans son sens, quelle que soit celle de l'application. Comme sur la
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
    this.aSonImage = false,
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

  /// Vrai quand la direction a depose une image, qui arrive par-dessus : la
  /// couleur et le signe l'attendent, sans cadre a charger ni titre qui
  /// disparaitrait sous elle.
  final bool aSonImage;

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
        // Une petite couverture n'ecrit rien : la couleur et le signe. Le Coran
        // ecrit toujours son titre, deux mots en grand : sans reseau aussi, on
        // sait ce que c'est.
        final bool coran = type == TypeRessource.quran;
        final bool nue =
            !coran && (aSonImage || largeur < ImageLivre.largeurMinimaleDuNom);
        return DecoratedBox(
          decoration: couleur.decoration(borderRadius: AppRadius.arrondiXs),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Le filet, avant le cadre ou a sa place.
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
              if (!nue && livre == null)
                ImageDuSite(cadreDocument(SorteDocument.de(type))),
              if (livre == null)
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  top: 0,
                  height: nue ? hauteur : hauteur * _hauteurDuSigne * 2,
                  child: Center(
                    child: Icon(
                      signeDe(type).repos,
                      color: couleur.onBackground,
                      size:
                          largeur * (nue ? _tailleDuSigneSeul : _tailleDuSigne),
                    ),
                  ),
                ),
              if (!nue && titre.trim().isNotEmpty)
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
                    coran: coran,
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
    this.coran = false,
  });

  final String titre;
  final String? repere;
  final String? mention;
  final AppColorPair couleur;

  /// La largeur de la couverture.
  final double carte;

  /// Le titre du Coran : dans sa police (directeur, 13/11/2026), et aussi grand
  /// que dans son image.
  final bool coran;
  static const double _grandeDuCoran = 0.24;

  /// Les tailles d'un titre, en parts de la carte : celle d'un titre court, et
  /// celle sous laquelle il s'abrege plutot que de rapetisser encore (la taille
  /// du nom dans la bande d'un livre).
  static const double _grande = 0.12;
  static const double _petite = 0.067;

  @override
  Widget build(BuildContext context) {
    MesuresTexte.suivre(MediaQuery.textScalerOf(context));
    final TextTheme textes = Theme.of(context).textTheme;
    final bool arabe = contientArabe(titre);
    final TextStyle nu = textes.titleMedium ?? const TextStyle();
    // Le Naskh n'a qu'une graisse : seul un titre latin s'epaissit.
    final TextStyle style = couleur.applyTo(
      coran
          ? AppTypography.arabeContenu(nu).copyWith(height: 1.4)
          : arabe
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
                final TextStyle complet = DefaultTextStyle.of(context).style
                    .merge(style);
                final _Pose pose = _poser(
                  titre,
                  style: complet,
                  sens: sens,
                  largeur: c.maxWidth,
                  hauteur: c.maxHeight,
                  grande: carte * (coran ? _grandeDuCoran : _grande),
                  petite: carte * _petite,
                );
                // Un `RichText` ne se choisit pas a la souris : copier la page
                // ne donne pas le titre deux fois.
                return SizedBox(
                  width: pose.largeur,
                  child: RichText(
                    text: TextSpan(
                      text: pose.texte,
                      style: complet.copyWith(fontSize: pose.taille),
                    ),
                    textAlign: TextAlign.center,
                    textDirection: sens,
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

/// Un titre pret a ecrire : ses mots, leur taille, et la largeur ou ils passent a
/// la ligne.
typedef _Pose = ({String texte, double taille, double largeur});

/// Pose [titre] dans [largeur] sur [hauteur] : aussi grand que possible, trois
/// lignes au plus, aucun mot coupe. Ses lignes sont a peu pres egales : pas de
/// petit mot seul sur la derniere. A [petite], il s'abrege.
_Pose _poser(
  String titre, {
  required TextStyle style,
  required TextDirection sens,
  required double largeur,
  required double hauteur,
  required double grande,
  required double petite,
}) => MesuresTexte.lire<_Pose>(
  ('titre', titre, style, sens, largeur, hauteur, grande, petite),
  () {
    TextPainter peintre(String texte, double taille) => MesuresTexte.peintre(
      texte,
      style.copyWith(fontSize: taille),
      sens,
      TextScaler.noScaling,
      maxLignes: CouvertureDocument.lignes,
    );
    // Le morceau le plus long, a la plus petite taille. La mesure du moteur
    // (`minIntrinsicWidth`) ne voit pas les coupures invisibles.
    final Map<String, double> larges = <String, double>{};
    double large(String texte) {
      double l = 0;
      for (final Match m in _mot.allMatches(texte)) {
        l = math.max(
          l,
          larges[m[0]!] ??= () {
            final TextPainter p = peintre(m[0]!, petite)..layout();
            final double mot = p.width;
            p.dispose();
            return mot;
          }(),
        );
      }
      return l;
    }

    _Pose? tenir(String texte, double taille) {
      final double mot = (large(texte) * taille / petite).ceilToDouble();
      final TextPainter p = peintre(texte, taille)..layout(maxWidth: largeur);
      _Pose? pose;
      if (mot <= largeur && !p.didExceedMaxLines && p.height <= hauteur) {
        final int n = p.computeLineMetrics().length;
        // Jamais moins large que son plus long mot : il se couperait sans
        // ajouter de ligne (« Apprendr / e a lire », 02/01/2027).
        double trop = mot, retenue = largeur;
        while (n > 1 && retenue - trop > 1) {
          final double milieu = (retenue + trop) / 2;
          p.layout(maxWidth: milieu);
          if (p.didExceedMaxLines || p.computeLineMetrics().length > n) {
            trop = milieu;
          } else {
            retenue = milieu;
          }
        }
        pose = (texte: texte, taille: taille, largeur: retenue.ceilToDouble());
      }
      p.dispose();
      return pose;
    }

    _Pose? auPlusGrand(String texte, {required double de, required double a}) {
      for (double taille = de; taille > a; taille *= 0.95) {
        if (tenir(texte, taille) case final _Pose pose) return pose;
      }
      return tenir(texte, a);
    }

    // Les retours a la ligne d'un titre colle ne comptent pas.
    final String mots = titre.trim().replaceAll(_blancs, ' ');
    if (auPlusGrand(mots, de: grande, a: petite) case final _Pose pose) {
      return pose;
    }
    // Un mot plus large que le cadre, meme a la plus petite taille : il passe a
    // la ligne apres ses signes, comme un nom de fichier.
    final String morceaux = mots.replaceAllMapped(
      _mot,
      (Match m) => large(m[0]!) > largeur
          ? m[0]!.replaceAllMapped(_signes, (Match s) => '${s[0]}$_coupure')
          : m[0]!,
    );
    if (morceaux != mots) {
      if (auPlusGrand(morceaux, de: grande, a: petite) case final _Pose pose) {
        return pose;
      }
    }
    final double plusLarge = large(morceaux);
    // Un vrai mot, tres long (« Anticonstitutionnellement »), se resserre.
    if (plusLarge > largeur && plusLarge * _serre <= largeur) {
      final _Pose? pose = auPlusGrand(morceaux, de: petite, a: petite * _serre);
      if (pose != null) return pose;
    }
    // Trop long : ses premiers mots, puis « … ». Un mot sans signe, plus large
    // que le cadre, s'arrete ou il peut.
    final List<int> fins = <int>[];
    for (final Match m in _mot.allMatches(morceaux)) {
      if (large(m[0]!) <= largeur) {
        fins.add(m.end);
        continue;
      }
      int fin = m.start;
      for (final String signe in m[0]!.characters) {
        fins.add(fin += signe.length);
      }
    }
    String debut(int i) =>
        '${morceaux.substring(0, fins[i]).replaceFirst(_finLegere, '')}\u2026';
    // Le plus long debut qui tient : la recherche coupe en deux.
    int bas = 0, haut = fins.length - 1;
    while (bas < haut) {
      final int milieu = (bas + haut + 1) ~/ 2;
      if (tenir(debut(milieu), petite) != null) {
        bas = milieu;
      } else {
        haut = milieu - 1;
      }
    }
    return tenir(debut(bas), petite) ??
        (texte: debut(bas), taille: petite, largeur: largeur);
  },
);

/// Ce qu'un vrai mot peut encore rapetisser, sous la plus petite taille d'un
/// titre. Un mot plus long n'est pas un mot.
const double _serre = 0.75;

/// Une coupure de ligne permise, qui ne se voit pas (U+200B).
const String _coupure = '\u200B';

/// Les blancs ou une ligne se coupe : pas les espaces insecables.
final RegExp _blancs = RegExp(r'[^\S\u00A0\u2007\u202F]+');

/// Un mot, ou le morceau d'un nom de fichier.
final RegExp _mot = RegExp('[^ $_coupure]+');

/// Les signes d'un nom de fichier, quand une lettre les suit.
final RegExp _signes = RegExp(r'[_.\-+=/\\]+(?=[^_.\-+=/\\])');

/// Ce qui ne precede pas des points de suspension.
final RegExp _finLegere = RegExp(
  '[ \u00A0$_coupure,;:._+=/\\\\\u060C\u061B\u00B7-]+\$',
);
