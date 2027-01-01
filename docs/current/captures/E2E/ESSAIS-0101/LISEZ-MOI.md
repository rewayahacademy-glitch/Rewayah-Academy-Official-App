# ESSAIS-0101 (01/01/2027), copie locale, données fictives

- `eleve-avant-enseignant.png` : l'élève entré le premier (`tool/salle/avant_enseignant.mjs`).
- `retour-60s_eleve.png` : l'enseignant sorti depuis 60 s (`tool/salle/cours_complet.mjs retour`).
- `direction-dedans_direction.png` : la direction entrée visible (`tool/salle/cours_complet.mjs direction`).

| Mesure (`tool/salle/renegociation.mjs --tardif --tours=2`) | Avant | Après |
| :-- | :-- | :-- |
| Secondes entre le refus du téléphone et la liaison neuve | 15,8 et 15,3 | 1,0 et 0,9 |
| Lectures de l'écran où l'enseignant présent est dit parti | 16 | 0 |
