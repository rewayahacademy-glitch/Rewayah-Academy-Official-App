import 'dart:async';

import 'package:flutter/foundation.dart'
    show ValueListenable, kIsWeb, listEquals, visibleForTesting;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderOffstage, RenderProxyBox;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../mouvement/mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../widgets/pressable.dart';
import 'effacement_barre_basse.dart';

/// En Mode Accessibilite, les commandes de la salle et du lecteur du Coran sont
/// des icones seules, compactes, posees en bas **par-dessus** le contenu
/// (support partage, video, Mushaf), qui garde tout l'ecran.
///
/// Elles se masquent au bout de [delai] et reviennent d'une touche n'importe ou
/// sur l'ecran (le toucher n'est pas consomme : il atteint aussi le contenu) ou
/// des que l'une d'elles recoit le focus. Elles restent **toujours visibles**
/// quand le lecteur d'ecran (`MediaQuery.accessibleNavigation`) ou l'acces
/// clavier (`FocusHighlightMode.traditional`) est actif : aucun geste cache
/// pour Quitter.
///
/// Avec [effacerBarreBasse], la barre du bas de `NavShell` s'efface et revient
/// avec elles.
///
/// Ajouts sans copie : la souris qui bouge les revele (sans clic) et le survol
/// des commandes les retient ; [maintenir] les retient (panneau ouvert, erreur
/// critique) ; tant qu'un contact est pose, rien ne se masque ; [libelleEntree]
/// ouvre l'entree clavier nommee (« Commandes de l'appel ») ; [margeLecture]
/// reserve sous le contenu la hauteur mesuree des commandes, sans relayout
/// quand elles se masquent. Le clavier ne compte qu'apres une touche pressee
/// dans la zone, et plus quand la derniere interaction y est la souris (mode de
/// focus par defaut d'un bureau) : la barre se masque alors comme au toucher,
/// mais jamais tant qu'une commande a le focus.
class CommandesMasquables extends StatefulWidget {
  const CommandesMasquables({
    required this.contenu,
    required this.commandes,
    this.delai = delaiParDefaut,
    this.effacerBarreBasse = false,
    this.maintenir = false,
    this.margeLecture = false,
    this.libelleEntree,
    this.libelleAfficher,
    this.placeReservee = false,
    super.key,
  });

  /// Vrai : les commandes restent visibles.
  final bool maintenir;

  /// Vrai : le contenu s'arrete au-dessus des commandes ; elles ne couvrent
  /// rien, et leur masquage ne change ni la taille ni le repere du contenu. Si
  /// cette marge depasse [partMaxMarge] de la hauteur, les commandes se posent
  /// par-dessus (texte agrandi sur petit ecran).
  final bool margeLecture;

  /// Le nom de l'entree clavier des commandes, ou `null` : pas d'entree, le
  /// groupe n'est pas un arret du parcours.
  final String? libelleEntree;

  /// Le nom de l'action qui ramene les commandes masquees, seule action offerte
  /// au lecteur d'ecran tant qu'elles le sont ; `null` : aucune.
  final String? libelleAfficher;

  /// **SUPERPOS-1** (05/10/2026, decide par delegation : un element flottant
  /// ne reste jamais par-dessus un contenu a lire ; il prend sa place dans le
  /// flux, ou se ferme). Vrai (lecteur du Coran) : quand les commandes sont
  /// toujours visibles (lecteur d'ecran, clavier), elles ne se ferment
  /// jamais et passent SOUS le contenu, dans le flux, au lieu d'en recouvrir
  /// le bas. Au toucher, rien ne change : elles passent par-dessus puis se
  /// ferment (reuni par JONCTION-LIGNES-1 avec la version TB-2).
  final bool placeReservee;

