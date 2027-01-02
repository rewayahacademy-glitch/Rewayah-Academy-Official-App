// Fichier ecrit par outils/supports-classe/a-dire.py (branche
// claude/supports-vivants), depuis
// docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md. Ne pas le
// modifier a la main.

import '../livres/ressource_livre.dart';

/// La feuille « A dire » de l'enseignant, pour tous les livres de classe.
const RessourceLivre feuilleEnseignantClasse = RessourceLivre(
  id: 'classe/a-dire',
  nature: NatureRessource.donnees,
  source: SourceWeb('livres/a-dire-da76b461.json'),
  empreinte: 'da76b461334ed3103be327ef13fc542d6b98de3801f926b8b678afe7dea0b0a8',
  taille: 25622,
);

/// La meme feuille, en anglais, en arabe, en espagnol et en
/// portugais (`a-dire-langues.json`).
const Map<String, RessourceLivre> feuilleEnseignantAutresLangues =
    <String, RessourceLivre>{
      'en': RessourceLivre(
        id: 'classe/a-dire-en',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-en-bbdf7ec5.json'),
        empreinte:
            'bbdf7ec542a7b47c0df8cf86b47c26afa88488afd901ea20bb2dde6ed4787abf',
        taille: 23887,
      ),
      'ar': RessourceLivre(
        id: 'classe/a-dire-ar',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-ar-8b1f1fbb.json'),
        empreinte:
            '8b1f1fbbf1d694f7aa282b0b7f4b19adab67ec74f89a140a5cbd2643ca1e1dc2',
        taille: 31169,
      ),
      'es': RessourceLivre(
        id: 'classe/a-dire-es',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-es-2eda1814.json'),
        empreinte:
            '2eda1814629d4a0d0ed211b7cb086ab3e3a641dedb1acaefec309fca522699a8',
        taille: 24595,
      ),
      'pt': RessourceLivre(
        id: 'classe/a-dire-pt',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-pt-a0cbd8b4.json'),
        empreinte:
            'a0cbd8b4374e5999dd648f0a14380a04ba74964d83e2d9d03c10494e55533ee6',
        taille: 23777,
      ),
    };
