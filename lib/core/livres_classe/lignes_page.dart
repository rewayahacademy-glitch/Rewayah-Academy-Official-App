import 'dart:ui';

import 'livre_lu.dart';

/// Un verset sur une page : son numero, ses mots, une bande par ligne ou il
/// passe, et la couleur que la page leur donne (son rang dans
/// [LivreLu.couleurs]).
typedef VersetLu = ({
  int numero,
  List<String> mots,
  List<Rect> bandes,
  int couleur,
});

/// Ce qu'une page donne a lire : ses lignes, une a une, et ses versets.
///
/// Tout se lit dans son dessin ([PageLue.ordres]) : une ligne est la bande de
/// couleur qui la porte, ou l'espace entre deux filets d'un tableau. Rien n'est
/// ajoute aux fichiers des livres, et aucun texte n'est recopie.
class PageALire {
  PageALire._(this.lignes, this.versets);

  /// Ce que [page] donne a lire dans [livre], un livre de lecture ; lu une fois
  /// par page.
  factory PageALire.de(LivreLu livre, String version, PageLue page) =>
      _lues[page] ??= PageALire(
        livre,
        page,
        premierVerset: livre.coran
            ? 1
            : livre
                  .chapitres(version)
                  .elementAtOrNull(page.lieu.chapitre - 1)
                  ?.versets
                  ?.premier,
      );

  /// Lit [page]. [premierVerset] : le verset que compte la ligne 1 de son lieu,
  /// quand la page se lit verset par verset (1 pour le Coran ; le premier de la
  /// lecon, quand elle apprend une sourate).
  factory PageALire(LivreLu livre, PageLue page, {int? premierVerset}) {
    final List<RRect> cadres = _cadres(livre, page);
    return PageALire._(
      _lignes(livre, page, cadres),
      premierVerset == null
          ? const <VersetLu>[]
          : _versets(livre, page, cadres, premierVerset),
    );
  }

  static final Expando<PageALire> _lues = Expando<PageALire>();

  /// Les lignes, de haut en bas, dans les unites de la page : celles que le
  /// livre numerote, quand il les numerote.
  final List<RRect> lignes;

  /// Les versets, dans l'ordre ; vide quand la page se lit ligne par ligne.
  final List<VersetLu> versets;

  // Les lignes ----------------------------------------------------------------

  /// Une ligne va presque d'un bord a l'autre ; un cadre plus etroit est un
  /// dessin, ou une marque sous un morceau de mot.
  static const double _presqueToute = 0.8;

  /// Le bord d'une page.
  static const double _marge = 30;

  static bool _pareil(double a, double b) => (a - b).abs() < 1;

  /// Les cadres d'un bord a l'autre, du plus petit au plus grand : une bande de
  /// couleur (deux cote a cote quand un verset finit au milieu de la ligne), le
  /// contour d'un tableau.
  static List<RRect> _cadres(LivreLu livre, PageLue page) {
    final List<RRect> cadres = <RRect>[];
    for (final OrdreDessin o in page.ordres) {
      // Le fond de la page, et son cadre orne, n'en sont pas.
      if (o is! OrdreRect || o.rect.height > livre.hauteur * 0.9) continue;
      final int i = cadres.indexWhere((RRect c) => _seSuivent(c, o.rect));
      if (i < 0) {
        cadres.add(o.rect);
      } else {
        cadres[i] = _reunir(cadres[i], o.rect);
      }
    }
    return cadres
      ..removeWhere((RRect c) => c.width < livre.largeur * _presqueToute)
      ..sort((RRect a, RRect b) => a.height.compareTo(b.height));
  }

  /// Vrai pour deux bandes d'une meme ligne : elles se touchent presque. Deux
  /// marques de couleur, a ses deux bouts, n'en font pas une.
  static bool _seSuivent(RRect a, RRect b) =>
      _pareil(a.top, b.top) &&
      _pareil(a.bottom, b.bottom) &&
      a.left - b.right < _marge &&
      b.left - a.right < _marge;

  static RRect _reunir(RRect a, RRect b) {
    final RRect g = a.left <= b.left ? a : b, d = a.right >= b.right ? a : b;
    return RRect.fromLTRBAndCorners(
      g.left,
      a.top,
      d.right,
      a.bottom,
      topLeft: g.tlRadius,
      bottomLeft: g.blRadius,
      topRight: d.trRadius,
      bottomRight: d.brRadius,
    );
  }

