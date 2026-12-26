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

  /// La part de la largeur a parcourir pour tourner la page sans elan : celle
  /// des livres et du Coran.
  static const double seuilDistance = GesteDePage.part;

  /// L'elan (points par seconde) qui tourne la page meme sur un geste court.
  static const double seuilElan = 320;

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

  /// Vrai entre la sortie de la page et l'arrivee de la suivante.
  bool _enAttenteDeLaSuivante = false;
  Timer? _sansReponse;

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
        (d.primaryVelocity ?? 0).abs() < GlisserPage.seuilElan) {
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
    // La page suivante est arrivee : elle prend sa place, au centre, dans la
    // meme image (la page partie ne revient jamais).
    // Pendant la sortie, une page changee d'ailleurs (fleche, « Aller a »,
    // etat partage) annule la sortie sans appeler l'action.
    if (_enAttenteDeLaSuivante && ancien.cle != widget.cle) {
      _sortie++;
      _finAttente();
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
    _enAttenteDeLaSuivante = false;
  }

  @override
  bool prendre() {
    // Pendant la sortie, un nouveau doigt ne l'arrete pas.
    if (_enAttenteDeLaSuivante) return false;
    // Un geste pendant un retour le reprend la ou il est.
    _decalage.stop();
    _largeur = _boite.currentContext?.size?.width ?? 0;
    return true;
  }

  @override
  void suivre(double dx) {
    final double voulu = _decalage.value + dx * GlisserPage.suivi;
    // La page ne suit pas le doigt vers un cote ou il n'y a rien.
    final bool permis = _action(versLaDroite: voulu > 0) != null;
    _decalage.value = permis ? voulu.clamp(-_largeur, _largeur) : 0;
  }

  @override
  void lacher(double chemin, double vitesse) {
    if (!mounted) return;
    final double largeur = _largeur;
    final int cote = GesteDePage.tourne(
      chemin: chemin,
      vitesse: vitesse,
      largeur: largeur,
      elan: GlisserPage.seuilElan,
    );
    final VoidCallback? action = cote == 0
        ? null
        : _action(versLaDroite: cote > 0);
    if (action == null || largeur <= 0) {
      _revenir();
      return;
    }
    // Au-dela du seuil : la page continue dans le sens du geste jusqu'a
    // sortir, la feuille suivante arrive du cote oppose ; l'action n'est
    // appelee qu'une fois la page sortie. Mouvement reduit : tout de suite.
    _enAttenteDeLaSuivante = true;
    final int jeton = ++_sortie;
    final double cible = cote * largeur;
    _decalage
        .animateTo(
          cible,
          duration: AppMouvement.duree(context, AppMouvement.navigation),
          curve: AppMouvement.entree,
        )
        .whenCompleteOrCancel(() {
          if (!mounted || jeton != _sortie || !_enAttenteDeLaSuivante) return;
          action();
          if (widget.cle == null) {
            _finAttente();
            _decalage.value = 0;
            return;
          }
          // La suivante n'arrive pas (refus, coupure) : la page revient.
          _sansReponse = Timer(AppDelais.pageGlisseeSansReponse, () {
            if (!mounted || !_enAttenteDeLaSuivante) return;
            _finAttente();
            _revenir();
          });
        });
  }

  void _revenir() {
    if (_decalage.value == 0) return;
    _decalage.animateTo(
      0,
      duration: AppMouvement.duree(context, AppMouvement.navigation),
      curve: AppMouvement.entree,
    );
  }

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
