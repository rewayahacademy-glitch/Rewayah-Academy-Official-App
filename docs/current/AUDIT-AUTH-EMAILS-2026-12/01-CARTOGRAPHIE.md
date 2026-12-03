# 01. Cartographie : connexion, inscription, courriels (audit A1, 03/12/2026)

Ce dossier répond aux sections 2 à 12 de la mission stratégique du directeur (programme du
jeudi 01/12, pages 14 à 35). Il ne contient **aucun changement de code ni de production** :
ce sont des constats, une spécification et un plan. Aucune donnée personnelle : les comptes
sont nommés U01, U02, etc.

## Ce qui est faux, inconnu ou non prouvé, d'abord

1. **Les réglages du tableau de bord Supabase Auth en production ne me sont pas lisibles**
   (modèles de courriels réellement installés, adresses de retour autorisées, durée du code,
   limites d'envoi, confirmation obligatoire). `supabase/config.toml` n'est qu'une référence
   locale, et elle diverge déjà de la production sur un point prouvé par les journaux :
   `enable_confirmations = false` dans le dépôt, alors que la production exige la confirmation.
   Tout ce qui dépend de ces réglages est marqué « non vérifié ».
2. **La facture Google Cloud (traduction) ne m'est pas lisible.** Le coût est une estimation
   à partir des envois enregistrés en base.
3. **Aucun essai n'a été fait sur un vrai téléphone ni dans une vraie messagerie.** Les causes
   sont établies par lecture du code, un essai local, et les journaux de production.
4. Les journaux d'authentification ne remontent que par fenêtres de 24 heures ; l'analyse fine
   porte sur les 30/11, 01/12, 02/12 et 03/12/2026 (UTC).

## 1. Les chemins d'entrée (présent dans le code, déployé)

| Chemin | Écran | Fichier | Remarque |
| :--- | :--- | :--- | :--- |
| `/#/connexion` | Connexion et création de compte | `lib/features/connexion/connexion_page.dart` | Appareil inconnu : renvoi vers `/commencer` (`ordre_entree.dart`) |
| `/#/commencer` | Questionnaire avant le compte | route dans `lib/core/router/app_router.dart` (575 à 660) | Réponses gardées **sur l'appareil** (`brouillon_persistant.dart`) |
| `/#/connexion/recuperation?motif=` | Lien expiré, autre navigateur, compte bloqué | `lib/features/connexion/recuperation_page.dart` | Motif lu dans l'adresse de retour |
| `/#/inscription`, `/inscription/usage`, `/inscription/invitation` | Suite de l'inscription, compte sans profil | `lib/features/inscription/inscription_page.dart` | Porte « inscription » = session sans ligne `profiles` |
| `/#/attente` | Dossier en attente de la direction | `lib/features/dossier/attente_page.dart` | Promesse « moins de 48 heures » (ligne 525) |
| `/#/connexion?mode=creer&invitation=1&code=XXXX` | Lien d'invitation | `lib/features/connexion/invitation_compte.dart` | **Le paramètre `code` entre en collision avec le code PKCE** (voir `02`, P0-A) |
| `/#/lire/guide-enseignant` | Guide de l'enseignant | `Routes.lettreEnseignants` | Jamais sans connexion : un visiteur passe par la connexion, puis y revient |
| `/#/avis/<jeton>` | Formulaire d'avis | `Routes.avis` | Public, sans compte |

Routes publiques sans session : `connexion`, `bienvenue`, `commencer`, `agentEntree`,
`juridique` (`Routes.publiques`, `lib/core/router/routes.dart:1543`), plus `/avis`.

## 2. Les moyens de se connecter (production : sans mot de passe)

| Moyen | Appel | Fichier | Statut |
| :--- | :--- | :--- | :--- |
| Lien par courriel + code à 6 chiffres dans le même message | `signInWithOtp(email, emailRedirectTo, captchaToken, data:{langue})` | `lib/core/auth/service_auth.dart` | déployé |
| Saisie du code | `verifyOTP(email, token, type: OtpType.email)` | `service_auth.dart`, `saisie_code_courriel.dart` | déployé |
| Google | `signInWithOAuth(google, redirectTo)` | `service_auth.dart` | déployé |
| Mot de passe | seulement derrière `DEMO_AUTH` | `service_auth.dart` | hors production |
| Récupération de mot de passe | sans objet (aucun mot de passe) | | |
| Invitation | Edge `invitation-compte` : compte créé confirmé, puis lien | `supabase/functions/invitation-compte/` | déployé |
| Anti-robot | Turnstile, jeton passé à `/otp` | `connexion_page.dart` | déployé |

Flux technique : PKCE (`supabase_flutter` 2.17.2, `gotrue` 2.27.2). Le vérificateur est gardé
dans le stockage du navigateur qui a demandé le lien (clé `supabase.auth.token-code-verifier`,
une seule, effacée seulement après un échange réussi). Le lien du courriel est
`{{ .ConfirmationURL }}` (passage par `/verify` de Supabase, puis retour avec `?code=`).

`Supabase.initialize` (`lib/main.dart`, vers 1338 à 1360) n'a **aucun `authOptions`** : le
prédicat par défaut traite comme retour d'authentification toute adresse qui porte `code`,
`error`, `error_code`, `error_description` ou `access_token`, dans la requête **ou dans le
fragment**.

## 3. La session et la redirection

| Élément | Fichier | Constat |
| :--- | :--- | :--- |
| Source de session | `lib/core/session/source_session.dart` | `etats()` est un `async*` qui boucle sur `onAuthStateChange` **sans traiter les erreurs** : une erreur ferme le flux |
| Contrôleur | `lib/core/session/session_controleur.dart:85` | `source.etats().listen(...)` **sans `onError`**, sans réabonnement |
| Garde HTTP | `lib/core/session/client_http_garde.dart` | Ne réagit qu'aux 401 de `/rest/v1/` ; le 403 de `mon_horloge` d'un compte sans profil est sans effet |
| Redirection | `lib/core/router/redirection.dart` (`deciderRedirection`) | Portes : chargement, hors ligne, déconnecté, inscription, attente, active |
| Adresse de retour | `lib/core/auth/adresse_retour.dart` | Origine + marques `candidature=1`, `invitation=1&code_invitation=` (renommé au retour, mais **pas dans le lien d'invitation lui-même**) |
| Lien ouvert ailleurs | `lib/features/connexion/lien_ailleurs.dart` | Détecte `?code=` sans vérificateur, hors invitation |
| Page introuvable | `lib/core/router/etats_routeur.dart` | Dit « lien déjà servi, autre navigateur, refusé » |

## 4. Les courriels

| Famille | Qui envoie | Où sont les textes | Langues |
| :--- | :--- | :--- | :--- |
| Authentification (lien, confirmation, invitation, changement d'adresse, réauthentification) | Supabase Auth par SMTP Google Workspace | `supabase/templates/*.html`, générés par `supabase/templates/generer.ts` depuis `supabase/functions/_shared/courriel/auth_modeles.ts` ; sujets dans `supabase/templates/sujets.txt` | fr, en, ar (droite à gauche), es, pt, selon `.Data.langue` |
| Courriels de l'application (66 modèles) | Edge `courriels-envoi`, chaque minute (pg_cron), depuis la table `public.courriels_sortants` | `supabase/functions/_shared/courriel/modeles_<langue>.ts`, `gabarit.ts`, `entetes.ts`, `transport.ts` | fr 66, ar 65, en 51, es 44, pt 44 modèles écrits |
| Traduction automatique payante | `supabase/functions/_shared/courriel/traduction.ts` | Google Cloud Translation v2 | tout modèle non écrit dans la langue, messages libres, annonces |

Choix de la langue d'un courriel de l'application (déclencheur
`courriel_langue_a_l_entree`, migration `20261023140000_courriels_langues.sql`) :
`profiles.langue_communication`, sinon `donnees.langue`, sinon `fr` ; la langue doit être active
dans `langues_communication` (actives en production : fr, en, ar, es, pt, ff).

Détail complet et coût : `04-COURRIELS.md`.

## 5. Mobile natif et liens profonds

Les dossiers `android/` et `ios/` existent, mais `ios/` ne contient que `Flutter/` : aucune
application iOS n'est construite depuis ce dépôt. Le produit en service est la **PWA** sur
`app.rewayahacademy.com`. Aucun lien profond natif n'entre dans le parcours audité ; tout se
joue dans des navigateurs, et c'est précisément la cause du P0-B (navigateur intégré de
Facebook ou d'Instagram, puis Chrome ou Safari).

## 6. Interface et langues

Trois langues d'interface compilées par slang : fr (20 933 lignes), en, ar
(`assets/i18n/*.i18n.json`). **Ni l'espagnol ni le portugais n'existent dans l'interface**,
alors que les courriels les prévoient. Détail : `07-I18N-ET-OBSERVABILITE.md`.

## 7. Documents du dépôt qui font déjà autorité sur ce périmètre

`docs/current/RETOURS-TERRAIN-INSCRIPTIONS.md` (R9, R10, R23, R25, R27 à R30, R41 à R45, leçons
L1 à L13), `docs/current/PARCOURS-FAMILLE/AUDIT-ANGLES-MORTS-2026-11-22.md`,
`docs/current/ONBOARDING-PRAXIS-2026-11-22.md`, `docs/current/COURRIELS.md`,
`docs/current/DECISION-ANNONCES-NOTIFS-2026-11-21.md`, `docs/current/A-FAIRE-LANGUES.md`,
`docs/current/DECISION-AVIS-2026-10-19.md`. Le présent audit ne les remplace pas ; il les
complète par les faits de production du 1er au 3 décembre.
