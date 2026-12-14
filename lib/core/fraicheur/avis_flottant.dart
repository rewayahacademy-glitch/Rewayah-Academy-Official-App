// PE-D8 (directeur, 19/11/2026 : « rien ne pousse la page ») : un avis
// general (nouvelle version, « Vous avez recu un nouveau message », « Cette
// classe n'existe plus ») flotte en haut de l'ecran, PAR-DESSUS le contenu.
// Il ne decale rien : un toucher vise sous lui ne rate plus sa cible.
//
// Contrat de navigation (20/11/2026) §1, surface « Avis » : flotte en haut,
// par-dessus, sur ordinateur comme au telephone. §4 : il se ferme par sa croix
// ou en le glissant vers le haut ; un avis court se retire aussi de lui-meme.
//
// Forme (directeur, 20/11/2026 : « le visuel ne respecte pas les elements des
// maquettes qu'on a valide, avec un petit message qui surgit du haut pour
// quelques secondes ») : une pilule large comme son texte, centree, un point
// d'accent ou une icone devant la phrase, ses actions dedans. FINITIONS-
// COQUILLE (12/12/2026) : sur la surface du theme, contour sur les quatre
// cotes, sans ombre, une seule ligne. Plus de carte pleine largeur
// ni de croix : un avis court part seul ; un avis qui reste porte sa croix.
//
// Mouvement : il tombe du haut par `AppMouvement.ressortAvis` (il depasse sa
// place de quelques points puis s'y pose) et repart vers le haut en
// accelerant ; sous « reduire les animations », seulement le fondu.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../widgets/bouton_icone.dart';

/// La couche des avis : [child] (toute l'application) et, par-dessus, en
/// haut, les [avis]. Rien ne prend de place dans la page.
class CoucheAvis extends StatefulWidget {
  /// Cree la couche.
  const CoucheAvis({required this.child, required this.avis, super.key});

  /// L'application.
  final Widget child;

  /// Les avis, de haut en bas ; chacun ne rend rien tant qu'il n'a rien a
  /// dire.
  final List<Widget> avis;

  /// La largeur la plus grande d'un avis (celle d'un formulaire) : sur
  /// ordinateur il ne barre pas tout l'ecran.
  static const double largeurMax = AppPage.largeurFormulaire;

  @override
  State<CoucheAvis> createState() => _CoucheAvisState();
}

class _CoucheAvisState extends State<CoucheAvis> {
  /// LOT 4 : le bas de la navigation du haut de la page (onglets du domaine),
  /// mesure par [RepereNavigationHaut] ; 0 sans navigation visible.
  final BasNavigationHaut _bas = BasNavigationHaut();

  /// FINITIONS2 : la hauteur de chaque avis a l'ecran, par message, pour la
  /// place qu'une page lui garde (`PlaceAvis`).
  final HauteursAvis _hauteurs = HauteursAvis();

  @override
  void dispose() {
    _bas.dispose();
    _hauteurs.dispose();
    super.dispose();
  }

