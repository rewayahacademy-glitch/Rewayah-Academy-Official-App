# VT-STOCK : la vitrine vend des places qui existent (directeur, 01/12/2026)

## L'ordre du directeur

01/12/2026 : « il faut publier toutes les combinaisons possibles (je pense qu'elles sont 35, non ?) ensuite tu actives
le moteur de suggestion qui va toujours afficher les bonnes classes aux familles par ordre de pertinence » ; « une
vitrine veut dire qu'on a ça en stock, alors choisissez » ; « les enseignants sont là, les candidats sont là, des
centaines […] Alors pourquoi tu dis qu'on cherche ? […] Tu vends des places qui existent » ; « J'interdis des
formulaires […] avec des dates ou bien des heures interminables. Au lieu d'installer un picker, un simple picker, un
drop-down. Tu cliques une fois, tu choisis ou bien tu écris la date ou bien l'heure. »

Les enseignants recrutés sont bloqués **volontairement** par le directeur (pas d'entrée en production pendant les mises
à jour) : l'offre réelle, ce sont les candidats prêts (étape `verifications`) et les recrutés, déjà comptés par
`private.of_nombres_cartes` (OF-S4a, migration `20261210202000`).

## Les 35 combinaisons

Une classe se tient trois jours par semaine, à la même heure : il y a **35 triplets de jours** (7 jours, 3 parmi 7).
Toutes les 35 sont couvertes par des candidats (`docs/current/ETUDE-CAPACITE-COUTS-2026-11-30.md`, tableau « Les 35
combinaisons de 3 jours »). Une **cellule** de la vitrine = un triplet × une heure de début × la langue × le public de
l'élève. Publier les cellules une par une dans `offres_horaires` donnerait des milliers de lignes et un classement lent :
le moteur les **produit à la lecture**, pour l'élève qui regarde, à partir des heures déclarées par les enseignants.
C'est ce que veut dire « publier toutes les combinaisons » ici.

## Serveur (lot VT-STOCK-S)

1. `private.vitrine_cellules(p_eleve uuid, p_fuseau text, p_voeu jsonb)` : pour le public de l'élève (tranche, genre),
   sa langue de cours et le fuseau de la famille, produit les 35 triplets × les heures de début permises (règle de nuit
   existante du moteur ; aucune heure inventée), compte les enseignants de chaque cellule avec
   `private.of_nombres_cartes` (un seul appel, en ensembles) et garde les cellules qui ont **au moins
   `vitrine.cellules_min_enseignants` enseignants** (réglage, 1 par défaut).
2. Classement par pertinence : le vœu (jours et heure choisis) d'abord (triplet identique, puis deux jours communs ;
   heure identique, puis la plus proche), puis le nombre d'enseignants, puis l'ordre stable des jours. Sans vœu : le
   nombre d'enseignants. Les classes ouvertes avec une place et les créneaux déjà publiés restent en tête, sans doublon
   (même triplet, même heure, même langue = une seule carte).
3. Branchement dans `private.vitrine_pour` derrière le réglage `vitrine.source_cellules` (booléen) : allumé, les
   cellules complètent les cartes ; éteint, rien ne change. **Allumer ce réglage = activer le moteur de suggestion.**
4. Une carte de cellule a l'état `place` (« Une place vous attend »), son jeton, ses trois créneaux, `nb_enseignants`,
   `nb_langues`, `langues`, la même forme JSON que les autres cartes.
5. `public.choisir_carte_vitrine` accepte le jeton d'une cellule : la demande porte les jours et l'heure de la cellule
   (`demandes_horaires_famille`), la direction place ensuite (placement direct éteint). Le jeton se vérifie au serveur
   (une cellule qui n'a plus d'enseignant est refusée avec la raison existante `carte_perimee`).
