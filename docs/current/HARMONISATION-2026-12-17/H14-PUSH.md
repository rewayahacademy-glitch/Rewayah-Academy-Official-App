# H14 Les notifications atteignent les gens (18/12/2026)

Ordre du pilote du 18/12 (lot H14), élargi le même jour sur la demande du directeur : « il faut ajouter un lien de
téléchargement de l'app là où c'est visible surtout pour les candidats sans oublier les élèves/famille […] Assure-toi
que les notifs marchent, les push, etc. Car une grande promesse est construite autour... Comme les remplacements pour
être sûr que l'élève ne manque jamais ses cours. »

Arbitrages déjà pris, non reposés : les alertes de remplacement et les incidents de séance partent par push et cloche,
jamais par courriel (H3) ; il n'y a pas d'application de magasin (30/10) : « télécharger » veut dire installer
l'application web sur l'écran d'accueil.

Deux PR : **H14-A** (branche `claude/h14a-push-iphone`, la panne des iPhone, à fusionner d'abord) et **H14** (branche
`claude/h14-push-atteint`, qui contient A : redemander au bon moment, la ligne du Compte, les candidats, la page
d'installation).

## 0. Ce qui est faux, bloqué ou non prouvé, d'abord

- **Aucun iPhone ne reçoit de notification aujourd'hui.** Depuis le 02/12, tous les envois vers Apple sont refusés
  (« http 403 », 13 échecs en 30 jours) ; le seul iPhone abonné (un enseignant, abonné le 29/11) n'a jamais rien reçu.
  Android reçoit (41 envois réussis en 30 jours).
- **La cause n'est pas prouvée, elle est déduite** : Apple ne refuse en 403 que l'authentification de l'expéditeur ;
  la clé et la signature sont acceptées par Google, la durée du jeton (12 h) et son destinataire sont bons ; reste le
  sujet du jeton (`VAPID_SUBJECT`), dont la consigne écrite donnait la forme `mailto:<adresse>` avec des chevrons, que
  Google tolère et qu'Apple refuse. **La valeur du secret n'a pas été lue** (consigne) : seule la réponse du
  travailleur après la fusion dira sa forme (`sujet`, voir §2.4).
- La version du travailleur en production (déployée le 18/12 à 05:47) lit déjà la raison d'Apple, mais aucun envoi vers
  Apple n'a eu lieu depuis : la raison exacte (`BadJwtToken` attendu) n'est pas encore consignée.
- Rien de ce lot n'est installé ni prouvé en production : l'agent n'installe aucune migration (le pilote le fait), et
  les fonctions Edge partent à la fusion dans `main`.
- Le scénario `supabase/tests/scenarios_h14_push.sql` n'est pas dans `ci.yml` (`.github/` est interdit à l'agent) : il
  se rejoue par la pile locale. Les tests Deno du push ne tournent pas en CI non plus.

## 1. Mesure avant (production, 18/12, lecture seule, comptes agrégés, aucun nom)

| Rôle | État du compte | Comptes | Abonnements actifs |
| :- | :- | -: | -: |
| enseignant | candidat (`pending_kyc`) | 731 | 0 |
| enseignant | actif | 5 | 2 |
| famille (tuteur) | actif | 16 | 0 |
| famille (tuteur) | `pending_kyc` | 1 | 0 |
| élève | actif | 11 | 0 |
| direction | actif | 1 | 0 |
| comptable | désactivé | 1 | 0 |
| **Total** | | **766** | **2** |

Abonnements par service : Google (Android, Chrome) 1 actif, 2 retirés « expiré », 14 retirés « personne » ; Apple 1
actif, 1 retiré « personne ». File des 30 derniers jours : 41 envoyés (18/11 au 17/12), 13 échecs « http 403 »
(02/12 au 17/12), tous vers Apple, sans raison consignée.

## 2. H14-A : les iPhone (PR séparée)

### 2.1 La cause, lue contre les exigences d'Apple

Exigences d'Apple pour le jeton (« Sending web push notifications in web apps and browsers », developer.apple.com) :
`aud` = l'origine du service, `exp` au plus un jour, `sub` une URL ou un `mailto:` ; un 403 `BadJwtToken` couvre un
jeton absent, une mauvaise clé, un sujet qui n'est ni une URL ni un `mailto:`, un mauvais `aud`, un `exp` trop loin ;
« ne renouvelez pas le jeton plus d'une fois par heure ». Un abonnement mort répond 410.

| Exigence | Notre code avant | Après |
| :- | :- | :- |
| `aud` = origine | origine de l'adresse d'abonnement | inchangé |
| `exp` au plus 24 h | 12 h | inchangé |
| `sub` = `mailto:` ou URL | le secret tel quel, sans contrôle | le sujet est relu : espaces, chevrons et guillemets retirés, préfixe en minuscules, une adresse nue reçoit `mailto:` ; une forme encore invalide est remplacée par `https://rewayahacademy.com` (le site public, une URL valable) |
| un jeton par heure au plus | un jeton neuf par envoi | un jeton par service et par heure, gardé tant que le travailleur reste chaud |
| 403 = notre faute | un 403 retirait l'abonnement si un autre envoi réussissait | un refus d'Apple (401, 403) ne retire jamais l'abonnement ; Google, Mozilla et Windows gardent la règle de H3 |

### 2.2 La chaîne du refus (règle 2)

