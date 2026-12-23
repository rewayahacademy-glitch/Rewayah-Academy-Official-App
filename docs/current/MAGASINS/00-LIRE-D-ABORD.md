# L'application dans les magasins (Play Store, App Store) sans commission

**Ouverte sur un vrai Android par le directeur le 23/12/2026 : « App testée sur Android, ça marche. »** Un défaut trouvé :
« Continuer avec Google » restait dans le navigateur. Corrigé le jour même (voir « Revenir dans l'application ») et **prouvé par
lui le 23/12 : « Ça marche. »** Second défaut trouvé le même jour : « l'app installée n'ouvre pas whatsapp, contrairement à la
PWA ». Corrigé (voir « Les gestes du téléphone »), **à réessayer sur son téléphone**. Un cours entier n'a pas encore été essayé. Rien n'a été envoyé à Google ni à Apple, aucun compte créé.

**La connexion par courriel** marche déjà dans le navigateur et dans l'application installée depuis le navigateur. Dans
l'application d'un magasin, elle demandait une pièce de plus : elle est posée, elle reste à essayer sur un vrai téléphone, et
elle ne marche qu'une fois cette branche mise en ligne (la page `controle-connexion.html` doit être servie par le site).

Directeur, 23/12/2026 : « Je veux que l'application soit sur les stores, mais sans payer les 15 à 30 % ». Étude et sources :
`../HARMONISATION-2026-12-17/ETUDE-MAGASINS-2026-12-22.md`. Fiches : `FICHES.md`. Notifications : `NOTIFICATIONS.md`.

## Le principe

L'application d'un magasin **ne vend rien**. La famille paie sur le site, dans son navigateur, comme aujourd'hui. Google accepte
une application qui sert seulement à utiliser ce qui a été payé ailleurs, à condition qu'elle ne montre ni prix, ni bouton, ni
lien, ni phrase qui mène à un paiement.

## Ce que voit une famille qui doit payer

1. Sur l'accueil, à la place de la carte des finances et du bouton de paiement : « Accès en pause », puis « L'accès d'Amina est en
   pause. Un message vous a été envoyé. »
2. La même pause au Foyer, sur la fiche de l'enfant, sur sa page « Accès » et dans le Compte.
3. Pas de bouton pour rejoindre le cours, aucun bouton pour payer, aucun montant, aucun lien vers le site.
4. Juste en dessous, « Échanger sur ce dossier » : écrire à la direction, dans la messagerie de l'application.
5. Le courriel de l'académie, qui existe déjà, porte le lien de paiement. C'est lui qui fait payer, pas l'application.

L'élève adulte lit : « Votre accès est en pause. Un message vous a été envoyé. »

## Où le paiement est retiré

| Personne | Écrans |
| :--- | :--- |
| Famille | Accueil (carte des finances, lien de paiement) ; Foyer (soldes, somme due, vue des finances, opérations, « Paiements du foyer », « Nos prix ») ; fiche d'un élève (Finances, mouvements) ; page « Accès » ; Compte (Paiements) ; recharge et son résultat ; « Nos prix » ; choix d'un créneau (prix du mois, premier mois à payer) ; suivi d'une demande (premier mois, texte du retrait) ; étapes de l'inscription (étape Paiement) ; questionnaire (phrase sur le remboursement) ; refus d'observation et d'ajout d'un profil ; contrat de la famille ; Mes données (somme due) |
| Élève adulte | Accueil, finances, mouvements, prix, recharge, « Ma classe » |
| Tous | Cloche et notifications ; page d'installation par le navigateur ; réglages des notifications du navigateur |
| Direction | Toute la Finance ; finances d'un élève ; prix et création d'un cours individuel ; deux règles d'argent ; montants des suppressions et des corrections |
| Comptabilité | Tout, sauf une page qui dit que l'espace s'ouvre sur ordinateur |

Restent, exprès : la paie de l'enseignant (ce n'est pas une vente), les textes légaux, « Annulation et remboursement » compris.
Les adresses tapées ou reçues par courriel sont fermées aussi : elles mènent à une page ouverte.
Les Conditions disent encore « vous le payez vous-même dans l'application » : faux dans cette version, à corriger par le pilote.

**Le web ne change en rien** : la version des magasins ne s'allume que sur Android, sur iPhone, ou avec le réglage `MAGASIN`.

