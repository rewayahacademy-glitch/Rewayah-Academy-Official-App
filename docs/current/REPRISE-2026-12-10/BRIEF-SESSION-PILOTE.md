# Reprise du 10/12/2026 : feuille de route de la session pilote

Écrit par le pilote précédent le 10/12/2026, sur ordre du directeur (vidéo et captures du 08 et du 09/12) :
« Je veux qu'on reparte d'une base nouvelle et d'une bonne base. […] Il faut, pour une fois, faire bien. »

Cette page est ta seule consigne d'entrée. Elle prévaut sur la table « Lire, dans cet ordre » de `CLAUDE.md` pour
toute la durée de la reprise. Les **invariants** de `CLAUDE.md` restent en vigueur : RLS, aucun push sur `main`,
garde-fou, migrations installées selon la checklist de `supabase/CLAUDE.md`.

Tu es le **pilote**, avec Opus 5.5 en effort moyen. Tu traces la route toi-même : cette page n'est pas un plan.
Elle t'impose une **méthode**, des **références** et des **interdits**, et elle te transmet ce que le pilote
précédent a vu et raté.

---

## 0. Ce que le directeur doit lire en premier (vérité)

- **« Fini à 100 % en quelques heures » n'est pas possible pour tout le projet.** C'est possible pour **un parcours** :
  celui de la salle, de l'entrée au cahier de transmission. Dis-le au directeur dès ton premier message, puis
  tiens-le.
- **Ce que montrent les captures du 08 et du 09/12 n'est pas seulement inachevé : c'est raté.** Deux lots de la salle
  étaient en pause (C1 : essai de la caméra 20 minutes avant ; C2 : vidéo sobre). Mais les contradictions entre les
  écrans, les pages ajoutées et la barre qui s'agrandit en hauteur sont des erreurs de méthode, pas des morceaux
  manquants (détail au §2).

## 1. Pourquoi on n'y arrive pas depuis quatre mois, et ce qui change

Les causes, dites franchement, celles du directeur comprises :

| Cause | Preuve | Ce qui change |
| :--- | :--- | :--- |
| **Trop de chantiers en même temps.** Jusqu'à 22 lots et 4 agents sur l'interface, chacun touchant un morceau d'écran. Personne ne possède le parcours entier. | Les captures : la page du support dit 492, la fiche de séance 491, le mushaf 493. La même élève est « pas encore arrivée » sur un écran et « connexion interrompue » sur l'autre. | **Un seul parcours à la fois.** Un seul agent possède un écran de bout en bout. Les autres attendent. |
| **La preuve était fausse.** Tests unitaires et captures à taille fixe avec des données de démonstration. Personne n'a fait une vraie séance à deux appareils, comme un enseignant. | « Un test vert n'est pas une preuve » est écrit depuis le 24/10, et pourtant chaque lot a été fusionné sur des tests verts. | **La preuve, c'est un scénario joué** dans un vrai navigateur, à deux (enseignant et élève), en entier, filmé ou en captures. Pas de fusion sans ce scénario. |
| **On ajoute au lieu d'enlever.** Chaque problème a reçu une page, un bandeau ou une carte de plus. | Pour aller en classe aujourd'hui : page de la classe → « Ouverture de la salle » → « Avant la classe » → « Vérification de votre micro » → retour. C'est 4 écrans avant le cours. | **Budget d'écrans.** Pour chaque parcours, on écrit le nombre d'écrans et de touchers avant et après. Un lot qui l'augmente est refusé, sauf décision datée du directeur. |
| **Plusieurs sources de vérité.** La page courante, la présence et l'heure sont calculées à plusieurs endroits. | 491 / 492 / 493 ; « L'heure du serveur ne se lit pas pour le moment » affiché à l'utilisateur. | **Une seule source par état** (page, présence, horloge, phase de la séance), lue par tous les écrans. Un audit est écrit avant de coder. |
| **Trop de consignes, et qui changent en cours de route.** 446 fichiers dans `docs/current/`, un `CLAUDE.md` de 4 200 mots plein d'« ALERTES », et des ordres nouveaux chaque jour pendant que les lots tournaient. Les agents lisaient des milliers de lignes et se contredisaient. | `CONSIGNES-DIRECTEUR-EN-VIGUEUR.md`, avec ses dizaines de consignes et leurs arbitrages. | **Cette page seule à l'entrée.** Pendant un parcours, une idée nouvelle du directeur va dans `PARKING.md` et n'interrompt rien, sauf s'il écrit « urgent ». **Directeur, c'est votre part : une consigne nouvelle en plein chantier en arrête un autre.** |
| **Des agents qui devinent le design.** Interdiction de poser des questions (consigne 34), et aucune référence UX nommée. Chaque agent a inventé sa propre version. | La barre rétractable a été agrandie en hauteur alors que le directeur l'avait voulue en largeur. | **Références UX nommées (§4)** et appliquées comme une check-liste. Une seule question au directeur par parcours, groupée, au point de contrôle. |
| **Gaspillage des jetons.** Tout en Opus, revues à 9 agents, grands fichiers relus. Le quota de la semaine a été vidé en moins de 24 h. | Session du 04/12 : revues « ultracode » de 5 à 9 agents par PR. | **Modèles par tâche et budget (§5).** |
| **Le directeur est le seul testeur, en production, le soir.** Ses retours arrivent après la fusion, en captures. | Tout le dossier `RETOURS-TERRAIN`. | La preuve passe d'abord par un **aperçu Vercel de la PR** avec un **script de 5 minutes** à suivre. Le directeur valide là ; on fusionne après. |