  /// Vrai quand les commandes les plus proches sont visibles (vrai hors de
  /// toutes commandes masquables).
  static bool visiblesDe(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_VisibiliteCommandes>()
          ?.visibles ??
      true;

  /// Vrai tant qu'elles se voient, effacement compris.
  static bool _touchables(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_VisibiliteCommandes>()
          ?.touchables ??
      true;

  /// La part maximale de la hauteur que la marge de lecture peut prendre.
  static const double partMaxMarge = 1 / 3;

  /// La marge de lecture mesuree sous le contenu (0 sans marge, ou hors de
  /// [CommandesMasquables]) : un panneau du contenu (feuille du telephone)
  /// peut s'en servir pour garder sa hauteur au-dessus des commandes.
  static double margeDe(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MargeCommandes>()?.marge ?? 0;

  /// La hauteur du contenu que les commandes recouvrent quand elles se posent
  /// par-dessus (marge de lecture au-dela de [partMaxMarge], texte agrandi sur
  /// petit ecran) ; 0 quand la marge les loge, ou hors de
  /// [CommandesMasquables]. Un panneau maintenu ouvert sous des commandes
  /// retenues s'arrete au-dessus d'elles au lieu d'etre recouvert.
  static double recouvrementDe(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_MargeCommandes>()
          ?.recouvrement ??
      0;

  /// Vrai : la barre du bas de `NavShell` suit les commandes (effacee quand
  /// elles se masquent, revenue a la meme touche, toujours visible avec
  /// lecteur d'ecran ou clavier).
  final bool effacerBarreBasse;

  /// Le contenu qui garde l'ecran.
  final Widget contenu;

  /// La rangee de commandes, posee en bas.
  final Widget commandes;

  /// Le temps avant que les commandes se masquent.
  final Duration delai;

  /// Quelques secondes, comme le lecteur standard.
  static const Duration delaiParDefaut = Duration(seconds: 4);

  /// La cle de la zone des commandes (tests, captures).
  static const Key commandesKey = ValueKey<String>('commandes-masquables');

  /// La cle de l'entree clavier « Commandes de l'appel ».
  static const Key entreeKey = ValueKey<String>('commandes-masquables-entree');

  /// La cle du premier noeud « Afficher les commandes » pose sur une zone
  /// masquee ([ZoneCommandes]).
  static const Key zoneMasqueeKey = ValueKey<String>(
    'commandes-masquables-zone-masquee',
  );

  /// Force « sur le web » (vrai) ou « hors du web » (faux) dans un test ;
  /// `null` : la plateforme reelle ([kIsWeb]).
  @visibleForTesting
  static bool? debugWeb;

  /// Sur le web, le moteur met `accessibleNavigation` a vrai des que ses
  /// semantiques s'activent (`EngineSemantics.semanticsEnabled`, `web_ui`
  /// semantics.dart), et ne le remet jamais a faux. Au telephone, elles
  /// s'activent par un toucher au centre exact de l'ecran parmi les premiers
  /// gestes (placeholder « Enable accessibility » qui couvre tout l'ecran) ou
  /// par un service d'accessibilite du telephone : ce n'est pas la preuve d'un
  /// lecteur d'ecran. Sur le web, ce drapeau ne retient donc plus les
  /// commandes. Masquees, elles n'offrent aucune action (ni au doigt, ni au
  /// lecteur d'ecran) ; seule la zone, nommee [libelleAfficher], les ramene.
  static bool lecteurEcranRetient(BuildContext context) =>
      !(debugWeb ?? kIsWeb) &&
      MediaQuery.maybeAccessibleNavigationOf(context) == true;

  @override
  State<CommandesMasquables> createState() => _CommandesMasquablesState();
}

class _CommandesMasquablesState extends State<CommandesMasquables> {
  bool _visibles = true;

  /// Les zones des commandes masquables ([ZoneCommandes] : la barre, l'ile) et
  /// leurs rectangles, mesures apres le cadre.
  final Set<_ZoneCommandesState> _zones = <_ZoneCommandesState>{};
  List<Rect> _rectsZones = const <Rect>[];
  bool _mesurePrevue = false;

  /// La pile qui porte les noeuds des zones masquees (repere des mesures).
  final GlobalKey _cleBase = GlobalKey();

  /// La couche des commandes (repli quand aucune zone n'est marquee).
  final GlobalKey _cleCommandes = GlobalKey();

  void _ajouterZone(_ZoneCommandesState zone) {
    _zones.add(zone);
    _prevoirMesure();
  }

  void _retirerZone(_ZoneCommandesState zone) {
    _zones.remove(zone);
    _prevoirMesure();
  }

  void _prevoirMesure() {
    if (_mesurePrevue || widget.libelleAfficher == null) return;
    _mesurePrevue = true;
    SchedulerBinding.instance.addPostFrameCallback((_) => _mesurer());
  }

  static bool _horsScene(RenderObject boite, RenderObject base) {
    for (RenderObject? r = boite.parent; r != null && r != base; r = r.parent) {
      if (r is RenderOffstage && r.offstage) return true;
    }
    return false;
  }

  void _mesurer() {
    _mesurePrevue = false;
    if (!mounted) return;
    final RenderObject? base = _cleBase.currentContext?.findRenderObject();
    if (base is! RenderBox || !base.attached || !base.hasSize) return;
    Rect? rectDe(RenderObject? boite) {
      if (boite is! RenderBox || !boite.attached || !boite.hasSize) {
        return null;
      }
      if (boite.size.isEmpty || _horsScene(boite, base)) return null;
      return MatrixUtils.transformRect(
        boite.getTransformTo(base),
        Offset.zero & boite.size,
      );
    }

    final List<Rect> rects = <Rect>[
      for (final _ZoneCommandesState z in _zones) ?rectDe(z.boite),
    ];
    if (_zones.isEmpty) {
      final Rect? repli = rectDe(
        _cleCommandes.currentContext?.findRenderObject(),
      );
      if (repli != null) rects.add(repli);
    }
    if (!listEquals(rects, _rectsZones)) {
      setState(() => _rectsZones = rects);
    }
  }

  /// Le contenu garde son etat quand les commandes changent de place.
  final GlobalKey _cleContenu = GlobalKey();

  /// Les commandes ont fini de s'effacer. Tant qu'elles se voient encore, leurs
  /// boutons repondent, et le toucher annule l'effacement ; cachees tout a
  /// fait, elles ne recoivent plus rien (pilote, 25/12/2026 : « un bouton qu'on
  /// voit encore doit repondre »).
  bool _parties = false;

  /// Masque les commandes : elles s'effacent, puis [_surEffacees].
  void _masquer() => setState(() {
    _visibles = false;
    // Sans mouvement, elles disparaissent d'un coup.
    if (Mouvement.reduit(context)) _parties = true;
  });

  /// L'effacement (ou le retour) est fini.
  void _surEffacees() {
    if (mounted && !_visibles && !_parties) setState(() => _parties = true);
  }

  Timer? _minuteur;

  ControleurBarreBasse? _barre;

  /// Le dernier etat signale a la barre (evite les signaux repetes).
  bool _barreEffacee = false;

  /// Le lecteur n'efface la barre que tant qu'il est A L'ECRAN. Laisse dans un
  /// onglet quitte (la pile indexee des onglets le garde monte mais coupe ses
  /// animations : `TickerMode`), il la rend ; au retour sur l'onglet, il
  /// l'efface de nouveau si ses commandes sont masquees.
  ValueListenable<TickerModeData>? _scene;

  bool get _enScene => _scene?.value.enabled ?? true;

  void _surScene() => _synchroniserBarre(differe: true);

  /// Le pointeur survole les commandes.
  bool _survol = false;

  /// Le focus est dans les commandes (ou sur leur entree).
  bool _focusDedans = false;

  /// La derniere interaction dans la zone est un pointeur (souris ou doigt),
  /// pas le clavier. Vrai a l'entree : le parcours clavier ne compte qu'apres
  /// une touche pressee dans la zone ([_surTouche]). Sur un bureau ouvert a la
  /// souris, le mode de focus vaut deja `traditional` : sans cela, la barre ne
  /// se masquait jamais pour l'eleve qui regarde sans toucher la souris. Au
  /// clavier, la premiere touche la ramene et la garde (Quitter jamais masque
  /// au clavier).
  bool _pointeur = true;

  /// Les contacts poses (un trait, un zoom) : rien ne se masque.
  final Set<int> _contacts = <int>{};

  /// La derniere marge de lecture mesuree (transmise au contenu).
  double _marge = 0;

  /// La hauteur du contenu recouverte par les commandes posees par-dessus.
  double _recouvrement = 0;

  /// Une marge mesuree differente : transmise au cadre suivant (une fois
  /// a l'ouverture ou quand le texte change de taille, jamais au masquage).
  void _surMarge(double marge, double recouvrement) {
    if (marge == _marge && recouvrement == _recouvrement) return;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted && (marge != _marge || recouvrement != _recouvrement)) {
        setState(() {
          _marge = marge;
          _recouvrement = recouvrement;
        });
      }
    });
  }

  /// L'entree clavier « Commandes de l'appel ».
  final FocusNode _entree = FocusNode(debugLabel: 'commandes-de-l-appel');

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_surModeFocus);
    HardwareKeyboard.instance.addHandler(_surTouche);
    _entree.addListener(_surEntree);
    _armer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ValueListenable<TickerModeData> scene = TickerMode.getValuesNotifier(
      context,
    );
    if (!identical(scene, _scene)) {
      _scene?.removeListener(_surScene);
      _scene = scene..addListener(_surScene);
    }
    final ControleurBarreBasse? barre = widget.effacerBarreBasse
        ? EffacementBarreBasse.de(context)
        : null;
    if (!identical(barre, _barre)) {
      _signalerDiffere(_barre, effacee: false);
      _barre = barre;
      _barreEffacee = false;
    }
    // Lecteur d'ecran active pendant que tout est masque : tout revient.
    if (!_visibles && _toujoursVisibles(context)) {
      _visibles = true;
    }
    _synchroniserBarre(differe: true);
  }

  @override
  void didUpdateWidget(CommandesMasquables ancien) {
    super.didUpdateWidget(ancien);
    if (widget.maintenir == ancien.maintenir) return;
    if (widget.maintenir) {
      // Panneau ouvert, erreur critique : les commandes reviennent.
      if (!_visibles) {
        _visibles = true;
        _synchroniserBarre(differe: true);
      }
    } else {
      _armer();
    }
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    _scene?.removeListener(_surScene);
    FocusManager.instance.removeHighlightModeListener(_surModeFocus);
    HardwareKeyboard.instance.removeHandler(_surTouche);
    _entree
      ..removeListener(_surEntree)
      ..dispose();
    // La barre revient quand le lecteur se ferme ; differe : l'arbre est
    // verrouille pendant la fermeture.
    _signalerDiffere(_barre, effacee: false);
    super.dispose();
  }

  void _signalerDiffere(ControleurBarreBasse? barre, {required bool effacee}) {
    if (barre == null) return;
    SchedulerBinding.instance.addPostFrameCallback(
      (Duration _) => barre.signaler(effacee: effacee),
    );
  }

  /// Aligne la barre du bas sur les commandes.
  void _synchroniserBarre({bool differe = false}) {
    final ControleurBarreBasse? barre = _barre;
    if (barre == null) return;
    final bool effacee = !_visibles && _enScene;
    if (effacee == _barreEffacee) return;
    _barreEffacee = effacee;
    if (differe) {
      _signalerDiffere(barre, effacee: effacee);
    } else {
      barre.signaler(effacee: effacee);
    }
  }

  /// Le parcours clavier : mode de focus clavier, et le clavier est la
  /// derniere interaction dans la zone.
  bool get _clavier =>
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional &&
      !_pointeur;

  bool _toujoursVisibles(BuildContext context) =>
      CommandesMasquables.lecteurEcranRetient(context) ||
      _clavier ||
      widget.maintenir ||
      _survol ||
      _focusDedans;

  void _surModeFocus(FocusHighlightMode _) {
    if (mounted) _montrer();
  }

  /// Une touche du clavier : le parcours clavier reprend, les commandes
  /// reviennent. La touche n'est jamais consommee.
  bool _surTouche(KeyEvent evenement) {
    if (!mounted || evenement is! KeyDownEvent) return false;
    if (_pointeur) {
      // Reconstruit meme si les commandes sont deja visibles : avec
      // [CommandesMasquables.placeReservee], le parcours clavier les fait
      // passer sous le contenu.
      setState(() => _pointeur = false);
      _montrer();
    }
    return false;
  }

  void _surEntree() {
    if (mounted) setState(() {});
  }

  void _armer() {
    _minuteur?.cancel();
    _minuteur = Timer(widget.delai, () {
      if (!mounted || _toujoursVisibles(context) || _contacts.isNotEmpty) {
        return;
      }
      _masquer();
      _synchroniserBarre();
    });
  }

  void _montrer() {
    if (!_visibles) setState(() => _visibles = true);
    _synchroniserBarre();
    _armer();
  }

  /// Un contact pose n'importe ou : les commandes reviennent ; le contact n'est
  /// pas consomme. La cible du geste est fixee a son debut : un geste commence
  /// sous des commandes masquees ne les atteint jamais.
  void _surContact(PointerDownEvent evenement) {
    _pointeur = true;
    _contacts.add(evenement.pointer);
    _montrer();
  }

  /// Les contacts poses SUR une commande (bouton, vignette) : un toucher sur
  /// une commande ne l'efface pas (voir [MasqueAuToucher]).
  final Set<int> _surCommandes = <int>{};

  void _noterCommande(PointerDownEvent e) => _surCommandes.add(e.pointer);

  /// SALLE-1B (SPEC §0, directeur : « il faut faire en sorte qu'elle disparaisse
  /// au clique ») : un toucher sur le CONTENU efface les commandes tout de
  /// suite, au lieu de seulement les laisser disparaitre au delai. Jamais
  /// quand elles sont retenues (panneau ouvert, lecteur d'ecran, clavier).
  ///
  /// SALLE-UX-1216 (directeur, 16/12/2026, essai au telephone : « le toucher
  /// marche quelques minutes a l'arrivee, puis plus jamais ») : un toucher du
  /// doigt sur le contenu dit que la personne n'est ni au clavier ni dans les
  /// commandes. Le focus reste dans les commandes apres un bouton (Plus, une
  /// feuille refermee qui rend le focus) et le survol reste vrai si la sortie
  /// du pointeur ne vient jamais : ni l'un ni l'autre ne retient plus les
  /// commandes contre ce toucher. Le focus quitte les commandes ; le lecteur
  /// d'ecran et un panneau ouvert ([maintenir]) les retiennent toujours.
  void masquerParToucher({bool doigt = false}) {
    if (!mounted || !_visibles) return;
    if (doigt) {
      _pointeur = true;
      _survol = false;
      if (_focusDedans) {
        _focusDedans = false;
        final FocusNode? focus = FocusManager.instance.primaryFocus;
        if (focus != null && (focus == _entree || _entree.hasFocus)) {
          focus.unfocus();
        }
      }
    }
    if (_toujoursVisibles(context)) return;
    _masquer();
    _synchroniserBarre();
  }

  /// Fin du geste : le delai repart.
  void _surFinContact(PointerEvent evenement) {
    _contacts.remove(evenement.pointer);
    _surCommandes.remove(evenement.pointer);
    if (_contacts.isEmpty) _armer();
  }

  /// La souris bouge dans la zone, sans clic : les commandes reviennent.
  void _surSurvolZone(PointerHoverEvent _) {
    final bool clavier = _clavier;
    _pointeur = true;
    if (!_visibles || clavier) {
      _montrer();
    } else {
      _armer();
    }
  }

  void _surFocus(bool focus) {
    final bool avant = _focusDedans;
    _focusDedans = focus;
    if (focus) {
      _montrer();
    } else {
      if (avant) setState(() {});
      _armer();
    }
  }

  void _surEntreeSurvol(PointerEnterEvent _) {
    _survol = true;
    _montrer();
  }

  void _surSortieSurvol(PointerExitEvent _) {
    _survol = false;
    _armer();
  }

  @override
  Widget build(BuildContext context) {
    final bool toujours = _toujoursVisibles(context);
    final bool visibles = _visibles || toujours;
    if (widget.placeReservee && toujours) {
      // Jamais fermees : dans le flux, sous le contenu. Masquees d'ici, elles
      // disparaissent d'un coup, sans fondu : rien a toucher.
      _parties = true;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: KeyedSubtree(key: _cleContenu, child: widget.contenu),
          ),
          KeyedSubtree(
            key: CommandesMasquables.commandesKey,
            child: widget.commandes,
          ),
        ],
      );
    }
    // Remis a faux quand elles se peignent par-dessus le contenu, jamais au seul
    // rappel : sans ce cadre (onglet au second plan, retour du flux), elles
    // n'ont pas de fondu a finir et restent sans reponse.
    if (visibles) _parties = false;
    final bool touchables = !_parties;
    final String? libelleEntree = widget.libelleEntree;
    final String? libelleAfficher = widget.libelleAfficher;
    Widget commandes = KeyedSubtree(
      key: CommandesMasquables.commandesKey,
      child: widget.commandes,
    );
    if (libelleEntree != null) {
      // L'entree clavier : un arret du parcours qui porte le nom du groupe ;
      // l'anneau de focus du core entoure les commandes.
      final bool anneau =
          _entree.hasPrimaryFocus &&
          FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
      commandes = Semantics(
        key: CommandesMasquables.entreeKey,
        container: true,
        explicitChildNodes: true,
        label: libelleEntree,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            commandes,
            if (anneau)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.arrondiLg,
                      border: Border.fromBorderSide(
                        AppPalette.of(context).inkAccent
                            .asBorderSide(width: Pressable.epaisseurFocus),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    final Widget zoneCommandes = Focus(
      focusNode: libelleEntree == null ? null : _entree,
      canRequestFocus: libelleEntree != null,
      skipTraversal: libelleEntree == null,
      onFocusChange: _surFocus,
      child: MouseRegion(
        onEnter: _surEntreeSurvol,
        onExit: _surSortieSurvol,
        // S0.2d : la zone des commandes n'absorbe que ses commandes ; ses
        // parties vides laissent passer le toucher vers le contenu (la salle
        // au telephone pose ses surimpressions sur tout l'ecran).
        opaque: false,
        hitTestBehavior: HitTestBehavior.deferToChild,
        // Masquees, les commandes n'offrent AUCUNE action, ni au doigt ni au
        // lecteur d'ecran (sur le web, un vrai toucher devient l'action
        // semantique du noeud touche : un bouton cache agirait). Seules leurs
        // zones ([ZoneCommandes]) portent une action, qui les ramene : voir la
        // pile de [build].
        child: IgnorePointer(
          ignoring: !touchables,
          child: AnimatedOpacity(
            opacity: visibles ? 1 : 0,
            onEnd: _surEffacees,
            duration: Mouvement.reduit(context)
                ? Duration.zero
                : Mouvement.moyen,
            // Note les contacts qui tombent sur une commande (rien pour une
            // zone vide : `deferToChild`).
            child: Listener(
              onPointerDown: _noterCommande,
              child: _RegistreZones(
                etat: this,
                actif: true,
                child: KeyedSubtree(key: _cleCommandes, child: commandes),
              ),
            ),
          ),
        ),
      ),
    );
    if (libelleAfficher != null) _prevoirMesure();
    final Widget zone = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _surContact,
      onPointerUp: _surFinContact,
      onPointerCancel: _surFinContact,
      onPointerHover: _surSurvolZone,
      child: CustomMultiChildLayout(
        delegate: _DispositionCommandes(
          margeLecture: widget.margeLecture,
          onMarge: _surMarge,
        ),
        children: <Widget>[
          LayoutId(
            id: _Partie.contenu,
            child: _MargeCommandes(
              marge: _marge,
              recouvrement: _recouvrement,
              child: _VisibiliteCommandes(
                visibles: visibles,
                touchables: touchables,
                child: _RegistreZones(
                  etat: this,
                  actif: false,
                  child: KeyedSubtree(key: _cleContenu, child: widget.contenu),
                ),
              ),
            ),
          ),
          LayoutId(id: _Partie.commandes, child: zoneCommandes),
        ],
      ),
    );
    final bool noeuds = !touchables && libelleAfficher != null;
    // Masquees, une action par zone ([ZoneCommandes] : la barre, l'ile), bornee
    // a son rectangle. Hors de ces zones, le contenu (la page, les outils)
    // garde ses touchers et ses noeuds : sur le web, un noeud qui couvrait tout
    // l'ecran changeait chaque toucher bref en action semantique. Les noeuds
    // n'arretent aucun pointeur (une boite vide ne se touche pas).
    return Stack(
      key: _cleBase,
      fit: StackFit.passthrough,
      children: <Widget>[
        zone,
        if (noeuds)
          for (final (int i, Rect r) in _rectsZones.indexed)
            Positioned.fromRect(
              key: ValueKey<int>(i),
              rect: r,
              child: Semantics(
                key: i == 0 ? CommandesMasquables.zoneMasqueeKey : null,
                container: true,
                button: true,
                label: libelleAfficher,
                onTap: _montrer,
                child: const SizedBox.expand(),
              ),
            ),
      ],
    );
  }
}

