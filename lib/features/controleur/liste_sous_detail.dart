import 'package:flutter/widgets.dart';

/// Une liste et le detail qu'elle ouvre sur la meme page.
///
/// La liste reste montee sous le detail : au retour, on retrouve sa page, ses
/// filtres et sa place. Une arrivee directe sur un detail ne la lit pas ; elle
/// se lit au retour.
class ListeSousDetail extends StatefulWidget {
  /// Cree la page.
  const ListeSousDetail({required this.liste, required this.detail, super.key});

  /// La liste.
  final Widget liste;

  /// Le detail ouvert ; `null` : la liste seule.
  final Widget? detail;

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
  Widget build(BuildContext context) => Stack(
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
  );
}
