import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'livre_classe.dart' show FichierLivre, PlanLivre;
import 'trace_svg.dart';

/// Un ordre de dessin d'une page. La page est une suite d'ordres, dans l'ordre
/// ou l'on peint ; elle fait [LivreLu.largeur] sur [LivreLu.hauteur]. Le format
/// est decrit par `outils/supports-classe/decrire.js`, qui l'ecrit depuis la
/// page controlee : rien n'est mis en page ici.
sealed class OrdreDessin {
  const OrdreDessin();

  /// Lit un ordre.
  static OrdreDessin lire(Object? brut) {
    final List<Object?> o = brut! as List<Object?>;
    double n(int i) => (o[i]! as num).toDouble();
    int e(int i) => (o[i]! as num).toInt();
    switch (o[0]) {
      case 'f':
        return OrdreForme(e(1), Offset(n(2), n(3)), n(4));
      case 't':
        return OrdreTexte(
          o[1]! as String,
          Offset(n(2), n(3)),
          e(4),
          traits: o.length < 6
              ? const <TraitAllonge>[]
              : <TraitAllonge>[
                  for (final Object? p in o[5]! as List<Object?>)
                    if (p case <Object?>[final int place, final int nombre])
                      (place: place, nombre: nombre),
                ],
        );
      case 'r':
        final Object? r = o[5];
        final List<double> c = r is List<Object?>
            ? <double>[for (final Object? v in r) (v! as num).toDouble()]
            : List<double>.filled(4, (r! as num).toDouble());
        return OrdreRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(n(1), n(2), n(3), n(4)),
            topLeft: Radius.circular(c[0]),
            topRight: Radius.circular(c[1]),
            bottomRight: Radius.circular(c[2]),
            bottomLeft: Radius.circular(c[3]),
          ),
          PeintureOrdre(e(6), e(7), n(8)),
        );
      case 'c':
        return OrdreRond(
          Offset(n(1), n(2)),
          n(3),
          PeintureOrdre(e(4), e(5), n(6)),
        );
      case 'p':
        final Map<String, Object?> q = o.length > 5
            ? o[5]! as Map<String, Object?>
            : const <String, Object?>{};
        return OrdreTrace(
          e(1),
          PeintureOrdre(
            e(2),
            e(3),
            n(4),
            bout: switch (q['bout']) {
              1 => StrokeCap.round,
              2 => StrokeCap.square,
              _ => StrokeCap.butt,
            },
            joint: switch (q['joint']) {
              1 => StrokeJoin.round,
              2 => StrokeJoin.bevel,
              _ => StrokeJoin.miter,
            },
            tirets: <double>[
              for (final Object? v
                  in q['tirets'] as List<Object?>? ?? const <Object?>[])
                (v! as num).toDouble(),
            ],
            decalage: (q['decalage'] as num?)?.toDouble() ?? 0,
          ),
          pair: q['pair'] == 1,
        );
      case 'g':
        final Map<String, Object?> g = o[1]! as Map<String, Object?>;
        final List<Object?>? m = g['m'] as List<Object?>?;
        final List<Object?>? k = g['k'] as List<Object?>?;
        double v(int i) => (m![i]! as num).toDouble();
        return OrdreGroupe(
          suite(o[2]),
          matrice: m == null
              ? null
              : Float64List.fromList(<double>[
                  v(0), v(1), 0, 0, //
                  v(2), v(3), 0, 0, //
                  0, 0, 1, 0, //
                  v(4), v(5), 0, 1, //
                ]),
          opacite: (g['o'] as num?)?.toDouble(),
          decoupe: (k?[0] as num?)?.toInt(),
          decoupePaire: k?[1] == 1,
        );
      case 'e':
        return OrdreEau(suite(o[1]), suite(o[2]), suite(o[3]), e(4), n(5));
      default:
        throw FormatException('ordre inconnu : ${o[0]}');
    }
  }

  /// Lit une suite d'ordres.
  static List<OrdreDessin> suite(Object? brut) => <OrdreDessin>[
    for (final Object? o in brut! as List<Object?>) lire(o),
  ];
}

/// Le fond et le trait d'une forme ; une couleur est un rang dans
/// [LivreLu.couleurs], -1 : aucune.
@immutable
class PeintureOrdre {
  /// Cree la peinture.
  const PeintureOrdre(
    this.fond,
    this.trait,
    this.epaisseur, {
    this.bout = StrokeCap.butt,
    this.joint = StrokeJoin.miter,
    this.tirets = const <double>[],
    this.decalage = 0,
  });