/// Le registre des [ZoneCommandes]. [actif] : une zone posee dessous se masque
/// avec les commandes (la couche des commandes, une [MasqueAvecCommandes]) ;
/// faux dans le contenu et dans une zone deja marquee (une zone dans une zone
/// ne compte pas).
class _RegistreZones extends InheritedWidget {
  const _RegistreZones({
    required this.etat,
    required this.actif,
    required super.child,
  });

  final _CommandesMasquablesState etat;
  final bool actif;

  static _RegistreZones? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_RegistreZones>();

  @override
  bool updateShouldNotify(_RegistreZones ancien) =>
      ancien.etat != etat || ancien.actif != actif;
}

/// Une zone des commandes masquables (la barre de l'appel, l'ile). Quand les
/// commandes sont masquees, SA place, et elle seule, porte l'action qui les
/// ramene ([CommandesMasquables.libelleAfficher]). Hors d'une couche qui se
/// masque (la couche des commandes ou une [MasqueAvecCommandes]), elle ne fait
/// rien.
class ZoneCommandes extends StatefulWidget {
  /// Cree la zone autour de [child].
  const ZoneCommandes({required this.child, super.key});

  /// La barre, l'ile.
  final Widget child;

  @override
  State<ZoneCommandes> createState() => _ZoneCommandesState();
}

