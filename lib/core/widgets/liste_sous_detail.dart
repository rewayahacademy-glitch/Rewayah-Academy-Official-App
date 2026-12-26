import 'package:flutter/widgets.dart';

import '../navigation/retour_ferme_feuille.dart'
    show FeuilleInscrite, FeuillesOuvertes;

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
    this.detailParAdresse = false,
    super.key,
  });

  /// La liste.
  final Widget liste;

  /// Le detail ouvert ; `null` : la liste seule.
  final Widget? detail;

  /// Referme le detail. Le bouton de retour du telephone et celui du navigateur
  /// passent par ici : ils ne quittent la page que depuis la liste.
  final VoidCallback onRetour;

  /// Vrai quand l'adresse de la page dit ce detail : il a son entree dans
  /// l'historique du navigateur, dont le retour mene alors d'ou l'on vient.
  final bool detailParAdresse;

  @override
  State<ListeSousDetail> createState() => _ListeSousDetailEtat();
}

class _ListeSousDetailEtat extends State<ListeSousDetail> {
  late bool _listeVue = widget.detail == null;

  /// Le detail sans adresse, dans le registre des feuilles : le retour du
  /// navigateur l'y trouve et le referme, au lieu de quitter la page.
  FeuilleInscrite? _pose;

  @override
  void initState() {
    super.initState();
    _inscrire();
  }

  @override
  void didUpdateWidget(ListeSousDetail ancien) {
    super.didUpdateWidget(ancien);
    _listeVue = _listeVue || widget.detail == null;
    _inscrire();
  }

  @override
  void dispose() {
    _pose?.retirer();
    super.dispose();
  }

  void _inscrire() {
    if (widget.detail == null || widget.detailParAdresse) {
      _pose?.retirer();
      _pose = null;
      return;
    }
    _pose ??= FeuillesOuvertes.inscrire(
      contexte: () => context,
      // Ni dans un onglet quitte, ni sous une page empilee.
      enScene: () => TickerMode.getValuesNotifier(context).value.enabled,
      detail: true,
    );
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
