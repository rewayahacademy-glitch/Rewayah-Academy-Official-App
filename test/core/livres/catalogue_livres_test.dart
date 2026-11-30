// LIVRES-1 : chaque ligne du catalogue dit la verite sur son fichier. Un
// fichier change sans que sa ligne change : ce test echoue.

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/catalogue_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';

void main() {
  for (final RessourceLivre r in policesCoran) {
    test('${r.id} : empreinte et taille relues sur le fichier', () {
      final String chemin = (r.source as SourceApplication).chemin;
      final List<int> octets = File(chemin).readAsBytesSync();
      expect(octets.length, r.taille);
      expect(sha256.convert(octets).toString(), r.empreinte);
      expect(r.nature, NatureRessource.police);
      expect(r.garder, isTrue);
    });
  }

  test('le miroir lu par verifier_jetons est celui du catalogue', () {
    expect(policesLivres, <String, String>{
      for (final RessourceLivre r in policesCoran)
        r.famille!: (r.source as SourceApplication).chemin,
    });
  });

  test('la police de la page de Medine est celle du catalogue', () {
    expect(policeCoranHafs.famille, FamilleMushaf15L.nom);
    expect(
      (policeCoranHafs.source as SourceApplication).chemin,
      FamilleMushaf15L.fichier,
    );
  });

  test('une nouvelle version change la cle', () {
    const RessourceLivre v2 = RessourceLivre(
      id: 'police/UthmanicHafs',
      nature: NatureRessource.police,
      source: SourceApplication('assets/fonts/UthmanicHafs-v-3.0.ttf'),
      empreinte:
          'ffff602425fb4190327ab9e1a2e8ed2f53dceaf595d8ccc29ac32b8b209ad398',
      taille: 301396,
    );
    expect(v2.cle, isNot(policeCoranHafs.cle));
    expect(policeCoranHafs.cle, 'police/UthmanicHafs@5c47602425fb4190');
  });
}
