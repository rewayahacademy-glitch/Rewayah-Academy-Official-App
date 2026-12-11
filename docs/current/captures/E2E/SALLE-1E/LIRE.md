# SALLE-1E : correctifs de la revue UX du parcours 1 (preuve du 11/12/2026)

**Ce qui est faux ou non prouve, d'abord.**

- Rien n'est « passe ». Ces images viennent de **tests widget** (la vraie `SallePage`, le vrai `CahierPage`, la vraie page d'accueil du
  parent, un moteur factice, des donnees de demonstration). **Rien n'est prouve sur un vrai LiveKit, un vrai serveur, un vrai
  navigateur ou un vrai telephone.** La pile `tool/e2e/` (Docker, `tool/e2e/pile.sh`) n'a pas ete lancee dans cet environnement :
  `tool/e2e/salle_1a.mjs` n'a donc pas ete rejoue, **la preuve en navigateur manque toujours**.
- Les tuiles video vides (fond sombre sans initiales) viennent du moteur factice (`avecImage`) ; elles ne prouvent rien sur les
  vraies images.
- **Sur 34 defauts : 15 corriges (dont 1 en partie), 6 partiels, 13 non faits** (11 laisses avec la raison, 1 en attente du
  directeur, 1 non reproduit). Liste exacte :
  `docs/current/REPRISE-2026-12-10/DEFAUTS-PARCOURS-1.md`. Les plus graves restent : le telephone couche (1), l'eleve qui recite
  invisible pour l'enseignant (2), la grande carte vide apres la fin (23), « Visite de controle possible » toujours vue de
  l'eleve et de l'enfant (11, en attente du directeur).
- Un toucher sur la page efface la barre et la vignette, **pas le temoin du micro** (la carte blanche en haut a gauche), qui reste
  (`390x844-adulte-light-toucher-efface.png`) : la phrase « efface l'ile et la barre » n'est vraie que pour la barre et la
  vignette.
- La barre du chrono est rendue aux six tailles (test), mais la capture `*-chrono-deplie.png` ne montre pas la barre depliee (le
  toucher du test n'ouvre rien dans ce harnais) : **la barre depliee n'est pas prouvee par image.** Repliee, apres la fin
  (« Apres la fin +05:10 ») : vue.
- 844 x 390 enfant apres la fin : la pastille ronde de « Quitter » recouvre le bas de la tuile (`844x390-enfant-light-apres-fin.png`).
  Defaut de placement qui existait avant ce lot ; **non corrige**.

## Ce que j'ai lu moi-meme (22 captures de cette serie, ouvertes une a une)

`390x844-enseignant-light-apres-fin`, `390x844-enfant-light-seul-apres-fin`, `390x844-enseignant-dark-seul-apres-fin`,
`1280x800-adulte-dark-apres-fin`, `1280x800-enfant-dark-seul-apres-fin`, `844x390-enfant-light-apres-fin`,
`1024x768-enseignant-light-apres-fin`, `1440x900-enseignant-dark-apres-fin`, `768x1024-adulte-light-apres-fin`,
`390x844-adulte-light-temoin-micro`, `390x844-adulte-light-toucher-efface`, `390x844-adulte-light-pastille-son`,
`390x844-enseignant-light-profil-deplie`, `1024x768-enseignant-light-chrono-deplie`, `390x844-adulte-light-chrono-replie`,
`768x1024-enseignant-dark-coran`, `1440x900-adulte-light-coran`, `844x390-enseignant-light-coran`, `1280x800-enseignant-light-cahier-nominal`,
`844x390-enseignant-dark-cahier-nominal`, `390x844-parent-clair-e06-accueil`, + `390x844-enfant-dark-coran` et
`844x390-enseignant-dark-coran` (vues sur une premiere serie, meme code). Les 130 autres ne sont pas lues une a une.

## Une ligne par defaut

| N | Verdict | Preuve |
| :-- | :-- | :-- |
| 4 | VU (tests) : sous 1060 pt un panneau est par-dessus ; entre 1060 et 1200 la regle d'avant demeure | `1024x768-enseignant-light-apres-fin.png` (aucun panneau ouvert d'office) ; tests T05, T08, S0.2d |
| 5 | VU, repliee et apres la fin ; depliee NON VU | `defauts_1e_test.dart` (6 tailles) ; `*-chrono-replie.png` |
| 6 | VU (test + capture), sauf le temoin du micro qui reste | `defauts_1e_test.dart` ; `390x844-adulte-light-toucher-efface.png` |
| 7 | VU | `390x844-enseignant-light-profil-deplie.png` (barres de reseau, plus de point) |
| 13, 14 | VU | `*-apres-fin.png`, `*-seul-apres-fin.png` ; test `defauts_1e_test.dart` (3 profils, 2 tailles) |
| 15 | VU (test) | `sortie_salle_test.dart` |
| 16 | NON prouve (voir plus haut) | `AvatarTile` sans prenom : silhouette ; test |
| 20 | VU | `390x844-adulte-light-pastille-son.png` |
| 21, 22 | VU | `1280x800-*-apres-fin.png` (« Present »), `1280x800-enseignant-light-cahier-nominal.png` |
| 24 | VU (test) | `defauts_1e_test.dart` (390 et 1280) |
| 25 | VU | `390x844-enfant-light-seul-apres-fin.png` (« Tu peux quitter la salle ») |
| 27 | NON vu en capture (l'attente n'est pas capturee) | code seul |
| 28, 30 | NON vus en capture | tests `ma_apres1b_test.dart`, `panneau_eleves_test.dart` |
| 29 | VU | `390x844-parent-clair-e06-accueil.png` (fond plein, contenu non recouvert ; « Essai possible » est encore dit trois fois) |
| 31 | VU | `1280x800-enseignant-light-apres-fin.png` (les puces passent a la ligne, plus de barre de defilement) |
| 33 | VU | `1280x800-enseignant-light-cahier-nominal.png` (coche verte, bouton franc, selecteur de sourates qui marche) |

## Regenerer

```
CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1E flutter test test/features/salle_1e/capture_1e_test.dart
CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1E flutter test test/features/accueil_famille_test.dart --name "captures de l accueil du parent"
```
Nommage : `<taille>-<profil>-<theme>-<scene>.png` (enseignant, adulte, enfant ; light, dark ; six tailles). Scenes : `coran`,
`apres-fin` (avec du monde), `seul-apres-fin`, `chrono-replie`, `chrono-deplie`, `cahier-nominal`, `temoin-micro`,
`toucher-efface`, `pastille-son`, `profil-deplie`, `e06-accueil` (parent, 390 et 1280).