## 2. Ce que le directeur a montré (08 et 09/12, téléphone et téléphone couché)

Les captures ne sont pas dans le dépôt, qui est **public** (elles montrent le visage du directeur et le prénom d'une
élève). Voici leur contenu, à reproduire avec des données de démonstration :

**Entrée en classe (vidéo de 57 s)**
1. Page de la classe → « Essayer la caméra et le micro » → **plein écran clair « Ouverture de la salle »**, un éclair
   blanc dans le thème sombre → page « Avant la classe » → plein écran « Vérification de votre micro » → retour.
   Quatre écrans pour une vérification.
2. Sur « Avant la classe », l'utilisateur lit « L'heure du serveur ne se lit pas pour le moment » : un état interne
   affiché à l'utilisateur.
3. Les noms d'appareils sont bruts et en anglais : « camera 1, facing front », « Speakerphone », « Headset earpiece ».
4. Les conseils de Praxis s'empilent sous la vidéo pendant qu'on essaie son micro.

**Rejoindre (vidéo de 10 s)**

5. « Rejoindre la salle » ouvre un écran d'attente « Ouverture de la salle » qui reste plusieurs secondes sans rien
   dire.
6. La carte de la séance répète les heures en trois blocs (« Chez vous », « 1 famille », « En ce moment ») : trop
   d'information pour quelqu'un qui veut seulement entrer.

**Dans la salle**

7. **Contradiction de page** :
   - le mushaf montre 493 ;
   - la Bibliothèque dit « La classe s'était arrêtée page 492 » et « Partager page 492 » ;
   - la fiche de séance dit « page 491 » ;
   - la page de la classe dit « On reprend page 491 ».
8. **Contradiction de partage** : la Bibliothèque dit à la fois « La classe le voit maintenant » et « Vous le regardez
   seul. La classe ne voit rien. »
9. **Contradiction de présence** : « Votre élève n'est pas encore arrivé » et, au même moment, « Nafissatou —
   Connexion interrompue ». Après la séance, elle est marquée « Pas encore là », et le compte dit « Présents 0,
   Absents 0, En retard 0 ».
10. **La barre rétractable** : la carte sombre flottante (retour, vignette, œil) **couvre les versets** au lieu de
    s'étendre en largeur.
    - Règle du directeur : cette barre est **le moteur de tout ce qui est dynamique** (ce qui change, va et vient) et
      elle s'**élargit horizontalement**.
    - Ce qui a été livré : elle s'agrandit verticalement, comme avant.
    - Retrouve la règle exacte dans les documents de la salle avant de coder.
