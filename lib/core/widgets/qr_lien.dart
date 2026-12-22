import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';

/// Le QR code d'un lien public de l'application, a viser avec l'appareil photo
/// d'un autre appareil (page d'installation, « Utiliser un autre appareil »).
///
/// Sur le modele du QR d'appairage (`EmetteurQr`) : noir sur blanc dans les
/// deux themes (`contenuQr`, un QR inverse se lit mal), marge de silence de
/// quatre modules, filet du theme. **Jamais un secret** : le lien reste ecrit
/// ou copiable a cote ; un code d'appairage passe par `EmetteurQr`.
class QrLien extends StatelessWidget {
  /// Cree le QR code de [lien].
  const QrLien({required this.lien, required this.libelle, super.key});

  /// Le lien a ouvrir.
  final String lien;

  /// Ce que le lecteur d'ecran dit de l'image.
  final String libelle;

  /// Le cote du carre blanc, marge comprise : le minimum du QR d'appairage,
  /// lisible a bout de bras.
  static const double cote = 200;

  /// La marge de silence recommandee : quatre modules de chaque cote.
  static const int _modulesSilence = 4;

  @override
  Widget build(BuildContext context) {
    final QrValidationResult lu = QrValidator.validate(
      data: lien,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
    );
    final QrCode? code = lu.qrCode;
    // Une adresse trop longue pour un QR : le lien en texte suffit.
    if (!lu.isValid || code == null) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair couleurs = palette.contenuQr;
    // La marge suit la taille du code (sa version depend de l'adresse).
    final double marge =
        cote * _modulesSilence / (code.moduleCount + 2 * _modulesSilence);
    return Semantics(
      image: true,
      label: libelle,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: cote,
          child: DecoratedBox(
            decoration: couleurs.decoration(
              borderRadius: AppRadius.arrondiSm,
              side: palette.borderHairline.asBorderSide(),
            ),
            child: Padding(
              padding: EdgeInsets.all(marge),
              child: QrImageView.withQr(
                qr: code,
                padding: EdgeInsets.zero,
                size: cote - 2 * marge,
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
    );
  }
}