6. Garde-fous : migrations additives, aucun `DELETE`/`DROP`/`TRUNCATE` (hors réécriture d'un CHECK), scénario SQL
   rejoué sur Postgres nu, temps mesuré de `vitrine_pour_eleve` avec 377 candidats (objectif : moins d'une seconde).

## Écran (lot VT-STOCK-E)

Critère d'acceptation : `docs/current/GESTION-CLASSES/maquettes/parcours-famille.html` (ordre des écrans, boutons,
retours, règles), **avec ces corrections du 01/12** :

- **Aucune liste longue** : les jours, sept boutons sur une ligne (un toucher chacun) ; l'heure, **un seul champ
  déroulant** où l'on choisit d'un clic ou l'on écrit l'heure. Plus aucune grille de 17 heures.
- **Le langage du stock** : « Voici les places disponibles pour Mariam », « 12 enseignants disponibles pour ce
  créneau ». Supprimés partout : « Nous cherchons », « En formation », « attend d'autres familles », « Dites-nous vos
  heures », « Aucun créneau n'est encore possible ». Sans carte pour l'heure choisie : les places réelles les plus
  proches, jamais un formulaire.
- Le genre manquant se demande au début du parcours, sur place ; la photo manquante juste avant l'envoi, sur place.
- Retour revient d'un pas ; rien ne se perd (jours, heure, carte) en allant et revenant ; aucune navigation qui
  remplace la pile.
- La question « à quel moment de la journée » du profil disparaît (les jours et l'heure la remplacent).
- La tranche d'âge s'écrit avec les textes de l'application (traduits), jamais avec le nom français du serveur.
- La recherche montre un vrai mouvement au téléphone comme à l'ordinateur, s'arrête quand le serveur répond ; ses
  coches restent lisibles en sombre.
- Les écrans remplacés sont supprimés dans la même PR (règle des surcouches).

## Preuve avant fusion

Le pilote fait le parcours entier sur la pile locale avec des comptes fictifs (enfant sans genre, sans photo, adulte,
heure sans place), en clair et en sombre, en français et en arabe, à 390, 1280 et 1440, et envoie au directeur une
capture par écran. Le directeur fait l'essai en production après fusion.

## Commentaires du directeur sur la page du parcours (01/12/2026, 00 h 29 et 00 h 31 UTC)

- **Les jours en trois temps.** « Le fait de cocher les jours doit être à trois temps. Sinon, les gens ne vont pas
  savoir qu'ils doivent cocher 3 jours. » L'écran demande « Choisissez votre premier jour », puis « votre deuxième
  jour », puis « votre troisième jour » ; les jours déjà choisis restent affichés ; Retour retire le dernier ; au
  troisième, on passe à l'heure. Jamais un bouton « Continuer » grisé sans explication.
- **Le paiement à l'envoi (garantie).** « c'est pas mieux de payer, d'exiger le paiement là, sur cet écran, tout en
  leur disant pourquoi […] on reçoit beaucoup de spam et de faux comptes […] on exige une garantie de paiement. Et vous
  ne serez facturé que lorsque vous allez commencer réellement les cours. […] à toi de voir c'est quoi le plus
  optimal. » Arbitrage du pilote : le premier mois se paie sur l'écran « Vérifier et envoyer », par le formulaire de
  paiement existant ; la somme est un crédit gardé pour l'élève, qui ne commence à être consommé qu'au premier cours ;
  si la classe ne commence pas ou si la famille annule avant le premier cours, remboursement intégral. Une
  préautorisation bancaire est écartée (elle expire au bout de 7 jours chez Stripe, avant l'ouverture de beaucoup de
  classes). L'écran donne la synthèse en trois phrases (le texte « faux comptes » de `DECISION-TARIFS-2026-10-18.md`
  et `PAIEMENT/STRATEGIE-PAIEMENT-2026-11-23.md`) et un lien vers le texte complet existant. **Dépendance serveur** : la
  règle « pas d'avance sans classe » (V0-DIAG-PAIEMENT) doit admettre un élève qui a une demande vivante de la
  vitrine, et le remboursement automatique doit exister : lot VT-PAIEMENT, après VT-STOCK.

- **Confirmé par le directeur le 22/12/2026** : « Dès la demande, sinon on peut pas affecter un prof ». La carte est débitée à l'envoi de la demande ; le mois est
  rendu en entier si la classe ne commence pas ou si la demande est retirée. Ne plus reposer la question ; le site et les conditions doivent dire la même chose
  (`docs/current/marque/masterplan-videos/SITE-A-METTRE-EN-LIGNE-2026-12-22.md`).

## Retours du directeur sur la vitrine en production (01/12/2026, 06 h 47 heure du téléphone)

- **Jour déjà choisi** : « la couleur d'une journée choisie change de couleur, ou adopte un signe qui montre vraiment que
  c'est indispo car déjà choisi en plus du petit texte ». Un jour pris est grisé, porte une coche et son rang (« 1er »),
  et ne se touche plus.
- **Toutes les cartes donnent les mêmes détails** : « sur les choix les détails différents d'un choix à l'autre. Tu as
  abandonné la maquette ». La carte suit la maquette validée (`maquettes/classes.html`, `carteV`) : heure, « chez vous
  · toute l'année / l'heure change en été », les jours, l'état, la langue, le public (tranche et côté), le nombre
  d'enseignants, la durée de séance, **et le prix**. Choisir une carte ne fait qu'ajouter l'état « choisie ».
- **Le prix est montré (décision du 01/12/2026, qui remplace « Ce que la famille ne voit jamais : un prix » de la
  maquette des classes)** : « Il faut donner tous les détails nécessaires y compris le prix ». Prix lus au serveur
  (`tarifs_publics`, `DECISION-TARIFS-2026-10-18.md`), jamais écrits en dur.
- **Une seule différence entre les cartes** : « il ne doit pas y avoir une différence entre vitrine de la main et
  d'autres vitrines. S'il doit y en avoir c'est entre les vraies salles avec enseignant et les échantillons. » Deux
  sortes à l'écran : « Classe ouverte, avec son enseignant » et « Place disponible » (créneau publié ou cellule, même
  carte).
- **La direction voit les vitrines** : « Les vitrines doivent être visibles sinon on navigue à l'aveugle ». L'onglet
  « Créneaux de la vitrine » montre la vitrine telle que la famille la voit, pour un profil choisi (tranche, côté,
  langue, ville), avec les mêmes cartes ; les créneaux publiés à la main y sont des places comme les autres.
