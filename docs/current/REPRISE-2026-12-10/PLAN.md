# Plan de la reprise (pilote, 10/12/2026)

**Ce qui est faux, d'abord** : finir 100 % du projet en quelques heures, ce n'est pas possible. Un parcours, oui :
celui de la salle, de l'entrée au cahier de transmission. Ce plan ne promet que lui. Le reste attend son tour, dans
l'ordre du §3.

Sources : brief (`BRIEF-SESSION-PILOTE.md`) ; audit (`SOURCES-DE-VERITE.md`) ; check-liste (`REFERENCE-UX.md`) ;
fonctions et critères (`fonctions.json`) ; journal (`progres.md`). Méthode : Anthropic, « Claude Code: Best practices
for agentic coding » (anthropic.com/engineering/claude-code-best-practices) et « Effective harnesses for long-running
agents » (anthropic.com/engineering/effective-harnesses-for-long-running-agents) : une fonction à la fois, une liste
passe/échoue, un journal de progrès, un commit par étape, et une preuve de bout en bout jouée comme un utilisateur.

## 1. Parcours 1 : la salle, de l'accueil au cahier

Ordre de jeu des personas : l'enseignant, puis l'élève adulte, puis l'enfant (Interface guidée).

### Budget d'écrans (un toucher = un geste de l'utilisateur)

| Étape | Aujourd'hui (captures du 08 et du 09/12) | Cible |
| :--- | :--- | :--- |
| Essayer caméra et micro | page de la classe → « Essayer » → arche claire plein écran → « Avant la classe » → « Vérification de votre micro » → retour : **5 écrans, 3 touchers** | dans l'attente elle-même : **0 écran de plus** |
| Entrer | « Rejoindre » → « Ouverture de la salle » muet plusieurs secondes → salle : **3 écrans, 1 toucher** | accueil → **attente** (aperçu caméra, niveau du micro, choix d'appareil en mots clairs) → salle : **2 écrans, 1 toucher** |
| Partager une page | Bibliothèque → support → « Partager page N » (N parfois faux) : 3 touchers | 2 touchers, N juste |
| Voir l'état d'un élève | scène et panneau se contredisent | une valeur, lue partout |
| Fin et cahier | grande carte vide « pas encore arrivé », puis cahier « Obligatoire » × 2, compteurs 0/0/0 | sortie directe vers le cahier, une action principale, compteurs justes |

Aucun lot ne peut augmenter un chiffre de la colonne « Cible » sans décision datée du directeur.

### Captures du directeur du 09/12 au soir (tablette, portrait et couché), relevé du pilote

« Plus de 10 fautes graves sur la salle. » Relevé, une ligne par faute :

1. « Le son est coupé par le navigateur » : une grande carte qui **couvre deux lignes de versets**, le titre des
   panneaux et la ligne d'état, **ne se ferme jamais**, et **elle est fausse** : le directeur a donné une heure de cours
   avec un son qui marchait (10/12). Cause dans le code : l'état « bloqué » est posé par `!salle.canPlaybackAudio`
   (`core/video/livekit_session_provider.dart:612, 806, 975, 2289`), une valeur de LiveKit qui reste fausse sur
   Safari iPad alors que le son WebRTC passe ; rien ne la remet à vrai quand le son joue. Cible : la carte disparaît ;
   le déblocage audio est relancé en silence au premier toucher n'importe où ; un avis n'apparaît que si une piste
   audio reçue est réellement muette (mesure du niveau), en petite pilule hors du texte.
2. La capsule sombre (retour, vignette, œil) est posée **sur la première ligne de versets** et coupe le filet du haut
   de la page.
3. La barre d'appel du bas est posée **dans le cadre de la page**, sur la dernière ligne (verset 73).
4. Le bouton « Caméra » éteinte est **rempli de violet**, la couleur de l'actif : l'état se lit à l'envers (standard
   du 24/10 : coupé = rouge, icône barrée).
