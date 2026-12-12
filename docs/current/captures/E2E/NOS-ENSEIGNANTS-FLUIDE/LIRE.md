# NOS-ENSEIGNANTS-FLUIDE (12/12/2026) : « hyper lourde a defiler » au telephone

Statut : present dans le code, teste localement (`test/core/widgets/avatar_decodage_test.dart`).
Non prouve en production : la preuve est celle du directeur, sur son telephone, apres fusion.

## Cause mesuree

`AvatarTile` (`lib/core/widgets/avatar_tile.dart`) peignait `NetworkImage(url)` sans taille de
decodage : chaque photo du seau etait decodee en PLEINE resolution (photos de telephone,
plusieurs Mpx, soit des Mo de bitmap) pour un cercle de 48 px. Avec 50 a 60 lignes par page et
le defilement qui construit puis libere les lignes, le decodage et la memoire d'images
saturent le fil d'interface.

Ecartes, mesures : la liste est deja paresseuse (`DataCollection` : `SliverList` dans le
defilement de la page ; pas de Column dans un SingleChildScrollView) ; les signatures d'URL et
les sources sont deja groupees (PERF-C : `RegroupementSignatures`, `RegroupementPhotos`) ; aucune
ombre ni flou par ligne.

## Correction

`avatar_tile.dart` : le fournisseur devient `ResizeImage(NetworkImage(url), width: cote,
height: cote, policy: ResizeImagePolicy.fit)` avec `cote = ceil(diametre x densite x 1,5)`
(la marge de 1,5 couvre une photo non carree recadree en `cover`) ; `memeObjetPhoto` lit
l'adresse sous le `ResizeImage` (identite stable inchangee). Meme rendu (capture 390
ci-dessous) ; profite a tous les avatars de l'application.

## Chiffres (test, 390 x 844)

| Mesure | Avant | Apres |
| :--- | :--- | :--- |
| Decodage demande, avatar 48 px a x3 | pleine taille (aucune limite, `NetworkImage` nu) | 216 x 216 px au plus |
| Lignes construites pour 60 elements | 8 | 8 (deja paresseux, inchange) |

Gain de memoire par photo : pour une photo de 3000 x 4000 (48 Mo decodes), 216 x 162 (0,14 Mo),
soit environ 340 fois moins (calcul, pas une mesure sur appareil).

## Reste (non change, a dire)

- `photoPersonneProvider` est `autoDispose` : une ligne qui sort de l'ecran libere sa source, et
  la relecture au retour refait un appel groupe. Non mesure comme cause ; a revoir seulement si
  le defilement reste lourd en production.
- Le nombre de reconstructions au defilement n'est pas mesure sur appareil.

Capture : `apres_liste_390x844.png` (donnees de demonstration, vraies polices), produite par
`test/capture/nos_enseignants_fluide_capture_test.dart` avec `CAPTURE_DIR`.
