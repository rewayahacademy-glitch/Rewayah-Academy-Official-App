import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/lignes_page.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/pressable.dart';
import 'peintre_page_livre.dart';
import 'regard_page.dart';

/// Une page sous les yeux d'une personne : ce qu'elle donne a lire, comment on
/// la regarde, et sa voisine quand deux pages sont cote a cote. Sans [changer],
/// on ne la touche pas : une page qui attend son tour.
typedef VueDePage = ({
  PageALire aLire,
  int numero,
  int? voisine,
  RegardPage regard,
  ChangerLeRegard? changer,
});

/// La page peinte, et ce qu'elle dit pour un lecteur d'ecran. Elle garde ses
/// textes composes le temps d'etre a l'ecran.
///
/// Dans le lecteur, elle a une [vue], et repond au doigt :
///
/// - **une ligne a la fois** : la ligne touchee reste claire, le reste de la
///   page s'efface un peu ; la suivante, et la lumiere glisse ; la meme, ou
///   ailleurs, et tout revient ;
/// - **reciter** : les mots sont caches, chaque appui montre un verset, ou une
///   parole.
class PagePeinte extends StatefulWidget {
  /// Cree la page.
  const PagePeinte({
    required this.livre,
    required this.page,
    super.key,
    this.vue,
  });

  /// Le livre.
  final LivreLu livre;

  /// La page.
  final PageLue page;

  /// `null` : on la regarde seulement (la salle).
  final VueDePage? vue;

  @override
  State<PagePeinte> createState() => _PagePeinteEtat();
}

/// Ce qui couvre la page, de 0 a 1 : hors de la ligne claire, et sur elle.
typedef _Voile = ({double dehors, double dedans, RRect? claire});

class _PagePeinteEtat extends State<PagePeinte> with TickerProviderStateMixin {
  final TextesPageLivre _textes = TextesPageLivre();

  bool _sombre = false;

  late final AnimationController _lumiere;
  _Voile _voileDe = (dehors: 0, dedans: 0, claire: null);
  _Voile _voileVers = (dehors: 0, dedans: 0, claire: null);

  late final AnimationController _mots;
  List<double> _motsDe = const <double>[];
  List<double> _motsVers = const <double>[];

  @override
  void initState() {
    super.initState();
    _lumiere = AnimationController(vsync: this, value: 1);
    _mots = AnimationController(vsync: this, value: 1)
      // Les mots revenus se repeignent avec la page.
      ..addStatusListener((AnimationStatus etat) {
        if (etat.isCompleted) setState(() {});
      });
    _voileDe = _voileVers = _voileVoulu;
    _motsDe = _motsVers = _motsVoulus;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Une page sans couleurs sombres reste claire : rien a recomposer.
    final bool sombre =
        widget.livre.sombres != null &&
        Theme.of(context).brightness == Brightness.dark;
    if (sombre != _sombre) _textes.liberer();
    _sombre = sombre;
  }

  @override
  void didUpdateWidget(PagePeinte ancien) {
    super.didUpdateWidget(ancien);
    final bool autre = !identical(ancien.page, widget.page);
    if (autre) _textes.liberer();
    final _Voile voile = _voileVoulu;
    if (autre || voile != _voileVers) {
      final _Voile ici = _voile;
      _voileDe = autre
          ? voile
          // Rien n'etait clair : la lumiere ne vient de nulle part.
          : ici.dehors == ici.dedans
          ? (dehors: ici.dehors, dedans: ici.dedans, claire: voile.claire)
          : ici;
      _voileVers = voile;
      _jouer(_lumiere, AppMouvement.navigation, fini: autre);
    }
    final List<double> mots = _motsVoulus;
    if (autre || !listEquals(mots, _motsVers)) {
      _motsDe = autre
          ? mots
          : <double>[for (int i = 0; i < mots.length; i++) _visible(i)];
      _motsVers = mots;
      _jouer(_mots, AppMouvement.descente, fini: autre);
    }
  }

  @override
  void dispose() {
    _lumiere.dispose();
    _mots.dispose();
    _textes.liberer();
    super.dispose();
  }

  void _jouer(
    AnimationController mouvement,
    Duration duree, {
    required bool fini,
  }) {
    mouvement.duration = AppMouvement.duree(context, duree);
    if (fini) {
      mouvement.value = 1;
    } else {
      mouvement.forward(from: 0);
    }
  }

  // Une ligne a la fois --------------------------------------------------------

  _Voile get _voileVoulu {
    final VueDePage? vue = widget.vue;
    final RangDePage? suivie = vue?.regard.suivie;
    final RRect? claire = _voileVers.claire;
    if (vue == null || suivie == null) {
      return (dehors: 0, dedans: 0, claire: claire);
    }
    if (suivie.page == vue.numero) {
      return (dehors: 1, dedans: 0, claire: vue.aLire.lignes[suivie.rang]);
    }
    // La ligne suivie est sur la page d'a cote : celle-ci s'efface toute.
    final double voile = suivie.page == vue.voisine ? 1 : 0;
    return (dehors: voile, dedans: voile, claire: claire);
  }