  /// La couleur du fond.
  final int fond;

  /// La couleur du trait.
  final int trait;

  /// L'epaisseur du trait.
  final double epaisseur;

  /// Le bout du trait.
  final StrokeCap bout;

  /// Le coin du trait.
  final StrokeJoin joint;

  /// Plein, vide, plein… ; vide : un trait continu.
  final List<double> tirets;

  /// Ou commence la suite des tirets.
  final double decalage;
}

/// Un dessin partage, a sa place et a son echelle.
final class OrdreForme extends OrdreDessin {
  /// Cree l'ordre.
  const OrdreForme(this.forme, this.place, this.echelle);

  /// Son rang dans [LivreLu.formes].
  final int forme;

  /// Sa place.
  final Offset place;

  /// Son echelle.
  final double echelle;
}

/// Un trait plus long entre deux lettres qui se lient, pour que la ligne aille
/// d'un bord a l'autre, comme dans un Moushaf imprime (directeur, 23/12/2026) :
/// [nombre] traits apres le signe de rang [place]. La lecture ne change pas.
typedef TraitAllonge = ({int place, int nombre});

/// Un texte sur une ligne : [ancre] est son milieu, sur sa ligne d'ecriture.
final class OrdreTexte extends OrdreDessin {
  /// Cree l'ordre.
  const OrdreTexte(
    this.texte,
    this.ancre,
    this.style, {
    this.traits = const <TraitAllonge>[],
  });

  /// Le texte, signe pour signe celui du Mushaf ou du livre. C'est lui qu'on
  /// compare, et lui qu'un lecteur d'ecran lit.
  final String texte;

  /// Les traits allonges, du premier au dernier : ils n'existent qu'au dessin.
  final List<TraitAllonge> traits;

  /// Le texte a dessiner, avec ses traits allonges.
  String get dessine {
    if (traits.isEmpty) return texte;
    final StringBuffer s = StringBuffer();
    int ici = 0;
    for (final TraitAllonge x in traits) {
      s
        ..write(texte.substring(ici, x.place))
        ..write('\u0640' * x.nombre);
      ici = x.place;
    }
    s.write(texte.substring(ici));
    return s.toString();
  }

  /// Son milieu, sur sa ligne d'ecriture.
  final Offset ancre;

  /// Son rang dans [LivreLu.styles].
  final int style;
}

/// Un rectangle, arrondi ou non.
final class OrdreRect extends OrdreDessin {
  /// Cree l'ordre.
  const OrdreRect(this.rect, this.peinture);

  /// Sa place.
  final RRect rect;

  /// Son fond et son trait.
  final PeintureOrdre peinture;
}

/// Un rond.
final class OrdreRond extends OrdreDessin {
  /// Cree l'ordre.
  const OrdreRond(this.centre, this.rayon, this.peinture);

  /// Son centre.
  final Offset centre;

  /// Son rayon.
  final double rayon;

  /// Son fond et son trait.
  final PeintureOrdre peinture;
}

/// Un trace.
final class OrdreTrace extends OrdreDessin {
  /// Cree l'ordre.
  const OrdreTrace(this.trace, this.peinture, {this.pair = false});

  /// Son rang dans les traces du livre ([LivreLu.trace]).
  final int trace;

  /// Son fond et son trait.
  final PeintureOrdre peinture;

  /// Vrai : la regle du pair et de l'impair (un trou dans la forme).
  final bool pair;
}

/// Un groupe deplace, transparent ou decoupe.
final class OrdreGroupe extends OrdreDessin {
  /// Cree l'ordre.
  const OrdreGroupe(
    this.suite, {
    this.matrice,
    this.opacite,
    this.decoupe,
    this.decoupePaire = false,
  });

  /// Ce qu'il porte.
  final List<OrdreDessin> suite;

  /// Son deplacement, ou `null`.
  final Float64List? matrice;

  /// Sa transparence, ou `null` : opaque.
  final double? opacite;

  /// Le rang du trace qui le decoupe, ou `null`.
  final int? decoupe;

  /// La decoupe suit la regle du pair et de l'impair.
  final bool decoupePaire;
}

