# Le point de fin de séance : constat (23/12/2026)

Demandé par le pilote : combien de points, combien de gestes, à quel moment, pourquoi si peu, et le geste le plus court. **Rien n'est codé.**
Lu en production, en lecture seule, le 23/12.

## 1. La réponse, d'abord

**Ma phrase « deux points en tout, presque personne ne le remplit » était trompeuse.** Le point existe depuis le 11/12. Depuis, il était dû deux
fois ; il a été rempli deux fois, moins de quatre minutes après la fin. Aucun ne manque.

| Séances tenues | Nombre | Ce qui a été rempli |
| :-- | :-- | :-- |
| Du 1er au 11/12, avant que le point existe | 5 | L'ancien cahier, cinq fois sur cinq |
| Depuis le 11/12, un élève présent | 2 | Le point, deux fois sur deux |
| Depuis le 11/12, l'élève n'a pas suivi le cours | 1 | Aucun point possible, c'est la règle |

La donnée est rare parce que **peu de séances ont lieu**, pas parce que l'enseignant ne la saisit pas. Deux points ne prouvent pas non plus que
le geste est bon : un seul enseignant, un seul élève à chaque fois.

**Le vrai défaut trouvé : l'enseignant ne voit pas que son point est parti.** Le 15/12, le même point a été envoyé huit fois, dont cinq fois en
trois secondes ; le 22/12, deux fois. La réponse et la page n'ont jamais changé : ce ne sont pas des corrections. Explication la plus probable, lue
dans le code et pas vérifiée auprès de l'enseignant : après l'envoi, la page reste ouverte ; « Point envoyé » s'écrit tout en haut, hors de la
vue, et le bouton du bas devient « Enregistrer la correction ». Il appuie donc encore.

## 2. Ce que le point coûte aujourd'hui

| Situation | Touchers pour le point | Déjà rempli tout seul |
| :-- | :-- | :-- |
| Première séance d'une classe | 1 : « Envoyer le point » | Les présents, « A suivi », la page notée par la salle |
| Les suivantes | 2 : « Acquis » ou « À renforcer » pour l'élève à écouter, puis « Envoyer » | La même chose |
| Un autre élève à renforcer | 1 de plus par élève | |

S'y ajoutent « Quitter » et sa confirmation. Le geste court demandé (« A suivi » par défaut, un toucher pour « À renforcer », la page reprise de
la salle) **existe donc déjà**.

## 3. Quand il est proposé

1. L'enseignant quitte après l'heure de fin : la page du point s'ouvre toute seule.
2. Il quitte avant l'heure de fin : un écran de fin propose le point, mais la page répond « La séance n'est pas terminée. Revenez ici après le
   cours. » **C'est le vrai trou** : deux des huit séances tenues depuis le 1er décembre se sont finies ainsi, 4 et 16 minutes en avance.
3. Plus tard : sur la carte de l'accueil et en tête de « À terminer ». Aucun rappel ne part.

## 4. Le geste le plus court, proposé, dans cet ordre

1. **Dire clairement que c'est parti, et fermer.** Après l'envoi, la page se ferme et l'accueil dit « Point envoyé ». Corriger reste
   possible 24 heures, depuis « Voir le point de fin de séance ». Aucun changement côté serveur.
2. **Un toucher au lieu de deux** quand un seul élève est présent : « Acquis » ou « À renforcer » envoie le point. Aucun changement côté
   serveur.
3. **Ne plus renvoyer l'enseignant qui finit un peu plus tôt.** Il répond en sortant ; sa réponse est gardée et part à l'heure de fin, quand
   la présence est connue. Demande un changement côté serveur : aujourd'hui, le point est refusé avant l'heure.
4. **Le proposer dans la salle** dès que « Temps prévu écoulé » s'affiche : seulement si des points se mettent à manquer.
5. Pas de rappel de plus : aucun point ne manque.

## 5. Ce que ça change pour les cartes

- « Ses élèves » et la carte de l'élève resteront souvent sans fait tant que peu de séances ont lieu. Elles sont prévues pour : le prénom
  seul, jamais un fait inventé.
- « À renforcer » n'a encore jamais été utilisé. Le mot de la carte ne sera donc pas vu avant un moment.
