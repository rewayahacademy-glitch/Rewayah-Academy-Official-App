import 'package:flutter/widgets.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../theme/app_typography.dart';

/// Vrai quand [texte] contient au moins une lettre ou un signe de l'écriture
/// arabe (blocs arabe, supplément, étendu A, formes de présentation A et B).
bool contientArabe(String texte) {
  for (final int c in texte.runes) {
    if ((c >= 0x0600 && c <= 0x06FF) ||
        (c >= 0x0750 && c <= 0x077F) ||
        (c >= 0x08A0 && c <= 0x08FF) ||
        (c >= 0xFB50 && c <= 0xFDFF) ||
        (c >= 0xFE70 && c <= 0xFEFF)) {
      return true;
    }
  }
  return false;
}

/// Le style d'un texte de CONTENU (le titre, la description, une lettre ou un
/// mot d'un document) : si le texte contient de l'arabe, il se rend dans la
/// police du Coran, les glyphes qu'elle ne porte pas (lettres latines,
/// chiffres) retombant sur les polices du document puis de l'interface. Sans
/// arabe, le style est rendu tel quel. **L'arabe d'interface (menus, boutons,
/// libellés) ne passe jamais ici** : il garde sa police.
TextStyle? styleContenuArabe(String texte, TextStyle? base) =>
    contientArabe(texte) ? AppTypography.arabeContenu(base) : base;

/// Vrai quand la première lettre « forte » de [texte] est arabe : le texte se
/// lit alors de droite à gauche (un point final à gauche, jamais à droite).
bool commenceParArabe(String texte) {
  for (final int c in texte.runes) {
    if (contientArabe(String.fromCharCode(c))) return true;
    final String lettre = String.fromCharCode(c);
    if (lettre.toLowerCase() != lettre.toUpperCase()) return false;
  }
  return false;
}

/// Pose [enfant] en sens droite-gauche quand [texte] est un contenu arabe,
/// même dans une interface française ; sinon rend [enfant] tel quel.
Widget dirigerContenuArabe(String texte, Widget enfant) =>
    commenceParArabe(texte)
    ? Directionality(textDirection: TextDirection.rtl, child: enfant)
    : enfant;

/// Le titre ou la description d'un document.
///
/// - Un contenu arabe a la police du Coran et se lit de droite a gauche, meme
///   dans une interface francaise ; un contenu francais se lit de gauche a
///   droite, meme dans une interface arabe (son point final reste a sa fin), et
///   s'aligne avec le reste de la page.
/// - Des mots ecrits par l'application ([deLApplication]) gardent la police et
///   le sens de l'interface.
class TexteContenu extends StatelessWidget {
  /// Cree le texte.
  const TexteContenu(
    this.texte, {
    required this.style,
    super.key,
    this.deLApplication = false,
    this.lignes,
  });

  /// Le texte.
  final String texte;

  /// Son style, hors police.
  final TextStyle style;

  /// Vrai quand ces mots viennent des textes de l'application.
  final bool deLApplication;

  /// Le nombre de lignes montrees, en mots entiers ; `null` : toutes.
  final int? lignes;

  @override
  Widget build(BuildContext context) {
    if (deLApplication) {
      return TexteSansCoupure(texte, lignesAbrege: lignes, style: style);
    }
    final bool latinEnArabe =
        Directionality.of(context) == TextDirection.rtl &&
        !commenceParArabe(texte);
    final Widget rendu = TexteSansCoupure(
      texte,
      lignesAbrege: lignes,
      style: styleContenuArabe(texte, style),
      textAlign: latinEnArabe ? TextAlign.end : null,
    );
    return latinEnArabe
        ? Directionality(textDirection: TextDirection.ltr, child: rendu)
        : dirigerContenuArabe(texte, rendu);
  }
}
