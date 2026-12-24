<!-- Le texte à jour de la PR #1096. Titre : Livres de classe : les ouvrir d'un toucher, les partager en classe comme le Coran. GitHub refuse à cette session de modifier la PR (403) : à coller à la place de l'ancien. -->

Ordre du directeur, 23/12/2026 : « que l'enseignant puisse les partager en classe comme le Moussaf actuel dans l'application […] des pages normales, mais avec des caractères adaptés aux différents âges » ; « normalement on clique sur une couverture et c'est ouvert ».

Alignée sur `main` `84e83518b` : le Moushaf, ses signets et les corrections de la salle (#1095) y sont déjà. La fusion n'a donné aucun conflit.

## D'abord : ce qui n'est pas prouvé

- Rien n'a été essayé sur un vrai téléphone, ni en production. Les images viennent des tests.
- Aucun enseignant n'a encore relu les livres, ni la feuille « À dire » (elle le dit elle-même, en tête).
- « Lire avec les voyelles » reste fermée jusqu'à la relecture de ses 160 groupes de mots : aucun fichier, et la table du livre le dit. L'anglais des livres dessinés est fermé aussi.
- Quatorze lignes de Juz 'Amma finissent encore sur un petit mot qui attend la suite (« de », « comment »). Elles sont, une par une et avec la raison, sur la page que relit le directeur.
- **Les pages des livres et la feuille « À dire » sont des fichiers publics** : qui en connaît l'adresse exacte peut les lire, même quand la direction a fermé un livre, comme les pages du Coran. Ils ne portent aucune donnée personnelle ; la feuille a été relue en entier, un parent peut tout y lire.

## Les sept points de la relecture du 24/12

1. **Le trait de 84:21** : un trait ne se pose plus qu'entre deux lettres du même mot. Vérifié sur tous les mots du Mushaf, les quinze prosternations comprises ; l'ancien programme aurait eu la même faute en 27:26.
2. **« À dire »** : « La classe ne voit pas cette feuille à l'écran. » La fiche du lot dit que ces fichiers sont publics, sans donnée personnelle.
3. **La réponse d'accès** s'oublie quand l'écran se ferme, et se redemande quand le compte change. Essai avec deux comptes sur un même appareil.
4. **Un livre attribué à certaines classes**, éteint puis rallumé, revient à elles seules. Le souvenir ne vaut que si le livre n'a pas changé entre-temps ; sinon, le livre revient à ses classes. « L'ouvrir à tous » est un bouton à part.
5. **Les contrôles sont dans les essais de l'application** (`test/core/livres_classe/texte_et_traits_test.dart`) : la place des traits, le nom d'Allah, les coupes de lignes et de pages, les versets de chaque livre, comparés au Mushaf de l'application. Lancé sur les anciens fichiers, il retrouve 84:21, et deux coupes que personne n'avait vues, chez les adolescents (86:4 et 95:8), corrigées. Sans le Mushaf, il échoue ; `versets.py` aussi.
6. **La capsule vidéo** : chez l'élève, elle se pose dans la bande vide au-dessus de la page (image 21) ; devant le Coran, rien ne change. Chez l'enseignant, elle se range seule après quelques secondes, ou d'un toucher, et la page ne bouge pas (images 20 et 23). Lui réserver une marge aurait rendu tous les mots plus petits, d'un dixième environ.
7. **Les petits mots en attente** : comptés avec une liste plus large, 26 lignes chez les enfants, 15 chez les adolescents, 11 chez les adultes ; il en reste **10, 3 et 1**.

## Une seconde relecture, le 24/12 à 4 h : des lignes qui trompaient

Le texte du Coran était juste ; la coupe des lignes ne l'était pas, dans Juz 'Amma en grands mots.

- **111:1, enfants** : une ligne finissait sur « tabbat yadâ abî » (« que périssent les deux mains de mon père »), « lahabin » passait dessous. Al-Masad tient maintenant sur une page, ce nom ne se coupe plus.
- **109:3 à 5, enfants** : « wa lâ ana » était séparé de « 'âbidoun ». Al-Kâfirûn tient sur une page, un verset par ligne.
- **La même faute cherchée partout** : « personne » reste avec son verbe (89:25, 89:26, 90:5, 90:7), 92:19 va à la ligne plus loin, une ligne ne commence plus par le nom d'Allah après une kasra (110:2), une page ne finit plus juste avant « sauf ceux qui croient » (95:5, 103:2).
- Le prix : trois sourates (95, 109, 111) s'écrivent un peu plus petit chez les enfants, à peu près comme chez les adolescents. Une coupe est gardée et dite à l'enseignant : « ahad », seul sur la dernière ligne d'Al-Ikhlâs, chez les enfants.
- L'essai de l'application a ces règles, écrites à part ; lancé sur les fichiers d'avant, il les trouve toutes. Juz 'Amma fait 142, 114 et 74 pages.

## Avec les corrections de la salle

Deux essais de plus, dans la vraie salle, au téléphone de l'élève, un livre à l'écran :

- **L'enseignant sort** : la page reste, à la même place. « Votre enseignant n'est plus dans la salle » se pose dans la bande vide au-dessus de la page et ne cache aucun mot (image 24). Sur un écran plus petit, l'annonce passe quelques secondes sur le haut de la page, comme devant le Coran. Il revient : sa vidéo reprend sa place.
- **L'attente de vingt secondes** : un élève qui attend encore la réponse du serveur voit la page dès que l'enseignant l'ouvre. À la fin des vingt secondes, rien ne bouge et aucune annonce ne vient.

Aucun code de la salle n'a dû changer pour cela. Deux choses vues, laissées telles quelles : si l'enseignant revient dans les six secondes, l'annonce reste jusqu'au bout de ses six secondes ; une annonce qui arrive pendant que la petite vidéo est affichée passe quelques secondes par-dessus elle (la mettre dessous aurait caché la première ligne du livre).

## Ce qui change

- **Cinq livres** : Juz 'Amma en grands mots, Apprendre à lire, Les ablutions, La prière, Les invocations quotidiennes. Un toucher sur la couverture : le livre s'ouvre, à la dernière page lue. Sans réseau, un livre déjà ouvert se relit.
- **En salle** : un toucher sur l'étagère, la classe voit la page. « Aller à » ouvre la table du livre. La page retenue par la classe, le pointeur et l'écriture sont ceux du Coran.
- **Trois tailles** (6 à 13 ans, 14 à 17 ans, adultes), au même verset, à la même leçon. Une classe de filles ou de femmes voit les dessins d'une fille ou d'une femme.
- **« À dire »**, la feuille de l'enseignant : la classe ne la voit pas à l'écran.
- **La direction** ouvre un livre depuis sa fiche, même fermé, et l'ouvre aux autres d'un interrupteur, livre par livre.
- **Étagère de la salle** : le nom du livre s'écrit aussi sous une couverture dessinée, le Coran compris. C'est un choix de l'agent, une ligne à retirer si le directeur n'en veut pas.

Rien en double : même table de documents, mêmes droits, même moteur de pages que le Coran, même partage en salle. Le tableau « Ce qui bouge », avec la phrase qui demande chaque changement : `docs/current/SUPPORTS-BIBLIOTHEQUE/DANS-L-APPLICATION.md`.

## Trois migrations, dans cet ordre

**0 DELETE, 0 DROP, 0 TRUNCATE** dans les trois. Rejouables (chacune jouée deux fois).

1. `20261226280000_livres_de_classe.sql`, md5 `7689393000efdebb7c88a95527d6a70b` : cinq documents de plus, **fermés**. À installer **après** la mise en ligne ; avant, la direction verrait cinq fiches sans page à ouvrir.
2. `20261226280100_livres_de_classe_ouverts.sql`, md5 `05b94364f3b30024fd08d26ec235eaba` : elle les ouvre d'un coup aux inscrits. À installer une fois les livres regardés ; la direction peut aussi les ouvrir un par un, sans elle.
3. `20261226280200_juz_amma_ouvert.sql`, md5 `5d68b764f2492b3060411d5b0ccd419d` : Juz 'Amma en grands mots se lit comme le Coran complet, même sans accès payé. **Décision du directeur, 24/12/2026 : « Oui, Juz 'Amma reste ouvert comme le Coran complet. »** À installer après la première ; elle ne dépend pas de la deuxième. Un livre fermé par la direction reste fermé à tous. Son en-tête dit encore « en attente de la décision » : le fichier est livré tel qu'il a été relu.

Les deux premières ne changent rien de ce qui existe :

| Objet | Avant | Après |
| :--- | :--- | :--- |
| `app_private.library_semer_livres_classe()` | absente | `eb3fb1314ef9e3259e3636c66ab7a3a4` |
| Les 2 550 fonctions déjà là | `33f135416928a0fd1bb628273eb93851` | la même |
| Les 215 politiques | `7435b87d3ae9357a05ab6959d57955a3` | la même |
| Les droits des 378 tables et vues | `8f3bd62a8e5e269c20246b19f2d2188f` | la même |
| Les livres | 0 | 5 fermés (`admin`), puis 5 ouverts (`inscrits`) |

La troisième change **un seul passage** dans une fonction et dans une politique, celui de l'exception du Coran. Si l'un des deux a été réécrit entre-temps, elle s'arrête sans rien changer :

| Objet | Avant | Après |
| :--- | :--- | :--- |
| `private.n4_ressource_lisible(uuid)` | `06c5c11b51780b9150022a613c3728a9` | `bcacdfcf63ed512a286d99a668439f9f` |
| politique `library_resource_lecture` | `392b9dd106a305ce524a2c032c3d9f21` | `fc5286eb9a188b61cf2b2441c0879c38` |
| Les 2 549 autres fonctions déjà là | `09238f233ac2d617fb5e68849cd59db4` | la même |
| Les 214 autres politiques | `c8296e760e8bb9ecfd5b7d41ac223226` | la même |

Mesuré sur une base neuve, avec toutes les autres migrations de `main` d'abord (`20261226320000` comprise), puis ces trois-là : c'est l'ordre de la production. En production (lecture seule, 24/12, 1 h 28 UTC) : la fonction est absente, aucun livre, un compte de direction actif (la première migration en a besoin), et les sept fonctions voisines de la Bibliothèque ont la même empreinte que sur la base d'essai. Relu à 4 h 43 UTC, après les deux dernières migrations installées : la fonction et la politique que change la troisième ont bien les empreintes d'avant.

## À essayer sur un vrai téléphone

1. **Direction** : Pédagogie, Bibliothèque, « Apprendre à lire », « Ouvrir le livre ». Tourner, revenir : on retrouve la fiche.
2. **Enseignant, avant d'ouvrir les livres** : il n'en voit aucun. La direction en ouvre un seul : il voit celui-là seulement.
3. **Enseignant, Bibliothèque** : toucher une couverture. Le livre s'ouvre ; le fermer, le rouvrir : même page. Changer la taille des mots : même leçon.
4. **En salle** : Bibliothèque, toucher « Juz 'Amma en grands mots ». Un élève voit la page ; tourner, « Aller à » une sourate, pointer un mot, écrire : il suit.
5. **« À dire »** pendant le partage : l'élève ne voit rien de cette feuille.
6. **Le téléphone de l'élève** : la petite vidéo de l'enseignant se pose au-dessus de la page, et toutes les lignes se lisent. Devant le Coran, elle reste en bas.
7. **La prière et les ablutions** dans une classe de filles : les dessins sont ceux d'une fille.
8. **Couper le réseau** : un livre déjà ouvert se rouvre.
9. **Un iPhone** : les lettres arabes sont celles des images.
10. **La direction** attribue un livre à une classe, l'éteint, le rallume : seule cette classe le voit.
11. **Une famille en retard de paiement**, une fois les livres ouverts : dans sa Bibliothèque, il reste le Coran et Juz 'Amma en grands mots, et rien d'autre. Juz 'Amma s'ouvre d'un toucher.

## Contrôles

- Analyse et vérificateurs verts ; textes et code généré refaits sans écart.
- **Essais des dossiers touchés** (la salle, les livres, la Bibliothèque, l'accès, les textes, les outils), sur `main` `84e83518b` : 393 fichiers, 6 948 essais passent, 0 échec ; 844 sautés d'office, ce sont ceux qui prennent des images. Ceux des livres, de la Bibliothèque et des outils, rejoués sur `157edf198` : 1 404 passent, 0 échec. La dernière tête, `1d5879061`, n'ajoute que la migration de Juz 'Amma, son essai et les écrits.
- **Tout le reste de la suite** : 1 700 fichiers, 21 164 essais passent, 0 échec ; 11 802 sautés d'office, presque tous des prises d'images. Lancé sur `fa9b12fa2`, juste avant la correction des pages de Juz 'Amma ; les essais des livres ont été rejoués après.
- **Base, comme le contrôle automatique** : 827 migrations sur une base neuve, puis les 290 scénarios nommés et les 230 de la liste, tous verts, ceux des livres et de Juz 'Amma compris. `scenarios_livres_classe.sql` et `scenarios_juz_amma_ouvert.sql` sont ajoutés à la liste que le contrôle automatique rejoue (`supabase/tests/scenarios_rattrapes.txt`).
- Pages : une page sur dix-sept, peinte par l'application, est comparée à l'original (0,56 % de points différents au plus) ; chaque caractère de chaque page existe dans sa police.

## Un point pour le pilote

- Les titres des cartes viennent de la base, en français dans toutes les langues ; les couvertures s'écrivent dans la langue de la personne.

Images : `docs/current/captures/E2E/LIVRES-DE-CLASSE/`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

https://claude.ai/code/session_0163Kjrvhgw9vMEQ5SQagJeT
