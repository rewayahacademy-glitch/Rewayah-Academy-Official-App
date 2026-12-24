import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Une page que l'on ne voit pas n'offre pas son texte à la sélection.
///
/// Le `SelectionArea` racine (`SelectionRacine`) couvre le `Navigator` : toutes
/// les routes y inscrivent leur texte, y compris celles que la navigation garde
/// construites sous une page opaque. Une telle route est hors écran (entrée
/// « offstage » de l'`Overlay`, `TickerMode` coupé) et n'est parfois **jamais
/// mise en page** : les conteneurs de sélection qui trient leurs textes lisent
/// alors la géométrie d'un `RenderBox` sans taille (assertion `hasSize`,
/// constatée sur le détail d'un dossier de la direction), et « Tout
/// sélectionner » copierait l'écran caché avec l'écran visible.
///
/// Une page **recouverte** par une feuille ou une fenêtre se tait aussi : elle
/// reste mise en page dessous, et un appui long sur le texte de la feuille
/// choisissait un mot de la page cachée. Le texte n'était pas surligné, les
/// poignées tombaient à côté, et « Copier » ne rendait rien de ce qu'on lisait
/// (contrat, 24/12/2026).
///
/// Cette enveloppe tient les textes de la page et ne les inscrit à la sélection
/// que lorsqu'elle est à l'écran et au-dessus. Le registre reste le même objet :
/// ouvrir une feuille ne reconstruit aucun texte de la page.
///
/// À poser sur le contenu de **chaque route** : `routeSure` et les coquilles
/// du routeur (`app_router.dart`), `pageGlissee` (`transitions.dart`), les
/// feuilles et fenêtres (`app_bottom_sheet.dart`).
class SelectionSiVisible extends StatefulWidget {
  /// Enveloppe [child], le contenu d'une route.
  const SelectionSiVisible({required this.child, super.key});

  /// Le contenu de la route.
  final Widget child;

  @override
  State<SelectionSiVisible> createState() => _SelectionSiVisibleState();
}

class _SelectionSiVisibleState extends State<SelectionSiVisible> {
  final _RegistreDeRoute _registre = _RegistreDeRoute();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    final SelectionRegistrar? parent = SelectionContainer.maybeOf(context);
    _registre.parent = visible ? parent : null;
  }

  @override
  Widget build(BuildContext context) =>
      SelectionRegistrarScope(registrar: _registre, child: widget.child);
}

/// Les textes d'une page, inscrits auprès de [parent] tant qu'il existe.
class _RegistreDeRoute implements SelectionRegistrar {
  final Set<Selectable> _textes = <Selectable>{};

  SelectionRegistrar? _parent;

  /// Où les textes s'inscrivent ; nul quand la page se tait.
  set parent(SelectionRegistrar? valeur) {
    if (identical(valeur, _parent)) return;
    final SelectionRegistrar? ancien = _parent;
    if (ancien != null) _textes.forEach(ancien.remove);
    _parent = valeur;
    if (valeur != null) _textes.forEach(valeur.add);
  }

  @override
  void add(Selectable selectable) {
    _textes.add(selectable);
    _parent?.add(selectable);
  }

  @override
  void remove(Selectable selectable) {
    if (_textes.remove(selectable)) _parent?.remove(selectable);
  }
}