/// L'eau sur la peau (les ablutions) : les flots la ou il y a de la peau, et un
/// bord bleu autour de ce qui est mouille.
final class OrdreEau extends OrdreDessin {
  /// Cree l'ordre.
  const OrdreEau(this.peau, this.sec, this.flots, this.couleur, this.bord);

  /// Ce que l'eau doit atteindre.
  final List<OrdreDessin> peau;

  /// Ce qui le couvre, et reste sec.
  final List<OrdreDessin> sec;

  /// L'eau.
  final List<OrdreDessin> flots;

  /// La couleur du bord.
  final int couleur;

  /// La largeur du bord.
  final double bord;
}

/// Un style de texte : la taille, la police ([LivreLu.polices]), la graisse, la
/// couleur.
typedef StyleTexteLivre = ({
  double taille,
  int police,
  int graisse,
  int couleur,
});

/// Ou l'on est dans le livre : dit en mots par l'ecran, jamais « page 9 » a
/// quelqu'un qui cherche sa lecon.
///
/// - le Coran : la sourate, le premier et le dernier verset ;
/// - un livre de lecture : le rang de la lecon, sa premiere et sa derniere
/// ligne ;
/// - un livre dessine : le rang du moment.
@immutable
class LieuLivre {
  /// Cree un lieu.
  const LieuLivre(this.chapitre, [this.debut = 0, this.fin = 0]);

  /// La sourate, ou le rang (depuis 1) de la lecon, ou (depuis 0) du moment.
  final int chapitre;

  /// Le premier verset, ou la premiere ligne.
  final int debut;

  /// Le dernier verset, ou la derniere ligne.
  final int fin;
}

/// Une page lue.
@immutable
class PageLue {
  /// Cree la page.
  const PageLue({required this.ordres, required this.lieu});

  /// Son dessin.
  final List<OrdreDessin> ordres;

  /// Ou l'on est.
  final LieuLivre lieu;
}

/// Une entree de la table : ou un chapitre commence.
@immutable
class ChapitreLivre {
  /// Cree une entree.
  const ChapitreLivre({
    required this.page,
    this.numero,
    this.code,
    this.titre = '',
    this.arabe = '',
    this.versets,
  });

  /// La page ou il commence.
  final int page;

  /// Le numero de la sourate (le Coran seulement).
  final int? numero;

  /// Le premier et le dernier verset d'une lecon qui apprend une sourate ; sa
  /// ligne 1 est le premier. `null` ailleurs.
  final ({int premier, int dernier})? versets;

  /// Le code de la lecon : `L3`, `R2`, `N8` (un livre de lecture seulement).
  final String? code;

  /// Le titre de la lecon, ou le nom du moment.
  final String titre;

  /// Le nom de la sourate, ou les lettres de la lecon.
  final String arabe;
}

/// Une couleur qui change de gauche a droite, dans les unites de la forme
/// qu'elle remplit.
class DegradeLivre {
  /// Cree un degrade.
  DegradeLivre({required this.debut, required this.fin, required this.arrets});

  /// L'abscisse de la premiere couleur.
  final double debut;

  /// L'abscisse de la derniere.
  final double fin;

  /// Les couleurs, et leur place entre 0 et 1.
  final List<(double, Color)> arrets;

  /// Le pinceau.
  late final Shader pinceau = Gradient.linear(
    Offset(debut, 0),
    Offset(fin, 0),
    <Color>[for (final (double, Color) a in arrets) a.$2],
    <double>[for (final (double, Color) a in arrets) a.$1],
  );
}

/// Un fichier de livre de classe, lu : les pages d'une partie dans une taille
/// ([FichierLivre]), ses dessins partages, sa table. Ses pages se comptent ici
/// depuis 1 ; leur numero dans le livre est celui du plan ([PlanLivre]).
class LivreLu {
  LivreLu._({
    required this.coran,
    required this.largeur,
    required this.hauteur,
    required this.polices,
    required this.couleurs,
    required this.sombres,
    required this.degrades,
    required this.styles,
    required this._traces,
    required this.formes,
    required this._versions,
    required this._chapitres,
  });

