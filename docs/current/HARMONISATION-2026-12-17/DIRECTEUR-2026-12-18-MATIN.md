# Le directeur, 18/12/2026 au réveil : réponses, ordres nouveaux, et décisions du pilote

> **Page technique, pour les agents.** La page du directeur, en mots simples, est `POUR-LE-DIRECTEUR.md` (règle 10 de `CLAUDE.md`, 18/12/2026).

Source : message du directeur du 18/12/2026 (matin), en réponse au bilan de la nuit
(`BILAN-NUIT-2026-12-18.md`). Ce fichier fait foi pour toutes les sessions ; ses règles générales sont aussi écrites
dans `CLAUDE.md` (le seul fichier que chaque session reçoit).

## 1. Ce que le directeur a dit (citations)

- « Tu m'as laissé des questions mais des fausses questions... Les comptes qui doivent payer sont les miens (test) sauf
  celui de Thierno Amadou mais rien n'empêche de corriger... Pour le reste tu fais le nécessaire je viens de me réveiller
  je ne peux pas tout rattraper. »
- « Pour mon tableau de bord tu le simplifies car il affiche des doublons (une donnée mais de deux manières différentes
  j'ai l'impression). »
- « Pour l'entretien des enseignants tu ne promets rien, tu leur dis la vérité » : ils se sont inscrits et ont donné
  leur accord pour être contactés ; vu le nombre de candidatures, l'académie ne contacte une personne que lorsqu'elle est
  sûre d'avoir besoin d'elle ; un dossier accepté ne veut pas dire un appel automatique à l'entretien ; on embauche les
  enseignants en fonction des inscriptions des élèves (plus d'élèves, plus d'enseignants) ; tout dépend aussi de la
  langue : presque aucun de nos élèves ne parle arabe, et 80 à 90 % des candidats sont arabophones, ils attendent donc
  l'ouverture de classes en arabe ; on les appellera au besoin, qu'ils continuent leurs occupations, « comme on l'a dit
  dans le guide ». « Il faut résumer ceci. »
- « À chaque fois que tu ajoutes des notices, des détails, tu écris tout le texte. C'est pour cela que toutes les pages
  sont longues. […] L'usage voudrait, si le texte est long, d'écrire une portion et proposer un lien pour lire le reste
  […] d'abord il faut le résumer, puis le tronquer, et n'oublie pas le guide est déjà long. Donc faut pas que sa notice
  soit longue. »
- « Il faut aussi permettre à la direction de lire les commentaires. Et actuellement on peut le lire, mais la rubrique
  "n'est pas claire". Celle-là on ne peut pas le lire. »
- « Il faut que tout soit fluide, rapide. Il faut utiliser les standards, les actions UI qui donnent l'impression que
  c'est rapide quand le système doit […] faire du travail en arrière-plan. […] Comme pour envoyer un message, on voit
  directement le signe que le message a été envoyé. […] Et les états de chargement partout, il faut les ajouter. Ils
  existaient avant, mais tu en as supprimé quelques-uns. Par exemple, les boutons de connexion. »
- « Il faut revoir […] toutes les pages de profil et de paramètres. Ils ne sont pas complets. S'il y a des
  fonctionnalités doubles dans ces pages, tu les supprimes. Et s'il y en a qui ne servent à rien, tu actives leur
  logique ou bien tu les supprimes. Il faut permettre aux gens de modifier leurs infos en toute sécurité. »

## 2. Règles générales qui en sortent (écrites aussi dans `CLAUDE.md`)

1. **Un texte long se résume puis se tronque** : quelques lignes, puis « Lire la suite » qui ouvre le texte entier.
   Une notice ajoutée à côté d'un texte déjà long (le guide) est courte. Valable pour tout écran, courriel, push.
2. **Aucune promesse aux candidats enseignants** (ni délai, ni entretien, ni « nous vous écrirons ») : la vérité
   résumée du §1, et c'est tout.
3. **Une question au directeur doit être une vraie question** : si la réponse est dans une décision datée, une
   migration, un réglage ou l'intérêt évident de l'utilisateur final, le pilote décide et l'écrit.
