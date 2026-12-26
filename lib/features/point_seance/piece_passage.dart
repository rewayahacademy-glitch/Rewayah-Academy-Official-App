import 'package:flutter/widgets.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/passage/passage.dart';
import '../../core/passage/suite_reperes.dart' show supportCoran;
import '../livres_classe/libelles_livre_classe.dart';
import '../passage/mots_du_passage.dart';
import '../passage/passage_coran.dart';
import '../passage/passage_livre.dart';

/// La page ou [passage] se marque ([onPassage]) ou se lit : celle du Coran, ou
/// celle de nos livres. `null` pour un document ou un son : on dit seulement ou
/// il est. Une edition que cette version de l'application ne connait pas se dit
/// dans la piece meme.
/// [marge], [enTete], [aCote] : voir `CadreDuPassage`.
Widget? piecePassage(
  Passage passage, {
  Key? key,
  ValueChanged<Passage>? onPassage,
  double marge = 0,
  Widget? enTete,
  Widget? aCote,
}) {
  if (passage.support == supportCoran) {
    return PassageCoran(
      key: key,
      passage: passage,
      onPassage: onPassage,
      marge: marge,
      enTete: enTete,
      aCote: aCote,
    );
  }
  if (LivreClasse.deRessource(passage.support) == null) return null;
  return PassageLivre(
    key: key,
    passage: passage,
    onPassage: onPassage,
    marge: marge,
    enTete: enTete,
    aCote: aCote,
  );
}

/// [mots] d'un passage, avec le nom de son livre : « Apprendre a lire, lecon 12,
/// lignes 3 a 8 ». Le Coran se dit deja par sa sourate.
String avecSonLivre(Passage passage, String mots) =>
    switch (LivreClasse.deRessource(passage.support)) {
      final LivreClasse livre
          when livre != LivreClasse.coran && mots != titreLivreClasse(livre) =>
        t.cahierEleve.duLivre(
          livre: titreLivreClasse(livre),
          quoi: mots[0].toLowerCase() + mots.substring(1),
        ),
      _ => mots,
    };

/// Tout ce qu'un passage dit de lui, son livre compris.
String passageEnEntier(Passage passage) =>
    avecSonLivre(passage, passage.enMots);
