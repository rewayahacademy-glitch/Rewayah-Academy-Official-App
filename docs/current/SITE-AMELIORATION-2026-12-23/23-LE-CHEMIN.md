# « Le chemin » sur l'accueil du site

25/12/2026. À côté de « Toute la famille dans un seul compte », le site promet qu'un parent suit « l'étape où il en est ». L'image ne le montrait pas. Elle le montre : c'est la carte
« Le chemin » de l'application. Le pilote a vu la planche et a dit oui.

## D'abord, ce qui n'est pas prouvé

- Rien n'a été vu sur un vrai téléphone, ni dans Safari. Aucune personne dont c'est la langue n'a relu l'arabe, l'anglais, l'espagnol ni le portugais.
- Les écrans viennent de l'application telle qu'elle est en ligne depuis le 25/12 au matin (#1153 et #1128) : « السور السبع عشرة », « بعد يوم », « Stage 1 of 4 », et les noms des sourates écrits partout
  pareil. Le directeur ne les a pas encore essayés en production.

## Ce qui bouge par rapport au site actuel

| Où | Aujourd'hui | Proposé |
| :--- | :--- | :--- |
| Accueil, « Toute la famille dans un seul compte », la carte du bas | « On reprend : page 1 », déjà montré par le premier écran, par l'étape 3 et sur Familles | « Le chemin de Maryam » : 5 sourates sur 17, prochaine : An-Nasr |
| Même image, la carte du haut | Adam est choisi | Maryam est choisie |
| Même image, le film | Le parent touche Maryam, puis revient à Adam | Il touche Adam, qui commence (« Les lettres, étape 1 sur 4 »), puis revient à Maryam |
| L'académie, le film du travail à préparer | Chez Maryam : page 604, An-Nâs. Les lignes glissent quand l'enfant change | Page 603, Al-Masad : Maryam dit la même chose sur les deux pages. Seuls les mots qui changent se fondent |
| Familles, haut de page, en anglais, en espagnol et en portugais, le film du compte rendu | « saturday » | « Saturday », comme l'application depuis #1149 |
| Partout où l'on voit les profils ou le compte rendu, en arabe | « بعد 1 ي », et un fuseau horaire écrit à l'envers | « بعد يوم », et le fuseau à l'endroit, comme l'application depuis #1153 |
| Cours, la Bibliothèque, en anglais, en espagnol et en portugais | « Al-Fatihah » | « Al-Fatiha », comme partout ailleurs, depuis #1128 |
| Cours, la Bibliothèque, le film en français | De la grille à la liste, puis « Apprendre à lire » s'ouvre et la page tourne | De la grille à la liste, puis retour, comme en arabe et en anglais. L'en-tête du livre montre depuis #1128 un petit personnage à côté de l'âge : le site n'en montre aucun (directeur, 24/12 ; pilote, 25/12) |
| Ce que dit un lecteur d'écran à la place de l'image | L'ancienne carte | La nouvelle, en cinq langues |

Rien d'autre ne bouge : la place de l'image, le texte, le lien, et l'endroit où commence chaque carte. La carte du bas est seulement un peu moins haute.

![Avant et après, au téléphone, en français](captures/le-chemin/telephone-francais.webp)

![Avant et après, au téléphone, en arabe](captures/le-chemin/telephone-arabe.webp)

![Avant et après, sur un ordinateur](captures/le-chemin/ordinateur.webp)

![Cinq moments du film, en français et en arabe](captures/le-chemin/film.webp)

## Pourquoi ces deux enfants

Maryam d'abord : « 5 sur 17 » se comprend d'un coup d'œil. Adam ensuite : un débutant n'a pas encore de sourate, l'application lui montre donc ses quatre étapes. C'est elle qui choisit
l'une ou l'autre carte ; les 17 sourates et les quatre étapes sont celles du programme.

## Ce qui a été vérifié

- Tous les écrans du site refaits, dans les trois langues, avec l'application en ligne : ce que le site montre ne change pas, hors du tableau ci-dessus. Les 132 images enregistrées sont celles de
  ces prises, à l'octet près.
- Les deux films de l'image viennent de la même prise et durent autant : le profil et la carte changent ensemble. Un essai le vérifie. Une carte se fond dans l'autre sur place, sans ligne
  coupée ni bord qui passe.
- Les fichiers de tournage rangés dans `captures-application/` redonnent les mêmes images, à l'octet près.
- Dans un navigateur : tous les films du site jouent et s'arrêtent comme avant, au téléphone en français et sur un ordinateur en arabe ; neuf pages, cinq langues, cinq largeurs, rien ne déborde.
- L'essai des noms de sourates refuse « An-Nas » en français ; il prenait « An-Nasr », une autre sourate, pour la même faute. Il les distingue maintenant.

Les prénoms, la classe et les dates restent ceux de la démonstration : aucune vraie personne.
