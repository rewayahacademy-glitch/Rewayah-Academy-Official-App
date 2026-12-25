# Une ligne à la fois, réciter sans regarder, et le livre déjà là (25/12/2026)

Trois idées acceptées par le pilote le 24/12/2026 (A, B et H), premier lot du moteur, troisième morceau. Personne ne les a
demandées : elles ne gênent en rien celui qui ne s'en sert pas.

## D'abord : ce qui n'est pas prouvé

- Personne ne l'a essayé sur un vrai téléphone ni une vraie tablette. Les images viennent des tests de l'application, avec
  les vraies pages et les vraies polices.
- Rien n'est en ligne tant que la demande n'est pas fusionnée. Elle est au-dessus de #1143, elle-même au-dessus de #1140.
- **Le livre déjà là, sans réseau** : prouvé par des essais, pas dans un train. Dans l'application des magasins, les fichiers
  ne restent sur l'appareil que le temps d'une visite, comme le Coran aujourd'hui : là, l'idée ne sert qu'en ligne.
- Le Moushaf n'a pas « Réciter » : ce lot ne touche qu'aux livres.

## Ce qui change

| Où | Avant → après | Image |
| :-- | :-- | :-- |
| Toucher une ligne d'un livre | Rien ne se passait. → La ligne reste claire, le reste de la page s'efface un peu. Toucher la suivante : la lumière y glisse. Toucher la même, ou ailleurs : tout revient | `telephone-ligne` |
| À côté du numéro de page | Le numéro seul. → « Réciter », quand la page porte des versets ou des paroles. Les mots se cachent ; un trait fin garde la place de chacun. Un appui montre le verset, ou la parole ; un second le cache. « Montrer » rend tout | `telephone-reciter` |
| En haut du livre, pendant qu'on récite | L'endroit. → « Un appui montre le verset » (« la parole », dans un livre dessiné) | `telephone-reciter` |
| Tablette et ordinateur | → La même chose. À deux pages, la page d'à côté s'efface aussi. Les flèches haut et bas passent à la ligne, ou au verset, d'après | `tablette`, `ordinateur` |
| Téléphone couché | → « Réciter » est en haut : il n'y a pas de barre en bas | `telephone-couche` |
| Petit téléphone, texte agrandi, arabe | → Le bouton passe sous le numéro de page ; aucun mot ne se coupe | `petit-et-agrandi` |
| Avant un cours | L'appareil recevait le Coran. → Il reçoit d'abord les livres que la personne lit : la partie où elle en est, dans sa taille, et celle d'après. Tous les livres ensemble pèsent moins d'un mégaoctet | rien à voir |
| L'accueil d'un parent | Rien n'arrivait d'avance. → La même chose que chez l'élève et l'enseignant : l'enfant rejoint souvent son cours d'ici | rien à voir |

## Ce qui ne bouge pas

- La page ne change ni de place ni de taille, à une exception : sur tablette et ordinateur, le pied de page prend 16 points
  de plus, toujours, pour que rien ne bouge quand le bouton vient ou s'en va.
- **En salle, la page ne répond pas au doigt** : la classe la regarde ensemble.
- **Rien ne s'écrit** : ni la ligne suivie, ni ce qu'on a récité, ni note, ni compte. Ni l'enseignant, ni le parent ne le
  voient. La place lue se garde comme avant.
- Ce qui reste écrit pendant qu'on récite : le numéro des versets, la basmala qui ouvre une sourate, le titre, les dessins,
  les phrases en français et le sens. Un verset se montre toujours entier, sur toutes ses lignes : jamais une négation sans
  sa suite.
- Une page de lettres se suit ligne à ligne, et ne se récite pas : pas de bouton. Un livre dessiné se récite parole par
  parole, et n'a pas de ligne à suivre.

## Comment c'est vérifié

Rien n'est ajouté aux fichiers des livres : les lignes, les versets et les paroles se lisent dans le dessin de la page.

- `lignes_page_test.dart` relit **toutes les pages de tous les livres, à tous les âges** : les lignes se suivent sans se
  toucher ; « Lire dans le Coran » a autant de lignes que sa page en numérote ; aucun verset ne manque, et chacun se touche
  sur ses lignes et là seulement ; ce qui se récite se cache en entier, sauf la basmala qui ouvre ; une parole est la même
  avec ou sans sa lecture. Une nouvelle édition des livres repasse par là.
- `regard_page_test.dart` et `regarder_une_page_test.dart` : les gestes, dans le vrai lecteur, au téléphone debout et couché
  et sur un ordinateur ; tourner la page d'un doigt posé sur une ligne n'allume rien ; un lecteur d'écran ne lit pas ce qui
  est caché, il dit quel verset l'est ; rien ne part au compte.
- `precharger_pour_un_cours_test.dart` : ce que l'appareil reçoit avant un cours, et ce qu'il ne reçoit pas.

Les images se refont avec `CAPTURE_DIR=<dossier> flutter test test/capture/regard_page_capture_test.dart`.
