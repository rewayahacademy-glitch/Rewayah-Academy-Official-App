# Les pages de classe : comment elles sont faites

Des pages normales, que l'enseignant partage comme le Coran de l'application : sans jeu, sans personnage, sans son. Le cap et l'ordre : `docs/current/SUPPORTS-BIBLIOTHEQUE/LIRE-D-ABORD.md`.
**Rien d'ici n'est dans l'application.** Avant tout code : `docs/current/SUPPORTS-BIBLIOTHEQUE/DANS-L-APPLICATION.md`, et l'accord du pilote.

## Ce qu'il y a ici

| Fichier | Ce que c'est |
| :--- | :--- |
| `grands_mots.py` | Compose les trois livres du Coran aux grands mots. Il choisit seulement où finissent les lignes et les pages |
| `largeurs.json` | La largeur de chacun des 1 493 mots, mesurée par l'application elle-même |
| `livres/grands-mots-*.json` | Le résultat : 346 pages pour les enfants, 173 pour les adolescents, 93 pour les adultes. Même format que `web/livres/madina15-*`, plus `largeurLigne`, `lignes` et `debuts` (la première page de chaque sourate) |
| `lettres.json`, `livres/lettres-*.json` | Une seule leçon de lettres, onze lignes, pour choisir la taille, et ses pages aux trois tailles. **À relire par un enseignant** |
| `essai-application/` | L'essai fait sur une copie de l'application, pour photographier la vraie salle. En `.txt` exprès : ce n'est pas du code à livrer |

## Refaire les livres

```
cd outils/supports-classe && python3 grands_mots.py ../.. largeurs.json livres
```

Le texte vient de `web/livres/madina15-*` et n'est jamais retapé. À la fin, le programme relit chaque mot, dans l'ordre, contre ce livre : s'il en manque un, il s'arrête.

**Changer une taille** : `TAILLES`, en haut du programme. `largeur` est la largeur d'une ligne (en nombre de fois la taille du caractère) : plus elle est petite, plus les mots sont grands.

## Où l'on coupe

1. Une sourate commence en haut d'une page. Une page finit avec un verset, sauf si le verset est plus long qu'elle.
2. Pour les enfants et les adolescents, chaque verset commence sa ligne.
3. Un long verset se coupe là où le cheikh al-Minshâwî reprend son souffle (`outils/supports-vivants/lecons/lecteur-mesures.json`), ou à un signe de pause du mushaf.

Onze pages d'enfant finissent au milieu d'un verset ; aucune pour les adolescents ni pour les adultes. **À relire par un enseignant**, surtout les cinq choisies à la main (`COUPES`) :

| Verset | La page finit après | D'où vient la coupe |
| :--- | :--- | :--- |
| 78:40 | le quatrième mot | à la main |
| 85:10 | le cinquième mot | à la main |
| 89:15 | le huitième mot | à la main |
| 98:1 | le quatrième mot | à la main |
| 105:1 | le cinquième mot | à la main |
| 78:38 | le cinquième mot | signe de pause du mushaf |
| 78:39, 85:11, 98:5, 98:6, 98:8 | les 3e, 11e, 8e, 12e et 12e mots | souffle du cheikh |

## Mesurer, photographier

Dans une **copie à part** de l'application (`git worktree add --detach <dossier> origin/main`), jamais ici : appliquer `essai-application/lecteur-et-salle.diff.txt`, puis poser les trois fichiers Dart (sans leur `.txt`)
dans `test/zz/`.

```
SORTIE=<dossier>/largeurs.json flutter test test/zz/largeurs_test.dart
LIVRES=<dossier>/livres CAPTURE_DIR=<dossier>/images TAILLES=aujourdhui,enfants,adolescents,adultes flutter test test/zz/salle_grands_mots_test.dart
LIVRES=… CAPTURE_DIR=… GENRE=lettres SOURATE=2 TAILLES=enfants,adolescents,adultes flutter test test/zz/salle_grands_mots_test.dart
```

Tailles relevées ainsi le 23/12/2026, en points : élève au téléphone (390) 18 aujourd'hui, puis 32, 41 et 54 ; élève à l'ordinateur (1280) 23, puis 43, 58 et 85 ; enseignant à l'ordinateur 16, puis 29, 37 et 48.

## Contrôler

`node outils/supports-vivants/essais/classe.js <adresse de la page>` ouvre les 619 pages des trois tailles sur sept écrans : aucun mot coupé, aucun mot qui en touche un autre, le texte entier et dans l'ordre.

**Ce que cela ne prouve pas** : qu'un enfant de six ans lit bien à cette taille, sur son téléphone. Cela, c'est un enfant qui le dira.
