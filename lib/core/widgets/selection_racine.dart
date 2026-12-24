import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_mouvement.dart';

/// Une zone de lecture locale (document, contrat, cadre) dont le menu propose
/// aussi « Tout sélectionner », limité à ce document.
///
/// Le reste du texte de l'application se copie par [SelectionRacine].
class TexteSelectionnable extends StatelessWidget {
  /// Rend [child] sélectionnable.
  const TexteSelectionnable({required this.child, super.key});

  /// Le texte à lire.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SelectionArea(contextMenuBuilder: menuSelection, child: child);
}

/// Un texte en plusieurs paragraphes : copié, chacun garde sa ligne.
///
/// Flutter colle bout à bout les textes d'une sélection (« la signature.1. Les
/// deux parties »).
class ParagraphesCopiables extends StatefulWidget {
  /// Enveloppe [child], un paragraphe par `Text`.
  const ParagraphesCopiables({required this.child, super.key});

  /// Les paragraphes.
  final Widget child;

  @override
  State<ParagraphesCopiables> createState() => _ParagraphesCopiablesState();
}

class _ParagraphesCopiablesState extends State<ParagraphesCopiables> {
  final _SelectionEnLignes _delegue = _SelectionEnLignes();

  @override
  void dispose() {
    _delegue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: _delegue, child: widget.child);
}

class _SelectionEnLignes extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final List<String> lignes = <String>[
      for (final Selectable s in selectables)
        if (s.getSelectedContent()?.plainText case final String morceau
            when morceau.isNotEmpty)
          morceau,
    ];
    return lignes.isEmpty
        ? null
        : SelectedContent(plainText: lignes.join('\n'));
  }
}

/// Le texte d'un élément de liste, dans [ParagraphesCopiables] : copié depuis
/// son début, il emporte sa puce.
///
/// La puce dessinée à côté ne se choisit pas : Flutter range les textes d'une
/// même ligne de gauche à droite, et la puce d'une liste arabe, à droite,
/// passait après son texte puis se collait à la ligne suivante.
class ElementDeListeCopiable extends StatefulWidget {
  /// Enveloppe [child], le texte de l'élément, sans sa puce.
  const ElementDeListeCopiable({required this.child, super.key});

  /// Le texte.
  final Widget child;

  @override
  State<ElementDeListeCopiable> createState() => _ElementDeListeCopiableState();
}

class _ElementDeListeCopiableState extends State<ElementDeListeCopiable> {
  final _SelectionAvecPuce _delegue = _SelectionAvecPuce();

  @override
  void dispose() {
    _delegue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: _delegue, child: widget.child);
}

class _SelectionAvecPuce extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final SelectedContent? contenu = super.getSelectedContent();
    final SelectedContentRange? plage = getSelection();
    if (contenu == null || contenu.plainText.isEmpty || plage == null) {
      return contenu;
    }
    return math.min(plage.startOffset, plage.endOffset) == 0
        ? SelectedContent(plainText: '• ${contenu.plainText}')
        : contenu;
  }
}

/// Le menu « Copier » / « Tout sélectionner » dans la police de
/// l'application. Le bouton Material du menu natif pose un style sans
/// famille : la police par défaut du système, au lieu de celle du thème
/// (l'arabe y perd `NotoSansArabic`). Sur iOS et macOS, le menu natif reste.
///
/// Sans texte sélectionné, aucun menu : un menu qui n'offrirait que « Tout
/// sélectionner » s'ouvrirait pour rien.
Widget menuSelection(BuildContext contexte, SelectableRegionState region) =>
    _menu(contexte, region, toutSelectionner: true);

Widget _menuRacine(BuildContext contexte, SelectableRegionState region) =>
    _menu(contexte, region, toutSelectionner: false);

