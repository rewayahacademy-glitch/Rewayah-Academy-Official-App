/// Une page vivante sur le site : un cadre, a la place qu'on lui donne.
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

import '../observabilite/journal_dev.dart';
import '../son_du_jeu/session_son.dart';
import 'cadre_page_vivante.dart';

/// Le cadre d'un navigateur.
CadrePageVivante? cadreDeLAppareil() => const _CadreSite();

class _CadreSite implements CadrePageVivante {
  const _CadreSite();

  @override
  Widget ouvrir({
    required Uri page,
    required String titre,
    required ValueChanged<MotPageVivante> surMot,
    required VoidCallback surAbsente,
  }) => _Cadre(
    key: ValueKey<Uri>(page),
    page: page,
    titre: titre,
    surMot: surMot,
  );
}

int _suivant = 0;

class _Cadre extends StatefulWidget {
  const _Cadre({
    required this.page,
    required this.titre,
    required this.surMot,
    super.key,
  });

  final Uri page;
  final String titre;
  final ValueChanged<MotPageVivante> surMot;

  @override
  State<_Cadre> createState() => _CadreEtat();
}

class _CadreEtat extends State<_Cadre> {
  late final String _type = 'rewayah-page-vivante-${_suivant++}';
  late final JSObject _cadre;
  late final JSFunction _ecoute = _recu.toJS;

  @override
  void initState() {
    super.initState();
    final JSObject document = globalContext['document']! as JSObject;
    _cadre = document.callMethod<JSObject>('createElement'.toJS, 'iframe'.toJS)
      ..['src'] = widget.page.toString().toJS
      ..['title'] = widget.titre.toJS
      // L'ecran reste allume pendant l'ecoute ; rien d'autre n'est permis.
      ..['allow'] = 'autoplay; screen-wake-lock'.toJS;
    (_cadre['style']! as JSObject)['cssText'] =
        'display:block;width:100%;height:100%;border:0'.toJS;
    ui_web.platformViewRegistry.registerViewFactory(_type, (int _) => _cadre);
    globalContext.callMethod<JSAny?>(
      'addEventListener'.toJS,
      'message'.toJS,
      _ecoute,
    );
  }

  /// Un message de cette page, et d'elle seule : sa fenetre et son adresse.
  void _recu(JSObject evenement) {
    final JSAny? fenetre = _cadre['contentWindow'];
    if (!mounted ||
        fenetre == null ||
        !evenement['source'].strictEquals(fenetre).toDart ||
        evenement['origin'].dartify() != widget.page.origin) {
      return;
    }
    final MotPageVivante? mot = MotPageVivante.lire(
      evenement['data'].dartify(),
    );
    if (mot == MotPageVivante.arrivee) {
      _arrivee = true;
      _direLaSalle();
    }
    if (mot != null) widget.surMot(mot);
  }

  bool _arrivee = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _direLaSalle();
  }

  /// La salle s'ouvre ou se ferme : la fleche de la page le dit. Elle est de
  /// notre site ; une page qui refuse reste comme elle est.
  void _direLaSalle() {
    final String geste = gesteSalleOuverte(context);
    if (!_arrivee) return;
    try {
      (_cadre['contentWindow'] as JSObject?)?.callMethod<JSAny?>(
        'eval'.toJS,
        geste.toJS,
      );
    } on Object catch (erreur) {
      journalDev('salle ouverte non dite a la page : $erreur');
    }
  }

  @override
  void dispose() {
    globalContext.callMethod<JSAny?>(
      'removeEventListener'.toJS,
      'message'.toJS,
      _ecoute,
    );
    // La voix s'arrete avec l'ecran, meme si le cadre reste un instant.
    _cadre['src'] = 'about:blank'.toJS;
    SessionSon.laSeule.rendre();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _type);
}
