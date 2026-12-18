# Bilan de la nuit du 17 au 18/12/2026 (pilote), pour le directeur

> **Page technique, pour les agents.** La page du directeur, en mots simples, est `POUR-LE-DIRECTEUR.md` (règle 10 de `CLAUDE.md`, 18/12/2026).

Tenu à jour par le pilote jusqu'à votre réveil. « Fait » veut dire « prouvé par vous en production » : **rien ne l'est
encore**. Tout ce qui suit est soit dans `main` (donc en ligne), soit installé en base, soit en cours.

## 1. D'abord ce qui est faux, bloqué ou non prouvé

1. **Aucun paiement réel n'a encore abouti.** La cause trouvée (notre formulaire ne lisait pas le total avant de
   confirmer : Stripe refusait, l'écran disait « carte refusée ») est corrigée et en ligne, mais seul un vrai paiement de
   votre part le prouve (geste 1).
2. **La faille du remplacement (entrer 3 secondes puis sortir) : correctif installé en production le 18/12 à 02:53 UTC**
   (H2, après votre « oui installe H2 » et votre confirmation des deux `DROP`) et vérifié en lecture seule (corps des
   fonctions, index, clé, droits, données inchangées, tâche de chaque minute sans erreur). Non prouvé tant que votre geste
   ne l'a pas montré : un enseignant de test entre 5 s puis ressort pendant son cours, une nouvelle pré-alerte doit partir
   après 60 s.
3. **Séances tenues en attente de paie depuis le 24/10** : aucun écran ne permettait de les décider. H1-SUITE
   (fusionné #996) a été installé le 18/12 à 03:43 et 03:45 UTC et vérifié en lecture seule : les 2 séances de novembre
   (personne de mesuré présent) sont fermées « rien n'est dû », tracées ; **les 10 séances d'octobre attendent votre
   décision** dans Finance > Paie (« Séances à décider »). Non prouvé tant que vous n'avez pas ouvert cet écran.
4. Le déploiement automatique des fonctions a échoué une fois (00:03) : GitHub a limité la recherche de la version
   « latest » de l'outil Supabase. Rattrapé au déploiement suivant (00:12, succès). Le remède (fixer la version dans
   `deploy.yml`) touche un fichier protégé : il attend votre ordre.
5. **387 candidats attendent leur entretien et aucun moment d'entretien n'est ouvert** (table `entretien_creneaux` vide
   en production) : cette étape ne peut pas avancer sans vous (geste 5). Jusqu'ici leur écran leur demandait « Choisissez
   le moment » et menait à un choix vide ; le lot H4 (PR #993) leur dit la vérité. **Une promesse déjà envoyée est
   fausse** : le courriel et la notification « retenu pour un entretien » disent « nous vous écrirons dès qu'un moment
   sera ouvert », mais ouvrir un moment n'écrit à personne (vérifié en base le 18/12 : `ouvrir_creneau_entretien`
   n'envoie rien ; le modèle de courriel existe, rien ne l'envoie). Voir Q9.
6. La promesse « examen sous 48 heures » n'est ni dans l'application, ni dans les courriels, ni sur le site : elle vient
   d'un texte publié ailleurs (annonce, réseau social, groupe). **Vous seul pouvez la retirer.**

## 2. Ce qui est en ligne cette nuit

