// Constat de la salle, defaut S-1 : au telephone, l'enseignant ne pouvait pas
// tourner la page (ni fleche, ni geste). Tourner la page au doigt est le geste
// de tout lecteur (Quran.com, Tarteel, le lecteur de l'application hors salle)
// ; il manquait dans la salle.
//
// Le geste ne vaut que pour qui a le droit de tourner la page (les deux rappels
// viennent des actions de la salle : absents chez l'eleve) et tant qu'aucun
// outil n'est retenu : avec le Pointeur ou l'ecriture, le doigt montre ou
// ecrit, il ne tourne pas.
//
// La page suivait le doigt a 35 %, revenait au centre au lacher, puis la
// nouvelle page apparaissait d'un coup. Desormais : la page suit le doigt a 1:1
// ; lachee au-dela du seuil, elle continue de sortir dans le sens du geste
// pendant que la feuille suivante arrive du cote oppose, et ne revient jamais
// au centre avant le changement ; sous le seuil, elle revient a sa place.
// Mouvement reduit : le changement est immediat.
//
// Pilote, 26/12/2026 : la meme regle que dans les livres. Deux gestes coup sur
// coup, deux pages : un doigt qui arrive pendant que la page sort la tourne
// aussitot, et compte depuis la suivante, qui vient sous lui. Un geste court
// tourne au meme elan ([GesteDePage.elan]).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/mouvement/feuilletage.dart';
import '../../core/tc_outils/etat_outils.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/local_feedback.dart';

/// Tourne la page d'un glissement horizontal du doigt.
///
/// [droiteAGauche] dit le sens de lecture **du support**, pas celui de
/// l'interface : dans un mushaf, la page suivante est a gauche, on l'amene
/// donc en glissant le doigt vers la droite, que l'application soit en
/// francais ou en arabe. Un support qui se lit de gauche a droite inverse le
/// geste.
class GlisserPage extends ConsumerStatefulWidget {
  /// Cree la zone de glissement autour de [child].
  const GlisserPage({
    required this.child,
    required this.onPrecedente,
    required this.onSuivante,
    this.droiteAGauche = true,
    this.messageSansDroit,
    this.cle,
    this.papier,
    this.autour,
    super.key,
  });

  /// Ce qui entoure la page sans la suivre (ses fleches) : le doigt peut en
  /// partir. `null` : la page seule.
  final Widget Function(Widget page)? autour;

  /// L'identite de la page montree (son numero). Apres un tour, la page partie
  /// reste hors de la vue jusqu'a ce que [cle] change (la page suivante est la)
  /// ; sans changement dans [AppDelais.pageGlisseeSansReponse], elle revient.
  /// `null` : la page revient a sa place des que l'action est appelee.
  final Object? cle;

  /// La feuille qui arrive du cote oppose pendant le geste, a la taille et a la
  /// couleur de la page (jamais un trou ni du noir). `null` : rien n'est peint
  /// a sa place.
  final Widget? papier;

  /// Sans droit de tourner la page (l'eleve suit la page de la classe), un
  /// glissement ne tourne rien ; ce message le dit un court instant, au milieu
  /// de la page, au lieu de laisser croire a une panne. `null` : le geste
  /// n'existe pas.
  final String? messageSansDroit;

  /// La page.
  final Widget child;

  /// Va a la page precedente ; `null` au debut du support.
  final VoidCallback? onPrecedente;

  /// Va a la page suivante ; `null` a la fin du support.
  final VoidCallback? onSuivante;

  /// Le support se lit de droite a gauche (mushaf, livre de lecture arabe).
  final bool droiteAGauche;

  /// L'elan a partir duquel le glissement d'un eleve, meme court, dit que la page
  /// suit l'enseignant ; en dessous, c'est un toucher.
  static const double elanDuMessage = 320;

  /// La page suit le doigt a 1:1 (0,35 avant : la page freinait sous le doigt,
  /// puis revenait au centre avant de changer, « comme de l'elastique »).
  static const double suivi = 1;

  /// La cle de la page deplacee (tests : son decalage).
  static const Key clePage = ValueKey<String>('glisser-page-deplacee');

  /// La cle de la feuille qui arrive (tests).
  static const Key clePapier = ValueKey<String>('glisser-page-papier');

  /// Le message du glissement sans droit (tests).
  static const Key cleMessage = ValueKey<String>('glisser-page-sans-droit');

