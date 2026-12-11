# SALLE-L14-L15 : captures de test (11/12/2026)

Captures du harnais de test (faux moteur, page 42 du Coran, donnees de demonstration), PAS la preuve en production :
rien n'a ete rejoue sur un vrai LiveKit ni sur un vrai telephone. Regenerer :

```
CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-L14-L15 flutter test test/features/salle_l14/capture_l14_test.dart
```

Nom : `<taille>-<profil>-<theme>-<scene>.png`. Tailles : 390x844, 844x390, 768x1024, 1024x768, 1280x800, 1366x768,
1440x900. Profils : enseignant, adulte, enfant (Interface guidee).

| Scene | Ce qu'elle montre | Ou |
| :-- | :-- | :-- |
| `micro-ouvert` | Le bouton Micro ouvert porte une pastille verte a trois barres qui suivent la voix (L15, PDF du 01/12 p. 2). Sept tailles, clair et sombre, trois profils (42 images). | `*-micro-ouvert.png` |
| `arrivee` | « +1 Zaynab rejoint la salle » : au telephone et a la tablette la barre se deplie sur toute la largeur ; sur ordinateur, l'alerte s'ecrit a la place du temps, la barre ne change pas de taille. | `*-enseignant-*-arrivee.png` |
| `depart` | « −1 Zaynab a quitte la salle », annonce apres 8 s d'absence ; au telephone, « Un eleve dans la salle » dessous. | `*-enseignant-*-depart.png` |
| `chrono-deplie` | La barre du chrono depliee au toucher (defaut 5). | `*-chrono-deplie.png` |
| `apres-fin` | Apres la fin, avec la classe : a 844x390 la pastille « Quitter » ne recouvre plus la tuile (defaut hors liste, ligne 35). | `844x390-*-apres-fin.png`, `390x844-*-apres-fin.png` |
| `toucher-efface` | Un toucher sur la page efface la capsule et la barre d'actions ; le temoin du micro reste dans la barre du haut (spec du 01/12). | `390x844-*-toucher-efface.png` |

Relues a l'oeil (21) : 390 enseignant arrivee et depart, 1366 enseignant depart et chrono deplie, 1366 enseignant
sombre micro ouvert, 844x390 enseignant sombre depart, 844x390 enseignant clair micro ouvert, 844x390 adulte micro
ouvert, 844x390 enfant sombre apres la fin, 390 adulte micro ouvert, 390 enseignant chrono deplie et toucher efface,
390 enfant apres la fin, 768x1024 enfant micro ouvert, 768x1024 enseignant sombre arrivee, 1024x768 adulte sombre micro
ouvert, 1280x800 enseignant sombre depart, 1440x900 enseignant micro ouvert, 1440x900 enfant sombre micro ouvert.

Ce qui se voit et reste faux ou discutable :

- Sur ordinateur, dans la colonne, « −1 Zaynab a qu… » est coupe (une ligne, le lecteur d'ecran lit la phrase entiere).
- Dans le harnais, la tuile de Zaynab reste apres son depart (la grille suit la liste du harnais, pas le moteur).
- A 844x390, apres la fin, la tuile de l'enseignant est petite (le prenom n'y tient plus) : rien ne la recouvre.
- Les captures du harnais de scene (`micro-ouvert`) n'ont pas de chrono (bornes non servies) ; celles de `arrivee`,
  `depart`, `chrono-deplie` l'ont.