1. Le travailleur (`push-envoi`, chaque minute) signe un jeton et envoie à Apple.
2. Apple répond 403 : la ligne de la file garde son essai et sa raison (`derniere_erreur`, par ex.
   « http 403 BadJwtToken ») ; au cinquième essai elle passe en échec.
3. `push_consigner_refus` : l'abonnement Apple reste ; il n'est retiré que par un 404 ou un 410 (`push_consigner`,
   inchangé).
4. La personne garde son abonnement : quand le sujet est corrigé, elle reçoit sans rien refaire.

### 2.3 Le geste « Recevoir une notification d'essai » (il n'existait pas : cherché dans `lib/`, `supabase/`)

| Maillon | Ce qui se passe |
| :- | :- |
| Où | Réglages des notifications (cloche, puis Réglages), sous la phrase « Activées sur cet appareil », seulement quand l'appareil est abonné |
| Forme | Bouton discret (tertiaire) « Recevoir une notification d'essai », à la largeur de son texte |
| Attente | Le bouton montre son anneau tant que le serveur n'a pas répondu (règle 9) ; un second appui ne part pas |
| Écriture | `push_essai()` : une notification « Notification d'essai : si elle s'est affichée sur votre appareil, tout fonctionne. » dans la cloche de la personne, et une ligne dans la file push, même si une catégorie est coupée (c'est l'essai demandé) ; jamais de courriel ; une par minute au plus (un second appui dans la minute ne double rien) |
| Garde | Compte adulte autorisé au push (`push_compte_autorise`, positive) ; un enfant est refusé |
| Écho | En haut de l'écran : « Notification d'essai envoyée : elle arrive dans la minute sur vos appareils. » ; sans appareil abonné : « Aucun appareil ne reçoit encore vos notifications : activez d'abord cet appareil. » ; échec de la connexion : « L'essai n'est pas confirmé : la connexion a peut-être été coupée. Réessayez dans un instant. » |
| Arrivée | Le travailleur l'envoie dans la minute à tous les appareils abonnés de la personne ; toucher la notification ouvre son accueil |
| Ce que voient les autres | Rien : la notification n'est qu'à elle |

### 2.4 Ce que le pilote fait après la fusion de H14-A

1. Installer `20261218800000_h14a_push_iphone.sql` (DROP 1 : réécriture du CHECK des événements ; DELETE 0 ;
   TRUNCATE 0).
2. Vérifier que le secret `VAPID_SUBJECT` a l'une de ces deux formes exactes, sans espace ni chevron :
   `mailto:adresse@domaine.tld` ou `https://rewayahacademy.com`. Sans lire la valeur : la réponse du travailleur
   (table `net._http_response`, appel de `push-envoi` par la tâche minute) porte désormais
   `"sujet": "tel_quel" | "corrige" | "remplace"`. `corrige` ou `remplace` dit que le secret est mal formé (le code
   l'a réparé ou remplacé ; il faut quand même le réécrire au bon format).
3. Demander au directeur (ou à l'enseignant abonné sur iPhone) d'appuyer sur « Recevoir une notification d'essai »,
   puis lire en production la ligne `push_essai` de la file : `envoye`, ou la raison d'Apple dans `derniere_erreur`.

### 2.5 Fichiers

- `supabase/functions/_shared/push/web_push.ts` (sujet relu, jeton gardé une heure), `travailleur.ts` (forme du sujet
  dans la réponse et le journal, jamais la valeur), `textes.ts` (`push_essai` en fr, en, ar), `push_test.ts`.
- `tool/push_cles_vapid.ts` : la consigne ne montre plus de chevrons et refuse une forme qu'Apple refuserait.
- Migration `20261218800000_h14a_push_iphone.sql` ; scénario `supabase/tests/scenarios_h14_push.sql` (partie A) ;
  `scenarios_af_liste_blanche_volatiles.sql` (+ `push_essai()`).
- Flutter : `PortPush.essai`, `GestesPush.essayer`, bouton dans `ReglagesPushVue`, événement `push_essai` connu de la
  cloche ; textes `push1.reglages.essai*` et `notifications.evenements.pushEssai` (fr, en, ar).
- Captures `docs/current/captures/E2E/h14-push/01` à `06`.

## 3. H14 : atteindre les gens (PR H14, après A)

Le détail de chaque maillon est écrit dans la PR H14, qui complète ce fichier : redemander au bon moment (première
classe de l'enseignant, entrée dans la liste de remplacement, première classe de l'enfant), la ligne « Notifications
sur cet appareil » du Compte, les candidats (aucune raison écrite de les écarter : `PLAN-TROIS-SALLES-2026-11-07.md`
prévoyait leur push « dès PUSH-1 », l'en-tête de `20261121000100` le reporte sans motif), la page d'installation
`https://app.rewayahacademy.com/#/installer` (aucune page d'installation n'existait : `beforeinstallprompt` n'apparaît
nulle part dans `lib/` ni `web/`).

**La chaîne de cette PR, ses fichiers et ce que le directeur essaie : `H14-MOMENTS.md`** (avec le QR code de
`/installer` sur ordinateur et la ligne du candidat sur ordinateur, demandés par le pilote le 18/12).

**H14-B, livré à part et en premier** (pilote, 18/12 : les courriels de H15 portent ce lien) : la page `/installer`,
sa chaîne et ses captures sont dans `H14B-INSTALLER.md`.
