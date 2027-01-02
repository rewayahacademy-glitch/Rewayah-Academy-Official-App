# L'Aide dit aux parents qu'une photo de l'enfant est demandée

25/12/2026, avec l'accord du pilote (11 h 01 UTC) : « une question courte, dans les cinq langues, disant qu'elle est demandée, pourquoi, et qui la voit ». Le texte français est celui qu'il a relu, mot pour mot.

## Pourquoi

Un parent découvrait dans l'application, au moment d'envoyer sa demande, qu'il doit ajouter une photo du visage de son enfant. Rien sur le site ne le disait.

## Ce qui n'est pas prouvé, d'abord

- Aucune personne dont c'est la langue n'a relu l'arabe, l'anglais, l'espagnol ni le portugais. Aucun vrai téléphone, pas de Safari.
- **La page Confidentialité dit encore que la photo est facultative**, même pour un enfant. C'est faux, et l'application dit la même chose dans son propre texte. Les deux se corrigeront en un seul geste, avec leur numéro de
  version (branche `claude/site-confidentialite-photo`). D'ici là, la question n'a pas de lien vers cette page ; il se posera ce jour-là.
- C'est la règle d'aujourd'hui, et rien de plus. Le directeur n'a pas encore tranché la photo du visage pour la future page des femmes.

## Ce qui bouge par rapport au site actuel

| Où | Aujourd'hui | Après | Pourquoi |
| :--- | :--- | :--- | :--- |
| Aide, après « Un enfant peut-il s'inscrire seul ? » | Rien sur la photo | Une question de plus, dans les cinq langues | Un parent doit le savoir avant de s'inscrire |

> **Faut-il une photo de mon enfant ?** Oui, une photo de son visage, avant l'envoi de votre demande d'horaire : l'enseignant reconnaît ainsi chaque élève. Son enseignant, les élèves de sa classe, votre foyer et la
> direction la voient. Pour un adulte, elle est facultative.

![La question ouverte : cinq langues au téléphone, français et arabe à l'ordinateur](captures/photo-enfant/la-question-ouverte.webp)

## D'où viennent les faits

- **Demandée** : le réglage `placement.photo_enfant_obligatoire`, lu en production le 25/12 : allumé. Il ne vise que les enfants. L'écran la demande après le choix de la place et avant l'envoi.
- **Pourquoi** : la phrase de l'application, « l'enseignant reconnaît ainsi chaque élève ».
- **Qui la voit** : la règle du serveur (`private.photo_visible_par`), lue en production le 25/12.

Si la direction éteint le réglage, cette réponse devient fausse : la changer le même jour, avec la page Confidentialité et la page des adultes.

## Ce qui a été essayé

- Un essai de plus (`site-public/tests/test_langues.py`) : la question, sa raison, qui voit la photo et le cas de l'adulte, dans les cinq langues.
- La page Aide en cinq langues, à 320, 390 et 1280 de large : rien ne déborde ; la question s'ouvre et se lit.
