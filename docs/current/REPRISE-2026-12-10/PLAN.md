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

### Les PR du parcours 1, une à la fois

| PR | Contenu | Fonctions (`fonctions.json`) | Enlève |
| :--- | :--- | :--- | :--- |
| **1A. Une seule vérité** | page courante, partage, présence, horloge, phase : un fournisseur chacun (§1-5 de l'audit). Aucun écran nouveau. | S01 à S07 | le texte « L'heure du serveur ne se lit pas », les doubles calculs de la page, les deux textes de partage simultanés |
| **1B. Entrer en un toucher** | l'essai caméra et micro vit dans l'attente ; plus d'arche claire ; « Ouverture » dit ce qu'on attend ; noms d'appareils traduits ; un conseil de Praxis au plus, jamais empilé ; carte de séance réduite à l'heure et au bouton | E01 à E06 | l'écran « Vérification de votre micro », l'arche plein écran claire, la page à part ouverte par « Essayer la caméra et le micro » (le bouton mène à l'attente), les trois blocs d'heures |
| **1C. La scène libre** | la barre s'élargit en largeur, jamais sur les versets ; toasts et barre du bas hors du texte ; chrono à chiffres fixes ; téléphone couché : le mushaf d'abord | B01 à B05 | le dépliage vertical de `CapsuleVideoTelephone`, le détail de l'île posé sur la page |
| **1D. Finir et transmettre** | après la fin : plus de carte vide ; pastilles d'un seul style ; cahier : une action principale, « Obligatoire » une fois, compteurs justes | F01 à F04 | la carte « pas encore arrivé » après la fin, le second « Obligatoire » |

Chaque PR : une preuve Playwright à deux contextes (enseignant et élève) sur l'aperçu Vercel de la PR ; des captures
à 390×844, 844×390 (couché), 1280 et 1440 ; une relecture contre `REFERENCE-UX.md`. Ensuite, le directeur fait le
script de 5 minutes sur l'aperçu. Je fusionne après sa validation.

### Agents (budget)

1 agent de construction Sonnet par PR (au plus 2 en même temps, zones séparées : 1A touche les fournisseurs, 1B
l'entrée) ; 1 relecteur Sonnet par PR ; 1 revue UX Opus à la fin du parcours ; Haiku pour slang, tri des libellés et
captures en série.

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