class _ZoneCommandesState extends State<ZoneCommandes> {
  final GlobalKey _cle = GlobalKey();
  _CommandesMasquablesState? _etat;

  RenderObject? get boite => _cle.currentContext?.findRenderObject();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final _RegistreZones? registre = _RegistreZones.de(context);
    final _CommandesMasquablesState? etat = registre != null && registre.actif
        ? registre.etat
        : null;
    if (etat != _etat) {
      _etat?._retirerZone(this);
      _etat = etat;
      etat?._ajouterZone(this);
    }
  }

  @override
  void dispose() {
    _etat?._retirerZone(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _CommandesMasquablesState? etat = _etat;
    final Widget enfant = _ZoneRendu(
      key: _cle,
      onChange: etat?._prevoirMesure,
      child: widget.child,
    );
    final _RegistreZones? registre = _RegistreZones.de(context);
    if (registre == null) return enfant;
    return _RegistreZones(etat: registre.etat, actif: false, child: enfant);
  }
}

/// Signale chaque mise en page et chaque peinture de la zone : sa place est
/// mesuree de nouveau apres le cadre.
class _ZoneRendu extends SingleChildRenderObjectWidget {
  const _ZoneRendu({required this.onChange, super.child, super.key});

  final VoidCallback? onChange;

  @override
  _RenduZone createRenderObject(BuildContext context) => _RenduZone(onChange);

