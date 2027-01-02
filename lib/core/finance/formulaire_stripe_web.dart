import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_gabarit.dart';
import 'formulaire_paiement.dart';

/// Stripe.js, version alignee sur l'API du serveur (`npm:stripe@22.6.2`,
/// `2026-08-26.dahlia`). Stripe exige qu'il soit charge depuis js.stripe.com,
/// jamais copie ni empaquete (conformite PCI).
const String _scriptStripe = 'https://js.stripe.com/dahlia/stripe.js';

/// Le delai au-dela duquel Stripe.js est tenu pour injoignable.
const Duration _delaiChargement = Duration(seconds: 20);

Future<void>? _chargement;

/// Charge Stripe.js en avance (ouverture de la recharge), sans attendre ni rien
/// dire ; le formulaire le retrouvera deja la. Un echec se retente a
/// l'ouverture du formulaire, qui le dit alors.
void prechargerStripe() {
  unawaited(_chargerStripe().then<void>((_) {}, onError: (Object _) {}));
}

/// Charge Stripe.js une seule fois ; un echec se retente au prochain appel.
Future<void> _chargerStripe() {
  if (globalContext.has('Stripe')) return Future<void>.value();
  return _chargement ??= _injecter().catchError((Object e, StackTrace pile) {
    _chargement = null;
    Error.throwWithStackTrace(e, pile);
  });
}

Future<void> _injecter() {
  final Completer<void> fini = Completer<void>();
  final JSObject document = globalContext['document']! as JSObject;
  final JSObject script =
      document.callMethod<JSObject>('createElement'.toJS, 'script'.toJS)
        ..['src'] = _scriptStripe.toJS
        ..['async'] = true.toJS;
  script
    ..callMethod<JSAny?>(
      'addEventListener'.toJS,
      'load'.toJS,
      ((JSAny _) {
        if (!fini.isCompleted) fini.complete();
      }).toJS,
    )
    ..callMethod<JSAny?>(
      'addEventListener'.toJS,
      'error'.toJS,
      ((JSAny _) {
        if (!fini.isCompleted) {
          fini.completeError(StateError('Stripe.js injoignable'));
        }
      }).toJS,
    );
  (document['head']! as JSObject).callMethod<JSAny?>(
    'appendChild'.toJS,
    script,
  );
  return fini.future.timeout(_delaiChargement);
}

/// Le formulaire de Stripe, dans une page de l'application qui defile
/// d'elle-meme.
///
/// Pourquoi une page du navigateur et non un cadre dans l'arbre Flutter : le
/// moteur de Flutter ne recoit ni la molette ni le doigt poses sur le cadre
/// de Stripe ; un formulaire plus haut que l'ecran y laissait le bouton de
/// paiement hors d'atteinte (banc E2E du 01/11/2026). Ici, la page de
/// paiement est un element natif plein ecran dont le defilement est celui de
/// la page : une seule barre, celle de la page (DECISION-DEFILEMENT-2026-11-01),
/// la meme adresse, sans quitter l'application. Le retour du navigateur ferme
/// l'ecran, donc cette page.
///
/// WEB-BUREAU (c), repris par LINK-CHOIX (garde-cap, 06/11/2026) : la sortie
/// est en haut et reste visible quand la page defile, la touche Echap sort
/// aussi ; a partir de 1200 px, deux colonnes comme la connexion (le texte a
/// gauche, le formulaire a droite). La page couvre la zone de contenu de la
/// route, jamais la barre laterale du role (DEFINITION-PAGE-ORDINATEUR B1,
/// B9) : un clic dans la barre change de route et ferme la page.
///
/// LINK-CHOIX (directeur, 06/11/2026 : « donner le choix aux users ») : les
/// boutons de Link et des portefeuilles en haut (Express Checkout Element),
/// puis la carte (Payment Element) et le bouton « Payer » ; aucune adresse
/// n'est donnee a Stripe avant le paiement. PAIEMENT-UNIFIE P3 (23/11/2026) :
/// c'est la seule forme ; le formulaire complet (`embedded_page`) est retire.
class FormulaireStripe extends StatefulWidget {
  /// Cree le formulaire.
  const FormulaireStripe({
    required this.formulaire,
    required this.onTermine,
    required this.onIncertain,
    required this.onEnvoi,
    required this.onEchec,
    required this.onRevenir,
    required this.titre,
    required this.resume,
    required this.libelleRetour,
    required this.rassurance,
    required this.libellePayer,
    required this.libellePayerMontant,
    required this.libelleFermer,
    required this.libelleChargement,
    required this.libelleConfirmation,
    required this.libelleOuCarte,
    required this.libelleEnCours,
    required this.libelleRefus,
    required this.libelleTotal,
    required this.libelleEnvoiImpossible,
    this.onSignaler,
    super.key,
  });

  /// La session a payer.
  final FormulairePaiement formulaire;

  /// Le paiement est passe dans le formulaire : la page relit l'etat.
  final VoidCallback onTermine;

