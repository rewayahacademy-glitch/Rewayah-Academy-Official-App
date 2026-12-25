# Un livre sur un téléphone couché : des flèches, et le numéro de la page (25/12/2026)

## D'abord : ce qui n'est pas prouvé

Personne ne l'a encore essayé sur un vrai téléphone. Les images viennent de l'application construite, dans un navigateur
réglé comme un téléphone (568, 740, 844 et 932 points de large), avec une personne inventée.

## Ce qui bouge par rapport à l'application actuelle

| Où | Avant → après | Pourquoi | Image |
| :-- | :-- | :-- | :-- |
| Un livre de classe, téléphone couché | Ni flèche, ni « Page 5 sur 194 » : on tournait au doigt, et rien ne le disait. → Une flèche de chaque côté, posée sur la marge blanche de la page ; le numéro se lit sous le titre, avant la leçon | Le directeur, le 25/12 : « sans moyen d'afficher les autres pages » ; le pilote, le même jour : « la page du livre ne doit pas rapetisser […] pas une rangée en bas qui mange la hauteur » | `avant-apres-740`, `apres-fr`, `apres-ar` |
| Le même, quand un parent lit avec son enfant | « Avec Aïcha », puis la leçon. → « Avec Aïcha », le numéro de la page, puis la leçon, sur la même ligne | Le numéro ne chasse pas le nom de l'enfant | `avec-aicha` |

Rien d'autre ne change de place. La page garde exactement sa largeur et sa hauteur. Debout, sur une tablette et sur un
ordinateur, rien ne change.

## Vérifié

- **Aucune lettre n'est couverte.** Le texte le plus proche du bord a été mesuré sur chaque page de chaque livre, aux trois
  âges : il commence à 49,7 millièmes de la largeur ; les flèches s'arrêtent à 49. Le contrôle des pages
  (`outils/supports-vivants/essais/classe.js`) refuse désormais tout mot placé sous une flèche : un livre remis en page ne
  peut pas l'oublier.
- La page suivante est à gauche, comme dans un livre arabe, en toute langue ; elle s'ouvre par le haut. À la première et à la
  dernière page, la flèche qui ne mènerait nulle part n'est pas là.
- Glisser le pouce à partir d'une flèche fait défiler la page ; toucher la flèche la tourne.
- Sur le plus petit téléphone, le disque fait 40 points et le doigt garde ses 48.
- Le numéro tient sur une ligne, entier, sur chaque page de chaque livre, en français, en anglais et en arabe, à 568 de large.
- On redresse le téléphone, puis on le recouche : c'est toujours la même page.
