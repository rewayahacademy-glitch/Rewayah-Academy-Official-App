# La mini-série animée : le studio

Cahier : `docs/current/marque/mini-serie/ORDRE-MINI-SERIE-2026-12-22.md`. Tout est dessiné en code : aucune image toute faite, aucun personnage emprunté.

**Ce dossier est public. L'histoire ne l'est pas** : textes des épisodes, mise en scène et fin vivent dans `prive/` (jamais envoyé sur GitHub), rangé dans le dépôt
Hugging Face privé `rewayah/voix-rewayah`, `serie-2026-12/mini-serie/`.

| Fichier | Ce qu'il fait |
| :--- | :--- |
| `maths.ts` | courbes, membres, et le ressort qui donne la vie au mouvement (`suivre`) |
| `tete.ts` | la tête qui tourne vraiment, les yeux, les sourcils, la bouche, le voile |
| `mains.ts` | les mains, doigt par doigt |
| `gens.ts` | les cinq personnages en corps entier : `personnage(nom, etat, id)` ; `pose(nom, { … })` pour écrire une pose |
| `humeurs.ts` | la bibliothèque des visages (le rire qu'on avale, le regard noir…) |
| `objets.ts` | la pantoufle, la boîte, la valise, les objets, et le chat |
| `decors.ts` | la cuisine, la table, la lampe |
| `lumiere.ts` | la lumière du soir, de la nuit, du jour, posée d'un coup sur le décor et les gens |

Règles qui comptent : une seule lumière pour toute l'image ; les yeux partent avant la tête, la tête avant le corps ; une pose se tient ; le Coran est en haut, dans son étui, personne ne joue à côté.