| Lot | Ce qui change pour les gens | Dans `main` | En base | À prouver par vous |
| :- | :- | :- | :- | :- |
| H3 Notifications | Les alertes de remplacement ne partent plus par courriel (push et cloche) ; la direction ne reçoit plus un courriel par incident ; une diffusion à plus de 50 personnes n'envoie jamais un courriel par personne | oui | installée | ouvrir l'application sur votre iPhone (réabonnement au push) |
| H1 Paiement | Le formulaire lit le total avant de payer ; une commande abandonnée se ferme seule en 30 min (vérifié : la tâche tourne toutes les 5 min, la dernière commande ouverte depuis le 01/11 est close) ; un paiement fait à la 31e minute est quand même crédité ; « Reprendre le paiement » marche après un rechargement | oui | installée | geste 1 |
| H5-H6 Collaborateurs et contextes | Le collaborateur invité ne fait plus les lectures réservées à la direction (fin des « ne se charge pas » et des relances infinies) ; le retour ne change plus d'espace ni d'enfant | oui | installée | geste 2 |
| H8 Site public | Site allégé (scripts différés, textes sans taxe ni conversion fausses, 5 langues) | oui | aucune | ouvrir le site sur un téléphone |
| H2-bis Textes | « n'est pas dans la salle » au lieu de « en retard » (vrai aussi quand l'enseignant sort) ; la direction « reçoit une alerte dans l'application, une seule fois par séance » | oui | aucune | lire les phrases |
| H9 Base | La liste des conversations est construite en une requête (283 → 61 ms en local au volume de production ; la production mesurera) ; 9 index ; une politique de sécurité lue une fois par requête | oui | 2 migrations sur 3 installées | aucune action |
| H9-BIS Lectures lentes | Le tableau de bord de la direction (comptes en attente de validation), la liste des enseignants et le choix de la ville se calculent en une passe au lieu d'une lecture par compte (local : 195 → 7 ms, 288 → 75 ms, 106 → 91 ms, 31 → 5 ms ; la production mesurera). Mêmes lignes, mêmes nombres (prouvé par comparaison ancien/nouveau corps) | oui (#992) | 3 migrations installées le 18/12 à 01:19, corps identiques au rejeu du pilote | ouvrir le tableau de bord et la liste des enseignants |

## 3. Vos gestes, dans l'ordre (5 minutes chacun)

1. **Payer la plus petite somme due avec une vraie carte**, voir « Paiement reçu » sans rien relancer, puis la
   rembourser depuis Finance. Avant : Stripe > Développeurs > Webhooks > point de terminaison `…/stripe-webhook` :
   vérifier que ces 7 événements sont cochés : `checkout.session.completed`, `checkout.session.async_payment_succeeded`,
   `checkout.session.async_payment_failed`, `checkout.session.expired`, `charge.refunded`, `charge.dispute.created`,
   `charge.dispute.closed` ; et que la clé publiable (secret `STRIPE_PUBLISHABLE_KEY`) est une `pk_live_` du même compte.
2. **Se connecter avec un compte de collaborateur** (une invitation acceptée) et ouvrir chaque écran de ses missions :
   aucun « ne se charge pas ».
3. **Ouvrir l'application sur votre iPhone** (le push se réabonne).
4. **Retirer la phrase « examen sous 48 heures »** là où elle est publiée.
5. **Ouvrir des moments d'entretien** (bureau de la direction, entretiens) : 387 candidats attendent.

## 4. Vos réponses attendues (une phrase suffit)

| # | Question | Ce que je ferai sur votre réponse |
| :- | :- | :- |
| Q1 | « installe H2 » ? | **Répondu (« oui installe H2 ») : installée le 18/12 à 02:53 UTC, vérifiée** |
| Q2 | « installe H9 publication » ? | **Décidé et fait par le pilote (« fais le nécessaire ») : installée le 18/12 à 02:56 UTC, vérifiée** |
| Q3 | Fixer la version de l'outil Supabase dans `deploy.yml` (fichier protégé) ? | Je l'écris, une ligne |
| Q4 | Conditions générales `cgv.s4` : « La taxe due selon votre pays est ajoutée au paiement » est faux aujourd'hui (Stripe Tax éteint). On retire la phrase ? | Je change le texte du contrat en fr, en, ar |
| Q5 | Site public : mettre en cache les fichiers (CSS, images) avec des noms à empreinte ? | Lot court sur `site-public/` et `vercel.json` |
| Q6 | Ajouter à la CI les nouveaux scénarios SQL et les tests des courriels (fichier `ci.yml` protégé) ? | Je l'écris |
| Q7 | Un candidat refusé ou mis en pause ne lit que le titre (« Candidature refusée ») : la direction choisit un modèle de refus, mais aucun texte n'existe pour le candidat. Huit phrases sont proposées dans `H4-CANDIDATS.md` §7 (fr, en, ar). Vous les validez, ou vous les corrigez ? | Je les mets en ligne telles que vous les validez ; rien n'est en ligne avant |
| Q8 | Refus, pause, pièce refusée, complément demandé : le candidat doit-il recevoir un courriel et une notification ? Aujourd'hui il l'apprend en ouvrant l'application | Je branche les canaux existants (H3) |
| Q10 | Les 10 séances d'octobre (politique de paie v1.0.0, sans tarif par élève) : quel montant payer ? Au tarif d'aujourd'hui (paie anticipée v2.3.0 : 1,90 $ enfant, 1,57 $ adulte par élève présent et par heure), le serveur calcule environ 6,40 $ au plus pour les dix ; il l'affiche sur chaque ligne sans jamais le préremplir | Rien : c'est votre geste, dans Finance > Paie (après installation de H1-SUITE) |
| Q11 | Toute paie de séance puise dans « fonds des clients engagés » (15,59 $ le 18/12) et aucune règle ne l'empêche de passer sous zéro. On paie octobre de là, ou de la trésorerie libre ? Faut-il un plancher ? | J'écris la règle et je la code |
| Q12 | Le seul encaissement (crédit de 30 $ du 15/11) n'a pas de commande Stripe (`reference_id` nul). D'où vient-il ? | Je le note dans le dossier comptable |
| Q13 | Tarif enfant : `CLAUDE.md` dit 1,99 $ par élève et par heure ; la politique en vigueur en base depuis le 01/12 (v2.3.0, paie anticipée) dit 1,90 $. Laquelle est juste ? | Je corrige la source fausse |
| Q9 | Le courriel et la notification « retenu pour un entretien » promettent « nous vous écrirons dès qu'un moment sera ouvert », et rien ne le fait. On tient la promesse (à l'ouverture d'un moment, notification et cloche aux candidats qui peuvent le prendre, jamais un courriel par personne au-delà de 50) ou on la retire des deux textes ? | Je fais l'un ou l'autre ; en attendant, l'application ne la répète pas |

