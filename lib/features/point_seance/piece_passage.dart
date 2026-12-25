import 'package:flutter/widgets.dart';

import '../../core/livres_classe/livre_classe.dart';
import '../../core/passage/passage.dart';
import '../../core/passage/suite_reperes.dart' show supportCoran;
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
