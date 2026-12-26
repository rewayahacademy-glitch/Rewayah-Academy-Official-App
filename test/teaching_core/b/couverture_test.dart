import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';

import 'faux/faux_ports_b.dart';

/// La couverture d'un document vient de son type, jamais du hasard (pilote,
/// 24/12/2026). Son dessin : `test/widgets/couverture_document_test.dart`.
void main() {
  test('la meme ressource donne toujours la meme couverture', () {
    final LibraryResource r = ressource(id: 'abc-123', type: TypeRessource.pdf);
    expect(CouvertureRessource.pour(r).type, TypeRessource.pdf);
    expect(const CouvertureRessource.coran().type, TypeRessource.quran);
  });

  test('une sorte par chose qu on reconnait : un texte, une image, un '
      'enregistrement, une video, un lien', () {
    expect(
      <TypeRessource, SorteDocument>{
        for (final TypeRessource t in TypeRessource.values)
          t: SorteDocument.de(t),
      },
      <TypeRessource, SorteDocument>{
        TypeRessource.quran: SorteDocument.document,
        TypeRessource.texteStructure: SorteDocument.document,
        TypeRessource.pdf: SorteDocument.document,
        TypeRessource.lecon: SorteDocument.document,
        TypeRessource.image: SorteDocument.image,
        TypeRessource.audio: SorteDocument.audio,
        TypeRessource.video: SorteDocument.video,
        TypeRessource.lienExterne: SorteDocument.lien,
      },
    );
  });
}
