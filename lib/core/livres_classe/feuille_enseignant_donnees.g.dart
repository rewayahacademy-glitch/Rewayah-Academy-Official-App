// Fichier ecrit par outils/supports-classe/a-dire.py (branche
// claude/supports-vivants), depuis
// docs/current/SUPPORTS-BIBLIOTHEQUE/A-DIRE-PAR-L-ENSEIGNANT.md. Ne pas le
// modifier a la main.

import '../livres/ressource_livre.dart';

/// La feuille « A dire » de l'enseignant, pour tous les livres de classe.
const RessourceLivre feuilleEnseignantClasse = RessourceLivre(
  id: 'classe/a-dire',
  nature: NatureRessource.donnees,
  source: SourceWeb('livres/a-dire-3dc12751.json'),
  empreinte: '3dc12751559c75cbf560b868a4e241f3745089d825e8ba6f8e756bddbda6eed6',
  taille: 25613,
);

/// La meme feuille, en anglais et en arabe (`a-dire-langues.json`).
const Map<String, RessourceLivre> feuilleEnseignantAutresLangues =
    <String, RessourceLivre>{
      'en': RessourceLivre(
        id: 'classe/a-dire-en',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-en-c4d30968.json'),
        empreinte:
            'c4d309683fe56b17052b6e33e5ff8ad47e53869ab05166f586a966734d53e15a',
        taille: 23644,
      ),
      'ar': RessourceLivre(
        id: 'classe/a-dire-ar',
        nature: NatureRessource.donnees,
        source: SourceWeb('livres/a-dire-ar-97e43c2b.json'),
        empreinte:
            '97e43c2b82527922ba75a7b535b3f51ecf52ec124e85fd730f3979f733d55588',
        taille: 30507,
      ),
    };
