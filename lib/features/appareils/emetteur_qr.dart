import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/appairage/adresse_appareil.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/texte_protege.dart';

/// Le QR d'appairage : noir sur blanc dans LES DEUX themes.
///
/// Un QR inverse (modules clairs sur fond sombre) n'est pas decode par une
/// bonne partie des lecteurs (C05 section 3.2 point 9, manifeste section
/// 3.5 : « le QR reste noir sur blanc pour le scan »). La paire est la paire
/// dediee `AppPalette.contenuQr` (demande D-1), identique dans les deux
/// themes : fond blanc, encre `#110E20`.
///
/// Le QR porte une adresse de l'application ([AdresseAppareil]), qu'un appareil
/// photo ordinaire ouvre. Jamais le code : une photo du QR ne connecte rien.
class EmetteurQr extends StatelessWidget {
  /// Cree le QR d'une adresse, dans un carre de [cote] pixels logiques.
  const EmetteurQr({required this.lien, required this.cote, super.key});

  /// L'adresse a ouvrir sur l'appareil de l'eleve.
  final String lien;

  /// Le cote du carre blanc, marge de silence comprise.
  final double cote;

  /// La marge de silence recommandee : quatre modules de chaque cote.
  static const int _modulesSilence = 4;

  @override
  Widget build(BuildContext context) {
    final AppColorPair couleurs = AppPalette.of(context).contenuQr;
    // La marge suit la taille du dessin, qui depend de l'adresse.
    final int modules = QrCode.fromData(
      data: lien,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    ).moduleCount;
    final double marge =
        cote * _modulesSilence / (modules + 2 * _modulesSilence);

    return TexteProtege(
      child: Semantics(
        image: true,
        label: t.appareils.emetteur.libelleQr,
        child: ExcludeSemantics(
          child: SizedBox.square(
            dimension: cote,
            child: DecoratedBox(
              // Le filet suit le theme : il detache le carre blanc du fond clair
              // sans toucher aux modules.
              decoration: couleurs.decoration(
                borderRadius: AppRadius.arrondiSm,
                side: AppPalette.of(context).borderHairline.asBorderSide(),
              ),
              child: Padding(
                padding: EdgeInsets.all(marge),
                child: QrImageView(
                  data: lien,
                  padding: EdgeInsets.zero,
                  size: cote - 2 * marge,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  backgroundColor: couleurs.background,
                  eyeStyle: QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: couleurs.onBackground,
                  ),
                  dataModuleStyle: QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: couleurs.onBackground,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le code en clair, espace pour etre lu a voix haute sans se tromper.
///
/// Chiffres tabulaires : DM Sans n'en a pas, et un code dont les caracteres
/// dansent se recopie mal.
class CodeEnClair extends StatelessWidget {
  /// Cree l'affichage d'un code.
  const CodeEnClair({required this.code, super.key});

  /// Le code a six caracteres.
  final String code;

  /// Le code espace, tel qu'il est affiche et lu.
  static String espace(String code) => code.split('').join(' ');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final String lisible = espace(code);

    return Semantics(
      label: t.appareils.emetteur.codeLu(code: lisible),
      excludeSemantics: true,
      // Code d'appairage : hors de la selection.
      child: TexteProtege(
        child: Text(
          lisible,
          textAlign: TextAlign.center,
          style: palette.inkStrong.applyTo(AppTypography.chiffre()),
        ),
      ),
    );
  }
}
