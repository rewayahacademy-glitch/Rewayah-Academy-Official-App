# 07. Langues de l'interface et mesure du parcours (mission §11 et §12)

## Ce qui n'est pas prouvé

- Aucun écran n'a été regardé en arabe ni en anglais sur un appareil : les constats viennent des
  fichiers de textes et du code.
- Les textes écrits en dur dans le code (hors fichiers de traduction) n'ont **pas** été relevés
  de façon exhaustive ; c'est l'objet du lot LANGUES, en attente sur ordre du directeur
  (`docs/current/A-FAIRE-LANGUES.md`).

## 1. Langues (§11)

### 1.1 État mesuré le 03/12/2026

| Mesure | Résultat |
| :--- | :--- |
| Langues de l'interface | fr, en, ar (`assets/i18n/`, compilées par slang) |
| Clés | fr 16 853, en 16 853, ar 17 980 (les pluriels arabes ajoutent des formes) |
| Clés absentes en en ou en ar | 0 |
| Textes anglais identiques au français (plus de 12 caractères) | 180 : à relire, une partie est légitime (noms, formats) |
| Textes arabes identiques au français | 39 |
| Sur les écrans d'entrée | une seule clé suspecte : `connexion.codeInvitationIndice` (anglais identique au français) |
| Repli | `fallback_strategy: base_locale` : une clé manquante retombe sur le français, en silence |
| Espagnol, portugais | **absents de l'interface**, présents dans les courriels |

### 1.2 Incohérences entre l'interface et les courriels

| Constat | Effet | Niveau |
| :--- | :--- | :--- |
| Les courriels existent en es et pt, l'interface non | Une personne en espagnol reçoit un courriel en espagnol qui mène à un écran en français ou en anglais | P2 |
| La langue est gardée sur l'appareil, pas sur le compte (constat du directeur, 07/11) | Le courriel suit le profil, l'écran suit l'appareil : ils peuvent différer | P2, lot LANGUES |
| La langue du courriel de connexion vient de la langue de l'écran au moment de la demande | Correct pour une inscription par courriel ; **rien** pour un compte Google ou invité (27 comptes sur 140 depuis le 20/11) | P1-F |
| 705 profils d'enseignants sur 721 sans langue de communication | Français par défaut pour des candidats à 60 % arabophones, sauf quand le courriel passe `donnees.langue` | P1-F |
| La langue active `ff` (peul) existe dans `langues_communication` sans aucun fichier de modèles | Tout courriel vers `ff` part en traduction payante depuis le français | P2 |
| Chiffres arabo-indiens refusés dans le champ du code | Un clavier arabe ne peut pas saisir le code | P2-A |
| Lien de désinscription vers `/fr/` | Page en français pour tous | P3 |

### 1.3 Ce qui est bien fait

Parité complète des clés ; sens droite à gauche prévu dans l'interface
(`lib/core/i18n/sens_texte.dart`, `isolat_bidi.dart`) et dans le gabarit des courriels ; police
arabe chargée à la demande ; dates par `dates_appareil.dart`.

### 1.4 Recommandations

1. Ne pas ouvrir l'espagnol et le portugais dans l'interface tant que le lot LANGUES n'est pas
   ordonné ; en attendant, **ne pas proposer es et pt comme langue de communication** à une
   personne dont l'interface ne peut pas suivre, ou l'assumer en le disant. Décision du
   directeur (question Q3).
2. Retirer `ff` des langues actives ou écrire ses modèles (question Q3).
3. Enregistrer la langue dans le profil à la création pour tous les rôles (lot S1).
4. Accepter les chiffres arabo-indiens et persans dans le champ du code (lot L2).
5. Un contrôle de construction : toute clé des écrans d'entrée identique au français en en ou
   en ar est signalée.

## 2. Mesure du parcours (§12)

### 2.1 Ce qu'on peut savoir aujourd'hui, étape par étape