  @override
  void updateRenderObject(BuildContext context, _RenduZone renderObject) {
    renderObject.onChange = onChange;
  }
}

class _RenduZone extends RenderProxyBox {
  _RenduZone(this.onChange);

  VoidCallback? onChange;

  @override
  void performLayout() {
    super.performLayout();
    onChange?.call();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    onChange?.call();
  }
}

enum _Partie { contenu, commandes }

/// La visibilite des commandes, lue par ce que le contenu pose en
/// surimpression et qui doit disparaitre avec elles
/// ([CommandesMasquables.visiblesDe], [MasqueAvecCommandes]).
class _VisibiliteCommandes extends InheritedWidget {
  const _VisibiliteCommandes({
    required this.visibles,
    required this.touchables,
    required super.child,
  });

  final bool visibles;

  /// Vrai tant qu'elles se voient encore, effacement compris.
  final bool touchables;

  @override
  bool updateShouldNotify(_VisibiliteCommandes ancien) =>
      ancien.visibles != visibles || ancien.touchables != touchables;
}

/// Standard des commandes d'appel : une surimpression du contenu (la palette du
/// tableau sur ordinateur) disparait et revient avec les commandes ; masquee,
/// elle ne recoit aucun toucher.
class MasqueAvecCommandes extends StatelessWidget {
  const MasqueAvecCommandes({
    required this.child,
    this.retenir = false,
    super.key,
  });

