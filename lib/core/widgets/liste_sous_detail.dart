import 'package:flutter/widgets.dart';

/// Une liste et le detail qu'elle ouvre sur la meme page.
///
/// La liste reste montee sous le detail : au retour, on retrouve sa page, ses
/// filtres et sa place. Une arrivee directe sur un detail ne la lit pas ; elle
/// se lit au retour.
class ListeSousDetail extends StatefulWidget {
  /// Cree la page.
  const ListeSousDetail({
    required this.liste,
    required this.detail,
    required this.onRetour,
    super.key,
  });

  /// La liste.
  final Widget liste;

  /// Le detail ouvert ; `null` : la liste seule.
  final Widget? detail;

  /// Referme le detail. Le bouton de retour du telephone et celui du navigateur
  /// passent par ici : ils ne quittent la page que depuis la liste.
  final VoidCallback onRetour;

  @override
  State<ListeSousDetail> createState() => _ListeSousDetailEtat();
}

class _ListeSousDetailEtat extends State<ListeSousDetail> {
  late bool _listeVue = widget.detail == null;

  @override
  void didUpdateWidget(ListeSousDetail ancien) {
    super.didUpdateWidget(ancien);
    _listeVue = _listeVue || widget.detail == null;
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: widget.detail == null,
    onPopInvokedWithResult: (bool fait, Object? _) {
      if (!fait) widget.onRetour();
    },
    child: Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        if (_listeVue)
          Visibility(
            visible: widget.detail == null,
            maintainState: true,
            child: widget.liste,
          ),
        ?widget.detail,
      ],
    ),
  );
}
