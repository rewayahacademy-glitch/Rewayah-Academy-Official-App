# Décision du 03/12/2026 : aucune « lèvre », aucun motif générique d'IA, rien de déplacé sans ordre

Deux ordres du directeur donnés le 03/12/2026, en regardant les maquettes de la refonte des espaces. Ils
s'appliquent à toute l'application, aux maquettes et aux courriels, sans date de fin. Ils prévalent sur
toute maquette, spec ou composant antérieur qui les contredit.

## 1. La lèvre est interdite partout

> « cette lèvre est interdite dans toute l'app. je ne veux pas de générique IA. consulte les outils
> nécessaires pour ne pas en faire. » (directeur, 03/12/2026, capture d'une carte « Point de fin de séance »
> bordée d'un trait rouge à gauche)

**La lèvre** : une bordure ou une barre de couleur posée sur un seul côté d'un élément. L'élément peut être
une carte, une ligne de liste, un bandeau, une alerte, une citation ou l'élément actif d'une navigation. Le
plus souvent c'est un trait vertical de 2 à 6 points à gauche, en couleur d'accent ou de statut.

**À la place :**
- Rien. La gravité se dit par un mot ou une pastille pâle à texte foncé de la même teinte, ou par l'ordre
  de la pile (le plus grave en premier).
- Si la teinte doit vraiment se voir : un fond entier très légèrement teinté.

**N'est pas une lèvre :**
- Un filet neutre qui sépare deux zones de mise en page, comme le bord d'une barre latérale ou un séparateur
  de colonnes.
- Le trait d'une ligne de temps ou d'un arbre qui relie des éléments.
- Un cadre complet sur les quatre côtés, comme le cadre du mushaf.

## 2. Les motifs génériques d'IA sont interdits

Source : la compétence `design-taste-frontend`, que le directeur a désignée le 14/11 (consigne 19) pour
arbitrer les choix d'interface. On a retenu son registre des tics des écrans générés,
`references/app-screens.md` §13 et §14, et `references/tells.md`.

| Interdit | À la place |
| :--- | :--- |
| La lèvre (§1) | Un mot, une pastille pâle, l'ordre, ou un fond entier légèrement teinté |
| Une icône dans un carré ou un rond teinté, répétée sur chaque ligne d'une liste ou en tête de chaque carte | Une icône simple sans fond là où elle aide, ou aucune |
| Les dégradés sur les fonds, boutons, cartes et textes | Des aplats. Seuls les éléments de marque déjà validés (logo, Praxis) gardent les leurs |
| Les lueurs, le verre, le flou d'arrière-plan | Des surfaces opaques, à un pas de teinte du fond |
| Une ombre sur ce qui ne flotte pas | Un pas de teinte. L'ombre reste pour ce qui flotte : menu, fenêtre, barre du bas, barre d'actions de la salle |
| De petites étiquettes en capitales espacées, un petit titre au-dessus d'un titre, des pastilles décoratives « Nouveau » | La casse de la phrase, à une taille lisible ; l'information dans le titre |
| Les emoji dans l'interface | Des mots |
| Les numéros décoratifs 01 / 02 / 03 | L'ordre se lit par la position ; une vraie liste numérotée seulement si l'ordre compte |
| Les puces de statut saturées à texte blanc | Une teinte pâle, avec un texte foncé de la même teinte |
| Des rangées de cartes identiques à icône en tête | Une liste, ou une composition propre au contenu |
| Une salutation avec emoji, une bannière illustrée en tête d'accueil | Un titre nominal ; la chose à faire d'abord |
| Des chiffres et des noms bidons (« 10 000+ », John Doe) | Des données vraisemblables, issues du produit |

**La marque reste (directeur, 03/12/2026 : « ne supprime pas non plus tout le branding de marque, l'arche, le logo quand c'est nécessaire »).** Retirer les motifs génériques ne veut pas dire retirer l'identité. Le logo, le symbole, l'arche et l'ornement (`assets/brand/logo/`, compétence `marque-rewayah`) restent à leur place : en tête de la barre latérale, sur les écrans d'accueil, de chargement et de connexion, et dans les états vides quand ils aident. Ils ne sont jamais redessinés à la main : on prend le vrai fichier, jamais un « R » dans un carré. Seule exception, de la marque elle-même : aucun logo dans une page du Coran ; l'ornement propre du mushaf (cadre, cartouche, bornes) reste celui de l'application.

**Le violet et la lavande sont la marque de Rewayah** (`marque-rewayah`). La compétence les déconseille par
goût de son auteur, mais la marque prévaut : ils ne sont pas visés.

## 3. Ne rien déplacer sans ordre

> « sur les maquettes je commence à voir que tu déplaces des choses que je n'ai pas dit de déplacer comme
> la barre des actions sur web, son emplacement actuel est bon ce sont les détails que j'ai cités qui
> grincent. » (directeur, 03/12/2026)

Une refonte ou une correction garde chaque élément à son emplacement actuel, sauf déplacement demandé par
le directeur. Ce déplacement se prouve par sa phrase citée, ou par sa maquette (numéro de l'image). Toute
maquette et tout lot d'interface portent le tableau « Ce qui bouge par rapport à l'application actuelle » :

| Élément | Avant → après | Phrase du directeur, ou maquette, qui le demande |
| :--- | :--- | :--- |

Une ligne sans source n'a pas le droit d'exister. L'élément revient à sa place, et l'idée peut rester comme
proposition écrite, non dessinée.

## 4. Contrôle avant de dire qu'un écran est fini

- **Recherche dans le code ou le CSS touché.** Côté Flutter : `Border(left:`, `BorderDirectional(start:`,
  les barres étroites colorées dans une `Row` ou un `Stack`, `LinearGradient`, `BoxShadow` sur une carte au
  repos, `BackdropFilter`, `letterSpacing` avec `toUpperCase`. Côté HTML : `border-left`, `gradient`,
  `box-shadow`, `text-transform: uppercase` avec `letter-spacing`. Chercher aussi les emoji dans
  `assets/i18n`.
- **Un regard sur chaque capture**, à 412, 1280 et 1440. Ce qui se voit est vrai, quoi que dise le code.
- **Dans le bilan du lot**, la liste de ce qui a été retiré, et le tableau du §3.

## 5. Ce qui reste à faire

- Inventaire des lèvres et des autres motifs dans `lib/` (audit du pilote du 03/12/2026), puis un lot qui
  retire toutes les lèvres de l'application sans rien déplacer.
- Les autres motifs déjà présents dans l'application sont inventoriés. Leur retrait se fait écran par écran,
  dans les lots de la refonte, jamais en même temps qu'un déplacement.
