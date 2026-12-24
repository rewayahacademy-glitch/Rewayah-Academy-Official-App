# Les vignettes des vidéos

Demande du directeur (24/12/2026) : « tu ne penses jamais aux thumbnails même pour les vidéos déjà publiées, et pourtant c'est important, ça
doit attirer l'œil et donner envie de cliquer. » **Style proposé, pas encore validé par le directeur.** Rien n'est changé en ligne sans lui.

```bash
node faire.mjs <dossier>            # toutes les vignettes, une image de 1080 sur 1920 chacune
node faire.mjs <dossier> v36 v75    # quelques-unes
```

Une vignette se décrit dans `vignettes.tsx` ; ce qui est commun (visage, arche, bande, bulle, logo) est dans `base.tsx`. Le visage est
celui des vidéos (`studio/src/composants/Presentateur.tsx`), avec un peu plus de relief (`relief`) : les vidéos, elles, n'ont pas changé.

## La règle de la maison

1. **Un visage, un seul, énorme**, coupé par le bas de l'image, avec une expression poussée plus loin que dans la vidéo. Il est détouré d'un
   trait blanc (violet la nuit) pour ressortir en tout petit.
2. **Trois à cinq mots que la vidéo dit vraiment**, sur deux lignes : une petite bande penchée, puis un mot géant. Jamais le titre recopié,
   jamais la réponse : la vignette pose la question, la vidéo y répond.
3. **Un seul objet**, et seulement s'il raconte quelque chose (le mot à lire, la bulle de l'enfant, le livre). Le reste s'enlève.
4. **Un aplat de la marque** (violet, ou nuit quand la scène se passe la nuit), une arche plus foncée derrière la tête.
5. **Le logo officiel dans une pastille, toujours en haut à droite**, même place, même taille.
6. Aucun visage réel, aucune page du Coran lisible (des traits à la place des mots), aucun chiffre inventé, aucune promesse.

## Les mesures (image debout, 1080 sur 1920)

| Quoi | Où |
| :--- | :--- |
| Ce que TikTok garde dans la page du compte | de y = 240 à y = 1680 (le milieu, 3 sur 4) : tout ce qui se lit y tient |
| Coin en bas à gauche | jamais de mot : le nombre de vues s'y écrit |
| Bande | centrée à y = 372, lettres de 112 à 118, penchée de -3 degrés |
| Mot géant | centré vers y = 600, lettres de 256 à 312 |
| Visage | yeux entre y = 1130 et y = 1262, large de 570 à 600 |
| Arche | large de 960 à 1000, sommet entre y = 760 et y = 860 |
| Pastille du logo | carré de 124 posé à gauche 896, haut 310 |
| Polices | DM Sans 900 ; pour l'arabe, Uthman Taha Naskh |

**Image couchée (1920 sur 1080, un film sur YouTube)** : les mêmes ingrédients, posés côte à côte. Le visage occupe une moitié, coupé par le
bas ; la bande et le mot géant, l'autre moitié ; la pastille en haut à droite ; rien en bas à droite, où YouTube écrit la durée.

## Vérifier

À la taille d'un timbre (110 points de large), on doit encore lire le mot géant et reconnaître l'expression. Regarder aussi la vignette
rognée de y = 240 à y = 1680, et à côté des trois précédentes : même maison, mais pas deux fois la même image de suite.

## Où peut-on encore changer une vignette ? (relevé du 24/12/2026)

| Réseau | Après publication | Pour une vidéo pas encore publiée |
| :--- | :--- | :--- |
| YouTube (Shorts compris) | oui, avec notre image, quand on veut ; le compte doit être vérifié par téléphone | à la main, après la mise en ligne |
| Facebook (Reel de la page) | oui, avec notre image, depuis un ordinateur seulement | image acceptée par Metricool ; pas par Buffer |
| TikTok | pas sûr : l'aide officielle ne parle que du choix avant publication ; des guides récents disent « 7 jours, une fois par jour, un moment du film » | un moment du film (Buffer et Metricool) ; une image à part seulement pour un compte professionnel |

Sources : aide de YouTube (support.google.com/youtube/answer/72431), aide de Facebook (facebook.com/help/569371393126980).
