# 08. Anomalies classées, spécification, revue critique et plan (mission §4 à §13)

## Ce qui est faux, bloqué ou non prouvé

- Rien de ce dossier n'est corrigé : tout est « spécifié ». Seule la mécanique du P0-A est
  « testée localement ».
- Les réglages Supabase Auth de production et la facture Google Cloud ne me sont pas lisibles.
- Deux causes restent indéterminées : l'arrêt de U02 après une connexion Google, et le refus
  de tous les codes de U01.
- « Fait » voudra dire : le directeur s'inscrit lui-même en production depuis le navigateur de
  Facebook ou d'Instagram, sur un téléphone, et arrive à son dossier.
- Écart à signaler : `CLAUDE.md` dit « aucun lot hors Boucle 1 ». Cette mission vient d'un ordre
  plus récent du directeur (programme du 01/12), qui prévaut ; les lots ci-dessous restent
  petits et sans nouvel écran.

## 1. Anomalies

### P0 : des personnes ne peuvent pas entrer

| N° | Anomalie | Cause démontrée | Preuve | Lot |
| :--- | :--- | :--- | :--- | :--- |
| P0-A | Une connexion réussie ne fait pas avancer l'écran ; le code retapé est refusé | Une erreur d'adresse (`code` du lien d'invitation, lien ouvert sans vérificateur, retour d'erreur) est poussée dans le flux d'authentification, rejouée, et ferme `SourceSessionSupabase.etats()` ; aucun `onError`, aucun réabonnement ; après `verifyOTP`, l'écran attend le routeur | essai local ; U08 en production (deux codes acceptés, aucun profil) ; 17 « invalid flow state » en trois jours | L1 |
| P0-B | Le lien ouvert dans un autre navigateur ne connecte pas, périme le code, et perd le questionnaire | PKCE lié au navigateur de la demande ; `ConfirmationURL` consomme le jeton ; brouillon sur l'appareil ; le code est présenté en second | U08, U09, U10, U12 ; 4 inscriptions par courriel commencées dans un navigateur intégré | L2, L3, puis S2 |

### P1 : des personnes perdent du temps ou reçoivent le mauvais message

| N° | Anomalie | Cause | Preuve | Lot |
| :--- | :--- | :--- | :--- | :--- |
| P1-A | Liens et codes périmés par les nouvelles demandes | Aucun délai avant renvoi ; sujet identique, messages empilés | U01, U03 (16 demandes), U12 ; 13 « One-time token not found » le 02/12 | L2, L4 |
| P1-B | Lien expiré ou déjà servi : impasse, clics répétés | La page explique au lieu d'emmener ; pas de contrôle « session déjà ouverte » | 7 « email link has expired », dont 5 de suite | L2 |
| P1-C | Adresse mal tapée | Aucun contrôle de domaine proche, aucune relecture | U04, U06 ; R25, R42 | L5 |
| P1-D | Code refusé sans raison lisible | Un seul message pour faux, périmé, remplacé | code ; U01 : **cause indéterminée** | L2 |
| P1-E | Arrêt au premier écran après connexion sans profil | **Indéterminé** : aucune mesure | U02 | L7 |
| P1-F | Mauvaise langue des courriels | Langue non enregistrée au profil (705 enseignants sur 721) ; rien pour Google et invités | base | S1 |
| P1-G | Aucun accusé de réception pour un candidat enseignant ; promesse « moins de 48 heures » à l'écran | Modèle absent ; clé `attente.delai` commune aux familles et aux candidats | modèles, envois | agent C4 + question Q4 |
| P1-H | Bouton Google dans un navigateur intégré | Refus possible par Google (`disallowed_useragent`) | source Google ; une réussite observée | L2 |
| P1-I | Traduction automatique payante et non relue pour les modèles fixes | 15 modèles manquent en en, 22 en es et pt, 1 en ar ; bascule dans `rendre` | `04` | L6 |

### P2 : gêne, dette

| N° | Anomalie | Lot |
| :--- | :--- | :--- |
| P2-A | Chiffres arabo-indiens supprimés dans le champ du code | L2 |
| P2-B | Plusieurs appuis sur Google ouvrent plusieurs flux | L2 |
| P2-C | Questionnaire perdu au changement d'appareil | S2 |
| P2-D | Courriels en es et pt, interface sans es ni pt ; langue `ff` active sans modèles | question Q3 |
| P2-E | `supabase/config.toml` ne reflète pas la production (confirmation, adresses de retour, sujets) | L8 |
| P2-F | Rien n'est mesuré avant le compte | S3, L7 |
| P2-G | Durée du code d'une heure ; `max_frequency` d'une seconde | réglage du directeur après L1 |
| P2-H | Annonces : vérifier qu'elles ne sont pas retraduites à chaque passage | L6 |

