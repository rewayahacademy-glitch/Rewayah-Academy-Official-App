// Ce qu'un geste de la salle dit a la personne, a UNE place, la meme pour tous
// les roles et tous les ecrans.
//
// Le defaut G-1 : « Le professeur vous appelle » vivait dans une couche que le
// telephone masque au bout de trois secondes ; l'eleve qui lisait ne voyait
// rien, et l'enseignant ne savait jamais si son geste etait parti.
//
// [CoucheAnnonceGeste] pose l'annonce par-dessus la salle, en tete, un court
// instant ([AppMouvement.annonceGesteMaintien], tenu par l'ecran qui la pose) :
// elle ne pousse rien, ne reduit pas la page, et s'efface seule.

import 'package:flutter/material.dart';

import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;

/// Ce qu'un geste dit : ce qui se passe, puis quoi faire ou ce que cela
/// change.
@immutable
class AnnonceGeste {
  /// Cree l'annonce.
  const AnnonceGeste({
    required this.titre,
    required this.message,
    this.ton = TonEtat.accent,
    this.cle,
    this.action,
  });

  /// Ce qui se passe, en quelques mots (« Yasmine recite »).
  final String titre;

  /// La consequence, ou quoi faire maintenant.
  final String message;

  /// Accent pour une information, alerte pour un geste qui n'a pas abouti.
  final TonEtat ton;

  /// La cle posee sur le bandeau (tests).
  final Key? cle;

  /// Le lien qui regle la situation (`LienFleche`), au plus un, pour une
  /// annonce qui reste tant que la situation dure (« Activer le son »). Hors de
  /// l'egalite : un lien reconstruit a chaque dessin ne doit pas rejouer
  /// l'entree de l'annonce.
  final Widget? action;

  @override
  bool operator ==(Object other) =>
      other is AnnonceGeste &&
      other.titre == titre &&
      other.message == message &&
      other.ton == ton &&
      other.cle == cle;

  @override
  int get hashCode => Object.hash(titre, message, ton, cle);
}

/// Ce qui ne doit jamais passer sous l'annonce (la capsule de la video de
/// l'enseignant au telephone). L'annonce se pose sous lui, a sa place reservee
/// ; lui ne bouge pas.
class EviteParAnnonce extends StatefulWidget {
  /// Cree la zone evitee.
  const EviteParAnnonce({required this.child, super.key});

  /// Ce que l'annonce ne recouvre pas.
  final Widget child;

  @override
  State<EviteParAnnonce> createState() => _EviteParAnnonceState();
}

class _EviteParAnnonceState extends State<EviteParAnnonce> {
  _ReserveAnnonce? _reserve;

  void _mesurer(Duration _) {
    if (!mounted) return;
    final _ReserveAnnonce? reserve = _reserve;
    final RenderObject? moi = context.findRenderObject();
    final RenderObject? couche = reserve?.cleCouche.currentContext
        ?.findRenderObject();
    if (reserve == null ||
        moi is! RenderBox ||
        couche is! RenderBox ||
        !moi.hasSize ||
        !moi.attached ||
        !couche.attached) {
      return;
    }
    final double bas = couche
        .globalToLocal(moi.localToGlobal(Offset(0, moi.size.height)))
        .dy;
    reserve.poser(this, bas);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final _ReserveAnnonce? reserve = context
        .dependOnInheritedWidgetOfExactType<_ReserveAnnonce>();
    if (!identical(reserve, _reserve)) _reserve?.retirer(this);
    _reserve = reserve;
  }

  @override
  void dispose() {
    _reserve?.retirer(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback(_mesurer);
    return widget.child;
  }
}

class _ReserveAnnonce extends InheritedWidget {
  const _ReserveAnnonce({
    required this.cleCouche,
    required this.bas,
    required this.vivante,
    required super.child,
  });

  final GlobalKey cleCouche;
  final ValueNotifier<double?> bas;

  /// Faux quand la couche est retiree : plus rien ne se publie.
  final ValueGetter<bool> vivante;

  static final Expando<Map<State, double>> _zones =
      Expando<Map<State, double>>();

  Map<State, double> get _mesures => _zones[bas] ??= <State, double>{};

  void poser(State zone, double y) {
    _mesures[zone] = y;
    _publier();
  }

  /// Appele au retrait de la zone (arbre verrouille) : la publication
  /// attend la fin de l'image.
  void retirer(State zone) {
    if (_mesures.remove(zone) == null) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((Duration _) => _publier())
      ..ensureVisualUpdate();
  }

