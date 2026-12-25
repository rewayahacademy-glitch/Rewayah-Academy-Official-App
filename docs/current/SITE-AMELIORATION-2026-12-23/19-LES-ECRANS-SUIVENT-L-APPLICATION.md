# Les écrans du site suivent l'application : les noms des sourates, la question du niveau

24 et 25/12/2026. Dans la nuit, l'application a changé deux choses qu'on voit sur les écrans du site. Une famille qui lit le site puis ouvre l'application doit lire la même chose.

- **Les noms des sourates** (#1123) : une seule écriture par langue, « An-Nâs » en français, « Al-Fatiha » et « An-Nas » en anglais. Le site en écrivait deux autrement.
- **La question du niveau** (#1136) : en anglais et en arabe, elle demandait où l'élève se trouve (« Where is Adam today? », « أين آدم اليوم؟ »). Elle demande maintenant son niveau.

## Ce qui restait à faire, et qui l'est depuis

- **Dans la Bibliothèque en anglais, un livre disait « Al-Fatihah »** : corrigé dans l'application (#1128), et sur le site avec #1150.
- **Les articles en anglais** : cinq sourates suivent l'application depuis le 25/12, voir la fin de cette fiche.
- **Le nouvel accueil de la famille** (#1116) : ses écrans sont sur le site depuis #1148.

## Deux défauts à moi, trouvés en refaisant ces images

- **Le film anglais de la question du niveau, en ligne depuis le 24/12 à 23 h 38 UTC, coupe le titre** dès que la réponse est touchée : en anglais, le mot de Praxis passe de quatre lignes à deux,
  tout l'écran remonte de 23 points, et le cadre ne suivait pas. Il suit maintenant le titre, mesuré dans l'application.
- **Recrutement, en arabe : les deux chadda du titre « هل جئت لتتعلّم أم لتعلّم؟ » étaient coupées** en haut de l'image. Le cadre commence quatre points plus haut, à la même taille.

Un outil cherche maintenant ce genre de coupe dans les soixante films (`captures-application/bords.py`). Il n'en trouve plus.

## Ce qui bouge par rapport au site actuel

| Où | Aujourd'hui | Proposé |
| :--- | :--- | :--- |
| Cours, en français, première partie | « les sourates courtes, d'An-Nas à Az-Zalzalah » | « les sourates courtes, d'An-Nâs à Az-Zalzalah » |
| Le compte rendu et le travail à préparer, en anglais, en espagnol et en portugais (écran anglais) : image et film | « Al-Fatihah, verses 1 to 4 » | « Al-Fatiha, verses 1 to 4 » |
| Le travail à préparer, en français : le film, quand il montre Maryam | « An-Nas, versets 1 à 3 » | « An-Nâs, versets 1 à 3 » |
| Cours, « Enfants et adultes », en anglais, en espagnol et en portugais : image et film | « Where is Adam today? » ; titre coupé dans le film | « What level is Adam at today? », sur deux lignes ; titre entier |
| Le même écran, en arabe | « أين آدم اليوم؟ » | « ما مستوى آدم اليوم؟ » |
| Recrutement, en arabe : image et film | Le haut du titre est coupé | Le titre est entier |
| Ce que dit un lecteur d'écran à la place de ces images | Les anciens mots | Les nouveaux |

Rien d'autre ne bouge. L'image anglaise de la question est plus haute de 35 points, comme la française. Son cadre change, donc son nom aussi (`question-niveau`) : un visiteur de la veille ne verra
pas l'ancienne, rognée.

![Les noms des sourates, avant et après](captures/noms-des-sourates/avant-apres.png)

![La question du niveau et le titre de Recrutement, avant et après](captures/noms-des-sourates/question-du-niveau.png)

## Ce qui a été vérifié

- Les 51 prises du site refaites sur l'application en ligne depuis le 25/12 à 0 h 38 UTC (`242d7dcd9`), comparées image par image : seules changent celles qui portent ces mots. La Bibliothèque bouge
  d'une nuance invisible.
- Un essai garde l'écriture des sourates : `tests/test_programme.py`. Il échoue sur le site d'avant. Il ne lit pas l'application : un nom changé là-bas n'arrête pas la mise en ligne.

Les prénoms, la classe et les dates restent ceux de la démonstration : aucune vraie personne.

## Les articles en anglais, le 25/12

Ordre du pilote du 25/12 : le directeur a demandé une seule écriture partout (24/12). Seuls ces noms changent dans les articles, rien d'autre.

| Article en anglais | Avant | Maintenant |
| :--- | :--- | :--- |
| My child is tired | Surah Al-Baqarah (Quran 2:286) | Surah Al-Baqara (Quran 2:286) |
| Learning the Quran in a group | Surah Al-Baqarah (Quran 2:148) | Surah Al-Baqara (Quran 2:148) |
| Learning the Quran in a group | Surah Al-Ma’idah (Quran 5:2) | Surah Al-Ma’ida (Quran 5:2) |
| Learning the Quran alone, without a teacher | Surah Al-Qiyamah (Quran 75:16-18) | Surah Al-Qiyama (Quran 75:16-18) |
| Learning the Quran alone, without a teacher | Surah Al-Jumu’ah (Quran 62:2) | Surah Al-Jumu’a (Quran 62:2) |
| Teaching your child the Quran | Surah Al-Alaq (Quran 96:1-5) | Surah Al-’Alaq (Quran 96:1-5) |

Les six autres sourates citées avec leur verset étaient déjà écrites comme dans l'application. Un essai compare maintenant chaque nom à son numéro (`tests/test_programme.py`) ; il échoue
sur le site d'avant. En français, tout était déjà pareil. L'espagnol et le portugais gardent l'orthographe de leur langue : l'application n'existe pas dans ces langues.
