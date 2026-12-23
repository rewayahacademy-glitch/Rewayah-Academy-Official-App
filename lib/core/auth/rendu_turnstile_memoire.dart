// Hors du web, le controle de Cloudflare vit dans une page que la vue web de
// l'application ouvre (`vue_controle.dart`). Sans vue (les essais), rien ne se
// monte : le controleur reste en chargement, un envoi attend puis dit l'echec.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'anti_robot.dart';
import 'vue_controle.dart';

/// Le widget Turnstile, ouvert dans la vue web de l'application.
class RenduTurnstile extends ConsumerStatefulWidget {
  /// Cree le rendu.
  const RenduTurnstile({
    required this.cle,
    required this.langue,
    required this.controleur,
    required this.onVisible,
    super.key,
  });

  /// La cle publique du site.
  final String cle;

  /// La langue de l'ecran (`fr`, `ar`).
  final String langue;

  /// Le controleur qui recoit le jeton.
  final ControleurAntiRobot controleur;

  /// Appele quand Cloudflare demande une interaction (la case apparait).
  final ValueChanged<bool> onVisible;

  @override
  ConsumerState<RenduTurnstile> createState() => _RenduTurnstileState();
}

class _RenduTurnstileState extends ConsumerState<RenduTurnstile> {
  RelancerControle? _relancerPage;

  @override
  void dispose() {
    if (_relancerPage != null) widget.controleur.debrancher();
    super.dispose();
  }

  void _brancher(RelancerControle relancer) {
    if (!mounted) return;
    _relancerPage = relancer;
    widget.controleur.brancher(
      () => _relancerPage?.call(aNeuf: widget.controleur.echecs > 0),
    );
  }

  void _recevoir(String brut) {
    if (!mounted) return;
    final MessageControle? message = MessageControle.lire(brut);
    switch (message?.quoi) {
      case null:
        return;
      case QuoiControle.jeton:
        widget.controleur.recevoirJeton(message!.valeur);
      case QuoiControle.erreur:
        widget.controleur.signalerErreur(code: message!.valeur);
      case QuoiControle.horsLigne:
        widget.controleur.signalerErreur(horsLigne: true);
      case QuoiControle.expire:
        // La page demande elle-meme le jeton suivant.
        widget.controleur.signalerExpiration();
      case QuoiControle.visible:
        widget.onVisible(true);
      case QuoiControle.cachee:
        widget.onVisible(false);
    }
  }

  void _pageAbsente() {
    if (mounted) widget.controleur.signalerErreur(horsLigne: true);
  }

  @override
  Widget build(BuildContext context) {
    final VueControle? vue = ref.watch(vueControleProvider);
    if (vue == null) return const SizedBox.shrink();
    return vue.ouvrir(
      page: pageDuControle(cle: widget.cle, langue: widget.langue),
      surMessage: _recevoir,
      surPageAbsente: _pageAbsente,
      surPret: _brancher,
    );
  }
}
