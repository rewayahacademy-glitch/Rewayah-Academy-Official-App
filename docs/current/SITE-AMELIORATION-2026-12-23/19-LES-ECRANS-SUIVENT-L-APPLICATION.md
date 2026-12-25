# Les écrans du site suivent l'application : les noms des sourates, la question du niveau

24 et 25/12/2026. Dans la nuit, l'application a changé deux choses qu'on voit sur les écrans du site. Une famille qui lit le site puis ouvre l'application doit lire la même chose.

- **Les noms des sourates** (#1123) : une seule écriture par langue, « An-Nâs » en français, « Al-Fatiha » et « An-Nas » en anglais. Le site en écrivait deux autrement.
- **La question du niveau** (#1136) : en anglais et en arabe, elle demandait où l'élève se trouve (« Where is Adam today? », « أين آدم اليوم؟ »). Elle demande maintenant son niveau.

## D'abord, ce qui n'est pas fait

- **Dans la Bibliothèque en anglais, un livre dit encore « Al-Fatihah »** (« Al-Fatihah and the last juz of the Quran… »). C'est l'application qui l'écrit ; l'image du site suivra quand elle
  l'aura corrigé.
- **Les articles en anglais n'ont pas bougé.** Ils disent « Al-Baqarah », « Al-Jumu'ah », « Al-Ma'idah » et « Al-Qiyamah » ; l'application dit « Al-Baqara », « Al-Jumu'a », « Al-Ma'ida » et
  « Al-Qiyama ». Un texte du directeur ne se corrige pas sans lui : le pilote lui pose la question.
- **L'accueil de la famille va changer** (#1116, « Le rendez-vous » et « Le chemin ») : l'image et le film `accueil` seront à refaire le jour où cette demande est en ligne.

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