Widget _menu(
  BuildContext contexte,
  SelectableRegionState region, {
  required bool toutSelectionner,
}) {
  final List<ContextMenuButtonItem> boutons = region.contextMenuButtonItems
      .where(
        (ContextMenuButtonItem b) =>
            toutSelectionner || b.type != ContextMenuButtonType.selectAll,
      )
      .toList();
  if (!boutons.any(
    (ContextMenuButtonItem b) => b.type == ContextMenuButtonType.copy,
  )) {
    return const SizedBox.shrink();
  }
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return AdaptiveTextSelectionToolbar.buttonItems(
        anchors: region.contextMenuAnchors,
        buttonItems: boutons,
      );
    case TargetPlatform.android:
    case TargetPlatform.fuchsia:
    case TargetPlatform.linux:
    case TargetPlatform.windows:
      final TextStyle? style = Theme.of(contexte).textTheme.bodyMedium;
      return AdaptiveTextSelectionToolbar(
        anchors: region.contextMenuAnchors,
        children: <Widget>[
          for (int i = 0; i < boutons.length; i++)
            TextSelectionToolbarTextButton(
              padding: TextSelectionToolbarTextButton.getPadding(
                i,
                boutons.length,
              ),
              onPressed: boutons[i].onPressed,
              child: Text(
                AdaptiveTextSelectionToolbar.getButtonLabel(
                  contexte,
                  boutons[i],
                ),
                style: style,
              ),
            ),
        ],
      );
  }
}

/// La sélection de toute l'application : tout texte qui se lit se copie, avec
/// la sensibilité ordinaire du système.
///
/// Un [SelectionArea] posé tel quel autour de l'application écoute chaque
/// toucher : un doigt posé sur un bouton, sur un vide ou pendant un défilement
/// ouvrait le menu. Ici, la zone ne reçoit un toucher que s'il tombe
/// **directement sur un texte à lire** ([_RenderPorte]). Partout ailleurs
/// (bouton, lien, carte, champ, image, vide, page qui défile), elle n'existe
/// pas : ni appui long, ni menu, ni focus pris.
///
/// - Au téléphone : appui long sur un texte, puis « Copier ».
/// - À l'ordinateur : glisser la souris sur le texte, puis Ctrl+C ou le menu.
/// - Toucher ailleurs efface la sélection.
///
/// Ce qui ne doit pas se copier se retire par `TexteProtege`.
class SelectionRacine extends StatefulWidget {
  /// Rend [child] sélectionnable.
  const SelectionRacine({required this.child, super.key});

  /// Toute l'application.
  final Widget child;

  @override
  State<SelectionRacine> createState() => _SelectionRacineState();
}

class _SelectionRacineState extends State<SelectionRacine> {
  final FocusNode _focus = FocusNode(
    debugLabel: 'selection-racine',
    skipTraversal: true,
  );
  final GlobalKey<SelectionAreaState> _zone = GlobalKey<SelectionAreaState>();
  final _LienSelection _lien = _LienSelection();

  DateTime? _dernierDefilement;
  FocusNode? _focusPrecedent;
  bool _selection = false;
  bool _renduPrevu = false;