### P3 : finition

Lien de désinscription vers `/fr/` ; DMARC en `p=none` ; clé `connexion.codeInvitationIndice`
identique en anglais et en français ; témoignages (`06`).

## 2. Critères d'acceptation

Chaque critère se prouve par un test automatique **et** par le directeur en production.

**P0-A**

1. Après une erreur sur le flux d'authentification, un `signedIn` ultérieur est vu par
   `SessionControleur` (test : celui de l'essai local, à verser dans `test/core/session/`).
2. Ouvrir un lien d'invitation ne produit aucun appel `/token` avec le code d'invitation
   (attendu en production : 0 « invalid flow state »).
3. Après un code accepté, la personne quitte l'écran « code envoyé » en moins de 2 secondes,
   sans dépendre du flux ; le bouton ne redevient pas actif après une réussite.
4. Aucun code refusé dans les 5 secondes qui suivent un code accepté pour le même compte.

**P0-B**

5. Inscription commencée dans le navigateur de Facebook ou d'Instagram, courriel lu dans une
   autre application : la personne tape le code dans le premier navigateur et entre, sans avoir
   ouvert le lien. L'écran et le courriel mettent le code en premier.
6. Si elle ouvre quand même le lien dans un autre navigateur : elle est connectée dans ce
   navigateur (lien par `token_hash`), et le code du message n'a pas été périmé par une simple
   ouverture.
7. Dans un navigateur intégré reconnu, un bandeau dit d'ouvrir la page dans Chrome ou Safari ;
   aucun bandeau dans Chrome, Safari, Firefox, Samsung Internet (test sur une liste d'agents
   utilisateurs).
8. (Après S2) Les réponses du questionnaire sont retrouvées dans le second navigateur.

**P1**

9. « Renvoyer » est inactif 60 secondes, avec le décompte ; le sujet du courriel porte le code.
10. Lien expiré ou déjà servi avec une session ouverte : entrée directe. Sans session : un seul
    bouton, « Recevoir un nouveau code ».
11. Trois messages distincts pour un code faux, périmé, remplacé.
12. Une adresse au domaine proche d'un grand fournisseur déclenche « Vouliez-vous dire … ? »,
    sans bloquer.
13. Aucun modèle fixe ne passe par la traduction : un test échoue si un modèle manque dans une
    langue active.
14. Tout profil créé porte une langue de communication.

## 3. Revue critique par discipline (mission §13)

| Discipline | Ce qui tient | Ce qui ne tient pas | Objection à ma propre proposition |
| :--- | :--- | :--- | :--- |
| Produit | Questionnaire avant le compte ; sans mot de passe | Le parcours suppose un seul navigateur, alors que le trafic vient de Facebook et d'Instagram | Mettre le code en premier ajoute une saisie à ceux pour qui le lien marchait. Réponse : le lien reste, en second |
| Expérience | Les états sont prévus ; une page de récupération existe | Elle explique au lieu de résoudre ; le renvoi immédiat fabrique l'échec | Un délai de 60 secondes peut agacer quand le courriel n'arrive pas. Réponse : dire « vérifiez les indésirables » pendant l'attente |
| Frontend | Architecture propre, capacités, routeur central | Un flux sans traitement d'erreur porte toute la session ; l'écran du code dépend d'un effet de bord | La navigation explicite après `verifyOTP` double le routeur. Réponse : elle demande au contrôleur de relire la session, elle ne choisit pas la destination |
| Serveur et base | RLS, file de courriels, déclencheur de langue | La langue n'atteint pas le profil ; aucune donnée avant le compte | S2 et S3 ajoutent des tables ouvertes sans session : surface d'abus. Réponse : limites de débit, aucune donnée personnelle, effacement à 90 jours ; et ils viennent **après** les lots frontend |
| Sécurité | PKCE, anti-robot, jetons à usage unique | Limite d'envoi trop lâche dans le dépôt ; collision du paramètre `code` | Le lien par `token_hash` connecte dans tout navigateur qui a le lien : c'est le comportement normal d'un lien magique, mais un lien transféré connecte son destinataire. Réponse : durée courte, usage unique, et c'est déjà vrai du code |
| Courriels et délivrabilité | SPF, DKIM, DMARC, désinscription en un clic, gabarit léger | Même domaine pour les codes et les lettres de masse ; sujets identiques | Le code dans le sujet se lit sur un écran verrouillé. Réponse : risque accepté par la plupart des services, à valider par le directeur (Q1) |
| Langues | Parité des clés fr, en, ar | es et pt sans interface ; langue sur l'appareil | Écrire 60 modèles à la main est long. Réponse : repli sur l'anglais écrit en attendant, et priorité aux modèles réellement envoyés |
| Mesure | Journaux Supabase riches | Rien avant le compte ; preuves qui s'effacent | Un journal d'entonnoir est « une nouvelle règle ». Réponse : sans lui, aucune correction n'est vérifiable sur de vraies familles |
| Méthode | `RETOURS-TERRAIN-INSCRIPTIONS.md` tient la mémoire | L'audit du 22/11 a classé le brouillon sur l'appareil en confort ; le code à saisir a été livré le 14/11 sans essai dans un navigateur intégré | Mon propre diagnostic n'a pas d'essai sur téléphone : le premier lot doit être prouvé par le directeur depuis Facebook avant d'écrire le suivant |

## 4. Plan d'exécution : lots indépendants

Une PR par lot. Les lots L sont **frontend seul** (ou modèles de courriels) ; les lots S sont
des **évolutions serveur**, séparées et justifiées. Ordre : L1, L2, L3, puis le reste.

### Lots sans évolution serveur

| Lot | Contenu | Fichiers (zone) | Risque | Test |
| :--- | :--- | :--- | :--- | :--- |
| **L1** Session qui survit aux erreurs (P0-A) | `etats()` tolère les erreurs et se réabonne ; `onError` dans le contrôleur ; `detectSessionInUriPredicate` qui ignore les adresses d'invitation (`invitation=1`) ; après `verifyOTP` réussi, relire la session et ne pas réactiver le bouton | `lib/core/session/source_session.dart`, `session_controleur.dart`, `lib/main.dart` (initialisation), `lib/features/connexion/saisie_code_courriel.dart` | Moyen : cœur de la session. Aucun changement de règle d'accès | Test du flux (erreur puis `signedIn`) ; test du prédicat sur une adresse d'invitation et sur un vrai retour ; `flutter test` complet |
| **L2** Écran « code envoyé » : le code d'abord (P0-B, P1-A, B, D, H, P2-A, B) | Ordre inversé ; décompte de 60 secondes ; trois messages d'erreur ; entrée directe si une session existe sur la page de récupération ; bandeau « navigateur intégré » ; chiffres arabo-indiens et persans ; bouton Google désactivé pendant l'appel | `lib/features/connexion/` (`connexion_page.dart`, `saisie_code_courriel.dart`, `recuperation_page.dart`, nouveau `navigateur_integre.dart`), `assets/i18n/*.json` | Faible ; textes à valider (`mots-rewayah`), fr, en, ar | Tests de widget ; liste d'agents utilisateurs ; captures 390 et 1440 |
| **L3** Lien par `token_hash` (P0-B) | L'application lit `token_hash` et `type` dans l'adresse et appelle `verifyOTP(tokenHash:)` ; les modèles de courriels remplacent `{{ .ConfirmationURL }}` par une adresse de l'application avec `{{ .TokenHash }}` ; code en premier dans le corps | `lib/core/auth/service_auth.dart`, `lib/features/connexion/`, `supabase/functions/_shared/courriel/auth_modeles.ts`, `supabase/templates/*.html` (générés) | Moyen : **il faut que le pilote ou le directeur colle les modèles dans le tableau de bord** ; ordre de mise en service : l'application d'abord (elle accepte les deux formes), les modèles ensuite | Test local avec la pile `tool/e2e/` ; essai du directeur dans deux navigateurs |
| **L4** Sujets des courriels de connexion | Le code dans le sujet, en cinq langues | `supabase/templates/sujets.txt`, `supabase/config.toml` | Faible ; collage dans le tableau de bord ; dépend de Q1 | Lecture du message reçu |
| **L5** Adresse mal tapée (P1-C) | Suggestion de domaine, non bloquante ; l'adresse affichée en grand avec « Modifier » sur l'écran du code | `lib/features/connexion/` | Faible | Tests purs |
| **L6** Modèles fixes dans toutes les langues (P1-I, P2-H) | Écrire les modèles manquants (en 15, ar 1, es 22, pt 22) ; repli sur l'anglais puis le français écrits ; test de complétude ; annonces traduites une fois et gardées | `supabase/functions/_shared/courriel/modeles_*.ts`, `modeles.ts`, `supabase/functions/_shared/annonces/traduire_annonces.ts` | Faible pour le code, **déploiement de l'Edge par le pilote** ; textes à relire par une personne | Tests Deno existants de la fonction ; test de complétude |
| **L7** Mesure minimale sans serveur (P1-E, P2-F) | Envoyer à Sentry les erreurs d'authentification des écrans d'entrée, sans donnée personnelle | `lib/features/connexion/`, `lib/core/auth/` | Faible ; vérifier qu'aucune adresse ne part | Test qui contrôle le contenu envoyé |
| **L8** Dépôt aligné sur la production (P2-E) | `config.toml` : confirmation, adresses de retour, sujets ; une note « réglages de production relevés le … » | `supabase/config.toml`, `docs/current/` | Nul en production (référence locale) ; demande une capture du tableau de bord | Relecture |

### Évolutions serveur, séparées (migration installée par le pilote)

| Lot | Contenu | Pourquoi le frontend ne suffit pas | Risque | Test |
| :--- | :--- | :--- | :--- | :--- |
| **S1** Langue au profil (P1-F) | Écrire `langue_communication` à la création du profil pour tous les rôles (comme `inscrire_titulaire` depuis le 22/11) ; rattrapage unique depuis `candidatures.langue` | La langue d'un courriel se décide dans un déclencheur de base ; l'application ne peut pas écrire le profil d'un autre | Faible ; une mise à jour de données (aucun `DELETE`, `DROP`, `TRUNCATE`) | Scénario SQL ; comptage avant et après |
| **S2** Questionnaire gardé côté serveur (P0-B, critère 8) | Une table de brouillons liée au compte, RLS « le sien seulement », écrite dès que la session existe ; relue à la connexion dans un autre navigateur | Le stockage d'un navigateur n'est pas lisible d'un autre | Moyen ; à ne lancer qu'après la preuve de L1 à L3, qui retirent l'essentiel du besoin | Scénario SQL de RLS ; essai dans deux navigateurs |
| **S3** Journal d'entonnoir (P2-F) | Table et RPC décrites dans `07` §2.2 | Rien ne remonte avant le compte | Moyen : RPC ouverte sans session, à limiter | Scénario SQL ; contrôle d'absence de donnée personnelle |

Alternative à S2 sans serveur, à étudier dans L2 si le directeur refuse S2 : recopier un
brouillon compact dans les métadonnées du compte à la demande du code, puis l'effacer. Limite :
les métadonnées voyagent dans le jeton ; à réserver à quelques champs.

### Hors de mes lots

- Courriel de candidature des enseignants : agent C4 (`04` §7 lui est destiné).
- Réglages du tableau de bord Supabase, DMARC, Postmaster Tools : gestes du directeur.
- Lot LANGUES : en attente sur ordre du directeur.

## 5. Questions au directeur

| N° | Question | Pourquoi |
| :--- | :--- | :--- |
| Q1 | Le code dans le sujet du courriel, visible sur l'écran verrouillé : d'accord ? | L4 |
| Q2 | Les messages libres de la direction : envoyés dans la langue où ils sont écrits, ou traduits automatiquement (seul usage payant restant) ? Et la traduction des messages **reçus** des candidats (170 sur 180) : la garder ? | `04` §5 |
| Q3 | Espagnol et portugais : les garder comme langues de courriel alors que l'interface ne les a pas ? Le peul (`ff`) : le retirer des langues actives ? | `07` |
| Q4 | Quel délai dire à un candidat enseignant à la place de « moins de 48 heures » ? | `04` §7 |
| Q5 | Témoignages : accord pour ne rien ajouter maintenant ? | `06` |
| Q6 | Une capture de la page Auth du tableau de bord Supabase (modèles, durée du code, limites, adresses de retour), pour lever les « non vérifié » | `02` §6 |

## 6. Correspondance avec les sections de la mission

| Section | Réponse |
| :--- | :--- |
| §2 chiffres de production | `02` §1 et §2 |
| §3 causes | `02` §3 à §6 |
| §4 authentification, matrice §4.1 | `03` A à E |
| §5 écrans et textes | `03` F |
| §6 sécurité | `03` G |
| §7 courriels, traduction, langue, design, délivrabilité | `04` §1 à §6 |
| §8 courriel de candidature | `04` §7 |
| §9 comparaison | `05` |
| §10 témoignages | `06` |
| §11 langues | `07` §1 |
| §12 mesure | `07` §2 |
| §13 revue critique, évolutions serveur séparées | ce fichier, §3 et §4 |

## 7. Consigne 20

Les problèmes nouveaux de ce dossier (P0-A, P0-B avec leurs comptes anonymisés) entrent dans
`docs/current/RETOURS-TERRAIN-INSCRIPTIONS.md` par la PR du lot qui les corrige, avec leur
correctif. Ma zone d'écriture étant limitée à ce dossier, je ne l'ai pas modifié : **le pilote
doit y ajouter dès maintenant un renvoi vers ce dossier**, pour qu'aucun agent n'enquête deux
fois.
