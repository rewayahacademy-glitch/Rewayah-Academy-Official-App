# Bilan de la nuit du 17 au 18/12/2026 (pilote), pour le directeur

Tenu à jour par le pilote jusqu'à votre réveil. « Fait » veut dire « prouvé par vous en production » : **rien ne l'est
encore**. Tout ce qui suit est soit dans `main` (donc en ligne), soit installé en base, soit en cours.

## 1. D'abord ce qui est faux, bloqué ou non prouvé

1. **Aucun paiement réel n'a encore abouti.** La cause trouvée (notre formulaire ne lisait pas le total avant de
   confirmer : Stripe refusait, l'écran disait « carte refusée ») est corrigée et en ligne, mais seul un vrai paiement de
   votre part le prouve (geste 1).
2. **La faille du remplacement (entrer 3 secondes puis sortir) n'est PAS encore fermée en production** : le correctif
   (H2) est dans `main` mais sa migration attend votre « installe H2 » (le serveur Supabase vous demande de confirmer
   deux `DROP` : un index et une clé remplacés, aucune donnée effacée).
3. **20 séances tenues attendent leur paie depuis le 24/10** : aucun écran ne permettait de les décider. Un agent y
   travaille cette nuit (H1-SUITE) ; rien n'est encore livré.
4. Le déploiement automatique des fonctions a échoué une fois (00:03) : GitHub a limité la recherche de la version
   « latest » de l'outil Supabase. Rattrapé au déploiement suivant (00:12, succès). Le remède (fixer la version dans
   `deploy.yml`) touche un fichier protégé : il attend votre ordre.
5. La promesse « examen sous 48 heures » n'est ni dans l'application, ni dans les courriels, ni sur le site : elle vient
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

## 4. Vos réponses attendues (une phrase suffit)

| # | Question | Ce que je ferai sur votre réponse |
| :- | :- | :- |
| Q1 | « installe H2 » ? | J'installe la migration de la présence réelle (2 `DROP` d'un index et d'une clé remplacés, 0 donnée effacée) et je vérifie |
| Q2 | « installe H9 publication » ? | Je retire `session_shared_content` du temps réel (aucun écran ne l'écoute depuis M1-A8 ; c'est la plus grosse charge de la base) |
| Q3 | Fixer la version de l'outil Supabase dans `deploy.yml` (fichier protégé) ? | Je l'écris, une ligne |
| Q4 | Conditions générales `cgv.s4` : « La taxe due selon votre pays est ajoutée au paiement » est faux aujourd'hui (Stripe Tax éteint). On retire la phrase ? | Je change le texte du contrat en fr, en, ar |
| Q5 | Site public : mettre en cache les fichiers (CSS, images) avec des noms à empreinte ? | Lot court sur `site-public/` et `vercel.json` |
| Q6 | Ajouter à la CI les nouveaux scénarios SQL et les tests des courriels (fichier `ci.yml` protégé) ? | Je l'écris |

## 5. En cours cette nuit (agents)

| Lot | Ce qu'il fait |
| :- | :- |
| H7 Fluidité | Les traits fugitifs (cause trouvée : un filet de séparation peint sur la ligne voisine), les saccades du défilement, et le tableau de bord qui lance ses lectures après le premier contenu |
| H1-SUITE | L'écran de la direction pour décider les 20 séances en file de paie ; « remboursement demandé, envoyé » sur le paiement de la famille ; le recompte de Finance |
| H9-BIS | Les lectures lentes qui restent : choix d'une classe par une famille (2 s), liste des candidatures, des enseignants, tableau de bord |

## 6. Non fait (et pourquoi)

- H2 point 6 (le remplaçant qui sort à son tour) et la phrase de la salle pour l'élève quand l'enseignant sort (ELV-2) :
  après l'installation de H2.
- STU-3 au téléphone dans l'espace enseignant (sélecteur Studio ⇄ compte personnel) : demande un changement de la barre de
  navigation, qui attend votre ordre selon le rapport de l'agent H5 (règle « rien ne se déplace sans son ordre »).
- CAN-2 (chaque étape de la candidature dite en une phrase, la même partout) : pas commencé.