5. Libellés sous les boutons de la barre, contre le standard Meet du 24/10 (icônes seules, libellé en infobulle).
6. Couché : la barre de gauche est un **panneau clair dans le thème sombre** ; elle ne suit jamais le thème.
7. Couché, deux panneaux ouverts : le mushaf devient **une vignette de 160 points** au milieu ; la scène disparaît.
8. Couché : flèches de page énormes ; trois boutons ronds empilés à droite (fermer, plein écran, zoom) dont on ne
   sait pas ce que ferme la croix ; bouton zoom à cheval sur le bord de la page en portrait.
9. Bibliothèque : « La classe le voit maintenant » et « Vous le regardez seul » ensemble (S03) ; trois façons de
   revenir (pilule de titre, « Revenir à la bibliothèque », croix).
10. « Coran · Page 493 » et « En ligne · Visite de contrôle possible » en haut, coupés par la carte du son.
11. Deux marques d'onglet actif en même temps dans la barre de gauche (Élèves et Bibliothèque).
12. La tuile « Vous » (caméra coupée) prend plus de place que l'élève.

Conséquence sur l'ordre : la scène passe avant l'entrée. La tablette (768×1024 et 1024×768) entre dans les tailles de
preuve.

### Spécification du directeur retrouvée (PDF du 01/12, PR #798) : critère d'acceptation de 1B

