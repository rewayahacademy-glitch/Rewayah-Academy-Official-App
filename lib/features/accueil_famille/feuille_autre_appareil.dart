// AUTRE-PROFIL-ELEVE (garde-cap, 12/11/2026) : le titulaire qui suit lui-meme
// des cours est un compte complet. Pour utiliser un autre appareil, il s'y
// connecte avec SON compte : aucun jumelage, aucun code. Le lien discret de
// l'accueil (TITULAIRE-SANS-APPAREIL, directeur, 11/11/2026) ouvrait la page
// d'appairage, que le serveur refuse toujours pour un compte tuteur
// (`creer_code_appairage` n'accepte qu'un profil eleve) : l'ecran disait
// « Profil eleve introuvable ». Il ouvre desormais cette feuille.
//
// Le compte du titulaire porte les paiements et les profils des enfants : il
// ne s'ouvre qu'avec sa boite aux lettres ou Google, jamais avec un code de
// six caracteres. La feuille montre donc un lien public, en QR code : il mene
// droit a la connexion (un appareil neuf tombait sur le questionnaire
// d'inscription), puis a l'espace de l'eleve.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/qr_lien.dart';
import '../admin_avis/lien_avis.dart' show origineParDefaut;
import '../compte/donnees_compte.dart';
import '../connexion/ordre_entree.dart' show adresseConnexionPourMesCours;

/// L'adresse de l'application a ouvrir sur l'autre appareil : sur le Web,
/// celle de la page ouverte ; ailleurs, l'adresse de production
/// (`DECISION-DOMAINE-2026-10-23.md`). **Pure**, testee.
String adresseApplication({Uri? base}) {
  final Uri b = base ?? Uri.base;
  final bool web =
      (b.scheme == 'http' || b.scheme == 'https') && b.host.isNotEmpty;
  return web ? b.origin : origineParDefaut;
}

/// L'adresse a taper, sans `https://` : ce qu'une personne recopie. **Pure**.
String adresseATaper({Uri? base}) =>
    adresseApplication(base: base).replaceFirst(RegExp('^https?://'), '');

/// Le lien que l'autre appareil ouvre : la connexion, puis l'espace d'eleve de
/// l'adulte. Aucun secret, aucune adresse de courriel. **Pure**, testee.
String lienAutreAppareil({Uri? base}) =>
    '${adresseApplication(base: base)}/#$adresseConnexionPourMesCours';

/// Ouvre la feuille « Utiliser un autre appareil » du titulaire.
Future<void> ouvrirFeuilleAutreAppareil(BuildContext context) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.tuteur.accueil.autreAppareil,
      constructeur: (BuildContext _) => const CorpsAutreAppareil(),
    );

/// Le corps de la feuille : la consigne, le QR code du lien de connexion,
/// l'adresse du compte, celle de l'application pour un appareil sans camera, et
/// la copie du lien. Sert aussi a la page d'appairage et a celle des appareils
/// quand elles recoivent le titulaire.
class CorpsAutreAppareil extends ConsumerStatefulWidget {
  /// Cree le corps.
  const CorpsAutreAppareil({this.base, super.key});

  /// L'adresse de la page (tests) ; `Uri.base` par defaut.
  final Uri? base;

  /// Le QR code du lien de connexion.
  static const Key qrKey = Key('autreAppareil.qr');

  /// Le bouton de copie du lien.
  static const Key copierKey = Key('autreAppareil.copier');

  /// L'adresse de l'application affichee.
  static const Key adresseApplicationKey = Key('autreAppareil.application');

  /// L'adresse de connexion affichee.
  static const Key adresseConnexionKey = Key('autreAppareil.connexion');

  @override
  ConsumerState<CorpsAutreAppareil> createState() => _CorpsAutreAppareilState();
}

class _CorpsAutreAppareilState extends ConsumerState<CorpsAutreAppareil> {
  bool _copie = false;

  Future<void> _copier(String adresse) async {
    await Clipboard.setData(ClipboardData(text: adresse));
    if (!mounted) return;
    setState(() => _copie = true);
  }

  @override
  Widget build(BuildContext context) {
    final textes = t.tuteur.accueil.autreAppareilFeuille;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme theme = Theme.of(context).textTheme;
    final TextStyle base = theme.bodyMedium ?? const TextStyle();
    final String lien = lienAutreAppareil(base: widget.base);
    final String? courriel = ref
        .watch(identiteTitulaireProvider)
        .value
        ?.courriel;

    Widget valeur(String etiquette, String texte, Key cle) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(etiquette, style: palette.inkMuted.applyTo(base)),
        const SizedBox(height: AppSpacing.xs),
        // Une adresse se lit de gauche a droite, meme en arabe.
        Directionality(
          textDirection: TextDirection.ltr,
          child: SelectableText(
            texte,
            key: cle,
            style: palette.inkStrong.applyTo(theme.bodyLarge ?? base),
          ),
        ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(textes.phrase, style: palette.inkStrong.applyTo(base)),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: QrLien(
            key: CorpsAutreAppareil.qrKey,
            lien: lien,
            libelle: textes.libelleQr,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (courriel != null && courriel.isNotEmpty) ...<Widget>[
          valeur(
            textes.adresseConnexion,
            courriel,
            CorpsAutreAppareil.adresseConnexionKey,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(textes.aucunCode, style: palette.inkMuted.applyTo(base)),
        const SizedBox(height: AppSpacing.xs),
        valeur(
          textes.adresseApplication,
          adresseATaper(base: widget.base),
          CorpsAutreAppareil.adresseApplicationKey,
        ),
        const SizedBox(height: AppSpacing.lg),
        ActionPrincipale(
          key: CorpsAutreAppareil.copierKey,
          libelle: _copie ? textes.copie : textes.copier,
          niveau: NiveauAction.secondaire,
          onPress: () => _copier(lien),
        ),
      ],
    );
  }
}
