// GESTION-ELEVES LOT 3B (13/12/2026), ligne 14 de l'inventaire : « Aperçus
// avec « Tout lire » ». Un texte long d'un aperçu (une note interne, la note
// d'un signalement) se montre sur quelques lignes ; « Tout lire » le deplie
// sur place, « Reduire » le replie. Rien n'est lu au serveur : le texte est
// deja la. Le lien n'apparait que si le texte depasse vraiment (mesure au
// texte agrandi compris), jamais par principe.
//
// Le geste existait seulement en prive dans la carte d'une annonce
// (`carte_annonce_classe.dart`, qui ouvre l'annonce ailleurs au lieu de
// deplier) : ce composant le reprend pour les apercus de la gestion des
// eleves.

import 'package:flutter/material.dart';

import '../../core/accessibilite/sens_du_contenu.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/lien_fleche.dart';
import '../candidature/onglet_dossier.dart' show Depliant;

/// Un texte d'apercu replie sur [lignes] lignes, avec « Tout lire ».
class TexteToutLire extends StatefulWidget {
  /// Cree le texte.
  const TexteToutLire(this.texte, {this.style, super.key});

  /// Le texte, deja isole (`isolerSens`) si besoin.
  final String texte;

  /// Le style du texte.
  final TextStyle? style;

  /// Le nombre de lignes d'un texte replie.
  static const int lignes = 3;

  /// La cle du lien « Tout lire » / « Reduire ».
  static const Key cleLien = ValueKey<String>('texte-tout-lire');

  @override
  State<TexteToutLire> createState() => _TexteToutLireState();
}

class _TexteToutLireState extends State<TexteToutLire> {
  bool _ouvert = false;

  bool _depasse(BoxConstraints c, TextStyle style) {
    if (!c.hasBoundedWidth || c.maxWidth <= 0) return false;
    final TextPainter mesure = TextPainter(
      text: TextSpan(text: widget.texte, style: style),
      maxLines: TexteToutLire.lignes,
      textDirection: sensDuContenu(context, widget.texte),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: c.maxWidth);
    final bool depasse = mesure.didExceedMaxLines;
    mesure.dispose();
    return depasse;
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle style =
        widget.style ??
        Theme.of(context).textTheme.bodyMedium ??
        const TextStyle();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool depasse = _depasse(c, style);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Depliant(
              child: Text(
                widget.texte,
                style: style,
                maxLines: _ouvert || !depasse ? null : TexteToutLire.lignes,
                overflow: _ouvert || !depasse
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
            ),
            if (depasse) ...<Widget>[
              Ecart.vXs,
              Semantics(
                expanded: _ouvert,
                child: LienFleche(
                  key: TexteToutLire.cleLien,
                  libelle: _ouvert
                      ? t.ge.eleves.texte.reduire
                      : t.ge.eleves.texte.toutLire,
                  fleche: false,
                  onPress: () => setState(() => _ouvert = !_ouvert),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