  _Voile get _voile {
    final double t = AppMouvement.entree.transform(_lumiere.value);
    final _Voile a = _voileDe, b = _voileVers;
    return (
      dehors: lerpDouble(a.dehors, b.dehors, t)!,
      dedans: lerpDouble(a.dedans, b.dedans, t)!,
      claire: RRect.lerp(a.claire ?? b.claire, b.claire ?? a.claire, t),
    );
  }

  // Reciter --------------------------------------------------------------------

  List<double> get _motsVoulus {
    final VueDePage? vue = widget.vue;
    if (vue == null) return const <double>[];
    final RegardPage regard = vue.regard;
    return <double>[
      for (int i = 0; i < vue.aLire.passages.length; i++)
        !regard.recite || regard.montre(vue.numero, i) ? 1 : 0,
    ];
  }

  double _visible(int rang) => lerpDouble(
    _motsDe[rang],
    _motsVers[rang],
    AppMouvement.entree.transform(_mots.value),
  )!;

  // Le dessin ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final LivreLu livre = widget.livre;
    final VueDePage? vue = widget.vue;
    final bool recite = vue?.regard.recite ?? false;
    // Les mots qui se recitent quittent la page le temps d'etre caches.
    final Set<OrdreDessin> aPart = recite || _mots.isAnimating
        ? vue!.aLire.recites
        : const <OrdreDessin>{};
    final PeintrePageLivre peintre = PeintrePageLivre(
      livre: livre,
      page: widget.page,
      textes: _textes,
      sombre: _sombre,
      sans: aPart,
    );
    final Widget page = RepaintBoundary(
      child: CustomPaint(isComplex: true, painter: peintre),
    );
    return Center(
      child: AspectRatio(
        aspectRatio: livre.largeur / livre.hauteur,
        child: Semantics(
          label: livre.texteDe(widget.page, sans: aPart),
          textDirection: TextDirection.rtl,
          explicitChildNodes: recite,
          child: vue == null
              ? page
              : Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    page,
                    if (aPart.isNotEmpty)
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: PeintrePassages(
                            peintre: peintre,
                            passages: vue.aLire.passages,
                            visible: _visible,
                            trait: AppPalette.of(context).inkMuted
                                .asBorderSide()
                                .color,
                            anime: _mots,
                          ),
                        ),
                      ),
                    CustomPaint(
                      painter: PeintreVoile(
                        voile: () => _voile,
                        largeur: livre.largeur,
                        papier: peintre.papier,
                        anime: _lumiere,
                      ),
                    ),
                    if (vue.changer case final ChangerLeRegard changer)
                      _Touches(livre: livre, vue: vue, changer: changer),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Ce qui se touche sur une page : ses lignes, ou ce qui s'y recite.
class _Touches extends StatelessWidget {
  const _Touches({
    required this.livre,
    required this.vue,
    required this.changer,
  });

  final LivreLu livre;
  final VueDePage vue;
  final ChangerLeRegard changer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final double k = c.maxWidth / livre.largeur;
      final Rect toute = Offset.zero & Size(livre.largeur, livre.hauteur);
      return Stack(
        children: vue.regard.recite
            ? _passages(k, toute)
            : <Widget>[
                // Ailleurs que sur une ligne : tout revient.
                if (vue.regard.suivie != null)
                  _zone(k, toute, (RegardPage r) => r.toutRevoir()),
                for (final (int i, RRect l) in vue.aLire.lignes.indexed)
                  _zone(
                    k,
                    l.outerRect,
                    (RegardPage r) => r.suivre(vue.numero, i),
                  ),
              ],
      );
    },
  );

  List<Widget> _passages(double k, Rect toute) => <Widget>[
    // Une parole seule sur sa page se touche partout.
    if (vue.aLire.passages.length == 1) _zone(k, toute, _montrer(0)),
    for (final (int i, PassageLu p) in vue.aLire.passages.indexed)
      for (final (int j, Rect z) in p.zones.indexed)
        _zone(
          k,
          z,
          _montrer(i),
          // Un passage se dit une fois, sur sa premiere ligne.
          dit: j > 0
              ? null
              : vue.regard.montre(vue.numero, i)
              ? p.texte
              : switch (p.verset) {
                  final int n => t.livresClasse.versetCache(numero: n),
                  null => t.livresClasse.paroleCachee,
                },
        ),
  ];

  RegardPage Function(RegardPage) _montrer(int rang) =>
      (RegardPage r) => r.montrer(vue.numero, rang);

  /// [ou] : dans les unites de la page. [dit] : ce qu'en dit le lecteur d'ecran ;
  /// `null` : la zone ne prend que l'appui.
  Widget _zone(
    double k,
    Rect ou,
    RegardPage Function(RegardPage) geste, {
    String? dit,
  }) => Positioned.fromRect(
    rect: Rect.fromLTRB(ou.left * k, ou.top * k, ou.right * k, ou.bottom * k),
    child: Pressable(
      onPress: () => changer(geste),
      libelleSemantique: dit,
      repete: dit == null,
      respecterCibleTactile: false,
      child: const SizedBox.expand(),
    ),
  );
}
