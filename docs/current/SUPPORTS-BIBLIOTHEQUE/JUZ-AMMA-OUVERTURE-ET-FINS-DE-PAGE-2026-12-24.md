# Juz 'Amma en grands mots : la page qui ouvre le livre, et la fin de chaque page

24 décembre 2026. PR en brouillon, branche `claude/juz-amma-ouverture`. **Personne n'a encore essayé ces pages sur un vrai téléphone, et aucun enseignant ne les a relues.** Aucun mot du Coran n'a changé : chaque page est comparée au Mushaf de l'application, signe pour signe.

## Ce qui change

1. **Une page ouvre le livre.** Al-Fatiha, puis les huit parts du juz (celles du Mushaf : 78:1, 80:1, 82:1, 84:1, 87:1, 90:1, 94:1, 100:9), avec leur page ; trois consignes à l'élève, trois à l'enseignant. Les mêmes consignes que dans la feuille « À dire ». Ses mots : `outils/supports-classe/ouvertures.json`. Le livre n'existe qu'en français : cette page aussi. Les noms des sourates s'y écrivent comme dans le vocabulaire de l'académie : « Al-Fatiha », « Al-Burûj », « An-Nâs » (pilote, 24/12). Ils se lisent dans la table des livres, et rien ne se compose si elle s'écarte du vocabulaire. L'en-tête du lecteur écrit encore « Al-Faatiha » : la table du Coran de l'application, écrite à l'anglaise, sera corrigée dans un lot à part, par la session des supports.
2. **Aucune page ne finit plus entre un serment, une condition ou une question, et ce qui vient après.** 29 fins de page étaient fautives, aux trois tailles : les coupes d'At-Takwîr et d'Ash-Shams, et 24 autres.
3. **Les ornements du Moushaf** (PR #1107, qui s'éteint) sont dans ces pages : le nom de la sourate dans un médaillon, le numéro du verset dans une rosace, Al-Ikhlâs un verset par ligne chez les enfants.

Le nombre de pages ne bouge pas, ouverture comprise : 139 chez les enfants, 113 chez les adolescents, 75 chez les adultes.

## La règle des fins de page

**La liste est un fichier du livre** : `outils/supports-classe/passages.json`. 61 passages qu'une page ne coupe jamais, chacun avec sa raison en une ligne ; deux passages très longs ; huit qu'on garde ensemble quand c'est possible ; trois endroits laissés tels quels, à confirmer par le directeur. Elle attend d'entrer sur la page qu'il relit.

**Les deux passages très longs** : At-Takwîr, 1 à 14, et Ash-Shams, 1 à 9. Dans le Mushaf de Médine, aucun des deux n'est coupé (pages 586 et 595). La règle (pilote, 24/12) : le passage reste entier tant que ses mots gardent au moins quatre cinquièmes de la taille de l'âge ; sinon la page tourne une fois. Le seuil est écrit une fois : `MOINDRE_TAILLE_ENTIERE`, dans `outils/supports-vivants/moteur/composer.ts`.

| | Enfants | Adolescents | Adultes |
| :--- | :--- | :--- | :--- |
| At-Takwîr, 1 à 14 | deux pages, après le verset 6 (pages 31 et 32) | deux pages, après le verset 6 (pages 26 et 27) | une page (17), mots à 81 % de la taille de l'âge |
| Ash-Shams, 1 à 9 | deux pages, après le verset 6 (pages 89 et 90) | une page (72) | une page (45) |

La taille des adultes a été vérifiée sur l'image du vrai lecteur : le même mot fait 143 points de haut sur cette page, 176 sur une page ordinaire. C'est juste au-dessus du seuil.

**Pourquoi après le verset 6.** Pour At-Takwîr, al-Qourtoubî (sur 81:6) dit que ce qui est dans ces versets peut se passer dans ce monde, comme des signes, et que ce qui vient après est au Jour de la Résurrection. Pour Ash-Shams, trois paires sont finies : le soleil et la lune, le jour et la nuit, le ciel et la terre.

## Le verset montré en gris

En haut de la seconde page, le premier verset du passage, plus petit, en gris, sans numéro et sans bande. En bas de la première : « La phrase continue à la page suivante. » En bas de la seconde : « Un rappel pour les yeux : on ne le récite pas. »

- **C'est un dessin, pas un texte.** Un lecteur d'écran ne l'annonce pas : il dit la sourate et les versets de la page, puis ces versets, puis le numéro de la page, puis la phrase du bas. Un essai le prouve sur les fichiers servis.
- **Il se retire par un seul réglage** : `"rappel": false`, dans `passages.json`. Il faut ensuite refaire les fichiers du livre ; aucune ligne, aucune fin de page ne change ailleurs. La phrase « La phrase continue… » reste.
- **Le directeur n'a pas encore dit oui.** La question est prête pour sa page, avec l'image : le garder, ou l'enlever.

## Le prix à payer

Pour que les pages finissent bien, quelques lignes finissent moins bien : **19 lignes s'arrêtent sur un petit mot qui attend la suite, au lieu de 14.** Une fin de ligne n'est pas un arrêt, et chacune a sa raison mesurée. Le pilote accepte ce prix (24/12). Elles attendent d'entrer sur la page du directeur, une par une.

## Une place gardée dans le livre

- La dernière page lue, un signet, la page retenue par une classe : l'application les retrouve par la sourate et le verset, pas par le numéro de page. Elles se rouvrent au même verset ; son numéro de page a souvent bougé d'une ou deux pages.
- Celui qui ouvre le livre pour la première fois arrive sur la page d'ouverture.
- Aucune donnée n'est effacée ; aucune migration.

## Une ligne du lecteur

`lib/features/livres_classe/libelles_livre_classe.dart` : la page d'ouverture n'est dans aucune sourate ; sans cette ligne, l'en-tête lui en inventait une. Accord du pilote (24/12), avec son essai.

## Les contrôles

| Contrôle | Ce qu'il refuse |
| :--- | :--- |
| `outils/supports-classe/grands_mots.py` | Une page qui finit dans un passage de la liste ; un rappel absent, ou de trop |
| `outils/supports-vivants/essais/classe.js` | Sur la page dessinée : un mot changé, une ouverture qui annonce une mauvaise page, une phrase du bas à une autre place |
| `test/core/livres_classe/passages_coran_test.dart` | La même chose, sur les fichiers que l'application sert. **Essayé sur les pages en ligne aujourd'hui, il échoue** : 14 fins de page chez les enfants, 8 chez les adolescents, 4 chez les adultes (At-Takwîr tournait déjà après le verset 6) |
| `test/core/livres_classe/texte_et_traits_test.dart` | Un signe du texte, un trait mal placé ; et, repris de #1107, une menace à côté d'une louange, un médaillon ou une rosace qui manque |

## Refaire les pages

La marche à suivre est dans `outils/supports-classe/LISEZ-MOI.md`. Deux choses à savoir :

- **Les fichiers générés ne se fusionnent jamais à la main** (`couts.json`, `livres/*.json`, `web/livres/classe-*`, les fiches du catalogue) : si une autre branche des livres entre d'abord, on refait les nôtres.
- **Le catalogue entier ne se refait pas depuis cette branche** : seules les six fiches de Juz 'Amma et des « Sourates courtes » viennent d'ici, copiées mot pour mot du fichier que le programme écrit. Les autres restent celles de `main`.
- **La page que relit le directeur a un seul auteur, la session des supports** (pilote, 24/12) : deux auteurs sur une page où il coche des réponses, c'est le risque d'effacer ses réponses. Cette PR n'y touche pas. Le texte, l'image et le code à y ajouter sont dans `outils/supports-vivants/page/ajout-juz-amma/`.

## À décider par le directeur

1. Le verset en gris : le garder, ou l'enlever.
2. Trois endroits laissés tels quels : An-Nâzi'ât 5, Al-Inshiqâq 5, At-Takâthur 5.
3. Le livre peut-il rappeler, à l'ouverture, qu'on demande la protection d'Allah avant de lire ? Rien n'est écrit : ce serait un texte de plus.