  final Widget child;

  /// Vrai : [child] reste visible meme commandes masquees, le temps que
  /// dure ce qu'il dit (SALLE-DECOMPTE-BARRE : le compte a rebours de la fin
  /// de seance, une information qui expire, ne se cache pas).
  final bool retenir;

  @override
  Widget build(BuildContext context) {
    final bool visibles = retenir || CommandesMasquables.visiblesDe(context);
    final bool touchables =
        visibles || CommandesMasquables._touchables(context);
    final _RegistreZones? registre = _RegistreZones.de(context);
    return IgnorePointer(
      ignoring: !touchables,
      child: AnimatedOpacity(
        opacity: visibles ? 1 : 0,
        duration: Mouvement.reduit(context) ? Duration.zero : Mouvement.moyen,
        // Une [ZoneCommandes] posee ici se masque avec les commandes. Retenue
        // visible (la fin de la seance), elle ne se masque pas : sa place ne
        // porte pas « Afficher les commandes de l'appel » (sur le web, la
        // toucher declencherait cette action).
        child: registre == null
            ? child
            : _RegistreZones(
                etat: registre.etat,
                actif: !retenir,
                child: child,
              ),
      ),
    );
  }
}

/// Le contenu garde l'ecran ; les commandes, posees en bas sur toute la
/// largeur, gardent leur hauteur naturelle. Avec la marge de lecture, le
/// contenu s'arrete au-dessus d'elles, visibles ou masquees (aucun
/// relayout au masquage).
class _DispositionCommandes extends MultiChildLayoutDelegate {
  _DispositionCommandes({required this.margeLecture, required this.onMarge});

