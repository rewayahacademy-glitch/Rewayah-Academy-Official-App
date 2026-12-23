# Élève et famille, de l'accueil à la séance : les défauts graves corrigés (23/12/2026)

Suite du relevé `00-CE-QUE-JE-VOIS.md`. Ordre du pilote du 23/12.

## Ce qui n'est pas prouvé, d'abord

- Rien n'a été essayé en production ni sur un vrai téléphone. Joué dans la vraie application, sur une copie locale, avec des comptes
  d'essai, caméra et micro factices.
- **La famille et l'élève ne lisent plus « En direct » avant la fin prévue**, même quand le cours a vraiment commencé : hors de la salle,
  l'application ne sait pas si l'enseignant est entré. Le vrai « En direct » reviendra avec une petite migration, après la recharge du
  24/12 (accord du pilote).
- Les phrases du remplacement (« un remplaçant est recherché ») existaient déjà dans la salle. Elles sont vérifiées par des tests, pas
  revues à l'écran.

## Ce qui change

| N° | Avant | Maintenant | Image |
| :-- | :-- | :-- | :-- |
| G1 | L'élève adulte ne lisait nulle part que son cours du jour était annulé | Une carte : « Annulée », l'heure barrée, le motif quand la direction l'a écrit | 02, 03 |
| G2 | Au téléphone, « Rejoindre » passait sous la barre du bas | Il est posé juste au-dessus d'elle, comme sur l'accueil de la famille | 01 |
| G3 | « Séance en direct » et « Votre enseignant arrive bientôt », sans enseignant | « C'est l'heure du cours » à l'accueil ; « Votre enseignant n'est pas encore en classe » dans la salle. Aucun délai | 05, 06 |
| Pastille | « En direct » chez l'élève et la famille dès l'heure du cours, même sans enseignant | « C'est l'heure », même pastille, même place ; l'enfant lit « C'est l'heure de ton cours ». L'enseignant et la direction gardent « En direct » | 10 |
| G4 | « La salle n'est pas encore ouverte » au-dessus de « La salle est ouverte » | Une seule phrase, la vraie | 07 |
| G5 | « Sans appareil connecté, Yasmine ne pourra pas entrer en classe » | « À l'heure du cours, Yasmine peut entrer depuis cet appareil, avec vous. Pour utiliser un autre appareil, connectez-le ici. » | 08, 09 |
| Micro | Dans la salle : « Votre micro s'ouvrira quand votre enseignant sera là », alors qu'il doit l'ouvrir lui-même | « Vous pourrez ouvrir votre micro quand votre enseignant sera là. » (accord du pilote, 23/12) | 06 |
| E10 | L'élève découvrait dans la salle que son micro était fermé | Avant d'entrer, sous l'essai du micro : « Votre micro reste fermé à l'entrée. Vous pourrez l'ouvrir quand votre enseignant sera là. » | |

## Les décisions derrière

- **G5** : `PARCOURS-OUVERTURE-2026-11-01.md`, parcours 5, étape 3 (ligne d'arrivée décidée par le directeur le 31/10) : « Élève enfant :
  sur l'appareil connecté au code du foyer, Accueil, « Rejoindre ». Ou le tuteur, sur son propre Accueil : « Rejoindre la salle avec … ». »
- **G3** : la règle du remplacement (`DECISION-REMPLACEMENT-2026-11-07.md`) n'est pas touchée. Quand un remplaçant est cherché ou arrive,
  la salle garde les phrases déjà écrites pour cela.
- **E10** : `salle/JOURNAL-DECISIONS.md`, D-008 et la règle du 25/10 : rien ne s'ouvre à l'entrée sans un geste.

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant | Après | Pourquoi |
| :-- | :-- | :-- | :-- |
| « Rejoindre » de l'élève adulte, au téléphone, salle ouverte | En bas de la carte de la séance ; sur un téléphone de 390 x 844, caché par la barre du bas | Posé juste au-dessus de la barre du bas, visible sans défiler ; la carte garde sa phrase, sans second bouton (image 01) | Ordre du pilote : « seul « Rejoindre » doit cesser d'être caché par la barre du bas ». À montrer au directeur avec B, C et D |
| « Rejoindre », tablette, ordinateur, téléphone couché | Dans la carte | Dans la carte, inchangé (image 04) | |
| Carte du cours annulé | Absente | Au-dessus de « Prochaine séance », le jour même seulement (images 02, 03) | G1 |
| Tout le reste | | Inchangé | |

Images : `docs/current/captures/E2E/ELEVE-FAMILLE-GRAVES/`.
