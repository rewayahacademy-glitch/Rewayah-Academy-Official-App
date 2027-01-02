// Fichier ecrit par outils/supports-classe/a-dire.py (branche
// claude/supports-vivants), depuis
// docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md. Ne pas le
// modifier a la main.

import '../livres/ressource_livre.dart';

/// La feuille « A dire » de l'enseignant, pour tous les livres de classe.
const RessourceLivre feuilleEnseignantClasse = RessourceLivre(
  id: 'classe/a-dire',
  nature: NatureRessource.donnees,
  source: SourceWeb('livres/a-dire-c5faad9b.json'),
  empreinte: 'c5faad9baa3c551da65537dad1adac8f9c65140ec25f684b18baa73ec923260e',
  taille: 24928,
);

/// La meme feuille, en anglais et en arabe (`a-dire-langues.json`).
const Map<String, RessourceLivre> feuilleEnseignantAutresLangues =
    <String, RessourceLivre>{
      'en': RessourceLivre(
        id: 'classe/a-dire-en',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-en-5c3e35d4.json'),
        empreinte:
            '5c3e35d451e39f784b134c34d2b36b5ed8d4e8f49a6c28fcab9398875bf36cc0',
        taille: 23291,
      ),
      'ar': RessourceLivre(
        id: 'classe/a-dire-ar',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-ar-b7778d22.json'),
        empreinte:
            'b7778d2211f06f0e642442d0c98b6289b607392e2c37f6d81b83358ee4834407',
        taille: 30332,
      ),
    };
