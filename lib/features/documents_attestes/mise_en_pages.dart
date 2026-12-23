// Un texte signe, coupe en pages : a la plus grande taille lisible si une page
// suffit, sinon a taille fixe sur autant de pages qu'il en faut. Jamais un texte
// rapetisse jusqu'a l'illisible, jamais une ligne perdue, jamais une signature
// seule sur sa page.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../carte_membre/dessin_carte.dart';
import '../fiche_partage/decor_fiche.dart';
import '../fiche_partage/decor_papier.dart';

/// Un paragraphe pose sur une page ; [titre] : sa premiere ligne quand c'est un
/// titre court.
@immutable
class MorceauTexte {
  /// Cree le morceau.
  const MorceauTexte(this.corps, {this.titre});

  /// Le titre, ou `null`.
  final String? titre;

  /// Le texte.
  final String corps;
}

/// Les hauteurs offertes au texte, selon la page.
@immutable
class HauteursTexte {
  /// Cree les hauteurs.
  const HauteursTexte({
    required this.seule,
    required this.premiere,
    required this.suite,
    required this.derniere,
  });

  /// La page unique, signature comprise.
  final double seule;

  /// La premiere de plusieurs pages.
  final double premiere;

  /// Une page du milieu.
  final double suite;

  /// La derniere, signature comprise.
  final double derniere;
}

/// Le texte coupe en pages.
@immutable
class TexteEnPages {
  const TexteEnPages._(this.taille, this.pages);

  /// La taille du texte, la meme sur toutes les pages.
  final double taille;

  /// Les morceaux de chaque page.
  final List<List<MorceauTexte>> pages;

  /// La plus grande et la plus petite taille sur une page unique : 12 et 10,5
  /// points une fois imprime.
  static const double _grande = 25;
  static const double _petite = 22;

  /// La taille de plusieurs pages.
  static const double _plusieurs = 23;

  /// Un titre de paragraphe tient en une ligne.
  static const int _titreCourt = 60;

  /// Le retrait du corps, sous le repere du titre.
  static const double retrait = AppSpacing.xxxl;

  /// Ce qui accompagne toujours la signature sur la derniere page.
  static const double _avecSignature = 120;

  /// Coupe [texte] pour des lignes de [largeur].
  factory TexteEnPages.couper(
    String texte, {
    required StylesCarte styles,
    required double largeur,
    required HauteursTexte hauteurs,
  }) {
    final List<MorceauTexte> tout = <MorceauTexte>[
      for (final String p in texte.split(RegExp(r'\n\s*\n')))
        if (p.trim().isNotEmpty) _lire(p.trim()),
    ];
    final _Mesure m = _Mesure(styles, largeur - retrait);
    for (double t = _grande; t >= _petite; t -= 0.5) {
      if (m.hauteur(tout, t) <= hauteurs.seule) {
        return TexteEnPages._(t, <List<MorceauTexte>>[tout]);
      }
    }
    const double t = _plusieurs;
    final List<List<MorceauTexte>> pages = <List<MorceauTexte>>[];
    List<MorceauTexte> reste = tout;
    while (reste.isNotEmpty) {
      final bool premiere = pages.isEmpty;
      final double h = m.hauteur(reste, t);
      if (!premiere && h <= hauteurs.derniere) {
        pages.add(reste);
        break;
      }
      double place = premiere ? hauteurs.premiere : hauteurs.suite;
      // La derniere page garde quelques lignes avec la signature.
      if (h - place < _avecSignature) place = h - _avecSignature;
      final (List<MorceauTexte> page, List<MorceauTexte> suite) = m.remplir(
        reste,
        t,
        place,
      );
      pages.add(page);
      reste = suite;
    }
    return TexteEnPages._(t, pages);
  }

  static MorceauTexte _lire(String p) {
    final int fin = p.indexOf('\n');
    return fin < 1 || fin > _titreCourt
        ? MorceauTexte(p)
        : MorceauTexte(p.substring(fin + 1), titre: p.substring(0, fin));
  }

  /// L'espace entre deux paragraphes.
  static double entre(double taille) => taille * 0.8;

  /// Le style d'un titre.
  static TextStyle styleTitre(StylesCarte s, double t) =>
      AppPaletteFiche.encreProfonde.applyTo(s.valeur(t));

  /// Le style du corps.
  static TextStyle styleCorps(StylesCarte s, double t) =>
      AppPaletteFiche.papier.applyTo(s.corps(t));
}

class _Mesure {
  _Mesure(this.styles, this.largeur);

  final StylesCarte styles;
  final double largeur;

  TextPainter _peintre(String x, TextStyle s) => TextPainter(
    text: TexteMele.morceaux(x, s),
    textDirection: styles.arabe ? TextDirection.rtl : TextDirection.ltr,
  )..layout(maxWidth: largeur);

  double _de(String x, TextStyle s) {
    final TextPainter p = _peintre(x, s);
    final double h = p.height;
    p.dispose();
    return h;
  }

  double _titre(MorceauTexte p, double t) =>
      p.titre == null ? 0 : _de(p.titre!, TexteEnPages.styleTitre(styles, t));

