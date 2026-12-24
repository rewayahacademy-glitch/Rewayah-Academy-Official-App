# Les écrans du site suivent l'application : les noms des sourates

24/12/2026 au soir. L'application écrit maintenant chaque sourate d'une seule façon (#1123, en ligne le même soir) : « An-Nâs » en français, « Al-Fatiha » et « An-Nas » en anglais. Le site
en écrivait deux autrement. Une famille qui lit le site puis ouvre l'application doit lire le même nom.

## D'abord, ce qui n'est pas fait

- **Les articles en anglais n'ont pas bougé.** Ils disent « Al-Baqarah », « Al-Jumu'ah », « Al-Ma'idah » et « Al-Qiyamah », l'écriture courante en anglais ; l'application dit
  « Al-Baqara », « Al-Jumu'a », « Al-Ma'ida » et « Al-Qiyama ». Ce sont les articles du directeur : au pilote de dire s'ils suivent.
- **La question du niveau** (« Where is Adam today? », « أين آدم اليوم؟ ») demande en arabe et en anglais où l'élève se trouve, pas où il en est. L'application la corrige de son côté ; le site
  refait ces deux images et ces deux films dès que la nouvelle question est en ligne, dans cette même demande.
- **L'accueil de la famille va changer** (#1116, « Le rendez-vous » et « Le chemin ») : l'image et le film `accueil` seront à refaire le jour où cette demande entre.

## Ce qui bouge par rapport au site actuel

| Où | Aujourd'hui | Proposé |
| :--- | :--- | :--- |
| Cours, en français, première partie | « les sourates courtes, d'An-Nas à Az-Zalzalah » | « les sourates courtes, d'An-Nâs à Az-Zalzalah » |
| Le compte rendu et le travail à préparer, en anglais, en espagnol et en portugais (écran anglais) : image et film | « Al-Fatihah, verses 1 to 4 » | « Al-Fatiha, verses 1 to 4 » |
| Le travail à préparer, en français : le film, quand il montre Maryam | « An-Nas, versets 1 à 3 » | « An-Nâs, versets 1 à 3 » |
| Ce que dit un lecteur d'écran à la place de l'image du travail, en anglais | « review Al-Fatihah » | « review Al-Fatiha » |

Rien d'autre ne bouge : ni une place, ni une taille, ni une couleur. Les pages en arabe disaient déjà comme l'application ; l'espagnol et le portugais, qu'elle n'a pas, suivent l'anglais.

![Avant et après](captures/noms-des-sourates/avant-apres.png)

## Ce qui a été vérifié

- Les 51 prises du site refaites sur l'application du 24/12 à 23 h 12 UTC (`590cf7a8a`), puis comparées image par image à celles du site : seules changent celles qui portent ces noms. Le reste
  est identique ; la Bibliothèque bouge d'une nuance invisible.
- Un essai garde l'écriture : `tests/test_programme.py`. Il échoue sur le site d'avant, il passe sur celui-ci. Il ne lit pas l'application : un nom changé là-bas n'arrête pas la mise en ligne.

Les prénoms, la classe et les dates restent ceux de la démonstration : aucune vraie personne.