  @override
  ConsumerState<GlisserPage> createState() => _GlisserPageEtat();
}

class _GlisserPageEtat extends ConsumerState<GlisserPage>
    with SingleTickerProviderStateMixin, SousLeDoigt {
  /// Le decalage de la page, en points : suivi du doigt, puis anime.
  late final AnimationController _decalage = AnimationController.unbounded(
    vsync: this,
  );

  /// Le cote vers lequel la page tournee sort encore ; 0 : aucune. Son action
  /// part quand elle est sortie, ou des qu'un autre doigt arrive.
  int _sort = 0;

  /// Le cote par ou est partie la page tournee, tant que la suivante n'est pas
  /// la ; 0 : elle y est.
  int _partie = 0;
  Timer? _sansReponse;

  /// Vrai tant qu'un doigt tient la page.
  bool _tenue = false;

  /// Le jeton de la sortie en cours : une sortie annulee volontairement
  /// (page changee d'ailleurs, demontage) change le jeton, et sa fin
  /// n'appelle pas l'action (revue de #849 : sinon la classe avancait de
  /// deux pages).
  int _sortie = 0;

  /// Le message du glissement sans droit (rejoue d'un signe invisible).
  String? _message;
  bool _alterne = false;

  /// Le chemin du doigt pendant un glissement sans droit : un simple
  /// toucher (le geste de montrer les commandes) ne dit rien.
  double _parcours = 0;

  void _direSansDroit(DragEndDetails d) {
    final double parcours = _parcours.abs();
    _parcours = 0;
    if (parcours < 2 * AppSpacing.lg &&
        (d.primaryVelocity ?? 0).abs() < GlisserPage.elanDuMessage) {
      return;
    }
    _alterne = !_alterne;
    setState(
      () => _message = '${widget.messageSansDroit}${_alterne ? '\u200B' : ''}',
    );
  }

  /// La largeur de la page, lue pendant le geste (jamais pendant la
  /// construction : la taille n'y est pas encore connue).
  double _largeur = 0;
  final GlobalKey _boite = GlobalKey();

  /// Le rappel qu'un glissement de signe [versLaDroite] declenche.
  VoidCallback? _action({required bool versLaDroite}) =>
      versLaDroite == widget.droiteAGauche
      ? widget.onSuivante
      : widget.onPrecedente;

  @override
  void didUpdateWidget(GlisserPage ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.cle == widget.cle) return;
    if (_partie != 0) {
      // La page suivante est la : elle prend la place de la feuille qui
      // arrivait, dans la meme image. Au centre une fois l'autre sortie (la page
      // partie ne revient jamais) ; sous le doigt, s'il l'a rattrapee.
      final double la = _decalage.value - _partie * _largeur;
      _finAttente();
      _decalage.value = la;
      if (!_tenue) _revenir();
    } else if (_sort != 0) {
      // Pendant la sortie, une page changee d'ailleurs (fleche, « Aller a »,
      // etat partage) annule la sortie sans appeler l'action.
      _sortie++;
      _sort = 0;
      _decalage.value = 0;
    }
  }

  @override
  void dispose() {
    // L'arret du controleur termine la sortie en cours : sans action.
    _sortie++;
    _sansReponse?.cancel();
    _decalage.dispose();
    super.dispose();
  }

  void _finAttente() {
    _sansReponse?.cancel();
    _sansReponse = null;
    _partie = 0;
  }

  @override
  bool prendre() {
    _largeur = _boite.currentContext?.size?.width ?? 0;
    // La page sort encore : elle est tournee, et ce doigt compte depuis la
    // suivante. Un geste pendant un retour la reprend la ou elle est.
    if (_sort != 0) _demander();
    _decalage.stop();
    return _tenue = true;
  }

  @override
  void suivre(double dx) {
    // La place de la page que mene le doigt : la suivante, avant meme d'etre la,
    // est celle de la feuille qui arrive.
    final double centre = _partie * _largeur;
    final double voulu = _decalage.value - centre + dx * GlisserPage.suivi;
    // La page ne suit pas le doigt vers un cote ou il n'y a rien.
    final bool permis =
        _partie != 0 || _action(versLaDroite: voulu > 0) != null;
    _decalage.value = centre + (permis ? voulu.clamp(-_largeur, _largeur) : 0);
  }

  @override
  void lacher(double chemin, double vitesse) {
    _tenue = false;
    if (!mounted) return;
    // La page demandee n'est pas encore la : on ne tourne pas une page qu'on ne
    // voit pas. L'autre reste dehors.
    if (_partie != 0) {
      _aller(_partie * _largeur);
      return;
    }
    final int cote = GesteDePage.tourne(
      chemin: chemin,
      vitesse: vitesse,
      largeur: _largeur,
    );
    if (cote == 0 || _largeur <= 0 || _action(versLaDroite: cote > 0) == null) {
      _revenir();
      return;
    }
    // Au-dela du seuil : la page continue dans le sens du geste jusqu'a
    // sortir, la feuille suivante arrive du cote oppose ; l'action n'est
    // appelee qu'une fois la page sortie. Mouvement reduit : tout de suite.
    _sort = cote;
    final int jeton = ++_sortie;
    _aller(cote * _largeur).whenCompleteOrCancel(() {
      if (mounted && jeton == _sortie) _demander();
    });
  }

  /// La page est tournee : son action part, une seule fois.
  void _demander() {
    final int cote = _sort;
    _sort = 0;
    _sortie++;
    final VoidCallback? action = _action(versLaDroite: cote > 0);
    if (action == null) {
      _revenir();
      return;
    }
    action();
    if (widget.cle == null) {
      _decalage.value = 0;
      return;
    }
    _partie = cote;
    // La suivante n'arrive pas (refus, coupure) : la page revient.
    _sansReponse = Timer(AppDelais.pageGlisseeSansReponse, () {
      if (!mounted) return;
      _finAttente();
      if (!_tenue) _revenir();
    });
  }

  void _revenir() {
    if (_decalage.value != 0) _aller(0);
  }

  TickerFuture _aller(double la) => _decalage.animateTo(
    la,
    duration: AppMouvement.duree(context, AppMouvement.navigation),
    curve: AppMouvement.entree,
  );

  @override
  Widget build(BuildContext context) {
    final bool outilRetenu = ref.watch(
      etatOutilsProvider.select((EtatOutils e) => e.outilActif != null),
    );
    final bool actif =
        !outilRetenu &&
        (widget.onPrecedente != null || widget.onSuivante != null);
    // Avec ce qui l'entoure, l'arbre ne change pas quand on prend un outil : la
    // page garde son etat.
    if (!actif && widget.autour == null) {
      if (outilRetenu || widget.messageSansDroit == null) return widget.child;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (DragStartDetails _) => _parcours = 0,
        onHorizontalDragUpdate: (DragUpdateDetails d) =>
            _parcours += d.primaryDelta ?? 0,
        onHorizontalDragEnd: _direSansDroit,
        child: Stack(
          children: <Widget>[
            widget.child,
            PositionedDirectional(
              start: AppSpacing.lg,
              end: AppSpacing.lg,
              // Au milieu de la page : le glissement montre aussi les
              // commandes de l'appel (en haut et en bas), il ne les couvre
              // pas.
              top: 0,
              bottom: 0,
              child: Center(
                child: LocalFeedback(
                  key: GlisserPage.cleMessage,
                  message: _message,
                  nature: NatureAvis.information,
                  surPlace: true,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final Widget page = AnimatedBuilder(
      animation: _decalage,
      child: widget.child,
      builder: (BuildContext context, Widget? page) {
        final double d = _decalage.value;
        final double largeur = _largeur;
        return ClipRect(
          // La page et la feuille ne debordent jamais de la boite de la
          // page : on les voit glisser l'une contre l'autre, comme un
          // feuilletage, entre les fleches quand il y en a.
          clipBehavior: d == 0 ? Clip.none : Clip.hardEdge,
          child: Stack(
            key: _boite,
            clipBehavior: Clip.none,
            children: <Widget>[
              Transform.translate(
                key: GlisserPage.clePage,
                offset: Offset(d, 0),
                child: page,
              ),
              if (d != 0 && largeur > 0 && widget.papier != null)
                Positioned.fill(
                  child: Transform.translate(
                    key: GlisserPage.clePapier,
                    // Du cote oppose au geste.
                    offset: Offset(d - (d > 0 ? largeur : -largeur), 0),
                    child: IgnorePointer(child: widget.papier),
                  ),
                ),
            ],
          ),
        );
      },
    );
    return DoigtQuiGlisse(
      sous: () => actif ? this : null,
      souris: widget.autour == null,
      child: widget.autour?.call(page) ?? page,
    );
  }
}