## Ce qui empêche d'envoyer à Google aujourd'hui

1. **Signaler et bloquer une personne dans les messages.** Google le demande aussi, pas seulement Apple : une application avec
   des messages entre personnes doit permettre de signaler et de bloquer
   (support.google.com/googleplay/android-developer/answer/9876937). Rien n'existe pour les messages privés. Voir plus bas.
2. **Supprimer son compte.** C'est là pour une famille, un enseignant et un élève adulte, en deux gestes : Compte, puis « Copie de
   mes données et suppression du compte », où se trouve « Demander la suppression de mon compte ». C'est absent pour un compte
   **en attente d'acceptation** : le serveur le refuse (`private.cpt_admis`). Or Google le demande dès qu'on peut créer un compte
   dans l'application, et demande aussi une page web pour le faire
   (support.google.com/googleplay/android-developer/answer/13327111).
3. **Les enfants.** L'application sert à des enfants : il faut le déclarer, et suivre les règles « Familles » de Google
   (answer/9893335). Trois points à vérifier : un rappel de prudence avant qu'un enfant écrive, un adulte qui peut couper la
   messagerie de l'enfant, et des services techniques admis pour les enfants. **Doute** : je n'ai pas trouvé la preuve que LiveKit
   (la vidéo) et Sentry (les pannes) le sont.
4. **Un compte d'essai pour l'examinateur** : une famille et un élève fictifs, déjà acceptés, avec une classe. Sans eux, il
   s'arrête à l'attente d'acceptation et refuse.
5. **L'essai sur un vrai téléphone** (liste ci-dessous).

## Ce qui manque à l'application installée

Ces pièces n'existent que dans le navigateur. L'application installée fait sans, ou fait moins bien :

- si la personne quitte l'application pendant un cours, Android peut couper son micro ;
- les réponses du questionnaire se perdent si l'application est fermée avant l'envoi ;
- pas d'impression (un document s'enregistre ou s'ouvre, puis s'imprime depuis le téléphone) ;
- le Coran se télécharge à chaque ouverture, il n'est pas gardé sur le téléphone ;
- aucune notification du téléphone (`NOTIFICATIONS.md`) : la cloche et les courriels restent.

