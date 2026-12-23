# Le point de fin de séance se ferme, et la séance dit qu'il est envoyé

Ordre du pilote, 23/12/2026 : « après l'envoi, la page se ferme et la vérité s'écrit sur l'objet : la séance porte
« Point envoyé à 14 h 43 », pas seulement un message ». Constat de départ : `06-CONSTAT-POINT-DE-FIN-DE-SEANCE.md`
(PR #1071) : la page restait ouverte après l'envoi, avec un bouton qui permettait de renvoyer le même point.

## Ce qui change

| Avant | Maintenant |
| :--- | :--- |
| Après l'envoi, la page reste ouverte ; le succès est un bandeau en haut, hors de la vue | La page se ferme et ramène là d'où l'on vient (accueil, « À terminer », la salle, les revenus) |
| Rien sur l'accueil ne dit que le point est parti | Dans « Ma journée », la séance porte « Point envoyé à 14:43 » ; un toucher rouvre le point pour le relire ou le corriger. Même phrase sur la grande carte, sur la page de la classe et sur le point lui-même. Un autre jour : « Point envoyé le 22 décembre à 14:43 » |
| « Enregistrer la correction » est toujours là, même sans rien changer | Le bouton vient avec le premier changement et s'en va si l'on remet tout comme avant : le même point ne repart pas |
| Un seul élève présent, à écouter : toucher « Acquis », descendre, toucher « Envoyer le point » | « Acquis » ou « À renforcer » envoie. La page le dit avant, et rappelle d'écrire la note d'abord |

L'heure s'écrit « 14:43 », comme partout dans l'application.

## Ce qui bouge par rapport à l'application actuelle

Rien ne change de place. Une ligne s'ajoute sous une séance finie de « Ma journée » ; la ligne « Dernier point de fin de
séance » de la page de la classe devient touchable.

## La chaîne

1. L'enseignant envoie. Refus ou réseau coupé : la page reste ouverte, sa réponse aussi, la cause est écrite, le bouton
   permet de renvoyer.
2. Reçu : la page se ferme, sauf si l'enseignant est déjà passé à un autre écran. L'avis en haut redit la phrase.
3. L'accueil, « À terminer », la classe et les revenus se relisent : la séance n'est plus réclamée.
4. Correction : pendant le délai réglé côté serveur, depuis la séance.

## Ce qui n'est pas fait

- **Le serveur accepte encore deux fois le même point** : il le compte comme une correction (sans effet sur la paie, mais
  une ligne de plus au journal). L'application ne le propose plus ; le refuser aussi côté serveur demande une migration.
- Un élève seul présent à la **première** séance d'une classe n'est pas « à écouter » (règle du serveur : rien n'a encore
  été vu) : il est « A suivi » d'office, et un seul toucher suffit déjà, « Envoyer le point ».

## Preuves

Parcours joué sur la pile locale (comptes d'essai), en français et en arabe, à 390 et 1440 :
`docs/current/captures/E2E/POINT-ENVOYE/`. Tests : `test/features/point_seance/`. Rien n'est encore prouvé en production.
