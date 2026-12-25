import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'livre_classe.dart' show LivreClasse;
import 'livre_lu.dart';

/// Ce qu'une page donne a lire : ses lignes, une a une, et ce qu'on recite.
///
/// Tout se lit dans son dessin ([PageLue.ordres]) : une ligne est la bande de
/// couleur qui la porte, ou l'espace entre deux filets d'un tableau. Rien n'est
/// ajoute aux fichiers des livres, et aucun texte n'est recopie.
class PageALire {
  PageALire._(this.lignes, this.passages);

  /// Ce que [page] donne a lire dans [livre] ; lu une fois par page.
  factory PageALire.de(
    LivreClasse livre,
    LivreLu lu,
    String version,
    PageLue page,
  ) => _lues[page] ??= PageALire(
    lu,
    page,
    premierVerset: livre.dessine
        ? null
        : lu.coran
        ? 1
        : lu.chapitres(version)[page.lieu.chapitre - 1].versets?.premier,
    paroles: livre.dessine,
  );

  static final Expando<PageALire> _lues = Expando<PageALire>();

  /// Lit [page]. [premierVerset] : le verset que compte la ligne 1 de son lieu,
  /// quand la page se recite verset par verset (1 pour le Coran ; le premier de
  /// la lecon, quand elle apprend une sourate). [paroles] : vrai pour un livre
  /// dessine, qui se recite parole par parole.
  factory PageALire(
    LivreLu livre,
    PageLue page, {
    int? premierVerset,
    bool paroles = false,
  }) {
    final List<RRect> cadres = _cadres(livre, page);
    final List<RRect> lignes = _lignes(livre, page, cadres);
    return PageALire._(
      paroles || lignes.length < _assezDeLignes ? const <RRect>[] : lignes,
      premierVerset != null
          ? _versets(livre, page, cadres, premierVerset)
          : paroles
          ? _paroles(livre, page, lignes)
          : const <PassageLu>[],
    );
  }

  /// Les lignes qu'on suit une a une, de haut en bas, dans les unites de la
  /// page. Vide quand on ne s'y perd pas : une ou deux lignes, un livre dessine.
  final List<RRect> lignes;

  /// Ce qui se recite, dans l'ordre : les versets, ou les paroles. Vide : cette
  /// page ne se recite pas.
  final List<PassageLu> passages;

  /// Tout ce qui s'efface quand on recite.
  late final Set<OrdreDessin> recites = <OrdreDessin>{
    for (final PassageLu p in passages) ...p.ordres,
  };

  // Les lignes ----------------------------------------------------------------

