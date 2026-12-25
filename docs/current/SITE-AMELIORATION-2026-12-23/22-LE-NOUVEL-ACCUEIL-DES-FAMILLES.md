# Le site montre le nouvel accueil des familles

25/12/2026. L'accueil du parent a changé dans l'application (#1116, en ligne depuis 1 h 42 UTC) : l'heure du cours en grand, ce qui s'est passé la dernière fois, la page où l'on reprend, le
passage à revoir ensemble. Le site montrait l'ancien. Une famille qui lit le site puis ouvre l'application doit voir la même chose.

## D'abord, ce qui n'est pas prouvé

- Rien n'a été vu sur un vrai téléphone, ni dans Safari.
- Aucune personne dont c'est la langue n'a relu la phrase ajoutée en arabe, en anglais, en espagnol et en portugais.
- Le nouvel accueil de l'application n'a pas encore été essayé en production par le directeur (#1116 le dit). S'il change, ces images changent aussi.

## Une erreur à moi, encore en ligne

Sur l'image du travail à préparer, mes données de démonstration disaient « À préparer », « Prepare », « تحضير ». L'application dit « À apprendre », « To learn », « للحفظ ». Les mots des nouvelles
images sont lus dans l'application, plus recopiés par moi.

Sauf un, vu après la mise en ligne : sous « Page 1 », mes données écrivent « Al-Fatiha », et l'application affichait ce jour-là « Al-Faatiha », le nom tel que le serveur le donne. C'est à elle de
l'écrire comme partout ailleurs : signalé au pilote, et corrigé depuis (#1153). L'image du site ne change pas.

## Ce qui bouge par rapport au site actuel

| Où | Aujourd'hui | Proposé |
| :--- | :--- | :--- |
| Accueil, premier écran ; Familles, haut de page | L'ancienne carte ; sa dernière ligne passe sous le bouton « Rejoindre » | La nouvelle : l'heure, la dernière fois, la page où l'on reprend, le passage à revoir. Aucune ligne coupée |
| Accueil, étape 3 ; Familles, « Un profil pour chaque élève » | L'ancienne carte | La nouvelle, au même endroit |
| Accueil, « Toute la famille dans un seul compte » ; L'académie | « Avant le prochain cours », deux lignes | « On reprend : page 1 », « À revoir ensemble avant le cours », au même endroit |
| Comment ça marche, étape 4 | Une carte haute | La carte est plus courte dans l'application : elle s'agrandit et se centre, elle se lit mieux au téléphone |
| La salle de classe, partout où elle se voit, et l'image envoyée avec un lien | « SI » dans le rond de l'enseignant ; en arabe, il n'a pas de titre | « I », comme dans l'application ; en arabe, « سيد إبراهيم » |
| Familles, « Un compte rendu après chaque séance » | | Une phrase de plus : « Avant le cours suivant, l'accueil vous rappelle la page où l'on reprend et ce qu'il faut revoir ensemble. » |
| Confidentialité, en anglais | « The academy's management », « the management » | « We », le mot de la compétence `mots-rewayah` |
| Ce que dit un lecteur d'écran à la place de ces images | L'ancienne carte | La nouvelle |

Rien d'autre ne bouge. L'image des lettres aux organisations reste celle que le directeur doit voir.

![Avant et après, en français, sur un ordinateur](captures/rendez-vous/ordinateur-francais.webp)

![Avant et après, en arabe, au téléphone](captures/rendez-vous/telephone-arabe.webp)

## Une image refaite se voit tout de suite

Un navigateur garde une image un jour, puis peut la montrer encore une semaine. Une personne déjà venue aurait donc vu l'ancien accueil, avec le nouveau film posé dessus. L'adresse d'une image ou d'un
film suit maintenant son contenu : il change, elle change, et le navigateur prend la nouvelle. Plus besoin de donner un nouveau nom à une image refaite. À cette mise en ligne, toutes les adresses changent une fois.

L'image envoyée avec un lien garde son adresse : WhatsApp et Facebook peuvent montrer l'ancienne un moment.

## Ce qui a été vérifié

- Les 51 prises refaites sur l'application en ligne : huit écrans changent, les douze autres gardent leur image, au point près. Dans le film des profils, le passage
  d'un enfant à l'autre change d'un rien. #1146 et #1147, fusionnées depuis, ne touchent aucun écran montré ici.
- Aucun texte coupé dans les films (`captures-application/bords.py`) ; chaque film commence sur son image fixe.
- Dans un navigateur : tous les films du site jouent et s'arrêtent comme avant, au téléphone en français et sur un ordinateur en arabe ; neuf pages, cinq langues, cinq largeurs, rien ne déborde.
- Deux essais neufs refusent une image ou un film dont l'adresse ne suit pas le contenu.

Les prénoms, la classe et les dates restent ceux de la démonstration : aucune vraie personne.