  final bool margeLecture;
  final void Function(double marge, double recouvrement) onMarge;

  @override
  void performLayout(Size size) {
    final Size barre = layoutChild(
      _Partie.commandes,
      // Hauteur libre, comme un enfant pose en bas d'une pile : les
      // commandes gardent leur hauteur naturelle.
      BoxConstraints(minWidth: size.width, maxWidth: size.width),
    );
    positionChild(_Partie.commandes, Offset(0, size.height - barre.height));
    final double marge =
        margeLecture &&
            barre.height <= size.height * CommandesMasquables.partMaxMarge
        ? barre.height
        : 0;
    onMarge(marge, margeLecture ? barre.height - marge : 0);
    layoutChild(
      _Partie.contenu,
      BoxConstraints.tight(Size(size.width, size.height - marge)),
    );
    positionChild(_Partie.contenu, Offset.zero);
  }

  @override
  bool shouldRelayout(_DispositionCommandes ancien) =>
      ancien.margeLecture != margeLecture;
}

/// La marge de lecture mesuree, pour le contenu ([CommandesMasquables.margeDe]).
class _MargeCommandes extends InheritedWidget {
  const _MargeCommandes({
    required this.marge,
    required this.recouvrement,
    required super.child,
  });

  final double marge;
  final double recouvrement;