Directeur, 10/12 : « est-ce que tu as retrouvé les specs que j'avais demandées la semaine dernière ? J'avais défini
l'emplacement de chaque élément surtout quand le Moushaf est partagé. » Elles sont dans la PR #798 (brouillon, jamais
fusionnée, jamais codée) : `docs/current/REFONTE-ESPACES/salle/SPEC.md` §0 (tableau « Ce qui bouge », chaque ligne citant
le PDF du 01/12) et `EMPLACEMENTS-ACTUELS.md` (place de chaque élément, remise par le directeur le 03/12 : « son
emplacement actuel est bon ; ce sont les détails que j'ai cités qui grincent »). **La PR 1B code ce tableau, ligne par
ligne, et rien d'autre** : barre qui se déplie horizontalement sur toute la largeur au téléphone ; « +1 », « −1 », « 4 sur
5 » ; île et barre d'actions qui s'effacent aussi au toucher ; connexion perdue ou rétablie dans la barre du haut ; point
vert et « En ligne » retirés ; témoin du micro qui reste quand la barre s'efface ; Bibliothèque : ouvrir pour soi, un seul
bouton « Partager » accroché au document, états du partage, dernier document en tête ; vignettes avec avatar et halo quand
un document est à l'écran. Ce qui ne bouge pas reste à sa place (`EMPLACEMENTS-ACTUELS.md`).

Régression signalée le même soir : le glisser de page du mushaf est « comme de l'élastique », pire qu'avant. Piste : le
plafond de vitesse de FLUIDITE-1 (#819, `AppDefilement.plafonner`) appliqué au `PageView` du mushaf, et une page voisine
non préparée. Lot à part, `claude/mushaf-fluide`, livré avant 1B.

### Les PR du parcours 1, une à la fois

| PR | Contenu | Fonctions (`fonctions.json`) | Enlève |
| :--- | :--- | :--- | :--- |
| **1A. Une seule vérité** | page courante, partage, présence, horloge, phase : un fournisseur chacun (§1-5 de l'audit). Aucun écran nouveau. | S01 à S07 | le texte « L'heure du serveur ne se lit pas », les doubles calculs de la page, les deux textes de partage simultanés |
| **1B. La scène libre** | rien sur le texte : carte du son remplacée (un toucher n'importe où débloque), capsule et barre d'appel hors de la page, barre qui s'élargit en largeur ; barre de gauche au thème ; état de la caméra juste ; icônes seules ; couché et tablette : le mushaf garde la plus grande part, panneaux en superposition ; chrono à chiffres fixes | B01 à B05, T01 à T08 | la carte « Le son est coupé », le dépliage vertical de `CapsuleVideoTelephone`, le détail de l'île posé sur la page, les libellés sous les boutons, la croix et le plein écran en double |
| **1C. Entrer en un toucher** | l'essai caméra et micro vit dans l'attente ; plus d'arche claire ; « Ouverture » dit ce qu'on attend ; noms d'appareils traduits ; un conseil de Praxis au plus, jamais empilé ; carte de séance réduite à l'heure et au bouton | E01 à E06 | l'écran « Vérification de votre micro », l'arche plein écran claire, la page à part ouverte par « Essayer la caméra et le micro » (le bouton mène à l'attente), les trois blocs d'heures |
| **1D. Finir et transmettre** | après la fin : plus de carte vide ; pastilles d'un seul style ; cahier : une action principale, « Obligatoire » une fois, compteurs justes | F01 à F04 | la carte « pas encore arrivé » après la fin, le second « Obligatoire » |

Chaque PR : une preuve Playwright à deux contextes (enseignant et élève) sur l'aperçu Vercel de la PR ; des captures
à 390×844, 844×390 (couché), 768×1024 et 1024×768 (tablette), 1280 et 1440 ; une relecture contre `REFERENCE-UX.md`. Ensuite, le directeur fait le
script de 5 minutes sur l'aperçu. Je fusionne après sa validation.

### Agents (budget)

1 agent de construction Sonnet par PR (au plus 2 en même temps, zones séparées : 1A touche les fournisseurs, 1B
la mise en page de la scène) ; 1 relecteur Sonnet par PR ; 1 revue UX Opus à la fin du parcours ; Haiku pour slang, tri des libellés et
captures en série.

### Directeur, 10/12 au soir : « il y a plus de 100 erreurs […] c'est à toi de parcourir écran par écran »

Exemples donnés : la salle reste ouverte après la fin du cours ; le bouton d'accès à la classe reste actif après la
séance (fonctions S08 et S09, ajoutées à 1A). Méthode : je ne compte plus sur ses captures pour trouver les fautes.
Pour chaque parcours, un script Playwright traverse **tous les écrans**, avec des données de démonstration, à toutes
les tailles de preuve, et à tous les moments de la séance : avant l'ouverture, T-20, T-5, en cours, après la fin,
après le délai, le lendemain. Je relis chaque capture contre `REFERENCE-UX.md`. Chaque faute va dans `DEFAUTS.md`,
avec l'écran, la taille, la faute et sa règle. Elle est corrigée dans la PR du parcours, ou elle reçoit une ligne
datée. Le relevé de la salle commence dès que la PR 1A a un aperçu.

## 2. Une seule question au directeur, au point de contrôle du parcours 1

« Visite de contrôle possible » (ADR-011, décision du 11/10) est affiché en permanence à l'enseignant. Proposition :
une petite icône d'œil dans la pilule, et la phrase complète au toucher et à l'entrée pendant 10 s. Et la phrase du
cahier « Les hommes ne peuvent pas le vérifier, mais Allah voit tout » : la garder, la raccourcir, ou l'enlever ? En
attendant, rien ne change sur ces deux textes.

## 3. Après le parcours 1 (ordre arbitré, rien n'est perdu)

1. Les inscriptions bloquées : preuve que l'inscription passe (directeur), puis restes de #843 (récupération d'accès
   sans code). Priorité du directeur du 04/12, en parallèle du parcours 1 seulement s'il le demande.
2. Arrêter Google Traduction (§3.1 bis de la page de pause) : modèles manquants en fr, ar, en, puis retrait de l'appel.
3. C2, la vidéo sobre (coûts LiveKit).
4. Les PR brouillons à finir : #838, #806 (C7), #811 (LÈVRE), #826, #825.
5. Les 22 lots des maquettes, un parcours à la fois, avec le même budget d'écrans.
6. Le reste de la page de pause, dans son ordre.

## 4. Ce qui bloque aujourd'hui

- Mon intégration GitHub ne peut ni fusionner ni sortir une PR du brouillon (erreur 403). Il faut que le directeur
  fusionne, ou qu'il donne ce droit à l'application Claude sur le dépôt.
- La pile locale `tool/e2e/` n'est pas disponible dans ce conteneur (Flutter absent, Docker non vérifié). La preuve se
  fera sur l'aperçu Vercel de chaque PR.