| Étape | Source | Peut-on la mesurer ? |
| :--- | :--- | :--- |
| Arrivée sur l'application | aucune | **Non.** Aucune mesure d'audience |
| Questionnaire commencé, terminé | réponses gardées sur l'appareil | **Non.** Rien ne remonte avant le compte |
| Demande de lien ou de code | journaux `auth_logs` (`/otp`) | Oui, 24 heures à la fois, à la main |
| Courriel parti | Supabase Auth par SMTP : aucun retour d'état | **Non** pour les courriels de connexion ; oui pour ceux de l'application (`courriels_sortants.statut`) |
| Courriel ouvert, lien cliqué | `auth_logs` (`/verify`), `auth.flow_state` | Clic : oui. Ouverture : non, et c'est voulu |
| Code saisi, accepté, refusé | `auth_logs` (`/verify` POST) | Oui |
| Session ouverte | `auth_audit_logs` (login) | Oui |
| Navigateur de la demande et celui de la confirmation | agent utilisateur dans les journaux | Oui, à la main : c'est ainsi que le P0-B a été prouvé |
| Erreur vue à l'écran | Sentry est installé (`lib/main.dart`) | Les `AuthException` attrapées ne remontent pas : **non** |
| Compte sans profil | `auth.users` sans `profiles` | Oui (70 aujourd'hui) |
| Étapes de l'inscription après le compte | `v_parcours_onboarding`, `candidatures` | Oui, partiellement |
| Sortie de l'application | `journal_sorties_app` (migration `20261124200000`) | Oui, après connexion seulement |

Bilan : **tout ce qui précède le compte est invisible**, et le diagnostic d'aujourd'hui a
demandé des heures de lecture de journaux qui s'effacent. Trois jours plus tard, la preuve du
P0-B n'aurait plus été lisible.

### 2.2 Ce qu'il faut pour répondre en une requête

Un journal d'entonnoir, sans donnée personnelle, écrit par l'application. C'est une évolution
serveur (lot S3), séparée et justifiée : sans elle, aucune des corrections de ce dossier ne peut
être prouvée autrement que par le directeur seul, et les familles réelles restent invisibles.

Événements (noms proposés) : `entree_vue`, `questionnaire_debut`, `questionnaire_fin`,
`code_demande`, `code_saisi`, `code_refuse` (avec motif : faux, périmé, remplacé),
`lien_ouvert_autre_navigateur`, `navigateur_integre_detecte`, `session_ouverte`,
`profil_cree`, `abandon_ecran` (nom de l'écran).

Contenu d'une ligne : date, nom de l'événement, un identifiant de parcours tiré au hasard sur
l'appareil (pas l'adresse, pas le compte avant la session), famille de navigateur (intégré ou
non, système), langue. **Jamais** l'adresse électronique, l'adresse IP, ni le texte saisi.
Écriture par une RPC ouverte sans session, limitée en débit ; lecture par la direction
seulement ; effacement après 90 jours.

En attendant ce lot, mesure possible sans serveur nouveau (lot L7, frontend) : envoyer à Sentry
les `AuthException` des écrans d'entrée comme messages sans donnée personnelle (code d'erreur,
écran, navigateur intégré ou non). C'est moins bien qu'un entonnoir, mais cela existe déjà.

### 2.3 Requêtes de contrôle à garder (lecture seule)

- Comptes créés sur une période, par situation : `auth.users` joint à `profiles`, avec
  `email_confirmed_at` et `last_sign_in_at`.
- Flux commencés jamais finis : `auth.flow_state` avec `auth_code_issued_at` non nul.
- Erreurs par message et par jour : `auth_logs`, champ `error` du message.

Le pilote peut les rejouer après chaque lot ; elles ont donné les chiffres de `02`.

### 2.4 Critère de réussite mesurable

Sur une semaine après les lots L1 à L3 : parmi les comptes créés par courriel, la part qui
arrive à un profil ; le nombre de « invalid flow state » (attendu : 0) ; le nombre de codes
refusés dans les 5 secondes qui suivent un code accepté (attendu : 0) ; le nombre de flux
commencés dans un navigateur intégré et jamais finis.
