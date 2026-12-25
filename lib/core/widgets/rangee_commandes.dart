import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/app_spacing.dart';
import 'rangee_filtres.dart';

/// Les commandes d'une liste sur **le moins de rangees possible**, sur une
/// tablette et sur un ordinateur : le choix de vue a la largeur de ses mots, la
/// recherche qui prend ce qui reste, les filtres, puis les actions de la liste.
///
/// Pourquoi (TABLETTE-2, 24/12/2026) : une tablette recevait la colonne du
/// telephone, une commande par ligne, chacune etiree sur 640 a 896 points. A
/// 1024 de large, la liste des eleves commencait a 345 points du haut et n'en
/// montrait que trois. « Une seule rangee de commandes »
/// (`DECISION-LISTES-2026-10-23.md`, §5 ter, point 3).
///
/// Ce qu'elle garantit :
///
///   * **rien n'est etire** : chaque commande garde la largeur de son contenu,
///     seule la recherche s'allonge, jusqu'a la largeur d'un formulaire ;
///   * **rien n'est coupe ni cache** : ce qui ne tient pas passe entier a la
///     rangee suivante, a toute langue et a toute taille de texte ; jamais de
///     defilement en largeur ;
///   * **les filtres restent une seule rangee** (FILTRES-1) : une
///     `RangeeFiltres` range elle-meme sous « Plus » ce que sa place ne montre
///     pas. Elle suit la recherche quand il lui reste [largeurMinFiltres], sinon
///     elle passe dessous.
///
/// Au telephone, chaque page garde sa colonne : ce composant ne s'y pose pas.
class RangeeCommandes extends StatelessWidget {
  /// Cree la rangee.
  const RangeeCommandes({
    this.vues,
    this.recherche,
    this.largeurMinRecherche = 0,
    this.largeurMaxRecherche = AppPage.largeurFormulaire,
    this.filtres,
    this.largeurMinFiltres = 344,
    this.actions = const <Widget>[],
    super.key,
  });

  /// Le choix de vue : un `SelecteurSection` qui epouse son contenu
  /// (`menuAuContenu` et `epouseSegments`).
  final Widget? vues;

  /// Le champ de recherche. Il prend la place que les autres laissent.
  final Widget? recherche;

  /// Ce qu'il faut a [recherche] pour que son etiquette tienne dans le champ
  /// (`ChampRecherche.largeurMinimale`).
  final double largeurMinRecherche;

  /// La largeur que [recherche] ne depasse pas ; celle d'un formulaire par
  /// defaut.
  final double largeurMaxRecherche;

  /// Les filtres.
  final RangeeFiltres? filtres;

  /// Ce qu'il faut a [filtres], a la taille de texte normale, pour suivre la
  /// recherche. Par defaut, deux puces et « Plus » ; une page dont les filtres
  /// sont plus courts le dit, ils gardent alors leur rangee plus longtemps.
  final double largeurMinFiltres;

  /// Les actions de la liste (« Imprimer la liste », « Mes vues »), dans
  /// l'ordre de lecture, au bord de fin de leur rangee. Une action sans objet
  /// (`SizedBox.shrink`) ne prend aucune place.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => _Rangees(
    places: <_Place>[
      if (vues != null) _Place.vues,
      if (recherche != null) _Place.recherche,
      if (filtres != null) _Place.filtres,
      for (final Widget _ in actions) _Place.action,
    ],
    minRecherche: largeurMinRecherche.ceilToDouble(),
    maxRecherche: largeurMaxRecherche,
    minFiltres: largeurMinFiltres * MediaQuery.textScalerOf(context).scale(1),
    // Une cle par place : un choix de vue qui s'en va (vue en grille) ne fait
    // pas perdre a la recherche ce qu'on y a tape.
    children: <Widget>[
      if (vues case final Widget v)
        KeyedSubtree(key: const ValueKey<_Place>(_Place.vues), child: v),
      if (recherche case final Widget r)
        KeyedSubtree(key: const ValueKey<_Place>(_Place.recherche), child: r),
      if (filtres case final RangeeFiltres f)
        KeyedSubtree(key: const ValueKey<_Place>(_Place.filtres), child: f),
      ...actions,
    ],
  );
}

/// Ce qu'un enfant est dans la rangee.
enum _Place { vues, recherche, filtres, action }

class _Rangees extends MultiChildRenderObjectWidget {
  const _Rangees({
    required this.places,
    required this.minRecherche,
    required this.maxRecherche,
    required this.minFiltres,
    required super.children,
  });

  final List<_Place> places;
  final double minRecherche;
  final double maxRecherche;
  final double minFiltres;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenduRangees(
    places,
    minRecherche,
    maxRecherche,
    minFiltres,
    Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenduRangees).regler(
      places,
      minRecherche,
      maxRecherche,
      minFiltres,
      Directionality.of(context),
    );
  }
}

class _DonneesCommande extends ContainerBoxParentData<RenderBox> {}

/// Chaque commande est mise en page **une seule fois** par passe : celles qui
/// ont leur largeur d'abord, les filtres dans ce qui reste, la recherche en
/// dernier.
class _RenduRangees extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DonneesCommande>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DonneesCommande> {
  _RenduRangees(
    this._places,
    this._minRecherche,
    this._maxRecherche,
    this._minFiltres,
    this._sens,
  );

  /// Entre deux commandes : l'ecart des puces d'une `RangeeFiltres`, un seul
  /// rythme d'un bout a l'autre de la rangee.
  static const double _ecart = AppSpacing.sm;

  /// Entre deux rangees.
  static const double _interligne = AppSpacing.md;

