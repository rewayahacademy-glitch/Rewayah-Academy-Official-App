import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/session/deconnexion.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/marque_page.dart';
import '../../core/widgets/page_shell.dart';
import 'flux_mfa.dart';

/// Largeur de la carte, la meme que celle de la connexion.
const double _largeurCarte = 460;

/// La seconde etape de connexion du controleur (L1-10, decision A-02) et de
/// la direction (MFA-ADMIN, directeur, 15/12/2026).
///
/// Elle s'affiche avant toute navigation tant que la capacite `mfaRequise`
/// est vraie : le routeur ne laisse rien d'autre atteignable. Reussir eleve le
/// jeton a `aal2` ; la session se met a jour et le routeur libere le compte.
/// Le flux lui-meme est [FluxMfa], partage avec la page Securite de la
/// direction. Une seule page pour les deux comptes : seuls le titre et la
/// phrase de l'enrolement changent, selon la capacite
/// `peutActiverDoubleVerification` (jamais le role). « Se deconnecter » reste
/// toujours offert : personne n'est enferme ici. La direction, et elle seule,
/// a aussi « Se souvenir de cet appareil pendant 30 jours » (MFA-APPAREIL,
/// directeur, 15/12/2026).
class MfaControleurPage extends ConsumerWidget {
  /// Cree la page.
  const MfaControleurPage({super.key});

  /// La cle du champ du code.
  static const Key champCodeKey = FluxMfa.champCodeKey;

  /// La cle du bouton principal.
  static const Key boutonKey = FluxMfa.boutonKey;

  /// La cle du lien « je n'ai pas d'application ».
  static const Key sansApplicationKey = FluxMfa.sansApplicationKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Les mots de la direction pour la direction ; ceux du controleur sinon.
    final bool direction = ref.watch(
      sessionProvider.select(
        (SessionState s) => s.peutActiverDoubleVerification,
      ),
    );
    final Widget respiration = AppGabarit.de(context) == Gabarit.mobile
        ? Ecart.vXxl
        : Ecart.vSection;

    return PageShell(
      defilante: false,
      actionsCoquille: false,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints contraintes) =>
            SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: contraintes.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const MarquePage(),
                    respiration,
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _largeurCarte,
                      ),
                      child: FluxMfa(
                        // Un flux par capacite : la reprise de l'appareil
                        // memorise se lance a la creation du flux.
                        key: ValueKey<bool>(direction),
                        titreEnrolement: direction
                            ? t.controleur.mfa.direction.titreEnrolement
                            : null,
                        introEnrolement: direction
                            ? t.controleur.mfa.direction.introEnrolement
                            : null,
                        videPhrase: direction
                            ? t.compte.doubleVerification.videPhrase
                            : null,
                        // MFA-APPAREIL : la direction seule peut faire
                        // memoriser cet appareil, jamais le controleur.
                        memoireAppareil: direction,
                        onSeDeconnecter: () =>
                            unawaited(seDeconnecter(context, ref)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}
