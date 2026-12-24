# Les noms des sourates : une seule écriture (24/12/2026)

Le pilote, 24/12/2026 : « le Coran de l'application les écrit à l'anglaise (« Al-Faatiha », « An-Naas ») alors que le
vocabulaire de l'académie, les livres et la feuille « À dire » écrivent « Al-Fatiha », « An-Nâs » […] en français, la table
du Coran prend l'écriture de l'académie ; anglais et arabe selon leur usage ; l'en-tête du lecteur suit ».

## D'abord : ce qui n'est pas prouvé

- Rien n'est en ligne tant que la demande n'est pas fusionnée. Elle vient derrière #1121 (tablette et ordinateur).
- Les images viennent des tests de l'application.

## Ce qui change

- **Une seule liste, trois langues** : « An-Nâs » en français, « An-Nas » en anglais, « الناس » en arabe. La table du Coran,
  l'en-tête du lecteur, la recherche, le menu d'un verset, la salle, les livres, le cahier, la carte « On reprend » de
  l'enseignant et l'inscription lisent tous cette liste. Avant, il y en avait deux.
- **Les noms arabes sont ceux du Mushaf de Médine.** Le corpus en écrivait quatre avec une hamza de trop ou de moins :
  Ibrâhîm, Al-Insân, Al-Infitâr, Al-Inshiqâq.
- **En arabe, le nom ne s'écrit plus deux fois** l'un sous l'autre.
- **On trouve une sourate en tapant le nom affiché**, en français ou en anglais : vérifié pour les 114.
- **« 18 » dans la recherche** montre la sourate 18 et la page 18. Les deux lignes avaient la même clé interne : réparé.

| Image | Ce qu'il faut regarder |
| :-- | :-- |
| `table-fr-1`, `table-fr-590` | la table en français, « Vous êtes ici » |
| `table-en-590`, `table-ar-590` | la même en anglais et en arabe |
| `recherche-18-fr` | la sourate et la page, deux lignes |

Les images se refont avec `CAPTURE_DIR=<dossier> flutter test test/capture/langues_recherche_coran_capture_test.dart`.
