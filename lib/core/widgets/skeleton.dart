import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_metriques.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'pile_cartes.dart';

/// Un bloc de chargement, a la forme du contenu final.
///
/// Deux regles, portees par le composant et non par la vigilance de qui ecrit
/// l'ecran (`docs/archive/2026-09-pre-remise-a-plat/design/02-regles-ux.md` section 6) :
///
/// 1. **Rien ne s'affiche avant 200 ms.** Un squelette qui clignote coute plus
///    cher qu'il ne rassure. Le delai est tenu ici, pas dans l'ecran ;
/// 2. **le squelette ressemble a la structure finale** : memes hauteurs, meme
///    nombre de blocs. Un squelette generique deplace le contenu au moment ou
///    il arrive, ce qui est pire que rien. D'ou [Skeleton.texte] et
///    [Skeleton.liste], qui prennent la forme de ce qui arrive.
///
/// **Un squelette est d'abord la forme de ce qui arrive** : jamais de fausse
/// donnee (ni nom, ni date, ni solde). Depuis FLUIDITE-1
/// (`docs/current/DECISION-FLUIDITE-2026-11-07.md` §2, qui leve DESIGN-GOV
/// §4 bis.6 r.6 pour les etats d'attente), un **reflet lumineux lent** le
/// traverse dans le sens de lecture ([AppMouvement.refletSquelette]) : une
/// translation seule, sans pulsation ni changement de taille. **Sous mouvement
/// reduit, aucun reflet et aucune boucle** : la forme seule.
///
/// Pour une liste d'administration, [Skeleton.tableDense] pose ses barres au pas
/// des lignes d'une table dense.
///
/// Regle LISTES-1 : `docs/current/DECISION-LISTES-2026-10-23.md`
/// (List-first, human-first).
class Skeleton extends StatefulWidget {
  /// Cree un bloc unique, d'une hauteur donnee.
  const Skeleton({
    required this.hauteur,
    super.key,
    this.largeur,
    this.differe = true,
  }) : lignes = 1,
       fractionDerniere = 1,
       tableDense = false,
       colonnesMax = 1;

  /// Cree la forme d'un paragraphe : [lignes] lignes, la derniere plus courte.
  ///
  /// C'est ce raccourcissement qui distingue un texte qui charge d'un
  /// rectangle gris.
  const Skeleton.texte({this.lignes = 3, super.key, this.differe = true})
    : hauteur = AppSpacing.md,
      largeur = null,
      fractionDerniere = 0.6,
      tableDense = false,
      colonnesMax = 1;

  /// Cree la forme d'une liste de cartes.
  const Skeleton.liste({this.lignes = 3, super.key, this.differe = true})
    : hauteur = AppSpacing.respiration,
      largeur = null,
      fractionDerniere = 1,
      tableDense = false,
      colonnesMax = 1;

  /// Cree la forme d'une carte d'eleve (ChildCard / Bento).
  const Skeleton.carteEleve({this.lignes = 2, super.key, this.differe = true})
    : hauteur = 112.0,
      largeur = null,
      fractionDerniere = 1,
      tableDense = false,
      colonnesMax = 1;

  /// Cree la forme d'une tuile Bento de taille personnalisee.
  const Skeleton.tuileBento({
    this.hauteur = 120.0,
    this.largeur,
    super.key,
    this.differe = true,
  }) : lignes = 1,
       fractionDerniere = 1,
       tableDense = false,
       colonnesMax = 1;

  /// Cree la forme de [lignes] cartes rangees par `GrilleCartes` : cote a cote
  /// des que la place le permet, comme les cartes qu'elles remplacent. Un seul
  /// squelette pour toute la grille : un seul delai, un seul reflet.
  const Skeleton.grille({
    this.lignes = 2,
    this.colonnesMax = 2,
    this.hauteur = 160.0,
    super.key,
    this.differe = true,
  }) : largeur = null,
       fractionDerniere = 1,
       tableDense = false;

  /// Cree la forme d'une **table dense** : [lignes] barres, une par ligne de
  /// table, au pas d'une ligne de [DataCollection] (une cible tactile du mode
  /// plus sa marge d'anneau, 56 en standard, 80 en Interface guidee).
  ///
  /// Le squelette a la forme de ce qui arrive : dix lignes de table y tiennent
  /// dans la meme hauteur que dix vraies lignes, et le contenu ne saute pas au
  /// moment ou il remplace le squelette.
  const Skeleton.tableDense({this.lignes = 10, super.key, this.differe = true})
    : hauteur = AppSpacing.lg,
      largeur = null,
      fractionDerniere = 1,
      tableDense = true,
      colonnesMax = 1;

