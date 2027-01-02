# ESSAIS-0101 (01/01/2027), copie locale, données fictives

- `eleve-avant-enseignant.png` : l'élève entré le premier (`tool/salle/avant_enseignant.mjs`).
- `retour-60s_eleve.png` : l'enseignant sorti depuis 60 s (`tool/salle/cours_complet.mjs retour`).
- `direction-dedans_direction.png` : la direction entrée visible (`tool/salle/cours_complet.mjs direction`). Dépassé le 02/01 : l'entrée visible passe désormais par « Cours en direct » (#1239).

| Mesure (`tool/salle/renegociation.mjs --tardif --tours=2`) | Avant | Après |
| :-- | :-- | :-- |
| Secondes entre le refus du téléphone et la liaison neuve | 15,8 et 15,3 | 1,0 et 0,9 |
| Lectures de l'écran où l'enseignant présent est dit parti | 16 | 0 |

## Éclairs à l'écran (02/01/2027)

- `eclair-bruit-avant.png` : l'enseignant ne parle pas, son micro capte un bruit d'un quart de seconde ; la lumière de la
  parole apparaît et disparaît en 250 à 450 ms (4 fois sur 4). Après correction : 0 fois. Contre-épreuve : 4 phrases
  avec des silences entre les mots, 4 allumages stables de 5,6 à 6,4 s.
- `cadres-avant.png` puis `cadres-apres.png` : une caméra s'allume ; avant, « Vous » se pose sur l'enseignant.
- **Non prouvé** : une image noire de 50 ms à la place de la vidéo, vue quatre fois, puis aucune en 225 s d'essais
  comparés. Cause non établie, rien de corrigé. Les traits verts décrits par le directeur n'ont pas été reproduits.
