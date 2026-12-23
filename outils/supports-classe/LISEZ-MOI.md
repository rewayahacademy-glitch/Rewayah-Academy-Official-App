# Les pages de classe : comment elles sont faites

Des pages normales, que l'enseignant partage comme le Coran de l'application : sans jeu, sans personnage, sans son. Le cap et l'ordre : `docs/current/SUPPORTS-BIBLIOTHEQUE/LIRE-D-ABORD.md`.
**Rien d'ici n'est dans l'application.** Avant tout code : `docs/current/SUPPORTS-BIBLIOTHEQUE/DANS-L-APPLICATION.md`, et l'accord du pilote.

## Ce qu'il y a ici

| Fichier | Ce que c'est |
| :--- | :--- |
| `grands_mots.py` | Compose les trois livres du Coran aux grands mots. Il choisit seulement où finissent les lignes et les pages |
| `largeurs.json` | La largeur de chacun des 1 493 mots, mesurée par l'application elle-même |
| `livres/grands-mots-*.json` | Le résultat : 341 pages pour les enfants, 173 pour les adolescents, 93 pour les adultes. Même format que `web/livres/madina15-*`, plus `largeurLigne`, `lignes` et `debuts` (la première page de chaque sourate) |
| `lettres.json`, `livres/lettres-*.json` | Une seule leçon de lettres, onze lignes, pour choisir la taille, et ses pages aux trois tailles. **À relire par un enseignant** |
| `essai-application/` | L'essai fait sur une copie de l'application, pour photographier la vraie salle. En `.txt` exprès : ce n'est pas du code à livrer |

## Refaire les livres

```
cd outils/supports-classe && python3 grands_mots.py ../.. largeurs.json livres
```

Le texte vient de `web/livres/madina15-*` et n'est jamais retapé. À la fin, le programme relit chaque mot, dans l'ordre, contre ce livre : s'il en manque un, il s'arrête.

**Changer une taille** : `TAILLES`, en haut du programme. `largeur` est la largeur d'une ligne (en nombre de fois la taille du caractère) : plus elle est petite, plus les mots sont grands.

## Où l'on coupe

1. Une sourate commence en haut d'une page.
2. Pour les enfants et les adolescents, chaque verset commence sa ligne.
3. **Une page finit avec un verset.** Seul un verset plus long qu'une page peut se couper, et seulement à un signe de pause imprimé dans le mushaf (« jim » ۚ : on s'arrête ou on continue ; « sala » ۖ : on
   peut s'arrêter, continuer est mieux ; « qala » ۗ : s'arrêter est mieux).
4. **S'il n'a pas de signe, il reste entier** : la page porte une à trois lignes de plus. Une fin de ligne n'est pas un arrêt ; une fin de page, si.
5. Aucune page ne finit sur « Malheur à ceux qui prient » (107:4) sans la suite. Quand c'est possible, aucune ne finit juste avant « sauf… » ou « ceux qui… ».

Le programme refuse d'écrire un livre qui manque aux règles 3 et 5 ; `essais/classe.js` les contrôle encore sur la page.

### Les onze coupures relues le 23/12/2026

La première version en avait onze, dont cinq choisies à la main. **Ces cinq étaient mauvaises** : le cheikh al-Minshâwî lit trois de ces versets d'un seul souffle (89:15, 98:1, 105:1), et s'arrête ailleurs dans les deux
autres (78:40 après « yadâh », 85:10 après « jahannam »). Il en reste quatre, chez les enfants seulement :

| Verset | La page finit sur | Le signe | Le cheikh s'y arrête-t-il ? |
| :--- | :--- | :--- | :--- |
| 85:11 | « al-anhâr » | jim | Oui |
| 98:5 | « az-zakâh » | jim | Oui |
| 98:6 | « fîhâ » | jim | Oui |
| 98:8 | « abadâ » | sala | Oui |

Sept pages d'enfant sont plus longues, pour garder le verset entier : 105:1, 89:15 et 78:38 (cinq lignes), 78:40, 85:10 et 98:5 (six), 98:1 (sept, avec le nom de la sourate et la basmala). Les mots y sont un peu plus petits.

**Encore à faire relire par un enseignant** : ces quatre coupures, et les pages qui finissent juste avant « sauf » ou « ceux qui » (dix-huit, dont 103:2 et 95:5 chez les enfants). Ce sont toutes des fins de versets.

## Mesurer, photographier

Dans une **copie à part** de l'application (`git worktree add --detach <dossier> origin/main`), jamais ici : appliquer `essai-application/lecteur-et-salle.diff.txt`, puis poser les fichiers Dart (sans leur `.txt`) dans
`test/zz/`. `salle_livre_support_test` prouve que la salle partage déjà le livre comme un document ordinaire, et qu'il se rouvre à la page exacte.

```
SORTIE=<dossier>/largeurs.json flutter test test/zz/largeurs_test.dart
LIVRES=<dossier>/livres CAPTURE_DIR=<dossier>/images TAILLES=aujourdhui,enfants,adolescents,adultes flutter test test/zz/salle_grands_mots_test.dart
LIVRES=… CAPTURE_DIR=… GENRE=lettres SOURATE=2 TAILLES=enfants,adolescents,adultes flutter test test/zz/salle_grands_mots_test.dart
LIVRES=… CAPTURE_DIR=… flutter test test/zz/salle_livre_support_test.dart
```

Tailles relevées ainsi le 23/12/2026, en points : élève au téléphone (390) 18 aujourd'hui, puis 32, 41 et 54 ; élève à l'ordinateur (1280) 23, puis 43, 58 et 85 ; enseignant à l'ordinateur 16, puis 29, 37 et 48.

## Contrôler

`node outils/supports-vivants/essais/classe.js <adresse de la page>` ouvre les 614 pages des trois tailles sur sept écrans : aucun mot coupé, aucun mot qui en touche un autre, le texte entier et dans l'ordre, aucune page qui finit là où l'on ne s'arrête pas.

**Ce que cela ne prouve pas** : qu'un enfant de six ans lit bien à cette taille, sur son téléphone. Cela, c'est un enfant qui le dira.