  /// Cree la forme d'une ligne de calendrier / timeline.
  const Skeleton.ligneTimeline({
    this.lignes = 3,
    super.key,
    this.differe = true,
  }) : hauteur = AppSpacing.xxl,
       largeur = null,
       fractionDerniere = 1,
       tableDense = false,
       colonnesMax = 1;

  /// La hauteur d'un bloc.
  final double hauteur;

  /// La largeur d'un bloc. Par defaut, toute la largeur disponible.
  final double? largeur;

  /// Le nombre de blocs empiles.
  final int lignes;

  /// La largeur du dernier bloc, en fraction de la largeur disponible.
  final double fractionDerniere;

  /// Vrai : les blocs sont poses au pas d'une ligne de table dense, pas au
  /// pas d'un paragraphe ([Skeleton.tableDense]).
  final bool tableDense;

  /// Le nombre de blocs cote a cote, au plus. Un : les blocs s'empilent.
  final int colonnesMax;

  /// Faux pour afficher immediatement, sans le delai de 200 ms.
  ///
  /// **A reserver a la galerie et aux tests.** Un ecran ne met jamais ce
  /// parametre a faux : le delai est la regle, pas une option.
  final bool differe;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  Timer? _minuteur;
  bool _visible = false;

  /// La boucle du reflet : une seule pour tous les blocs du squelette, qui
  /// passent donc ensemble. Creee a la premiere image visible, arretee sous
  /// mouvement reduit.
  AnimationController? _reflet;

  void _accorderReflet() {
    if (!_visible) return;
    if (AppMouvement.mouvementReduit(context)) {
      _reflet?.stop();
      return;
    }
    final AnimationController reflet = _reflet ??= AnimationController(
      vsync: this,
      duration: AppMouvement.refletSquelette,
    );
    if (reflet.isAnimating) return;
    // La phase se cale sur l'horloge commune des images (le meme instant
    // d'origine pour tous), pas sur l'instant ou chacun apparait : dix lignes
    // chargees a des moments differents restent alignees.
    final int periode = AppMouvement.refletSquelette.inMilliseconds;
    final int maintenant =
        SchedulerBinding.instance.currentSystemFrameTimeStamp.inMilliseconds;
    reflet
      ..value = (maintenant % periode) / periode
      ..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _accorderReflet();
  }