  List<_Place> _places;
  double _minRecherche;
  double _maxRecherche;
  double _minFiltres;
  TextDirection _sens;

  void regler(
    List<_Place> places,
    double minRecherche,
    double maxRecherche,
    double minFiltres,
    TextDirection sens,
  ) {
    if (listEquals(places, _places) &&
        minRecherche == _minRecherche &&
        maxRecherche == _maxRecherche &&
        minFiltres == _minFiltres &&
        sens == _sens) {
      return;
    }
    _places = places;
    _minRecherche = minRecherche;
    _maxRecherche = maxRecherche;
    _minFiltres = minFiltres;
    _sens = sens;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DonneesCommande) {
      child.parentData = _DonneesCommande();
    }
  }

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth, 'RangeeCommandes veut une largeur.');
    final double largeur = constraints.maxWidth;
    final BoxConstraints libre = BoxConstraints(maxWidth: largeur);

    RenderBox? vues;
    RenderBox? recherche;
    RenderBox? filtres;
    List<RenderBox> actions = <RenderBox>[];
    int rang = 0;
    for (RenderBox? e = firstChild; e != null; e = childAfter(e), rang++) {
      switch (_places[rang]) {
        case _Place.vues:
          vues = e..layout(libre, parentUsesSize: true);
        case _Place.recherche:
          recherche = e;
        case _Place.filtres:
          filtres = e;
        case _Place.action:
          e.layout(libre, parentUsesSize: true);
          (e.parentData! as _DonneesCommande).offset = Offset.zero;
          if (e.size.width > 0) actions.add(e);
      }
    }

    final double minRecherche = math.min(_minRecherche, largeur);
    double de(RenderBox e) =>
        identical(e, recherche) ? minRecherche : e.size.width;

    final List<List<RenderBox>> rangees = <List<RenderBox>>[<RenderBox>[]];
    double prise(List<RenderBox> r) => r.isEmpty
        ? 0
        : r.fold<double>(0, (double s, RenderBox e) => s + de(e)) +
              _ecart * (r.length - 1);
    // Ce qui reste apres la rangee en cours, l'ecart qui la suit compris.
    double reste([List<RenderBox> avec = const <RenderBox>[]]) {
      final List<RenderBox> r = <RenderBox>[...rangees.last, ...avec];
      return largeur - prise(r) - (r.isEmpty ? 0 : _ecart);
    }

    void passer() {
      if (rangees.last.isNotEmpty) rangees.add(<RenderBox>[]);
    }

    void suivre(List<RenderBox> liste) {
      for (final RenderBox e in liste) {
        if (reste() < e.size.width) passer();
        rangees.last.add(e);
      }
    }

    if (vues != null) rangees.last.add(vues);
    if (recherche != null) {
      if (reste() < minRecherche) passer();
      rangees.last.add(recherche);
    }
    if (filtres == null) {
      suivre(actions);
    } else {
      List<RenderBox> dessous = <RenderBox>[];
      double place = reste(actions);
      if (place < _minFiltres) {
        if (recherche == null && reste() >= _minFiltres) {
          // Sans recherche, rien d'autre ne remplirait la rangee : les filtres
          // y restent, les actions passent dessous.
          dessous = actions;
          actions = <RenderBox>[];
        } else {
          // Les actions qui tiennent restent a cote de la recherche ; les
          // filtres passent dessous, avec celles qui ne tiennent pas.
          while (actions.isNotEmpty && reste() >= actions.first.size.width) {
            rangees.last.add(actions.first);
            actions = actions.sublist(1);
          }
          passer();
          if (reste(actions) < _minFiltres) {
            dessous = actions;
            actions = <RenderBox>[];
          }
        }
        place = reste(actions);
      }
      filtres.layout(
        BoxConstraints(maxWidth: math.max(0, place)),
        parentUsesSize: true,
      );
      rangees.last
        ..add(filtres)
        ..addAll(actions);
      if (dessous.isNotEmpty) {
        passer();
        suivre(dessous);
      }
    }

    double y = 0;
    for (final List<RenderBox> r in rangees) {
      if (r.isEmpty) continue;
      if (recherche != null && r.contains(recherche)) {
        recherche.layout(
          BoxConstraints.tightFor(
            width: math.min(
              math.max(_maxRecherche, minRecherche),
              minRecherche + largeur - prise(r),
            ),
          ),
          parentUsesSize: true,
        );
      }
      final double hauteur = r.fold<double>(
        0,
        (double h, RenderBox e) => math.max(h, e.size.height),
      );
      // La recherche remplit sa rangee ; sans elle, les actions qui suivent les
      // filtres se posent au bord de fin.
      final int auBordDeFin =
          filtres != null && r.contains(filtres) && !r.contains(recherche)
          ? r.indexOf(filtres) + 1
          : r.length;
      double x = 0;
      for (int i = 0; i < r.length; i++) {
        final RenderBox e = r[i];
        if (i == auBordDeFin) {
          x = math.max(x, largeur - _largeurDe(r.sublist(i)));
        }
        (e.parentData! as _DonneesCommande).offset = Offset(
          _sens == TextDirection.ltr ? x : largeur - x - e.size.width,
          y + (hauteur - e.size.height) / 2,
        );
        x += e.size.width + _ecart;
      }
      y += hauteur + _interligne;
    }
    size = constraints.constrain(Size(largeur, math.max(0, y - _interligne)));
  }

  static double _largeurDe(List<RenderBox> r) =>
      r.fold<double>(0, (double s, RenderBox e) => s + e.size.width) +
      _ecart * (r.length - 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
