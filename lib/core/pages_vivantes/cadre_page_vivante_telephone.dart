/// Une page vivante dans l'application du telephone : la vue web de l'appareil.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'cadre_page_vivante.dart';

/// La vue web de l'appareil ; `null` : il n'en a pas (les essais, un
/// ordinateur).
CadrePageVivante? cadreDeLAppareil() =>
    WebViewPlatform.instance == null ? null : const _CadreTelephone();

class _CadreTelephone implements CadrePageVivante {
  const _CadreTelephone();

  @override
  Widget ouvrir({
    required Uri page,
    required String titre,
    required ValueChanged<MotPageVivante> surMot,
    required VoidCallback surAbsente,
  }) => _Vue(
    key: ValueKey<Uri>(page),
    page: page,
    titre: titre,
    surMot: surMot,
    surAbsente: surAbsente,
  );
}

class _Vue extends StatefulWidget {
  const _Vue({
    required this.page,
    required this.titre,
    required this.surMot,
    required this.surAbsente,
    super.key,
  });

  final Uri page;
  final String titre;
  final ValueChanged<MotPageVivante> surMot;
  final VoidCallback surAbsente;

  @override
  State<_Vue> createState() => _VueEtat();
}

class _VueEtat extends State<_Vue> {
  final WebViewController _vue = WebViewController();

  @override
  void initState() {
    super.initState();
    unawaited(_ouvrir());
  }

  bool _arrivee = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _direLaSalle();
  }

  /// La salle s'ouvre ou se ferme : la fleche de la page le dit.
  void _direLaSalle() {
    final String geste = gesteSalleOuverte(context);
    if (_arrivee) {
      unawaited(_vue.runJavaScript(geste).catchError((Object _) {}));
    }
  }

  Future<void> _ouvrir() async {
    try {
      await _vue.setJavaScriptMode(JavaScriptMode.unrestricted);
      await _vue.addJavaScriptChannel(
        'Rewayah',
        onMessageReceived: (JavaScriptMessage m) {
          final MotPageVivante? mot = MotPageVivante.lire(m.message);
          if (mot == null || !mounted) return;
          if (mot == MotPageVivante.arrivee) {
            _arrivee = true;
            _direLaSalle();
          }
          widget.surMot(mot);
        },
      );
      await _vue.setNavigationDelegate(
        NavigationDelegate(
          // Cette page, et rien d'autre : une page qui mene ailleurs ne doit
          // jamais parler a l'application.
          onNavigationRequest: (NavigationRequest demande) {
            final Uri? vers = Uri.tryParse(demande.url);
            return vers != null &&
                    (vers.path == widget.page.path &&
                            vers.host == widget.page.host &&
                            vers.scheme == widget.page.scheme ||
                        vers == _vide)
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onWebResourceError: (WebResourceError e) {
            if ((e.isForMainFrame ?? false) && mounted) widget.surAbsente();
          },
          onHttpError: (HttpResponseError e) {
            if (e.request?.uri == widget.page && mounted) widget.surAbsente();
          },
        ),
      );
      await _vue.loadRequest(widget.page);
    } on Object {
      if (mounted) widget.surAbsente();
    }
  }

  /// Une page vide : la vue web survit a l'ecran, sa voix ne doit pas.
  static final Uri _vide = Uri.parse('about:blank');

  @override
  void dispose() {
    unawaited(_vue.loadRequest(_vide).catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.titre,
    child: WebViewWidget(controller: _vue),
  );
}