  void _publier() {
    if (!vivante()) return;
    final Iterable<double> ys = _mesures.values;
    final double? v = ys.isEmpty
        ? null
        : ys.reduce((double a, double b) => a > b ? a : b);
    if (bas.value != v) bas.value = v;
  }

  @override
  bool updateShouldNotify(_ReserveAnnonce old) =>
      old.cleCouche != cleCouche || old.bas != bas;
}

/// La salle ([child]) et, par-dessus, l'annonce du dernier geste.
class CoucheAnnonceGeste extends StatefulWidget {
  /// Cree la couche.
  const CoucheAnnonceGeste({
    required this.annonce,
    required this.child,
    super.key,
  });

  /// L'annonce a montrer, ou `null`.
  final AnnonceGeste? annonce;

  /// La salle.
  final Widget child;

  /// La cle de la couche de l'annonce.
  static const Key cle = ValueKey<String>('annonce-geste');

  @override
  State<CoucheAnnonceGeste> createState() => _CoucheAnnonceGesteState();
}

class _CoucheAnnonceGesteState extends State<CoucheAnnonceGeste> {
  final GlobalKey _cleCouche = GlobalKey();
  final ValueNotifier<double?> _bas = ValueNotifier<double?>(null);

  @override
  void dispose() {
    _bas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    key: _cleCouche,
    fit: StackFit.expand,
    children: <Widget>[
      _ReserveAnnonce(
        cleCouche: _cleCouche,
        bas: _bas,
        vivante: () => mounted,
        child: widget.child,
      ),
      ValueListenableBuilder<double?>(
        valueListenable: _bas,
        builder: (BuildContext context, double? bas, Widget? _) =>
            _annonce(context, bas),
      ),
    ],
  );

  /// L'annonce, en tete ; sous la zone evitee quand il y en a une
  /// ([EviteParAnnonce]), a sa place reservee.
  Widget _annonce(BuildContext context, double? bas) {
    final AnnonceGeste? a = widget.annonce;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        PositionedDirectional(
          top: bas == null ? 0 : bas + AppSpacing.sm - AppSpacing.lg,
          start: 0,
          end: 0,
          child: SafeArea(
            top: bas == null,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppPage.largeurDialogue,
                  ),
                  // « Reduire les animations » : l'annonce reste, le fondu
                  // disparait. Elle entre par le haut sur le ressort sans
                  // rebond, et sort en fondu, plus vite.
                  child: AnimatedSwitcher(
                    duration: AppMouvement.duree(
                      context,
                      AppMouvement.deplacementEntree,
                    ),
                    reverseDuration: AppMouvement.duree(
                      context,
                      AppMouvement.deplacementSortie,
                    ),
                    transitionBuilder: entreeParLeHaut,
                    child: a == null
                        ? const SizedBox.shrink()
                        : Semantics(
                            key: ValueKey<AnnonceGeste>(a),
                            container: true,
                            liveRegion: true,
                            child: KeyedSubtree(
                              key: CoucheAnnonceGeste.cle,
                              // Sans lien a toucher, elle ne prend aucun geste
                              // : la croix d'un panneau, dessous, repond.
                              child: IgnorePointer(
                                ignoring: a.action == null,
                                child: BandeauAttention(
                                  key: a.cle,
                                  titre: a.titre,
                                  message: a.message,
                                  ton: a.ton,
                                  action: a.action,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// L'annonce qui arrive descend du haut (une part de sa hauteur,
/// [AppMouvement.glisseAnnonce]) sur le ressort sans rebond, en apparaissant ;
/// celle qui part s'efface seulement (aucun glissement de sortie). Partage avec
/// toute couche qui annonce en tete.
Widget entreeParLeHaut(Widget enfant, Animation<double> animation) =>
    AnimatedBuilder(
      animation: animation,
      child: enfant,
      builder: (BuildContext context, Widget? e) {
        final bool sort = animation.status == AnimationStatus.reverse;
        final double v = animation.value;
        final double opacite = sort
            ? AppMouvement.courbeFondu.flipped.transform(v)
            : AppMouvement.courbeFondu.transform(v);
        final double glisse = sort
            ? 0
            : -AppMouvement.glisseAnnonce *
                  (1 - AppMouvement.ressortDeplacement.transform(v));
        return Opacity(
          opacity: opacite,
          child: FractionalTranslation(
            translation: Offset(0, glisse),
            child: e,
          ),
        );
      },
    );