  // LOT 4 : les ecrans savent que la couche est la (`LocalFeedback` y envoie
  // son message, CONTRAT-COMPORTEMENT §2). FINITIONS2 : la marque coiffe
  // aussi les avis, qui y mesurent leur hauteur.
  @override
  Widget build(BuildContext context) => PorteeAvis(
    bas: _bas,
    hauteurs: _hauteurs,
    child: Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: SafeArea(
            bottom: false,
            // LOT 4 (pilote, 14/12/2026 : l'avis « recouvre l'onglet ») : il
            // flotte toujours par-dessus le contenu, sans rien pousser, mais
            // sous la navigation du haut quand elle est a l'ecran.
            child: ValueListenableBuilder<double>(
              valueListenable: _bas,
              builder: (BuildContext contexte, double bas, Widget? avis) {
                final double haut = MediaQuery.paddingOf(contexte).top;
                return Padding(
                  padding: EdgeInsets.only(top: bas > haut ? bas - haut : 0),
                  child: avis,
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: CoucheAvis.largeurMax,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      // Chaque avis est large comme son texte, centre.
                      spacing: AppSpacing.sm,
                      children: widget.avis,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// FINITIONS2 (reste de la PR #960) : la hauteur de chaque avis a l'ecran,
/// par message. Une page qui pose l'avis de son geste sous ses controles du
/// haut lui garde cette place (`PlaceAvis`) : l'avis ne couvre alors aucune
/// ligne de sa liste.
class HauteursAvis extends ChangeNotifier {
  final Map<String, double> _hauteurs = <String, double>{};
  final Map<String, Object> _par = <String, Object>{};
  bool _libere = false;

  /// La hauteur de l'avis qui dit [message], ou `null` s'il n'est pas a
  /// l'ecran.
  double? de(String message) => _hauteurs[message];

  /// [par] mesure l'avis de [message] a [hauteur].
  void poser(Object par, String message, double hauteur) => _apres(() {
    if (_hauteurs[message] == hauteur && identical(_par[message], par)) {
      return;
    }
    _hauteurs[message] = hauteur;
    _par[message] = par;
    notifyListeners();
  });

  /// [par] quitte l'ecran : sa mesure ne compte plus (sauf si un autre avis
  /// du meme message l'a deja remplacee).
  void retirer(Object par, String message) => _apres(() {
    if (!identical(_par[message], par)) return;
    _hauteurs.remove(message);
    _par.remove(message);
    notifyListeners();
  });

  // Jamais pendant la mise en page : apres l'image.
  void _apres(VoidCallback action) {
    void faire() {
      if (!_libere) action();
    }

    final SchedulerPhase phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      faire();
    } else {
      SchedulerBinding.instance.addPostFrameCallback((Duration _) => faire());
    }
  }

  @override
  void dispose() {
    _libere = true;
    super.dispose();
  }
}

/// Mesure la hauteur de l'avis qui dit [message] dans la couche des avis
/// (`HauteursAvis`), sans changer sa taille ni sa place.
class MesureAvis extends SingleChildRenderObjectWidget {
  /// Cree la mesure.
  const MesureAvis({required this.message, super.child, super.key});

  /// Le message de l'avis mesure.
  final String message;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenduMesureAvis(message, PorteeAvis.hauteursDe(context));

  @override
  void updateRenderObject(BuildContext context, RenduMesureAvis renderObject) {
    renderObject.changer(message, PorteeAvis.hauteursDe(context));
  }
}

/// Le rendu de [MesureAvis] : la taille de l'enfant, inchangee.
class RenduMesureAvis extends RenderProxyBox {
  /// Cree le rendu.
  RenduMesureAvis(this._message, this._hauteurs);

  String _message;
  HauteursAvis? _hauteurs;

  /// Change le message ou la couche mesures.
  void changer(String message, HauteursAvis? hauteurs) {
    if (message == _message && identical(hauteurs, _hauteurs)) return;
    _hauteurs?.retirer(this, _message);
    _message = message;
    _hauteurs = hauteurs;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    _hauteurs?.poser(this, _message, size.height);
  }

  @override
  void detach() {
    _hauteurs?.retirer(this, _message);
    super.detach();
  }
}

/// Le bas de la navigation du haut : le plus bas des reperes a l'ecran (les
/// onglets du domaine, puis les controles du haut de la page, vue et filtres).
class BasNavigationHaut extends ValueNotifier<double> {
  /// Cree la mesure, a 0 (aucune navigation).
  BasNavigationHaut() : super(0);

  final Map<Object, double> _mesures = <Object, double>{};

  bool _libere = false;

  /// Pose [bas], mesure par [par] ; pendant la construction ou la mise en
  /// page (un repere qui part, un defilement corrige), apres l'image.
  void poser(Object par, double bas) => _apres(() {
    _mesures[par] = bas;
    _recalculer();
  });

  /// [par] s'en va : sa mesure ne compte plus.
  void liberer(Object par) => _apres(() {
    if (_mesures.remove(par) != null) _recalculer();
  });

  void _recalculer() {
    double plusBas = 0;
    for (final double b in _mesures.values) {
      if (b > plusBas) plusBas = b;
    }
    value = plusBas;
  }

  void _apres(VoidCallback action) {
    void faire() {
      if (!_libere) action();
    }

    final SchedulerPhase phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      faire();
    } else {
      SchedulerBinding.instance.addPostFrameCallback((Duration _) => faire());
    }
  }

  @override
  void dispose() {
    _libere = true;
    super.dispose();
  }
}

/// LOT 4 : marque la navigation du haut d'une page (les onglets du domaine)
/// ou ses controles du haut (vue, filtres) : l'avis se pose sous le plus bas
/// d'entre eux tant qu'il est a l'ecran, et remonte quand la page a defile ;
/// il ne couvre ainsi aucun controle de la page. Ne change ni la taille ni la
/// place de [child].
class RepereNavigationHaut extends StatefulWidget {
  /// Cree le repere.
  const RepereNavigationHaut({required this.child, super.key});

  /// La navigation.
  final Widget child;

  @override
  State<RepereNavigationHaut> createState() => _RepereNavigationHautState();
}

class _RepereNavigationHautState extends State<RepereNavigationHaut> {
  BasNavigationHaut? _bas;
  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bas = context.getInheritedWidgetOfExactType<PorteeAvis>()?.bas;
    final ScrollPosition? position = Scrollable.maybeOf(context)?.position;
    if (!identical(position, _position)) {
      _position?.removeListener(_mesurer);
      _position = position?..addListener(_mesurer);
    }
  }

  void _mesurer() {
    final BasNavigationHaut? bas = _bas;
    if (!mounted || bas == null) return;
    final RenderObject? objet = context.findRenderObject();
    if (objet is! RenderBox || !objet.attached || !objet.hasSize) return;
    final double y = objet.localToGlobal(Offset(0, objet.size.height)).dy;
    bas.poser(this, y < 0 ? 0 : y);
  }

  @override
  void dispose() {
    _position?.removeListener(_mesurer);
    final BasNavigationHaut? bas = _bas;
    bas?.liberer(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => _mesurer());
    return widget.child;
  }
}

/// L'entree et la sortie d'un avis : il tombe du haut, depasse sa place de
/// quelques points, s'y pose, puis repart vers le haut. [child] `null` : rien.
class PassageAvis extends StatelessWidget {
  /// Cree le passage.
  const PassageAvis({required this.child, super.key});

  /// L'avis a montrer (avec une cle propre a son message), ou `null`.
  final Widget? child;

  /// D'ou tombe l'avis, en hauteurs d'avis au-dessus de sa place.
  static const double _hauteurDeChute = 1.4;

  @override
  Widget build(BuildContext context) {
    final bool reduit = AppMouvement.mouvementReduit(context);
    return AnimatedSwitcher(
      duration: AppMouvement.avisEntree,
      reverseDuration: AppMouvement.deplacementSortie,
      // Les courbes sont posees ci-dessous, une par propriete.
      switchInCurve: AppMouvement.sansCourbe,
      switchOutCurve: AppMouvement.sansCourbe,
      layoutBuilder: (Widget? courant, List<Widget> precedents) => Stack(
        alignment: Alignment.topCenter,
        children: <Widget>[...precedents, ?courant],
      ),
      transitionBuilder: (Widget enfant, Animation<double> avancement) {
        final Widget fondu = FadeTransition(
          opacity: CurvedAnimation(
            parent: avancement,
            curve: AppMouvement.courbeFondu,
          ),
          child: enfant,
        );
        if (reduit) return fondu;
        return SlideTransition(
          position:
              Tween<Offset>(
                begin: const Offset(0, -_hauteurDeChute),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(
                  parent: avancement,
                  // Il tombe et rebondit.
                  curve: AppMouvement.ressortAvis,
                  // Au retour le controleur va de 1 a 0 : cette courbe le
                  // fait partir doucement puis filer vers le haut.
                  reverseCurve: AppMouvement.entree,
                ),
              ),
          child: fondu,
        );
      },
      child: child ?? const SizedBox.shrink(),
    );
  }
}

/// Un avis flottant : une pilule, un point d'accent (ou une icone), une
/// phrase et des actions facultatives. Il se ferme en le glissant vers le
/// haut, par Echap, ou par sa croix quand il en porte une ([croix]) ; il ne
/// recouvre qu'un petit morceau du haut de l'ecran.
class AvisFlottant extends StatefulWidget {
  /// Cree l'avis.
  const AvisFlottant({
    required this.message,
    required this.onFermer,
    this.icone,
    this.actions = const <Widget>[],
    this.croix = false,
    super.key,
  });

  /// Ce qui se passe, en une phrase.
  final String message;

  /// La fermeture (glissement vers le haut, Echap, croix).
  final VoidCallback onFermer;

  /// L'icone devant la phrase ; `null` : le point d'accent.
  final IconData? icone;

  /// Les actions, au bout de la phrase (« Mettre a jour », « Plus tard »).
  final List<Widget> actions;

  /// Vrai : l'avis porte une croix. A reserver a l'avis qui ne part pas seul
  /// et dont aucune action ne le ferme.
  final bool croix;

  /// La cle de la croix.
  static const Key cleFermer = ValueKey<String>('avis-flottant-fermer');

  /// La cle de la zone qui se glisse.
  static const Key cleGlisser = ValueKey<String>('avis-flottant-glisser');

  /// La cle de la pilule, pour les tests.
  static const Key clePilule = ValueKey<String>('avis-flottant-pilule');

  @override
  State<AvisFlottant> createState() => _EtatAvisFlottant();
}

class _EtatAvisFlottant extends State<AvisFlottant> {
  /// Vrai une fois glisse hors de l'ecran : il ne se redessine plus (un
  /// `Dismissible` parti ne doit pas rester dans l'arbre pendant la sortie).
  bool _parti = false;

  /// Vrai une fois ferme par Echap : un second appui ne ferme rien de plus.
  bool _fermeParEchap = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_touche);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_touche);
    super.dispose();
  }