  @override
  bool updateShouldNotify(_MargeCommandes ancien) =>
      ancien.marge != marge || ancien.recouvrement != recouvrement;
}

/// Pose sur le contenu d'un [CommandesMasquables] : un TOUCHER bref (sans
/// glissement : tourner la page, pincer ne changent rien) fait disparaitre les
/// commandes visibles, tout de suite ; le toucher suivant les ramene. Sans
/// effet hors de [CommandesMasquables], ou quand [actif] est faux (le pointeur
/// de l'enseignant tient le toucher).
class MasqueAuToucher extends StatefulWidget {
  /// Cree la zone.
  const MasqueAuToucher({required this.child, this.actif = true, super.key});

  /// Le contenu touche.
  final Widget child;

  /// Faux : le toucher ne masque rien.
  final bool actif;

  @override
  State<MasqueAuToucher> createState() => _MasqueAuToucherState();
}

class _MasqueAuToucherState extends State<MasqueAuToucher> {
  int? _pointeur;
  Offset _depart = Offset.zero;
  bool _visibleAvant = false;
  int _contacts = 0;

  void _bas(PointerDownEvent e) {
    _contacts++;
    // Le premier doigt seulement (un pincement n'est pas un toucher), et
    // l'etat d'AVANT ce toucher (il fait revenir les commandes cachees).
    if (_contacts > 1) {
      _pointeur = null;
      return;
    }
    _pointeur = e.pointer;
    _depart = e.position;
    _visibleAvant = CommandesMasquables.visiblesDe(context);
  }

  void _haut(PointerUpEvent e) {
    _contacts = _contacts > 0 ? _contacts - 1 : 0;
    final bool bref =
        e.pointer == _pointeur && (e.position - _depart).distance <= kTouchSlop;
    _pointeur = null;
    if (!widget.actif || !_visibleAvant || !bref) return;
    final _CommandesMasquablesState? etat = context
        .findAncestorStateOfType<_CommandesMasquablesState>();
    // Un appui sur une commande attend sa reponse : effacer la barre la
    // cacherait (micro qui s'ouvre, attente du bouton).
    if (etat?._surCommandes.contains(e.pointer) ?? false) return;
    etat?.masquerParToucher(doigt: e.kind != PointerDeviceKind.mouse);
  }

  void _annule(PointerCancelEvent e) {
    _contacts = _contacts > 0 ? _contacts - 1 : 0;
    _pointeur = null;
    context
        .findAncestorStateOfType<_CommandesMasquablesState>()
        ?._surCommandes
        .remove(e.pointer);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _bas,
    onPointerUp: _haut,
    onPointerCancel: _annule,
    child: widget.child,
  );
}
