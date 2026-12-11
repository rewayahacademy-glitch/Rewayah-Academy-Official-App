import 'dart:async';

import 'package:flutter/widgets.dart';

import '../theme/app_delais.dart';
import 'bascule_etat.dart';

/// Revue finale (04/12, point F, DECISION-FLUIDITE) : « Reessayer » ne fait
/// pas clignoter l'ecran.
///
/// Quand [child] passe d'un echec a une attente, l'echec reste affiche
/// pendant [seuil] : une relecture qui echoue tout de suite ne montre jamais
/// echec, vide, echec. Au-dela du seuil, l'attente prend la place par un
/// fondu court ([BasculeEtat]). Le passage inverse (l'attente ou le contenu
/// qui devient un echec) se fait aussi par ce fondu. Entre l'attente et le
/// contenu, rien ne change : leurs transitions restent celles de l'ecran.
///
/// [identite] designe ce qui est lu (le numero d'une page) : un autre
/// [identite] oublie l'echec precedent, qui ne se garde jamais pour autre
/// chose que sa propre lecture.
class AttenteApresEchec extends StatefulWidget {
  /// Cree la garde.
  const AttenteApresEchec({
    required this.identite,
    required this.estEchec,
    required this.estAttente,
    required this.child,
    this.seuil = AppDelais.seuilAttenteApresEchec,
    super.key,
  });

  /// Ce qui est lu : change quand l'ecran lit autre chose.
  final Object identite;

  /// Vrai quand ce widget est l'echec (la phrase et « Reessayer »).
  final bool Function(Widget) estEchec;

  /// Vrai quand ce widget est l'attente (le squelette).
  final bool Function(Widget) estAttente;

  /// Ce que l'ecran montre a cet instant.
  final Widget child;

  /// Le temps pendant lequel l'echec reste, une fois l'attente venue.
  final Duration seuil;

  @override
  State<AttenteApresEchec> createState() => _EtatAttenteApresEchec();
}

enum _Genre { echec, autre }

class _EtatAttenteApresEchec extends State<AttenteApresEchec> {
  Widget? _echec;
  Timer? _minuteur;
  bool _seuilPasse = false;
  Object? _identite;

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  void _oublier() {
    _minuteur?.cancel();
    _minuteur = null;
    _seuilPasse = false;
  }

  @override
  Widget build(BuildContext context) {
    final Widget courant = widget.child;
    if (_identite != widget.identite) {
      _identite = widget.identite;
      _echec = null;
      _oublier();
    }
    Widget montre = courant;
    _Genre genre = _Genre.autre;
    if (widget.estEchec(courant)) {
      _echec = courant;
      _oublier();
      genre = _Genre.echec;
    } else if (widget.estAttente(courant) && _echec != null && !_seuilPasse) {
      // L'echec reste jusqu'au seuil ; la relecture, elle, continue dessous.
      montre = _echec!;
      genre = _Genre.echec;
      _minuteur ??= Timer(widget.seuil, () {
        if (!mounted) return;
        setState(() {
          _seuilPasse = true;
          _echec = null;
        });
      });
    } else if (!widget.estAttente(courant)) {
      _echec = null;
      _oublier();
    }
    return BasculeEtat(etat: genre, child: montre);
  }
}
