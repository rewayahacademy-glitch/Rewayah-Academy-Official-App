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
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../navigation/retour_ferme_feuille.dart' show EchapRecule;
import '../theme/app_color_pair.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../widgets/bouton_icone.dart';
import '../widgets/pressable.dart';
import 'ecran_garde.dart' show AvisLectureAncienne, LecturesAnciennes;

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
  /// Le bas de la barre du haut de l'application (la seance en direct hors
  /// de la salle), mesure par [RepereNavigationHaut] ; 0 sans barre.
  final BasNavigationHaut _bas = BasNavigationHaut();

  /// Les lectures anciennes des pages a l'ecran (`LectureAncienne`).
  final LecturesAnciennes _lectures = LecturesAnciennes();

  /// La hauteur que prend un avis qui reste ([PlaceDeLAvis]) ; 0 sans lui.
  final BasNavigationHaut _place = BasNavigationHaut();

  @override
  void dispose() {
    _lectures.dispose();
    _bas.dispose();
    _place.dispose();
    super.dispose();
  }

  // Les ecrans savent que la couche est la.
  @override
  Widget build(BuildContext context) => PorteeAvis(
    bas: _bas,
    place: _place,
    lectures: _lectures,
    child: Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ValueListenableBuilder<double>(
          valueListenable: _place,
          builder: (BuildContext contexte, double haut, Widget? page) =>
              AnimatedPadding(
                duration: AppMouvement.mouvementReduit(contexte)
                    ? Duration.zero
                    : AppMouvement.deplacementSortie,
                curve: AppMouvement.courbeFondu,
                padding: EdgeInsets.only(top: haut),
                child: page,
              ),
          child: widget.child,
        ),
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          child: SafeArea(
            bottom: false,
            // L'avis est TOUJOURS en haut de l'ecran, a la meme place sur
            // chaque page, au telephone comme sur ordinateur ; il ne descend
            // que sous la barre du haut de l'application quand elle est la (la
            // seance en direct hors de la salle), jamais sous un controle d'une
            // page.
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
                      children: <Widget>[
                        ...widget.avis,
                        AvisLectureAncienne(lectures: _lectures),
                      ],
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

/// Le bas de la barre du haut de l'application : le plus bas des reperes a
/// l'ecran. Seule une barre de l'application en pose un (la seance en direct
/// hors de la salle) ; une page n'en pose jamais.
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

/// Marque une barre du haut de l'APPLICATION (la seance en direct hors de la
/// salle) : l'avis se pose juste sous elle. Ne change ni la taille ni la
/// place de [child].
///
/// MISE-A-JOUR-SILENCIEUSE (15/12/2026) : jamais dans une page. Du 13 au
/// 15/12/2026 (LOT 4, puis LOT 4 quater `8d4ea7128`), les onglets du domaine
/// et les controles du haut des pages Inscriptions et Demandes de creneaux en
/// portaient un ; la couche prenait le plus bas de TOUS les reperes montes,
/// y compris ceux d'une page restee sous une autre (le dossier ouvert par
/// `push` par-dessus la liste) : au telephone, l'avis du dossier tombait sous
/// la recherche et les filtres invisibles de la liste, vers 28 % de la
/// hauteur de l'ecran. Un repere d'une route qui n'est plus au premier plan
/// ne compte plus.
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

  /// Faux quand la route du repere est recouverte par une autre.
  bool _auPremierPlan = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bas = context.getInheritedWidgetOfExactType<PorteeAvis>()?.bas;
    // Relu (puis remesure par `build`) quand la route passe au premier plan
    // ou le quitte.
    _auPremierPlan = ModalRoute.of(context)?.isCurrent ?? true;
    final ScrollPosition? position = Scrollable.maybeOf(context)?.position;
    if (!identical(position, _position)) {
      _position?.removeListener(_mesurer);
      _position = position?..addListener(_mesurer);
    }
  }

  void _mesurer() {
    final BasNavigationHaut? bas = _bas;
    if (!mounted || bas == null) return;
    // Une route recouverte (une page ouverte par-dessus) ne place plus
    // l'avis : seul le premier plan compte.
    if (!_auPremierPlan) {
      bas.liberer(this);
      return;
    }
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

/// Un avis qui reste a l'ecran : la page descend de sa hauteur, une fois, et rien
/// d'elle n'est couvert. Les avis courts, eux, flottent par-dessus (PE-D8).
class PlaceDeLAvis extends StatefulWidget {
  /// Cree la place de [child].
  const PlaceDeLAvis({required this.child, super.key});

  /// L'avis.
  final Widget child;

  @override
  State<PlaceDeLAvis> createState() => _PlaceDeLAvisState();
}

class _PlaceDeLAvisState extends State<PlaceDeLAvis> {
  BasNavigationHaut? _place;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _place = context.getInheritedWidgetOfExactType<PorteeAvis>()?.place;
  }

  void _mesurer() {
    final RenderObject? objet = mounted ? context.findRenderObject() : null;
    if (objet is! RenderBox || !objet.hasSize) return;
    _place?.poser(this, objet.size.height + 2 * AppSpacing.sm);
  }

  @override
  void dispose() {
    _place?.liberer(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => _mesurer());
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (SizeChangedLayoutNotification _) {
        WidgetsBinding.instance.addPostFrameCallback(
          (Duration _) => _mesurer(),
        );
        return true;
      },
      child: SizeChangedLayoutNotifier(child: widget.child),
    );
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
    this.onToucher,
    super.key,
  });

  /// Ce qui se passe, en une phrase.
  final String message;

  /// Le toucher de l'avis, qui mene a ce qu'il annonce ; `null` : il se lit
  /// seulement.
  final VoidCallback? onToucher;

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

  bool _touche(KeyEvent evenement) {
    if (_parti || _fermeParEchap) return false;
    if (evenement is! KeyDownEvent ||
        evenement.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    _fermeParEchap = true;
    // L'avis a pris cet appui ; la page dessous ne recule pas.
    EchapRecule.prendre(evenement);
    widget.onFermer();
    return true;
  }

  void _glisse() {
    setState(() => _parti = true);
    widget.onFermer();
  }

  /// L'avis entier se touche quand il mene quelque part.
  Widget _touchable(Widget pilule) => widget.onToucher == null
      ? pilule
      : Pressable(
          onPress: widget.onToucher,
          arrondiFocus: AppRadius.arrondiLg,
          child: pilule,
        );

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
        child: _touchable(
          Container(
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
              border: Border.fromBorderSide(
                palette.borderResting.asBorderSide(),
              ),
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
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    // Sur un ecran etroit, le texte passe a la ligne et les
                    // actions passent dessous plutot que de deborder.
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      children: <Widget>[
                        // Le message entier, sur plusieurs lignes s'il le faut :
                        // un avis coupe ne dit plus ce qui est arrive.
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
  const PorteeAvis({
    required super.child,
    this.bas,
    this.place,
    this.lectures,
    super.key,
  });

  /// Le bas de la barre du haut de l'application (`RepereNavigationHaut`).
  final BasNavigationHaut? bas;

  /// La place prise en haut par un avis qui reste ([PlaceDeLAvis]).
  final BasNavigationHaut? place;

  /// Les lectures anciennes des pages (`LectureAncienne`).
  final LecturesAnciennes? lectures;

  /// Ou une page dit que sa lecture est ancienne ; `null` sans couche.
  static LecturesAnciennes? lecturesDe(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PorteeAvis>()?.lectures;

  /// Vrai si la couche des avis est au-dessus de [context].
  static bool presente(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PorteeAvis>() != null;

  @override
  bool updateShouldNotify(PorteeAvis oldWidget) => false;
}