11. Les toasts (« Connexion rétablie ») et la barre du bas couvrent le texte du mushaf.
12. Le compteur « Après la fin +05:10 » a des chiffres qui se chevauchent pendant l'animation.
13. « Visite de contrôle possible » est affiché en permanence à l'enseignant, sans qu'il sache ce que c'est.
14. En téléphone couché, le panneau « Élèves 0/1 » prend toute la place. Le mushaf est petit, les flèches énormes,
    et le bouton du bas de la carte « pas encore arrivé » est coupé.
15. Après la fin, il reste une grande carte vide « pas encore arrivé ». Le style des pastilles (« En ligne ») change
    d'un écran à l'autre.
16. Cahier de transmission :
    - « Obligatoire » apparaît deux fois ;
    - la phrase « Les hommes ne peuvent pas le vérifier, mais Allah voit tout » est lourde ;
    - « À valider » est montré sans dire quoi faire en premier.

## 3. Méthode imposée (bonnes pratiques Anthropic pour les tâches longues)

Sources :
- Anthropic, « Claude Code: Best practices for agentic coding » : explorer, planifier, coder, valider, avec une
  vérification que l'agent peut lancer seul ;
- Anthropic Engineering, « Effective harnesses for long-running agents » (nov. 2025) : liste de fonctions avec
  passe/échoue, une fonction à la fois, fichier de progrès, commit à chaque étape, test de bout en bout comme un
  utilisateur.

Cherche-les et relis-les avant le plan.

1. **Phase 0, 45 min au plus, sans code.** Lis cette page, les invariants de `CLAUDE.md`,
   `docs/current/EN-PAUSE-JUSQU-A-JEUDI-2026-12-10.md`, puis seulement les documents et le code de la salle
   (`lib/features/salle/`, `docs/current/CAHIER-SALLE.md`, `docs/current/salle/`, `SALLE-PLAN-2026-10-24.md`,
   `maquettes/salle/`). Ne parcours pas les 446 fichiers de `docs/current/`.
2. **Écris dans `docs/current/REPRISE-2026-12-10/`** :
   - `PLAN.md` : les parcours dans l'ordre, et pour chacun le budget d'écrans avant et après ;
   - `fonctions.json` : chaque fonction attendue avec son critère d'acceptation, écrit comme un geste d'utilisateur.
     Toutes sont à `"passe": false` au départ. Une fonction ne passe à `true` qu'avec la preuve du §3.5 ;
   - `progres.md` : journal court, mis à jour à chaque étape. C'est lui qui te permet de survivre à un résumé de
     contexte ;
   - `SOURCES-DE-VERITE.md` : pour chaque état (page courante, partage, présence, horloge, phase de séance), qui
     l'écrit, qui le lit, et les écarts trouvés ;
   - `REFERENCE-UX.md` : les règles tirées du §4, sourcées, en check-liste.
3. **Parcours 1 : la salle et son avant et après**, pour l'enseignant, puis l'élève adulte, puis l'enfant :
   - entrer depuis l'accueil, avec l'essai de la caméra *dans* l'attente et non sur des pages à part ;
   - attendre ;
   - partager le mushaf et les supports ;
   - la barre rétractable horizontale ;
   - la présence ;
   - l'horloge et la fin ;
   - le cahier de transmission.
   Ensuite seulement, dans l'ordre de la page de pause : arrêter Google Traduction, puis le reste.
4. **Une fonction à la fois, une PR par parcours ou demi-parcours.** Chaque PR liste ce qu'elle enlève. Toute page
   remplacée est supprimée et son adresse redirigée dans la même PR (invariant du 29/11).
5. **La preuve d'une fonction :**
   - un scénario Playwright à **deux contextes** (enseignant et élève), sur la pile locale `tool/e2e/` ou sur l'aperçu
     Vercel de la PR ;
   - des captures à 390×844, 1280 et 1440, plus le téléphone couché ;
   - relire chaque capture contre `REFERENCE-UX.md` et `fonctions.json`.
   Aucun « fait » sans ces captures relues.
6. **Point de contrôle du directeur, un par parcours** : un message court qui contient le lien de l'aperçu, un
   script de 5 minutes, ce qui est faux ou non prouvé en premier, et au plus une question groupée. Il valide sur
   l'aperçu ; tu fusionnes ensuite et tu installes les migrations.

