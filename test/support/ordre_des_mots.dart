import 'package:flutter/material.dart';

/// Les [mots] de [phrase] dans l'ordre ou l'oeil les rencontre de droite a
/// gauche, une fois la phrase posee dans une page arabe.
List<String> motsDeDroiteAGauche(String phrase, List<String> mots) {
  final TextPainter peintre = TextPainter(
    text: TextSpan(text: phrase, style: const TextStyle(fontSize: 16)),
    textDirection: TextDirection.rtl,
  )..layout();
  double droite(String mot) {
    final int debut = phrase.indexOf(mot);
    return peintre
        .getBoxesForSelection(
          TextSelection(baseOffset: debut, extentOffset: debut + mot.length),
        )
        .map((TextBox b) => b.right)
        .reduce((double a, double b) => a > b ? a : b);
  }

  final Map<String, double> places = <String, double>{
    for (final String mot in mots) mot: droite(mot),
  };
  peintre.dispose();
  return mots.toList()
    ..sort((String a, String b) => places[b]!.compareTo(places[a]!));
}