  /// La demande de paiement est partie, sa reponse manque : la page relit
  /// l'etat, sans rien affirmer.
  final VoidCallback onIncertain;

  /// Ou en est la demande de paiement ([EtatEnvoi]).
  final ValueChanged<EtatEnvoi> onEnvoi;

  /// Le formulaire n'a pas pu se monter.
  final VoidCallback onEchec;

  /// Revenir aux soldes sans payer.
  final VoidCallback onRevenir;

  /// Le titre, deja traduit.
  final String titre;

  /// Ce qui est paye (combien, pour qui, quel mois), ou `null` apres un
  /// rechargement : le total de Stripe se montre alors seul.
  final ResumePaiement? resume;

  /// « Payer 55 $ », « Fermer » (la croix), l'attente du formulaire, et ce qui
  /// se lit pendant la confirmation, deja traduits.
  final String Function(String montant) libellePayerMontant;
  final String libelleFermer;
  final String libelleChargement;
  final String libelleConfirmation;

  /// La sortie, deja traduite.
  final String libelleRetour;

  /// La ligne sous le formulaire (le paiement est traite par Stripe ; Rewayah
  /// ne voit ni ne garde le numero de carte), deja traduite.
  final String rassurance;

  /// Le bouton de paiement par carte, la ligne entre les boutons et la carte,
  /// l'etat pendant le paiement et le refus, traduits.
  final String libellePayer;
  final String libelleOuCarte;
  final String libelleEnCours;
  final String libelleRefus;

  /// « Total a payer », pose devant le total que Stripe rend pour la session
  /// (le meme, au centime, que celui de la commande), et la phrase d'un envoi
  /// impossible (une erreur du formulaire, jamais un refus de la carte), deja
  /// traduits.
  final String libelleTotal;
  final String libelleEnvoiImpossible;

  /// Une erreur du formulaire (session illisible, confirmation levee par
  /// Stripe.js) est signalee au serveur, qui la journalise : sans cela, la
  /// cause d'un paiement qui n'aboutit pas reste invisible. Jamais une donnee
  /// de carte : l'etape et le message de Stripe.js seulement.
  final void Function(String etape, String message)? onSignaler;

  @override
  State<FormulaireStripe> createState() => _FormulaireStripeState();
}

