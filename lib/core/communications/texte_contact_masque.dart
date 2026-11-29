// GE V1-S-ANTIFUITE (correctif, 29/11/2026) : le texte d'un message dont un
// contact a ete masque par le serveur.
//
// Le serveur remplace un numero, une adresse ou un lien par le signe
// `⟦contact masqué⟧` (ou, si le message masque depasserait 5000 signes, par
// `⟦…⟧`). Ce fichier est le SEUL endroit qui le lit : le composant du corps de
// message (`FilDiscussion`, bulle) y delegue, jamais un ecran. Le signe
// devient une pastille discrete « Coordonnees masquees » (cle
// `ge.antifuite.masque`), lue telle quelle par les lecteurs d'ecran. Sans
// signe, le texte est rendu exactement comme avant (un seul `Text`).
import 'package:flutter/material.dart';

import '../icons/app_icons.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Le signe ecrit par le serveur, long ou court : `⟦` + jusqu'a 40 signes + `⟧`.
final RegExp motifContactMasque = RegExp('⟦[^⟧\\n]{0,40}⟧');

/// Vrai si [texte] porte au moins un contact masque.
bool aContactMasque(String texte) => motifContactMasque.hasMatch(texte);

/// Le texte lu a voix haute ou copie : chaque signe est remplace par
/// [libelle] (« Coordonnees masquees »).
String texteSansSigneMasque(String texte, String libelle) =>
    texte.replaceAll(motifContactMasque, libelle);

/// Le texte d'un message, avec une pastille a la place de chaque contact
/// masque.
class TexteDeMessage extends StatelessWidget {
  /// Cree le texte.
  const TexteDeMessage({
    required this.texte,
    required this.sens,
    required this.style,
    required this.libelleMasque,
    super.key,
  });

  /// Le texte tel que le serveur l'a enregistre.
  final String texte;

  /// Le sens du texte (premiere lettre forte).
  final TextDirection sens;

  /// Le style du texte de la bulle ; la pastille en reprend l'encre.
  final TextStyle style;

  /// « Coordonnees masquees », dans la langue de l'interface.
  final String libelleMasque;

  @override
  Widget build(BuildContext context) {
    if (!aContactMasque(texte)) {
      return Text(texte, textDirection: sens, style: style);
    }
    final List<InlineSpan> morceaux = <InlineSpan>[];
    int depart = 0;
    for (final RegExpMatch m in motifContactMasque.allMatches(texte)) {
      if (m.start > depart) {
        morceaux.add(TextSpan(text: texte.substring(depart, m.start)));
      }
      morceaux.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _PastilleMasque(libelle: libelleMasque, style: style),
        ),
      );
      depart = m.end;
    }
    if (depart < texte.length) {
      morceaux.add(TextSpan(text: texte.substring(depart)));
    }
    return Semantics(
      // Le lecteur d'ecran lit le message entier, la pastille comprise.
      label: texteSansSigneMasque(texte, libelleMasque),
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(style: style, children: morceaux),
        textDirection: sens,
      ),
    );
  }
}

class _PastilleMasque extends StatelessWidget {
  const _PastilleMasque({required this.libelle, required this.style});

  final String libelle;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final Color encre = style.color ?? DefaultTextStyle.of(context).style.color!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: encre.withValues(alpha: 0.14),
        borderRadius: AppRadius.arrondiFull,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(AppIcons.masquer.repos, size: AppSpacing.md, color: encre),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                libelle,
                style: style.copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