  /// Lit un fichier. Leve [FormatException] si le format n'est pas le sien.
  factory LivreLu.depuisJson(Map<String, Object?> j) {
    if (j['format'] != 1) throw const FormatException('format inconnu');
    final Map<String, Object?> versions =
        j['versions']! as Map<String, Object?>;
    final bool coran = j['livre'] == 'coran';
    return LivreLu._(
      largeur: (j['l']! as num).toDouble(),
      hauteur: (j['h']! as num).toDouble(),
      polices: (j['polices']! as List<Object?>).cast<String>(),
      coran: coran,
      couleurs: _couleurs(j['couleurs']),
      sombres: j['sombres'] == null ? null : _couleurs(j['sombres']),
      degrades: _degrades(j['couleurs']),
      styles: <StyleTexteLivre>[
        for (final Object? s in j['styles']! as List<Object?>)
          if (s case <Object?>[
            final num taille,
            final int police,
            final int graisse,
            final int couleur,
          ])
            (
              taille: taille.toDouble(),
              police: police,
              graisse: graisse,
              couleur: couleur,
            )
          else
            throw const FormatException('style illisible'),
      ],
      traces: (j['traces']! as List<Object?>).cast<String>(),
      formes: <List<OrdreDessin>>[
        for (final Object? f in j['formes']! as List<Object?>)
          OrdreDessin.suite(f),
      ],
      versions: <String, List<PageLue>>{
        for (final MapEntry<String, Object?> v in versions.entries)
          v.key: <PageLue>[
            for (final Object? p
                in (v.value! as Map<String, Object?>)['pages']!
                    as List<Object?>)
              _page(p! as Map<String, Object?>),
          ],
      },
      chapitres: <String, List<ChapitreLivre>>{
        for (final MapEntry<String, Object?> v in versions.entries)
          v.key: _table(
            (j['chapitres'] ?? (v.value! as Map<String, Object?>)['chapitres'])!
                as List<Object?>,
            coran: coran,
          ),
      },
    );
  }

  static PageLue _page(Map<String, Object?> p) {
    final List<int> l = (p['l']! as List<Object?>).cast<int>();
    return PageLue(
      ordres: OrdreDessin.suite(p['o']),
      lieu: l.length == 3 ? LieuLivre(l[0], l[1], l[2]) : LieuLivre(l[0]),
    );
  }

  static List<ChapitreLivre> _table(
    List<Object?> brut, {
    required bool coran,
  }) => <ChapitreLivre>[
    for (final Object? c in brut)
      switch (c) {
        <Object?>[final int s, final int page, _, final String nom]
            when coran =>
          ChapitreLivre(page: page, numero: s, arabe: nom),
        <Object?>[
          final String code,
          final String titre,
          final String lettres,
          final int page,
        ] =>
          ChapitreLivre(page: page, code: code, titre: titre, arabe: lettres),
        <Object?>[
          final String code,
          final String nom,
          final String arabe,
          final int page,
          final int premier,
          final int dernier,
        ] =>
          ChapitreLivre(
            page: page,
            code: code,
            titre: nom,
            arabe: arabe,
            versets: (premier: premier, dernier: dernier),
          ),
        <Object?>[final String moment, final int page] => ChapitreLivre(
          page: page,
          titre: moment,
        ),
        _ => throw const FormatException('table illisible'),
      },
  ];

  static List<Color> _couleurs(Object? brut) => <Color>[
    for (final Object? c in brut! as List<Object?>)
      _couleur(c is String ? c : _arrets(c! as List<Object?>)[1].$2),
  ];

  /// Les couleurs qui sont un degrade (`["d", debut, fin, [place, couleur]…]`),
  /// par rang. Aucune page de livre n'en a : seulement les personnages du jeu,
  /// tels que leur dessin les ombre.
  static Map<int, DegradeLivre> _degrades(Object? brut) => <int, DegradeLivre>{
    for (final (int i, Object? c) in (brut! as List<Object?>).indexed)
      if (c is List<Object?>)
        i: DegradeLivre(
          debut: (c[1]! as num).toDouble(),
          fin: (c[2]! as num).toDouble(),
          arrets: <(double, Color)>[
            for (final (double place, String couleur) in _arrets(c))
              (place, _couleur(couleur)),
          ],
        ),
  };

  static List<(double, String)> _arrets(List<Object?> c) => <(double, String)>[
    for (final Object? a in c.skip(3))
      if (a case <Object?>[final num place, final String couleur])
        (place.toDouble(), couleur)
      else
        throw const FormatException('degrade illisible'),
  ];

