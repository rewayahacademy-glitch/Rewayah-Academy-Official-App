# Reprise du 1er janvier 2027 : ce qui reste, pour la session suivante

Écrit le 01/01/2027 à 16 h 35 UTC par le pilote, sur ordre du directeur (« il faut le consigner sur un document qu'une session
prochaine va les réutiliser »). Dépôt public : aucun nom ici. Les noms, les classes et les montants sont sur la page privée du
directeur « Relais : ce qui reste à livrer » (https://claude.ai/artifact/9TNA85cJ8P6XsZVVbTiWij).

**Avant d'écrire une ligne** : `CLAUDE.md`, `docs/current/GUIDE-DES-AGENTS.md`, puis ce fichier. Rien d'autre tant que la
tâche ne le demande pas.

## 0. Le soir du 1er janvier (ajouté à 19 h 50 UTC ; prévaut sur la suite)

**En ligne** : version 3241, base jusqu'à `20261226402100`.

- #1230 : un impayé ferme l'entrée en cours, jamais les livres (`401900`).
- #1231 : jeton de la salle avec l'heure réelle (fin des refus 401 pendant dix minutes après un changement de droits).
- #1232 : une demande suit le placement (`402000`, quatre demandes reprises, aucun avis) ; « Sayyid » ou « Sayyida » selon le genre
  (`402100`).

**Les deux premiers cours réels n'ont pas vraiment eu lieu** (lire `session_events` et `livekit_webhook_deliveries`, jamais le seul
statut) :

- 17 h UTC : l'élève avait prévenu ; l'application a noté « enseignant absent » et relancera tout le monde le 3 janvier à 17 h 30.
- 18 h UTC : environ 14 minutes d'enseignant sur 45. Trois causes distinctes : le jeton (corrigé) ; une élève sous Samsung
  Internet 31, ressortie 15 s après chaque changement chez l'autre (`NEGOTIATE_FAILED` en essai local quand le navigateur refuse la
  renégociation ; raison du refus inconnue) ; une tablette dont l'envoi s'engorge (la vidéo étouffe la voix).

**En cours**

| Branche | Quoi | État |
| :-- | :-- | :-- |
| `claude/envoi-engorge` | Connexion faible : couper l'image quand l'envoi s'engorge, garder la voix, rendre l'image ensuite | Mesuré en essai, relu, deux points à corriger avant la PR. Visé : avant le 2 janvier 11 h 30 UTC |
| `claude/absence-annoncee` | Absence annoncée d'un élève (`402200`) ; l'enseignant nommé pendant un cours entre tout de suite (`402300`) | Relue : deux bloquants en correction. À installer avant le 3 janvier 12 h UTC, puis la direction corrige la séance du 1er janvier 17 h : Classes, Séances, « … », « Corriger » |
| à ouvrir | Trace du refus de liaison dans Sentry ; retour en salle plus sûr | Après l'envoi engorgé |
| `claude/accueil-eleve-a-jour` | Accueil de l'élève, jugé « ancien style d'il y a 3 mois » par le directeur | Images à montrer avant toute PR |

**À savoir** : aucune mise en ligne autour d'un cours réel (2 janvier : 12 h, 16 h, 22 h UTC ; 3 janvier : 17 h, 18 h). La
protection anti-robot de l'hébergeur refuse parfois nos contrôles répétés (403 « challenge », y compris sur une police) : espacer
les contrôles, ne pas la contourner. Disque du poste : une copie du dépôt pèse 2,5 Go, retirer celles qui ne servent plus.

