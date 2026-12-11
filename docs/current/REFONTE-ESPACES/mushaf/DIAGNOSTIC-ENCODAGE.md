# Mushaf : pourquoi des mots s'étirent (diagnostic et correctif)

Lot D4, 03/12/2026. Demande du directeur (PDF du 01/12, page 1) : « corriger les quelques erreurs d'encodage qui
persistent et forcent les mots parfois à s'étirer comme le verset 5 de la 2e sourate ».

## En premier : ce qui est faux, non prouvé

- **Ce n'est pas une erreur d'encodage.** Le texte et la police sont corrects. Le défaut vient de deux règles de
  composition.
- La cause est prouvée par le calcul (HarfBuzz, le moteur de mise en forme que Flutter utilise aussi) et par un rendu
  dans Chromium. **Elle n'est pas prouvée dans l'application Flutter elle-même** : je ne l'ai pas lancée.
- Pour la page 604, je dis que l'édition imprimée centre la ligne « يُوَسۡوِسُ فِي صُدُورِ ٱلنَّاسِ » : c'est mon
  souvenir de l'édition, **je ne l'ai pas vérifié sur un exemplaire**.
- Le correctif 3 (élargir un peu les mots) améliore, il ne règle pas tout : 23 lignes gardent un écart de plus d'un corps.

## 1. Ce qui a été vérifié et écarté

| Piste | Vérification | Résultat |
| :-- | :-- | :-- |
| Caractère absent de la police (repli sur une autre police) | Les 73 caractères distincts des 604 pages comparés à la table `cmap` de `assets/fonts/UthmanicHafs-v-3.0.ttf` | Tous présents, dont U+08F0 à U+08F2 (tanwin ouverts) et U+06D6 à U+06ED. Aucun repli |
| Caractère de contrôle ou invisible dans le texte | Inventaire des caractères de `web/livres/madina15-p*.json` | Aucun (pas de U+200x, pas de U+FEFF) |
| Tatweel (U+0640) parasite | 535 occurrences, toutes dans le texte officiel (porte-hamza : `بِـَٔايَٰتِنَا`) | Normal, sans effet sur l'étirement |
| Rupture de mise en forme par la couleur des signes de pause | `signesEnAccent` ne change que la couleur | Sans effet sur la largeur (déjà vérifié par le lot d'origine) |

## 2. La cause

`lib/features/tc_mushaf/page_madina_15.dart` compose chaque ligne ainsi : chaque mot est mesuré seul, la « largeur de
référence » de la page est celle de sa ligne la plus large, et **chaque autre ligne est étalée sur cette largeur en
répartissant tout le vide entre les mots** (`Row(mainAxisAlignment: spaceBetween)`). Une ligne courte a donc de
grands trous.

### Cause A, certaine : la page 2 n'est pas marquée « centrée »

Dans l'édition imprimée, les pages 1 et 2 ont des lignes courtes et centrées. Le générateur ne marque que la page 1 :

```
tool/generer_layout_madina_15.dart:204
  final int flags = (p == 0 ? 1 : 0) | (termineSourate ? 2 : 0);   // p == 0 : la page 1 seulement
```

Les lignes de la page 2 portent le drapeau 0 (voir `web/livres/madina15-p001-*.json`, page 2 : `T;0;2:5:2:هُمُ ٱلۡمُفۡلِحُونَ`).
La dernière ligne, **Al-Baqara 2:5**, n'a que deux mots et une rosace : ils sont écartelés sur toute la largeur.

| Page 2 | Mots et rosaces | Largeur naturelle / référence | Écart entre deux mots |
| :-- | --: | --: | --: |
| ligne 3 (2:1-2) | 8 | 0,76 | 0,74 corps |
| ligne 4 | 7 | 1,00 | 0,22 |
| ligne 5 | 8 | 0,97 | 0,30 |
| ligne 6 | 9 | 0,96 | 0,30 |
| ligne 7 (2:5, début) | 6 | 0,70 | 1,13 |
| **ligne 8 (2:5, fin)** | **3** | **0,34** | **5,25 corps** |

Une espace normale de la police fait 0,22 corps. 5,25 corps est le pire écart des 8 752 lignes justifiées du livre.

### Cause B, générale : la justification se fait par les espaces seulement

L'édition imprimée remplit ses lignes en **allongeant les lettres** (kashida, formes larges dessinées par le
calligraphe). La police KFGQPC UthmanicHafs n'a qu'une forme par lettre : une ligne que le calligraphe avait allongée
est ici plus courte que ses voisines, et l'application comble la différence avec du vide entre les mots.

Mesure sur les 604 pages (script `analyse.py`, hors dépôt) :

| Écart entre deux mots | Lignes (sur 8 752) |
| :-- | --: |
| médiane | 0,44 corps |
| plus de 0,7 corps | 900 |
| plus de 1 corps (4,5 espaces) | 85 |
| plus de 1,5 corps | 5 |

Les plus touchées après la page 2 : page 604 ligne 14 (114:5, 2,14 corps), page 39 ligne 4 (1,63), page 81 ligne 8
(1,54), page 192 ligne 14 (1,52), page 511 ligne 15 (1,45), page 405 ligne 13 (1,44), page 175 ligne 12 (1,40),
page 474 ligne 10 (1,38), page 427 ligne 14 (1,34), page 557 ligne 1 (1,33). La page du PDF du directeur (467,
Ghafir) en a une : ligne 9, « مِنۢ بَعۡدِهِمۡۖ وَهَمَّتۡ كُلُّ أُمَّةِۭ », 1,20 corps.