  /// Contrat de navigation §9 : Echap ferme la surface du dessus ; l'avis
  /// est la couche la plus haute de l'application.
  bool _touche(KeyEvent evenement) {
    if (_parti || _fermeParEchap) return false;
    if (evenement is! KeyDownEvent ||
        evenement.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    _fermeParEchap = true;
    widget.onFermer();
    return true;
  }

  void _glisse() {
    setState(() => _parti = true);
    widget.onFermer();
  }

  @override
  Widget build(BuildContext context) {
    if (_parti) return const SizedBox.shrink();
    final ThemeData theme = Theme.of(context);
    final AppPalette palette = AppPalette.of(context);
    // FINITIONS-COQUILLE FIN-01 (directeur, 12/12/2026 : « cette barre est
    // moche actuellement, si la regler une fois regle son cas dans toute
    // l'app ») : la surface du theme (plus la pilule inverse), un contour
    // sur les quatre cotes a la place de l'ombre `niveau3`, une seule ligne
    // (icone + texte), jamais de « levre » (DECISION-ANTI-GENERIQUE).
    final TextStyle corps = palette.inkStrong.applyTo(
      theme.textTheme.bodyMedium ?? const TextStyle(),
    );
    final bool avecFin = widget.croix || widget.actions.isNotEmpty;
    return Dismissible(
      key: AvisFlottant.cleGlisser,
      direction: DismissDirection.up,
      movementDuration: AppMouvement.deplacementSortie,
      resizeDuration: null,
      onDismissed: (DismissDirection _) => _glisse(),
      child: Semantics(
        container: true,
        liveRegion: true,
        onDismiss: widget.onFermer,
        child: Container(
          key: AvisFlottant.clePilule,
          padding: EdgeInsetsDirectional.only(
            start: AppSpacing.lg,
            end: avecFin ? AppSpacing.xs : AppSpacing.lg,
            top: AppSpacing.xs,
            bottom: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: palette.surfaceRaised.background,
            borderRadius: AppRadius.arrondiLg,
            border: Border.fromBorderSide(palette.borderResting.asBorderSide()),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ExcludeSemantics(
                child: widget.icone == null
                    ? _PointAccent(encre: palette.inkAccent)
                    : IconTheme(
                        data: palette.inkAccent.asIconTheme(),
                        child: Icon(widget.icone),
                      ),
              ),
              Ecart.hMd,
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  // Sur un ecran etroit, le texte passe a la ligne et les
                  // actions passent dessous plutot que de deborder.
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    children: <Widget>[
                      // Le message entier, sur plusieurs lignes s'il le
                      // faut : un avis coupe ne dit plus ce qui est arrive
                      // (relecture du lot 4, 14/12/2026).
                      Text(widget.message, style: corps),
                      ...widget.actions,
                    ],
                  ),
                ),
              ),
              if (widget.croix)
                BoutonIcone(
                  key: AvisFlottant.cleFermer,
                  icone: AppIcons.fermer,
                  libelle: t.racine.avis.fermer,
                  infobulle: t.racine.avis.fermer,
                  onPress: widget.onFermer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le point d'accent devant la phrase : un disque plein, de l'encre d'accent
/// du theme de la pilule.
class _PointAccent extends StatelessWidget {
  const _PointAccent({required this.encre});

  final AppInkColor encre;

  static const double _diametre = AppSpacing.sm;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: _diametre,
    child: DecoratedBox(
      decoration: ShapeDecoration(
        // Un trait epais comme le rayon remplit le disque.
        shape: CircleBorder(side: encre.asBorderSide(width: _diametre / 2)),
      ),
    ),
  );
}

/// Marque la presence de la couche des avis (`CoucheAvis`) au-dessus d'un
/// ecran : `LocalFeedback` y envoie son message au lieu de le poser dans le
/// contenu. Absente (tests isoles, galerie), le retour reste a sa place.
class PorteeAvis extends InheritedWidget {
  /// Cree la marque.
  const PorteeAvis({required super.child, this.bas, this.hauteurs, super.key});

  /// Le bas de la navigation du haut (LOT 4, `RepereNavigationHaut`).
  final BasNavigationHaut? bas;

  /// La hauteur des avis a l'ecran (FINITIONS2, `PlaceAvis`).
  final HauteursAvis? hauteurs;

  /// Vrai si la couche des avis est au-dessus de [context].
  static bool presente(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PorteeAvis>() != null;

  /// La hauteur des avis de la couche au-dessus de [context], s'il y en a
  /// une.
  static HauteursAvis? hauteursDe(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PorteeAvis>()?.hauteurs;

  @override
  bool updateShouldNotify(PorteeAvis oldWidget) => false;
}
