# Juz 'Amma en grands mots : la page qui ouvre le livre, et la fin de chaque page

Écrit le 24/12/2026, réuni avec les trois autres livres refaits le 26/12 (branche `claude/livres-refaits`). **Personne n'a encore essayé ces pages sur un vrai téléphone, et aucun enseignant ne les a relues.** Aucun mot du Coran n'a changé : chaque page est comparée au Mushaf de l'application, signe pour signe.

## Ce qui change

1. **Une page ouvre le livre.** Al-Fatiha, puis les huit parts du juz (celles du Mushaf : 78:1, 80:1, 82:1, 84:1, 87:1, 90:1, 94:1, 100:9), avec leur page ; trois consignes à l'élève, deux à l'enseignant (la troisième, « On tourne la page là où l'on peut s'arrêter. », est retirée le 26/12 : elle touchait aux arrêts, et la page qui finit par « La phrase continue à la page suivante. » la contredisait). Les mêmes consignes que dans la feuille « À dire ». Ses mots : `outils/supports-classe/ouvertures.json`. Le livre n'existe qu'en français : cette page aussi. Les noms des sourates s'y écrivent comme dans le vocabulaire de l'académie : « Al-Fatiha », « Al-Burûj », « An-Nâs » (pilote, 24/12). Ils se lisent dans la table des livres, et rien ne se compose si elle s'écarte du vocabulaire.
2. **Aucune page ne finit plus entre un serment, une condition ou une question, et ce qui vient après.** 28 fins de page étaient fautives, aux trois tailles : les coupes d'At-Takwîr et d'Ash-Shams, et 23 autres.
3. **Les ornements du Moushaf** (PR #1107, qui s'éteint) sont dans ces pages : le nom de la sourate dans un médaillon, le numéro du verset dans une rosace, Al-Ikhlâs un verset par ligne chez les enfants.

Le nombre de pages ne bouge pas, ouverture comprise : 139 chez les enfants, 113 chez les adolescents, 75 chez les adultes.

## La règle des fins de page

**La liste est un fichier du livre** : `outils/supports-classe/passages.json`. 61 passages qu'une page ne coupe jamais, chacun avec sa raison en une ligne ; deux passages très longs ; huit qu'on garde ensemble quand c'est possible ; trois endroits laissés tels quels, à confirmer par le directeur ; une page laissée où elle finit en ligne. Elle attend d'entrer sur la page qu'il relit.

**Corrigé le 26/12, à la relecture du pilote.** An-Nâzi'ât, chez les adolescents : la première page finissait après le verset 5 ; elle finit de nouveau après le verset 6, comme en ligne (`en_ligne`, dans la liste). At-Târiq : une page finissait entre les versets 8 et 9, chez les enfants et chez les adultes ; les versets 8 à 10 sont maintenant un passage qu'une page ne coupe jamais, et ils sont ensemble aux trois tailles.

**Les deux passages très longs** : At-Takwîr, 1 à 14, et Ash-Shams, 1 à 9. Dans le Mushaf de Médine, aucun des deux n'est coupé (pages 586 et 595). La règle (pilote, 24/12) : le passage reste entier tant que ses mots gardent au moins quatre cinquièmes de la taille de l'âge ; sinon la page tourne une fois. Le seuil est écrit une fois : `MOINDRE_TAILLE_ENTIERE`, dans `outils/supports-vivants/moteur/composer.ts`.

| | Enfants | Adolescents | Adultes |
| :--- | :--- | :--- | :--- |
| At-Takwîr, 1 à 14 | deux pages, après le verset 6 (pages 31 et 32) | deux pages, après le verset 6 (pages 26 et 27) | une page (17), mots à 81 % de la taille de l'âge |
| Ash-Shams, 1 à 9 | deux pages, après le verset 6 (pages 89 et 90) | une page (72) | une page (45) |

La taille des adultes a été vérifiée sur l'image du vrai lecteur : le même mot fait 143 points de haut sur cette page, 176 sur une page ordinaire. C'est juste au-dessus du seuil.

**Pourquoi après le verset 6.** Pour At-Takwîr, al-Qourtoubî (sur 81:6) dit que ce qui est dans ces versets peut se passer dans ce monde, comme des signes, et que ce qui vient après est au Jour de la Résurrection. Pour Ash-Shams, trois paires sont finies : le soleil et la lune, le jour et la nuit, le ciel et la terre.

## Le verset montré en gris : retiré

La seconde page devait montrer, en gris, le premier verset du passage, avec « Un rappel pour les yeux : on ne le récite pas. » **Il n'y est pas** : le directeur ne l'a pas confirmé (pilote, 26/12/2026 : une phrase ajoutée qui touche à la religion n'entre que si elle est dans un texte relu ; sinon elle est retirée, ou laissée comme en ligne). Il reste une phrase, en bas de la première page : « La phrase continue à la page suivante. »

Pour le remettre, si le directeur le demande : `"rappel": true`, dans `passages.json`, puis refaire les fichiers du livre. Aucune ligne, aucune fin de page ne change ailleurs.

## Le prix à payer

Pour que les pages finissent bien, quelques lignes finissent moins bien : **19 lignes s'arrêtent sur un petit mot qui attend la suite, au lieu de 14.** Une fin de ligne n'est pas un arrêt, et chacune a sa raison mesurée. Le pilote accepte ce prix (24/12). Elles attendent d'entrer sur la page du directeur, une par une.

## Une place gardée dans le livre

- La dernière page lue, un signet, la page retenue par une classe : l'application les retrouve par la sourate et le verset, pas par le numéro de page. Elles se rouvrent au même verset ; son numéro de page a souvent bougé d'une ou deux pages.
- Celui qui ouvre le livre pour la première fois arrive sur la page d'ouverture.
- Aucune donnée n'est effacée ; aucune migration.

## Ce que le lecteur fait de la page d'ouverture

Elle n'est dans aucune sourate. L'en-tête ne lui en invente pas, « Reprendre » non plus ; « Écouter » y ouvre Al-Fatiha.

## Les contrôles

| Contrôle | Ce qu'il refuse |
| :--- | :--- |
| `outils/supports-classe/grands_mots.py` | Une page qui finit dans un passage de la liste ; un rappel absent, ou de trop |
| `outils/supports-vivants/essais/classe.js` | Sur la page dessinée : un mot changé, une ouverture qui annonce une mauvaise page, une phrase du bas à une autre place |
| `test/core/livres_classe/passages_coran_test.dart` | La même chose, sur les fichiers que l'application sert. **Essayé sur les pages en ligne aujourd'hui, il échoue** : 14 fins de page chez les enfants, 7 chez les adolescents, 4 chez les adultes (At-Takwîr tournait déjà après le verset 6) |
| `test/core/livres_classe/texte_et_traits_test.dart` | Un signe du texte, un trait mal placé ; et, repris de #1107, une menace à côté d'une louange, un médaillon ou une rosace qui manque |

## Refaire les pages

La marche à suivre est dans `outils/supports-classe/LISEZ-MOI.md`. Deux choses à savoir :

- **Les fichiers générés ne se fusionnent jamais à la main** (`couts.json`, `livres/*.json`, `web/livres/classe-*`, les fiches du catalogue) : si une autre branche des livres entre d'abord, on refait les nôtres.
- **Le catalogue entier ne se refait pas depuis cette branche** : seules les six fiches de Juz 'Amma et des « Sourates courtes » viennent d'ici, copiées mot pour mot du fichier que le programme écrit. Les autres restent celles de `main`.
- **La page que relit le directeur a un seul auteur, la session des supports** (pilote, 24/12) : deux auteurs sur une page où il coche des réponses, c'est le risque d'effacer ses réponses. Ces points y sont depuis le 24/12.

## À décider par le directeur

1. Trois endroits laissés tels quels : An-Nâzi'ât 5, Al-Inshiqâq 5, At-Takâthur 5.
2. Le livre peut-il rappeler, à l'ouverture, qu'on demande la protection d'Allah avant de lire ? Rien n'est écrit : ce serait un texte de plus.