## 4. Références UX à appliquer (cherche les sources, cite-les dans `REFERENCE-UX.md`)

- **Base des composants** : Apple Human Interface Guidelines et Material Design 3. Cibles tactiles de 44 pt / 48 dp
  au moins, une action principale par écran, des états de chargement et d'erreur dits en mots humains.
- **Situations de handicap passager** : Microsoft Inclusive Design, permanent / temporaire / *situationnel*. C'est
  exactement « la mère aux mains mouillées dans la cuisine, ou au volant ». Une main, un pouce (zone du pouce), un
  regard de 3 secondes, aucune saisie.
- **Enfants** : Nielsen Norman Group, « Children's UX / Designing for Kids ». Peu ou pas de texte à lire, des icônes et
  des gestes simples, de grandes cibles, une seule chose à la fois, aucun piège.
- **Enseignant en classe** : les usages éprouvés de Google Meet, Zoom et Teams en mode classe. Une seule scène (le
  mushaf ou l'élève qui récite), les commandes en bas, un état de chaque élève sans ambiguïté, rien qui couvre la
  scène.
- **Trois personas, à jouer à chaque capture** :
  - l'enseignant en plein cours : les yeux sur l'élève, une main sur le mushaf ;
  - l'enfant de 6 à 10 ans, qui ne lit pas encore bien ;
  - le parent pressé : une main, trois secondes.
  Pour chaque écran, demande : *que fait-il en premier, et combien de touchers ?*
- Les règles maison qui restent : `DESIGN-GOV-2026-09-26.md`, `DECISION-DEFILEMENT` (une seule barre de défilement),
  jamais une colonne de téléphone étirée sur ordinateur, la compétence `mots-rewayah` pour chaque texte, la
  compétence `praxis-rewayah` pour Praxis.

## 5. Agents, modèles, budget (le quota a été vidé en moins de 24 h la dernière fois)

- **Toi**, le pilote, en Opus effort moyen : planifier, arbitrer, relire les captures, fusionner. Tu ne codes pas
  toi-même un lot entier.
- **Construction** : des agents **Sonnet**, **un ou deux à la fois au plus**, sur des zones séparées, avec un cahier
  précis (fichiers, critère, preuve attendue, rapport de 30 lignes au plus).
- **Tâches mécaniques** (régénérer slang, trier les libellés, captures en série, relevés grep) : **Haiku**.
- **Revue** : un seul relecteur indépendant par PR (Sonnet), puis une revue UX par parcours (Opus, une fois). Pas de
  « workflow » à 5 ou 9 agents, pas de mode ultracode.
- **Économie de contexte** : lire les fichiers par morceaux, ne jamais relire un grand fichier déjà résumé dans
  `progres.md`, et faire faire les recherches larges par un sous-agent qui rend une conclusion.
- **Budget** : note dans `progres.md`, à chaque point de contrôle, les agents lancés et leur taille. Si un parcours
  dépasse 2 agents de construction et 1 relecteur, arrête-toi et justifie-le dans `progres.md` avant de continuer.

## 6. Interdits et rappels

- Le dépôt est public : aucune donnée personnelle (nom, visage, adresse) dans le code, les captures ou les rapports.
  Les captures se font avec des données de démonstration.
- Pas de nouvelle page à côté d'une ancienne. Pas de bandeau ajouté pour masquer un défaut. Pas de texte d'état
  interne montré à l'utilisateur.
- Ne pas toucher à la paie (P1, P2 de `REGLES-NOUVELLES.md`) sans décision du directeur.
- Production : lecture seule, sauf l'installation d'une migration par toi selon la checklist. Avant
  `apply_migration`, compte les DELETE, DROP et TRUNCATE ; si le total dépasse 0, arrête-toi.
- Ce qui reste ouvert du 04/12 est listé dans `EN-PAUSE-JUSQU-A-JEUDI-2026-12-10.md` : la récupération d'accès
  sans code, Google Traduction, les 22 lots des maquettes, etc. Rien n'est perdu ; tout passe **après** le parcours 1,
  dans l'ordre que tu arbitres et que tu écris dans `PLAN.md`.