**Attend le directeur** : refaire le cours de 18 h ou le compter comme donné ; payer ou non l'enseignant quand toute la classe a
prévenu (aujourd'hui : rien).

## 1. Où l'on en est

- État à 16 h 35 ; l'état du soir est au §0.
- Les lots 0 à 4 du guide des agents sont en ligne. Le travail en cours est au §0.
- **La demande de paiement est allumée** depuis 16 h 12 UTC (`paiement.premier_avant_cours` = true). Un élève placé dans une
  classe, avec ou sans enseignant : sa famille reçoit un avis, avec le montant et « Payer ». L'affectation d'un enseignant
  n'est jamais bloquée par le paiement (directeur, 01/01/2027). Chaîne complète :
  `docs/current/PAIEMENT/PAYER-AVANT-LE-COURS-2026-12-31.md`.
- Deux familles ont payé par carte le 01/01 : le circuit Stripe est prouvé. Les six autres ont reçu leur courriel.

## 2. À faire d'abord, avec une date

| Quand (UTC) | Quoi |
| :-- | :-- |
| 2 janvier, après 4 h 45 et 5 h 15 | Lire les factures et relances de la nuit, les premières réglage allumé : aucune double facture, aucun second courriel pour une famille prévenue la veille, les deux familles qui ont payé à jour, aucune relance pour les classes sans enseignant |
| 2 janvier, après 12 h 45, 16 h 45 et 22 h 30 | Cours réels : séance tenue, salle fermée seule 15 minutes après la fin, cahier arrivé une seule fois, lisible par la famille et la direction, paie calculée |
| 4 janvier, après 16 h | Première fermeture réelle d'une entrée pour un premier paiement manquant : l'écran de la famille dit la vérité, un paiement la rouvre, et les livres restent ouverts (`20261226401900`, installée ; un impayé ferme l'entrée en cours, jamais les livres) |

## 3. À prouver en vrai

- Un vrai cours du début à l'envoi du cahier. Tout est prouvé sur une copie, rien en production.
- Une inscription complète : placement, courriel, paiement, arrivée de l'enseignant après des cours manqués, écart au solde.
- L'avis unique au moment d'un placement fait par la direction (l'allumage a prouvé l'envoi, pas ce geste).
- Un jeu puis une classe sur un vrai iPhone ; l'appareil d'un élève ajouté par code, avec deux appareils.
- La connexion d'une enseignante sur tablette a échoué à la vérification anti-robot ; elle est entrée par Google dans Chrome.
  Cause non trouvée. Le bouton réessaie vraiment depuis la PR #1225.

## 4. Demandé, pas fait, dans l'ordre proposé au directeur

1. **Verser la paie aux enseignants depuis l'application.** Branche `claude/versements-enseignants` (25/12, 213 fichiers) : ni
   relue, ni installée, et `main` a beaucoup bougé depuis, surtout le paiement. Comparer d'abord, reprendre ce qui vaut, ne
   pas fusionner telle quelle.
2. **« Rattraper »** un cours manqué, puis **« Réviser »** : maquettes seulement
   (`docs/current/REPRISE-PROGRAMME-PEDAGOGIQUE.md`).
3. **Écrans étirés sur ordinateur** : aucun contrôle général n'a été fait, demandé depuis novembre.
4. **Dire à la direction qu'une famille a payé.** Aujourd'hui elle le lit dans la classe, sans avis.
5. **Notifications du téléphone** : aucune des six familles prévenues n'avait un appareil où elles arrivent. Comprendre
   pourquoi (jamais proposées, refusées, ou abonnement retiré : réponse 410 vue deux fois).
6. **Application Android** : prête avec Shorebird ; il manque la signature, créée par le directeur sur son ordinateur. Jamais
   envoyée à un agent.
7. **Méthode écrite pour refaire les films** : pas écrite.

Les jeux s'arrêtent au chapitre 1 d'« Apprendre à lire » (guide, §6) : ne pas en commencer d'autres.

## 5. Petits défauts connus

- Textes juridiques : les Conditions et la page d'annulation disent encore « ni aux ressources » pour un impayé, alors que
  les livres restent ouverts depuis le 01/01/2027. À corriger avec l'accord du directeur.
- Serveur : `mes_groupes_famille_v` rend encore les classes de tout le foyer à un élève qui l'appellerait hors de l'application.
- Suivi de l'élève : `historique_seances_eleve` répond 403 et `progression_famille` répond 400.
- Tableau : l'avis « image pas envoyée » en couvre le haut quelques secondes.
- Prix du cours individuel : mauvais mois dans l'heure qui précède minuit UTC, le dernier jour du mois.
- Paiement : un remboursement fait directement chez Stripe, après le départ de l'élève, rouvre la facture et relance la
  famille. Passer par le geste de la direction.
- Paiement : après des cours manqués, la famille reçoit le lendemain une relance ordinaire sans la nouvelle somme.
- Paiement : si l'annulation d'une facture échoue à la fermeture d'une classe, elle n'est pas retentée ; trace au journal du
  serveur.
- Les autres, une ligne chacun : en tête de `docs/current/REGISTRE-LOTS.md`, « LE PASSAGE HUMAIN ».

## 6. Attend une réponse du directeur, sans insister

- Un enseignant corrige une absence plus de 30 minutes après le cours : sa paie change-t-elle seule, ou avec son accord ?
  Conseillé : avec son accord.
- Prénoms des camarades pour un parent qui ouvre la salle (PR #1213).
- Allumer l'avis « La leçon est prête » aux familles.
- Livre de la prière : « les mains sur la poitrine » après l'inclinaison.
- Lire et signer les deux contrats ; écouter le film arabe.
- Deux horaires de classe à vérifier (page privée).
- Un élève avait prévenu et la séance n'a pas eu lieu : l'enseignant touche-t-il quelque chose ? Aujourd'hui 0, et la
  direction le lit sur la séance. S'il veut la moitié, c'est un lot à part.

## 6 bis. Laissé par les lots du 1er janvier au soir

- La famille qui note elle-même l'absence de son enfant : pas encore. La direction la note (lot ABSENCE-ANNONCEE).
- Changer l'enseignant quand l'ancien est dans la salle : il finit le cours. Le choix « dès maintenant » reste à faire.

## 7. Ménage, avec son accord

PR remplacées, à fermer après avoir comparé : #1107, #1120, #1131, #1132, #1133, #1184, #1207. Ne jamais fusionner #1056 ni
#1061 ; ne jamais rendre prête #1078 ; ne jamais supprimer `claude/peaceful-babbage-kw51qm`.

## 8. Ce qu'il faut savoir pour travailler

- Le garde-fou réserve au directeur le lancement et la relance des travaux GitHub, la modification du texte d'une PR et son
  retour en brouillon. `gh api` en écriture : adresse du dépôt avec ses majuscules, numéro en toutes lettres. Un refus se dit,
  il ne se contourne pas.
- `execute_sql` en production : lecture seule, aucun appel à une fonction `private`. Une écriture passe par une migration, dans
  `main` d'abord, installée mot pour mot, empreintes relues, hors de 4 h 30 à 5 h 30 UTC et loin d'un cours.
- Les fonctions d'envoi se déploient seules à chaque fusion. La fusion #1228, sans changement d'écran, n'a pas redéployé
  l'application.
- Un lot qui touche l'argent a une relecture indépendante qui rejoue ses propres cas sur une base locale : le 01/01, elle a
  trouvé trois erreurs graves que les essais du lot ne voyaient pas.
- Peu d'agents, aucune nouvelle session sans son ordre. Le directeur lit sur téléphone : phrases simples, ce qui est faux
  d'abord.
