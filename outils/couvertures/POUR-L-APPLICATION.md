# Les couvertures des six livres, pour l'application

Pour la session qui tient la carte de la Bibliothèque. Le directeur, 23/12/2026 : « tu dois ajouter une traduction pour chaque nom en petits caractères sauf si l'app est en arabe, là pas besoin. Utilise des couleurs différentes pour chaque
livre. » Il a choisi le style **« Le jardin »** le même soir (22 h 00 UTC, sur la page de maquettes), puis : « il faut juste augmenter un peu la lisibilité des noms » (22 h 05). Les images d'ici sont celles d'après cette retouche. Le pilote : une seule image par livre ; la traduction est un texte que l'application pose.

Pour voir le résultat : https://claude.ai/artifact/QQLi96Ni3nwZV9itQMjUFc

## Les images

`outils/couvertures/images/<livre>.webp`, sur la branche `claude/peaceful-babbage-kw51qm` : six images, 1500 sur 2000, 146 à 182 Ko. **Six et non plus huit** : « Les lettres », « Les voyelles » et « Lire dans le Coran » sont réunis dans un seul livre,
« Apprendre à lire » (décision du pilote, 23/12/2026, 22 h 21, transmise par la session des supports) ; leurs trois images sont retirées. Même image dans toutes les langues et dans les deux thèmes. Rapport 3 sur 4, celui de
`VignetteRessource.rapport` : rien n'est coupé, à part l'arrondi des coins (16), qui est prévu.

Chaque image porte le titre arabe orné et une **bande vide** encadrée, au même endroit dans les six. À déposer comme couverture de chaque document (la « vignette »).

## Le texte à poser dans la bande

Tout se compte en parts de la carte (largeur L, hauteur H = L × 4/3) : la règle vaut à toutes les tailles.

| | Valeur |
| :--- | :--- |
| Boîte | gauche 0,153 L ; largeur 0,694 L ; haut 0,710 H ; hauteur 0,098 H |
| Position du texte | centré dans la boîte, dans les deux sens |
| Police | DM Sans, graisse 700. En arabe : Uthman Taha Naskh |
| Taille | 0,067 L. En arabe : 0,056 L |
| Une ligne | toujours. Si le nom est trop long, il rapetisse pour tenir ; jamais coupé, jamais sur deux lignes |
| Couleur | blanc `#FFFFFF` ; pour « grands mots » seulement, violet `#4E2983`. **La même en clair et en sombre** : la couverture ne change pas avec le thème, donc ne pas lire une couleur du thème |
| Contraste | 5,0 au moins sur chaque fond (mesuré) |

**Quand le poser, quand ne pas le poser**

1. Seulement quand l'image déposée est vraiment à l'écran. Tant qu'elle charge, ou si elle échoue, c'est la couverture par défaut qui se voit : pas de texte dessus.
2. Seulement pour ces six livres. Un document déposé avec une autre image n'a pas de bande.
3. Seulement si la carte fait au moins 110 points de large. En dessous (« Continuer », « En cours »), le nom ferait moins de 6 points : la bande vide passe pour un ornement.
4. Il ne suit pas l'agrandissement des textes du téléphone et ne se lit pas au lecteur d'écran : le nom du livre est déjà écrit sous la couverture, à la bonne taille.
5. La boîte ne se retourne pas quand l'application est en arabe (gauche reste gauche).

## Les mots

| Fichier | Français | Anglais | Espagnol | Portugais | Arabe |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `moushaf` | Le Coran | The Quran | El Corán | O Alcorão | مصحف المدينة |
| `amma` | Juz 'Amma en grands mots | Juz 'Amma in large print | Juz 'Amma en letra grande | Juz 'Amma em letra grande | بخطّ كبير، مع سورة الفاتحة |
| `apprendre` | Apprendre à lire | Learning to read | Aprender a leer | Aprender a ler | من الحروف إلى السور القصيرة |
| `ablutions` | Les ablutions | The ablutions | La ablución | A ablução | خطوة بخطوة |
| `priere` | La prière | The prayer | La oración | A oração | خطوة بخطوة |
| `invocations` | Les invocations quotidiennes | Daily invocations | Las invocaciones diarias | As invocações diárias | من الاستيقاظ إلى النوم |

- **En arabe, ce n'est pas une traduction** : c'est une courte précision (« des lettres aux sourates courtes », « pas à pas »), pour que la bande ne reste pas vide. La même place, le même code : un mot par langue.
- Le français et l'anglais reprennent les mots déjà écrits dans l'application quand ils existent. **L'espagnol et le portugais n'ont été relus par personne** ; l'application ne les a pas encore. **Les six noms, titres et précisions en arabe compris, sont
  approuvés par le directeur** (23/12/2026, 23 h 19 UTC). Un nom se corrige ici et dans les textes de l'application, sans refaire une image.

## Un exemple, à adapter (écrit ici, pas essayé dans l'application)

```dart
/// Le nom du livre, posé dans la bande vide de sa couverture. À mettre dans le `Stack` de `VignetteRessource`, après l'image déposée.
LayoutBuilder(builder: (context, c) {
  final l = c.maxWidth, h = c.maxHeight;
  if (l < 110) return const SizedBox.shrink();
  return Stack(children: [
    Positioned(
      left: l * .153, width: l * .694, top: h * .710, height: h * .098,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(nom, maxLines: 1, textScaler: TextScaler.noScaling, style: /* DM Sans 700, taille l * .067, encre du livre */),
        ),
      ),
    ),
  ]);
})
```

## Refaire une image

`node collection.cjs <dossier>` (la bande vide), puis la convertir en webp. `node collection.cjs <dossier> 1 jardin toutes` donne en plus un aperçu avec le texte dans chaque langue.