class _FormulaireStripeState extends State<FormulaireStripe>
    with WidgetsBindingObserver {
  JSObject? _checkout;

  /// Les actions de la session, chargees une seule fois ; le total s'y lit
  /// avant toute confirmation (exigence de Stripe.js : `confirm` leve une
  /// erreur tant que la page n'a pas lu `total.total.amount`).
  Future<JSObject>? _actions;
  JSObject? _page;
  JSObject? _style;
  JSFunction? _echap;

  /// Les pages qui portent ce formulaire, de la sienne a la racine : une feuille
  /// ou une page ouverte par-dessus passe devant lui.
  final List<ModalRoute<Object?>> _routes = <ModalRoute<Object?>>[];
  bool _couvert = false;
  bool _ferme = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) unawaited(_ouvrir());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routes.clear();
    ModalRoute<Object?>? route = ModalRoute.of(context);
    while (route != null) {
      _routes.add(route);
      final BuildContext? parent = route.navigator?.context;
      route = parent == null ? null : ModalRoute.of(parent);
    }
  }

  /// Le formulaire vit au-dessus du dessin de Flutter : sans cela, un menu ou
  /// une feuille s'ouvrirait dessous, invisible. Relu a chaque image dessinee
  /// (ouvrir ou fermer une feuille en dessine une).
  void _suivreCeQuiCouvre() {
    if (_ferme) return;
    final bool couvert = _routes.any((ModalRoute<Object?> r) => !r.isCurrent);
    if (couvert != _couvert) {
      _couvert = couvert;
      final JSObject? page = _page;
      if (page != null) {
        (page['style']! as JSObject)['cssText'] = _styleCadre(
          couleursFormulairePaiement(),
        ).toJS;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (Duration _) => _suivreCeQuiCouvre(),
    );
  }

  static String _css(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static JSObject get _document => globalContext['document']! as JSObject;

  static JSObject _element(String balise, String style, [String? texte]) {
    final JSObject e = _document.callMethod<JSObject>(
      'createElement'.toJS,
      balise.toJS,
    );
    (e['style']! as JSObject)['cssText'] = style.toJS;
    if (texte != null) e['textContent'] = texte.toJS;
    return e;
  }

  static void _ajouter(JSObject parent, List<JSObject> enfants) {
    for (final JSObject e in enfants) {
      parent.callMethod<JSAny?>('appendChild'.toJS, e);
    }
  }

  static double _maintenant() => (globalContext['performance']! as JSObject)
      .callMethod<JSNumber>('now'.toJS)
      .toDartDouble;

  /// La zone de contenu de la route : celle du navigateur qui la porte (dans
  /// la coquille du role, la barre laterale reste a cote), en pixels CSS.
  ///
  /// La page est tenue par ses quatre BORDS, jamais par une hauteur : quand le
  /// clavier s'ouvre dans le formulaire de Stripe, la vue de Flutter se reduit
  /// a la partie visible, alors que le navigateur garde sa page entiere et la
  /// remonte. Une hauteur recopiee de Flutter laissait donc voir l'application
  /// sous la page, un aplat gris par-dessus « Payer » (directeur, 24/12/2026).
  String _cadre() {
    final RenderObject? boite = Navigator.maybeOf(context)?.context
        .findRenderObject();
    if (boite is! RenderBox || !boite.hasSize) return 'inset:0;';
    final Offset o = boite.localToGlobal(Offset.zero);
    final Size vue =
        View.of(context).physicalSize / View.of(context).devicePixelRatio;
    final double droite = math.max(0, vue.width - o.dx - boite.size.width);
    final double bas = math.max(0, vue.height - o.dy - boite.size.height);
    return 'left:${o.dx}px;top:${o.dy}px;right:${droite}px;bottom:${bas}px;';
  }

  /// La hauteur que le clavier couvre : la page du navigateur moins sa partie
  /// visible, agrandissement au doigt compris. Zero sans clavier.
  static double _clavier() {
    final JSAny? visible = globalContext['visualViewport'];
    if (visible.isUndefinedOrNull) return 0;
    double lire(JSObject o, String nom) => (o[nom]! as JSNumber).toDartDouble;
    final JSObject vue = visible! as JSObject;
    final JSObject racine = _document['documentElement']! as JSObject;
    // Page agrandie au doigt : la partie visible se mesure en pixels agrandis,
    // on la ramene a la taille de la page.
    final double montree = lire(vue, 'height') * lire(vue, 'scale');
    return math.max(
      0,
      (lire(racine, 'clientHeight') - montree).roundToDouble(),
    );
  }

  String _styleCadre(ColorScheme couleurs) =>
      'position:fixed;${_cadre()}z-index:2147483000;overflow-y:auto;'
      '-webkit-overflow-scrolling:touch;overscroll-behavior:contain;'
      // La place du clavier, sous le formulaire : « Payer » remonte au-dessus.
      'box-sizing:border-box;padding-bottom:${_clavier()}px;'
      'background:${_css(couleurs.surface)};'
      'color:${_css(couleurs.onSurface)};font-family:$_police;'
      '${_couvert ? 'visibility:hidden;' : ''}';

  /// Les polices de l'application, puis celles de l'appareil.
  static const String _police =
      '"Rwy Corps","Rwy Arabe",system-ui,-apple-system,"Segoe UI",Roboto,'
      'sans-serif';

  @override
  void didChangeMetrics() {
    // La fenetre change de taille ou le clavier s'ouvre : la page suit la zone
    // de contenu et laisse la place du clavier.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final JSObject? page = _page;
      if (page == null || !mounted) return;
      (page['style']! as JSObject)['cssText'] = _styleCadre(
        couleursFormulairePaiement(),
      ).toJS;
    });
  }

  void _revenir() {
    if (_ferme) return;
    // Un paiement en route n'est pas « sans payer » : on sort quand meme, vers
    // l'etat du paiement, qui dit de ne pas payer une seconde fois.
    if (_enCours) {
      _quitterVers(widget.onIncertain);
    } else {
      widget.onRevenir();
    }
  }

  Future<void> _ouvrir() async {
    final double debut = _maintenant();
    // Le fond clair du formulaire, dans tous les themes ; le serveur a donne le
    // meme fond au formulaire de Stripe (plus de cadre).
    final ColorScheme couleurs = couleursFormulairePaiement();
    final bool droiteAGauche = Directionality.of(context) == TextDirection.rtl;
    final String langue = Localizations.localeOf(context).languageCode;

    // Les deux colonnes a partir de 1200 px : une regle de la page seule,
    // nommee pour ne rien toucher d'autre.
    final JSObject style = _element('style', '')
      ..['textContent'] =
          // Au telephone, une colonne : le montant et pour qui, la carte, puis
          // la ligne rassurante sous le formulaire.
          '@font-face{font-family:"Rwy Corps";font-weight:200 800;'
                  'font-display:swap;src:url("assets/assets/fonts/'
                  'PlusJakartaSans-Variable.ttf");}'
                  '@font-face{font-family:"Rwy Titre";font-weight:100 1000;'
                  'font-display:swap;src:url("assets/assets/fonts/'
                  'DMSans-Variable.ttf");}'
                  '@font-face{font-family:"Rwy Arabe";font-weight:100 900;'
                  'font-display:swap;unicode-range:U+0600-06FF,U+0750-077F,'
                  'U+FB50-FDFF,U+FE70-FEFF;src:url("assets/assets/fonts/'
                  'NotoSansArabic-Variable.ttf");}'
                  '.rwy-paiement-grille{display:grid;grid-template-columns:minmax(0,1fr);'
                  'max-width:640px;margin:0 auto;}'
                  '.rwy-paiement-texte{display:contents;}'
                  '.rwy-paiement-zone{order:2;margin-top:24px;}'
                  '.rwy-paiement-rassurance{order:3;}'
                  '@media (min-width:${AppGabarit.seuilDesktop.round()}px){'
                  '.rwy-paiement-grille{grid-template-columns:minmax(0,5fr) '
                  'minmax(0,7fr);gap:48px;max-width:1120px;align-items:start;}'
                  '.rwy-paiement-texte{display:block;position:sticky;top:96px;}'
                  '.rwy-paiement-zone{order:0;margin-top:0;}}'
                  '.rwy-paiement-retour:focus-visible,.rwy-paiement-fermer:'
                  'focus-visible,.rwy-paiement-payer:'
                  'focus-visible{outline:2px solid ${_css(couleurs.primary)};'
                  'outline-offset:2px;}'
                  '[dir=rtl] .rwy-paiement-fleche{transform:scaleX(-1);}'
              .toJS;
    (_document['head']! as JSObject).callMethod<JSAny?>(
      'appendChild'.toJS,
      style,
    );
    _style = style;

    final JSObject page = _element('div', _styleCadre(couleurs));
    page
      ..callMethod<JSAny?>('setAttribute'.toJS, 'role'.toJS, 'dialog'.toJS)
      ..callMethod<JSAny?>(
        'setAttribute'.toJS,
        'aria-label'.toJS,
        widget.titre.toJS,
      )
      ..callMethod<JSAny?>(
        'setAttribute'.toJS,
        'dir'.toJS,
        (droiteAGauche ? 'rtl' : 'ltr').toJS,
      );

    // La sortie, en haut, collee au haut de la page quand elle defile.
    final JSObject barre = _element(
      'div',
      'position:sticky;top:0;z-index:1;'
          'display:flex;justify-content:space-between;align-items:center;'
          'gap:8px;background:${_css(couleurs.surface)};'
          'border-bottom:1px solid ${_css(couleurs.outlineVariant)};'
          'padding:max(8px,env(safe-area-inset-top)) '
          'max(16px,env(safe-area-inset-right)) 8px '
          'max(16px,env(safe-area-inset-left));',
    );
    final JSObject retour =
        _element(
            'button',
            'display:inline-flex;align-items:center;gap:8px;'
                'min-height:48px;padding:8px 12px;margin-inline-start:-12px;'
                'background:none;border:0;border-radius:12px;'
                'font:inherit;font-size:15px;font-weight:600;cursor:pointer;'
                'color:${_css(couleurs.primary)};',
          )
          ..['type'] = 'button'.toJS
          ..['className'] = 'rwy-paiement-retour'.toJS
          ..['innerHTML'] =
              '<svg class="rwy-paiement-fleche" aria-hidden="true" '
                      'width="20" height="20" viewBox="0 0 256 256" '
                      'fill="currentColor"><path d="M224 128a8 8 0 0 1-8 8H59.31'
                      'l58.35 58.34a8 8 0 0 1-11.32 11.32l-72-72a8 8 0 0 1 0-'
                      '11.32l72-72a8 8 0 0 1 11.32 11.32L59.31 120H216a8 8 0 '
                      '0 1 8 8Z"/></svg>'
                  .toJS;
    retour.callMethod<JSAny?>(
      'appendChild'.toJS,
      _element('span', '', widget.libelleRetour),
    );
    retour.callMethod<JSAny?>(
      'addEventListener'.toJS,
      'click'.toJS,
      ((JSAny _) => _revenir()).toJS,
    );
    // La croix, a l'autre bout : la meme sortie, toujours la.
    final JSObject fermer =
        _element(
            'button',
            'display:inline-flex;align-items:center;justify-content:center;'
                'flex:none;width:48px;height:48px;margin-inline-end:-12px;'
                'background:none;border:0;border-radius:12px;cursor:pointer;'
                'color:${_css(couleurs.onSurface)};',
          )
          ..['type'] = 'button'.toJS
          ..['className'] = 'rwy-paiement-fermer'.toJS
          ..['innerHTML'] =
              '<svg aria-hidden="true" width="24" height="24" '
                      'viewBox="0 0 256 256" fill="currentColor"><path d="M205.66'
                      ' 194.34a8 8 0 0 1-11.32 11.32L128 139.31l-66.34 66.35a8 8 '
                      '0 0 1-11.32-11.32L116.69 128 50.34 61.66a8 8 0 0 1 11.32-'
                      '11.32L128 116.69l66.34-66.35a8 8 0 0 1 11.32 11.32L139.31 '
                      '128Z"/></svg>'
                  .toJS
          ..callMethod<JSAny?>(
            'setAttribute'.toJS,
            'aria-label'.toJS,
            widget.libelleFermer.toJS,
          )
          ..callMethod<JSAny?>(
            'addEventListener'.toJS,
            'click'.toJS,
            ((JSAny _) => _revenir()).toJS,
          );
    _ajouter(barre, <JSObject>[retour, fermer]);

    final JSObject corps = _element(
      'div',
      'box-sizing:border-box;'
          'padding:24px max(16px,env(safe-area-inset-right)) '
          'max(32px,env(safe-area-inset-bottom)) '
          'max(16px,env(safe-area-inset-left));',
    );
    final JSObject grille = _element('div', '')
      ..['className'] = 'rwy-paiement-grille'.toJS;
    final JSObject texte = _element('div', '')
      ..['className'] = 'rwy-paiement-texte'.toJS;
    final JSObject titre = _element(
      'h1',
      'font-family:"Rwy Titre",$_police;font-size:22px;font-weight:600;'
          'line-height:1.3;margin:0;outline:none;',
      widget.titre,
    )..['tabIndex'] = (-1).toJS;
    final JSObject resume = _resume(couleurs);
    final JSObject rassurance =
        _element(
            'p',
            'font-size:14px;line-height:1.5;margin:16px 0 0;'
                'color:${_css(couleurs.onSurfaceVariant)};',
            widget.rassurance,
          )
          ..['id'] = 'paiement-rassurance'.toJS
          ..['className'] = 'rwy-paiement-rassurance'.toJS;
    _ajouter(texte, <JSObject>[titre, resume, rassurance]);

    final JSObject zone = _element('div', 'min-height:320px;')
      ..['className'] = 'rwy-paiement-zone'.toJS;
    _ajouter(grille, <JSObject>[texte, zone]);
    corps.callMethod<JSAny?>('appendChild'.toJS, grille);
    _ajouter(page, <JSObject>[barre, corps]);
    (_document['body']! as JSObject).callMethod<JSAny?>(
      'appendChild'.toJS,
      page,
    );
    _page = page;
    _suivreCeQuiCouvre();

    final JSFunction echap = ((JSObject e) {
      if ((e['key'] as JSString?)?.toDart == 'Escape') _revenir();
    }).toJS;
    _document.callMethod<JSAny?>(
      'addEventListener'.toJS,
      'keydown'.toJS,
      echap,
    );
    _echap = echap;
    titre.callMethod<JSAny?>('focus'.toJS);

    try {
      await _chargerStripe();
      if (_ferme) return;
      final JSFunction constructeur = globalContext['Stripe']! as JSFunction;
      final JSObject stripe =
          constructeur.callAsFunction(
                null,
                widget.formulaire.clePublique.toJS,
                JSObject()..['locale'] = _langueStripe(langue).toJS,
              )!
              as JSObject;
      await _monterElements(stripe, zone, couleurs, page, debut);
    } on Object catch (e) {
      if (_ferme) return;
      _signaler('ouverture', e);
      _fermerPage();
      widget.onEchec();
    }
  }

  /// Le temps jusqu'au formulaire utilisable, lisible par le robot et dans la
  /// console du navigateur.
  void _noterPret(JSObject page, double debut) {
    if (_ferme) return;
    final int ms = (_maintenant() - debut).round();
    page.callMethod<JSAny?>(
      'setAttribute'.toJS,
      'data-pret-ms'.toJS,
      '$ms'.toJS,
    );
    (globalContext['console']! as JSObject).callMethod<JSAny?>(
      'info'.toJS,
      'paiement : formulaire utilisable en $ms ms'.toJS,
    );
  }

  /// Les boutons (Link, portefeuilles), puis la carte et « Payer ». Les deux
  /// chemins confirment la meme session ; Stripe n'en laisse passer qu'un.
  Future<void> _monterElements(
    JSObject stripe,
    JSObject zone,
    ColorScheme couleurs,
    JSObject page,
    double debut,
  ) async {
    final JSObject apparence = JSObject()
      ..['theme'] = 'stripe'.toJS
      ..['variables'] = (JSObject()
        ..['colorPrimary'] = _css(couleurs.primary).toJS
        ..['colorBackground'] = _css(couleurs.surface).toJS
        ..['colorText'] = _css(couleurs.onSurface).toJS
        ..['colorDanger'] = _css(couleurs.error).toJS
        ..['fontFamily'] =
            'system-ui,-apple-system,"Segoe UI",Roboto,sans-serif'.toJS
        ..['borderRadius'] = '12px'.toJS);
    final JSObject checkout = stripe.callMethod<JSObject>(
      'initCheckoutElementsSdk'.toJS,
      JSObject()
        ..['clientSecret'] = widget.formulaire.secretClient.toJS
        ..['elementsOptions'] = (JSObject()..['appearance'] = apparence),
    );
    if (_ferme) return;
    _checkout = checkout;
    final Future<JSObject> actions = _actions = _chargerActions(checkout);

    final JSObject rapide = _element('div', '');
    final JSObject separateur = _element(
      'p',
      'display:none;font-size:14px;line-height:1.5;margin:16px 0;'
          'text-align:center;color:${_css(couleurs.onSurfaceVariant)};',
      widget.libelleOuCarte,
    );
    final JSObject carte = _element('div', '');
    // Tant que la carte n'est pas la : l'attente se dit, et « Payer » attend.
    final JSObject attente = _element(
      'p',
      'font-size:15px;line-height:1.5;margin:0;padding:32px 0;'
          'text-align:center;color:${_css(couleurs.onSurfaceVariant)};',
      widget.libelleChargement,
    )..callMethod<JSAny?>('setAttribute'.toJS, 'role'.toJS, 'status'.toJS);
    final JSObject erreur = _element(
      'p',
      'display:none;font-size:14px;line-height:1.5;margin:16px 0 0;'
          'color:${_css(couleurs.error)};',
    )..callMethod<JSAny?>('setAttribute'.toJS, 'role'.toJS, 'alert'.toJS);
    final JSObject payer =
        _element(
            'button',
            'display:none;width:100%;min-height:52px;margin-top:24px;'
                'padding:12px 24px;border:0;border-radius:12px;'
                'font:inherit;font-size:16px;font-weight:600;cursor:pointer;'
                'text-align:center;'
                'background:${_css(couleurs.primary)};'
                'color:${_css(couleurs.onPrimary)};',
            _libellePayer,
          )
          ..['type'] = 'button'.toJS
          ..['className'] = 'rwy-paiement-payer'.toJS;
    // Le total de la session, tel que Stripe le rend, juste au-dessus de «
    // Payer » : ce que la personne paie est ecrit avant qu'elle confirme.
    final JSObject total =
        _element(
            'p',
            'display:none;justify-content:space-between;gap:16px;'
                'font-size:16px;font-weight:600;line-height:1.5;'
                'margin:24px 0 0;',
          )
          ..['id'] = 'paiement-total'.toJS
          ..callMethod<JSAny?>(
            'setAttribute'.toJS,
            'aria-live'.toJS,
            'polite'.toJS,
          );
    final JSObject totalLibelle = _element('span', '', widget.libelleTotal);
    final JSObject totalMontant = _element('span', 'direction:ltr;');
    _ajouter(total, <JSObject>[totalLibelle, totalMontant]);
    // Ce qui se lit sous le bouton pendant la confirmation.
    final JSObject confirmation = _element(
      'p',
      'display:none;font-size:14px;line-height:1.5;margin:12px 0 0;'
          'text-align:center;color:${_css(couleurs.onSurfaceVariant)};',
      widget.libelleConfirmation,
    )..callMethod<JSAny?>('setAttribute'.toJS, 'role'.toJS, 'status'.toJS);
    _confirmation = confirmation;
    _ajouter(zone, <JSObject>[
      attente,
      rapide,
      separateur,
      carte,
      total,
      erreur,
      payer,
      confirmation,
    ]);
    void ecrireTotal(JSObject session) {
      final String? montant = _totalDe(session);
      if (montant == null || _ferme) return;
      // Le montant est deja ecrit en haut et sur le bouton : la ligne de Stripe
      // ne se montre que si elle dit autre chose (une taxe), ou sans resume.
      if (widget.resume case final ResumePaiement r
          when _chiffres(montant) == _chiffres(r.total)) {
        return;
      }
      totalMontant['textContent'] = montant.toJS;
      (total['style']! as JSObject)['display'] = 'flex'.toJS;
    }

    checkout.callMethod<JSAny?>('on'.toJS, 'change'.toJS, ecrireTotal.toJS);
    unawaited(
      actions.then<void>(
        (JSObject a) => ecrireTotal(a.callMethod<JSObject>('getSession'.toJS)),
        onError: (Object e) {
          // La session ne se lit pas (expiree, cle d'un autre compte) : le
          // formulaire ne pourrait pas payer. On le dit tout de suite.
          if (_ferme) return;
          _signaler('session', e);
          _fermerPage();
          widget.onEchec();
        },
      ),
    );

    final JSObject elementRapide = checkout.callMethod<JSObject>(
      'createExpressCheckoutElement'.toJS,
    );
    elementRapide.callMethod<JSAny?>(
      'on'.toJS,
      'ready'.toJS,
      ((JSObject e) {
        // Le separateur seulement si un bouton s'affiche vraiment.
        final JSAny? dispo = e['availablePaymentMethods'];
        final bool aucun =
            dispo == null ||
            (globalContext['Object']! as JSObject)
                .callMethod<JSArray<JSAny?>>('values'.toJS, dispo)
                .toDart
                .every(
                  (JSAny? v) =>
                      v.isUndefinedOrNull ||
                      (v.isA<JSBoolean>() && !(v! as JSBoolean).toDart),
                );
        (separateur['style']! as JSObject)['display'] =
            (aucun ? 'none' : 'block').toJS;
      }).toJS,
    );
    elementRapide.callMethod<JSAny?>(
      'on'.toJS,
      'confirm'.toJS,
      ((JSObject evenement) {
        unawaited(
          _confirmer(
            checkout,
            JSObject()..['expressCheckoutConfirmEvent'] = evenement,
            erreur,
            payer,
          ),
        );
      }).toJS,
    );
    elementRapide.callMethod<JSAny?>('mount'.toJS, rapide);

    final JSObject elementCarte = checkout.callMethod<JSObject>(
      'createPaymentElement'.toJS,
    );
    elementCarte.callMethod<JSAny?>(
      'on'.toJS,
      'ready'.toJS,
      ((JSAny _) {
        attente.callMethod<JSAny?>('remove'.toJS);
        (payer['style']! as JSObject)['display'] = 'block'.toJS;
        _noterPret(page, debut);
      }).toJS,
    );
    // Echap, le curseur dans la carte : le cadre de Stripe garde la touche et
    // la signale.
    elementCarte.callMethod<JSAny?>(
      'on'.toJS,
      'escape'.toJS,
      ((JSAny? _) => _revenir()).toJS,
    );
    elementCarte.callMethod<JSAny?>(
      'on'.toJS,
      'loaderror'.toJS,
      ((JSAny? _) {
        if (_ferme || _enCours) return;
        _signaler('carte', StateError('carte non chargee'));
        _fermerPage();
        widget.onEchec();
      }).toJS,
    );
    elementCarte.callMethod<JSAny?>('mount'.toJS, carte);

    payer.callMethod<JSAny?>(
      'addEventListener'.toJS,
      'click'.toJS,
      ((JSAny _) {
        final String? email = widget.formulaire.email;
        unawaited(
          _confirmer(
            checkout,
            JSObject()
              ..['redirect'] = 'if_required'.toJS
              ..['email'] = email?.toJS,
            erreur,
            payer,
          ),
        );
      }).toJS,
    );
  }

  bool _enCours = false;
  JSObject? _confirmation;

  /// « Payer 55 $ », ou « Payer » quand le montant n'est connu que de Stripe.
  String get _libellePayer => switch (widget.resume) {
    final ResumePaiement r => widget.libellePayerMontant(r.total),
    null => widget.libellePayer,
  };

  /// Les chiffres d'un montant redige, centimes compris : « 55 $ » et
  /// « $55.00 » sont la meme somme.
  static int? _chiffres(String montant) {
    final RegExpMatch? m = RegExp(r'^(\d+)(?:[.,](\d{1,2}))?$')
        .firstMatch(montant.replaceAll(RegExp(r'[^\d.,]'), ''));
    if (m == null) return null;
    return int.parse(m[1]!) * 100 + int.parse((m[2] ?? '').padRight(2, '0'));
  }

  /// Combien, pour qui, quel mois.
  JSObject _resume(ColorScheme couleurs) {
    final ResumePaiement? r = widget.resume;
    final JSObject bloc = _element('div', '')..['id'] = 'paiement-resume'.toJS;
    if (r == null) return bloc;
    _ajouter(bloc, <JSObject>[
      _element(
        'p',
        'font-family:"Rwy Titre",$_police;font-size:40px;font-weight:600;'
            'line-height:1.2;margin:4px 0 8px;',
        r.total,
      ),
      for (final LigneResume l in r.lignes)
        _ligneResume(couleurs, l, montant: r.lignes.length > 1),
    ]);
    return bloc;
  }

  static JSObject _ligneResume(
    ColorScheme couleurs,
    LigneResume l, {
    required bool montant,
  }) {
    final JSObject ligne = _element(
      'p',
      'display:flex;justify-content:space-between;gap:16px;font-size:16px;'
          'line-height:1.5;margin:0;overflow-wrap:anywhere;',
    );
    final JSObject qui = _element('span', 'min-width:0;');
    _ajouter(qui, <JSObject>[
      _element('strong', 'font-weight:600;', l.qui),
      if (l.mois case final String mois)
        _element(
          'span',
          'color:${_css(couleurs.onSurfaceVariant)};',
          ' · $mois',
        ),
    ]);
    _ajouter(ligne, <JSObject>[
      qui,
      if (montant) _element('span', 'flex:none;', l.montant),
    ]);
    return ligne;
  }

  void _montrerConfirmation({required bool enCours}) {
    final JSObject? c = _confirmation;
    if (c == null) return;
    (c['style']! as JSObject)['display'] = (enCours ? 'block' : 'none').toJS;
  }

  Future<void> _confirmer(
    JSObject checkout,
    JSObject options,
    JSObject erreur,
    JSObject payer,
  ) async {
    if (_enCours || _ferme) return;
    _enCours = true;
    _montrerConfirmation(enCours: true);
    (erreur['style']! as JSObject)['display'] = 'none'.toJS;
    payer
      ..['textContent'] = widget.libelleEnCours.toJS
      ..callMethod<JSAny?>('setAttribute'.toJS, 'aria-busy'.toJS, 'true'.toJS);
    late JSObject actions;
    final ({IssueConfirmation issue, String? message, Object? erreur}) r =
        await confirmerPaiement(
          preparer: () async {
            options['redirect'] ??= 'if_required'.toJS;
            if (options['email'].isUndefinedOrNull) {
              options.delete('email'.toJS);
            }
            actions = await (_actions ??= _chargerActions(checkout));
            if (_ferme) throw StateError('page fermee');
            // Stripe.js refuse de confirmer tant que le total n'a pas ete lu :
            // il l'est a l'ouverture, et relu ici (une session peut avoir
            // change).
            _totalDe(actions.callMethod<JSObject>('getSession'.toJS));
          },
          envoi: widget.onEnvoi,
          confirmer: () => actions
              .callMethod<JSPromise<JSObject>>('confirm'.toJS, options)
              .toDart
              .then(
                (JSObject resultat) => (
                  type: (resultat['type'] as JSString?)?.toDart,
                  code: ((resultat['error'] as JSObject?)?['code'] as JSString?)
                      ?.toDart,
                  message:
                      ((resultat['error'] as JSObject?)?['message']
                              as JSString?)
                          ?.toDart,
                ),
              ),
        );
    _enCours = false;
    if (_ferme) return;
    _montrerConfirmation(enCours: false);
    // Le serveur garde la trace d'une erreur LEVEE ; la famille lit seulement
    // ce qui est su.
    if (r.erreur case final Object e) _signaler('confirmation', e);
    switch (r.issue) {
      case IssueConfirmation.paye:
        _quitterVers(widget.onTermine);
      case IssueConfirmation.incertain:
        _quitterVers(widget.onIncertain);
      case IssueConfirmation.refuse || IssueConfirmation.nonEnvoye:
        payer
          ..['textContent'] = _libellePayer.toJS
          ..callMethod<JSAny?>('removeAttribute'.toJS, 'aria-busy'.toJS);
        _montrerRefus(
          erreur,
          r.issue == IssueConfirmation.refuse
              ? r.message
              : widget.libelleEnvoiImpossible,
        );
    }
  }

  /// Le paiement est parti : quoi qu'il arrive en fermant le formulaire, la page
  /// de resultat s'ouvre et lit l'etat.
  void _quitterVers(VoidCallback suite) {
    try {
      _fermerPage();
    } on Object catch (e) {
      _signaler('fermeture', e);
    }
    suite();
  }

  /// Les actions de la session ; leve une erreur quand Stripe ne rend pas la
  /// session (`type: 'error'`).
  Future<JSObject> _chargerActions(JSObject checkout) async {
    final JSObject chargees = await checkout
        .callMethod<JSPromise<JSObject>>('loadActions'.toJS)
        .toDart;
    final JSAny? actions = chargees['actions'];
    if ((chargees['type'] as JSString?)?.toDart != 'success' ||
        actions.isUndefinedOrNull) {
      final String? message =
          ((chargees['error'] as JSObject?)?['message'] as JSString?)?.toDart;
      throw StateError(message ?? 'session Stripe illisible');
    }
    return actions! as JSObject;
  }

  /// Le total de la session, en clair (`total.total.amount`, deja mis en
  /// forme par Stripe avec sa devise), ou `null`.
  static String? _totalDe(JSObject session) {
    final JSAny? groupe = session['total'];
    if (groupe.isUndefinedOrNull) return null;
    final JSAny? total = (groupe! as JSObject)['total'];
    if (total.isUndefinedOrNull) return null;
    final JSAny? montant = (total! as JSObject)['amount'];
    if (montant.isUndefinedOrNull || !montant.isA<JSString>()) return null;
    return (montant! as JSString).toDart;
  }

  /// Le message d'une erreur du formulaire, pour le journal du serveur et la
  /// console du navigateur.
  void _signaler(String etape, Object e) {
    final String message = '$e';
    (globalContext['console']! as JSObject).callMethod<JSAny?>(
      'error'.toJS,
      'paiement ($etape) : $message'.toJS,
    );
    widget.onSignaler?.call(etape, message);
  }

  /// Le message de Stripe (deja dans la langue de la page), sinon le notre.
  void _montrerRefus(JSObject erreur, String? message) {
    erreur['textContent'] =
        ((message == null || message.isEmpty) ? widget.libelleRefus : message)
            .toJS;
    (erreur['style']! as JSObject)['display'] = 'block'.toJS;
  }

  /// Stripe n'admet qu'un formulaire a la fois : il se detruit avec la page.
  void _fermerPage() {
    _actions = null;
    final JSObject? checkout = _checkout;
    _checkout = null;
    // Stripe peut refuser de se detruire : la page se retire quand meme.
    try {
      if (checkout != null && checkout.has('destroy')) {
        checkout.callMethod<JSAny?>('destroy'.toJS);
      }
    } on Object catch (e) {
      _signaler('fermeture', e);
    }
    _confirmation = null;
    _page?.callMethod<JSAny?>('remove'.toJS);
    _page = null;
    _style?.callMethod<JSAny?>('remove'.toJS);
    _style = null;
    final JSFunction? echap = _echap;
    if (echap != null) {
      _document.callMethod<JSAny?>(
        'removeEventListener'.toJS,
        'keydown'.toJS,
        echap,
      );
    }
    _echap = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ferme = true;
    _fermerPage();
    super.dispose();
  }

  // La page de paiement vit hors de l'arbre Flutter, au-dessus de lui.
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// La langue du formulaire de Stripe : celle de l'application, quand Stripe la
/// parle ; `pt` y est le portugais du Portugal.
String _langueStripe(String langue) => switch (langue) {
  'ar' || 'en' || 'es' || 'pt' => langue,
  _ => 'fr',
};