  /// `#RRVVBB`, ou `#RRVVBBAA`.
  static Color _couleur(String c) {
    final int v = int.parse(c.substring(1), radix: 16);
    return c.length == 9
        ? Color.fromARGB(v & 255, v >> 24, (v >> 16) & 255, (v >> 8) & 255)
        : Color.fromARGB(255, v >> 16, (v >> 8) & 255, v & 255);
  }

  /// La largeur d'une page, dans ses unites.
  final double largeur;

  /// La hauteur d'une page.
  final double hauteur;

  /// Les polices citees par [styles].
  final List<String> polices;

  /// Vrai pour le Coran : un chapitre est une sourate, un lieu ses versets.
  final bool coran;

  /// Les couleurs de la page claire.
  final List<Color> couleurs;

  /// Les memes, sur une page sombre ; `null` : la page reste claire.
  final List<Color>? sombres;

  /// Celles des [couleurs] qui sont un degrade, par rang.
  final Map<int, DegradeLivre> degrades;

  /// Les couleurs du theme.
  List<Color> couleursDe({required bool sombre}) =>
      sombre ? sombres ?? couleurs : couleurs;

  /// Les styles de texte.
  final List<StyleTexteLivre> styles;

  /// Les dessins partages.
  final List<List<OrdreDessin>> formes;

  final List<String> _traces;
  final Map<int, Path> _traceLus = <int, Path>{};
  final Map<String, List<PageLue>> _versions;
  final Map<String, List<ChapitreLivre>> _chapitres;

  /// Le trace de rang [i], lu une fois.
  Path trace(int i) => _traceLus[i] ??= lireTrace(_traces[i]);

  /// Les pages d'une version du texte (`ReglageLivre.version`).
  List<PageLue> pages(String version) =>
      _versions[version] ?? _versions.values.first;

  /// La page [numero] (depuis 1, dans ce fichier) d'une version du texte.
  PageLue page(String version, int numero) {
    final List<PageLue> P = pages(version);
    return P[(numero - 1).clamp(0, P.length - 1)];
  }

  /// La table d'une version du texte.
  List<ChapitreLivre> chapitres(String version) =>
      _chapitres[version] ?? _chapitres.values.first;

  /// La page (depuis 1) qui montre le lieu [lieu] : en changeant de taille, ou
  /// quand le livre a ete remis en page, on garde l'endroit, pas le numero de
  /// la page. Un verset ou une ligne qui n'y est plus : la fin de sa lecon.
  int pageDe(LieuLivre lieu, String version) {
    final List<PageLue> P = pages(version);
    int fin = 0, ici = 0;
    for (int i = 0; i < P.length; i++) {
      final LieuLivre l = P[i].lieu;
      if (l.chapitre != lieu.chapitre) continue;
      fin = i + 1;
      // La page meme. Un long verset finit parfois sur la page d'apres : les
      // deux le portent, une seule est celle d'ou l'on vient.
      if (l.debut == lieu.debut && l.fin == lieu.fin) return fin;
      if (ici == 0 && l.fin >= lieu.debut) ici = fin;
    }
    return ici > 0
        ? ici
        : fin == 0
        ? 1
        : fin;
  }

  /// Ce que la page dit, dans l'ordre : pour un lecteur d'ecran.
  String texteDe(PageLue page) {
    final List<String> mots = <String>[];
    void lire(List<OrdreDessin> suite) {
      for (final OrdreDessin o in suite) {
        switch (o) {
          case OrdreTexte(:final String texte):
            mots.add(texte);
          case OrdreForme(:final int forme):
            lire(formes[forme]);
          case OrdreGroupe(:final List<OrdreDessin> suite):
            lire(suite);
          case OrdreRect() || OrdreRond() || OrdreTrace() || OrdreEau():
            break;
        }
      }
    }

    lire(page.ordres);
    return mots.join(' ');
  }
}

/// Le rang du chapitre qui porte la page [rangPage] (depuis zero) du fichier :
/// l'ouverture du livre et l'annonce d'un chapitre en sont aussi.
int rangDuChapitre(List<ChapitreLivre> chapitres, int rangPage) {
  final int i = chapitres.lastIndexWhere(
    (ChapitreLivre c) => c.page <= rangPage + 1,
  );
  return i < 0 ? 0 : i;
}