4. **Un geste qui part au serveur se voit tout de suite** (`DECISION-FLUIDITE-2026-11-07.md`, déjà en vigueur) et
   **tout bouton qui attend le serveur montre son attente** (les boutons de connexion d'abord).

## 3. Les questions de la nuit, décidées par le pilote (« tu fais le nécessaire »)

| # | Décision du pilote, 18/12 | Pourquoi |
| :- | :- | :- |
| Q1 H2 | **Installée le 18/12/2026 à 02:53 UTC** sur l'accord du directeur (« oui installe H2 »), après une première tentative à 02:35 restée sans confirmation, où rien n'avait changé. Vérifiée en production en lecture seule : 11 corps conformes, index et clé des cycles en place, données inchangées (42 et 3 lignes), droits inchangés, tâche de chaque minute sans erreur | Ferme la faille dite par le directeur le 17/12 (entrer quelques secondes, sortir, plus aucune alerte) |
| Q2 H9 publication | **Installée par le pilote le 18/12 à 02:56 UTC** : aucun écran de `lib/` ne s'abonne à `session_shared_content` (une lecture par `select`, une écriture par RPC), 0 abonnement actif en base ; la publication porte désormais les huit tables écoutées. Le fichier ne contient aucun `DROP` : aucune confirmation n'a été demandée | Plus grosse charge de la base ; le gain se mesure après une journée d'usage |
| Q3 version de l'outil Supabase dans `deploy.yml` | **Bloquée par le garde-fou** (`.github/` protégé ; le pilote ne modifie pas le garde-fou). Conséquence connue : un déploiement des fonctions Edge échoue parfois ; la fusion suivante les redéploie toutes | Le pilote ne contourne pas un garde-fou |
| Q4 `cgv.s4` (taxe) | **La phrase fausse est retirée** (fr, en, ar) | Stripe Tax est éteint : la phrase est fausse |
| Q5 cache du site | **Reportée** (`vercel.json` protégé) | Même raison que Q3 |
| Q6 CI | **Bloquée par le garde-fou** (`ci.yml` protégé) ; les scénarios sont rejoués par le pilote à chaque lot | Même raison que Q3 |
| Q7 refus et pause | **Écrits par le lot H4-BIS** dans le style de la vérité (§1), courts, en ligne à la fusion | Le directeur a donné le ton ; pas de validation phrase à phrase |
| Q8 canaux du refus | **Déjà décidé par H3** (`H3-NOTIFICATIONS.md` §2 : « dossier retenu ou refusé » = courriel, plus cloche et push) : branché par H4-BIS | Fausse question |
| Q9 « nous vous écrirons » | **Retiré** du courriel et du push `retenu_entretien`, remplacé par la vérité (§1) | Ordre du directeur |
| Q10 octobre | Relevé de H1-SUITE en production (lecture seule, noms gardés hors du dépôt) : les 10 séances d'octobre et celle du 26/11 ont pour enseignant **un seul compte, créé le 24/10, à l'adresse de l'académie, au même nom que le compte de la direction** ; celle du 14/11, un compte de test (« Tester »). Les élèves vus sont des comptes de test, **sauf un vrai élève, vu dans la salle le 30/10 de 19:42 à 20:31** (la famille dont deux mois sont « à financer »). Règle : une séance d'un compte de test se ferme « séance de test, rien dû » ; une séance d'un vrai enseignant se paie au montant du serveur pour la politique en vigueur ce jour-là. Les 2 lignes de novembre (enseignant présent moins d'une minute, aucun élève vu) ont été fermées « rien n'est dû » à l'installation de H1-SUITE (18/12, 03:43 UTC, tracées, 2 lignes d'audit) ; **Réponse du directeur (18/12) : « oui c'est mon compte, mais pas pour les tests, c'est sont des cours réels mais que j'utilise pour tester en vrai l'app et ses fonctionnalités, ferme-les. Tu peux faire le nécessaire sans impacter son fonctionnement réel. »** Les 18 lignes des 10 séances d'octobre sont fermées « rien n'est dû » par la migration `20261218120000_paie_octobre_seances_direction.sql` (tracées sur la ligne et dans `audit_logs`) ; le compte, ses classes et la paie de ses séances à venir ne changent pas. Toute la paie calculée à ce jour (14 séances, 14,41 $) est celle de ce compte ; aucun versement n'a été fait (0 `payouts`, 0 `versements_paie`, 2 exports Wise vides) | « Les comptes […] sont les miens (test) » |
| Q11 fonds des clients engagés | **Règle** : il ne passe jamais sous zéro ; ce qui manque est pris sur la trésorerie libre ; s'il n'y a pas assez, la paie est refusée avec une phrase vraie à la direction. À coder (H1-SUITE installé le 18/12 à 03:45 UTC, cette règle n'y est pas encore) | Qui doit être payé l'est, sans compte négatif |
| Q12 crédit de 30 $ du 15/11 | **Test du directeur** (ses comptes) : noté comme tel | Réponse du directeur |
| Q13 1,99 $ ou 1,90 $ | **Corrigé le 18/12 (le pilote s'était trompé)** : la paie de l'enseignant pour un enfant est de **1,90 $ (45 %) depuis le 01/12/2026**, par la décision du directeur du 11/12/2026 (« le guide de l'enseignant prime », `DECISION-TARIFS-2026-10-18.md`, table `politique_paie_effet` en production, migration `20261211210000`) ; 1,99 $ (47 %) valait jusqu'au 30/11/2026 ; l'adulte reste à 1,57 $ (47 %) ; les prix des familles (v2.2.0) ne changent pas avant le 01/01/2027. Les 3 séances de décembre déjà payées l'ont été à 1,90 $, ce qui est juste. Relevé par l'agent H1-SUITE en production ; `CLAUDE.md` corrigé | Une première réponse du pilote (« 1,99 $ jusqu'au 31/12 ») contredisait la décision du 11/12 |

## 4. Les sommes dues en production (lecture du 18/12, matin)

8 factures « à financer » (315,90 $ en tout) : toutes sur des comptes de test du directeur, sauf la famille de
**Thierno Amadou Barry** (vraie famille) : 55 $ pour novembre, 55 $ pour décembre. Faits : classe rejointe le 30/10,
**aucune séance suivie**, accès suspendu le 15/11 (le jour même de l'émission de la facture de novembre), 3 relances
pour décembre (24/11, 28/11, 30/11), aucune connexion du parent depuis le 30/10, aucune tentative de paiement.
Rien ne la bloque techniquement ; la règle du mois réservé (`A-HARMONISER-REGLES-ARGENT-ET-ARRET.md`) laisse les
factures dues. Le pilote n'annule rien sur une vraie famille. Défaut de logique noté : une suspension le jour même de
l'émission d'une facture, sans relance avant (facture de novembre émise le 15/11). Deux factures à 0 $ restent
« à financer » (comptes de test) : une facture à 0 $ doit se fermer seule.

## 5. Lots ouverts le 18/12 au matin

| Lot | Contenu | Zone |
| :- | :- | :- |
| H4-BIS Candidats, vérité courte | Texte de vérité résumé et tronqué (accueil du candidat, courriel et push `retenu_entretien`, notice du guide) ; composant partagé « Lire la suite » ; refus et pause (Q7, Q8) ; « Pas clair » lisible par la direction ; `cgv.s4` (Q4) | `features/candidature`, `features/admin_guide`, `_shared/courriel`, i18n de ces zones |
| H10 Tableau de bord simplifié | Une donnée, une seule fois | `features/admin_tableau` (après la fusion de H7) |
| H11 Gestes instantanés et chargements | Attente visible sur tout bouton qui part au serveur (connexion d'abord) ; gestes courants affichés tout de suite avec retour arrière | `lib/core/` (composants), `features/auth`, messages |
| H12 Profils et réglages | Toutes les pages de profil et de réglages de chaque rôle : complètes, sans doublon, rien d'inerte, modification des informations en sécurité | pages de profil, compte, réglages |
