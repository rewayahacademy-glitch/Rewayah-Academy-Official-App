# Les vignettes des vidéos

Demande du directeur (24/12/2026) : « tu ne penses jamais aux thumbnails même pour les vidéos déjà publiées, et pourtant c'est important, ça
doit attirer l'œil et donner envie de cliquer. » **Style gardé par le directeur le 24/12/2026** (« Je garde » sous 36, 69 et 75 ; ces trois images ne bougent plus). Rien n'est changé en ligne sans lui.

```bash
node faire.mjs <dossier>            # toutes les vignettes, une image de 1080 sur 1920 chacune
node faire.mjs <dossier> v36 v75    # quelques-unes ; « SOUCIS » si un mot sort du cadre
```

Une vignette se décrit dans `vignettes.tsx` ; ce qui est commun est dans `base.tsx` : visage, arche, cadre et bulle, logo, et les objets déjà dessinés (carte
avec un mot arabe, téléphone de face, téléphone qui filme, main sur la bouche, poing sous la joue, cadre au mur, flacon,
mois, horloge, jeune au casque, enfant qui lit, soupir, rafale de bulles). `page.html` est la page du directeur : en tête, les images qu'il faut changer à la main (télécharger, ouvrir la vidéo, « C'est fait »), puis ce qui part tout seul, puis les trente-deux ; `node essai-page.mjs <dossier de la page>` en essaie tous les gestes (vingt et un « vrai »). Le visage est
celui des vidéos (`studio/src/composants/Presentateur.tsx`), avec un peu plus de relief (`relief`) : les vidéos, elles, n'ont pas changé.

## La règle de la maison

Accordée le 24/12/2026 avec la fabrique des films : les vignettes des vidéos courtes et celles des films sortent de la même maison.

1. **Un visage énorme**, coupé par le bas de l'image, avec une expression poussée plus loin que dans la vidéo. Il est détouré d'un trait
   blanc (violet la nuit) pour ressortir en tout petit. Deux visages seulement si l'histoire se joue entre les deux, chacun dans son arche.
2. **Trois à cinq mots que la vidéo dit vraiment**, à gauche, sous le logo : une ligne nue, puis **le mot qui compte dans un cadre penché**,
   comme le mot allumé de nos sous-titres. Jamais le titre recopié, jamais la réponse : la vignette pose la question, la vidéo y répond.
3. **Un seul objet**, et seulement s'il raconte quelque chose (le mot à lire, la bulle de l'enfant, le livre). Le reste s'enlève.
4. **Un aplat de la marque** (violet, lilas, ou nuit quand la scène se passe la nuit), une arche plus foncée derrière la tête.
5. **Le logo officiel seul, toujours en haut à gauche**, même place, même taille.
6. Les yeux grands ouverts, jamais de clin d'œil de Khadija. Aucun visage réel, aucune page du Coran lisible (des traits à la place des
   mots), aucun chiffre inventé, aucune promesse.

## Les mesures (image debout, 1080 sur 1920)

| Quoi | Où |
| :--- | :--- |
| Ce que TikTok garde dans la page du compte | de y = 240 à y = 1680 (le milieu, 3 sur 4) : les mots, les yeux et la bouche y tiennent |
| Coin en bas à gauche | jamais de mot : le nombre de vues s'y écrit |
| Logo | 104 de côté, à gauche 66, haut 258 ; blanc sur violet et sur nuit, violet sur lilas |
| Ligne nue | à gauche 62, haut vers 400, lettres de 158 à 214, DM Sans 800, lettres serrées de 4,5 % |
| Cadre | à gauche 56, haut vers 580, lettres de 204 à 250, penché de -2 degrés ; lilas et encre sur violet ou nuit, violet et blanc sur lilas |
| Visage | large de 548 à 585, yeux vers y = 1250 |
| Arche | large de 900 à 1000, sommet entre y = 760 et y = 880 |
| Arabe | Uthman Taha Naskh |

**Image couchée (1920 sur 1080, un film sur YouTube)** : les mots à gauche sous le logo (gauche 78, haut 74), les visages à droite, coupés par
le bas ; rien en bas à droite, où YouTube écrit la durée.

## Vérifier

À la taille d'un timbre (110 points de large), on doit encore lire le mot géant et reconnaître l'expression. Regarder aussi la vignette
rognée de y = 240 à y = 1680, et à côté des trois précédentes : même maison, mais pas deux fois la même image de suite.

## Où peut-on encore changer une vignette ? (relevé du 24/12/2026)

| Réseau | Après publication | Pour une vidéo pas encore publiée |
| :--- | :--- | :--- |
| YouTube (Shorts compris) | oui, avec notre image, quand on veut, au téléphone comme sur un ordinateur ; le compte doit être vérifié par téléphone (youtube.com/verify) | à la main, après la mise en ligne |
| Facebook (Reel de la page) | oui, avec notre image, depuis un ordinateur seulement | image acceptée par Metricool ; pas par Buffer |
| TikTok | pas sûr : l'aide officielle ne parle que du choix avant publication ; des guides récents disent « 7 jours, une fois par jour, un moment du film » | un moment du film (Buffer et Metricool) ; une image à part seulement pour un compte professionnel |

**Sans image donnée, Facebook choisit lui-même** (relevé du 24/12/2026, `voir.py`) : la toute première image du film pour la 36, la 69 et la 75, un moment du milieu (21,5 s) pour la 2. Un film qui commence par sa
vignette n'est donc pas une garantie ; le seul moyen sûr est de donner l'image avant (Metricool) ou de la changer après, à la main.

Les noms exacts des boutons, relus dans les aides officielles en français le 24/12/2026 (à relire si quelqu'un ne les trouve plus) :

- **Facebook, sur un ordinateur** : photo de profil, « Voir tous les profils », la page ; la vidéo, les trois points, « Modifier la publication » ; « Options de vidéo », « Modifier la miniature », « Importer une image » ; « Enregistrer ».
- **YouTube, au téléphone** (application YouTube Studio) : « Contenu », le Short, « Modifier », « Modifier la miniature », « Importer », « Sélectionner », « Mettre à jour ». **Sur un ordinateur** : `studio.youtube.com/video/<numéro>/edit`,
  sous « Miniature », « Importer un fichier », « Enregistrer ». YouTube limite le nombre d'images par jour et met un moment à montrer la nouvelle.

Sources : aide de YouTube (support.google.com/youtube/answer/72431), aide de Facebook (facebook.com/help/569371393126980).