## 5. En cours cette nuit (agents)

| Lot | Ce qu'il fait |
| :- | :- |
| H7 Fluidité | Les traits fugitifs (cause trouvée : un filet de séparation peint sur la ligne voisine), les saccades du défilement, et le tableau de bord qui lance ses lectures après le premier contenu |
| H1-SUITE | L'écran de la direction pour décider les 20 séances en file de paie ; « remboursement demandé, envoyé » sur le paiement de la famille ; le recompte de Finance |
| H7 Fluidité (PR #995, CI en cours) | Traits fugitifs du tableau de bord (filet peint sous la ligne suivante : 4 → 0 au balayage), page repeinte à chaque image (787 → 4 objets peints à l'arrêt), lectures secondaires après les chiffres (garde de 3 s ajoutée par le pilote). Non fait : minuterie d'une minute des alertes (signal temps réel absent), salle avec une vraie vidéo |
| H1-SUITE (fusionné #996, deux migrations installées le 18/12 à 03:43 et 03:45 UTC) | Écran « Séances à décider » dans Finance > Paie (10 séances d'octobre à fixer par vous, 2 de novembre fermées à l'installation : aucun élève présent) ; la famille lit « demandé par la direction le … », puis « envoyé à votre banque le … » avec le délai de Stripe. Non fait : l'échec tardif d'un remboursement chez Stripe (il faudrait abonner le webhook à `refund.failed` et `charge.refund.updated`) |
| H4 Candidats (PR #993, CI en cours) | Une phrase vraie par étape de la candidature (entretien à fixer, fixé, tenu ; pièce à reprendre) ; aucun délai chiffré (test) ; les phrases de refus attendent Q7. Corrigé par le pilote : sans moment ouvert, la carte dit « Aucun moment d'entretien n'est encore ouvert. Quand il le sera, vous le choisirez ici. » (et non « l'académie vous écrit », faux, Q9) |

## 6. Non fait (et pourquoi)

- H2 point 6 (le remplaçant qui sort à son tour) et la phrase de la salle pour l'élève quand l'enseignant sort (ELV-2) :
  après l'installation de H2.
- STU-3 au téléphone dans l'espace enseignant (sélecteur Studio ⇄ compte personnel) : demande un changement de la barre de
  navigation, qui attend votre ordre selon le rapport de l'agent H5 (règle « rien ne se déplace sans son ordre »).
- `vitrine_pour_eleve` (2 s pour une famille qui choisit une classe) et `lister_candidatures` : non accélérés (voir H9-BIS).
- Courriel et push sur refus, pause, pièce refusée (Q8) ; la phrase du push « retenu pour l'entretien » dit « Rien à faire »
  en dur, à rendre vraie quand des moments seront ouverts, et sa promesse d'écrire attend Q9.