  double hauteur(List<MorceauTexte> l, double t) {
    double total = l.isEmpty ? 0 : -TexteEnPages.entre(t);
    for (final MorceauTexte p in l) {
      total +=
          TexteEnPages.entre(t) +
          _titre(p, t) +
          _de(p.corps, TexteEnPages.styleCorps(styles, t));
    }
    return total;
  }

  /// Ce qui tient dans [place], et ce qui passe a la page suivante. Avance
  /// toujours : au moins deux lignes par page.
  (List<MorceauTexte>, List<MorceauTexte>) remplir(
    List<MorceauTexte> l,
    double t,
    double place,
  ) {
    final List<MorceauTexte> page = <MorceauTexte>[];
    double libre = place;
    for (int i = 0; i < l.length; i++) {
      final MorceauTexte p = l[i];
      final double avant = (i == 0 ? 0 : TexteEnPages.entre(t)) + _titre(p, t);
      final double corps = _de(p.corps, TexteEnPages.styleCorps(styles, t));
      if (avant + corps <= libre) {
        page.add(p);
        libre -= avant + corps;
        continue;
      }
      final (String debut, String fin) = _couper(
        p.corps,
        t,
        libre - avant,
        force: page.isEmpty,
      );
      if (debut.isNotEmpty) page.add(MorceauTexte(debut, titre: p.titre));
      return (
        page,
        <MorceauTexte>[
          if (debut.isEmpty) p else if (fin.isNotEmpty) MorceauTexte(fin),
          ...l.skip(i + 1),
        ],
      );
    }
    return (page, const <MorceauTexte>[]);
  }

  /// Coupe un paragraphe entre deux lignes : deux lignes au moins de chaque
  /// cote, sinon il passe entier ([force] : la page est vide, il se coupe).
  (String, String) _couper(
    String x,
    double t,
    double place, {
    required bool force,
  }) {
    final TextPainter p = _peintre(x, TexteEnPages.styleCorps(styles, t));
    final int lignes = p.computeLineMetrics().length;
    int tient = lignes == 0 ? 0 : (place / (p.height / lignes)).floor();
    if (lignes - tient < 2) tient = lignes - 2;
    if (tient < 2) {
      if (!force) {
        p.dispose();
        return ('', x);
      }
      tient = 2;
    }
    // Le premier caractere de la ligne qui passe a la page suivante, demande a sa
    // place : la fin d'une ligne se lit autrement d'un moteur de rendu a l'autre.
    final double ligne = p.height / lignes;
    int coupe(int apres) => debutDeMot(
      x,
      p
          .getPositionForOffset(
            Offset(styles.arabe ? largeur : 0, ligne * (apres + 0.5)),
          )
          .offset,
    );
    int o = coupe(tient);
    // La fin d'un alinea (« المدة. ») ne part jamais seule en haut de la page
    // suivante : l'alinea y passe entier, s'il reste deux lignes avant lui ; sinon
    // une ligne de plus l'accompagne, ou l'article entier change de page.
    final TextStyle style = TexteEnPages.styleCorps(styles, t);
    final int alinea = o > 0 ? x.lastIndexOf('\n', o - 1) : -1;
    final int fin = x.indexOf('\n', o);
    final String seul = x.substring(o, fin < 0 ? x.length : fin).trim();
    if (seul.isNotEmpty &&
        x.substring(alinea + 1, o).trim().isNotEmpty &&
        _de(seul, style) < ligne * 1.5) {
      if (alinea > 0 && _de(x.substring(0, alinea), style) > ligne * 1.5) {
        o = alinea;
      } else if (tient > 2) {
        o = coupe(tient - 1);
      } else if (!force) {
        o = 0;
      }
    }
    p.dispose();
    return (x.substring(0, o).trimRight(), x.substring(o).trimLeft());
  }
}

/// Le debut du mot ou tombe [i] : une page ne finit jamais au milieu d'un mot.
int debutDeMot(String x, int i) {
  final RegExp vide = RegExp(r'\s');
  int o = i.clamp(0, x.length);
  if (o == x.length) return o;
  while (o > 0 && !vide.hasMatch(x[o - 1])) {
    o--;
  }
  return o == 0 ? i : o;
}

/// Les morceaux d'une page, le repere de la marque devant chaque titre.
class TexteDePage extends StatelessWidget {
  /// Cree le texte.
  const TexteDePage({
    required this.morceaux,
    required this.taille,
    required this.styles,
    super.key,
  });

  /// Les morceaux.
  final List<MorceauTexte> morceaux;

  /// La taille.
  final double taille;

  /// Les styles de la langue du papier.
  final StylesCarte styles;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (final (int i, MorceauTexte p) in morceaux.indexed) ...<Widget>[
        if (i > 0) SizedBox(height: TexteEnPages.entre(taille)),
        if (p.titre case final String titre)
          Row(
            children: <Widget>[
              SizedBox(
                width: TexteEnPages.retrait,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: RepereArc(
                    couleur: AppPaletteFiche.encreViolette.asBorderSide().color,
                    hauteur: taille * 0.85,
                  ),
                ),
              ),
              Expanded(
                child: TexteMele(
                  titre,
                  style: TexteEnPages.styleTitre(styles, taille),
                ),
              ),
            ],
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: TexteEnPages.retrait,
          ),
          child: TexteMele(
            p.corps,
            style: TexteEnPages.styleCorps(styles, taille),
          ),
        ),
      ],
    ],
  );
}