  /// Une ligne par rang qui porte un mot, entre les bords les plus proches.
  static List<RRect> _lignes(LivreLu livre, PageLue page, List<RRect> cadres) {
    final List<double> bords = <double>[
      for (final RRect c in cadres) ...<double>[c.top, c.bottom],
      for (final OrdreDessin o in page.ordres)
        if (o is OrdreTrace)
          if (livre.trace(o.trace).getBounds() case final Rect r
              when r.height < 1 && r.width >= livre.largeur * _presqueToute)
            r.top,
    ]..sort();
    final List<RRect> lignes = <RRect>[];
    for (final Offset mot in _mots(livre, page.ordres)) {
      if (lignes.any((RRect l) => mot.dy > l.top && mot.dy <= l.bottom)) {
        continue;
      }
      final double haut = bords.lastWhere(
        (double b) => b < mot.dy,
        orElse: () => 0,
      );
      final double bas = bords.firstWhere(
        (double b) => b >= mot.dy,
        orElse: () => livre.hauteur,
      );
      final RRect? cadre = cadres
          .where((RRect c) => c.top <= haut + 1 && c.bottom >= bas - 1)
          .firstOrNull;
      lignes.add(
        cadre != null && _pareil(cadre.top, haut) && _pareil(cadre.bottom, bas)
            ? cadre
            : RRect.fromLTRBR(
                cadre?.left ?? _marge,
                haut,
                cadre?.right ?? livre.largeur - _marge,
                bas,
                Radius.zero,
              ),
      );
    }
    return lignes..sort((RRect a, RRect b) => a.top.compareTo(b.top));
  }

  /// La place des mots de la page, ou qu'ils soient dans son dessin (une lettre
  /// a points ronds est un petit dessin partage).
  static Iterable<Offset> _mots(
    LivreLu livre,
    List<OrdreDessin> ordres, [
    Offset ou = Offset.zero,
    double echelle = 1,
  ]) sync* {
    for (final OrdreDessin o in ordres) {
      switch (o) {
        case OrdreTexte() when _seLit(livre, o, echelle):
          yield ou + o.ancre * echelle;
        case OrdreForme():
          yield* _mots(
            livre,
            livre.formes[o.forme],
            ou + o.place * echelle,
            echelle * o.echelle,
          );
        case OrdreGroupe(:final List<OrdreDessin> suite, :final matrice):
          yield* _mots(
            livre,
            suite,
            matrice == null
                ? ou
                : ou + Offset(matrice[12], matrice[13]) * echelle,
            matrice == null ? echelle : echelle * matrice[0],
          );
        case OrdreTexte():
        case OrdreRect():
        case OrdreRond():
        case OrdreTrace():
        case OrdreEau():
          break;
      }
    }
  }

  // Les textes ----------------------------------------------------------------

  static const Set<String> _arabes = <String>{'UthmanicHafs', 'Taha'};

  /// Une lettre, un signe ou un chiffre arabe : pas le « \uFDFA » d'une phrase en
  /// francais.
  static final RegExp _lettres = RegExp('[\u0600-\u06FF]');

  static final RegExp _numero = RegExp('^[\u0660-\u0669]+\$');

  /// Un mot du livre, ou le numero d'un verset : de l'arabe, a l'encre, assez
  /// grand. Ni un titre, ni le numero de la page.
  static bool _seLit(LivreLu livre, OrdreTexte o, [double echelle = 1]) {
    final StyleTexteLivre s = livre.styles[o.style];
    return s.taille * echelle >= 40 &&
        _arabes.contains(livre.polices[s.police]) &&
        livre.couleurs[s.couleur].computeLuminance() < 0.02 &&
        _lettres.hasMatch(o.texte);
  }

  // Les versets ---------------------------------------------------------------

  /// Les versets : les mots qui se suivent jusqu'a un numero.
  static List<VersetLu> _versets(
    LivreLu livre,
    PageLue page,
    List<RRect> cadres,
    int premier,
  ) {
    // Une ligne ou un verset finit a deux bandes, une par verset.
    final List<OrdreRect> bandes = <OrdreRect>[
      for (final OrdreDessin o in page.ordres)
        if (o is OrdreRect &&
            cadres.any(
              (RRect c) =>
                  _pareil(c.top, o.rect.top) &&
                  _pareil(c.bottom, o.rect.bottom),
            ))
          o,
    ];
    bool dans(OrdreRect b, OrdreTexte mot) =>
        b.rect.outerRect.contains(mot.ancre);
    final List<VersetLu> versets = <VersetLu>[];
    List<OrdreTexte> mots = <OrdreTexte>[];
    void finir(int numero) {
      if (mots.isEmpty) return;
      final List<OrdreRect> siennes = <OrdreRect>[
        for (final OrdreRect b in bandes)
          if (mots.any((OrdreTexte m) => dans(b, m))) b,
      ];
      versets.add((
        numero: numero,
        mots: <String>[for (final OrdreTexte m in mots) m.texte],
        bandes: <Rect>[for (final OrdreRect b in siennes) b.rect.outerRect],
        couleur: siennes.first.peinture.fond,
      ));
      mots = <OrdreTexte>[];
    }

    for (final OrdreDessin o in page.ordres) {
      if (o is! OrdreTexte || !_seLit(livre, o)) continue;
      // Un verset est dans sa bande ; la basmala qui ouvre une sourate n'en a
      // pas, et reste ecrite.
      if (!bandes.any((OrdreRect b) => dans(b, o))) continue;
      if (_numero.hasMatch(o.texte)) {
        finir(
          int.parse(
            String.fromCharCodes(
              o.texte.codeUnits.map((int c) => c - 0x660 + 0x30),
            ),
          ),
        );
      } else {
        mots.add(o);
      }
    }
    // Un verset qui finit a la page suivante n'a pas son numero ici.
    finir(page.lieu.fin + premier - 1);
    return versets;
  }
}