Preuve en image : `captures/00-preuve-etirement.png` (maquette `maquettes/preuve-etirement.html`).

## 3. Le correctif, pour l'agent qui codera

Trois changements, du plus sûr au plus discutable. Les deux premiers suffisent à faire disparaître le cas du directeur.

### 3.1 Centrer la page 2 (certain)

`lib/core/tc_coran/layout_madina_15.dart`, dans `analyserPageMadina15`, ligne de texte :

```dart
centree: flags & 1 != 0 || numeroPage == 2,
```

On corrige à la lecture et non dans le générateur : les fichiers `web/livres/` et leur empreinte canonique
(`test/core/tc_coran/layout_madina_15_test.dart`) ne changent pas. Mettre à jour le commentaire du format
(« bit0 = page 1 ») dans `tool/generer_layout_madina_15.dart`. Test à ajouter : toutes les lignes de texte de la page 2
sont `centree`.

À vérifier dans `PageMadina15.build` : quand toutes les lignes sont centrées, `largeurLogique` vaut 0 et le code prend
déjà la plus large des lignes (repli existant) : rien à changer.

### 3.2 Ne jamais écarteler une ligne (garde générale)

`lib/features/tc_mushaf/page_madina_15.dart`, `_LigneTexte.build` : une ligne dont l'écart dépasserait **1,5 corps**
reste courte et centrée, comme une fin de sourate.

```dart
final int n = mesure.elements.length;
final double somme = mesure.largeurNaturelle - (n - 1) * _tailleBase * _ecartMinimal;
final bool tropVide = n < 2 || (largeurLogique - somme) / (n - 1) > _tailleBase * 1.5;
final bool centree = mesure.ligne.centree || tropVide || (mesure.ligne.termineLaSourate && ...);
```

Après 3.1, cette garde centre quatre lignes du livre (page 604 ligne 14, page 39 ligne 4, page 81 ligne 8,
page 192 ligne 14) ; avec 3.3 en plus, une seule (page 604, ligne 14). Elle protège aussi de toute donnée future.
Une ligne centrée au milieu d'une page se voit : c'est un moindre mal, à juger sur la page 39.

### 3.3 Élargir un peu les mots avant d'écarter (à décider par le directeur)

Avant de mettre du vide, chaque ligne peut être mise à l'échelle **horizontale** de 0,97 à 1,04 (3 à 4 % : c'est la
pratique de l'imprimerie depuis le programme hz de Zapf, reprise par pdfTeX). La police et le texte ne sont pas
modifiés, seul le dessin de la ligne l'est.

- Référence de la page : `max(somme * 0,97 + (n - 1) * 0,22)` sur les lignes justifiées.
- Par ligne : `s = clamp((référence - (n - 1) * 0,40) / somme, 0,97, 1,04)`, chaque mot rendu dans
  `SizedBox(width: largeur * s, child: Transform.scale(scaleX: s, alignment: centerRight, ...))`.

Effet calculé sur le livre entier :

| | plus de 0,7 corps | plus de 1 corps | pire |
| :-- | --: | --: | --: |
| Aujourd'hui | 900 | 85 | 5,25 |
| 3.1 seul | 897 | 83 | 2,14 |
| 3.1 + 3.2 | 893 | 79 | 1,45 |
| 3.1 + 3.2 + 3.3 | 292 | 23 | 1,42 |

Les maquettes utilisent 3.1 + 3.2 + 3.3. Sur la page 467, la ligne 9 passe de 1,20 à 1,04 corps : mieux, pas parfait.

### 3.4 Ce qu'il ne faut pas faire

- **Insérer des tatweel (ـ) dans le texte** pour allonger : c'est modifier le texte du Complexe du roi Fahd, que sa
  licence interdit d'altérer (`assets/fonts/LICENSE-UthmanicHafs.txt`, `docs/current/coran/DONNEES-MUSHAF-MADINA-15.md`).
- `TextAlign.justify` de Flutter : il n'ajoute que des espaces, comme aujourd'hui.

## 4. La vraie fidélité, plus tard (hors de ce lot)

Les applications de référence n'ont pas ce défaut parce qu'elles n'utilisent pas une police unique :

- **Quran.com** et l'application du **Complexe du roi Fahd** emploient les polices QCF : 604 fichiers, un par page, où
  chaque mot est un dessin déjà allongé comme dans l'édition (documentation Quran Foundation, « Integrating Quran Font
  Rendering » : « QCF (Glyph-Based) : pixel-perfect Mushaf rendering ; requires per-page font loading »). Le paquet
  Flutter `qcf_quran` fait de même.
- **Tarteel** publie ces mêmes polices page par page (QUL, « QPC V2 Font »).
- **DigitalKhatt** justifie par une police paramétrique qui allonge les lettres (« curvilinear expansion »).

Passer aux polices QCF donnerait la page exacte de l'édition, sans aucun trou. Coût : 604 fichiers à servir par
tranche (le moteur des livres sait déjà le faire), un texte en codes de glyphes au lieu du texte lisible, et la licence
à vérifier. C'est une décision du directeur (question 2 de `SPEC.md` §10).
