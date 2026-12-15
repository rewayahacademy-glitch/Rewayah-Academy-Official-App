import 'package:flutter/material.dart';

import '../../../core/i18n/indicatifs_telephoniques.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import 'telephone_etape.dart';

/// WHATSAPP-FAMILLE (directeur, 23/11/2026) : « Votre numero WhatsApp ».
///
/// Le meme champ que le telephone du candidat enseignant
/// ([ChampNumeroTelephone] : drapeau et indicatif a gauche, numero a droite,
/// liste des pays avec recherche) et les memes regles de lecture
/// ([telephoneInternational] : chiffres seulement, longueur admise pour le
/// pays, « 0 » national retire). Une phrase dit pourquoi on le demande. Le pays est propose d'apres
/// l'appareil quand [paysInitial] est donne ; rien n'est devine sinon.
///
/// [onChanged] rend le numero international (`+33612345678`) ou `null` tant
/// qu'il ne se lit pas. Aucune erreur avant [tente].
class ChampWhatsapp extends StatefulWidget {
  /// Cree le champ.
  const ChampWhatsapp({
    required this.onChanged,
    this.paysInitial,
    this.tente = false,
    this.onValider,
    this.onRefus,
    super.key,
  });

  /// La cle du champ du numero (tests).
  static const Key numeroKey = ValueKey<String>('whatsapp-numero');

  /// Le pays propose au depart (code ISO), ou `null`.
  final String? paysInitial;

  /// Vrai apres une premiere tentative d'envoi : les erreurs s'affichent.
  final bool tente;

  /// Le numero international, ou `null` quand il ne se lit pas.
  final ValueChanged<String?> onChanged;

  /// Appele quand la personne valide au clavier.
  final VoidCallback? onValider;

  /// NUMERO-LONGUEUR-PAYS (15/12/2026) : la phrase qui dirait pourquoi le
  /// numero est refuse (pays manquant, numero vide, illisible, longueur
  /// hors du pays), ou `null` quand il se lit ; rendue a chaque saisie, avant
  /// meme [tente], pour un formulaire qui affiche l'erreur ailleurs (la
  /// feuille « Corriger le numero » de la direction).
  final ValueChanged<String?>? onRefus;

  @override
  State<ChampWhatsapp> createState() => _ChampWhatsappState();
}

class _ChampWhatsappState extends State<ChampWhatsapp> {
  final TextEditingController _numero = TextEditingController();
  final FocusNode _focus = FocusNode();
  String? _pays;

  @override
  void initState() {
    super.initState();
    _pays = widget.paysInitial;
  }

  @override
  void dispose() {
    _numero.dispose();
    _focus.dispose();
    super.dispose();
  }

  String? get _international {
    final String? code = indicatifDuPays(_pays);
    return code == null
        ? null
        : telephoneInternational(indicatif: code, saisie: _numero.text);
  }

  String? get _erreur => widget.tente ? _refus : null;

  String? get _refus {
    final r = t.inscription.telephone;
    if (_pays == null) {
      return r.indicatifManquant;
    }
    if (_numero.text.trim().isEmpty) {
      return r.numeroManquant;
    }
    if (_international != null) {
      return null;
    }
    // NUMERO-LONGUEUR-PAYS (15/12/2026) : un numero lisible mais trop long ou
    // trop court pour son pays se dit tel quel, chiffres comptes.
    final LongueurRefusee? longueur = longueurRefusee(
      indicatif: indicatifDuPays(_pays)!,
      saisie: _numero.text,
    );
    return longueur == null
        ? r.numeroInvalide
        : phraseLongueurRefusee(longueur, pays: nomPaysTelephone(_pays!));
  }

  void _signaler() {
    setState(() {});
    widget.onChanged(_international);
    widget.onRefus?.call(_refus);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? erreur = _erreur;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(t.whatsapp.etiquette, style: textes.titleSmall),
        Ecart.vXs,
        Text(
          t.whatsapp.pourquoi,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        // Un numero s'ecrit de gauche a droite, meme en arabe.
        Directionality(
          textDirection: TextDirection.ltr,
          child: ChampNumeroTelephone(
            cle: ChampWhatsapp.numeroKey,
            sansIndice: true,
            controleur: _numero,
            focus: _focus,
            pays: _pays,
            indicatif: indicatifDuPays(_pays),
            erreur: erreur,
            onChanged: _signaler,
            onValider: widget.onValider ?? () {},
            onChoisirPays: () async {
              final String? code = await choisirPays(context, _pays);
              if (code != null && mounted) {
                setState(() => _pays = code);
                widget.onChanged(_international);
                widget.onRefus?.call(_refus);
                _focus.requestFocus();
              }
            },
          ),
        ),
        if (erreur != null) ...<Widget>[
          Ecart.vSm,
          Semantics(
            liveRegion: true,
            child: Text(
              erreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
