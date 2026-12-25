// Les cartes du point de fin de seance glissent sous le doigt (directeur,
// 25/12/2026 : « slidables », maquette validee) : la carte suit, change au-dela
// d'un tiers de sa largeur ou d'un lancer, et revient sinon. La page seule
// defile ; en changeant, on arrive en haut de la carte.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_spacing.dart';

/// Une carte a la fois, et sa voisine quand elle bouge.
class PisteCartes extends StatefulWidget {
  /// Cree la piste.
  const PisteCartes({
    required this.rang,
    required this.nombre,
    required this.cle,
    required this.carte,
    required this.onRang,
    super.key,
  });

  /// La carte ouverte.
  final int rang;

  /// Combien il y en a.
  final int nombre;

  /// La cle de la carte d'un rang.
  final Key Function(int rang) cle;

  /// La carte d'un rang.
  final Widget Function(BuildContext context, int rang) carte;

  /// Le doigt a change de carte.
  final ValueChanged<int> onRang;

  @override
  State<PisteCartes> createState() => EtatPiste();
}

/// L'etat de la piste : l'ecran appelle [remonter] avant de changer de carte.
class EtatPiste extends State<PisteCartes> with SingleTickerProviderStateMixin {
  /// De combien de cartes on s'est ecarte de la carte ouverte ; positif : vers
  /// la suivante.
  late final AnimationController _ecart = AnimationController.unbounded(
    vsync: this,
  );

  /// De quel cote on s'ecarte, donc quelle voisine se montre.
  int _cote = 0;

  /// La carte qu'on vient de quitter, encore visible de ce cote.
  int? _quittee;

  /// Ou commence la voisine : en haut de ce qui se voit.
  double _haut = 0;
  double _largeur = 1;

  @override
  void dispose() {
    _ecart.dispose();
    super.dispose();
  }

  double get _pas => _largeur + AppSpacing.md;

  /// Vers la suivante, la carte part vers le debut de la ligne.
  double get _sens => Directionality.of(context) == TextDirection.ltr ? -1 : 1;

  /// De combien la page remonte pour montrer le haut de la piste.
  double _cache() {
    final RenderObject? moi = context.findRenderObject();
    final RenderObject? vue = RenderAbstractViewport.maybeOf(moi);
    if (moi is! RenderBox || !moi.hasSize || vue == null) return 0;
    final ScrollPosition page = _page;
    return (AppSpacing.xxl - moi.localToGlobal(Offset.zero, ancestor: vue).dy)
        .clamp(0, math.max(0, page.pixels - page.minScrollExtent));
  }

  ScrollPosition get _page =>
      Scrollable.of(context, axis: Axis.vertical).position;

  /// A appeler juste avant de changer de carte : la page remonte en haut de la
  /// carte, et celle qu'on quitte ne saute pas.
  void remonter() {
    final double cache = _cache();
    _haut = -cache;
    if (cache > 0) _page.jumpTo(_page.pixels - cache);
  }

  @override
  void didUpdateWidget(PisteCartes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cle(oldWidget.rang) == widget.cle(widget.rang)) return;
    if (AppMouvement.mouvementReduit(context) ||
        oldWidget.rang >= widget.nombre ||
        oldWidget.rang == widget.rang) {
      _finir();
      return;
    }
    final int vers = widget.rang > oldWidget.rang ? 1 : -1;
    _quittee = oldWidget.rang;
    _cote = -vers;
    // Le doigt l'a deja menee jusque-la : elle continue.
    _ecart.value = (_ecart.value - vers).clamp(-1.0, 1.0);
    _revenir();
  }

  void _finir() {
    _ecart
      ..stop()
      ..value = 0;
    _quittee = null;
    _cote = 0;
  }

  void _revenir() => unawaited(
    _ecart
        .animateTo(
          0,
          duration: AppMouvement.duree(context, AppMouvement.descente),
          curve: AppMouvement.entree,
        )
        .then((_) {
          if (mounted) setState(_finir);
        }),
  );

  /// La carte de ce cote, s'il y en a une.
  int? get _voisine {
    if (_cote == 0) return null;
    if (_quittee case final int q) return q < widget.nombre ? q : null;
    final int rang = widget.rang + _cote;
    return rang < 0 || rang >= widget.nombre ? null : rang;
  }

  void _suivre(DragUpdateDetails d) {
    final double pas = _sens * d.primaryDelta! / _pas;
    double v = _ecart.value + pas;
    final int cote = v.sign.toInt();
    if (cote != _cote) {
      setState(() {
        _cote = cote;
        _quittee = null;
        _haut = _cache();
      });
    }
    // Au bout, la carte resiste : il n'y a rien a cote.
    if (_voisine == null) v = _ecart.value + pas / 4;
    _ecart.value = v.clamp(-1.0, 1.0);
  }

  void _lacher(double elan) {
    final int? la = _voisine;
    final double vers = _sens * elan * _cote;
    if (la != null &&
        (vers > AppMouvement.elanCarte ||
            (_ecart.value.abs() > 1 / 3 && vers > -AppMouvement.elanCarte))) {
      widget.onRang(la);
    } else {
      _revenir();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints place) {
      _largeur = place.maxWidth;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _ecart.stop(),
        onHorizontalDragUpdate: _suivre,
        onHorizontalDragEnd: (DragEndDetails d) =>
            _lacher(d.primaryVelocity ?? 0),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: AlignmentDirectional.topStart,
          children: <Widget>[
            _posee(context, widget.rang, 0, 0),
            if (_voisine case final int voisine)
              _posee(context, voisine, _cote, _haut),
          ],
        ),
      );
    },
  );

  Widget _posee(BuildContext context, int rang, int cote, double haut) {
    final bool ouverte = cote == 0;
    final double sens = _sens, pas = _pas;
    return AnimatedBuilder(
      key: widget.cle(rang),
      animation: _ecart,
      builder: (BuildContext _, Widget? carte) => Transform.translate(
        offset: Offset(sens * (_ecart.value - cote) * pas, haut),
        child: carte,
      ),
      child: IgnorePointer(
        ignoring: !ouverte,
        child: ExcludeSemantics(
          excluding: !ouverte,
          child: ExcludeFocus(
            excluding: !ouverte,
            child: SizedBox(
              width: _largeur,
              child: widget.carte(context, rang),
            ),
          ),
        ),
      ),
    );
  }
}
