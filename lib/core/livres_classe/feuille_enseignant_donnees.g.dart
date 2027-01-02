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

/// La meme feuille, en anglais et en arabe (`a-dire-langues.json`).
const Map<String, RessourceLivre> feuilleEnseignantAutresLangues =
    <String, RessourceLivre>{
      'en': RessourceLivre(
        id: 'classe/a-dire-en',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-en-216d802b.json'),
        empreinte:
            '216d802bc9008fff8cef61b871aa7663a8bc06ad95052ac034b3054ca30dd011',
        taille: 23881,
      ),
      'ar': RessourceLivre(
        id: 'classe/a-dire-ar',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-ar-7067deea.json'),
        empreinte:
            '7067deea5f105c21f5e5c7a8179697d5252cd551c198cbc0a15db60934ab5b7e',
        taille: 31206,
      ),
    };