  static const int _assezDeLignes = 3;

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
        case OrdreGroupe():
          final Float64List? m = o.matrice;
          yield* _mots(
            livre,
            o.suite,
            m == null ? ou : ou + Offset(m[12], m[13]) * echelle,
            m == null ? echelle : echelle * m[0],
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

  /// La parole en lettres latines : le violet vif des livres dessines.
  static bool _enLettresLatines(LivreLu livre, OrdreTexte o) {
    final StyleTexteLivre s = livre.styles[o.style];
    final Color c = livre.couleurs[s.couleur];
    return !_arabes.contains(livre.polices[s.police]) && c.b > 0.8 && c.g < 0.4;
  }

  // Ce qu'on recite -----------------------------------------------------------

  /// Les versets : les mots qui se suivent jusqu'a un numero.
  static List<PassageLu> _versets(
    LivreLu livre,
    PageLue page,
    List<RRect> cadres,
    int premier,
  ) {
    // Une ligne ou un verset finit a deux bandes, une par verset.
    final List<Rect> bandes = <Rect>[
      for (final OrdreDessin o in page.ordres)
        if (o is OrdreRect &&
            cadres.any(
              (RRect c) =>
                  _pareil(c.top, o.rect.top) &&
                  _pareil(c.bottom, o.rect.bottom),
            ))
          o.rect.outerRect,
    ];
    final List<PassageLu> versets = <PassageLu>[];
    List<OrdreTexte> mots = <OrdreTexte>[];
    void finir(int numero) {
      if (mots.isEmpty) return;
      versets.add(
        PassageLu._(
          mots,
          zones: <Rect>[
            for (final Rect b in bandes)
              if (mots.any((OrdreTexte m) => b.contains(m.ancre))) b,
          ],
          verset: numero,
        ),
      );
      mots = <OrdreTexte>[];
    }

    for (final OrdreDessin o in page.ordres) {
      if (o is! OrdreTexte || !_seLit(livre, o)) continue;
      // Un verset est dans sa bande ; la basmala qui ouvre une sourate n'en a
      // pas, et reste ecrite.
      if (!bandes.any((Rect b) => b.contains(o.ancre))) continue;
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

    // Les marques de couleur des regles, sous un morceau de mot, vont avec lui.
    for (final OrdreDessin o in page.ordres) {
      if (o is! OrdreRect) continue;
      final Rect marque = o.rect.outerRect;
      for (final PassageLu v in versets) {
        if (v.zones.any(
          (Rect z) => z.contains(marque.center) && marque.height < z.height - 1,
        )) {
          v.marques.add(o);
        }
      }
    }
    return versets;
  }

  /// Les paroles : une bande qui porte aussi un texte en lettres latines dit la
  /// sienne a elle seule ; des bandes d'arabe seul qui se suivent disent la
  /// meme, et sa lecture est ecrite dessous.
  static List<PassageLu> _paroles(
    LivreLu livre,
    PageLue page,
    List<RRect> lignes,
  ) {
    final Iterable<OrdreTexte> textes = page.ordres.whereType<OrdreTexte>();
    final List<PassageLu> paroles = <PassageLu>[];
    // La parole d'arabe seul, et celles qui ont leur phrase (« A une femme, on
    // dit : »).
    PassageLu? principale;
    final Map<String, PassageLu> seules = <String, PassageLu>{};
    for (final RRect l in lignes) {
      final List<OrdreTexte> ici = textes
          .where((OrdreTexte o) => l.outerRect.contains(o.ancre))
          .toList();
      final List<OrdreTexte> arabe = ici
          .where((OrdreTexte o) => _seLit(livre, o))
          .toList();
      final bool seule = arabe.length < ici.length;
      final PassageLu? avant = paroles.lastOrNull;
      if (!seule &&
          avant != null &&
          identical(avant, principale) &&
          l.top - avant.zones.last.bottom < _marge) {
        avant.mots.addAll(arabe);
        avant.zones.add(l.outerRect);
        continue;
      }
      final PassageLu parole = PassageLu._(arabe, zones: <Rect>[l.outerRect]);
      paroles.add(parole);
      if (!seule) {
        principale = parole;
        continue;
      }
      seules[ici.firstWhere((OrdreTexte o) => !arabe.contains(o)).texte] =
          parole;
      parole.lecture.addAll(
        ici.where((OrdreTexte o) => _enLettresLatines(livre, o)),
      );
    }
    for (final OrdreTexte o in textes) {
      if (!_enLettresLatines(livre, o) ||
          lignes.any((RRect l) => l.outerRect.contains(o.ancre))) {
        continue;
      }
      final PassageLu? parole =
          seules.entries
              .where(
                (MapEntry<String, PassageLu> e) => o.texte.startsWith(e.key),
              )
              .firstOrNull
              ?.value ??
          principale;
      if (parole != null && o.ancre.dy > parole.zones.last.bottom) {
        parole.lecture.add(o);
      }
    }
    return paroles;
  }
}

/// Ce qui se recite d'un trait : un verset, ou une parole entiere. Jamais une
/// ligne coupee, qui montrerait une negation sans sa suite.
class PassageLu {
  PassageLu._(this.mots, {required this.zones, this.verset});

  /// Ses mots arabes.
  final List<OrdreTexte> mots;

  /// Les memes en lettres latines, quand la page les ecrit.
  final List<OrdreTexte> lecture = <OrdreTexte>[];

  /// Les marques de couleur sous ses mots.
  final List<OrdreRect> marques = <OrdreRect>[];

  /// Ou il se touche : une zone par ligne.
  final List<Rect> zones;

  /// Son numero, pour un verset.
  final int? verset;

  /// Tout ce qui s'efface avec lui, dans l'ordre du dessin.
  Iterable<OrdreDessin> get ordres => <OrdreDessin>[
    ...marques,
    ...mots,
    ...lecture,
  ];

  /// Ce qu'il dit, pour un lecteur d'ecran.
  String get texte => mots.map((OrdreTexte m) => m.texte).join(' ');
}