  late final OverlayEntry _entree = OverlayEntry(
    builder: (BuildContext _) => Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _surAppui,
      onPointerUp: (PointerUpEvent _) => _prevoirRendu(),
      onPointerCancel: (PointerCancelEvent _) => _prevoirRendu(),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (ScrollUpdateNotification _) {
          _dernierDefilement = DateTime.now();
          return false;
        },
        child: _Porte(
          lien: _lien,
          child: SelectionArea(
            key: _zone,
            focusNode: _focus,
            contextMenuBuilder: _menuRacine,
            onSelectionChanged: (SelectedContent? contenu) {
              _selection = contenu != null && contenu.plainText.isNotEmpty;
              if (!_selection) _prevoirRendu();
            },
            child: _Contenu(lien: _lien, child: widget.child),
          ),
        ),
      ),
    ),
  );

  @override
  void initState() {
    super.initState();
    _lien.enDefilement = () {
      final DateTime? dernier = _dernierDefilement;
      return dernier != null &&
          DateTime.now().difference(dernier) <
              AppMouvement.reposApresDefilement;
    };
  }

  void _surAppui(PointerDownEvent evenement) {
    final FocusNode? courant = FocusManager.instance.primaryFocus;
    if (courant != null && courant != _focus) _focusPrecedent = courant;
    if (_selection && !_lien.appuiSurTexte) {
      final SelectableRegionState? region =
          _zone.currentState?.selectableRegion;
      region?.hideToolbar();
      region?.clearSelection();
    }
  }

  /// Un simple toucher sur un texte ne garde pas le focus : le clavier et les
  /// raccourcis de la page (Échap, Tab) continuent de lui répondre.
  void _prevoirRendu() {
    if (_renduPrevu || !_lien.appuiSurTexte) return;
    _renduPrevu = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      _renduPrevu = false;
      if (!mounted || _selection || !_focus.hasPrimaryFocus) return;
      final FocusNode? precedent = _focusPrecedent;
      _focusPrecedent = null;
      final BuildContext? contexte = precedent?.context;
      final bool champ =
          contexte != null &&
          contexte.mounted &&
          contexte.findAncestorWidgetOfExactType<EditableText>() != null;
      if (precedent == null ||
          contexte == null ||
          !contexte.mounted ||
          !precedent.canRequestFocus ||
          champ) {
        _focus.unfocus();
      } else {
        precedent.requestFocus();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didUpdateWidget(SelectionRacine ancien) {
    super.didUpdateWidget(ancien);
    if (!identical(ancien.child, widget.child)) _entree.markNeedsBuild();
  }

  @override
  void dispose() {
    _entree
      ..remove()
      ..dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Overlay(initialEntries: <OverlayEntry>[_entree]);
}

/// Relie la porte (au-dessus de la zone de sélection) au contenu (dessous).
class _LienSelection {
  RenderBox? contenu;
  bool Function() enDefilement = () => false;

  /// Le dernier toucher est tombé sur un texte à lire.
  bool appuiSurTexte = false;
}

class _Porte extends SingleChildRenderObjectWidget {
  const _Porte({required this.lien, required Widget super.child});

  final _LienSelection lien;

  @override
  _RenderPorte createRenderObject(BuildContext context) => _RenderPorte(lien);

  @override
  void updateRenderObject(BuildContext context, _RenderPorte objet) =>
      objet.lien = lien;
}

/// Laisse la zone de sélection recevoir un toucher, ou l'efface du chemin.
///
/// La zone est transparente à la mise en page (même taille, même origine que
/// son contenu) : interroger directement le contenu revient à la retirer pour
/// ce toucher, sans rien changer à ce que reçoivent les éléments de la page.
class _RenderPorte extends RenderProxyBox {
  _RenderPorte(this.lien);

  _LienSelection lien;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final RenderBox? contenu = lien.contenu;
    if (contenu == null || !contenu.attached || !contenu.hasSize) {
      return super.hitTest(result, position: position);
    }
    final BoxHitTestResult sonde = BoxHitTestResult();
    contenu.hitTest(sonde, position: position);
    lien.appuiSurTexte = !lien.enDefilement() && _texteALire(sonde);
    return lien.appuiSurTexte
        ? super.hitTest(result, position: position)
        : contenu.hitTest(result, position: position);
  }

  bool _texteALire(BoxHitTestResult sonde) {
    bool texte = false;
    for (final HitTestEntry entree in sonde.path) {
      final HitTestTarget cible = entree.target;
      if (cible is RenderEditable) return false;
      if (cible is RenderTapRegion && cible.groupId == SelectableRegion) {
        return false;
      }
      if (cible is RenderParagraph && cible.registrar != null) texte = true;
      if (_seTouche(cible)) return false;
    }
    return texte;
  }

  /// Un élément qui répond au toucher, hors des enveloppes de page entière
  /// (« toucher ailleurs ferme le clavier »).
  bool _seTouche(HitTestTarget cible) {
    if (cible is! RenderBox || cible.size.height > size.height / 2) {
      return false;
    }
    return switch (cible) {
      RenderSemanticsGestureHandler(:final onTap, :final onLongPress) =>
        onTap != null || onLongPress != null,
      RenderSemanticsAnnotations(:final properties) =>
        properties.onTap != null ||
            properties.onLongPress != null ||
            (properties.button ?? false) ||
            (properties.link ?? false),
      _ => false,
    };
  }
}

class _Contenu extends SingleChildRenderObjectWidget {
  const _Contenu({required this.lien, required Widget super.child});

  final _LienSelection lien;

  @override
  _RenderContenu createRenderObject(BuildContext context) =>
      _RenderContenu(lien);

  @override
  void updateRenderObject(BuildContext context, _RenderContenu objet) =>
      objet.lien = lien;
}

class _RenderContenu extends RenderProxyBox {
  _RenderContenu(this._lien);

  _LienSelection _lien;
  set lien(_LienSelection valeur) {
    if (identical(_lien, valeur)) return;
    if (identical(_lien.contenu, this)) _lien.contenu = null;
    _lien = valeur;
    if (attached) _lien.contenu = this;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _lien.contenu = this;
  }

  @override
  void detach() {
    if (identical(_lien.contenu, this)) _lien.contenu = null;
    super.detach();
  }
}
