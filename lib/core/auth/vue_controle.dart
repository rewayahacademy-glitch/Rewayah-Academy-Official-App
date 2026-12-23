/// Le controle de connexion dans l'application du telephone : la vue web qui
/// l'ouvre, et ce que sa page dit.
///
/// Cloudflare ne verifie que dans une page web. L'application ouvre donc, dans
/// l'ecran de connexion, la page `controle-connexion.html` servie par
/// [VersionMagasin.origine], et recoit le jeton. **C'est le meme controle que
/// sur le site** : meme cle publique, meme serveur, rien n'est affaibli.
///
/// La vue web est celle du telephone (`webview_flutter`, accord du directeur du
/// 23/12/2026). Ce fichier n'est lu que hors du navigateur
/// (`rendu_turnstile_memoire.dart`) : le site ne telecharge rien de plus.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../magasin/version_magasin.dart';

/// Ce que la page du controle peut dire.
enum QuoiControle {
  /// Un jeton, bon pour un seul envoi.
  jeton,

  /// La verification n'a pas abouti ; la valeur est le code de Cloudflare.
  erreur,

  /// Le script de Cloudflare n'est pas arrive.
  horsLigne,

  /// Le jeton ne vaut plus ; la page en demande un autre.
  expire,

  /// La case demande un geste : elle se montre.
  visible,

  /// Le geste est fait : elle se referme.
  cachee,
}

/// Un message de la page du controle.
@immutable
class MessageControle {
  /// Cree un message.
  const MessageControle(this.quoi, [this.valeur = '']);

  /// Lit le JSON de la page ; `null` : ce n'est pas un message connu. Un jeton
  /// vide n'est pas un jeton.
  static MessageControle? lire(String brut) {
    final Object? objet;
    try {
      objet = jsonDecode(brut);
    } on FormatException {
      return null;
    }
    if (objet is! Map<String, Object?>) return null;
    final QuoiControle? quoi = QuoiControle.values.asNameMap()[objet['quoi']];
    if (quoi == null) return null;
    final Object? valeur = objet['valeur'];
    final String texte = valeur is String ? valeur : '';
    if (quoi == QuoiControle.jeton && texte.isEmpty) return null;
    return MessageControle(quoi, texte);
  }

  /// Ce que la page dit.
  final QuoiControle quoi;

  /// Le jeton, ou le code d'erreur ; vide sinon.
  final String valeur;
}

/// Demande un nouveau tour a la page ; `aNeuf` : apres un echec, la case est
/// refaite, pas seulement remise a zero.
typedef RelancerControle = void Function({required bool aNeuf});

/// La vue web qui ouvre la page du controle.
abstract interface class VueControle {
  /// Montre [page]. Chaque message recu va a [surMessage], tel quel. Une page
  /// qui n'arrive pas appelle [surPageAbsente]. [surPret] recoit de quoi
  /// demander un nouveau tour.
  Widget ouvrir({
    required Uri page,
    required ValueChanged<String> surMessage,
    required VoidCallback surPageAbsente,
    required ValueChanged<RelancerControle> surPret,
  });
}

/// La vue web de l'appareil ; `null` : l'appareil n'en a pas (les essais, un
/// ordinateur).
final Provider<VueControle?> vueControleProvider = Provider<VueControle?>(
  (Ref _) =>
      WebViewPlatform.instance == null ? null : const VueControleNative(),
);

/// L'adresse de la page du controle, pour la cle publique [cle] et la langue
/// [langue] de l'ecran.
Uri pageDuControle({required String cle, required String langue}) =>
    Uri.parse(VersionMagasin.origine).replace(
      path: '/controle-connexion.html',
      queryParameters: <String, String>{'cle': cle, 'langue': langue},
    );

/// Vrai : la vue peut rester sur [adresse]. La page du controle seulement :
/// une page qui mene ailleurs ne doit jamais parler a l'application.
bool adresseDuControle(Uri adresse) =>
    adresse.scheme == 'https' &&
    adresse.host.isNotEmpty &&
    adresse.origin == VersionMagasin.origine &&
    adresse.path == '/controle-connexion.html';

/// La vue web d'Android et de l'iPhone.
class VueControleNative implements VueControle {
  /// Cree la vue.
  const VueControleNative();

  @override
  Widget ouvrir({
    required Uri page,
    required ValueChanged<String> surMessage,
    required VoidCallback surPageAbsente,
    required ValueChanged<RelancerControle> surPret,
  }) => _VueNative(
    key: ValueKey<Uri>(page),
    page: page,
    surMessage: surMessage,
    surPageAbsente: surPageAbsente,
    surPret: surPret,
  );
}

class _VueNative extends StatefulWidget {
  const _VueNative({
    required this.page,
    required this.surMessage,
    required this.surPageAbsente,
    required this.surPret,
    super.key,
  });

  final Uri page;
  final ValueChanged<String> surMessage;
  final VoidCallback surPageAbsente;
  final ValueChanged<RelancerControle> surPret;

  @override
  State<_VueNative> createState() => _VueNativeState();
}

class _VueNativeState extends State<_VueNative> {
  final WebViewController _vue = WebViewController();
  bool _reglee = false;
  bool _absente = false;

  /// Le fond de l'ecran, sans opacite : la case de Cloudflare se pose dessus.
  Color? _fond;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fond != null) return;
    _fond = Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0);
    widget.surPret(_relancer);
    unawaited(_ouvrir());
  }

  Future<void> _ouvrir() async {
    try {
      if (!_reglee) await _regler();
      _reglee = true;
      await _vue.loadRequest(widget.page);
    } on Object {
      _direAbsente();
    }
  }

  Future<void> _regler() async {
    // Cloudflare demande JavaScript, et un agent de navigateur jamais change :
    // celui du telephone reste donc tel quel.
    await _vue.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _vue.setBackgroundColor(_fond!);
    await _vue.addJavaScriptChannel(
      'Rewayah',
      onMessageReceived: (JavaScriptMessage m) => widget.surMessage(m.message),
    );
    await _vue.setNavigationDelegate(
      NavigationDelegate(
        // La page du controle, et les cadres de Cloudflare dedans ; rien
        // d'autre ne prend sa place.
        onNavigationRequest: (NavigationRequest demande) =>
            !demande.isMainFrame ||
                adresseDuControle(Uri.tryParse(demande.url) ?? Uri())
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        onWebResourceError: (WebResourceError e) {
          if (e.isForMainFrame ?? false) _direAbsente();
        },
        onHttpError: (HttpResponseError e) {
          if (e.request?.uri == widget.page) _direAbsente();
        },
      ),
    );
  }

  void _direAbsente() {
    _absente = true;
    widget.surPageAbsente();
  }

  void _relancer({required bool aNeuf}) => unawaited(_nouveauTour(aNeuf));

  Future<void> _nouveauTour(bool aNeuf) async {
    if (!_absente) {
      try {
        return await _vue.runJavaScript('relancer($aNeuf)');
      } on Object {
        // La page n'est pas la : elle se recharge.
      }
    }
    _absente = false;
    await _ouvrir();
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _vue);
}