  @override
  void initState() {
    super.initState();
    if (!widget.differe) {
      _visible = true;
      return;
    }
    _minuteur = Timer(AppMouvement.delaiSquelette, () {
      if (mounted) {
        setState(() => _visible = true);
        _accorderReflet();
      }
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    _reflet?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) {
      return const SizedBox.shrink();
    }

    final AppPalette palette = AppPalette.of(context);
    final AppMetriques metriques = AppMetriques.of(context);
    if (widget.colonnesMax > 1) {
      return ExcludeSemantics(
        child: GrilleCartes(
          colonnesMax: widget.colonnesMax,
          children: <Widget>[
            for (int i = 0; i < widget.lignes; i++) _bloc(palette, metriques),
          ],
        ),
      );
    }
    // Entre deux blocs : un paragraphe respire d'un pas moyen ; une table
    // dense se pose au pas de ses lignes (cible tactile du mode + 8), pour que
    // le contenu qui arrive ne decale rien.
    final double ecart = widget.tableDense
        ? metriques.cibleTactile + AppSpacing.sm - widget.hauteur
        : AppSpacing.md;

    // Le squelette est exclu de l'arbre semantique : un lecteur d'ecran n'a
    // rien a annoncer d'une forme vide. C'est l'ecran qui annonce son
    // chargement, une seule fois.
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < widget.lignes; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == widget.lignes - 1 ? 0 : ecart,
              ),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: i == widget.lignes - 1
                    ? widget.fractionDerniere
                    : 1,
                child: _bloc(palette, metriques),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bloc(AppPalette palette, AppMetriques metriques) {
    return SizedBox(
      height: widget.hauteur,
      width: widget.largeur,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          DecoratedBox(
            // La surface enfoncee : c'est le plan des pistes et des zones en
            // attente de contenu. Aucun filet : un squelette n'est pas une
            // carte, c'est un trou.
            decoration: palette.surfaceSunken.decoration(
              borderRadius: AppRadius.arrondiEnfantDe(metriques.rayon),
            ),
          ),
          if (_reflet != null && !AppMouvement.mouvementReduit(context))
            ClipRRect(
              borderRadius: AppRadius.arrondiEnfantDe(metriques.rayon),
              child: RepaintBoundary(
                child: _Reflet(
                  boucle: _reflet!,
                  // Clair : la surface relevee (blanc) sur le creux. Sombre :
                  // la surface relevee y vaut presque le creux (#272734 contre
                  // #262534), le reflet serait invisible ; on prend l'encre
                  // claire du creux, a faible intensite, pour rester doux.
                  lumiere: Theme.of(context).brightness == Brightness.dark
                      ? palette.surfaceSunken.onBackground
                      : palette.surfaceRaised.background,
                  intensite: Theme.of(context).brightness == Brightness.dark
                      ? _intensiteSombre
                      : _intensiteClair,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// L'intensite du reflet en theme clair.
const double _intensiteClair = 0.85;

/// L'intensite du reflet en theme sombre : une encre claire, donc bien plus
/// faible, pour un reflet doux et non criard.
const double _intensiteSombre = 0.10;

/// Le reflet lent d'un bloc : une bande de lumiere qui traverse le bloc dans
/// le sens de lecture (miroir en arabe), en translation seule, courbe
/// lineaire ([AppMouvement.progressionIndeterminee]).
class _Reflet extends StatelessWidget {
  const _Reflet({
    required this.boucle,
    required this.lumiere,
    required this.intensite,
  });

  final Animation<double> boucle;
  final Color lumiere;

  /// L'opacite du coeur de la bande.
  final double intensite;

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) {
        final double largeur = c.maxWidth;
        final double bande = largeur / 2;
        final Widget lueur = SizedBox(
          width: bande,
          height: c.maxHeight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  lumiere.withValues(alpha: 0),
                  lumiere.withValues(alpha: intensite),
                  lumiere.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        );
        return AnimatedBuilder(
          animation: boucle,
          child: lueur,
          builder: (BuildContext _, Widget? enfant) {
            final double v = AppMouvement.progressionIndeterminee.transform(
              boucle.value,
            );
            final double x = -bande + v * (largeur + bande);
            return Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Transform.translate(
                  offset: Offset(rtl ? largeur - bande - x : x, 0),
                  child: enfant,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Le reflet lent du [Skeleton], pose sur n'importe quelle surface : la
/// couleur moyenne d'une image qui charge (IMAGES-CORRECTIF, directeur,
/// 16/11/2026 : « au moins un effet de chargement agreable pour permettre
/// d'attendre »). Meme effet, meme duree ([AppMouvement.refletSquelette]),
/// translation seule. **Sous mouvement reduit, aucun reflet** : [child] seul,
/// fixe. L'appelant retire le widget des que le contenu arrive ; rien ne
/// tourne apres.
class ReflecAttente extends StatefulWidget {
  /// Pose le reflet sur [child].
  const ReflecAttente({
    required this.child,
    required this.lumiere,
    super.key,
    this.intensite = 0.4,
  });

  /// La surface qui attend (la couleur moyenne).
  final Widget child;

  /// La couleur de la bande de lumiere.
  final Color lumiere;

  /// L'opacite du coeur de la bande.
  final double intensite;

  @override
  State<ReflecAttente> createState() => _EtatReflecAttente();
}

class _EtatReflecAttente extends State<ReflecAttente>
    with SingleTickerProviderStateMixin {
  AnimationController? _boucle;

  void _accorder() {
    if (AppMouvement.mouvementReduit(context)) {
      _boucle?.stop();
      return;
    }
    final AnimationController boucle = _boucle ??= AnimationController(
      vsync: this,
      duration: AppMouvement.refletSquelette,
    );
    if (!boucle.isAnimating) boucle.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _accorder();
  }

  @override
  void dispose() {
    _boucle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AnimationController? boucle = _boucle;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        if (boucle != null && !AppMouvement.mouvementReduit(context))
          ExcludeSemantics(
            child: ClipRect(
              child: RepaintBoundary(
                child: _Reflet(
                  boucle: boucle,
                  lumiere: widget.lumiere,
                  intensite: widget.intensite,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