**Les gestes du téléphone** (corrigé le 23/12/2026, Android seulement) : ouvrir un lien (WhatsApp, document, contrat, pièce d'un
candidat, lien d'une annonce), garder l'écran allumé pendant un cours, partager une image, lire le fuseau horaire. Le navigateur
le faisait sur le web ; dans l'application installée, rien ne le faisait. Aucun paquet ajouté : `MainActivity.kt` et
`lib/core/telephone/telephone_android.dart`. WhatsApp Business d'abord, WhatsApp sinon, comme sur le web. Un lien de l'académie
vers un écran s'ouvre dans l'application, où les pages d'argent sont déjà fermées. **Sur iPhone, rien n'est écrit** : un lien y est
encore copié, l'écran peut s'éteindre.

Les fichiers du Coran portent une empreinte dans leur nom : le site doit garder les anciens tant qu'une ancienne version de
l'application est installée quelque part.

## Ce que le directeur fera lui-même, quand il le décidera

1. Compte Google Play Console **au nom de la société** (25 $, une fois). Un compte personnel impose 12 personnes qui essaient
   pendant 14 jours avant la sortie (answer/14151465).
2. La clé de signature : créée une fois, gardée dans deux endroits sûrs, jamais envoyée à un agent ni déposée ici.
3. Les réponses aux questionnaires et les images : tout est préparé dans `FICHES.md`.
4. Pour l'iPhone : compte Apple Developer (99 $ par an) et un Mac, ou un service qui en loue un.
5. Le compte Firebase, pour les notifications (`NOTIFICATIONS.md`).

La page « Nos prix, en toute transparence » du site dit pourquoi l'application n'est pas dans les magasins
(`argent.transparence.magasins*`) : elle change le jour de la sortie.

## Construire (pour un agent)

```
flutter build appbundle --release \
  --dart-define=MAGASIN=true --dart-define=ENVIRONNEMENT=production \
  --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…
```

- Les deux dernières valeurs sont celles de `flutter-deploy.yml`. Ne pas poser `SITE_URL` : les livres viennent de
  `VersionMagasin.origine` sans réglage.
- Signature : `android/key.properties` (ignoré par git) ou le fichier nommé par `REWAYAH_CLE_ANDROID`, quatre lignes :
  `storeFile`, `storePassword`, `keyAlias`, `keyPassword`. Sans lui, la clé de développement signe et le Play Store refuse.
- `version:` de `pubspec.yaml` : le nombre après `+` augmente à chaque envoi.
- Cible Android 36, exigée depuis le 31/08/2026 (developer.android.com/google/play/requirements/target-sdk).
- État de la construction : voir « Preuves ».

**Les liens.** `https://app.rewayahacademy.com/…` s'ouvre dans l'application quand le site sert
`/.well-known/assetlinks.json` avec le nom `com.rewayahacademy.rewayah_academy` et l'empreinte SHA-256 de la clé (Play Console,
Intégrité de l'application). Sans ce fichier, un lien d'invitation s'ouvre dans le navigateur ; la connexion, elle, revient dans
l'application (paragraphe suivant). `web/vercel.json` renvoie toute adresse inconnue vers l'application :
vérifier que le fichier est servi tel quel.

**Revenir dans l'application.** Google ne s'ouvre que dans le navigateur. Au retour, le service de connexion mène à
`web/retour-application.html` (adresse déjà permise), qui rouvre l'application par `com.rewayahacademy.app://retour` avec un code
à usage unique, sans valeur hors de l'application qui l'a demandé. Le lien du courriel suit le même chemin. Un navigateur peut
refuser d'ouvrir une application sans un geste : la page porte alors le bouton « Ouvrir l'application ». Code :
`lib/core/auth/retour_application.dart`. Un choix de compte Google sans navigateur demande la clé de signature : à revoir avec le
Play Store.

**Le code.** `lib/core/magasin/` : `VersionMagasin` (le seul endroit qui décide), `redirectionMagasin` (les adresses fermées),
`cheminDuLienMagasin` (les liens). `main.dart` ne branche pas les ports d'argent. Un nouvel écran d'argent est attrapé par
`test/magasin/parcours_version_magasin_test.dart`, qui lit la table des routes.

**Le contrôle de connexion.** `lib/core/auth/vue_controle.dart` ouvre `web/controle-connexion.html` dans la vue web du téléphone
(`webview_flutter`, accord du directeur du 23/12). Même clé, même vérification par le serveur : rien n'est affaibli.

## À essayer sur un vrai Android

1. Se connecter avec le courriel : recevoir le message, entrer le code. Puis avec Google, puis par le lien du courriel : les deux
   doivent revenir dans l'application. Recommencer sans réseau : la phrase doit le dire.
2. Une famille à jour : aucun prix, aucun mot de paiement, de l'accueil au Compte.
3. Une famille en retard : ce qui est écrit plus haut, et un message envoyé à la direction.
4. Un cours entier : le son, le micro, l'écouteur, un appel reçu pendant le cours, l'écran qui reste allumé.
5. Le Coran s'ouvre. Un lien du courriel s'ouvre.
6. WhatsApp s'ouvre depuis un dossier, sur la bonne conversation. Un document s'ouvre. Une carte se partage avec son image.

## Notes pour l'iPhone (pas commencé, sauf un point)

Fait : « Continuer avec Google » n'est pas montré sur iPhone ; le lien et le code par courriel restent (règle 4.8).
**Doute, à trancher avant de payer le compte Apple.** La règle 3.1.3(b) veut que ce qui est acheté ailleurs soit aussi vendu dans
l'application, et les cours en direct à plusieurs élèves doivent passer par le paiement d'Apple (3.1.3(d) n'excepte que les
cours particuliers). La règle 2.5.19 interdit une fonction cachée. Un refus est donc possible, même sans prix à l'écran.
Source : developer.apple.com/app-store/review/guidelines.

À faire dans `ios/Runner` : les quatre gestes du téléphone (même canal que `MainActivity.kt`) ; `NSMicrophoneUsageDescription` (absent : l'application se ferme au premier micro) ; le texte de la
caméra en trois langues ; `UIBackgroundModes` = `audio` ; `PrivacyInfo.xcprivacy` ; `associated-domains` et le fichier
`apple-app-site-association` (demande le Team ID) ; fond violet au lancement. Se construit sur un Mac seulement.
Textes proposés pour le micro :
- « Rewayah utilise le micro pour que l'enseignant vous entende réciter pendant le cours. »
- "Rewayah uses the microphone so your teacher can hear you recite in class."
- « يحتاج التطبيق إلى الميكروفون ليسمع المعلم تلاوتك أثناء الدرس. »

## Notes pour « signaler et bloquer » (pas commencé)

- Existe déjà : le signalement d'une publication de la communauté (`core/communications/moderation.dart`, motifs
  `com.socle.motifs.*`, `feuille_signalement_communaute.dart`) et les coordonnées masquées (`private.af_signalements`, page des
  contacts masqués de la direction). Rien pour un message privé.
- Base : deux tables privées (signalements, blocages), RLS sans droit direct ; fonctions pour signaler un message ou une
  conversation, bloquer, débloquer, lister et traiter ; un déclencheur avant l'écriture d'un message, qui refuse entre deux
  personnes bloquées (42501, déjà compris par l'application). La direction et les comptes officiels ne se bloquent pas.
- Écrans : « Signaler » dans le menu d'un message, « Bloquer » dans celui de la conversation, « Personnes bloquées » dans Compte ;
  la direction traite dans la page des contacts masqués. Aucune seconde page.
- À décider : un enseignant bloqué par une famille garde-t-il sa classe ? Proposition : oui, et la direction est prévenue.
- Avant d'écrire : `docs/current/MESSAGERIE-MATRICE.md` et `supabase/CLAUDE.md`. Branche prévue : `claude/magasins-signaler`.

## Preuves

Le 23/12/2026, sur le poste de l'agent :

- **Construction Android** : réussie avec la commande ci-dessus, pour toutes les puces (`app-release.aab`, 180 Mo à envoyer ; un
  téléphone n'en télécharge que sa part). Signée avec la clé de développement et sans les adresses de la base : elle ne sert qu'à
  prouver la construction. Cible 36, minimum 24 (Android 7). Droits demandés : Internet, état du réseau, micro, réglages du son,
  Bluetooth (pour l'écouteur), caméra non exigée. Rien d'autre : ni position, ni stockage, ni contacts, ni identifiant
  publicitaire. Pages de mémoire de 16 Ko respectées (puces 64 bits). **Jamais ouverte sur un téléphone.**
- **Essais des dossiers touchés** : tous verts, un par un. `test/core/widgets` s'est arrêté faute de mémoire après 677 essais
  sans échec ; ses essais du Compte et de la navigation ont été repassés. La suite entière n'a pas été rejouée ici.
- **Posée sur la branche principale** (`0af12ea2e`, sans #1058) : analyse sans remarque, essais des magasins verts.
- **Aucun mot de paiement** : le vrai routeur, six personnes, trois langues, toutes les adresses de la table des routes. Limite :
  les données sont fausses, et le questionnaire n'est lu qu'à son début.
- **La page du contrôle** : essayée dans Chrome avec les trois clés d'essai que Cloudflare publie (accepte, refuse, demande un
  geste) et sans réseau. Pas dans la vue web d'un téléphone.
- **Le jeton** arrive au service de connexion, essayé avec une vue de mémoire.
- **Captures** : `docs/current/captures/E2E/MAGASINS-1223/`, une famille en retard, en français et en arabe.

Cloudflare ne dit pas les cookies tiers obligatoires dans la vue web, mais son exemple Android les ouvre. Ils restent fermés,
parce que les ouvrir demande un second paquet. Si la vérification échoue sur un vrai téléphone, c'est la première piste
(developers.cloudflare.com/turnstile/get-started/mobile-implementation).

La construction a besoin d'environ 6 Go de mémoire ; la première fois, elle installe la plateforme Android 37 et s'arrête : la
relancer.

**Fusionner.** La branche part de `33ee5ab15` (tête de `claude/suite-1223`, depuis fusionnée en un seul commit). Une fusion directe
montre des conflits qui ne sont pas de ce lot. `git rebase --onto origin/main 33ee5ab15` pose ses seuls commits, sans conflit au
23/12. Après #1058, ou tout écran de vente des supports, repasser `test/magasin` : il lit les nouvelles adresses tout seul, et le
port de la vente se range dans `_surchargesArgentDesFamilles()` de `main.dart`.
